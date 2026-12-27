# Godot EventSheets - Project Doctor (one audit for the drift no single check sees)
#
# Unions the project-health checks into a single report, runnable four ways: the
# dock's Tools menu, the headless CLI (tools/project_doctor.gd), CI and the MCP
# server's run_doctor tool. Severities:
#   error   - a broken contract: a committed generated script drifted from what its
#             sheet compiles to today, or a sheet no longer compiles. CI fails on these.
#   warning - a wiring gap with a one-step fix: sheet never compiled, autoload sheet
#             not registered (or registered to a different script), a save key read back
#             that nothing ever writes.
#   info    - advisory vocabulary hygiene: private variable never referenced, pack
#             published but unused, compiled sheet attached to no scene, a stateful
#             behavior missing the save-state seam, one name kept both by Remember
#             Between Runs and by the Save System. Never fails CI.
# The doctor NEVER writes a file to answer a question - verification recompiles are asked of the
# compiler's write-nothing call and compared as text (contrast tools/audit_addons.gd, which repairs
# pack outputs in place while reporting drift).
@tool
class_name EventSheetProjectDoctor
extends RefCounted

const Articles := preload("res://addons/eventforge/article_agreement.gd")
const ProjectFiles := preload("res://addons/eventforge/project_files.gd")
const GdSheets := preload("res://addons/eventforge/doctor_gd_sheets.gd")
const KnownSheets := preload("res://addons/eventforge/known_sheets.gd")

## Extension checks registered through EventSheets.register_doctor_check: Array of
## {"id": String, "run": Callable}. They run after the built-ins in every runner
## (dock panel, CLI, CI, MCP) with the same contract as a built-in check.
static var _extension_checks: Array[Dictionary] = []

## The project's own GDScript files, listed once and handed to every check that asks. Dropped at the
## start of a run and on the editor's filesystem ping - see `_project_scripts`.
static var _project_scripts_cache: PackedStringArray = PackedStringArray()
static var _project_scripts_walked: bool = false

## extension -> the project's files with it, listed once per audit - see `_list_files_with_extension`.
static var _listed_by_extension: Dictionary = {}

## path -> that file's text, for the length of one audit - see `source_of`.
static var _source_cache: Dictionary = {}
## Held for as long as a sliced audit is running (made when it starts, let go of when it ends): the texts are read by
## worker threads while the main thread may be filling the table, and a table two threads touch at once is corrupted.
## `null` in a command-line run or a test, which have no workers, so they pay for no lock. A worker only reads the
## table; the main thread is the one that adds to it.
static var _cache_lock: Mutex = null

## And the same sharing one step further along: a script already opened as a SHEET. Twelve sections
## of this report need the rows rather than the text, and most of them look at the same scripts, so
## the same files were going through the importer a dozen times for one report.
static var _sheet_cache: Dictionary = {}

## True only while `run()` is between its first check and its last. The sharing below is scoped to
## that window rather than to the session: a check called on its own (which is how every check is
## tested) may be handed a fixture that was just rewritten under it, and a read held from before the
## write would answer with the file that is no longer there.
static var _run_in_progress: bool = false

const _WARM_SCRIPTS: PackedStringArray = [
	"res://addons/eventforge/importer/scene_connections.gd",
	"res://addons/eventforge/importer/scene_replication.gd",
	"res://addons/eventsheet/editor/interaction/mistake_findings.gd",
	"res://addons/eventsheet/editor/interaction/classic_findings.gd",
	"res://addons/eventsheet/editor/interaction/collision_findings.gd",
]

## How long a sliced audit works before it gives the editor a frame, and where it is in that slice. About three quarters
## of a frame at sixty to the second: the rest is the editor's own drawing, and a slice shorter than that left the frame
## idle behind it (an audit of ten thousand scripts spent about a fifth of its time in frames that did nothing).
const SLICE_USEC: int = 12000
static var _frame_source: SceneTree = null
static var _slice_end_usec: int = 0
static var _spent_slice: bool = true

## Margin numbers by sheet instance id, held for one run like the sheets they were read from: the
## margin's numbering is read off a whole throwaway canvas, and six sections ask it of every sheet.
static var _margin_cache: Dictionary = {}

## The scripts this audit reads as sheets, {path: true}: for a section that must tell a sheet from a script the
## person wrote. Empty outside an audit.
static var _audited_sheets: Dictionary = {}

## The step of a sliced audit in hand, for whoever measures where a frame went. Empty between audits.
static var current_step: String = ""
## The project's folders and which `.tres` files are sheets, listed on a worker ahead of `begin()` - see `prime_listing`.
static var _primed: Dictionary = {}
## The caller's "stop now" question for the sliced audit in hand, so a wait inside a check can honour it.
static var _cancel_check: Callable = Callable()
const BACKGROUND_PATH: String = "res://addons/eventforge/doctor_background.gd"
const SHEET_PREFETCH_PATH: String = "res://addons/eventforge/doctor_sheet_prefetch.gd"

## Where the last finished audit's time went, {step id: microseconds}: for whoever measures an audit.
static var last_timings: Dictionary = {}
## For whoever measures an audit: with `trace_slow` on, every stretch of main-thread work between two offers of a
## frame (or a step's start and end) that took over 50 ms is listed with the step it was in and where it ended.
static var trace_slow: bool = false
static var slow_segments: Array[Dictionary] = []
## With `trace_slow` on: the main-thread microseconds of each stretch, summed by the step and the place it ended at.
static var trace_sites: Dictionary = {}
static var _last_mark_usec: int = 0
## How many times a section offered the editor a frame, for a test that pins that a section gives one per script it reads.
static var breathe_calls: int = 0


## Whether the running audit reads this script as a sheet (see begin()).
static func is_audited_sheet(script_path: String) -> bool:
	return _audited_sheets.has(script_path)


## Registers a project-health check. `check` receives (sheet_paths: PackedStringArray,
## findings: Array[Dictionary]) and appends findings shaped
## {"severity": "error"|"warning"|"info", "check": <id>, "path": ..., "message": ...}.
## Same contract as the built-ins: never write inside res://. Re-registering an id
## replaces the previous check, so plugin reloads never duplicate.
##
## A finding may also carry an `order` string, and the front page sorts by that instead of by its
## usual check-then-file-then-message key. It is for a section whose ORDER IS THE MEANING - a ledger
## whose groups have to keep their own lines under them - and a section using it must begin the key
## with its own check id, or its findings walk into the middle of another section's.
static func register_check(check_id: String, check: Callable) -> void:
	unregister_check(check_id)
	_extension_checks.append({"id": check_id, "run": check})


## Lets go of every check, the plugin's own included, as the process ends (see registry_release.gd).
static func release_extension_checks() -> void:
	_extension_checks.clear()


static func unregister_check(check_id: String) -> void:
	for index in range(_extension_checks.size() - 1, -1, -1):
		if str(_extension_checks[index].get("id", "")) == check_id:
			_extension_checks.remove_at(index)


## Lists the project on a worker thread before `begin()`, for an editor that must keep drawing: a coroutine
## (await it). The listing is picked up by the `begin()` that follows and let go of when the audit ends, so
## the answers are the folder's as of this moment and a walk outside an audit is never served from it.
static func prime_listing(tree: SceneTree, cancelled: Callable) -> void:
	_primed = await load(BACKGROUND_PATH).list_project(tree, cancelled)


## The `.tres` sheets held for one audit, {path: sheet}, beside the `.gd` ones in `_sheet_cache`.
static var _resource_sheets: Dictionary = {}
## The same, each read fresh from the file past the loader's cache, for the sections that judge what is on disk.
static var _fresh_sheets: Dictionary = {}


## A `.tres` sheet read fresh from its file (never the loader's cached copy, which may hold edits not yet saved),
## the one `prepare_resource_sheets(paths, true)` already read when there is one.
static func opened_fresh(path: String) -> EventSheetResource:
	if _fresh_sheets.has(path):
		return _fresh_sheets[path] as EventSheetResource
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as EventSheetResource


## Loads `.tres` sheets with the engine's own threaded loader while the editor keeps drawing: a coroutine. Loading
## a thousand of them on the main thread is seconds in one frame. Outside a sliced audit it does nothing and
## `sheet_at` loads each one itself.
static func prepare_resource_sheets(paths: PackedStringArray, fresh: bool = false) -> void:
	if _frame_source == null or not _run_in_progress:
		return
	var held: Dictionary = _fresh_sheets if fresh else _resource_sheets
	var mode: int = ResourceLoader.CACHE_MODE_IGNORE if fresh else ResourceLoader.CACHE_MODE_REUSE
	var wanted: PackedStringArray = PackedStringArray()
	for path: String in paths:
		if path.begins_with("res://") and path.get_extension() == "tres" and not held.has(path):
			wanted.append(path)
	var at: int = 0
	while at < wanted.size():
		var batch: PackedStringArray = wanted.slice(at, at + 48)
		at += 48
		var requested: PackedStringArray = PackedStringArray()
		for path: String in batch:
			if ResourceLoader.load_threaded_request(path, "", false, mode) == OK:
				requested.append(path)
		var waiting: bool = true
		while waiting:
			waiting = false
			for path: String in requested:
				var status: int = ResourceLoader.load_threaded_get_status(path)
				if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					waiting = true
					break
			if waiting:
				await _frame_source.process_frame
				_last_mark_usec = Time.get_ticks_usec()
		for path: String in requested:
			# Every one has finished (loaded or failed): this takes the result and does not wait.
			var loaded: Resource = ResourceLoader.load_threaded_get(path)
			held[path] = loaded as EventSheetResource
		if _cancel_check.is_valid() and bool(_cancel_check.call()):
			return
		await breathe()


## The readings the Reading page asked for ahead of time, {path: reading}; held for one audit like the sheets are.
static var _reading_cache: Dictionary = {}


## `prepare_sheets` for the Reading page's own reader, which reads a script line by line instead of keeping its sheet.
static func prepare_readings(paths: PackedStringArray) -> void:
	if _frame_source == null or not _run_in_progress:
		return
	var wanted: PackedStringArray = PackedStringArray()
	for path: String in paths:
		if not _reading_cache.has(path):
			wanted.append(path)
	if wanted.is_empty():
		return
	var read: Dictionary = await load(SHEET_PREFETCH_PATH).open_all(wanted, _frame_source, _cancel_check, "reading")
	_last_mark_usec = Time.get_ticks_usec()
	for path: Variant in read:
		_reading_cache[str(path)] = read[path]


## The reading of one script's text: the one prepared on a worker when there is one, else made here.
static func reading_of(source: String, script_path: String) -> Dictionary:
	if _reading_cache.has(script_path):
		return _reading_cache[script_path] as Dictionary
	return load("res://addons/eventsheet/editor/interaction/lift_reading.gd").read(source, script_path)


## `work` run on a worker thread while the editor keeps drawing, for a stretch of the audit that is nothing but
## plain data in and plain data out (it must not touch the scene tree, a resource or an editor object): a coroutine,
## answering what `work` answers. Outside a sliced audit it simply calls it.
static func in_background(work: Callable) -> Variant:
	if _frame_source == null:
		return work.call()
	var answer: Variant = await load(BACKGROUND_PATH).run_work(work, _frame_source)
	_last_mark_usec = Time.get_ticks_usec()
	return answer


## Which of `paths` a pure question about a script's text says yes to, held for the length of one audit under `key`
## (two askers of the same question over the same paths pay once). `predicate` takes the text and answers a bool and
## must touch nothing but that text. Outside an audit nothing is held.
static var _gate_memo: Dictionary = {}


static func gate(key: String, paths: PackedStringArray, predicate: Callable) -> PackedStringArray:
	var token: String = "%s|%d" % [key, hash(paths)]
	if _run_in_progress and _gate_memo.has(token):
		return (_gate_memo[token] as PackedStringArray).duplicate()
	var found: PackedStringArray = PackedStringArray()
	for path: String in paths:
		if predicate.call(source_of(path)):
			found.append(path)
	if _run_in_progress:
		_gate_memo[token] = found.duplicate()
	return found


## An answer an audit has already worked out for one question over one list of paths, or null. Held for the length of
## one audit, like a gate's; outside an audit there is none.
static func held_answer(key: String, paths: PackedStringArray) -> Variant:
	if not _run_in_progress:
		return null
	return _gate_memo.get("%s|%d" % [key, hash(paths)], null)


static func hold_answer(key: String, paths: PackedStringArray, answer: Variant) -> void:
	if _run_in_progress:
		_gate_memo["%s|%d" % [key, hash(paths)]] = answer


## `work` (a Callable answering a value over plain data only) run on a worker thread and its answer held under `key`
## and `paths`, ahead of the question that will ask it: a coroutine; outside a sliced audit it does nothing.
static func prefill_answer(key: String, paths: PackedStringArray, work: Callable) -> void:
	if _frame_source == null or not _run_in_progress or held_answer(key, paths) != null:
		return
	var answer: Variant = await in_background(work)
	if _cancel_check.is_valid() and bool(_cancel_check.call()):
		return
	hold_answer(key, paths, answer)


## `gate`'s answer made ahead of the question on a worker thread, so the section that asks it finds it held: a coroutine.
static func prefill_gate(key: String, paths: PackedStringArray, predicate: Callable) -> void:
	if _frame_source == null or not _run_in_progress:
		return
	var token: String = "%s|%d" % [key, hash(paths)]
	if _gate_memo.has(token):
		return
	var found: Array = await in_batches(paths, func(batch: PackedStringArray) -> Array:
		var yes: Array = []
		for path: String in batch:
			if predicate.call(source_of(path)):
				yes.append(path)
		return yes)
	if _cancel_check.is_valid() and bool(_cancel_check.call()):
		return
	_gate_memo[token] = PackedStringArray(found)


## `work` (a Callable taking a PackedStringArray and answering an Array, over plain data only) asked of `paths` a
## batch at a time, the answers joined in order: the same answer as asking it of all of them at once. In the editor
## each batch runs on a worker thread, as long as takes about a frame's worth of several frames, and the frames go on
## between them; elsewhere it is one call. A coroutine.
static func in_batches(paths: PackedStringArray, work: Callable) -> Array:
	if _frame_source == null:
		return work.call(paths)
	var joined: Array = []
	var at: int = 0
	var batch_files: int = 32
	while at < paths.size():
		if _cancel_check.is_valid() and bool(_cancel_check.call()):
			break
		var upto: int = mini(at + batch_files, paths.size())
		var batch: PackedStringArray = paths.slice(at, upto)
		var started: int = Time.get_ticks_usec()
		var background: GDScript = load(BACKGROUND_PATH)
		# Asked of a few files at a time on the worker, with a look at the stop flag between: the same answer as asking it
		# of the whole batch (that is the contract of `work`), and a quit waits for a few files rather than for a batch.
		joined.append_array(await in_background(func() -> Array:
			var out: Array = []
			var from: int = 0
			while from < batch.size() and not bool(background.get("stopping")):
				out.append_array(work.call(batch.slice(from, from + 8)))
				from += 8
			return out))
		var spent: int = maxi(Time.get_ticks_usec() - started, 1)
		batch_files = clampi(int(float(upto - at) * 60000.0 / float(spent)), 8, 2000)
		at = upto
	return joined


## Whether the texts of the project's scripts and scenes have been read on workers for this audit.
static var _texts_preloaded: bool = false
## A clear of the audit's caches that arrived during the audit and was set aside.
static var _clear_owed: bool = false


## Reads every script, scene and resource text of the project on a few worker threads, once per audit, and holds
## them for `source_of`: a coroutine. Outside a sliced audit it does nothing and each text is read when asked.
static func _preload_texts() -> void:
	if _frame_source == null or _texts_preloaded:
		return
	_texts_preloaded = true
	# A copy: a packed array is shared by reference, and the scripts list is the audit's own.
	var wanted: PackedStringArray = _project_scripts().duplicate()
	wanted.append_array(_list_files_with_extension("tscn"))
	wanted.append_array(_list_files_with_extension("tres"))
	var texts: Dictionary = await load(BACKGROUND_PATH).read_texts(wanted, _frame_source, _cancel_check)
	_last_mark_usec = Time.get_ticks_usec()
	for path: Variant in texts:
		_cache_put(str(path), texts[path])


## Whether a script starts with the compiler's banner. A text already held answers "no" for certain; a "yes" is
## confirmed on the file's own first bytes, as it always was, so a file with a byte-order mark answers as before.
static func _has_banner(script_path: String) -> bool:
	var held: Variant = _cache_get(script_path)
	if held != null and not str(held).begins_with(KnownSheets.SHEET_BANNER):
		return false
	return KnownSheets.has_banner(script_path)


## The index of which scenes load which scripts, built a scene at a time from the texts the audit already holds. A
## coroutine; outside a sliced audit it does nothing and the first question builds it.
static func _build_scene_index() -> void:
	if _frame_source == null:
		return
	var scene_connections: GDScript = load("res://addons/eventforge/importer/scene_connections.gd")
	if scene_connections._scenes_by_script_built:
		return
	# The editor reads this index on a thread of its own soon after its first scan: when that read is under way it is
	# waited for a frame at a time, and when it is done its answer is taken, rather than every scene being read again.
	if ResourceLoader.has_cached(scene_connections.PREP_PATH):
		var prep: GDScript = load(scene_connections.PREP_PATH)
		if prep.pending():
			while prep.running():
				await _frame_source.process_frame
				_last_mark_usec = Time.get_ticks_usec()
				if _cancel_check.is_valid() and bool(_cancel_check.call()):
					return
			var prepared: Variant = prep.take_connections()
			if prepared is Dictionary:
				scene_connections._adopt_prepared(prepared)
				return
	# The pass over every scene touches nothing but what it returns, so it runs on a worker thread.
	var paths: PackedStringArray = scene_connections.scene_paths()
	var index: Dictionary = await in_background(func() -> Dictionary: return scene_connections.index_scenes(paths))
	# Marked built only once the whole index is in: a half-filled one would answer "no scene uses this".
	scene_connections._scenes_by_script = index
	scene_connections._scenes_by_script_built = true


## Builds the project share index (what holds what, and who calls what) a slice at a time, for a section that
## is about to ask it a question it would otherwise build whole inside one frame. A coroutine; outside a
## sliced audit it does nothing, and the question builds the index itself.
static func build_share_index_in_turns() -> void:
	if _frame_source == null:
		return
	var share_index: GDScript = load("res://addons/eventforge/importer/project_share_index.gd")
	share_index.request(false)
	while not share_index.advance(4):
		await breathe()
		if _cancel_check.is_valid() and bool(_cancel_check.call()):
			return


## Opens `paths` as sheets ahead of the checks that are about to ask for them (`sheet_of`), on a worker, while the
## editor keeps drawing: a coroutine (await it). Outside a sliced audit it does nothing and `sheet_of` opens each
## one itself, which is the same answer. Lifting a big script is the longest single thing an audit does, and run
## inline it holds a frame for all of it.
static func prepare_sheets(paths: PackedStringArray) -> void:
	if _frame_source == null or not _run_in_progress:
		return
	var wanted: PackedStringArray = PackedStringArray()
	var seen: Dictionary = {}
	for path: String in paths:
		if path.begins_with("res://") and path.get_extension() == "gd" and not _sheet_cache.has(path) and not seen.has(path):
			seen[path] = true
			wanted.append(path)
	if wanted.is_empty():
		return
	var opened: Dictionary = await load(SHEET_PREFETCH_PATH).open_all(wanted, _frame_source, _cancel_check)
	_last_mark_usec = Time.get_ticks_usec()
	for path: Variant in opened:
		_sheet_cache[str(path)] = opened[path]


## Takes up the listing `prime_listing` made, for the audit `begin()` is opening.
static func _adopt_primed_listing() -> void:
	if _primed.is_empty():
		return
	ProjectFiles.hold(load("res://addons/eventforge/project_listing.gd").new(_primed["listing"] as Array))
	var verdicts: Dictionary = _primed["verdicts"]
	var paths: Array = verdicts.keys()
	paths.sort()
	var sheets: PackedStringArray = PackedStringArray()
	for path: Variant in paths:
		var verdict: int = int(verdicts[path])
		# A header that cannot say is asked of the loader, as the listing always did for every file.
		if verdict == 1 or (verdict == -1 and load(str(path)) is EventSheetResource):
			sheets.append(str(path))
	EventSheetProjectFind.hold_sheets(sheets)
	_primed = {}


## Drops a listing made ahead of an audit that then did not start.
static func drop_primed_listing() -> void:
	_primed = {}


## Lets go of what an audit held for its own length.
## What an audit held that is being let go of a few at a time, as {"held": the table, "keys": its keys, "at": next}.
## Letting go of the sheets of ten thousand scripts at once is a stretch of the main thread of its own, so in the editor
## each table is emptied a few milliseconds a frame (see `_drain_released`); everywhere else it is cleared at once.
static var _dying: Array = []
static var _draining: bool = false
## The tree whose frames the drain waits on: the one the latest sliced audit ran on, null for a plain run.
static var _release_tree: SceneTree = null


static func _let_go(held: Dictionary) -> void:
	if held.is_empty():
		return
	if _release_tree == null:
		held.clear()
		return
	var moved: Dictionary = held.duplicate()
	held.clear()
	_dying.append({"held": moved, "keys": moved.keys(), "at": 0})


## Empties what `_let_go` was handed, a few milliseconds of work and then a frame, until nothing is left. A coroutine
## nobody waits on: it runs on the frames of the tree and ends when the last table is empty.
static func _drain_released() -> void:
	if _draining or _release_tree == null:
		return
	_draining = true
	var tree: SceneTree = _release_tree
	while not _dying.is_empty():
		var entry: Dictionary = _dying[0]
		var held: Dictionary = entry["held"]
		var keys: Array = entry["keys"]
		var at: int = int(entry["at"])
		var started: int = Time.get_ticks_usec()
		while at < keys.size() and Time.get_ticks_usec() - started < 4000:
			held.erase(keys[at])
			at += 1
		entry["at"] = at
		if at >= keys.size():
			_dying.pop_front()
		await tree.process_frame
	_draining = false
	# Nothing is being let go of now, so a plain run after this clears at once, as it always did.
	_release_tree = null


static func _release_listing() -> void:
	ProjectFiles.hold(null)
	# The editor's filesystem hook fired during the audit and was ignored: what it would have dropped is dropped now.
	if _clear_owed:
		_clear_owed = false
		_run_in_progress = false
		clear_project_scripts(true)
		ProjectFiles.clear()
		load("res://addons/eventforge/importer/scene_connections.gd").clear_cache()
	EventSheetProjectFind.release_held_sheets()
	_primed = {}
	_let_go(_reading_cache)
	_let_go(_resource_sheets)
	_let_go(_fresh_sheets)
	_gate_memo.clear()


## Full audit over every sheet in the project. Returns
## {findings: Array[Dictionary{severity, check, path, message}], errors, warnings, infos}.
static func run(options: Dictionary = {}) -> Dictionary:
	# A sliced audit may be under way (the window's), and everything an audit holds is shared: this run would
	# begin by clearing what that one has read and end by clearing it again, and every check that yields would
	# hand back at its first wait with its work half done. So the audit under way is abandoned - its workers are
	# stopped and joined, it is told it was interrupted, and it winds down at its next look without doing more -
	# and this run is the whole audit it has always been. The window's audit then starts again (see `run_sliced`).
	var under_way: bool = _frame_source != null
	var held_source: SceneTree = _frame_source
	var held_cancel: Callable = _cancel_check
	var held_release_tree: SceneTree = _release_tree
	_release_tree = null
	if under_way:
		_interrupts += 1
		stop_workers()
		_frame_source = null
		_cancel_check = Callable()
	var session: Dictionary = begin(options)
	while step(session):
		pass
	var report: Dictionary = finish(session)
	_release_tree = held_release_tree
	if under_way:
		_frame_source = held_source
		_cancel_check = held_cancel
	return report


## How many times a synchronous `run()` has taken over from a sliced audit under way, and which sliced audit is the
## latest to have started: the first is how an abandoned audit knows it was, the second keeps it from resetting
## what a newer one now holds.
static var _interrupts: int = 0
static var _sliced_token: int = 0


## Stops and joins every worker thread the Doctor has running: for the editor quitting (a thread still running when
## the process ends is a crash on some platforms) and for a synchronous audit taking over from the window's. Called
## on the main thread; each worker leaves at its next file or the end of the piece it is in. Loads nothing that has
## not been loaded already.
static func stop_workers() -> void:
	for path: String in [BACKGROUND_PATH, SHEET_PREFETCH_PATH]:
		if ResourceLoader.has_cached(path):
			(load(path) as GDScript).call("stop_all")


## The same audit in pieces, for a caller that must not hold the editor still: `begin()` opens it,
## each `step(session)` runs one check and answers whether any are left, `run_sliced` hands the same
## steps to a running editor a frame at a time, `finish()` closes it and returns what `run()` returns.
## `session["current"]` names the step in hand and `progress_of` says how far it is.
##
## `options` says which scripts are read as sheets. By default EVERY script is: the command line and the
## tests are run unattended and have always done that. `{"known_only": true}` reads only the known
## sheets (see known_sheets.gd) row by row and gives every other script just the checks that make sense
## for any script, which is what the editor wants on a project of thousands of scripts; `open_paths` and
## `recent_paths` tell it what the editor has open and what it lists as recent, and `{"every_script":
## true}` is the editor's door that reads the others as sheets too.
static func begin(options: Dictionary = {}) -> Dictionary:
	var findings: Array[Dictionary] = []
	var steps: Array = []
	# One listing of the project's scripts serves the whole audit; dropping it here is what makes an
	# audit see files that appeared since the last one.
	clear_project_scripts(true)
	_texts_preloaded = false
	_adopt_primed_listing()
	# And the answers DERIVED from the project's scenes: the collision layer census, the members of a
	# group, and which collidables a script sits on. The parse under them refreshes by file stamp, so
	# holding the derived answers over it is the inversion that has bitten this plugin before - an
	# audit run after a mask was fixed in the Inspector would report the numbers from before it.
	# Outside the editor there is no filesystem signal to drop them, and the audit is exactly the
	# thing that runs there.
	EventSheetSceneCollisionFacts.clear_cache()
	_run_in_progress = true
	# Where this audit's time goes is one number: how many scripts it opens as sheets. Read here and
	# again at the end so the report can say whether every one of them was opened ONCE - see the
	# `sheets_opened` / `importer_calls` pair below.
	var importer_calls_before: int = EventSheetGDScriptImporter.external_imports
	# Templates are blueprints: no generated output, no scene, no live vocabulary -
	# auditing them would only manufacture noise.
	#
	# THIS LIST IS NOT NARROWED BY THE PROJECT'S SKIPPED FOLDERS, and that is deliberate. The skip
	# list governs the audit's OWN file walk (`_walk_files`); this is a different walk and a shared
	# one - it is what Find in Project and Replace in Project read, and a Doctor setting must not
	# quietly narrow a search window. It is also `.tres`-only, so it is neither where the audit's
	# time goes (that is the scripts opened as sheets) nor a corpus that grows: a `.tres` sheet is
	# something a person sat down and authored, never build output. And what it carries is an
	# ERROR-tier contract - a committed generated script that no longer matches what its sheet
	# compiles to - so of the two ways to be wrong here, auditing a folder the reader called
	# uninteresting is the better one. Losing the one check that catches a stale committed output,
	# silently, because the sheet happened to live in a declared folder, is the worse one.
	var tres_paths: PackedStringArray = EventSheetTemplates.non_template_sheets(EventSheetProjectFind.list_project_sheets())
	# The sheet checks read the project's `.gd` sheets as well: `.gd` is the default sheet format, and a
	# check handed only the `.tres` list said nothing at all about a project of scripts. The few checks
	# that cannot apply to a script skip it themselves, and one note below says which and why.
	# Which of the scripts ARE sheets: every one by default, and with `known_only` the ones the plugin has
	# reason to call sheets (the compiler's banner, an open tab, a recorded save from the sheet editor).
	# It is a step of its own, taken a handful of files at a time, because a project can hold thousands of
	# plain scripts and the editor must keep drawing while it looks.
	var candidates: PackedStringArray = GdSheets.own_scripts()
	var known_only: bool = bool(options.get("known_only", false)) and not bool(options.get("every_script", false))
	var context: Dictionary = {"sheet_paths": tres_paths}
	steps.append(["which_scripts_are_sheets", func() -> void:
		# In an editor the files are read by a few workers first, so the banner of each script is found in the text
		# already held and not by opening ten thousand files here.
		await _preload_texts()
		var script_sheets: PackedStringArray = candidates
		if known_only:
			script_sheets = await _known_among_sliced(candidates, options)
		context["sheet_paths"] = tres_paths + script_sheets
		_audited_sheets = {}
		for script_path: String in script_sheets:
			_audited_sheets[script_path] = true
		var coverage: Dictionary = GdSheets.coverage_finding(tres_paths.size(), script_sheets.size(), candidates.size() - script_sheets.size())
		if not coverage.is_empty():
			findings.insert(0, coverage)])
	# The texts the checks below ask for, read a few at a time: most checks begin by asking for the same
	# files, and reading them here (held for the audit, see `source_of`) keeps each of those checks short.
	steps.append(["read_scripts", func() -> void:
		# In an editor the files are read by a few workers while the frames go on; every one is then held and the
		# loop below only finds it there. Without a frame source (the command line, a test) it reads each itself.
		await _preload_texts()
		if _frame_source != null and _cancel_check.is_valid() and bool(_cancel_check.call()):
			return
		var count: int = 0
		for script_path: String in _project_scripts():
			source_of(script_path)
			count += 1
			await breathe_every(count)])
	# The sheets the checks below read rows of, opened on a worker (see `prepare_sheets`).
	steps.append(["open_sheets", func() -> void:
		await prepare_resource_sheets(context["sheet_paths"])
		await prepare_sheets(context["sheet_paths"])])
	# Which scene runs which script, built a scene at a time: a good many sections ask it and the first to would build
	# it in one go.
	steps.append(["scene_index", func() -> void: await _build_scene_index()])
	steps.append(["generated_outputs", func() -> void: await check_generated_outputs_in_turns(context["sheet_paths"], findings)])
	steps.append(["debug_residue", func() -> void: await check_debug_residue_in_turns(context["sheet_paths"], findings)])
	steps.append(["autoload_registration", func() -> void: check_autoload_registration(context["sheet_paths"], findings)])
	steps.append(["scene_attachment", func() -> void: await check_scene_attachment(context["sheet_paths"], findings)])
	steps.append(["unused_variables", func() -> void: check_unused_variables(context["sheet_paths"], findings)])
	steps.append(["duplicated_globals", func() -> void: check_duplicated_globals(context["sheet_paths"], findings)])
	steps.append(["fanout_god_sheets", func() -> void: check_fanout_god_sheets(context["sheet_paths"], findings)])
	steps.append(["fragile_node_paths", func() -> void: check_fragile_node_paths(context["sheet_paths"], findings)])
	steps.append(["unbounded_loops", func() -> void: check_unbounded_loops(context["sheet_paths"], findings)])
	steps.append(["every_tick_setup", func() -> void: check_every_tick_setup(context["sheet_paths"], findings)])
	steps.append(["coroutine_in_per_frame_trigger", func() -> void: check_coroutine_in_per_frame_trigger(context["sheet_paths"], findings)])
	steps.append(["unused_packs", func() -> void: check_unused_packs(context["sheet_paths"], findings)])
	steps.append(["pack_dependencies", func() -> void: check_pack_dependencies(context["sheet_paths"], findings)])
	steps.append(["pack_updates", func() -> void: await load("res://addons/eventforge/pack_updates_doctor.gd").check(context["sheet_paths"], findings)])
	steps.append(["rotated_gravity_pathfinding", func() -> void: check_rotated_gravity_pathfinding(findings)])
	steps.append(["param_type_mismatches", func() -> void: check_param_type_mismatches(context["sheet_paths"], findings)])
	steps.append(["shadowed_variables", func() -> void: check_shadowed_variables(context["sheet_paths"], findings)])
	steps.append(["variable_notes", func() -> void: check_variable_notes(context["sheet_paths"], findings)])
	steps.append(["region_fences", func() -> void: check_region_fences(context["sheet_paths"], findings)])
	steps.append(["untranslated_project", func() -> void: await check_untranslated_project_in_turns(context["sheet_paths"], findings)])
	steps.append(["unmarked_player_text", func() -> void: check_unmarked_player_text(context["sheet_paths"], findings)])
	steps.append(["stale_translated_labels", func() -> void: check_stale_translated_labels(context["sheet_paths"], findings)])
	# Required fields read every sheet in BOTH formats: a `.gd` sheet is its own output and is the
	# default format, so the `.tres`-only list above would skip most real projects.
	steps.append(["required_fields", func() -> void: await check_required_fields(EventSheetTemplates.non_template_sheets(EventSheetProjectFind.list_all_project_sheets()), findings)])
	steps.append(["missing_save_support", func() -> void: check_missing_save_support(context["sheet_paths"], findings)])
	steps.append(["save_key_symmetry", func() -> void: await check_save_key_symmetry_in_turns(context["sheet_paths"], findings)])
	steps.append(["editor_tool_undo", func() -> void: check_editor_tool_undo(context["sheet_paths"], findings)])
	steps.append(["sheet_edit_funnel", func() -> void: check_sheet_edit_funnel(findings)])
	steps.append(["editor_tool_safety", func() -> void: check_editor_tool_safety(context["sheet_paths"], findings)])
	steps.append(["background_thread_safety", func() -> void: await check_background_thread_safety_in_turns(context["sheet_paths"], findings)])
	steps.append(["unknown_input_actions", func() -> void: await check_unknown_input_actions_in_turns(findings)])
	steps.append(["unsaved_rebindings", func() -> void: await check_unsaved_rebindings_in_turns(context["sheet_paths"], findings)])
	steps.append(["settings_global", func() -> void: check_settings_global(context["sheet_paths"], findings)])
	steps.append(["caption_less_sounds", func() -> void: check_caption_less_sounds(context["sheet_paths"], findings)])
	steps.append(["orphaned_provider_calls", func() -> void: check_orphaned_provider_calls(context["sheet_paths"], findings)])
	steps.append(["sheet_signal_declarations", func() -> void: check_sheet_signal_declarations(context["sheet_paths"], findings)])
	steps.append(["pattern_smells", func() -> void: check_pattern_smells(context["sheet_paths"], findings)])
	steps.append(["unresolved_conflicts", func() -> void: await in_background(func() -> void: check_unresolved_conflicts(findings))])
	# What a merge leaves behind once the markers are gone: two rows that mint the same baked local
	# in one scope. Beside the conflict sweep because it is the same event seen a step later.
	steps.append(["duplicate_local_tokens", func() -> void: await in_background(func() -> void: check_duplicate_local_tokens(findings))])
	# And the setting that makes such merges routine instead of rare. A note, and the last word on it
	# is a line the reader commits themselves.
	steps.append(["sheet_line_endings", func() -> void: check_sheet_line_endings(findings)])
	steps.append(["shared_sheet_includes", func() -> void: await in_background(func() -> void: check_shared_sheet_includes(findings))])
	steps.append(["blocking_waits", func() -> void: await in_background(func() -> void: check_blocking_waits(context["sheet_paths"], findings))])
	steps.append(["hierarchy_footguns", func() -> void: await check_hierarchy_footguns(context["sheet_paths"], findings)])
	steps.append(["vocabulary_doc", func() -> void: check_vocabulary_doc(findings)])
	steps.append(["pack_reading", func() -> void: check_pack_reading(findings)])
	steps.append(["pack_spellings", func() -> void: check_pack_spellings(findings)])
	steps.append(["old_disabled_packs_setting", func() -> void: check_old_disabled_packs_setting(findings)])
	steps.append(["threaded_shader_import", func() -> void: check_threaded_shader_import(findings)])
	steps.append(["family_group_agreement", func() -> void: await check_family_group_agreement(findings)])
	steps.append(["imported_rows", func() -> void: await check_imported_rows_in_turns(context["sheet_paths"], findings)])
	steps.append(["task_notes", func() -> void: await check_task_notes(findings)])
	steps.append(["menu_ids", func() -> void: await check_menu_ids_in_turns(findings)])
	steps.append(["game_modes", func() -> void: await check_game_modes(findings)])
	steps.append(["object_states", func() -> void: await check_object_states(findings)])
	steps.append(["animation_method_tracks", func() -> void: await in_background(func() -> void: check_animation_method_tracks(findings))])
	steps.append(["plugin_reading_health", func() -> void: check_plugin_reading_health(findings)])
	steps.append(["facing_follows", func() -> void: await in_background(func() -> void: check_facing_follows(context["sheet_paths"], findings))])
	steps.append(["skill_trees", func() -> void: check_skill_trees(findings)])
	steps.append(["raw_error_notes", func() -> void: check_raw_error_notes(context["sheet_paths"], findings)])
	# The tidiness sweep: what is declared but dead, said twice, or typed three times. Advisory
	# notes only, and last of the built-ins so the established report never reorders.
	steps.append(["tidiness", func() -> void: EventSheetDoctorTidiness.check_tidiness(tres_paths, findings)])
	# Declarations nobody reaches (dead enum values, signals nothing hears) - driven by the
	# project's generated scripts, not by sheet_paths. After the tidiness sweep for the same
	# reason the sweep runs last: new notes append, the established report never reorders.
	steps.append(["declaration_reach", func() -> void: await EventSheetDoctorTidiness.check_declaration_reach(findings)])
	# The Multiplayer and Lighting sections ship as EXTENSION checks, registered through the
	# same public seam a pack uses, so "a pack adds its own networking scripts to that section" is the
	# shipped path rather than a special case. Registering here is what puts them in all four runners.
	steps.append(["EventSheetMultiplayerDoctor", func() -> void: EventSheetMultiplayerDoctor.ensure_registered()])
	steps.append(["EventSheetLightingDoctor", func() -> void: EventSheetLightingDoctor.ensure_registered()])
	steps.append(["EventSheetEffectsDoctor", func() -> void: EventSheetEffectsDoctor.ensure_registered()])
	steps.append(["EventSheetInteropDoctor", func() -> void: EventSheetInteropDoctor.ensure_registered()])
	steps.append(["EventSheetPerformanceDoctor", func() -> void: EventSheetPerformanceDoctor.ensure_registered()])
	steps.append(["EventSheetOptionsDoctor", func() -> void: EventSheetOptionsDoctor.ensure_registered()])
	steps.append(["EventSheetSelfDocDoctor", func() -> void: EventSheetSelfDocDoctor.ensure_registered()])
	# The Spawning section: the four ways putting a node into the world and taking it out again go
	# wrong at run time while the editor says nothing. Same seam, same reason.
	steps.append(["EventSheetSpawningDoctor", func() -> void: EventSheetSpawningDoctor.ensure_registered()])
	# The Mistake checks section: the lines that cannot run or do not do what they say (a node of the
	# wrong type, a path or group that is not there, a signal sent the wrong number of values, a While
	# that cannot end, a local hiding a variable, a division by a literal zero). Same seam, same reason.
	steps.append(["EventSheetMistakeChecksDoctor", func() -> void: EventSheetMistakeChecksDoctor.ensure_registered()])
	# The Collision Layers section: a row about a layer number the project no longer names. Same
	# seam, same reason - a pack shipping collision verbs of its own lands in this section too.
	steps.append(["EventSheetCollisionLayerDoctor", func() -> void: EventSheetCollisionLayerDoctor.ensure_registered()])
	# The Collisions section beside it: a trigger that is correct and can never fire, because the
	# mask, the monitoring switch or the missing shape is in the `.tscn` and the row is in the `.gd`.
	# It is the ONLY place those words appear - the sheet itself stays quiet - so it rides the same
	# seam and shows up in all four runners.
	steps.append(["EventSheetCollisionsDoctor", func() -> void: EventSheetCollisionsDoctor.ensure_registered()])
	# The Docs section: whether the guides still describe the packs they are about. It rides the same
	# seam for the same reason - a studio's own pack guide is audited exactly like a shipped one - and
	# it asks EventSheetDocCoverage, which is also what the help-bundle builder asks, so the page and
	# the build output can never say different things about the same guide.
	steps.append(["EventSheetDocsDoctor", func() -> void: EventSheetDocsDoctor.ensure_registered()])
	# The Migration section: the rows in this project holding a verb the installed vocabulary no
	# longer has. Same seam, same reason - and the ONLY place those words appear, because the sheet
	# itself stays quiet and puts such a row into the amber state and nothing else.
	steps.append(["EventSheetMigrationDoctor", func() -> void: EventSheetMigrationDoctor.ensure_registered()])
	# The Renames section: the rows left pointing at a name that went out of its own file while this
	# session was watching. Same seam, same reason, and the same quiet sheet behind it. It answers
	# only for saves it saw, so a headless run reports its summary and no findings - which is the
	# honest answer to a question whose evidence is a file changing under a running editor.
	steps.append(["EventSheetRenameDoctor", func() -> void: EventSheetRenameDoctor.ensure_registered()])
	# Ship It rides the same seam: whether the game can leave the building is a question about the
	# PROJECT rather than about any one sheet, so it is registered rather than wired in beside the
	# sheet checks, and a studio's own release rule joins it the same way.
	steps.append(["EventSheetShipItDoctor", func() -> void: EventSheetShipItDoctor.ensure_registered()])
	# The Files section: the three path mistakes that run perfectly here and behave differently on
	# the machine the game is sent to - a write aimed at res://, a folder that exists on one
	# computer, and a read of a file the first run has not written yet. Same seam, same reason.
	steps.append(["EventSheetFilesDoctor", func() -> void: EventSheetFilesDoctor.ensure_registered()])
	# The Reading section: the project's stays-code lines, grouped by the shape they share. The one
	# page here that reports nothing wrong - it is a ledger of where curation has not reached yet,
	# and it takes its head percentage through the same shared reader the head bar's chip and the
	# corpus pins use, so the three can never quote different numbers for the same bytes.
	steps.append(["EventSheetReadingDoctor", func() -> void: EventSheetReadingDoctor.ensure_registered()])
	# The Tool edits section: the tools in this project that change the scene somebody has open, and
	# whether they do it as a step the editor can take back. Same seam, same reason - and a corpus
	# narrowed to tools that reach for the edited scene, so an ordinary @tool node script never
	# appears in it.
	steps.append(["EventSheetToolEditsDoctor", func() -> void: EventSheetToolEditsDoctor.ensure_registered()])
	# The Tilemap section: a tile question asked under a custom data layer name no tileset in this
	# project declares, and a terrain painted into a set the tilesets do not have. Both run today and
	# do nothing, which is why they are a report rather than an error. Same seam, same reason, and
	# the same quiet sheet behind it - the row itself only ever goes amber.
	steps.append(["EventSheetTilemapDoctor", func() -> void: EventSheetTilemapDoctor.ensure_registered()])
	# The Save Memory section: a per-save memory row in a project that registers no SaveSystem
	# autoload, where it quietly answers per COMPUTER instead. A note rather than a warning - the
	# fallback is documented behaviour a single-save game may have chosen - and the sheet says it
	# the way the sheet says everything: amber on the row, words in the inbox and the strip.
	steps.append(["EventSheetSaveMemoryDoctor", func() -> void: EventSheetSaveMemoryDoctor.ensure_registered()])
	# The Class Name Clashes section: a script of the reader's whose class_name is one the plugin or
	# a shipped behaviour already uses. Same seam, registered by path so it adds no class name of its own.
	steps.append(["class_name_clash_doctor", func() -> void: load("res://addons/eventforge/class_name_clash_doctor.gd").ensure_registered()])
	# The Renamed Classes section: a script of the reader's that still names one of the nine plugin
	# classes that took the EventSheet prefix. Same seam, registered by path for the same reason.
	steps.append(["renamed_classes_doctor", func() -> void: load("res://addons/eventforge/renamed_classes_doctor.gd").ensure_registered()])
	# The Script Rows section: a line of a script's own `##` words that reads as nothing - a word one
	# letter off, a parameter key nothing reads, a plain comment between the words and their function.
	# Same seam, registered by path so it adds no class name of its own.
	steps.append(["script_rows_doctor", func() -> void: load("res://addons/eventforge/script_rows_doctor.gd").ensure_registered()])
	# The Older Spellings note: a script that still writes lines the editor writes differently today, and the
	# door that tidies them. Same seam, registered by path so it adds no class name of its own.
	steps.append(["older_spellings_doctor", func() -> void: load("res://addons/eventforge/older_spellings_doctor.gd").ensure_registered()])
	# The Scene Slot note: an exported scene slot that is empty in a scene whose script spawns from it. Same
	# seam, registered by path.
	# The Packed Lists note: an exported packed list that starts as a bare [] (the editor opens it empty), and the
	# door that writes the constructor. Same seam, registered by path.
	steps.append(["packed_list_doctor", func() -> void: load("res://addons/eventforge/packed_list_doctor.gd").ensure_registered()])
	steps.append(["scene_slot_doctor", func() -> void: load("res://addons/eventforge/scene_slot_doctor.gd").ensure_registered()])
	# The Damage section: a row dealing a kind of damage no DamageTypeSet in this project names, and
	# a node guarding against a kind nothing deals. Both are a mistyped word rather than a broken line,
	# which is why neither is an error and both stay quiet on a project that has written no set down.
	steps.append(["EventSheetDamageDoctor", func() -> void: EventSheetDamageDoctor.ensure_registered()])
	# The Streaming section: a hole in a folder of chunk scenes, and a chunk carrying a camera.
	# Both are facts about FILES rather than about rows, both behave perfectly while a chunk is the
	# scene being edited and only go wrong once it is one tile of a streamed world. Same seam, same
	# reason - a project streaming with a loader of its own is audited in exactly the same section.
	steps.append(["EventSheetStreamingDoctor", func() -> void: EventSheetStreamingDoctor.ensure_registered()])
	# The Animation section: a blend tree travelled to a state its own tree does not declare, and a
	# vector written into a blend space that is a line. Both are magic strings the engine accepts in
	# silence, which is why neither is an error and both stay quiet on a script no scene can be
	# paired with. Same seam, same reason.
	steps.append(["EventSheetAnimationDoctor", func() -> void: EventSheetAnimationDoctor.ensure_registered()])
	# The Juice Players section: a row that names a juice card by a label no Juice Player in its scene
	# has. A renamed card leaves the row compiling and running and doing nothing, which is exactly
	# the shape of mistake that never surfaces on its own. Quiet on a sheet no scene runs and on a
	# scene with no player in it - without a list to hold the row up against there is no evidence.
	steps.append(["EventSheetFeedbackDoctor", func() -> void: EventSheetFeedbackDoctor.ensure_registered()])
	# The Moment files section: old moment files that can become Juice lists, with the fix that does them all
	# at once as one undo step. A note, never a warning - an old file plays as it always did.
	steps.append(["EventSheetMomentFilesDoctor", func() -> void: EventSheetMomentFilesDoctor.ensure_registered()])
	steps.append(["EventSheetTableFilesDoctor", func() -> void: EventSheetTableFilesDoctor.ensure_registered()])
	# The Behaviour hosts section: a behaviour sitting under a node of the wrong type, read from the
	# scene files as text. The behaviour only logs one line at run time and does nothing, so the
	# report says it before the game runs. Same seam, same reason.
	steps.append(["EventSheetBehaviourHostDoctor", func() -> void: EventSheetBehaviourHostDoctor.ensure_registered()])
	# The Runtime scripts section: a script calling one of the loose runtime scripts (free spot,
	# retire, bus mix...) the project does not hold, with the door that copies it in.
	steps.append(["EventSheetRuntimeHelperDoctor", func() -> void: EventSheetRuntimeHelperDoctor.ensure_registered()])
	# The Compiler section: the warnings the compiler returned the last time a sheet was written in this
	# editor. They were only ever read by the MCP server; here they are in the inbox with the file in
	# front, beside the amber the same sentence puts on the event it belongs to.
	steps.append(["EventSheetCompilerWarningsDoctor", func() -> void: EventSheetCompilerWarningsDoctor.ensure_registered()])
	# The Shapes section: a row that marches a shape's dashes on a shape whose Dashed box is off.
	# Scroll Dashes moves a pattern along and does not make one, so the offset climbs and the line
	# sits still with nothing anywhere reporting it. Whether a shape is dashed is an Inspector fact,
	# so the check stays quiet unless it can find the node in a scene and read the box for itself.
	steps.append(["EventSheetShapesDoctor", func() -> void: EventSheetShapesDoctor.ensure_registered()])
	# Extension checks (packs and plugins, via EventSheets.register_doctor_check) run
	# after the built-ins so their findings never reorder the established report. They are listed
	# only once every section above has registered its own, so this one step adds a step per check.
	steps.append(["extension_checks", func() -> void:
		for entry: Dictionary in _extension_checks:
			var extension_check: Callable = entry.get("run") as Callable
			if extension_check.is_valid():
				steps.append([str(entry.get("id", "extension")), func() -> void: await extension_check.call(tres_paths, findings)])])
	return {
		"findings": findings,
		"steps": steps,
		"context": context,
		"index": 0,
		"current": "",
		"importer_calls_before": importer_calls_before,
		"timings": {},
	}


## Runs the next step of an audit opened by `begin()` and says whether more are left. A step is run
## whole: this is the way the command line, the tests and the MCP tool read the audit.
static func step(session: Dictionary) -> bool:
	var steps: Array = session["steps"]
	if int(session["index"]) >= steps.size():
		return false
	var entry: Array = steps[int(session["index"])]
	session["current"] = str(entry[0])
	var started: int = Time.get_ticks_usec()
	(entry[1] as Callable).call()
	var timings: Dictionary = session["timings"]
	timings[entry[0]] = int(timings.get(entry[0], 0)) + Time.get_ticks_usec() - started
	session["index"] = int(session["index"]) + 1
	return int(session["index"]) < steps.size()


## The same audit given to the editor a little at a time: a coroutine (await it) that works for about
## `SLICE_USEC`, then waits for the next frame of `tree` so the editor keeps drawing, until every step
## is done or `cancelled` (a Callable answering a bool) says stop. `on_progress` (a Callable taking the
## session) is called after each step with `session["findings"]` as far as it has got. It returns the
## report, or an empty Dictionary when it was cancelled. A check yields in the middle of its own loop
## through `breathe`, so a section that walks every script of a big project does not hold a frame.
static func run_sliced(session: Dictionary, tree: SceneTree, cancelled: Callable, on_progress: Callable) -> Dictionary:
	_sliced_token += 1
	var token: int = _sliced_token
	var interrupts: int = _interrupts
	_release_tree = tree
	# The scripts the long checks reach for first are compiled on the engine's own loader threads while the window is
	# still saying it is getting ready, instead of in the frame the first check that names them is in.
	for warm_path: String in _WARM_SCRIPTS:
		ResourceLoader.load_threaded_request(warm_path)
	_frame_source = tree
	# The one "stop now" question every wait inside a check asks: the caller's, or that a synchronous audit took over.
	_cancel_check = func() -> bool:
		return _interrupts != interrupts or (cancelled.is_valid() and bool(cancelled.call()))
	_spent_slice = true
	_share_locks(true)
	load(BACKGROUND_PATH).set("stopping", false)
	var steps: Array = session["steps"]
	while int(session["index"]) < steps.size():
		if _interrupts != interrupts:
			return _wound_down(token, true)
		if cancelled.is_valid() and bool(cancelled.call()):
			return _wound_down(token, false)
		var entry: Array = steps[int(session["index"])]
		session["current"] = str(entry[0])
		current_step = str(entry[0])
		var started: int = Time.get_ticks_usec()
		_last_mark_usec = started
		await (entry[1] as Callable).call()
		if trace_slow and _last_mark_usec > 0 and Time.get_ticks_usec() - _last_mark_usec > 50000:
			slow_segments.append({"step": current_step, "ms": (Time.get_ticks_usec() - _last_mark_usec) / 1000.0, "where": "end of step"})
		if _interrupts != interrupts:
			return _wound_down(token, true)
		var timings: Dictionary = session["timings"]
		timings[entry[0]] = int(timings.get(entry[0], 0)) + Time.get_ticks_usec() - started
		session["index"] = int(session["index"]) + 1
		if on_progress.is_valid():
			on_progress.call(session)
		var wait: Variant = breathe()
		if wait != null:
			await wait
	_frame_source = null
	_cancel_check = Callable()
	current_step = ""
	_share_locks(false)
	var report: Dictionary = finish(session)
	_drain_released()
	return report


## What a sliced audit that is stopping leaves behind, and what it answers: nothing, or `{"interrupted": true}` when a
## synchronous audit took over and the caller should ask again. A newer sliced audit's state is not this one's to reset.
static func _wound_down(token: int, interrupted: bool) -> Dictionary:
	if token == _sliced_token:
		_frame_source = null
		_cancel_check = Callable()
		current_step = ""
		_share_locks(false)
		if not interrupted:
			_run_in_progress = false
			_audited_sheets = {}
			_release_listing()
			_cache_clear()
			_let_go(_sheet_cache)
			_let_go(_margin_cache)
			_drain_released()
	return {"interrupted": true} if interrupted else {}


## Called inside a long loop of a check: `await EventSheetProjectDoctor.breathe()`. Outside a sliced
## audit it answers null and the await goes straight on. Inside one it answers null while the slice has
## time left and, once the slice is spent, the signal of the next frame, so the loop resumes there.
static func breathe() -> Variant:
	breathe_calls += 1
	if _frame_source == null:
		return null
	var now: int = Time.get_ticks_usec()
	if trace_slow:
		_note_segment(now)
	if _spent_slice:
		# The first look after a frame began: a fresh slice starts now.
		_spent_slice = false
		_slice_end_usec = now + SLICE_USEC
		return null
	if now < _slice_end_usec:
		return null
	_spent_slice = true
	_last_mark_usec = 0
	return _frame_source.process_frame


## Runs finders over a corpus a few files at a time. Each finder is a Callable taking {path: text} and
## answering findings, and must judge each file on its own text (as the section's `report` does); the
## answer is what running them one after the other over the whole corpus gives - finder by finder, in
## path order - so slicing never reorders a report. The place to yield between the slices.
static func sliced_findings(sources: Dictionary, finders: Array) -> Array[Dictionary]:
	var answers: Array = []
	for _finder: Variant in finders:
		answers.append([] as Array[Dictionary])
	var keys: Array = sources.keys()
	keys.sort()
	var at: int = 0
	# A slice is twelve files to begin with and then as many as take about a slice's worth of time: twelve small
	# scripts are nothing and twelve very large ones are most of a second, and the answer does not depend on where
	# the slices fall (each finder judges each file on its own text).
	var slice_files: int = 12
	# In the editor a slice runs on a worker thread, so it can be a good deal longer than a frame's share.
	var slice_target_usec: int = 60000 if _frame_source != null else SLICE_USEC / 2
	while at < keys.size():
		if _frame_source != null and _cancel_check.is_valid() and bool(_cancel_check.call()):
			break
		var slice: Dictionary = {}
		var upto: int = mini(at + slice_files, keys.size())
		for index: int in range(at, upto):
			slice[keys[index]] = sources[keys[index]]
		var started: int = Time.get_ticks_usec()
		if _frame_source != null:
			var background: GDScript = load(BACKGROUND_PATH)
			# A few files at a time with a look at the stop flag between, so a quit waits for a file and not for the slice:
			# each finder judges each file on its own text, so the answers joined are the answers over the whole slice.
			var worked: Array = await in_background(func() -> Array:
				var parts: Array = []
				for finder: Callable in finders:
					parts.append([] as Array[Dictionary])
				var slice_keys: Array = slice.keys()
				var from: int = 0
				while from < slice_keys.size() and not bool(background.get("stopping")):
					var piece: Dictionary = {}
					for key_index: int in range(from, mini(from + 4, slice_keys.size())):
						piece[slice_keys[key_index]] = slice[slice_keys[key_index]]
					for number: int in range(finders.size()):
						(parts[number] as Array).append_array((finders[number] as Callable).call(piece))
					from += 4
				return parts)
			for number: int in range(finders.size()):
				(answers[number] as Array).append_array(worked[number])
		else:
			for number: int in range(finders.size()):
				(answers[number] as Array).append_array((finders[number] as Callable).call(slice))
		var spent: int = maxi(Time.get_ticks_usec() - started, 1)
		slice_files = clampi(int(float(upto - at) * float(slice_target_usec) / float(spent)), 1, 400 if _frame_source != null else 48)
		at = upto
		await breathe()
	var all: Array[Dictionary] = []
	for answer: Variant in answers:
		all.append_array(answer)
	return all


## Lets a helper report main-thread work of its own that no offer of a frame brackets, when an audit is being traced.
static func note_main_work(what: String, usec: int) -> void:
	if trace_slow and usec > 50000:
		slow_segments.append({"step": current_step, "ms": usec / 1000.0, "where": what})


static func _note_segment(now: int) -> void:
	if _last_mark_usec > 0:
		var stack: Array = get_stack()
		var where: String = ""
		var site: String = ""
		for depth: int in range(1, mini(5, stack.size())):
			var frame: Dictionary = stack[depth]
			var at: String = "%s:%d" % [str(frame.get("source", "")).get_file(), int(frame.get("line", 0))]
			if depth < 4:
				where += at + " "
			# The place a stretch ended at is the first caller that is not the offer of a frame itself.
			if site.is_empty() and not ["breathe", "breathe_every", "_note_segment"].has(str(frame.get("function", ""))):
				site = at
		# Every stretch is added to the place it ended at, so a measurer can see where an audit's main-thread time sat.
		var key: String = "%s %s" % [current_step, site]
		trace_sites[key] = int(trace_sites.get(key, 0)) + now - _last_mark_usec
		if now - _last_mark_usec > 50000:
			slow_segments.append({"step": current_step, "ms": (now - _last_mark_usec) / 1000.0, "where": where})
	_last_mark_usec = now


## `breathe()` for a loop that counts its turns. It used to look at the clock only every 16th turn, which a loop of
## small files never notices and a loop of big ones (a turn of ten milliseconds, sixteen of them between looks)
## answers a long way too late; a clock read is a few tens of nanoseconds, so it looks every turn.
static func breathe_every(_turn: int) -> Variant:
	return breathe()


## How many steps are listed and how many are done: what a progress line says.
static func progress_of(session: Dictionary) -> Vector2i:
	return Vector2i(int(session["index"]), (session["steps"] as Array).size())


## Closes an audit: the report in the shape `run()` has always returned.
static func finish(session: Dictionary) -> Dictionary:
	var findings: Array[Dictionary] = session["findings"]
	var importer_calls_before: int = int(session["importer_calls_before"])
	# The report is complete, so the texts the checks shared are dead weight - a dock that ran the
	# audit once should not carry the project's source for the rest of the session.
	_run_in_progress = false
	_release_listing()
	# Counted BEFORE the caches are dropped, because the cache IS the count: one entry per distinct
	# script this audit opened as a sheet, null results included. Against it, how many times the
	# importer was actually asked. Equal means every script was opened once, which is the whole of
	# this audit's performance story; a difference is a section that went round the sharing. The
	# suite pins them as equal, and that pin costs no wall clock and so cannot flap on a slow runner.
	var sheets_opened: int = _sheet_cache.size()
	last_timings = (session["timings"] as Dictionary).duplicate()
	var importer_calls: int = EventSheetGDScriptImporter.external_imports - importer_calls_before
	_audited_sheets = {}
	_cache_clear()
	_let_go(_sheet_cache)
	_let_go(_margin_cache)
	var counts: Dictionary = {"error": 0, "warning": 0, "info": 0}
	for finding: Dictionary in findings:
		var severity: String = str(finding.get("severity"))
		counts[severity] = int(counts.get(severity, 0)) + 1
	return {
		"findings": findings,
		"errors": int(counts["error"]),
		"warnings": int(counts["warning"]),
		"infos": int(counts["info"]),
		# Additive and diagnostic: the four keys above are what every runner reads, and these two are
		# for the suite's cost pins. Nothing decides anything by them.
		"sheets_opened": sheets_opened,
		"importer_calls": importer_calls,
	}


## The script a sheet is expected to pair with - the compiler's own resolution
## (existing <name>_generated.gd, else the pack builder's header-verified sibling
## <name>.gd, else the <name>_generated.gd a save WOULD create), so the doctor,
## compile-on-save and the export-integrity pass can never disagree about pairing.
static func output_path_for(sheet_path: String) -> String:
	# A code-backed (.gd) sheet IS its own output - editing + saving recompiles it in place, no companion.
	if sheet_path.get_extension().to_lower() == "gd":
		return sheet_path
	var sheet: EventSheetResource = load(sheet_path) as EventSheetResource
	if sheet == null:
		return sheet_path.get_basename() + "_generated.gd"
	return EventSheetCompiler._resolve_output_path(sheet, "")


## Every committed output must be exactly what its sheet compiles to today - the same
## byte-identity contract pack goldens pin, generalized to every sheet in the project.
static func check_generated_outputs(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		_check_generated_outputs_one(sheet_path, findings)


## `check_generated_outputs`, a file at a time with a frame between turns: the same findings, for an audit that must not hold the editor while thousands of files are read.
static func check_generated_outputs_in_turns(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		await breathe()
		_check_generated_outputs_one(sheet_path, findings)


static func _check_generated_outputs_one(sheet_path: String, findings: Array[Dictionary]) -> void:
	if _is_script(sheet_path):
		return  # A script is its own output: nothing for it to be stale against.
	var sheet: EventSheetResource = sheet_at(sheet_path)
	if sheet == null:
		return
	var output_path: String = output_path_for(sheet_path)
	if not FileAccess.file_exists(output_path):
		_add(findings, "warning", "stale-output", sheet_path,
			"No generated script yet - saving the sheet in the editor writes %s (compile-on-save)." % output_path.get_file())
		return
	var result: Dictionary = EventSheetCompiler.echo(sheet)
	if not bool(result.get("success", false)):
		_add(findings, "error", "compile", sheet_path,
			"Sheet no longer compiles: %s" % str(result.get("errors")))
		return
	if str(result.get("output", "")) != source_of(output_path):
		_add(findings, "error", "stale-output", sheet_path,
			"%s is stale - re-save the sheet (or re-run the pack builder) to refresh it." % output_path.get_file())


## Debug residue: a sheet saved with a debug-emit toggle ON compiles debug instrumentation INTO its
## committed script - `breakpoint` statements (which HALT the running game into the debugger), the
## live-values telemetry receiver (`__live_values_timer`, `sheet_compiler.gd:304`), or the per-event
## trace buffer (`__eventsheets_fired`, `:306/:1138`). The byte-identity check above PASSES on these
## because the residue is faithfully in sync with the sheet - so only THIS check catches "in sync, but
## shipping debug code." A warning (some teams keep live-values on during development); the one-click
## fix is strip_debug_flags() + re-save (the Doctor panel's "strip + resave"). Never fails CI on its own,
## but the documented CI recipe can escalate it for release branches.
static func check_debug_residue(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		_check_debug_residue_one(sheet_path, findings)


## `check_debug_residue`, a file at a time with a frame between turns: the same findings, for an audit that must not hold the editor while thousands of files are read.
static func check_debug_residue_in_turns(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		await breathe()
		_check_debug_residue_one(sheet_path, findings)


static func _check_debug_residue_one(sheet_path: String, findings: Array[Dictionary]) -> void:
	if _is_script(sheet_path):
		# A script keeps no switches, only the lines the switches wrote.
		var written: PackedStringArray = GdSheets.residue_in_source(source_of(sheet_path))
		if not written.is_empty():
			_add(findings, "warning", "debug-residue", sheet_path,
				"Debug instrumentation (%s) is in this script - remove those lines before shipping." % ", ".join(written))
		return
	var sheet: EventSheetResource = sheet_at(sheet_path)
	if sheet == null:
		return
	var flags: PackedStringArray = PackedStringArray()
	if sheet.emit_breakpoints:
		flags.append("breakpoints")
	if sheet.emit_live_values:
		flags.append("live-values telemetry")
	if sheet.emit_event_trace:
		flags.append("event trace")
	if sheet.emit_input_recording:
		flags.append("replay recording")
	if not flags.is_empty():
		_add(findings, "warning", "debug-residue", sheet_path,
			"Debug instrumentation (%s) is compiled into the committed script - turn it off (Debug menu) and re-save before shipping." % ", ".join(flags))


## Clears every debug-emit toggle on a sheet - the data half of the Doctor panel's "strip + resave" fix
## (the caller re-saves, which recompiles the residue out). Returns true only if something was on, so the
## caller re-saves only when needed.
static func strip_debug_flags(sheet: EventSheetResource) -> bool:
	if sheet == null:
		return false
	var was_on: bool = sheet.emit_breakpoints or sheet.emit_live_values or sheet.emit_event_trace \
		or sheet.emit_input_recording
	sheet.emit_breakpoints = false
	sheet.emit_live_values = false
	sheet.emit_event_trace = false
	sheet.emit_input_recording = false
	return was_on


## Autoload sheets only run when project.godot points their singleton name at the
## compiled script (Project > Project Settings > Globals > Autoload).
static func check_autoload_registration(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		if _is_script(sheet_path):
			continue  # A script is an autoload only because the project registers it.
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null or not sheet.autoload_mode:
			continue
		if sheet.autoload_name.is_empty():
			_add(findings, "warning", "autoload", sheet_path,
				"Autoload sheet has no singleton name - set one in the Sheet Type dialog.")
			continue
		var key: String = "autoload/%s" % sheet.autoload_name
		var expected: String = output_path_for(sheet_path)
		if not ProjectSettings.has_setting(key):
			_add(findings, "warning", "autoload", sheet_path,
				"Autoload sheet \"%s\" is not registered - add it in Project > Project Settings > Globals > Autoload." % sheet.autoload_name)
		elif str(ProjectSettings.get_setting(key)).trim_prefix("*") != expected:
			_add(findings, "warning", "autoload", sheet_path,
				"Autoload \"%s\" points at %s, but this sheet compiles to %s." % [sheet.autoload_name, str(ProjectSettings.get_setting(key)).trim_prefix("*"), expected])


## Reverse scene lookup: a compiled sheet nothing instances is usually a forgotten
## attach. Skips autoload sheets (registered, not attached) and published packs
## (vocabulary, not project wiring) - and stays advisory, since scripts can be
## attached from code or used as a named class.
static func check_scene_attachment(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	# Scene texts read ONCE for all sheets (review catch: per-sheet scenes_attaching
	# calls were O(sheets × scenes) file reads).
	var scene_texts: Array[String] = []
	for scene_path: String in _list_files_with_extension("tscn"):
		scene_texts.append(source_of(scene_path))
		await breathe_every(scene_texts.size())
	var looked: int = 0
	for sheet_path: String in sheet_paths:
		if sheet_path.begins_with("res://eventsheet_addons/"):
			continue
		looked += 1
		await breathe()
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null or sheet.autoload_mode:
			continue
		var output_path: String = output_path_for(sheet_path)
		if not FileAccess.file_exists(output_path):
			continue  # Already reported by the stale-output check.
		var attached: bool = false
		# Every scene's text is asked, and on a project of thousands of scenes that is one long turn per sheet,
		# so the audit looks at the clock between scenes and draws a frame when its slice is spent.
		var scene_turn: int = 0
		for scene_text: String in scene_texts:
			if scene_text.contains(output_path):
				attached = true
				break
			scene_turn += 1
			await breathe_every(scene_turn)
		# A script is also reached by a class name, another script's preload, a saved resource or an
		# autoload - all of which a `.tres` sheet's separate output is not asked to excuse.
		if not attached and _is_script(sheet_path) and await GdSheets.script_is_reached(sheet_path):
			attached = true
		if not attached:
			_add(findings, "info", "scene-attachment", sheet_path,
				"%s is attached to no scene - fine if it's instanced from code or used as a class." % output_path.get_file())


## Required-fields audit: a variable marked Required (# @inspector_required) whose script DEFAULT
## is empty is only satisfied when each scene node / saved resource using that script overrides
## it. Godot omits default-equal properties from .tscn/.tres, so "no override line" means the
## empty default ships. Warnings name the exact file + property. demo/showcase is exempt (its
## deliberately unset portrait IS the required-badge demo), as are the packs themselves.
static func check_required_fields(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	var watched: Dictionary = await required_defaults_of_sheets(sheet_paths)
	if watched.is_empty():
		return
	var looked: int = 0
	for container_ext: String in ["tscn", "tres"]:
		for container_path: String in _list_files_with_extension(container_ext):
			looked += 1
			await breathe_every(looked)
			if container_path.begins_with("res://demo/") or container_path.begins_with("res://eventsheet_addons/") or container_path.begins_with("res://addons/"):
				continue
			for missing: Dictionary in required_gaps_in_container(source_of(container_path), watched):
				_add(findings, "warning", "required-field", container_path,
					"%s leaves the required \"%s\" (%s) unset - assign it in the Inspector." % [container_path.get_file(), str(missing.get("property")), str(missing.get("script")).get_file()])


## {output script path: its Required variables with an empty default} for the sheets given, which may
## be `.gd` sheets (their own output) or `.tres` sheets (their generated companion). Nothing here
## reads a scene, so it is the half of the audit a test can drive with files of its own.
static func required_defaults_of_sheets(sheet_paths: PackedStringArray) -> Dictionary:
	var watched: Dictionary = {}
	var looked: int = 0
	for sheet_path: String in sheet_paths:
		looked += 1
		await breathe_every(looked)
		var output_path: String = output_path_for(sheet_path)
		if not FileAccess.file_exists(output_path):
			continue
		var empty_required: PackedStringArray = required_empty_defaults(source_of(output_path))
		if not empty_required.is_empty():
			watched[output_path] = empty_required
	return watched


## The script's Required variables whose declared default is empty (null / "") - the ones a
## scene or resource must override. Reads the same decor markers the Inspector renders.
static func required_empty_defaults(source: String) -> PackedStringArray:
	var empty_required: PackedStringArray = PackedStringArray()
	if source.find("# @inspector_required") == -1:
		return empty_required
	var decor_map: Dictionary = EventSheetAttributeDrawers.build_decor_map(source)
	for var_name: Variant in decor_map.keys():
		var required: bool = false
		for entry: Variant in decor_map[var_name]:
			if entry is Dictionary and str((entry as Dictionary).get("kind", "")) == "required":
				required = true
		if not required:
			continue
		var declaration: RegExMatch = RegEx.create_from_string("(?m)^.*var %s\\s*:[^=\\n]*=\\s*(.+)$" % var_name).search(source)
		var default_text: String = declaration.get_string(1).strip_edges() if declaration != null else "null"
		# A clamped var carries a setter suffix ("= null:") - strip it before judging emptiness.
		default_text = default_text.trim_suffix(":").strip_edges()
		if default_text == "null" or default_text == "\"\"":
			empty_required.append(str(var_name))
	return empty_required


## The required-field gaps inside ONE .tscn/.tres text, for the watched {script_path: [vars]}
## map: every node/resource block using a watched script that does NOT override a watched
## property. Pure (text in, gaps out) so the suite pins it without touching the filesystem.
static func required_gaps_in_container(text: String, watched: Dictionary) -> Array[Dictionary]:
	var gaps: Array[Dictionary] = []
	for script_path: Variant in watched.keys():
		if not text.contains(str(script_path)):
			continue
		var id_match: RegExMatch = RegEx.create_from_string("\\[ext_resource[^\\]]*path=\"%s\"[^\\]]*id=\"([^\"]+)\"" % str(script_path).replace("/", "\\/")).search(text)
		if id_match == null:
			continue
		var script_ref: String = "script = ExtResource(\"%s\")" % id_match.get_string(1)
		for block: String in text.split("\n["):
			if not block.contains(script_ref):
				continue
			for property_name: Variant in watched[script_path]:
				if not block.contains("\n%s = " % str(property_name)):
					gaps.append({"script": str(script_path), "property": str(property_name)})
	return gaps


## Save support: a behavior or autoload that declares State (non-exported) variables but
## whose compiled script has no save_state/load_state seam won't survive Save Game - that
## runtime state lives only in the node and is unreachable by the Save System's verbs. The
## fix is one choice (Tools > Save Studio > What gets saved: a Save choice on the variables
## writes the pair), or the seam by hand. Info-tier and honest: plenty of State is transient and rightly
## unsaved, so this nudges, never fails CI. Statefulness reads the sheet's own Properties/
## State split (a declared State variable is the author saying "this is runtime state");
## the seam is detected in the compiled OUTPUT, so a hand-written save_state counts too.
static func check_missing_save_support(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null or not (sheet.behavior_mode or sheet.autoload_mode):
			continue
		var state_vars: int = 0
		for row: Dictionary in declared_variables(sheet):
			if not bool(row.get("inspector", true)):
				state_vars += 1
		if state_vars == 0:
			continue
		var output_path: String = output_path_for(sheet_path)
		if not FileAccess.file_exists(output_path):
			continue  # the stale-output check owns the "not compiled yet" case
		if source_of(output_path).contains("func save_state("):
			continue
		var kind: String = "autoload" if sheet.autoload_mode else "behavior"
		_add(findings, "info", "save-support", sheet_path,
			"This %s holds State variables (%d) but has no save_state/load_state seam, so its runtime state won't survive Save Game - give those variables a Save choice in Tools > Save Studio > What gets saved and the pair is written for you (ignore if the state is transient)." % [kind, state_vars])


## Save-key symmetry: the commonest save bug is not a crash, it is a SILENCE. A sheet loads
## "coins" on ready, nothing in the project ever saves "coins", and the game reads the default
## forever while looking like it works - no error, no warning, no clue. The save-support check
## above is adjacent but answers a different question (does this sheet have a save_state seam at
## all); this one is about the KEYS, and it is decidable: collect every save key the project
## WRITES, every key it READS BACK, and diff the two sets.
##
## It reads the EMITTED SCRIPTS, not the sheet resources, for the reason the orphaned-verb check
## documents: `.gd` is the default sheet format but list_project_sheets() finds only `.tres`, so a
## check driven by sheet_paths would skip most real projects while looking like it works. The save
## call is in the emitted code either way, so that is where this is true - and a hand-written
## script reading a key nobody writes is the same bug whoever typed it.
##
## NOT CRYING WOLF IS THE WHOLE FEATURE - a Doctor check that accuses a working game is worse than
## no check, so the two sides are deliberately asymmetric. A WRITE is counted from every route a
## key can really reach the file: a save verb with any receiver or none (a hand-rolled
## `_saves.save_value("coins", …)` wrapper counts), a `save_state()` snapshot key, a Remember
## Between Runs variable, and a subscript assignment into a save payload (`data["coins"] = …`,
## which is how a migration rewrites a slot). A READ is matched strictly (a real
## `something.load_number("coins")` call with a literal key): missing a write would produce a
## false accusation, while missing a read only costs silence. Anything computed - a key built from
## a variable, a concatenation, a loop over save_keys() - is never judged, because there is nothing
## to compare, and the save backend's own "__" reserved keys are never blamed on anyone.
##
## Two findings come out. A key read with no writer anywhere is a `warning` (a wiring gap with a
## one-step fix, named on the script that reads it). A name that is BOTH a Save-choice
## variable and a top-level Save System key is an `info`: one value, two files, two lifetimes, and
## after a slot load the two copies can disagree - nobody spots that by eye. That second one is
## deliberately narrower than the first: it needs a PROJECT script (never a pack) using the name as
## a real slot key, because `save_state()` members live inside their own node's dictionary and a
## pack returning `{"level": …}` from its snapshot has nothing to do with an author's `level`.
##
## The deliberate omission is the mirror case, "a key written and never read back". Its false
## positives are everywhere a save is read in bulk (a `read_all()` loop, a slot browser listing
## keys, a version stamp shown on the load screen, a migration that will read it next version),
## and every one of those would be a wrong accusation about working code. The asymmetry is
## honest: reading a key nobody writes is always a bug, writing a key nobody reads often is not.
##
## THE KNOWN LIMITATIONS, stated rather than implied. This reads TEXT, so: whole-line comments are
## stripped first, but a call quoted inside a string literal can still read as a real one; a key
## built at runtime is invisible by design; `_project_scripts()` skips every `addons` directory, so
## a save written from a plugin under res://addons/ is not seen; and a `.tres` sheet that has never
## been compiled contributes no emitted code to scan. Each of those costs silence, never a false
## accusation, except the string-literal case - which is why the message ends by naming the way out.
static func check_save_key_symmetry(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	var usage_by_path: Dictionary = {}
	var shared_by_path: Dictionary = {}
	for script_path: String in _project_scripts():
		var source: String = source_of(script_path)
		if source.is_empty():
			continue
		var shared: PackedStringArray = shared_section_keys(source)
		if not shared.is_empty():
			shared_by_path[script_path] = shared
		var usage: Dictionary = save_key_usage(source)
		if (usage["saved"] as PackedStringArray).is_empty() and (usage["loaded"] as PackedStringArray).is_empty() \
				and (usage["remembered"] as PackedStringArray).is_empty():
			continue
		usage_by_path[script_path] = usage
	findings.append_array(save_key_findings(usage_by_path))
	findings.append_array(shared_section_findings(shared_by_path))


## `check_save_key_symmetry`, a script at a time with a frame between turns: the same findings.
static func check_save_key_symmetry_in_turns(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	var usage_by_path: Dictionary = {}
	var shared_by_path: Dictionary = {}
	for script_path: String in _project_scripts():
		await breathe()
		var source: String = source_of(script_path)
		if source.is_empty():
			continue
		var shared: PackedStringArray = shared_section_keys(source)
		if not shared.is_empty():
			shared_by_path[script_path] = shared
		var usage: Dictionary = save_key_usage(source)
		if (usage["saved"] as PackedStringArray).is_empty() and (usage["loaded"] as PackedStringArray).is_empty() \
				and (usage["remembered"] as PackedStringArray).is_empty():
			continue
		usage_by_path[script_path] = usage
	findings.append_array(save_key_findings(usage_by_path))
	findings.append_array(shared_section_findings(shared_by_path))


## The variables a script WITHOUT a class_name saves through its Save choices. Their section in
## user://remembered.cfg is the class name, and a script with none writes to the one "vars" section
## every such script shares - so two of them saving a same-named variable overwrite each other's value
## and each loads whichever was written last. Pure, text in and names out.
static func shared_section_keys(source: String) -> PackedStringArray:
	if not source.contains("__remember_cfg.set_value(\"vars\"") or _cached_regex("(?m)^class_name\\s").search(source) != null:
		return PackedStringArray()
	var keys: Dictionary = {}
	_note_save_keys(_without_comment_lines(source), _cached_regex("__remember_cfg\\.set_value\\(\"vars\",\\s*\"([^\"]+)\""), keys)
	return _sorted_keys(keys)


## {script_path: shared_section_keys(source)} in, one warning per project script that shares a name in
## "vars" with another script out. A pack is never blamed: its author cannot give it a class_name.
static func shared_section_findings(keys_by_path: Dictionary) -> Array[Dictionary]:
	var findings: Array[Dictionary] = []
	var paths: Array = keys_by_path.keys()
	paths.sort()
	for script_path: String in paths:
		if script_path.begins_with("res://eventsheet_addons/"):
			continue
		var clashes: PackedStringArray = PackedStringArray()
		var others: PackedStringArray = PackedStringArray()
		for key: String in keys_by_path[script_path]:
			for other_path: String in paths:
				if other_path != script_path and (keys_by_path[other_path] as PackedStringArray).has(key):
					if not clashes.has(key):
						clashes.append(key)
					if not others.has(other_path.get_file()):
						others.append(other_path.get_file())
		if clashes.is_empty():
			continue
		_add(findings, "warning", "shared-save-section", script_path,
			"%s also saved by %s: scripts without a class_name share the \"vars\" section of user://remembered.cfg, so they overwrite each other's value. Give the script a class_name - its values then get a section of their own. Values players already saved under \"vars\" stop loading for it, unless Keep loading the old name is ticked when the class is named." % [
				", ".join(clashes) + (" is" if clashes.size() == 1 else " are"), ", ".join(others)])
	return findings


## The whole diff as a pure function: {script_path: save_key_usage(source)} in, findings out. The
## corpus is PROJECT-WIDE on purpose - a key saved by one sheet and read by another is symmetric,
## and judging a script alone would report every one of those as broken.
static func save_key_findings(usage_by_path: Dictionary) -> Array[Dictionary]:
	var findings: Array[Dictionary] = []
	var saved: Dictionary = {}
	# Top-level SLOT keys written by a project script - the only writes the double-storage advisory
	# may compare against. A `save_state()` member is not one: it lives inside its own node's
	# dictionary, so a pack snapshotting `{"level": …}` shares nothing but a common word.
	var slot_saved: Dictionary = {}
	# key -> the script to BLAME, or "" when only a pack uses it: a pack is shipped vocabulary the
	# project author cannot edit, so its keys join the corpus but never get reported.
	var loaded: Dictionary = {}
	var remembered: Dictionary = {}
	var paths: Array = usage_by_path.keys()
	paths.sort()
	for script_path: String in paths:
		var usage: Dictionary = usage_by_path[script_path]
		var blamable: bool = not script_path.begins_with("res://eventsheet_addons/")
		for key: String in usage.get("saved", PackedStringArray()):
			saved[key] = true
		if blamable:
			for key: String in usage.get("slot_keys", PackedStringArray()):
				slot_saved[key] = true
		for key: String in usage.get("loaded", PackedStringArray()):
			_note_key_owner(loaded, key, script_path, blamable)
		for key: String in usage.get("remembered", PackedStringArray()):
			_note_key_owner(remembered, key, script_path, blamable)
	var loaded_keys: Array = loaded.keys()
	loaded_keys.sort()
	for key: String in loaded_keys:
		var reader_path: String = str(loaded[key])
		if reader_path.is_empty() or saved.has(key) or remembered.has(key) or _is_reserved_save_key(key):
			continue
		_add(findings, "warning", "save-key-symmetry", reader_path,
			"\"%s\" is read back here, but nothing in this project ever saves it - so it reads its default on every run and the game looks fine while quietly forgetting. Add the matching save action wherever the game saves (Save System > Save Number / Save Value / Save Node State), or set the variable's Save choice to Auto instead (ignore this if something outside the project writes that file)." % key)
	var remembered_keys: Array = remembered.keys()
	remembered_keys.sort()
	for key: String in remembered_keys:
		var owner_path: String = str(remembered[key])
		# A PROJECT script has to be treating the same name as a slot key - written or read back.
		# Anything less is a word two unrelated values happen to share.
		var read_by_project: bool = loaded.has(key) and not str(loaded[key]).is_empty()
		if owner_path.is_empty() or _is_reserved_save_key(key) or not (slot_saved.has(key) or read_by_project):
			continue
		_add(findings, "info", "save-key-symmetry", owner_path,
			"\"%s\" is kept in two places at once: the variable's Save choice stores it in user://remembered.cfg, and the Save System stores a \"%s\" key in the save slot. The two have different lifetimes, so after loading a slot the copies can disagree. Pick one home - set the variable's Save choice to Manual or Never, or drop the save/load rows for that key." % [key, key])
	return findings


## The save-key reading lives in save_key_scan.gd so the editor's badge can use it without compiling
## this whole file; these are the same names the checks below have always called.
const SAVE_KEY_SCAN := preload("res://addons/eventforge/save_key_scan.gd")
const RESERVED_SAVE_KEY_PREFIXES: PackedStringArray = SAVE_KEY_SCAN.RESERVED_SAVE_KEY_PREFIXES


static func save_key_usage(source: String) -> Dictionary:
	return SAVE_KEY_SCAN.save_key_usage(source)


static func _is_reserved_save_key(key: String) -> bool:
	return SAVE_KEY_SCAN._is_reserved_save_key(key)


static func _without_comment_lines(source: String) -> String:
	return SAVE_KEY_SCAN._without_comment_lines(source)


static func _note_save_keys(source: String, pattern: RegEx, into: Dictionary) -> void:
	SAVE_KEY_SCAN._note_save_keys(source, pattern, into)


static func _sorted_keys(keys: Dictionary) -> PackedStringArray:
	return SAVE_KEY_SCAN._sorted_keys(keys)


static func _cached_regex(pattern: String) -> RegEx:
	return SAVE_KEY_SCAN._cached_regex(pattern)


## First writer wins, but a pack's placeholder is upgraded the moment a project script uses the
## same key, so the finding always names a file the author can actually open and fix.
static func _note_key_owner(owners: Dictionary, key: String, script_path: String, blamable: bool) -> void:
	if not owners.has(key) or (blamable and str(owners[key]).is_empty()):
		owners[key] = script_path if blamable else ""


## Scene-mutating verbs an editor tool typically reaches for. If a tool sheet's output edits
## the open scene through these WITHOUT registering undo, the user's Ctrl+Z can't take the
## change back - the classic first-editor-tool mistake.
const _SCENE_MUTATORS := ["add_child(", "queue_free(", "remove_child(", "reparent(", "set_owner(", ".owner = "]


static func check_editor_tool_undo(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null or not sheet.tool_mode:
			continue
		var output_path: String = output_path_for(sheet_path)
		if not FileAccess.file_exists(output_path):
			continue  # the stale-output check owns the "not compiled yet" case
		var output: String = source_of(output_path)
		if not output.contains("get_edited_scene_root("):
			continue  # not touching the open scene - nothing to undo
		var mutates: bool = false
		for mutator: String in _SCENE_MUTATORS:
			if output.contains(mutator):
				mutates = true
				break
		if not mutates:
			continue
		if output.contains("EditorUndoRedoManager") or output.contains("create_action("):
			continue
		# The Tool edits section says the same thing better about any file it can reach: per EVENT
		# rather than per file, as a warning with a one-click respelling, and with the quiet amber
		# state on the row the reader is looking at. This check is the older, file-level reading and
		# stands down wherever that one speaks, so one file never earns two findings about one
		# mistake. It still covers a compiled output that is not one of the project's own scripts -
		# a `.tres` sheet whose output lives outside the swept tree - which is the only case left.
		if _project_scripts().has(output_path):
			continue
		_add(findings, "info", "editor-tool-undo", sheet_path,
			"This editor tool changes the open scene (add/remove/reparent nodes) without registering undo, so Ctrl+Z can't take the change back. Wrap the edits in EditorInterface.get_editor_undo_redo() create_action/commit_action (ignore for one-off scripts you re-run freely).")


## Where an editor's own helpers live - the folders swept for edits made around the funnel rather
## than through it. Only ever read in the editor's OWN repo (see the gate in the check below).
const _HELPER_FOLDERS: PackedStringArray = [
	"res://addons/eventsheet/editor/dock", "res://addons/eventsheet/editor/interaction"
]

## The spellings that change the sheet the user has open. Each one is a write through the LIVE
## sheet, which is what makes it an edit rather than a row being assembled before it is applied.
const _LIVE_SHEET_WRITES: PackedStringArray = [
	"_current_sheet.events.append(", "_current_sheet.events.remove_at(", "_current_sheet.events.insert(",
	"_current_sheet.events.clear(", "_current_sheet.functions.append(", "_current_sheet.functions.remove_at(",
	"_current_sheet.variables["
]


## The undo funnel is ONE door: every edit to the open sheet goes through it, and one that does
## not is a change the user's Ctrl+Z cannot take back - the same fault the editor-tool check above
## names, one level in. Advisory, never an error: a helper may legitimately write to a sheet it made
## itself, and the note says which line to look at.
##
## Only ever runs in the editor's own repo. An ordinary game project has no helpers of this kind and
## must see nothing.
static func check_sheet_edit_funnel(findings: Array[Dictionary]) -> void:
	if not EventSheetEditorSourceFacts.is_editor_project():
		return
	for folder: String in _HELPER_FOLDERS:
		for file_name: String in DirAccess.get_files_at(folder):
			if file_name.get_extension() != "gd":
				continue
			var path: String = folder.path_join(file_name)
			var source: String = source_of(path)
			if source.is_empty():
				continue
			var write: String = sheet_edit_outside_funnel(source)
			if write.is_empty():
				continue
			_add(findings, "info", "sheet-edit-outside-funnel", path,
				"This helper changes the open sheet directly (%s) instead of going through the one undoable-edit funnel, so the change is not one step the user can undo. Wrap it in the sheet-edit funnel." % write)


## The write that goes around the funnel in one file's source, "" when there is none. Pure, so the
## gate can pin the judgement without a folder full of files to judge.
static func sheet_edit_outside_funnel(source: String) -> String:
	for method: String in EventSheetEditorSourceFacts.FUNNEL_METHODS:
		if source.contains("%s(" % method):
			return ""
	if source.contains("%s" % EventSheetEditorSourceFacts.FUNNEL_WORD):
		return ""
	for write: String in _LIVE_SHEET_WRITES:
		if source.contains(write):
			return write.trim_suffix("(")
	return ""


## The three mistakes every FIRST editor tool makes, beside the undo one above. Each is a
## note, never an error: all three are legal Godot, and each is occasionally exactly what the author
## meant - a tool that really does want to walk the whole project, a generator that really does want
## to throw away what it made, a preview that really is supposed to animate while you edit.
##
## The reading is off the COMPILED output rather than the sheet, because that is where the shape
## actually is: a sheet can reach the same lines through a Script block, a raw row or a picked verb,
## and the check should say the same thing about all three.
static func check_editor_tool_safety(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null or not sheet.tool_mode:
			continue
		var output_path: String = output_path_for(sheet_path)
		if not FileAccess.file_exists(output_path):
			continue  # the stale-output check owns the "not compiled yet" case
		var output: String = source_of(output_path)
		# 1. Reaching outside the layout the user has open. `get_tree()` in the editor process walks
		# the EDITOR's own tree, not the scene being edited, which is almost never what was meant.
		if output.contains("get_tree().get_nodes_in_group(") or output.contains("get_tree().call_group("):
			_add(findings, "info", "editor-tool-scope", sheet_path,
				"This editor tool reaches for nodes through get_tree(), which in the editor is the editor's own tree and not the scene you have open. Walk Editor.OpenScene (the edited scene root) instead, or the tool will find nothing - or the wrong thing.")
		# 1b. The same mistake one step subtler, and the one every first tool makes. A tool that
		# CHANGES the scene while addressing nodes by path is addressing them against itself: an
		# EditorScript or an EditorPlugin is not in the scene you have open, so `get_node("Player")`
		# resolves in the editor's own tree (or nowhere at all) and the edit lands outside the layout.
		# Reaching the edited scene root anywhere in the file is the opt-out, because that IS the fix.
		if _touches_nodes_outside_open_layout(output):
			_add(findings, "info", "editor-tool-outside-layout", sheet_path,
				"This editor tool changes nodes it looked up by path, but never starts from the scene you have open - so in the editor those paths resolve against the editor itself and the change lands outside your scene (or nowhere). Start from Editor.OpenScene (the edited scene root) and walk down from there.")
		# 2. Destroying things while editing. A queue_free in the editor deletes from the OPEN scene,
		# and without an undo step the only way back is to close the scene without saving.
		if output.contains("queue_free()") and not output.contains("create_action("):
			_add(findings, "info", "editor-tool-destroy", sheet_path,
				"This editor tool calls Destroy while running in the editor, so it deletes from the scene you have open. Register an undo step around it, or the only way back is closing the scene without saving.")
		# 3. Ticking in the editor with no way to switch it off - the guard.
		if _ticks_without_editor_guard(output):
			_add(findings, "info", "editor-tool-tick", sheet_path,
				"This tool runs every tick in the editor, so it is running right now while you edit. Add a Preview in editor toggle - an exported true/false plus a Stop event when the sheet is in the editor and the toggle is off - so you can switch it off.")


## The spellings that hand a function to a thread, and the group of them the reading calls
## "Run in the background".
const _BACKGROUND_HANDOFFS: PackedStringArray = [
	".start(", "WorkerThreadPool.add_task(", "WorkerThreadPool.add_group_task("
]

## The steps that reach the scene tree. None of them is safe off the main thread, and every one
## of them is a step a reader would think nothing of - which is exactly why the note is worth making.
const _SCENE_TOUCHES: PackedStringArray = [
	"add_child(", "remove_child(", "queue_free()", "get_node(", "get_node_or_null(", "get_tree()",
	"instantiate()", "emit_signal(", "get_parent()"
]


## Work that has left the main thread must not touch the scene tree - Godot's nodes are not
## thread-safe, and the failure is a crash that happens one run in twenty rather than an error.
##
## The check is deliberately narrow: a file that hands a NAMED function to a thread, and that
## function's own body reaching the tree. A thread handed a lambda, or a function this walk cannot
## find, says nothing at all, because a warning that fires on shapes it cannot see would be noise.
static func check_background_thread_safety(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		_check_background_thread_safety_one(sheet_path, findings)


## `check_background_thread_safety`, a file at a time with a frame between turns: the same findings, for an audit that must not hold the editor while thousands of files are read.
static func check_background_thread_safety_in_turns(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		await breathe()
		_check_background_thread_safety_one(sheet_path, findings)


static func _check_background_thread_safety_one(sheet_path: String, findings: Array[Dictionary]) -> void:
	var output_path: String = output_path_for(sheet_path)
	if not FileAccess.file_exists(output_path):
		return  # the stale-output check owns the "not compiled yet" case
	var output: String = source_of(output_path)
	for function_name: String in _backgrounded_function_names(output):
		if not _function_body_touches_tree(output, function_name):
			continue
		_add(findings, "warning", "background-thread-touches-tree", sheet_path,
			"%s runs in the background, and its rows reach the scene tree. Nodes are not thread-safe: a crash from this happens one run in twenty rather than every time. Work out the answer in the background and let the main thread do the node steps - a signal fired when the work is done is the usual shape." % function_name)


## Every function name this file hands to a thread, from the `f.bind(...)` and bare-name
## spellings both. Empty when the file starts no background work at all, which is the common case
## and costs one substring search.
static func _backgrounded_function_names(output: String) -> PackedStringArray:
	var handed: PackedStringArray = PackedStringArray()
	var starts_work: bool = false
	for handoff: String in _BACKGROUND_HANDOFFS:
		if output.contains(handoff):
			starts_work = true
			break
	if not starts_work:
		return handed
	var found: Array[RegExMatch] = _cached_regex(
		"(?:\\.start\\(|WorkerThreadPool\\.add_task\\(|WorkerThreadPool\\.add_group_task\\()(?:self\\.)?([A-Za-z_][A-Za-z0-9_]*)").search_all(output)
	for entry: RegExMatch in found:
		var name_text: String = entry.get_string(1)
		if not handed.has(name_text):
			handed.append(name_text)
	return handed


## True when the named function's own body reaches the scene tree. The body is the lines from its
## `func` header to the next top-level `func`, which is all a text walk can honestly claim.
static func _function_body_touches_tree(output: String, function_name: String) -> bool:
	var lines: PackedStringArray = output.split("\n")
	var inside: bool = false
	for line: String in lines:
		var stripped: String = line.strip_edges()
		if stripped.begins_with("func ") or stripped.begins_with("static func "):
			inside = stripped.contains("func %s(" % function_name)
			continue
		if not inside or stripped.begins_with("#"):
			continue
		for touch: String in _SCENE_TOUCHES:
			if stripped.contains(touch):
				return true
	return false


## True when a compiled @tool script MUTATES the scene and reaches its nodes by path without
## ever anchoring on the edited scene root. Both halves are required: looking things up by path is
## perfectly fine in a tool that only reads, and mutating is fine once the walk starts from the open
## layout - it is the combination that silently edits the wrong tree.
static func _touches_nodes_outside_open_layout(output: String) -> bool:
	if output.contains("get_edited_scene_root("):
		return false
	var mutates: bool = false
	for mutator: String in _SCENE_MUTATORS:
		if output.contains(mutator):
			mutates = true
			break
	if not mutates:
		return false
	return output.contains("get_node(") or output.contains("get_node_or_null(")


## True when a compiled @tool script has a per-frame handler and NO editor guard in it. The guard
## is the shipped pattern - `Engine.is_editor_hint()` reached in the same file - so a tool that already
## checks where it is running is left alone whatever it does with the answer.
static func _ticks_without_editor_guard(output: String) -> bool:
	if not (output.contains("func _process(") or output.contains("func _physics_process(")):
		return false
	return not output.contains("Engine.is_editor_hint()") and not output.contains("OS.has_feature(\"editor\")")


## The sheet a generated script belongs to - the inverse of output_path_for.
## Trusts the script's "# Source:" header first (exact), then sibling naming
## verified through the pairing rule. "" when the script isn't sheet-generated.
static func sheet_for_script(script_path: String) -> String:
	if script_path.is_empty() or not FileAccess.file_exists(script_path):
		return ""
	var header: String = source_of(script_path).left(400)
	var found: RegExMatch = RegEx.create_from_string("(?m)^# Source: (.+\\.tres)$").search(header)
	if found != null and FileAccess.file_exists(found.get_string(1)):
		return found.get_string(1)
	var sibling: String = script_path.get_basename().trim_suffix("_generated") + ".tres"
	if FileAccess.file_exists(sibling) and ResourceLoader.load(sibling, "", ResourceLoader.CACHE_MODE_REUSE) is EventSheetResource and output_path_for(sibling) == script_path:
		return sibling
	# A behaviour/addon pack .gd IS its own sheet (no .tres companion) - it pairs to itself. EventForge
	# sheets carry `## @ace_*` annotations (exposed ACEs / tags / triggers); hand-written scripts do not.
	if script_path.get_extension().to_lower() == "gd" and RegEx.create_from_string("(?m)^## @ace_").search(EventSheetAnnotationLine.canonical_text(source_of(script_path))) != null:
		return script_path
	return ""


## Every scene that references a script path - the reverse lookup the attachment
## check and the dock's Run Scene share (sorted for stable pick menus).
static func scenes_attaching(script_path: String) -> PackedStringArray:
	var matches: PackedStringArray = PackedStringArray()
	for scene_path: String in _list_files_with_extension("tscn"):
		if source_of(scene_path).contains(script_path):
			matches.append(scene_path)
	matches.sort()
	return matches


## Private (non-exported) variables nothing references are dead vocabulary. Exported
## variables are skipped (they're set per-instance in the Inspector); usage is searched
## in this sheet's rows, other variables' attributes (show_if etc.) and every sheet
## that includes this one.
static func check_unused_variables(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	var usage_by_path: Dictionary = {}
	var includes_by_path: Dictionary = {}
	for sheet_path: String in sheet_paths:
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		usage_by_path[sheet_path] = _sheet_usage_text(sheet)
		includes_by_path[sheet_path] = sheet.includes.duplicate()
	for sheet_path: String in sheet_paths:
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		# Members are stored two ways (an entry in the sheet's own table, or a row among its events,
		# which is how a `.gd` keeps every one) and this reads both.
		var declared: Array[Dictionary] = declared_variables(sheet)
		for row: Dictionary in declared:
			if bool(row.get("inspector", true)):
				continue
			if _is_script(sheet_path) and bool(row.get("constant", false)):
				continue  # A script's constant is a public offer: other code reaches it as Class.NAME.
			var variable_name: String = str(row.get("name", ""))
			var corpus: String = str(usage_by_path.get(sheet_path, ""))
			for other: Dictionary in declared:
				if str(other.get("name", "")) != variable_name:
					corpus += "\n" + str(other.get("text", ""))
			for other_path: String in sheet_paths:
				if other_path != sheet_path and (includes_by_path.get(other_path, []) as Array).has(sheet_path):
					corpus += "\n" + str(usage_by_path.get(other_path, ""))
			var name_pattern: RegEx = RegEx.create_from_string("\\b%s\\b" % variable_name)
			if name_pattern.search(corpus) != null:
				continue
			# A script's own text is part of the sheet, and a function body the importer kept as code
			# is not in the rows above. Another script may also reach it as `thing.name`: a member of a
			# script is public to every other script, unlike a `.tres` sheet's compiled output.
			if _is_script(sheet_path) and GdSheets.script_names_it(sheet_path, variable_name):
				continue
			_add(findings, "info", "unused-variable", sheet_path,
				"Private variable \"%s\" is never referenced - dead vocabulary?" % variable_name)


## Every variable a sheet declares, whichever way it is stored: {name, inspector (exported), text (what
## else it says: default and attributes), storage}. The sheet's own table is the older shape; a row
## among the events is the one a `.gd` always uses and a `.tres` sheet may.
static func declared_variables(sheet: EventSheetResource) -> Array[Dictionary]:
	var declared: Array[Dictionary] = []
	var seen: Dictionary = {}
	for row: Dictionary in EventSheetVariableOwners.member_rows(sheet):
		var name_text: String = str(row.get("name", ""))
		if name_text.is_empty() or seen.has(name_text):
			continue
		seen[name_text] = true
		var text: String = str(row.get("value", ""))
		var resource: Object = row.get("resource") as Object
		if resource is LocalVariable:
			text += " " + str((resource as LocalVariable).attributes)
		else:
			text += " " + str(sheet.variables.get(name_text, ""))
		declared.append({"name": name_text, "inspector": bool(row.get("inspector", false)),
			"text": text, "storage": str(row.get("storage", "")),
			"constant": str(row.get("scope", "")) == EventSheetVariableSentence.SCOPE_CONSTANT})
	declared.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["name"]) < str(b["name"]))
	return declared


## The same global declared across several sheets is N copies of one truth; Godot's answer is a single
## autoload (a Game State singleton). Advisory: lists the sheets sharing a name and points at the
## autoload starter. Skips packs (vocabulary, not project state) and autoload sheets - an autoload IS
## the fix - and exempts a name a GameState autoload already publishes (the solved case).
static func check_duplicated_globals(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	var name_to_sheets: Dictionary = {}
	var autoload_published: Dictionary = {}
	for sheet_path: String in sheet_paths:
		if _is_script(sheet_path):
			continue  # A script's variable is its own member, not a value shared with the next script.
		if sheet_path.begins_with("res://eventsheet_addons/"):
			continue
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		if sheet.autoload_mode:
			for variable_name: Variant in sheet.variables:
				autoload_published[str(variable_name)] = true
			continue
		for variable_name: Variant in sheet.variables:
			var name_key: String = str(variable_name)
			var sheets_for_name: PackedStringArray = name_to_sheets.get(name_key, PackedStringArray())
			sheets_for_name.append(sheet_path)
			name_to_sheets[name_key] = sheets_for_name
	var ordered_names: Array = name_to_sheets.keys()
	ordered_names.sort()
	for name_key: String in ordered_names:
		var sheets_for_name: PackedStringArray = name_to_sheets[name_key]
		if sheets_for_name.size() < 2 or autoload_published.has(name_key):
			continue
		var file_names: PackedStringArray = PackedStringArray()
		for sheet_path: String in sheets_for_name:
			file_names.append(sheet_path.get_file())
		_add(findings, "info", "duplicated-global", sheets_for_name[0],
			"Global \"%s\" is declared in %d sheets (%s) - if it's shared state, promote it to an autoload (one source of truth): New Sheet -> Game State (Autoload)." % [name_key, sheets_for_name.size(), ", ".join(file_names)])

## A plain sheet that reaches into MANY distinct OTHER nodes is a god-sheet doing several nodes' jobs;
## the Godot answer is a behavior component per node, or a deliberately-named coordinator. Counts
## DISTINCT external node targets (the With-node scope, node-targeted ACEs, and $path / %unique refs
## in params and raw code) via the node-path parser - NOT row count (a long coherent state machine on
## one host is fine). Skips behavior + autoload sheets (a coordinator IS a valid choice). Info-tier.
const DEFAULT_FANOUT_THRESHOLD := 6


static func _fanout_threshold() -> int:
	return int(ProjectSettings.get_setting("eventsheets/doctor/fanout_threshold", DEFAULT_FANOUT_THRESHOLD))


static func check_fanout_god_sheets(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		if sheet_path.begins_with("res://eventsheet_addons/"):
			continue
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null or sheet.behavior_mode or sheet.autoload_mode:
			continue
		var targets: Dictionary = {}
		_collect_external_targets(sheet.events, targets)
		for function_entry: Variant in sheet.functions:
			if function_entry is EventFunction:
				var event_function: EventFunction = function_entry
				_collect_external_targets(event_function.events if not event_function.events.is_empty() else event_function.rows, targets)
		if targets.size() >= _fanout_threshold():
			var names: Array = targets.keys()
			names.sort()
			_add(findings, "info", "fanout-god-sheet", sheet_path,
				"This sheet drives %d different nodes (%s) - consider a behavior component per node, or a deliberately-named coordinator, instead of one sheet reaching across the scene." % [targets.size(), ", ".join(PackedStringArray(names))])

## A heavy For Each that runs EVERY frame (under On Process / On Physics Process) and is neither capped
## (pick_first_n) nor budgeted (frame_spread) can hitch the game. Flags the PATTERN - a collection loop
## with >= N actions under a per-frame trigger - NOT a cost estimate (so it never alert-fatigues), and
## points at the Time Slicer pack / Budgeted For Each. Info-tier; skips bundled packs and the WHILE/
## REPEAT kinds; threshold via eventsheets/doctor/loop_cost_threshold (default 3).
const DEFAULT_LOOP_COST_THRESHOLD := 3


static func _loop_cost_threshold() -> int:
	return int(ProjectSettings.get_setting("eventsheets/doctor/loop_cost_threshold", DEFAULT_LOOP_COST_THRESHOLD))


static func check_unbounded_loops(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	var threshold: int = _loop_cost_threshold()
	for sheet_path: String in sheet_paths:
		if sheet_path.begins_with("res://eventsheet_addons/"):
			continue
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		for entry: Variant in sheet.events:
			if entry is EventRow and _is_per_frame_trigger((entry as EventRow).trigger_id):
				_scan_unbounded_loops(entry as EventRow, sheet_path, threshold, findings, sheet)


static func _is_per_frame_trigger(trigger_id: String) -> bool:
	return trigger_id == "OnProcess" or trigger_id == "OnPhysicsProcess"


## A BLANK top-level event runs every tick - that is what blank means in an event sheet. When
## such an event does nothing but set values (no conditions, no sub-events, every action a Set), it
## is almost always meant to run ONCE, at the start, and the every-tick repeat is a surprise. Note
## tier, because a per-tick set is legal and sometimes deliberate.
static func check_every_tick_setup(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		if _is_script(sheet_path):
			continue  # A blank event has no spelling in a script.
		if sheet_path.begins_with("res://eventsheet_addons/"):
			continue
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		for entry: Variant in sheet.events:
			if not (entry is EventRow):
				continue
			var event: EventRow = entry as EventRow
			if not _is_setup_only_blank_event(event):
				continue
			_add(findings, "info", "every-tick-setup", sheet_path,
				"This blank event runs on process and only sets values - did you mean On ready?",
				_margin_number(sheet, event))


## True for a blank top-level event whose whole body is setting things: no trigger picked, no
## conditions, no sub-events, no picking, and every action a Set.
static func _is_setup_only_blank_event(event: EventRow) -> bool:
	if event == null or not event.enabled or not event.trigger_id.is_empty():
		return false
	if not event.conditions.is_empty() or not event.sub_events.is_empty():
		return false
	if not event.pick_filters.is_empty() or event.actions.is_empty():
		return false
	if not event.with_node_target.strip_edges().is_empty():
		return false
	for action_entry: Variant in event.actions:
		if not (action_entry is ACEAction):
			return false
		if not str((action_entry as ACEAction).ace_id).begins_with("Set"):
			return false
	return true


## Walks an event + its sub-events for unbounded, unbudgeted For Each loops with >= threshold actions.
static func _scan_unbounded_loops(event: EventRow, sheet_path: String, threshold: int, findings: Array[Dictionary], sheet: EventSheetResource = null) -> void:
	# An event with a condition of its own does not run every frame: it runs while the condition holds,
	# which a script writes as a key press or a "once" flag as often as a continuous state, and the audit
	# cannot tell them apart. So a condition ends the walk, rather than accuse a loop that a guard may
	# be keeping to one frame.
	if not event.conditions.is_empty():
		return
	for filter_entry: Variant in event.pick_filters:
		if not (filter_entry is PickFilter):
			continue
		var pick: PickFilter = filter_entry
		if not pick.enabled:
			continue
		if pick.collection_kind == PickFilter.CollectionKind.WHILE or pick.collection_kind == PickFilter.CollectionKind.REPEAT:
			continue
		if pick.pick_first_n > 0 or pick.frame_spread_count > 0 or pick.frame_spread_budget_ms > 0.0:
			continue
		if event.actions.size() >= threshold:
			_add(findings, "info", "unbounded-loop", sheet_path,
				"A per-frame For Each here loops over '%s' with %d actions, uncapped and unbudgeted - if it's slow, spread it across frames with the Time Slicer pack or a Budgeted For Each." % [pick.iterator_name, event.actions.size()],
					_margin_number(sheet, event))
			break
	for sub: Variant in event.sub_events:
		if sub is EventRow:
			_scan_unbounded_loops(sub as EventRow, sheet_path, threshold, findings, sheet)

## ACE ids whose codegen `await`s - they suspend the handler into a coroutine (Begin Frame Budget alone
## does not await, so it is intentionally absent).
##
## One of THREE lists of the same ids, which have to agree: the compiler's `_COROUTINE_ACE_IDS`
## decides whether the emitted handler is a coroutine at all, and the row builder's `action_awaits`
## draws the hourglass on the canvas. Adding a row to two of them and not the third is the failure
## this comment exists to stop.
##
## THE LIST IS FOR ONE CASE ONLY: a LIFTED builtin action, which carries its ace_id and no baked
## template (the template re-resolves at emit). Every other awaiting row is already answered by the
## template beside the id, because all three readers ask the template first - so a pack verb, a
## custom ACE and a row a picker applied never belong here, and adding one buys nothing.
const COROUTINE_ACE_IDS: Array[String] = ["Wait", "AwaitSignal", "AwaitNextFrame", "AwaitIfOverBudget", "ViewSaveStill", "tween_along_and_wait", "play_and_wait"]


## Flags a coroutine action (await / Wait / budget-yield) under a per-frame trigger: the next tick fires
## while the previous run may still be suspended, so the handler overlaps itself and double-processes.
static func check_coroutine_in_per_frame_trigger(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		if sheet_path.begins_with("res://eventsheet_addons/"):
			continue
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		for entry: Variant in sheet.events:
			if entry is EventRow and _is_per_frame_trigger((entry as EventRow).trigger_id):
				_scan_coroutine_misuse(entry as EventRow, sheet_path, findings, sheet)


static func _scan_coroutine_misuse(event: EventRow, sheet_path: String, findings: Array[Dictionary], sheet: EventSheetResource = null) -> void:
	# A Once At A Time gate makes the overlap impossible (the event skips itself while a
	# previous run is still suspended), so the warning would be crying wolf - stay silent.
	for condition: Variant in event.conditions:
		if condition is ACECondition and (condition as ACECondition).enabled and (condition as ACECondition).ace_id == "SingleFlight":
			return
	for action: Variant in event.actions:
		var flagged: String = ""
		# The id list catches a lifted builtin (whose template re-resolves at emit); the template
		# catches every pack row that awaits without being named here, which is what stops a new
		# awaiting verb from being invisible to this check until somebody remembers the list.
		var awaited: bool = false
		if action is ACEAction:
			var ace: ACEAction = action as ACEAction
			awaited = COROUTINE_ACE_IDS.has(ace.ace_id) or ace.codegen_template.contains("await ")
		if awaited:
			flagged = (action as ACEAction).ace_id
		elif action is RawCodeRow and (action as RawCodeRow).code.contains("await "):
			flagged = "await"
		if not flagged.is_empty():
			_add(findings, "warning", "coroutine-in-per-frame", sheet_path,
				"A coroutine action ('%s') runs under a per-frame trigger (On Process / On Physics Process). The next tick fires while the previous run may still be suspended, so the handler overlaps itself and double-processes. Move it to a one-shot trigger (On Ready / On Signal / a custom function), or use the Time Slicer pack." % flagged,
					_margin_number(sheet, event))
			break
	for sub: Variant in event.sub_events:
		if sub is EventRow:
			_scan_coroutine_misuse(sub as EventRow, sheet_path, findings, sheet)


## Walks a sheet's rows collecting DISTINCT external node references (normalised: $path / %unique,
## get_node folds into $path), from With-node scopes, ACE param values and raw GDScript. self/host,
## variables and absolute paths are not external targets.
static func _collect_external_targets(rows: Array, targets: Dictionary) -> void:
	for row: Variant in rows:
		if row is RawCodeRow:
			_note_node_refs((row as RawCodeRow).code, targets)
		elif row is EventGroup:
			var group: EventGroup = row
			_collect_external_targets(group.events if not group.events.is_empty() else group.rows, targets)
		elif row is EventRow:
			var event: EventRow = row
			_note_node_refs(event.with_node_target, targets)
			for ace: Variant in event.conditions + event.actions:
				if ace is RawCodeRow:
					_note_node_refs((ace as RawCodeRow).code, targets)
				elif ace is Resource and ace.get("params") is Dictionary:
					for value: Variant in (ace.get("params") as Dictionary).values():
						_note_node_refs(str(value), targets)
			_collect_external_targets(event.sub_events, targets)


static func _note_node_refs(text: String, targets: Dictionary) -> void:
	if text.strip_edges().is_empty():
		return
	for reference: String in ACEParamsDialog.node_references_in_expression(text):
		# Absolute reaches count too: a god-sheet built entirely on /root/... paths is the WORST breadth,
		# and excluding them let exactly that case report clean. Keyed bare so it reads as absolute.
		targets[reference if reference.begins_with("/") else "$" + reference] = true
	for unique_name: String in ACEParamsDialog.unique_names_in_expression(text):
		targets["%" + unique_name] = true


## A node path that reaches the SCENE ROOT (absolute /root/...) or climbs TWO OR MORE parents (../../..)
## is fragile: it assumes exactly where a node lives, so it breaks silently the moment a node is moved or
## renamed - the "your nodes are too connected" smell. Advisory (info): a single ../Sibling is fine and is
## NOT flagged; this only catches absolute and deep parent reaches, and points at a group / scene-unique
## node / Connect Group Signal so the sheet reacts without depending on the tree shape.
static func check_fragile_node_paths(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		if sheet_path.begins_with("res://eventsheet_addons/"):
			continue
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		var fragile: Dictionary = {}
		_collect_fragile_paths(sheet.events, fragile)
		for function_entry: Variant in sheet.functions:
			if function_entry is EventFunction:
				var event_function: EventFunction = function_entry
				_collect_fragile_paths(event_function.events if not event_function.events.is_empty() else event_function.rows, fragile)
		if not fragile.is_empty():
			var paths: Array = fragile.keys()
			paths.sort()
			_add(findings, "info", "fragile-node-path", sheet_path,
				"This sheet reaches across the tree by node paths that break easily: %s - an absolute or multi-level parent path breaks silently when a node moves or is renamed. Prefer a group (get_first_node_in_group), a scene-unique node, or Connect Group Signal to react without depending on where a node lives." % ", ".join(PackedStringArray(paths)))


## Same walk as _collect_external_targets, collecting only the FRAGILE references (absolute / deep parent).
static func _collect_fragile_paths(rows: Array, fragile: Dictionary) -> void:
	for row: Variant in rows:
		if row is RawCodeRow:
			_note_fragile_paths((row as RawCodeRow).code, fragile)
		elif row is EventGroup:
			var group: EventGroup = row
			_collect_fragile_paths(group.events if not group.events.is_empty() else group.rows, fragile)
		elif row is EventRow:
			var event: EventRow = row
			_note_fragile_paths(event.with_node_target, fragile)
			for ace: Variant in event.conditions + event.actions:
				if ace is RawCodeRow:
					_note_fragile_paths((ace as RawCodeRow).code, fragile)
				elif ace is Resource and ace.get("params") is Dictionary:
					for value: Variant in (ace.get("params") as Dictionary).values():
						_note_fragile_paths(str(value), fragile)
			_collect_fragile_paths(event.sub_events, fragile)


## Records a node reference only when it is absolute (leading /) or climbs two-or-more parents (../../..).
static func _note_fragile_paths(text: String, fragile: Dictionary) -> void:
	if text.strip_edges().is_empty():
		return
	for reference: String in ACEParamsDialog.node_references_in_expression(text):
		if reference.begins_with("/") or reference.count("../") >= 2:
			fragile[reference] = true


## Packs no sheet, scene or autoload references are removal candidates - advisory,
## because a pack is also legitimately used from hand-written GDScript only.
static func check_unused_packs(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	var unused: Array[Dictionary] = unused_packs(sheet_paths)
	if unused.is_empty():
		return
	var names: PackedStringArray = PackedStringArray()
	for entry: Dictionary in unused:
		names.append(str(entry["class"]))
	# ONE NOTE FOR THE LOT. A project that installed the packs and uses three of them has a hundred and
	# more it does not use yet, and a note apiece buried every other finding under them. The note
	# names the first few and counts the rest; double-clicking it opens the first.
	_add(findings, "info", "unused-pack", str(unused[0]["path"]),
		EventSheetL10n.translate("%d pack class(es) are referenced by no sheet, scene or autoload - fine if you call them from hand-written GDScript: %s.") % [
			names.size(), _named_with_rest(names, UNUSED_PACKS_NAMED)])


## Every pack class nothing in the project names, as {"class", "path"} in the scanner's order.
static func unused_packs(sheet_paths: PackedStringArray) -> Array[Dictionary]:
	var unused: Array[Dictionary] = []
	var pack_scripts: Array[String] = EventSheetAddonScanner.list_addon_scripts()
	if pack_scripts.is_empty():
		return unused
	var corpus_parts: PackedStringArray = PackedStringArray()
	for sheet_path: String in sheet_paths:
		if sheet_path.begins_with("res://eventsheet_addons/"):
			continue  # A pack referencing itself isn't project usage.
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		corpus_parts.append(_sheet_usage_text(sheet))
		corpus_parts.append(" ".join(sheet.uses_addons) + " " + " ".join(sheet.requires_behaviors)
			+ " " + " ".join(sheet.ace_provider_scripts) + " " + " ".join(sheet.includes))
	# The project's own scripts are its sheets too - `.gd` is the default sheet format, and the list
	# above holds `.tres` only - so a pack the reader's player script reaches for is in use.
	for script_path: String in EventSheetDoctorSection.own_paths(_project_scripts()):
		corpus_parts.append(source_of(script_path))
	for scene_path: String in _list_files_with_extension("tscn"):
		corpus_parts.append(source_of(scene_path))
	for property: Dictionary in ProjectSettings.get_property_list():
		if str(property.get("name", "")).begins_with("autoload/"):
			corpus_parts.append(str(ProjectSettings.get_setting(str(property.get("name")))))
	var corpus: String = "\n".join(corpus_parts)
	var class_regex: RegEx = RegEx.create_from_string("(?m)^class_name\\s+([A-Za-z_][A-Za-z0-9_]*)")
	for script_path: String in pack_scripts:
		var found: RegExMatch = class_regex.search(source_of(script_path))
		if found == null:
			continue
		var pack_class: String = found.get_string(1)
		if corpus.contains(script_path) or RegEx.create_from_string("\\b%s\\b" % pack_class).search(corpus) != null:
			continue
		unused.append({"class": pack_class, "path": script_path})
	return unused


## How many unused pack classes the one note names before it counts the rest.
const UNUSED_PACKS_NAMED: int = 5


## "A, B, C and 4 more" - the first `named` of a list, then a count of what is left.
static func _named_with_rest(names: PackedStringArray, named: int) -> String:
	if names.size() <= named:
		return ", ".join(names)
	return EventSheetL10n.translate("%s and %d more") % [", ".join(names.slice(0, named)), names.size() - named]


## Packs declare what they need with `## @ace_requires(a, b)` - class names,
## "autoload:Name", or "pack:folder" entries. An IN-USE pack whose requirement is missing
## gets a warning (an unused pack's unmet dependency is noise, so those stay silent).
static func check_pack_dependencies(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	var pack_scripts: Array[String] = EventSheetAddonScanner.list_addon_scripts()
	if pack_scripts.is_empty():
		return
	# The same in-use corpus check_unused_packs builds: sheets (minus packs referencing
	# themselves), scenes, and autoload targets.
	var corpus_parts: PackedStringArray = PackedStringArray()
	for sheet_path: String in sheet_paths:
		if sheet_path.begins_with("res://eventsheet_addons/"):
			continue
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		corpus_parts.append(_sheet_usage_text(sheet))
		if _is_script(sheet_path):
			corpus_parts.append(source_of(sheet_path))
		corpus_parts.append(" ".join(sheet.uses_addons) + " " + " ".join(sheet.requires_behaviors)
			+ " " + " ".join(sheet.ace_provider_scripts) + " " + " ".join(sheet.includes))
	for scene_path: String in _list_files_with_extension("tscn"):
		corpus_parts.append(source_of(scene_path))
	# A resource pack is in use through the files made from it: a scene names the file, the file names the pack.
	for resource_path: String in EventSheetDoctorSection.own_paths(_list_files_with_extension("tres")):
		corpus_parts.append(source_of(resource_path))
	for property: Dictionary in ProjectSettings.get_property_list():
		if str(property.get("name", "")).begins_with("autoload/"):
			corpus_parts.append(str(ProjectSettings.get_setting(str(property.get("name")))))
	var corpus: String = "\n".join(corpus_parts)
	var class_regex: RegEx = RegEx.create_from_string("(?m)^class_name\\s+([A-Za-z_][A-Za-z0-9_]*)")
	var requires_regex: RegEx = RegEx.create_from_string("(?m)^## @ace_requires\\(([^)]*)\\)")
	for script_path: String in pack_scripts:
		var pack_source: String = EventSheetAnnotationLine.canonical_text(source_of(script_path))
		var requires_match: RegExMatch = requires_regex.search(pack_source)
		if requires_match == null:
			continue
		var class_match: RegExMatch = class_regex.search(pack_source)
		var pack_class: String = class_match.get_string(1) if class_match != null else script_path.get_file()
		var in_use: bool = corpus.contains(script_path)
		if not in_use and class_match != null:
			in_use = RegEx.create_from_string("\\b%s\\b" % pack_class).search(corpus) != null
		if not in_use:
			continue
		var missing: Array[String] = []
		for requires_token: String in requires_match.get_string(1).split(","):
			var requirement: String = requires_token.strip_edges()
			if not requirement.is_empty() and not _requirement_present(requirement):
				missing.append(requirement)
		if missing.is_empty():
			continue
		missing.sort()
		_add(findings, "warning", "pack-dependency", script_path,
			"Pack class %s requires %s, which isn't present - install the pack it names (or register the autoload)." % [pack_class, ", ".join(missing)])


## Obvious param type mismatches, and ONLY obvious ones: a param declared float/int/bool
## holding a plain literal of the wrong kind (a quoted string in a number slot, a number in
## a bool slot). Expressions, identifiers, and String-typed params are NEVER judged -
## expressions are opaque by design, and a String param legitimately holds anything. The
## conservatism is the feature: this check must never cry wolf.
static func check_param_type_mismatches(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		for entry: Variant in sheet.events:
			if entry is EventRow:
				_scan_param_types(entry as EventRow, sheet_path, findings)


## The two notes a variable row grows on the canvas, said again where a whole project is
## audited: a `variable_reference` naming something this sheet does not declare (an error, because
## the emitted line names an identifier that is not there) and a variable handed to a verb that wants
## another kind (a warning, because it compiles and only misbehaves).
##
## The sentences are the ROWS' own, word for word - unknown_note and variable_mismatch_note are the
## same two calls the canvas makes - so somebody who met one on a row meets the same wording in the
## report rather than two descriptions of one problem.
static func check_variable_notes(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		var entries: Array[Dictionary] = EventSheetVariableOwners.own_entries(sheet)
		if entries.is_empty():
			continue
		_scan_variable_notes(sheet.events, sheet_path, entries,
			EventSheetVariableOwners.owner_of_sheet(sheet), findings, sheet, GdSheets.local_names_anywhere(sheet))


static func _scan_variable_notes(rows: Array, sheet_path: String, entries: Array[Dictionary],
		owner: String, findings: Array[Dictionary], host_sheet: EventSheetResource = null,
		locals: Dictionary = {}) -> void:
	for entry: Variant in rows:
		if entry is EventGroup:
			_scan_variable_notes(EventSheetGroupFacts.children(entry as EventGroup), sheet_path,
				entries, owner, findings, host_sheet, locals)
			continue
		if not (entry is EventRow):
			continue
		var event: EventRow = entry as EventRow
		for ace: Variant in (event.conditions + event.actions):
			if not (ace is ACECondition or ace is ACEAction):
				continue
			var ace_id: String = str(ace.get("ace_id"))
			var descriptor: ACEDescriptor = ACERegistry.find_descriptor(str(ace.get("provider_id")), ace_id)
			if descriptor == null:
				continue
			var params: Dictionary = ace.get("params") if ace.get("params") is Dictionary else {}
			for name_text: String in EventSheetVariableOwners.variable_reference_values(descriptor.params, params):
				# A qualified spelling (`Game.Score`) is somebody else's declaration, and this sheet's
				# own list is the wrong place to look for it - the same guard the row makes.
				if not EventSheetIdentifierRules.is_valid(name_text):
					continue
				# A local, a parameter or a loop's item is a name the line may use and no member list holds -
				# the canvas settles WHICH body owns it, and the audit, which must never accuse a working
				# line, settles for "declared somewhere in this sheet".
				if locals.has(name_text):
					continue
				var unknown: Dictionary = EventSheetVariableOwners.unknown_note(entries, name_text, owner, host_sheet)
				if not unknown.is_empty():
					_add(findings, "error", "unknown-variable", sheet_path, str(unknown.get("note", "")))
					continue
				var mismatch: Dictionary = EventSheetViewportRowBuilder.variable_mismatch_note(
					EventSheetVariableOwners.find(entries, name_text), ace_id)
				if not mismatch.is_empty():
					_add(findings, "warning", "variable-type-mismatch", sheet_path, str(mismatch.get("note", "")))
		_scan_variable_notes(event.sub_events, sheet_path, entries, owner, findings, host_sheet, locals)


## A note row carrying Godot's own error text, pasted raw. The runtime-error strip already re-says
## every failure in the sheet's words, so a note that still speaks engine ("Invalid call.
## Nonexistent function…") is a wall someone hit and then stored - the finding points at it so it
## can be re-said as the row would say it, or fixed and deleted. A note, never an error: the sheet
## compiles fine, it just talks to its reader in the wrong language.
static func check_raw_error_notes(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet != null:
			_scan_raw_error_notes(sheet.events, sheet_path, findings)


static func _scan_raw_error_notes(rows: Array, sheet_path: String, findings: Array[Dictionary]) -> void:
	for entry: Variant in rows:
		if entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_scan_raw_error_notes(group.events if not group.events.is_empty() else group.rows,
				sheet_path, findings)
			continue
		if entry is EventRow:
			_scan_raw_error_notes((entry as EventRow).sub_events, sheet_path, findings)
			continue
		if not (entry is CommentRow):
			continue
		var comment: CommentRow = entry as CommentRow
		if EventSheetRuntimeErrorWords.looks_like_engine_error(comment.text):
			_add(findings, "info", "raw-error-note", sheet_path,
				"A note here is Godot's own error text (\"%s…\") - re-say it in the sheet's words, or fix the cause and delete it." % comment.text.strip_edges().left(60))


## A `#region` fence with no partner, in the same words the row shows under the orphan itself.
## A warning, never an error: the file still compiles, and the fence only fails to fold.
static func check_region_fences(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet != null:
			_scan_region_fences(sheet.events, sheet_path, findings)


## Fences pair WITHIN one container, which is why every group body is walked as its own list - the
## same walk the canvas folds by, so the Doctor and the row can never disagree about what is orphaned.
static func _scan_region_fences(container: Array, sheet_path: String, findings: Array[Dictionary]) -> void:
	var pairing: Dictionary = EventSheetRegionFacts.pairing(container)
	for opener_index: int in (pairing.get("orphan_openers", []) as Array):
		_add(findings, "warning", "region-fence", sheet_path,
			EventSheetRegionFacts.unclosed_note(container[opener_index]))
	for _closer_index: int in (pairing.get("orphan_closers", []) as Array):
		_add(findings, "warning", "region-fence", sheet_path, EventSheetRegionFacts.unopened_note())
	for entry: Variant in container:
		if entry is EventGroup:
			_scan_region_fences(EventSheetGroupFacts.children(entry as EventGroup), sheet_path, findings)


static func _scan_param_types(event: EventRow, sheet_path: String, findings: Array[Dictionary]) -> void:
	var aces: Array = []
	aces.append_array(event.conditions)
	aces.append_array(event.actions)
	if event.trigger != null:
		aces.append(event.trigger)
	for ace: Variant in aces:
		if not (ace is ACECondition or ace is ACEAction):
			continue
		var descriptor: ACEDescriptor = ACERegistry.find_descriptor(str(ace.get("provider_id")), str(ace.get("ace_id")))
		if descriptor == null:
			continue
		var params: Dictionary = ace.get("params") if ace.get("params") is Dictionary else {}
		for param: ACEParam in descriptor.params:
			var mismatch: String = literal_type_mismatch(str(param.type_name), str(params.get(param.id, "")))
			if not mismatch.is_empty():
				_add(findings, "info", "param-type", sheet_path,
					"%s's \"%s\" expects %s but holds %s - double-check the value." % [descriptor.get_list_name(), param.id, str(param.type_name), mismatch])
	for sub: Variant in event.sub_events:
		if sub is EventRow:
			_scan_param_types(sub as EventRow, sheet_path, findings)


## "" when fine; otherwise a short description of the wrong literal. Judges ONLY
## unambiguous whole-value literals against float/int/bool declarations.
static func literal_type_mismatch(declared_type: String, value: String) -> String:
	var trimmed: String = value.strip_edges()
	if trimmed.is_empty():
		return ""
	var is_quoted: bool = trimmed.length() >= 2 and trimmed.begins_with("\"") and trimmed.ends_with("\"") and not trimmed.trim_prefix("\"").trim_suffix("\"").contains("\"")
	var is_bool: bool = trimmed == "true" or trimmed == "false"
	var is_number: bool = trimmed.is_valid_float()
	match declared_type:
		"float", "int":
			if is_quoted:
				return "a quoted string (%s)" % trimmed
			if is_bool:
				return "a bool (%s)" % trimmed
		"bool":
			if is_quoted:
				return "a quoted string (%s)" % trimmed
			if is_number:
				return "a number (%s)" % trimmed
	return ""


## The movement packs' gravity_angle rotates the whole movement frame, but Platformer
## Pathfinding plans in a straight-down frame (the graph, jump arcs, and steering are all
## screen x/y) - rotated-gravity paths come out wrong. Advisory: the angle in the scene
## might belong to a Bullet arc instead, so this only asks the author to check.
static func check_rotated_gravity_pathfinding(findings: Array[Dictionary]) -> void:
	for scene_path: String in _list_files_with_extension("tscn"):
		var scene_text: String = source_of(scene_path)
		if scene_text.contains("gravity_angle") and scene_text.contains("platformer_pathfinding"):
			_add(findings, "info", "rotated-gravity-pathfinding", scene_path,
				"This scene sets a gravity_angle and uses Platformer Pathfinding, which plans with straight-down gravity - if the angle is on the movement pack, planned paths will be wrong.")


## Whether one @ace_requires entry is satisfied: "autoload:Name" checks Project Settings,
## "pack:folder" checks the installed pack folders, and a bare name checks engine AND
## project global classes (ClassDB alone doesn't know user class_names).
static func _requirement_present(requirement: String) -> bool:
	if requirement.begins_with("autoload:"):
		return ProjectSettings.has_setting("autoload/%s" % requirement.trim_prefix("autoload:").strip_edges())
	if requirement.begins_with("pack:"):
		var folder: String = requirement.trim_prefix("pack:").strip_edges()
		for script_path: String in EventSheetAddonScanner.list_addon_scripts():
			if script_path.begins_with("res://eventsheet_addons/%s/" % folder):
				return true
		return false
	if ClassDB.class_exists(requirement):
		return true
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if str(entry.get("class", "")) == requirement:
			return true
	return false


## The class whose members a sheet's variables share a script with, and the class whose member a name
## shadows. The rule lives with the variables, so asking it does not compile this file.
static func variable_scope_class(sheet: EventSheetResource) -> String:
	return EventSheetVariableOwners.variable_scope_class(sheet)


static func shadowed_member_class(sheet: EventSheetResource, variable_name: String) -> String:
	return EventSheetVariableOwners.shadowed_member_class(sheet, variable_name)


## Variables shadowing host members break the generated script at load (duplicate
## member) - error tier: the game cannot run until the variable is renamed.
static func check_shadowed_variables(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		for row: Dictionary in declared_variables(sheet):
			var variable_name: String = str(row.get("name", ""))
			var owner_class: String = shadowed_member_class(sheet, variable_name)
			# For a script Godot is the judge: a name its parent class has as a METHOD (`set_name` on a
			# Resource) loads without complaint, so only a script the engine refuses to load is accused.
			if not owner_class.is_empty() and _is_script(sheet_path) and GdSheets.script_loads(sheet_path):
				owner_class = ""
			if not owner_class.is_empty():
				_add(findings, "error", "shadowed-variable", sheet_path,
					Articles.agree_article("Variable \"%s\" shadows a %s member - the %s can't load. Rename Everywhere… fixes every reference." % [
						variable_name, owner_class, "script" if _is_script(sheet_path) else "generated script"], owner_class))


## A generated vocabulary doc is a promise to the team - once one exists, the doctor
## notes when it no longer matches what the project actually publishes. Opt-in by
## design: no doc, no note.
## Sheets emit tr() calls (globe-marked params / Translate ACEs) but the project has no
## translations configured - the calls will look up nothing at runtime. Advisory: point
## at Godot's own pipeline (POT generation reads the compiled .gd; catalogs register in
## Project Settings > Localization). Checked against the compiled OUTPUT text, so both
## .gd-backed and .tres-backed sheets are covered by the same scan.
static func check_untranslated_project(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	if not (ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray()) as PackedStringArray).is_empty():
		return
	for sheet_path: String in sheet_paths:
		var output_path: String = output_path_for(sheet_path)
		if not FileAccess.file_exists(output_path):
			continue
		var output_text: String = source_of(output_path)
		if _translates_text(output_text):
			_add(findings, "info", "l10n", sheet_path,
				"This sheet translates text (tr / Set Language) but the project has no translations registered - generate a POT (Project Settings > Localization > POT Generation, add the compiled .gd), translate it, and add the catalog under Localization > Translations.")
			return


## `check_untranslated_project`, a sheet at a time with a frame between turns: the same findings.
static func check_untranslated_project_in_turns(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	if not (ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray()) as PackedStringArray).is_empty():
		return
	for sheet_path: String in sheet_paths:
		await breathe()
		var output_path: String = output_path_for(sheet_path)
		if not FileAccess.file_exists(output_path):
			continue
		var output_text: String = source_of(output_path)
		if _translates_text(output_text):
			_add(findings, "info", "l10n", sheet_path,
				"This sheet translates text (tr / Set Language) but the project has no translations registered - generate a POT (Project Settings > Localization > POT Generation, add the compiled .gd), translate it, and add the catalog under Localization > Translations.")
			return


## True when a script's code translates text or sets the language. `str("` ends in `tr("`, so the calls are
## matched as whole words, outside strings and comments.
static func _translates_text(source: String) -> bool:
	if source.contains("TranslationServer.set_locale"):
		return true
	return _mentions_translation_call(source) and _mentions_translation_call(EventSheetMistakeFindings.code_only(source))


## THE LOCALISATION GATE the two checks below share, and the reason they can never argue with the
## check above. check_untranslated_project fires only while the project has NO catalog registered
## ("you translate but nothing is installed"); these two fire only once one IS registered ("you have
## begun localising, so here is what is still English"). The two halves are mutually exclusive, and a
## project that never localises at all gets neither - which is the point, because most Godot games
## ship in one language on purpose and every finding they would get is noise.
static func _project_has_translation_catalogs() -> bool:
	return not (ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray()) as PackedStringArray).is_empty()


## Player-facing text that was never marked translatable. The globe on a string parameter defaults to
## OFF, which is correct - most params are node paths, group names, animation names and amounts - and
## the cost of that default is that "we will localise later" fails SILENTLY: the string ships as a
## bare literal, Godot's POT generation (which reads tr() calls out of the compiled .gd) never sees
## it, and the bug surfaces months later as one English line in an otherwise translated menu.
##
## NOT CRYING WOLF IS THE WHOLE FEATURE, so the accusation is narrow on every axis at once:
##   - it fires ONLY once the project has a translation catalog registered (the gate above);
##   - it reads the EMITTED SCRIPTS, for the reason check_save_key_symmetry documents - `.gd` is the
##     default sheet format while list_project_sheets() finds only `.tres`, and the literal is in the
##     emitted code either way;
##   - a literal is judged ONLY where it reaches a TEXT SINK (an assignment into text / tooltip_text
##     / placeholder_text / bbcode_text, a set_text-family call, a Dialogue Kit queued line). A node
##     path, a group name, an animation name, an input action or a print / push_error message never
##     reaches one, so translating an identifier - which breaks lookups, as the guide says - can
##     never be suggested here;
##   - a sink line that already mentions tr() or tr_n() is skipped whole, so a partly-marked line is
##     never nagged about its remaining fragment;
##   - a value that is not TEXT is skipped: empty, a number, anything holding a "/" (a path or a node
##     path), and anything without two consecutive letters ("%d", ":", "00:00", "[b][/b]");
##   - a receiver-less `text = "..."` in a script that declares its own `text` variable is an ordinary
##     string being built, not a property write, and is never accused;
##   - and a string the project ALREADY marks somewhere - it appears inside a tr() call in any script,
##     or it is a key in a real translation catalog .csv (columns that name languages, checked against
##     the engine's own locale table, never just any spreadsheet) - is never accused, because a Control
##     auto-translates its own text at display time, so that string genuinely does translate.
## Info tier: advisory, never fails CI. One finding per script, naming the strings, because a menu
## script would otherwise produce twenty.
static func check_unmarked_player_text(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	if not _project_has_translation_catalogs():
		return
	var known: Dictionary = _catalog_keys()
	var candidates: Dictionary = {}
	for script_path: String in _project_scripts():
		# A pack is shipped vocabulary the project author did not write and cannot usefully edit.
		if script_path.begins_with("res://eventsheet_addons/"):
			continue
		var source: String = source_of(script_path)
		if source.is_empty():
			continue
		for marked: String in marked_translation_literals(source):
			known[marked] = true
		var unmarked: PackedStringArray = unmarked_player_text(source)
		if not unmarked.is_empty():
			candidates[script_path] = unmarked
	var paths: Array = candidates.keys()
	paths.sort()
	for script_path: String in paths:
		var reportable: PackedStringArray = PackedStringArray()
		for literal: String in candidates[script_path] as PackedStringArray:
			if not known.has(literal):
				reportable.append(literal)
		if reportable.is_empty():
			continue
		_add(findings, "info", "l10n-unmarked", script_path,
			"%s shown to the player %s not marked translatable (%s). Godot's POT generation only sees text inside tr(), so these never reach the translator and ship in one language. In a sheet, right-click the action > Edit Action and click the globe beside the field (it ships the value as tr(\"...\")); in hand-written code wrap the string in tr(). Ignore a string that is never read as words." % [
				("%d strings" % reportable.size()) if reportable.size() > 1 else "1 string",
				"are" if reportable.size() > 1 else "is",
				_quoted_sample(reportable)])


## Text that stays in the OLD language after Set Language - the most-reported localisation bug in any
## engine, and a silent one. Godot re-translates an auto-translated Control for free, so a title typed
## into the SCENE follows the switch; a label an EVENT filled from tr() holds the string tr() returned
## at the time, and keeps the old language until the scene is loaded again. (Verified on 4.7: a
## Label's text assigned from a tr() result does not change when the locale changes, while the same
## Label's measured size DOES follow the locale when its text is a bare source string.)
##
## It is decidable from emitted code, which is what makes it worth shipping: a script assigns text
## from a tr() value and the script has no translation-changed handler ANYWHERE. The clean patterns it
## must never accuse, each one silenced deliberately:
##   - a script that already reacts (it mentions NOTIFICATION_TRANSLATION_CHANGED, or a custom
##     language_changed / locale_changed signal) - which includes the exact shape this finding
##     recommends, so the check can never accuse its own fix;
##   - an assignment inside _process / _physics_process / _draw / _notification, which re-runs on its
##     own and therefore cannot go stale;
##   - a script that never assigns text from tr() at all - a bare literal is the other check's
##     business, because a Control auto-translates that one at display time.
## Info tier, one finding per script, naming the functions that fill the text.
static func check_stale_translated_labels(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	if not _project_has_translation_catalogs():
		return
	for script_path: String in _project_scripts():
		if script_path.begins_with("res://eventsheet_addons/"):
			continue
		var source: String = source_of(script_path)
		if source.is_empty():
			continue
		var stale: PackedStringArray = stale_translated_text_functions(source)
		if stale.is_empty():
			continue
		_add(findings, "info", "l10n-stale-label", script_path,
			"This script fills text from tr() in %s, but nothing here runs again when the language changes - so those labels keep the OLD language until the scene is loaded again (text typed into the scene follows a switch by itself; text an event filled does not). Add an On Language Changed event that re-runs them: right-click the actions > Extract All Actions to Function…, then Add Event > Translation > On Language Changed > Call Function. Ignore this if the whole screen is rebuilt after a language switch." % _function_list(stale))


## The property names an assignment must land on to count as player-facing TEXT. Deliberately short:
## every one of them is a Control property the engine itself auto-translates, so a string arriving
## here is being SHOWN, not used as an identifier. Longest first, so the alternation cannot match
## `text` inside `bbcode_text`.
const _TEXT_SINK_PROPERTIES: PackedStringArray = ["placeholder_text", "tooltip_text", "bbcode_text", "text"]

## Setter calls that are the same sink written as a method.
const _TEXT_SINK_METHODS: PackedStringArray = ["set_placeholder_text", "set_tooltip_text", "set_text", "append_text", "add_text"]

## Functions that re-run on their own, so text they fill can never be stale.
const _SELF_REFRESHING_FUNCTIONS: PackedStringArray = ["_process", "_physics_process", "_draw", "_notification"]

## Evidence that a script already reacts to a language switch. The engine has no locale-changed
## SIGNAL (which is why On Language Changed compiles to the _notification virtual), so a project that
## routes its own signal instead is recognised by name rather than being accused of the bug it solved.
const _REFRESH_MARKERS: PackedStringArray = ["NOTIFICATION_TRANSLATION_CHANGED", "language_changed", "locale_changed"]


## The player-facing string literals one script SOURCE shows without marking translatable. Pure (text
## in, strings out) so the whole rule is pinned without planting an unmarked fixture in this project -
## which would make the Doctor report on this repo forever, the exact noise the check exists to avoid.
static func unmarked_player_text(source: String) -> PackedStringArray:
	var unmarked: PackedStringArray = PackedStringArray()
	# Comments are stripped BEFORE the cheap substring gate too, so a script whose only "text" is the
	# word inside a comment is not treated as a text sink at all.
	var scanned: String = _without_comment_lines(source)
	if not _has_text_sink(scanned):
		return unmarked
	var declared: Dictionary = _declared_text_locals(scanned)
	var seen: Dictionary = {}
	for line: String in scanned.split("\n"):
		var stripped: String = line.strip_edges()
		if stripped.is_empty():
			continue
		for literal: String in _sink_literals(stripped, declared):
			if seen.has(literal) or not _is_player_text(literal):
				continue
			seen[literal] = true
			unmarked.append(literal)
	return unmarked


## Every string one source ALREADY marks translatable - the literal inside a tr() / tr_n() call. This
## is the corpus that keeps the check quiet about a key another sheet (or another line) translates:
## the Control auto-translates its own text at display time, so a literal the catalog knows really
## does reach the player in their language.
static func marked_translation_literals(source: String) -> PackedStringArray:
	var marked: PackedStringArray = PackedStringArray()
	if not source.contains("tr("):
		return marked
	var scanned: String = _without_comment_lines(source)
	for found: RegExMatch in _cached_regex("\\btr(?:_n)?\\(\\s*\"").search_all(scanned):
		var literals: PackedStringArray = _string_literals_in(scanned.substr(found.get_end() - 1))
		if not literals.is_empty():
			marked.append(literals[0])
	return marked


## The functions in one source that fill text from tr() while nothing in the script reacts to a
## language switch. Pure, and empty for every clean shape (see check_stale_translated_labels).
static func stale_translated_text_functions(source: String) -> PackedStringArray:
	var stale: PackedStringArray = PackedStringArray()
	# EVERY rule here reads the comment-stripped source, the markers included. Testing the raw text
	# for them let one comment ("handle language_changed one day") switch the whole check off for the
	# script - and a project mid-localisation is exactly where that TODO gets written.
	var scanned: String = _without_comment_lines(source)
	if not scanned.contains("tr(") or not _has_text_sink(scanned):
		return stale
	for marker: String in _REFRESH_MARKERS:
		if scanned.contains(marker):
			return stale
	var declared: Dictionary = _declared_text_locals(scanned)
	var declaration: RegEx = _cached_regex("^(?:static\\s+)?func\\s+([A-Za-z_][A-Za-z0-9_]*)")
	var current_function: String = ""
	var seen: Dictionary = {}
	for line: String in scanned.split("\n"):
		var stripped: String = line.strip_edges()
		if stripped.is_empty():
			continue
		var declaring: RegExMatch = declaration.search(stripped)
		if declaring != null:
			current_function = declaring.get_string(1)
			continue
		if current_function.is_empty() or _SELF_REFRESHING_FUNCTIONS.has(current_function):
			continue
		if seen.has(current_function) or not _translates_into_text_sink(stripped, declared):
			continue
		seen[current_function] = true
		stale.append(current_function)
	return stale


## Whether a source touches a text sink at all - one substring scan that skips the great majority of
## scripts before any regex runs.
static func _has_text_sink(source: String) -> bool:
	for property_name: String in _TEXT_SINK_PROPERTIES:
		if source.contains(property_name):
			return true
	return source.contains("queue_line(")


## The string literals ONE line hands to a text sink, or none. A line that already mentions tr() is
## skipped whole: the author is translating there, and nagging about the remaining fragment of a
## partly-marked line is exactly the alert fatigue that gets a check switched off.
static func _sink_literals(stripped_line: String, declared: Dictionary = {}) -> PackedStringArray:
	if _mentions_translation_call(stripped_line):
		return PackedStringArray()
	var assigned: String = _text_sink_assignment(stripped_line, declared)
	if not assigned.is_empty():
		return _string_literals_in(assigned)
	var called: RegExMatch = _cached_regex("\\.(?:%s)\\(" % "|".join(_TEXT_SINK_METHODS)).search(stripped_line)
	if called != null:
		return _judged_arguments(_call_arguments(stripped_line.substr(called.get_end())))
	# Dialogue Kit queues a SPEAKER and a LINE. The speaker is an id the game matches on, so the
	# first argument is never judged - and the split is on real arguments, so a comma inside the
	# speaker's own name cannot shift which one is which.
	var queued: RegExMatch = _cached_regex("\\.queue_line\\(").search(stripped_line)
	if queued == null:
		return PackedStringArray()
	var queued_arguments: PackedStringArray = _call_arguments(stripped_line.substr(queued.get_end()))
	return _literals_in_all(queued_arguments.slice(1)) if queued_arguments.size() > 1 else PackedStringArray()


## The literals a sink CALL is judged on. Control.set_text takes exactly ONE argument, so a call handed
## two is somebody else's set_text - HUD Kit's set_text(label_name, text) is the shipped example - and
## its leading argument is an identifier a translator must never be offered. Splitting real arguments
## rather than quotes is what makes that safe: set_text("Score: %s" % [name]) is ONE argument, so the
## format string is still judged, while set_text("StatusLabel", "Ready") is two and only "Ready" is.
static func _judged_arguments(arguments: PackedStringArray) -> PackedStringArray:
	return _literals_in_all(arguments.slice(1) if arguments.size() > 1 else arguments)


static func _literals_in_all(arguments: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for argument: String in arguments:
		found.append_array(_string_literals_in(argument))
	return found


## One call's argument list, split on the commas that are actually at the TOP level of it: a comma
## inside a string, a nested call, an array or a dictionary does not separate arguments. Reading stops
## at the call's own closing bracket, so a second call later on the same line cannot leak in.
static func _call_arguments(after_open_bracket: String) -> PackedStringArray:
	var arguments: PackedStringArray = PackedStringArray()
	var current: String = ""
	var depth: int = 0
	var index: int = 0
	while index < after_open_bracket.length():
		var character: String = after_open_bracket[index]
		if character == "\"":
			var literal_end: int = _end_of_literal(after_open_bracket, index)
			current += after_open_bracket.substr(index, literal_end - index)
			index = literal_end
			continue
		if character == "(" or character == "[" or character == "{":
			depth += 1
		elif character == ")" and depth == 0:
			break
		elif character == ")" or character == "]" or character == "}":
			depth -= 1
		elif character == "," and depth == 0:
			arguments.append(current)
			current = ""
			index += 1
			continue
		current += character
		index += 1
	if not current.strip_edges().is_empty():
		arguments.append(current)
	return arguments


## The index one past the double-quoted literal starting at `start`, or the end of the text when the
## quote is never closed (a multi-line literal), so the scan always makes progress.
static func _end_of_literal(text: String, start: int) -> int:
	var index: int = start + 1
	while index < text.length():
		if text[index] == "\\":
			index += 2
			continue
		if text[index] == "\"":
			return index + 1
		index += 1
	return text.length()


## Whether one line assigns a tr() value into a text sink - the stale-label shape.
static func _translates_into_text_sink(stripped_line: String, declared: Dictionary = {}) -> bool:
	if not _mentions_translation_call(stripped_line):
		return false
	var assigned: String = _text_sink_assignment(stripped_line, declared)
	if not assigned.is_empty():
		return _mentions_translation_call(assigned)
	return _cached_regex("\\.(?:%s)\\(" % "|".join(_TEXT_SINK_METHODS)).search(stripped_line) != null


## Whether a fragment really calls tr(), tr_n() or a node's atr(). It has to be a WORD boundary and not a substring
## scan, because `str(` ends in `tr(` - and the plugin's own Set Text emits `text = str({value})`, so
## a plain `contains("tr(")` reads EVERY Set Text row as already translated and silently switches both
## checks off on exactly the sink they were built for. `.tr(` (String.tr on a variable) counts too.
static func _mentions_translation_call(text: String) -> bool:
	if not (text.contains("tr(") or text.contains("tr_n(")):
		return false
	return _cached_regex("(?:^|[^A-Za-z0-9_])a?tr(?:_n)?\\(").search(text) != null


## The right-hand side of a `<node>.text = ...` assignment, or "" when the line is not one.
##
## The optional `<receiver>.` prefix is what tells a real property write from a DECLARATION:
## `$Title.text = "x"` and a host-scoped `text = "x"` both match, while `var text = "x"` and
## `var label_text = "x"` cannot, because with no dot in front the property name would have to start
## the line. `+=` counts (appending to a label is still filling it); `==`, `!=`, `<=` and `>=` cannot,
## so a comparison is never read as a write.
##
## THE RECEIVER MUST LOOK LIKE A NODE, and that narrowing is the difference between a check people
## keep switched on and one they mute. `text` is an extremely common field name on ordinary data
## objects - this plugin's own comment rows have one - and `row.text = "short note"` is not player
## text at all. Nothing in a source file says which class `row` is, so only receivers that are
## SYNTACTICALLY a node are judged: `$Path`, `%Unique`, a get_node()/find_child() call, `self`, or no
## receiver at all (the host, which for a Set Text row is the Control the sheet is attached to). A
## label reached through a plain variable is missed on purpose: missing one costs silence, accusing a
## working game costs the whole check.
static func _text_sink_assignment(stripped_line: String, declared: Dictionary = {}) -> String:
	var found: RegExMatch = _cached_regex("^(?:([^=\\n]*)\\.)?(%s)\\s*\\+?=(?!=)\\s*(.+)$" % "|".join(_TEXT_SINK_PROPERTIES)).search(stripped_line)
	if found == null or not _is_node_receiver(found.get_string(1)):
		return ""
	if found.get_string(1).strip_edges().is_empty() and declared.has(found.get_string(2)):
		# A receiver-less `text = ...` is the HOST's property - unless this script declares its own
		# `text` variable or parameter, in which case the very same line is an ordinary string being
		# built (`var text := ""` further up, then `text = "Report for the day"`). The declaration is
		# the only thing that tells the two apart, and accusing a working script is what gets a check
		# muted for good.
		return ""
	return found.get_string(3)


## The sink property names this source declares as ORDINARY variables - `var text`, `const text`, or
## a parameter called `text`. Narrow on purpose: it only ever silences the receiver-less form above,
## so `$Label.text = "..."` in the same script is judged exactly as it was.
static func _declared_text_locals(source: String) -> Dictionary:
	var declared: Dictionary = {}
	for property_name: String in _TEXT_SINK_PROPERTIES:
		if not source.contains(property_name):
			continue
		var pattern: String = "(?:^|[^A-Za-z0-9_])(?:var|const)\\s+%s(?![A-Za-z0-9_])|[(,]\\s*%s\\s*[:=]" % [property_name, property_name]
		if _cached_regex(pattern).search(source) != null:
			declared[property_name] = true
	return declared


## Whether what stands in front of `.text` is a node rather than some other object holding a field of
## that name. Empty means the host itself.
static func _is_node_receiver(receiver: String) -> bool:
	var trimmed: String = receiver.strip_edges()
	if trimmed.is_empty() or trimmed == "self":
		return true
	if trimmed.begins_with("$") or trimmed.begins_with("%"):
		return true
	return _cached_regex("(?:^|[^A-Za-z0-9_])(?:get_node|get_node_or_null|get_child|find_child|get_parent)\\(").search(trimmed) != null


## Whether a literal reads as TEXT a player is meant to understand. Everything rejected here is
## rejected because translating it would be WRONG, not merely unnecessary: a number, a path or node
## path (a "/" anywhere), and anything without two consecutive letters - "%d", ":", "00:00",
## "[b][/b]" - are scaffolding, and a translator handed them would break the game.
##
## BBCode tags are stripped BEFORE those rules run, so "[b]Boss defeated[/b]" is judged on the words
## a player reads. Without that, the closing tag's own "/" makes every styled RichTextLabel line look
## like a file path - and styled lines are the ones most likely to be real prose. Stripping cannot
## rescue a path, because "res://save/slot1.tres" carries no brackets to strip.
static func _is_player_text(literal: String) -> bool:
	var trimmed: String = _cached_regex("\\[/?[^\\[\\]]*\\]").sub(literal.strip_edges(), "", true).strip_edges()
	if trimmed.is_empty() or trimmed.is_valid_float() or trimmed.contains("/"):
		return false
	return _cached_regex("[A-Za-z]{2}").search(trimmed) != null


## The double-quoted literals in a fragment of GDScript, unescaped only as far as the backslash pairs
## (a `\"` stops the scan from closing early; `\n` stays spelled the way the author typed it, so the
## finding quotes back what is really in the file). An UNTERMINATED quote yields nothing, which is how
## a multi-line string literal is skipped rather than half-read.
static func _string_literals_in(text: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var index: int = 0
	while index < text.length():
		if text[index] != "\"":
			index += 1
			continue
		index += 1
		var literal: String = ""
		var closed: bool = false
		while index < text.length():
			if text[index] == "\\" and index + 1 < text.length():
				literal += text.substr(index, 2)
				index += 2
				continue
			if text[index] == "\"":
				closed = true
				index += 1
				break
			literal += text[index]
			index += 1
		if closed:
			found.append(literal)
	return found


## Every source string a catalog .csv in the project already keys - its FIRST column, which is what
## Godot's CSV translation format keys by. A key the translator already holds is not missing text,
## whichever way it reached the label.
## A CATALOG, not merely a .csv. Godot's translation CSV names a language in every column after the
## first, and a language is checkable rather than guessable: get_locale_name hands back the code
## itself for something that is not one (checked on 4.7 - "de" reads "German", "price" reads
## "price"). Without this gate the FIRST COLUMN OF EVERY SPREADSHEET IN THE PROJECT became an
## allowlist: a designer's loot table keyed by item name, or a grid exported by this plugin's own
## "Export Grid to CSV…", would silence a real unmarked-text finding for every title it holds.
static func _is_catalog_header(header: PackedStringArray) -> bool:
	if header.size() < 2:
		return false
	for index: int in range(1, header.size()):
		var column: String = header[index].strip_edges()
		if column.is_empty():
			continue
		if column == "qps" or TranslationServer.get_locale_name(column) != column:
			return true
	return false


static func _catalog_keys() -> Dictionary:
	var keys: Dictionary = {}
	for csv_path: String in _list_files_with_extension("csv"):
		# A shipped pack carries its own UI vocabulary in a translations.csv beside it. Those are the
		# plugin's words, not the game's, and folding them in silences a genuine finding for every
		# word the two happen to share ("Play", "Settings", "Back").
		if csv_path.begins_with("res://eventsheet_addons/"):
			continue
		var file: FileAccess = FileAccess.open(csv_path, FileAccess.READ)
		if file == null:
			continue
		var header: PackedStringArray = file.get_csv_line()
		if not _is_catalog_header(header):
			file.close()
			continue
		while not file.eof_reached():
			var row: PackedStringArray = file.get_csv_line()
			if not row.is_empty() and not row[0].strip_edges().is_empty():
				keys[row[0]] = true
		file.close()
	return keys


## Up to four strings quoted for a finding, with the rest counted rather than listed - a menu script
## would otherwise produce a message nobody reads to the end. Long strings are cut so one paragraph
## of dialogue cannot swallow the message.
static func _quoted_sample(literals: PackedStringArray) -> String:
	var shown: PackedStringArray = PackedStringArray()
	for index: int in mini(literals.size(), 4):
		var literal: String = literals[index]
		shown.append("\"%s\"" % ((literal.left(40) + "...") if literal.length() > 40 else literal))
	if literals.size() > shown.size():
		shown.append("and %d more" % (literals.size() - shown.size()))
	return ", ".join(shown)


## Function names read as prose: "_ready()", "_ready() and refresh()", "a(), b() and c()".
static func _function_list(names: PackedStringArray) -> String:
	var called: PackedStringArray = PackedStringArray()
	for function_name: String in names:
		called.append("%s()" % function_name)
	if called.size() == 1:
		return called[0]
	return "%s and %s" % [", ".join(called.slice(0, called.size() - 1)), called[called.size() - 1]]


## Rows an import from another event-sheet editor could not spell. The importer switches each one
## off and writes its original words into the file, so the words are still there for a reader - but
## nobody reads a file top to bottom looking for them. This finds them and says how many.
##
## Info tier: an imported project is a work in progress, not a broken one.
static func check_imported_rows(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for script_path: String in _project_scripts():
		_check_imported_rows_one(script_path, findings)


## `check_imported_rows`, a file at a time with a frame between turns: the same findings, for an audit that must not hold the editor while thousands of files are read.
static func check_imported_rows_in_turns(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for script_path: String in _project_scripts():
		await breathe()
		_check_imported_rows_one(script_path, findings)


static func _check_imported_rows_one(script_path: String, findings: Array[Dictionary]) -> void:
	var source: String = source_of(script_path)
	if not source.contains(EventSheetForeignImporter.TALLY_PREFIX):
		return
	var pending: int = 0
	for line: String in source.split("
"):
		if line.begins_with(EventSheetForeignImporter.TALLY_PREFIX):
			pending += 1
	_add(findings, "info", "imported-row", script_path,
		"%s from an imported event sheet still switched off, with the original words beside %s. Each one needs the row that says the same thing here, or the shipped behaviour the note names. Delete the note once the row is back." % [
			("%d rows" % pending) if pending > 1 else "1 row",
			"them" if pending > 1 else "it"])


static func check_vocabulary_doc(findings: Array[Dictionary]) -> void:
	var path: String = EventSheetVocabularyDoc.doc_path()
	if not FileAccess.file_exists(path):
		return
	if source_of(path) != EventSheetVocabularyDoc.generate():
		_add(findings, "info", "vocabulary-doc", path,
			"Vocabulary doc is stale - regenerate via Tools → Vocabulary Doc… or tools/vocabulary_doc.gd.")


## A Godot group and the inheritance set of the same name are the two halves of one idea, and
## they drift: a script joins the "enemy" group without extending Enemy, and the first row that
## calls an Enemy function on it fails at runtime with "Invalid call". The check says which script,
## which group and which base class, once per stray.
##
## Read entirely from what the project already declares - its global class list, and the literal
## `add_to_group("x")` lines of the scripts on it - so nothing is instantiated and nothing is loaded.
## A group whose name matches no declared class is not a disagreement, it is just a group.
static func check_family_group_agreement(findings: Array[Dictionary]) -> void:
	var families: Dictionary = EventSheetFamilyFacts.project_families()
	if families.is_empty():
		return
	# The base a group name stands for, matched the way a reader matches them: by name, ignoring case.
	var base_by_group: Dictionary = {}
	for base: String in families:
		base_by_group[base.to_lower()] = base
	var walked_classes: int = 0
	for entry: Variant in ProjectSettings.get_global_class_list():
		var record: Dictionary = entry
		var class_text: String = str(record.get("class", "")).strip_edges()
		var path: String = str(record.get("path", ""))
		if class_text.is_empty() or path.is_empty():
			continue
		# A script is in a group only by saying add_to_group, so a script that never does is not read
		# line by line (the reading below is, for a class-heavy project, most of this section's time).
		walked_classes += 1
		await breathe_every(walked_classes)
		if not path.begins_with("res://addons/") and not source_of(path).contains("add_to_group("):
			continue
		var facts: Dictionary = EventSheetObjectFacts.script_facts(path)
		for group: Variant in (facts.get("families", PackedStringArray()) as PackedStringArray):
			var group_name: String = str(group).strip_edges()
			var base_name: String = str(base_by_group.get(group_name.to_lower(), ""))
			if base_name.is_empty() or base_name == class_text:
				continue
			var members: PackedStringArray = (families[base_name] as Dictionary).get(
				"members", PackedStringArray())
			if members.has(class_text):
				continue
			_add(findings, "warning", "family-group-drift", path,
				EventSheetFamilyFacts.stray_message(base_name, group_name, class_text, false))


## Everything in a sheet that can REFERENCE vocabulary: raw code, ACE param values and
## baked templates, pick filters, trigger args, local-variable defaults. Comments are
## deliberately excluded - mentioning a name in prose isn't usage.
static func _sheet_usage_text(sheet: EventSheetResource) -> String:
	var chunks: PackedStringArray = PackedStringArray()
	_collect_usage_text(sheet.events, chunks)
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction:
			var event_function: EventFunction = function_entry
			_collect_usage_text(event_function.events if not event_function.events.is_empty() else event_function.rows, chunks)
	return "\n".join(chunks)


static func _collect_usage_text(rows: Array, into: PackedStringArray) -> void:
	for row: Variant in rows:
		if row is RawCodeRow:
			into.append((row as RawCodeRow).code)
		elif row is EventGroup:
			var group: EventGroup = row
			_collect_usage_text(group.events if not group.events.is_empty() else group.rows, into)
		elif row is LocalVariable:
			into.append(str((row as LocalVariable).default_value))
		elif row is EventRow:
			var event: EventRow = row
			into.append(event.trigger_provider_id + " " + str(event.trigger_args))
			for ace: Variant in event.conditions + event.actions:
				if ace is RawCodeRow:
					into.append((ace as RawCodeRow).code)
				elif ace is Resource and ace.get("params") is Dictionary:
					into.append(str(ace.get("provider_id")) + " " + str(ace.get("codegen_template")))
					for value: Variant in (ace.get("params") as Dictionary).values():
						into.append(str(value))
			for pick: Variant in event.pick_filters:
				if pick is PickFilter:
					into.append((pick as PickFilter).collection_value + " " + (pick as PickFilter).predicate_expression)
			_collect_usage_text(event.sub_events, into)


## A control the project's scripts ask for that the Input Map does not have. `is_action_pressed("dash")`
## when there is no `dash` is the typo every beginner makes: it compiles, it prints nothing, and the
## key simply never works. The fix is one line in Project Settings, which is why the finding names it.
##
## This reads the project's `.gd` files as TEXT rather than the sheet model, because `.gd` is the
## default sheet format while list_project_sheets() only finds `.tres` - a model-based check would
## skip most real projects while looking like it works - and because a hand-written script that names
## a missing control is exactly as broken as a generated one.
static func check_unknown_input_actions(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	_report_unknown_input_actions(_missing_actions_among(_list_files_with_extension("gd")), findings)


## The same check in the editor, a script at a time with a frame between turns. The question is asked on the main
## thread (the Input Map is the engine's, not a worker's to read), and the scripts that earned a finding are opened as
## sheets on the lift worker before the findings are made, which open a sheet for each.
static func check_unknown_input_actions_in_turns(findings: Array[Dictionary]) -> void:
	var missing_by_script: Array = []
	for script_path: String in _list_files_with_extension("gd"):
		await breathe()
		missing_by_script.append_array(_missing_actions_among(PackedStringArray([script_path])))
	var earned: PackedStringArray = PackedStringArray()
	for entry: Variant in missing_by_script:
		earned.append(str((entry as Array)[0]))
	await prepare_sheets(earned)
	for entry: Variant in missing_by_script:
		await breathe()
		var script_path: String = str((entry as Array)[0])
		var missing: PackedStringArray = (entry as Array)[1]
		_add(findings, "warning", "unknown-input-action", script_path, _unknown_input_message(missing))
		findings[findings.size() - 1]["subject"] = missing[0]
		await _address_missing_control_in_turns(script_path, missing, findings[findings.size() - 1])


## The scripts among `paths` that name a control the Input Map does not have, as [[path, the names], ...]. Plain
## text and the project's settings in, so a worker thread may ask it.
static func _missing_actions_among(paths: PackedStringArray) -> Array:
	var found: Array = []
	for script_path: String in paths:
		# A pack's script names the controls a game is expected to add when it uses that pack, and is
		# not the reader's to fix: the finding belongs on the game's own scripts.
		if script_path.begins_with("res://eventsheet_addons/"):
			continue
		var source: String = source_of(script_path)
		if source.is_empty():
			continue
		var missing: PackedStringArray = PackedStringArray()
		var made: PackedStringArray = EventSheetInputMapFacts.declared_names_in(source)
		for action_name: String in EventSheetInputMapFacts.action_names_in(source):
			if not EventSheetInputMapFacts.has_action(action_name) and not made.has(action_name) \
					and not ProjectSettings.has_setting("input/%s" % action_name) \
					and not missing.has(action_name):
				missing.append(action_name)
		if not missing.is_empty():
			found.append([script_path, missing])
	return found


static func _report_unknown_input_actions(missing_by_script: Array, findings: Array[Dictionary]) -> void:
	for entry: Variant in missing_by_script:
		var script_path: String = str((entry as Array)[0])
		var missing: PackedStringArray = (entry as Array)[1]
		_add(findings, "warning", "unknown-input-action", script_path, _unknown_input_message(missing))
		# The control's own name, so the quick fix on the row can add it without reading the
		# message back out of English.
		findings[findings.size() - 1]["subject"] = missing[0]
		_address_missing_control(script_path, missing, findings[findings.size() - 1])


static func _unknown_input_message(missing: PackedStringArray) -> String:
	return "This script names controls the Input Map does not have: %s - the key will never fire and nothing will say so. Add it in Project ▸ Input Map, or fix the spelling." % ", ".join(missing)


## Gives a missing-control finding the row that names the control: its margin number, the near name the map
## has, and the row's own doors. Only scripts that earned the finding are opened as sheets. A script whose
## control no row can be found saying keeps the per-script finding it has.
static func _address_missing_control(script_path: String, missing: PackedStringArray, finding: Dictionary) -> void:
	var sheet: EventSheetResource = sheet_of(script_path)
	if sheet == null:
		return
	var numbers: Dictionary = margin_numbers_of(sheet)
	_apply_missing_address(finding, missing, numbers,
		load("res://addons/eventsheet/editor/interaction/mistake_findings.gd").findings(sheet, script_path))


## `_address_missing_control`, the sheet judged a stage at a time with a frame between, for a sheet large enough that
## judging it whole is more than a frame: the same address, made in turns.
static func _address_missing_control_in_turns(script_path: String, missing: PackedStringArray, finding: Dictionary) -> void:
	var sheet: EventSheetResource = sheet_of(script_path)
	if sheet == null:
		return
	var row_findings: Array[Dictionary] = await load("res://addons/eventsheet/editor/interaction/mistake_findings.gd").findings_in_turns(
		sheet, script_path, breathe)
	await breathe()
	_apply_missing_address(finding, missing, margin_numbers_of(sheet), row_findings)


static func _apply_missing_address(finding: Dictionary, missing: PackedStringArray, numbers: Dictionary, row_findings: Array) -> void:
	for row_finding: Dictionary in row_findings:
		if str(row_finding.get("kind", "")) != "input-action-not-in-map" or not missing.has(str(row_finding.get("subject", ""))):
			continue
		var event_row: Object = row_finding.get("event") as Object
		if event_row != null:
			finding["event"] = int(numbers.get(event_row.get_instance_id(), 0))
		finding["subject"] = str(row_finding.get("subject", ""))
		finding["to"] = str(row_finding.get("to", ""))
		finding["kind"] = "input-action-not-in-map"
		finding["lane"] = str(row_finding.get("lane", ""))
		finding["index"] = int(row_finding.get("index", -1))
		return


## Bindings changed at runtime but never saved. A rebind screen that calls
## `InputMap.action_add_event` without ever writing the result anywhere loses every remap the moment
## the game closes, and the player has to do it again on every launch. The one thing every first
## rebind screen forgets.
static func check_unsaved_rebindings(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for script_path: String in _list_files_with_extension("gd"):
		_check_unsaved_rebindings_one(script_path, findings)


## `check_unsaved_rebindings`, a file at a time with a frame between turns: the same findings, for an audit that must not hold the editor while thousands of files are read.
static func check_unsaved_rebindings_in_turns(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for script_path: String in _list_files_with_extension("gd"):
		await breathe()
		_check_unsaved_rebindings_one(script_path, findings)


static func _check_unsaved_rebindings_one(script_path: String, findings: Array[Dictionary]) -> void:
	var source: String = source_of(script_path)
	if not (source.contains("InputMap.action_add_event") or source.contains("InputMap.action_erase_events")):
		return
	# Anything that persists them counts: the sheet's own Save bindings, a ConfigFile, a save
	# file, or the project's settings written back.
	if source.contains("ConfigFile") or source.contains("save_settings") \
			or source.contains("ProjectSettings.save") or source.contains("store_var"):
		return
	_add(findings, "info", "unsaved-rebindings", script_path,
		"This script changes control bindings at runtime but never saves them - every remap is lost when the game closes. Add Save bindings after the rebind and Load bindings on start-up.")



## The global named Settings loading something that is not the Game Settings pack, while a script of the
## project uses the pack's rows. The rows emit `Settings.<method>(...)`, so with another script behind that
## name they call into it and find it missing the functions. Quiet on purpose: it speaks only when the
## global's script lacks a function the project calls, so a Settings global that really does answer the same
## calls is left alone. The pack's own scripts and the behaviour library are not the project's to fix.
const GAME_SETTINGS_PACK_PATHS: Array[String] = [
	"res://eventsheet_addons/game_settings/game_settings_addon.gd",
	"res://addons/eventsheet_library/game_settings/game_settings_addon.gd",
]


static func check_settings_global(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	if not ProjectSettings.has_setting("autoload/Settings"):
		return
	var held: String = str(ProjectSettings.get_setting("autoload/Settings")).trim_prefix("*")
	var pack_source: String = ""
	for pack_path: String in GAME_SETTINGS_PACK_PATHS:
		if FileAccess.file_exists(pack_path):
			pack_source = source_of(pack_path)
			break
	if pack_source.is_empty():
		return
	var held_source: String = source_of(held) if held.ends_with(".gd") else ""
	for script_path: String in _list_files_with_extension("gd"):
		if script_path.begins_with("res://eventsheet_addons/") or script_path.begins_with("res://addons/eventsheet_library/") or script_path == held:
			continue
		var message: String = settings_global_message(held, held_source, pack_source, source_of(script_path))
		if not message.is_empty():
			_add(findings, "info", "settings-global", script_path, message)
			return


## The note's words, or "" when there is nothing to say. `held` is where the Settings global points,
## `held_source` its text ("" when it is a scene), `pack_source` the Game Settings pack's text and
## `script_source` one script of the project. The pack's own public functions are read from its text, so a
## function added to the pack is covered with nothing to keep in step.
static func settings_global_message(held: String, held_source: String, pack_source: String, script_source: String) -> String:
	if held.ends_with("game_settings_addon.gd") or held_source.contains("class_name GameSettingsAddon"):
		return ""
	if held.ends_with(".tscn") and source_of(held).contains("game_settings_addon.gd"):
		return ""
	var function_regex: RegEx = RegEx.create_from_string("(?m)^func ([a-z][a-z0-9_]*)\\(")
	var pack_functions: PackedStringArray = PackedStringArray()
	for found: RegExMatch in function_regex.search_all(pack_source):
		pack_functions.append(found.get_string(1))
	if pack_functions.is_empty():
		return ""
	var calls: RegEx = RegEx.create_from_string("\\bSettings\\.(%s)\\(" % "|".join(pack_functions))
	var missing: bool = false
	var used: bool = false
	for found: RegExMatch in calls.search_all(script_source):
		used = true
		if held_source.is_empty() or not held_source.contains("func %s(" % found.get_string(1)):
			missing = true
	if not used or not missing:
		return ""
	return EventSheetL10n.translate("There is already a global named %s that loads %s, and it is not replaced.") % ["Settings", held]

## Sounds played with nothing for a player who cannot hear them to read. OPT IN: a project
## that has not decided to caption its audio would get one note per script for a decision it has not
## made, which is how a Doctor stops being read. Turn it on with `eventsheets/doctor/caption_sounds`
## and it names, per script, how many one-shot sounds are played beyond the captions it shows.
##
## Counted from the EMITTED code rather than from the sheets: `.gd` is the default sheet format, so a
## check built on the `.tres` sheet list would quietly skip most real projects while looking like it
## worked. `set_meta("__last_sfx"` is the one-shot Play Sound's own mark, which nothing else writes.
const CAPTION_SOUND_MARK := "set_meta(\"__last_sfx\""
const CAPTION_SHOW_MARK := "\"show_caption\""


static func _captions_wanted() -> bool:
	return bool(ProjectSettings.get_setting("eventsheets/doctor/caption_sounds", false))


static func check_caption_less_sounds(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	if not _captions_wanted():
		return
	for script_path: String in _list_files_with_extension("gd"):
		if script_path.begins_with("res://addons/") or script_path.begins_with("res://eventsheet_addons/"):
			continue
		var file: FileAccess = FileAccess.open(script_path, FileAccess.READ)
		if file == null:
			continue
		var source: String = file.get_as_text()
		file.close()
		var played: int = source.count(CAPTION_SOUND_MARK)
		if played == 0:
			continue
		var captioned: int = source.count(CAPTION_SHOW_MARK)
		if captioned >= played:
			continue
		_add(findings, "info", "caption-less-sound", script_path,
			"This script plays sounds with no caption (%d of them) - a player who cannot hear them is told nothing. Use Play Sound With Caption for the ones that carry information (a door, a reload, a warning), and leave the rest blank on purpose." % [played - captioned])


## The reading check, as a Doctor check on this project's own packs. Same rule as the Publish
## dialog and the shipped-pack gate, because it is the same function: a pack whose published
## conditions, actions or expressions do not read as sentences is named here with the fix, and
## carries its score until it passes. A note, never an error - a pack that does not read still
## works, it just does not keep the promise the sheet makes about itself.
static func check_pack_reading(findings: Array[Dictionary]) -> void:
	for pack: Dictionary in EventSheetPackCatalog.packs():
		var script_path: String = str(pack.get("path", ""))
		if script_path.is_empty():
			continue
		var result: Dictionary = EventSheetPackReadingCheck.check_script(script_path)
		if bool(result.get("reads", false)):
			continue
		var failures: Array = result.get("failures", [])
		var first: String = "" if failures.is_empty() else EventSheetPackReadingCheck.failure_line(failures[0])
		_add(findings, "info", "pack-reading", script_path,
			"%s reads %d%% - things that do not read as sentences: %d. First: %s" % [
				str(pack.get("name", "")), int(result.get("percent", 0)), failures.size(), first])
		findings[findings.size() - 1]["subject"] = str(pack.get("dir", ""))


## The spellings the installed packs teach the reader, where two of them answer to one line.
##
## A pack may say which hand-written lines its verbs are written as (`## @ace_lift_example`), so an
## opened file that used the pack before the sheet existed reads as the pack's own sentences instead
## of as the generic "call a method" row. Two packs can reasonably claim one line - a spelling is not
## owned by anybody - and the answer is well defined: the pack that comes first in folder order takes
## it. Well defined is not the same as expected, so the pack that lost is told here, by name, with the
## rule stated. Shadowing a BUILT-IN spelling is a different matter and is refused at pack-build time
## (tools/audit_addons.gd); those problems are surfaced here too, because a project can install a pack
## that never went through that gate.
static func check_pack_spellings(findings: Array[Dictionary]) -> void:
	for problem: String in EventForgePackSpellings.problems():
		_add(findings, "warning", "pack-spelling", EventForgePackSpellings.PACK_DIR, problem)
	for advisory: String in EventForgePackSpellings.advisories():
		_add(findings, "info", "pack-spelling", EventForgePackSpellings.PACK_DIR, advisory)


## A project that still carries the setting older versions wrote to switch packs off. Nothing reads
## it any more - every pack on disk is in the picker - so the packs it lists are back, and the
## setting is only clutter in project.godot. One quiet note, never per pack: deleting a pack's
## folder is how a pack is removed now, and version control undoes it.
static func check_old_disabled_packs_setting(findings: Array[Dictionary]) -> void:
	var listed: PackedStringArray = EventSheetPackCatalog.legacy_disabled_setting()
	if listed.is_empty():
		return
	_add(findings, "info", "old-disabled-packs-setting", "res://project.godot",
		"This project still has the old disabled-packs setting (%s, listing %s). It is ignored now, so those packs are back in the picker. To remove a pack, delete its folder under eventsheet_addons/ instead, then delete the setting." % [
			EventSheetPackCatalog.DISABLED_SETTING, ", ".join(listed)])


## The Project Settings switch the warning below names, and how many compute shaders it takes.
const THREADED_IMPORT_SETTING := "editor/import/use_multiple_threads"
const THREADED_SHADER_IMPORT_LIMIT := 2


## A project holding several compute shaders (`.glsl`, which the Post Kit pack ships six of) with
## import on several threads. Godot 4.7 can crash importing such files side by side: a first import
## of a fresh copy then stops part way, and every file after the shaders stays unimported until the
## editor is opened again. One warning naming the switch, and nothing at all with import on one
## thread or with fewer than two shaders.
static func check_threaded_shader_import(findings: Array[Dictionary]) -> void:
	var finding: Dictionary = threaded_shader_import_finding(
		bool(ProjectSettings.get_setting(THREADED_IMPORT_SETTING, true)), _list_files_with_extension("glsl"))
	if not finding.is_empty():
		findings.append(finding)


## The warning for one answer to the switch and one list of shaders, or {} - pure, so a test can hand
## it either.
static func threaded_shader_import_finding(threaded: bool, shaders: PackedStringArray) -> Dictionary:
	if not threaded or shaders.size() < THREADED_SHADER_IMPORT_LIMIT:
		return {}
	return {"severity": "warning", "check": "threaded-shader-import", "path": "res://project.godot",
		"message": EventSheetL10n.translate("%d compute shaders (.glsl) are imported on several threads at once, and Godot can crash part way through importing them, leaving the files after them unimported. Turn off Project Settings > Editor > Import > Use Multiple Threads.") % shaders.size(),
		"subject": THREADED_IMPORT_SETTING}


static func _list_files_with_extension(extension: String) -> PackedStringArray:
	# One walk per extension per audit, like the script listing: a dozen sections ask for the scenes or
	# the scripts and each walk is every directory of the project.
	# A copy each time: a packed array is shared by reference and a caller may append to what it gets.
	if _listed_by_extension.has(extension):
		return (_listed_by_extension[extension] as PackedStringArray).duplicate()
	var listed: PackedStringArray = _walk_files(_PLUGIN_DIRECTORIES, func(path: String) -> bool:
		return path.get_extension() == extension)
	# Held only while an audit is running, as `source_of` holds a text: a check asked on its own is
	# usually asked about a fixture written just after, and a listing kept from before it would never
	# name the file.
	if _run_in_progress:
		_listed_by_extension[extension] = listed
	return listed.duplicate()


## Calls to a behaviour verb that no longer exists - the ONE failure in this plugin that compiles
## green and breaks at game runtime.
##
## Renaming a provider's function changes the verb's identity, so every row that used it is orphaned.
## Nothing catches that today: EventSheetActionCodegen prefers the template BAKED onto the row at apply time
## over any registry lookup, so the sheet still emits `$Player/WeaponKit.fire(...)` with zero errors
## and zero warnings, and Godot only complains when the player pulls the trigger.
##
## This reads the EMITTED CALLS rather than the sheet model, for two reasons. The failure lives in
## the emitted code, so that is where it is true. And `.gd` is the default sheet format but
## list_project_sheets() only finds `.tres`, so a model-based check would miss most projects
## outright - while a generated sheet is deliberately indistinguishable from hand-written GDScript
## (the parity covenant), so there is no marker to filter on and no need for one: a script calling a
## member that its provider does not have is wrong whoever wrote it.
##
## CONSERVATISM IS THE FEATURE - a lint that cries wolf gets switched off, and a false positive here
## would accuse someone's working game of being broken. It reports ONLY when every one of these is
## true: the class name resolves to a provider script we actually found, that script parses, and the
## member is absent from its own API, its whole script-inheritance chain, AND its engine base class.
## Anything unresolved is silence.
##
## THE ONE KNOWN LIMITATION: this reads raw source, so a provider call written inside a STRING
## literal (a doc string, a code generator, a test fixture) looks exactly like a real one and is
## flagged. Telling them apart needs a real GDScript parse, which is a far larger machine than the
## problem justifies. Two smaller guards keep it honest instead - a node whose last path segment is
## not a known provider class is ignored outright, and the report names the file so a false hit is
## obvious at a glance rather than mysterious.
static func check_orphaned_provider_calls(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	var providers: Dictionary = _provider_member_index(sheet_paths)
	if providers.is_empty():
		return
	for script_path: String in _project_scripts():
		var source: String = source_of(script_path)
		if source.is_empty():
			continue
		for orphan: Dictionary in orphaned_calls_in_source(source, providers):
			# Refactor-following: when one current member is CLEARLY the renamed one, name it.
			# Silence when nothing is close or two candidates tie - a confident wrong guess
			# sends someone to fix a call that was never the problem.
			var hint: String = EventSheetRefactorFollow.rename_hint(str(orphan["member"]),
				EventSheetRefactorFollow.member_names(providers.get(str(orphan["provider"]), {})))
			if hint.is_empty():
				hint = " If the function was renamed, open Sheet > Custom Actions, select it under its new name and use \"Keep Old Name\" to add a stand-in."
			_add(findings, "error", "orphaned-verb", script_path,
				"%s.%s() does not exist on %s - the call still compiles but will fail at runtime.%s"
					% [str(orphan["provider"]), str(orphan["member"]), str(orphan["path"]).get_file(), hint])


## The four builtin triggers that bind to a signal the SHEET has to declare - On Failure Of, On
## Success Of, On Scene Spawned, On Data File Changed. The compiler is careful here: a sheet that
## never declared the signal still emits the handler, but emits no connection for it, so the script
## compiles perfectly and the event simply NEVER RUNS. That silence is the whole problem - the row
## sits on the canvas looking finished, the recovery branch under it never fires, and nothing
## anywhere says why. This check is the thing that says why.
##
## Emitted OUTPUT is the corpus on purpose, twice over: the failure lives in emitted code, and
## `sheet_paths` lists only `.tres` sheets while `.gd` is the default sheet format. Only generated
## scripts are judged, so a hand-written `_on_verb_failed` connected from somewhere else is never
## accused - the header is what tells the two apart.
const SHEET_DECLARED_TRIGGER_SIGNALS: Array[String] = [
	"verb_failed", "verb_succeeded", "scene_spawned", "data_file_changed",
]


static func check_sheet_signal_declarations(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for script_path: String in _project_scripts():
		var source: String = source_of(script_path)
		if source.is_empty():
			continue
		for signal_name: String in unconnected_trigger_signals(source):
			_add(findings, "warning", "undeclared-trigger-signal", script_path,
				"an event is headed by the %s trigger, but the sheet declares no %s signal - nothing connects the event, so it never runs. Add a Signal row for %s."
					% [signal_name, signal_name, signal_name])


## The pure half: the trigger handlers this generated source carries that nothing can ever call,
## because the signal they belong to was never declared. Kept separate so the rule can be pinned
## without planting a deliberately dead sheet in the project, which would make the Doctor report a
## finding on this repo forever - the very noise the check exists to avoid.
static func unconnected_trigger_signals(source: String) -> PackedStringArray:
	var missing: PackedStringArray = PackedStringArray()
	# begins_with, never contains: the generated header is always line one, and a file that merely
	# TALKS about the convention (this check's own test, for one) must not be read as code.
	if not source.begins_with("# AUTO-GENERATED by EventForge"):
		return missing
	for signal_name: String in SHEET_DECLARED_TRIGGER_SIGNALS:
		if not source.contains("func _on_%s(" % signal_name):
			continue
		if source.contains("signal %s(" % signal_name) or source.contains("signal %s
" % signal_name):
			continue
		if source.contains(".connect(_on_%s)" % signal_name):
			continue
		missing.append(signal_name)
	return missing


## The orphaned calls in one script's SOURCE, as {provider, member, path}. Pure, so the rule can be
## pinned without planting a deliberately broken fixture in the project - which would make the
## Doctor report an error on this repo forever, the very noise the check exists to avoid.
static func orphaned_calls_in_source(source: String, providers: Dictionary) -> Array[Dictionary]:
	var orphans: Array[Dictionary] = []
	# `$Player/WeaponKit.fire(` - a behaviour child node is named for its class, which is the
	# convention the compiler emits against. Also `__eventsheet_provider_Score.add(` for the
	# non-Node providers, where the prefix makes the class unambiguous.
	var node_call: RegEx = RegEx.new()
	node_call.compile("\\$([A-Za-z_][A-Za-z0-9_/]*)\\.([a-z_][A-Za-z0-9_]*)\\(")
	var provider_call: RegEx = RegEx.new()
	provider_call.compile("__eventsheet_provider_([A-Za-z_][A-Za-z0-9_]*)\\.([a-z_][A-Za-z0-9_]*)\\(")
	var reported: Dictionary = {}
	for regex: RegEx in [node_call, provider_call]:
		for found: RegExMatch in regex.search_all(source):
			var reference: String = found.get_string(1)
			# For a node path the LAST segment is the behaviour node, and therefore the class.
			var class_candidate: String = reference.get_slice("/", reference.get_slice_count("/") - 1)
			var member: String = found.get_string(2)
			# An unresolved class is silence: not knowing a thing is not evidence against it.
			if not providers.has(class_candidate):
				continue
			var entry: Dictionary = providers[class_candidate]
			if (entry["members"] as Dictionary).has(member):
				continue
			var key: String = "%s.%s" % [class_candidate, member]
			if reported.has(key):
				continue
			reported[key] = true
			orphans.append({"provider": class_candidate, "member": member, "path": str(entry["path"])})
	return orphans


## class name -> {members: Dictionary, path: String} for every provider script we can find and read.
## A class that does not resolve is simply absent, which is what keeps the check silent about code it
## does not understand.
static func _provider_member_index(sheet_paths: PackedStringArray) -> Dictionary:
	var candidate_paths: Dictionary = {}
	for pack_script: String in EventSheetAddonScanner.list_addon_scripts():
		candidate_paths[pack_script] = true
	for taught: Variant in ProjectSettings.get_setting("eventsheets/vocabulary/taught_provider_scripts", PackedStringArray()):
		candidate_paths[str(taught)] = true
	for sheet_path: String in sheet_paths:
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		for provider: Variant in sheet.ace_provider_scripts:
			candidate_paths[str(provider)] = true

	var index: Dictionary = {}
	for path: Variant in candidate_paths:
		var script_path: String = str(path)
		if not ResourceLoader.exists(script_path):
			continue
		var script: GDScript = load(script_path) as GDScript
		if script == null:
			continue
		# Matches how a provider id is derived (class_name, else the pascal-cased file name), so the
		# key here is the same string the compiler emitted into the call.
		var class_key: String = str(script.get_global_name())
		if class_key.is_empty():
			class_key = script_path.get_file().get_basename().to_pascal_case()
		if class_key.is_empty() or index.has(class_key):
			continue
		index[class_key] = {"members": _script_member_names(script), "path": script_path}
	return index


## Every name a call on this script could legitimately reach: its own methods, properties and
## signals, the same for every script it extends, and its engine base class through ClassDB. Missing
## any of those lanes would turn an ordinary `$Behaviour.queue_free()` into a false accusation.
static func _script_member_names(script: GDScript) -> Dictionary:
	var names: Dictionary = {}
	var current: GDScript = script
	while current != null:
		for method: Dictionary in current.get_script_method_list():
			names[str(method.get("name", ""))] = true
		for property: Dictionary in current.get_script_property_list():
			names[str(property.get("name", ""))] = true
		for signal_info: Dictionary in current.get_script_signal_list():
			names[str(signal_info.get("name", ""))] = true
		current = current.get_base_script() as GDScript
	var base_type: String = script.get_instance_base_type()
	if not base_type.is_empty() and ClassDB.class_exists(base_type):
		for method: Dictionary in ClassDB.class_get_method_list(base_type, false):
			names[str(method.get("name", ""))] = true
		for property: Dictionary in ClassDB.class_get_property_list(base_type, false):
			names[str(property.get("name", ""))] = true
		for signal_info: Dictionary in ClassDB.class_get_signal_list(base_type, false):
			names[str(signal_info.get("name", ""))] = true
	return names


## A file a merge left unresolved is an ERROR: it does not run, it does not compile, and the one
## thing worse than finding it here is finding it when the game will not start. Read off the raw
## source (a conflicted file has no model to load) and worded exactly as the conflict view offers
## the choice, so the finding and the window that fixes it say the same thing.
##
## THE SWEEP IS THE SAME TOTAL GUARD THE OPEN PATH USES, which is the half that was missing: a merge
## in trouble does not always leave a tidy region. A `>>>>>>>` left behind after the rest was
## resolved by hand, an interrupted rebase's `|||||||` - neither is a region, both are files that do
## not parse, and reading only well-formed regions answered "nothing to report" for every one of
## them. A file with regions keeps the wording the resolution view offers; a file with markers and no
## region gets the guard's own, because there is nothing there to pick between.
static func check_unresolved_conflicts(findings: Array[Dictionary]) -> void:
	for script_path: String in _project_scripts():
		var source: String = source_of(script_path)
		if EventSheetConflictRegions.has_conflicts(source):
			_add(findings, "error", "merge-conflict", script_path,
				EventSheetConflictRegions.doctor_message(EventSheetConflictRegions.find(source), script_path.get_file()))
			continue
		if not EventSheetConflictGuard.blocks(source):
			continue
		_add(findings, "error", "merge-conflict", script_path,
			EventSheetConflictGuard.doctor_message(script_path.get_file(),
				EventSheetConflictGuard.marker_line_numbers(source)))


## TWO ROWS DECLARING THE SAME BAKED LOCAL IN ONE SCOPE - the one thing that can go wrong with a
## `{uid}` token, and the only way it can happen now that a fresh one is drawn against every token
## the project already holds: two branches minted in parallel and a merge brought both in.
##
## Godot refuses such a file, loudly, the moment anything touches it. This says it plainly first,
## names the token and the function it is doubled in, and offers the one-click re-mint - an ordinary
## undoable sheet edit that renames ONE of the two and leaves everything else alone.
##
## An ERROR, because it is one: the file does not parse, so nothing that includes it runs.
##
## Read off the raw source rather than off a loaded sheet, for the same reason the conflict sweep is:
## a file in this state cannot be loaded, and a check that had to load it would go quiet on exactly
## the files it is for.
static func check_duplicate_local_tokens(findings: Array[Dictionary]) -> void:
	for script_path: String in _project_scripts():
		var source: String = source_of(script_path)
		if not source.contains("__"):
			continue
		for entry: Dictionary in EventSheetLocalTokens.duplicates_in(source):
			_add(findings, "error", EventSheetLocalTokens.CHECK_DUPLICATE_TOKEN, script_path,
				EventSheetLocalTokens.duplicate_message(entry))
			(findings[findings.size() - 1] as Dictionary)["subject"] = str(entry.get("token", ""))


## HOW THIS CHECKOUT STORES ITS SHEETS - a note, never a warning, and the only check here that reads
## something outside res://'s own files. Sheets are written with Unix endings on every platform, and
## a git configured to rewrite them on checkout turns every save into a whole-file diff and every
## merge into a conflict. The answer is one committed line, which the note shows.
##
## THIS PLUGIN NEVER WRITES GIT CONFIGURATION - not the config, not the attributes file. The note is
## a sentence and a line to copy, and a person puts it in their own diff.
static func check_sheet_line_endings(findings: Array[Dictionary]) -> void:
	var note: String = EventSheetLineEndings.project_note()
	if note.is_empty():
		return
	_add(findings, "info", EventSheetLineEndings.CHECK_ID, EventSheetLineEndings.ATTRIBUTES_FILE, note)


## PLUGIN READING HEALTH, and only in the editor's own repo. One note per role group of the
## editor's own source: how many of its files were read, what share of their rows say nothing of
## their own, and which file in the group reads worst - so the note is clickable straight into it.
##
## Notes, never warnings: this is the project's own dogfood measurement, not a fault in anybody's
## game, and a Doctor that accuses a working project of something gets switched off. Silent in every
## project but this one, which is the same rule the This-editor folder follows.
static func check_plugin_reading_health(findings: Array[Dictionary]) -> void:
	if not EventSheetThisEditor.folder_is_on():
		return
	for entry: Dictionary in EventSheetGenericRows.health_by_role(EventSheetThisEditor.entries()):
		_add(findings, "info", "plugin-reading-health", str(entry.get("worst_path", "")),
			EventSheetGenericRows.health_message(entry))


## Two shared sheets included into one script that both handle the SAME trigger. Both run, in
## include order, and the last one's answer is the one that lasts - which is invisible in the
## includer, because neither handler is written there. Info, not a warning: it is occasionally what
## someone meant, and a lint that accuses a working game gets switched off.
static func check_shared_sheet_includes(findings: Array[Dictionary]) -> void:
	var scripts: PackedStringArray = _project_scripts()
	var shared_by_class: Dictionary = {}
	var sources: Dictionary = {}
	for script_path: String in scripts:
		var source: String = source_of(script_path)
		sources[script_path] = source
		if not EventSheetSharedSheets.is_shared_sheet(source):
			continue
		var shared_class: String = EventSheetSharedSheets.class_name_of(source)
		if not shared_class.is_empty():
			shared_by_class[shared_class] = source
	if shared_by_class.is_empty():
		return
	for script_path: String in scripts:
		var source: String = str(sources[script_path])
		if EventSheetSharedSheets.is_shared_sheet(source):
			continue
		for message: String in EventSheetSharedSheets.duplicate_trigger_messages(source, shared_by_class):
			_add(findings, "info", "shared-sheet-includes", script_path, message)
		# A warning, unlike the clash above: a shared sheet included as the base whose tick this
		# script replaces without calling super has events that simply stop, and nothing else says so.
		for include: Dictionary in EventSheetSharedSheets.includes_in(source, shared_by_class):
			if str(include["wiring"]) != EventSheetSharedSheets.WIRING_BASE_CLASS:
				continue
			var shared_class: String = str(include["class"])
			for finding: Dictionary in EventSheetSharedSheets.base_not_reached(source, shared_class,
					str(shared_by_class[shared_class])):
				_add(findings, "warning", "shared-sheet-includes", script_path, str(finding["message"]))


## THE SKILL TREE ASSETS: the two ways a tree is wrong before it is ever played, and the
## one way it is pointless.
##
## A skill tree is a graph written as text, and text cannot check itself. A `requires` cell naming
## an id the tree does not hold makes a node permanently unreachable, and a cycle - a needs b, b
## needs a - makes a whole branch unreachable, with no error at run time either way: the unlock
## simply refuses forever, which reads as a balance decision rather than a typo. Both are errors,
## because neither has an innocent reading.
##
## The third is advisory: a node that grants nothing and whose id no script anywhere asks about
## costs points and changes the game in no way. That IS sometimes deliberate (a placeholder while a
## tree is being laid out), so it is a warning that names the node rather than a refusal.
##
## Assets are found by SHAPE rather than by class, so a tree still reports when the pack that reads
## it is not installed: a resource with a `nodes` or `skills` list, a `tree_name` and a `starting_points`.
static func check_skill_trees(findings: Array[Dictionary]) -> void:
	var sources: String = ""
	for asset_path: String in _skill_tree_assets():
		var asset: Resource = ResourceLoader.load(asset_path, "", ResourceLoader.CACHE_MODE_REUSE)
		if asset == null:
			continue
		if sources.is_empty():
			sources = _skill_tree_sources()
		check_skill_tree_rows(asset_path, skill_tree_rows_of(asset), sources, findings)


## A tree's skills as Dictionaries: the typed `nodes` first, then any older `skills` rows. A typed entry gives its
## exported fields by name, so the checks below read one shape whichever way the file keeps its rows.
static func skill_tree_rows_of(asset: Resource) -> Array:
	var out: Array = []
	for field: String in ["nodes", "skills"]:
		var held: Variant = asset.get(field)
		if not (held is Array):
			continue
		for element: Variant in (held as Array):
			if element is Dictionary:
				out.append(element)
			elif element is Object:
				var fields: Dictionary = {}
				for info: Dictionary in (element as Object).get_property_list():
					if (int(info["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
						fields[info["name"]] = (element as Object).get(str(info["name"]))
				out.append(fields)
	return out


## The three checks, run against one tree's ROWS - the shape a test can hand in directly
## rather than through a saved asset, and the shape a project's own `.tres` arrives in.
static func check_skill_tree_rows(asset_path: String, rows: Array, sources: String,
		findings: Array[Dictionary]) -> void:
	var requires: Dictionary = {}
	var known: Dictionary = {}
	for entry: Variant in rows:
		if not (entry is Dictionary):
			continue
		var id: String = str((entry as Dictionary).get("id", "")).strip_edges()
		if id.is_empty():
			continue
		if known.has(id):
			_add(findings, "error", "skill-tree", asset_path,
				"Two skills share the id \"%s\". Every action, condition and expression addresses a skill by its id, so the second row can never be reached - rename one of them." % id)
			continue
		known[id] = true
		requires[id] = skill_tree_requires(entry as Dictionary)
	for id: String in requires:
		for required: String in (requires[id] as PackedStringArray):
			if not known.has(required):
				_add(findings, "error", "skill-tree", asset_path,
					"\"%s\" requires \"%s\", which is not a skill in this tree. Nothing can ever unlock it - fix the spelling, or add the skill it is waiting for." % [id, required])
		if skill_tree_cycle(id, requires):
			_add(findings, "error", "skill-tree", asset_path,
				"\"%s\" requires itself, through its own prerequisites. A cycle makes every skill on it permanently locked and never says so at run time - break the loop." % id)
	for id: String in known:
		if not _skill_tree_grants(rows, id).is_empty():
			continue
		if sources.contains("\"%s\"" % id) or sources.contains("'%s'" % id):
			continue
		_add(findings, "warning", "skill-tree", asset_path,
			"\"%s\" grants nothing and no script asks whether it is unlocked, so buying it costs points and changes nothing. Fill in its Grants cell, or read it somewhere with Upgrades > Is Unlocked." % id)


## The prerequisite ids one skill row names, as the asset's comma-separated cell spells them.
static func skill_tree_requires(row: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for part: String in str(row.get("requires", "")).split(","):
		var required: String = part.strip_edges()
		if not required.is_empty() and not out.has(required):
			out.append(required)
	return out


## What a skill grants, or "" when its cell is blank.
static func _skill_tree_grants(rows: Array, id: String) -> String:
	for entry: Variant in rows:
		if entry is Dictionary and str((entry as Dictionary).get("id", "")).strip_edges() == id:
			return str((entry as Dictionary).get("grants", "")).strip_edges()
	return ""


## Whether following a skill's prerequisites ever comes back to the skill itself. Breadth
## first with a visited set, so a tree that is merely wide is walked once and a cycle is caught the
## moment it closes rather than by a depth limit.
static func skill_tree_cycle(start: String, requires: Dictionary) -> bool:
	var seen: Dictionary = {}
	var frontier: PackedStringArray = requires.get(start, PackedStringArray())
	while not frontier.is_empty():
		var next: PackedStringArray = PackedStringArray()
		for id: String in frontier:
			if id == start:
				return true
			if seen.has(id):
				continue
			seen[id] = true
			for deeper: String in (requires.get(id, PackedStringArray()) as PackedStringArray):
				if not next.has(deeper):
					next.append(deeper)
		frontier = next
	return false


## Every project script's text as one string - what the "grants nothing" check asks whether a
## skill id appears in. Read once per doctor run, and only when a candidate is found.
static func _skill_tree_sources() -> String:
	var joined: PackedStringArray = PackedStringArray()
	for script_path: String in _project_scripts():
		joined.append(source_of(script_path))
	return "\n".join(joined)


## Whether a `.tres` is a skill tree, decided from its TEXT. A saved resource stores its
## property names, so the three a tree has are readable without loading anything - which matters,
## because loading every `.tres` in a project to find out would be slow and would report a stale
## reference in an unrelated asset as though the Doctor had gone looking for trouble.
static func _is_skill_tree_text(path: String) -> bool:
	var text: String = source_of(path)
	return (text.contains("\nskills = ") or text.contains("\nnodes = ")) and text.contains("\ntree_name = ") \
		and text.contains("\nstarting_points = ")


## Every `.tres` in the project whose shape is a skill tree - a `skills` list beside a
## `tree_name` and a `starting_points`. Found by shape rather than by class so a tree still reports
## when the pack that reads it has been removed from the project.
static func _skill_tree_assets() -> PackedStringArray:
	return _walk_files(_PLUGIN_DIRECTORIES, func(path: String) -> bool:
		if not (path.ends_with(".tres") and _is_skill_tree_text(path)):
			return false
		var asset: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE)
		return asset != null and (asset.get("skills") is Array or asset.get("nodes") is Array))


## THE AUDIT'S corpus: every project GDScript, excluding addons/ (the plugin's own code is not a
## user's game) and excluding the folders this project declared out of its audit. Only the audit's
## own readers may have this one - anything that would be WRONG rather than merely noisy about a
## file it cannot see asks `all_project_scripts()` instead, and that function says which four do.
##
## HELD between asks. Around forty checks want this list and the walk costs about sixty milliseconds
## on a thousand-file project, so asking it once per check spent over two seconds of every audit
## re-listing directories that had not moved. A run drops it first (below), and so does the editor's
## filesystem ping, which is the same contract every other project-wide read here has.
## ONE WALK, TWO VIEWS. This FILTERS the whole-project listing rather than walking the directories a
## second time with the declared folders left out: the two lists differ only in which paths they
## keep, and a project big enough for the scope setting to matter is exactly the one where a second
## walk is worth not doing. Whichever of the two is asked for first pays for the walk; the other is
## free. Keeping them as two independent walks cost the project share index its share of one and
## showed up as a rebuild budget going over by a third.
static func _project_scripts() -> PackedStringArray:
	if _project_scripts_walked:
		return _project_scripts_cache
	var scripts: PackedStringArray = PackedStringArray()
	for script_path: String in all_project_scripts():
		if not is_in_skipped_folder(script_path):
			scripts.append(script_path)
	_project_scripts_cache = scripts
	_project_scripts_walked = true
	return scripts


## Forgets the walk above, so the next ask lists the directories again. Called at the top of a run
## and from the editor's filesystem hook. The texts those files hold go with it, for the same reason
## and under the same contract.
##
## An audit in progress keeps the files it began with: the editor's filesystem hook arrives as often as a file is
## saved, and dropping what an audit has read half way through would make every later check read it all again.
## The next audit starts from a clean slate (`begin` forces it).
static func clear_project_scripts(force: bool = false) -> void:
	if _run_in_progress and not force:
		_clear_owed = true
		return
	_clear_owed = false
	GdSheets.forget()
	_project_scripts_cache = PackedStringArray()
	_project_scripts_walked = false
	_listed_by_extension.clear()
	ProjectFiles.clear()
	_cache_clear()
	_sheet_cache.clear()
	_resource_sheets.clear()
	_margin_cache.clear()


## One file's text, read once per audit and handed to every check that asks for it.
##
## Around thirty checks and eight sections walk the project's scripts, and most of them begin by
## asking the same question of the same file - "does this source say anything about my subject" -
## so the same megabytes were being read off disk thirty times for one report. This is the same rule
## the script listing above follows and the same rule the scene parse follows: one read, many
## readers. A run drops it first (below), so an audit still sees a file edited since the last one,
## and drops it again when the report is finished so the texts are not held between runs.
##
## Missing files answer "" exactly as a direct read does, so a caller's own emptiness test is
## unchanged.
##
## Two things are never held. A read taken OUTSIDE a run is not shared at all, because a check asked
## on its own is usually being asked about a fixture that is rewritten between the asks. And a
## `user://` path is a temporary file - a fixture, the verification recompile's own output - written
## and re-read inside one process, where a held read would answer with the file that is no longer
## there. The corpus every check walks is res:// throughout, so nothing the sharing is for is left
## out of it.
static func source_of(path: String) -> String:
	var held: Variant = _cache_get(path)
	if held != null:
		return held
	var text: String = FileAccess.get_file_as_string(path)
	# A worker thread only reads the table: the text it had to read for itself is handed back and not kept.
	if _run_in_progress and path.begins_with("res://") and OS.get_thread_caller_id() == OS.get_main_thread_id():
		_cache_put(path, text)
	return text


## The held text of one path, or null.
static func _cache_get(path: String) -> Variant:
	if _cache_lock != null:
		_cache_lock.lock()
	var held: Variant = _source_cache.get(path, null)
	if _cache_lock != null:
		_cache_lock.unlock()
	return held


static func _cache_clear() -> void:
	if _cache_lock != null:
		_cache_lock.lock()
	_source_cache.clear()
	if _cache_lock != null:
		_cache_lock.unlock()


static func _cache_put(path: String, text: String) -> void:
	if _cache_lock != null:
		_cache_lock.lock()
	_source_cache[path] = text
	if _cache_lock != null:
		_cache_lock.unlock()


## Makes the locks a sliced audit's worker threads share, and lets them go again when it is over. Main thread only.
static func _share_locks(on: bool) -> void:
	_cache_lock = Mutex.new() if on else null
	SAVE_KEY_SCAN.set_lock(_cache_lock)


## One script opened as a sheet, imported once per audit and handed to every section that asks.
##
## Twelve sections need the ROWS rather than the text, and most of them are asking about the same
## scripts - the project's own - so the same files were being put through the importer a dozen times
## for one report, which was by a wide margin the most expensive thing the audit did. This is the
## same rule as the text read above one step further along: one import, many readers.
##
## IT IS A READING CACHE. The sheet is handed out exactly as it was imported, and every reader of it
## here is a pure findings function that walks rows and returns dictionaries, so nothing writes
## through the shared copy. A caller that means to EDIT a sheet must import its own.
##
## Held under the same two guards the text read is held under, for the same two reasons: only inside
## a run, because a section asked on its own is usually being asked about a fixture rewritten between
## the asks; and only for `res://`, because a `user://` path is a temporary file written and re-read
## inside one process. A path that imports to nothing is remembered as nothing, so a file that is not
## a sheet is not re-opened once per section either.
static func sheet_of(path: String) -> EventSheetResource:
	if _sheet_cache.has(path):
		return _sheet_cache[path] as EventSheetResource
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external(path)
	if _run_in_progress and path.begins_with("res://"):
		_sheet_cache[path] = sheet
	return sheet


## The sheet a path names, in whichever form it is kept: a `.tres` loads, and a `.gd` is opened by the
## importer (once per audit, through `sheet_of`). `.gd` is the default sheet format, so a check that
## only called `load()` here read nothing at all from most projects. Null for a file that is not a
## sheet, which every caller already treats as "nothing to say".
static func _is_script(sheet_path: String) -> bool:
	return sheet_path.get_extension().to_lower() == "gd"


static func sheet_at(sheet_path: String) -> EventSheetResource:
	if _is_script(sheet_path):
		return sheet_of(sheet_path)
	# A `.tres` sheet is held for the audit as a `.gd` one is: a resource nobody holds is freed, and the next of the
	# forty checks that asks for it would read the file again.
	if _resource_sheets.has(sheet_path):
		return _resource_sheets[sheet_path] as EventSheetResource
	var sheet: EventSheetResource = load(sheet_path) as EventSheetResource
	if _run_in_progress and sheet_path.begins_with("res://"):
		_resource_sheets[sheet_path] = sheet
	return sheet


## The margin number of one event, asked only when a finding is about to name it: numbering the margin
## builds a whole throwaway canvas for the sheet, so a check that has nothing to say never pays for it.
static func _margin_number(sheet: EventSheetResource, event: EventRow) -> int:
	if sheet == null:
		return 0
	return int(margin_numbers_of(sheet).get(event.get_instance_id(), 0))


## The numbers `sheet`'s margin draws (EventSheetResource.margin_numbers), read once per sheet per run
## under the same guard as the sheets themselves: a section asked on its own reads them fresh.
static func margin_numbers_of(sheet: EventSheetResource) -> Dictionary:
	if sheet == null:
		return {}
	var key: int = sheet.get_instance_id()
	if _margin_cache.has(key):
		return _margin_cache[key]
	var numbers: Dictionary = EventSheetResource.margin_numbers(sheet)
	if _run_in_progress:
		_margin_cache[key] = numbers
	return numbers


## The audit's script walk with NOTHING HELD - a fresh listing that warms no cache.
##
## Its one caller is the listing-order gate, and that is the whole point rather than a sign this is
## dead: the suite runs serially in one process, so a walk that filled the cache here would be
## inherited by every later test that pins what a cold project answers. Ask `_project_scripts()` for
## the audit's list and `all_project_scripts()` for the whole one; ask this only when the asking must
## leave no trace.
static func _walk_project_scripts() -> PackedStringArray:
	return _walk_files(_PLUGIN_DIRECTORIES, func(path: String) -> bool:
		return path.ends_with(".gd"))


## Every project GDScript outside `addons/`, INCLUDING the folders this project declared out of its
## audit: the whole project, for the readers that are not the audit. The walk and the list it holds
## live in `project_files.gd`, so a reader that wants only the list does not compile the Doctor.
static func all_project_scripts() -> PackedStringArray:
	return ProjectFiles.all_scripts()


## The directories no sweep here steps into: this plugin's own code, which the reader did not write.
const _PLUGIN_DIRECTORIES: PackedStringArray = ProjectFiles.PLUGIN_DIRECTORIES

## The same sentence, handed to the project to finish: the folders THIS project says its audit is
## not about.
##
## `addons/` is skipped above because the plugin's own code is not a user's game, and most
## repositories hold a second kind of that code - a test tree, a build-tool tree, a folder of
## imported third-party samples. The audit walked all of it, opened it as sheets and reported on it
## at length, and opening scripts as sheets is where an audit's time goes, so a project whose own
## code is the minority paid for the majority twice: once in seconds and once in findings nobody was
## ever going to fix.
##
## A SKIP LIST, and EMPTY BY DEFAULT, so a project that declares nothing is audited exactly as it
## was before this setting existed. An include list was the other option and is worse in the one way
## that matters: its failure mode is silence. A `levels/` folder added next month would simply never
## be looked at, and nothing would say so. A skip list fails the other way - a new folder is audited,
## and the worst case is a finding somebody can see and then decide to declare away.
##
## Entries are folder NAMES, matched at any depth, which is exactly how `addons` has always been
## matched by the walk below - so "tests" covers `res://tests/` and `res://demo/tests/` alike. A
## leading `res://` and a trailing slash are accepted and trimmed, because that is how a person
## spells a folder when asked for one.
const SKIPPED_FOLDERS_SETTING := "eventsheets/doctor/skipped_folders"


## The folder names this project declared out of its audit, cleaned up - `res://` and trailing
## slashes trimmed, blanks and repeats dropped. Empty on a project that declared nothing.
##
## Read fresh rather than held: it is one small settings read, and the walk that consumes it already
## caches its answer, so caching this too would only add a second thing to forget to drop.
static func declared_skipped_folders() -> PackedStringArray:
	var folders: PackedStringArray = PackedStringArray()
	var declared: Variant = ProjectSettings.get_setting(SKIPPED_FOLDERS_SETTING, PackedStringArray())
	if not (declared is PackedStringArray or declared is Array):
		return folders
	for entry: Variant in declared:
		var folder: String = str(entry).strip_edges().trim_prefix("res://").trim_suffix("/")
		if folder.is_empty() or folders.has(folder):
			continue
		folders.append(folder)
	return folders


## Whether one path sits inside a folder this project declared out of its audit.
##
## The walk below never hands such a path back, so nothing that reads the walk needs this. It is for
## the four sections that take their corpus from the SHARED SCENE INDEX instead - the one cached
## `.tscn` parse every scene-adjacent reader in the editor shares. That index is deliberately not
## narrowed: a Doctor setting has no business deciding what the editor can see. The scoping belongs
## to the readers that ARE the audit, and this is the one answer they share, so no section can hold
## a different opinion about which scenes this project has.
##
## Matched as a path SEGMENT, which is what makes "tests" cover `res://tests/` and
## `res://demo/tests/` alike - the same any-depth rule the walk applies to `addons`.
static func is_in_skipped_folder(path: String) -> bool:
	for folder: String in declared_skipped_folders():
		if path.contains("/%s/" % folder):
			return true
	return false


## Every file under res:// that `keeps` says yes to, in path order, through the one directory walk
## in `project_files.gd`.
##
## THE PROJECT'S OWN DECLARED FOLDERS ARE ADDED HERE, once, rather than at the call sites, so every
## corpus this audit reads is the same corpus. That is not tidiness: `.gd` and `.tscn` are read by
## the same checks against each other - the method-track sweep builds its index of defined functions
## from the scripts and its list of calls from the scenes - so filtering one and not the other would
## not narrow the report, it would MANUFACTURE findings, accusing a scene of calling a function whose
## script the walk had just been told to look away from.
static func _walk_files(skipped_directories: PackedStringArray, keeps: Callable) -> PackedStringArray:
	var skipped: PackedStringArray = skipped_directories.duplicate()
	for folder: String in declared_skipped_folders():
		if not skipped.has(folder):
			skipped.append(folder)
	return ProjectFiles.walk(skipped, keeps)


## `event_number` is the sheet's own margin number for the row the finding is about (0 when the
## finding is about a file rather than a row). It is what lets a finding be quoted the way the
## editor, the bookmarks and the Find results quote a row: "event 4".
## The one wait a beginner reaches for that does not do what its name promises. `OS.delay_msec`
## and `OS.delay_usec` STOP the whole process while they count - no drawing, no input, no physics -
## so a script that "waits half a second" this way freezes the game for half a second and then jumps.
## The sheet's own Wait row is a coroutine and lets the frame finish, which is what everybody means.
##
## Decidable from the emitted code and never a false accusation: these two calls have exactly one
## behaviour, and there is no honest reason for one inside a running game. A warning rather than an
## error, because a headless tool script may legitimately block; one finding per script, naming the
## row to reach for instead.
static func check_blocking_waits(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for script_path: String in _project_scripts():
		var source: String = source_of(script_path)
		if source.is_empty():
			continue
		var blocking: PackedStringArray = blocking_wait_calls(source)
		if blocking.is_empty():
			continue
		_add(findings, "warning", "blocking-wait", script_path,
			"%s here %s the whole game while it counts - nothing draws, nothing takes input and physics does not step, so the game freezes and then jumps. Use the sheet's own Wait action instead (System > Wait), which lets the frame finish. Ignore this only in a tool or headless script that has no frame to hold up." % [
				_quoted_sample(blocking), "stops" if blocking.size() == 1 else "stop"])


## Every blocking delay a source holds, as the call text, once each. Comment lines are set aside
## the way every other source sweep here sets them aside.
static func blocking_wait_calls(source: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for line: String in _without_comment_lines(source).split("\n"):
		for head: String in ["OS.delay_msec(", "OS.delay_usec("]:
			var at: int = line.find(head)
			if at < 0:
				continue
			var close_at: int = line.find(")", at)
			if close_at < 0:
				continue
			var call_text: String = line.substr(at, close_at - at + 1)
			if not found.has(call_text):
				found.append(call_text)
	return found


## THE SILENT-NOTHING BUG: an animation's method track calls a function by name, and nothing in
## the project defines it.
##
## A method track is a real contract between an animation and a script, and it is the only contract in
## Godot that both sides can honour without either side saying so: the animation names a function, the
## script has no idea it is named, and a rename on either side leaves a game that plays the animation,
## calls nothing, and reports nothing. The hit never lands, the footstep never sounds, and there is no
## error to search for.
##
## Advisory, because a function can arrive from a base class, a `class_name` in another file, or a
## script attached at run time - so this names what it could not find rather than accusing.
static func check_animation_method_tracks(findings: Array[Dictionary]) -> void:
	var defined: Dictionary = {}
	for script_path: String in _list_files_with_extension("gd"):
		for line: String in source_of(script_path).split("\n"):
			var stripped: String = line.strip_edges()
			if not (stripped.begins_with("func ") or stripped.begins_with("static func ")):
				continue
			var head: String = stripped.trim_prefix("static ").trim_prefix("func ")
			var opening: int = head.find("(")
			if opening > 0:
				defined[head.substr(0, opening).strip_edges()] = true
	for source_path: String in _animation_bearing_files():
		var text: String = source_of(source_path)
		var reported: Dictionary = {}
		for track: Dictionary in EventSheetAnimationTrackFacts.tracks_in(text):
			var method: String = str(track.get("method", ""))
			if method.is_empty() or defined.has(method) or reported.has(method):
				continue
			reported[method] = true
			var clip: String = str(track.get("animation", "")).strip_edges()
			var named: String = "\"%s\"" % clip if not clip.is_empty() else "an animation"
			_add(findings, "warning", "animation-track", source_path,
				"A method track in %s calls %s(), which no script in this project defines - the key will play and do nothing." % [named, method])


## Every file an Animation could live in: a scene, or a resource of its own. The plugin's own folders
## are skipped for the same reason every other sweep skips them - they are the editor, not the game.
static func _animation_bearing_files() -> PackedStringArray:
	var found: PackedStringArray = _list_files_with_extension("tscn")
	found.append_array(_list_files_with_extension("tres"))
	return found


static func _add(findings: Array[Dictionary], severity: String, check: String, path: String, message: String, event_number: int = 0) -> void:
	findings.append({"severity": severity, "check": check, "path": path, "message": message, "event": event_number})


## THE PATTERN SMELLS: a pattern the readings recognised, missing its other half.
##
## Once a reading knows a shape it knows the shape's parts, and a missing part is the classic
## beginner bug - the countdown that never restarts, the pooled object that is never returned, the
## state nothing ever asks about, the timer started on the way in and never stopped on the way out.
## None of them is a compile error, so today they ship green and misbehave at play time.
##
## Every check here reads the CLAIM REGISTRY rather than re-deriving a pattern, which is the whole
## point of the registry: the Doctor accuses exactly the shapes the sheet already marks, so a reader
## can always see the thing being complained about. The claims are made here rather than taken from
## a view, because the Doctor runs headlessly over paths and has no viewport.
static func check_pattern_smells(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		if sheet_path.begins_with("res://eventsheet_addons/"):
			continue
		var sheet: EventSheetResource = sheet_at(sheet_path)
		if sheet == null:
			continue
		scan_pattern_smells(sheet, sheet_path, findings)


## The walk itself, over ONE sheet already in hand - the entry point the suite drives, because a
## check that can only be reached through a project scan can only be tested by staging a project.
static func scan_pattern_smells(sheet: EventSheetResource, sheet_path: String,
		findings: Array[Dictionary]) -> void:
	if sheet == null:
		return
	# The sheet may be the OPEN one, whose claims its rows made while their words were built: this
	# scan clears and re-claims for its own read, then hands those claims back.
	var live_facts: Dictionary = EventSheetPatternFacts.snapshot(sheet)
	_scan_pattern_smells_fresh(sheet, sheet_path, findings)
	EventSheetPatternFacts.restore(sheet, live_facts)


static func _scan_pattern_smells_fresh(sheet: EventSheetResource, sheet_path: String,
		findings: Array[Dictionary]) -> void:
	EventSheetPatternFacts.clear(sheet)
	EventSheetViewportReadingRows.claim_patterns(sheet)
	# The three notes that accuse a MISSING half, which is exactly what a claim
	# cannot describe. Run before the early return below: a sheet whose shapes are all incomplete
	# claims nothing, and that is precisely the sheet these notes are for.
	scan_game_shape_smells(sheet, sheet_path, findings)
	var claims: Array = EventSheetPatternFacts.claims(sheet)
	if claims.is_empty():
		return
	var numbers: Dictionary = margin_numbers_of(sheet)
	var events: Dictionary = _events_by_uid(sheet)
	for entry: Variant in claims:
		var claim: Dictionary = entry as Dictionary
		var owner: EventRow = events.get(str(claim.get("row_uid", ""))) as EventRow
		var number: int = int(numbers.get(owner.get_instance_id(), 0)) if owner != null else 0
		match str(claim.get("pattern", "")):
			"countdown":
				_pattern_smell_countdown(sheet, owner, sheet_path, number, findings)
			"object_pool":
				_pattern_smell_pool(sheet, sheet_path, number, findings)
			"state_machine":
				_pattern_smell_state(sheet, sheet_path, number, findings)
			"wait_sequence":
				_pattern_smell_timer(sheet, owner, sheet_path, number, findings)
		# "this block is a behavior" - the note that is how Adopt behavior gets discovered at all.
		# Only when this build can actually do it, because a note offering a rewrite that cannot run
		# is worse than no note.
		if EventSheetPatternAdopt.is_adoptable(claim) \
				and bool(EventSheetPatternAdopt.plan(sheet, claim).get("ok", false)):
			_add(findings, "info", "pattern-is-a-behavior", sheet_path,
				"This block is the %s behavior - Adopt behavior?" % EventSheetPatternVocabulary.pack_label(
					EventSheetPatternAdopt.adoptable_of(claim)), number)


## A countdown that counts but never restarts: it reaches zero once and stays there, so whatever it
## was gating happens forever afterwards.
static func _pattern_smell_countdown(sheet: EventSheetResource, owner: EventRow,
		sheet_path: String, number: int, findings: Array[Dictionary]) -> void:
	var counted: String = _countdown_name(owner)
	if counted.is_empty():
		return
	for event_row: EventRow in _pattern_events(sheet):
		for action: Variant in event_row.actions:
			if action is ACEAction and (action as ACEAction).ace_id == "SetVar" \
					and str((action as ACEAction).params.get("var_name", "")) == counted:
				return
	_add(findings, "warning", "pattern-countdown-never-restarts", sheet_path,
		"%s counts down but never restarts - this event subtracts from it and nothing sets it above zero." % counted,
		number)


## A pooled object that is taken out and never put back: the pool drains and the reuse the pattern
## exists for stops happening.
static func _pattern_smell_pool(sheet: EventSheetResource, sheet_path: String, number: int,
		findings: Array[Dictionary]) -> void:
	if _sheet_uses_ace(sheet, "ReturnToPool") or _sheet_uses_ace(sheet, "PoolRelease"):
		return
	_add(findings, "warning", "pattern-pool-never-returned", sheet_path,
		"A pooled object is created here and nothing anywhere returns one to the pool.", number)


## A state that is SET and never ASKED about: the value is written every time and no event ever
## branches on it, so the state machine has states nothing reacts to.
static func _pattern_smell_state(sheet: EventSheetResource, sheet_path: String, number: int,
		findings: Array[Dictionary]) -> void:
	var written: Dictionary = {}
	var asked: Dictionary = {}
	for event_row: EventRow in _pattern_events(sheet):
		for condition: ACECondition in event_row.conditions:
			if condition != null and condition.ace_id == "CompareVar":
				asked[str(condition.params.get("var_name", ""))] = true
		for action: Variant in event_row.actions:
			if action is ACEAction and (action as ACEAction).ace_id == "SetVar":
				written[str((action as ACEAction).params.get("var_name", ""))] = true
	for name_entry: Variant in written.keys():
		if not asked.has(name_entry):
			_add(findings, "warning", "pattern-state-never-asked", sheet_path,
				"%s is set here but no event asks for it." % str(name_entry), number)
			return


## A timer started on the way into a state and never stopped on the way out: it keeps ticking after
## the state it belonged to has ended, and fires into a state that has moved on.
static func _pattern_smell_timer(sheet: EventSheetResource, owner: EventRow, sheet_path: String,
		number: int, findings: Array[Dictionary]) -> void:
	if owner == null or owner.trigger_id != "OnEnterState":
		return
	if _sheet_uses_ace(sheet, "StopTimer") or _sheet_uses_ace(sheet, "CancelDelay"):
		return
	_add(findings, "warning", "pattern-timer-never-stopped", sheet_path,
		"A timer is started on entering this state and nothing stops it on leaving.", number)


## The variable an event counts down every tick, or "" when it counts nothing down.
static func _countdown_name(owner: EventRow) -> String:
	if owner == null:
		return ""
	for action: Variant in owner.actions:
		if action is ACEAction and (action as ACEAction).ace_id == "SubtractVar":
			return str((action as ACEAction).params.get("var_name", ""))
	return ""


## Whether any row of the sheet uses a given ACE id, whatever provider it came from - the "is the
## other half of this pattern anywhere at all" question every check above asks.
static func _sheet_uses_ace(sheet: EventSheetResource, ace_id: String) -> bool:
	for event_row: EventRow in _pattern_events(sheet):
		for condition: ACECondition in event_row.conditions:
			if condition != null and condition.ace_id == ace_id:
				return true
		for action: Variant in event_row.actions:
			if action is ACEAction and (action as ACEAction).ace_id == ace_id:
				return true
	return false


## Whether a Fill Meter row fills a VARIABLE. The row's template is also what a line like
## `$Lantern.position.y = minf($Lantern.position.y + 220.0 * delta, 620.0)` lifts to, and that is a
## thing falling or sliding to a stop, not a meter: only a plain name is a meter someone could drain.
static func _fills_a_variable(sheet: EventSheetResource) -> bool:
	for event_row: EventRow in _pattern_events(sheet):
		for action: Variant in event_row.actions:
			if action is ACEAction and (action as ACEAction).ace_id == "FillMeter":
				var params: Dictionary = (action as ACEAction).params
				if EventSheetIdentifierRules.is_valid(str(params.get("var_name", "")).strip_edges()):
					return true
	return false


## THREE ADVISORY NOTES on the game shapes, each one a HALF that is missing.
##
## Unlike the pattern smells above these cannot read the claim registry, because a claim requires
## the whole shape and what is being accused here is exactly a shape that is NOT whole: a pity
## counter with no reset, a meter that only fills, a mission clock nothing shows. All three are
## advisory (info): each is occasionally deliberate, and none of them is a compile error.
static func scan_game_shape_smells(sheet: EventSheetResource, sheet_path: String,
		findings: Array[Dictionary]) -> void:
	if sheet == null:
		return
	var lines: PackedStringArray = EventSheetViewportReadingRows.ordered_code_lines(sheet)
	# The pity counter that never resets - the guarantee then fires on EVERY roll after the
	# first cap hit, which is the single most common bug in a hand-written pity system.
	for counter: String in (EventSheetPatternReadings.pity_facts(lines).get("unreset", {}) as Dictionary):
		_add(findings, "info", "pity-counter-never-resets", sheet_path,
			"%s grows the odds and is guaranteed at a cap, but nothing puts it back to zero on the win - after the first guarantee it fires every roll." % counter)
	# The meter that only fills. Read from the file's lines first (a hand-written pair) and
	# from the sheet's own rows second (a Fill Meter row with no Drain Meter row anywhere).
	for filled: String in _filled_without_drain(lines):
		_add(findings, "info", "meter-never-drains", sheet_path,
			"%s is filled at a rate and nothing drains it - once it reaches its cap it stays there." % filled)
	if _fills_a_variable(sheet) and not _sheet_uses_ace(sheet, "DrainMeter"):
		_add(findings, "info", "meter-never-drains", sheet_path,
			"This sheet fills a meter and never drains one - a meter that only goes up reaches its cap and stays there.")
	# The mission clock the player cannot see. Pressure nobody can read is not pressure.
	if _sheet_uses_ace(sheet, "StartMissionTimer") and not _sheet_uses_ace(sheet, "MissionTimeLeft") \
			and not _sheet_uses_ace(sheet, "MissionTimeLeftText"):
		_add(findings, "info", "mission-timer-not-shown", sheet_path,
			"A mission timer starts here and no row shows the time left - drop Mission Time Left into a HUD label so the player can feel the deadline.")


## The meters a FILE fills without ever draining, as the names it fills. The reading answers
## which pairs are complete; anything filled at a per-frame rate and missing from that answer is a
## one-way meter.
static func _filled_without_drain(lines: PackedStringArray) -> PackedStringArray:
	var paired: Dictionary = EventSheetPatternReadings.meter_variables(lines)
	var lonely: PackedStringArray = PackedStringArray()
	for line: String in lines:
		var step: Dictionary = EventSheetPatternReadings.meter_step(line.strip_edges())
		if step.is_empty() or str(step.get("kind", "")) != "fill":
			continue
		var name_text: String = str(step.get("name", ""))
		if paired.has(name_text) or lonely.has(name_text):
			continue
		lonely.append(name_text)
	return lonely


## Every EventRow of a sheet, its functions included.
static func _pattern_events(sheet: EventSheetResource) -> Array[EventRow]:
	var found: Array[EventRow] = []
	_collect_pattern_events(sheet.events, found)
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction:
			_collect_pattern_events((function_entry as EventFunction).events, found)
	return found


static func _collect_pattern_events(source: Array, into: Array[EventRow]) -> void:
	for entry: Variant in source:
		if not (entry is EventRow):
			continue
		into.append(entry as EventRow)
		_collect_pattern_events((entry as EventRow).sub_events, into)


## The sheet's events keyed by their uid - how a claim (which carries a uid, never a resource) finds
## the row it is about.
static func _events_by_uid(sheet: EventSheetResource) -> Dictionary:
	var found: Dictionary = {}
	for event_row: EventRow in _pattern_events(sheet):
		if not event_row.event_uid.is_empty():
			found[event_row.event_uid] = event_row
	return found


# ── the three hierarchy footguns ─────────────────────────────────────────────────
#
# Reparenting is where a beginner meets the scene tree's sharp edges, and all three of these fail at
# RUN time with an engine message that names a line inside Godot rather than the row that caused it.
# They are decidable from the emitted code, so they are decidable at authoring time - and each has
# exactly one accepted fix, which is what makes them worth a note rather than a lecture.
#
# All three are NOTES, never warnings: each is occasionally what somebody meant (a one-child list is
# safe to walk while moving it; a deferred reparent may already be deferred by hand), and a lint that
# accuses working code is a lint people switch off.


## Footgun one of three. The loop variable of a `for c in x.get_children():` walk whose body moves THAT child.
## Godot's child list is live: taking a child out mid-walk shifts every child after it down one, so
## the loop skips the next one - the classic "it only reparented half of them" bug. Iterating a
## `.duplicate()` (or the sheet's For Each Child row, which always snapshots) is the whole fix, so a
## loop that already walks a copy is never flagged.
static func reparenting_children_loops(source: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var loop_variable: String = ""
	var loop_indent: int = 0
	for line: String in _without_comment_lines(source).split("\n"):
		var stripped: String = line.strip_edges()
		if stripped.is_empty():
			continue
		var indent: int = line.length() - line.strip_edges(true, false).length()
		if not loop_variable.is_empty() and indent <= loop_indent:
			loop_variable = ""
		if stripped.begins_with("for ") and stripped.contains(".get_children()") \
				and not stripped.contains(".duplicate()"):
			loop_variable = stripped.substr(4).get_slice(" in ", 0).get_slice(":", 0).strip_edges()
			loop_indent = indent
			continue
		if loop_variable.is_empty() or found.has(loop_variable):
			continue
		if _moves_child(stripped, loop_variable):
			found.append(loop_variable)
	return found


## True when one line takes `child_name` out of, or into, somebody's child list.
static func _moves_child(stripped: String, child_name: String) -> bool:
	if stripped.begins_with("%s.reparent(" % child_name):
		return true
	for verb: String in [".add_child(", ".remove_child("]:
		var at: int = stripped.find(verb)
		if at >= 0 and stripped.substr(at + verb.length()).get_slice(",", 0).get_slice(")", 0).strip_edges() == child_name:
			return true
	return false


## Footgun two of three. A reparent of SELF inside `_ready`. The node's own parent is still adding its children at
## that moment, so Godot refuses the move outright ("parent node is busy setting up children") and
## the game dies on the first frame. Deferring it to after the tree settles is the accepted fix.
static func self_reparent_in_ready(source: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var in_ready: bool = false
	for line: String in _without_comment_lines(source).split("\n"):
		var stripped: String = line.strip_edges()
		if stripped.begins_with("func "):
			in_ready = stripped.begins_with("func _ready(")
			continue
		if not in_ready:
			continue
		if not (stripped.begins_with("reparent(") or stripped.begins_with("self.reparent(")):
			continue
		# Already deferred by hand is already the fix - `call_deferred("reparent", ...)` never begins
		# with the call itself, so only the direct spelling can reach here.
		if not found.has(stripped):
			found.append(stripped)
	return found


## Footgun three of three. A variable that keeps hold of a node while the file also frees that node's PARENT. A
## child is destroyed with its parent (that is Godot's default, and the hierarchy's "destroy with
## parent" tick), so the variable is left pointing at nothing and the next line that touches it is a
## "previously freed instance" crash. An `is_instance_valid` check before the use is the fix, so a
## file that already asks that question anywhere is never flagged.
static func freed_parent_references(source: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var text: String = _without_comment_lines(source)
	if text.contains("is_instance_valid("):
		return found
	var held: PackedStringArray = _held_node_variables(text)
	if held.is_empty():
		return found
	var parent_of: Dictionary = _parented_children(text)
	var aliases: Dictionary = _held_variable_aliases(text, held)
	for line: String in text.split("\n"):
		var stripped: String = line.strip_edges()
		var at: int = stripped.find(".queue_free()")
		if at < 0:
			continue
		var freed: String = _node_name_of(stripped.substr(0, at))
		if freed.is_empty():
			continue
		for variable_name: String in held:
			var child: String = str(aliases.get(variable_name, variable_name))
			if str(parent_of.get(child, "")) == freed and not found.has(variable_name):
				found.append(variable_name)
	return found


## `carried = item` - the member and the local naming ONE node. Picking a thing up is written that
## way in every project, so without this the note would only ever see the half-written version.
static func _held_variable_aliases(text: String, held: PackedStringArray) -> Dictionary:
	var aliases: Dictionary = {}
	for line: String in text.split("\n"):
		var stripped: String = line.strip_edges()
		var at: int = stripped.find(" = ")
		if at < 0:
			continue
		var target: String = stripped.substr(0, at).strip_edges()
		if not held.has(target):
			continue
		var source_name: String = _node_name_of(stripped.substr(at + 3))
		if not source_name.is_empty() and source_name != target:
			aliases[target] = source_name
	return aliases


## The file's own members that hold a node - what "keeping a reference" means in a script. Only
## file-scope declarations count: a local dies with its function and cannot dangle across frames.
static func _held_node_variables(text: String) -> PackedStringArray:
	var held: PackedStringArray = PackedStringArray()
	for line: String in text.split("\n"):
		if line.begins_with("\t") or line.begins_with(" "):
			continue
		var stripped: String = line.strip_edges().trim_prefix("@onready ").trim_prefix("@export ")
		if not stripped.begins_with("var "):
			continue
		var declared: String = stripped.substr(4).get_slice(":", 0).get_slice("=", 0).strip_edges()
		if not declared.is_empty() and not held.has(declared):
			held.append(declared)
	return held


## Which node each child is parented ONTO, from the two spellings that say so: `child.reparent(p)`
## and `p.add_child(child)`. The last line to speak wins, exactly as it does at run time.
static func _parented_children(text: String) -> Dictionary:
	var parent_of: Dictionary = {}
	for line: String in text.split("\n"):
		var stripped: String = line.strip_edges()
		var reparent_at: int = stripped.find(".reparent(")
		if reparent_at >= 0:
			var child: String = _node_name_of(stripped.substr(0, reparent_at))
			var owner_text: String = stripped.substr(reparent_at + ".reparent(".length()).get_slice(",", 0).get_slice(")", 0)
			if not child.is_empty():
				parent_of[child] = _node_name_of(owner_text)
			continue
		var add_at: int = stripped.find(".add_child(")
		if add_at < 0:
			continue
		var added: String = _node_name_of(stripped.substr(add_at + ".add_child(".length()).get_slice(",", 0).get_slice(")", 0))
		if not added.is_empty():
			parent_of[added] = _node_name_of(stripped.substr(0, add_at))
	return parent_of


## The one name two spellings of the same node share: `$Hand`, `%Hat`, `$Arm/Hand` and a plain local
## all key on their last segment. "" for anything that is not a plain node reference.
static func _node_name_of(text: String) -> String:
	var clean: String = text.strip_edges().trim_prefix("$").trim_prefix("%").strip_edges()
	if clean.contains("/"):
		clean = clean.get_file()
	if clean.contains(" ") or clean.contains("(") or clean.contains(".") or clean.contains("\""):
		return ""
	return clean


## The three notes, over every script the project owns. Advisory, each naming what to reach for.
## The two ways a menu built in code goes quietly wrong, both of them invisible to any test of
## the handlers themselves - every handler works, and the ROUTING is what is broken:
##
##   an arm on an id nothing adds   a branch of real code the menu can never reach
##   two items sharing one id       the engine sends one number, the handler answers it once, and
##                                  the second item is dead however clearly it was written
##
## Notes, never warnings: a menu is a working menu, and these are things the author cannot see rather
## than contracts they broke. The project's own scripts only - this plugin's menus have their own
## gate, and a note about somebody else's shipped addon is not the reader's to act on.
static func check_menu_ids(findings: Array[Dictionary]) -> void:
	for script_path: String in _project_scripts():
		_check_menu_ids_one(script_path, findings)


## `check_menu_ids`, a file at a time with a frame between turns: the same findings, for an audit that must not hold the editor while thousands of files are read.
static func check_menu_ids_in_turns(findings: Array[Dictionary]) -> void:
	for script_path: String in _project_scripts():
		await breathe()
		_check_menu_ids_one(script_path, findings)


static func _check_menu_ids_one(script_path: String, findings: Array[Dictionary]) -> void:
	var source: String = source_of(script_path)
	if not source.contains("add_item("):
		return
	for note: Dictionary in menu_id_notes(source.split("\n")):
		_add(findings, "info", str(note.get("check", "")), script_path, str(note.get("message", "")))
		(findings[findings.size() - 1] as Dictionary)["subject"] = str(note.get("subject", ""))


## The two things that go wrong with a game's modes: one nothing can get out of, and one nothing
## uses. Asked only of the AUTOLOAD scripts, because that is where a game's own state belongs (the
## engine's own guide says so) and it is where the modes band offers to declare them - so this costs
## one open per autoload rather than a walk of the project.
static func check_game_modes(findings: Array[Dictionary]) -> void:
	var declaring: PackedStringArray = PackedStringArray()
	for script_path: String in EventSheetModeFacts.autoload_scripts():
		if source_of(script_path).contains("enum %s" % EventSheetModeFacts.ENUM_NAME):
			declaring.append(script_path)
	await prepare_sheets(declaring)
	for script_path: String in EventSheetModeFacts.autoload_scripts():
		if not source_of(script_path).contains("enum %s" % EventSheetModeFacts.ENUM_NAME):
			continue
		var sheet: EventSheetResource = sheet_of(script_path)
		if sheet == null:
			continue
		for finding: Dictionary in EventSheetModeFacts.findings(sheet):
			_add(findings, str(finding.get("severity", "info")), str(finding.get("kind", "")),
				script_path, str(finding.get("message", "")))
			(findings[findings.size() - 1] as Dictionary)["subject"] = str(finding.get("subject", ""))


## The three things that go wrong with ONE OBJECT's states: one no row can reach, one a row names
## that this object does not declare, and a row that names none at all.
##
## Asked of the project's own scripts rather than of `sheet_paths`, and the reason matters: the sheet
## list holds `.tres` sheets only, while `.gd` is the default sheet format, so a check built on it
## would skip almost every real object while looking like it worked. The script index is the ONE
## cached walk every other script-reading check here shares, and the gate below is a match over text
## that walk already holds - so an object that declares no states costs nothing.
static func check_object_states(findings: Array[Dictionary]) -> void:
	var declaring: PackedStringArray = PackedStringArray()
	for script_path: String in _project_scripts():
		if _declares_state_enum(source_of(script_path)):
			declaring.append(script_path)
	await prepare_sheets(declaring)
	for script_path: String in _project_scripts():
		if not _declares_state_enum(source_of(script_path)):
			continue
		var sheet: EventSheetResource = sheet_of(script_path)
		if sheet == null:
			continue
		for finding: Dictionary in EventSheetStateFacts.findings(sheet):
			_add(findings, str(finding.get("severity", "info")), str(finding.get("kind", "")),
				script_path, str(finding.get("message", "")))
			(findings[findings.size() - 1] as Dictionary)["subject"] = str(finding.get("subject", ""))


## True when this source really DECLARES the state enum, rather than merely containing those letters.
## A plain `contains("enum State")` also matched `enum StateKind`, `enum Stateful` and the phrase
## inside any comment or string - and every false positive costs a whole GDScript import of the file,
## which is the expensive half of this check. The declaration is a line of its own opening a brace,
## so that is what is asked for.
static var _state_enum_pattern: RegEx = null


static func _declares_state_enum(source: String) -> bool:
	if _state_enum_pattern == null:
		_state_enum_pattern = RegEx.create_from_string(
			"(?m)^[ \\t]*enum[ \\t]+%s[ \\t]*\\{" % EventSheetStateFacts.ENUM_NAME)
	return _state_enum_pattern.search(source) != null


## The menu notes one file's lines are worth, as {check, message, subject} in file order. Pure and
## static so a test can pin the words without a project to walk: the walk above is only the loop that
## finds the files.
static func menu_id_notes(lines: PackedStringArray) -> Array[Dictionary]:
	var notes: Array[Dictionary] = []
	var context: Dictionary = EventSheetMenuFacts.facts(lines)
	if context.is_empty():
		return notes
	for arm: Dictionary in EventSheetMenuFacts.unknown_arms(context, lines):
		notes.append({
			"check": "menu-unknown-item",
			"message": "The %s menu answers item %s, and nothing ever adds an item with that id. The branch is real code the menu can never reach - either add the item, or move the branch to the id the item it means already has."
				% [str(arm.get("name", "")), str(arm.get("id", ""))],
			"subject": str(arm.get("id", ""))
		})
	for item: Dictionary in EventSheetMenuFacts.duplicate_items(context):
		notes.append({
			"check": "menu-duplicate-id",
			"message": "The %s menu adds \"%s\" with id %s, which \"%s\" already took. Godot sends that one number for both items and the handler answers it once, so \"%s\" is dead however clearly it is written. Give it an id of its own."
				% [str(item.get("name", "")), str(item.get("label", "")), str(item.get("id", "")),
					str(item.get("first", "")), str(item.get("label", ""))],
			"subject": str(item.get("id", ""))
		})
	return notes


## The words a file has to say SOMEWHERE before any pin spelling can be in it. Every arithmetic pin
## is an assignment whose left side is the object's own place, angle or size - `position`,
## `global_position`, `transform.origin`, `rotation`, `rotation_degrees`, `scale` and the single-axis
## forms of those - and every pack pin is one of the `.pin_…(` verbs below. So a file holding none of
## these five fragments has no pin in it, whatever else it says.
##
## A whole-file substring test, and the walk it stands in front of is a two-pass grammar read of every
## line: on this repository two thirds of the project's scripts never mention any of them, and each
## was paying for the full read to be told it had nothing. Deliberately LOOSE - a file that merely
## mentions "position" still gets the real walk - because the cheap test may only ever say "certainly
## nothing here", never "certainly something".
const _PIN_WORD_MARKS: PackedStringArray = ["position", "origin", "rotation", "scale", ".pin_"]


static func _could_hold_a_pin(source: String) -> bool:
	for mark: String in _PIN_WORD_MARKS:
		if source.contains(mark):
			return true
	return false


## The verbs the Pin behavior packs are started with - the pack half of "this object rides that
## one". The arithmetic half is the shape reader's answer, so the two together are every spelling a
## pin has.
const _PIN_VERBS: PackedStringArray = [
	".pin_to(", ".pin_to_at(", ".pin_rope(", ".pin_bar(", ".pin_soft(", ".pin_spring(",
	".pin_x_to(", ".pin_y_to(", ".pin_z_to(", ".pin_size_to(", ".pin_to_point(", ".pin_to_path("
]


## Every object this file pins itself to, however the pin is written - the arithmetic (a place or
## an angle copied off another object) and the Pin pack's own verbs. Sorted, so a note reads the same
## on every machine. Pure and static, so a test pins the answer without a project to walk.
static func pinned_anchors(source: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if not _could_hold_a_pin(source):
		return found
	var text: String = _without_comment_lines(source)
	# The shape reader already owns the grammar of a hand-written pin, and its summary already
	# applies every gate the ROWS apply - so asking it is what keeps the Doctor, the head bar and
	# the canvas agreeing about what a pin is, instead of three copies of the same grammar drifting.
	for summary: Variant in EventSheetBehaviorShapes.pin_summaries(text.split("\n")):
		var anchor: String = str((summary as Dictionary).get("anchor", ""))
		if not anchor.is_empty() and not found.has(anchor):
			found.append(anchor)
	for line: String in text.split("\n"):
		var stripped: String = line.strip_edges()
		for verb: String in _PIN_VERBS:
			var at: int = stripped.find(verb)
			if at < 0:
				continue
			var argument: String = stripped.substr(at + verb.length()) \
				.get_slice(",", 0).get_slice(")", 0).strip_edges()
			if _is_plain_name(argument) and not found.has(argument):
				found.append(argument)
	found.sort()
	return found


## The objects this file BOTH parents itself to AND pins itself to. Being a child already carries
## the object; the pin then writes its place a second time from the same source, and the two fight
## every frame - which is what "it drifts twice as fast" is.
## `known_pins` is `pinned_anchors(source)` where the caller already has it - the walk behind it is a
## full pass of the shape grammar, and the check below asks for it twice.
static func double_follow_anchors(source: String,
		known_pins: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var pinned: PackedStringArray = known_pins if not known_pins.is_empty() \
		else pinned_anchors(source)
	if pinned.is_empty():
		return PackedStringArray()
	var parents: Dictionary = _self_parent_names(_without_comment_lines(source))
	var found: PackedStringArray = PackedStringArray()
	for anchor: String in pinned:
		if parents.has(anchor) and not found.has(anchor):
			found.append(anchor)
	return found


## A pin whose anchor this file frees, with no Unpin and no validity question anywhere. The pin
## goes on reading a place off a node that is gone.
##
## The bail-outs are deliberately WHOLE-FILE and deliberately generous: a file that unpins anything,
## asks `is_instance_valid` about anything, or drops this anchor is left alone. A note that fires on
## a file whose author is plainly already thinking about lifetimes is worth less than no note, and
## this is advisory - a missed one costs nothing, a wrong one costs trust.
static func freed_pin_anchors(source: String,
		known_pins: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var text: String = _without_comment_lines(source)
	if text.contains("is_instance_valid(") or text.contains(".unpin()"):
		return found
	var pinned: PackedStringArray = known_pins if not known_pins.is_empty() \
		else pinned_anchors(source)
	if pinned.is_empty():
		return found
	for line: String in text.split("\n"):
		var stripped: String = line.strip_edges()
		var at: int = stripped.find(".queue_free()")
		if at < 0:
			continue
		var freed: String = _node_name_of(stripped.substr(0, at))
		if freed.is_empty() or not pinned.has(freed) or found.has(freed):
			continue
		# Letting go of the anchor by hand is the fix written out, so a file that does it is done.
		if text.contains("%s = null" % freed):
			continue
		found.append(freed)
	return found


## The names this file calls its own PARENT: a variable filled from `get_parent()`, an object it
## hands itself to with `add_child(self)`, and the target of a `reparent`.
static func _self_parent_names(text: String) -> Dictionary:
	var parents: Dictionary = {}
	for line: String in text.split("\n"):
		var stripped: String = line.strip_edges().trim_prefix("@onready ")
		if stripped.begins_with("var ") and stripped.contains("get_parent()"):
			# The VALUE has to be the parent itself. `get_parent().get_node("Player")` is a sibling
			# and `get_parent().get_parent()` is a grandparent, and pinning to a sibling is the most
			# ordinary thing in the world - naming either of those a double follow would be a note
			# about nothing, on the most common shape there is.
			var assign_at: int = stripped.find("=")
			if assign_at < 0:
				continue
			var value_text: String = stripped.substr(assign_at + 1).strip_edges()
			if not value_text in ["get_parent()", "self.get_parent()"] \
					and not value_text.begins_with("get_parent() as "):
				continue
			var declared: String = stripped.substr(4, assign_at - 4).strip_edges()
			var name_text: String = declared.get_slice(":", 0).strip_edges()
			if _is_plain_name(name_text):
				parents[name_text] = true
			continue
		const ADD_CHILD := ".add_child("
		var add_at: int = stripped.find(ADD_CHILD)
		if add_at > 0 and stripped.substr(add_at + ADD_CHILD.length()) \
				.get_slice(",", 0).get_slice(")", 0).strip_edges() == "self":
			var owner_name: String = _node_name_of(stripped.substr(0, add_at))
			if not owner_name.is_empty():
				parents[owner_name] = true
			continue
		for verb: String in ["reparent(", "self.reparent("]:
			if not stripped.begins_with(verb):
				continue
			var target: String = stripped.substr(verb.length()) \
				.get_slice(",", 0).get_slice(")", 0).strip_edges()
			if _is_plain_name(target):
				parents[target] = true
	return parents


## A bare identifier - the only thing these notes will name out loud, because half an expression in
## a message is worse than no message.
static func _is_plain_name(text: String) -> bool:
	return text.is_valid_identifier() and text != "self"


static func check_hierarchy_footguns(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	# The plain text readings of every script (a loop that moves its children, a reparent in _ready, a parent freed) are
	# text in and lists out, so in the editor they run on a worker thread, a batch at a time. The pin notes ask the
	# shape reader, which the canvas on the main thread is using at the same time, so those are asked here, a script a
	# turn; the findings are made here too, in the order the scripts come.
	var read: Dictionary = {}
	for entry: Variant in await in_batches(_project_scripts(), _hierarchy_among):
		read[str((entry as Array)[0])] = (entry as Array)[1]
	for script_path: String in _project_scripts():
		await breathe()
		var source: String = source_of(script_path)
		if source.is_empty():
			continue
		var scan: Dictionary = read.get(script_path, {"loops": PackedStringArray(), "readies": PackedStringArray(),
			"freed": PackedStringArray()}) as Dictionary
		scan["double"] = PackedStringArray()
		scan["freed_pins"] = PackedStringArray()
		scan["no_pins"] = true
		# A file that pins nothing has neither pin note to give, and both readers answer nothing for it. Asking them
		# anyway was not free: each takes the pins it was HANDED only when that list is non-empty, and reads the file
		# again from the beginning when it is - so every one of the thousand files with no pin in it paid for the pin
		# grammar three times over.
		var pins: PackedStringArray = pinned_anchors(source)
		if not pins.is_empty():
			scan["no_pins"] = false
			scan["double"] = double_follow_anchors(source, pins)
			scan["freed_pins"] = freed_pin_anchors(source, pins)
		_hierarchy_findings_of(script_path, scan, findings)


## What the plain text hierarchy notes find in each of `paths`, as [[path, {loops, readies, freed}], ...] for the scripts
## that have anything to say. Text in and lists out, so a worker thread may ask it.
static func _hierarchy_among(paths: PackedStringArray) -> Array:
	var found: Array = []
	for script_path: String in paths:
		var source: String = source_of(script_path)
		if source.is_empty():
			continue
		var scan: Dictionary = {"loops": reparenting_children_loops(source), "readies": self_reparent_in_ready(source),
			"freed": freed_parent_references(source)}
		if (scan["loops"] as PackedStringArray).is_empty() and (scan["readies"] as PackedStringArray).is_empty() \
				and (scan["freed"] as PackedStringArray).is_empty():
			continue
		found.append([script_path, scan])
	return found


static func _hierarchy_findings_of(script_path: String, scan: Dictionary, findings: Array[Dictionary]) -> void:
	for loop_variable: String in scan["loops"]:
		_add(findings, "info", "reparent-while-iterating", script_path,
			"This walk over a node's children moves %s while it is walking them. Godot's child list is live, so every child after the moved one shifts down and the loop skips it - half the children quietly never get their turn. Walk a copy instead (add .duplicate() to the children), or use the sheet's For Each Child row, which always takes the snapshot for you."
				% loop_variable)
		(findings[findings.size() - 1] as Dictionary)["subject"] = loop_variable
	for call_text: String in scan["readies"]:
		_add(findings, "info", "reparent-in-ready", script_path,
			"\"%s\" moves this object to a new parent while the old parent is still adding its children, and Godot refuses that outright. Do it after the tree has settled instead."
				% call_text)
		(findings[findings.size() - 1] as Dictionary)["subject"] = call_text
	for held: String in scan["freed"]:
		_add(findings, "info", "freed-parent-reference", script_path,
			"%s keeps hold of an object whose parent this file frees. A child is destroyed with its parent, so %s is left pointing at nothing and the next line that uses it crashes. Ask whether it is still there before touching it."
				% [held, held])
		(findings[findings.size() - 1] as Dictionary)["subject"] = held
	# The two ways the pin words and the child words get crossed. Notes, never warnings:
	# both mechanisms are honest and both files run - they just do a thing the author did not
	# mean, and there is nowhere else a person would be told.
	# One grammar walk for both notes: each of them would otherwise ask for the same answer.
	if bool(scan["no_pins"]):
		return
	for anchor: String in scan["double"]:
		_add(findings, "info", "double-follow", script_path,
			"This object is BOTH a child of %s and pinned to it. Being a child already carries it, so the pin writes its place a second time from the same source and the two fight every frame - the classic \"it drifts twice as fast\" bug. Keep one: Unpin, or take it out of %s and let the pin do the carrying."
				% [anchor, anchor])
		(findings[findings.size() - 1] as Dictionary)["subject"] = anchor
	for anchor: String in scan["freed_pins"]:
		_add(findings, "info", "pin-to-freed-object", script_path,
			"This object is pinned to %s and this file frees %s without ever unpinning. The pin keeps reading a place off a node that is gone, and the first frame after the free is a \"previously freed instance\" crash. Unpin before the free, or ask whether %s is still there."
				% [anchor, anchor, anchor])
		(findings[findings.size() - 1] as Dictionary)["subject"] = anchor


# ── what mirroring has to drag along ─────────────────────────────────────────────
#
# Mirroring a BODY mirrors its children; mirroring a SPRITE mirrors the picture and nothing else.
# That one sentence is behind two of the most common "why does this only work facing right" bug
# reports there are, and neither one announces itself: the game runs, the character turns, and the
# attack simply misses on one side. Both notes below are advisory - the code is not wrong, it is
# incomplete - and both name the one edit that completes it.


## The spellings that mirror a WHOLE object (its children come along), as a plain text test. The
## same shapes the reading claims, kept here so a hand-written line and a picked row are one check.
static func mirrors_whole_object(source: String) -> bool:
	for line: String in source.split("\n"):
		var text: String = line.strip_edges()
		if not text.contains("scale.x = "):
			continue
		var value: String = text.substr(text.find("scale.x = ") + 10).strip_edges()
		if value in ["-1", "-1.0"] or value.begins_with("-1.0 if ") or value.begins_with("-1 if ") \
				or value.begins_with("sign(") or value.begins_with("signf(") or value.begins_with("-"):
			return true
	return false


## True when the only mirroring in this file is a sprite's own flag - the case where the picture
## turns and the hitbox, the muzzle and the ray all stay exactly where they were.
static func mirrors_only_a_sprite(source: String) -> bool:
	return source.contains("flip_h = ") and not mirrors_whole_object(source)


## The casts this file declares whose reach is never signed by the facing. A ray is the classic
## one: `target_position` is a fixed offset, so a character that mirrors only its sprite attacks to
## the right forever. Returns the names in declaration order, "" none.
static func rays_not_following_facing(source: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not mirrors_only_a_sprite(source):
		return out
	if source.contains("target_position") and source.contains("scale.x"):
		return out  # the reach IS signed by the facing somewhere in this file
	for line: String in source.split("\n"):
		var text: String = line.strip_edges()
		if not text.begins_with("@onready var ") and not text.begins_with("var "):
			continue
		var declared: String = _declared_name_of_class(text, ["RayCast2D", "ShapeCast2D"])
		if not declared.is_empty() and not out.has(declared):
			out.append(declared)
	return out


## The text children this file holds that sit under something it mirrors WHOLE, with nothing
## putting them back upright. A mirrored parent writes its children's text backwards, which is the
## other half of the same sentence.
static func labels_under_a_mirrored_body(source: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not mirrors_whole_object(source):
		return out
	if source.contains("signf(scale.x)") or source.contains("sign(scale.x)"):
		return out  # something already keeps a child upright
	for line: String in source.split("\n"):
		var text: String = line.strip_edges()
		if not text.begins_with("@onready var ") and not text.begins_with("var "):
			continue
		var declared: String = _declared_name_of_class(text, ["Label", "RichTextLabel", "Label3D"])
		if not declared.is_empty() and not out.has(declared):
			out.append(declared)
	return out


## The name a declaration line binds when its TYPE is one of `classes`, "" otherwise. Reads the type
## hint and the cast alike, because both spellings say the same thing about what the name holds.
static func _declared_name_of_class(line: String, classes: Array) -> String:
	var head: String = line.trim_prefix("@onready ").trim_prefix("var ").strip_edges()
	var name_text: String = head.split(":")[0].split(" ")[0].strip_edges()
	if name_text.is_empty():
		return ""
	for class_text: String in classes:
		if line.contains(": %s " % class_text) or line.contains(": %s=" % class_text) \
				or line.contains(" as %s" % class_text) or line.rstrip(" ").ends_with(": %s" % class_text):
			return name_text
	return ""


## The two facing notes, over the project's own scripts.
static func check_facing_follows(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for script_path: String in _project_scripts():
		var source: String = source_of(script_path)
		if source.is_empty():
			continue
		for ray_name: String in rays_not_following_facing(source):
			_add(findings, "info", "ray-not-following-facing", script_path,
				"This file mirrors a sprite, which turns the picture and nothing else - so %s keeps pointing the same way whichever way the character faces. That is the \"attacks only work facing right\" bug. Put %s under a node you mirror with Set Mirrored (whole object) and it turns with the character."
					% [ray_name, ray_name])
			(findings[findings.size() - 1] as Dictionary)["subject"] = ray_name
		for label_name: String in labels_under_a_mirrored_body(source):
			_add(findings, "info", "label-under-a-mirrored-body", script_path,
				"This file mirrors a whole object, so everything under it mirrors too - including %s, whose text comes out backwards every time the character faces left. A Keep Upright row on %s re-negates its scale and the text stays readable."
					% [label_name, label_name])
			(findings[findings.size() - 1] as Dictionary)["subject"] = label_name


# ── the notes a project leaves itself ────────────────────────────────────────────
#
# A TODO or a FIXME is how a project tracks itself, and until now it was invisible outside the code.
# Each one is a NOTE - never a warning: an unfinished thought is not a fault, it is a thing somebody
# meant to come back to, and the Doctor is where a person looks for the list of those.


## The directories a project's OWN scripts are never in. `eventsheet_addons/` and the plugin itself
## are shipped code (and `eventsheet_addons/` is compiler output besides), so their notes are not the
## reader's to do; `.godot` is a cache.
const _TASK_NOTE_SKIPPED_DIRS: PackedStringArray = ["addons", "eventsheet_addons"]


## Every TODO / FIXME / HACK / NOTE comment in the project's own scripts, one finding per line,
## with the file and the line number so the report can jump straight to it.
static func check_task_notes(findings: Array[Dictionary]) -> void:
	var looked: int = 0
	for script_path: String in _project_script_paths():
		looked += 1
		await breathe_every(looked)
		var source: String = source_of(script_path)
		# Every marker is spelled after a `#`, so a file with no `#` has no note to find.
		if source.is_empty() or not source.contains("#"):
			continue
		var lines: PackedStringArray = source.split("
")
		for line_index: int in range(lines.size()):
			var note: Dictionary = task_note_in(lines[line_index])
			if note.is_empty():
				continue
			_add(findings, "info", "task-note", script_path,
				"%s at line %d: %s" % [str(note.get("marker", "")), line_index + 1,
					str(note.get("text", ""))], line_index + 1)


## The task note one line carries, as {"marker", "text"}, or {} when the line is not one.
##
## The `#` must open the comment part of the line, which is what a note IS - a `# TODO` written
## inside a string literal is content somebody wrote, not a note about the code. Kept here rather
## than in the reading grammar because the Doctor runs headless, with no editor around it.
static func task_note_in(line: String) -> Dictionary:
	var hash_at: int = line.find("#")
	if hash_at < 0:
		return {}
	var before: String = line.substr(0, hash_at)
	if before.count("\"") % 2 == 1 or before.count("'") % 2 == 1:
		return {}
	var comment: String = line.substr(hash_at + 1).strip_edges()
	# `##` is a doc comment - what a thing IS, not a note about finishing it.
	if comment.begins_with("#"):
		comment = comment.substr(1).strip_edges()
	for marker: String in ["TODO", "FIXME", "HACK", "NOTE"]:
		if comment == marker or comment.begins_with("%s " % marker) or comment.begins_with("%s:" % marker):
			return {"marker": marker, "text": comment}
	return {}


## Every .gd under res:// that belongs to the PROJECT rather than to a plugin or to generated output.
static func _project_script_paths() -> PackedStringArray:
	return _walk_files(_TASK_NOTE_SKIPPED_DIRS, func(path: String) -> bool:
		return path.ends_with(".gd"))


## The scripts among `candidates` that are known sheets, a handful of files at a time. The first look
## in the editor also seeds the record from what already exists and drops paths that are gone.
static func _known_among_sliced(candidates: PackedStringArray, options: Dictionary) -> PackedStringArray:
	var open_paths: PackedStringArray = PackedStringArray(options.get("open_paths", PackedStringArray()))
	KnownSheets.seed_once(candidates, KnownSheets.saved_tab_paths(),
		PackedStringArray(options.get("recent_paths", PackedStringArray())), open_paths, KnownSheets.backup_folders())
	KnownSheets.prune()
	var known: PackedStringArray = PackedStringArray()
	var looked: int = 0
	var open: Dictionary = {}
	for path: String in open_paths:
		open[path.simplify_path()] = true
	var record: Dictionary = KnownSheets.recorded()
	for script_path: String in candidates:
		if open.has(script_path) or record.has(script_path) or _has_banner(script_path):
			known.append(script_path)
		looked += 1
		await breathe_every(looked)
	return known

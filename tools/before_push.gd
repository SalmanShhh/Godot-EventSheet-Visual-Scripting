# Godot EventSheets - the one command to run before a push.
#
#   "$GODOT" --headless --path . --script tools/before_push.gd
#
# It finds what a push most often turns red for: a file that was not refreshed (a picture, a help copy,
# the vocabulary reference, a translation) and a broken text rule. It looks at what origin/main does not
# have yet plus what `git status` says, runs only the checks those files call for, names each failure
# with the command that repairs it, and says what it skipped. Exit 1 on any failure. It is NOT the
# verdict: the full suite runs on GitHub on every push.
#
# Nothing at the top of this file may name the editor or the compiler: loading either costs far more
# than every quick check together, so the checks that need them load them when they are wanted.
@tool
extends SceneTree

const PICK := preload("res://tools/pick_tests.gd")
const PICTURE_BYTES := preload("res://tools/doc_shots/picture_bytes.gd")
const HELP_COPIES := preload("res://tools/help_copies.gd")

const GODOT := "\"$GODOT\" --headless --path . --script "
const RUNNER_TRAIL := "res://.godot/test_progress/serial.log"
## The nine language files are the ones whose every cell is filled.
const TRANSLATIONS := "res://addons/eventsheet/translations"
const LANGUAGE_FILES: PackedStringArray = ["de", "es", "fr", "it", "ja", "ko", "ru", "zh_CN"]

## The suite tests a kind of change calls for, the words for that kind, and what repairs a failure.
const TEST_GROUPS: Array[Dictionary] = [
	{"kind": "editor", "what": "editor code", "tests": ["window_placement_test"],
		"repair": "open the window through EventSheetWindowPlacement, then run this again"},
	{"kind": "words", "what": "translations or registered words",
		"tests": ["vocabulary_l10n_test", "translation_catalogs_test"],
		"repair": GODOT + "tools/harvest_translations.gd   (then fill the cells it added)"},
	{"kind": "packs", "what": "behaviour packs", "tests": ["pack_variable_descriptions_test", "pack_variable_docs_test"],
		"repair": "describe the variable in its builder, then " + GODOT + "tools/build_sample_behaviors.gd"},
	{"kind": "docs", "what": "docs", "tests": ["docs_truth_test", "docs_links_test", "docs_integrity_test"],
		"repair": "correct the page named above"},
]

var _failed: int = 0


func _init() -> void:
	var changed: PackedStringArray = PICK.changed_files()
	var kinds: Dictionary = kinds_of(changed)
	print("before push: %d changed file(s) against origin/main" % changed.size())
	_always(changed)
	_tests_for(kinds)
	_help_pages(kinds)
	_vocabulary(kinds)
	_picture_readings(changed, kinds)
	_main_run()
	if _failed == 0:
		print("before push: nothing found. GitHub runs everything.")
	else:
		print("before push: %d check(s) failed." % _failed)
	quit(0 if _failed == 0 else 1)


## Which kinds of file changed, as {kind: true}: editor, words, packs, docs, vocabulary.
static func kinds_of(changed: PackedStringArray) -> Dictionary:
	var kinds: Dictionary = {}
	for path: String in changed:
		var relative: String = path.trim_prefix("res://").replace("\\", "/")
		var words: bool = relative.begins_with("addons/eventsheet/translations/") \
			or relative.begins_with("addons/eventforge/registration/")
		var packs: bool = relative.begins_with("eventsheet_addons/") or relative.begins_with("tools/pack_builders/") \
			or relative.begins_with("addons/eventsheet_library/")
		if relative.ends_with(".gd") and (relative.begins_with("addons/eventsheet/") or relative.begins_with("addons/eventforge/")):
			kinds["editor"] = true
		if words:
			kinds["words"] = true
		if packs:
			kinds["packs"] = true
		if relative.begins_with("docs/") or relative.begins_with("addons/eventsheet/help/") or relative == "README.md" \
				or relative == "CHANGELOG.md":
			kinds["docs"] = true
		if packs or relative.begins_with("addons/eventforge/registration/") or relative == "addons/eventforge/vocabulary_doc.gd" \
				or relative == "EVENTSHEETS-VOCABULARY.md":
			kinds["vocabulary"] = true
	return kinds


# ── the checks that always run ──────────────────────────────────────────────────


func _always(changed: PackedStringArray) -> void:
	var started: int = Time.get_ticks_msec()
	var list: Variant = JSON.parse_string(FileAccess.get_file_as_string(PICTURE_BYTES.DEFAULT_LIST))
	var shots: Array = (list as Dictionary).get("shots", []) if list is Dictionary else []
	_report("picture bytes", picture_problems(shots),
		"powershell -File tools/doc_shots.ps1 -Out <folder> -Install -Only <names>", started)
	started = Time.get_ticks_msec()
	_report("help copies", HELP_COPIES.drifted_copies(HELP_COPIES.collect_pages()), GODOT + "tools/build_help_bundle.gd",
		started)
	started = Time.get_ticks_msec()
	_report("translation files", translation_problems(catalog_files(), language_files()),
		"replace the long dash with \" - \" and fill every cell of the nine language files", started)
	started = Time.get_ticks_msec()
	_report("home paths and style (changed files)", text_problems(changed),
		"edit the line named above", started)


## Each shot whose picture is missing, or whose icons, listed files or picture bytes are not what its
## entry recorded.
static func picture_problems(shots: Array) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	for shot: Dictionary in shots:
		var target: String = str(shot.get("target", ""))
		var path: String = target if target.contains("://") else "res://" + target
		if not FileAccess.file_exists(path):
			problems.append("%s: the picture is missing" % shot.get("name", ""))
			continue
		var recorded: Dictionary = shot.get("fingerprint", {})
		var now: Dictionary = PICTURE_BYTES.of_shot(shot, path)
		var moved: PackedStringArray = PackedStringArray()
		for key: String in ["icons", "files", "png"]:
			if str(recorded.get(key, "")) != str(now.get(key, "")):
				moved.append(key)
		if not moved.is_empty():
			problems.append("%s: %s moved" % [shot.get("name", ""), ", ".join(moved)])
	return problems


## Every translation catalog the plugin ships.
static func catalog_files() -> PackedStringArray:
	var found: PackedStringArray = csv_files("res://addons/eventsheet")
	found.append_array(csv_files("res://eventsheet_addons"))
	return found


static func csv_files(folder: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".csv"):
			found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(csv_files(folder.path_join(sub)))
	return found


static func language_files() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for language: String in LANGUAGE_FILES:
		found.append(TRANSLATIONS.path_join(language + ".csv"))
	return found


## The catalogs that hold a long dash, and the rows of `words` with an empty translation.
static func translation_problems(catalogs: PackedStringArray, words: PackedStringArray) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var long_dash: String = String.chr(0x2014)
	for path: String in catalogs:
		if FileAccess.get_file_as_string(path).contains(long_dash):
			problems.append("%s: holds a long dash" % path)
	for path: String in words:
		var handle: FileAccess = FileAccess.open(path, FileAccess.READ)
		if handle == null:
			continue
		handle.get_csv_line()
		while not handle.eof_reached():
			var row: PackedStringArray = handle.get_csv_line()
			if row.size() == 1 and row[0].is_empty():
				continue
			if row.size() < 2 or row[1].strip_edges().is_empty():
				problems.append("%s: empty cell for \"%s\"" % [path, row[0]])
	return problems


## The home paths and style breaks in the files of `changed`, found by the suite's own two rules.
static func text_problems(changed: PackedStringArray) -> PackedStringArray:
	var personal: GDScript = load("res://tests/personal_paths_test.gd")
	var style: GDScript = load("res://tests/style_guide_test.gd")
	var problems: PackedStringArray = PackedStringArray()
	for entry: String in changed:
		var path: String = entry if entry.contains("://") else "res://" + entry
		if not FileAccess.file_exists(path) or path == personal.SELF_PATH:
			continue
		if personal.TEXT_EXTENSIONS.has(path.get_extension().to_lower()) and not _under(path, personal.LOCAL_STATE_DIRS):
			var leak: String = personal._first_violation(path, FileAccess.get_file_as_string(path))
			if not leak.is_empty():
				problems.append(leak)
		var styled: bool = path.begins_with("user://")
		for root: String in style.SCAN_ROOTS:
			styled = styled or path.begins_with(root + "/")
		if styled and path.get_extension() == "gd" and not path.begins_with(style.LIBRARY_ROOT + "/"):
			var exempted: PackedStringArray = PackedStringArray()
			style._scan_file(path, problems, exempted)
	return problems


static func _under(path: String, folders: Array) -> bool:
	for part: String in path.trim_prefix("res://").get_base_dir().split("/", false):
		if folders.has(part):
			return true
	return false


# ── the checks a kind of change calls for ───────────────────────────────────────


## The suite's own tests for what changed, in one second process of the ordinary runner.
func _tests_for(kinds: Dictionary) -> void:
	var names: PackedStringArray = PackedStringArray()
	var groups: Array[Dictionary] = []
	for group: Dictionary in TEST_GROUPS:
		if kinds.has(group["kind"]):
			groups.append(group)
			names.append_array(PackedStringArray(group["tests"]))
		else:
			print("  skipped  %s - no %s changed" % [", ".join(PackedStringArray(group["tests"])), group["what"]])
	if names.is_empty():
		return
	OS.set_environment("EVENTFORGE_TEST_ONLY", ",".join(names))
	OS.set_environment("EVENTFORGE_TEST_SHARD", "")
	var output: String = _godot(["--script", "tests/run_tests.gd"])
	OS.set_environment("EVENTFORGE_TEST_ONLY", "")
	var took: Dictionary = {}
	for line: String in FileAccess.get_file_as_string(RUNNER_TRAIL).split("\n", false):
		var parts: PackedStringArray = line.split(" ", false)
		if parts.size() == 3 and parts[0] == "DONE":
			took[parts[1].get_basename()] = float(parts[2]) / 1000.0
	var failures: Dictionary = failures_in(output)
	for group: Dictionary in groups:
		for test_name: String in group["tests"]:
			var problems: PackedStringArray = failures.get(test_name, PackedStringArray())
			if not took.has(test_name) and problems.is_empty():
				problems = PackedStringArray(["the test never finished; run it alone with EVENTFORGE_TEST_ONLY"])
			_say(test_name, problems, group["repair"], float(took.get(test_name, 0.0)))


## {test name: its [FAIL] lines} out of a runner's output.
static func failures_in(output: String) -> Dictionary:
	var found: Dictionary = {}
	var named: RegEx = RegEx.create_from_string("\\[FAIL\\]\\s+(?:run_tests: )?([A-Za-z0-9_]+)")
	for line: String in output.split("\n"):
		var at: RegExMatch = named.search(line)
		if at == null or line.contains("deliberate_probe_not_a_failure"):
			continue
		var test_name: String = at.get_string(1)
		var lines: PackedStringArray = found.get(test_name, PackedStringArray())
		lines.append(line.strip_edges().left(300))
		found[test_name] = lines
	return found


## The whole of the shipped help against docs/, the page list and the search file included.
func _help_pages(kinds: Dictionary) -> void:
	if not kinds.has("docs"):
		print("  skipped  help page list and search file - no docs changed")
		return
	var started: int = Time.get_ticks_msec()
	var bundle: GDScript = load("res://tools/build_help_bundle.gd")
	_report("help page list and search file", bundle.drifted_pages(bundle.collect_pages()),
		GODOT + "tools/build_help_bundle.gd", started)


func _vocabulary(kinds: Dictionary) -> void:
	if not kinds.has("vocabulary"):
		print("  skipped  vocabulary reference - no registered words or packs changed")
		return
	var started: int = Time.get_ticks_msec()
	var output: String = _godot(["--script", "tools/vocabulary_doc.gd", "--", "--check"])
	var problems: PackedStringArray = PackedStringArray()
	if not output.contains("vocabulary doc drifted=0"):
		problems.append("the committed vocabulary reference is not what the generator writes")
	_report("vocabulary reference", problems, GODOT + "tools/vocabulary_doc.gd", started)


## The words of a picture's own sheets, for the pictures this change could have made stale.
func _picture_readings(changed: PackedStringArray, kinds: Dictionary) -> void:
	var list: Variant = JSON.parse_string(FileAccess.get_file_as_string(PICTURE_BYTES.DEFAULT_LIST))
	var touched: Array = shots_to_read((list as Dictionary).get("shots", []) if list is Dictionary else [], changed, kinds)
	if touched.is_empty():
		print("  skipped  picture readings - no plugin code, words, packs or pictured sheet changed")
		return
	var started: int = Time.get_ticks_msec()
	load("res://addons/eventforge/importer/lift_cache.gd").enabled = false
	var fingerprints: GDScript = load("res://tools/doc_shots/fingerprints.gd")
	var problems: PackedStringArray = PackedStringArray()
	var stale: PackedStringArray = PackedStringArray()
	for shot: Dictionary in touched:
		var recorded: Dictionary = shot.get("fingerprint", {})
		if str(recorded.get("reading", "")) != str(fingerprints.reading(PICTURE_BYTES.sources_of(shot))):
			problems.append("%s: reading moved" % shot.get("name", ""))
			stale.append(str(shot.get("name", "")))
	_report("picture readings (%d)" % touched.size(), problems,
		"powershell -File tools/doc_shots.ps1 -Out <folder> -Install -Only %s" % ",".join(stale), started)


## The words in a picture come from the vocabulary and the editor as much as from its sheet, so a change to
## either (or to a pack, which brings rows of its own) reads every picture that shows a sheet.
static func shots_to_read(shots: Array, changed: PackedStringArray, kinds: Dictionary) -> Array:
	if not (kinds.has("editor") or kinds.has("words") or kinds.has("packs")):
		return shots_of_sheets(shots, changed)
	return shots.filter(func(shot: Dictionary) -> bool: return not PICTURE_BYTES.sources_of(shot).is_empty())


## The shots that open one of the changed files.
static func shots_of_sheets(shots: Array, changed: PackedStringArray) -> Array:
	var sheets: Dictionary = {}
	for path: String in changed:
		sheets[path.trim_prefix("res://")] = true
	var touched: Array = []
	for shot: Dictionary in shots:
		for source: String in PICTURE_BYTES.sources_of(shot):
			if sheets.has(source.trim_prefix("res://")):
				touched.append(shot)
				break
	return touched


## Whether the last finished run on main is red, and which tests it named. A note, not a failure of
## this checkout.
func _main_run() -> void:
	var listed: Variant = _gh(["run", "list", "--branch", "main", "--workflow", "CI", "--status", "completed",
		"--limit", "1", "--json", "databaseId,conclusion"])
	if not listed is Array or (listed as Array).is_empty():
		print("  main run: not asked (gh is not here or did not answer)")
		return
	var last: Dictionary = (listed as Array)[0]
	if str(last.get("conclusion", "")) != "failure":
		print("  main run: the last finished one is %s" % last.get("conclusion", "unknown"))
		return
	var named: PackedStringArray = PackedStringArray()
	var viewed: Variant = _gh(["run", "view", str(int(last["databaseId"])), "--json", "jobs"])
	for job: Dictionary in (viewed as Dictionary).get("jobs", []) if viewed is Dictionary else []:
		if str(job.get("conclusion", "")) != "failure":
			continue
		var tests: PackedStringArray = PackedStringArray()
		var notes: Variant = _gh(["api", "repos/{owner}/{repo}/check-runs/%d/annotations" % int(job["databaseId"])])
		for note: Dictionary in notes if notes is Array else []:
			for test_name: String in failures_in(str(note.get("message", ""))):
				if not tests.has(test_name):
					tests.append(test_name)
		named.append("%s (%s)" % [job.get("name", ""), ", ".join(tests) if not tests.is_empty() else "no test named"])
	print("  main run: RED - %s. Repair that before pushing more on top of it." % ", ".join(named))


## What gh answered, parsed, or null when it is not here or did not answer.
func _gh(arguments: Array) -> Variant:
	var output: Array = []
	if OS.execute("gh", PackedStringArray(arguments), output, false) != 0 or output.is_empty():
		return null
	var json := JSON.new()
	return json.data if json.parse(str(output[0])) == OK else null


# ── reporting ───────────────────────────────────────────────────────────────────


## Runs this Godot again on this project and returns everything it printed.
func _godot(arguments: Array) -> String:
	var output: Array = []
	var full: PackedStringArray = PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://")])
	full.append_array(PackedStringArray(arguments))
	OS.execute(OS.get_executable_path(), full, output, true)
	return "\n".join(PackedStringArray(output))


func _report(name: String, problems: PackedStringArray, repair: String, started: int) -> void:
	_say(name, problems, repair, float(Time.get_ticks_msec() - started) / 1000.0)


func _say(name: String, problems: PackedStringArray, repair: String, seconds: float) -> void:
	print("  %s  %s (%.1f s)" % ["ok  " if problems.is_empty() else "FAIL", name, seconds])
	if problems.is_empty():
		return
	_failed += 1
	for problem: String in problems.slice(0, 20):
		print("          %s" % problem)
	if problems.size() > 20:
		print("          ... and %d more" % (problems.size() - 20))
	print("        repair: %s" % repair)

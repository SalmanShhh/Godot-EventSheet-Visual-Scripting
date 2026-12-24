# EventForge - asynchronous "open a .gd as a sheet" job.
#
# Opening a .gd runs two passes: a fast raw line pass (rows + verbatim code blocks) and the ACE
# lift, which reverse-matches every function against the descriptor templates and then recompiles
# the whole sheet to byte-verify it. The lift is the expensive half - seconds on a large file - and
# run inline it froze the editor solid with no repaint, which reads as a crash.
#
# So the lift runs on a WORKER THREAD and the caller polls. `await` was not an option: any GDScript
# function containing `await` becomes a coroutine, and every existing caller of attempt_lift would
# become a parse error.
#
# THREAD SAFETY, in three parts:
#   1. EventSheetCompiler holds a mutex over compile() and emit_function_block_text() - the lift's
#      byte-verify recompiles from this thread while compile-on-save/Project Doctor may compile
#      from the main one, and they share per-compile working-state statics plus a temporary
#      output file.
#   2. warm_registries() forces every lazily-built static the import path reads (the ACE descriptor
#      cache, the reverse-template index, the block-kind registry, the codegen template regex) to
#      be built on the MAIN thread first, so the worker only ever READS them.
#   3. The sheet the worker builds is touched by nobody else until the job reports done.
#
# ONE JOB AT A TIME: the lifter's progress/cancel state is process-wide statics, so a second start()
# is refused while one is running.
@tool
class_name EventSheetOpenJob
extends RefCounted

## The lifted-sheet memory, by path so the first open of a session compiles it only when a file is read.
const LIFT_CACHE_PATH: String = "res://addons/eventforge/importer/lift_cache.gd"

## Set while the Project Doctor is opening scripts on a worker of its own: called by `start()` so the
## reader's open takes the lifter first (the Doctor's worker stops and carries on once this one is done).
## It only ASKS that worker to stop; it never waits for it.
static var preempt_background: Callable = Callable()
## The question that goes with it: is the Doctor's worker still running. The reader's own worker is started
## once the answer is no, and the open call returns at once - waiting for the Doctor's worker to leave the
## function it is in was as long as that function took, on a very large script most of a second, in the click that
## opened a sheet.
static var background_running: Callable = Callable()
## The job most recently started, to answer `lifting_now`.
static var _latest: WeakRef = null
## Jobs dropped while their worker was still running. Each is held until the worker has left, and joined
## then, so dropping one never waits for it. The lifter takes one job at a time, so a new one starts after.
static var _dropped: Array[EventSheetOpenJob] = []

var _thread: Thread = null
var _path: String = ""
var _source_lines: int = 0
var _sheet: EventSheetResource = null
var _started_msec: int = 0
var _finished_msec: int = 0
var _canceled: bool = false
## True from `start()` until the Doctor's worker has stopped and this job's own worker has begun.
var _deferred: bool = false


## Builds every lazily-initialised static the import path reads, on the calling (main) thread.
## Cheap once warm; the first call pays the one-time descriptor/registry build. Called by start(),
## and safe to call earlier (plugin boot deliberately does NOT - it would undo the lazy-boot win).
static func warm_registries() -> void:
	# The descriptor cache and the main-thread bridge lookup, forced without the copy of the whole
	# vocabulary that reading the array back would have made - warming is about building the static,
	# not about having the list.
	ACERegistry.descriptor_count()
	EventSheetACELifter._build_reverse_entries()
	EventSheetACELifter.warm_matchers()
	EventSheetBlockRegistry.all_kinds()
	# The codegen template regex, compiled lazily on first substitution: the verify compile would
	# otherwise build it on the worker thread.
	EventSheetActionCodegen._apply_template("{warm}", {"warm": ""})


## Whether a job of this kind has its worker running right now: what anything else that wants the lifter waits on.
static func lifting_now() -> bool:
	if _dropped.any(func(dropped: EventSheetOpenJob) -> bool: return dropped._thread != null and dropped._thread.is_alive()):
		return true
	var job: Object = _latest.get_ref() if _latest != null else null
	if job == null:
		return false
	var open_job: EventSheetOpenJob = job as EventSheetOpenJob
	return open_job._deferred or (open_job._thread != null and open_job._thread.is_alive())


## Starts the import. Returns false when the file is missing or a job is already running.
func start(path: String) -> bool:
	if _thread != null or _deferred:
		return false
	if not FileAccess.file_exists(path):
		return false
	if preempt_background.is_valid():
		preempt_background.call()
	_path = path
	_sheet = null
	_canceled = false
	_finished_msec = 0
	var source: String = FileAccess.get_file_as_string(path)
	_source_lines = source.split("\n").size()
	_latest = weakref(self)
	_started_msec = Time.get_ticks_msec()
	if _must_wait():
		# The Doctor's worker, or a dropped job's, is still busy; this job's worker begins when it has left (`is_done`).
		_deferred = true
		EventSheetACELifter.set_progress_phase("reading")
		return true
	return _begin_worker()


## Whether another worker still holds the lifter. Joins the dropped jobs whose workers have left.
static func _must_wait() -> bool:
	for index: int in range(_dropped.size() - 1, -1, -1):
		if _dropped[index]._thread == null or not _dropped[index]._thread.is_alive():
			_dropped[index].finish()
			_dropped.remove_at(index)
	return not _dropped.is_empty() or (background_running.is_valid() and bool(background_running.call()))


## Drops this job: it is told to stop and nobody will ask for its sheet. Returns at once.
func drop() -> void:
	cancel()
	if _thread != null and _thread.is_alive():
		_dropped.append(self)
		return
	finish()


## Starts the worker thread. False never: with no thread to be had the open is made here, synchronously.
func _begin_worker() -> bool:
	_deferred = false
	warm_registries()
	EventSheetACELifter.reset_progress()
	EventSheetACELifter.set_progress_phase("reading")
	if _canceled:
		EventSheetACELifter.set_cancel_requested(true)
	_thread = Thread.new()
	if _thread.start(_run) != OK:
		# No thread available (a platform without threading): fall back to the synchronous open so
		# the file still opens - slowly, but it opens.
		_thread = null
		_run()
		_finished_msec = Time.get_ticks_msec()
		return true
	return true


## The worker body. Runs the raw import first, then the lift, so the phase the strip shows matches
## what is actually happening.
func _run() -> void:
	var source: String = FileAccess.get_file_as_string(_path)
	# A file lifted before, unchanged, by the same code and vocabulary, comes back from `.godot/`
	# instead of being lifted again - after it re-emits the source byte for byte (see lift_cache.gd).
	var remembered: EventSheetResource = load(LIFT_CACHE_PATH).fetch(_path, source) as EventSheetResource
	if remembered != null:
		EventSheetACELifter.set_progress_phase("checking")
		EventSheetParseErrors.store_on_sheet(remembered, EventSheetParseErrors.check_file(_path))
		_sheet = remembered
		return
	var importer: EventSheetGDScriptImporter = EventSheetGDScriptImporter.new()
	var raw_sheet: EventSheetResource = importer.import_external(_path, false)
	if raw_sheet == null:
		_sheet = null
		return
	if not EventSheetACELifter.cancel_requested:
		EventSheetACELifter.set_progress_phase("lifting")
		EventSheetACELifter.attempt_lift(raw_sheet, source)
		# A lift that was cut short is the raw sheet and says nothing about the file: never remembered.
		if not EventSheetACELifter.cancel_requested:
			load(LIFT_CACHE_PATH).store(_path, source, raw_sheet)
	if not EventSheetACELifter.cancel_requested:
		# Whether the engine can actually parse this file, asked of the engine itself. It costs a few
		# hundred milliseconds because it runs a second Godot, which is exactly why it belongs here on
		# the worker rather than anywhere near the paint path - and why the answer is cached per file.
		EventSheetACELifter.set_progress_phase("checking")
		EventSheetParseErrors.store_on_sheet(raw_sheet, EventSheetParseErrors.check_file(_path))
	_sheet = raw_sheet


## Whether the worker has stopped. False while it runs; true once there is a result to collect
## (including the no-thread fallback, which finished inside start()).
func is_done() -> bool:
	if _deferred:
		if _must_wait():
			return false
		_begin_worker()
	if _thread == null:
		return _finished_msec > 0
	return _thread.is_started() and not _thread.is_alive()


## Asks the lift to stop at its next function. The job still runs to completion - it just returns
## the RAW sheet, the same state a file that cannot lift at all ends in.
func cancel() -> void:
	_canceled = true
	EventSheetACELifter.set_cancel_requested(true)


func was_canceled() -> bool:
	return _canceled


## Joins the worker and returns the imported sheet (null when the file could not be read). Must be
## called once is_done(); calling it earlier blocks until the worker stops.
func finish() -> EventSheetResource:
	# A caller with no frames to wait over joins a job that had not started yet: it starts and runs now.
	if _deferred and not _canceled:
		for dropped: EventSheetOpenJob in _dropped:
			dropped.finish()
		_dropped.clear()
		_begin_worker()
	_deferred = false
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
		_finished_msec = Time.get_ticks_msec()
	EventSheetACELifter.set_progress_phase("")
	EventSheetACELifter.set_cancel_requested(false)
	return _sheet


## Display state for the progress strip. Read every frame from the main thread; the counters are
## written by the worker without a lock (see EventSheetACELifter) and are display-only.
func progress() -> Dictionary:
	var now: int = _finished_msec if _finished_msec > 0 else Time.get_ticks_msec()
	return {
		"path": _path,
		"phase": EventSheetACELifter.progress_phase,
		"lines": _source_lines,
		"functions_total": EventSheetACELifter.progress_functions_total,
		"functions_done": EventSheetACELifter.progress_functions_done,
		"elapsed_seconds": float(now - _started_msec) / 1000.0,
		"canceled": _canceled
	}


## 0.0-1.0 for the progress hairline. The reading pass creeps (the function count is not known
## yet), lifting fills the long middle by functions done, and the two checks that follow sit at the
## end, so the line never sits dead at zero and never reaches the end before the open does.
func progress_ratio() -> float:
	var phase: String = EventSheetACELifter.progress_phase
	var total: int = EventSheetACELifter.progress_functions_total
	if phase == "checking":
		return 0.94
	if phase == "verifying" or phase == "done":
		return 0.88
	if total <= 0:
		return minf(float(Time.get_ticks_msec() - _started_msec) / 4000.0, 0.9) * 0.08
	return 0.08 + 0.8 * clampf(float(EventSheetACELifter.progress_functions_done) / float(total), 0.0, 1.0)


## The pass the open is in, in the words the status line uses: what is happening and how far in,
## with the seconds once the open has gone past half a second.
func status_text() -> String:
	var state: Dictionary = progress()
	var phase: String = str(state["phase"])
	var detail: String = EventSheetL10n.translate("reading the code")
	if phase == "lifting" and int(state["functions_total"]) > 0:
		detail = EventSheetL10n.translate("reading functions %d of %d") % [int(state["functions_done"]), int(state["functions_total"])]
	elif phase == "verifying":
		detail = EventSheetL10n.translate("checking the code still matches")
	elif phase == "checking":
		detail = EventSheetL10n.translate("checking the script compiles")
	elif phase == "done":
		detail = EventSheetL10n.translate("finishing up")
	if float(state["elapsed_seconds"]) > 0.5:
		return "%s · %.1f s" % [detail, float(state["elapsed_seconds"])]
	return detail

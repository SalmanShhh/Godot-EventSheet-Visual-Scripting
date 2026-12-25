# EventForge - Test runner entrypoint
# AUTO-DISCOVERS every test in tests/: any script there with `static func run() -> bool` is loaded and
# run, so adding a test is just dropping a file (no registration here). Teardown-style tests (they
# mutate shared state - remove generated files, toggle the plugin) are forced to run LAST so they
# cannot disturb earlier tests. Runs in headless Godot and exits with a status code.
@tool
class_name EventForgeTestRunner
extends SceneTree

const TESTS_DIR := "res://tests/"

## Measured test times, read to deal the shards, and what a file with no line there weighs (about
## the mean of the tests under a second, which the table leaves out).
const TIMES_PATH := "res://tests/test_times.txt"
const UNLISTED_MSEC := 150

## The compiler's default output path. A test that compiles a sheet without naming one writes here,
## in the project ROOT, and leaves the file behind - and while it is there it is one more script in
## res://, so a later test that walks the project's scripts counts it and a test that lists what the
## project ships names it. Which tests see it then depends on which ran first in the same process,
## which the sharding decides, so it is swept after every test rather than left to luck.
const STRAY_COMPILE_OUTPUT := "res://event_sheet_generated.gd"

## The editor's own per-project choices (Simple Mode, the side panel, the look): the reader's, never a
## test's. A test that writes one would hand the next editor session UI the reader never chose, so the
## file is read before the run and checked after every test.
const PROJECT_METADATA := "res://.godot/editor/project_metadata.cfg"
const METADATA_SECTION := "eventsheets"

## Entries at the top of the user folder that the engine, the editor and the parallel launcher (its tail
## lock) write themselves. They are not a test's doing, so the shared-folder check leaves them out.
const USER_FOLDER_ENGINE_NAMES: Array[String] = ["logs", "editor", "shader_cache", "vulkan", "projects",
	"eventforge_suite_tail.lock"]

## False: a test that writes a name outside its own per-process folder is a WARNING, counted in the
## summary. The count is what to bring down; once it reaches zero this flips to true and the same
## finding fails the run instead.
const USER_FOLDER_CHECK_FAILS: bool = false

# Tests that mutate shared state (filesystem / plugin enablement / workspace) must run AFTER everything
# else, in this order, so they never tear down state an earlier test still needs.
const DEFERRED_LAST: Array[String] = [
	"clean_removal_test.gd",
	"plugin_teardown_test.gd",
	"plugin_workspace_test.gd",
	"workspace_shell_test.gd",
	"perf_smoke_test.gd",
]


func _init() -> void:
	# The lifted-sheet memory in `.godot/` would hand a test the answer an earlier run lifted, and the
	# tests of the lift itself need it lifted. Off for the run; lift_cache_test turns it on over a
	# folder of its own.
	load("res://addons/eventforge/importer/lift_cache.gd").enabled = false
	var passed: bool = true
	_start_progress()
	var metadata_before: String = _read_project_metadata()
	var shared_names: Dictionary = {}
	for missing: String in names_without_a_file(OS.get_environment(ONLY_VARIABLE), listed_files()):
		print("[FAIL] run_tests: %s names no test file: %s" % [ONLY_VARIABLE, missing])
		passed = false
	for test_file: String in _test_files():
		_mark_started(test_file)
		var script: GDScript = load(TESTS_DIR + test_file)
		# A test file with a PARSE ERROR does not load as null - it loads as a GDScript with no methods
		# that cannot be instantiated. That used to look exactly like a helper file with no run(), so a
		# broken test VANISHED from the run and the suite still printed "All tests passed.": a false
		# green hiding however many assertions went with it. can_instantiate() separates the two (every
		# real test instantiates; only a broken parse does not). It prints a [FAIL] line as well as
		# failing the verdict, so the usual grep-for-FAIL catches it too.
		# EVERY FILE THAT LOADED GETS A FINISH LINE, including the ones that are not tests. The crash
		# sentinel reads "a START with no DONE after it" as a process that died, so a helper or a
		# broken file that stopped at a bare `continue` would be accused of crashing the moment it
		# happened to be the last file in a shard's slice - and the helper count grows with every
		# shared vocabulary that lands here. The start line still guards the load itself: it is
		# written before load(), so a file that takes the process down while parsing is still named.
		if script == null or not script.can_instantiate():
			print("[FAIL] run_tests: %s failed to load - see the Parse Error above." % test_file)
			push_error("Test %s failed to load (parse error?)." % test_file)
			passed = false
			_mark_finished(test_file, 0)
			continue
		if not _has_static_run(script):
			_mark_finished(test_file, 0)  # a shared helper living in tests/, not a test
			continue
		var user_before: Dictionary = _top_of_user_folder()
		var started_at: int = Time.get_ticks_msec()
		var result: Variant = script.call("run")
		# A run() that gives up without printing would fail the run and name nothing, so the runner
		# names it: a red run always says which file.
		if result is bool:
			passed = bool(result) and passed
			if not bool(result):
				print("[FAIL] %s: run() returned false (%s)" % [test_file.get_basename(), test_file])
		else:
			print("[FAIL] %s: run() did not return a bool (%s)" % [test_file.get_basename(), test_file])
			push_error("Test %s did not return a bool from run()." % test_file)
			passed = false
		_sweep_stray_output()
		_sweep_session_state()
		passed = _sweep_project_metadata(test_file, metadata_before) and passed
		passed = _note_shared_user_folder(test_file, user_before, shared_names) and passed
		_mark_finished(test_file, Time.get_ticks_msec() - started_at)
	_remove_tree(ProjectSettings.globalize_path(EventSheetTestSupport.own_root()))
	_report_shared_user_folder(shared_names)
	if passed:
		print("All tests passed.")
		quit(0)
	else:
		push_error("Some tests failed.")
		quit(1)


## Takes the default-path compile artifact back off disk if the test just run left one, so the next
## test walks the project this repository actually ships.
func _sweep_stray_output() -> void:
	if FileAccess.file_exists(STRAY_COMPILE_OUTPUT):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(STRAY_COMPILE_OUTPUT))


## The plugin's own section of the editor's project metadata, as text: the keys this plugin writes
## (Simple Mode, the side panel, the look). The editor's own keys (recent files, layouts) are its own
## business, and an editor a test starts may rewrite them.
func _read_project_metadata() -> String:
	var metadata := ConfigFile.new()
	if not FileAccess.file_exists(PROJECT_METADATA) or metadata.load(PROJECT_METADATA) != OK:
		return ""
	if not metadata.has_section(METADATA_SECTION):
		return ""
	var said: Dictionary = {}
	for key: String in metadata.get_section_keys(METADATA_SECTION):
		said[key] = metadata.get_value(METADATA_SECTION, key)
	return var_to_str(said)


## Fails the test that changed the plugin's keys in the editor's project metadata, and puts the
## reader's values back so the next test (and the next editor session) starts from what they chose.
func _sweep_project_metadata(test_file: String, before: String) -> bool:
	if _read_project_metadata() == before:
		return true
	print("[FAIL] run_tests: %s changed the editor's project metadata (%s, [%s]) - restored." % [
		test_file, PROJECT_METADATA, METADATA_SECTION])
	var metadata := ConfigFile.new()
	metadata.load(PROJECT_METADATA)
	if metadata.has_section(METADATA_SECTION):
		metadata.erase_section(METADATA_SECTION)
	var restored: Variant = str_to_var(before) if not before.is_empty() else {}
	if restored is Dictionary:
		for key: Variant in (restored as Dictionary).keys():
			metadata.set_value(METADATA_SECTION, str(key), (restored as Dictionary)[key])
	metadata.save(PROJECT_METADATA)
	return false


## Drops the two pieces of PROCESS-STATIC SESSION STATE that one test can leave standing for the
## next. Both are keyed on a file's identity rather than on its contents, which is exactly the shape
## that leaks: a test that rewrites a file an earlier test already read inherits the earlier reading
## and can earn a finding nothing in its own fixtures put there.
##
## It matters MORE serially than in shards, which is the trap: CI runs the whole suite in one process
## on Linux, so a pair that never meet in a sharded run meet there and the failure looks
## platform-specific. Swept between tests rather than inside them, so a test that deliberately seeds
## one of these still reads its own seed all the way through its own run().
##
## The successor catalogue is deliberately NOT swept: it is keyed on every pack file's modified time,
## so it invalidates itself, and rebuilding it means reflecting a hundred packs - a real cost to pay
## after every one of two hundred tests for a leak that does not happen.
func _sweep_session_state() -> void:
	EventSheetRenameEvidence.clear_cache()
	EventSheetLocalTokens.clear_index()


# ── the shared user folder ──────────────────────────────────────────────────────
#
# Every process started on this project shares one user folder (every shard, another checkout, an
# open editor), so a test that writes or deletes a FIXED name there can be broken at random by a
# neighbour. A test's own files belong in `EventSheetTestSupport.own_path(name)`, a folder named for
# the process. After each test the top of the user folder is read again, and any name that is new
# or was rewritten is reported - except this process's per-process folder and the engine's own entries.
# Names another shard wrote in the same moment can show up under the wrong test, which is why the
# summary counts DISTINCT NAMES, not findings, and why the parallel launcher unions the shards'.


## The top level of the user folder as `{name: modified time}`: files and folders, with a folder's
## own time, which moves when something is made or removed directly inside it.
func _top_of_user_folder() -> Dictionary:
	var top: Dictionary = {}
	for file_name: String in DirAccess.get_files_at("user://"):
		top[file_name] = FileAccess.get_modified_time("user://" + file_name)
	for folder_name: String in DirAccess.get_directories_at("user://"):
		top[folder_name] = FileAccess.get_modified_time("user://" + folder_name)
	return top


## Notes what `test_file` left at the top of the user folder, outside its own per-process folder. Returns
## false only when the check is set to fail the run.
func _note_shared_user_folder(test_file: String, before: Dictionary, names: Dictionary) -> bool:
	var after: Dictionary = _top_of_user_folder()
	var found: PackedStringArray = PackedStringArray()
	for entry: String in after:
		# The compiler's own in-flight file (`<name>.efwrite.tmp`) is only ever seen mid-write, so it would
		# make the count depend on timing; the name it belongs to is counted when it lands.
		if entry.begins_with("eventforge_tests_") or USER_FOLDER_ENGINE_NAMES.has(entry) 				or entry.ends_with(".efwrite.tmp"):
			continue
		if not before.has(entry) or before[entry] != after[entry]:
			found.append(entry)
			names[entry] = true
	if found.is_empty():
		return true
	found.sort()
	print("[WARN] run_tests: %s wrote %d name(s) in the shared user folder outside its own per-process folder: %s"
		% [test_file, found.size(), ", ".join(found.slice(0, 5)) + (", ..." if found.size() > 5 else "")])
	return not USER_FOLDER_CHECK_FAILS


## The one summary line, and the names behind it in this run's trail folder for the launcher to union.
func _report_shared_user_folder(names: Dictionary) -> void:
	var sorted_names: Array = names.keys()
	sorted_names.sort()
	print("shared user folder: %d name(s) written outside the per-process folder (%s)"
		% [sorted_names.size(), "a failure" if USER_FOLDER_CHECK_FAILS else "a warning until the count is zero"])
	var file: FileAccess = FileAccess.open(PROGRESS_DIR + progress_token() + ".names", FileAccess.WRITE)
	if file == null:
		return
	for entry: Variant in sorted_names:
		file.store_line(str(entry))
	file.close()


## Removes a folder and everything in it. Absolute path, so a test's per-process folder is swept without
## a second resource path to get wrong.
func _remove_tree(absolute: String) -> void:
	if not DirAccess.dir_exists_absolute(absolute):
		return
	for file_name: String in DirAccess.get_files_at(absolute):
		DirAccess.remove_absolute(absolute.path_join(file_name))
	for folder_name: String in DirAccess.get_directories_at(absolute):
		_remove_tree(absolute.path_join(folder_name))
	DirAccess.remove_absolute(absolute)


# ── the crash sentinel ──────────────────────────────────────────────────────────
#
# A test that CRASHES the process prints no [FAIL] line - the run simply stops, and every test after
# it never happens. That failure used to cost an afternoon per sighting, because the only evidence
# was a log that ends in the middle. So the run leaves a trail: one line before each test and one
# after it, flushed to disk as they are written. A file whose last line is a start with no finish
# names the test that took the process down, and tools/test_report.gd reads it back and says so.


## Where the trail lives. Under `.godot/`, which is machine-local and ignored by git.
const PROGRESS_DIR: String = "res://.godot/test_progress/"


## The slice a code rows process reads (tests/code_rows_support.gd names the same variable). Such a
## process is unsharded, and two of them share one checkout, so the slice names its trail.
const CODE_ROWS_SLICE_VARIABLE := "EVENTFORGE_CODE_ROWS_SLICE"


## The name of this process's own trail file: the code rows slice or the shard it is running, made
## safe for a file name, or "serial" for an unsharded run.
static func progress_token() -> String:
	var slice: String = OS.get_environment(CODE_ROWS_SLICE_VARIABLE).strip_edges()
	if not slice.is_empty():
		return "rows-" + slice.replace("/", "-")
	var shard: String = OS.get_environment(SHARD_VARIABLE).strip_edges()
	return "serial" if shard.is_empty() else shard.replace("/", "-")


## A fresh trail per run. Without this the file grows across runs and the last unfinished start is
## whatever crashed a week ago.
func _start_progress() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROGRESS_DIR))
	var file: FileAccess = FileAccess.open(PROGRESS_DIR + progress_token() + ".log", FileAccess.WRITE)
	if file != null:
		file.close()


func _mark_started(test_file: String) -> void:
	_append_progress("START %s" % test_file)


## The finish line carries how long the test took, in milliseconds. The trail is the one place a
## per-test duration is recorded - readers of it (the crash sentinel, the launcher's slowest-ten
## footer) take what they need from this line rather than any second file.
func _mark_finished(test_file: String, msec: int) -> void:
	_append_progress("DONE %s %d" % [test_file, msec])


## One line on the trail. Opened and closed per line on purpose: a handle held open across a crash
## can lose whatever was still buffered, which is exactly the line that matters.
func _append_progress(line: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROGRESS_DIR))
	var path: String = PROGRESS_DIR + progress_token() + ".log"
	var file: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path)
		else FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line(line)
	file.close()


## Sharding, for running the suite across several Godot processes at once (tools/run_tests_parallel.ps1
## drives it). The variable is read once, here:
##   unset      - every test, in one process, exactly as before;
##   "k/n"      - shard k of n (0-based) of the PARALLEL-SAFE tests (everything but the shared-state
##                and timing tests), dealt out by measured time (see _shard_of);
##   "tail"     - only what a shard skipped: the timing tests (a loaded machine fails them for the
##                wrong reason), the tests that need the checkout to themselves, and then
##                DEFERRED_LAST, serially, after every shard has finished;
##   "tail-timing", "tail-own" - the two halves of the tail, for two machines: the second is the
##                files declaring NEEDS_OWN_CHECKOUT, which measure nothing; the first is the rest.
## Any test suite verdict is per process; the launcher is what turns N verdicts into one.
const SHARD_VARIABLE := "EVENTFORGE_TEST_SHARD"

## Run only these tests, comma-separated, with or without the `.gd` (see `_only_requested`). The
## iteration switch of the parallel launcher sets it; so does a single-test rerun by hand.
const ONLY_VARIABLE := "EVENTFORGE_TEST_ONLY"

## What makes a test a TIMING test, asked of its own source rather than of its file name: any
## `*BUDGET_MS*` constant (an absolute budget) or a `PARALLEL_UNSAFE` constant (a relative
## measurement, or any other reason a test must have the machine to itself). A name-based rule missed
## `doc_library_test.gd`'s 12-second parse budget for exactly as long as it existed, which is the one
## failure that costs the most to diagnose: a red verdict with nothing wrong in the tree.
const TIMING_MARKER_PATTERN := "(?m)^const\\s+[A-Za-z_]*(BUDGET_MS|PARALLEL_UNSAFE)\\b"

## What a test declares when it cannot run beside another process on the same checkout (it rewrites
## shipped files, or shared state another test reads) but times nothing: it belongs to the tail, in the
## half that may run on a machine of its own beside the timing half.
const OWN_CHECKOUT_MARKER_PATTERN := "(?m)^const\\s+NEEDS_OWN_CHECKOUT\\b"


## Test .gd files in a stable order: sorted alphabetically, with the shared-state DEFERRED_LAST tests
## appended last (in their listed order, not alphabetical). run_tests.gd excludes itself; the
## tests/fixtures/ subfolder is excluded automatically (get_files_at is non-recursive).
func _test_files() -> PackedStringArray:
	var files: PackedStringArray = _only_requested(listed_files())
	return _shard_of(files, OS.get_environment(SHARD_VARIABLE).strip_edges(), timing_files(files),
		recorded_times(), own_checkout_files(files))


## Every file a whole run takes up, in the order it takes them.
static func listed_files() -> PackedStringArray:
	var files: PackedStringArray = PackedStringArray()
	var deferred: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(TESTS_DIR):
		if not file.ends_with(".gd") or file == "run_tests.gd":
			continue  # skips the .gd.uid sidecars too
		if DEFERRED_LAST.has(file):
			deferred.append(file)
		else:
			files.append(file)
	files.sort()
	for deferred_file: String in DEFERRED_LAST:
		if deferred.has(deferred_file):
			files.append(deferred_file)
	return files


## The measured milliseconds by test file name, out of the committed table (`<file> <milliseconds>`
## per line, written by tools/test_times.gd). No table, or no line for a file, is not an error: such a
## file weighs UNLISTED_MSEC.
static func recorded_times(path: String = TIMES_PATH) -> Dictionary:
	var times: Dictionary = {}
	for line: String in FileAccess.get_file_as_string(path).split("\n", false):
		var parts: PackedStringArray = line.strip_edges().split(" ", false)
		if parts.size() == 2 and parts[1].is_valid_int():
			times[parts[0]] = int(parts[1])
	return times


## The tests that must have the machine to themselves, out of `files`: the ones whose own source
## declares a timing marker (see TIMING_MARKER_PATTERN). Reading the file is what keeps the rule
## honest - a budget lives in the test, not in its name.
static func timing_files(files: PackedStringArray) -> PackedStringArray:
	return _files_declaring(TIMING_MARKER_PATTERN, files)


## The tail tests out of `files` that declare they need the checkout to themselves.
static func own_checkout_files(files: PackedStringArray) -> PackedStringArray:
	return _files_declaring(OWN_CHECKOUT_MARKER_PATTERN, files)


static func _files_declaring(pattern: String, files: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var marker: RegEx = RegEx.new()
	if marker.compile(pattern) != OK:
		return found
	for file: String in files:
		if marker.search(FileAccess.get_file_as_string(TESTS_DIR + file)) != null:
			found.append(file)
	return found


## The slice of `files` a process should run for `shard` (see SHARD_VARIABLE), given the timing tests
## and the own-checkout tests that belong in the serial tail. Pure, so the split itself is testable:
## every file lands in exactly one of the n shards or the tail, never in two and never in neither, and
## every tail file in exactly one of its two halves.
##
## Longest first, each file to the shard holding the least so far, ties by name (`times` is
## recorded_times()). Dealing by count alone left the longest of six shards 31 percent above a fair one
## (740 s against 566 s of 63 minutes measured), and it moved every file after a new test to another
## shard. The table is committed, never made during a run: two machines reading different tables would
## leave a file that runs nowhere. With no table every file weighs the same and the deal is round-robin
## over the alphabetical list.
static func _shard_of(files: PackedStringArray, shard: String,
		serial_files: PackedStringArray = PackedStringArray(), times: Dictionary = {},
		own_files: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	if shard.is_empty():
		return files
	var tail: PackedStringArray = PackedStringArray()
	var parallel_safe: PackedStringArray = PackedStringArray()
	for file: String in files:
		if DEFERRED_LAST.has(file) or serial_files.has(file) or own_files.has(file):
			tail.append(file)
		else:
			parallel_safe.append(file)
	if shard == "tail":
		return tail
	if shard == "tail-timing" or shard == "tail-own":
		var half: PackedStringArray = PackedStringArray()
		for file: String in tail:
			if own_files.has(file) == (shard == "tail-own"):
				half.append(file)
		return half
	var parts: PackedStringArray = shard.split("/")
	var index: int = int(parts[0]) if parts.size() == 2 else 0
	var count: int = maxi(int(parts[1]) if parts.size() == 2 else 1, 1)
	var longest_first: Array = Array(parallel_safe)
	longest_first.sort_custom(func(left: String, right: String) -> bool:
		var left_msec: int = times.get(left, UNLISTED_MSEC)
		var right_msec: int = times.get(right, UNLISTED_MSEC)
		return left_msec > right_msec or (left_msec == right_msec and left < right))
	var loads: PackedInt64Array = PackedInt64Array()
	loads.resize(count)
	var mine: Dictionary = {}
	for file: String in longest_first:
		var lightest: int = 0
		for other: int in range(1, count):
			if loads[other] < loads[lightest]:
				lightest = other
		loads[lightest] += int(times.get(file, UNLISTED_MSEC))
		if lightest == index:
			mine[file] = true
	# A shard still runs its files in the listed order.
	var picked: PackedStringArray = PackedStringArray()
	for file: String in parallel_safe:
		if mine.has(file):
			picked.append(file)
	return picked


## The explicit list a caller asked for (EVENTFORGE_TEST_ONLY, comma-separated file names), or
## `files` unchanged. This is what the launcher's iteration mode runs first, and what a single-test
## rerun uses; it is deliberately a filter of the discovered list rather than a second discovery, so
## a name that is not a test is never half-run; the run fails on it (see names_without_a_file).
static func _only_requested(files: PackedStringArray) -> PackedStringArray:
	var requested: String = OS.get_environment(ONLY_VARIABLE).strip_edges()
	if requested.is_empty():
		return files
	var wanted: PackedStringArray = _file_names(requested)
	var picked: PackedStringArray = PackedStringArray()
	for file: String in files:
		if wanted.has(file):
			picked.append(file)
	return picked


## The names asked for that no listed file has. Without this a renamed test left a run of nothing, which
## says "All tests passed.".
static func names_without_a_file(requested: String, files: PackedStringArray) -> PackedStringArray:
	var missing: PackedStringArray = PackedStringArray()
	for file: String in _file_names(requested):
		if not files.has(file):
			missing.append(file)
	return missing


## A comma-separated list of tests as file names, with or without the `.gd`.
static func _file_names(requested: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for entry: String in requested.split(",", false):
		var trimmed: String = entry.strip_edges()
		if not trimmed.is_empty():
			names.append(trimmed if trimmed.ends_with(".gd") else trimmed + ".gd")
	return names


## True when the loaded script declares a run method (the test contract: static func run() -> bool).
func _has_static_run(script: GDScript) -> bool:
	for method_info: Dictionary in script.get_script_method_list():
		if str(method_info.get("name", "")) == "run":
			return true
	return false

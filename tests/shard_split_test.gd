# Godot EventSheets - the SPLIT the parallel runner shards the suite by.
#
# `tools/run_tests_parallel.ps1` starts n Godot processes, each running one shard, then a serial tail.
# The split that decides which file each process runs is `EventForgeTestRunner._shard_of` - pure, and
# until now pinned by nothing at all. An off-by-one in it, a malformed shard string, or a change to
# the tail predicate would silently drop test files from EVERY process while the launcher still
# printed `All tests passed.` - the false green the whole suite exists to prevent.
#
# So this asserts the invariant the split's own doc comment claims: every file lands in exactly one
# of the n shards or the tail, never in two and never in none. And it asserts what the tail is FOR:
# a test that declares a timing budget stays out of the shards, whatever its file is called.
@tool
class_name ShardSplitTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TIMES_TOOL := preload("res://tools/test_times.gd")
const ROWS := preload("res://tests/code_rows_support.gd")
## A stand-in file list: enough names to shard, in the order the runner hands them over.
const SAMPLE_FILES: PackedStringArray = [
	"a_test.gd", "b_test.gd", "c_test.gd", "d_test.gd", "e_test.gd",
	"f_test.gd", "g_test.gd", "clean_removal_test.gd",
]

## The stand-in list's timing tests - what `timing_files()` answers for the real ones.
const SAMPLE_SERIAL: PackedStringArray = ["c_test.gd"]


static func run() -> bool:
	var ok: bool = true
	ok = _test_every_file_lands_in_exactly_one_place() and ok
	ok = _test_the_tail_is_the_shared_state_and_the_timing_tests() and ok
	ok = _test_a_malformed_shard_string_still_runs_everything_once() and ok
	ok = _test_a_timing_budget_is_found_in_the_file_not_in_its_name() and ok
	ok = _test_every_test_that_starts_a_clock_runs_in_the_tail() and ok
	ok = _test_a_table_deals_the_longest_first() and ok
	ok = _test_the_real_suite_lands_in_exactly_one_place() and ok
	ok = _test_the_workflow_starts_every_shard() and ok
	ok = _test_the_halves_of_the_tail() and ok
	ok = _test_nothing_that_measures_is_in_the_untimed_half() and ok
	ok = _test_the_code_rows_slices() and ok
	ok = _test_a_name_with_no_file_is_said() and ok
	return ok


## A test asked for by a name no file has: the run used to be empty, and green.
static func _test_a_name_with_no_file_is_said() -> bool:
	return SUPPORT.pins("shard_split_test", [
		["a name that matches no file is named",
			EventForgeTestRunner.names_without_a_file("a_test, renamed_test ,b_test.gd,", SAMPLE_FILES),
			PackedStringArray(["renamed_test.gd"])],
		["and nothing asked for is nothing missing", EventForgeTestRunner.names_without_a_file("", SAMPLE_FILES),
			PackedStringArray()],
	])


## The two tail machines between them run the tail, and a file is on one of them only.
static func _test_the_halves_of_the_tail() -> bool:
	var own: PackedStringArray = PackedStringArray(["d_test.gd", "clean_removal_test.gd"])
	var halves: Array = []
	for half: String in ["tail-timing", "tail-own", "tail", "0/1"]:
		halves.append(EventForgeTestRunner._shard_of(SAMPLE_FILES, half, SAMPLE_SERIAL, {}, own))
	return SUPPORT.pins("shard_split_test", [
		["the timing half is what measures", halves[0], PackedStringArray(["c_test.gd"])],
		["the other half is what declares it needs the checkout", halves[1],
			PackedStringArray(["d_test.gd", "clean_removal_test.gd"])],
		["the whole tail is still both", halves[2], PackedStringArray(["c_test.gd", "d_test.gd", "clean_removal_test.gd"])],
		["and a shard is handed neither", halves[3], PackedStringArray(["a_test.gd", "b_test.gd", "e_test.gd",
			"f_test.gd", "g_test.gd"])],
	])


## The half without measurements runs while nothing else is being timed on its machine, but a test
## that starts a clock or holds a budget belongs with the other measurements. And the shards, the two
## halves together hold every file on disk once.
static func _test_nothing_that_measures_is_in_the_untimed_half() -> bool:
	var files: PackedStringArray = EventForgeTestRunner.listed_files()
	var timing: PackedStringArray = EventForgeTestRunner.timing_files(files)
	var own: PackedStringArray = EventForgeTestRunner.own_checkout_files(files)
	var table: Dictionary = EventForgeTestRunner.recorded_times()
	var measures: RegEx = RegEx.create_from_string(
		r"(?m)^const\s+[A-Za-z_]*BUDGET_MS\b|^\t+var \w+: int = Time\.get_ticks_(usec|msec)\(\)$")
	var measuring: PackedStringArray = PackedStringArray()
	for file: String in EventForgeTestRunner._shard_of(files, "tail-own", timing, table, own):
		if measures.search(FileAccess.get_file_as_string("res://tests/" + file)) != null:
			measuring.append(file)
	var seen: PackedStringArray = PackedStringArray()
	for index: int in range(_workflow_shards()):
		seen.append_array(EventForgeTestRunner._shard_of(files, "%d/%d" % [index, _workflow_shards()], timing, table, own))
	for half: String in ["tail-timing", "tail-own"]:
		seen.append_array(EventForgeTestRunner._shard_of(files, half, timing, table, own))
	var workflow: String = FileAccess.get_file_as_string(TIMES_TOOL.WORKFLOW_PATH)
	var halves: PackedStringArray = PackedStringArray()
	for started: RegExMatch in RegEx.create_from_string(r"\n +half: (\w+)").search_all(workflow):
		halves.append(started.get_string(1))
	return SUPPORT.pins("shard_split_test", [
		["no file in the untimed half starts a clock or holds a budget", measuring, PackedStringArray()],
		["the suite jobs and the two tail jobs run every file on disk once", _sorted(seen), _sorted(files)],
		["and the workflow starts both halves", halves, PackedStringArray(["own", "timing", "timing", "timing"])],
		["with the trail check waiting for every other job", _waited_for(workflow), _other_jobs(workflow)],
	])


## The jobs `every-test-ran` waits for: one it did not wait for could be missing without a word.
static func _waited_for(workflow: String) -> PackedStringArray:
	var found: RegExMatch = RegEx.create_from_string(
		r"(?s)\n  every-test-ran:\n.*?\n    needs: \[([a-z0-9, -]+)\]").search(workflow)
	return PackedStringArray() if found == null else _sorted(found.get_string(1).replace(" ", "").split(","))


static func _other_jobs(workflow: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for job: RegExMatch in RegEx.create_from_string(r"\n  ([a-z0-9-]+):\n").search_all(
			workflow.substr(workflow.find("\njobs:"))):
		if job.get_string(1) != "every-test-ran":
			names.append(job.get_string(1))
	return _sorted(names)


## Each code rows job reads slices 2k and 2k+1, so the matrix must cover half the slices and the
## slices every script once.
static func _test_the_code_rows_slices() -> bool:
	var workflow: String = FileAccess.get_file_as_string(TIMES_TOOL.WORKFLOW_PATH)
	var matrix: RegExMatch = RegEx.create_from_string(
		r"(?s)\n  code-rows:\n.*?\n        index: \[([0-9, ]+)\]").search(workflow)
	var total: RegExMatch = RegEx.create_from_string(r'EVENTFORGE_CODE_ROWS_SLICE="\$slice/(\d+)"').search(workflow)
	if matrix == null or total == null:
		return _check("the workflow's code rows matrix and slice count are read", false, true)
	var slices: int = int(total.get_string(1))
	var started: PackedStringArray = PackedStringArray()
	for number: String in matrix.get_string(1).split(",", false):
		started.append(str(int(number) * 2))
		started.append(str(int(number) * 2 + 1))
	var wanted: PackedStringArray = PackedStringArray()
	for slice: int in range(slices):
		wanted.append(str(slice))
	var seen: PackedStringArray = PackedStringArray()
	var empty: PackedStringArray = PackedStringArray()
	for slice: int in range(slices):
		var scripts: PackedStringArray = ROWS.population("%d/%d" % [slice, slices])
		if scripts.is_empty():
			empty.append(str(slice))
		seen.append_array(scripts)
	var every: PackedStringArray = PackedStringArray()
	for root: String in ROWS.ROOTS:
		every.append_array(ROWS.LINES.scripts_under(root))
	return SUPPORT.pins("shard_split_test", [
		["the code rows jobs start every slice", started, wanted],
		["no slice is empty", empty, PackedStringArray()],
		["and every script is in exactly one", _sorted(seen), _sorted(every)],
		["a slice's trail is named for it, so two processes do not share one",
			EventForgeTestRunner.CODE_ROWS_SLICE_VARIABLE, ROWS.SLICE_VARIABLE],
	])


## With measured times the longest file is dealt first and each next one to the shard holding the
## least, and a shard still runs its own files in the listed order.
static func _test_a_table_deals_the_longest_first() -> bool:
	var times: Dictionary = {"g_test.gd": 9000, "f_test.gd": 5000, "a_test.gd": 4000, "gone_test.gd": 7000}
	var ok: bool = _check("the longest file is dealt first, and each next one to the shard holding the least",
		EventForgeTestRunner._shard_of(SAMPLE_FILES, "0/2", SAMPLE_SERIAL, times),
		PackedStringArray(["b_test.gd", "e_test.gd", "g_test.gd"]))
	ok = _check("and the rest are on the other",
		EventForgeTestRunner._shard_of(SAMPLE_FILES, "1/2", SAMPLE_SERIAL, times),
		PackedStringArray(["a_test.gd", "d_test.gd", "f_test.gd"])) and ok
	ok = _check("with no table the deal is every n-th file of the list",
		EventForgeTestRunner._shard_of(SAMPLE_FILES, "1/2", SAMPLE_SERIAL, {}),
		PackedStringArray(["b_test.gd", "e_test.gd", "g_test.gd"])) and ok
	return ok


## The same claim on the files this checkout holds, dealt by the committed table: a new file with no
## line, and a line for a file that is gone, must still leave every file in exactly one place.
static func _test_the_real_suite_lands_in_exactly_one_place() -> bool:
	var files: PackedStringArray = EventForgeTestRunner.listed_files()
	var serial: PackedStringArray = EventForgeTestRunner.timing_files(files)
	var table: Dictionary = EventForgeTestRunner.recorded_times()
	var ok: bool = _check("the committed table is read", table.size() > 100, true)
	var short_of_one: Dictionary = table.duplicate()
	short_of_one.erase(short_of_one.keys()[0])
	short_of_one["a_test_that_was_deleted_test.gd"] = 500000
	var with_a_new_file: PackedStringArray = files.duplicate()
	with_a_new_file.append("zz_a_file_added_today_test.gd")
	var counts: Array = range(1, 13)
	if not counts.has(_workflow_shards()):
		counts.append(_workflow_shards())
	var wrong: PackedStringArray = PackedStringArray()
	for trial: Array in [["the committed table", files, table], ["a stale table", with_a_new_file, short_of_one],
			["no table", files, {}]]:
		for count: int in counts:
			var seen: PackedStringArray = PackedStringArray()
			for index: int in range(count):
				seen.append_array(EventForgeTestRunner._shard_of(trial[1], "%d/%d" % [index, count], serial, trial[2]))
			seen.append_array(EventForgeTestRunner._shard_of(trial[1], "tail", serial, trial[2]))
			if _sorted(seen) != _sorted(trial[1]):
				wrong.append("%s, %d shards" % [trial[0], count])
	ok = _check("every file on disk runs exactly once, for 1 to 12 shards and the number CI uses", wrong,
		PackedStringArray()) and ok
	return ok


## CI starts one job per number in the matrix, so a number missing from it is a shard nobody runs.
static func _test_the_workflow_starts_every_shard() -> bool:
	var workflow: String = FileAccess.get_file_as_string(TIMES_TOOL.WORKFLOW_PATH)
	var found: RegExMatch = RegEx.create_from_string(
		r"(?s)\n  shard:\n.*?\n        index: \[([0-9, ]+)\]").search(workflow)
	var listed: PackedStringArray = PackedStringArray()
	if found != null:
		for number: String in found.get_string(1).split(",", false):
			listed.append(number.strip_edges())
	var wanted: PackedStringArray = PackedStringArray()
	for index: int in range(_workflow_shards()):
		wanted.append(str(index))
	return _check("the matrix of suite jobs lists 0 to SHARDS-1", listed, wanted)


static func _workflow_shards() -> int:
	return TIMES_TOOL.workflow_shards(FileAccess.get_file_as_string(TIMES_TOOL.WORKFLOW_PATH))


## The claim the split's doc comment makes: across shards 0..n-1 plus the tail, every file appears
## exactly once. Checked for several n, because the failure mode is an off-by-one at one width.
static func _test_every_file_lands_in_exactly_one_place() -> bool:
	var ok: bool = true
	for count: int in [1, 2, 3, 4, 8]:
		var seen: PackedStringArray = PackedStringArray()
		for index: int in range(count):
			seen.append_array(_split("%d/%d" % [index, count]))
		seen.append_array(_split("tail"))
		seen.sort()
		var expected: PackedStringArray = SAMPLE_FILES.duplicate()
		expected.sort()
		ok = _check("across %d shards and the tail, every file runs exactly once" % count,
			seen, expected) and ok
	return ok


## What the tail holds: the shared-state tests the runner defers, and the tests that MEASURE. Nothing
## else, so a shard is never handed a file it cannot run beside seven other processes.
static func _test_the_tail_is_the_shared_state_and_the_timing_tests() -> bool:
	var ok: bool = true
	ok = _check("the tail is the shared-state test and the timing one",
		_split("tail"), PackedStringArray(["c_test.gd", "clean_removal_test.gd"])) and ok
	ok = _check("and a shard is handed neither",
		_split("0/1"), PackedStringArray(["a_test.gd", "b_test.gd", "d_test.gd", "e_test.gd",
			"f_test.gd", "g_test.gd"])) and ok
	ok = _check("an unset shard is the whole suite, in one process, exactly as before",
		EventForgeTestRunner._shard_of(SAMPLE_FILES, "", SAMPLE_SERIAL), SAMPLE_FILES) and ok
	return ok


## A shard string nobody meant: "3/2" (a shard past the width) and "nonsense" (no width at all). The
## split must never answer with files it also gave another process, and never lose them all.
static func _test_a_malformed_shard_string_still_runs_everything_once() -> bool:
	var ok: bool = true
	ok = _check("a shard past the width runs nothing rather than repeating a shard",
		_split("3/2"), PackedStringArray()) and ok
	ok = _check("…and the two real shards still cover every parallel-safe file",
		_sorted(_joined(_split("0/2"), _split("1/2"))),
		PackedStringArray(["a_test.gd", "b_test.gd", "d_test.gd", "e_test.gd", "f_test.gd",
			"g_test.gd"])) and ok
	ok = _check("a shard string with no width is shard 0 of 1 - everything parallel-safe, once",
		_split("nonsense"), PackedStringArray(["a_test.gd", "b_test.gd", "d_test.gd", "e_test.gd",
			"f_test.gd", "g_test.gd"])) and ok
	return ok


## The rule the tail is chosen by is the test's OWN declaration, not its file name: doc_library_test
## carries a 12-second parse budget and is named nothing like a perf test, and it was running inside
## a shard beside seven other Godot processes for exactly that reason.
static func _test_a_timing_budget_is_found_in_the_file_not_in_its_name() -> bool:
	var ok: bool = true
	var timing: PackedStringArray = EventForgeTestRunner.timing_files(
		PackedStringArray(["doc_library_test.gd", "lift_perf_test.gd", "drawing_prefab_perf_test.gd",
			"variable_row_sentence_test.gd", "shard_split_test.gd"]))
	ok = _check("a declared budget puts a test in the tail whatever it is called",
		timing, PackedStringArray(["doc_library_test.gd", "lift_perf_test.gd",
			"drawing_prefab_perf_test.gd"])) and ok
	return ok


## A test that starts a clock is a timing test, whatever it declares - so it has to DECLARE it, or it
## runs in a shard beside seven other Godot processes and goes red for their load. self_expressions_test
## timed twenty refreshes against a literal 2000 and measured 2,977 and 3,793 ms that way, three times
## what it takes alone. Every test file that starts a clock with `var <name>: int = Time.get_ticks_...()`
## must carry the marker that sends it to the serial tail.
static func _test_every_test_that_starts_a_clock_runs_in_the_tail() -> bool:
	var clock: RegEx = RegEx.create_from_string(r"(?m)^\t+var \w+: int = Time\.get_ticks_(usec|msec)\(\)$")
	var files: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at("res://tests/"):
		if file.ends_with("_test.gd") and clock.search(FileAccess.get_file_as_string("res://tests/" + file)) != null:
			files.append(file)
	var timed: PackedStringArray = EventForgeTestRunner.timing_files(files)
	var unmarked: PackedStringArray = PackedStringArray()
	for file: String in files:
		if not timed.has(file):
			unmarked.append(file)
	var ok: bool = _check("the sweep finds the clocks it is about", files.has("self_expressions_test.gd"), true)
	return _check("every test that starts a clock declares a budget", unmarked, PackedStringArray()) and ok


# ── helpers ───────────────────────────────────────────────────────────────────────────────────
static func _split(shard: String) -> PackedStringArray:
	return EventForgeTestRunner._shard_of(SAMPLE_FILES, shard, SAMPLE_SERIAL)


static func _joined(first: PackedStringArray, second: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = first.duplicate()
	out.append_array(second)
	return out


static func _sorted(files: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = files.duplicate()
	out.sort()
	return out


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("shard_split_test", label, actual, expected)

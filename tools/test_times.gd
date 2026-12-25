# Godot EventSheets - the table the suite's shards are dealt out by (tests/test_times.txt).
#
# The runner leaves a trail for every process (`DONE <file> <milliseconds>`, in .godot/test_progress/),
# and CI uploads each job's. This reads a folder of them, however deep, and writes the table: one line
# per test that takes a second or more. It also says how much longer the slowest shard of the
# committed table is than the slowest shard a table made from these trails would give.
#
#   "$GODOT" --headless --path . --script tools/test_times.gd -- <folder>           # write the table
#   "$GODOT" --headless --path . --script tools/test_times.gd -- <folder> --check   # only compare
@tool
extends SceneTree

const RUNNER := preload("res://tests/run_tests.gd")
const WORKFLOW_PATH := "res://.github/workflows/ci.yml"
## Tests under this are left out: they weigh about the same as a file with no line.
const LISTED_FROM_MSEC := 1000


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var check_only: bool = arguments.has("--check")
	var folder: String = ""
	for argument: String in arguments:
		if argument != "--check":
			folder = argument
	var measured: Dictionary = times_under(folder) if not folder.is_empty() else {}
	if measured.is_empty():
		printerr("test_times: no `DONE <file> <milliseconds>` line under '%s'." % folder)
		quit(1)
		return
	var files: PackedStringArray = RUNNER.listed_files()
	var shards: int = workflow_shards(FileAccess.get_file_as_string(WORKFLOW_PATH))
	var fresh: Dictionary = listed(measured)
	var committed_longest: int = longest_shard(files, shards, RUNNER.recorded_times(), measured)
	var fresh_longest: int = longest_shard(files, shards, fresh, measured)
	print("test_times: %d shards, longest %d s with the committed table, %d s with a fresh one: the committed deal is %d percent off." % [
		shards, committed_longest / 1000, fresh_longest / 1000,
		roundi((float(committed_longest) / float(maxi(fresh_longest, 1)) - 1.0) * 100.0)])
	if not check_only:
		var handle: FileAccess = FileAccess.open(RUNNER.TIMES_PATH, FileAccess.WRITE)
		handle.store_string(table_text(fresh))
		handle.close()
		print("test_times: wrote %d line(s) to %s." % [fresh.size(), RUNNER.TIMES_PATH])
	quit(0)


## {test file: mean milliseconds} over every `.log` trail under `folder`. The trails of code rows
## slices are skipped: there the one test reads a slice of the scripts, not its ordinary handful.
static func times_under(folder: String) -> Dictionary:
	var sums: Dictionary = {}
	var counts: Dictionary = {}
	var pending: PackedStringArray = PackedStringArray([folder])
	while not pending.is_empty():
		var current: String = pending[pending.size() - 1]
		pending.remove_at(pending.size() - 1)
		for sub: String in DirAccess.get_directories_at(current):
			pending.append(current.path_join(sub))
		for file_name: String in DirAccess.get_files_at(current):
			if not file_name.ends_with(".log") or file_name.begins_with("rows-"):
				continue
			for line: String in FileAccess.get_file_as_string(current.path_join(file_name)).split("\n", false):
				var parts: PackedStringArray = line.strip_edges().split(" ", false)
				# A helper in tests/ is marked done in no time at all and has nothing to weigh.
				if parts.size() == 3 and parts[0] == "DONE" and int(parts[2]) > 0:
					sums[parts[1]] = int(sums.get(parts[1], 0)) + int(parts[2])
					counts[parts[1]] = int(counts.get(parts[1], 0)) + 1
	var times: Dictionary = {}
	for test_file: String in sums:
		times[test_file] = int(sums[test_file]) / int(counts[test_file])
	return times


## The part of `times` the table holds.
static func listed(times: Dictionary) -> Dictionary:
	var kept: Dictionary = {}
	for test_file: String in times:
		if int(times[test_file]) >= LISTED_FROM_MSEC:
			kept[test_file] = times[test_file]
	return kept


## The table as text, sorted by name so a refresh reads as a small diff.
static func table_text(times: Dictionary) -> String:
	var names: Array = times.keys()
	names.sort()
	var text: String = ""
	for test_file: String in names:
		text += "%s %d\n" % [test_file, int(times[test_file])]
	return text


## The measured milliseconds of the slowest of `shards` shards when they are dealt by `table`.
static func longest_shard(files: PackedStringArray, shards: int, table: Dictionary,
		measured: Dictionary) -> int:
	var serial: PackedStringArray = RUNNER.timing_files(files)
	serial.append_array(RUNNER.own_checkout_files(files))
	var longest: int = 0
	for index: int in range(shards):
		var total: int = 0
		for test_file: String in RUNNER._shard_of(files, "%d/%d" % [index, shards], serial, table):
			total += int(measured.get(test_file, 0))
		longest = maxi(longest, total)
	return longest


## How many ways CI splits the suite: the workflow's `SHARDS: "n"` line.
static func workflow_shards(workflow_text: String) -> int:
	var found: RegExMatch = RegEx.create_from_string("(?m)^\\s*SHARDS: \"(\\d+)\"").search(workflow_text)
	return int(found.get_string(1)) if found != null else 1

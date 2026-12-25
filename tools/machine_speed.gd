# Godot EventSheets - HOW FAST THIS MACHINE IS, and whether a red timing run may ask a second one.
#
#   "$GODOT" --headless --path . --script tools/machine_speed.gd
#   "$GODOT" --headless --path . --script tools/machine_speed.gd -- --judge tail.log
#
# GitHub hands out machines that differ by two thirds in speed, and a slow one fails the budgets of a tree
# nobody slowed down. So the timing job times a fixed piece of work before and after its tests and prints
# it into the log. The work names nothing of the plugin, so a plugin that got slower cannot make its own
# machine look slow.
#
# `--judge` reads that log and prints `run again: yes` or `run again: no (why)`. Yes needs all of it: the
# run finished, the machine was slow, and every failure is a check of a time. The budgets stay as they are,
# and the last machine asked has no one to hand over to, so a real slowdown is red whatever it runs on.
@tool
extends SceneTree

## From this many milliseconds the machine counts as slow. Measured on a GitHub machine at 74, where the
## tightest budgets stood at 70 to 73 percent of their limits, so they start to fail at a little over 100.
## Too low costs a second look at a red run, too high leaves it red for its machine.
const SLOW_MSEC: float = 90.0
const ROUNDS := 9
const FUNCTIONS := 300
const LOOPS := 40000
const LINE_START := "[machine] fixed work: "
## What the label of a check of a time says: its budget by name, or its limit in milliseconds.
const TIMED_LABEL := r"(?i)\bbudget\b|\d ms\b"
## The runner's own line under a test that failed.
const RETURNED_FALSE := ": run() returned false ("
const PROBE_MARK := "deliberate_probe_not_a_failure"


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.size() == 2 and arguments[0] == "--judge":
		var refusal: String = why_not_again(FileAccess.get_file_as_string(arguments[1]))
		print("run again: yes" if refusal.is_empty() else "run again: no (%s)" % refusal)
	else:
		print(line_for(measure()))
	quit(0)


## The median time of the fixed work, in milliseconds.
static func measure() -> float:
	var rounds: Array[float] = []
	for _round: int in range(ROUNDS):
		var started: int = Time.get_ticks_usec()
		_compile()
		_interpret()
		rounds.append(float(Time.get_ticks_usec() - started) / 1000.0)
	rounds.sort()
	return rounds[ROUNDS / 2]


static func line_for(msec: float) -> String:
	return "%s%.0f ms (slow from %.0f)" % [LINE_START, msec, SLOW_MSEC]


## Why the run in `log_text` keeps its verdict, or "" when another machine may be asked.
static func why_not_again(log_text: String) -> String:
	var slowest: float = -1.0
	var finished_red: bool = false
	var timed: RegEx = RegEx.create_from_string(TIMED_LABEL)
	var timed_failures: int = 0
	# A test's own failures come before the runner's line about it, which counts for them and is not one more.
	var timed_in_this_test: int = 0
	for raw: String in log_text.split("\n"):
		var line: String = raw.strip_edges()
		if line.begins_with(LINE_START):
			slowest = maxf(slowest, line.trim_prefix(LINE_START).to_float())
		finished_red = finished_red or line.contains("Some tests failed.")
		if not line.contains("[FAIL]") or line.contains(PROBE_MARK):
			continue
		if line.contains(RETURNED_FALSE) and timed_in_this_test > 0:
			timed_in_this_test = 0
			continue
		if timed.search(line) == null:
			return "not a check of a time: %s" % line
		timed_failures += 1
		timed_in_this_test += 1
	if not finished_red or timed_failures == 0:
		return "the run did not finish with a failed check of a time"
	if slowest < 0.0:
		return "the machine was not timed"
	if slowest < SLOW_MSEC:
		return "the machine was not slow: %.0f ms, slow from %.0f" % [slowest, SLOW_MSEC]
	return ""


## The engine's own compiler over a script that is always the same.
static func _compile() -> Error:
	var lines: PackedStringArray = PackedStringArray(["extends RefCounted"])
	for index: int in range(FUNCTIONS):
		lines.append("var value_%d: Dictionary = {\"a\": %d}" % [index, index])
		lines.append("func step_%d(amount: float, names: Array[String]) -> float:" % index)
		lines.append("\tfor entry: String in names:")
		lines.append("\t\tif entry.begins_with(\"a\") and amount > %d.0:" % index)
		lines.append("\t\t\tamount = clampf(amount * 0.5, 0.0, float(value_%d.get(\"a\", 0)))" % index)
		lines.append("\treturn amount")
	var script := GDScript.new()
	script.source_code = "\n".join(lines) + "\n"
	return script.reload()


## Loops, calls, strings, dictionaries and patterns: what the tests spend their time on.
static func _interpret() -> void:
	var pattern: RegEx = RegEx.create_from_string(r"(\w+)_(\d+)")
	var seen: Dictionary = {}
	for index: int in range(LOOPS):
		var word: String = "name_%d" % (index % 997)
		var found: RegExMatch = pattern.search(word)
		var key: String = found.get_string(1) + found.get_string(2)
		seen[key] = int(seen.get(key, 0)) + word.length()

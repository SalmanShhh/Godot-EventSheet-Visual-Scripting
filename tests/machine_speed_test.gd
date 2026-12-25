# Godot EventSheets - a red timing run is asked again only when its machine was slow and only times failed.
#
# The timing job of a push hands over to another machine on the word of tools/machine_speed.gd. A yes too
# many would delay a real failure, so each reason to refuse is pinned on a log that has it, and the yes on
# the lines a slow machine has printed.
@tool
class_name MachineSpeedTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const SPEED := preload("res://tools/machine_speed.gd")
const P := "machine_speed_test"
const TIMED: PackedStringArray = [
	"[FAIL] mistake_checks: a warm pass over the biggest pack stays inside its budget (500 ms)",
	"[FAIL] mistake_checks_test: run() returned false (mistake_checks_test.gd)",
	"[FAIL] type_check_budget_test: a sheet's lines are compiled together within the budget",
	"  [FAIL] huge_project_budget_test: a search keystroke rebuilds the tree under 350 ms (took 382.7 ms)",
	"[FAIL] type_check_budget_test: run() returned false (type_check_budget_test.gd)",
]
const RED := "ERROR: Some tests failed."


static func run() -> bool:
	var slow: String = SPEED.line_for(SPEED.SLOW_MSEC + 1.0)
	var normal: String = SPEED.line_for(SPEED.SLOW_MSEC - 1.0)
	var other: String = "[FAIL] mistake_checks: the shipped pack earns no mistake finding"
	var silent: String = "[FAIL] doc_library_test: run() returned false (doc_library_test.gd)"
	return SUPPORT.pins(P, [
		["a slow machine where only times failed asks again", _judge([slow], TIMED, [RED, normal]), ""],
		["also when it only became slow by the end", _judge([normal], TIMED, [RED, slow]), ""],
		["a normal machine keeps its verdict", _judge([normal], TIMED, [RED, normal]).get_slice(":", 0),
			"the machine was not slow"],
		["any other failed check keeps it red on a slow one", _judge([slow], TIMED + PackedStringArray([other]), [RED]),
			"not a check of a time: " + other],
		["and so does a test that failed without saying what", _judge([slow], TIMED + PackedStringArray([silent]), [RED]),
			"not a check of a time: " + silent],
		["a run that died is not asked again", _judge([slow], TIMED, []),
			"the run did not finish with a failed check of a time"],
		["nor one that is green", _judge([slow], [], ["All tests passed."]),
			"the run did not finish with a failed check of a time"],
		["nor one whose machine was never timed", _judge([], TIMED, [RED]), "the machine was not timed"],
		["a line printed on purpose is not a failure",
			_judge([slow], TIMED + PackedStringArray(["[FAIL] x: deliberate_probe_not_a_failure"]), [RED]), ""],
		["the script the fixed work compiles is a good one", SPEED._compile(), OK],
	])


static func _judge(before: Array, failures: PackedStringArray, after: Array) -> String:
	return SPEED.why_not_again("\n".join(PackedStringArray(before + Array(failures) + after)))

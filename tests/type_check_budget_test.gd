@tool
class_name TypeCheckBudgetTest
extends RefCounted

# The keystroke path stays responsive: one type check on the biggest shipped pack (336 variables, 438
# functions). A field's stand-in script declares only the functions the field's own text names, so the time
# does not grow with every function a sheet has: 31 to 33 ms for an accepted value and 21 to 22 ms for a refused
# one on an idle development machine. With every function declared it was 100 ms. The budget is 100 ms, about
# three times that, so a busy machine passes, and a check that compiles the whole sheet again, or a second probe
# per keystroke beside it, does not.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "type_check_budget_test"
const PACK_PATH := "res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd"
## The median time of one check, in milliseconds.
const CHECK_BUDGET_MS: float = 100.0
## What the row sweep adds to the biggest sheet, in milliseconds: every line compiled at once the first time
## the sheet's types are seen (2,456 lines in 708 to 723 ms idle), and with every line known, what an edit costs
## on top of the walk (15 ms idle).
const SWEEP_COLD_BUDGET_MS: float = 1000.0
const SWEEP_WARM_BUDGET_MS: float = 60.0


static func run() -> bool:
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external(PACK_PATH)
	if sheet == null:
		return SUPPORT.check(NAME, "the pack opens as a sheet", false, true)
	var variable_name: String = ""
	for line: String in EventSheetGDScriptLint.typed_variable_lines(sheet):
		if line.contains(": Dictionary"):
			variable_name = line.trim_prefix("var ").get_slice(":", 0)
			break
	if variable_name.is_empty():
		return SUPPORT.check(NAME, "the pack declares a typed Dictionary variable", false, true)
	# The first check loads the classes the second one reuses.
	_once(sheet, variable_name, "1")
	var refused: Array[float] = []
	var accepted: Array[float] = []
	for round_index: int in range(5):
		refused.append(_once(sheet, variable_name, "1"))
		accepted.append(_once(sheet, variable_name, "{}"))
	refused.sort()
	accepted.sort()
	var finding: Dictionary = EventSheetTypeCheck.check_field("{var_name} = {value}", "value", "1",
		{"var_name": variable_name, "value": "1"}, sheet, PackedStringArray(["delta"]))
	var ok: bool = SUPPORT.pins(NAME, [
		["a whole number into a Dictionary variable of the pack is refused", str(finding.get("level", "")), "error"],
		["a refused value is checked within the budget", refused[2] < CHECK_BUDGET_MS, true],
		["an accepted value is checked within the budget", accepted[2] < CHECK_BUDGET_MS, true],
	])
	print("[INFO] %s: median %.1f ms refused, %.1f ms accepted (budget %.0f ms)" % [NAME, refused[2], accepted[2], CHECK_BUDGET_MS])
	return _sweep_within_budget(sheet) and ok


static func _sweep_within_budget(sheet: EventSheetResource) -> bool:
	var lines: Array[Dictionary] = []
	for function_entry: Variant in sheet.functions:
		for event_entry: Variant in (function_entry as EventFunction).events:
			if event_entry is EventRow:
				for action: Variant in (event_entry as EventRow).actions:
					lines.append({"code": EventSheetMistakeFindings.emitted_line(action), "condition": false})
	EventSheetTypeCheck.forget_lines()
	var started: int = Time.get_ticks_usec()
	EventSheetTypeCheck.judge_lines(sheet, lines, {})
	var cold: float = float(Time.get_ticks_usec() - started) / 1000.0
	var warm: Array[float] = []
	for _round: int in range(5):
		var again: int = Time.get_ticks_usec()
		EventSheetTypeCheck.judge_lines(sheet, lines, {})
		warm.append(float(Time.get_ticks_usec() - again) / 1000.0)
	warm.sort()
	print("[INFO] %s: %d lines swept in %.0f ms the first time, %.1f ms again" % [NAME, lines.size(), cold, warm[2]])
	return SUPPORT.pins(NAME, [
		["a sheet's lines are compiled together within the budget", cold < SWEEP_COLD_BUDGET_MS, true],
		["and an edit that changed none of them stays within its budget", warm[2] < SWEEP_WARM_BUDGET_MS, true],
	])


static func _once(sheet: EventSheetResource, variable_name: String, value: String) -> float:
	var started: int = Time.get_ticks_usec()
	EventSheetTypeCheck.check_field("{var_name} = {value}", "value", value,
		{"var_name": variable_name, "value": value}, sheet, PackedStringArray(["delta"]))
	return float(Time.get_ticks_usec() - started) / 1000.0

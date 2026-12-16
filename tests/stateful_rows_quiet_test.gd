@tool
class_name StatefulRowsQuietTest
extends RefCounted

# Adding a row that keeps a member beside it (an every-N-seconds clock, a trigger-once flag, any input
# gesture) must never make Godot print a parse error into Output. The live checks judge the row's line
# in a stand-in script; the member the compiler declares beside the row has to be there too.

const SUPPORT := preload("res://tests/support.gd")
const GESTURES := preload("res://tests/input_gestures_test.gd")
const NAME := "stateful_rows_quiet_test"


## Counts the script errors Godot prints for a script that has no file.
class Hearing extends Logger:
	var heard: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, _line: int, code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_SCRIPT and function == "GDScript::reload" and file.begins_with("gdscript://"):
			heard.append(code)


static func run() -> bool:
	var ok: bool = true
	var rows: Array = [["EveryXSeconds", {}], ["TriggerOnce", {}], ["OnDoublePress", {}], ["OnHeldFor", {}],
			["IsHeldFor", {}], ["OnTap", {}], ["OnPressedTogether", {}], ["OnPressedInOrder", {}]]
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	sheet.variables = {"dash_window": {"type": "float", "default": 0.25}, "charge_time": {"type": "float", "default": 0.6}}
	var number: int = 0
	for entry: Array in rows:
		number += 1
		var overrides: Dictionary = {"seconds": "dash_window", "window": "dash_window"}
		var condition: ACECondition = GESTURES.baked(str(entry[0]), overrides, "ab%02d12" % number)
		sheet.events.append(GESTURES.event_for(condition))
	var hearing: Hearing = Hearing.new()
	OS.add_logger(hearing)
	var verdicts: Array = _judge_every_line(sheet)
	var found: Array[Dictionary] = EventSheetMistakeFindings.findings(sheet, "")
	OS.remove_logger(hearing)
	ok = SUPPORT.pins(NAME, [
		["every stateful row is judged without Godot printing a parse error", hearing.heard, PackedStringArray()],
		["the lines were really judged", verdicts.size() > 0, true],
		["no row is called a mistake", found.size(), 0],
	]) and ok
	ok = _the_live_check_of_every_stateful_field_prints_no_missing_member() and ok
	ok = _a_probe_declares_what_the_row_declares_beside_itself() and ok
	return ok


## Every verb that keeps a member beside its row, every field of it, filled with what the row shows the
## moment it is dropped: Godot is never told about a member or a `delta` the file has.
static func _the_live_check_of_every_stateful_field_prints_no_missing_member() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	var hearing: Hearing = Hearing.new()
	OS.add_logger(hearing)
	var checked: int = 0
	for descriptor: ACEDescriptor in ACERegistry.get_all_descriptors():
		if descriptor.member_template.strip_edges().is_empty():
			continue
		var values: Dictionary = {}
		for param: ACEParam in descriptor.params:
			values[param.id] = param.default_value
		for param: ACEParam in descriptor.params:
			if str(param.default_value).strip_edges().is_empty():
				continue
			EventSheetTypeCheck.check_field(descriptor.codegen_template, param.id, str(param.default_value), values, sheet,
					PackedStringArray(), null, descriptor.member_template)
			checked += 1
	OS.remove_logger(hearing)
	var missing: PackedStringArray = PackedStringArray()
	for message: String in hearing.heard:
		if message.contains("not declared") and (message.contains("\"__") or message.contains("\"delta\"")):
			missing.append(message)
	return SUPPORT.pins(NAME, [
		["many stateful fields were checked", checked > 40, true],
		["none of them names a member or a delta Godot was not given", missing, PackedStringArray()],
	])


## The stand-in script carries the members a line reads, so a line on its own loads.
static func _a_probe_declares_what_the_row_declares_beside_itself() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	var lone: GDScript = GDScript.new()
	lone.source_code = EventSheetGDScriptLint.build_probe_source("var seen = __held_ab12 >= delta\n__gap_ab12(__held_ab12)", true, sheet)
	var own: GDScript = GDScript.new()
	own.source_code = EventSheetGDScriptLint.build_probe_source("var __held_ab12 = 1\nfor __each_ab12 in [1]:\n\tprint(__each_ab12 + __held_ab12)", true, sheet)
	return SUPPORT.pins(NAME, [
		["a line reading a row's member and delta loads on its own", lone.reload(true), OK],
		["a line that declares its own names loads without a second declaration", own.reload(true), OK],
	])


## The compiled lines of every row judged the way the sheet's own check judges them.
static func _judge_every_line(sheet: EventSheetResource) -> Array:
	var lines: Array[Dictionary] = []
	for event: Variant in sheet.events:
		for condition: Variant in (event as EventRow).conditions:
			lines.append({"code": (condition as ACECondition).codegen_template, "condition": true})
	return EventSheetTypeCheck.judge_lines(sheet, lines, {})

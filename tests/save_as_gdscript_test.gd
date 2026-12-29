# Godot EventSheets - saving a sheet as a plain .gd (the default format; no .tres needed).
#
# "Save As" / New Sheet now default to .gd. Saving to a .gd compiles the sheet to that file and
# re-opens it as the GDScript-backed source of truth (editable, not the read-only preview a casual
# Open gives), so the .gd IS the sheet and future edits round-trip through it. .tres/.res stay
# available. This pins the save-path defaults and the compile->reopen mechanism.
@tool
class_name SaveAsGDScriptTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PROBE_PATH := "res://__eventsheet_save_gd_probe.gd"


static func run() -> bool:
	var all_passed: bool = true
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.setup(null)

	# .gd is the default: bare/odd extensions normalize to .gd; .tres/.res/.gd are preserved.
	all_passed = _check("extensionless path defaults to .gd", dock._sheet_io._normalize_sheet_save_path("res://foo"), "res://foo.gd") and all_passed
	all_passed = _check("foreign extension coerces to .gd", dock._sheet_io._normalize_sheet_save_path("res://foo.txt"), "res://foo.gd") and all_passed
	all_passed = _check(".gd is preserved", dock._sheet_io._normalize_sheet_save_path("res://foo.gd"), "res://foo.gd") and all_passed
	all_passed = _check(".tres is still preserved", dock._sheet_io._normalize_sheet_save_path("res://foo.tres"), "res://foo.tres") and all_passed
	all_passed = _check("the default save filter is .gd", EventSheetDock.EVENT_SHEET_FILTERS[0].begins_with("*.gd"), true) and all_passed

	# Build a structured sheet and save it as .gd.
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "CharacterBody2D"
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	var action: RawCodeRow = RawCodeRow.new()
	action.code = "print(\"ready\")"
	event.actions.append(action)
	sheet.events.append(event)
	dock.setup(sheet)
	_remove_probe()

	var tabs_before: int = dock._open_tabs.size()
	var saved: bool = dock._sheet_io._save_sheet_as_gdscript(PROBE_PATH)
	all_passed = _check("save as .gd succeeds", saved, true) and all_passed
	all_passed = _check("the .gd file was written", FileAccess.file_exists(PROBE_PATH), true) and all_passed
	# The sheet is now GDScript-backed and editable (not a read-only preview).
	all_passed = _check("sheet is now GDScript-backed", dock._current_sheet.external_source_path, PROBE_PATH) and all_passed
	all_passed = _check("backed sheet is editable, not a preview", dock._current_sheet.read_only, false) and all_passed
	all_passed = _check("host class survived the round-trip", dock._current_sheet.host_class, "CharacterBody2D") and all_passed
	# Save As replaces the active tab in place - it must NOT open a duplicate tab.
	all_passed = _check("save as .gd does not open a second tab", dock._open_tabs.size(), tabs_before) and all_passed

	# The source-of-truth .gd must NOT carry the "regenerated companion" banner.
	var on_disk: String = FileAccess.get_file_as_string(PROBE_PATH)
	all_passed = _check("no 'DO NOT EDIT' banner in the source .gd", on_disk.contains("DO NOT EDIT"), false) and all_passed
	all_passed = _check("no 'AUTO-GENERATED' banner in the source .gd", on_disk.contains("AUTO-GENERATED"), false) and all_passed
	all_passed = _check("the source .gd still declares extends", on_disk.contains("extends CharacterBody2D"), true) and all_passed

	# The .gd is now the byte-exact source of truth: recompiling reproduces it.
	var recompiled: Dictionary = EventSheetCompiler.compile(dock._current_sheet, PROBE_PATH)
	all_passed = _check("re-compile reproduces the .gd byte-for-byte", str(recompiled.get("output", "")), on_disk) and all_passed

	_remove_probe()
	all_passed = _check_rows_that_are_off(dock) and all_passed
	dock.free()
	return all_passed


## A .tres sheet holds any row while it is off, a script does not. The rows a script has a place for are in the
## .gd and come back off; any other refuses the save by its name, with no file written and the sheet as it was.
static func _check_rows_that_are_off(dock: EventSheetDock) -> bool:
	var ok: bool = true
	var code: RawCodeRow = RawCodeRow.new()
	code.code = "print(\"code\")"
	var arm: MatchCase = MatchCase.new()
	arm.pattern = "1"
	arm.events = [code.duplicate()]
	var branches: MatchRow = MatchRow.new()
	branches.match_expression = "1"
	branches.cases.append(arm)
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	event.actions.assign([code, branches])
	var off_event: EventRow = event.duplicate()
	off_event.actions = [code.duplicate()] as Array[Resource]
	var above: CommentRow = CommentRow.new()
	above.text = "over the first row"
	var group: EventGroup = EventGroup.new()
	group.rename("Calm")
	group.events.assign([above, off_event.duplicate()])
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	sheet.events.assign([event, off_event, group])
	for row: Resource in [branches, off_event, group]:
		row.set("enabled", false)
	dock.setup(sheet)
	ok = _check("off rows a script has a place for: the save goes through", dock._sheet_io._save_sheet_as_gdscript(PROBE_PATH), true) and ok
	var back: Array = dock._current_sheet.events.filter(func(row: Variant) -> bool: return row is EventRow or row is EventGroup)
	ok = _check("the event with its match off, the event off, and the group off with its comment and its event",
		back.map(func(row: Resource) -> Array: return [row.enabled, (row.actions if row is EventRow else row.child_rows()).map(
			func(held: Resource) -> Array: return [held is MatchRow or held is CommentRow, held.enabled])]),
		[[true, [[false, true], [true, false]]], [false, [[false, true]]], [false, [[true, true], [false, true]]]]) and ok

	var signal_row: SignalRow = SignalRow.new()
	signal_row.signal_name = "landed"
	var enum_row: EnumRow = EnumRow.new()
	enum_row.enum_name = "Mood"
	enum_row.members = PackedStringArray(["CALM"])
	var function: EventFunction = EventFunction.new()
	function.function_name = "jump"
	var top_code: RawCodeRow = RawCodeRow.new()
	top_code.code = "func by_hand() -> int:\n\treturn 4"
	var every: ACECondition = ACECondition.new()
	every.provider_id = "Core"
	every.ace_id = "EveryXSeconds"
	every.member_declaration = "var __every_t1: float = 0.0"
	var code_else: RawCodeRow = RawCodeRow.new()
	code_else.code = "else:  # words\n\tprint(2)"
	var else_event: EventRow = event.duplicate()
	else_event.actions = [code_else] as Array[Resource]
	for lost: Array in [[else_event, "else:  # words"], [signal_row, "signal landed"], [enum_row, "enum Mood"], [function, "func jump()"],
			[top_code, "func by_hand() -> int:"], [every, "Every X Seconds"], [arm, ": 1."]]:
		_remove_probe()
		var held: EventSheetResource = EventSheetResource.new()
		held.host_class = "Node"
		var holder: EventRow = event.duplicate()
		if lost[0] is EventFunction:
			held.functions.append(lost[0])
		elif lost[0] is ACECondition:
			holder.conditions = [every] as Array[ACECondition]
			held.events.append(holder)
		elif lost[0] is MatchCase:
			branches.enabled = true
			held.events.append(holder)
		else:
			held.events.append(lost[0])
		(lost[0] as Resource).set("enabled", false)
		dock.setup(held)
		dock._set_status("")
		var saved: bool = dock._sheet_io._save_sheet_as_gdscript(PROBE_PATH)
		ok = _check("%s, off: not saved, no file, the sheet as it was" % lost[1],
			[saved, FileAccess.file_exists(PROBE_PATH), dock._current_sheet == held], [false, false, true]) and ok
		ok = _check("%s, off: the status line names it" % lost[1],
			[dock._status_label.text.contains("while it is off"), dock._status_label.text.contains(str(lost[1]))], [true, true]) and ok
		(lost[0] as Resource).set("enabled", true)
		ok = _check("%s, on again: it is saved" % lost[1], dock._sheet_io._save_sheet_as_gdscript(PROBE_PATH), true) and ok
	_remove_probe()
	return ok


static func _remove_probe() -> void:
	for suffix: String in ["", ".uid", ".import"]:
		if FileAccess.file_exists(PROBE_PATH + suffix):
			DirAccess.remove_absolute(PROBE_PATH + suffix)


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("save_as_gdscript_test", label, actual, expected)

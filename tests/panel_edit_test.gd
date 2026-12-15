# Godot EventSheets - editing the selected event in the GDScript panel.
#
# What this pins: the lines an edit reads back as are the lines the file would hold had they been
# edited by hand (byte for byte, the rest of the file untouched), a line that reads as no row stays
# as written, spacing the importer keeps verbatim is kept, a read that would change what the lines
# write is refused for a block of the lines as typed, the guard puts back any change outside the
# event's lines and lets one inside through, and the receipt says what changed.
@tool
class_name PanelEditTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "panel_edit_test"

const SOURCE := "extends CharacterBody2D\n\nvar jump_speed: float = 300.0\nvar gravity: float = 900.0\n\n\nfunc _physics_process(delta: float) -> void:\n\tif not is_on_floor():\n\t\tvelocity.y += gravity * delta\n\tif is_on_floor() and Input.is_action_just_pressed(\"jump\"):\n\t\tvelocity.y = -jump_speed\n\t\t$AnimatedSprite2D.play(\"jump\")\n\tmove_and_slide()\n"
static var PATH: String = ""


## A stand-in for the dock: the three things the guard reaches.
class StubDock extends Control:
	var _code_edit: CodeEdit = null
	var _side_panel: Control = null
	var said: PackedStringArray = PackedStringArray()


	func _set_status(text: String, _is_error: bool = false) -> void:
		said.append(text)


static func run() -> bool:
	PATH = SUPPORT.own_path("panel_edit_fixture.gd")
	var passed: bool = true
	passed = _test_an_edit_is_the_hand_edit() and passed
	passed = _test_an_event_inside_another() and passed
	passed = _test_the_guard() and passed
	passed = _test_the_receipt() and passed
	return passed


static func _opened() -> EventSheetResource:
	var sheet: EventSheetResource = SUPPORT.reopen(SOURCE, true, PATH)
	sheet.external_source_path = PATH
	return sheet


static func _jump_event(sheet: EventSheetResource) -> EventRow:
	for row: Variant in sheet.events:
		if row is EventRow and (row as EventRow).conditions.size() == 2:
			return row
	return null


## The sheet with the event's lines replaced by `text`, compiled as the file it is.
static func _edited_output(text: String) -> String:
	var sheet: EventSheetResource = _opened()
	var event: EventRow = _jump_event(sheet)
	var made: Array = EventSheetPracticeCheck.rows_for_edit(sheet, event, text)
	if made.is_empty() or not EventSheetPracticeCheck.replace_event(sheet.events, event.event_uid, made):
		return ""
	return SUPPORT.compile_output(sheet, PATH)


static func _test_an_edit_is_the_hand_edit() -> bool:
	var rows: Array = [["an untouched file reopens and saves byte for byte", SUPPORT.compile_output(_opened(), PATH), SOURCE]]
	var jump: String = "if is_on_floor() and Input.is_action_just_pressed(\"jump\"):\n\tvelocity.y = -jump_speed\n\t$AnimatedSprite2D.play(\"jump\")"
	var changed_value: String = jump.replace("-jump_speed", "-jump_speed * 1.5")
	rows.append(["a changed value is the file edited by hand", _edited_output(changed_value),
		SOURCE.replace("\t\tvelocity.y = -jump_speed\n", "\t\tvelocity.y = -jump_speed * 1.5\n")])
	var added_line: String = jump + "\n\t$JumpSound.play()"
	rows.append(["an added line is the file edited by hand", _edited_output(added_line),
		SOURCE.replace("\t\t$AnimatedSprite2D.play(\"jump\")\n", "\t\t$AnimatedSprite2D.play(\"jump\")\n\t\t$JumpSound.play()\n")])
	var spaced: String = jump.replace("velocity.y = -jump_speed", "velocity.y=-jump_speed")
	rows.append(["spacing the importer keeps as written is kept", _edited_output(spaced),
		SOURCE.replace("velocity.y = -jump_speed", "velocity.y=-jump_speed")])
	var odd: String = jump + "\n\tthis is not code"
	rows.append(["a line that is no row stays as written", _edited_output(odd),
		SOURCE.replace("\t\t$AnimatedSprite2D.play(\"jump\")\n", "\t\t$AnimatedSprite2D.play(\"jump\")\n\t\tthis is not code\n")])
	var sheet: EventSheetResource = _opened()
	var event: EventRow = _jump_event(sheet)
	rows.append(["a block of the lines as typed when the rows would write something else",
		EventSheetPracticeCheck.same_code(PackedStringArray(["x = 1"]), PackedStringArray(["x = 2"])), false])
	rows.append(["the same code in other spacing is the same code",
		EventSheetPracticeCheck.same_code(PackedStringArray(["x=1", "if a:"]), PackedStringArray(["x = 1", "if a :"])), true])
	rows.append(["an edit gate falls back to the lines as typed",
		EventSheetPracticeCheck.rows_for_edit(sheet, event, "for i in range(2):\n\tprint(i)").size(), 1])
	return SUPPORT.pins(NAME, rows)


static func _test_the_guard() -> bool:
	var dock: StubDock = StubDock.new()
	var edit: CodeEdit = CodeEdit.new()
	dock._code_edit = edit
	var panel: EventSheetPanelEdit = EventSheetPanelEdit.new()
	panel.init(dock)
	edit.text = "alpha\nbeta\ngamma\ndelta"
	panel._range = Vector2i(1, 2)
	panel._snapshot = edit.text
	panel._original = "beta\ngamma"
	panel._lines_after = 1
	# Inside the event's lines: let through, and the range follows a line added.
	edit.text = "alpha\nbeta\nBETA TWO\ngamma\ndelta"
	panel._on_text_changed()
	var inside_text: String = edit.text
	var inside_range: Vector2i = panel._range
	# Outside: put back.
	edit.text = "ALPHA\nbeta\nBETA TWO\ngamma\ndelta"
	panel._on_text_changed()
	var head_text: String = edit.text
	edit.text = "alpha\nbeta\nBETA TWO\ngamma\nDELTA"
	panel._on_text_changed()
	var tail_text: String = edit.text
	edit.text = "alpha\nbeta"
	panel._on_text_changed()
	var cut_text: String = edit.text
	var said: PackedStringArray = dock.said
	var dirty: bool = panel.is_dirty()
	var rows: Array = [
		["a change inside the event's lines is let through", inside_text, "alpha\nbeta\nBETA TWO\ngamma\ndelta"],
		["the editable range follows a line added", inside_range, Vector2i(1, 3)],
		["a change above the event is put back", head_text, "alpha\nbeta\nBETA TWO\ngamma\ndelta"],
		["a change below the event is put back", tail_text, "alpha\nbeta\nBETA TWO\ngamma\ndelta"],
		["cutting away the lines below is put back", cut_text, "alpha\nbeta\nBETA TWO\ngamma\ndelta"],
		["the reader is told once", said.size(), 1],
		["the event is dirty once its lines differ", dirty, true],
	]
	edit.free()
	dock.free()
	return SUPPORT.pins(NAME, rows)


const NESTED := "extends CharacterBody2D\n\nvar jump_speed: float = 300.0\n\n\nfunc _physics_process(delta: float) -> void:\n\tif is_on_floor():\n\t\tvelocity.y = 0.0\n\t\tif Input.is_action_just_pressed(\"jump\"):\n\t\t\tvelocity.y = -jump_speed\n\t\t\tprint(1)\n\tmove_and_slide()\n"


## An event inside another event is edited like one at the top: its lines come out at the margin, are
## read back inside its function, and put where it stood, with the rest of the file as it was.
static func _test_an_event_inside_another() -> bool:
	var sheet: EventSheetResource = SUPPORT.reopen(NESTED, true, PATH)
	sheet.external_source_path = PATH
	var parent: EventRow = null
	for row: Variant in sheet.events:
		if row is EventRow and not (row as EventRow).sub_events.is_empty():
			parent = row
	if parent == null:
		print("[FAIL] %s: the nested fixture has no event with a sub-event" % NAME)
		return false
	var inner: EventRow = parent.sub_events[0]
	var code: Dictionary = EventSheetPracticeCheck.event_code(sheet, inner)
	var practised: bool = EventSheetPracticeCheck.can_practise(sheet, inner)
	var typed: String = "if Input.is_action_just_pressed(\"jump\"):\n\tvelocity.y = -jump_speed * 2.0\n\tprint(1)"
	var made: Array = EventSheetPracticeCheck.rows_for_edit(sheet, inner, typed)
	var replaced: bool = EventSheetPracticeCheck.replace_event(sheet.events, inner.event_uid, made)
	var after: String = SUPPORT.compile_output(sheet, PATH)
	var other: EventSheetResource = SUPPORT.reopen(NESTED, true, PATH)
	var other_inner: EventRow = null
	for row: Variant in other.events:
		if row is EventRow and not (row as EventRow).sub_events.is_empty():
			other_inner = (row as EventRow).sub_events[0]
	var kept: Array = EventSheetPracticeCheck.rows_for_edit(other, other_inner, "while true:\n\tpass")
	return SUPPORT.pins(NAME, [
		["a sub-event can be practised", practised, true],
		["it sits two tabs in", code.get("indent", 0), 2],
		["its lines come out at the margin", "\n".join(code.get("lines", PackedStringArray())), "if Input.is_action_just_pressed(\"jump\"):\n\tvelocity.y = -jump_speed\n\tprint(1)"],
		["its header is its function", code.get("header", ""), "func _physics_process(delta: float) -> void:"],
		["the edit made rows", made.size() > 0, true],
		["the sub-event has no trigger of its own, and its rows have none", [made[0].trigger_id, inner.trigger_id], ["", ""]],
		["it was put where the sub-event stood", replaced, true],
		["the file is the hand edit, byte for byte", after, NESTED.replace("velocity.y = -jump_speed\n", "velocity.y = -jump_speed * 2.0\n")],
		["a change the rows cannot say is kept as one block", kept.size(), 1],
	])


static func _test_the_receipt() -> bool:
	return SUPPORT.pins(NAME, [
		["the idea of the first line added", [EventSheetPanelEdit._idea_of_first_added(PackedStringArray(["a = 1"]), PackedStringArray(["a = 1", "b()"])),
			EventSheetPanelEdit._idea_of_first_added(PackedStringArray(["a = 1"]), PackedStringArray(["a = 1"]))], ["function", ""]],
		["one value changed", EventSheetPanelEdit.receipt(PackedStringArray(["a = 1"]), PackedStringArray(["a = 2"])), "1 line changed"],
		["a line added", EventSheetPanelEdit.receipt(PackedStringArray(["a = 1"]), PackedStringArray(["a = 1", "b()"])), "1 line added"],
		["a line taken out", EventSheetPanelEdit.receipt(PackedStringArray(["a = 1", "b()"]), PackedStringArray(["a = 1"])), "1 line taken out"],
		["both", EventSheetPanelEdit.receipt(PackedStringArray(["a = 1"]), PackedStringArray(["a = 2", "b()"])), "1 line changed, 1 added"],
		["two lines changed", EventSheetPanelEdit.receipt(PackedStringArray(["a = 1", "b = 1"]), PackedStringArray(["a = 2", "b = 2"])), "2 lines changed"],
		["three lines added", EventSheetPanelEdit.receipt(PackedStringArray(["a = 1"]), PackedStringArray(["a = 1", "b()", "c()", "d()"])), "3 lines added"],
		["nothing", EventSheetPanelEdit.receipt(PackedStringArray(["a = 1"]), PackedStringArray(["a = 1"])), "nothing changed"],
	])

# Godot EventSheets - the practice window's answers ("Write this event in GDScript").
#
# What this pins: the lines an event writes are found under their function header, a typed attempt is
# read back and compared by parts (conditions, then body lines), the near miss between a held key and
# a pressed key is named, a spacing difference is the same event, a broken attempt is unreadable, the
# hints give the name before the line before the answer, and Use my code replaces the event with the
# rows the lines read as (or one block when no row fits) without touching the lines of any other event.
@tool
class_name PracticeCheckTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "practice_check_test"

const SOURCE := "extends CharacterBody2D\n\nvar jump_speed: float = 300.0\nvar gravity: float = 900.0\n\n\nfunc _physics_process(delta: float) -> void:\n\tif not is_on_floor():\n\t\tvelocity.y += gravity * delta\n\tif is_on_floor() and Input.is_action_just_pressed(\"jump\"):\n\t\tvelocity.y = -jump_speed\n\t\t$AnimatedSprite2D.play(\"jump\")\n\tmove_and_slide()\n"
const JUMP := "if is_on_floor() and Input.is_action_just_pressed(\"jump\"):\n\tvelocity.y = -jump_speed\n\t$AnimatedSprite2D.play(\"jump\")"


static func run() -> bool:
	var sheet: EventSheetResource = SUPPORT.reopen(SOURCE, true, "res://practice_fixture.gd")
	var event: EventRow = null
	for row: Variant in sheet.events:
		if row is EventRow and (row as EventRow).conditions.size() == 2:
			event = row
	if event == null:
		print("[FAIL] %s: the fixture has no two-condition event" % NAME)
		return false
	var passed: bool = true
	passed = _test_the_event_code(sheet, event) and passed
	passed = _test_verdicts(sheet, event) and passed
	passed = _test_wrapped_spellings(sheet, event) and passed
	passed = _test_wrapped_inside() and passed
	passed = _test_hints(sheet, event) and passed
	passed = _test_use_my_code(sheet, event) and passed
	return passed


static func _test_the_event_code(sheet: EventSheetResource, event: EventRow) -> bool:
	var code: Dictionary = EventSheetPracticeCheck.event_code(sheet, event)
	var parts: Dictionary = EventSheetPracticeCheck.parts_of(code.get("lines", PackedStringArray()))
	return SUPPORT.pins(NAME, [
		["the event is found", code.get("ok", false), true],
		["its header is the function it sits in", code.get("header", ""), "func _physics_process(delta: float) -> void:"],
		["its lines are one level out, as typed", "\n".join(code.get("lines", PackedStringArray())), JUMP],
		["two conditions", parts["conditions"], PackedStringArray(["is_on_floor()", "Input.is_action_just_pressed(\"jump\")"])],
		["joined by and", parts["joiner"], "and"],
		["two lines in the body", (parts["body"] as PackedStringArray).size(), 2],
		["a quoted and is not a joiner", EventSheetPracticeCheck.parts_of(PackedStringArray(["if x == \"a and b\" or y:"]))["conditions"],
			PackedStringArray(["x == \"a and b\"", "y"])],
		["a top-level event can be practised", EventSheetPracticeCheck.can_practise(sheet, event), true],
	])


static func _test_verdicts(sheet: EventSheetResource, event: EventRow) -> bool:
	var held: Dictionary = EventSheetPracticeCheck.check(sheet, event, JUMP.replace("is_action_just_pressed", "is_action_pressed"))
	var spaced: Dictionary = EventSheetPracticeCheck.check(sheet, event, JUMP.replace("velocity.y = -jump_speed", "velocity.y=-jump_speed"))
	var half: Dictionary = EventSheetPracticeCheck.check(sheet, event, "if is_on_floor():\n\tvelocity.y = -jump_speed")
	var none: Dictionary = EventSheetPracticeCheck.check(sheet, event, "print(1)")
	var broken: Dictionary = EventSheetPracticeCheck.check(sheet, event, "if is_on_floor( and")
	var empty: Dictionary = EventSheetPracticeCheck.check(sheet, event, "  \n")
	return SUPPORT.pins(NAME, [
		["the event's own lines are the same", EventSheetPracticeCheck.check(sheet, event, JUMP)["verdict"], "same"],
		["a held key is almost", held["verdict"], "almost"],
		["three of four parts match", [held["matched"], held["parts"]], [3, 4]],
		["the near miss links the Input pages, not the event's own idea", [(held["near_miss"]["pages"] as Array).size(), str(held["near_miss"]["pages"][0]["url"]).ends_with("classes/class_input.html"), held["near_miss"]["search"]], [2, true, "Godot is_action_just_pressed"]],
		["a miss that is no near miss has none", half["near_miss"], {}],
		["the near miss is named", str((held["notes"] as PackedStringArray)[0]).contains("true only on the frame the key goes down"), true],
		["only spacing differs: same", spaced["verdict"], "same"],
		["a missing check and line is almost", half["verdict"], "almost"],
		["it says the joining word is missing", str(half["notes"]).contains("joins its checks with and"), true],
		["nothing alike: different", none["verdict"], "different"],
		["an unclosed bracket is unreadable", broken["verdict"], "unreadable"],
		["nothing typed asks for lines", empty["verdict"], "empty"],
		["the idea is an if statement", EventSheetPracticeCheck.check(sheet, event, JUMP)["idea"]["id"], "if_statement"],
		["a check changes nothing on the sheet", sheet.events.size(), 6],
	])


## The style guide's spelling of a long condition, and the other ways of writing one line, are the same event.
static func _test_wrapped_spellings(sheet: EventSheetResource, event: EventRow) -> bool:
	var body: String = "\n\tvelocity.y = -jump_speed\n\t$AnimatedSprite2D.play(\"jump\")"
	var wrapped: String = "if (\n\t\tis_on_floor()\n\t\tand Input.is_action_just_pressed(\"jump\")\n):" + body
	var bracketed: String = "if (is_on_floor() and Input.is_action_just_pressed(\"jump\")):" + body
	var each: String = "if (is_on_floor()) and (Input.is_action_just_pressed(\"jump\")):" + body
	var carried: String = "if is_on_floor() \\\n\t\tand Input.is_action_just_pressed(\"jump\"):" + body
	var split_call: String = "if is_on_floor() and Input.is_action_just_pressed(\n\t\t\"jump\"\n):" + body
	var short: String = "if (is_on_floor()):" + body
	return SUPPORT.pins(NAME, [
		["wrapped in brackets over several lines", EventSheetPracticeCheck.check(sheet, event, wrapped)["verdict"], "same"],
		["brackets around the whole condition", EventSheetPracticeCheck.check(sheet, event, bracketed)["verdict"], "same"],
		["brackets around each check", EventSheetPracticeCheck.check(sheet, event, each)["verdict"], "same"],
		["carried over with a backslash", EventSheetPracticeCheck.check(sheet, event, carried)["verdict"], "same"],
		["a call split inside its brackets", EventSheetPracticeCheck.check(sheet, event, split_call)["verdict"], "same"],
		["a missing check is still almost", EventSheetPracticeCheck.check(sheet, event, short)["verdict"], "almost"],
		["only a pair around the whole line is dropped", EventSheetPracticeCheck.without_outer_brackets("(a) or (b)"), "(a) or (b)"],
		["a bracket in a comment opens nothing", EventSheetPracticeCheck.joined_lines(PackedStringArray(["x = 1  # (", "y = 2"])),
			PackedStringArray(["x = 1", "y = 2"])],
	])


## The same spellings on an Else If event and on a condition inside an event's body.
static func _test_wrapped_inside() -> bool:
	var source: String = "extends Node\n\nvar hp: int = 3\nvar a: bool = true\nvar b: bool = true\n\n\nfunc _process(_delta: float) -> void:\n\tif b:\n\t\thp = 5\n\t\tif (hp <= 0 or a) and b:\n\t\t\tqueue_free()\n\telif a and b:\n\t\thp = 7\n"
	var sheet: EventSheetResource = SUPPORT.reopen(source, true, "res://practice_inside.gd")
	var events: Array = sheet.events.filter(func(row: Variant) -> bool: return row is EventRow)
	if events.size() != 2:
		print("[FAIL] %s: the fixture reads as %d events, not 2" % [NAME, events.size()])
		return false
	var rows: Array = []
	for typed: Array in [
		[1, "elif (a and b):\n\thp = 7", "same"],
		[1, "elif (\n\t\ta\n\t\tand b\n):\n\thp = 7", "same"],
		[1, "elif (a) and (b):\n\thp = 7", "same"],
		[1, "elif (a or b):\n\thp = 7", "almost"],
		[0, "if b:\n\thp = 5\n\tif ((hp <= 0 or a) and b):\n\t\tqueue_free()", "same"],
		[0, "if b:\n\thp = 5\n\tif (\n\t\t\t(hp <= 0 or a)\n\t\t\tand (b)\n\t):\n\t\tqueue_free()", "same"],
		[0, "if b:\n\thp = 5\n\tif hp <= 0 or a and b:\n\t\tqueue_free()", "almost"],
	]:
		rows.append(["%s is %s" % [str(typed[1]).c_escape(), typed[2]], EventSheetPracticeCheck.check(sheet, events[typed[0]], typed[1])["verdict"], typed[2]])
	return SUPPORT.pins(NAME, rows)


static func _test_hints(sheet: EventSheetResource, event: EventRow) -> bool:
	var hints: PackedStringArray = EventSheetPracticeCheck.hints(sheet, event)
	return SUPPORT.pins(NAME, [
		["three hints", hints.size(), 3],
		["the first names the idea and not the line", str(hints[0]).contains("if statement") and not str(hints[0]).contains("is_on_floor"), true],
		["the second is the first line", hints[1], "if is_on_floor() and Input.is_action_just_pressed(\"jump\"):"],
		["the third is everything", hints[2], JUMP],
	])


static func _test_use_my_code(sheet: EventSheetResource, event: EventRow) -> bool:
	var rows: Array = EventSheetPracticeWindow.rows_for_text(sheet, event, "if is_on_floor():\n\tvelocity.y = -jump_speed * 2")
	var kept: Array = EventSheetPracticeWindow.rows_for_text(sheet, event, "this is not code")
	var copy: Array = sheet.events.duplicate()
	var uid: String = event.event_uid
	var replaced: bool = EventSheetPracticeWindow.replace_event(copy, uid, rows)
	var same_function: bool = rows.size() == 1 and rows[0] is EventRow and (rows[0] as EventRow).trigger_id == event.trigger_id
	return SUPPORT.pins(NAME, [
		["the lines read as one event of the same function", same_function, true],
		["it has the one condition typed", (rows[0] as EventRow).conditions.size(), 1],
		["the event is replaced in place", replaced, true],
		["one for one, so the count holds", copy.size(), sheet.events.size()],
		["the old event is gone", _has_uid(copy, uid), false],
		["a line with no row stays one event holding a block", kept.size() == 1 and kept[0] is EventRow, true],
		["the block holds the lines as typed", (((kept[0] as EventRow).actions[0]) as RawCodeRow).code if not (kept[0] as EventRow).actions.is_empty() else "",
			"this is not code"],
	])


static func _has_uid(rows: Array, uid: String) -> bool:
	for row: Variant in rows:
		if row is EventRow and (row as EventRow).event_uid == uid:
			return true
	return false

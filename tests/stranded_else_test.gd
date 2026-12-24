# Deleting the event above an Else leaves it written as an event on its own, so its row is marked at once.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var sheet := EventSheetResource.new()
	sheet.host_class = "CharacterBody2D"
	var first: EventRow = _event("is_on_floor()", EventRow.ElseMode.NONE)
	var last: EventRow = _event("", EventRow.ElseMode.ELSE)
	var middle: EventRow = _event("is_on_wall()", EventRow.ElseMode.ELIF)
	var note := CommentRow.new()
	note.text = "in the air"
	sheet.events.assign([first, note, middle, last])
	var ok := SUPPORT.check("stranded_else", "a whole chain, a comment between, says nothing", _found(sheet), [])
	sheet.events.assign([middle, last])
	ok = SUPPORT.check("stranded_else", "an Else If with nothing above", _found(sheet),
		["Else If with nothing above it, so it is checked on its own."]) and ok
	sheet.events.assign([last])
	ok = SUPPORT.check("stranded_else", "an Else with nothing above", _found(sheet),
		["Else with nothing above this, so it always runs."]) and ok
	var block := RawCodeRow.new()
	block.code = "var x := 1"
	sheet.events.assign([first, block, last])
	ok = SUPPORT.check("stranded_else", "a block between ends the chain", _found(sheet).size(), 1) and ok
	var physics: EventRow = _event("is_on_floor()", EventRow.ElseMode.NONE)
	physics.trigger_id = "OnPhysicsProcess"
	sheet.events.assign([physics, last])
	ok = SUPPORT.check("stranded_else", "an event of another trigger is not above it", _found(sheet).size(), 1) and ok
	var outer: EventRow = _event("true", EventRow.ElseMode.NONE)
	outer.sub_events.assign([_event("is_on_floor()", EventRow.ElseMode.NONE), _event("", EventRow.ElseMode.ELSE)])
	sheet.events.assign([outer])
	ok = SUPPORT.check("stranded_else", "sub-events chain among themselves", _found(sheet), []) and ok
	outer.sub_events.remove_at(0)
	ok = SUPPORT.check("stranded_else", "and are marked when the first goes", _found(sheet).size(), 1) and ok
	return ok


static func _event(condition: String, mode: EventRow.ElseMode) -> EventRow:
	var event := EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnProcess"
	event.else_mode = mode
	if not condition.is_empty():
		var test := ACECondition.new()
		test.codegen_template = condition
		event.conditions.append(test)
	var action := RawCodeRow.new()
	action.code = "pass"
	event.actions.append(action)
	return event


static func _found(sheet: EventSheetResource) -> Array:
	return EventSheetMistakeFindings.findings(sheet).filter(func(finding: Dictionary) -> bool:
		return finding["kind"] == EventSheetMistakeFindings.KIND_STRANDED_ELSE).map(
		func(finding: Dictionary) -> String: return finding["message"])

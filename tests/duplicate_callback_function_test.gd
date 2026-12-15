# A script Godot loads declares each function once. A sheet that holds a function row named like an engine
# callback (`_process`, `_notification`, `_ready`) and then gets an event for that callback would write the
# name twice, so the editor takes such an edit back with a plain message and the compiler warns about a
# sheet that already has the pair.
@tool
class_name DuplicateCallbackFunctionTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")


static func _sheet_with_function(function_name: String) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	var function_row: EventFunction = EventFunction.new()
	function_row.function_name = function_name
	function_row.events.append(EventRow.new())
	sheet.functions.append(function_row)
	return sheet


static func _event(trigger_id: String) -> EventRow:
	var event: EventRow = EventRow.new()
	event.trigger_id = trigger_id
	return event


static func run() -> bool:
	var rows: Array = []

	var process_sheet: EventSheetResource = _sheet_with_function("_process")
	process_sheet.events.append(_event("OnProcess"))
	rows.append(["an every-frame event beside a _process function is a clash",
		Array(EventSheetCompiler.handler_name_clashes(process_sheet)), ["_process"]])
	var blank_sheet: EventSheetResource = _sheet_with_function("_process")
	blank_sheet.events.append(EventRow.new())
	rows.append(["a blank event runs every frame, so it clashes with _process too",
		Array(EventSheetCompiler.handler_name_clashes(blank_sheet)), ["_process"]])
	var notification_sheet: EventSheetResource = _sheet_with_function("_notification")
	notification_sheet.events.append(_event("OnNotification:NOTIFICATION_PREDELETE"))
	rows.append(["an On notification event beside a _notification function is a clash",
		Array(EventSheetCompiler.handler_name_clashes(notification_sheet)), ["_notification"]])
	var other_sheet: EventSheetResource = _sheet_with_function("_ready")
	other_sheet.events.append(_event("OnProcess"))
	rows.append(["a function of another name is no clash",
		Array(EventSheetCompiler.handler_name_clashes(other_sheet)), []])
	var off_sheet: EventSheetResource = _sheet_with_function("_process")
	var off_event: EventRow = _event("OnProcess")
	off_event.enabled = false
	off_sheet.events.append(off_event)
	rows.append(["an event that is off writes nothing, so no clash",
		Array(EventSheetCompiler.handler_name_clashes(off_sheet)), []])
	var group_sheet: EventSheetResource = _sheet_with_function("_process")
	var group: EventGroup = EventGroup.new()
	group.events.append(_event("OnProcess"))
	group_sheet.events.append(group)
	rows.append(["an event inside a group counts",
		Array(EventSheetCompiler.handler_name_clashes(group_sheet)), ["_process"]])

	var warnings: Array = EventSheetCompiler.compile(process_sheet).get("warnings", [])
	var said: bool = false
	for warning: Variant in warnings:
		if str(warning).begins_with("_process() is written twice"):
			said = true
	rows.append(["compiling the pair warns, naming the function", said, true])

	# The editor: the add is taken back, the sheet is as it was, and the status says why.
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	dock.setup(_sheet_with_function("_process"))
	var added: bool = dock._perform_undoable_sheet_edit("Add event", func() -> bool:
		dock._current_sheet.events.append(_event("OnProcess"))
		return true)
	rows.append(["the add of a clashing event is refused", added, false])
	rows.append(["and the sheet holds no such event", dock._current_sheet.events.size(), 0])
	rows.append(["and the status names the function", dock._status_label.text.contains("_process is already a function"), true])
	var added_other: bool = dock._perform_undoable_sheet_edit("Add event", func() -> bool:
		dock._current_sheet.events.append(_event("OnReady"))
		return true)
	rows.append(["an event for another callback is added", added_other, true])
	dock.free()
	return SUPPORT.pins("duplicate_callback_function_test", rows)

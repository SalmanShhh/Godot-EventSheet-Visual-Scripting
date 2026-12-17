# EventSheets - one undo step for a whole selection, and the tools that hold it reading back as rows.
#
# A tool that edits every node of a selection through the editor's undo history is ONE edit to the person
# who made it: the action opens before the loop and commits after it, so one Ctrl+Z puts every node back.
# The file that writes it has to read back as the same rows, a function holding the bracket included, and a
# test sheet's start handler has to read as its own trigger.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "undo_step_around_loop_test"


static func run() -> bool:
	var starter: EventSheetResource = EventSheetStarterTemplates.build_starter(12)
	var text: String = str(EventSheetCompiler.echo(starter).get("output", ""))
	var lines: PackedStringArray = text.split("\n")
	var create_at: int = -1
	var loop_at: int = -1
	var commit_at: int = -1
	var creates: int = 0
	for index: int in lines.size():
		var line: String = lines[index].strip_edges()
		if line.begins_with("EditorInterface.get_editor_undo_redo().create_action("):
			create_at = index
			creates += 1
		elif line.begins_with("for node in "):
			loop_at = index
		elif line == "EditorInterface.get_editor_undo_redo().commit_action()":
			commit_at = index
	var path: String = SUPPORT.own_path("selection_tool.gd")
	EventSheetCompiler.compile(starter, path, true, true, true)
	var saved: String = FileAccess.get_file_as_string(path)
	var reopened: EventSheetResource = EventSheetGDScriptImporter.new().import_external(path)
	var function_rows: int = 0
	var raw_functions: int = 0
	var loops: int = 0
	var filtered: int = 0
	for entry: Variant in reopened.events:
		if entry is FunctionAnchorRow:
			function_rows += 1
		elif entry is RawCodeRow and (entry as RawCodeRow).code.contains("func _run_tool"):
			raw_functions += 1
	for function: Variant in reopened.functions:
		if function is EventFunction and (function as EventFunction).function_name == "_run_tool":
			function_rows += 1
			for body_event: Variant in (function as EventFunction).events:
				for pick: Variant in (body_event as EventRow).pick_filters:
					loops += 1
					filtered += (pick as PickFilter).filter_conditions.size()
	EventSheetCompiler.compile(reopened, path, true, true, true)
	var again: String = FileAccess.get_file_as_string(path)
	# A sub-event that brackets rows of its own keeps one step per pass: the bracket cannot nest.
	var nested: EventSheetResource = EventSheetResource.new()
	nested.host_class = "EditorPlugin"
	nested.tool_mode = true
	var outer: EventRow = EventRow.new()
	outer.trigger_provider_id = "Core"
	outer.trigger_id = "OnEditorRun"
	var each: PickFilter = PickFilter.new()
	each.collection_kind = PickFilter.CollectionKind.EXPRESSION
	each.collection_value = "EditorInterface.get_selection().get_selected_nodes()"
	each.iterator_name = "node"
	outer.pick_filters.append(each)
	var inner: EventRow = EventRow.new()
	inner.actions.append(_undoable("inner", "node", "name", "\"x\""))
	outer.sub_events.append(inner)
	outer.actions.append(_undoable("outer", "node", "owner", "null"))
	nested.events.append(outer)
	var nested_text: String = str(EventSheetCompiler.echo(nested).get("output", ""))
	var nested_creates: int = nested_text.count("create_action(")
	var nested_first: int = nested_text.find("create_action(")
	var nested_loop: int = nested_text.find("for node in ")
	# A test sheet's start handler is the trigger it was written from.
	var tests: EventSheetResource = EventSheetStarterTemplates.build_starter(24)
	var test_path: String = SUPPORT.own_path("a_test_sheet.gd")
	EventSheetCompiler.compile(tests, test_path, true, true, true)
	var test_read: EventSheetResource = EventSheetGDScriptImporter.new().import_external(test_path)
	var start_events: int = 0
	for row: Variant in test_read.events:
		if row is EventRow and (row as EventRow).trigger_id == "OnTestStart":
			start_events += 1
	return SUPPORT.pins(P, [
		["one action is opened for the whole loop", creates, 1],
		["it is opened before the loop", create_at >= 0 and create_at < loop_at, true],
		["it is committed after the loop", commit_at > loop_at, true],
		["the saved tool reads back as its function, not a block of code", [function_rows, raw_functions], [1, 0]],
		["the loop keeps its filter as the loop's own", [loops, filtered], [1, 1]],
		["saving the reopened tool writes the same bytes", again == saved, true],
		["a bracket inside a sub-event is not moved out around the loop", [nested_creates, nested_first > nested_loop], [2, true]],
		["a test sheet's start handler reads as On Test Start", start_events, 1],
	])


static func _undoable(uid: String, target: String, property: String, value: String) -> ACEAction:
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = "SetPropertyUndoable"
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor("Core", "SetPropertyUndoable")
	if descriptor != null:
		action.codegen_template = descriptor.codegen_template.replace("{uid}", uid)
	action.params = {"target": target, "property": property, "value": value}
	return action

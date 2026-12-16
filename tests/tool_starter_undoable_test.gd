@tool
extends RefCounted

# The Editor plugin starter changes the selected nodes through the editor's undo history, and the
# Doctor's Tool edits reading sees the same change when it is written as plain code in a function.

const SUPPORT := preload("res://tests/support.gd")
const P := "tool_starter_undoable_test"
const OLD_BODY := "for node: Node in EditorInterface.get_selection().get_selected_nodes():\n\tif node is Node2D:\n\t\t(node as Node2D).position = (node as Node2D).position.snapped(Vector2(16.0, 16.0))"


static func run() -> bool:
	var starter: EventSheetResource = EventSheetStarterTemplates.build_starter(12)
	var output: String = str(EventSheetCompiler.echo(starter).get("output", ""))
	var plain: EventSheetResource = EventSheetResource.new()
	plain.host_class = "EditorPlugin"
	plain.tool_mode = true
	var snap: EventFunction = EventFunction.new()
	snap.function_name = "_run_tool"
	var body: RawCodeRow = RawCodeRow.new()
	body.code = OLD_BODY
	snap.events.append(body)
	plain.functions.append(snap)
	var found: Array[Dictionary] = EventSheetUndoableFindings.findings(plain, "snap.gd")
	return SUPPORT.pins(P, [
		["the starter sets the position through the undo history", output.contains("add_do_property("), true],
		["the starter commits one history step", output.contains("commit_action()"), true],
		["no braces of an unbaked uid reach the file", output.contains("{uid}"), false],
		["the starter earns no not-undoable finding", EventSheetUndoableFindings.findings(starter, "snap.gd").size(), 0],
		["the plain-code form of the same tool is seen", found.size(), 1],
		["it is a property edit", str(found[0].get("message", "")) == EventSheetUndoableFindings.not_undoable_message(EventForgeUndoableEdits.EDIT_PROPERTY), true],
	])

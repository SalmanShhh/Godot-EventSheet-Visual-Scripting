# EventSheets - the "What do you want to make?" window and the window the first press of Run now opens.
#
# The window offers the fifteen kinds of editor tool in three groups, one plain sentence each, and names
# the Godot class of the one selected. The first press of Run now or Enable plugin on a tool that was never
# saved asks a name: the file goes in res://tools/ for a chore and in a folder of its own under res://addons/
# for a plugin, the Command Palette tick writes the class name, and a name that is taken is said in words.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "first_press_and_tool_window_test"


static func run() -> bool:
	var ok: bool = true
	var dialog: EventSheetNewToolDialog = EventSheetNewToolDialog.new()
	var parent: Node = Node.new()
	dialog.init_dialog(parent)
	var shown: PackedInt32Array = PackedInt32Array()
	for id: Variant in dialog._choices.keys():
		shown.append(int(id))
	shown.sort()
	ok = SUPPORT.check(P, "the window shows all fifteen kinds", Array(shown), [10, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]) and ok
	ok = SUPPORT.check(P, "it opens on the one-click chore", dialog.selected_id(), 10) and ok
	ok = SUPPORT.check(P, "the chore names its Godot class and where it saves",
		EventSheetNewToolDialog.about_text(10), "Godot's EditorScript. Makes one sheet in res://tools/. Runs in the editor, never in the game.") and ok
	ok = SUPPORT.check(P, "the Inspector add-on names its class",
		EventSheetNewToolDialog.about_text(18).begins_with("Godot's EditorInspectorPlugin."), true) and ok
	var sentences: PackedStringArray = PackedStringArray()
	for shape: Dictionary in EventSheetStarterTemplates.EDITOR_TOOL_SHAPES:
		var id: int = int(shape["id"])
		if str(EventSheetStarterTemplates.EDITOR_TOOL_PLAIN.get(id, "")).is_empty() or str(EventSheetStarterTemplates.EDITOR_TOOL_WHERE.get(id, "")).is_empty():
			sentences.append(str(shape["label"]))
	ok = SUPPORT.check(P, "every kind has its plain sentence and its where", sentences, PackedStringArray()) and ok
	dialog._select(15)
	ok = SUPPORT.check(P, "a click selects a kind", dialog.selected_id(), 15) and ok
	ok = SUPPORT.check(P, "and the others let go", (dialog._choices[10] as EventSheetNewToolDialog.Choice).is_chosen(), false) and ok
	dialog.free_dialog()
	parent.free()
	var table: Dictionary = {
		"run|Count Nodes": "res://tools/count_nodes.gd",
		"run|  Snap  to--grid! ": "res://tools/snap_to_grid.gd",
		"plugin|Node Counter": "res://addons/node_counter/plugin.gd",
		"run|   ": "",
	}
	ok = SUPPORT.pin_table(P, table, func(key: Variant) -> String:
		var parts: PackedStringArray = str(key).split("|")
		return EventSheetFirstPressWindow.path_for(parts[0], parts[1])) and ok
	ok = SUPPORT.check(P, "the tick writes a class name from the words", EventSheetFirstPressWindow.class_for("Count Nodes"), "CountNodes") and ok
	ok = SUPPORT.check(P, "nothing typed is asked for", EventSheetFirstPressWindow.problem_with("run", "", false), "Give it a name first.") and ok
	ok = SUPPORT.check(P, "a free name is fine", EventSheetFirstPressWindow.problem_with("run", "A Surely Unused Tool Name", true), "") and ok
	ok = SUPPORT.check(P, "a class of Godot's is refused in words",
		EventSheetFirstPressWindow.problem_with("run", "Node", true), "Another class is already called Node.") and ok
	ok = SUPPORT.check(P, "unticked, the same name only has to be a free file",
		EventSheetFirstPressWindow.problem_with("run", "Node", false), "") and ok
	ok = SUPPORT.check(P, "a file already there is refused in words",
		EventSheetFirstPressWindow.problem_with("run", "reading_dump", false), "res://tools/reading_dump.gd is already in this project - pick another name.") and ok
	return ok

@tool
extends EditorPlugin

func _enter_tree() -> void:
	add_tool_menu_item("Snap Selection", _run_tool)

func _exit_tree() -> void:
	remove_tool_menu_item("Snap Selection")

# @ace_hidden
func _run_tool() -> void:
	for node in EditorInterface.get_selection().get_selected_nodes():
		if not ((node is Node2D)):
			continue
		EditorInterface.get_editor_undo_redo().create_action("Editor tool edit")
		var __node_snap: Node = node
		var __undo_snap := EditorInterface.get_editor_undo_redo()
		__undo_snap.add_do_property(__node_snap, &"position", (node as Node2D).position.snapped(Vector2(16.0, 16.0)))
		__undo_snap.add_undo_property(__node_snap, &"position", __node_snap.position)
		EditorInterface.get_editor_undo_redo().commit_action()

# [b]Snap Selection[/b] - adds Snap Selection to Project > Tools. It moves every selected 2D node onto a 16 pixel grid, one undo step each, and takes the menu item away again when the plugin is switched off.

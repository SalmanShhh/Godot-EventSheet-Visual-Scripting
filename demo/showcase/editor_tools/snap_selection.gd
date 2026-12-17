@tool
class_name SnapSelection
extends EditorScript
## [b]Snap Selection[/b] - moves every selected 2D node onto a 16 pixel grid, and one Ctrl+Z puts them all back. Select some nodes and press Run now.

func _run() -> void:
	EditorInterface.get_editor_undo_redo().create_action("On Editor Run")
	for node in EditorInterface.get_selection().get_selected_nodes():
		if not ((node is Node2D)):
			continue
		var __node_snap: Node = node
		var __undo_snap := EditorInterface.get_editor_undo_redo()
		__undo_snap.add_do_property(__node_snap, &"position", (node as Node2D).position.snapped(Vector2(16.0, 16.0)))
		__undo_snap.add_undo_property(__node_snap, &"position", __node_snap.position)
	EditorInterface.get_editor_undo_redo().commit_action()

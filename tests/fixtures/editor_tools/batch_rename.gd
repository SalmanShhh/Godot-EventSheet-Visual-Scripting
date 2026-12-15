@tool
class_name BatchRename
extends EditorScript

@export var prefix: String = "Crate"


func _run() -> void:
	var nodes: Array[Node] = EditorInterface.get_selection().get_selected_nodes()
	if nodes.is_empty():
		push_warning("Select some nodes first.")
		return
	var undo: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	undo.create_action("Rename %d nodes" % nodes.size())
	var index: int = 1
	for node: Node in nodes:
		undo.add_do_property(node, "name", "%s%02d" % [prefix, index])
		undo.add_undo_property(node, "name", node.name)
		index += 1
	undo.commit_action()
	print("Renamed %d nodes." % nodes.size())

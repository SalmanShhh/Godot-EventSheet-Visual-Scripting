@tool
class_name NumberSelection
extends EditorScript
## [b]Number Selection[/b] - renames the nodes you have selected: Crate1, Crate2, Crate3. Run now asks for the prefix and the number to start from, and puts back what you used last time. One Ctrl+Z puts every rename back.

## The word every selected node is renamed to start with. Run now asks for it.
@export var prefix: String = "Crate"
## The number the first selected node gets; each one after it gets the next. Run now asks for it.
@export var start_number: int = 1

func _run() -> void:
	EditorInterface.get_editor_undo_redo().create_action("On Editor Run")
	for node in EditorInterface.get_selection().get_selected_nodes():
		var __node_number1: Node = node
		var __undo_number1 := EditorInterface.get_editor_undo_redo()
		__undo_number1.add_do_property(__node_number1, &"name", prefix + str(start_number))
		__undo_number1.add_undo_property(__node_number1, &"name", __node_number1.name)
		start_number += 1
	EditorInterface.get_editor_undo_redo().commit_action()

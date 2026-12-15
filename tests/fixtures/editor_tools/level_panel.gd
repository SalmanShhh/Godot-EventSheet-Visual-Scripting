@tool
extends EditorPlugin

var panel: Control


func _enter_tree() -> void:
	panel = preload("res://addons/level_panel/panel.tscn").instantiate()
	panel.get_node("%BuildButton").pressed.connect(_build_level.bind(10))
	panel.get_node("%SizeSlider").value_changed.connect(_on_size_changed)
	add_control_to_bottom_panel(panel, "Level")
	make_bottom_panel_item_visible(panel)


func _exit_tree() -> void:
	remove_control_from_bottom_panel(panel)
	panel.queue_free()


func _on_size_changed(value: float) -> void:
	panel.get_node("%SizeLabel").text = "Size: %d" % int(value)


func _build_level(count: int) -> void:
	var root: Node = EditorInterface.get_edited_scene_root()
	if not root is Node2D:
		return
	var undo: EditorUndoRedoManager = get_undo_redo()
	undo.create_action("Build level", UndoRedo.MERGE_DISABLE, root)
	for x: int in range(count):
		var tile: Sprite2D = Sprite2D.new()
		tile.name = "Tile%d" % x
		tile.position = Vector2(x * 64, 0)
		undo.add_do_method(root, "add_child", tile, true)
		undo.add_do_property(tile, "owner", root)
		undo.add_do_reference(tile)
		undo.add_undo_method(root, "remove_child", tile)
	undo.commit_action()

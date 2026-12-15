@tool
extends EditorContextMenuPlugin


func _popup_menu(paths: PackedStringArray) -> void:
	if paths.is_empty():
		return
	add_context_menu_item("Center here", _on_center, preload("res://icon.svg"))
	var submenu: PopupMenu = PopupMenu.new()
	submenu.add_item("Red", 0)
	submenu.add_item("Blue", 1)
	submenu.id_pressed.connect(_on_colour_chosen)
	add_context_submenu_item("Tint", submenu)


func _on_center(nodes: Array) -> void:
	for node: Node in nodes:
		if node is CanvasItem:
			node.position = Vector2.ZERO


func _on_colour_chosen(id: int) -> void:
	match id:
		0:
			print("red")
		1:
			print("blue")

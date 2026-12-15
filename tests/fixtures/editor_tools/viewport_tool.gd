@tool
extends EditorPlugin

var target: Node2D
var dragging: bool = false


func _handles(object: Object) -> bool:
	return object is Node2D


func _edit(object: Object) -> void:
	target = object as Node2D
	update_overlays()


func _forward_canvas_draw_over_viewport(overlay: Control) -> void:
	if target == null or not target.is_inside_tree():
		return
	var at: Vector2 = target.get_viewport_transform() * target.global_position
	overlay.draw_circle(at, 12.0, Color(1, 0.5, 0, 0.6))
	overlay.draw_string(ThemeDB.fallback_font, at + Vector2(16, 0), target.name)


func _forward_canvas_gui_input(event: InputEvent) -> bool:
	if target == null:
		return false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		return dragging
	if event is InputEventMouseMotion and dragging:
		target.global_position += event.relative / target.get_viewport_transform().get_scale()
		update_overlays()
		return true
	return false


func _forward_3d_gui_input(viewport_camera: Camera3D, event: InputEvent) -> int:
	return EditorPlugin.AFTER_GUI_INPUT_PASS

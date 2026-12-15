@tool
extends EditorNode3DGizmoPlugin


func _init() -> void:
	create_material("main", Color(1, 0, 0))
	create_handle_material("handles")


func _has_gizmo(for_node_3d: Node3D) -> bool:
	return for_node_3d is Light3D


func _get_gizmo_name() -> String:
	return "Range"


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	gizmo.clear()
	var node: Node3D = gizmo.get_node_3d()
	var lines: PackedVector3Array = PackedVector3Array()
	lines.push_back(Vector3(0, 1, 0))
	lines.push_back(Vector3(0, node.scale.y, 0))
	var handles: PackedVector3Array = PackedVector3Array([Vector3(0, 1, 0)])
	gizmo.add_lines(lines, get_material("main", gizmo), false)
	gizmo.add_handles(handles, get_material("handles", gizmo), [])


func _get_handle_name(gizmo: EditorNode3DGizmo, handle_id: int, secondary: bool) -> String:
	return "Range"


func _set_handle(gizmo: EditorNode3DGizmo, handle_id: int, secondary: bool, camera: Camera3D, screen_pos: Vector2) -> void:
	var node: Node3D = gizmo.get_node_3d()
	var from: Vector3 = camera.project_ray_origin(screen_pos)
	var to: Vector3 = from + camera.project_ray_normal(screen_pos) * 100.0
	node.set("range", from.distance_to(to))

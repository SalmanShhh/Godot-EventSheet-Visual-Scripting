@tool
extends EditorScenePostImport


func _post_import(scene: Node) -> Object:
	iterate(scene)
	return scene


func iterate(node: Node) -> void:
	if node != null:
		if node is MeshInstance3D and node.name.ends_with("_col"):
			node.create_trimesh_collision()
		for child: Node in node.get_children():
			iterate(child)

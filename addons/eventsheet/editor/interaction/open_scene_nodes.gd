# Godot EventSheets - the nodes of a scene that is open in the editor, as they stand now.
#
# The mistake checks read scenes from their files. A node added, renamed or removed and not yet saved is only in
# the open scene, so for a scene that is open its nodes are read from there, in the words of the file reader.
# Loaded by path when a sheet is first judged.
@tool
extends RefCounted

## A test's stand-in for the roots of the scenes open in the editor.
static var roots_override: Array = []
## {scene path: what its open nodes were when a sheet was last judged against it, 0 when it was not open}.
static var _seen: Dictionary = {}


## `facts` (what the scene files say, see the mistake checks) with every open scene's tables made from its nodes
## as they stand. A scene that puts the script on no node any more drops out, as it would once saved.
static func over(script_path: String, facts: Dictionary) -> Dictionary:
	if not bool(facts.get("known", false)):
		return facts
	var scenes: Array[String] = []
	var tables: Array = []
	var read: Dictionary = {}
	for index: int in (facts["scenes"] as Array).size():
		var scene_path: String = facts["scenes"][index]
		var table: Dictionary = facts["tables"][index]
		var root: Node = root_of(scene_path)
		if not read.has(scene_path):
			_seen[scene_path] = _stamp(root)
		# An inherited scene's file lists only what it changes, and nothing is judged in it: its reading is kept.
		if root == null or bool(table.get("inherited", false)):
			scenes.append(scene_path)
			tables.append(table)
		elif not read.has(scene_path):
			var nodes: Array = nodes_of(root)
			var hosts: Array = nodes.filter(func(node: Dictionary) -> bool: return str(node["script_path"]) == script_path)
			for node: Dictionary in hosts.slice(0, 8):
				scenes.append(scene_path)
				tables.append(EventSheetMistakeFindings._table_of(nodes, str(node["path"])))
		read[scene_path] = true
	return {"known": not tables.is_empty(), "scenes": scenes, "tables": tables}


## True when a scene a sheet was judged against has had a node added, renamed, removed, retyped or given another
## script since, or was opened or closed with unsaved nodes. Asked again, the answer is no until the next change.
static func moved() -> bool:
	var changed: bool = false
	for scene_path: String in _seen:
		var now: int = _stamp(root_of(scene_path))
		if now != int(_seen[scene_path]):
			_seen[scene_path] = now
			changed = true
	return changed


## The root of `scene_path` when that scene is open in the editor, in front or in a tab behind, else null.
static func root_of(scene_path: String) -> Node:
	var roots: Array = roots_override
	if roots.is_empty() and Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var editor: Object = Engine.get_singleton("EditorInterface")
		# Godot 4.6 offers only the root of the scene in front.
		roots = editor.call("get_open_scene_roots") if editor.has_method("get_open_scene_roots") \
			else [editor.call("get_edited_scene_root")]
	for root: Variant in roots:
		if is_instance_valid(root) and (root as Node).scene_file_path == scene_path:
			return root as Node
	return null


## The nodes the scene file would list were it saved now: the root and every node it owns. A node inside an
## instanced scene is that scene's own.
static func nodes_of(root: Node) -> Array:
	var out: Array = []
	_read(root, root, out)
	return out


static func _read(root: Node, node: Node, out: Array) -> void:
	if node == root or node.owner == root:
		var instance_path: String = node.scene_file_path if node != root else ""
		var script: Script = node.get_script() as Script
		out.append({"path": str(root.get_path_to(node)), "name": str(node.name),
			"type": "" if not instance_path.is_empty() else node.get_class(), "instance_path": instance_path,
			"unique": node.unique_name_in_owner, "script_path": "" if script == null else script.resource_path})
	for child: Node in node.get_children():
		_read(root, child, out)


static func _stamp(root: Node) -> int:
	return 0 if root == null else nodes_of(root).hash()

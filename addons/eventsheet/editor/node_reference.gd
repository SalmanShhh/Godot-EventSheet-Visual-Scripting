# Godot EventSheets - a node, written the way the script's own node reaches it.
#
# `$Name` is read from the node that runs the script, so a path counted from the scene's root is wrong
# for every script below it. Everything that writes a node reference into a sheet asks here. A script on
# the root, and a sheet the open scene does not run, get "" back and keep the caller's own spelling.
#
# A file of its own, so the files the first open of a sheet compiles can reach it by path.
@tool
class_name EventSheetNodeReference
extends RefCounted

static var _bare_path_regex: RegEx = null


## The node of the open scene that runs this sheet's script, or null when none does.
static func script_node(scene_root: Node, sheet: EventSheetResource) -> Node:
	if scene_root == null or sheet == null:
		return null
	var script_path: String = sheet.external_source_path.strip_edges()
	return _node_running(scene_root, script_path) if not script_path.is_empty() else null


static func _node_running(node: Node, script_path: String) -> Node:
	var script: Script = node.get_script() as Script
	if script != null and script.resource_path == script_path:
		return node
	for child: Node in node.get_children():
		var found: Node = _node_running(child, script_path)
		if found != null:
			return found
	return null


## The reference a row of this sheet writes for `node`: `self`, `%Name` for a scene-unique node, else
## `$Path` counted from the script's own node (`$"../Coin"`). "" when the script is on the scene root.
static func reference_from_script(scene_root: Node, sheet: EventSheetResource, node: Node) -> String:
	var host: Node = script_node(scene_root, sheet)
	if host == null or host == scene_root or node == null:
		return ""
	if node == host:
		return "self"
	if node.unique_name_in_owner and node.owner == scene_root and host.owner == scene_root:
		return EventSheetSceneUniqueNames.SIGIL + str(node.name)
	return dollar(str(host.get_path_to(node)))


## `dollar()` for a path counted from the scene root, kept as it is when the script is on the root.
static func reference_to_path(scene_root: Node, sheet: EventSheetResource, root_path: String) -> String:
	if scene_root == null or root_path.is_empty():
		return ""
	return reference_from_script(scene_root, sheet, scene_root.get_node_or_null(NodePath(root_path)))


## Every node of the scene as a row of this sheet writes it, `%Name` for the scene-unique ones first, the
## script's own node left out (that is `self`). Empty when the script is on the scene root.
static func references_from_script(scene_root: Node, sheet: EventSheetResource, limit: int = 200) -> PackedStringArray:
	var unique: PackedStringArray = PackedStringArray()
	var paths: PackedStringArray = PackedStringArray()
	var host: Node = script_node(scene_root, sheet)
	if host == null or host == scene_root:
		return paths
	var nodes: Array[Node] = [scene_root]
	for path: String in EventSheetSceneUniqueNames.scene_node_paths(scene_root, limit):
		nodes.append(scene_root.get_node(NodePath(path)))
	for node: Node in nodes:
		if node == host:
			continue
		var reference: String = reference_from_script(scene_root, sheet, node)
		if reference.begins_with(EventSheetSceneUniqueNames.SIGIL):
			unique.append(reference)
		else:
			paths.append(reference)
	unique.append_array(paths)
	return unique


## The path from one node to another when both are only known as paths from the scene root ("." is the
## root): what a scene read from disk can answer.
static func path_between(from_path: String, to_path: String) -> String:
	var from: PackedStringArray = PackedStringArray() if from_path == "." else from_path.split("/")
	var to: PackedStringArray = PackedStringArray() if to_path == "." else to_path.split("/")
	var shared: int = 0
	while shared < from.size() and shared < to.size() and from[shared] == to[shared]:
		shared += 1
	var steps: PackedStringArray = PackedStringArray()
	for _index: int in range(shared, from.size()):
		steps.append("..")
	for index: int in range(shared, to.size()):
		steps.append(to[index])
	return "." if steps.is_empty() else "/".join(steps)


## A node path spelled after `$`: bare when GDScript can read it bare, quoted otherwise.
static func dollar(path: String) -> String:
	if _bare_path_regex == null:
		_bare_path_regex = RegEx.create_from_string("^[A-Za-z_][A-Za-z0-9_]*(/[A-Za-z_][A-Za-z0-9_]*)*$")
	return "$" + path if _bare_path_regex.search(path) != null else "$\"%s\"" % path.c_escape()


## How the sheet's own node reaches the node an object label names, for the rows a dropped object is
## offered: {"reference": `$"../Coin"`, "source": `../Coin`} (a unique one by its %Name in both). {} when
## the script is on the scene root or no scene is open.
static func offered(sheet: EventSheetResource, object_label: String) -> Dictionary:
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return {}
	var scene_root: Node = EditorInterface.get_edited_scene_root()
	var entry: Dictionary = load("res://addons/eventsheet/editor/dock/object_lookup.gd").find_entry(sheet, object_label)
	var node: Node = load("res://addons/eventsheet/editor/dock/scene_node_offers.gd").find_node(
		scene_root, object_label, str(entry.get("path", "")))
	var reference: String = reference_from_script(scene_root, sheet, node)
	if reference.is_empty():
		return {}
	var source: String = reference if reference.begins_with(EventSheetSceneUniqueNames.SIGIL) \
		else str(script_node(scene_root, sheet).get_path_to(node))
	return {"reference": reference, "source": "" if reference == "self" else source}

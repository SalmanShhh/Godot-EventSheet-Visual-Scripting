# Godot EventSheets - a node, written the way the script's own node reaches it, and read back from there.
#
# `$Name` is read from the node that runs the script, so a path counted from the scene's root is wrong
# for every script below it. Everything that writes a node reference into a sheet, and everything that
# resolves a written one back to its node, asks here. A script on the root, and a sheet the open scene
# does not run, get "" back from the writers and keep the caller's own spelling.
#
# A file of its own, so the files the first open of a sheet compiles can reach it by path.
@tool
class_name EventSheetNodeReference
extends RefCounted

const OUTPUT_PATH_HELPER: String = "res://addons/eventsheet/editor/dock/runtime_error_locator.gd"

static var _bare_path_regex: RegEx = null
static var _plain_path_regex: RegEx = null
## Searches of a scene for the node that runs a sheet: a test holds a list of every node to one of them.
static var host_searches: int = 0


## The script a scene's node wears to run this sheet: the file the sheet was opened from, or for a
## sheet saved as a resource the script it compiles to. "" for a sheet with neither.
static func script_path_of(sheet: EventSheetResource) -> String:
	if sheet == null:
		return ""
	var written: String = sheet.external_source_path.strip_edges()
	if written.is_empty() and not sheet.resource_path.is_empty():
		written = str(load(OUTPUT_PATH_HELPER).output_path_of(sheet))
	return written


## The node of the open scene that runs this sheet's script, or a script that extends it. Null when none does.
static func script_node(scene_root: Node, sheet: EventSheetResource) -> Node:
	if scene_root == null:
		return null
	var script_path: String = script_path_of(sheet)
	if script_path.is_empty():
		return null
	host_searches += 1
	var extending: Array[Node] = []
	var exact: Node = _node_running(scene_root, script_path, extending)
	return exact if exact != null or extending.is_empty() else extending[0]


## The first node wearing the script itself. The first one met on the way that only extends it is left in
## `extending`, for a scene where no node wears the script itself.
static func _node_running(node: Node, script_path: String, extending: Array[Node]) -> Node:
	var script: Script = node.get_script() as Script
	while script != null:
		if script.resource_path == script_path:
			if script == node.get_script():
				return node
			if extending.is_empty():
				extending.append(node)
		script = script.get_base_script()
	for child: Node in node.get_children():
		var found: Node = _node_running(child, script_path, extending)
		if found != null:
			return found
	return null


## The node a row's references are counted from: the one that runs the sheet, else the scene root.
static func host_node(scene_root: Node, sheet: EventSheetResource) -> Node:
	var host: Node = script_node(scene_root, sheet)
	return host if host != null else scene_root


## `%Name`, quoted when GDScript cannot read the name bare.
static func percent(node_name: String) -> String:
	var sigil: String = EventSheetSceneUniqueNames.SIGIL
	return sigil + node_name if node_name.is_valid_unicode_identifier() else "%s\"%s\"" % [sigil, node_name.c_escape()]


## True when `%Name` written on `host` reaches this very node: Godot looks in the names the host owns
## before the names of its owner, so a unique mark alone does not say which node answers.
static func reaches_by_name(host: Node, node: Node) -> bool:
	return node.unique_name_in_owner \
		and host.get_node_or_null(NodePath(EventSheetSceneUniqueNames.SIGIL + str(node.name))) == node


## One node spelled from a path counted from the script's own node ("." is that node).
static func spell(relative: String, node_name: String, by_name: bool) -> String:
	if relative == ".":
		return "self"
	return percent(node_name) if by_name else dollar(relative)


## The reference a row of this sheet writes for `node`: `self`, `%Name` where that reaches it, else
## `$Path` counted from the script's own node (`$"../Coin"`). "" when the script is on the scene root.
static func reference_from_script(scene_root: Node, sheet: EventSheetResource, node: Node) -> String:
	return reference_from_host(scene_root, script_node(scene_root, sheet), node)


## The same with `script_node()` already asked, for a caller that writes many nodes of one scene.
static func reference_from_host(scene_root: Node, host: Node, node: Node) -> String:
	if host == null or host == scene_root or node == null:
		return ""
	return spell(str(host.get_path_to(node)), str(node.name), node != host and reaches_by_name(host, node))


## The same when both nodes are only known from the scene file: "" when the script is on the scene root.
static func written_between(own_path: String, node_path: String, node_name: String, unique: bool) -> String:
	if own_path == "." or own_path.is_empty():
		return ""
	return spell(path_between(own_path, node_path), node_name, unique and node_path != own_path)


## A trigger's source (the path its signal is connected through, `%Name`, or "" for the sheet's own node)
## written as a reference: `$Path`, `%Name`, else "".
static func of_source(source: String) -> String:
	var path: String = source.strip_edges()
	if path.is_empty() or path == "." or path.begins_with("@") or path.contains(":"):
		return ""
	var sigil: String = EventSheetSceneUniqueNames.SIGIL
	if path.begins_with(sigil) and not path.contains("/"):
		return percent(path.trim_prefix(sigil))
	return dollar(path)


## The node path a written reference holds: "." for `self`, `%Name` for a unique one, the path of
## `$Path`, `$"Quoted Path"` or `get_node("Path")`. "" for anything that is not one node reference.
static func path_of(written: String) -> String:
	var text: String = written.strip_edges()
	if text == "self":
		return "."
	var mark: String = ""
	if text.begins_with("get_node(") and text.ends_with(")"):
		text = text.substr(9, text.length() - 10).strip_edges()
		if not (text.begins_with("\"") or text.begins_with("'")):
			return ""
	elif text.begins_with("$") or text.begins_with(EventSheetSceneUniqueNames.SIGIL):
		mark = "" if text.begins_with("$") else EventSheetSceneUniqueNames.SIGIL
		text = text.substr(1)
	else:
		return ""
	if text.length() >= 2 and (text[0] == "\"" or text[0] == "'") and text.ends_with(text[0]):
		var inner: String = text.substr(1, text.length() - 2)
		return "" if inner.is_empty() or inner.contains(text[0]) else mark + inner.c_unescape()
	if _plain_path_regex == null:
		_plain_path_regex = RegEx.create_from_string("^%?[\\p{L}_][\\p{L}\\p{N}_]*(/%?[\\p{L}_][\\p{L}\\p{N}_]*)*$")
	return mark + text if _plain_path_regex.search(text) != null else ""


## The node a written reference names in the open scene, read from the script's own node as the game
## reads it. Null for text that is no reference and for a node the scene does not hold.
static func node_of(scene_root: Node, sheet: EventSheetResource, written: String) -> Node:
	var path: String = path_of(written)
	if scene_root == null or path.is_empty():
		return null
	return host_node(scene_root, sheet).get_node_or_null(NodePath(path))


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
		var reference: String = reference_from_host(scene_root, host, node)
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


## The other way round: the path from the scene root of the node `relative` reaches from `own_path`.
## "" when it climbs above the root, or is a unique name, which a path cannot answer.
static func root_path_between(own_path: String, relative: String) -> String:
	if relative.is_empty() or relative.begins_with("/") or relative.contains(EventSheetSceneUniqueNames.SIGIL):
		return ""
	var steps: PackedStringArray = PackedStringArray() if own_path == "." or own_path.is_empty() else own_path.split("/")
	for step: String in relative.split("/", false):
		if step == "..":
			if steps.is_empty():
				return ""
			steps.remove_at(steps.size() - 1)
		elif step != ".":
			steps.append(step)
	return "." if steps.is_empty() else "/".join(steps)


## A node path spelled after `$`: bare when GDScript can read it bare, quoted otherwise.
static func dollar(path: String) -> String:
	if _bare_path_regex == null:
		_bare_path_regex = RegEx.create_from_string("^[A-Za-z_][A-Za-z0-9_]*(/[A-Za-z_][A-Za-z0-9_]*)*$")
	return "$" + path if _bare_path_regex.search(path) != null else "$\"%s\"" % path.c_escape()


## How the sheet's own node reaches the node an object label names, for the rows a dropped object is
## offered: {"reference": `$"../Coin"`, "source": `../Coin`} (a unique one by its %Name in both, the
## source bare because it is written inside `get_node("...")`; "" is the sheet's own node). {} when no
## scene is open, and when the script is on the scene root and the node is its direct child, whose
## label already is its path.
static func offered(sheet: EventSheetResource, object_label: String) -> Dictionary:
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return {}
	var scene_root: Node = EditorInterface.get_edited_scene_root()
	var entry: Dictionary = load("res://addons/eventsheet/editor/dock/object_lookup.gd").find_entry(sheet, object_label)
	var node: Node = load("res://addons/eventsheet/editor/dock/scene_node_offers.gd").find_node(
		scene_root, object_label, str(entry.get("path", "")), sheet)
	return offered_node(scene_root, sheet, node)


## `offered()` for a node already found in `scene_root`.
static func offered_node(scene_root: Node, sheet: EventSheetResource, node: Node) -> Dictionary:
	var host: Node = script_node(scene_root, sheet)
	var reference: String = reference_from_host(scene_root, host, node)
	if reference.is_empty():
		if host == null or host != scene_root or node == null or node == host or node.get_parent() == host:
			return {}
		reference = spell(str(host.get_path_to(node)), str(node.name), reaches_by_name(host, node))
	var source: String = ""
	if reference.begins_with(EventSheetSceneUniqueNames.SIGIL):
		source = EventSheetSceneUniqueNames.SIGIL + str(node.name)
	elif reference != "self":
		source = str(host.get_path_to(node))
	return {"reference": reference, "source": source}

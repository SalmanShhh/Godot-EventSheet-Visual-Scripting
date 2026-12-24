# Godot EventSheets - the nodes of the scene a sheet runs in, as the add window lists them.
#
# One place answers which scene and which nodes: the open one when a node of it runs the sheet's script,
# else the only saved scene that does, else the one the reader chooses. Nodes are listed as Godot's Scene
# dock lists them (a placed scene is one node unless its children are opened up), and every entry says
# how the sheet's own node reaches it. The scene is only read.
@tool
extends RefCounted

const NODE_REFERENCE := preload("res://addons/eventsheet/editor/node_reference.gd")

## The open scene runs the script, or one other scene does.
const STATE_OK := "ok"
## Several saved scenes run the script and the open one does not.
const STATE_CHOOSE := "choose"
## No node of any scene runs the script.
const STATE_NOT_ON_A_NODE := "not_on_a_node"
## The sheet is not a node's script in the ordinary way: a resource, a behaviour, a global, an editor plugin.
const STATE_NOT_A_NODE_SHEET := "none"

## The scene the reader chose for a script that several scenes run, by script path, for this session.
static var _chosen: Dictionary = {}


static func choose(script_path: String, scene_path: String) -> void:
	_chosen[script_path] = scene_path


## True when nodes of a scene run this sheet: its host is a Node, and it is neither a behaviour, a global
## nor part of the editor.
static func is_node_sheet(sheet: EventSheetResource) -> bool:
	if sheet == null or sheet.behavior_mode or sheet.autoload_mode:
		return false
	var host_class: String = sheet.host_class.strip_edges()
	if not ClassDB.class_exists(host_class):
		return true
	return ClassDB.is_parent_class(host_class, "Node") and not ClassDB.is_parent_class(host_class, "EditorPlugin")


## {"state", "script_path", "title", "scene_path", "host_path", "narrowed", "entries", "choices"} for a sheet.
## `edited_root` is the scene open in the editor (may be null), `preferred` the node selected in it.
## "narrowed" is true when only the nodes of a scene placed inside the open one are listed.
static func outline(sheet: EventSheetResource, edited_root: Node, preferred: Node = null) -> Dictionary:
	var answer: Dictionary = {"state": STATE_NOT_A_NODE_SHEET, "script_path": "", "title": "", "scene_path": "",
		"narrowed": false, "entries": [], "choices": PackedStringArray()}
	if not is_node_sheet(sheet):
		return answer
	var script_path: String = NODE_REFERENCE.script_path_of(sheet)
	answer["script_path"] = script_path
	answer["state"] = STATE_NOT_ON_A_NODE
	if script_path.is_empty():
		return answer
	var host: Node = null
	if edited_root != null:
		if preferred != null and _runs(preferred, script_path) \
				and (preferred == edited_root or edited_root.is_ancestor_of(preferred)):
			host = preferred
		else:
			host = NODE_REFERENCE.script_node(edited_root, sheet)
	if host != null:
		var home: Node = _home_of(edited_root, host, script_path)
		_fill(answer, home, host, edited_root.scene_file_path if home == edited_root else home.scene_file_path)
		answer["narrowed"] = home != edited_root
		return answer
	var scenes: PackedStringArray = EventSheetSceneReplication.scenes_using(script_path)
	if scenes.is_empty():
		return answer
	var scene_path: String = scenes[0]
	if scenes.size() > 1:
		scene_path = str(_chosen.get(script_path, ""))
		if not scenes.has(scene_path):
			answer["state"] = STATE_CHOOSE
			answer["choices"] = scenes
			return answer
	var packed: PackedScene = load(scene_path) as PackedScene
	var saved_root: Node = packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) if packed != null else null
	if saved_root == null:
		return answer
	host = NODE_REFERENCE.script_node(saved_root, sheet)
	if host != null:
		_fill(answer, saved_root, host, scene_path)
	saved_root.free()
	return answer


## True when the node's script is this one, or extends it.
static func _runs(node: Node, script_path: String) -> bool:
	var script: Script = node.get_script() as Script
	while script != null:
		if script.resource_path == script_path:
			return true
		script = script.get_base_script()
	return false


## The root of the scene the script really belongs to: the open one, or the scene placed in it that the
## node comes from, whose nodes are then the only ones it can count on.
static func _home_of(edited_root: Node, host: Node, script_path: String) -> Node:
	if host == edited_root:
		return edited_root
	if host.owner != null and host.owner != edited_root:
		return host.owner
	if not host.scene_file_path.is_empty():
		for entry: Variant in EventSheetSceneConnections.nodes_of_scene(host.scene_file_path):
			var node: Dictionary = entry
			if str(node.get("path", "")) == "." and str(node.get("script_path", "")) == script_path:
				return host
	return edited_root


## Lists `home` and what the Scene dock would show under it, in its order. One walk that keeps only what
## listing a node needs: how the sheet reaches it is worked out for the nodes that are asked about.
static func _fill(answer: Dictionary, home: Node, host: Node, scene_path: String) -> void:
	answer["state"] = STATE_OK
	answer["scene_path"] = scene_path
	answer["host_path"] = "." if host == home else str(home.get_path_to(host))
	answer["title"] = scene_path.get_file() if not scene_path.is_empty() else str(home.name)
	var entries: Array = []
	# The class word of each script, asked once however many nodes wear it.
	var class_words: Dictionary = {}
	var pending: Array = [[home, 0, "."]]
	while not pending.is_empty():
		var next: Array = pending.pop_back()
		var node: Node = next[0]
		var depth: int = next[1]
		var path: String = next[2]
		var shown: bool = node == home or node == host or node.owner == home \
			or (node.owner != null and home.is_editable_instance(node.owner))
		if shown:
			entries.append(_entry(home, host, node, depth, path, class_words))
		var under: String = "" if path == "." else path + "/"
		for index: int in range(node.get_child_count() - 1, -1, -1):
			var child: Node = node.get_child(index)
			pending.append([child, depth + 1 if shown else depth, under + str(child.name)])
	answer["entries"] = entries


static func _entry(home: Node, host: Node, node: Node, depth: int, path: String, class_words: Dictionary) -> Dictionary:
	var engine_class: String = node.get_class()
	var class_word: String = engine_class
	var script_path: String = ""
	var script_icon: String = ""
	var script: Script = node.get_script() as Script
	if script != null:
		script_path = script.resource_path
		if not class_words.has(script):
			class_words[script] = [str(script.get_global_name()), _icon_of(script_path)]
		var words: Array = class_words[script]
		class_word = words[0] if not str(words[0]).is_empty() else class_word
		script_icon = words[1]
	var unique: bool = node.unique_name_in_owner
	return {
		"path": path,
		"depth": depth,
		"name": str(node.name),
		"class": class_word,
		"engine_class": engine_class,
		"script_path": script_path,
		"icon_path": script_icon,
		"unique": unique,
		"by_name": unique and node != host and NODE_REFERENCE.reaches_by_name(host, node),
		"folded": depth > 0 and node.is_displayed_folded(),
		"is_host": node == host,
	}


## Adds how the sheet's own node reaches this one: "reference" as a row writes it, and "source", the path
## a signal of it is connected through.
static func reached(entry: Dictionary, host_path: String) -> Dictionary:
	if entry.has("reference"):
		return entry
	var relative: String = "." if bool(entry["is_host"]) \
		else NODE_REFERENCE.path_between(host_path, str(entry["path"]))
	var by_name: bool = bool(entry["by_name"])
	var source: String = ""
	if by_name:
		source = EventSheetSceneUniqueNames.SIGIL + str(entry["name"])
	elif relative != ".":
		source = relative
	entry["reference"] = NODE_REFERENCE.spell(relative, str(entry["name"]), by_name)
	entry["source"] = source
	return entry


## The `@icon` a script of the project declares, or "".
static func _icon_of(script_path: String) -> String:
	for info: Dictionary in ProjectSettings.get_global_class_list():
		if str(info.get("path", "")) == script_path:
			return str(info.get("icon", ""))
	return ""

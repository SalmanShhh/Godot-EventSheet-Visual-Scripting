# Godot EventSheets - the name a row gives a node its code reaches by path.
#
# `$UI/Panel/Score` is the node Score, and the scene that runs the script says so, along with its class and
# whether another node the sheet mentions shares the name. This reads that once for a sheet, from the scene
# files. The open scene is asked one thing only: whether it holds a node the files do not have yet.
#
# Three answers for a written reference. KNOWN: every node running the script reaches a node, and the row uses
# its name (as much of its path as tells it apart, when two mentioned nodes share one). MISSING: every scene
# could be read and none has such a node (nor does the open one), so the row keeps the text exactly as written.
# UNKNOWN (no scene, the hosts disagree, the path goes into a placed scene or above the scene, the node is not
# saved yet): the row reads as it always did.
#
# A file of its own, reached by path, so the first open of a sheet does not compile it.
@tool
extends RefCounted

const PATHS_PATH := "res://addons/eventsheet/editor/node_reference.gd"
const CHILDREN_PATH := "res://addons/eventforge/importer/scene_child_connections.gd"

## A test's stand-in for the scene open in the editor.
static var open_scene_override: Node = null


## {"known": {reference: name}, "missing": {reference: as written}, "classes": {name: class},
## "written": {name: the whole path, for a node not written by its name alone}, "scenes": {scene path: what
## its file was when read}} for one sheet, empty dictionaries when nothing is known. A reference is keyed by
## its path, `%Name` with the mark.
static func read(sheet: EventSheetResource) -> Dictionary:
	var answer: Dictionary = {"known": {}, "missing": {}, "classes": {}, "written": {}, "scenes": {}}
	if sheet == null or not sheet.external_source_path.begins_with("res://"):
		return answer
	answer["scenes"] = _scene_files(sheet.external_source_path)
	# A scene saved a moment ago is parsed again, not taken from before the save.
	for scene_path: String in answer["scenes"]:
		EventForgeFileStamp.forget(scene_path)
	var hosts: Array = _hosts(sheet.external_source_path)
	if hosts.is_empty():
		return answer
	var targets: Dictionary = {}
	var open_host: Array = []
	var seen: Dictionary = {}
	for token: String in _mentioned(sheet):
		var reference: String = key_of(token)
		if reference.is_empty() or targets.has(reference):
			continue
		var found: Dictionary = _resolve(hosts, reference, seen)
		if found.is_empty():
			continue
		if found.has("missing"):
			if not _open_scene_holds(sheet, reference, open_host):
				answer["missing"][reference] = token
		else:
			targets[reference] = found
	var by_name: Dictionary = {}
	for reference: String in targets:
		var target: Dictionary = targets[reference]
		var paths: Array = by_name.get_or_add(target["name"], [])
		if not paths.has(target["path"]):
			paths.append(target["path"])
	var children: GDScript = load(CHILDREN_PATH)
	for reference: String in targets:
		var target: Dictionary = targets[reference]
		var shown: String = _telling_apart(str(target["path"]), str(target["name"]), by_name[target["name"]])
		answer["known"][reference] = shown
		answer["classes"][shown] = children.class_of(target["by_path"], str(target["path"]), 0)
		var whole: String = reference.trim_prefix(EventSheetSceneUniqueNames.SIGIL)
		if whole.contains("/") and whole != shown:
			answer["written"][shown] = reference
	return answer


## True when a scene that runs the sheet's script has been saved or changed on disk since `answer` was read,
## or another scene has started or stopped running it.
static func stale(sheet: EventSheetResource, answer: Dictionary) -> bool:
	if sheet == null or not answer.has("scenes") or not sheet.external_source_path.begins_with("res://"):
		return false
	# A project whose scenes are not read yet is not read here, on the main thread: the dock hears when it is.
	EventSheetSceneConnections.set_withhold_answers(true)
	var files: Dictionary = _scene_files(sheet.external_source_path)
	EventSheetSceneConnections.set_withhold_answers(false)
	return files != answer["scenes"]


static func _scene_files(script_path: String) -> Dictionary:
	var files: Dictionary = {}
	for scene_path: String in EventSheetSceneConnections.scenes_using_script(script_path):
		files[scene_path] = "%d|%d" % [FileAccess.get_modified_time(scene_path), FileAccess.get_size(scene_path)]
	return files


## True when the scene open in the editor holds the node: one added and not saved yet is not missing.
## `open_host` keeps the node that runs the sheet there, found once for one reading.
static func _open_scene_holds(sheet: EventSheetResource, reference: String, open_host: Array) -> bool:
	if open_host.is_empty():
		var root: Node = open_scene_override
		if root == null and Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
			root = Engine.get_singleton("EditorInterface").call("get_edited_scene_root") as Node
		open_host.append(null if root == null else (load(PATHS_PATH) as GDScript).script_node(root, sheet))
	var host: Node = open_host[0]
	return host != null and host.get_node_or_null(NodePath(reference)) != null


## The path a written reference holds, `%Name` keeping its mark: `$"../Coin"` is `../Coin`. "" for none.
static func key_of(token: String) -> String:
	var sigil: String = token.left(1)
	if sigil != "$" and sigil != EventSheetSceneUniqueNames.SIGIL:
		return ""
	var path: String = token.substr(1).strip_edges().trim_prefix("\"").trim_suffix("\"")
	return path if sigil == "$" else sigil + path


## Every node of the project's scenes that runs the script: [{path, by_path, scene}].
static func _hosts(script_path: String) -> Array:
	var hosts: Array = []
	for scene_path: String in EventSheetSceneConnections.scenes_using_script(script_path):
		var by_path: Dictionary = {}
		for entry: Variant in EventSheetSceneConnections.nodes_of_scene(scene_path):
			by_path[str((entry as Dictionary).get("path", ""))] = entry
		for path: String in by_path:
			if str((by_path[path] as Dictionary).get("script_path", "")) == script_path:
				hosts.append({"path": path, "by_path": by_path, "scene": scene_path})
	return hosts


## The references the sheet makes: the ones its file holds, and the ones its rows do, saved or not. Read
## outside strings and comments, so a `%s` of a format is no node.
static func _mentioned(sheet: EventSheetResource) -> PackedStringArray:
	var file: String = FileAccess.get_file_as_string(sheet.external_source_path)
	var found: PackedStringArray = EventSheetRefactor.node_reference_tokens(file)
	var rows: Array = sheet.events.duplicate()
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction:
			rows.append_array((function_entry as EventFunction).events)
	var paths: GDScript = load(PATHS_PATH)
	_row_references(rows, found)
	# `get_node("A/B")` reads as `$A/B`. Only the script's own: another node's `get_node` starts elsewhere.
	var lines: RegEx = RegEx.create_from_string("(?<![\\w.])get_node(?:_or_null)?\\(\"([^\"%][^\"]*)\"\\)")
	for hit: RegExMatch in lines.search_all(file):
		found.append(paths.dollar(hit.get_string(1)))
	for entry: Variant in sheet.events:
		if entry is EventRow:
			var source: String = (entry as EventRow).trigger_source_path
			if not source.is_empty() and not source.contains(":") and not source.begins_with("@"):
				found.append(source if source.begins_with(EventSheetSceneUniqueNames.SIGIL) else paths.dollar(source))
	return found


static func _row_references(rows: Array, into: PackedStringArray) -> void:
	for row: Variant in rows:
		if row is RawCodeRow:
			into.append_array(EventSheetRefactor.node_reference_tokens((row as RawCodeRow).code))
		elif row is EventGroup:
			_row_references((row as EventGroup).child_rows(), into)
		elif row is EventRow:
			var event: EventRow = row
			into.append_array(EventSheetRefactor.node_reference_tokens(event.with_node_target))
			for ace: Variant in event.conditions + event.actions:
				if ace is RawCodeRow:
					into.append_array(EventSheetRefactor.node_reference_tokens((ace as RawCodeRow).code))
				elif ace is Resource and ace.get("params") is Dictionary:
					for value: Variant in (ace.get("params") as Dictionary).values():
						if value is String:
							into.append_array(EventSheetRefactor.node_reference_tokens(value))
			_row_references(event.sub_events, into)


## {name, path, by_path} when every host reaches a node of one name and class, {"missing": true} when every
## host's scene is readable and holds none, else {}. `seen` keeps what was reached: a `%Name` reaches the same
## node from every host of a scene, and a path that starts by going up reaches the same one from every host
## with one parent, so a level of a thousand bricks is not walked a thousand times.
static func _resolve(hosts: Array, reference: String, seen: Dictionary) -> Dictionary:
	var found: Dictionary = {}
	var missing: int = 0
	var unique: bool = reference.begins_with(EventSheetSceneUniqueNames.SIGIL) and not reference.contains("/")
	var climbs: bool = reference == ".." or reference.begins_with("../")
	for host: Dictionary in hosts:
		var by_path: Dictionary = host["by_path"]
		var from: String = str(host["path"])
		if unique:
			from = ""
		elif climbs:
			from = "^" + (from.get_base_dir() if from != "." else from)
		var key: String = "%s|%s|%s" % [host["scene"], from, reference]
		if not seen.has(key):
			seen[key] = _reached(by_path, str(host["path"]), reference)
		var reached: String = seen[key]
		if reached == "?":
			return {}
		if reached.is_empty():
			missing += 1
			continue
		var node: Dictionary = by_path[reached]
		var here: Dictionary = {"name": str(node.get("name", "")), "path": reached, "by_path": by_path,
			"type": str(node.get("type", ""))}
		if found.is_empty():
			found = here
		elif found["name"] != here["name"] or found["type"] != here["type"]:
			return {}
	if missing == hosts.size():
		return {"missing": true}
	return found if missing == 0 else {}


## The scene path the reference reaches from one host: "" when the scene holds no such node, "?" when the
## scene file cannot say.
static func _reached(by_path: Dictionary, host_path: String, reference: String) -> String:
	var unique: bool = reference.begins_with(EventSheetSceneUniqueNames.SIGIL)
	var wanted: String = reference.substr(1) if unique else reference
	if unique and not wanted.contains("/"):
		var placed: bool = false
		for path: String in by_path:
			var node: Dictionary = by_path[path]
			if bool(node.get("unique", false)) and str(node.get("name", "")) == wanted:
				return path
			placed = placed or not str(node.get("instance_path", "")).is_empty()
		return "?" if placed else ""
	var paths: GDScript = load(PATHS_PATH)
	var reached: String = paths.root_path_between(host_path, wanted)
	if reached.is_empty():
		return "?"
	if by_path.has(reached):
		return reached
	# A node inside a placed scene is written in that scene's file, not this one.
	var walked: String = ""
	for step: String in reached.split("/"):
		walked = step if walked.is_empty() else walked + "/" + step
		if by_path.has(walked) and not str((by_path[walked] as Dictionary).get("instance_path", "")).is_empty():
			return "?"
	return "?" if not str((by_path.get(".", {}) as Dictionary).get("instance_path", "")).is_empty() else ""


## The node's name, or as much of the end of its path as no other mentioned node of that name ends in.
static func _telling_apart(path: String, node_name: String, paths: Array) -> String:
	if paths.size() < 2 or path == ".":
		return node_name
	var steps: PackedStringArray = path.split("/")
	for count: int in range(2, steps.size() + 1):
		var suffix: String = "/".join(steps.slice(steps.size() - count))
		var alone: bool = true
		for other: String in paths:
			if other != path and ("/" + other).ends_with("/" + suffix):
				alone = false
		if alone:
			return suffix
	return path

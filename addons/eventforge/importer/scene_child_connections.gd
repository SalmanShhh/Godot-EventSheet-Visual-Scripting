# EventForge - signals wired in a scene to a script that sits below the scene's first node.
#
# The root reader (EventSheetSceneConnections) answers for a script on a scene's first node. Most games put
# the script on the player, a door or a button further down, and the Signals dock wires to it there just the
# same. This answers for those, under a stricter rule: a row may only name the node that raised the signal
# when every scene that wears the script says the same thing, and exactly one node raises it. Anything else
# is left to read as the function it is.
#
# A file of its own, reached by path, so the first open of a sheet does not compile it.
@tool
extends RefCounted

const PATHS_PATH := "res://addons/eventsheet/editor/node_reference.gd"
## How far an instanced node's class is followed into the scenes it is made of.
const INSTANCE_DEPTH: int = 8


## {handler: {handler, signal, source, source_class, line, scene, scene_path, child}} for a script that no
## scene wears on its first node. `source` is the path from the script's own node, spelled as the picker
## spells a trigger's (`../Coin`, `%Coin`, "" for the node itself).
static func read(script_path: String) -> Dictionary:
	var hosts: int = 0
	# handler -> {"said": "signal|source", "hosts": how many say it, "entry": the answer}, or {} once refused.
	var heard: Dictionary = {}
	for scene_path: String in EventSheetSceneConnections.scenes_using_script(script_path):
		var nodes: Array = EventSheetSceneConnections.nodes_of_scene(scene_path)
		var connections: Dictionary = {}
		var by_path: Dictionary = {}
		for entry: Variant in nodes:
			by_path[str((entry as Dictionary).get("path", ""))] = entry
		for entry: Variant in nodes:
			var host: Dictionary = entry
			if str(host.get("script_path", "")) != script_path:
				continue
			if connections.is_empty():
				# By the node they reach, so a scene of many nodes wearing the script is read once, not once a node.
				for connection: Dictionary in EventSheetSceneConnections.connections_of_scene(scene_path):
					(connections.get_or_add(connection["to"], []) as Array).append(connection)
			hosts += 1
			var on_this_host: Dictionary = {}
			var raised: Dictionary = {}
			for connection: Dictionary in connections.get(host["path"], []):
				var handler: String = connection["method"]
				var signal_name: String = connection["signal"]
				if handler.is_empty() or signal_name.is_empty():
					continue
				var from_path: String = connection["from"]
				var source: String = _source(by_path, str(host["path"]), from_path)
				var said: String = "%s|%s" % [signal_name, source]
				# Two nodes raising one handler, or two handlers on one signal of one node: neither can be
				# written as a trigger without losing the other.
				if on_this_host.has(handler):
					heard[handler] = {}
				if raised.has(said):
					heard[handler] = {}
					heard[raised[said]] = {}
				on_this_host[handler] = true
				raised[said] = handler
				if not heard.has(handler):
					heard[handler] = {"said": said, "hosts": 1, "entry": {
						"handler": handler,
						"signal": signal_name,
						"source": source,
						"source_class": class_of(by_path, from_path, 0) if not source.is_empty() else "",
						"line": "",
						"scene": true,
						"scene_path": scene_path,
						"child": true,
					}}
				elif not (heard[handler] as Dictionary).is_empty():
					if str(heard[handler]["said"]) != said:
						heard[handler] = {}
					else:
						heard[handler]["hosts"] = int(heard[handler]["hosts"]) + 1
	var answer: Dictionary = {}
	for handler: String in heard:
		var found: Dictionary = heard[handler]
		if not found.is_empty() and int(found["hosts"]) == hosts:
			answer[handler] = found["entry"]
	return answer


## True when a scene wears the script on its first node: the root reader answers for those.
static func worn_by_a_root(script_path: String) -> bool:
	for scene_path: String in EventSheetSceneConnections.scenes_using_script(script_path):
		for entry: Variant in EventSheetSceneConnections.nodes_of_scene(scene_path):
			if str((entry as Dictionary).get("path", "")) == "." \
					and str((entry as Dictionary).get("script_path", "")) == script_path:
				return true
	return false


static func _source(by_path: Dictionary, host_path: String, from_path: String) -> String:
	if from_path == host_path:
		return ""
	var from: Dictionary = by_path.get(from_path, {})
	if bool(from.get("unique", false)):
		return EventSheetSceneUniqueNames.SIGIL + str(from.get("name", ""))
	return (load(PATHS_PATH) as GDScript).path_between(host_path, from_path)


## The class of a node the scene declares; an instanced one is as its own scene's first node says.
static func class_of(by_path: Dictionary, node_path: String, depth: int) -> String:
	var node: Dictionary = by_path.get(node_path, {})
	var type: String = str(node.get("type", ""))
	var made_of: String = str(node.get("instance_path", ""))
	if type.is_empty() and not made_of.is_empty() and depth < INSTANCE_DEPTH:
		var inner: Dictionary = {}
		for entry: Variant in EventSheetSceneConnections.nodes_of_scene(made_of):
			inner[str((entry as Dictionary).get("path", ""))] = entry
		return class_of(inner, ".", depth + 1)
	return type

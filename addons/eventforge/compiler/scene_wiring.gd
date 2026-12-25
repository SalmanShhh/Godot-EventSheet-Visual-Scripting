# EventForge - who wires a trigger's signal when the sheet is written out.
#
# A connection lives in one of two places: the script (`_ready` connects it) or the scene file (Godot's own
# Signals dock wrote it). The compiler writes the first and must leave the second alone, or the signal is
# connected twice. It asks here, and so does whoever changes a row's trigger and has to forget what the file
# said about the old one.
#
# A file of its own, reached by path, so the first open of a sheet does not compile it.
@tool
extends RefCounted

## What a handler read from a file remembers about how that file wired and spelled it. All of it belongs to
## one trigger: a row given another trigger keeps none of it.
const SOURCE_METAS: Array[String] = ["__scene_connected", "__scene_source_class", "__source_trigger_header",
	"__source_trigger_header_spelled", "__source_connect_line"]
## The metas that say how a signal handler was wired: the event carrying one speaks for every event merged into it.
const WIRING_METAS: Array[String] = ["__scene_connected", "__source_connect_line"]


## The event of one handler's group that carries what the file said about the handler, else the first. A row
## added above the one read from the file must not take the handler's name, header or wiring from it. A row
## that was itself read from the file keeps speaking where it leads: rows edited as text carry a header of
## their own, which is not the file's.
static func speaker(events: Array) -> EventRow:
	var first: EventRow = events[0]
	if first.has_meta("__source_leading_blanks") or SOURCE_METAS.any(func(meta: String) -> bool: return first.has_meta(meta)):
		return first
	for entry: Variant in events:
		for meta: String in WIRING_METAS:
			if (entry as EventRow).has_meta(meta):
				return entry
	for entry: Variant in events:
		if (entry as EventRow).has_meta("__source_trigger_header"):
			return entry
	return first


## Forgets what the file said, for a row whose trigger is being changed or taken off.
static func forget(event_row: EventRow) -> void:
	for meta: String in SOURCE_METAS:
		if event_row.has_meta(meta):
			event_row.remove_meta(meta)


## True when the scene already makes this connection, so the script must not: every scene that wears the
## script wires `signal_name` of the node `source_path` reaches to `function_name`, on every node wearing it.
## One place that does not is enough to answer false, because there the script has to connect it itself.
static func scene_connects(script_path: String, signal_name: String, source_path: String, function_name: String) -> bool:
	if not script_path.begins_with("res://") or source_path.begins_with("@") or source_path.contains(":"):
		return false
	var found_a_host: bool = false
	for scene_path: String in EventSheetSceneConnections.scenes_using_script(script_path):
		var nodes: Array = EventSheetSceneConnections.nodes_of_scene(scene_path)
		var connections: Array = []
		var read: bool = false
		for entry: Variant in nodes:
			var host: Dictionary = entry
			if str(host.get("script_path", "")) != script_path:
				continue
			if not read:
				connections = EventSheetSceneConnections.connections_of_scene(scene_path)
				read = true
			found_a_host = true
			var from_path: String = _reached(nodes, str(host.get("path", "")), source_path)
			if from_path.is_empty():
				return false
			var wired: bool = false
			for connection: Dictionary in connections:
				if connection["to"] == host["path"] and connection["from"] == from_path \
						and connection["signal"] == signal_name and connection["method"] == function_name:
					wired = true
					break
			if not wired:
				return false
	return found_a_host


## The scene path of the node `source` names, read from the node at `host_path`; "" when the scene has none.
static func _reached(nodes: Array, host_path: String, source: String) -> String:
	if source.is_empty():
		return host_path
	if source.begins_with(EventSheetSceneUniqueNames.SIGIL):
		var wanted: String = source.substr(1).trim_prefix("\"").trim_suffix("\"")
		for entry: Variant in nodes:
			if bool((entry as Dictionary).get("unique", false)) and str((entry as Dictionary).get("name", "")) == wanted:
				return str((entry as Dictionary).get("path", ""))
		return ""
	var paths: GDScript = load("res://addons/eventsheet/editor/node_reference.gd")
	var reached: String = paths.root_path_between(host_path, source)
	for entry: Variant in nodes:
		if str((entry as Dictionary).get("path", "")) == reached:
			return reached
	return ""


## Which events each EventAnchorRow of an opened file writes in its place: {anchor's instance id: {uid: true}}.
## A row added for the same trigger is written in that handler, since a second function of one name does not
## parse. A handler whose row was given another signal is no longer the one the file wired, so it leaves its
## place and is written with the added handlers, which connects it.
static func anchored(rows: Array) -> Dictionary:
	var anchors: Array = []
	var claimed: Dictionary = {}
	for entry: Variant in rows:
		if entry is EventAnchorRow:
			anchors.append(entry)
			for uid: String in (entry as EventAnchorRow).event_uids:
				claimed[uid] = true
	var by_anchor: Dictionary = {}
	if anchors.is_empty():
		return by_anchor
	var events: Dictionary = {}
	_collect_events(rows, events)
	for anchor: EventAnchorRow in anchors:
		var wanted: Dictionary = {}
		var keys: Dictionary = {}
		for uid: String in anchor.event_uids:
			var event_row: EventRow = events.get(uid) as EventRow
			# A uid with no row left says nothing, and is kept so the rest of the handler stays where it was.
			if event_row != null and not _still_wired(event_row):
				continue
			wanted[uid] = true
			if event_row != null:
				keys[_key(event_row)] = true
		for entry: Variant in rows:
			var added: EventRow = entry as EventRow
			if added != null and added.enabled and not claimed.has(added.event_uid) and keys.has(_key(added)):
				wanted[added.event_uid] = true
		by_anchor[anchor.get_instance_id()] = wanted
	return by_anchor


## True for a handler the engine calls by name (a lifecycle one) and for one the file's own wiring still speaks for.
static func _still_wired(event_row: EventRow) -> bool:
	if event_row.has_meta("__source_connect_line") or event_row.has_meta("__scene_connected") \
			or event_row.has_meta(EventSheetCompiler.LAMBDA_CONNECT_META):
		return true
	return str(EventSheetTriggerResolver.resolve_trigger(event_row).get("signal_name", "")).is_empty()


static func _key(event_row: EventRow) -> String:
	var key: String = EventSheetTriggerResolver.get_trigger_key(event_row)
	if event_row.has_meta(EventSheetCompiler.LAMBDA_CONNECT_ID_META):
		key = "%s#%s" % [key, str(event_row.get_meta(EventSheetCompiler.LAMBDA_CONNECT_ID_META))]
	return key


static func _collect_events(rows: Array, into: Dictionary) -> void:
	for entry: Variant in rows:
		if entry is EventRow:
			into[(entry as EventRow).event_uid] = entry
		elif entry is EventGroup:
			_collect_events((entry as EventGroup).child_rows(), into)

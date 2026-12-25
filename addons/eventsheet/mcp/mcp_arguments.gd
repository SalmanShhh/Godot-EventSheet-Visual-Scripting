# Godot EventSheets - MCP server: what a tool call is given, read once before the tool runs.
#
# Every argument is held to the tool's own inputSchema (PROTOCOL's list, the one the client was sent), so
# no tool meets a null or a word where it takes a number. And every path becomes the one res:// spelling
# the project and the editor's tabs know the file by: a second spelling of an open script would be read as
# a second file. The live link asks this too, before it opens a tab.
@tool
extends RefCounted

const PROTOCOL := preload("res://addons/eventsheet/mcp/mcp_protocol.gd")

const PATH_ARGUMENTS: PackedStringArray = ["path", "sheet_path", "paths"]
const TAKES: Dictionary = {
	"string": "text", "integer": "a whole number", "boolean": "true or false", "array": "a list", "object": "an object",
}
## A whole number is exact in JSON's doubles up to here.
const LARGEST_WHOLE := 9007199254740992.0

## For the tests, whose sheets are written to user://: true lets a user:// path through as it stands.
static var user_files_allowed: bool = false


## {"arguments": what the tool runs with} or {"error"} for one tools/call. A null for an argument that is
## not required counts as not sent. An unknown tool is left to the caller, which names it.
static func of(params: Dictionary) -> Dictionary:
	var schema: Dictionary = {}
	for tool: Dictionary in PROTOCOL.tool_descriptors():
		if tool["name"] == str(params.get("name", "")):
			schema = tool["inputSchema"]
	var given: Variant = params.get("arguments")
	if schema.is_empty() or given == null:
		given = {}
	var read: Dictionary = _read(schema, given, "arguments")
	if read.has("error"):
		return read
	var arguments: Dictionary = read["value"]
	for key: String in PATH_ARGUMENTS:
		if not arguments.has(key):
			continue
		var listed: bool = arguments[key] is Array
		var paths: Array = []
		for path: String in (arguments[key] if listed else [arguments[key]]):
			var spelled: String = project_path(path)
			if spelled.is_empty() and not path.strip_edges().is_empty():
				return {"error": "%s is not a file of this project under that name. Name a file inside the project, as in res://player.gd." % path}
			paths.append(spelled)
		arguments[key] = paths if listed else paths[0]
	return {"arguments": arguments}


## `value` as `schema` asks for it: {"value"} or {"error"}. `name` is what the person's client sent it as.
static func _read(schema: Dictionary, value: Variant, name: String) -> Dictionary:
	var kind: String = str(schema.get("type", ""))
	match kind:
		"string":
			if value is String:
				return {"value": value}
		"boolean":
			if value is bool:
				return {"value": value}
			if value is String and value in ["true", "false"]:
				return {"value": value == "true"}
		"integer":
			var number: Variant = value
			if value is String and (value as String).is_valid_int() and (value as String).length() < 16:
				number = (value as String).to_int()
			if (number is int or number is float) and float(number) == floorf(float(number)) and absf(float(number)) <= LARGEST_WHOLE:
				return {"value": int(number)}
		"array":
			var entries: Variant = value
			if value is String and name == "paths":
				entries = [] if (value as String).is_empty() else [value]  # one file, named without its list
			if entries is Array:
				var read_entries: Array = []
				for index: int in range((entries as Array).size()):
					var entry: Dictionary = _read(schema.get("items", {}), entries[index], "%s[%d]" % [name, index])
					if entry.has("error"):
						return entry
					read_entries.append(entry["value"])
				return {"value": read_entries}
		"object":
			if value is Dictionary:
				return _read_object(schema, value, name)
		_:
			return {"value": value}
	var shown: Variant = int(value) if value is float and float(value) == floorf(float(value)) and absf(float(value)) <= LARGEST_WHOLE else value
	return {"error": "%s takes %s, not %s." % [name, TAKES[kind], JSON.stringify(shown)]}


static func _read_object(schema: Dictionary, given: Dictionary, name: String) -> Dictionary:
	var known: Dictionary = schema.get("properties", {})
	var within: String = "" if name == "arguments" else name + "."
	var answer: Dictionary = {}
	for key: Variant in given:
		if given[key] == null:
			continue
		var read: Dictionary = _read(known.get(key, {}), given[key], within + str(key))
		if read.has("error"):
			return read
		answer[key] = read["value"]
	for key: String in schema.get("required", []):
		if not answer.has(key):
			return {"error": "%s is missing." % (within + key)}
	# Every change asked for was null: an empty object would read as a question instead.
	if not within.is_empty() and answer.is_empty() and not given.is_empty():
		return {"error": "%s holds only null, so it names nothing to change." % name}
	return {"value": answer}


## The one spelling of `path` in this project, or "" when it is not in it: res://, forward slashes, no
## `.` or `..`, and each folder and file in the letters it is stored with. A name that is not there yet
## comes back as it was written.
static func project_path(path: String) -> String:
	var spelled: String = path.strip_edges().replace("\\", "/")
	if spelled.begins_with("user://"):
		return spelled if user_files_allowed else ""
	if spelled.begins_with("uid://"):
		var id: int = ResourceUID.text_to_id(spelled)
		spelled = ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
	if spelled.is_empty():
		return ""
	if spelled.begins_with("res://"):
		spelled = spelled.trim_prefix("res://").lstrip("/")
	elif spelled.is_absolute_path():
		var root: String = ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/") + "/"
		spelled = spelled.simplify_path() + "/"
		var one_case: bool = OS.get_name() in ["Windows", "macOS"]
		if not (spelled.to_lower().begins_with(root.to_lower()) if one_case else spelled.begins_with(root)):
			return ""
		spelled = spelled.substr(root.length()).trim_suffix("/")
	spelled = spelled.simplify_path()
	if spelled == ".." or spelled.begins_with("../"):
		return ""
	return "res://" if spelled in ["", "."] else _as_stored(spelled)


## `below` the project folder with each name as the disk holds it. A name the disk answers to but does not
## list (a shortened one, a trailing dot) is a second spelling with no way back to the first: "".
static func _as_stored(below: String) -> String:
	var folder: String = "res://"
	for name: String in below.split("/", false):
		var asked: String = folder.path_join(name)
		var listing: DirAccess = DirAccess.open(folder)
		if listing != null and (FileAccess.file_exists(asked) or listing.dir_exists(name)):
			listing.include_hidden = true
			var names: PackedStringArray = listing.get_files() + listing.get_directories()
			if not names.has(name):
				var stored: Array = Array(names).filter(func(entry: String) -> bool: return entry.nocasecmp_to(name) == 0)
				if stored.is_empty():
					return ""
				asked = folder.path_join(stored[0])
		folder = asked
	return folder

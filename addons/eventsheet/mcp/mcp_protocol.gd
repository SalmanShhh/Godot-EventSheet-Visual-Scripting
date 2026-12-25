# Godot EventSheets - MCP server: what is answered before anything else is loaded.
#
# The handshake, discovery and the tool list, for both protocol eras. Nothing here names the compiler,
# the importer or the vocabulary, so a client has its first answer as soon as Godot is up; the server
# core is loaded only when a tool is called.
#
# TWO ERAS, told apart per request. A request whose `_meta` names a protocol version is served on its
# own, the way 2026-07-28 asks: every result carries `resultType` and the server's name in `_meta`.
# Anything else is the older handshake protocol, answered as it always was.
@tool
extends RefCounted

## The handshake versions served, oldest first. 2025-03-26 is not one: it requires reading JSON-RPC
## batches, which this server does not.
const HANDSHAKE_VERSIONS: PackedStringArray = ["2024-11-05", "2025-06-18", "2025-11-25"]
## The versions served per request.
const REQUEST_VERSIONS: PackedStringArray = ["2026-07-28"]

const VERSION_KEY := "io.modelcontextprotocol/protocolVersion"
const CAPABILITIES_KEY := "io.modelcontextprotocol/clientCapabilities"
const SERVER_INFO_KEY := "io.modelcontextprotocol/serverInfo"
const UNSUPPORTED_VERSION := -32022
## How long a client may keep the discovery answer. The tool list is not kept at all: the MCP switch
## changes it while the server runs, and no notification says so.
const DISCOVER_TTL_MSEC := 3600000

## The plugin's version, read from here rather than from the compiler, which takes seconds to load.
const PLUGIN_CONFIG := "res://addons/eventforge/plugin.cfg"

const OFF_TEXT := "The EventSheets MCP server is turned OFF. Re-enable it in the EventSheets dock (View ▸ MCP Server (AI tools)), or delete user://eventsheets_mcp_disabled."


## {"reply": response, or null for nothing to send}, or {} for a tool call the server core must run.
## `enabled` is the MCP switch.
static func front(message: Dictionary, enabled: bool) -> Dictionary:
	var method: String = str(message.get("method", ""))
	# A notification is never answered, whatever it names.
	if not message.has("id") or method.begins_with("notifications/"):
		return {"reply": null}
	if is_per_request(message):
		var refused: Dictionary = _refusal(message)
		if not refused.is_empty():
			return {"reply": refused}
		match method:
			"server/discover":
				return {"reply": seal(message, _result(message, {
					"supportedVersions": Array(REQUEST_VERSIONS),
					"capabilities": {"tools": {}},
					"ttlMs": DISCOVER_TTL_MSEC,
					"cacheScope": "private"
				}))}
			"tools/list":
				return {"reply": seal(message, _result(message, {
					"tools": tool_descriptors() if enabled else [],
					"ttlMs": 0,
					"cacheScope": "private"
				}))}
			"tools/call":
				return {} if enabled else {"reply": seal(message, tool_error(message, OFF_TEXT))}
		return {"reply": _error(message, -32601, "Method not found: %s" % method)}
	match method:
		"initialize":
			return {"reply": _result(message, {
				"protocolVersion": _handshake_version(message),
				"capabilities": {"tools": {}},
				"serverInfo": server_info()
			})}
		"server/discover":
			return {"reply": _error(message, -32602, "server/discover needs _meta naming %s and %s." % [VERSION_KEY, CAPABILITIES_KEY])}
		"ping":
			return {"reply": _result(message, {})}
		"tools/list":
			# Turned off → expose no tools (the AI sees nothing it can do).
			return {"reply": _result(message, {"tools": tool_descriptors() if enabled else []})}
		"tools/call":
			return {} if enabled else {"reply": tool_error(message, OFF_TEXT)}
	return {"reply": _error(message, -32601, "Method not found: %s" % method)}


## Whether this request carries its own protocol version. `initialize` is the handshake whatever it
## carries.
static func is_per_request(message: Dictionary) -> bool:
	return str(message.get("method", "")) != "initialize" and _meta(message).has(VERSION_KEY)


## A response dressed for the era of its request: unchanged for the handshake era.
static func seal(message: Dictionary, response: Dictionary) -> Dictionary:
	if is_per_request(message) and response.get("result") is Dictionary:
		var result: Dictionary = response["result"]
		result["resultType"] = "complete"
		result["_meta"] = {SERVER_INFO_KEY: server_info()}
	return response


## A tool's failure is a result the assistant reads, not a protocol error.
static func tool_error(message: Dictionary, text: String) -> Dictionary:
	return _result(message, {"content": [{"type": "text", "text": text}], "isError": true})


static func server_info() -> Dictionary:
	var config: ConfigFile = ConfigFile.new()
	config.load(PLUGIN_CONFIG)
	return {"name": "godot-eventsheets", "version": str(config.get_value("plugin", "version", ""))}


## The request's id as the client wrote it. JSON hands every number back as a float, which would be
## written back as `1.0` for a request sent as `1`; a whole number goes back whole.
static func request_id(message: Dictionary) -> Variant:
	var id: Variant = message.get("id")
	if id is float and float(id) == floorf(float(id)) and absf(float(id)) <= 9007199254740992.0:
		return int(id)
	return id


static func _meta(message: Dictionary) -> Dictionary:
	var params: Variant = message.get("params")
	if params is Dictionary and (params as Dictionary).get("_meta") is Dictionary:
		return (params as Dictionary)["_meta"]
	return {}


## Why a per-request message is not served at all, or {}.
static func _refusal(message: Dictionary) -> Dictionary:
	var meta: Dictionary = _meta(message)
	var asked: String = str(meta.get(VERSION_KEY))
	if not REQUEST_VERSIONS.has(asked):
		var unsupported: Dictionary = _error(message, UNSUPPORTED_VERSION, "Unsupported protocol version")
		unsupported["error"]["data"] = {"supported": Array(REQUEST_VERSIONS), "requested": asked}
		return unsupported
	if not (meta.get(CAPABILITIES_KEY) is Dictionary):
		return _error(message, -32602, "_meta is missing %s." % CAPABILITIES_KEY)
	return {}


## The version asked for when it is served, else the newest served. A client that names none is the
## oldest kind.
static func _handshake_version(message: Dictionary) -> String:
	var params: Variant = message.get("params")
	var asked: String = str((params as Dictionary).get("protocolVersion", "")) if params is Dictionary else ""
	if asked.is_empty():
		return HANDSHAKE_VERSIONS[0]
	return asked if HANDSHAKE_VERSIONS.has(asked) else HANDSHAKE_VERSIONS[HANDSHAKE_VERSIONS.size() - 1]


static func _result(message: Dictionary, result: Variant) -> Dictionary:
	return {"jsonrpc": "2.0", "id": request_id(message), "result": result}


static func _error(message: Dictionary, code: int, error_text: String) -> Dictionary:
	return {"jsonrpc": "2.0", "id": request_id(message), "error": {"code": code, "message": error_text}}


static func tool_descriptors() -> Array:
	var path_property: Dictionary = {"type": "string", "description": "path to the sheet (.tres or .gd) in this project, as in res://player.gd"}
	var row_property: Dictionary = {"type": "string", "description": "a row address from read_sheet, e.g. \"3\", \"3/0\", or \"fn:take_damage/0\" inside a function"}
	var parent_property: Dictionary = {"type": "string", "description": "address of the event, group or function (\"fn:name\") to insert into; omit for the top level"}
	var position_property: Dictionary = {"type": "integer", "description": "index among that level's rows; omit to append"}
	return [
		{
			"name": "list_sheets",
			"description": "List every event sheet in the Godot project: stored .tres sheets and .gd scripts (any script opens as a sheet). In the editor, also names the sheets open in its tabs and whether each has unsaved edits.",
			"inputSchema": {"type": "object", "properties": {}}
		},
		{
			"name": "read_sheet",
			"description": "Read an event sheet as structured JSON (rows, variables, enums, functions with their body rows). Every row carries its address for the editing tools, and every event the words the sheet shows for it (words.when / words.do). A key left out of a row is at its default; a .gd sheet's rows also carry the file lines they are written on. In the editor, a sheet open in a tab is read as the tab holds it, unsaved edits included.",
			"inputSchema": {"type": "object", "properties": {"path": path_property}, "required": ["path"]}
		},
		{
			"name": "list_aces",
			"description": "The ACE vocabulary (triggers/conditions/actions/expressions), including zero-config addons. With no query or category: the categories and how many rows each holds. With either: the best matches first, short entries, up to limit (25); left_out says how many more matched. full=true adds the GDScript template, tags and parameter hints.",
			"inputSchema": {"type": "object", "properties": {
				"query": {"type": "string", "description": "text to find in a row's name, id, category or description"},
				"category": {"type": "string", "description": "a category name from the list of categories"},
				"type": {"type": "string", "enum": ["trigger", "condition", "action", "expression"]},
				"limit": {"type": "integer", "description": "how many entries at most (default 25)"},
				"full": {"type": "boolean", "description": "give each entry in full"}
			}}
		},
		{
			"name": "compile_sheet",
			"description": "Compile a sheet to GDScript. Dry-run by default (returns the output text; in the editor it compiles the open tab as it is); set write_output=true to compile the file to its real output.",
			"inputSchema": {"type": "object", "properties": {"path": path_property, "write_output": {"type": "boolean"}}, "required": ["path"]}
		},
		{
			"name": "lint_block",
			"description": "Compile-check a script block or statement list against a sheet's context (variables, enums, host class).",
			"inputSchema": {"type": "object", "properties": {"code": {"type": "string"}, "in_flow": {"type": "boolean", "description": "true = statements inside an event; false = class-level code"}, "sheet_path": {"type": "string"}}, "required": ["code"]}
		},
		{
			"name": "apply_snippet",
			"description": "Insert rows into a sheet (.tres or .gd) from EventSheet snippet text OR plain GDScript (auto-converted to events/variables/functions/comments), read as if it stood in the sheet. A whole trigger function (func _process(delta: float) -> void: ...) becomes events; when the sheet has that function already, they join it after what is there, so send only the new lines. Top level by default; parent + position insert inside an event or group. Bare statements (health = 9) need an event as parent, or a function around them. Set dry_run=true to preview, with the reason under refused when it would not go in. Nothing is changed if Godot would not load the result, and a .gd file is written only if it saves back byte for byte; in the editor the edit is one undo step in the open tab.",
			"inputSchema": {"type": "object", "properties": {"path": path_property, "text": {"type": "string"}, "parent": parent_property, "position": position_property, "dry_run": {"type": "boolean"}}, "required": ["path", "text"]}
		},
		{
			"name": "edit_row",
			"description": "Replace one row with the rows that snippet text or GDScript converts to, in the same place. An event keeps its trigger and its If / Else If / Else place: send one if (or if/elif/else, or a loop) to replace its conditions and what it does, or plain statements to replace only what it does. Nothing is changed if Godot would not load the result.",
			"inputSchema": {"type": "object", "properties": {"path": path_property, "row": row_property, "text": {"type": "string"}}, "required": ["path", "row", "text"]}
		},
		{
			"name": "delete_row",
			"description": "Delete one row and every row under it. Refused when an Else would be left without its If, or Godot would not load the result.",
			"inputSchema": {"type": "object", "properties": {"path": path_property, "row": row_property}, "required": ["path", "row"]}
		},
		{
			"name": "comment",
			"description": "Add a comment row (at parent/position, top-level end by default), or with row, rewrite that comment's text.",
			"inputSchema": {"type": "object", "properties": {"path": path_property, "text": {"type": "string"}, "row": row_property, "parent": parent_property, "position": position_property}, "required": ["path", "text"]}
		},
		{
			"name": "variable_properties",
			"description": "Read a variable's export options (exported, export_hint, options, attributes such as group/range/tooltip, description); pass set to change them.",
			"inputSchema": {"type": "object", "properties": {"path": path_property, "name": {"type": "string"}, "set": {"type": "object", "description": "fields to change: exported, export_hint, options, attributes, description", "properties": {
				"exported": {"type": "boolean"}, "export_hint": {"type": "string"}, "options": {"type": "array", "items": {"type": "string"}},
				"attributes": {"type": "object"}, "description": {"type": "string"}}}}, "required": ["path", "name"]}
		},
		{
			"name": "rename",
			"description": "Rename a variable or function across the sheet: its declaration and every place the sheet names it. A use on another object (player.speed) is left as it is and counted in left; left_note names those rows. Refused when a function that uses the name has the new one as a parameter or variable of its own.",
			"inputSchema": {"type": "object", "properties": {"path": path_property, "from": {"type": "string"}, "to": {"type": "string"}}, "required": ["path", "from", "to"]}
		},
		{
			"name": "explain",
			"description": "Which row one line of a .gd file becomes when the file opens as a sheet: its address, kind and the lines it is written on.",
			"inputSchema": {"type": "object", "properties": {"path": {"type": "string"}, "line": {"type": "integer", "description": "1-based line number"}}, "required": ["path", "line"]}
		},
		{
			"name": "verify",
			"description": "Check files against the standing contracts: each parses, opens as a sheet and saves back byte for byte, holds no doubled baked local, and has no migration row waiting on a person. Pass the paths you changed; none = the whole project (slow). Read-only.",
			"inputSchema": {"type": "object", "properties": {"paths": {"type": "array", "items": {"type": "string"}}}}
		},
		{
			"name": "run_doctor",
			"description": "Run the Project Doctor health audit over every sheet: stale generated outputs, compile failures, debug residue, wiring gaps, vocabulary hygiene. Returns findings plus error/warning/info counts.",
			"inputSchema": {"type": "object", "properties": {}}
		}
	]

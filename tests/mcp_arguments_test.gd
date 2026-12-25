# Godot EventSheets - what the MCP server makes of a call's arguments before any tool runs.
#
# A file has many spellings and the project knows it by one: an edit sent under another used to be judged
# as an edit of a second file, so a script that no longer loads was saved. And a null, or a word where a
# number goes, used to stop a tool half way and answer as a success. Pinned here: the one spelling every
# path becomes, what is outside the project, and an answer that names the argument for every wrong value.
@tool
class_name McpArgumentsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const ARGUMENTS := preload("res://addons/eventsheet/mcp/mcp_arguments.gd")
const LIVE_LINK := preload("res://addons/eventsheet/mcp/mcp_live_link.gd")
const TEST_NAME := "mcp_arguments_test"

## A script with a class_name, which Godot refuses under any path but its own.
const BULLET := "res://demo/showcase/top_down_shooter/bullet.gd"
const BROKEN := "func _ready() -> void:\n\tnope = 1\n"
const SCRIPT := "extends Node\n\n@export var speed: float = 2.0\n"


## The dock as the live link sees it: its tabs, and which sheets it was asked to open.
class StubDock:
	extends Control
	var _open_tabs: Array = []
	var _active_tab_index: int = 0
	var _current_sheet: EventSheetResource = null
	var opened: Array = []

	func open_or_focus_sheet(path: String) -> void:
		opened.append(path)
		_current_sheet = EventSheetResource.new()
		_open_tabs.append({"path": path, "sheet": _current_sheet})


static func run() -> bool:
	var server: EventSheetMCPServer = EventSheetMCPServer.new()
	var all_passed: bool = _check_spellings()
	all_passed = _check_broken_edits(server) and all_passed
	all_passed = _check_outside(server) and all_passed
	all_passed = _check_live_link() and all_passed
	ARGUMENTS.user_files_allowed = true
	all_passed = _check_values() and all_passed
	all_passed = _check_answers(server) and all_passed
	all_passed = _check_stored_variable(server) and all_passed
	ARGUMENTS.user_files_allowed = false
	return all_passed


static func _check_spellings() -> bool:
	var root: String = ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	var below: String = BULLET.trim_prefix("res://")
	var rows: Array = []
	for spelling: String in [BULLET, below, "./" + below, root + "/" + below, (root + "/" + below).replace("/", "\\"),
			"res:///" + below, "res://tests/../" + below, " %s " % BULLET]:
		rows.append(["%s is the file" % spelling.replace(root.replace("/", "\\"), "<project>").replace(root, "<project>"), ARGUMENTS.project_path(spelling), BULLET])
	if OS.get_name() in ["Windows", "macOS"]:
		rows.append(["so is it in other letters", ARGUMENTS.project_path("res://Demo/showcase/top_down_shooter/BULLET.gd"), BULLET])
		rows.append(["and from the top of the disk", ARGUMENTS.project_path((root + "/" + below).to_upper()), BULLET])
	for outside: String in ["res://../x.gd", "../x.gd", root + "/../x.gd", root + "x/y.gd", "user://x.gd", "/x.gd", "uid://nothing"]:
		rows.append(["%s is not in the project" % outside.replace(root, "<project>"), ARGUMENTS.project_path(outside), ""])
	rows.append(["a name that is not there yet stays as written", ARGUMENTS.project_path("demo/Not Yet.gd"), "res://demo/Not Yet.gd"])
	rows.append(["the project folder itself", [ARGUMENTS.project_path("."), ARGUMENTS.project_path(root)], ["res://", "res://"]])
	return SUPPORT.pins(TEST_NAME, rows)


## The same edit Godot would not load, sent for one script under each spelling of its path.
static func _check_broken_edits(server: EventSheetMCPServer) -> bool:
	var whole: String = ProjectSettings.globalize_path(BULLET)
	var before: PackedByteArray = FileAccess.get_file_as_bytes(BULLET)
	var rows: Array = []
	for spelling: Array in [["as the project says it", BULLET], ["from the top of the disk", whole],
			["with backslashes", whole.replace("/", "\\")], ["with no res://", BULLET.trim_prefix("res://")],
			["in other letters", BULLET.get_base_dir() + "/Bullet.gd"]]:
		var answer: Dictionary = McpEditGateTest._call(server, "apply_snippet", {"path": spelling[1], "text": BROKEN})
		rows.append(["a broken edit is refused for the file %s" % spelling[0], [answer["refused"], FileAccess.get_file_as_bytes(BULLET) == before], [true, true]])
		if FileAccess.get_file_as_bytes(BULLET) != before:
			var file: FileAccess = FileAccess.open(BULLET, FileAccess.WRITE)
			file.store_buffer(before)
			file.close()
	return SUPPORT.pins(TEST_NAME, rows)


static func _check_outside(server: EventSheetMCPServer) -> bool:
	var path: String = ProjectSettings.globalize_path(SUPPORT.own_path("outside.gd"))
	McpEditGateTest._write(path, SCRIPT)
	var said: String = "%s is not a file of this project under that name. Name a file inside the project, as in res://player.gd." % path
	var rows: Array = []
	for call: Array in [["comment", {"path": path, "text": "x"}], ["read_sheet", {"path": path}], ["explain", {"path": path, "line": 1}],
			["lint_block", {"code": "pass", "sheet_path": path}], ["verify", {"paths": [path]}]]:
		var answer: Dictionary = McpEditGateTest._call(server, call[0], call[1])
		rows.append(["%s leaves a file outside the project alone" % call[0], [answer["refused"], answer["text"]], [true, said]])
	rows.append(["and it is as it was", FileAccess.get_file_as_string(path), SCRIPT])
	return SUPPORT.pins(TEST_NAME, rows)


## The live link opens the tab a call is for before the tool runs, so it reads the arguments itself.
static func _check_live_link() -> bool:
	var dock: StubDock = StubDock.new()
	var link: Node = LIVE_LINK.new()
	link.call("init", dock)
	var ask: Callable = func(arguments: Dictionary) -> Variant:
		return link.call("_open_for_edit", {"jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": {"name": "comment", "arguments": arguments}})
	var whole: String = ProjectSettings.globalize_path(BULLET)
	var answers: Array = [ask.call({"path": BULLET, "text": "x"}), ask.call({"path": whole, "text": "x"}), ask.call({"path": BULLET.trim_prefix("res://"), "text": "x"})]
	var refused: Array = [ask.call({"path": "../x.gd", "text": "x"}), ask.call({"path": BULLET, "text": null})]
	var opened: Array = dock.opened.duplicate()
	link.free()
	dock.free()
	return SUPPORT.pins(TEST_NAME, [
		["three spellings of a script", answers, ["", "", ""]],
		["open one tab", opened, [BULLET]],
		["what the tool would refuse opens none", refused, ["../x.gd is not a file of this project under that name. Name a file inside the project, as in res://player.gd.", "text is missing."]],
	])


## What one tool is given for the arguments sent: the arguments themselves, or the words of the refusal.
static func _read(tool_name: String, given: Variant) -> Variant:
	var read: Dictionary = ARGUMENTS.of({"name": tool_name, "arguments": given})
	return read["error"] if read.has("error") else read["arguments"]


static func _check_values() -> bool:
	return SUPPORT.pins(TEST_NAME, [
		["a null that may be left out is left out", _read("comment", {"path": "a.gd", "text": "x", "position": null, "row": null}), {"path": "res://a.gd", "text": "x"}],
		["a null that may not is missing", _read("comment", {"path": "a.gd", "text": null}), "text is missing."],
		["and so is one not sent", _read("explain", {"path": "a.gd"}), "line is missing."],
		["true and false sent as text", _read("apply_snippet", {"path": "a.gd", "text": "x", "dry_run": "true"}), {"path": "res://a.gd", "text": "x", "dry_run": true}],
		["false is not true", _read("compile_sheet", {"path": "a.gd", "write_output": "false"}), {"path": "res://a.gd", "write_output": false}],
		["a whole number sent as text", _read("explain", {"path": "a.gd", "line": "12"}), {"path": "res://a.gd", "line": 12}],
		["a whole number as JSON reads it", _read("explain", {"path": "a.gd", "line": 12.0}), {"path": "res://a.gd", "line": 12}],
		["half a line", _read("explain", {"path": "a.gd", "line": 1.5}), "line takes a whole number, not 1.5."],
		["a word for a number", _read("comment", {"path": "a.gd", "text": "x", "position": "end"}), "position takes a whole number, not \"end\"."],
		["a word for a switch", _read("apply_snippet", {"path": "a.gd", "text": "x", "dry_run": "yes"}), "dry_run takes true or false, not \"yes\"."],
		["a number for a switch", _read("apply_snippet", {"path": "a.gd", "text": "x", "dry_run": 1.0}), "dry_run takes true or false, not 1."],
		["a number for text", _read("edit_row", {"path": "a.gd", "row": 3.0, "text": "x"}), "row takes text, not 3."],
		["an empty path is the tool's to name", _read("read_sheet", {"path": ""}), {"path": ""}],
		["one file for verify's list", _read("verify", {"paths": "a.gd"}), {"paths": ["res://a.gd"]}],
		["a null in that list", _read("verify", {"paths": [null]}), "paths[0] takes text, not null."],
		["no arguments at all", _read("list_sheets", null), {}],
		["a list for the arguments", _read("list_sheets", []), "arguments takes an object, not []."],
		["set is read the same way", _read("variable_properties", {"path": "a.gd", "name": "a", "set": {"exported": "false", "description": null}}), {"path": "res://a.gd", "name": "a", "set": {"exported": false}}],
		["a word for exported", _read("variable_properties", {"path": "a.gd", "name": "a", "set": {"exported": "yes"}}), "set.exported takes true or false, not \"yes\"."],
		["a number among the options", _read("variable_properties", {"path": "a.gd", "name": "a", "set": {"options": ["a", 1.0]}}), "set.options[1] takes text, not 1."],
		["a set of nulls", _read("variable_properties", {"path": "a.gd", "name": "a", "set": {"exported": null}}), "set holds only null, so it names nothing to change."],
		["an empty set still reads", _read("variable_properties", {"path": "a.gd", "name": "a", "set": {}}), {"path": "res://a.gd", "name": "a", "set": {}}],
	])


## Every tool with every one of its arguments null, and with a value of no use: never an empty answer.
static func _check_answers(server: EventSheetMCPServer) -> bool:
	var path: String = SUPPORT.own_path("arguments.gd")
	McpEditGateTest._write(path, SCRIPT)
	var usual: Dictionary = {"path": path, "text": "x = 1", "code": "pass", "row": "1", "name": "speed", "from": "speed", "to": "pace", "line": 1, "sheet_path": path}
	var empty: Array = []
	var unnamed: Array = []
	for tool: Dictionary in EventSheetMCPServer.PROTOCOL.tool_descriptors():
		if tool["name"] in ["list_aces", "verify", "run_doctor", "list_sheets", "rename"]:
			continue
		var known: Dictionary = tool["inputSchema"]["properties"]
		for argument: String in known:
			var arguments: Dictionary = {}
			for needed: String in tool["inputSchema"].get("required", []):
				arguments[needed] = usual[needed]
			for value: Variant in [null, [], {} if known[argument]["type"] != "object" else "x"]:
				McpEditGateTest._write(path, SCRIPT)
				var answer: Dictionary = McpEditGateTest._call(server, tool["name"], arguments.merged({argument: value}, true))
				if str(answer["text"]).strip_edges() in ["", "{}"]:
					empty.append([tool["name"], argument, value])
				if value != null and (not bool(answer["refused"]) or not str(answer["text"]).begins_with(argument + " takes ")):
					unnamed.append([tool["name"], argument, value])
	McpEditGateTest._write(path, SCRIPT)
	var stopped: Dictionary = server._mutate(path, "probe", func(_sheet: EventSheetResource) -> Dictionary: return {})
	return SUPPORT.pins(TEST_NAME, [
		["no tool answers with nothing", empty, []],
		["a wrong value is refused by its name", unnamed, []],
		["an edit that stopped half way is an error", [stopped, FileAccess.get_file_as_string(path)], [{"error": "The edit stopped before it was done, so nothing was changed."}, SCRIPT]],
	])


## A stored sheet keeps its variables in a table, which takes whatever it is given.
static func _check_stored_variable(server: EventSheetMCPServer) -> bool:
	var path: String = SUPPORT.own_path("arguments.tres")
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	sheet.variables = {"mana": {"type": "int", "default": 3, "exported": true}}
	ResourceSaver.save(sheet, path)
	var before: String = FileAccess.get_file_as_string(path)
	var answer: Dictionary = McpEditGateTest._call(server, "variable_properties", {"path": path, "name": "mana", "set": {"exported": "yes"}})
	return SUPPORT.pins(TEST_NAME, [
		["a word for exported leaves the variable as it was", [answer["refused"], FileAccess.get_file_as_string(path) == before], [true, true]],
		["and in the script the sheet writes", str(McpEditGateTest._payload(server, "compile_sheet", {"path": path}).get("output", "")).contains("@export var mana: int = 3"), true],
	])

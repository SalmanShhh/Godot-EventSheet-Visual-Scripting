# Godot EventSheets - whole functions sent to the MCP server become events of the sheet.
#
# A function is read as if it stood in the script: no `extends` line is needed, one for a trigger the
# sheet has already joins it, and a helper or a handler sent alone is added instead of being dropped.
# Pinned as the bytes each call writes, the kinds it answers with, and what is refused.
@tool
class_name McpFunctionsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const ARGUMENTS := preload("res://addons/eventsheet/mcp/mcp_arguments.gd")
const TEST_NAME := "mcp_functions_test"

const HEAD := """extends CharacterBody2D

signal died

var speed: float = 200.0
var health: int = 5
"""
const READY := """

func _ready() -> void:
	health = 5
"""
const PHYSICS := """

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += 900.0 * delta
	move_and_slide()
"""
const HURT := """

func take_damage(amount: int) -> void:
	health -= amount
"""
const SCRIPT := HEAD + READY + PHYSICS + HURT
const PROCESS := """

func _process(delta: float) -> void:
	if not is_on_floor():
		health = 1
"""
const HEAL := """

func heal(amount: int) -> void:
	health += amount
"""
const HANDLER := """

func _on_timer_timeout() -> void:
	health = 2
"""
const LISTENS := "extends Node2D\n\n\nfunc _input(_event: InputEvent) -> void:\n\tprint(1)\n"
const CONNECT := "\t$Timer.timeout.connect(_on_timer_timeout)\n"


static func run() -> bool:
	ARGUMENTS.user_files_allowed = true
	var server: EventSheetMCPServer = EventSheetMCPServer.new()
	var all_passed: bool = _check_new_functions(server)
	all_passed = _check_joining(server) and all_passed
	all_passed = _check_connections(server) and all_passed
	all_passed = _check_other_layouts(server) and all_passed
	all_passed = _check_edit_row(server) and all_passed
	all_passed = _check_refusals(server) and all_passed
	all_passed = _check_answers(server) and all_passed
	all_passed = _check_stored_and_live(server) and all_passed
	ARGUMENTS.user_files_allowed = false
	return all_passed


## A function the script does not have: where it is written, with nothing else moved.
static func _check_new_functions(server: EventSheetMCPServer) -> bool:
	var tail: String = "var jumps: int = 0\n"
	return SUPPORT.pins(TEST_NAME, [
		["a trigger function sent alone", _added(server, SCRIPT, PROCESS), HEAD + READY + PHYSICS + PROCESS + HURT],
		["the same under an extends line", _added(server, SCRIPT, "extends CharacterBody2D\n" + PROCESS), HEAD + READY + PHYSICS + PROCESS + HURT],
		["written on one line", _added(server, SCRIPT, "func _process(delta: float) -> void: health = 1\n"),
			HEAD + READY + PHYSICS + "\n\nfunc _process(delta: float) -> void:\n\thealth = 1\n" + HURT],
		["a helper sent alone", _added(server, SCRIPT, HEAL), SCRIPT + HEAL],
		["a handler sent alone", _added(server, SCRIPT, HANDLER), SCRIPT + HANDLER],
		["a comment over a function goes inside it", _added(server, SCRIPT, HEAL.replace("func", "# Gives it back.\nfunc")),
			SCRIPT + HEAL.replace("void:\n", "void:\n\t# Gives it back.\n")],
		["a description stays over it", _added(server, SCRIPT, HEAL.replace("func", "## Gives it back.\nfunc")),
			SCRIPT + HEAL.replace("func", "## Gives it back.\nfunc")],
		["variables, a trigger and a helper together", _added(server, SCRIPT, tail + PROCESS + HEAL),
			HEAD + tail + READY + PHYSICS + PROCESS + HURT + HEAL],
		["into a script with nothing in it", _added(server, "extends CharacterBody2D\n", "var health: int = 5\n" + PROCESS + HEAL),
			"extends CharacterBody2D\nvar health: int = 5\n" + PROCESS + HEAL],
	])


## A trigger function the script has already: the new lines go after what is there.
static func _check_joining(server: EventSheetMCPServer) -> bool:
	var jump: String = "\tif health > 4:\n\t\tvelocity.x = 3.0\n"
	var template: String = "extends Node2D\n\n\nfunc _ready() -> void:\n\tpass # Replace with function body.\n"
	return SUPPORT.pins(TEST_NAME, [
		["its events join the ones there", _added(server, SCRIPT, "func _physics_process(delta: float) -> void:\n" + jump), HEAD + READY + PHYSICS + jump + HURT],
		["at the place that is asked for", _added(server, SCRIPT, "func _ready() -> void:\n\tspeed = 1.0\n", {"position": 0}),
			HEAD + READY.replace("\thealth", "\tspeed = 1.0\n\thealth") + PHYSICS + HURT],
		["a value is called what the script calls it", _added(server, SCRIPT, "func _physics_process(dt: float) -> void:\n\tvelocity.x += 3.0 * dt\n"),
			HEAD + READY + PHYSICS + "\tvelocity.x += 3.0 * delta\n" + HURT],
		["one the script leaves unread is read now", _added(server, LISTENS, "func _input(event: InputEvent) -> void:\n\tif event.is_pressed():\n\t\tprint(2)\n"),
			LISTENS.replace("_event:", "event:") + "\tif event.is_pressed():\n\t\tprint(2)\n"],
		["Godot's own empty function is joined too", _added(server, template, "func _ready():\n\trotation = 1.0\n"), template + "\trotation = 1.0\n"],
		["two triggers and a new one at once", _added(server, SCRIPT, "func _ready() -> void:\n\tspeed = 1.0\n\n\nfunc _physics_process(delta: float) -> void:\n" + jump + PROCESS),
			HEAD + READY + "\tspeed = 1.0\n" + PHYSICS + jump + PROCESS + HURT],
	])


## `_ready` lines that connect a handler sent with them: the handler is the event of that signal, and the
## connection is written once.
static func _check_connections(server: EventSheetMCPServer) -> bool:
	var ready: String = "func _ready() -> void:\n" + CONNECT
	var wired: String = "extends Node2D\n\nvar health: int = 5\n\n\n" + ready + HANDLER
	var above: String = "extends Node2D\n\nvar health: int = 5\n\n\nfunc a() -> void:\n\thealth = 1\n" + READY + HEAL
	var all_passed: bool = SUPPORT.pins(TEST_NAME, [
		["into a `_ready` that is there", _added(server, SCRIPT, ready + "\tspeed = 1.0\n" + HANDLER),
			HEAD + READY.replace("\thealth", CONNECT + "\thealth") + "\tspeed = 1.0\n" + PHYSICS + HANDLER + HURT],
		["with a `_ready` of its own", _added(server, "extends Node2D\n\nvar health: int = 5\n", ready + HANDLER), wired],
		["into a `_ready` that only connects", _added(server, wired, "func _ready() -> void:\n\thealth = 3\n"),
			wired.replace(CONNECT, CONNECT + "\thealth = 3\n")],
		["a `_ready` between helpers", _added(server, above, ready + HANDLER).count(CONNECT), 1],
		["more of a handler that is wired", _added(server, wired, "func _on_timer_timeout() -> void:\n\thealth = 7\n"), wired + "\thealth = 7\n"],
		["a connection that is made already is not made twice", _added(server, wired, ready + "\thealth = 3\n"),
			wired.replace(CONNECT, CONNECT + "\thealth = 3\n")],
	])
	var path: String = SUPPORT.own_path("functions.gd")
	_write(path, SCRIPT)
	_call(server, "apply_snippet", {"path": path, "text": ready + HANDLER})
	var triggers: Array = []
	for row: Dictionary in _payload(server, "read_sheet", {"path": path}).get("rows", []):
		if str(row.get("kind")) == "event":
			triggers.append(str((row["trigger"] as Dictionary).get("id")))
	return SUPPORT.check(TEST_NAME, "the handler reads as the signal's event", triggers.has("OnTimeout"), true) and all_passed


## Files written another way keep it, and a function between others is found where it is.
static func _check_other_layouts(server: EventSheetMCPServer) -> bool:
	var mixed: String = HEAD + HEAL + READY + HURT + PHYSICS + "\n\nfunc last() -> void:\n\thealth = 0\n"
	var texts: String = HEAD + "\n\nfunc _ready() -> void:\n\tprint(\"a\nb: %d\" % health)\n" + HURT
	var joined: String = "func _ready() -> void:\n\tspeed = 1.0\n"
	return SUPPORT.pins(TEST_NAME, [
		["between helpers", _added(server, mixed, joined), mixed.replace(READY, READY + "\tspeed = 1.0\n")],
		["after a text written over two lines", _added(server, texts, joined), texts.replace("% health)\n", "% health)\n\tspeed = 1.0\n")],
		["with Windows endings", _added(server, SCRIPT.replace("\n", "\r\n"), PROCESS.replace("\n", "\r\n")),
			(HEAD + READY + PHYSICS + PROCESS + HURT).replace("\n", "\r\n")],
		["with spaces", _added(server, SCRIPT.replace("\t", "    "), PROCESS), (HEAD + READY + PHYSICS + PROCESS + HURT).replace("\t", "    ")],
	])


static func _check_edit_row(server: EventSheetMCPServer) -> bool:
	var path: String = SUPPORT.own_path("functions.gd")
	_write(path, SCRIPT)
	var ready_row: String = ""
	var variable_row: String = ""
	for row: Dictionary in _payload(server, "read_sheet", {"path": path}).get("rows", []):
		if str(row.get("name", "")) == "health":
			variable_row = row["address"]
		if str(row.get("kind")) == "event" and str((row["trigger"] as Dictionary).get("id")) == "OnReady":
			ready_row = row["address"]
	var edited: Callable = func(row: String, text: String) -> String:
		_write(path, SCRIPT)
		var answer: Dictionary = _call(server, "edit_row", {"path": path, "row": row, "text": text})
		return str(answer["text"]) if bool(answer["refused"]) else FileAccess.get_file_as_string(path)
	return SUPPORT.pins(TEST_NAME, [
		["an event replaced by another trigger's", edited.call(ready_row, PROCESS), HEAD + PHYSICS + PROCESS + HURT],
		["a variable replaced by itself and a helper", edited.call(variable_row, "var health: int = 9\n" + HEAL), SCRIPT.replace("int = 5", "int = 9") + HEAL],
		["an event replaced by one that reads what the script left unread", _edited_listener(server), LISTENS.replace("_event:", "event:").replace("print(1)", "print(event)")],
		["a function's own row replaced by its new body", edited.call("fn:take_damage/0", HURT.replace("-=", "+=")), SCRIPT.replace("-=", "+=")],
	])


static func _edited_listener(server: EventSheetMCPServer) -> String:
	var path: String = SUPPORT.own_path("functions.gd")
	_write(path, LISTENS)
	for row: Dictionary in _payload(server, "read_sheet", {"path": path}).get("rows", []):
		if str(row.get("kind")) == "event":
			_call(server, "edit_row", {"path": path, "row": row["address"], "text": "print(event)\n"})
	return FileAccess.get_file_as_string(path)


static func _check_refusals(server: EventSheetMCPServer) -> bool:
	return SUPPORT.pins(TEST_NAME, [
		["a helper the script has", _added(server, SCRIPT, HURT.replace("-=", "+=")),
			"This script already has a function take_damage. To add to it, use apply_snippet with parent fn:take_damage and only the new lines; to change a row of it, use edit_row on fn:take_damage/0 and so on. Nothing was changed."],
		["one name twice", _added(server, SCRIPT, HEAL + HEAL), "The text holds two functions named heal. Send one. Nothing was changed."],
		["a join that would do nothing", _added(server, SCRIPT, "func _ready() -> void:\n\tpass\n"), "The sent _ready does nothing, and the script already has that function. Nothing was changed."],
		["a name nothing declares", _added(server, SCRIPT, "func _ready() -> void:\n\thealht = 1\n").contains("`healht = 1`: Identifier \"healht\" not declared"), true],
		["a branch with no If", _added(server, SCRIPT, "func _ready() -> void:\n\telse:\n\t\thealth = 1\n"), "An Else needs an If right above it, and there is none there. Nothing was changed."],
		["another function inside a function", _added(server, SCRIPT, HEAL, {"parent": "fn:take_damage"}).begins_with("`func heal(amount: int) -> void:` belongs to the whole script"), true],
		["nothing but an extends line", _added(server, SCRIPT, "extends Node2D\n"), "Nothing to apply: not a snippet and no convertible GDScript rows."],
	])


static func _check_answers(server: EventSheetMCPServer) -> bool:
	var path: String = SUPPORT.own_path("functions.gd")
	var answered: Callable = func(text: String, keys: Array, dry_run: bool = false) -> Array:
		_write(path, SCRIPT)
		var answer: Dictionary = _payload(server, "apply_snippet", {"path": path, "text": text, "dry_run": dry_run})
		return keys.map(func(key: String) -> Variant: return answer.get(key))
	return SUPPORT.pins(TEST_NAME, [
		["a trigger function is an event", answered.call(PROCESS.strip_edges(), ["kinds", "joined", "added_functions"]), [["event"], null, null]],
		["a dry run says the same", answered.call(PROCESS.strip_edges(), ["kinds", "refused"], true), [["event"], null]],
		["and writes nothing", FileAccess.get_file_as_string(path), SCRIPT],
		["a joined one is named", answered.call("func _ready() -> void:\n\tspeed = 1.0\n", ["kinds", "joined"]), [["event"], ["_ready"]]],
		["a helper answers with its address", answered.call(HEAL, ["kinds", "added_functions"]), [["function"], ["fn:heal"]]],
		["the lines not taken are named", answered.call("@tool\nclass_name Other\nextends CharacterBody2D\n" + HEAL, ["left_out"]), [["@tool", "class_name Other"]]],
	])


## A stored sheet, and a sheet a tab of the editor holds, take functions the same way.
static func _check_stored_and_live(server: EventSheetMCPServer) -> bool:
	var path: String = SUPPORT.own_path("functions.tres")
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(SCRIPT)
	# The script's own first lines are the sheet's to write once it is stored.
	sheet.events.assign(sheet.events.filter(func(entry: Resource) -> bool: return not (entry is RawCodeRow)))
	ResourceSaver.save(sheet, path)
	var stored: Dictionary = _payload(server, "apply_snippet", {"path": path, "text": "func _ready() -> void:\n\tspeed = 1.0\n" + HEAL})
	var output: String = str(_payload(server, "compile_sheet", {"path": path}).get("output", ""))
	var tab_path: String = SUPPORT.own_path("functions_live.gd")
	_write(tab_path, SCRIPT)
	var tab: McpEditGateTest.OneTab = McpEditGateTest.OneTab.new()
	tab.sheet = EventSheetGDScriptImporter.new().import_external(tab_path)
	server.live_host = tab
	var live: Dictionary = _payload(server, "apply_snippet", {"path": tab_path, "text": PROCESS + HEAL})
	server.live_host = null
	return SUPPORT.pins(TEST_NAME, [
		["a stored sheet joins its trigger", [stored.get("joined"), output.contains("\thealth = 5\n\tspeed = 1.0\n"), output.count("func _ready(")], [["_ready"], true, 1]],
		["and holds the helper", output.contains("func heal(amount: int) -> void:\n\thealth += amount\n"), true],
		["an open tab takes both in one edit", [tab.edits, live.get("kinds"), live.get("where")], [1, ["event", "function"], "editor"]],
		["and would write them where a file has them", str(EventSheetCompiler.echo(tab.sheet).get("output", "")), HEAD + READY + PHYSICS + PROCESS + HURT + HEAL],
		["the file waits for the person's save", FileAccess.get_file_as_string(tab_path), SCRIPT],
	])


## The file an apply_snippet of `text` leaves from `script`, or the words it was refused with.
static func _added(server: EventSheetMCPServer, script: String, text: String, more: Dictionary = {}) -> String:
	var path: String = SUPPORT.own_path("functions.gd")
	_write(path, script)
	var answer: Dictionary = _call(server, "apply_snippet", {"path": path, "text": text}.merged(more))
	if not bool(answer["refused"]):
		return FileAccess.get_file_as_string(path)
	return str(answer["text"]) if FileAccess.get_file_as_string(path) == script else "refused, but the file changed"


## One tool call: {"refused", "text"}.
static func _call(server: EventSheetMCPServer, tool_name: String, arguments: Dictionary) -> Dictionary:
	return McpEditGateTest._call(server, tool_name, arguments)


static func _payload(server: EventSheetMCPServer, tool_name: String, arguments: Dictionary) -> Dictionary:
	return McpEditGateTest._payload(server, tool_name, arguments)


static func _write(path: String, text: String) -> void:
	McpEditGateTest._write(path, text)

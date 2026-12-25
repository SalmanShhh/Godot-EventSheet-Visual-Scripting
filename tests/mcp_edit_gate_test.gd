# Godot EventSheets - the MCP server's editing tools never leave a script Godot does not load.
#
# Every edit is tried first and kept only when Godot loads the script it leads to and no Else loses its
# If. Pinned here on files and through a live host: the bytes an accepted edit writes, the words a refused
# one answers with, and that a refused one changed nothing. Bare statements sent for a place inside an
# event become that event's own rows there.
@tool
class_name McpEditGateTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const LOAD_CHECK := preload("res://addons/eventsheet/mcp/mcp_load_check.gd")
const STATEMENTS := preload("res://addons/eventsheet/mcp/mcp_statements.gd")

## One chain in a shared function, another with an If of its own above it, and a nested one.
const SCRIPT := """extends CharacterBody2D

signal died

var speed: float = 200.0
var health: int = 5


func _ready() -> void:
	health = 5


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += 900.0 * delta
	if speed > 100.0:
		velocity.x = speed
	elif health > 3:
		velocity.x = 0.0
	else:
		velocity.x = 1.0
	if health > 1:
		speed = 1.0
		if speed > 2.0:
			speed = 2.0
		else:
			speed = 4.0
	move_and_slide()


func take_damage(amount: int) -> void:
	health -= amount
	died.emit()
"""
const ELSE_IF := "\telif health > 3:\n\t\tvelocity.x = 0.0\n"
const IF_TEXT := "if health > 4:\n\tvelocity.x = 2.0\n"


## A stand-in for the running editor with one sheet open: every edit handed to it is counted.
class OneTab:
	extends RefCounted
	var sheet: EventSheetResource = null
	var edits: int = 0

	func sheet_open_at(_path: String) -> EventSheetResource:
		return sheet

	func open_tabs() -> Array:
		return []

	func edit_sheet(_path: String, _label: String, mutation: Callable) -> Dictionary:
		edits += 1
		return {} if mutation.call(sheet) else {"error": "nothing changed"}


static func run() -> bool:
	var server: EventSheetMCPServer = EventSheetMCPServer.new()
	var all_passed: bool = _check_reading_statements()
	all_passed = _check_load_check() and all_passed
	all_passed = _check_statements_in_place(server) and all_passed
	all_passed = _check_refusals(server) and all_passed
	all_passed = _check_files_kept_as_written(server) and all_passed
	all_passed = _check_already_broken(server) and all_passed
	all_passed = _check_stored_sheet(server) and all_passed
	all_passed = _check_live(server) and all_passed
	return all_passed


static func _check_reading_statements() -> bool:
	return SUPPORT.pins("mcp_edit_gate_test", [
		["an assignment is a statement", STATEMENTS.are_statements("health = 9\n"), true],
		["an else branch is one", STATEMENTS.are_statements("else:\n\thealth = 9\n"), true],
		["a variable alone may be a member", STATEMENTS.are_statements("var a: int = 1\n"), false],
		["a variable with a statement under it is not", STATEMENTS.are_statements("var a: int = 1\na += 1\n"), true],
		["a function is not a statement", STATEMENTS.are_statements("func a() -> void:\n\tpass\n"), false],
		["a comment is not one either", STATEMENTS.are_statements("# health = 9\n"), false],
		["a list over several lines is one line", STATEMENTS.are_statements("var a: Array = [\n1,\n]\n"), false],
		["spaces, carriage returns and shared indentation are read past",
			STATEMENTS.tidy("    if a:\r\n        b()\r\n"), "if a:\n\tb()\n"],
	])


## The verdict is Godot's, given to the text as the file at its path, and leaves no trace in this process.
static func _check_load_check() -> bool:
	var path: String = SUPPORT.own_path("load_check.gd")
	var good: String = "extends Node\n\n\nfunc _ready() -> void:\n\tScoreBoard.set_process(true)\n"
	var bad: String = "extends Node\n\n\nfunc _ready() -> void:\n\tnope = 1\n"
	var answers: Array = LOAD_CHECK.ask(path, [good, bad, good + "health = 9\n"])
	return SUPPORT.pins("mcp_edit_gate_test", [
		["a script that names an autoload loads", answers[0] if answers.size() == 3 else null, []],
		["a name nothing declares is refused, with its line", LOAD_CHECK.words(answers[1] as Array, path, bad) if answers.size() == 3 else "",
			"line 5, `nope = 1`: Identifier \"nope\" not declared in the current scope."],
		["so is a statement at class level", LOAD_CHECK.words(answers[2] as Array, path, good + "health = 9\n") if answers.size() == 3 else "",
			"line 6, `health = 9`: Unexpected identifier \"health\" in class body."],
		["nothing was written at the path", FileAccess.file_exists(path), false],
		["and Godot holds no script for it", [ResourceLoader.has_cached(path), ResourceLoader.has_cached(path.get_basename() + ".gdc")], [false, false]],
		["no working folder is left behind", Array(DirAccess.get_directories_at("user://")).filter(
			func(folder: String) -> bool: return folder.begins_with("eventsheets_load_check_%d_" % OS.get_process_id())), []],
	])


## Statements sent for a place inside an event: the file each edit writes.
static func _check_statements_in_place(server: EventSheetMCPServer) -> bool:
	var path: String = SUPPORT.own_path("gate.gd")
	_write(path, SCRIPT)
	var at: Dictionary = _addresses(server, path)
	var edited: Callable = func(address: String, text: String) -> String:
		_write(path, SCRIPT)
		var answer: Dictionary = _call(server, "edit_row", {"path": path, "row": address, "text": text})
		return str(answer["text"]) if bool(answer["refused"]) else FileAccess.get_file_as_string(path)
	var added: Callable = func(address: String, text: String) -> String:
		_write(path, SCRIPT)
		var answer: Dictionary = _call(server, "apply_snippet", {"path": path, "parent": address, "text": text})
		return str(answer["text"]) if bool(answer["refused"]) else FileAccess.get_file_as_string(path)
	var new_branch: String = SCRIPT.replace(ELSE_IF, "\telif health > 4:\n\t\tvelocity.x = 2.0\n")
	return SUPPORT.pins("mcp_edit_gate_test", [
		["an if sent for an Else If stays the Else If", edited.call(at["else_if"], IF_TEXT), new_branch],
		["the same with elif written out", edited.call(at["else_if"], "elif health > 4:\n\tvelocity.x = 2.0\n"), new_branch],
		["and inside the event's own function", edited.call(at["else_if"], "func _physics_process(delta: float) -> void:\n\tif health > 4:\n\t\tvelocity.x = 2.0\n"), new_branch],
		["and with spaces and carriage returns", edited.call(at["else_if"], "if health > 4:\r\n    velocity.x = 2.0\r\n"), new_branch],
		["a statement becomes what the Else If does", edited.call(at["else_if"], "health = 9\n"),
			SCRIPT.replace("\t\tvelocity.x = 0.0\n", "\t\thealth = 9\n")],
		["a statement becomes what the Else does", edited.call(at["else"], "health = 9\n"),
			SCRIPT.replace("\t\tvelocity.x = 1.0\n", "\t\thealth = 9\n")],
		["an if sent for an Else goes inside it", edited.call(at["else"], IF_TEXT),
			SCRIPT.replace("\t\tvelocity.x = 1.0\n", "\t\tif health > 4:\n\t\t\tvelocity.x = 2.0\n")],
		["an event with no conditions takes several statements", edited.call(at["ready"], "var a: int = 3\nif a > health:\n\thealth = a\nhealth += 1\n"),
			SCRIPT.replace("\thealth = 5\n", "\tvar a: int = 3\n\tif a > health:\n\t\thealth = a\n\thealth += 1\n")],
		["a nested If is replaced in place", edited.call(at["nested_if"], "if speed > 3.0:\n\thealth = 1\n"),
			SCRIPT.replace("\t\tif speed > 2.0:\n\t\t\tspeed = 2.0\n", "\t\tif speed > 3.0:\n\t\t\thealth = 1\n")],
		["statements added to an event run after what it does", added.call(at["else_if"], "health += 1\n"),
			SCRIPT.replace(ELSE_IF, ELSE_IF + "\t\thealth += 1\n")],
		["and after the rows inside it", added.call(at["parent"], "health += 1\n"),
			SCRIPT.replace("\t\t\tspeed = 4.0\n", "\t\t\tspeed = 4.0\n\t\thealth += 1\n")],
		["lines no event can say are kept as code", edited.call(at["ready"], "while health > 3:\n\thealth -= 1\nprint(\"\"\"a\n  b\"\"\")\n"),
			SCRIPT.replace("\thealth = 5\n", "\twhile health > 3:\n\t\thealth -= 1\n\tprint(\"\"\"a\n  b\"\"\")\n")],
	])


## What is refused, tool by tool: the words, and the file as it was.
static func _check_refusals(server: EventSheetMCPServer) -> bool:
	var path: String = SUPPORT.own_path("gate.gd")
	_write(path, SCRIPT)
	var at: Dictionary = _addresses(server, path)
	var no_load: String = "%s would not load in Godot with this edit, so nothing was changed. In the script it would write, " % path
	var refused: Callable = func(tool_name: String, arguments: Dictionary) -> String:
		_write(path, SCRIPT)
		var answer: Dictionary = _call(server, tool_name, arguments.merged({"path": path}))
		if not bool(answer["refused"]):
			return "not refused: %s" % answer["text"]
		return str(answer["text"]) if FileAccess.get_file_as_string(path) == SCRIPT else "refused, but the file changed"
	var else_words: String = "Row %s is the %s of row %s, and this edit would take it away from that If."
	var all_passed: bool = SUPPORT.pins("mcp_edit_gate_test", [
		["edit_row: a name nothing declares", refused.call("edit_row", {"row": at["else_if"], "text": "healht = 9\n"}),
			no_load + "line 19, `healht = 9`: Identifier \"healht\" not declared in the current scope."],
		["edit_row: lines that lost their indentation", str(refused.call("edit_row", {"row": at["else_if"], "text": "if health > 4:\nvelocity.x = 2.0\n"})).begins_with(no_load), true],
		["edit_row: empty text", refused.call("edit_row", {"row": at["else_if"], "text": " \n"}), "Nothing to put in its place: not a snippet and no convertible GDScript rows."],
		["edit_row: a statement for a variable", str(refused.call("edit_row", {"row": at["variable"], "text": "health = 9\n"})).begins_with(
			"These lines are statements, and row %s is not inside an event, so nothing would ever run them. Send them inside a function, for example:\nfunc _ready() -> void:\n\thealth = 9\n" % at["variable"]), true],
		["edit_row: an else for the If the branches hang on", str(refused.call("edit_row", {"row": at["if"], "text": "else:\n\thealth = 9\n"})).begins_with(else_words % [at["else_if"], "Else If", at["if"]]), true],
		["apply_snippet: a statement at the top level", str(refused.call("apply_snippet", {"text": "health += 1\n"})).begins_with("These lines are statements, and the top level of the sheet is not inside an event"), true],
		["apply_snippet: another function inside an event", str(refused.call("apply_snippet", {"parent": at["ready"], "text": "func _process(delta: float) -> void:\n\thealth = 1\n"})).begins_with("`func _process(delta: float) -> void:` belongs to the whole script"), true],
		["apply_snippet: a variable declared twice", str(refused.call("apply_snippet", {"text": "var health: int = 3\n"})).begins_with(no_load), true],
		["apply_snippet: rows between an If and its Else", str(refused.call("apply_snippet", {"parent": at["parent"], "position": 1, "text": "health = 1\n"})).begins_with(else_words % [at["nested_else"], "Else", at["nested_if"]]), true],
		["apply_snippet: a function that would be left out", refused.call("apply_snippet", {"text": "func helper() -> int:\n\treturn 1\n\n\nvar shield: int = 2\n"}),
			"The function helper would not be written: it is not one this edit can add. Nothing was changed."],
		["delete_row: a variable in use", refused.call("delete_row", {"row": at["variable"]}),
			no_load + "line 9, `health = 5`: Identifier \"health\" not declared in the current scope."],
		["delete_row: the If under another If, which its Else would join", str(refused.call("delete_row", {"row": at["if"]})).begins_with(else_words % [at["else_if"], "Else If", at["if"]]), true],
		["delete_row: a nested If with an Else", str(refused.call("delete_row", {"row": at["nested_if"]})).begins_with(else_words % [at["nested_else"], "Else", at["nested_if"]]), true],
		["rename: onto a name the object already has", str(refused.call("rename", {"from": "health", "to": "velocity"})).begins_with(no_load), true],
		["rename: onto a word of the language", str(refused.call("rename", {"from": "health", "to": "if"})).begins_with(no_load), true],
		["variable_properties: an export that is no annotation", str(refused.call("variable_properties", {"name": "speed", "set": {"exported": true, "export_hint": "@export_nothing"}})).begins_with(no_load), true],
	])
	_write(path, SCRIPT)
	var preview: Dictionary = _payload(server, "apply_snippet", {"path": path, "text": "health += 1\n", "dry_run": true})
	all_passed = SUPPORT.check("mcp_edit_gate_test", "a dry run says the edit would be refused", str(preview.get("refused", "")).begins_with("These lines are statements"), true) and all_passed
	_write(path, SCRIPT)
	_call(server, "delete_row", {"path": path, "row": at["else"]})
	return SUPPORT.check("mcp_edit_gate_test", "the last branch of a chain can be deleted", FileAccess.get_file_as_string(path),
		SCRIPT.replace("\telse:\n\t\tvelocity.x = 1.0\n", "")) and all_passed


## Windows endings, spaces and a byte order mark are the file's own, and an edit keeps them.
static func _check_files_kept_as_written(server: EventSheetMCPServer) -> bool:
	var path: String = SUPPORT.own_path("gate_layout.gd")
	_write(path, SCRIPT)
	var row: String = _addresses(server, path)["else_if"]
	var wanted: String = SCRIPT.replace(ELSE_IF, "\telif health > 4:\n\t\tvelocity.x = 2.0\n")
	var windows: String = _edited_file(server, path, SCRIPT.replace("\n", "\r\n").to_utf8_buffer(), row).get_string_from_utf8()
	var spaces: String = _edited_file(server, path, SCRIPT.replace("\t", "    ").to_utf8_buffer(), row).get_string_from_utf8()
	var mark: PackedByteArray = PackedByteArray([0xEF, 0xBB, 0xBF])
	var marked: PackedByteArray = _edited_file(server, path, mark + SCRIPT.to_utf8_buffer(), row)
	var other_letters: PackedByteArray = "extends Node\n\n# caf".to_utf8_buffer() + PackedByteArray([0xE9, 0x0A])
	var untouched: PackedByteArray = _edited_file(server, path, other_letters, "0")
	return SUPPORT.pins("mcp_edit_gate_test", [
		["Windows endings stay", windows, wanted.replace("\n", "\r\n")],
		["spaces stay", spaces, wanted.replace("\t", "    ")],
		["a byte order mark stays", marked == mark + wanted.to_utf8_buffer(), true],
		["a file that is not UTF-8 is left alone", untouched == other_letters, true],
	])


static func _edited_file(server: EventSheetMCPServer, path: String, bytes: PackedByteArray, row: String) -> PackedByteArray:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	_call(server, "edit_row", {"path": path, "row": row, "text": IF_TEXT})
	return FileAccess.get_file_as_bytes(path)


## A script Godot already refused is still edited, and the answer says it does not load.
static func _check_already_broken(server: EventSheetMCPServer) -> bool:
	var path: String = SUPPORT.own_path("gate_broken.gd")
	var broken: String = "extends Node\n\nvar a: int = 1\n\n\nfunc _ready() -> void:\n\ta = nope\n"
	_write(path, broken)
	var commented: Dictionary = _payload(server, "comment", {"path": path, "text": "x"})
	var after_comment: String = FileAccess.get_file_as_string(path)
	_write(path, broken)
	var row: String = ""
	for entry: Dictionary in _payload(server, "read_sheet", {"path": path}).get("rows", []):
		row = str(entry.get("address")) if str(entry.get("kind")) == "event" else row
	var repaired: Dictionary = _payload(server, "edit_row", {"path": path, "row": row, "text": "a = 2\n"})
	return SUPPORT.pins("mcp_edit_gate_test", [
		["a comment still goes in", after_comment, broken + "\n# x\n"],
		["and the answer says the script does not load", [commented.get("loads"), commented.get("note")], [false,
			"Godot did not load this script before the edit either (line 7, `a = nope`: Identifier \"nope\" not declared in the current scope.), so the edit was not refused for that. It still does not load."]],
		["the edit that repairs it is told so", [repaired.get("loads"), str(repaired.get("note", "")).ends_with("It loads now.")], [true, true]],
		["and is written", FileAccess.get_file_as_string(path), broken.replace("nope", "2")],
	])


## A stored sheet is held to the script it writes.
static func _check_stored_sheet(server: EventSheetMCPServer) -> bool:
	var path: String = SUPPORT.own_path("gate_stored.tres")
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(SCRIPT)
	# The script's own first lines are the sheet's to write once it is stored.
	sheet.events.assign(sheet.events.filter(func(entry: Resource) -> bool: return not (entry is RawCodeRow)))
	ResourceSaver.save(sheet, path)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var row: String = _addresses(server, path)["else_if"]
	var bad: Dictionary = _call(server, "edit_row", {"path": path, "row": row, "text": "healht = 9\n"})
	var kept: bool = FileAccess.get_file_as_bytes(path) == bytes
	var good: Dictionary = _payload(server, "edit_row", {"path": path, "row": row, "text": IF_TEXT})
	var output: String = str(_payload(server, "compile_sheet", {"path": path}).get("output", ""))
	return SUPPORT.pins("mcp_edit_gate_test", [
		["an edit whose script would not load is refused", [bad["refused"], str(bad["text"]).contains("`healht = 9`: Identifier \"healht\" not declared")], [true, true]],
		["and the stored sheet is not saved", kept, true],
		["one that loads is saved", [good.get("saved"), good.get("loads")], [true, true]],
		["in the Else If it was sent for", output.contains("\telif health > 4:\n\t\tvelocity.x = 2.0\n\telse:\n"), true],
	])


## Through a live host a refused edit never reaches the tab, and an accepted one does what the file would.
static func _check_live(server: EventSheetMCPServer) -> bool:
	var path: String = SUPPORT.own_path("gate_live.gd")
	_write(path, SCRIPT)
	var row: String = _addresses(server, path)["else_if"]
	var head: String = _addresses(server, path)["if"]
	var tab: OneTab = OneTab.new()
	tab.sheet = EventSheetGDScriptImporter.new().import_external(path)
	server.live_host = tab
	var text_of: Callable = func() -> String: return str(EventSheetCompiler.echo(tab.sheet).get("output", ""))
	var bad: Dictionary = _call(server, "edit_row", {"path": path, "row": row, "text": "healht = 9\n"})
	var deleted: Dictionary = _call(server, "delete_row", {"path": path, "row": head})
	var after_refusals: Array = [bad["refused"], deleted["refused"], tab.edits, text_of.call() == SCRIPT]
	var good: Dictionary = _payload(server, "edit_row", {"path": path, "row": row, "text": IF_TEXT})
	server.live_host = null
	return SUPPORT.pins("mcp_edit_gate_test", [
		["refused edits are never handed to the tab", after_refusals, [true, true, 0, true]],
		["an accepted one is, once", [tab.edits, good.get("where"), good.get("loads")], [1, "editor", true]],
		["and lands in the Else If", text_of.call(), SCRIPT.replace(ELSE_IF, "\telif health > 4:\n\t\tvelocity.x = 2.0\n")],
		["the file waits for the person's save", FileAccess.get_file_as_string(path), SCRIPT],
	])


## The addresses of the rows these edits are sent for, by what each one is.
static func _addresses(server: EventSheetMCPServer, path: String) -> Dictionary:
	var ticks: Array = []
	var found: Dictionary = {}
	for row: Dictionary in _payload(server, "read_sheet", {"path": path}).get("rows", []):
		if str(row.get("kind")) == "variable" and str(row.get("name")) == "health":
			found["variable"] = row["address"]
		if str(row.get("kind")) == "event":
			if str((row["trigger"] as Dictionary).get("id")) == "OnReady":
				found["ready"] = row["address"]
			else:
				ticks.append(row["address"])
	found.merge({"if": ticks[1], "else_if": ticks[2], "else": ticks[3], "parent": ticks[4],
		"nested_if": "%s/0" % ticks[4], "nested_else": "%s/1" % ticks[4]})
	return found


## One tool call: {"refused", "text"}.
static func _call(server: EventSheetMCPServer, tool_name: String, arguments: Dictionary) -> Dictionary:
	var response: Dictionary = server.handle_message({"jsonrpc": "2.0", "id": 1, "method": "tools/call",
		"params": {"name": tool_name, "arguments": arguments}})
	var result: Dictionary = response.get("result", {})
	return {"refused": bool(result.get("isError", false)), "text": str((result.get("content", [{}]) as Array)[0].get("text", ""))}


static func _payload(server: EventSheetMCPServer, tool_name: String, arguments: Dictionary) -> Dictionary:
	var parsed: Variant = JSON.parse_string(str(_call(server, tool_name, arguments)["text"]))
	return parsed if parsed is Dictionary else {}


static func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

# Godot EventSheets - the MCP server's read_sheet says what a row is, and function bodies are rows.
#
# Pinned: an Else, an Or, an inverted and a switched-off condition, a loop, an event's own variables and
# comment, a trigger's parameters and source, and every function's rows with addresses the editing tools
# take back. And derived from the resources themselves: every stored property of every row resource
# changes the answer, unless it is on the short list of ones left out on purpose.
@tool
class_name McpReadSheetTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const ARGUMENTS := preload("res://addons/eventsheet/mcp/mcp_arguments.gd")
const SHEET_READ := preload("res://addons/eventsheet/mcp/mcp_sheet_read.gd")

const SCRIPT := """extends Node2D

var health: int = 5


func _ready() -> void:
	health = 5


func _process(delta: float) -> void:
	if health > 4 or health < 1:
		health = 2
	elif not is_inside_tree():
		health = 3
	else:
		health = 1
	for child in get_children():
		child.queue_free()


func take_damage(amount: int) -> int:
	# Never below nothing.
	health -= amount
	if health < 0:
		health = 0
	return health
"""


static func run() -> bool:
	ARGUMENTS.user_files_allowed = true
	var all_passed: bool = _check_every_property_answered()
	all_passed = _check_reading() and all_passed
	all_passed = _check_editing_function_rows() and all_passed
	ARGUMENTS.user_files_allowed = false
	return all_passed


## The resources a row is made of, and the value each property is moved to.
static func _check_every_property_answered() -> bool:
	var all_passed: bool = true
	var unanswered: PackedStringArray = PackedStringArray()
	var classes: Array = [EventRow, ACECondition, ACEAction, ACEParam, PickFilter, EventFunction, EventGroup, CommentRow,
		LocalVariable, RawCodeRow, SignalRow, EnumRow, MatchRow, MatchCase, CustomBlockRow, CollectionDeclRow,
		InnerClassRow, FunctionAnchorRow, EventAnchorRow, TimelineRow, TimelineStep, MomentBlockRow, MomentStepRow]
	for class_script: Script in classes:
		var class_id: String = str(class_script.get_global_name())
		var left_out: Array = SHEET_READ.LEFT_OUT.get(class_id, [])
		for property: Dictionary in (class_script.new() as Resource).get_property_list():
			var usage: int = int(property["usage"])
			var name: String = str(property["name"])
			if usage & PROPERTY_USAGE_STORAGE == 0 or usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0 or left_out.has(name):
				continue
			var fresh: Resource = class_script.new() as Resource
			var moved: Resource = fresh.duplicate(true)
			_move(moved, property)
			if JSON.stringify(SHEET_READ.row(fresh, "", SHEET_READ.new_context())) \
					== JSON.stringify(SHEET_READ.row(moved, "", SHEET_READ.new_context())):
				unanswered.append("%s.%s" % [class_id, name])
	all_passed = _check("stored row properties neither answered nor left out on purpose", ", ".join(unanswered), "") and all_passed
	return all_passed


static func _move(resource: Resource, property: Dictionary) -> void:
	var name: String = str(property["name"])
	var value: Variant = resource.get(name)
	match int(property["type"]):
		TYPE_BOOL:
			resource.set(name, not bool(value))
		TYPE_INT:
			resource.set(name, int(value) + 1)
		TYPE_FLOAT:
			resource.set(name, float(value) + 1.5)
		TYPE_STRING, TYPE_STRING_NAME:
			resource.set(name, "moved_value")
		TYPE_NODE_PATH:
			resource.set(name, NodePath("Moved"))
		TYPE_COLOR:
			resource.set(name, Color.RED)
		TYPE_DICTIONARY:
			var table: Dictionary = (value as Dictionary).duplicate()
			table["moved"] = 1
			resource.set(name, table)
		TYPE_PACKED_STRING_ARRAY:
			resource.set(name, PackedStringArray(["moved"]))
		TYPE_PACKED_INT32_ARRAY:
			resource.set(name, PackedInt32Array([7]))
		TYPE_ARRAY:
			var list: Array = (value as Array).duplicate()
			var element: Variant = "moved"
			if list.is_typed() and list.get_typed_script() != null:
				element = (list.get_typed_script() as Script).new()
			elif list.is_typed() and list.get_typed_builtin() == TYPE_OBJECT:
				element = CommentRow.new()
			list.append(element)
			resource.set(name, list)
		TYPE_OBJECT:
			var hint: String = str(property.get("class_name", property.get("hint_string", "")))
			resource.set(name, ACECondition.new() if hint == "ACECondition" else EventSheetResource.new())
		_:
			resource.set(name, "moved_value")


static func _check_reading() -> bool:
	var server: EventSheetMCPServer = EventSheetMCPServer.new()
	var path: String = _write("mcp_read.gd", SCRIPT)
	var read: Dictionary = _call(server, "read_sheet", {"path": path})
	var all_passed: bool = true
	var events: Array = (read.get("rows", []) as Array).filter(func(row: Dictionary) -> bool: return row["kind"] == "event")
	all_passed = _check("the events", events.size(), 5) and all_passed
	if events.size() != 5:
		return false
	all_passed = _check("an Or between conditions", [events[1].get("condition_mode"), events[2].get("else"), events[3].get("else")],
		["or", "else_if", "else"]) and all_passed
	all_passed = _check("an inverted condition", (((events[2]["conditions"] as Array)[0] as Dictionary).get("params") as Dictionary).get("expr"),
		"not is_inside_tree()") and all_passed
	all_passed = _check("what the loop goes over", ((events[4].get("picks", [{}]) as Array)[0] as Dictionary).get("collection_value"),
		"get_children()") and all_passed
	all_passed = _check("the sheet's words for an Else If", ((events[2].get("words", {}) as Dictionary).get("when", []) as Array).has("System: Else"),
		true) and all_passed
	var function: Dictionary = (read.get("functions", [{}]) as Array)[0]
	all_passed = _check("the function's address, return and rows",
		[function.get("address"), function.get("returns"), (function.get("rows", []) as Array).is_empty()],
		["fn:take_damage", "int", false]) and all_passed
	var first: Dictionary = (function.get("rows", [{}]) as Array)[0]
	all_passed = _check("its first row has an address and words", [first.get("address"), first.has("words")],
		["fn:take_damage/0", true]) and all_passed
	var explained: Dictionary = _call(server, "explain", {"path": path, "line": 23})
	all_passed = _check("explain names a row inside a function", str(explained.get("row")).begins_with("fn:take_damage/"), true) and all_passed
	return all_passed


static func _check_editing_function_rows() -> bool:
	var server: EventSheetMCPServer = EventSheetMCPServer.new()
	var path: String = _write("mcp_read_edit.gd", SCRIPT)
	var all_passed: bool = true
	var added: Dictionary = _call(server, "apply_snippet", {"path": path, "parent": "fn:take_damage", "position": 0, "text": "amount = maxi(amount, 0)"})
	all_passed = _check("statements go into a function", [added.has("error"), FileAccess.get_file_as_string(path).contains(
		"func take_damage(amount: int) -> int:\n\tamount = maxi(amount, 0)\n")], [false, true]) and all_passed
	var target: String = _address_holding(_call(server, "read_sheet", {"path": path}), "return")
	var edited: Dictionary = _call(server, "edit_row", {"path": path, "row": target, "text": "return maxi(health, 0)"})
	all_passed = _check("a row of a function is replaced", [edited.has("error"), FileAccess.get_file_as_string(path).contains("\treturn maxi(health, 0)\n")],
		[false, true]) and all_passed
	var commented: Dictionary = _call(server, "comment", {"path": path, "parent": "fn:take_damage", "position": 0, "text": "Damage first."})
	all_passed = _check("a comment goes into a function", [commented.get("added"), FileAccess.get_file_as_string(path).contains("\t# Damage first.\n")],
		["fn:take_damage/0", true]) and all_passed
	var deleted: Dictionary = _call(server, "delete_row", {"path": path, "row": "fn:take_damage/0"})
	all_passed = _check("a row of a function is deleted", [deleted.has("error"), FileAccess.get_file_as_string(path).contains("Damage first.")],
		[false, false]) and all_passed
	var before: String = FileAccess.get_file_as_string(path)
	for refused: Array in [["delete_row", {"row": "fn:take_damage"}], ["delete_row", {"row": "fn:nothing/0"}],
			["apply_snippet", {"parent": "fn:take_damage", "text": "func other() -> void:\n\tpass"}],
			["edit_row", {"row": "fn:take_damage/0", "text": "healht = 1"}]]:
		var arguments: Dictionary = (refused[1] as Dictionary).merged({"path": path})
		all_passed = _check("%s %s is refused and changes nothing" % [refused[0], str(refused[1])],
			[_call(server, str(refused[0]), arguments).has("error"), FileAccess.get_file_as_string(path) == before], [true, true]) and all_passed
	return all_passed


## The address of the function row whose words or code hold `word`.
static func _address_holding(read: Dictionary, word: String) -> String:
	var waiting: Array = ((read.get("functions", [{}]) as Array)[0] as Dictionary).get("rows", []).duplicate()
	while not waiting.is_empty():
		var row: Dictionary = waiting.pop_front()
		if JSON.stringify(row.get("actions", [])).to_lower().contains(word):
			return str(row["address"])
		waiting.append_array(row.get("sub_events", []) as Array)
	return ""


static func _write(file_name: String, text: String) -> String:
	var path: String = SUPPORT.own_path(file_name)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return path


static func _call(server: EventSheetMCPServer, tool_name: String, arguments: Dictionary) -> Dictionary:
	var response: Dictionary = server.handle_message({"jsonrpc": "2.0", "id": 1, "method": "tools/call",
		"params": {"name": tool_name, "arguments": arguments}})
	var result: Dictionary = response.get("result", {})
	var text: String = str(((result.get("content", [{}]) as Array)[0] as Dictionary).get("text", ""))
	if bool(result.get("isError", false)):
		return {"error": text}
	var parsed: Variant = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("mcp_read_sheet_test", label, actual, expected)

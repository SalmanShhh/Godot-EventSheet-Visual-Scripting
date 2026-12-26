# Godot EventSheets - the MCP server's rename says what it did, and never lets a name change its meaning.
#
# A new name that a function already has for something of its own is refused, naming the function: Godot
# loads `amount -= amount` without a word. And a name that is used but was not renamed is said to be
# used, with its rows.
@tool
class_name McpRenamesTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const ARGUMENTS := preload("res://addons/eventsheet/mcp/mcp_arguments.gd")
const TEST_NAME := "mcp_renames_test"

const SCRIPT := """extends Node2D

var health: int = 5
var other: Node2D
var armour: int = 1:
	set(value):
		armour = maxi(value, 0)


func _ready() -> void:
	health = 5


func _process(delta: float) -> void:
	if health > 5:
		position.x += delta


func hurt() -> void:
	var left: int = health - 1
	health = left


func each() -> void:
	for step: int in range(3):
		health += step


func wired() -> void:
	tree_exited.connect(func(why: int = 1) -> void: health = why)


func apart(amount: int) -> void:
	self.health = amount


func pick(found: Array) -> void:
	match found:
		[var one, _]:
			health -= one
		{"k": var held}:
			health -= held
		[var most] when most < health:
			pass


func far() -> void:
	other.speed = 1.0
	other.set("speed", 2.0)


signal hurt_by(who: Node)

const MOST := 5


class Part:
	var weight: int = 1

	func full() -> bool:
		return weight >= MOST
"""


static func run() -> bool:
	ARGUMENTS.user_files_allowed = true
	var server: EventSheetMCPServer = EventSheetMCPServer.new()
	var all_passed: bool = _check_taken_names(server)
	all_passed = _check_names_left(server) and all_passed
	ARGUMENTS.user_files_allowed = false
	return all_passed


## One rename of SCRIPT: the words of the refusal, or the bytes it left.
static func _renamed(server: EventSheetMCPServer, from: String, to: String, script: String = SCRIPT) -> String:
	var path: String = SUPPORT.own_path("renames.gd")
	McpEditGateTest._write(path, script)
	var answer: Dictionary = McpEditGateTest._call(server, "rename", {"path": path, "from": from, "to": to})
	if not bool(answer["refused"]):
		return FileAccess.get_file_as_string(path)
	return str(answer["text"]) if FileAccess.get_file_as_string(path) == script else "refused, but the file changed"


static func _taken(new_name: String, place: String, old_name: String = "health") -> String:
	return "%s is already a parameter or a variable of its own in %s, where %s is used: after this rename those lines would mean that one instead. Choose another name. Nothing was changed." % [new_name, place, old_name]


static func _check_taken_names(server: EventSheetMCPServer) -> bool:
	return SUPPORT.pins(TEST_NAME, [
		["a parameter's name", _renamed(server, "health", "delta"), _taken("delta", "_process")],
		["a local variable's name", _renamed(server, "health", "left"), _taken("left", "hurt")],
		["a loop variable's name", _renamed(server, "health", "step"), _taken("step", "each")],
		["a lambda parameter's name", _renamed(server, "health", "why"), _taken("why", "wired")],
		["a name bound in a list pattern", _renamed(server, "health", "one"), _taken("one", "pick")],
		["a name bound in a dictionary pattern", _renamed(server, "health", "held"), _taken("held", "pick")],
		["a name bound for a guard", _renamed(server, "health", "most"), _taken("most", "pick")],
		["a signal's name", _renamed(server, "health", "hurt_by"), "hurt_by is already declared in this script, where health is used. Choose another name. Nothing was changed."],
		["a name a class in the file has", _renamed(server, "MOST", "weight"), "weight is already declared in the class Part, where MOST is used. Choose another name. Nothing was changed."],
		["the name a variable's own set takes", _renamed(server, "armour", "value"), _taken("value", "the set or get of armour", "armour")],
		["a parameter beside self. alone is no clash", _renamed(server, "health", "amount"), SCRIPT.replace("health", "amount")],
		["a name nobody has", _renamed(server, "health", "life"), SCRIPT.replace("health", "life")],
	])


static func _check_names_left(server: EventSheetMCPServer) -> bool:
	var path: String = SUPPORT.own_path("renames_left.gd")
	McpEditGateTest._write(path, SCRIPT.replace("var other", "var speed: float = 3.0\nvar other"))
	var done: Dictionary = McpEditGateTest._payload(server, "rename", {"path": path, "from": "speed", "to": "pace"})
	var clean: Dictionary = McpEditGateTest._payload(server, "rename", {"path": path, "from": "health", "to": "life"})
	return SUPPORT.pins(TEST_NAME, [
		["a name only another object has", _renamed(server, "speed", "pace"),
			"speed is used here only on another object or in quotes: other.speed (row fn:far/0), \"speed\" (row fn:far/0). rename leaves those as they are; change them with edit_row. Nothing was changed."],
		["a parameter", _renamed(server, "amount", "points").begins_with("amount is named here, but it is not a variable or function of this sheet, which is what rename changes: amount (row fn:apart"), true],
		["a member of a class in the file", _renamed(server, "weight", "mass").begins_with("weight is named here, but it is not a variable or function of this sheet"), true],
		["a trigger's own function", _renamed(server, "_ready", "start").begins_with("_ready is named here, but it is not a variable or function of this sheet"), true],
		["a name that is not there", _renamed(server, "mana", "magic"), "mana is not named anywhere on this sheet."],
		["words that are no name", _renamed(server, "a(b", "c"), "\"a(b\" is not the name of a variable or function."],
		["what a rename left is said with its row", [done.get("places"), done.get("left"), done.get("left_note")],
			[1.0, 2.0, "Left as written, because they are on another object or in quotes: other.speed (row fn:far/0), \"speed\" (row fn:far/0). If one of them means the name you changed, change it with edit_row."]],
		["and nothing is said when none was", [clean.get("left"), clean.has("left_note")], [0.0, false]],
	])

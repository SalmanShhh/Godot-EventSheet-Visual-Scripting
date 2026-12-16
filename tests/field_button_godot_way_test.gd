@tool
extends RefCounted

# A new Field button writes Godot's own Inspector button, a Callable variable beside the field, and an
# old file's `# @inspector_action` line still opens, draws and saves back byte for byte.

const SUPPORT := preload("res://tests/support.gd")
const P := "field_button_godot_way_test"
const VARIABLES := preload("res://addons/eventsheet/editor/dock/variables_manager.gd")
const OLD_FILE := "@tool\nextends Node\n\n# @inspector_action reroll_stats Reroll\n@export var seed_value: int = 5\n\nfunc reroll_stats() -> void:\n\tpass\n"


static func run() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	sheet.tool_mode = true
	var field: LocalVariable = LocalVariable.new()
	field.name = "seed_value"
	field.type_name = "int"
	field.default_value = 5
	field.exported = true
	sheet.events.append(field)
	var button: LocalVariable = LocalVariable.new()
	button.name = VARIABLES.field_button_variable_name("reroll_stats")
	button.type_name = "Callable"
	button.default_value = "reroll_stats"
	button.expression_default = true
	button.exported = true
	button.attributes = {"tool_button": VARIABLES.field_button_attribute({"function": "reroll_stats", "label": "Reroll"})}
	sheet.events.append(button)
	var output: String = SUPPORT.compile_output(sheet)
	var written: String = ""
	for line: String in output.split("\n"):
		if line.contains("export_tool_button"):
			written = line
	var back: String = SUPPORT.reemit(OLD_FILE, "user://field_button_godot_way_old.gd")
	return SUPPORT.pins(P, [
		["the button is Godot's own annotation on a typed Callable", written,
			"@export_tool_button(\"Reroll\") var _reroll_stats_button: Callable = reroll_stats"],
		["no decor line is written for a new button", output.contains("@inspector_action"), false],
		["an old file with the decor line saves back byte for byte", back, OLD_FILE],
	])

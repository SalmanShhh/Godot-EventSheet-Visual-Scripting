@tool
extends RefCounted

# Run now asks a chore's questions before it runs: the variables shown in the Inspector, each as one box,
# filled with what was used last time. What is asked, what the boxes mean and what is remembered are
# all static, so they are held here without a window.

const SUPPORT := preload("res://tests/support.gd")
const P := "ask_values_window_test"


static func _variable(variable_name: String, type_name: String, default_value: Variant, exported: bool, as_code: bool = false) -> LocalVariable:
	var variable: LocalVariable = LocalVariable.new()
	variable.name = variable_name
	variable.type_name = type_name
	variable.default_value = default_value
	variable.exported = exported
	variable.expression_default = as_code
	return variable


static func run() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "EditorScript"
	sheet.tool_mode = true
	sheet.events.append(_variable("prefix", "String", "Crate", true))
	sheet.events.append(_variable("start_number", "int", 1, true))
	sheet.events.append(_variable("shout", "bool", false, true))
	sheet.events.append(_variable("spacing", "float", 0.5, true))
	sheet.events.append(_variable("hidden_counter", "int", 0, false))
	sheet.events.append(_variable("origin", "Vector2", "Vector2.ZERO", true, true))
	var grouped: EventGroup = EventGroup.new()
	grouped.events.append(_variable("suffix", "String", "_old", true))
	sheet.events.append(grouped)
	var asked: Array[Dictionary] = EventSheetAskValuesWindow.questions_for(sheet)
	var names: PackedStringArray = PackedStringArray()
	for question: Dictionary in asked:
		names.append("%s:%s" % [question["name"], question["type"]])
	var plain: EventSheetResource = EventSheetResource.new()
	plain.events.append(_variable("hidden_counter", "int", 0, false))
	var store: String = SUPPORT.own_path("ask_values.cfg")
	EventSheetAskValuesWindow.store_path = store
	var script_path: String = "res://tools/rename_selection.gd"
	var before: Dictionary = EventSheetAskValuesWindow.recall(script_path)
	EventSheetAskValuesWindow.remember(script_path, {"prefix": "Barrel", "start_number": 7})
	EventSheetAskValuesWindow.remember("res://tools/other.gd", {"prefix": "Other"})
	var after: Dictionary = EventSheetAskValuesWindow.recall(script_path)
	var prefix_question: Dictionary = asked[0]
	var start_question: Dictionary = asked[1]
	var shout_question: Dictionary = asked[2]
	EventSheetAskValuesWindow.store_path = "user://eventforge_tool_values.cfg"
	return SUPPORT.pins(P, [
		["the questions are the variables shown in the Inspector that a box can answer", ",".join(names), "prefix:String,start_number:int,shout:bool,spacing:float,suffix:String"],
		["a chore with none is not asked", EventSheetAskValuesWindow.questions_for(plain).size(), 0],
		["a name reads as words", EventSheetAskValuesWindow.label_for("start_number"), "Start number"],
		["an int box reads a number", EventSheetAskValuesWindow.value_from_text("int", "12", 1), 12],
		["and keeps the fallback when the text is not one", EventSheetAskValuesWindow.value_from_text("int", "twelve", 1), 1],
		["a float box reads a decimal", EventSheetAskValuesWindow.value_from_text("float", "0.25", 1.0), 0.25],
		["a text box keeps its words", EventSheetAskValuesWindow.value_from_text("String", "Crate", ""), "Crate"],
		["nothing is remembered before the first run", before.size(), 0],
		["what was answered is remembered per tool", after, {"prefix": "Barrel", "start_number": 7}],
		["the box starts with what was used last time", EventSheetAskValuesWindow.starting_value(prefix_question, after), "Barrel"],
		["and an int starts as a number", EventSheetAskValuesWindow.starting_value(start_question, after), 7],
		["the first time it starts with the variable's own value", EventSheetAskValuesWindow.starting_value(prefix_question, {}), "Crate"],
		["a remembered value of the wrong type is not used", EventSheetAskValuesWindow.starting_value(shout_question, {"shout": "yes"}), false],
	])

# Godot EventSheets - what the Add Variable window must not lose or let through: a variable kept by one
# event reaches the script, a name the script already uses is refused, so is a value the type cannot
# hold, and a function that needs arguments is not offered to On change.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const NAMES := preload("res://addons/eventsheet/editor/taken_names.gd")


static func run() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	sheet.variables = {"armor": {"type": "int", "default": 1}}
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	var near: LocalVariable = LocalVariable.new()
	near.name = "near"
	near.type_name = "int"
	near.default_value = 3
	near.description = "How close counts."
	event.local_variables.append(near)
	var comment: CommentRow = CommentRow.new()
	comment.text = "body"
	event.actions.append(comment)
	sheet.events.append(event)
	var output: String = SUPPORT.compile_output(sheet, SUPPORT.own_path("kept_by_event.gd"))
	var taken: Dictionary = NAMES.of(sheet)
	var ok: bool = SUPPORT.pins("add_variable_fixes_test", [
		["a variable kept by one event is written in its function, with its line", output.contains("\t## How close counts.\n\tvar near: int = 3\n"), true],
		["and the script opened again is written the same", SUPPORT.reemit(output, SUPPORT.own_path("kept_again.gd")) == output, true],
		["a name already declared is refused", NAMES.problem("armor", taken, "Node2D"), "\"armor\" is already a variable here - pick another name."],
		["so is a member of the class", NAMES.problem("position", taken, "Node2D"), "\"position\" is built into Godot - pick another name."],
		["so is a GDScript word", NAMES.problem("func", taken, "Node2D"), "\"func\" is a GDScript word - pick another name."],
		["so is a name with a space", NAMES.problem("my speed", taken, "Node2D"), "Use letters, digits and underscores, not starting with a digit."],
		["a free name passes", NAMES.problem("max_speed", taken, "Node2D"), ""],
	])
	var takes: EventFunction = EventFunction.new()
	takes.function_name = "take_damage"
	var amount: ACEParam = ACEParam.new()
	amount.id = "amount"
	amount.type_name = "int"
	takes.params.append(amount)
	var plain: EventFunction = EventFunction.new()
	plain.function_name = "refresh"
	sheet.functions.append(takes)
	sheet.functions.append(plain)
	var host: Node = Node.new()
	var dialog: EventSheetVariableDialog = EventSheetVariableDialog.new()
	dialog.init_dialog(host)
	dialog.set_sheet_provider(func() -> EventSheetResource: return sheet)
	dialog.open_for_edit("global", {}, "hp", "int", "100", false, "Add variable")
	dialog._default_edit.text = "12.5"
	var fraction: String = dialog.value_problem("int")
	dialog._default_edit.text = "12"
	ok = SUPPORT.pins("add_variable_fixes_test", [
		["a fraction is not a whole number", fraction, "A whole number, like 12."],
		["a whole number is", dialog.value_problem("int"), ""],
		["On change cannot call a function that needs arguments", EventSheetVariableDialog.needs_arguments(sheet, "take_damage"), true],
		["one without arguments it can", EventSheetVariableDialog.needs_arguments(sheet, "refresh"), false],
	]) and ok
	host.free()
	return ok

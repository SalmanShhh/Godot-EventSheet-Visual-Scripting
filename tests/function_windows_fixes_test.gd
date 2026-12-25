# Godot EventSheets - the Create Function and parameter windows: a name the script or Godot already
# uses is refused, renaming a parameter or a function renames what says it, and the parameter window
# offers every type Add Variable does.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "CharacterBody2D"
	sheet.variables = {"health": {"type": "int", "default": 100}}
	var died: SignalRow = SignalRow.new()
	died.signal_name = "died"
	sheet.events.append(died)
	var parent: Node = Node.new()
	var dialog: EventSheetFunctionDialog = EventSheetFunctionDialog.new()
	dialog.init_dialog(parent)
	dialog.set_sheet_provider(func() -> EventSheetResource: return sheet)
	var said: Array = []
	for typed: String in ["health", "died", "move_and_slide", "func", "take_hit"]:
		dialog.open()
		dialog._name_edit.text = typed
		said.append(str(dialog.build_function_data().get("problem", "")).is_empty())
	var body: RawCodeRow = RawCodeRow.new()
	body.code = "health -= amount\nother.amount = amount\nprint(\"amount\") # the player's amount\nprint(amount)"
	var takes: EventFunction = EventFunction.new()
	takes.function_name = "take_damage"
	takes.events.append(body)
	EventSheetRefactor.rename_in_function(takes, "amount", "damage")
	var params: EventSheetParamDialog = EventSheetParamDialog.new()
	params.init_dialog(parent)
	params.open_for_new_param(takes)
	var opened: Array = [params._dialog.ok_button_text, params._dialog.get_ok_button().disabled, params._problem_label.visible]
	params._name_edit.text = "from"
	params.pick_type("Node2D")
	var emitted: Array = []
	params.param_confirmed.connect(func(data: Dictionary) -> void: emitted.append(data))
	params._on_confirmed()
	parent.free()
	return SUPPORT.pins("function_windows_fixes_test", [
		["a variable, a signal, a built-in method and a word are refused; a free name is not", said, [false, false, false, false, true]],
		["a renamed parameter is renamed where the body says it, not in quotes or on another object", body.code,
			"health -= damage\nother.amount = damage\nprint(\"amount\") # the player's damage\nprint(damage)"],
		["a new parameter opens with Add, off, and nothing said", opened, ["Add", true, false]],
		["a node type can be asked for", emitted.map(func(data: Dictionary) -> String: return str(data["type_name"])), ["Node2D"]],
	])

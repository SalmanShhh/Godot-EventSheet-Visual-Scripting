# Godot EventSheets - what the parameters window refuses to write. A box emptied where the row needs something, and a
# comma that would write two values where one is asked for, are said under the box with Done off. Every row the editor
# offers is opened on its own defaults and none of them is refused.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const TYPED := preload("res://addons/eventsheet/editor/ace_dialog/typed_slot.gd")
const NAME := "window_refused_values_test"


static func run() -> bool:
	var sheet: EventSheetResource = SUPPORT.reopen("extends Node2D\n\nvar speed: float = 1.0\nvar bag: Array = []\n\n\nfunc f():\n\tpass\n")
	sheet.external_source_path = SUPPORT.own_path("window_refused_values.gd")
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(sheet)
	var pins: Array = []
	pins.append_array(_every_default(dock))
	pins.append_array(_in_the_window(dock))
	pins.append_array(_in_a_verb_of_a_project(dock))
	pins.append_array(_in_the_value_editor(dock))
	pins.append_array(_in_a_block(dock))
	dock.free()
	return SUPPORT.pins(NAME, pins)


static func _every_default(dock: EventSheetDock) -> Array:
	var refused: PackedStringArray = PackedStringArray()
	var asked: int = 0
	for definition: ACEDefinition in dock._ace_registry.get_all_definitions():
		var template: String = str(definition.metadata.get("codegen_template", ""))
		for entry: Variant in definition.parameters:
			var param: Dictionary = entry
			var value: String = str(param.get("default_value", ""))
			asked += 1
			if TYPED.writes_two_values(value) and not TYPED.takes_a_list(template, str(param.get("id", "")),
					str(param.get("hint", ""))):
				refused.append("%s/%s %s: %s" % [definition.provider_id, definition.id, param.get("id"), value])
	return [
		["defaults were read", asked > 3000, true],
		["no default is read as two values", Array(refused.slice(0, 12)), []],
		["where a comma is read as two", ["1,5", "1, 2", "(1, 2)", "[1, 2]", "\"a,b\"", "f(a, b)", "1 # a, b"]
			.map(func(text: String) -> bool: return TYPED.writes_two_values(text)),
			[true, true, false, false, false, false, false]],
	]


static func _in_the_window(dock: EventSheetDock) -> Array:
	var dialog: ACEParamsDialog = dock._ace_params
	var written: Array = []
	dialog.params_confirmed.connect(func(_definition: ACEDefinition, values: Dictionary, _context: Dictionary) -> void:
		written.append(values.duplicate(true)))
	var wait: ACEDefinition = dock._ace_registry.find_definition("Core", "Wait")
	var effect: ACEDefinition = dock._ace_registry.find_definition("ScreenFx", "method:set_screen_effect")
	var blank: String = "%s cannot be left blank - the row has nothing to write."
	var pins: Array = []
	for entry: Array in [
		["Wait emptied", wait, "seconds", "", blank % "Seconds"],
		["Wait given a decimal comma", wait, "seconds", "1,5", "Write 1.5 with a point. A comma here writes two values."],
		["Wait given two names", wait, "seconds", "speed, speed", "Seconds takes one value. The comma here writes two."],
		["a screen effect's strength emptied", effect, "strength", "", blank % "Strength"],
		["a screen effect's strength with a comma", effect, "strength", "0,5", "Write 0.5 with a point. A comma here writes two values."],
	]:
		written.clear()
		dialog.open_with_values(entry[1], {"mode": "append_action"}, {})
		_type_into(dialog, entry[2], entry[3])
		dialog._on_confirmed()
		var note: EventSheetPopupUI.StateNote = (dialog._rows[entry[2]] as Dictionary)["note"]
		pins.append(["%s is not written, is marked, and Done is off" % entry[0],
			[written.size(), note.text if note.visible else "", dialog._dialog.get_ok_button().disabled], [0, entry[4], true]])
		pins.append(["%s stays as typed" % entry[0], str(dialog._fields[entry[2]].get("text")), entry[3]])
		_type_into(dialog, entry[2], "1.5")
		pins.append(["%s: Done is on once there is one value" % entry[0], dialog._dialog.get_ok_button().disabled, false])
	# A list verb writes the sheet's own variable: where its type says the method needs the argument, blank is refused.
	var append: ACEDefinition = dock._ace_registry.find_definition("Core", "ArrayAppend")
	dialog.open_with_values(append, {"mode": "append_action"}, {"var_name": "bag"})
	_type_into(dialog, "value", "")
	pins.append(["Add to a list with nothing to add is refused", TYPED.refusal(dialog, "value").is_empty(), false])
	ACEParamsDialog._remembered_values.erase(append.id)
	dialog.open_with_values(wait, {"mode": "replace_action"}, {"seconds": "1.0, false"})
	_type_into(dialog, "seconds", "2.0, false")
	pins.append(["a row that already held two values may be given two", TYPED.refusal(dialog, "seconds"), {}])
	# Batch edit: a box whose "all" tick is off is not written, so what it holds keeps nothing off.
	written.clear()
	dialog.open_with_values(wait, {"mode": "batch_edit_params", "batch_count": 2, "batch_kind": "action"}, {"seconds": "1.0"})
	_type_into(dialog, "seconds", "")
	pins.append(["an emptied box that is ticked keeps Done off", dialog._dialog.get_ok_button().disabled, true])
	var tick: CheckBox = dialog._batch_apply_checks["seconds"]
	tick.button_pressed = false
	tick.toggled.emit(false)
	var quiet: EventSheetPopupUI.StateNote = (dialog._rows["seconds"] as Dictionary)["note"]
	pins.append(["unticked, Done is on and nothing is said", [dialog._dialog.get_ok_button().disabled, quiet.visible], [false, false]])
	dialog._on_confirmed()
	pins.append(["and Done goes through", written.size(), 1])
	# What was not written is not remembered: the next new row opens with the default, not the empty or broken box.
	for held: String in ["", "1 +"]:
		ACEParamsDialog._remembered_values.erase(wait.id)
		EventSheetRecentParamValues.reset_for_tests()
		dialog.open_with_values(wait, {"mode": "batch_edit_params", "batch_count": 2, "batch_kind": "action"}, {"seconds": "1.0"})
		_type_into(dialog, "seconds", held)
		tick = dialog._batch_apply_checks["seconds"]
		tick.button_pressed = false
		tick.toggled.emit(false)
		dialog._on_confirmed()
		pins.append(["unticked '%s' is not remembered" % held,
			(ACEParamsDialog._remembered_values[wait.id] as Dictionary).has("seconds"), false])
		pins.append(["nor listed as a recent value '%s'" % held,
			EventSheetRecentParamValues.recent_for(wait.provider_id, wait.id, "seconds").has(held), false])
		dialog.open_with_values(wait, {"mode": "append_action"}, {})
		pins.append(["the next new row opens ready after '%s'" % held, dialog._dialog.get_ok_button().disabled, false])
	# A number dragged by its name is heard like a typed one: the Code line, Done and what Done writes.
	written.clear()
	dialog.open_with_values(wait, {"mode": "append_action"}, {})
	_type_into(dialog, "seconds", "")
	EventSheetNumberScrub.write_value(dialog._fields["seconds"], "7.5")
	pins.append(["after a drag Done is on again", dialog._dialog.get_ok_button().disabled, false])
	pins.append(["after a drag the Code line has the dragged number", dialog._help_strip.code_line.edit.text.contains("7.5"), true])
	dialog._on_confirmed()
	pins.append(["and Done writes it", str(written[0]["seconds"]) if not written.is_empty() else "refused", "7.5"])
	ACEParamsDialog._remembered_values.erase(wait.id)
	for held: String in ["", "1,5"]:
		written.clear()
		dialog.open_with_values(wait, {"mode": "replace_action"}, {"seconds": held})
		var off: bool = dialog._dialog.get_ok_button().disabled
		dialog._on_confirmed()
		pins.append(["a row that held '%s' closes unchanged" % held,
			[off, str(written[0]["seconds"]) if not written.is_empty() else "refused"], [false, held]])
	# A value the verb has its own default for, and a list, take what they took.
	for entry: Array in [
		["Core", "PrintLog", "message", ""], ["Core", "PrintLog", "message", "\"a\", 2"],
		["Core", "Choose", "values", "4, 5"], ["Core", "CanvasItemDrawLine", "width", ""],
		["Core", "VibrateHandheld", "milliseconds", ""],
	]:
		written.clear()
		var definition: ACEDefinition = dock._ace_registry.find_definition(entry[0], entry[1])
		dialog.open_with_values(definition, {"mode": "append_action"}, {})
		_type_into(dialog, entry[2], entry[3])
		pins.append(["%s takes '%s'" % [entry[1], entry[3]], TYPED.refusal(dialog, entry[2]), {}])
	# A value remembered from a row of another sheet may name what this one does not have: that box opens on its
	# default, and a name the sheet does have is kept.
	ACEParamsDialog._remembered_values[effect.id] = {"on": "toggled_on", "strength": "speed", "angle": "aim * 2.0"}
	dialog.open_with_values(effect, {"mode": "append_action"}, {})
	pins.append(["a new row forgets the names this sheet lacks",
		[str(dialog._extract_value(dialog._fields["on"])), str(dialog._extract_value(dialog._fields["strength"])),
			str(dialog._extract_value(dialog._fields["angle"])), dialog._dialog.get_ok_button().disabled],
		["true", "speed", "30.0", false]])
	for id: String in [wait.id, effect.id, "PrintLog", "Choose", "CanvasItemDrawLine", "VibrateHandheld"]:
		ACEParamsDialog._remembered_values.erase(id)
	dialog._dialog.hide()
	return pins


## A verb somebody made for their own game may take several values in one box, and says so by where it writes them and
## by the default it gives.
static func _in_a_verb_of_a_project(dock: EventSheetDock) -> Array:
	var dialog: ACEParamsDialog = dock._ace_params
	var pins: Array = []
	for entry: Array in [
		["spawn", "$Waves.spawn(Vector2({at}), [{kinds}])", {"at": "100, 200", "kinds": "1, 2, 3"}, "kinds", "4, 5", false],
		["spawn at", "$Waves.spawn(Vector2({at}), [{kinds}])", {"at": "100, 200", "kinds": "1, 2, 3"}, "at", "1,5", false],
		["a default alone", "$Waves.paint(1, {cells})", {"cells": "3, 4"}, "cells", "5, 6", false],
		["an array with one default", "$Waves.set_all([{kinds}])", {"kinds": "1"}, "kinds", "1,5", false],
		["a vector with no default", "$Waves.go(Vector2i({cell}))", {"cell": ""}, "cell", "1, 5", false],
		["the end of an array", "$Waves.set_all([0, {rest}])", {"rest": "speed"}, "rest", "speed, speed", false],
		["all the arguments", "$Talk.say({lines_said})", {"lines_said": "\"hello\""}, "lines_said", "\"a\", \"b\"", false],
		["a number", "$Waves.wait_for({seconds})", {"seconds": "1.0"}, "seconds", "1,5", true],
		["one axis", "$Waves.go(Vector2({x}, {y}))", {"x": "1", "y": "2"}, "x", "1,5", true],
		["an index", "bag[{at}] = 1", {"at": "0"}, "at", "1, 5", true],
	]:
		var definition: ACEDefinition = ACEDefinition.new()
		definition.provider_id = "MyGame"
		definition.id = "Verb"
		definition.metadata["codegen_template"] = entry[1]
		for id: String in entry[2]:
			definition.parameters.append({"id": id, "display_name": id, "type": TYPE_STRING, "hint": "expression",
				"default_value": entry[2][id]})
		dialog.open_with_values(definition, {"mode": "append_action"}, {})
		var opened: Array = (entry[2] as Dictionary).keys().map(func(id: String) -> Dictionary: return TYPED.refusal(dialog, id))
		pins.append(["%s opens on its own defaults" % entry[0], opened.all(func(said: Dictionary) -> bool: return said.is_empty()), true])
		_type_into(dialog, entry[3], entry[4])
		pins.append(["%s given '%s' is refused" % [entry[0], entry[4]], not TYPED.refusal(dialog, entry[3]).is_empty(), entry[5]])
		ACEParamsDialog._remembered_values.erase(definition.id)
	# A function of the project's own offered as a verb takes its own parameters and no more.
	pins.append(["a function given two values for one", TYPED.takes_a_list("Talk.say({words})", "words", "",
		{"type": TYPE_STRING}, "Talk/method:say"), false])
	dialog._dialog.hide()
	return pins


static func _type_into(dialog: ACEParamsDialog, key: String, text: String) -> void:
	var box: Control = dialog._fields[key]
	box.set("text", text)
	if box is LineEdit:
		(box as LineEdit).text_changed.emit(text)
	else:
		(box as CodeEdit).text_changed.emit()


static func _in_the_value_editor(dock: EventSheetDock) -> Array:
	var row: ACEAction = ACEAction.new()
	row.provider_id = "Core"
	row.ace_id = "Wait"
	row.params = {"seconds": "1.0"}
	var pins: Array = []
	for entry: Array in [["", true], ["1,5", true], ["2.5", false], ["1.0", false]]:
		pins.append(["the value editor on the sheet and '%s'" % entry[0],
			not dock._inline_params.blocking_problem_of_edit(row, "seconds", entry[0]).is_empty(), entry[1]])
	return pins


class NumbersKind:
	extends EventSheetBlockKind

	func fields() -> Array[Dictionary]:
		return [{"id": "count", "type": TYPE_INT, "label": "Count"}, {"id": "on", "type": TYPE_BOOL, "label": "On"}]


static func _in_a_block(dock: EventSheetDock) -> Array:
	var blocks: Object = load("res://addons/eventsheet/editor/dock/custom_block_dialog.gd").new()
	blocks.init(dock)
	var kind: NumbersKind = NumbersKind.new()
	var block: CustomBlockRow = CustomBlockRow.new()
	block.fields = {"count": "lives", "on": "is_ready()"}
	blocks._open(kind, block)
	var pins: Array = []
	for entry: Array in [["count", "", true], ["count", "1,5", true], ["count", "max(1, 2)", false],
			["on", " ", true], ["on", "not speed", false], ["count", "lives", false]]:
		var box: LineEdit = blocks._field_controls[entry[0]]
		box.text = entry[1]
		box.text_changed.emit(entry[1])
		blocks._target_kind = kind
		pins.append(["a block's %s box holding '%s' turns the button off" % [entry[0], entry[1]],
			blocks._dialog.get_ok_button().disabled, entry[2]])
		box.text = "lives" if entry[0] == "count" else "is_ready()"
		box.text_changed.emit(box.text)
	blocks._field_controls["count"].text = ""
	blocks._apply()
	pins.append(["and applying it writes nothing", block.fields["count"], "lives"])
	blocks._dialog.hide()
	return pins

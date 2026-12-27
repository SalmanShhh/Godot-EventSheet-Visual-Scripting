# Godot EventSheets - the parameters window gives back what a row holds. A number or an on/off value may be a variable,
# a call or a number written to three places, and opening the row and pressing Done changes none of them. Every row the
# editor offers (builtin and shipped pack) is built in the window twice: on its own defaults, and with a variable name
# in each number and on/off value.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const NAME := "window_keeps_values_test"

## What an on/off value and a number may hold. Each is given back as the same text and the same type.
const BOOL_HELD: Array = ["true", "false", true, false, "smear", "is_ready()", "not smear", "", "1"]
const NUMBER_HELD: Array = ["0.08", "0.35", "0.25", "1", "1.0", "-3", "1e-3", "0.080", "speed", "max_speed()",
	" speed * 2 ", "", 0.08, 1, 1.0]


static func run() -> bool:
	var pins: Array = []
	pins.append_array(_every_row())
	pins.append_array(_the_literals())
	pins.append_array(_typed_in_the_box())
	pins.append_array(_done_on_a_sheet())
	pins.append_array(_an_emptied_box())
	pins.append_array(_boxes_that_stay_numbers())
	pins.append_array(_what_the_guide_says())
	return SUPPORT.pins(NAME, pins)


static func _dialog(parent: Node) -> ACEParamsDialog:
	var dialog: ACEParamsDialog = ACEParamsDialog.new()
	dialog.init_dialog(parent)
	return dialog


## What Done would write for each field, as _commit reads it.
static func _read(dialog: ACEParamsDialog) -> Dictionary:
	var values: Dictionary = {}
	for key: Variant in dialog._fields.keys():
		values[str(key)] = dialog._lens_rewritten(str(key), dialog._angled(str(key), dialog._extract_value(dialog._fields[key])))
	return values


static func _is_true_false(param: Dictionary) -> bool:
	var words: PackedStringArray = PackedStringArray()
	for option: Variant in param.get("options", []):
		words.append(str((option as Dictionary).get("key", "")) if option is Dictionary else str(option))
	words.sort()
	return words == PackedStringArray(["false", "true"])


static func _wanted_variable(param: Dictionary) -> String:
	if int(param.get("type", TYPE_NIL)) == TYPE_BOOL or _is_true_false(param):
		return "a_switch"
	return "an_amount" if int(param.get("type", TYPE_NIL)) in [TYPE_INT, TYPE_FLOAT] else ""


static func _every_row() -> Array:
	var sheet: EventSheetResource = SUPPORT.reopen("extends Node2D\n")
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(sheet)
	var parent: Node = Node.new()
	var dialog: ACEParamsDialog = _dialog(parent)
	var lost: PackedStringArray = PackedStringArray()
	var asked: int = 0
	var rows: int = 0
	var providers: Dictionary = {}
	for definition: ACEDefinition in dock._ace_registry.get_all_definitions():
		var defaults: Dictionary = {}
		var variables: Dictionary = {}
		for entry: Variant in definition.parameters:
			var param: Dictionary = entry
			var key: String = str(param.get("id", ""))
			var variable: String = _wanted_variable(param)
			if variable.is_empty():
				continue
			defaults[key] = param.get("default_value", "")
			variables[key] = variable
		if variables.is_empty():
			continue
		rows += 1
		providers[definition.provider_id] = true
		for held: Dictionary in [defaults, variables]:
			dialog._build_form(definition, held)
			var written: Dictionary = _read(dialog)
			for key: String in held:
				# A value the trigger hands over, and an empty default, are not a number or a switch yet.
				if str(held[key]).is_empty():
					continue
				asked += 1
				if str(written.get(key)) != str(held[key]):
					lost.append("%s/%s %s: %s became %s" % [definition.provider_id, definition.id, key, held[key], written.get(key)])
	print("  [%s] %d rows, %d numbers and switches read back" % [NAME, rows, asked])
	dialog.release()
	parent.free()
	dock.free()
	return [
		["rows with a number or a switch were read", rows > 300, true],
		["of the builtin vocabulary and of the packs", [providers.has("Core"), providers.size() > 40], [true, true]],
		["every row gives back what it held", Array(lost.slice(0, 12)), []],
		["and no other", lost.size(), 0],
	]


static func _definition(type: int, hint: String = "", options: Array = []) -> ACEDefinition:
	var definition: ACEDefinition = ACEDefinition.new()
	definition.provider_id = "Test"
	definition.id = "Held%d" % type
	definition.parameters = [{"id": "value", "type": type, "hint": hint, "options": options, "default_value": ""},
		{"id": "other", "type": TYPE_STRING, "default_value": "0"}]
	return definition


static func _the_literals() -> Array:
	var parent: Node = Node.new()
	var dialog: ACEParamsDialog = _dialog(parent)
	var pins: Array = []
	for entry: Array in [[TYPE_BOOL, BOOL_HELD, []], [TYPE_FLOAT, NUMBER_HELD, []], [TYPE_INT, NUMBER_HELD, []],
			[TYPE_STRING, ["true", "false", "smear"], ["true", "false"]]]:
		for held: Variant in entry[1]:
			dialog._build_form(_definition(entry[0], "", entry[2]), {"value": held})
			var written: Variant = _read(dialog)["value"]
			pins.append(["%s held %s (%s) is given back" % [type_string(entry[0]), var_to_str(held), type_string(typeof(held))],
				var_to_str(written), var_to_str(held)])
	dialog.release()
	parent.free()
	return pins


## A value typed into the box keeps the type the old box gave a literal; anything else is the text.
static func _typed_in_the_box() -> Array:
	var parent: Node = Node.new()
	var dialog: ACEParamsDialog = _dialog(parent)
	var pins: Array = []
	for entry: Array in [
		[TYPE_BOOL, "true", "false", false], [TYPE_BOOL, "true", "smear", "smear"],
		[TYPE_FLOAT, "0.5", "0.08", 0.08], [TYPE_FLOAT, "0.5", "speed", "speed"], [TYPE_FLOAT, "0.5", "5", "5"],
		[TYPE_INT, "1", "7", 7], [TYPE_INT, "1", "0.5", "0.5"],
	]:
		dialog._build_form(_definition(entry[0]), {"value": entry[1]})
		dialog._fields["value"].set("text", entry[2])
		pins.append(["%s: %s typed over %s" % [type_string(entry[0]), entry[2], entry[1]],
			var_to_str(_read(dialog)["value"]), var_to_str(entry[3])])
	dialog.release()
	parent.free()
	return pins


## Through the window's own Done, with a sheet to check against: an untouched row is written as it was, and a wrong
## word in an on/off or number box is refused the way an expression is.
static func _done_on_a_sheet() -> Array:
	var sheet: EventSheetResource = SUPPORT.reopen("extends Node2D\n\nvar smear: bool = true\nvar reach: float = 0.08\n\n\nfunc f():\n\tpass\n")
	sheet.external_source_path = SUPPORT.own_path("window_keeps_values.gd")
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(sheet)
	var dialog: ACEParamsDialog = dock._ace_params
	var definition: ACEDefinition = dock._ace_registry.find_definition("ScreenFx", "method:keep_sharp")
	var written: Array = []
	var capture: Callable = func(_definition: ACEDefinition, values: Dictionary, _context: Dictionary) -> void:
		written.append(values.duplicate(true))
	dialog.params_confirmed.connect(capture)
	var pins: Array = []
	for entry: Array in [["smear", "smear"], ["not smear", "not smear"], [false, false], ["true", "true"]]:
		written.clear()
		dialog.open_with_values(definition, {"mode": "append_action"}, {"box": "$Hud", "on": entry[0]})
		dialog._on_confirmed()
		pins.append(["Done writes %s as it was held" % var_to_str(entry[0]),
			var_to_str(written[0]["on"]) if not written.is_empty() else "refused", var_to_str(entry[1])])
	written.clear()
	dialog.open_with_values(definition, {"mode": "append_action"}, {"box": "$Hud", "on": "true"})
	var box: LineEdit = dialog._fields["on"]
	box.text = "ture"
	box.text_changed.emit(box.text)
	dialog._on_confirmed()
	pins.append(["a wrong word in an on/off box is not written", written.size(), 0])
	box.text = "smear"
	box.text_changed.emit(box.text)
	dialog._on_confirmed()
	pins.append(["and a variable typed over it is", written[0]["on"] if not written.is_empty() else "refused", "smear"])
	dock.free()
	return pins


## A number or an on/off box that was emptied has nothing to write: it is said under the box, and Done is off until
## there is a value again. A row that already held an empty value may be closed as it was.
static func _an_emptied_box() -> Array:
	var sheet: EventSheetResource = SUPPORT.reopen("extends Node2D\n\nvar smear: bool = true\nvar speed: float = 1.0\n\n\nfunc f():\n\tpass\n")
	sheet.external_source_path = SUPPORT.own_path("window_emptied_box.gd")
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(sheet)
	var dialog: ACEParamsDialog = dock._ace_params
	var written: Array = []
	dialog.params_confirmed.connect(func(_definition: ACEDefinition, values: Dictionary, _context: Dictionary) -> void:
		written.append(values.duplicate(true)))
	var pins: Array = []
	var blur: ACEDefinition = dock._ace_registry.find_definition("ScreenFx", "method:pulse_radial_blur")
	var sharp: ACEDefinition = dock._ace_registry.find_definition("ScreenFx", "method:keep_sharp")
	for entry: Array in [
		["a new row's number", blur, "append_action", {}, "seconds", "Seconds", "0.5", 0.5],
		["a new row's switch", sharp, "append_action", {}, "on", "On", "smear", "smear"],
		["a number of a row in the sheet", blur, "replace_action", {"seconds": "speed"}, "seconds", "Seconds", "0.5", 0.5],
		["a switch of a row in the sheet", sharp, "replace_action", {"on": true}, "on", "On", "false", false],
		["a provider's own whole number", _definition(TYPE_INT), "append_action", {"value": 1}, "value", "value", "7", 7],
		["a provider's own switch", _definition(TYPE_BOOL), "append_action", {"value": true}, "value", "value", "false", false],
		["a number of several rows", blur, "batch_edit_params", {"seconds": 0.3}, "seconds", "Seconds", "0.5", 0.5],
	]:
		written.clear()
		dialog.open_with_values(entry[1], {"mode": entry[2]}, entry[3])
		for blank: String in ["", "  "]:
			_type_into(dialog, entry[4], blank)
			dialog._on_confirmed()
			pins.append(["%s emptied (%d spaces) is not written, is marked, and Done is off" % [entry[0], blank.length()],
				[written.size(), _said_under(dialog, entry[4]), dialog._dialog.get_ok_button().disabled],
				[0, "%s cannot be left blank - the row has nothing to write." % entry[5], true]])
		_type_into(dialog, entry[4], entry[6])
		pins.append(["%s: Done is on and nothing is marked once there is a value" % entry[0],
			[dialog._dialog.get_ok_button().disabled, _said_under(dialog, entry[4])], [false, ""]])
		dialog._on_confirmed()
		pins.append(["%s: the value is written" % entry[0],
			var_to_str(written[0][entry[4]]) if not written.is_empty() else "refused", var_to_str(entry[7])])
	for entry: Array in [[blur, "seconds", "replace_action"], [sharp, "on", "replace_action"], [blur, "seconds", "batch_edit_params"]]:
		written.clear()
		dialog.open_with_values(entry[0], {"mode": entry[2]}, {entry[1]: ""})
		var off: bool = dialog._dialog.get_ok_button().disabled
		dialog._on_confirmed()
		pins.append(["%s that held an empty %s gives it back" % [entry[2], entry[1]],
			[off, var_to_str(written[0][entry[1]]) if not written.is_empty() else "refused"], [false, "\"\""]])
		# What the last window wrote is where a new row starts, and an empty value is not a start.
		written.clear()
		dialog.open_with_values(entry[0], {"mode": "append_action"}, {})
		dialog._on_confirmed()
		pins.append(["a new row after it does not write the empty %s" % entry[1], written.size(), 0])
	ACEParamsDialog._remembered_values.erase(blur.id)
	ACEParamsDialog._remembered_values.erase(sharp.id)
	for type: int in [TYPE_INT, TYPE_BOOL]:
		ACEParamsDialog._remembered_values.erase(_definition(type).id)
	dialog._dialog.hide()
	dock.free()
	return pins


static func _type_into(dialog: ACEParamsDialog, key: String, text: String) -> void:
	var box: Control = dialog._fields[key]
	box.set("text", text)
	if box is LineEdit:
		(box as LineEdit).text_changed.emit(text)
	else:
		(box as CodeEdit).text_changed.emit()


static func _said_under(dialog: ACEParamsDialog, key: String) -> String:
	var note: EventSheetPopupUI.StateNote = (dialog._rows[key] as Dictionary)["note"]
	return note.text if note.visible else ""


class NumbersKind:
	extends EventSheetBlockKind

	func fields() -> Array[Dictionary]:
		return [{"id": "count", "type": TYPE_INT}, {"id": "rate", "type": TYPE_FLOAT}, {"id": "on", "type": TYPE_BOOL}]


## A shader's dial and a block's own field keep their number boxes, and a box nobody moved gives back the row's value:
## not the value rounded to the box's step. A name in a block's number field is typed text.
static func _boxes_that_stay_numbers() -> Array:
	var parent: Node = Node.new()
	var dialog: ACEParamsDialog = _dialog(parent)
	var pins: Array = []
	for held: String in ["0.35", "0.12345", "7"]:
		dialog._form_values = {"value": held}
		dialog._fields.clear()
		var control: Control = dialog._create_dial_number_field("value", held, {"type": "float", "range": {"from": 0.0, "to": 1.0, "step": 0.1}})
		pins.append(["a dial holding %s gives it back" % held, str(dialog._extract_value(dialog._fields["value"])), held])
		control.free()
	dialog.release()
	parent.free()
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(SUPPORT.reopen("extends Node2D\n"))
	var blocks: Object = load("res://addons/eventsheet/editor/dock/custom_block_dialog.gd").new()
	blocks.init(dock)
	var kind: NumbersKind = NumbersKind.new()
	for held: Dictionary in [{"count": "lives", "rate": 0.001, "on": "is_ready()"}, {"count": 3, "rate": "0.12345", "on": true}]:
		var block: CustomBlockRow = CustomBlockRow.new()
		block.fields = held.duplicate()
		blocks._open(kind, block)
		pins.append(["a block's fields %s are given back" % var_to_str(held).replace("\n", " "),
			var_to_str(blocks._collect_fields(kind)), var_to_str(held)])
	blocks._dialog.hide()
	dock.free()
	return pins


## The guide names the field each kind of parameter gets, and a number of a row is a box of text.
static func _what_the_guide_says() -> Array:
	var pins: Array = []
	for folder: String in ["res://docs/", "res://addons/eventsheet/help/"]:
		var guide: String = FileAccess.get_file_as_string(folder + "GUIDE-MOVING-FROM-ANOTHER-EVENT-SHEET-EDITOR.md")
		var told: String = guide.get_slice("**A parameter is edited in the Edit Parameter dialog.**", 1).get_slice("\n\n", 0)
		pins.append(["%s: a number is a box, not a spinner" % folder, [told.contains("a number"), told.contains("spinner")], [true, false]])
	return pins

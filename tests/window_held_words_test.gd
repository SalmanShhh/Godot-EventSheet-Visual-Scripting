# Godot EventSheets - three more ways the window keeps what a row holds. A dropdown whose list lacks the word the row
# holds shows that word and gives it back. A block's and a shader dial's number box shows the exact number, and a
# value typed into it counts even when it is the number already shown. The raycast rows that fill a kept result offer
# only variables of the class they need.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const NAME := "window_held_words_test"
const BLOCKS := "res://addons/eventsheet/editor/dock/custom_block_dialog.gd"
const RAYS: String = """extends Node3D


var count := 3
var ray_query := PhysicsRayQueryParameters3D.new()
var ray_hit: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var point_hits := PhysicsIntersectPointResult3D.new()
var shape_hits: Resource = PhysicsIntersectShapeResult3D.new()
var flat_query := PhysicsRayQueryParameters2D.new()
var other = null


func f():
	pass
"""


static func run() -> bool:
	var pins: Array = []
	pins.append_array(_words())
	pins.append_array(_block_numbers())
	pins.append_array(_dial_numbers())
	pins.append_array(_ray_boxes())
	return SUPPORT.pins(NAME, pins)


static func _definition(param: Dictionary) -> ACEDefinition:
	var definition: ACEDefinition = ACEDefinition.new()
	definition.provider_id = "Test"
	definition.id = "Word" + str(param.get("hint", ""))
	definition.parameters = [param.merged({"id": "value", "type": TYPE_STRING, "default_value": ""})]
	definition.metadata["codegen_template"] = "set(\"__group_\" + {value} + \"_active\", true)" \
		if param.get("hint", "") == "group_reference" else "print({value})"
	return definition


static func _written(dialog: ACEParamsDialog) -> Variant:
	return dialog._extract_value(dialog._fields["value"])


static func _shown(dialog: ACEParamsDialog) -> String:
	var box: OptionButton = dialog._fields["value"]
	return box.get_item_text(box.selected)


static func _words() -> Array:
	var sheet: EventSheetResource = SUPPORT.reopen("extends Node2D\n\nsignal hit\n\nenum Mood { CALM, ANGRY }\n\nvar lives: int = 3\nvar score: int = 0\n\n\nfunc f():\n\tpass\n")
	sheet.external_source_path = SUPPORT.own_path("window_held_words.gd")
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(sheet)
	var dialog: ACEParamsDialog = dock._ace_params
	var pins: Array = []
	for entry: Array in [
		["a list of options", {"options": ["walk", "run"]}, "swim", "swim"],
		["a list with its own labels", {"options": [{"key": "<", "label": "under"}, {"key": ">", "label": "over"}]}, "<=", "<="],
		["a list with no blank", {"options": ["walk", "run"]}, "", "(none)"],
		["a member of an enum", {"hint": "enum:Mood"}, "Mood.TIRED", "Mood.TIRED"],
		["a group of the sheet", {"hint": "group_reference"}, "", "(none)"],
		["a variable", {"hint": "variable_reference"}, "", "(none)"],
		["a signal", {"hint": "signal_reference"}, "", "(none)"],
		["a quoted signal held in a variable", {"hint": "signal_reference:quoted"}, "wanted", "wanted"],
		["a quoted signal written as a name", {"hint": "signal_reference:quoted"}, "&\"hit\"", "&\"hit\""],
		["a quoted signal of the list", {"hint": "signal_reference:quoted"}, "\"hit\"", "hit"],
		["a quoted signal nothing declares", {"hint": "signal_reference:quoted"}, "\"gone\"", "gone"],
	]:
		var definition: ACEDefinition = _definition(entry[1])
		dialog.open_with_values(definition, {"mode": "replace_action", "definition": definition}, {"value": entry[2]})
		pins.append(["%s holding %s is shown and given back" % [entry[0], var_to_str(entry[2])],
			[_shown(dialog), _written(dialog)], [entry[3], entry[2]]])
	# A new row starts on a choice of the list, as before.
	var listed: ACEDefinition = _definition({"options": ["walk", "run"]})
	dialog.open_with_values(listed, {"mode": "append_action"}, {})
	pins.append(["a new row starts on the first choice", _written(dialog), "walk"])
	var box: OptionButton = dialog._fields["value"]
	dialog.open_with_values(listed, {"mode": "replace_action", "definition": listed}, {"value": "swim"})
	box = dialog._fields["value"]
	box.select(1)
	pins.append(["picking another word works", _written(dialog), "run"])
	dialog._dialog.hide()

	var blocks: Object = load(BLOCKS).new()
	blocks.init(dock)
	var kind: WordsKind = WordsKind.new()
	for held: Variant in ["swim", "", "run"]:
		var block: CustomBlockRow = CustomBlockRow.new()
		block.fields = {"pace": held}
		blocks._open(kind, block)
		pins.append(["a block's word %s is given back" % var_to_str(held), blocks._collect_fields(kind)["pace"], held])
	blocks._open(kind, null)
	pins.append(["a new block starts on the first choice", blocks._collect_fields(kind)["pace"], "walk"])
	blocks._dialog.hide()
	dock.free()
	return pins


class WordsKind:
	extends EventSheetBlockKind

	func fields() -> Array[Dictionary]:
		return [{"id": "pace", "type": TYPE_STRING, "options": ["walk", "run"]}]


class NumbersKind:
	extends EventSheetBlockKind

	func fields() -> Array[Dictionary]:
		return [{"id": "count", "type": TYPE_INT}, {"id": "rate", "type": TYPE_FLOAT}, {"id": "on", "type": TYPE_BOOL}]


## Types into a number box the way a keyboard does: the text of its line, then the box reads it.
static func _type(spin: SpinBox, text: String) -> void:
	spin.get_line_edit().text = text
	spin.get_line_edit().text_changed.emit(text)


static func _block_numbers() -> Array:
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(SUPPORT.reopen("extends Node2D\n"))
	var blocks: Object = load(BLOCKS).new()
	blocks.init(dock)
	var kind: NumbersKind = NumbersKind.new()
	var pins: Array = []
	var block: CustomBlockRow = CustomBlockRow.new()
	block.fields = {"count": "2.5", "rate": "0.12345", "on": ""}
	blocks._open(kind, block)
	pins.append(["a decimal box shows the exact number", (blocks._field_controls["rate"] as Range).value, 0.12345])
	pins.append(["a fraction in a whole number field is a box of text", blocks._field_controls["count"] is LineEdit, true])
	pins.append(["untouched, the block gets back what it held", blocks._collect_fields(kind),
		{"count": "2.5", "rate": "0.12345", "on": ""}])
	_type(blocks._field_controls["rate"], "0.12")
	pins.append(["the number once shown rounded can be typed", blocks._collect_fields(kind)["rate"], 0.12])
	(blocks._field_controls["on"] as CheckBox).button_pressed = true
	(blocks._field_controls["on"] as CheckBox).button_pressed = false
	pins.append(["a tick clicked twice writes off", blocks._collect_fields(kind)["on"], false])
	for fields: Dictionary in [{"count": "", "rate": ""}, {}]:
		block = CustomBlockRow.new()
		block.fields = fields.duplicate()
		blocks._open(kind, block)
		pins.append(["%s untouched is not written as 0" % var_to_str(fields).replace("\n", ""),
			[str(blocks._collect_fields(kind)["count"]), str(blocks._collect_fields(kind)["rate"])], ["", ""]])
		_type(blocks._field_controls["count"], "0")
		_type(blocks._field_controls["rate"], "0")
		pins.append(["and 0 typed into it is written", [blocks._collect_fields(kind)["count"],
			blocks._collect_fields(kind)["rate"]], [0, 0.0]])
	block = CustomBlockRow.new()
	block.fields = {"count": "3", "rate": "1e-3", "on": "true"}
	blocks._open(kind, block)
	var rate: SpinBox = blocks._field_controls["rate"]
	# A box outside the tree emits nothing by itself, so the two arrow presses are said here.
	rate.value_changed.emit(rate.value + rate.custom_arrow_step)
	rate.value_changed.emit(rate.value)
	pins.append(["a value picked and picked back is written as the number", typeof(blocks._collect_fields(kind)["rate"]), TYPE_FLOAT])
	blocks._dialog.hide()
	dock.free()
	return pins


static func _dial_numbers() -> Array:
	var parent: Node = Node.new()
	var dialog: ACEParamsDialog = ACEParamsDialog.new()
	dialog.init_dialog(parent)
	var pins: Array = []
	var ends: Dictionary = {"type": "float", "range": {"from": 0.0, "to": 1.0, "step": 0.1}}
	for entry: Array in [["0.12345", ends], ["5", ends], ["0.00005", {"type": "float"}]]:
		dialog._form_values = {"value": entry[0]}
		dialog._fields.clear()
		var control: Control = dialog._create_dial_number_field("value", entry[0], entry[1])
		var spin: SpinBox = control
		pins.append(["a dial holding %s shows it" % entry[0], spin.value, str(entry[0]).to_float()])
		pins.append(["and gives it back", str(dialog._extract_value(spin)), entry[0]])
		_type(spin, "0.5")
		pins.append(["and takes a typed value", str(dialog._extract_value(spin)), "0.5"])
		control.free()
	dialog.release()
	parent.free()
	return pins


static func _ray_boxes() -> Array:
	var sheet: EventSheetResource = SUPPORT.reopen(RAYS)
	sheet.external_source_path = SUPPORT.own_path("window_ray_boxes.gd")
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(sheet)
	var dialog: ACEParamsDialog = dock._ace_params
	var rows: Dictionary = {}
	for descriptor: ACEDescriptor in EventForgePhysicsResultACEs.listed_descriptors():
		var hints: Dictionary = {}
		for param: ACEParam in descriptor.params:
			hints[param.id] = param.hint
		rows[descriptor.ace_id] = hints
	var offered: Callable = func(row: String, id: String) -> Array:
		var control: Control = dialog._create_variable_reference_field(id, "none_such", rows[row][id])
		var words: Array = []
		if dialog._fields[id] is OptionButton:
			for index: int in (dialog._fields[id] as OptionButton).item_count:
				words.append((dialog._fields[id] as OptionButton).get_item_text(index))
		control.free()
		return words
	dialog._variable_names = dialog._resolve_variable_names()
	dialog._form_values = {}
	var pins: Array = [
		["a ray query box", offered.call("IntersectRayInto3D", "query"), ["ray_query"]],
		["a ray result box", offered.call("IntersectRayInto3D", "result"), ["ray_hit"]],
		["a point result box", offered.call("IntersectPointInto3D", "result"), ["point_hits"]],
		["a shape result box", offered.call("IntersectShapeInto3D", "result"), ["shape_hits"]],
		["a count reads either of the two", offered.call("IntersectCount3D", "result"), ["point_hits", "shape_hits"]],
		["a collider reads either of the two", offered.call("IntersectCollider3D", "result"), ["point_hits", "shape_hits"]],
		["a ray reader reads a ray result", offered.call("RayIntoPosition3D", "result"), ["ray_hit"]],
		["a 2D box takes no 3D variable", offered.call("IntersectRayInto2D", "query"), ["flat_query"]],
	]
	# With none of the class, the box holds the row's own default name, is not a list, and offers to make one.
	var control: Control = dialog._create_variable_reference_field("query", "point_query", rows["IntersectPointInto3D"]["query"])
	var box: Variant = dialog._fields["query"]
	pins.append(["with none, the row's default name and what is missing", [box is LineEdit, (box as LineEdit).text,
		(box as LineEdit).placeholder_text], [true, "point_query",
		"No PhysicsPointQueryParameters3D variables - add one first"]])
	pins.append(["and Done is off", dialog._apply_blocked, true])
	control.free()
	dock.free()
	return pins

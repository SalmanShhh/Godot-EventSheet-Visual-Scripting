# EventForge - a property written on a quoted node path reads as that node's property.
#
# `$"../HUD".editor_description = "a.b"` has dots inside the quotes, and they are the path's: the object column
# names the node and the row names the property. The file is untouched by the reading, and editing the row
# writes the same line with the new value.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "quoted_path_property_row_test"

const SOURCE: String = """extends Node2D


func _ready() -> void:
	$\"../HUD\".editor_description = \"a.b\"
	$\"../HUD\".position.x += 4
	$\"../My HUD/Bar.2\".visible = false
	%\"My Coin\".editor_description = \"x\"
	get_node(\"../HUD\").editor_description = \"y\"
"""


static func run() -> bool:
	var path: String = SUPPORT.own_path("quoted_path_property.gd")
	var sheet: EventSheetResource = SUPPORT.reopen(SOURCE, true, path)
	var view: EventSheetViewport = EventSheetViewport.new()
	view.set_sheet(sheet)
	var objects: Array = []
	var words: Array = []
	for flat: Dictionary in view._flat_rows:
		var row: EventRowData = flat.get("row")
		for span: Variant in row.spans:
			if str(span.metadata.get("kind", "")) == "action":
				objects.append(str(span.metadata.get("object_label", "")))
				words.append(str(span.text))
	view.free()
	var passed: bool = SUPPORT.pins(TEST_NAME, [
		["the object column names the node", objects, ["HUD", "HUD", "Bar.2", "My Coin", "HUD"]],
		["the row names the property", words, ["Set editor_description to \"a.b\"", "Add 4 to position.x",
			"Set invisible", "Set editor_description to \"x\"", "Set editor_description to \"y\""]],
		["saving untouched gives the same bytes", SUPPORT.reemit(SOURCE, path), SOURCE],
	])
	for event: Variant in sheet.events:
		if event is EventRow and not (event as EventRow).actions.is_empty():
			((event as EventRow).actions[0] as ACEAction).params["value"] = "\"c.d\""
	sheet.external_source_path = path
	passed = SUPPORT.pins(TEST_NAME, [
		["editing the row writes the same line with the new value", SUPPORT.compile_output(sheet, path),
			SOURCE.replace("\"a.b\"", "\"c.d\"")],
	]) and passed
	var dialog: Variant = load("res://addons/eventsheet/editor/ace_params_dialog.gd").new()
	var field: Control = dialog._create_variable_reference_field("var_name", "$\"../HUD\".editor_description")
	passed = SUPPORT.pins(TEST_NAME, [
		["the edit window keeps the row's own target",
			(field as OptionButton).get_item_text((field as OptionButton).selected) if field is OptionButton else "",
			"$\"../HUD\".editor_description"],
	]) and passed
	field.free()
	return passed

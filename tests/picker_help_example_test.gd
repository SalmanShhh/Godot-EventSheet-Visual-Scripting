@tool
class_name PickerHelpExampleTest
extends RefCounted

# The picker's help shows a line of code a reader could type: each slot holds its starting value or its
# own name, and an optional prefix with nothing to say is left out. No slot marks reach the page.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "picker_help_example_test"


static func run() -> bool:
	var move: ACEDefinition = _definition({"offset": "", "target": "", "speed": "120.0"})
	var ok: bool = SUPPORT.pins(NAME, [
		["an empty slot is named and an empty prefix is left out",
			ACEPickerDialog.filled_example(move, "{target.}test_move(transform, {offset})"), "test_move(transform, offset)"],
		["a slot with a starting value holds it",
			ACEPickerDialog.filled_example(move, "{host.}velocity.x = {speed}"), "velocity.x = 120.0"],
		["an optional argument with nothing to say is left out",
			ACEPickerDialog.filled_example(move, "emit(\"a\"{, offset})"), "emit(\"a\")"],
		["a row's own token reads as a number",
			ACEPickerDialog.filled_example(move, "var t_{uid} := {}"), "var t_1 := {}"],
		["an optional part with nothing to say is left out",
			ACEPickerDialog.filled_example(move, "{?offset}({/offset}f(){?offset} or {offset}){/offset}"), "f()"],
	])
	var registry: EventSheetACERegistry = EventSheetACERegistry.new()
	var none: Array[Object] = []
	registry.refresh_from_sources(none, true)
	var marked: PackedStringArray = PackedStringArray()
	# A pattern written in quotes keeps its own braces: those are the reader's text, not a slot.
	var quoted: RegEx = RegEx.create_from_string("\"(?:\\\\.|[^\"\\\\])*\"")
	var slot: RegEx = RegEx.create_from_string("\\{(, )?\\w+\\.?\\}|\\{[?/]\\w+")
	for definition: ACEDefinition in registry.get_all_definitions():
		var shown: String = ACEPickerDialog.filled_example(definition,
			ACEPickerDialog.without_tool_lines(EventSheetDocExplain.ships_as(definition)))
		if slot.search(quoted.sub(shown, "\"\"", true)) != null:
			marked.append("%s: %s" % [definition.id, shown])
	return SUPPORT.pins(NAME, [["no shipped verb's help shows a slot mark", marked, PackedStringArray()]]) and ok


static func _definition(starting: Dictionary) -> ACEDefinition:
	var definition: ACEDefinition = ACEDefinition.new()
	for id: String in starting:
		definition.parameters.append({"id": id, "default_value": starting[id]})
	return definition

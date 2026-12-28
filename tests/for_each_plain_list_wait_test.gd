# Godot EventSheets - For Each over a list of plain values, in an event that waits.
#
# A loop whose event waits skips items freed during the wait with `if x is Object and not
# is_instance_valid(x): continue`. Godot refuses that line, and the whole script with it, when it
# knows `x` is a plain value. Pins: no check over plain lists, the check over lists that can hold
# objects or are not known, the written script loads and saves byte for byte, a loop without the check
# opens again as the same For Each, and a file written with the check before keeps its bytes.
@tool
class_name ForEachPlainListWaitTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const PREFIX := "for_each_plain_list_wait_test"
const DECLARATIONS := "enum Kind {A, B}\n\nconst NAMES: Array[String] = [\"a\"]\n\nvar held: Array = []\n\nvar anything: Array[Variant] = []\n\nvar by_name: Dictionary[String, int] = {}\n\nvar loose: Dictionary = {}\n\nvar packed := PackedInt32Array()\n\nvar word: String = \"ab\"\n\nvar pick: PickFilter = null\n\nvar line: Line2D = null"

## The lists that hand out plain values only.
const PLAIN: PackedStringArray = [
	"ints", "self.ints", "floats", "bools", "words", "cells", "points", "tints", "calls", "kinds", "nested",
	"tables", "modes", "NAMES", "by_name", "packed", "word", "\"ab\"", "3", "range(3)", "PackedVector2Array()",
	"word.split(\",\")", "word.split_floats(\",\")", "make_ints()", "make_names()", "get_groups()",
	"get_property_list()", "DirAccess.get_files_at(\"res://\")", "ints + ints", "loop_kinds", "pick.collection_value", "line.points",
]

## The lists that can hold objects, or that Godot is not told the contents of.
const GUARDED: PackedStringArray = [
	"nodes", "held", "anything", "loose", "by_name.keys()", "[1, 2]", "get_children()", "make_nodes()",
	"ints.duplicate()", "Kind.values()",
]


static func run() -> bool:
	var rows: Array = []
	for collection: String in PLAIN:
		rows.append_array(_pins(collection, false))
	for collection: String in GUARDED:
		rows.append_array(_pins(collection, true))

	# The loop that works through a slice each frame reads its items out of an untyped copy.
	var sliced: EventSheetResource = _sheet("ints")
	((sliced.events[sliced.events.size() - 1] as EventRow).pick_filters[0] as PickFilter).frame_spread_count = 4
	var sliced_text: String = SUPPORT.compile_output(sliced, SUPPORT.own_path("plain_sliced.gd"))
	rows.append(["a sliced loop over ints has no check", sliced_text.contains("is_instance_valid"), false])
	rows.append(["and loads", _loads(sliced_text), true])

	# A property of the class the sheet extends is declared by the engine, not by the script.
	var drawn: EventSheetResource = _sheet("points")
	drawn.host_class = "Line2D"
	(drawn.events[0] as RawCodeRow).code = "var unused: int = 0"
	var drawn_text: String = SUPPORT.compile_output(drawn, SUPPORT.own_path("plain_host.gd"))
	rows.append(["a property of the host class has no check", drawn_text.contains("is_instance_valid"), false])
	rows.append(["and loads", _loads(drawn_text), true])

	# A file written with the check over a plain list keeps its own bytes, and one over a list of
	# objects written without it does too.
	var written: String = SUPPORT.compile_output(_sheet("ints"), SUPPORT.own_path("plain_old.gd"))
	var header: String = "for item in ints:\n"
	var at: int = written.find(header) + header.length()
	var indent: String = written.substr(at, written.substr(at).length() - written.substr(at).lstrip("\t").length())
	var older: String = written.insert(at, indent + "if item is Object and not is_instance_valid(item): continue\n")
	rows.append(["a file with the check opens and saves as it was", SUPPORT.reemit(older, SUPPORT.own_path("plain_old.gd")), older])
	var line: String = "if item is Object and not is_instance_valid(item): continue"
	var nodes_text: String = SUPPORT.compile_output(_sheet("nodes"), SUPPORT.own_path("plain_nodes.gd"))
	rows.append(["a file over nodes has the check once", nodes_text.count(line), 1])
	return SUPPORT.pins(PREFIX, rows)


static func _pins(collection: String, guarded: bool) -> Array:
	var path: String = SUPPORT.own_path("plain_list.gd")
	var text: String = SUPPORT.compile_output(_sheet(collection), path)
	var reopened: EventSheetResource = SUPPORT.reopen(text)
	var loops: PackedStringArray = PackedStringArray()
	for entry: Variant in reopened.events:
		if entry is EventRow:
			for filter: Variant in (entry as EventRow).pick_filters:
				loops.append((filter as PickFilter).collection_value)
	# A `range()` header opens as a Repeat, which keeps the count alone and never had the check.
	var expected_loop: String = "3" if collection == "range(3)" else collection
	var pins: Array = [
		["%s: the check" % collection, text.contains("is_instance_valid(item)"), guarded],
		["%s: the script loads" % collection, _loads(text), true],
		["%s: saves byte for byte" % collection, SUPPORT.reemit(text, path), text],
	]
	# A waiting loop that has the check is read as code, byte for byte, so only the others are rows.
	if not guarded:
		pins.append(["%s: opens as the same For Each" % collection, ", ".join(loops), expected_loop])
	return pins


static func _loads(text: String) -> bool:
	var script: GDScript = GDScript.new()
	# The class name is left off: the text is loaded from memory, beside the sheets that declare it.
	script.source_code = text
	return script.reload() == OK


static func _sheet(collection: String) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	var types: Dictionary = {
		"ints": "Array[int]", "floats": "Array[float]", "bools": "Array[bool]", "words": "Array[StringName]",
		"cells": "Array[Vector2i]", "points": "Array[Vector3]", "tints": "Array[Color]", "calls": "Array[Callable]",
		"kinds": "Array[Kind]", "nested": "Array[Array]", "tables": "Array[Dictionary]",
		"modes": "Array[Node.ProcessMode]", "loop_kinds": "Array[PickFilter.CollectionKind]", "nodes": "Array[Node]",
	}
	var declarations: String = DECLARATIONS
	for name: String in types:
		declarations += "\n\nvar %s: %s = []" % [name, types[name]]
	declarations += "\n\nfunc make_ints() -> Array[int]:\n\treturn ints\n\nfunc make_names() -> PackedStringArray:\n\treturn []\n\nfunc make_nodes() -> Array[Node]:\n\treturn nodes"
	var members: RawCodeRow = RawCodeRow.new()
	members.code = declarations
	sheet.events.append(members)
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	var pick: PickFilter = PickFilter.new()
	pick.collection_kind = PickFilter.CollectionKind.EXPRESSION
	pick.collection_value = collection
	event.pick_filters.append(pick)
	var wait: ACEAction = ACEAction.new()
	wait.codegen_template = "await get_tree().create_timer(0.1).timeout"
	event.actions.append(wait)
	sheet.events.append(event)
	return sheet

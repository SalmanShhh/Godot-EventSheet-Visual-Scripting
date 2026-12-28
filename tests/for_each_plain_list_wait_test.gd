# Godot EventSheets - For Each in an event that waits, over any list.
#
# A loop whose event waits skips items freed during the wait. The check was spelled `item is Object`:
# Godot refuses that, and the whole script with it, when it knows the item is a plain value, and stops
# the event on a freed item in a debug run. Pins: every list writes a script Godot loads, which saves
# byte for byte and opens again as the same For Each; the check is left out over a member declared to
# hold plain values; a file keeps the check it was written with, or its lack of one.
@tool
class_name ForEachPlainListWaitTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const PREFIX := "for_each_plain_list_wait_test"
const OLD_CHECK := "if item is Object and not is_instance_valid(item): continue"
const NEW_CHECK := "if typeof(item) == TYPE_OBJECT and not is_instance_valid(item): continue"
const DECLARATIONS := "enum Kind {A, B}\n\nconst NAMES: Array[String] = [\"a\"]\n\nvar held: Array = []\n\nvar anything: Array[Variant] = []\n\nvar by_name: Dictionary[String, int] = {}\n\nvar loose: Dictionary = {}\n\nvar packed: PackedInt32Array = []\n\nvar guessed := PackedInt32Array()\n\nvar word: String = \"ab\"\n\nvar pick: PickFilter = null\n\nvar path: Path2D = null\n\nvar number: int = 3"

## The members the script declares to hold plain values, and counts: no check.
const PLAIN: PackedStringArray = [
	"ints", "floats", "bools", "words", "cells", "points", "tints", "calls", "ids", "signals", "kinds", "nested",
	"tables", "NAMES", "by_name", "packed", "word", "number", "3", "range(3)",
]

## Everything else has the check, plain or not, and loads: names of other kinds, engine enums, calls and expressions.
const CHECKED: PackedStringArray = [
	"nodes", "held", "anything", "loose", "guessed", "shadowed", "modes", "aligns", "axes", "masks", "operators", "loop_kinds",
	"self.ints", "(ints)", "ints + ints", "ints.duplicate()", "ints.size()", "held as Array[int]", "ints if number > 1 else ints",
	"[1, 2]", "\"ab\"", "word.length()", "word.to_upper()", "word.split(\",\")", "\"%s\" % number", "number / 2", "number * 2.0",
	"maxi(1, 2)", "by_name.keys()", "loose[\"a\"]", "Kind.values()", "make_ints()", "make_names()", "make_nodes()", "get_groups()",
	"get_children()", "get_property_list()", "path.curve.get_baked_points()", "pick.collection_value",
]


static func run() -> bool:
	var rows: Array = []
	for collection: String in PLAIN:
		rows.append_array(_pins(collection, false))
	for collection: String in CHECKED:
		rows.append_array(_pins(collection, true))

	# The loop that works through a slice each frame reads its items out of an untyped copy.
	var sliced: EventSheetResource = _sheet("ints")
	((sliced.events[sliced.events.size() - 1] as EventRow).pick_filters[0] as PickFilter).frame_spread_count = 4
	var sliced_text: String = SUPPORT.compile_output(sliced, SUPPORT.own_path("plain_sliced.gd"))
	rows.append(["a sliced loop has the check", sliced_text.contains(NEW_CHECK.trim_suffix(" continue") + "\n"), true])
	rows.append(["and loads", _loads(sliced_text), true])

	# A list the sheet inherits from a script of the project, and a loop over the item of another loop.
	var inherited: String = "extends \"%s\"\n\nfunc _ready() -> void:\n\tfor item in hits:\n\t\tprint(item)\n" % _base_script()
	rows.append_array(_wait_added("a list of the script it extends", inherited, 1))
	var grid: String = "extends Node\n\nvar grid: Array[PackedInt32Array] = []\n\nfunc _ready() -> void:\n\tfor row in grid:\n\t\tfor item in row:\n\t\t\tprint(item)\n"
	rows.append_array(_wait_added("a loop over the item of a loop", grid, 1))

	# What a file has is kept, whichever way it is spelled and whatever the list holds.
	for list: String in ["ints", "nodes"]:
		for check: String in [OLD_CHECK, NEW_CHECK, ""]:
			var text: String = "extends Node\n\nvar ints: Array[int] = []\n\nvar nodes: Array[Node] = []\n\nfunc _ready() -> void:\n\tfor item in %s:\n%s\t\tawait get_tree().create_timer(0.1).timeout\n" % [list, "" if check.is_empty() else "\t\t%s\n" % check]
			var reopened: EventSheetResource = SUPPORT.reopen(text)
			var label: String = "%s with %s" % [list, "no check" if check.is_empty() else check]
			rows.append([label + ": opens as a For Each", _loops(reopened), list])
			rows.append([label + ": saves as it was", SUPPORT.reemit(text, SUPPORT.own_path("plain_kept.gd")), text])
	var idle: String = "extends Node\n\nvar nodes: Array[Node] = []\n\nfunc _ready() -> void:\n\tfor item in nodes:\n\t\t%s\n\t\tprint(item)\n" % OLD_CHECK
	rows.append(["a check in a loop that does not wait is kept", SUPPORT.reemit(idle, SUPPORT.own_path("plain_kept.gd")), idle])
	rows.append(["and stays in the loop when a Wait is added", _text_with_wait(idle).count(OLD_CHECK), 1])

	var control: String = "extends Node\n\nconst SPLIT := \"a%sb\"\n" % char(1)
	rows.append(["a text with a control character is written whole", SUPPORT.reemit(control, SUPPORT.own_path("plain_kept.gd")), control])

	rows.append(["the check skips a freed item and nothing else", _items_left(), [1, "a", null]])
	return SUPPORT.pins(PREFIX, rows)


## What a loop with the check hands on from a list with a freed node in it.
static func _items_left() -> Array:
	var script: GDScript = GDScript.new()
	script.source_code = "extends RefCounted\n\nstatic func left(list: Array) -> Array:\n\tvar kept: Array = []\n\tfor item in list:\n\t\t%s\n\t\tkept.append(item)\n\treturn kept\n" % NEW_CHECK
	script.reload()
	var node: Node = Node.new()
	var list: Array = [1, node, "a", null]
	node.free()
	return script.call("left", list)


## Pins of a script opened as a sheet, given a Wait in its innermost loop, and written.
static func _wait_added(label: String, source: String, checks: int) -> Array:
	var text: String = _text_with_wait(source)
	return [
		[label + ": the Wait is in", text.contains("await"), true],
		[label + ": the inner loop has the check", text.count(NEW_CHECK), checks],
		[label + ": the script loads", _loads(text), true],
		[label + ": saves byte for byte", SUPPORT.reemit(text, SUPPORT.own_path("plain_wait.gd")), text],
	]


static func _text_with_wait(source: String) -> String:
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	var inner: EventRow = null
	for entry: Variant in sheet.events:
		if entry is EventRow:
			inner = entry as EventRow
	while inner != null and not inner.sub_events.is_empty():
		inner = inner.sub_events[0] as EventRow
	if inner == null:
		return ""
	inner.actions.append(_wait())
	sheet.external_source_path = SUPPORT.own_path("plain_wait.gd")
	return SUPPORT.compile_output(sheet, sheet.external_source_path)


static func _base_script() -> String:
	var path: String = SUPPORT.own_path("plain_base.gd")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("extends Node\n\nvar hits: Array[int] = []\n")
	file.close()
	return path


static func _loops(sheet: EventSheetResource) -> String:
	var loops: PackedStringArray = PackedStringArray()
	for entry: Variant in sheet.events:
		if entry is EventRow:
			for filter: Variant in (entry as EventRow).pick_filters:
				loops.append((filter as PickFilter).collection_value)
	return ", ".join(loops)


static func _pins(collection: String, checked: bool) -> Array:
	var path: String = SUPPORT.own_path("plain_list.gd")
	var text: String = SUPPORT.compile_output(_sheet(collection), path)
	return [
		["%s: the check" % collection, text.count(NEW_CHECK), 1 if checked else 0],
		["%s: nothing else of it" % collection, text.count("is_instance_valid"), 1 if checked else 0],
		["%s: the script loads" % collection, _loads(text), true],
		["%s: saves byte for byte" % collection, SUPPORT.reemit(text, path), text],
		# A `range()` header opens as a Repeat, which keeps the count alone and never had the check.
		["%s: opens as the same For Each" % collection, _loops(SUPPORT.reopen(text)), "3" if collection == "range(3)" else collection],
	]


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
		"ids": "Array[RID]", "signals": "Array[Signal]", "shadowed": "Array[int]", "aligns": "Array[HorizontalAlignment]",
		"axes": "Array[Vector3.Axis]", "masks": "Array[KeyModifierMask]", "operators": "Array[Variant.Operator]",
		"modes": "Array[Node.ProcessMode]", "loop_kinds": "Array[PickFilter.CollectionKind]", "nodes": "Array[Node]",
	}
	var declarations: String = DECLARATIONS
	for name: String in types:
		declarations += "\n\nvar %s: %s = []" % [name, types[name]]
	declarations += "\n\nfunc make_ints() -> Array[int]:\n\treturn ints\n\nfunc make_names() -> PackedStringArray:\n\treturn []\n\nfunc make_nodes() -> Array[Node]:\n\treturn nodes\n\nfunc use(shadowed: Array) -> void:\n\tprint(shadowed)"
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
	event.actions.append(_wait())
	sheet.events.append(event)
	return sheet


static func _wait() -> ACEAction:
	var wait: ACEAction = ACEAction.new()
	wait.codegen_template = "await get_tree().create_timer(0.1).timeout"
	return wait

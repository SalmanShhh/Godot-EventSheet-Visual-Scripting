# EventSheets - the shapes of hand-written code that an opened script reads as rows, one small script each.
#
# Every case is a script a person could have written. Each opens with no row drawn as code and saves back byte
# for byte, and the cases that hold a shape a first reading left as code say what the row is. The shapes: a note
# with an apostrophe inside a lambda kept in a variable, a text written over lines inside a `match` arm, inside
# a call whose brackets run over lines, and inside a lambda handed to `connect`; a class with only `pass` in it,
# and a class holding another; a node slot with no value; a list kept under its own `if`; a table written with a
# `:=`; a list or table on one line with an escaped quote; an Inspector heading with its doc, over a property and
# with a look above it; a local the event declares ahead of a branch; and an edit handed to the undo funnel.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const ROWS := preload("res://tests/code_rows_support.gd")
const LINES := preload("res://tools/reading_lines.gd")
const P := "opened_script_shapes_test"

const LAMBDA_NOTE := """extends Node


func build(index: int) -> void:
	var write: Callable = func(value: Variant) -> void:
		# a field may ask for the card's other keys
		if value is int and index > 0:
			print(value)
		else:
			print(index)
	write.call(1)
"""

const MATCH_TEXT := """extends Node


static func badge_code(badge: String) -> String:
	match badge:
		"tooltip":
			var note: String = str(badge).strip_edges().get_slice("
", 0)
			return note
	return ""
"""

const CALL_TEXT := """extends Node


static func model(option: OptionButton) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for index: int in range(option.item_count):
		if index > 0:
			entries.append({"index": index, "title": option.get_item_text(index),
				"sentence": option.get_item_tooltip(index).get_slice("
", 0), "selected": index == option.selected})
	return entries
"""

const CONNECT_TEXT := """extends Node


func _ready() -> void:
	var edit: TextEdit = TextEdit.new()
	edit.text_changed.connect(func() -> void:
		if edit.text.contains("\\n"):
			edit.text = edit.text.replace("
", " ")
	)
"""

const PASS_CLASSES := """extends Node


class Radio:
	signal tuned(to: float)
	var band: int = 0

	class Preset:
		pass


class Empty:
	pass


var radio: Radio = Radio.new()
"""

const NODE_SLOTS := """extends Node2D

@onready var target: Node2D
@onready var muzzle: Node2D  # set in the scene
@export var speed: float = 200.0
"""

const APPEND_ONCE := """extends Node

var taught: PackedStringArray = PackedStringArray()


func teach(path: String) -> void:
	if not taught.has(path):
		taught.append(path)
		print("taught")
		if path.is_empty():
			print("empty")
"""

const TABLE_WALRUS := """extends Node

const RULES := {
	"a": 1,
	"b": 2,
}
"""

const ESCAPED_COLLECTIONS := """extends Node

const FORMATS: Array[String] = ["\\".ogg\\"", "\\".wav\\""]
const ESCAPES: Dictionary = {",": "~2C", "\\"": "~22"}
"""

const HEADINGS := """extends Node

@export_group("Rect")
## How big the rectangle is.
@export var size: Vector2 = Vector2(128.0, 72.0):
	set(value):
		size = value
		queue_redraw()

# @inspector_look progress_bar
@export_group("Health")
## How much is left.
@export_range(0, 100) var health: int = 100
@export_group("")


func _ready() -> void:
	pass
"""

const LOCALS_AHEAD := """extends Node

var pools: Dictionary = {}


func absorb(pool: Node, remaining: float) -> float:
	var absorption: float = pool.absorption_rate
	var room: float = (pool.amount / absorption) if absorption > 0.0 else INF
	var taken: float = minf(remaining, room)
	pool.amount = maxf(0.0, pool.amount - taken)
	pools[pool.name] = taken
	return taken
"""

const UNDO_STEP := """extends RefCounted

var _dock: Control = null
var mode: String = ""


func apply() -> void:
	var changed: bool = _dock._perform_undoable_sheet_edit("Apply Cell Edit", func() -> bool:
		if mode == "new":
			return true
		return false)
	if changed:
		print("applied")
"""


static func run() -> bool:
	var ok: bool = true
	var cases: Dictionary = {
		"a lambda kept in a variable, with a note that holds an apostrophe": LAMBDA_NOTE,
		"a text over lines inside a match arm": MATCH_TEXT,
		"a text over lines inside a call whose brackets run over lines": CALL_TEXT,
		"a text over lines inside a lambda handed to connect": CONNECT_TEXT,
		"a class with only pass in it, and a class holding another": PASS_CLASSES,
		"a node slot with no value, with and without a note": NODE_SLOTS,
		"a list kept under its own if, with more under that if": APPEND_ONCE,
		"a table written with :=": TABLE_WALRUS,
		"a list and a table on one line with an escaped quote": ESCAPED_COLLECTIONS,
		"an Inspector heading with its doc, a look above one, and one that ends a group": HEADINGS,
		"locals declared ahead of the branch that uses them": LOCALS_AHEAD,
		"an edit handed to the undo funnel": UNDO_STEP,
	}
	for label: String in cases:
		var source: String = str(cases[label])
		var path: String = SUPPORT.own_path("shape.gd")
		ok = SUPPORT.check(P, "%s: no row is drawn as code, and the file saves back byte for byte" % label,
			ROWS.problems_of_source(source, path), PackedStringArray()) and ok
	ok = _the_rows_say_what_they_are() and ok
	ok = _no_row_is_an_empty_band() and ok
	return ok


static func _the_rows_say_what_they_are() -> bool:
	var rows: Array = []
	var slots: EventSheetResource = SUPPORT.reopen(NODE_SLOTS)
	var slot_names: PackedStringArray = PackedStringArray()
	for entry: Variant in slots.events:
		if entry is LocalVariable and (entry as LocalVariable).onready:
			slot_names.append((entry as LocalVariable).name)
	rows.append(["a node slot with no value is an onready variable row", slot_names, PackedStringArray(["target", "muzzle"])])
	var table: EventSheetResource = SUPPORT.reopen(TABLE_WALRUS)
	var tables: int = 0
	for entry: Variant in table.events:
		if entry is CollectionDeclRow:
			tables += 1
	rows.append(["a table written with := is one table row", tables, 1])
	var escaped: EventSheetResource = SUPPORT.reopen(ESCAPED_COLLECTIONS)
	var named: PackedStringArray = PackedStringArray()
	for entry: Variant in escaped.events:
		if entry is LocalVariable:
			named.append((entry as LocalVariable).name)
	rows.append(["a list and a table on one line are variable rows", named, PackedStringArray(["FORMATS", "ESCAPES"])])
	var classes: EventSheetResource = SUPPORT.reopen(PASS_CLASSES)
	var class_names: PackedStringArray = PackedStringArray()
	for entry: Variant in classes.events:
		if entry is InnerClassRow:
			class_names.append((entry as InnerClassRow).inner_class_name())
	rows.append(["both classes are class rows", class_names, PackedStringArray(["Radio", "Empty"])])
	var grouped: EventSheetResource = SUPPORT.reopen(HEADINGS)
	var groups: PackedStringArray = PackedStringArray()
	var headings: int = 0
	for entry: Variant in grouped.events:
		if entry is LocalVariable and not str((entry as LocalVariable).attributes.get("group", "")).is_empty():
			groups.append(str((entry as LocalVariable).attributes.get("group", "")))
		elif entry is CustomBlockRow and (entry as CustomBlockRow).kind_id == "inspector_heading":
			headings += 1
	rows.append(["a heading with its doc over a variable, a look above it, is that variable's group", groups, PackedStringArray(["Health"])])
	rows.append(["the heading over a property, and the one that ends a group, are rows of their own", headings, 2])
	var once: EventSheetResource = SUPPORT.reopen(APPEND_ONCE)
	var rest: Array = []
	for function_entry: Variant in once.functions:
		for event_entry: Variant in (function_entry as EventFunction).events:
			if event_entry is EventRow:
				for action: Variant in (event_entry as EventRow).actions:
					if action is RawCodeRow:
						rest.append((action as RawCodeRow).code)
	rows.append(["the rest of the block under a list's if is not left as code", rest, []])
	var undo: EventSheetResource = SUPPORT.reopen(UNDO_STEP)
	var steps: int = 0
	for function_entry: Variant in undo.functions:
		for event_entry: Variant in (function_entry as EventFunction).events:
			if event_entry is EventRow:
				for action: Variant in (event_entry as EventRow).actions:
					if action is RawCodeRow and EventSheetViewportRowBuilder.undo_step_parts((action as RawCodeRow).code).size() > 0:
						steps += 1
	rows.append(["an edit handed to the undo funnel stays the one statement its own reading owns", steps, 1])
	return SUPPORT.pins(P, rows)


## A function whose first lines are locals and then a branch has nothing to draw ahead of the branch: the empty
## band that would sit there is not a row.
static func _no_row_is_an_empty_band() -> bool:
	var sheet: EventSheetResource = SUPPORT.reopen(LOCALS_AHEAD, true, "res://tests/shape_locals.gd")
	sheet.read_only = true
	var view: EventSheetViewport = LINES.viewport_for(sheet)
	var empty: int = _empty_bands(view, view._root_rows)
	view.free()
	return SUPPORT.check(P, "no event row is drawn with nothing in it", empty, 0)


static func _empty_bands(view: EventSheetViewport, rows: Array) -> int:
	var empty: int = 0
	for row_data: Variant in rows:
		var row: EventRowData = row_data as EventRowData
		if row == null:
			continue
		view._row_builder._ensure_event_spans(row)
		if row.row_type == EventRowData.RowType.EVENT and row.spans.is_empty():
			empty += 1
		empty += _empty_bands(view, row.children)
	return empty

@tool
extends RefCounted

## "+ Group" around events of an opened .gd writes the region inside their function, reads it back, and
## makes none where it could not be kept.

const SUPPORT := preload("res://tests/support.gd")
const Edits := preload("res://tools/edit_footprint_edits.gd")
const NAME := "region_in_function"
const REGIONS := "res://addons/eventsheet/editor/dock/region_in_function.gd"

const SOURCE := """extends Node2D


func _ready() -> void:
	if visible:
		print("a")
	if is_inside_tree():
		print("b")


func _process(delta: float) -> void:
	position.x += delta
"""

# The same `_ready` with a comment over the second event, and a handler that sits mid-file.
const NOTED := """extends Node2D


func _ready() -> void:
	if visible:
		print("a")
	# The second one.
	if is_inside_tree():
		print("b")


func helper() -> void:
	print("help")
"""


static func run() -> bool:
	var ok: bool = true
	var grouped: String = SOURCE.replace("\tif visible:\n\t\tprint(\"a\")\n", "\t#region Setup\n\tif visible:\n\t\tprint(\"a\")\n\t#endregion\n")
	ok = _round(ok, "one event", SOURCE, [0, 0], grouped)
	ok = _round(ok, "both events", SOURCE, [0, 1], SOURCE.replace("\tif visible", "\t#region Setup\n\tif visible")
		.replace("print(\"b\")\n", "print(\"b\")\n\t#endregion\n"))
	for source: String in [SOURCE.replace("\n", "\r\n"), SOURCE.replace("\t", "    "), "\uFEFF" + SOURCE, SOURCE.trim_suffix("\n")]:
		var sheet: EventSheetResource = Edits.opened(source)
		ok = SUPPORT.check(NAME, "odd file grouped", _group(sheet, [0, 0]), true) and ok
		var written: String = Edits.saved(sheet, source).replace("\r\n", "\n")
		ok = SUPPORT.check(NAME, "odd file: a region inside _ready", written.contains("-> void:\n") and written.contains("#region Setup\n"), true) and ok
		ok = SUPPORT.check(NAME, "odd file reads back", Edits.saved(Edits.opened(written), written).replace("\r\n", "\n"), written) and ok
	ok = _round(ok, "comment above the event", NOTED, [1, 1],
		NOTED.replace("\tif is_inside_tree():\n\t\tprint(\"b\")\n", "\t#region Setup\n\tif is_inside_tree():\n\t\tprint(\"b\")\n\t#endregion\n"))
	# Events of two functions cannot share a region: nothing changes.
	var mixed: EventSheetResource = Edits.opened(SOURCE)
	ok = SUPPORT.check(NAME, "two functions refused", _group(mixed, [1, 2]), false) and ok
	ok = SUPPORT.check(NAME, "two functions: file as it was", Edits.saved(mixed, SOURCE), SOURCE) and ok
	# A copy of the sheet (what undo keeps) says the same, and deleting the events leaves no empty region.
	var emptied: EventSheetResource = Edits.opened(SOURCE)
	_group(emptied, [0, 0])
	var copy: EventSheetResource = emptied.duplicate(true)
	ok = SUPPORT.check(NAME, "copied", Edits.saved(copy, SOURCE), grouped) and ok
	for index: int in range(copy.events.size() - 1, -1, -1):
		if copy.events[index] is EventRow and (copy.events[index] as EventRow).trigger_id == "OnReady":
			copy.events.remove_at(index)
			break
	for index: int in range(copy.events.size() - 1, -1, -1):
		if copy.events[index] is EventRow and (copy.events[index] as EventRow).trigger_id == "OnReady":
			copy.events.remove_at(index)
	ok = SUPPORT.check(NAME, "no empty region", Edits.saved(copy, SOURCE).contains("#region"), false) and ok
	# A region a person wrote around a statement or a whole function still opens and saves as it was.
	for written: String in [grouped, "extends Node\n\n#region Life\nfunc _ready() -> void:\n\tprint(1)\n#endregion\n",
			"extends Node\n\n\nfunc _ready() -> void:\n\t#region Nothing\n\t#endregion\n\tprint(1)\n",
			"extends Node\n\n\nfunc _ready() -> void:\n\t#region Half\n\tif true:\n\t\tprint(1)\n",
			"extends Node\n\n\nfunc _ready() -> void:\n\tif true:\n\t\tprint(1)\n\t#region Else\n\telse:\n\t\tprint(2)\n\t#endregion\n"]:
		ok = SUPPORT.check(NAME, "untouched", Edits.saved(Edits.opened(written), written), written) and ok
	return ok


## Groups the handler events at the given places (counted among the events), then holds the save and the
## rows read back from it against `expected`.
static func _round(ok: bool, label: String, source: String, events: Array, expected: String) -> bool:
	var sheet: EventSheetResource = Edits.opened(source)
	ok = SUPPORT.check(NAME, "%s: grouped" % label, _group(sheet, events), true) and ok
	var written: String = Edits.saved(sheet, source)
	ok = SUPPORT.check(NAME, "%s: saved" % label, written, expected) and ok
	var again: EventSheetResource = Edits.opened(written)
	ok = SUPPORT.check(NAME, "%s: saved again" % label, Edits.saved(again, written), written) and ok
	return SUPPORT.check(NAME, "%s: same rows" % label, _rows(again), _rows(sheet)) and ok


static func _group(sheet: EventSheetResource, events: Array) -> bool:
	var places: Array[int] = []
	for index: int in range(sheet.events.size()):
		if sheet.events[index] is EventRow:
			places.append(index)
	var runs: Array = [[places[events[0]], places[events[1]]]]
	var regions: GDScript = load(REGIONS)
	return regions.problem(sheet, sheet.events, runs).is_empty() and regions.surround(sheet, sheet.events, runs, "Setup")


static func _rows(sheet: EventSheetResource) -> PackedStringArray:
	var rows: PackedStringArray = PackedStringArray()
	for row: Variant in sheet.events:
		if row is EventRow:
			rows.append("event %s %d" % [(row as EventRow).trigger_id, (row as EventRow).actions.size()])
		elif EventSheetRegionFacts.is_fence(row):
			rows.append("fence %s %s" % [EventSheetRegionFacts.label(row), EventSheetRegionFacts.is_closing_fence(row)])
		else:
			rows.append(str((row as Object).get_script().get_global_name()))
	return rows

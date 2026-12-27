# Godot EventSheets - a row opened in its window keeps the variable it names. The choice of variables lists what the
# sheet declares; a hand-written line can name a parameter, a local, or a variable of a type the list leaves out.
# Opening such a row and pressing Done writes the same line, whatever the list holds.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const NAME := "edited_row_keeps_its_variable_test"

## [what is tried, the variables of the script, the head of the function, the line, the row it opens as]
const LINES: Array = [
	["a grid parameter beside a grid of the sheet", "var grid: AStarGrid2D", "func f(board: AStarGrid2D, cell: Vector2i):", "board.set_point_solid(cell)", "GridBlockCell"],
	["a grid parameter, no grid in the sheet", "", "func f(board: AStarGrid2D, cell: Vector2i):", "board.set_point_solid(cell)", "GridBlockCell"],
	["a grid parameter beside a number of the sheet", "var speed: int = 2", "func f(board: AStarGrid2D, cell: Vector2i):", "board.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS", "GridDiagonal"],
	["the sheet's own second grid", "var grid: AStarGrid2D\nvar other: AStarGrid2D", "func f(cell: Vector2i):", "other.set_point_solid(cell, false)", "GridFreeCell"],
	["a list parameter beside a list of the sheet", "var bag: Array[int] = []", "func f(items: Array[int], cell: int):", "items.append(cell)", "ArrayAppend"],
	["a list parameter, no list in the sheet", "", "func f(items: Array[int], cell: int):", "items.append(cell)", "ArrayAppend"],
	["a packed list beside a list of the sheet", "var bag: Array[int] = []\nvar ids: PackedInt32Array = PackedInt32Array()", "func f(cell: int):", "ids.append(cell)", "ArrayAppend"],
	["a grid made in the function", "var grid: AStarGrid2D", "func f(cell: Vector2i):\n\tvar board: AStarGrid2D = AStarGrid2D.new()", "board.set_point_solid(cell)", "GridBlockCell"],
	["a question about a grid parameter", "var grid: AStarGrid2D", "func f(board: AStarGrid2D, cell: Vector2i):", "if (board.is_in_boundsv(cell) and not board.is_point_solid(cell)):\n\t\tprint(cell)", "GridCellIsFree"],
]


static func run() -> bool:
	var pins: Array = []
	for entry: Array in LINES:
		pins.append_array(_opened_and_done(entry))
	pins.append_array(_a_row_being_added())
	pins.append_array(_another_row_in_its_place())
	pins.append_array(_several_rows_at_once())
	pins.append_array(_the_properties_bar())
	return SUPPORT.pins(NAME, pins)


static func _script(variables: String, head: String, line: String) -> String:
	return "extends Node2D\n\n%s\n%s\n\t%s\n" % ["" if variables.is_empty() else variables + "\n\n", head, line]


static func _dock(source: String) -> EventSheetDock:
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	sheet.external_source_path = SUPPORT.own_path("edited_row_keeps_its_variable.gd")
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(sheet)
	return dock


## The first event of the function `f`.
static func _event(dock: EventSheetDock) -> EventRow:
	var function: EventFunction = dock._current_sheet.functions[0]
	return (function.events if not function.events.is_empty() else function.rows)[0] as EventRow


static func _written(dock: EventSheetDock) -> String:
	return str(EventSheetCompiler.echo(dock._current_sheet).get("output", ""))


static func _opened_and_done(entry: Array) -> Array:
	var source: String = _script(entry[1], entry[2], entry[3])
	var dock: EventSheetDock = _dock(source)
	var dialog: ACEParamsDialog = dock._ace_params
	var event: EventRow = _event(dock)
	var asked: bool = not event.conditions.is_empty()
	var at: int = 0 if asked else event.actions.size() - 1
	var context: Dictionary = dock._queries.build_ace_edit_context(event, -1, {"kind": "condition" if asked else "action", "ace_index": at})
	var ace_id: String = str((event.conditions if asked else event.actions)[at].get("ace_id"))
	dialog.open_with_values(context["definition"], context, context["existing_params"])
	var can_finish: bool = not dialog._dialog.get_ok_button().disabled
	dialog._on_confirmed()
	var closed: bool = dialog._definition == null
	var rows: Array = [
		["%s: the line opens as its row" % entry[0], ace_id, entry[4]],
		["%s: Done can be pressed" % entry[0], [can_finish, closed], [true, true]],
		["%s: the line is the same" % entry[0], _written(dock), source],
	]
	dock.free()
	return rows


## Adding a row still offers the sheet's own variables of the type, and nothing the row's default is called.
static func _a_row_being_added() -> Array:
	var dock: EventSheetDock = _dock(_script("var board: AStarGrid2D", "func f(cell: Vector2i):", "print(cell)"))
	var dialog: ACEParamsDialog = dock._ace_params
	dialog.open_with_values(dock._ace_registry.find_definition("Core", "GridBlockCell"),
		{"mode": "append_action", "selected_resource": _event(dock)}, {})
	var offered: PackedStringArray = _offered(dialog._fields["grid"])
	dock.free()
	return [["a row being added offers the grids of the sheet only", offered, PackedStringArray(["board"])]]


## Another row chosen in the place of this one does not take a variable it cannot work on.
static func _another_row_in_its_place() -> Array:
	var dock: EventSheetDock = _dock(_script("var bag: Array[int] = []\nvar speed: int = 2", "func f():", "speed += 1"))
	var dialog: ACEParamsDialog = dock._ace_params
	var context: Dictionary = dock._queries.build_ace_edit_context(_event(dock), -1, {"kind": "action", "ace_index": 0})
	context["from_picker"] = true
	dialog.open_with_values(dock._ace_registry.find_definition("Core", "ArrayAppend"), context, context["existing_params"])
	var offered: PackedStringArray = _offered(dialog._fields["var_name"])
	dock.free()
	return [["another row in its place offers what it can work on", offered, PackedStringArray(["bag"])]]


## Edit Values Across Selection writes the first row's values into every row: they are the ones it holds.
static func _several_rows_at_once() -> Array:
	var source: String = _script("var bag: Array[int] = []", "func f(items: Array[int]):", "items.append(1)\n\titems.append(1)")
	var dock: EventSheetDock = _dock(source)
	var event: EventRow = _event(dock)
	dock._open_batch_param_group({"provider_id": "Core", "ace_id": "ArrayAppend", "kind": "action",
		"targets": [{"event": event, "index": 0}, {"event": event, "index": 1}]})
	dock._ace_params._on_confirmed()
	var written: String = _written(dock)
	dock.free()
	return [["editing two rows at once keeps the list they name", written, source]]


## The Properties bar edits the row that is there, so it shows the name the row holds.
static func _the_properties_bar() -> Array:
	var dock: EventSheetDock = _dock(_script("var bag: Array[int] = []", "func f(items: Array[int]):", "items.append(1)"))
	var factory: EventSheetParamFieldFactory = EventSheetParamFieldFactory.new()
	factory.init(dock)
	var built: Dictionary = factory.build({"id": "var_name", "hint": "variable_reference:Array"}, "items")
	var shown: String = factory.value_of(built["field"])
	(built["control"] as Control).free()
	dock.free()
	return [["the Properties bar shows the name the row holds", shown, "items"]]


static func _offered(field: Variant) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if field is OptionButton:
		for index: int in (field as OptionButton).item_count:
			names.append((field as OptionButton).get_item_text(index))
	return names

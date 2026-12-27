# EventForge - the Grid Pathfinding rows: a grid made from a tilemap, cells blocked and freed, and
# the route between two cells, all on Godot's own AStarGrid2D.
#
#   1. THE LINES - what each row writes, the whole file parsed, each shared function in it once, and
#      the emitted file opened and saved back byte for byte;
#   2. THE READING - a line of AStarGrid2D code typed by hand opens as the row that writes it, and the
#      same words on an AStar2D or AStar3D, whose points have numbers, stay the call they are;
#   3. THE ANSWERS - the two functions run on a real TileMapLayer and compared with Godot's own calls:
#      negative cells, holes, a tileset without a physics layer, a cell outside the grid;
#   4. THE SILENCE - the questions print no engine error about a cell outside the grid;
#   5. THE GUIDE - its three examples, in a script with the variables it names, load in a project that
#      treats Godot's shadowing warnings as errors.
@tool
class_name GridPathACEsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const HELPERS := preload("res://addons/eventforge/compiler/grid_path_helpers.gd")

const NAME := "grid_path_aces_test"
const SOLID := Vector2i(0, 0)
const FLOOR := Vector2i(1, 0)


static func run() -> bool:
	var ok: bool = _lines()
	ok = _reading() and ok
	ok = _not_a_grid() and ok
	ok = _answers() and ok
	ok = _silence() and ok
	ok = _guide_examples() and ok
	return ok


# ── 1. the lines ────────────────────────────────────────────────────────────────────────
static func _lines() -> bool:
	var sheet: EventSheetResource = _sheet()
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	event.conditions.append(_condition("GridCellIsFree", {"cell": "Vector2i(3, 4)"}))
	event.conditions.append(_condition("GridHasRoute", {"from": "start", "to": "Vector2i(5, 0)"}))
	event.actions.append(_action("GridFromTilemap", {"layer": "$Ground"}))
	event.actions.append(_action("GridDiagonal", {}))
	event.actions.append(_action("GridBlockCell", {"cell": "start"}))
	event.actions.append(_action("GridFreeCell", {"cell": "start"}))
	event.actions.append(_action("GridCellCost", {"cell": "goal", "cost": "3.0"}))
	var store: ACEAction = ACEAction.new()
	store.provider_id = "Core"
	store.ace_id = "SetVar"
	store.params = {"var_name": "route", "value": _expression("GridRoute", {"from": "start", "to": "goal"})}
	event.actions.append(store)
	sheet.events.append(event)
	var path: String = SUPPORT.own_path("grid_rows.gd")
	var emitted: String = SUPPORT.compile_output(sheet, path)
	var script: GDScript = GDScript.new()
	script.source_code = emitted
	var ok: bool = SUPPORT.pins(NAME, [
		["the emitted file parses", error_string(script.reload()), error_string(OK)],
		["the function that makes a grid is there once", emitted.count("func __eventsheets_grid_from_tiles("), 1],
		["the function that finds a route is there once", emitted.count("func __eventsheets_grid_route("), 1],
		["the emitted file saves back byte for byte", SUPPORT.reemit(emitted, path), emitted],
	])
	for line: String in [
		"	if (grid.is_in_boundsv(Vector2i(3, 4)) and not grid.is_point_solid(Vector2i(3, 4))) and __eventsheets_grid_route(grid, start, Vector2i(5, 0)):",
		"		grid = __eventsheets_grid_from_tiles($Ground, true, 0)",
		"		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER",
		"		grid.set_point_solid(start)",
		"		grid.set_point_solid(start, false)",
		"		grid.set_point_weight_scale(goal, 3.0)",
		"		route = __eventsheets_grid_route(grid, start, goal, false)",
	]:
		ok = SUPPORT.check(NAME, "the file holds: " + line.strip_edges(), emitted.split("\n").has(line), true) and ok
	# Asked the other way round.
	var refused: EventSheetResource = _sheet()
	var turned: EventRow = EventRow.new()
	turned.trigger_provider_id = "Core"
	turned.trigger_id = "OnReady"
	var no_way: ACECondition = _condition("GridHasRoute", {"from": "start", "to": "goal"})
	no_way.negated = true
	no_way.plain_negation = true
	turned.conditions.append(no_way)
	turned.actions.append(_action("GridFreeCell", {"cell": "start"}))
	refused.events.append(turned)
	var inverted: String = SUPPORT.compile_output(refused, path)
	ok = SUPPORT.pins(NAME, [
		["an inverted There Is A Route", _line_with(inverted, "if "), "if not __eventsheets_grid_route(grid, start, goal):"],
		["the inverted row saves back byte for byte", SUPPORT.reemit(inverted, path), inverted],
		["a sheet that only blocks a cell gains no function", SUPPORT.compile_output(_only_block(), path).contains("__eventsheets_"), false],
	]) and ok
	var turned_back: Dictionary = {}
	_collect_ids(SUPPORT.reopen(inverted).events, turned_back)
	ok = SUPPORT.check(NAME, "an inverted There Is A Route opens as itself", turned_back.has("GridHasRoute"), true) and ok
	# Every row, opened again, is the row that wrote it.
	var reopened: Dictionary = {}
	_collect_ids(SUPPORT.reopen(emitted).events, reopened)
	for ace_id: String in ["GridCellIsFree", "GridHasRoute", "GridFromTilemap", "GridDiagonal", "GridBlockCell", "GridFreeCell", "GridCellCost"]:
		ok = SUPPORT.check(NAME, "%s opens as itself" % ace_id, reopened.has(ace_id), true) and ok
	return ok


# ── 2. the reading ──────────────────────────────────────────────────────────────────────
## AStarGrid2D code as people type it. It opens as these rows where the line is the same, and every
## byte is kept.
static func _reading() -> bool:
	var source: String = """extends Node2D

var grid: AStarGrid2D = AStarGrid2D.new()


func _ready() -> void:
	grid.region = $Ground.get_used_rect()
	grid.cell_size = $Ground.tile_set.tile_size
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_AT_LEAST_ONE_WALKABLE
	grid.update()
	for cell: Vector2i in $Walls.get_used_cells():
		grid.set_point_solid(cell)
	grid.set_point_solid(Vector2i(2, 2), false)
	grid.set_point_weight_scale(Vector2i(4, 1), 5.0)


func take(cell: Vector2i) -> void:
	if (grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)):
		grid.set_point_solid(cell, true)
"""
	var path: String = SUPPORT.own_path("grid_by_hand.gd")
	var ids: Dictionary = {}
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	_collect_ids(sheet.events, ids)
	_collect_ids(sheet.functions, ids)
	var ok: bool = SUPPORT.check(NAME, "a hand-written grid saves back byte for byte", SUPPORT.reemit(source, path), source)
	for ace_id: String in ["GridDiagonal", "GridBlockCell", "GridFreeCell", "GridCellCost", "GridCellIsFree"]:
		ok = SUPPORT.check(NAME, "a line typed by hand opens as %s" % ace_id, ids.has(ace_id), true) and ok
	return ok


## set_point_weight_scale on something that is not a grid is no Set Cell Cost, however the file says what it is.
static func _not_a_grid() -> bool:
	var path: String = SUPPORT.own_path("points_by_hand.gd")
	var rows: Array = []
	for entry: Array in [
		["an AStar2D variable", "var graph: AStar2D", "", "graph.set_point_weight_scale(id, 2.0)", false],
		["an AStar3D variable", "var graph: AStar3D", "", "graph.set_point_weight_scale(id, 2.0)", false],
		["one made with :=", "var graph := AStar2D.new()", "", "graph.set_point_weight_scale(id, 2.0)", false],
		["one made in _ready", "var graph\n\n\nfunc _ready() -> void:\n\tgraph = AStar3D.new()", "", "graph.set_point_weight_scale(id, 2.0)", false],
		["a parameter", "var grid: AStarGrid2D", "graph: AStar2D, ", "graph.set_point_weight_scale(id, 2.0)", false],
		["a list of them", "var graphs: Array[AStar2D] = []", "", "graphs[0].set_point_weight_scale(id, 2.0)", false],
		["a class of the project's own", "var roads: RoadMap", "", "self.roads.set_point_weight_scale(id, 2.0)", false],
		["a point number on a name nothing is said about", "var graph", "", "graph.set_point_weight_scale(7, 2.0)", false],
		["an AStarGrid2D parameter", "var graph: AStar2D", "board: AStarGrid2D, ", "board.set_point_weight_scale(id, 2.0)", true],
		["a list of grids", "var boards: Array[AStarGrid2D] = []", "", "boards[0].set_point_weight_scale(id, 2.0)", true],
		["a grid called like another function's list", "var grid: AStarGrid2D\n\n\nfunc g(grid: Array):\n\tprint(grid)", "", "grid.set_point_weight_scale(id, 2.0)", true],
		["a grid on another node", "var hp: int = 2", "", "$Board.grid.set_point_weight_scale(id, 2.0)", true],
	]:
		var source: String = "extends Node2D\n\n%s\n\n\nfunc f(%sid) -> void:\n\t%s\n" % [entry[1], entry[2], entry[3]]
		var ids: Dictionary = {}
		var sheet: EventSheetResource = SUPPORT.reopen(source)
		_collect_ids(sheet.events, ids)
		_collect_ids(sheet.functions, ids)
		rows.append(["%s: Set Cell Cost, the general call" % entry[0], [ids.has("GridCellCost"), ids.has("CallMethod")], [entry[4], not entry[4]]])
		rows.append(["%s: saves back byte for byte" % entry[0], SUPPORT.reemit(source, path), source])
	return SUPPORT.pins(NAME, rows)


# ── 3. the answers ──────────────────────────────────────────────────────────────────────
static func _answers() -> bool:
	var rows: Object = _functions()
	# A room of floor around a wall with one gap, left of and above the origin, and one hole in the floor.
	#   y -3   . . . . .
	#   y -2   . # # # .
	#   y -1   . . _ # .      (_ is a cell without a tile)
	#   x      -4 .. 0
	var layer: TileMapLayer = _layer(true)
	for y: int in range(-3, 0):
		for x: int in range(-4, 1):
			layer.set_cell(Vector2i(x, y), 0, FLOOR)
	for wall: Vector2i in [Vector2i(-3, -2), Vector2i(-2, -2), Vector2i(-1, -2), Vector2i(-1, -1)]:
		layer.set_cell(wall, 0, SOLID)
	layer.erase_cell(Vector2i(-2, -1))
	var grid: AStarGrid2D = rows.__eventsheets_grid_from_tiles(layer, true, 0)
	var by_hand: AStarGrid2D = AStarGrid2D.new()
	by_hand.region = layer.get_used_rect()
	by_hand.cell_size = layer.tile_set.tile_size
	by_hand.update()
	for solid: Vector2i in layer.get_used_cells_by_id(0, SOLID) + [Vector2i(-2, -1)]:
		by_hand.set_point_solid(solid)
	var ok: bool = SUPPORT.pins(NAME, [
		["the grid is as large as the tiles", grid.region, Rect2i(-4, -3, 5, 3)],
		["a cell is as large as a tile", grid.cell_size, Vector2(16, 16)],
		["the grid needs no update", grid.is_dirty(), false],
		["the blocked cells are the solid tiles and the hole", _blocked(grid), _blocked(by_hand)],
		["there are five of them", _blocked(grid).size(), 5],
		["with empty cells free only the solid tiles are blocked",
			_blocked(rows.__eventsheets_grid_from_tiles(layer, false, 0)).size(), 4],
		["a physics layer the tileset does not have makes nothing solid",
			_blocked(rows.__eventsheets_grid_from_tiles(layer, false, 3)).size(), 0],
	])
	var same: bool = true
	for mode: int in 4:
		grid.diagonal_mode = mode
		by_hand.diagonal_mode = mode
		for from: Vector2i in layer.get_used_cells():
			for to: Vector2i in layer.get_used_cells():
				same = same and rows.__eventsheets_grid_route(grid, from, to) == by_hand.get_id_path(from, to)
				same = same and rows.__eventsheets_grid_route(grid, from, to, true) == by_hand.get_id_path(from, to, true)
	ok = SUPPORT.check(NAME, "every route in every diagonal mode is Godot's own", same, true) and ok
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	ok = SUPPORT.pins(NAME, [
		["changing diagonal movement keeps the blocked cells", _blocked(grid).size(), 5],
		["the way round the wall", rows.__eventsheets_grid_route(grid, Vector2i(-3, -1), Vector2i(0, -1)).size(), 10],
		["a target on a blocked cell has no route", rows.__eventsheets_grid_route(grid, Vector2i(-3, -1), Vector2i(-1, -1)), [] as Array[Vector2i]],
		["as near as possible stops beside it", rows.__eventsheets_grid_route(grid, Vector2i(-3, -1), Vector2i(-1, -1), true).back(), Vector2i(0, -1)],
		["a route from a cell to itself is that cell", rows.__eventsheets_grid_route(grid, Vector2i(0, -1), Vector2i(0, -1)), [Vector2i(0, -1)] as Array[Vector2i]],
	]) and ok
	# Floor only, with a tileset that has no physics layer: the plainest tactics board there is.
	var board: TileMapLayer = _layer(false)
	board.set_cell(Vector2i(0, 0), 0, FLOOR)
	board.set_cell(Vector2i(2, 0), 0, FLOOR)
	ok = SUPPORT.check(NAME, "a tileset without physics layers blocks only the empty cells",
		_blocked(rows.__eventsheets_grid_from_tiles(board, true, 0)), [Vector2i(1, 0)] as Array[Vector2i]) and ok
	layer.free()
	board.free()
	return ok


# ── 4. the silence ──────────────────────────────────────────────────────────────────────
static func _silence() -> bool:
	var rows: Object = _functions()
	var floor_only: TileMapLayer = _layer(false)
	floor_only.set_cell(Vector2i(0, 0), 0, FLOOR)
	var empty: TileMapLayer = _layer(true)
	var ear: Ear = Ear.new()
	OS.add_logger(ear)
	var grid: AStarGrid2D = rows.__eventsheets_grid_from_tiles(floor_only, true, 0)
	var outside: Array = [
		rows.__eventsheets_grid_route(grid, Vector2i(0, 0), Vector2i(90, 0)),
		rows.__eventsheets_grid_route(grid, Vector2i(-90, 0), Vector2i(0, 0), true),
		rows.__eventsheets_grid_route(null, Vector2i(0, 0), Vector2i(0, 0)),
		rows.__eventsheets_grid_route(rows.__eventsheets_grid_from_tiles(empty, true, 0), Vector2i(0, 0), Vector2i(0, 0)),
		rows.__eventsheets_grid_route(rows.__eventsheets_grid_from_tiles(null, true, 0), Vector2i(0, 0), Vector2i(0, 0)),
	]
	var none: Array[Vector2i] = []
	OS.remove_logger(ear)
	floor_only.free()
	empty.free()
	return SUPPORT.pins(NAME, [
		["outside the grid, an empty layer and no grid at all have no route", outside, [none, none, none, none, none]],
		["and nothing is printed about it", ear.heard, []],
	])


# ── 5. the guide ────────────────────────────────────────────────────────────────────────
const GUIDE := "res://docs/GUIDE-TILES-STREAMING-AND-MODS.md"
const MAKES_THE_GRID := "func _ready() -> void:\n\tgrid = __eventsheets_grid_from_tiles($Ground, true, 0)\n\n\n"
const SHADOWING: PackedStringArray = ["shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier"]


static func _guide_examples() -> bool:
	var rows: Array = []
	var held: Dictionary = {}
	for warning: String in SHADOWING:
		var setting: String = "debug/gdscript/warnings/" + warning
		held[setting] = ProjectSettings.get_setting(setting)
		ProjectSettings.set_setting(setting, 2)
	# The parser takes the settings over on this signal, which Godot sends a frame later.
	ProjectSettings.settings_changed.emit()
	rows.append(["a shadowed variable is an error here", _loads("extends Node2D\n\nvar grid: int\n\n\nfunc f(grid: int) -> void:\n\tprint(grid)\n"), false])
	for example: Array in [
		["A unit that shows its route and walks it", "var walking: bool = false\nvar route: Array[Vector2i] = []", ""],
		["An enemy that takes one step each turn", "var route: Array[Vector2i] = []", ""],
		["A tower that may not close the last way", "var gate: Vector2i\nvar castle: Vector2i\nvar cell: Vector2i",
			"func _unhandled_input(event: InputEvent) -> void:\n\tif event.is_pressed():\n"],
	]:
		var source: String = "extends Node2D\n\nvar grid: AStarGrid2D\n%s\n\n\n%s%s%s" % [example[1], MAKES_THE_GRID, example[2], _guide_code(example[0])]
		# The functions the rows call are the compiler's; the guide prints one of them, and it is the same text.
		for helper: Array in HELPERS.all():
			var text: String = "%s\n%s\n" % [helper[1], "\n".join(PackedStringArray(helper[2]))]
			if source.contains("func %s(" % helper[0]):
				rows.append(["%s: %s is what the compiler writes" % [example[0], helper[0]], source.contains(text), true])
			else:
				source += "\n\n" + text
		source += "\n\nfunc __eventsheets_tile_under(map) -> Vector2i:\n\treturn map.local_to_map(map.get_local_mouse_position())\n"
		rows.append(["%s: loads without a shadowed name" % example[0], _loads(source), true])
	for setting: String in held:
		ProjectSettings.set_setting(setting, held[setting])
	ProjectSettings.settings_changed.emit()
	# A variable of the sheet renamed leaves the compiler's functions as they are.
	var made: EventRow = EventRow.new()
	made.trigger_provider_id = "Core"
	made.trigger_id = "OnReady"
	made.actions.append(_action("GridFromTilemap", {"layer": "$Ground"}))
	var sheet: EventSheetResource = _sheet()
	sheet.events.append(made)
	var path: String = SUPPORT.own_path("grid_renamed.gd")
	var before: String = SUPPORT.compile_output(sheet, path)
	var opened: EventSheetResource = SUPPORT.reopen(before)
	opened.external_source_path = path
	EventSheetRefactor.rename_member(opened, "grid", "board")
	rows.append(["a renamed grid is renamed where it is declared and in the row, and nowhere in the function",
		str(EventSheetCompiler.echo(opened).get("output", "")),
		before.replace("var grid:", "var board:").replace("\tgrid = ", "\tboard = ")])
	return SUPPORT.pins(NAME, rows)


## The GDScript the guide prints under a heading.
static func _guide_code(heading: String) -> String:
	var guide: String = FileAccess.get_file_as_string(GUIDE).replace("\r\n", "\n")
	return guide.get_slice("### %s\n" % heading, 1).get_slice("```gdscript\n", 1).get_slice("```", 0)


static func _loads(source: String) -> bool:
	var script: GDScript = GDScript.new()
	script.source_code = source
	return script.reload() == OK


# ── the fixtures ────────────────────────────────────────────────────────────────────────
class Ear extends Logger:
	var heard: Array = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		heard.append(code + rationale)


## An object with the two functions exactly as the compiler writes them.
static func _functions() -> Object:
	var source: String = "extends RefCounted\n"
	for helper: Array in HELPERS.all():
		source += "\n%s\n%s\n" % [helper[1], "\n".join(PackedStringArray(helper[2]))]
	var script: GDScript = GDScript.new()
	script.source_code = source
	script.reload()
	return script.new()


## An empty layer whose tileset has a solid tile and a floor tile; without a physics layer both are floor.
static func _layer(with_physics: bool) -> TileMapLayer:
	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(Image.create(32, 16, false, Image.FORMAT_RGBA8))
	source.texture_region_size = Vector2i(16, 16)
	source.create_tile(SOLID)
	source.create_tile(FLOOR)
	var tiles: TileSet = TileSet.new()
	tiles.tile_size = Vector2i(16, 16)
	if with_physics:
		tiles.add_physics_layer()
	tiles.add_source(source, 0)
	if with_physics:
		var solid: TileData = source.get_tile_data(SOLID, 0)
		solid.add_collision_polygon(0)
		solid.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))
	var layer: TileMapLayer = TileMapLayer.new()
	layer.tile_set = tiles
	return layer


static func _blocked(grid: AStarGrid2D) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(grid.region.position.y, grid.region.end.y):
		for x: int in range(grid.region.position.x, grid.region.end.x):
			if grid.is_point_solid(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	return cells


static func _sheet() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	sheet.variables = {
		"grid": {"type": "AStarGrid2D", "default": null, "exported": false},
		"route": {"type": "Array[Vector2i]", "default": [], "exported": false},
		"start": {"type": "Vector2i", "default": Vector2i(0, 0), "exported": false},
		"goal": {"type": "Vector2i", "default": Vector2i(5, 0), "exported": false},
	}
	return sheet


static func _only_block() -> EventSheetResource:
	var sheet: EventSheetResource = _sheet()
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	event.actions.append(_action("GridBlockCell", {}))
	sheet.events.append(event)
	return sheet


static func _descriptor(ace_id: String) -> ACEDescriptor:
	return ACERegistry.find_descriptor("Core", ace_id)


static func _params(ace_id: String, changed: Dictionary) -> Dictionary:
	var params: Dictionary = {}
	for param: ACEParam in _descriptor(ace_id).params:
		params[param.id] = str(changed.get(param.id, param.default_value))
	return params


static func _action(ace_id: String, changed: Dictionary) -> ACEAction:
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = ace_id
	action.params = _params(ace_id, changed)
	return action


static func _condition(ace_id: String, changed: Dictionary) -> ACECondition:
	var condition: ACECondition = ACECondition.new()
	condition.provider_id = "Core"
	condition.ace_id = ace_id
	condition.params = _params(ace_id, changed)
	return condition


static func _expression(ace_id: String, changed: Dictionary) -> String:
	var text: String = _descriptor(ace_id).codegen_template
	var params: Dictionary = _params(ace_id, changed)
	for id: String in params:
		text = text.replace("{%s}" % id, params[id])
	return text


static func _line_with(source: String, start: String) -> String:
	for line: String in source.split("\n"):
		if line.strip_edges().begins_with(start):
			return line.strip_edges()
	return ""


## Every condition and action id under a list of rows, functions included.
static func _collect_ids(rows: Array, ids: Dictionary) -> void:
	for row: Variant in rows:
		if row == null:
			continue
		for property: String in ["conditions", "actions", "sub_events", "events", "rows"]:
			var held: Variant = row.get(property)
			if held is Array:
				_collect_ids(held as Array, ids)
		var ace_id: Variant = row.get("ace_id")
		if ace_id != null:
			ids[str(ace_id)] = true

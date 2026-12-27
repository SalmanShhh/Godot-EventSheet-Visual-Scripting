# EventForge module - Grid Pathfinding (Godot's own AStarGrid2D).
#
# Routes cell by cell, for tactics boards, roguelikes and tower defence. The grid is an ordinary
# variable of the sheet, typed AStarGrid2D, that the first row fills from a TileMapLayer; every other
# row names that variable, so a reader of the script sees one Godot object and calls on it. Cells are
# the cells of the layer (Vector2i), so the Tilemap rows and these take the same numbers.
#
# What the rows do for the reader:
#   - Make Grid From Tilemap makes a NEW grid and calls update() once, before anything is blocked.
#     update() clears every blocked cell, so no other row here calls it.
#   - The questions stay quiet about a cell outside the grid, where Godot prints an error: it is
#     not free, and no route leads there.
#   - Block, Free, Cell Cost and Diagonal Movement are the line a person types, so a script that
#     already uses AStarGrid2D opens as these rows.
#
# Module contract: see ace_factory.gd - ace_ids/templates are API (compatibility covenant).
@tool
class_name EventForgeGridPathACEs
extends RefCounted

const F := preload("res://addons/eventforge/registration/ace_factory.gd")

const CAT := "Grid Pathfinding"

## The two functions the compiler writes into the file the first time a row calls one
## (compiler/grid_path_helpers.gd holds their text).
const FROM_TILES := "__eventsheets_grid_from_tiles"
const ROUTE := "__eventsheets_grid_route"

const GRID_HINT := "variable_reference:AStarGrid2D"

const GRID_WORDS := "The variable that holds the grid. Its type is AStarGrid2D."
const CELL_WORDS := "A cell of the tilemap layer (Vector2i)."

## Said on both rows that look for a route.
const BLOCKED_START_WORDS := "A route cannot start on a blocked cell, so free the cell a unit stands on first."


static func get_descriptors() -> Array[ACEDescriptor]:
	var descriptors: Array[ACEDescriptor] = []

	descriptors.append(F.act("GridFromTilemap", "Make Grid From Tilemap", "{grid} = %s({layer}, {empty_blocked}, {physics_layer})" % FROM_TILES, CAT, "Make {grid} from the tiles of {layer}, empty cells {empty_blocked}", "Makes the grid that routes are found on, as large as the part of the layer that holds tiles. A solid tile (one with a collision shape) is blocked. It is a new grid each time: cells blocked, freed or given a cost before are forgotten. For square tiles, and for isometric tiles set to Diamond Right or Diamond Down. Hexagons and the other isometric tiles do not work.") \
		.param_built(_grid_param()) \
		.param("layer", "self", "Tilemap layer", "The TileMapLayer the level is drawn on.", "scene_node") \
		.param_built(_choice_param("empty_blocked", "true", "Empty cells", "Choose free when the layer holds only the walls.", [{"key": "true", "label": "blocked"}, {"key": "false", "label": "free"}])) \
		.param("physics_layer", "0", "Physics layer", "Which of the TILESET's physics layers makes a tile solid, by its number in the tileset.", "expression") \
		.tagged("astar a* path pathfind pathfinding navigation navmesh route board tactics tower defense defence roguelike walls obstacles").featured())

	descriptors.append(F.act("GridBlockCell", "Block Cell", "{grid}.set_point_solid({cell})", CAT, "Block cell {cell} of {grid}", "Routes go around this cell from now on: a tower, a closed door, another unit. The cell must be inside the grid.") \
		.param_built(_grid_param()).param_built(_cell_param()) \
		.tagged("astar a* path pathfinding solid obstacle wall occupy occupied unwalkable"))
	descriptors.append(F.act("GridFreeCell", "Free Cell", "{grid}.set_point_solid({cell}, false)", CAT, "Free cell {cell} of {grid}", "Routes may cross this cell again: a tower sold, a door opened, a unit that left. The cell must be inside the grid.") \
		.param_built(_grid_param()).param_built(_cell_param()) \
		.tagged("astar a* path pathfinding unblock clear walkable open"))
	descriptors.append(F.act("GridCellCost", "Set Cell Cost", "{grid}.set_point_weight_scale({cell}, {cost})", CAT, "Set the cost of cell {cell} of {grid} to {cost}", "Makes a cell slower to cross, such as mud or water, so a route goes around it when that is shorter. The cell must be inside the grid.") \
		.param_built(_grid_param()).param_built(_cell_param()) \
		.param("cost", "2.0", "Cost", "1 is an ordinary cell, 3 counts as three cells.", "expression") \
		.tagged("astar a* path pathfinding weight terrain slow mud"))
	descriptors.append(F.act("GridDiagonal", "Set Diagonal Movement", "{grid}.diagonal_mode = {mode}", CAT, "Set diagonal movement of {grid} to {mode}", "Whether a route may go from a cell to one that touches only its corner. A new grid always allows it.") \
		.param_built(_grid_param()) \
		.param_built(_choice_param("mode", "AStarGrid2D.DIAGONAL_MODE_NEVER", "Diagonal steps", "Never gives routes of straight steps only.", [
			{"key": "AStarGrid2D.DIAGONAL_MODE_NEVER", "label": "never"},
			{"key": "AStarGrid2D.DIAGONAL_MODE_ALWAYS", "label": "always"},
			{"key": "AStarGrid2D.DIAGONAL_MODE_AT_LEAST_ONE_WALKABLE", "label": "when one side is free"},
			{"key": "AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES", "label": "when both sides are free"}])) \
		.tagged("astar a* path pathfinding four eight directions corners"))

	descriptors.append(F.cond("GridCellIsFree", "Cell Is Free", "({grid}.is_in_boundsv({cell}) and not {grid}.is_point_solid({cell}))", CAT, "Cell {cell} of {grid} is free", "True when a route can cross the cell. A blocked cell and a cell outside the grid are not free.") \
		.param_built(_grid_param()).param_built(_cell_param()) \
		.tagged("astar a* path pathfinding blocked solid occupied outside bounds walkable empty"))
	descriptors.append(F.cond("GridHasRoute", "There Is A Route", "%s({grid}, {from}, {to})" % ROUTE, CAT, "There is a route from {from} to {to} in {grid}", "True when a route leads from one cell to the other. False when either cell is blocked or outside the grid. %s" % BLOCKED_START_WORDS) \
		.param_built(_grid_param()) \
		.param("from", "Vector2i(0, 0)", "From", CELL_WORDS, "expression") \
		.param("to", "Vector2i(5, 0)", "To", CELL_WORDS, "expression") \
		.tagged("astar a* path pathfinding reach reachable blocked connected"))

	descriptors.append(F.expr("GridRoute", "Route Between Cells", "%s({grid}, {from}, {to}, {nearest})" % ROUTE, CAT, "route from {from} to {to} in {grid}", "The cells of the shortest route, the first and the last included, as a list for a For Each. An empty list when there is no route. %s" % BLOCKED_START_WORDS) \
		.param_built(_grid_param()) \
		.param("from", "Vector2i(0, 0)", "From", CELL_WORDS, "expression") \
		.param("to", "Vector2i(5, 0)", "To", CELL_WORDS, "expression") \
		.param_choice("nearest", "false", "When there is no way", "As near as possible is for a target that stands on a blocked cell.", [{"key": "false", "label": "an empty list"}, {"key": "true", "label": "as near as possible"}]) \
		.tagged("astar a* path pathfind pathfinding navigation find way shortest steps get_id_path").featured())

	return descriptors


static func _grid_param() -> ACEParam:
	return F.make_param("grid", "String", "grid", "Grid", GRID_WORDS, GRID_HINT)


static func _cell_param() -> ACEParam:
	return F.make_param("cell", "String", "Vector2i(0, 0)", "Cell", CELL_WORDS, "expression")


## A closed choice whose row shows the word that was picked, never the key the code holds.
static func _choice_param(id: String, default_value: String, label: String, words: String, choices: Array) -> ACEParam:
	var param: ACEParam = F.make_param(id, "String", default_value, label, words, "", choices)
	param.display_option_labels = true
	return param


static func section_descriptions() -> Dictionary:
	return {CAT: "Find a way across a tilemap, cell by cell. Keep the grid in a variable of type AStarGrid2D."}

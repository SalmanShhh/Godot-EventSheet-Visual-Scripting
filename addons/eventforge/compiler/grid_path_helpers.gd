# EventForge - the two functions the Grid Pathfinding rows call, as the compiler writes them.
#
# The compiler appends each to a file whose rows call it, once and after everything else, as it does
# with its other shared functions. Their text is a file of its own, read only for a sheet that has
# such a row.
@tool
extends RefCounted


## Each as [name, first line, the lines of its body].
##
## A cell of the layer is set by its own tile after update(), which would clear it again. The layer is
## untyped because a row may name it as `self` or by a node path. A tileset without the physics layer
## asked for has no solid tile; asking a tile about it would print an error for each one.
##
## The parameters and locals have names a sheet is unlikely to use for a variable of its own. One called
## `grid` or `cell` would shadow it, which Godot warns about.
static func all() -> Array[Array]:
	return [
		["__eventsheets_grid_from_tiles",
			"func __eventsheets_grid_from_tiles(read_layer, empty_is_blocked: bool, solid_physics_layer: int) -> AStarGrid2D:",
			["	var made_grid: AStarGrid2D = AStarGrid2D.new()",
			"	if read_layer == null or read_layer.tile_set == null:",
			"		return made_grid",
			"	made_grid.region = read_layer.get_used_rect()",
			"	made_grid.cell_size = read_layer.tile_set.tile_size",
			"	made_grid.update()",
			"	if empty_is_blocked:",
			"		made_grid.fill_solid_region(made_grid.region)",
			"	var has_solid_layer: bool = solid_physics_layer < read_layer.tile_set.get_physics_layers_count()",
			"	for read_cell: Vector2i in read_layer.get_used_cells():",
			"		var read_tile: TileData = read_layer.get_cell_tile_data(read_cell)",
			"		made_grid.set_point_solid(read_cell, has_solid_layer and read_tile != null and read_tile.get_collision_polygons_count(solid_physics_layer) > 0)",
			"	return made_grid"]],
		["__eventsheets_grid_route",
			"func __eventsheets_grid_route(asked_grid: AStarGrid2D, asked_from: Vector2i, asked_to: Vector2i, or_nearest: bool = false) -> Array[Vector2i]:",
			["	if asked_grid == null or not asked_grid.is_in_boundsv(asked_from) or not asked_grid.is_in_boundsv(asked_to):",
			"		return []",
			"	return asked_grid.get_id_path(asked_from, asked_to, or_nearest)"]],
	]

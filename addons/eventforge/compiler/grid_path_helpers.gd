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
static func all() -> Array[Array]:
	return [
		["__eventsheets_grid_from_tiles",
			"func __eventsheets_grid_from_tiles(map, empty_is_blocked: bool, physics_layer: int) -> AStarGrid2D:",
			["	var grid: AStarGrid2D = AStarGrid2D.new()",
			"	if map == null or map.tile_set == null:",
			"		return grid",
			"	grid.region = map.get_used_rect()",
			"	grid.cell_size = map.tile_set.tile_size",
			"	grid.update()",
			"	if empty_is_blocked:",
			"		grid.fill_solid_region(grid.region)",
			"	var has_layer: bool = physics_layer < map.tile_set.get_physics_layers_count()",
			"	for cell: Vector2i in map.get_used_cells():",
			"		var tile: TileData = map.get_cell_tile_data(cell)",
			"		grid.set_point_solid(cell, has_layer and tile != null and tile.get_collision_polygons_count(physics_layer) > 0)",
			"	return grid"]],
		["__eventsheets_grid_route",
			"func __eventsheets_grid_route(grid: AStarGrid2D, from: Vector2i, to: Vector2i, nearest: bool = false) -> Array[Vector2i]:",
			["	if grid == null or not grid.is_in_boundsv(from) or not grid.is_in_boundsv(to):",
			"		return []",
			"	return grid.get_id_path(from, to, nearest)"]],
	]

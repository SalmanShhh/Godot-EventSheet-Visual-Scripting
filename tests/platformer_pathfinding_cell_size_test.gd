# Godot EventSheets - Platformer Pathfinding: cells are measured as the layer draws them - scaled and
# oblong tiles keep width and height apart, and a turned layer is not read.
@tool
class_name PlatformerPathfindingCellSizeTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd"


static func run() -> bool:
	var script: GDScript = load(PACK)
	if script == null:
		return _check("pack loads", false, true)
	var ok: bool = true
	for case: Array in [[Vector2i(32, 32), Vector2(1, 1), Vector2(32, 32)], [Vector2i(32, 32), Vector2(2, 2), Vector2(64, 64)], [Vector2i(32, 16), Vector2(1, 1), Vector2(32, 16)]]:
		var layer: TileMapLayer = _layer(case[0])
		layer.scale = case[1]
		layer.position = Vector2(100, 40)
		var host: CharacterBody2D = CharacterBody2D.new()
		var nav: Node = script.new()
		nav.host = host
		host.add_child(nav)
		nav.build_nav_graph(layer)
		var cell: Vector2 = case[2]
		var label: String = "%s tiles scaled %s" % [case[0], case[1]]
		var world: Vector2 = Vector2(100, 40) + Vector2(3.5, 1.5) * cell
		ok = _check(label + ": a cell's middle in the world and back", [nav._cell_world(Vector2i(3, 1)), nav._world_to_cell(world)], [world, Vector2i(3, 1)]) and ok
		ok = _check(label + ": the grid tile size is the height", nav.grid_tile_size(), cell.y) and ok
		var reach: Vector2 = nav._jump_reach_px()
		ok = _check(label + ": the jump box counts columns by width and rows by height", nav._jump_reach_cells(), Vector2i(int(ceil(reach.x / cell.x)), int(ceil(reach.y / cell.y)))) and ok
		ok = _check(label + ": the floor is there", nav.graph_node_count(), 10) and ok
		host.free()
		layer.free()

	var turned: TileMapLayer = _layer(Vector2i(32, 32))
	turned.rotation = 0.5
	var other: CharacterBody2D = CharacterBody2D.new()
	var blind: Node = script.new()
	blind.host = other
	other.add_child(blind)
	blind.build_nav_graph(turned)
	ok = _check("a turned layer is not read", blind.graph_node_count(), 0) and ok
	other.free()
	turned.free()

	var grid: CharacterBody2D = CharacterBody2D.new()
	var saved: Node = script.new()
	saved.host = grid
	grid.add_child(saved)
	saved.load_obstacle_map_json('{"version": 1, "cell_size": 16, "cell_width": 32, "origin": [0, 0], "size": [4, 4], "cells": [[1, 2, "solid"]]}')
	ok = _check("a saved map of oblong tiles keeps its cells' shape", [saved._cell_size(), saved.obstacle_map_json().contains('"cell_width":32')], [Vector2(32, 16), true]) and ok
	saved.create_obstacle_map(4, 4, 32)
	ok = _check("a new grid is square again", [saved._cell_size(), saved.obstacle_map_json().contains("cell_width")], [Vector2(32, 32), false]) and ok
	grid.free()
	return ok


## A layer with a floor ten tiles long.
static func _layer(tile: Vector2i) -> TileMapLayer:
	var tiles: TileSet = TileSet.new()
	tiles.tile_size = tile
	tiles.add_physics_layer()
	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(Image.create(tile.x, tile.y, false, Image.FORMAT_RGBA8))
	source.texture_region_size = tile
	tiles.add_source(source, 0)
	source.create_tile(Vector2i.ZERO)
	var data: TileData = source.get_tile_data(Vector2i.ZERO, 0)
	data.add_collision_polygon(0)
	var half: Vector2 = Vector2(tile) * 0.5
	data.set_collision_polygon_points(0, 0, PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]))
	var layer: TileMapLayer = TileMapLayer.new()
	layer.tile_set = tiles
	for x in range(10):
		layer.set_cell(Vector2i(x, 3), 0, Vector2i.ZERO)
	return layer


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("platformer_pathfinding_cell_size_test", label, actual, expected)

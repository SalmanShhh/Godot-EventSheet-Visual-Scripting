# Godot EventSheets - Platformer Pathfinding: which physics layer a tile is read on, flipped tiles,
# several tile layers in one map, and collision bodies read by their real shapes.
@tool
class_name PlatformerPathfindingTileLayersTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd"

## Atlas columns: a solid tile and a thin one-way tile on the first physics layer, a thin one-way
## tile on the second, and a solid slope rising to the right.
const SOLID: Vector2i = Vector2i(0, 0)
const THIN: Vector2i = Vector2i(1, 0)
const OTHER_LAYER: Vector2i = Vector2i(2, 0)
const SLOPE: Vector2i = Vector2i(3, 0)


static func run() -> bool:
	var script: GDScript = load(PACK)
	if script == null:
		return _check("pack loads", false, true)
	var ok: bool = true
	ok = _physics_layer_pins(script) and ok
	ok = _flip_pins(script) and ok
	ok = _layer_pins(script) and ok
	ok = _body_pins(script) and ok
	return ok


static func _physics_layer_pins(script: GDScript) -> bool:
	var ok: bool = true
	var map: TileMapLayer = _make_map()
	map.set_cell(Vector2i(0, 0), 0, SOLID)
	map.set_cell(Vector2i(1, 0), 0, OTHER_LAYER)
	var nav: Node = script.new()
	nav.build_nav_graph(map)
	ok = _check("with no host, the first physics layer is read", [nav.tile_state(0, 0), nav.tile_state(1, 0)], ["solid", "clear"]) and ok
	var host: CharacterBody2D = CharacterBody2D.new()
	nav.host = host
	host.collision_mask = 3
	nav.build_nav_graph(map)
	ok = _check("a host meeting both layers reads both", [nav.tile_state(0, 0), nav.tile_state(1, 0)], ["solid", "jump_thru"]) and ok
	host.collision_mask = 2
	nav.build_nav_graph(map)
	ok = _check("a tile with nothing on the layer the host meets is empty", [nav.tile_state(0, 0), nav.tile_state(1, 0)], ["clear", "jump_thru"]) and ok
	host.collision_mask = 8
	nav.build_nav_graph(map)
	ok = _check("a host meeting no layer reads the first, as before", [nav.tile_state(0, 0), nav.tile_state(1, 0)], ["solid", "clear"]) and ok
	host.free()
	nav.free()
	map.free()
	return ok


static func _flip_pins(script: GDScript) -> bool:
	var map: TileMapLayer = _make_map()
	map.set_cell(Vector2i(0, 0), 0, SLOPE)
	map.set_cell(Vector2i(1, 0), 0, SLOPE, TileSetAtlasSource.TRANSFORM_FLIP_H)
	# A thin one-way tile flipped upside down still stands a body, on the bottom of its cell.
	map.set_cell(Vector2i(2, 0), 0, THIN, TileSetAtlasSource.TRANSFORM_FLIP_V)
	var nav: Node = script.new()
	nav.build_nav_graph(map)
	var ok: bool = _check("flipped tiles read the way they are painted", [nav.tile_state(0, 0), nav.tile_state(1, 0), nav.tile_state(2, 0)], ["slope_left", "slope_right", "jump_thru"])
	nav.free()
	map.free()
	return ok


static func _layer_pins(script: GDScript) -> bool:
	var ok: bool = true
	var ground: TileMapLayer = _make_map()
	for x in range(8):
		ground.set_cell(Vector2i(x, 6), 0, SOLID)
	ground.set_cell(Vector2i(6, 3), 0, THIN)
	var platforms: TileMapLayer = _make_map()
	platforms.tile_set = ground.tile_set
	# One tile to the right, so its cell (1, 3) is the map's cell (2, 3).
	platforms.position = Vector2(32, 0)
	platforms.set_cell(Vector2i(1, 3), 0, THIN)
	platforms.set_cell(Vector2i(5, 3), 0, SOLID)
	var nav: Node = script.new()
	nav.build_nav_graph(ground)
	nav.add_tile_layer_to_nav_graph(platforms)
	var count: int = nav.graph_node_count()
	ok = _check("an added layer's tiles are on the map, at their place", nav.tile_state(2, 3), "jump_thru") and ok
	ok = _check("solid on a later layer beats a jump-through platform", nav.tile_state(6, 3), "solid") and ok
	ok = _check("and there are nodes to stand on there", nav.graph_node_exists(2, 2), true) and ok
	nav.add_tile_layer_to_nav_graph(platforms)
	ok = _check("adding a layer twice adds nothing", [nav.graph_node_count(), nav.get("_extra_layers").size()], [count, 1]) and ok
	platforms.set_cell(Vector2i(3, 3), 0, THIN)
	nav.regenerate_region(128.0, 96.0, 1.0, 1.0)
	var partly: Array = _graph(nav)
	nav.regenerate_nav_graph()
	ok = _check("a region rescan over two layers matches a full rebuild", partly, _graph(nav)) and ok
	var scaled: TileMapLayer = _make_map()
	scaled.tile_set = ground.tile_set
	scaled.scale = Vector2(2, 2)
	scaled.set_cell(Vector2i(0, 0), 0, SOLID)
	nav.add_tile_layer_to_nav_graph(scaled)
	ok = _check("a layer at another scale is left out", nav.get("_extra_layers").size(), 1) and ok
	var one: Array[TileMapLayer] = [ground]
	var offsets: Array[Vector2i] = [Vector2i.ZERO]
	ok = _check("one layer's cell is told apart by its tile as painted", nav._tile_signature(Vector2i(6, 3), one, offsets), Vector4i(0, 1, 0, 0)) and ok
	var emptied: Node = script.new()
	emptied.build_nav_graph(ground)
	emptied.add_tile_layer_to_nav_graph(platforms)
	emptied.create_obstacle_map(20, 10, 32)
	ok = _check("an empty obstacle map keeps no tile layer of the old one", [emptied.graph_node_count(), emptied.tile_state(2, 3), emptied.get("_extra_layers").size()], [0, "clear", 0]) and ok
	emptied.free()
	var loaded: Node = script.new()
	loaded.build_nav_graph(ground)
	loaded.add_tile_layer_to_nav_graph(platforms)
	loaded.load_obstacle_map_json('{"cell_size": 32, "size": [20, 10], "cells": [[0, 5, "solid"], [1, 5, "solid"]]}')
	ok = _check("nor does a loaded one", [loaded.graph_node_count(), loaded.get("_extra_layers").size()], [2, 0]) and ok
	loaded.free()
	platforms.free()
	nav.regenerate_nav_graph()
	ok = _check("a freed layer is dropped", [nav.get("_extra_layers").size(), nav.tile_state(2, 3)], [0, "clear"]) and ok
	nav.free()
	scaled.free()
	ground.free()
	return ok


static func _body_pins(script: GDScript) -> bool:
	var ok: bool = true
	var level: Node2D = Node2D.new()
	# A bar at 45 degrees across four cells: its bounding box would fill all sixteen.
	var bar: StaticBody2D = _body(Vector2(64, 64), Vector2(170, 8), false)
	bar.rotation = PI * 0.25
	level.add_child(bar)
	var up: StaticBody2D = _body(Vector2(208, 40), Vector2(32, 10), true)
	level.add_child(up)
	var turned: StaticBody2D = _body(Vector2(272, 40), Vector2(32, 10), true)
	turned.rotation = PI
	level.add_child(turned)
	var nav: Node = script.new()
	nav.create_obstacle_map(12, 6, 32)
	nav.scan_collision_bodies(level)
	nav.regenerate_nav_graph()
	ok = _check("the corners beside a rotated bar stay open", [nav.tile_state(3, 0), nav.tile_state(0, 3)], ["clear", "clear"]) and ok
	ok = _check("the bar itself is there", nav.tile_state(1, 1) != "clear", true) and ok
	ok = _check("a one-way body is a platform only while it faces up", [nav.tile_state(6, 1), nav.tile_state(8, 1)], ["jump_thru", "clear"]) and ok
	var crate: StaticBody2D = _body(Vector2(352, 160), Vector2(64, 64), false)
	level.add_child(crate)
	nav.scan_collision_bodies(level)
	nav.regenerate_nav_graph()
	ok = _check("an upright box fills its own cells and no others", [nav.tile_state(10, 4), nav.tile_state(11, 5), nav.tile_state(9, 4), nav.tile_state(11, 3)], ["solid", "solid", "clear", "clear"]) and ok
	var count: int = nav.graph_node_count()
	nav.scan_collision_bodies(level)
	nav.regenerate_nav_graph()
	ok = _check("scanning again replaces what was read", nav.graph_node_count(), count) and ok
	up.position.x += 64.0
	nav.regenerate_region_by_node(up)
	ok = _check("a moved body is read at its new place", [nav.tile_state(6, 1), nav.tile_state(8, 1)], ["clear", "jump_thru"]) and ok
	up.free()
	nav.regenerate_nav_graph()
	ok = _check("a freed body's cells leave the map", nav.tile_state(8, 1), "clear") and ok
	nav.free()
	level.free()
	return ok


static func _body(at: Vector2, size: Vector2, one_way: bool) -> StaticBody2D:
	var body: StaticBody2D = StaticBody2D.new()
	body.position = at
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rectangle: RectangleShape2D = RectangleShape2D.new()
	rectangle.size = size
	shape.shape = rectangle
	shape.one_way_collision = one_way
	body.add_child(shape)
	return body


static func _graph(nav: Node) -> Array:
	var lines: Array = []
	for cell: Vector2i in nav.get("_nodes"):
		var links: Array = []
		for index in range(nav.graph_node_connection_count(cell.x, cell.y)):
			links.append("%s %s" % [nav.graph_node_connection_kind(cell.x, cell.y, index), str(nav.get("_edges")[cell][index].to)])
		links.sort()
		lines.append("%s: %s" % [str(cell), ", ".join(PackedStringArray(links))])
	lines.sort()
	return lines


static func _make_map() -> TileMapLayer:
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = Vector2i(32, 32)
	tile_set.add_physics_layer()
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(1, 2)
	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	var image: Image = Image.create(128, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(32, 32)
	tile_set.add_source(source, 0)
	var full: PackedVector2Array = PackedVector2Array([Vector2(-16, -16), Vector2(16, -16), Vector2(16, 16), Vector2(-16, 16)])
	var thin: PackedVector2Array = PackedVector2Array([Vector2(-16, -16), Vector2(16, -16), Vector2(16, -8), Vector2(-16, -8)])
	var rising: PackedVector2Array = PackedVector2Array([Vector2(-16, 16), Vector2(16, -16), Vector2(16, 16)])
	var shapes: Array = [full, thin, thin, rising]
	for index in range(4):
		source.create_tile(Vector2i(index, 0))
		var tile_data: TileData = source.get_tile_data(Vector2i(index, 0), 0)
		var layer: int = 1 if index == 2 else 0
		tile_data.add_collision_polygon(layer)
		tile_data.set_collision_polygon_points(layer, 0, shapes[index])
		tile_data.set_collision_polygon_one_way(layer, 0, index == 1 or index == 2)
	var map: TileMapLayer = TileMapLayer.new()
	map.tile_set = tile_set
	return map


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("platformer_pathfinding_tile_layers_test", label, actual, expected)

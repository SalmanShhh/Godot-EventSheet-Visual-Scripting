# Godot EventSheets - Platformer Pathfinding: a Map Tag's store takes what is registered before the
# build, keeps one copy of the same door, lift or platform, shares one grid and ends with its level.
@tool
class_name PlatformerPathfindingSharedMapTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd"
const MOVEMENT := "res://eventsheet_addons/platformer_movement/platformer_movement_behavior.gd"


static func run() -> bool:
	var script: GDScript = load(PACK)
	if script == null:
		return _check("pack loads", false, true)
	var ok: bool = true
	(script.get("_shared_maps") as Dictionary).erase("store_test")

	var level: Node2D = Node2D.new()
	var first: Node = _agent(script, level)
	var second: Node = _agent(script, level)
	first.add_portal(16.0, 80.0, 208.0, 80.0, true)
	ok = _check("a door added before any build is in the store", second.portal_count(), 1) and ok
	second.add_portal(208.0, 80.0, 16.0, 80.0, true)
	ok = _check("the same door from another agent adds nothing and names the first", [second.portal_count(), second.last_portal_id()], [1, first.last_portal_id()]) and ok

	_fill(first)
	second.create_obstacle_map(10, 4, 32)
	ok = _check("a second Create Obstacle Map of the same size joins the grid", [second.tile_state(4, 3), second.graph_node_count()], ["solid", 10]) and ok
	for agent: Node in [first, second]:
		agent.add_elevator_stop("lift", 16.0, 80.0, 100.0, "lift")
		agent.add_elevator_stop("lift", 304.0, 80.0, 100.0, "lift")
	ok = _check("a lift registered twice has one stop each", first.portal_count(), 2) and ok
	first.remove_portals_by_tag("lift")
	first.add_elevator_stop("lift", 16.0, 80.0, 100.0, "lift")
	first.add_elevator_stop("lift", 304.0, 80.0, 100.0, "lift")
	ok = _check("its stops go with its last portal, so adding it again does not pile up", first.portal_count(), 2) and ok

	level.free()
	var next_level: Node2D = Node2D.new()
	var third: Node = _agent(script, next_level)
	ok = _check("the next level starts with an empty store", [third.portal_count(), third.graph_node_count()], [0, 0]) and ok
	_fill(third)
	var fourth: Node = _agent(script, next_level)
	fourth.host.free()
	third.host.free()
	var fifth: Node = _agent(script, next_level)
	ok = _check("the store outlives its agents", [fifth.portal_count(), fifth.tile_state(4, 3)], [0, "solid"]) and ok
	next_level.free()
	(script.get("_shared_maps") as Dictionary).erase("store_test")
	ok = _own_nodes(script) and ok
	ok = _overlapping_levels(script) and ok
	ok = _two_kinds(script) and ok
	(script.get("_shared_maps") as Dictionary).erase("store_test")
	return ok


# A map without tiles goes on for the agents left when the node the first one was under is freed.
static func _own_nodes(script: GDScript) -> bool:
	var ok: bool = true
	var world: Node2D = Node2D.new()
	var first_wave: Node2D = Node2D.new()
	var second_wave: Node2D = Node2D.new()
	world.add_child(first_wave)
	world.add_child(second_wave)
	var first: Node = _agent(script, first_wave)
	_fill(first)
	var second: Node = _agent(script, second_wave)
	second.portal_count()
	first_wave.free()
	ok = _check("the map outlives the first wave's node", [second.graph_node_count(), second.tile_state(4, 3)], [10, "solid"]) and ok
	var third: Node = _agent(script, second_wave)
	third.portal_count()
	ok = _check("and a later agent joins it", third.graph_node_count(), 10) and ok
	second_wave.free()
	var next: Node = _agent(script, world)
	next.portal_count()
	ok = _check("with no agent left it is over", [next.graph_node_count(), next.tile_state(4, 3)], [0, ""]) and ok
	world.free()
	(script.get("_shared_maps") as Dictionary).erase("store_test")
	return ok


# The next level is added before the old one is freed: the old one's doors go with it.
static func _overlapping_levels(script: GDScript) -> bool:
	var ok: bool = true
	var levels: Array[Node2D] = []
	var agents: Array[Node] = []
	for index in range(2):
		var level: Node2D = Node2D.new()
		var map: TileMapLayer = _floor_map()
		level.add_child(map)
		var nav: Node = _agent(script, level)
		nav.build_nav_graph(map)
		nav.add_portal(16.0 + 32.0 * index, 80.0, 208.0, 80.0, true)
		nav.add_hazard(300.0 + 10.0 * index, 80.0, 8.0, 8.0, false)
		levels.append(level)
		agents.append(nav)
	levels[0].free()
	ok = _check("what the freed level registered is gone, the new level's stays", [agents[1].portal_count(), agents[1].get("_hazards").size()], [1, 1]) and ok
	levels[1].free()
	(script.get("_shared_maps") as Dictionary).erase("store_test")
	return ok


# One agent jumps further, the other higher: the links hold the jumps of both, whoever comes first.
static func _two_kinds(script: GDScript) -> bool:
	var ok: bool = true
	var probe: Node = script.new()
	probe.set_max_paths_per_tick(1000000)
	for high_first: bool in [false, true]:
		var level: Node2D = Node2D.new()
		var fast: Node = _agent(script, level, 340.0, -380.0)
		var high: Node = _agent(script, level, 120.0, -640.0)
		var order: Array[Node] = [fast, high]
		if high_first:
			order.reverse()
		# A wide pit to the right for the one, a ledge five up on the left for the other.
		for nav: Node in order:
			nav.build_budget_ms = 0.0
		order[0].create_obstacle_map(30, 12, 32)
		for x in range(0, 30):
			if x < 14 or x > 20:
				order[0].set_tile_state(x, 10, "solid")
		for x in range(0, 5):
			order[0].set_tile_state(x, 5, "solid")
		order[0].regenerate_nav_graph()
		for round_index in range(2):
			for nav: Node in order:
				nav.host.position = order[0].grid_to_world(10, 9)
				var goal: Vector2 = order[0].grid_to_world(26, 9) if nav == fast else order[0].grid_to_world(1, 4)
				nav.find_path_to(goal.x, goal.y, "reach")
				ok = _check("%s crosses (high first: %s, round %d)" % ["fast" if nav == fast else "high", high_first, round_index], nav.has_path(), true) and ok
		var ledge: Vector2 = fast.grid_to_world(1, 4)
		fast.find_path_to(ledge.x, ledge.y, "reach")
		ok = _check("and neither is given the other's jumps", fast.has_path(), false) and ok
		level.free()
		(script.get("_shared_maps") as Dictionary).erase("store_test")
	probe.set_max_paths_per_tick(8)
	probe.free()
	return ok


## A tile layer with a row of ten solid tiles.
static func _floor_map() -> TileMapLayer:
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = Vector2i(32, 32)
	tile_set.add_physics_layer()
	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(Image.create(32, 32, false, Image.FORMAT_RGBA8))
	source.texture_region_size = Vector2i(32, 32)
	tile_set.add_source(source, 0)
	source.create_tile(Vector2i.ZERO)
	var tile_data: TileData = source.get_tile_data(Vector2i.ZERO, 0)
	tile_data.add_collision_polygon(0)
	tile_data.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-16, -16), Vector2(16, -16), Vector2(16, 16), Vector2(-16, 16)]))
	var map: TileMapLayer = TileMapLayer.new()
	map.tile_set = tile_set
	for x in range(10):
		map.set_cell(Vector2i(x, 3), 0, Vector2i.ZERO)
	return map


## An agent on the tag under `level`; freeing its host frees the behaviour with it.
static func _agent(script: GDScript, level: Node2D, speed: float = 0.0, jump: float = 0.0) -> Node:
	var host: CharacterBody2D = CharacterBody2D.new()
	level.add_child(host)
	if speed > 0.0:
		var movement: Node = (load(MOVEMENT) as GDScript).new()
		movement.set("move_speed", speed)
		movement.set("jump_velocity", jump)
		host.add_child(movement)
	var nav: Node = script.new()
	nav.map_tag = "store_test"
	nav.host = host
	host.add_child(nav)
	return nav


static func _fill(nav: Node) -> void:
	nav.create_obstacle_map(10, 4, 32)
	for x in range(10):
		nav.set_tile_state(x, 3, "solid")
	nav.regenerate_nav_graph()


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("platformer_pathfinding_shared_map_test", label, actual, expected)

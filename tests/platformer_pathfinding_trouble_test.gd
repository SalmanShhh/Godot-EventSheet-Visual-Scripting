# Godot EventSheets - Platformer Pathfinding: Give Up After ends a route that gets no nearer, patrols
# turn by the room between bodies and measure their platform again, a marker patrol says which way
# it walks, and a portal holds a place given by hand.
@tool
class_name PlatformerPathfindingTroubleTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd"


static func run() -> bool:
	var script: GDScript = load(PACK)
	if script == null:
		return _check("pack loads", false, true)
	var ok: bool = true
	var host: CharacterBody2D = _body(20.0)
	var nav: Node = script.new()
	nav.host = host
	host.add_child(nav)
	nav.create_obstacle_map(20, 8, 32)
	for x in range(20):
		nav.set_tile_state(x, 6, "solid")
	for x in range(0, 6):
		nav.set_tile_state(x, 2, "solid")
	nav.regenerate_nav_graph()
	var budget: int = script.get("_shared_max_paths_per_tick")
	nav.set_max_paths_per_tick(0)

	# Give Up After: two re-plans without getting a tile closer, the third trouble ends it.
	var failed: Array = []
	nav.path_failed.connect(func() -> void: failed.append(nav.path_fail_reason()))
	host.position = nav._cell_world(Vector2i(8, 5))
	var goal: Vector2 = nav._cell_world(Vector2i(18, 5))
	nav.find_path_to(goal.x, goal.y, "nearest")
	var troubles: Array = [nav._gives_up()]
	nav.give_up_after = 2
	troubles.append_array([nav._gives_up(), nav._gives_up()])
	host.position = nav._cell_world(Vector2i(10, 5))
	troubles.append_array([nav._gives_up(), nav._gives_up(), nav._gives_up()])
	ok = _check("0 never gives up; nearer starts the count again; then one failure",
		[troubles, failed, nav._path.is_empty()], [[false, false, false, false, false, true], ["no_progress"], true]) and ok
	nav.give_up_after = 0

	# A guard knocked off its platform measures the one it stands on.
	host.position = nav._cell_world(Vector2i(2, 1))
	nav._measure_patrol_ends()
	var upper: Array = nav._patrol_ends.duplicate()
	host.position = nav._cell_world(Vector2i(10, 5))
	nav._measure_patrol_ends()
	ok = _check("the ends follow the platform stood on", [upper[1].x - upper[0].x, nav._patrol_ends[1].x - nav._patrol_ends[0].x], [160.0, 608.0]) and ok

	# A marker patrol says which way it is walking.
	var marker: Node2D = Node2D.new()
	nav._patrol_markers.append(marker)
	nav._patrol_marker_index = 0
	nav._patrolling = true
	var ways: Array = []
	for x: float in [600.0, 40.0]:
		marker.position = Vector2(x, host.position.y)
		ways.append(nav.patrol_direction())
	nav._patrol_dwelling = true
	ways.append(nav.patrol_direction())
	ok = _check("Patrol Direction on a marker patrol, and 0 while it waits", ways, [1, -1, 0]) and ok
	nav._end_patrol()
	marker.free()

	# A portal made from nodes keeps the place it is then given by hand.
	var door: Node2D = Node2D.new()
	door.position = nav._cell_world(Vector2i(3, 5))
	var exit_door: Node2D = Node2D.new()
	exit_door.position = nav._cell_world(Vector2i(8, 5))
	nav.add_portal_from_nodes(door, exit_door, true, "instant", 1.0, 100.0, "")
	nav.set_portal_position(nav.last_portal_id(), 400.0, 176.0, 528.0, 176.0)
	nav._follow_portal_nodes()
	ok = _check("Set Portal Position lets go of the nodes", [nav._portals[0].from, nav._portals[0].to], [Vector2(400, 176), Vector2(528, 176)]) and ok
	nav.add_portal(48.0, 176.0, 300.0, -200.0, false)
	ok = _check("a portal with an end off the ground is kept and has been reported", [nav.portal_count(), nav._portals[1].warned, nav._portals[0].warned], [2, true, false]) and ok
	door.free()
	exit_door.free()
	nav.set_max_paths_per_tick(budget)
	host.free()
	return ok


static func _body(width: float) -> CharacterBody2D:
	var host: CharacterBody2D = CharacterBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	var box: RectangleShape2D = RectangleShape2D.new()
	box.size = Vector2(width, 28)
	shape.shape = box
	host.add_child(shape)
	return host


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("platformer_pathfinding_trouble_test", label, actual, expected)

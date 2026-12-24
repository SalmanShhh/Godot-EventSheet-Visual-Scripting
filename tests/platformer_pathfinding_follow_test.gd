# Godot EventSheets - Platformer Pathfinding: Find Path To Node keeps following through arrival and
# failure, and only the things that replace it end it. Ticked by hand with auto control off.
@tool
class_name PlatformerPathfindingFollowTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd"


static func run() -> bool:
	var script: GDScript = load(PACK)
	if script == null:
		return _check("pack loads", false, true)
	var ok: bool = true
	var nav: Node = script.new()
	var host: CharacterBody2D = CharacterBody2D.new()
	nav.host = host
	nav.auto_control = false
	# Nothing moves here, so the stuck watchdog would plan again on its own.
	nav.stuck_timeout = 1000.0
	var budget: int = script._shared_max_paths_per_tick
	script._shared_max_paths_per_tick = 1000000
	# A floor, and a shelf far above it that no jump reaches.
	nav.create_obstacle_map(20, 16, 32)
	for x in range(20):
		nav.set_tile_state(x, 14, "solid")
	for x in range(14, 18):
		nav.set_tile_state(x, 3, "solid")
	nav.regenerate_nav_graph()
	host.position = nav.grid_to_world(2, 13)
	var target: Node2D = Node2D.new()
	target.position = nav.grid_to_world(15, 2)
	var seen: Dictionary = {"failed": 0, "found": 0}
	nav.path_failed.connect(func() -> void: seen.failed += 1)
	nav.path_found.connect(func() -> void: seen.found += 1)

	nav.find_path_to_node(target, "reach")
	for tick in range(20):
		nav._physics_process(0.6)
	ok = _check("an unreachable node fails once, not every interval", [seen.failed, nav._following, nav.has_path()], [1, true, false]) and ok
	target.position += Vector2(32, 0)
	nav._physics_process(0.6)
	ok = _check("moving while still unreachable stays quiet", seen.failed, 1) and ok
	target.position = nav.grid_to_world(9, 13)
	nav._physics_process(0.6)
	ok = _check("and it is followed once it can be reached", [seen.found, nav.has_path()], [1, true]) and ok

	nav.find_path_to(nav.grid_to_world(5, 13).x, nav.grid_to_world(5, 13).y, "nearest")
	target.position = nav.grid_to_world(12, 13)
	seen.found = 0
	for tick in range(10):
		nav._physics_process(0.6)
	ok = _check("Find Path To a spot ends the follow", [nav._following, seen.found, nav.path_goal_cell()], [false, 0, Vector2i(5, 13)]) and ok

	nav.find_path_to_node(target, "nearest")
	nav.stop_pathfinding()
	ok = _check("Stop Pathfinding ends it", nav._following, false) and ok

	nav.find_path_to_node(target, "nearest")
	target.free()
	nav._physics_process(0.6)
	ok = _check("a freed node ends the follow and the route under way runs on", [nav._following, nav.has_path(), nav.path_goal_cell()], [false, true, Vector2i(12, 13)]) and ok
	nav.free()
	host.free()
	script._shared_max_paths_per_tick = budget
	return ok


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("platformer_pathfinding_follow_test", label, actual, expected)

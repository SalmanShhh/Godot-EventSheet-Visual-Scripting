# Godot EventSheets - Platformer Pathfinding: when being near a waypoint counts, and which ground is a
# slope to be walked up rather than hopped.
@tool
class_name PlatformerPathfindingArrivalTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd"


static func run() -> bool:
	var script: GDScript = load(PACK)
	var ok: bool = _check("pack loads", script != null, true)
	if script == null:
		return false
	ok = _may_arrive_pins(script) and ok
	ok = _slope_pins(script) and ok
	ok = _missed_leg_pins(script) and ok
	ok = _leap_request_pins(script) and ok
	return ok


## An agent on a flat floor with a route under way, ticked by hand.
static func _walker(script: GDScript) -> Node:
	var nav: Node = script.new()
	var host: CharacterBody2D = CharacterBody2D.new()
	nav.host = host
	nav.auto_control = false
	nav.create_obstacle_map(12, 6, 32)
	for x in range(12):
		nav.set_tile_state(x, 5, "solid")
	nav.regenerate_nav_graph()
	host.position = nav.grid_to_world(1, 4)
	nav.find_path_to(nav.grid_to_world(9, 4).x, nav.grid_to_world(9, 4).y, "nearest")
	return nav


## One quiet re-plan for a leg that came down somewhere else; the next miss of it is left to the stuck
## watchdog, until the leg has been made.
static func _missed_leg_pins(script: GDScript) -> bool:
	var budget: int = script._shared_max_paths_per_tick
	script._shared_max_paths_per_tick = 1000000
	var nav: Node = _walker(script)
	var repaths: Array = [0]
	nav.repathed.connect(func() -> void: repaths[0] += 1)
	var first: bool = nav._replan_missed_leg()
	var again: bool = nav._replan_missed_leg()
	var ok: bool = _check("one quiet re-plan, then none", [first, again, repaths[0]], [true, false, 1])
	nav._advance_waypoint()
	ok = _check("a leg that is made is forgotten", nav._missed_legs.size(), 0) and ok
	nav.stop_pathfinding()
	ok = _check("and so is everything when the route ends", nav._missed_legs.size(), 0) and ok
	nav.host.free()
	nav.free()
	script._shared_max_paths_per_tick = budget
	return ok


## A route asked for in the middle of a jump waits for the landing, as one asked during a ride does.
static func _leap_request_pins(script: GDScript) -> bool:
	var budget: int = script._shared_max_paths_per_tick
	script._shared_max_paths_per_tick = 1000000
	var nav: Node = _walker(script)
	nav._awaiting_landing = true
	nav.find_path_to(nav.grid_to_world(4, 4).x, nav.grid_to_world(4, 4).y, "nearest")
	var ok: bool = _check("held, the jump's route still driving", [nav.is_path_pending(), nav.path_goal_cell()], [true, Vector2i(9, 4)])
	nav._awaiting_landing = false
	nav._physics_process(0.016)
	ok = _check("and run once it is over", [nav.is_path_pending(), nav.path_goal_cell()], [false, Vector2i(4, 4)]) and ok
	nav.host.free()
	nav.free()
	script._shared_max_paths_per_tick = budget
	return ok


## A body that has never moved is not on the floor, so every row here is the in-the-air answer.
static func _may_arrive_pins(script: GDScript) -> bool:
	var ok: bool = true
	var nav: Node = script.new()
	var host: CharacterBody2D = CharacterBody2D.new()
	nav.host = host
	nav.auto_control = true
	# [label, current leg, next leg ("" = this is the last one), dropped, expected]
	var rows: Array = [
		["the last leg in the air", "walk", "", false, false],
		["a jump in the air", "jump", "walk", false, false],
		["a double jump in the air", "double_jump", "walk", false, false],
		["a coyote jump in the air", "coyote_jump", "walk", false, false],
		["a drop in the air", "fall_through", "walk", true, false],
		["a drop that has not happened yet", "fall_through", "walk", false, false],
		["walking over a point, more walking next", "walk", "walk", false, true],
		["walking over a point, a platform next", "walk", "platform", false, true],
		["walking over a point, a portal next", "walk", "portal_gradual", false, true],
		["walking over a point, a jump next", "walk", "jump", false, false],
		["walking over a point, a drop next", "walk", "fall_through", false, false],
		["a fall passing a point before a walk", "fall", "walk", false, true],
	]
	for row: Array in rows:
		nav._path.clear()
		nav._path.append(_waypoint(script, row[1]))
		if row[2] != "":
			nav._path.append(_waypoint(script, row[2]))
		nav._path_index = 0
		nav._dropped_this_segment = row[3]
		ok = _check(row[0], nav._may_arrive(row[1]), row[4]) and ok
	nav.auto_control = false
	ok = _check("a custom driver decides for itself", nav._may_arrive("jump"), true) and ok
	nav.auto_control = true
	host.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	ok = _check("a floating body has no floor to wait for", nav._may_arrive("jump"), true) and ok
	host.free()
	nav.free()
	return ok


static func _slope_pins(script: GDScript) -> bool:
	var ok: bool = true
	var nav: Node = script.new()
	# The ground under cell (x, 0) is at (x, 1).
	var grounds: Array = ["slope_left", "slope_right", "jump_thru_slope_left", "jump_thru_slope_right", "solid", "jump_thru"]
	for x in range(grounds.size()):
		nav._states[Vector2i(x, 1)] = grounds[x]
	var rightward: Array = []
	var leftward: Array = []
	for x in range(grounds.size()):
		rightward.append(nav._slope_ahead(Vector2i(x, 0), 1))
		leftward.append(nav._slope_ahead(Vector2i(x, 0), -1))
	ok = _check("heading right, only the slopes rising right are walked", rightward, [true, false, true, false, false, false]) and ok
	ok = _check("heading left, only the slopes rising left are walked", leftward, [false, true, false, true, false, false]) and ok
	ok = _check("standing still, nothing is a slope ahead", nav._slope_ahead(Vector2i(0, 0), 0), false) and ok
	nav.free()
	return ok


static func _waypoint(script: GDScript, action: String) -> Variant:
	var waypoint: Variant = script.NavWaypoint.new()
	waypoint.action = action
	return waypoint


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("platformer_pathfinding_arrival_test", label, actual, expected)

# Godot EventSheets - Platformer Pathfinding: a moving platform is linked from the ledges beside its
# measured deck, goes when it is removed or freed, and is boarded only when the deck is there.
@tool
class_name PlatformerPathfindingMovingPlatformTest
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
	var budget: int = script._shared_max_paths_per_tick
	script._shared_max_paths_per_tick = 1000000
	# Two ledges with a pit of 12 cells between them, their tops at y 96.
	nav.create_obstacle_map(20, 8, 32)
	for x in [0, 1, 2, 3, 16, 17, 18, 19]:
		nav.set_tile_state(x, 3, "solid")
	nav.regenerate_nav_graph()
	host.position = nav.grid_to_world(1, 2)

	for width: float in [32.0, 96.0, 250.0]:
		var deck: Node2D = _deck(Vector2(width, 16.0))
		var from: Vector2 = Vector2(128.0 + width * 0.5 + 2.0, 104.0)
		var to: Vector2 = Vector2(512.0 - width * 0.5 - 2.0, 104.0)
		deck.position = from
		nav.add_moving_platform(deck, from.x, from.y, to.x, to.y)
		nav.add_moving_platform(deck, from.x, from.y, to.x, to.y)
		ok = _check("a %d px deck is registered once and linked between the two ledge cells" % int(width), [nav._moving_platforms.size(), _links(nav)], [1, ["(3, 2)>(16, 2)", "(16, 2)>(3, 2)"]]) and ok
		nav.remove_moving_platform(deck)
		ok = _check("Remove Moving Platform takes its links at once", [nav._moving_platforms.size(), _links(nav)], [0, []]) and ok
		deck.free()

	var far: Node2D = _deck(Vector2(96.0, 16.0))
	far.position = Vector2(300.0, 104.0)
	nav.add_moving_platform(far, 300.0, 104.0, 462.0, 104.0)
	ok = _check("an end with no ledge beside the deck makes no link", _links(nav), []) and ok
	nav.remove_moving_platform(far)

	far.position = Vector2(178.0, 104.0)
	nav.add_moving_platform(far, 178.0, 104.0, 462.0, 104.0)
	nav.find_path_to(nav.grid_to_world(18, 2).x, nav.grid_to_world(18, 2).y, "reach")
	ok = _check("the route crosses on the platform", [nav.has_path(), nav._path.any(func(step) -> bool: return step.action == "platform")], [true, true]) and ok
	var ride = nav._moving_platforms[0]
	var source: Vector2i = Vector2i(3, 2)
	host.position = nav.grid_to_world(3, 2)
	ride.still = 1.0
	ok = _check("a deck standing beside the ledge is walked onto", nav._can_board(ride, nav._deck_at(ride, ride.a), nav._deck_at(ride, ride.a), source), true) and ok
	ok = _check("one still out over the pit is not", nav._can_board(ride, nav._deck_at(ride, ride.a.lerp(ride.b, 0.3)), nav._deck_at(ride, ride.a), source), false) and ok
	ride.dwell = 2.0
	ride.moved = true
	ride.still = 1.95
	ok = _check("nor one that is about to leave", nav._can_board(ride, nav._deck_at(ride, ride.a), nav._deck_at(ride, ride.a), source), false) and ok

	ride.dwell_b = 2.0
	ride.dwell = 0.2
	ok = _check("a deck may rest longer at one end than at the other", [nav._can_board(ride, nav._deck_at(ride, ride.b), nav._deck_at(ride, ride.b), Vector2i(16, 2)), nav._can_board(ride, nav._deck_at(ride, ride.a), nav._deck_at(ride, ride.a), source)], [false, false]) and ok
	ride.still = 0.5
	host.position = nav.grid_to_world(16, 2)
	ok = _check("so it is boarded at the end with time left", nav._can_board(ride, nav._deck_at(ride, ride.b), nav._deck_at(ride, ride.b), Vector2i(16, 2)), true) and ok

	# Stepping off: in the air between the deck and the ledge it keeps to the ledge, the deck gone or not.
	var step = nav._path.filter(func(one) -> bool: return one.action == "platform")[0]
	nav._path_index = nav._path.find(step)
	far.position = Vector2(440.0, 104.0)
	host.position = Vector2(505.0, 84.0)
	nav._watch_ride(ride, 0.0)
	nav._boarded = true
	nav._stepping_off = true
	nav._step_ride(step, 0.016)
	ok = _check("stepping off, the ledge stays the aim after the deck has left", [nav._move_axis > 0.0, nav._stepping_off], [true, true]) and ok
	nav._stepping_off = false
	nav._step_ride(step, 0.016)
	ok = _check("on the way aboard the deck is the aim", nav._move_axis < 0.0, true) and ok
	var stuck: Array[int] = [0]
	nav.waypoint_stuck.connect(func() -> void: stuck[0] += 1)
	nav._missed_exits = 0
	nav._count_missed_exit(ride, 0.2)
	ok = _check("one stop missed is no trouble yet", [stuck[0], ride.warned_exit], [0, false]) and ok
	nav._count_missed_exit(ride, 0.2)
	ok = _check("the second fires On Waypoint Stuck and names the platform", [stuck[0], ride.warned_exit], [1, true]) and ok

	far.free()
	host.position = nav.grid_to_world(3, 2)
	nav.find_path_to(nav.grid_to_world(18, 2).x, nav.grid_to_world(18, 2).y, "reach")
	ok = _check("a freed platform is forgotten and no route crosses the pit", [nav._moving_platforms.size(), _links(nav), nav.has_path()], [0, [], false]) and ok
	nav.free()
	host.free()
	script._shared_max_paths_per_tick = budget
	return ok


static func _deck(size: Vector2) -> Node2D:
	var deck: AnimatableBody2D = AnimatableBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	var box: RectangleShape2D = RectangleShape2D.new()
	box.size = size
	shape.shape = box
	deck.add_child(shape)
	return deck


static func _links(nav: Node) -> Array:
	var found: Array = []
	for cell in nav._edges:
		for edge in nav._edges[cell]:
			if edge.kind == "platform":
				found.append("%s>%s" % [cell, edge.to])
	found.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return found


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("platformer_pathfinding_moving_platform_test", label, actual, expected)

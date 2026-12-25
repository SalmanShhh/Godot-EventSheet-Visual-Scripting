# Godot EventSheets - Platformer Pathfinding: an agent gets the headroom its body needs, hazards
# follow a group and leave hand-made ones alone, a jump is judged by the body along its flight, a
# hazard that has stopped shrinks back, and the nearest reachable cell is not under a crusher.
@tool
class_name PlatformerPathfindingFitTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd"


static func run() -> bool:
	var script: GDScript = load(PACK)
	if script == null:
		return _check("pack loads", false, true)
	var ok: bool = true
	# No frame passes here, so the shared budget of routes a tick would run out.
	var budget: int = script.get("_shared_max_paths_per_tick")
	script.set("_shared_max_paths_per_tick", 0)
	ok = _headroom(script) and ok
	ok = _groups(script) and ok
	ok = _arcs(script) and ok
	script.set("_shared_max_paths_per_tick", budget)
	return ok


static func _headroom(script: GDScript) -> bool:
	var ok: bool = true
	var seen: Array = []
	for case: Array in [[28.0, 2], [28.0, 1], [80.0, 2]]:
		var made: Array = _agent(script, case[0])
		var nav: Node = made[1]
		nav.headroom = case[1]
		nav.create_obstacle_map(20, 8, 32)
		for x in range(20):
			nav.set_tile_state(x, 6, "solid")
		# A tunnel one tile high under a block from x 6 to 9, two high from x 13 to 15.
		for x in range(6, 10):
			for y in range(0, 5):
				nav.set_tile_state(x, y, "solid")
		for x in range(13, 16):
			for y in range(0, 4):
				nav.set_tile_state(x, y, "solid")
		nav.regenerate_nav_graph()
		seen.append([nav._headroom_cells(), nav.graph_node_exists(7, 5), nav.graph_node_exists(14, 5), nav.graph_node_exists(2, 5)])
		made[0].free()
	ok = _check("[cells needed, one-high tunnel, two-high tunnel, open floor] for 28 px, 28 px at headroom 1 and 80 px",
		seen, [[2, false, true, true], [1, true, true, true], [3, false, false, true]]) and ok

	# A shared map is built for the smallest, and the taller agent leaves the low cells out.
	(script.get("_shared_maps") as Dictionary).erase("fit_test")
	var small: Array = _agent(script, 28.0, "fit_test")
	var tall: Array = _agent(script, 80.0, "fit_test")
	small[1].headroom = 1
	small[1].create_obstacle_map(20, 8, 32)
	for x in range(20):
		small[1].set_tile_state(x, 6, "solid")
	for x in range(6, 10):
		for y in range(0, 5):
			small[1].set_tile_state(x, y, "solid")
	small[1].regenerate_nav_graph()
	var ends: Array = []
	for made: Array in [small, tall]:
		made[0].position = made[1]._cell_world(Vector2i(2, 5))
		var goal: Vector2 = made[1]._cell_world(Vector2i(17, 5))
		made[1].find_path_to(goal.x, goal.y, "nearest")
		ends.append(made[1].path_goal_cell())
	ok = _check("on one Map Tag the small agent goes through and the tall one stops short", ends, [Vector2i(17, 5), Vector2i(5, 5)]) and ok
	small[0].free()
	tall[0].free()
	(script.get("_shared_maps") as Dictionary).erase("fit_test")
	return ok


static func _groups(script: GDScript) -> bool:
	var ok: bool = true
	var made: Array = _agent(script, 28.0)
	var nav: Node = made[1]
	nav.create_obstacle_map(20, 4, 32)
	var spikes: Node2D = Node2D.new()
	spikes.position = Vector2(208, 80)
	var saw: Node2D = Node2D.new()
	saw.position = Vector2(400, 80)
	nav.add_hazard_from_node(saw, false)
	nav.add_hazard_group("spikes", true)
	nav._match_group_hazards({spikes: "spikes", saw: "spikes"})
	ok = _check("a member is added and a hand-made hazard is kept as it was",
		[nav.hazard_count(), nav.hazard_at(208, 80), nav.hazard_at(400, 80)], [2, 2, 1]) and ok
	nav.add_hazard_group("spikes", false)
	nav._match_group_hazards({spikes: "spikes", saw: "spikes"})
	ok = _check("running it again changes Deadly, on the group's own only", [nav.hazard_at(208, 80), nav.hazard_at(400, 80)], [1, 1]) and ok
	nav._match_group_hazards({saw: "spikes"})
	ok = _check("a node that leaves the group goes", [nav.hazard_count(), nav.hazard_at(208, 80)], [1, 0]) and ok
	nav._match_group_hazards({spikes: "spikes"})
	spikes.free()
	nav._match_group_hazards({})
	ok = _check("a freed node goes, the hand-made one stays", nav.hazard_count(), 1) and ok

	nav.add_hazard(0, 0, 32, 32, true)
	nav.set_tile_hazard(5, 2, "deadly")
	nav.clear_hazards_of_kind("from_nodes")
	ok = _check("Clear Hazards Of Kind takes one kind and forgets the groups", [nav.hazard_count(), nav._hazard_groups.size()], [2, 0]) and ok
	nav.clear_hazards_of_kind("tiles")
	ok = _check("then the marked cell", nav.hazard_count(), 1) and ok
	saw.free()
	made[0].free()
	return ok


static func _arcs(script: GDScript) -> bool:
	var ok: bool = true
	var made: Array = _agent(script, 28.0)
	var nav: Node = made[1]
	nav.create_obstacle_map(20, 8, 32)
	for x in range(20):
		if x < 6 or x > 8:
			nav.set_tile_state(x, 3, "solid")
	nav.regenerate_nav_graph()
	var verdicts: Array = []
	# A small deadly box over the middle of the gap: at the top of the arc, then well under it.
	for above: float in [90.0, -40.0]:
		nav.clear_hazards()
		nav.add_hazard(232, 96.0 - above - 6.0, 16, 12, true)
		made[0].position = nav._cell_world(Vector2i(2, 2))
		var goal: Vector2 = nav._cell_world(Vector2i(14, 2))
		nav.find_path_to(goal.x, goal.y, "nearest")
		verdicts.append(nav.path_goal_cell().x > 8)
	ok = _check("a hazard at the top of the arc stops the jump, one under it does not", verdicts, [false, true]) and ok

	# A travel-covering hazard shrinks once it has stood far longer than it ever rested.
	nav.clear_hazards()
	nav.hazards_cover_travel = true
	var mover: Node2D = Node2D.new()
	mover.position = Vector2(100, 80)
	nav.add_hazard_from_node(mover, true)
	mover.position = Vector2(400, 80)
	nav._prune_tracked_hazards()
	var covered: float = nav.hazard_area(nav.last_hazard_id()).size.x
	var hazard: RefCounted = nav._hazards.back()
	hazard.rest = 5.5
	hazard.longest_rest = 3.0
	nav._prune_tracked_hazards()
	var still_covered: float = nav.hazard_area(nav.last_hazard_id()).size.x
	hazard.longest_rest = 2.0
	nav._prune_tracked_hazards()
	ok = _check("its travel stays while the rest is a usual one and goes when it is not",
		[covered, still_covered, nav.hazard_area(nav.last_hazard_id()).size.x], [332.0, 332.0, 32.0]) and ok
	mover.free()

	# The goal is out of reach and the last cells before it lie under a crusher.
	nav.clear_hazards()
	nav.hazards_cover_travel = false
	var press: Node2D = Node2D.new()
	press.position = Vector2(176, 80)
	nav.add_crusher_from_node(press)
	for x in range(6, 20):
		nav.set_tile_state(x, 3, "clear")
	nav.regenerate_nav_graph()
	made[0].position = nav._cell_world(Vector2i(1, 2))
	var far: Vector2 = nav._cell_world(Vector2i(18, 2))
	nav.find_path_to(far.x, far.y, "nearest")
	ok = _check("the nearest reachable cell is the last one clear of the crusher", nav.path_goal_cell(), Vector2i(4, 2)) and ok
	press.free()
	made[0].free()
	return ok


## [host, behaviour] for a body 20 px wide and as tall as asked.
static func _agent(script: GDScript, height: float, tag: String = "") -> Array:
	var host: CharacterBody2D = CharacterBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	var box: RectangleShape2D = RectangleShape2D.new()
	box.size = Vector2(20, height)
	shape.shape = box
	host.add_child(shape)
	var nav: Node = script.new()
	nav.map_tag = tag
	nav.host = host
	host.add_child(nav)
	return [host, nav]


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("platformer_pathfinding_fit_test", label, actual, expected)

# Godot EventSheets - Platformer Pathfinding: the graph caught up after Set Tile State matches a
# whole rebuild, routes follow a new strategy, no path budget means no limit, and the nearest
# standing cell is the one a walk over every cell would pick.
@tool
class_name PlatformerPathfindingReplanTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd"


static func run() -> bool:
	var script: GDScript = load(PACK)
	if script == null:
		return _check("pack loads", false, true)
	var ok: bool = true
	var host: CharacterBody2D = CharacterBody2D.new()
	var nav: Node = script.new()
	nav.host = host
	host.add_child(nav)
	nav.create_obstacle_map(40, 10, 32)
	for x in range(40):
		nav.set_tile_state(x, 8, "solid")
	for x in range(12, 16):
		nav.set_tile_state(x, 6, "solid")
	nav.regenerate_nav_graph()

	# A wall and a gap appear, and the graph catches up a little at a time.
	for y in range(1, 8):
		for x in [22, 23]:
			nav.set_tile_state(x, y, "solid")
			nav._mark_dirty(Vector2i(x, y))
	nav.set_tile_state(4, 8, "clear")
	nav._mark_dirty(Vector2i(4, 8))
	var ticks: int = 0
	while (not nav._dirty_blocks.is_empty() or not nav._relink.is_empty()) and ticks < 500:
		nav._dirty_frame = -1
		nav._step_dirty_blocks()
		ticks += 1
	var caught_up: Array = _links(nav)
	nav.regenerate_nav_graph()
	ok = _check("after Set Tile State the links are those of a whole rebuild", caught_up, _links(nav)) and ok
	ok = _check("and there is something to compare", caught_up.size() > 100, true) and ok

	var differ: int = 0
	for gx in range(-3, 43, 2):
		for gy in range(-3, 13, 2):
			for reach: int in [1, 4, 40]:
				var around: Vector2i = Vector2i(gx, gy)
				var best: Vector2i = Vector2i.MAX
				var distance: float = float(reach) + 0.51
				for cell: Vector2i in nav._nodes:
					if Vector2(cell - around).length() < distance:
						distance = Vector2(cell - around).length()
						best = cell
				if nav._nearest_node(nav._cell_world(around), reach) != best:
					differ += 1
	ok = _check("the nearest standing cell is the one a walk over all of them picks", differ, 0) and ok

	host.position = nav._cell_world(Vector2i(8, 7))
	nav.set_max_paths_per_tick(0)
	var goal: Vector2 = nav._cell_world(Vector2i(13, 5))
	nav.find_path_to(goal.x, goal.y, "nearest")
	ok = _check("a budget of 0 is no limit", [nav.is_path_pending(), nav._path.is_empty()], [false, false]) and ok
	var up_top: Vector2i = nav._path.back().cell if not nav._path.is_empty() else Vector2i.MAX
	nav.set_path_strategy("walk_only")
	var walked: Vector2i = nav._path.back().cell if not nav._path.is_empty() else Vector2i.MAX
	ok = _check("a new strategy changes the route under way", [up_top, walked != up_top], [Vector2i(13, 5), true]) and ok
	nav.set_max_paths_per_tick(8)
	host.free()
	return ok


static func _links(nav: Node) -> Array:
	var links: Array = []
	for cell: Vector2i in nav._edges:
		for edge: RefCounted in nav._edges[cell]:
			links.append("%s>%s %s %d %s" % [cell, edge.get("to"), edge.get("kind"), edge.get("run_up"), edge.get("hold_jump")])
	links.sort()
	return links


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("platformer_pathfinding_replan_test", label, actual, expected)

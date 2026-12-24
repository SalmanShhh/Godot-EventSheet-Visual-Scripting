# Godot EventSheets - Platformer Pathfinding: a Map Tag's store takes what is registered before the
# build, keeps one copy of the same door, lift or platform, shares one grid and ends with its level.
@tool
class_name PlatformerPathfindingSharedMapTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd"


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
	return ok


## An agent on the tag under `level`; freeing its host frees the behaviour with it.
static func _agent(script: GDScript, level: Node2D) -> Node:
	var host: CharacterBody2D = CharacterBody2D.new()
	level.add_child(host)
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

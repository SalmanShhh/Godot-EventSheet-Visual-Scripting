# Godot EventSheets - Platformer Pathfinding: save_state and load_state.
#
# Each thing an agent can be doing (nothing, a route, a follow, a patrol between a platform's ends,
# a patrol between markers) goes through JSON and back into a fresh agent, which carries on with it
# once it has a graph. An empty state changes nothing and a state with keys missing keeps what the
# agent already had.
@tool
class_name PlatformerPathfindingSaveStateTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd"


static func run() -> bool:
	var ok: bool = true
	var script: GDScript = load(PACK)
	ok = _check("pack loads", script != null, true) and ok
	if script == null:
		return ok
	var probe: Node = script.new()
	probe.set_max_paths_per_tick(1000000)
	ok = _settings(script) and ok
	ok = _route(script) and ok
	ok = _follow(script) and ok
	ok = _patrol(script) and ok
	ok = _markers(script) and ok
	ok = _mid_jump(script) and ok
	probe.set_max_paths_per_tick(8)
	probe.free()
	return ok


static func _settings(script: GDScript) -> bool:
	var ok: bool = true
	var first: Node2D = _agent(script)
	var nav: Node = first.get_child(0)
	nav.set_path_strategy("safest")
	nav.set_movement_limit("headroom", 3.0)
	nav.set_movement_limit("max_fall", 90.0)
	nav.set_max_traversal_drop(70.0)
	nav.set_ledge_restriction(true)
	nav.set_patrol_setting("edge_distance", 12.0)
	nav.set_patrol_option("turn_at_agents", false)
	var state: Dictionary = _through_json(nav.save_state())
	ok = _check("an agent with nothing to do saves as idle", state["kind"], "idle") and ok
	var second: Node2D = _agent(script)
	var other: Node = second.get_child(0)
	other.load_state(state)
	ok = _check("the settings rows changed come back", [other.path_strategy, other.headroom, other.max_fall_distance, other.max_traversal_drop, other.ledge_restriction, other.get("_patrol_edge"), other.get("_patrol_turn_at_agents")], ["safest", 3, 90.0, 70.0, true, 12.0, false]) and ok
	ok = _check("whole numbers stay whole", typeof(other.headroom), TYPE_INT) and ok
	ok = _check("an idle state leaves nothing to start", other.get("_loaded"), {}) and ok
	other.load_state({})
	ok = _check("an empty state changes nothing", other.path_strategy, "safest") and ok
	other.load_state({"settings": {"coyote_time": 0.2}})
	ok = _check("a state with keys missing keeps the rest", [other.path_strategy, other.coyote_time, other.headroom], ["safest", 0.2, 3]) and ok
	first.free()
	second.free()
	return ok


static func _route(script: GDScript) -> bool:
	var ok: bool = true
	var first: Node2D = _agent(script)
	var nav: Node = first.get_child(0)
	_floor(nav)
	nav.find_path_to(400.0, 112.0, "reach")
	var state: Dictionary = _through_json(nav.save_state())
	ok = _check("a route saves its goal and mode", [state["kind"], state["goal"], state["mode"]], ["route", [400.0, 112.0], "reach"]) and ok
	ok = _check("and no graph", state.has("nodes"), false) and ok
	# Loaded before the graph is built: it waits, and saving again gives the same route back.
	var second: Node2D = _agent(script)
	var other: Node = second.get_child(0)
	other.auto_build = false
	other.load_state(state)
	other.call("_resume_loaded")
	ok = _check("with no graph the route waits", [other.has_path(), other.save_state()["goal"]], [false, [400.0, 112.0]]) and ok
	_floor(other)
	other.call("_resume_loaded")
	ok = _check("once there is a graph it is planned again", [other.has_path(), other.path_target()], [true, Vector2(400.0, 112.0)]) and ok
	other.load_state(state)
	other.stop_pathfinding()
	ok = _check("a request made after loading replaces the loaded one", other.get("_loaded"), {}) and ok
	first.free()
	second.free()
	return ok


# Saved in the middle of a jump: the loaded agent carries on with that jump before it plans again.
static func _mid_jump(script: GDScript) -> bool:
	var ok: bool = true
	var first: Node2D = _agent(script)
	var nav: Node = first.get_child(0)
	_floor(nav)
	for x in range(5, 7):
		nav.set_tile_state(x, 4, "clear")
	nav.regenerate_nav_graph()
	nav.find_path_to(400.0, 112.0, "reach")
	var jump: int = -1
	for index in range(nav._path.size()):
		if nav._path[index].action == "jump":
			jump = index
	ok = _check("the route jumps the gap", jump > 0, true) and ok
	if jump < 1:
		first.free()
		return ok
	nav._path_index = jump
	nav._jumped_this_segment = true
	first.position = Vector2(180.0, 90.0)
	first.velocity = Vector2(200.0, -50.0)
	var landing: Vector2 = nav._path[jump].world
	var state: Dictionary = _through_json(nav.save_state())
	for moved: bool in [false, true]:
		var second: Node2D = _agent(script)
		var other: Node = second.get_child(0)
		other.auto_build = false
		second.position = first.position if not moved else Vector2(48.0, 112.0)
		other.load_state(state)
		other._resume_leap(other._loaded["leap"])
		if moved:
			ok = _check("a host put somewhere else has no jump to finish", [other.has_path(), second.velocity], [false, Vector2.ZERO]) and ok
		else:
			ok = _check("the jump goes on to the same landing, with its speed", [other._path[1].action, other._path[1].world, other._path_index, other._in_leap(), second.velocity], ["jump", landing, 1, true, Vector2(200.0, -50.0)]) and ok
			ok = _check("and the route itself still waits for a graph", other._loaded["goal"], [400.0, 112.0]) and ok
		second.free()
	first.free()
	return ok


static func _follow(script: GDScript) -> bool:
	var ok: bool = true
	var first: Node2D = _agent(script)
	var nav: Node = first.get_child(0)
	_floor(nav)
	var prey: Node2D = Node2D.new()
	prey.name = "Prey"
	prey.position = Vector2(400.0, 112.0)
	first.add_child(prey)
	nav.find_path_to_node(prey, "nearest")
	var state: Dictionary = _through_json(nav.save_state())
	ok = _check("a follow saves the node as a path from the top", [state["kind"], state["node"], state["mode"]], ["follow", "Prey", "nearest"]) and ok
	var second: Node2D = _agent(script)
	var again: Node2D = Node2D.new()
	again.name = "Prey"
	again.position = Vector2(300.0, 112.0)
	second.add_child(again)
	var other: Node = second.get_child(0)
	_floor(other)
	other.set("host", second)
	# The saved path is read from the top of the agent's own tree when no scene is running.
	other.load_state(state)
	other.call("_resume_loaded")
	ok = _check("the follow is taken up again", [other.get("_following"), other.get("_follow_target") == again, other.has_path()], [true, true, true]) and ok
	first.free()
	second.free()
	return ok


static func _patrol(script: GDScript) -> bool:
	var ok: bool = true
	var first: Node2D = _agent(script)
	var nav: Node = first.get_child(0)
	_floor(nav)
	nav.start_patrol(2.0, 16.0)
	var state: Dictionary = _through_json(nav.save_state())
	ok = _check("a patrol saves its ends and way", [state["kind"], state["ends"], state["direction"], state["patrol_settings"]["dwell"]], ["patrol", [[32.0, 112.0], [608.0, 112.0]], 1.0, 2.0]) and ok
	state["wait"] = 1.5
	var second: Node2D = _agent(script)
	var other: Node = second.get_child(0)
	_floor(other)
	other.load_state(state)
	other.call("_resume_loaded")
	ok = _check("it patrols the same ends and sits out the wait", [other.is_patrolling(), other.get("_patrol_ends"), other.get("_patrol_dwelling"), other.get("_patrol_clock")], [true, [Vector2(32.0, 112.0), Vector2(608.0, 112.0)], true, 1.5]) and ok
	first.free()
	second.free()
	return ok


static func _markers(script: GDScript) -> bool:
	var ok: bool = true
	var first: Node2D = _agent(script)
	var nav: Node = first.get_child(0)
	_floor(nav)
	var marker: Node2D = Node2D.new()
	marker.position = Vector2(500.0, 112.0)
	var markers: Array[Node2D] = [marker]
	nav.set("_patrol_group", "posts")
	nav.call("_begin_marker_patrol", markers, true, 0.5)
	var state: Dictionary = _through_json(nav.save_state())
	ok = _check("a marker patrol saves its group and place in it", [state["kind"], state["group"], state["loop"], state["index"], state["step"]], ["markers", "posts", true, 0.0, 1.0]) and ok
	marker.free()
	first.free()
	return ok


static func _through_json(state: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(state))


static func _agent(script: GDScript) -> Node2D:
	var body: CharacterBody2D = CharacterBody2D.new()
	body.position = Vector2(48.0, 112.0)
	var nav: Node = script.new()
	body.add_child(nav)
	nav.set("host", body)
	return body


static func _floor(nav: Node) -> void:
	nav.create_obstacle_map(20, 6, 32.0)
	for x in range(0, 20):
		nav.set_tile_state(x, 4, "solid")
	nav.regenerate_nav_graph()


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("platformer_pathfinding_save_state_test", label, actual, expected)

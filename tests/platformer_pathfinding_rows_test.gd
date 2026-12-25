# Godot EventSheets - Platformer Pathfinding: the small rows and their choices.
#
# Every row of the pack compiles with the values it is dropped with; the ledge and tile rows offer
# their wider choice last; a node with a wide body is stood beside, not inside; Stopping Distance
# reads the movement pack's deceleration.
@tool
class_name PlatformerPathfindingRowsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd"
const MOVEMENT := "res://eventsheet_addons/platformer_movement/platformer_movement_behavior.gd"


static func run() -> bool:
	var ok: bool = true
	var script: GDScript = load(PACK)
	ok = _check("pack loads", script != null, true) and ok
	if script == null:
		return ok
	var probe: Node = script.new()
	probe.set_max_paths_per_tick(1000000)
	ok = _every_row_compiles() and ok
	ok = _ledges_and_slopes(script) and ok
	ok = _beside_and_stopping(script) and ok
	probe.set_max_paths_per_tick(8)
	probe.free()
	return ok


static func _every_row_compiles() -> bool:
	var ok: bool = true
	var broken: Array[String] = []
	var choices: Dictionary = {}
	var labels: Dictionary = {}
	for definition: ACEDefinition in EventSheetPackReadingCheck.definitions_for_script(PACK):
		var line: String = str(definition.metadata.get("codegen_template", ""))
		if line == "":
			continue
		for parameter: Variant in definition.parameters:
			var entry: Dictionary = parameter
			# A node has no starting value (the row asks for one), so this node stands in for it.
			var start: String = str(entry.get("default_value", ""))
			line = line.replace("{%s}" % str(entry.get("id", "")), start if start != "" else "self")
			var words: Array = []
			for option: Variant in (entry.get("options", []) as Array):
				words.append(str((option as Dictionary).get("key", "")) if option is Dictionary else str(option))
				labels["%s/%s" % [definition.display_name, words.back()]] = str((option as Dictionary).get("label", "")) if option is Dictionary else str(option)
			if not words.is_empty():
				choices["%s/%s" % [definition.display_name, entry.get("id", "")]] = words
		var body: String = "\t%s\n" % line
		if definition.ace_type == ACEDefinition.ACEType.CONDITION:
			body = "\tif %s:\n\t\tpass\n" % line
		elif definition.ace_type == ACEDefinition.ACEType.EXPRESSION:
			body = "\tprint(%s)\n" % line
		var made: GDScript = GDScript.new()
		made.source_code = "extends CharacterBody2D\n\nfunc row() -> void:\n" + body
		if made.reload() != OK:
			broken.append("%s: %s" % [definition.display_name, line])
	ok = _check("every row compiles with its starting values", broken, []) and ok
	ok = _check("Find Path To Nearest Ledge offers any, last", Array(choices.get("Find Path To Nearest Ledge/direction", [])), ["left", "right", "any"]) and ok
	ok = _check("so does Nearest Ledge", Array(choices.get("Nearest Ledge/direction", [])), ["left", "right", "any"]) and ok
	ok = _check("Tile Has State offers any slope, last", Array(choices.get("Tile Has State/state", [])).back(), "slope") and ok
	ok = _check("and Tile Has State At", Array(choices.get("Tile Has State At/state", [])).back(), "slope") and ok
	ok = _check("Set Tile State does not", Array(choices.get("Set Tile State/state", [])).has("slope"), false) and ok
	ok = _check("Clear Hazards Of Kind keeps its words", Array(choices.get("Clear Hazards Of Kind/kind", [])), ["areas", "tiles", "from_nodes", "crushers"]) and ok
	ok = _check("and Set Movement Limit its own", Array(choices.get("Set Movement Limit/limit", [])), ["jump_height", "jump_distance", "max_fall", "headroom"]) and ok
	ok = _check("each shown in words, a limit with its unit", [labels.get("Clear Hazards Of Kind/from_nodes"), labels.get("Set Movement Limit/headroom")], ["From nodes", "Headroom (tiles)"]) and ok
	return ok


static func _ledges_and_slopes(script: GDScript) -> bool:
	var ok: bool = true
	var body: CharacterBody2D = CharacterBody2D.new()
	var nav: Node = script.new()
	body.add_child(nav)
	nav.set("host", body)
	nav.create_obstacle_map(20, 8, 32.0)
	for x in range(2, 13):
		nav.set_tile_state(x, 4, "solid")
	nav.set_tile_state(15, 6, "slope_left")
	nav.set_tile_state(16, 6, "jump_thru_slope_right")
	nav.regenerate_nav_graph()
	body.position = Vector2(336.0, 112.0)
	ok = _check("any takes the nearer ledge, on the right here", nav.nearest_ledge("any"), Vector2(400.0, 112.0)) and ok
	body.position = Vector2(112.0, 112.0)
	ok = _check("and on the left here", nav.nearest_ledge("any"), Vector2(80.0, 112.0)) and ok
	ok = _check("left and right are as they were", [nav.nearest_ledge("left"), nav.nearest_ledge("right")], [Vector2(80.0, 112.0), Vector2(400.0, 112.0)]) and ok
	ok = _check("a slope of either kind is a slope", [nav.tile_has_state(15, 6, "slope"), nav.tile_has_state(16, 6, "slope"), nav.tile_has_state_at(520.0, 200.0, "slope"), nav.tile_has_state(2, 4, "slope")], [true, true, true, false]) and ok
	ok = _check("the exact words still match only themselves", nav.tile_has_state(16, 6, "slope_right"), false) and ok
	body.free()
	return ok


static func _beside_and_stopping(script: GDScript) -> bool:
	var ok: bool = true
	var body: CharacterBody2D = CharacterBody2D.new()
	body.position = Vector2(48.0, 112.0)
	var shape: CollisionShape2D = CollisionShape2D.new()
	var box: RectangleShape2D = RectangleShape2D.new()
	box.size = Vector2(22.0, 28.0)
	shape.shape = box
	body.add_child(shape)
	var movement: Node = (load(MOVEMENT) as GDScript).new()
	body.add_child(movement)
	var nav: Node = script.new()
	body.add_child(nav)
	nav.set("host", body)
	nav.create_obstacle_map(20, 6, 32.0)
	for x in range(0, 20):
		nav.set_tile_state(x, 4, "solid")
	nav.regenerate_nav_graph()
	var wide: StaticBody2D = StaticBody2D.new()
	wide.position = Vector2(400.0, 112.0)
	var wide_shape: CollisionShape2D = CollisionShape2D.new()
	var wide_box: RectangleShape2D = RectangleShape2D.new()
	wide_box.size = Vector2(160.0, 28.0)
	wide_shape.shape = wide_box
	wide.add_child(wide_shape)
	nav.find_path_to_node_side(wide, "left", 0.0)
	ok = _check("beside a wide body, edge to edge (400 - 80 - 11)", nav.path_end(), Vector2(309.0, 112.0)) and ok
	nav.find_path_to_node_side(wide, "left", 20.0)
	ok = _check("the distance is the gap between the edges", nav.path_end(), Vector2(289.0, 112.0)) and ok
	# A sight zone round either of them is not its body.
	for owner: Node2D in [body, wide]:
		var zone: Area2D = Area2D.new()
		var zone_shape: CollisionShape2D = CollisionShape2D.new()
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = 150.0
		zone_shape.shape = circle
		zone.add_child(zone_shape)
		owner.add_child(zone)
		nav.find_path_to_node_side(wide, "left", 0.0)
		ok = _check("a sight zone changes nothing", nav.path_end(), Vector2(309.0, 112.0)) and ok
	var post: Node2D = Node2D.new()
	post.position = Vector2(400.0, 112.0)
	nav.find_path_to_node_side(post, "left", 0.0)
	ok = _check("a node with no body keeps one tile", nav.path_end(), Vector2(368.0, 112.0)) and ok
	body.velocity = Vector2(200.0, 0.0)
	ok = _check("stopping from 200 px/s at 1800", snappedf(nav.stopping_distance(), 0.001), 11.111) and ok
	movement.set("deceleration", 0.0)
	ok = _check("a body that stops at once needs none", nav.stopping_distance(), 0.0) and ok
	wide.free()
	post.free()
	body.free()
	return ok


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("platformer_pathfinding_rows_test", label, actual, expected)

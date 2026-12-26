# Runs the Recipes guide's "Hello, Jump" both ways in a real physics loop and prints how far each body
# walked in sixty steps, and for the way without the pack how high it jumped and whether it landed. The rows
# of that way are read out of the guide itself, each found by the name the guide gives it. Read by tests/recipe_platformer_test.gd; a headless test run has no main loop
# of its own to step physics with, so this one is started as its own process.
extends SceneTree

const PACK := "res://eventsheet_addons/platformer_movement/platformer_movement_behavior.gd"
const STEPS := 60
const GROUND_UP_SPEED := 300.0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	Input.action_press("ui_right")
	# The pack's way: the pack as a child, and the one sheet the recipe asks for, which only jumps.
	var jump: ACECondition = ACECondition.new()
	jump.provider_id = "Core"
	jump.ace_id = "IsActionJustPressed"
	jump.codegen_template = _template("IsActionJustPressed")
	jump.params = {"action": "\"ui_accept\""}
	var call_jump: ACEAction = ACEAction.new()
	call_jump.codegen_template = "$PlatformerMovement.jump()"
	var body: CharacterBody2D = _body([jump], [call_jump])
	var pack: Node = (load(PACK) as GDScript).new()
	pack.name = "PlatformerMovement"
	body.add_child(pack)
	await _walk("pack", body, float(pack.get("move_speed")))
	# From the ground up: the guide's four events, over a floor the body has to fall to first.
	var ground: StaticBody2D = StaticBody2D.new()
	var plank: CollisionShape2D = CollisionShape2D.new()
	plank.shape = WorldBoundaryShape2D.new()
	ground.add_child(plank)
	ground.position.y = 60.0
	root.add_child(ground)
	body = _wearing(sheet_from_guide(PackedStringArray()))
	await _walk("ground_up", body, GROUND_UP_SPEED)
	var stood: bool = body.is_on_floor()
	var from: float = body.position.y
	Input.action_press("ui_accept")
	await physics_frame
	await physics_frame
	Input.action_release("ui_accept")
	var highest: float = body.position.y
	var steps: int = 0
	while not body.is_on_floor() and steps < STEPS * 2:
		highest = minf(highest, body.position.y)
		steps += 1
		await physics_frame
	print("JUMPED stood=%s up=%d back=%s" % [stood, roundi(from - highest), absf(body.position.y - from) < 1.0 and steps > 1])
	quit(0)


func _template(ace_id: String) -> String:
	for descriptor: ACEDescriptor in EventForgeBuiltinACEs.get_descriptors():
		if str(descriptor.ace_id) == ace_id:
			return str(descriptor.codegen_template)
	return ""


## A CharacterBody2D wearing the script one On Physics Process event compiles to.
func _body(conditions: Array, actions: Array) -> CharacterBody2D:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "CharacterBody2D"
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnPhysicsProcess"
	for condition: ACECondition in conditions:
		event.conditions.append(condition)
	for action: Resource in actions:
		event.actions.append(action)
	sheet.events.append(event)
	return _wearing(sheet)


func _wearing(sheet: EventSheetResource) -> CharacterBody2D:
	var script: GDScript = GDScript.new()
	script.source_code = str(EventSheetCompiler.echo(sheet).get("output", ""))
	script.reload()
	var body: CharacterBody2D = CharacterBody2D.new()
	body.set_script(script)
	return body


func _walk(label: String, body: CharacterBody2D, speed: float) -> void:
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	body.add_child(shape)
	root.add_child(body)
	# A second to reach full speed, then a second measured.
	for _step: int in range(STEPS):
		await physics_frame
	var from: float = body.position.x
	for _step: int in range(STEPS):
		await physics_frame
	print("RECIPE %s walked=%d speed=%d" % [label, roundi(body.position.x - from), roundi(speed)])
	if label == "pack":
		body.queue_free()


## The sheet the guide's four steps describe. A name in bold is a row, the code after it is its value.
static func sheet_from_guide(unknown: PackedStringArray) -> EventSheetResource:
	var guide: String = FileAccess.get_file_as_string("res://docs/GUIDE-RECIPES.md").replace("\r\n", "\n")
	var from: int = guide.find("from the ground up instead of the pack?")
	var steps: String = guide.substr(from, guide.find("\n---", from) - from)
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "CharacterBody2D"
	for step: RegExMatch in RegEx.create_from_string("(?ms)^\\d\\. \\*\\*\\w+:\\*\\*(.*?)(?=^\\d\\. |\\z)").search_all(steps):
		var event: EventRow = EventRow.new()
		event.trigger_provider_id = "Core"
		event.trigger_id = "OnPhysicsProcess"
		var last: Resource = null
		for said: RegExMatch in RegEx.create_from_string("\\*\\*([^*]+)\\*\\*|`([^`]+)`").search_all(step.get_string(1)):
			if said.get_string(1) == "Invert Condition":
				(last as ACECondition).negated = true
			elif not said.get_string(1).is_empty():
				last = _row(said.get_string(1))
				if last is ACECondition:
					event.conditions.append(last)
				elif last is ACEAction:
					event.actions.append(last)
				else:
					unknown.append(said.get_string(1))
			elif last != null:
				var first: String = str((last.get("params") as Dictionary).keys()[0])
				(last.get("params") as Dictionary)[first] = "\"%s\"" % said.get_string(2) if first == "action" else said.get_string(2)
		sheet.events.append(event)
	return sheet


## The row of that name a CharacterBody2D offers, with the values it starts with, or null.
static func _row(shown: String) -> Resource:
	for descriptor: ACEDescriptor in ACERegistry.get_all_descriptors():
		if descriptor.display_name != shown or not descriptor.node_type in ["", "CharacterBody2D"]:
			continue
		var row: Resource = ACECondition.new() if descriptor.ace_type == ACEDescriptor.ACEType.CONDITION else ACEAction.new()
		row.set("provider_id", descriptor.provider_id)
		row.set("ace_id", descriptor.ace_id)
		row.set("codegen_template", descriptor.codegen_template)
		var values: Dictionary = {}
		for param: ACEParam in descriptor.params:
			values[param.id] = param.default_value
		row.set("params", values)
		return row
	return null

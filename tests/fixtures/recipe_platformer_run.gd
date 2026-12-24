# Runs the Recipes guide's "Hello, Jump" both ways in a real physics loop and prints how far each body
# walked in sixty steps. Read by tests/recipe_platformer_test.gd; a headless test run has no main loop
# of its own to step physics with, so this one is started as its own process.
extends SceneTree

const PACK := "res://eventsheet_addons/platformer_movement/platformer_movement_behavior.gd"
const STEPS := 60
const GROUND_UP_SPEED := 200.0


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
	# From the ground up: set the horizontal velocity, then Move And Slide, on the physics step.
	var steer: RawCodeRow = RawCodeRow.new()
	steer.code = "velocity.x = Input.get_axis(&\"ui_left\", &\"ui_right\") * %.1f" % GROUND_UP_SPEED
	var slide: ACEAction = ACEAction.new()
	slide.codegen_template = "move_and_slide()"
	await _walk("ground_up", _body([], [steer, slide]), GROUND_UP_SPEED)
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
	body.queue_free()

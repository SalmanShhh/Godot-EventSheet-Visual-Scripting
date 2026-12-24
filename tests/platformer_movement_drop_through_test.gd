# Godot EventSheets - Platformer Movement: Drop Through Platform. The drop itself needs physics; what
# is pinned here is that it leaves a body that is not on a floor alone, and how the body is measured.
@tool
class_name PlatformerMovementDropThroughTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PACK := "res://eventsheet_addons/platformer_movement/platformer_movement_behavior.gd"


static func run() -> bool:
	var script: GDScript = load(PACK)
	if script == null:
		return _check("pack loads", false, true)
	var movement: Node = script.new()
	var host: CharacterBody2D = CharacterBody2D.new()
	movement.host = host
	movement._coyote_timer = 0.1
	movement._buffer_timer = 0.05
	movement.drop_through_platform()
	var ok: bool = _check("in the air, nothing changes", [host.position, movement._coyote_timer, movement._buffer_timer, movement._dropped_through], [Vector2.ZERO, 0.1, 0.05, false])
	ok = _check("no shape, no box", movement._body_box(), Rect2()) and ok
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rectangle: RectangleShape2D = RectangleShape2D.new()
	rectangle.size = Vector2(22, 28)
	shape.shape = rectangle
	host.add_child(shape)
	ok = _check("the box is the body's shape", movement._body_box().size, Vector2(22, 28)) and ok
	# A jump pressed in the tick of a drop, with an air jump left: nothing fires and nothing is kept.
	var jumps: Array = [0]
	movement.jumped.connect(func() -> void: jumps[0] += 1)
	movement.double_jumped.connect(func() -> void: jumps[0] += 1)
	movement._dropped_through = true
	movement.max_jumps = 2
	movement._jumps_left = 1
	movement._coyote_timer = 0.0
	movement._buffer_timer = 0.0
	movement.jump()
	ok = _check("no jump with a drop", [jumps[0], movement._jumps_left, movement._buffer_timer, host.velocity], [0, 1, 0.0, Vector2.ZERO]) and ok
	movement.free()
	host.free()
	return ok


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("platformer_movement_drop_through_test", label, actual, expected)

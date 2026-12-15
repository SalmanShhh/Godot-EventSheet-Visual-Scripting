@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/drawing_prefab_resource/icon.svg")
class_name DrawingRoundedRect
extends DrawingShape
## A filled rectangle with round corners, drawn right and down from the shape's position.

## How wide and how tall the rectangle is.
@export var size: Vector2 = Vector2(32.0, 20.0):
	set(value):
		size = value
		_touched()
## How round the corners are. More than half the shorter side is drawn as half of it.
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:px") var corner_radius: float = 6.0:
	set(value):
		corner_radius = value
		_touched()

## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.
func _touched() -> void:
	emit_changed()

func to_step() -> Dictionary:
	return _step("rounded_rect", size.x, size.y, corner_radius)

func to_entry() -> Dictionary:
	return _entry("rounded_rect", size.x, size.y, corner_radius)

func read_step(step: Dictionary) -> void:
	super.read_step(step)
	size = Vector2(float(step.get("p1", 0.0)), float(step.get("p2", 0.0)))
	corner_radius = float(step.get("p3", 0.0))

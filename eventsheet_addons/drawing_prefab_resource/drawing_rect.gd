@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/drawing_prefab_resource/icon.svg")
class_name DrawingRect
extends DrawingShape
## A filled rectangle, drawn right and down from the shape's position.

## How wide and how tall the rectangle is.
@export var size: Vector2 = Vector2(24.0, 16.0):
	set(value):
		size = value
		_touched()

## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.
func _touched() -> void:
	emit_changed()

func to_step() -> Dictionary:
	return _step("rect", size.x, size.y, 0.0)

func to_entry() -> Dictionary:
	return _entry("rect", size.x, size.y, 0.0)

func read_step(step: Dictionary) -> void:
	super.read_step(step)
	size = Vector2(float(step.get("p1", 0.0)), float(step.get("p2", 0.0)))

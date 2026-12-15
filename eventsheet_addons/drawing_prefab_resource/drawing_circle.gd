@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/drawing_prefab_resource/icon.svg")
class_name DrawingCircle
extends DrawingShape
## A filled disc, centred on the shape's position.

## How far the disc reaches from its centre.
@export_range(0.0, 200.0, 0.5, "or_greater", "suffix:px") var radius: float = 12.0:
	set(value):
		radius = value
		_touched()

## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.
func _touched() -> void:
	emit_changed()

func to_step() -> Dictionary:
	return _step("circle", radius, 0.0, 0.0)

func to_entry() -> Dictionary:
	return _entry("circle", radius, 0.0, 0.0)

func read_step(step: Dictionary) -> void:
	super.read_step(step)
	radius = float(step.get("p1", 0.0))

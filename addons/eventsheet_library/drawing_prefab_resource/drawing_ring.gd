@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/drawing_prefab_resource/icon.svg")
class_name DrawingRing
extends DrawingShape
## An outlined circle, centred on the shape's position.

## How far the ring reaches from its centre, to the middle of its outline.
@export_range(0.0, 200.0, 0.5, "or_greater", "suffix:px") var radius: float = 12.0:
	set(value):
		radius = value
		_touched()
## How thick the outline is.
@export_range(1.0, 50.0, 0.5, "or_greater", "suffix:px") var thickness: float = 2.0:
	set(value):
		thickness = value
		_touched()

## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.
func _touched() -> void:
	emit_changed()

func to_step() -> Dictionary:
	return _step("ring", radius, thickness, 0.0)

func to_entry() -> Dictionary:
	return _entry("ring", radius, thickness, 0.0)

func read_step(step: Dictionary) -> void:
	super.read_step(step)
	radius = float(step.get("p1", 0.0))
	thickness = float(step.get("p2", 0.0))

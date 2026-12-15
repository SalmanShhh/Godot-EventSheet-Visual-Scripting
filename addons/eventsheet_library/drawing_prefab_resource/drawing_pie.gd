@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/drawing_prefab_resource/icon.svg")
class_name DrawingPie
extends DrawingShape
## A filled slice of a circle between two angles.

## How far the slice reaches from its centre.
@export_range(0.0, 200.0, 0.5, "or_greater", "suffix:px") var radius: float = 16.0:
	set(value):
		radius = value
		_touched()
## Where the slice begins, in degrees. 0 is to the right and it grows clockwise on screen.
@export_range(-360.0, 360.0, 0.5, "or_greater", "or_less", "suffix:°") var start_angle: float = -90.0:
	set(value):
		start_angle = value
		_touched()
## Where the slice ends, in degrees. Below the start it runs the other way.
@export_range(-360.0, 360.0, 0.5, "or_greater", "or_less", "suffix:°") var end_angle: float = 90.0:
	set(value):
		end_angle = value
		_touched()

## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.
func _touched() -> void:
	emit_changed()

func to_step() -> Dictionary:
	return _step("pie", radius, start_angle, end_angle)

func to_entry() -> Dictionary:
	return _entry("pie", radius, start_angle, end_angle)

func read_step(step: Dictionary) -> void:
	super.read_step(step)
	radius = float(step.get("p1", 0.0))
	start_angle = float(step.get("p2", 0.0))
	end_angle = float(step.get("p3", 0.0))

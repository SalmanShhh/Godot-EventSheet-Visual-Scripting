@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/drawing_prefab_resource/icon.svg")
class_name DrawingCone
extends DrawingShape
## A filled wedge, opening from the shape's position.

## Which way the wedge points, in degrees. 0 is to the right and it grows clockwise on screen.
@export_range(-360.0, 360.0, 0.5, "or_greater", "or_less", "suffix:°") var facing: float = 0.0:
	set(value):
		facing = value
		_touched()
## How wide the wedge opens, in degrees.
@export_range(0.0, 360.0, 0.5, "or_greater", "suffix:°") var fov: float = 60.0:
	set(value):
		fov = value
		_touched()
## How far the wedge reaches.
@export_range(0.0, 200.0, 0.5, "or_greater", "suffix:px") var radius: float = 32.0:
	set(value):
		radius = value
		_touched()

## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.
func _touched() -> void:
	emit_changed()

func to_step() -> Dictionary:
	return _step("cone", facing, fov, radius)

func to_entry() -> Dictionary:
	return _entry("cone", facing, fov, radius)

func read_step(step: Dictionary) -> void:
	super.read_step(step)
	facing = float(step.get("p1", 0.0))
	fov = float(step.get("p2", 0.0))
	radius = float(step.get("p3", 0.0))

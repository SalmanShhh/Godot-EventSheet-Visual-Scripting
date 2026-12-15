@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/drawing_prefab_resource/icon.svg")
class_name DrawingRegularPolygon
extends DrawingShape
## A filled shape of equal sides around the shape's position: a triangle, a hexagon.

## How far each corner is from the centre.
@export_range(0.0, 200.0, 0.5, "or_greater", "suffix:px") var radius: float = 16.0:
	set(value):
		radius = value
		_touched()
## How many sides it has. It is drawn with 3 at least and 32 at most.
@export_range(3, 32, 1, "or_greater") var sides: int = 6:
	set(value):
		sides = value
		_touched()
## Where the first corner is, in degrees. 0 is to the right and it grows clockwise on screen.
@export_range(-360.0, 360.0, 0.5, "or_greater", "or_less", "suffix:°") var angle: float = -90.0:
	set(value):
		angle = value
		_touched()

## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.
func _touched() -> void:
	emit_changed()

func to_step() -> Dictionary:
	return _step("regular_polygon", radius, sides, angle)

func to_entry() -> Dictionary:
	return _entry("regular_polygon", radius, sides, angle)

func read_step(step: Dictionary) -> void:
	super.read_step(step)
	radius = float(step.get("p1", 0.0))
	sides = roundi(float(step.get("p2", 0.0)))
	angle = float(step.get("p3", 0.0))

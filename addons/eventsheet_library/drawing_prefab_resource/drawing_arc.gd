@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/drawing_prefab_resource/icon.svg")
class_name DrawingArc
extends DrawingShape
## An outlined part of a circle: its radius, where it starts and ends, and how thick it is.

## How far the arc reaches from its centre.
@export_range(0.0, 200.0, 0.5, "or_greater", "suffix:px") var radius: float = 16.0:
	set(value):
		radius = value
		_touched()
## Where the arc begins, in degrees. 0 is to the right and it grows clockwise on screen.
@export_range(-360.0, 360.0, 0.5, "or_greater", "or_less", "suffix:°") var start_angle: float = -90.0:
	set(value):
		start_angle = value
		_touched()
## Where the arc ends, in degrees. Below the start it runs the other way.
@export_range(-360.0, 360.0, 0.5, "or_greater", "or_less", "suffix:°") var end_angle: float = 180.0:
	set(value):
		end_angle = value
		_touched()
## How thick the arc's line is.
@export_range(1.0, 50.0, 0.5, "or_greater", "suffix:px") var thickness: float = 3.0:
	set(value):
		thickness = value
		_touched()
## On when the thickness stays the same however the drawing is scaled. Off, it grows and shrinks with the drawing.
@export var fixed_thickness: bool = false:
	set(value):
		fixed_thickness = value
		_touched()

## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.
func _touched() -> void:
	emit_changed()

func to_step() -> Dictionary:
	var step: Dictionary = _step("arc", radius, start_angle, end_angle)
	step["thickness"] = thickness
	if fixed_thickness:
		step["scale_mode"] = "fixed"
	return step

func to_entry() -> Dictionary:
	var entry: Dictionary = _entry("arc", radius, start_angle, end_angle)
	entry["thickness"] = thickness
	entry["scale_mode"] = "fixed" if fixed_thickness else "uniform"
	return entry

func read_step(step: Dictionary) -> void:
	super.read_step(step)
	radius = float(step.get("p1", 0.0))
	start_angle = float(step.get("p2", 0.0))
	end_angle = float(step.get("p3", 0.0))
	thickness = float(step.get("thickness", 2.0))
	fixed_thickness = str(step.get("scale_mode", "uniform")) == "fixed"

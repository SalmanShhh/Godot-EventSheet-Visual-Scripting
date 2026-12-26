@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/drawing_prefab_resource/icon.svg")
class_name DrawingLine
extends DrawingShape
## A straight stroke from the shape's position to its end, with ends you pick and a dash pattern you can turn on.

## What the two ends of a line look like.
enum DrawingCaps {
	## Cut square at the point.
	NONE,
	## Half a thickness past the point.
	SQUARE,
	## Rounded off with a disc at each end.
	ROUND,
}
## What each dash of a dashed line looks like.
enum DrawingDashStyle {
	## Square dashes.
	PLAIN,
	## Dashes that lean over by half a thickness.
	ANGLED,
	## Dashes with rounded ends.
	ROUNDED,
}

## Where the line ends, measured from the drawing's origin (not from the line's position).
@export var end: Vector2 = Vector2(24.0, 0.0):
	set(value):
		end = value
		_touched()
## How thick the line is.
@export_range(1.0, 50.0, 0.5, "or_greater", "suffix:px") var thickness: float = 2.0:
	set(value):
		thickness = value
		_touched()
## On when the thickness stays the same however the drawing is scaled. Off, it grows and shrinks with the drawing.
@export var fixed_thickness: bool = false:
	set(value):
		fixed_thickness = value
		_touched()
## What the two ends look like.
@export var caps: DrawingCaps = DrawingCaps.NONE:
	set(value):
		caps = value
		_touched()
## On to draw the line as dashes.
@export var dashed: bool = false:
	set(value):
		dashed = value
		_touched()
## How long one dash is.
@export_range(0.5, 100.0, 0.5, "or_greater", "suffix:px") var dash_size: float = 8.0:
	set(value):
		dash_size = value
		_touched()
## The gap after each dash.
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:px") var dash_spacing: float = 6.0:
	set(value):
		dash_spacing = value
		_touched()
## How far the pattern is moved along the line, in whole dashes and gaps.
@export_range(-10.0, 10.0, 0.05, "or_greater", "or_less") var dash_offset: float = 0.0:
	set(value):
		dash_offset = value
		_touched()
## What each dash looks like.
@export var dash_style: DrawingDashStyle = DrawingDashStyle.PLAIN:
	set(value):
		dash_style = value
		_touched()

## The word each end look is written as in a step, in the order of DrawingCaps.
const _CAP_WORDS: PackedStringArray = ["none", "square", "round"]
## The word each dash look is written as in a step, in the order of DrawingDashStyle.
const _STYLE_WORDS: PackedStringArray = ["plain", "angled", "rounded"]

## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.
func _touched() -> void:
	emit_changed()

func to_step() -> Dictionary:
	var step: Dictionary = _step("line", end.x, end.y, thickness)
	if caps != DrawingCaps.NONE:
		step["caps"] = _CAP_WORDS[caps]
	if fixed_thickness:
		step["scale_mode"] = "fixed"
	if dashed:
		step["dashed"] = true
	if not is_equal_approx(dash_size, 8.0):
		step["dash_size"] = dash_size
	if not is_equal_approx(dash_spacing, 6.0):
		step["dash_spacing"] = dash_spacing
	if dash_offset != 0.0:
		step["dash_offset"] = dash_offset
	if dash_style != DrawingDashStyle.PLAIN:
		step["dash_style"] = _STYLE_WORDS[dash_style]
	return step

func to_entry() -> Dictionary:
	var entry: Dictionary = _entry("line", end.x, end.y, thickness)
	entry["caps"] = _CAP_WORDS[caps]
	entry["scale_mode"] = "fixed" if fixed_thickness else "uniform"
	entry["dashed"] = dashed
	entry["dash_size"] = dash_size
	entry["dash_spacing"] = dash_spacing
	entry["dash_offset"] = dash_offset
	entry["dash_style"] = _STYLE_WORDS[dash_style]
	return entry

func read_step(step: Dictionary) -> void:
	super.read_step(step)
	end = Vector2(float(step.get("p1", 0.0)), float(step.get("p2", 0.0)))
	thickness = float(step.get("p3", 0.0))
	fixed_thickness = str(step.get("scale_mode", "uniform")) == "fixed"
	caps = maxi(_CAP_WORDS.find(str(step.get("caps", "none"))), 0) as DrawingCaps
	dashed = bool(step.get("dashed", false))
	dash_size = float(step.get("dash_size", 8.0))
	dash_spacing = float(step.get("dash_spacing", 6.0))
	dash_offset = float(step.get("dash_offset", 0.0))
	dash_style = maxi(_STYLE_WORDS.find(str(step.get("dash_style", "plain"))), 0) as DrawingDashStyle

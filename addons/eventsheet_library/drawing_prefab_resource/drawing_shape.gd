@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/drawing_prefab_resource/icon.svg")
class_name DrawingShape
extends Resource
## One shape in a drawing: where it sits and what colour it is. Each kind of shape extends this and adds the settings it has.

## Where the shape sits in the drawing, measured from the drawing's own origin.
@export var position: Vector2 = Vector2(0.0, 0.0):
	set(value):
		position = value
		_touched()
## The shape's colour. A stamp's texture is tinted by it.
@export var color: Color = Color(1.0, 1.0, 1.0, 1.0):
	set(value):
		color = value
		_touched()

## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.
func _touched() -> void:
	emit_changed()

## This shape as a plain step: {kind, x, y, p1, p2, p3, color, texture} with the look keys a line or an arc carries.
## It is the older list's own form, what the picture in the Inspector and the file thumbnail are drawn from.
func to_step() -> Dictionary:
	return {}

## This shape as an entry the drawing code reads: the same keys with the colour and the texture already made.
func to_entry() -> Dictionary:
	return {}

## Takes the settings a step holds that this kind has. A step's offset and colour are every kind's.
func read_step(step: Dictionary) -> void:
	position = Vector2(float(step.get("x", 0.0)), float(step.get("y", 0.0)))
	color = Color.from_string(str(step.get("color", "white")), Color.WHITE)

## Draws the shape onto a CanvasItem whose transform is the drawing's own. `scale_by` is the drawing's scale (a line
## of fixed thickness holds its width against it) and `base` the transform the canvas is drawing under.
func draw(canvas: CanvasItem, scale_by: float = 1.0, base: Transform2D = Transform2D.IDENTITY) -> void:
	DrawingPrefabResource.draw_entry(canvas, to_entry(), scale_by, base)

func _step(kind: String, p1: float, p2: float, p3: float, texture_path: String = "") -> Dictionary:
	return {"kind": kind, "x": position.x, "y": position.y, "p1": p1, "p2": p2, "p3": p3,
		"color": "#" + color.to_html(color.a < 1.0), "texture": texture_path}

func _entry(kind: String, p1: float, p2: float, p3: float) -> Dictionary:
	return {"kind": kind, "x": position.x, "y": position.y, "p1": p1, "p2": p2, "p3": p3, "color": color, "tex": null,
		"caps": "none", "scale_mode": "uniform", "thickness": 2.0, "dashed": false, "dash_size": 8.0,
		"dash_spacing": 6.0, "dash_offset": 0.0, "dash_style": "plain"}

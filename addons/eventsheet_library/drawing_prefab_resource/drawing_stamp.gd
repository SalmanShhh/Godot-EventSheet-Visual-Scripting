@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/drawing_prefab_resource/icon.svg")
class_name DrawingStamp
extends DrawingShape
## A picture drawn at the shape's position, scaled and turned about its own centre, tinted by the colour.

## The picture to draw, centred on the shape's position. Godot lists it as a file this drawing needs.
@export var texture: Texture2D = null:
	set(value):
		texture = value
		_touched()
## How much bigger or smaller than the picture's own size to draw it.
@export_range(0.01, 10.0, 0.01, "or_greater", "suffix:x") var scale: float = 1.0:
	set(value):
		scale = value
		_touched()
## How far to turn it about its own centre, in degrees.
@export_range(-360.0, 360.0, 0.5, "or_greater", "or_less", "suffix:°") var spin: float = 0.0:
	set(value):
		spin = value
		_touched()

## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.
func _touched() -> void:
	emit_changed()

func to_step() -> Dictionary:
	return _step("stamp", scale, spin, 0.0, texture.resource_path if texture != null else "")

func to_entry() -> Dictionary:
	var entry: Dictionary = _entry("stamp", scale, spin, 0.0)
	entry["tex"] = texture
	return entry

func read_step(step: Dictionary) -> void:
	super.read_step(step)
	scale = float(step.get("p1", 0.0))
	spin = float(step.get("p2", 0.0))
	var path: String = str(step.get("texture", "")).strip_edges()
	texture = load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null

@tool
# @ace_tags(drawing, visual)
# @ace_category("Drawing Canvas")
# @ace_requires(DrawingPrefabResource)
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/drawing_prefab_stamp/icon.svg")
class_name DrawingPrefabStamp
extends Node2D
## Draws a DrawingPrefabResource in the 2D viewport (editor and game) - a placeable, previewable stamp of a prefab formation.

## The formation to draw. Fill its steps grid in the Inspector - a live preview appears here and on the node.
@export var prefab: DrawingPrefabResource = null:
	set(value):
		if prefab != null and prefab.changed.is_connected(queue_redraw):
			prefab.changed.disconnect(queue_redraw)
		prefab = value
		if prefab != null and not prefab.changed.is_connected(queue_redraw):
			prefab.changed.connect(queue_redraw)
		queue_redraw()
## Uniform scale applied to the whole formation.
@export var prefab_scale: float = 1.0:
	set(value):
		prefab_scale = value
		queue_redraw()
## Rotation of the whole formation, in degrees.
@export var prefab_rotation: float = 0.0:
	set(value):
		prefab_rotation = value
		queue_redraw()

func _draw() -> void:
	draw_prefab_steps(self, prefab, Vector2.ZERO, prefab_scale, prefab_rotation)

# @ace_hidden
## Draws a DrawingPrefabResource's ordered steps onto any CanvasItem at an origin, scaled and
## rotated as one - the shared vector renderer for the stamp node and the DrawingCanvas preview
## gizmo. Sets the canvas transform once so every step draws in prefab-local space.
static func draw_prefab_steps(canvas: CanvasItem, prefab_res: Resource, origin: Vector2, scale_by: float, rotation_deg: float) -> void:
	if prefab_res == null:
		return
	# One draw path fed by pre-typed entries: the resource's cached compiled_steps() when available,
	# else a raw parse of a generic Resource's steps (same shape). Colors and kinds are already parsed,
	# so 1000+ stamps sharing a prefab never re-run Color.from_string per draw.
	var entries: Array = _prefab_entries(prefab_res)
	if entries.is_empty():
		return
	canvas.draw_set_transform(origin, deg_to_rad(rotation_deg), Vector2.ONE * maxf(scale_by, 0.001))
	var base: Transform2D = Transform2D(deg_to_rad(rotation_deg), Vector2.ONE * maxf(scale_by, 0.001), 0.0, origin)
	for entry: Dictionary in entries:
		DrawingPrefabResource.draw_entry(canvas, entry, scale_by, base)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# @ace_hidden
## One line step's stroke: its ends, and its dash pattern when it has one. The stroke code lives
## on DrawingPrefabResource so the Drawing Canvas draws a prefab's line the same way; this name stays
## for anything that already calls it.
static func draw_stroke(canvas: CanvasItem, from: Vector2, to: Vector2, width: float, tint: Color, entry: Dictionary) -> void:
	DrawingPrefabResource.draw_stroke(canvas, from, to, width, tint, entry)

# @ace_hidden
## One straight run with its ends (none, square or round) - see DrawingPrefabResource.draw_capped.
static func draw_capped(canvas: CanvasItem, from: Vector2, to: Vector2, width: float, tint: Color, caps: String) -> void:
	DrawingPrefabResource.draw_capped(canvas, from, to, width, tint, caps)

# @ace_hidden
## One angled dash - see DrawingPrefabResource.draw_leaning_dash.
static func draw_leaning_dash(canvas: CanvasItem, from: Vector2, direction: Vector2, starts: float, ends: float, width: float, tint: Color) -> void:
	DrawingPrefabResource.draw_leaning_dash(canvas, from, direction, starts, ends, width, tint)

# @ace_hidden
## Typed draw entries for a prefab: the resource's cached compiled_steps() (parsed once, shared by
## every stamp) when it exposes one, else a raw parse of any Resource's steps into the same shape -
## so the draw loop above is a single path and the generic "any Resource with steps" contract holds.
static func _prefab_entries(prefab_res: Resource) -> Array:
	if prefab_res.has_method("compiled_steps"):
		var compiled: Variant = prefab_res.compiled_steps()
		if compiled is Array:
			return compiled
	var steps: Variant = prefab_res.get("steps")
	if not (steps is Array):
		return []
	return DrawingPrefabResource.compile_steps(steps)

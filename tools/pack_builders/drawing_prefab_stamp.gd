# Pack builder - drawing_prefab_stamp (a @tool Node2D that draws a DrawingPrefabResource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## DrawingPrefabStamp: drop this node into a 2D scene, assign a DrawingPrefabResource, and it draws
## the composed formation right in the editor viewport (and in game) - a placeable, previewable stamp.
## It is the dedicated "viewport gizmo" for prefabs: what you see in the editor is what Draw Prefab
## paints at runtime. Drawing needs a _draw() render pass, which the ACE vocabulary cannot express, so
## the render routine is a single raw block (shared statically with the DrawingCanvas preview gizmo).
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.tool_mode = true  # so _draw runs in the editor, not just at runtime
	sheet.host_class = "Node2D"
	sheet.custom_class_name = "DrawingPrefabStamp"
	sheet.addon_category = "Drawing Canvas"
	sheet.addon_tags = PackedStringArray(["drawing", "visual"])
	sheet.addon_requires = PackedStringArray(["DrawingPrefabResource"])
	sheet.class_description = "Draws a DrawingPrefabResource in the 2D viewport (editor and game) - a placeable, previewable stamp of a prefab formation."
	var block: RawCodeRow = RawCodeRow.new()
	block.code = "\n".join(PackedStringArray([
		"## The formation to draw. Fill its steps grid in the Inspector - a live preview appears here and on the node.",
		"@export var prefab: DrawingPrefabResource = null:",
		"\tset(value):",
		"\t\tif prefab != null and prefab.changed.is_connected(queue_redraw):",
		"\t\t\tprefab.changed.disconnect(queue_redraw)",
		"\t\tprefab = value",
		"\t\tif prefab != null and not prefab.changed.is_connected(queue_redraw):",
		"\t\t\tprefab.changed.connect(queue_redraw)",
		"\t\tqueue_redraw()",
		"## Uniform scale applied to the whole formation.",
		"@export var prefab_scale: float = 1.0:",
		"\tset(value):",
		"\t\tprefab_scale = value",
		"\t\tqueue_redraw()",
		"## Rotation of the whole formation, in degrees.",
		"@export var prefab_rotation: float = 0.0:",
		"\tset(value):",
		"\t\tprefab_rotation = value",
		"\t\tqueue_redraw()",
		"",
		"func _draw() -> void:",
		"\tdraw_prefab_steps(self, prefab, Vector2.ZERO, prefab_scale, prefab_rotation)",
		"",
		"## Draws a DrawingPrefabResource's ordered steps onto any CanvasItem at an origin, scaled and",
		"## rotated as one - the shared vector renderer for the stamp node and the DrawingCanvas preview",
		"## gizmo. Sets the canvas transform once so every step draws in prefab-local space.",
		"## @ace_hidden",
		"static func draw_prefab_steps(canvas: CanvasItem, prefab_res: Resource, origin: Vector2, scale_by: float, rotation_deg: float) -> void:",
		"\tif prefab_res == null:",
		"\t\treturn",
		"\t# One draw path fed by pre-typed entries: the resource's cached compiled_steps() when available,",
		"\t# else a raw parse of a generic Resource's steps (same shape). Colors and kinds are already parsed,",
		"\t# so 1000+ stamps sharing a prefab never re-run Color.from_string per draw.",
		"\tvar entries: Array = _prefab_entries(prefab_res)",
		"\tif entries.is_empty():",
		"\t\treturn",
		"\tcanvas.draw_set_transform(origin, deg_to_rad(rotation_deg), Vector2.ONE * maxf(scale_by, 0.001))",
		"\tvar base: Transform2D = Transform2D(deg_to_rad(rotation_deg), Vector2.ONE * maxf(scale_by, 0.001), 0.0, origin)",
		"\tfor entry: Dictionary in entries:",
		"\t\tDrawingPrefabResource.draw_entry(canvas, entry, scale_by, base)",
		"\tcanvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)",
		"",
		"",
		"## One line step's stroke: its ends, and its dash pattern when it has one. The stroke code lives",
		"## on DrawingPrefabResource so the Drawing Canvas draws a prefab's line the same way; this name stays",
		"## for anything that already calls it.",
		"## @ace_hidden",
		"static func draw_stroke(canvas: CanvasItem, from: Vector2, to: Vector2, width: float, tint: Color, entry: Dictionary) -> void:",
		"	DrawingPrefabResource.draw_stroke(canvas, from, to, width, tint, entry)",
		"",
		"## One straight run with its ends (none, square or round) - see DrawingPrefabResource.draw_capped.",
		"## @ace_hidden",
		"static func draw_capped(canvas: CanvasItem, from: Vector2, to: Vector2, width: float, tint: Color, caps: String) -> void:",
		"	DrawingPrefabResource.draw_capped(canvas, from, to, width, tint, caps)",
		"",
		"## One angled dash - see DrawingPrefabResource.draw_leaning_dash.",
		"## @ace_hidden",
		"static func draw_leaning_dash(canvas: CanvasItem, from: Vector2, direction: Vector2, starts: float, ends: float, width: float, tint: Color) -> void:",
		"	DrawingPrefabResource.draw_leaning_dash(canvas, from, direction, starts, ends, width, tint)",
		"## Typed draw entries for a prefab: the resource's cached compiled_steps() (parsed once, shared by",
		"## every stamp) when it exposes one, else a raw parse of any Resource's steps into the same shape -",
		"## so the draw loop above is a single path and the generic \"any Resource with steps\" contract holds.",
		"## @ace_hidden",
		"static func _prefab_entries(prefab_res: Resource) -> Array:",
		"\tif prefab_res.has_method(\"compiled_steps\"):",
		"\t\tvar compiled: Variant = prefab_res.compiled_steps()",
		"\t\tif compiled is Array:",
		"\t\t\treturn compiled",
		"\tvar steps: Variant = prefab_res.get(\"steps\")",
		"\tif not (steps is Array):",
		"\t\treturn []",
		"\treturn DrawingPrefabResource.compile_steps(steps)"
	]))
	sheet.events.append(block)
	return Lib.save_pack(sheet, "res://eventsheet_addons/drawing_prefab_stamp/drawing_prefab_stamp")

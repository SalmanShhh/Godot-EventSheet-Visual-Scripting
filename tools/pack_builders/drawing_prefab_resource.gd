# Pack builder - drawing_prefab_resource (a data-driven Custom Resource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## DrawingPrefabResource: a reusable drawing as a .tres asset - an ORDERED list of shapes (circle, ring, rect,
## line, cone, stamp, arc, pie, rounded rectangle, regular polygon) edited as cards in the Inspector. The
## Drawing Canvas's Draw Prefab action replays the shapes in order at any position, scale,
## and rotation - author a target marker or explosion scorch once, stamp it everywhere.
##
## Each shape is a small Resource of its own kind (DrawingCircle, DrawingRing ...) that holds the settings that
## kind has, under the names it has them (radius, size, start_angle ...), so the list is an Array[DrawingShape]
## the way Godot lists any family of Resources. The older list of Dictionaries stays as a hidden stored field, so
## a drawing saved before shapes loads and draws exactly as it did, and steps added to it as Dictionaries while a
## game runs still draw after the shapes.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "DrawingPrefabResource"
	# The script runs in the editor: the stamp and the Inspector preview ask a prefab for compiled_steps(), and an
	# instance of a script without @tool is only a placeholder there (the call fails and the drawing is blank).
	sheet.tool_mode = true
	sheet.class_description = "A reusable drawing: an ordered list of shapes replayed by the Drawing Canvas's Draw Prefab action at any position, scale, and rotation. Add shapes in the Inspector and save as a .tres."
	sheet.variables = {
		"prefab_name": {"type": "String", "default": "marker", "exported": true,
			"attributes": {"tooltip": "A label for your own reference (the canvas does not read it)."}},
		"steps": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Shapes saved the older way, one Dictionary each. Kept so an old drawing still loads and draws, and a Dictionary added while a game runs still draws."}},
		"shapes": {"type": "Array[DrawingShape]", "default": [], "exported": true,
			"attributes": {"tooltip": "The shapes drawn top to bottom: each one holds its own position, colour and size.", "on_changed": "_shapes_changed"}}
	}
	# Runtime compiled-steps cache: replaying a prefab across 1000+ stamps must not re-parse strings
	# (Color.from_string, dict.get defaults, stamp texture loads) every draw. compiled_steps() parses the
	# shapes and steps ONCE into typed draw entries and caches them, invalidated when the resource changes. Both
	# renderers (DrawingPrefabStamp.draw_prefab_steps and CanvasSurface.prefab) read this on the main
	# thread; the off-thread thumbnail rasterizer reads plain_steps() (plain values) and never touches this.
	var cache: RawCodeRow = RawCodeRow.new()
	cache.code = "\n".join(PackedStringArray([
		"# Runtime only (not",
		"# exported, so never serialized). Read ONLY on the main thread (the draw paths); the off-thread",
		"# thumbnail rasterizer reads plain_steps() instead and never calls this.",
		"## Steps pre-parsed for drawing, cached until the resource changes.",
		"var _compiled: Array = []",
		"## True when the compiled strokes match the current settings.",
		"var _compiled_valid: bool = false",
		"## Size the strokes were last compiled for; -1 until compiled.",
		"var _compiled_size: int = -1",
		"",
		"## Returns the drawing pre-parsed to typed entries {kind, x, y, p1, p2, p3, color: Color, tex: Texture2D}: the shapes",
		"## first, in order, then any steps added the older way or by code while the game runs. Built and cached on first call",
		"## and after any change: a shape that is edited, added or removed tells the prefab, which drops the cache. The size",
		"## guard also rebuilds when a shape or a step is appended or removed at runtime; an in-place edit of a step Dictionary",
		"## needs emit_changed() (the Inspector does this automatically on every edit).",
		"func compiled_steps() -> Array:",
		"\tif not changed.is_connected(_invalidate_compiled):",
		"\t\tchanged.connect(_invalidate_compiled)",
		"\tvar held: int = shapes.size() + steps.size()",
		"\tif _compiled_valid and _compiled_size == held:",
		"\t\treturn _compiled",
		"\t_watch_shapes()",
		"\tvar entries: Array = []",
		"\tfor shape: DrawingShape in shapes:",
		"\t\tif shape != null:",
		"\t\t\tentries.append(shape.to_entry())",
		"\tentries.append_array(compile_steps(steps))",
		"\t_compiled = entries",
		"\t_compiled_size = held",
		"\t_compiled_valid = true",
		"\treturn _compiled",
		"",
		"func _invalidate_compiled() -> void:",
		"\t_compiled_valid = false",
		"\t_compiled = []",
		"",
		"## Everything the drawing holds as plain steps, each {kind, x, y, p1, p2, p3, color, texture} with the optional look",
		"## keys a line or an arc carries: the shapes in order, then the steps added the older way. The picture in the",
		"## Inspector, the 3D marker and the file thumbnail read this, so a worker thread is handed plain values and never a",
		"## Resource to walk. It changes nothing, which is what makes it safe to call from there.",
		"func plain_steps() -> Array:",
		"\tvar out: Array = []",
		"\tfor shape: DrawingShape in shapes:",
		"\t\tif shape != null:",
		"\t\t\tout.append(shape.to_step())",
		"\tout.append_array(steps)",
		"\treturn out",
		"",
		"## Joins each shape's changed to this resource's own, because Godot does not pass a sub-resource's changed on: a shape",
		"## edited in the Inspector or by code redraws every stamp that shows this drawing.",
		"func _watch_shapes() -> void:",
		"\tfor shape: DrawingShape in shapes:",
		"\t\tif shape != null and not shape.changed.is_connected(emit_changed):",
		"\t\t\tshape.changed.connect(emit_changed)",
		"",
		"func _shapes_changed() -> void:",
		"\t_watch_shapes()",
		"\temit_changed()",
		"",
		"## A line step's two points, both in the prefab's own space: where it starts (its offset) and where",
		"## it ends (its End, measured from the prefab's origin, not from the offset). Every renderer takes",
		"## the span from here so a line ends at the same point in the game, the viewport and the Inspector.",
		"## Works on a raw step and on a compiled entry alike.",
		"static func line_span(entry: Dictionary) -> PackedVector2Array:",
		"\treturn PackedVector2Array([",
		"\t\tVector2(float(entry.get(\"x\", 0.0)), float(entry.get(\"y\", 0.0))),",
		"\t\tVector2(float(entry.get(\"p1\", 0.0)), float(entry.get(\"p2\", 0.0))),",
		"\t])",
		"",
		"## The transform a stamp step is drawn under, in the prefab's own space: its offset, turned by its Spin",
		"## (degrees, about its centre). The stamp node draws every stamp under this, as Draw Prefab turns one.",
		"static func stamp_frame(entry: Dictionary) -> Transform2D:",
		"\treturn Transform2D(deg_to_rad(float(entry.get(\"p2\", 0.0))), Vector2(float(entry.get(\"x\", 0.0)), float(entry.get(\"y\", 0.0))))",
		"",
		"## The outline of a step drawn as a polygon or a stroke - an arc, a pie, a rounded rectangle or a regular",
		"## polygon - as points in the prefab's own space. The stamp node, Draw Prefab and the Inspector picture",
		"## all draw these four from the same rules, so a shape is one picture wherever it is seen. An arc is the",
		"## points of its stroke (a polyline); the other three are closed shapes (a polygon). A step that would",
		"## draw nothing (no radius, no sweep, no width, no size) answers an empty list. Works on a raw step and",
		"## on a compiled entry alike.",
		"##",
		"##   arc, pie           p1 radius, p2 start angle, p3 end angle (degrees, 0 = right, growing clockwise on",
		"##                      screen). The sweep runs from the start to the end, backwards when the end is below",
		"##                      the start, and is held to one full turn.",
		"##   rounded_rect       p1 width, p2 height, p3 corner radius, placed right and down from the offset like",
		"##                      a Rectangle; corners larger than half the short side are held to half of it.",
		"##   regular_polygon    p1 radius (centre to corner), p2 sides (3 to 32), p3 angle of the first corner.",
		"## @ace_hidden",
		"static func shape_outline(entry: Dictionary) -> PackedVector2Array:",
		"\tvar out: PackedVector2Array = PackedVector2Array()",
		"\tvar at: Vector2 = Vector2(float(entry.get(\"x\", 0.0)), float(entry.get(\"y\", 0.0)))",
		"\tvar p1: float = float(entry.get(\"p1\", 0.0))",
		"\tvar p2: float = float(entry.get(\"p2\", 0.0))",
		"\tvar p3: float = float(entry.get(\"p3\", 0.0))",
		"\tvar kind: String = str(entry.get(\"kind\", \"\"))",
		"\tmatch kind:",
		"\t\t\"arc\", \"pie\":",
		"\t\t\tvar start: float = deg_to_rad(p2)",
		"\t\t\tvar sweep: float = clampf(deg_to_rad(p3) - start, -TAU, TAU)",
		"\t\t\tif p1 <= 0.0 or absf(sweep) < 0.0005:",
		"\t\t\t\treturn out",
		"\t\t\tvar segments: int = maxi(ceili(absf(sweep) / TAU * 48.0), 2)",
		"\t\t\tif kind == \"pie\":",
		"\t\t\t\tout.append(at)",
		"\t\t\t# A pie turned all the way round would end on the point it began at: it keeps one of the two.",
		"\t\t\tvar rim: int = segments if kind == \"pie\" and absf(sweep) >= TAU - 0.0005 else segments + 1",
		"\t\t\tfor step: int in rim:",
		"\t\t\t\tout.append(at + Vector2.from_angle(start + sweep * float(step) / float(segments)) * p1)",
		"\t\t\"rounded_rect\":",
		"\t\t\tvar box: Rect2 = Rect2(at, Vector2(p1, p2)).abs()",
		"\t\t\tif box.size.x <= 0.0 or box.size.y <= 0.0:",
		"\t\t\t\treturn out",
		"\t\t\tvar radius: float = clampf(p3, 0.0, minf(box.size.x, box.size.y) * 0.5)",
		"\t\t\tif radius < 0.01:",
		"\t\t\t\treturn PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])",
		"\t\t\tvar inner: Rect2 = box.grow(-radius)",
		"\t\t\tvar centres: Array[Vector2] = [inner.end, Vector2(inner.position.x, inner.end.y), inner.position, Vector2(inner.end.x, inner.position.y)]",
		"\t\t\tfor quadrant: int in 4:",
		"\t\t\t\tfor step: int in 7:",
		"\t\t\t\t\tout.append(centres[quadrant] + Vector2.from_angle(PI * 0.5 * (float(quadrant) + float(step) / 6.0)) * radius)",
		"\t\t\"regular_polygon\":",
		"\t\t\tvar sides: int = clampi(roundi(p2), 3, 32)",
		"\t\t\tif p1 <= 0.0:",
		"\t\t\t\treturn out",
		"\t\t\tfor corner: int in sides:",
		"\t\t\t\tout.append(at + Vector2.from_angle(deg_to_rad(p3) + TAU * float(corner) / float(sides)) * p1)",
		"\treturn out",
		"",
		"## One line step's stroke: its ends, and its dash pattern when it has one. A step that says",
		"## neither draws the single plain line it always drew, so an older prefab is untouched.",
		"## @ace_hidden",
		"static func draw_stroke(canvas: CanvasItem, from: Vector2, to: Vector2, width: float, tint: Color, entry: Dictionary) -> void:",
		"\tif not bool(entry.get(\"dashed\", false)):",
		"\t\tdraw_capped(canvas, from, to, width, tint, str(entry.get(\"caps\", \"none\")))",
		"\t\treturn",
		"\tvar span: float = from.distance_to(to)",
		"\tif span <= 0.001:",
		"\t\treturn",
		"\tvar direction: Vector2 = (to - from) / span",
		"\tvar dash: float = maxf(float(entry.get(\"dash_size\", 8.0)), 0.5)",
		"\tvar period: float = dash + maxf(float(entry.get(\"dash_spacing\", 6.0)), 0.0)",
		"\tvar style: String = str(entry.get(\"dash_style\", \"plain\"))",
		"\t# Whole periods of offset land where they started, so a scrolled pattern never jumps.",
		"\tvar along: float = -fposmod(float(entry.get(\"dash_offset\", 0.0)) * period, period)",
		"\twhile along < span:",
		"\t\tvar starts: float = maxf(along, 0.0)",
		"\t\tvar ends: float = minf(along + dash, span)",
		"\t\tif ends > starts:",
		"\t\t\tif style == \"angled\":",
		"\t\t\t\tdraw_leaning_dash(canvas, from, direction, starts, ends, width, tint)",
		"\t\t\telse:",
		"\t\t\t\tdraw_capped(canvas, from + direction * starts, from + direction * ends, width, tint, \"round\" if style == \"rounded\" else \"none\")",
		"\t\talong += period",
		"",
		"## One straight run with its ends: cut square at the point (none), half a width past it",
		"## (square), or rounded off with a disc at each end (round).",
		"## @ace_hidden",
		"static func draw_capped(canvas: CanvasItem, from: Vector2, to: Vector2, width: float, tint: Color, caps: String) -> void:",
		"\tvar line_from: Vector2 = from",
		"\tvar line_to: Vector2 = to",
		"\tif caps == \"square\" and from.distance_to(to) > 0.001:",
		"\t\tvar reach: Vector2 = (to - from).normalized() * width * 0.5",
		"\t\tline_from -= reach",
		"\t\tline_to += reach",
		"\tcanvas.draw_line(line_from, line_to, tint, width)",
		"\tif caps == \"round\":",
		"\t\tcanvas.draw_circle(from, width * 0.5, tint)",
		"\t\tcanvas.draw_circle(to, width * 0.5, tint)",
		"",
		"## One angled dash: the same run leaning over by half a width, drawn as the parallelogram it",
		"## is - which is what makes a row of them read as a slant rather than as ticks.",
		"## @ace_hidden",
		"static func draw_leaning_dash(canvas: CanvasItem, from: Vector2, direction: Vector2, starts: float, ends: float, width: float, tint: Color) -> void:",
		"\tvar half: float = width * 0.5",
		"\tvar side: Vector2 = Vector2(-direction.y, direction.x) * half",
		"\tcanvas.draw_colored_polygon(PackedVector2Array([",
		"\t\tfrom + direction * (starts - half) + side,",
		"\t\tfrom + direction * (ends - half) + side,",
		"\t\tfrom + direction * (ends + half) - side,",
		"\t\tfrom + direction * (starts + half) - side,",
		"\t]), tint)",
		"",
		"## The shape a step stands for, or null when its kind is none of the ten. The step is read for the keys a shape of",
		"## that kind holds and for nothing else, so a step with a key the shape has no field for is not the same drawing",
		"## as the shape it makes (the move to shapes checks that before it changes a file).",
		"## @ace_hidden",
		"static func shape_from_step(step: Dictionary) -> DrawingShape:",
		"\tvar shape: DrawingShape = null",
		"\tmatch str(step.get(\"kind\", \"\")):",
		"\t\t\"circle\":",
		"\t\t\tshape = DrawingCircle.new()",
		"\t\t\"ring\":",
		"\t\t\tshape = DrawingRing.new()",
		"\t\t\"rect\":",
		"\t\t\tshape = DrawingRect.new()",
		"\t\t\"line\":",
		"\t\t\tshape = DrawingLine.new()",
		"\t\t\"cone\":",
		"\t\t\tshape = DrawingCone.new()",
		"\t\t\"stamp\":",
		"\t\t\tshape = DrawingStamp.new()",
		"\t\t\"arc\":",
		"\t\t\tshape = DrawingArc.new()",
		"\t\t\"pie\":",
		"\t\t\tshape = DrawingPie.new()",
		"\t\t\"rounded_rect\":",
		"\t\t\tshape = DrawingRoundedRect.new()",
		"\t\t\"regular_polygon\":",
		"\t\t\tshape = DrawingRegularPolygon.new()",
		"\tif shape != null:",
		"\t\tshape.read_step(step)",
		"\treturn shape",
		"",
		"## Draws one compiled entry onto a CanvasItem whose transform is already the drawing's own (its origin, turn and",
		"## scale). The stamp node, Draw Prefab's preview and every shape's own draw() come through here, so a shape is one",
		"## picture wherever it is seen. `scale_by` is the drawing's scale, which a line or an arc of fixed thickness holds",
		"## its width against; `base` is the transform the canvas is drawing under, which a stamp turned about its own centre",
		"## puts back when it is done.",
		"## @ace_hidden",
		"static func draw_entry(canvas: CanvasItem, entry: Dictionary, scale_by: float, base: Transform2D) -> void:",
		"\tvar at: Vector2 = Vector2(entry[\"x\"], entry[\"y\"])",
		"\tvar p1: float = entry[\"p1\"]",
		"\tvar p2: float = entry[\"p2\"]",
		"\tvar p3: float = entry[\"p3\"]",
		"\tvar tint: Color = entry[\"color\"]",
		"\tmatch str(entry[\"kind\"]):",
		"\t\t\"circle\":",
		"\t\t\tcanvas.draw_circle(at, maxf(p1, 0.5), tint)",
		"\t\t\"ring\":",
		"\t\t\tcanvas.draw_arc(at, maxf(p1, 0.5), 0.0, TAU, 48, tint, maxf(p2, 1.0))",
		"\t\t\"rect\":",
		"\t\t\tcanvas.draw_rect(Rect2(at, Vector2(p1, p2)), tint)",
		"\t\t\"line\":",
		"\t\t\tvar width: float = maxf(p3, 1.0)",
		"\t\t\tif str(entry.get(\"scale_mode\", \"uniform\")) == \"fixed\":",
		"\t\t\t\twidth /= maxf(scale_by, 0.001)",
		"\t\t\tvar span: PackedVector2Array = DrawingPrefabResource.line_span(entry)",
		"\t\t\tdraw_stroke(canvas, span[0], span[1], width, tint, entry)",
		"\t\t\"cone\":",
		"\t\t\tvar points: PackedVector2Array = PackedVector2Array([at])",
		"\t\t\tfor i: int in 25:",
		"\t\t\t\tvar angle: float = deg_to_rad(p1 - p2 * 0.5 + p2 * float(i) / 24.0)",
		"\t\t\t\tpoints.append(at + Vector2.from_angle(angle) * maxf(p3, 0.5))",
		"\t\t\tcanvas.draw_colored_polygon(points, tint)",
		"\t\t\"arc\":",
		"\t\t\t# An arc, a pie, a rounded rectangle and a regular polygon are drawn from one outline, the same one",
		"\t\t\t# Draw Prefab draws, so the stamp and the canvas show the very same shape. A step that draws nothing",
		"\t\t\t# answers an empty outline.",
		"\t\t\tvar arc_points: PackedVector2Array = DrawingPrefabResource.shape_outline(entry)",
		"\t\t\tif arc_points.size() > 1:",
		"\t\t\t\tvar arc_width: float = maxf(float(entry.get(\"thickness\", 2.0)), 1.0)",
		"\t\t\t\tif str(entry.get(\"scale_mode\", \"uniform\")) == \"fixed\":",
		"\t\t\t\t\tarc_width /= maxf(scale_by, 0.001)",
		"\t\t\t\tcanvas.draw_polyline(arc_points, tint, arc_width)",
		"\t\t\"pie\", \"rounded_rect\", \"regular_polygon\":",
		"\t\t\tvar shape_points: PackedVector2Array = DrawingPrefabResource.shape_outline(entry)",
		"\t\t\tif shape_points.size() > 2:",
		"\t\t\t\tcanvas.draw_colored_polygon(shape_points, tint)",
		"\t\t\"stamp\":",
		"\t\t\tvar texture: Texture2D = entry[\"tex\"]",
		"\t\t\tif texture != null:",
		"\t\t\t\tvar size: Vector2 = texture.get_size() * maxf(p1, 0.01)",
		"\t\t\t\tif p2 == 0.0:",
		"\t\t\t\t\tcanvas.draw_texture_rect(texture, Rect2(at - size * 0.5, size), false, tint)",
		"\t\t\t\telse:",
		"\t\t\t\t\t# A spun stamp turns about its own centre, the way Draw Prefab turns one: draw it under its",
		"\t\t\t\t\t# own frame (offset and Spin) on top of the prefab's, then put the prefab's back.",
		"\t\t\t\t\tcanvas.draw_set_transform_matrix(base * DrawingPrefabResource.stamp_frame(entry))",
		"\t\t\t\t\tcanvas.draw_texture_rect(texture, Rect2(-size * 0.5, size), false, tint)",
		"\t\t\t\t\tcanvas.draw_set_transform_matrix(base)",
		"",
		"## Parses raw steps (Dictionaries of strings) into typed entries - colors parsed once, stamp",
		"## textures loaded once (main thread). The renderers use the SAME shape for their generic-Resource",
		"## fallback, so a cached draw and an uncached draw are identical.",
		"##",
		"## The eight stored keys (kind, x, y, p1, p2, p3, color, texture) mean exactly what they always",
		"## did. Beside them a step may carry the optional look keys the Inspector card writes - the ends",
		"## of a line, its dash pattern, an arc's thickness, and whether a stroke's thickness follows the stamp's scale - and a step",
		"## that carries none of them compiles to the values it always drew with.",
		"static func compile_steps(raw: Array) -> Array:",
		"\tvar out: Array = []",
		"\tfor step: Variant in raw:",
		"\t\tif not (step is Dictionary):",
		"\t\t\tcontinue",
		"\t\tvar entry: Dictionary = step",
		"\t\tvar kind: String = str(entry.get(\"kind\", \"\"))",
		"\t\tvar tex: Texture2D = null",
		"\t\tif kind == \"stamp\":",
		"\t\t\tvar texture_path: String = str(entry.get(\"texture\", \"\")).strip_edges()",
		"\t\t\tif not texture_path.is_empty() and ResourceLoader.exists(texture_path):",
		"\t\t\t\ttex = load(texture_path) as Texture2D",
		"\t\tout.append({",
		"\t\t\t\"kind\": kind,",
		"\t\t\t\"x\": float(entry.get(\"x\", 0.0)),",
		"\t\t\t\"y\": float(entry.get(\"y\", 0.0)),",
		"\t\t\t\"p1\": float(entry.get(\"p1\", 0.0)),",
		"\t\t\t\"p2\": float(entry.get(\"p2\", 0.0)),",
		"\t\t\t\"p3\": float(entry.get(\"p3\", 0.0)),",
		"\t\t\t\"color\": Color.from_string(str(entry.get(\"color\", \"white\")), Color.WHITE),",
		"\t\t\t\"tex\": tex,",
		"\t\t\t\"caps\": str(entry.get(\"caps\", \"none\")),",
		"\t\t\t\"scale_mode\": str(entry.get(\"scale_mode\", \"uniform\")),",
		"\t\t\t\"thickness\": float(entry.get(\"thickness\", 2.0)),",
		"\t\t\t\"dashed\": bool(entry.get(\"dashed\", false)),",
		"\t\t\t\"dash_size\": float(entry.get(\"dash_size\", 8.0)),",
		"\t\t\t\"dash_spacing\": float(entry.get(\"dash_spacing\", 6.0)),",
		"\t\t\t\"dash_offset\": float(entry.get(\"dash_offset\", 0.0)),",
		"\t\t\t\"dash_style\": str(entry.get(\"dash_style\", \"plain\")),",
		"\t\t})",
		"\treturn out",
	]))
	sheet.events.append(cache)
	return Lib.save_pack(sheet, "res://eventsheet_addons/drawing_prefab_resource/drawing_prefab_resource") and build_shapes()


# -- The shapes: one small Resource for each kind of step -----------------------------------------------------------
#
# Every shape holds the settings its kind has under the names it has them. Each answers to_step() (the older list's
# own form), to_entry() (the form the drawing code reads) and read_step() (the other way), and draws itself through the
# one place each shape's geometry is worked out: DrawingPrefabResource.draw_entry. They are @tool because they preview
# in the editor: the Inspector picture, the 2D stamp and the 3D marker draw them there.

const SHAPE_FOLDER: String = "res://eventsheet_addons/drawing_prefab_resource/"


static func build_shapes() -> bool:
	return _build_base() and _build_circle() and _build_ring() and _build_rect() and _build_line() and _build_cone() \
		and _build_stamp() and _build_arc() and _build_pie() and _build_rounded_rect() and _build_regular_polygon()


## A number's Inspector hint: a slider from `low` to `high` that also lets a bigger (or, for an angle, a smaller) number be typed.
static func _range(low: String, high: String, step: String, suffix: String, or_less: bool = false) -> Dictionary:
	var spec: Dictionary = {"min": low, "max": high, "step": step, "or_greater": true, "suffix": suffix}
	if or_less:
		spec["or_less"] = true
	return spec


## One shape's sheet: a Resource that extends the base (or Resource, for the base itself), @tool, with its settings and
## its functions as one block of plain code.
static func _shape_sheet(shape_class: String, parent: String, description: String, variables: Dictionary, code: String, enums: Array = []) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = parent
	sheet.custom_class_name = shape_class
	sheet.tool_mode = true
	sheet.class_description = description
	for enum_row: Variant in enums:
		sheet.events.append(enum_row)
	sheet.variables = variables
	var block: RawCodeRow = RawCodeRow.new()
	# Every setting calls this when it changes. Each class writes it for itself so the file reads whole on its own.
	if not code.contains("func _touched"):
		code = "\n".join(PackedStringArray(["## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.", "func _touched() -> void:", "\temit_changed()", "", code]))
	block.code = code
	sheet.events.append(block)
	return sheet


static func _setting(kind: String, default: Variant, tooltip: String, extra: Dictionary = {}) -> Dictionary:
	var attributes: Dictionary = {"tooltip": tooltip, "on_changed": "_touched"}
	var made: Dictionary = {"type": kind, "default": default, "exported": true}
	for key: Variant in extra:
		if str(key) == "expression":
			made["expression"] = true
		else:
			attributes[key] = extra[key]
	made["attributes"] = attributes
	return made


static func _enum_row(enum_name: String, members: PackedStringArray, description: String, notes: Dictionary) -> EnumRow:
	var row: EnumRow = EnumRow.new()
	row.enum_name = enum_name
	row.members = members
	row.description = description
	row.member_notes = notes
	return row


static func _build_base() -> bool:
	var variables: Dictionary = {
		"position": _setting("Vector2", Vector2.ZERO, "Where the shape sits in the drawing, measured from the drawing's own origin."),
		"color": _setting("Color", Color(1.0, 1.0, 1.0, 1.0), "The shape's colour. A stamp's texture is tinted by it.")}
	var code: String = "\n".join(PackedStringArray([
		"## Tells the drawing this shape belongs to that something changed, so every stamp showing it redraws.",
		"func _touched() -> void:",
		"\temit_changed()",
		"",
		"## This shape as a plain step: {kind, x, y, p1, p2, p3, color, texture} with the look keys a line or an arc carries.",
		"## It is the older list's own form, what the picture in the Inspector and the file thumbnail are drawn from.",
		"func to_step() -> Dictionary:",
		"\treturn {}",
		"",
		"## This shape as an entry the drawing code reads: the same keys with the colour and the texture already made.",
		"func to_entry() -> Dictionary:",
		"\treturn {}",
		"",
		"## Takes the settings a step holds that this kind has. A step's offset and colour are every kind's.",
		"func read_step(step: Dictionary) -> void:",
		"\tposition = Vector2(float(step.get(\"x\", 0.0)), float(step.get(\"y\", 0.0)))",
		"\tcolor = Color.from_string(str(step.get(\"color\", \"white\")), Color.WHITE)",
		"",
		"## Draws the shape onto a CanvasItem whose transform is the drawing's own. `scale_by` is the drawing's scale (a line",
		"## of fixed thickness holds its width against it) and `base` the transform the canvas is drawing under.",
		"func draw(canvas: CanvasItem, scale_by: float = 1.0, base: Transform2D = Transform2D.IDENTITY) -> void:",
		"\tDrawingPrefabResource.draw_entry(canvas, to_entry(), scale_by, base)",
		"",
		"func _step(kind: String, p1: float, p2: float, p3: float, texture_path: String = \"\") -> Dictionary:",
		"\treturn {\"kind\": kind, \"x\": position.x, \"y\": position.y, \"p1\": p1, \"p2\": p2, \"p3\": p3,",
		"\t\t\"color\": \"#\" + color.to_html(color.a < 1.0), \"texture\": texture_path}",
		"",
		"func _entry(kind: String, p1: float, p2: float, p3: float) -> Dictionary:",
		"\treturn {\"kind\": kind, \"x\": position.x, \"y\": position.y, \"p1\": p1, \"p2\": p2, \"p3\": p3, \"color\": color, \"tex\": null,",
		"\t\t\"caps\": \"none\", \"scale_mode\": \"uniform\", \"thickness\": 2.0, \"dashed\": false, \"dash_size\": 8.0,",
		"\t\t\"dash_spacing\": 6.0, \"dash_offset\": 0.0, \"dash_style\": \"plain\"}"]))
	return Lib.save_pack(_shape_sheet("DrawingShape", "Resource", "One shape in a drawing: where it sits and what colour it is. Each kind of shape extends this and adds the settings it has.", variables, code), SHAPE_FOLDER + "drawing_shape")


## A shape whose three numbers p1, p2 and p3 become named settings: `slots` are the setting names in order ("" for a slot the kind does not use).
static func _plain_shape(shape_class: String, kind: String, description: String, variables: Dictionary, slots: Array, extra: PackedStringArray = PackedStringArray(), enums: Array = []) -> bool:
	var values: PackedStringArray = PackedStringArray()
	for slot: Variant in slots:
		values.append(str(slot) if not str(slot).is_empty() else "0.0")
	while values.size() < 3:
		values.append("0.0")
	var lines: PackedStringArray = PackedStringArray([
		"func to_step() -> Dictionary:",
		"\treturn _step(\"%s\", %s)" % [kind, ", ".join(values)],
		"",
		"func to_entry() -> Dictionary:",
		"\treturn _entry(\"%s\", %s)" % [kind, ", ".join(values)],
		"",
		"func read_step(step: Dictionary) -> void:",
		"\tsuper.read_step(step)"])
	lines.append_array(extra)
	return Lib.save_pack(_shape_sheet(shape_class, "DrawingShape", description, variables, "\n".join(lines), enums), SHAPE_FOLDER + "drawing_" + shape_class.trim_prefix("Drawing").to_snake_case())


static func _build_circle() -> bool:
	return _plain_shape("DrawingCircle", "circle", "A filled disc, centred on the shape's position.",
		{"radius": _setting("float", 12.0, "How far the disc reaches from its centre.", {"range": _range("0.0", "200.0", "0.5", "px")})},
		["radius"], PackedStringArray(["\tradius = float(step.get(\"p1\", 0.0))"]))


static func _build_ring() -> bool:
	return _plain_shape("DrawingRing", "ring", "An outlined circle, centred on the shape's position.",
		{"radius": _setting("float", 12.0, "How far the ring reaches from its centre, to the middle of its outline.", {"range": _range("0.0", "200.0", "0.5", "px")}),
		"thickness": _setting("float", 2.0, "How thick the outline is.", {"range": _range("1.0", "50.0", "0.5", "px")})},
		["radius", "thickness"], PackedStringArray(["\tradius = float(step.get(\"p1\", 0.0))", "\tthickness = float(step.get(\"p2\", 0.0))"]))


static func _build_rect() -> bool:
	return _plain_shape("DrawingRect", "rect", "A filled rectangle, drawn right and down from the shape's position.",
		{"size": _setting("Vector2", Vector2(24.0, 16.0), "How wide and how tall the rectangle is.")},
		["size.x", "size.y"], PackedStringArray(["\tsize = Vector2(float(step.get(\"p1\", 0.0)), float(step.get(\"p2\", 0.0)))"]))


static func _build_cone() -> bool:
	return _plain_shape("DrawingCone", "cone", "A filled wedge, opening from the shape's position.",
		{"facing": _setting("float", 0.0, "Which way the wedge points, in degrees. 0 is to the right and it grows clockwise on screen.", {"range": _range("-360.0", "360.0", "0.5", "\u00b0", true)}),
		"fov": _setting("float", 60.0, "How wide the wedge opens, in degrees.", {"range": _range("0.0", "360.0", "0.5", "\u00b0")}),
		"radius": _setting("float", 32.0, "How far the wedge reaches.", {"range": _range("0.0", "200.0", "0.5", "px")})},
		["facing", "fov", "radius"], PackedStringArray(["\tfacing = float(step.get(\"p1\", 0.0))", "\tfov = float(step.get(\"p2\", 0.0))", "\tradius = float(step.get(\"p3\", 0.0))"]))


static func _build_pie() -> bool:
	return _plain_shape("DrawingPie", "pie", "A filled slice of a circle between two angles.",
		{"radius": _setting("float", 16.0, "How far the slice reaches from its centre.", {"range": _range("0.0", "200.0", "0.5", "px")}),
		"start_angle": _setting("float", -90.0, "Where the slice begins, in degrees. 0 is to the right and it grows clockwise on screen.", {"range": _range("-360.0", "360.0", "0.5", "\u00b0", true)}),
		"end_angle": _setting("float", 90.0, "Where the slice ends, in degrees. Below the start it runs the other way.", {"range": _range("-360.0", "360.0", "0.5", "\u00b0", true)})},
		["radius", "start_angle", "end_angle"], PackedStringArray(["\tradius = float(step.get(\"p1\", 0.0))", "\tstart_angle = float(step.get(\"p2\", 0.0))", "\tend_angle = float(step.get(\"p3\", 0.0))"]))


static func _build_rounded_rect() -> bool:
	return _plain_shape("DrawingRoundedRect", "rounded_rect", "A filled rectangle with round corners, drawn right and down from the shape's position.",
		{"size": _setting("Vector2", Vector2(32.0, 20.0), "How wide and how tall the rectangle is."),
		"corner_radius": _setting("float", 6.0, "How round the corners are. More than half the shorter side is drawn as half of it.", {"range": _range("0.0", "100.0", "0.5", "px")})},
		["size.x", "size.y", "corner_radius"], PackedStringArray(["\tsize = Vector2(float(step.get(\"p1\", 0.0)), float(step.get(\"p2\", 0.0)))", "\tcorner_radius = float(step.get(\"p3\", 0.0))"]))


static func _build_regular_polygon() -> bool:
	return _plain_shape("DrawingRegularPolygon", "regular_polygon", "A filled shape of equal sides around the shape's position: a triangle, a hexagon.",
		{"radius": _setting("float", 16.0, "How far each corner is from the centre.", {"range": _range("0.0", "200.0", "0.5", "px")}),
		"sides": _setting("int", 6, "How many sides it has. It is drawn with 3 at least and 32 at most.", {"range": _range("3", "32", "1", "")}),
		"angle": _setting("float", -90.0, "Where the first corner is, in degrees. 0 is to the right and it grows clockwise on screen.", {"range": _range("-360.0", "360.0", "0.5", "\u00b0", true)})},
		["radius", "sides", "angle"], PackedStringArray(["\tradius = float(step.get(\"p1\", 0.0))", "\tsides = roundi(float(step.get(\"p2\", 0.0)))", "\tangle = float(step.get(\"p3\", 0.0))"]))


static func _build_line() -> bool:
	var enums: Array = [
		_enum_row("DrawingCaps", PackedStringArray(["NONE", "SQUARE", "ROUND"]), "What the two ends of a line look like.",
			{"NONE": "Cut square at the point.", "SQUARE": "Half a thickness past the point.", "ROUND": "Rounded off with a disc at each end."}),
		_enum_row("DrawingDashStyle", PackedStringArray(["PLAIN", "ANGLED", "ROUNDED"]), "What each dash of a dashed line looks like.",
			{"PLAIN": "Square dashes.", "ANGLED": "Dashes that lean over by half a thickness.", "ROUNDED": "Dashes with rounded ends."})]
	var variables: Dictionary = {
		"end": _setting("Vector2", Vector2(24.0, 0.0), "Where the line ends, measured from the drawing's origin (not from the line's position)."),
		"thickness": _setting("float", 2.0, "How thick the line is.", {"range": _range("1.0", "50.0", "0.5", "px")}),
		"fixed_thickness": _setting("bool", false, "On when the thickness stays the same however the drawing is scaled. Off, it grows and shrinks with the drawing."),
		"caps": _setting("DrawingCaps", "DrawingCaps.NONE", "What the two ends look like.", {"expression": true}),
		"dashed": _setting("bool", false, "On to draw the line as dashes."),
		"dash_size": _setting("float", 8.0, "How long one dash is.", {"range": _range("0.5", "100.0", "0.5", "px")}),
		"dash_spacing": _setting("float", 6.0, "The gap after each dash.", {"range": _range("0.0", "100.0", "0.5", "px")}),
		"dash_offset": _setting("float", 0.0, "How far the pattern is moved along the line, in whole dashes and gaps.", {"range": _range("-10.0", "10.0", "0.05", "", true)}),
		"dash_style": _setting("DrawingDashStyle", "DrawingDashStyle.PLAIN", "What each dash looks like.", {"expression": true})}
	var code: String = "\n".join(PackedStringArray([
		"## The word each end look is written as in a step, in the order of DrawingCaps.",
		"const _CAP_WORDS: PackedStringArray = [\"none\", \"square\", \"round\"]",
		"## The word each dash look is written as in a step, in the order of DrawingDashStyle.",
		"const _STYLE_WORDS: PackedStringArray = [\"plain\", \"angled\", \"rounded\"]",
		"",
		"func to_step() -> Dictionary:",
		"\tvar step: Dictionary = _step(\"line\", end.x, end.y, thickness)",
		"\tif caps != DrawingCaps.NONE:",
		"\t\tstep[\"caps\"] = _CAP_WORDS[caps]",
		"\tif fixed_thickness:",
		"\t\tstep[\"scale_mode\"] = \"fixed\"",
		"\tif dashed:",
		"\t\tstep[\"dashed\"] = true",
		"\tif not is_equal_approx(dash_size, 8.0):",
		"\t\tstep[\"dash_size\"] = dash_size",
		"\tif not is_equal_approx(dash_spacing, 6.0):",
		"\t\tstep[\"dash_spacing\"] = dash_spacing",
		"\tif dash_offset != 0.0:",
		"\t\tstep[\"dash_offset\"] = dash_offset",
		"\tif dash_style != DrawingDashStyle.PLAIN:",
		"\t\tstep[\"dash_style\"] = _STYLE_WORDS[dash_style]",
		"\treturn step",
		"",
		"func to_entry() -> Dictionary:",
		"\tvar entry: Dictionary = _entry(\"line\", end.x, end.y, thickness)",
		"\tentry[\"caps\"] = _CAP_WORDS[caps]",
		"\tentry[\"scale_mode\"] = \"fixed\" if fixed_thickness else \"uniform\"",
		"\tentry[\"dashed\"] = dashed",
		"\tentry[\"dash_size\"] = dash_size",
		"\tentry[\"dash_spacing\"] = dash_spacing",
		"\tentry[\"dash_offset\"] = dash_offset",
		"\tentry[\"dash_style\"] = _STYLE_WORDS[dash_style]",
		"\treturn entry",
		"",
		"func read_step(step: Dictionary) -> void:",
		"\tsuper.read_step(step)",
		"\tend = Vector2(float(step.get(\"p1\", 0.0)), float(step.get(\"p2\", 0.0)))",
		"\tthickness = float(step.get(\"p3\", 0.0))",
		"\tfixed_thickness = str(step.get(\"scale_mode\", \"uniform\")) == \"fixed\"",
		"\tcaps = maxi(_CAP_WORDS.find(str(step.get(\"caps\", \"none\"))), 0) as DrawingCaps",
		"\tdashed = bool(step.get(\"dashed\", false))",
		"\tdash_size = float(step.get(\"dash_size\", 8.0))",
		"\tdash_spacing = float(step.get(\"dash_spacing\", 6.0))",
		"\tdash_offset = float(step.get(\"dash_offset\", 0.0))",
		"\tdash_style = maxi(_STYLE_WORDS.find(str(step.get(\"dash_style\", \"plain\"))), 0) as DrawingDashStyle"]))
	return Lib.save_pack(_shape_sheet("DrawingLine", "DrawingShape", "A straight stroke from the shape's position to its end, with ends you pick and a dash pattern you can turn on.", variables, code, enums), SHAPE_FOLDER + "drawing_line")


static func _build_arc() -> bool:
	var variables: Dictionary = {
		"radius": _setting("float", 16.0, "How far the arc reaches from its centre.", {"range": _range("0.0", "200.0", "0.5", "px")}),
		"start_angle": _setting("float", -90.0, "Where the arc begins, in degrees. 0 is to the right and it grows clockwise on screen.", {"range": _range("-360.0", "360.0", "0.5", "\u00b0", true)}),
		"end_angle": _setting("float", 180.0, "Where the arc ends, in degrees. Below the start it runs the other way.", {"range": _range("-360.0", "360.0", "0.5", "\u00b0", true)}),
		"thickness": _setting("float", 3.0, "How thick the arc's line is.", {"range": _range("1.0", "50.0", "0.5", "px")}),
		"fixed_thickness": _setting("bool", false, "On when the thickness stays the same however the drawing is scaled. Off, it grows and shrinks with the drawing.")}
	var code: String = "\n".join(PackedStringArray([
		"func to_step() -> Dictionary:",
		"\tvar step: Dictionary = _step(\"arc\", radius, start_angle, end_angle)",
		"\tstep[\"thickness\"] = thickness",
		"\tif fixed_thickness:",
		"\t\tstep[\"scale_mode\"] = \"fixed\"",
		"\treturn step",
		"",
		"func to_entry() -> Dictionary:",
		"\tvar entry: Dictionary = _entry(\"arc\", radius, start_angle, end_angle)",
		"\tentry[\"thickness\"] = thickness",
		"\tentry[\"scale_mode\"] = \"fixed\" if fixed_thickness else \"uniform\"",
		"\treturn entry",
		"",
		"func read_step(step: Dictionary) -> void:",
		"\tsuper.read_step(step)",
		"\tradius = float(step.get(\"p1\", 0.0))",
		"\tstart_angle = float(step.get(\"p2\", 0.0))",
		"\tend_angle = float(step.get(\"p3\", 0.0))",
		"\tthickness = float(step.get(\"thickness\", 2.0))",
		"\tfixed_thickness = str(step.get(\"scale_mode\", \"uniform\")) == \"fixed\""]))
	return Lib.save_pack(_shape_sheet("DrawingArc", "DrawingShape", "An outlined part of a circle: its radius, where it starts and ends, and how thick it is.", variables, code), SHAPE_FOLDER + "drawing_arc")


static func _build_stamp() -> bool:
	var variables: Dictionary = {
		"texture": _setting("Texture2D", null, "The picture to draw, centred on the shape's position. Godot lists it as a file this drawing needs."),
		"scale": _setting("float", 1.0, "How much bigger or smaller than the picture's own size to draw it.", {"range": _range("0.01", "10.0", "0.01", "x")}),
		"spin": _setting("float", 0.0, "How far to turn it about its own centre, in degrees.", {"range": _range("-360.0", "360.0", "0.5", "\u00b0", true)})}
	var code: String = "\n".join(PackedStringArray([
		"func to_step() -> Dictionary:",
		"\treturn _step(\"stamp\", scale, spin, 0.0, texture.resource_path if texture != null else \"\")",
		"",
		"func to_entry() -> Dictionary:",
		"\tvar entry: Dictionary = _entry(\"stamp\", scale, spin, 0.0)",
		"\tentry[\"tex\"] = texture",
		"\treturn entry",
		"",
		"func read_step(step: Dictionary) -> void:",
		"\tsuper.read_step(step)",
		"\tscale = float(step.get(\"p1\", 0.0))",
		"\tspin = float(step.get(\"p2\", 0.0))",
		"\tvar path: String = str(step.get(\"texture\", \"\")).strip_edges()",
		"\ttexture = load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null"]))
	return Lib.save_pack(_shape_sheet("DrawingStamp", "DrawingShape", "A picture drawn at the shape's position, scaled and turned about its own centre, tinted by the colour.", variables, code), SHAPE_FOLDER + "drawing_stamp")

# Godot EventSheets - how the Screen FX post stack reaches the screen with as few copies of it as it can.
#
# An effect that only covers the picture is blended over it and copies nothing. Neighbours that read only their own pixel
# share one copy and one rectangle. Everything else keeps a copy and a rectangle of its own. What is asked here is which
# of the three each effect gets and that the order of the stack survives it; that the picture is the same is compared by
# screen_fx_pictures_probe.gd, which needs a window.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "screen_fx_shared_pass_test"
const FOLDER := "res://eventsheet_addons/screen_fx/"
const SCENE := FOLDER + "screen_fx.tscn"


static func run() -> bool:
	var passed: bool = _which_way_each_is_drawn()
	passed = _what_ends_a_shared_pass() and passed
	passed = _a_material_set_by_hand_is_followed() and passed
	passed = _the_shared_shader_is_the_same_effects() and passed
	passed = _the_shared_shader_is_ready_before_it_is_needed() and passed
	passed = _it_loads_in_a_browser() and passed
	return passed


static func _which_way_each_is_drawn() -> bool:
	return SUPPORT.pins(P, [
		["an effect that only covers takes no copy", _drawn(["vignette"]), "PostVignette"],
		["nor do three of them", _drawn(["vignette", "letterbox", "scanlines"]), "PostVignette PostLetterbox PostScanlines"],
		["an effect over one has a copy of its own, with the cover in it", _drawn(["vignette", "bloom"]), "PostVignette copy PostBloom"],
		["one colour effect alone is drawn as it always was", _drawn(["desaturate"]), "copy PostDesaturate"],
		["and so is one between two covers", _drawn(["vignette", "desaturate", "scanlines"]), "PostVignette copy PostDesaturate PostScanlines"],
		["two colour effects share a copy", _drawn(["desaturate", "saturate"]), "copy SharedPass(desaturate,saturate)"],
		["a cover between two of them joins, one at the end does not", _drawn(["desaturate", "vignette", "dither", "letterbox"]),
			"copy SharedPass(desaturate,vignette,dither) PostLetterbox"],
		["bloom parts two passes, and the order is kept", _drawn(["saturate", "dither", "bloom", "film grain", "desaturate"]),
			"copy SharedPass(saturate,dither) copy PostBloom copy SharedPass(film grain,desaturate)"],
		["ghosting is still last", _drawn(["ghosting", "saturate", "dither"]), "copy SharedPass(saturate,dither) copy PostGhosting"]
	])


## A list longer than one pass holds, a second table, and something of the project's own.
static func _what_ends_a_shared_pass() -> bool:
	var layer: Node = _a_layer([])
	for at: int in 10:
		layer.add_post_effect("saturate", "number %d" % at, 0.5)
	var rows: Array = [["the ninth neighbour starts a second pass", _lengths(layer), [8, 2]]]
	layer.clear_look()
	for named: String in ["first", "second"]:
		layer.add_post_effect("colour grade", named, 0.5)
		layer.add_post_effect("see as", named + " vision", 0.5)
	rows.append(["and so does a second colour grade, which has a table of its own", _lengths(layer), [2, 2]])
	layer.free()

	layer = _a_layer(["desaturate", "saturate", "dither"])
	rows.append(["three neighbours are one pass", _lengths(layer), [3]])
	layer.disable_post_effect("saturate")
	rows.append(["one that is off is not in it", _seen(layer), "copy SharedPass(desaturate,dither)"])
	rows.append(["and is not counted", layer.post_effect_count(), 2])
	layer.enable_post_effect("saturate")
	layer.move_post_effect_before("dither", "desaturate")
	rows.append(["a move is followed", _seen(layer), "copy SharedPass(dither,desaturate,saturate)"])
	layer.remove_post_effect("desaturate")
	rows.append(["and a removal", _seen(layer), "copy SharedPass(dither,saturate)"])
	layer.remove_post_effect("dither")
	rows.append(["the last one left goes back to its own rectangle", _seen(layer), "copy PostSaturate"])
	layer.free()

	layer = _a_layer(["desaturate", "saturate"])
	var own: ColorRect = ColorRect.new()
	own.name = "Own"
	layer.add_child(own)
	rows.append(["a node of the project's own over the stack changes nothing", _seen(layer), "copy SharedPass(desaturate,saturate) Own"])
	layer.move_child(own, layer._stack[1].copy.get_index())
	_next_frame(layer)
	rows.append(["one between two effects is drawn between them", _seen(layer), "copy PostDesaturate Own copy PostSaturate"])
	layer.move_child(own, 0)
	layer.set_post_strength("saturate", 0.0)
	layer.set_post_strength("saturate", 0.5)
	rows.append(["and moved away it parts them no more", _seen(layer), "Own copy SharedPass(desaturate,saturate)"])
	layer.free()

	# What a plain Node holds is drawn at its place too, also when it is only given something to hold later.
	for held_first: bool in [true, false]:
		layer = _a_layer(["desaturate", "saturate"])
		var holder: Node = Node.new()
		if held_first:
			holder.add_child(ColorRect.new())
		layer.add_child(holder)
		layer.move_child(holder, layer._stack[1].copy.get_index())
		_next_frame(layer)
		if not held_first:
			holder.add_child(ColorRect.new())
			_next_frame(layer)
		rows.append(["a rectangle under a plain Node between two effects parts them, held from the start: %s" % held_first,
			_seen(layer), "copy PostDesaturate copy PostSaturate"])
		layer.free()

	layer = _a_layer(["desaturate", "saturate", "ghosting"])
	layer.move_child(layer._ghost, layer._stack[1].copy.get_index())
	_next_frame(layer)
	rows.append(["the pack's own memory for ghosting parts nothing", _seen(layer), "copy SharedPass(desaturate,saturate) copy PostGhosting"])
	layer.free()
	return SUPPORT.pins(P, rows)


## THE MATERIAL OF AN EFFECT STAYS THE PLACE ITS DIALS LIVE: a script that asks a rectangle for it and turns a dial there
## is followed, and a shader or a material of its own takes the effect out of the pass.
static func _a_material_set_by_hand_is_followed() -> bool:
	var layer: Node = _a_layer(["desaturate", "vignette", "saturate"])
	layer.set_post_dial("desaturate", "centre", Vector2(0.25, 0.75))
	layer.set_post_dial("vignette", "vignette_color", Color.RED)
	var worn: ShaderMaterial = layer.get_node("PostSaturate").material
	worn.set_shader_parameter("saturation", 3)
	_next_frame(layer)
	var pass_shows: ShaderMaterial = layer._passes[0].rect.material
	var rows: Array = [
		["the pass knows its effects by number, in order", pass_shows.get_shader_parameter("effect_kinds").slice(0, 3), PackedInt32Array([3, 0, 4])],
		["the dials a row set and the ones that rest", pass_shows.get_shader_parameter("effect_dials").slice(0, 3),
			PackedVector4Array([Vector4(0.5, -1.0, 0.2, 0.0), Vector4(0.25, 0.75, 0.0, 0.0), Vector4(0.5, 0.7, 0.0, 0.0)])],
		["a dial set on the material itself", pass_shows.get_shader_parameter("effect_dials")[4], Vector4(0.5, 3.0, 0.0, 0.0)],
		["and a colour", pass_shows.get_shader_parameter("effect_colours")[1], Color.RED]
	]
	# The nodes changed places, so the stack is grouped again after this frame. This frame still shows what is set now.
	layer._note_order()
	worn.set_shader_parameter("saturation", 2)
	layer._keep_passes()
	rows.append(["a dial is followed in a frame that waits for the stack to be grouped again", pass_shows.get_shader_parameter("effect_dials")[4], Vector4(0.5, 2.0, 0.0, 0.0)])
	layer._group()
	var own: Shader = Shader.new()
	own.code = "shader_type canvas_item;\n"
	worn.shader = own
	layer._keep_passes()
	rows.append(["and an effect that left the pass is not drawn at nothing until then", pass_shows.get_shader_parameter("effect_dials")[4], Vector4(0.5, 2.0, 0.0, 0.0)])
	_next_frame(layer)
	rows.append(["a shader of the project's own is drawn by itself", _seen(layer), "copy PostDesaturate PostVignette copy PostSaturate"])
	layer.set_post_strength("saturate", 0.4)
	rows.append(["until the next row puts the effect back", _seen(layer), "copy SharedPass(desaturate,vignette,saturate)"])
	layer.set_post_dial("saturate", "saturation", Color.RED)
	_next_frame(layer)
	rows.append(["a dial that holds something else than a number is left to the effect's own shader", _seen(layer),
		"copy PostDesaturate PostVignette copy PostSaturate"])
	layer._passes[0].rect.free()
	layer.set_post_dial("saturate", "saturation", 2.0)
	_next_frame(layer)
	layer.set_post_strength("saturate", 0.0)
	layer.set_post_strength("saturate", 0.4)
	rows.append(["a pass whose rectangle was freed is made again", _seen(layer), "copy SharedPass(desaturate,vignette,saturate)"])
	layer.free()

	layer = _a_layer(["vignette"])
	(layer.get_node("PostVignette").material as ShaderMaterial).shader = own
	_next_frame(layer)
	rows.append(["a covering effect given another shader gets its copy back", _seen(layer), "copy PostVignette"])
	layer.free()
	return SUPPORT.pins(P, rows)


## THE SHARED SHADER SAYS EVERY EFFECT A SECOND TIME, so each one is held against its own file here: the same lines, the
## same resting dials, and the code the pack takes for unchanged.
static func _the_shared_shader_is_the_same_effects() -> bool:
	var layer: Node = _a_layer([])
	var shared: String = FileAccess.get_file_as_string(FOLDER + "post_shared.gdshader")
	var rows: Array = []
	var number: int = 0
	for effect: String in layer.SHARED_DIALS:
		var called: String = effect.replace(" ", "_")
		var file: String = FileAccess.get_file_as_string(FOLDER + "post_%s.gdshader" % called)
		rows.append(["%s is known as it ships (its hash goes into SHIPPED_CODE)" % effect, layer.SHIPPED_CODE[effect], file.replace("\r", "").hash()])
		var rests: Dictionary = layer.SHARED_DIALS[effect]
		for dial: String in rests:
			var at_rest: Variant = _at_rest(file, dial)
			rows.append(["%s rests its %s where its file does" % [effect, dial], str(rests[dial]), str(at_rest)])
		var in_shared: String = "saturate_colours" if effect == "saturate" else called
		rows.append(["the shared pass draws %s with the lines of its file" % effect, _lines(_between(shared, "vec3 %s(" % in_shared, "\n}\n")), _lines(_as_a_step(file))])
		rows.append(["under its number", _between(shared, "case %d:" % number, "(").strip_edges(), "seen = " + in_shared])
		number += 1
	layer.free()
	for helper: String in ["vec3 seen_as(", "float threshold_at(", "float speck(", "vec3 graded("]:
		for effect: String in ["see_as", "correct_colours", "dither", "film_grain", "colour_grade"]:
			var file: String = FileAccess.get_file_as_string(FOLDER + "post_%s.gdshader" % effect)
			if file.contains(helper):
				rows.append(["%s of %s is the same" % [helper, effect], _lines(_between(shared, helper, "\n}\n").replace("textureLod(", "texture(").replace(", 0.0).rgb", ").rgb")),
					_lines(_between(file, helper, "\n}\n"))])
	return SUPPORT.pins(P, rows)


## The long first frame of a new shader belongs in the frame the scene loads in, so the layer draws a pixel with it then.
static func _the_shared_shader_is_ready_before_it_is_needed() -> bool:
	var layer: Node = (load(SCENE) as PackedScene).instantiate()
	var children: Array[Node] = layer.get_children()
	layer._ready()
	var rows: Array = [
		["the layer draws with its two shaders as soon as it is there", _dots(layer), "post_shared, screen_fx"],
		["and covers no pixel with either", _covered(layer), 0],
		["the children of the layer are the ones it had", layer.get_children(), children],
	]
	RenderingServer.frame_post_draw.emit()
	rows.append(["for one frame", _dots(layer), ""])
	layer.add_post_effect("bloom", "", 0.0)
	rows.append(["an effect added at strength 0 is made ready too", _dots(layer), "post_bloom"])
	rows.append(["on no pixel either", _covered(layer), 0])
	rows.append(["and is not drawn", _seen(layer), ""])
	RenderingServer.frame_post_draw.emit()
	layer.remove_post_effect("bloom")
	layer.add_post_effect("bloom", "", 0.0)
	rows.append(["once is enough", _dots(layer), ""])
	layer.add_post_effect("glitch", "", 0.5)
	rows.append(["one that shows at once needs none", _dots(layer), ""])
	layer.free()
	# Lighter starts on the lighter shader, and the first blur of the game needs the full one.
	var was: Variant = Engine.get_meta(&"effect_quality") if Engine.has_meta(&"effect_quality") else null
	Engine.set_meta(&"effect_quality", 1)
	var lighter: Node = (load(SCENE) as PackedScene).instantiate()
	lighter._ready()
	rows.append(["in Lighter the full shader is made ready too", _dots(lighter), "post_shared, screen_fx, screen_fx made lighter"])
	rows.append(["on no pixel", _covered(lighter), 0])
	rows.append(["and the layer wears the lighter one", lighter._screen.shader == lighter._lighter_shader, true])
	RenderingServer.frame_post_draw.emit()
	lighter.free()
	Engine.remove_meta(&"effect_quality")
	if was != null:
		Engine.set_meta(&"effect_quality", was)
	return SUPPORT.pins(P, rows)


## The rectangles the layer draws for this frame only.
static func _drawn_once(layer: Node) -> Array[ColorRect]:
	var found: Array[ColorRect] = []
	for at: int in layer.get_child_count(true) - layer.get_child_count():
		var dot: ColorRect = layer.get_child(at, true) as ColorRect
		if dot != null and dot.visible and not dot.is_queued_for_deletion():
			found.append(dot)
	return found


## The shader of each of them.
static func _dots(layer: Node) -> String:
	var said: PackedStringArray = PackedStringArray()
	for dot: ColorRect in _drawn_once(layer):
		var shader: Shader = (dot.material as ShaderMaterial).shader
		said.append("screen_fx made lighter" if shader == layer._lighter_shader else shader.resource_path.get_file().get_basename())
	return ", ".join(said)


## How many pixels they cover. The graphics card draws a pixel when the middle of it is inside the rectangle.
static func _covered(layer: Node) -> int:
	var pixels: int = 0
	for dot: ColorRect in _drawn_once(layer):
		var last: Vector2 = dot.position + dot.size
		pixels += maxi(0, int(floor(last.x - 0.5)) - int(ceil(dot.position.x - 0.5)) + 1) * maxi(0, int(floor(last.y - 0.5)) - int(ceil(dot.position.y - 0.5)) + 1)
	return pixels


## A build of Godot for the web has no RenderingDevice, and a script that names it does not load there at all.
static func _it_loads_in_a_browser() -> bool:
	var said: String = FileAccess.get_file_as_string(FOLDER + "screen_fx.gd")
	return SUPPORT.check(P, "the layer names nothing a web build lacks", said.contains("rendering_device") or said.contains("RenderingDevice"), false)


## What a dial starts with in an effect's own file.
static func _at_rest(file: String, dial: String) -> Variant:
	var said: RegExMatch = RegEx.create_from_string("uniform \\w+ %s\\b[^=;]*= ([^;]+);" % dial).search(file)
	return null if said == null else str_to_var(said.get_string(1).replace("vec4", "Color").replace("vec2", "Vector2"))


## What fragment() of an effect's own file does, written the way the shared shader takes it: `seen` in, a colour out.
static func _as_a_step(file: String) -> String:
	var body: String = "(\n" + _between(file, "void fragment() {\n", "\n}\n")
	body = body.replace("\tvec3 seen = texture(screen, SCREEN_UV).rgb;\n", "")
	for pair: Array in [["SCREEN_UV", "screen_uv"], ["SCREEN_PIXEL_SIZE", "pixel_size"], ["FRAGCOORD.xy", "pixel"], ["TIME", "time"],
			["COLOR = vec4(vignette_color.rgb, shade * vignette_color.a);", "return mix(seen, vignette_color.rgb, shade * vignette_color.a);"],
			["COLOR = vec4(bar_colour.rgb, covered);", "return mix(seen, bar_colour.rgb, covered);"],
			["COLOR = vec4(vec3(0.0), line * strength);", "return mix(seen, vec3(0.0), line * strength);"]]:
		body = body.replace(pair[0], pair[1])
	var lines: PackedStringArray = body.split("\n")
	for at: int in lines.size():
		if lines[at].strip_edges().begins_with("COLOR = vec4("):
			lines[at] = lines[at].replace("COLOR = vec4(", "return ").replace(", 1.0);", ";")
	return "\n".join(lines)


## The lines of a function after its first, without comments and spaces.
static func _lines(body: String) -> PackedStringArray:
	var kept: PackedStringArray = PackedStringArray()
	for line: String in body.split("\n").slice(1):
		var said: String = line.strip_edges()
		if not said.is_empty() and not said.begins_with("//"):
			kept.append(said)
	return kept


static func _between(text: String, from: String, to: String) -> String:
	var start: int = text.find(from)
	if start < 0:
		return "nothing says %s" % from
	start += from.length()
	return text.substr(start, text.find(to, start) - start)


## What the pack does by itself before each frame that is drawn.
static func _next_frame(layer: Node) -> void:
	layer._keep_passes()
	if layer._regroup_due:
		layer._group()


static func _a_layer(effects: Array) -> Node:
	var layer: Node = (load(FOLDER + "screen_fx.gd") as GDScript).new()
	for effect: String in effects:
		layer.add_post_effect(effect, "", 0.5)
	return layer


static func _drawn(effects: Array) -> String:
	var layer: Node = _a_layer(effects)
	var seen: String = _seen(layer)
	layer.free()
	return seen


## What the layer draws, from the bottom up, and for a shared pass the effects in it.
static func _seen(layer: Node) -> String:
	var names: PackedStringArray = PackedStringArray()
	for child: Node in layer.get_children():
		if not child is CanvasItem or not (child as CanvasItem).visible or child.is_queued_for_deletion():
			continue
		var said: String = "copy" if child is BackBufferCopy else str(child.name)
		for made: Object in layer._passes:
			if made.rect == child:
				said = "SharedPass(%s)" % ",".join(made.entries.map(func(entry: Object) -> String: return entry.effect))
		names.append(said)
	return " ".join(names)


static func _lengths(layer: Node) -> Array:
	return layer._passes.filter(func(made: Object) -> bool: return made.rect.visible).map(func(made: Object) -> int: return made.entries.size())

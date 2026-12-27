# Godot EventSheets - the ready-made materials for a CanvasGroup as the pictures they make, read back from a real window.
#
# The suite runs without a window and draws nothing, so this file is run by hand, once per renderer:
#   godot --path . --rendering-method forward_plus|mobile|gl_compatibility --fixed-fps 60 --disable-vsync
#     --script tests/group_effects_pictures_probe.gd
# It prints one line per thing it looked at that was wrong, and `group_effects_pictures checks=N fails=N` at the end.
# With `-- pictures=<folder>` it also saves what it saw.
extends SceneTree

const RESULT_PREFIX: String = "group_effects_pictures"
const FILES: String = "res://eventsheet_addons/screen_fx/group_%s.tres"
const EFFECTS: PackedStringArray = ["blur", "pixelate", "desaturate", "dither"]
const LAYER: String = "res://eventsheet_addons/screen_fx/screen_fx.tscn"
const PLAYER: String = "res://eventsheet_addons/juice/juice_player.gd"
const SIZE: Vector2i = Vector2i(640, 360)
## Everything the first group draws, before any effect.
const GROUP_AREA: Rect2i = Rect2i(200, 60, 240, 240)

var _checks: int = 0
var _fails: int = 0
var _folder: String = ""
var _scene: Node2D = null
var _group: CanvasGroup = null
var _camera: Camera2D = null
var _parts: Dictionary = {}


func _initialize() -> void:
	_run()


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("pictures="):
			_folder = argument.trim_prefix("pictures=")
	await process_frame
	root.size = SIZE
	print("%s renderer %s, Godot %s" % [RESULT_PREFIX, RenderingServer.get_current_rendering_method(), Engine.get_version_info().string])
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		await _four_steps_of_see_through()
	await _only_the_group()
	await _no_rims()
	await _see_through()
	await _edge_of_the_group()
	await _camera_moves_and_zooms()
	await _stretched_window()
	await _objects_move()
	await _group_modulate()
	await _two_groups()
	await _groups_that_overlap()
	await _under_screen_fx()
	await _animated()
	await _y_sort()
	await _a_level_starts_again()
	print("%s checks=%d fails=%d" % [RESULT_PREFIX, _checks, _fails])
	quit(0)


func _check(label: String, actual: Variant, expected: Variant) -> void:
	_checks += 1
	if actual != expected:
		_fails += 1
		print("%s FAIL %s: expected %s, got %s" % [RESULT_PREFIX, label, expected, actual])


func _frames(count: int) -> void:
	for frame: int in range(count):
		await RenderingServer.frame_post_draw


func _picture(named: String = "") -> Image:
	var seen: Image = root.get_texture().get_image()
	seen.convert(Image.FORMAT_RGB8)
	if not named.is_empty() and not _folder.is_empty():
		seen.save_png(_folder.path_join("%s_%s.png" % [RenderingServer.get_current_rendering_method(), named]))
	return seen


## The largest difference of two pictures in steps of 255, inside one area or outside it.
func _apart(first: Image, second: Image, area: Rect2i = Rect2i(Vector2i.ZERO, SIZE * 2), outside: bool = false) -> int:
	if first.get_size() != second.get_size():
		return 255
	var a: PackedByteArray = first.get_data()
	var b: PackedByteArray = second.get_data()
	if a == b:
		return 0
	var most: int = 0
	var wide: int = first.get_width()
	for at: int in range(a.size()):
		if a[at] != b[at]:
			var pixel: int = floori(at / 3.0)
			if area.has_point(Vector2i(pixel % wide, floori(float(pixel) / wide))) != outside:
				most = maxi(most, absi(a[at] - b[at]))
	return most


func _rect(parent: Node, area: Rect2, colour: Color) -> ColorRect:
	var made: ColorRect = ColorRect.new()
	made.color = colour
	made.position = area.position
	made.size = area.size
	parent.add_child(made)
	return made


## A picture with soft edges: one colour in the middle, nothing at the rim.
func _soft_spot(parent: Node, at: Vector2, across: int, colour: Color) -> Sprite2D:
	var ramp: Gradient = Gradient.new()
	ramp.colors = PackedColorArray([colour, Color(colour, 0.0)])
	ramp.offsets = PackedFloat32Array([0.4, 1.0])
	var round_ramp: GradientTexture2D = GradientTexture2D.new()
	round_ramp.gradient = ramp
	round_ramp.fill = GradientTexture2D.FILL_RADIAL
	round_ramp.fill_from = Vector2(0.5, 0.5)
	round_ramp.fill_to = Vector2(1.0, 0.5)
	round_ramp.width = across
	round_ramp.height = across
	var made: Sprite2D = Sprite2D.new()
	made.texture = round_ramp
	made.position = at
	parent.add_child(made)
	return made


## The whole test picture: stripes behind, one group of everything, an object of its own in front.
func _open_scene(effect: String = "") -> void:
	_blank_scene(Color(0.10, 0.14, 0.28))
	for bar: int in range(16):
		_rect(_scene, Rect2(bar * 40, 0, 20, 360), Color(0.3 + bar * 0.04, 0.5 - bar * 0.02, 0.35))
	_group = _new_group(effect)
	_parts["square"] = _rect(_group, Rect2(210, 70, 80, 80), Color(0.9, 0.35, 0.1))
	_parts["glass"] = _rect(_group, Rect2(260, 110, 80, 80), Color(0.1, 0.8, 0.9, 0.5))
	_soft_spot(_group, Vector2(380, 120), 100, Color(1.0, 0.9, 0.3))
	var words: Label = Label.new()
	words.text = "Group 123"
	words.position = Vector2(220, 200)
	words.add_theme_font_size_override("font_size", 32)
	_group.add_child(words)
	var sparks: CPUParticles2D = CPUParticles2D.new()
	sparks.position = Vector2(320, 270)
	sparks.amount = 12
	sparks.preprocess = 1.0
	sparks.use_fixed_seed = true
	sparks.seed = 7
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(90, 10)
	sparks.gravity = Vector2.ZERO
	sparks.scale_amount_min = 6.0
	sparks.scale_amount_max = 6.0
	sparks.color = Color(1.0, 0.4, 0.8, 0.8)
	_group.add_child(sparks)
	_parts["sparks"] = sparks
	_rect(_scene, Rect2(500, 150, 60, 60), Color(0.2, 0.9, 0.4))
	await _frames(3)
	sparks.speed_scale = 0.0
	await _frames(1)


func _blank_scene(background: Color) -> void:
	if _scene != null:
		_scene.free()
	_scene = Node2D.new()
	_parts = {}
	_rect(_scene, Rect2(-2000, -2000, 5000, 5000), background)
	_camera = Camera2D.new()
	_camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	_scene.add_child(_camera)
	root.add_child(_scene)
	current_scene = _scene


func _new_group(effect: String = "") -> CanvasGroup:
	var made: CanvasGroup = CanvasGroup.new()
	if not effect.is_empty():
		made.material = load(FILES % effect).duplicate()
	_scene.add_child(made)
	return made


func _dial(named: String, value: Variant) -> void:
	(_group.material as ShaderMaterial).set_shader_parameter(named, value)


## THE COMPATIBILITY RENDERER keeps four steps of see-through in the picture of a CanvasGroup, with a material or without.
## With the viewport's Transparent Background on it keeps them all, and everything after this is looked at with that on.
func _four_steps_of_see_through() -> void:
	var middles: Array[int] = []
	for transparent: bool in [false, true]:
		root.transparent_bg = transparent
		_blank_scene(Color(0, 0, 1))
		_group = _new_group()
		_rect(_group, Rect2(250, 100, 140, 140), Color(1, 0, 0, 0.5))
		await _frames(4)
		middles.append(_picture().get_pixel(320, 170).r8)
		for effect: String in EFFECTS:
			await _open_scene(effect)
			_picture("%s_transparent_background_%s" % [effect, "on" if transparent else "off"])
	_check("a half clear square in a plain CanvasGroup, without and with it", [middles[0], absi(middles[1] - 128) <= 1], [85, true])


## ONLY THE OBJECTS OF THE GROUP change, and at strength 0 not even they.
func _only_the_group() -> void:
	await _open_scene()
	var plain: Image = _picture("plain")
	for effect: String in EFFECTS:
		_group.material = load(FILES % effect).duplicate()
		await _frames(2)
		var worn: Image = _picture(effect)
		_check("%s is seen on the group" % effect, _apart(plain, worn, GROUP_AREA) > 40, true)
		_check("%s leaves everything beside the group alone" % effect, _apart(plain, worn, GROUP_AREA, true), 0)
		_dial("strength", 0.0)
		await _frames(2)
		_check("%s at strength 0 is the plain picture" % effect, _apart(plain, _picture()) <= 1, true)


## NO DARK AND NO LIGHT RIMS: something soft and see-through of one colour before the same colour stays that colour.
func _no_rims() -> void:
	for effect: String in EFFECTS:
		for colour: Color in [Color.WHITE, Color.BLACK, Color(1, 0, 0)]:
			if effect == "desaturate" and colour.s > 0.0:
				continue
			_blank_scene(colour)
			_group = _new_group(effect)
			_soft_spot(_group, Vector2(320, 180), 160, colour)
			_rect(_group, Rect2(380, 180, 90, 90), Color(colour, 0.4))
			await _frames(3)
			var seen: Image = _picture()
			var flat: Image = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
			flat.fill(colour)
			var most: int = _apart(flat, seen)
			_check("%s draws no rim on %s (most %d)" % [effect, colour.to_html(false), most], most <= 3, true)


## SEE-THROUGH STAYS AS SEE-THROUGH AS IT WAS, in the middle of a half clear object.
func _see_through() -> void:
	var expected: Dictionary = {"blur": Color(0.5, 0.0, 0.5), "pixelate": Color(0.5, 0.0, 0.5), "dither": Color(0.5, 0.0, 0.5),
		"desaturate": Color(0.1063, 0.1063, 0.6063)}
	for effect: String in EFFECTS:
		_blank_scene(Color(0, 0, 1))
		_group = _new_group(effect)
		_rect(_group, Rect2(250, 100, 140, 140), Color(1, 0, 0, 0.5))
		await _frames(3)
		var middle: Color = _picture().get_pixel(320, 170)
		var wanted: Color = expected[effect]
		var most: float = maxf(absf(middle.r - wanted.r), maxf(absf(middle.g - wanted.g), absf(middle.b - wanted.b)))
		_check("%s keeps a half clear square half clear (%s)" % [effect, middle], most < 0.012, true)


## THE BLUR PAST THE EDGE: whole with the margins a CanvasGroup starts with, cut when it is bigger than them.
func _edge_of_the_group() -> void:
	var seen: Dictionary = {}
	for row: Array in [[8.0, 10.0], [8.0, 80.0], [30.0, 10.0], [30.0, 30.0], [30.0, 80.0]]:
		_blank_scene(Color.BLACK)
		_group = _new_group("blur")
		_group.fit_margin = row[1]
		_group.clear_margin = row[1]
		_rect(_group, Rect2(250, 100, 140, 140), Color.WHITE)
		_dial("blur_size", row[0])
		await _frames(3)
		seen[row] = _picture("blur_%d_margin_%d" % row)
	_check("a blur of 8 is whole with the margins of a new group", _apart(seen[[8.0, 10.0]], seen[[8.0, 80.0]]), 0)
	_check("a blur of 30 is cut by them", _apart(seen[[30.0, 10.0]], seen[[30.0, 80.0]]) > 20, true)
	_check("and whole with margins of 30", _apart(seen[[30.0, 30.0]], seen[[30.0, 80.0]]), 0)
	var blocks: Array[Image] = []
	for margin: float in [32.0, 100.0]:
		_blank_scene(Color.BLACK)
		_group = _new_group("pixelate")
		_group.fit_margin = margin
		_group.clear_margin = margin
		_rect(_group, Rect2(253, 107, 131, 137), Color.WHITE)
		_dial("pixel_size", 64.0)
		await _frames(3)
		blocks.append(_picture("blocks_64_margin_%d" % margin))
	_check("blocks of 64 are whole with margins of 32", _apart(blocks[0], blocks[1]), 0)
	var last: int = 256
	var rises: int = 0
	for x: int in range(380, 440):
		var now: int = seen[[30.0, 80.0]].get_pixel(x, 170).r8
		rises += int(now > last + 1)
		last = now
	_check("and falls evenly from the object outwards", rises, 0)
	_check("down to nothing", last, 0)


## A CAMERA THAT MOVES in whole pixels moves the picture and changes nothing in it. A ZOOM leaves the rest alone.
func _camera_moves_and_zooms() -> void:
	for effect: String in EFFECTS:
		await _open_scene(effect)
		var before: Image = _picture()
		_camera.position = Vector2(37, 11)
		await _frames(2)
		var after: Image = _picture("%s_camera_moved" % effect)
		var kept: Rect2i = Rect2i(0, 0, 640 - 37, 360 - 11)
		_check("%s stays still on the group while the camera moves" % effect,
			_apart(before.get_region(Rect2i(37, 11, kept.size.x, kept.size.y)), after.get_region(kept)) <= 2, true)
		_camera.position = Vector2(140, 60)
		_camera.zoom = Vector2(2, 2)
		await _frames(2)
		before = _picture()
		_camera.position = Vector2(150.5, 65)
		await _frames(2)
		_check("%s stays still in a zoomed camera too" % effect,
			_apart(before.get_region(Rect2i(21, 10, 600, 340)), _picture().get_region(Rect2i(0, 0, 600, 340))) <= 2, true)
		_camera.position = Vector2(140, 60)
		await _frames(2)
		var zoomed: Image = _picture("%s_zoomed" % effect)
		_group.material = null
		await _frames(2)
		var area: Rect2i = Rect2i(120, 0, 480, 360)
		_check("%s in a zoomed camera leaves the rest alone" % effect, _apart(_picture(), zoomed, area, true), 0)


## A STRETCHED WINDOW: the pattern stays still on the group there too.
func _stretched_window() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = SIZE
	root.size = SIZE * 2
	for effect: String in EFFECTS:
		await _open_scene(effect)
		var before: Image = _picture()
		_camera.position = Vector2(37, 11)
		await _frames(2)
		_check("%s stays still in a stretched window" % effect, _apart(before.get_region(Rect2i(74, 22, 1200, 690)),
			_picture("%s_stretched" % effect).get_region(Rect2i(0, 0, 1200, 690))) <= 2, true)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = SIZE
	await _frames(3)


## SOMETHING THAT MOVES IN THE GROUP is drawn where it is now, with nothing left behind.
func _objects_move() -> void:
	for effect: String in EFFECTS:
		await _open_scene(effect)
		(_parts["square"] as ColorRect).position = Vector2(120, 250)
		await _frames(1)
		var moved: Image = _picture("%s_moved" % effect)
		await _open_scene()
		(_parts["square"] as ColorRect).position = Vector2(120, 250)
		_group.material = load(FILES % effect).duplicate()
		await _frames(3)
		_check("%s of a square that just moved is where it is" % effect, _apart(moved, _picture()) <= 1, true)


## THE GROUP'S OWN COLOUR AND FADE count as they do without a material.
func _group_modulate() -> void:
	for property: String in ["modulate", "self_modulate"]:
		await _open_scene()
		_group.set(property, Color(1.0, 0.5, 0.8, 0.5))
		await _frames(2)
		var plain: Image = _picture("plain_%s" % property)
		for effect: String in EFFECTS:
			_group.material = load(FILES % effect).duplicate()
			_dial("strength", 0.0)
			await _frames(2)
			_check("%s with %s of the group is what it is without the material" % [effect, property], _apart(plain, _picture()) <= 1, true)
			_dial("strength", 1.0)
			await _frames(2)
			_picture("%s_%s" % [effect, property])


## TWO GROUPS WITH ONE MATERIAL FILE turn together, and one with its own copy turns alone.
func _two_groups() -> void:
	_blank_scene(Color(0, 0, 0))
	var groups: Array[CanvasGroup] = []
	var file: ShaderMaterial = load(FILES % "desaturate")
	for at: int in [100, 400]:
		var made: CanvasGroup = _new_group()
		made.material = file
		_rect(made, Rect2(at, 100, 100, 100), Color(1, 0, 0))
		groups.append(made)
	groups[0].material.set_shader_parameter(&"strength", 0.0)
	await _frames(3)
	var seen: Image = _picture()
	_check("a dial on a shared file turns both groups", [seen.get_pixel(150, 150).r8, seen.get_pixel(450, 150).r8], [255, 255])
	groups[0].material = groups[0].material.duplicate()
	groups[0].material.set_shader_parameter(&"strength", 1.0)
	await _frames(2)
	seen = _picture("two_groups_parted")
	_check("a copy of its own turns one", [seen.get_pixel(150, 150).r8, seen.get_pixel(450, 150).r8], [54, 255])
	file.set_shader_parameter(&"strength", null)


## GROUPS ON TOP OF EACH OTHER do not read each other's picture.
func _groups_that_overlap() -> void:
	for effect: String in EFFECTS:
		_blank_scene(Color(0, 0, 0))
		var under: CanvasGroup = _new_group(effect)
		_rect(under, Rect2(200, 100, 120, 120), Color(0, 1, 0))
		var over: CanvasGroup = _new_group(effect)
		_rect(over, Rect2(260, 160, 120, 120), Color(1, 1, 1, 0.5))
		await _frames(3)
		var both: Image = _picture("%s_overlap" % effect)
		var expected: int = 182 if effect == "desaturate" else 128
		var middle: Color = both.get_pixel(290, 190)
		_check("%s: the group behind shows through the one in front" % effect,
			[absi(middle.r8 - expected if effect == "desaturate" else middle.r8 - 128) <= 40, middle.g8 > 180 if effect != "desaturate" else absi(middle.g8 - middle.r8) <= 1], [true, true])
		_check("%s: and nothing of it is in the one in front" % effect, both.get_pixel(350, 250).r8 == both.get_pixel(350, 250).g8, true)


## A SCREEN FX OVER IT ALL works on the group like on everything else.
func _under_screen_fx() -> void:
	await _open_scene("blur")
	var fx: Node = (load(LAYER) as PackedScene).instantiate()
	_scene.add_child(fx)
	await _frames(3)
	var plain: Image = _picture()
	fx.add_post_effect("desaturate", "", 1.0)
	await _frames(2)
	var grey: Image = _picture("blur_under_a_grey_screen")
	var most: int = 0
	for y: int in range(0, 360, 7):
		for x: int in range(0, 640, 7):
			var here: Color = grey.get_pixel(x, y)
			most = maxi(most, maxi(absi(here.r8 - here.g8), absi(here.g8 - here.b8)))
	_check("everything is grey, the group too", most <= 1, true)
	fx.clear_look()
	fx.pulse_blur(3.0, 0.5)
	await _frames(12)
	_check("a blur of the whole screen over a blurred group is seen", _apart(plain, _picture("blur_under_a_screen_blur")) > 20, true)
	fx.clear_screen_effects()
	await _frames(2)
	_check("and the group is as it was after it", _apart(plain, _picture()) <= 1, true)


## ANIMATED WITH WHAT IS THERE: the Shader Value card of a Juice Player, and the lines the effect rows write.
func _animated() -> void:
	await _open_scene()
	var plain: Image = _picture()
	var file: ShaderMaterial = load(FILES % "pixelate")
	_group.material = file
	_dial("strength", 0.0)
	var player: Node = (load(PLAYER) as GDScript).new()
	var card: Resource = load("res://eventsheet_addons/juice/card_kinds/juice_shader_value_card.gd").new()
	card.parameter = "strength"
	card.to = 1.0
	card.seconds = 0.2
	card.back = true
	player.cards.append(card)
	_group.add_child(player)
	await _frames(2)
	_check("before the hit the group is plain", _apart(plain, _picture()) <= 1, true)
	player.play(1.0)
	var most: int = 0
	for frame: int in range(40):
		await _frames(1)
		var now: int = _apart(plain, _picture("shader_value_card" if frame == 8 else ""))
		most = maxi(most, now)
	_check("a Shader Value card pulses the group (most %d)" % most, most > 40, true)
	_check("and puts it back", _apart(plain, _picture()) <= 1, true)
	_check("on a copy of its own, not in the file", [_group.material != file, file.get_shader_parameter(&"strength")], [true, 0.0])
	file.set_shader_parameter(&"strength", null)
	_group.create_tween().tween_method(func(v): _group.material.set_shader_parameter(&"strength", v), 0.0, 1.0, 0.2)
	await _frames(6)
	var half: float = _group.material.get_shader_parameter(&"strength")
	await _frames(14)
	_check("the Fade row walks the dial", [half > 0.1 and half < 0.9, _group.material.get_shader_parameter(&"strength")], [true, 1.0])
	_check("and the picture with it", _apart(plain, _picture()) > 40, true)


## Y SORT ENABLED ON THE GROUP ITSELF makes Godot draw its objects one by one, so there is no picture of the group and no
## effect. A folder with Y Sort under the group works.
func _y_sort() -> void:
	for effect: String in EFFECTS:
		await _open_scene()
		var plain: Image = _picture()
		_group.material = load(FILES % effect).duplicate()
		_group.y_sort_enabled = true
		await _frames(2)
		_check("%s does nothing with Y Sort on the group" % effect, _apart(plain, _picture()) <= 2, true)
		_group.y_sort_enabled = false
		var folder: Node2D = Node2D.new()
		folder.y_sort_enabled = true
		var inside: Array[Node] = _group.get_children()
		_group.add_child(folder)
		for one: Node in inside:
			one.reparent(folder)
		await _frames(2)
		_check("%s is seen with Y Sort on a folder under it" % effect, _apart(plain, _picture("%s_y_sort_folder" % effect)) > 40, true)


## A LEVEL THAT STARTS AGAIN, with the lines the guide shows. Without its On Ready line the group is blurred from the start.
func _a_level_starts_again() -> void:
	const BOSS: String = "func _on_boss_appears() -> void:\n\tcreate_tween().tween_method(func(v): $FarAway.material.set_shader_parameter(&\"strength\", v), 0.0, 1.0, 0.1)\n"
	const READY: String = "func _ready() -> void:\n\t$FarAway.material.set_shader_parameter(&\"strength\", 0.0)\n\n\n"
	var file: ShaderMaterial = load(FILES % "blur")
	for with_ready: bool in [false, true]:
		var written: GDScript = GDScript.new()
		written.source_code = "extends Node2D\n\n\n" + (READY if with_ready else "") + BOSS
		written.reload()
		_blank_scene(Color.BLACK)
		_group = _new_group()
		_group.name = "FarAway"
		_rect(_group, Rect2(250, 100, 140, 140), Color.WHITE)
		await _frames(3)
		var plain: Image = _picture()
		_group.material = file
		_scene.set_script(written)
		for part: Node in _scene.get_children() + _group.get_children():
			part.owner = _scene
		var level: PackedScene = PackedScene.new()
		level.pack(_scene)
		_scene.free()
		_scene = null
		# Godot starts a level again from its file.
		var path: String = "user://group_effects_level_%d.tscn" % OS.get_process_id()
		ResourceSaver.save(level, path)
		change_scene_to_file(path)
		var softest: Array[bool] = []
		for start: int in range(2):
			await _frames(4)
			softest.append(_apart(plain, _picture()) > 40)
			current_scene.call("_on_boss_appears")
			await _frames(20)
			softest.append(_apart(plain, _picture()) > 40)
			_check("the level starts again", reload_current_scene(), OK)
		await _frames(2)
		DirAccess.remove_absolute(path)
		_check("blurred at the start, after the boss, at the second start and after the boss, %s On Ready" % ("with" if with_ready else "without"),
			softest, [not with_ready, true, not with_ready, true])
		file.set_shader_parameter(&"strength", null)

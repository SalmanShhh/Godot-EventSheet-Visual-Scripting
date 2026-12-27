# Godot EventSheets - the screen effects as the pictures they make, read back from a real window.
#
# The suite runs without a window and draws nothing, so this file is run by hand, once per renderer:
#   godot --path . --rendering-method forward_plus|mobile|gl_compatibility --fixed-fps 60 --disable-vsync
#     --script tests/screen_fx_pictures_probe.gd
# It prints one line per thing it looked at that was wrong, and `screen_fx_pictures checks=N fails=N` at the end.
# With `-- pictures=<folder>` it also saves what it saw.
extends SceneTree

const RESULT_PREFIX: String = "screen_fx_pictures"
const LAYER: String = "res://eventsheet_addons/screen_fx/screen_fx.tscn"
const SIZE: Vector2i = Vector2i(640, 360)

var _checks: int = 0
var _fails: int = 0
var _folder: String = ""
var _scene: Node2D = null
var _mover: ColorRect = null
var _fx: Node = null
## The plain picture with the square at its first and at its second place.
var _first: Image = null
var _second: Image = null


func _initialize() -> void:
	_run()


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("pictures="):
			_folder = argument.trim_prefix("pictures=")
	await process_frame
	root.size = SIZE
	print("%s renderer %s" % [RESULT_PREFIX, RenderingServer.get_current_rendering_method()])
	await _first_effects()
	await _two_effects()
	await _shared_pass()
	await _shared_pass_in_a_changing_window()
	await _every_frame_of_a_moment()
	await _own_rectangle_under_a_node()
	await _double_vision()
	await _ghost_fades()
	await _ghost_lives_with_the_others()
	await _ghost_keeps_real_time()
	await _ghost_forgets()
	await _ghost_settings()
	await _kept_sharp()
	await _ghost_in_3d_and_inside_a_viewport()
	await _without_softer_copies()
	await _a_copy_a_saved_one_and_an_own_material()
	await _made_ready_unseen()
	print("%s checks=%d fails=%d" % [RESULT_PREFIX, _checks, _fails])
	quit(0)


## A scene with a few colours, a square that can jump, and the pack's layer over it.
func _open_scene() -> void:
	var scene: Node2D = Node2D.new()
	_rect(scene, Rect2(0, 0, 640, 360), Color(0.10, 0.14, 0.28))
	for bar: int in range(8):
		_rect(scene, Rect2(bar * 80, 290, 40, 70), Color(0.3 + bar * 0.08, 0.2, 0.35))
	_mover = _rect(scene, Rect2(110, 120, 100, 100), Color(0.9, 0.55, 0.2))
	_fx = (load(LAYER) as PackedScene).instantiate()
	scene.add_child(_fx)
	root.add_child(scene)
	if _scene != null:
		_scene.free()
	_scene = scene
	current_scene = scene
	await _frames(3)


func _rect(parent: Node, area: Rect2, colour: Color) -> ColorRect:
	var made: ColorRect = ColorRect.new()
	made.color = colour
	made.position = area.position
	made.size = area.size
	parent.add_child(made)
	return made


func _frames(count: int) -> void:
	for frame: int in range(count):
		await RenderingServer.frame_post_draw


## The picture on the screen now, saved under a name when a folder was given.
func _picture(named: String = "") -> Image:
	var seen: Image = root.get_texture().get_image()
	seen.convert(Image.FORMAT_RGB8)
	if not named.is_empty() and not _folder.is_empty():
		seen.save_png(_folder.path_join("%s_%s.png" % [RenderingServer.get_current_rendering_method(), named]))
	return seen


## The largest difference between two pictures in steps of 255, and how many bytes of them differ.
func _apart(first: Image, second: Image) -> Vector2i:
	if first.get_size() != second.get_size():
		return Vector2i(-1, -1)
	var a: PackedByteArray = first.get_data()
	var b: PackedByteArray = second.get_data()
	if a == b:
		return Vector2i.ZERO
	var most: int = 0
	var differing: int = 0
	for at: int in range(a.size()):
		if a[at] != b[at]:
			most = maxi(most, absi(a[at] - b[at]))
			differing += 1
	return Vector2i(most, differing)


## TWO EFFECTS ARE BOTH SEEN, whichever is added first, and so is one of the layer's own under them.
func _two_effects() -> void:
	await _open_scene()
	var plain: Image = _picture("plain")
	var alone: Dictionary = {}
	for word: String in ["vignette", "desaturate"]:
		_fx.add_post_effect(word, "", 1.0)
		await _frames(2)
		alone[word] = _picture(word)
		_fx.clear_look()
		await _frames(2)
		_check("%s gone is the plain picture" % word, _apart(plain, _picture()), Vector2i.ZERO)
	for order: Array in [["vignette", "desaturate"], ["desaturate", "vignette"]]:
		for word: String in order:
			_fx.add_post_effect(word, "", 1.0)
		await _frames(2)
		var both: Image = _picture("%s_then_%s" % order)
		for word: String in order:
			_check("%s then %s is not %s alone" % [order[0], order[1], word], _apart(both, alone[word]).x > 40, true)
		_fx.clear_look()
	_fx.pulse_invert(1.0, 5.0)
	await _frames(2)
	var inverted: Image = _picture()
	_fx.add_post_effect("vignette", "", 1.0)
	await _frames(2)
	var over: Image = _picture("invert_then_vignette")
	_check("a vignette leaves the inverted middle as it is", over.get_pixel(320, 180), inverted.get_pixel(320, 180))
	_check("and darkens its corner", over.get_pixel(2, 2).get_luminance() < 0.1, true)
	_fx.clear_look()
	_fx.clear_screen_effects()


## A node of its own between every two effects of the stack, which keeps each of them on its own rectangle.
func _part_them() -> Array[Node]:
	var between: Array[Node] = []
	for entry: Object in _fx._stack.slice(1):
		between.append(Node2D.new())
		_fx.add_child(between[-1])
		_fx.move_child(between[-1], entry.copy.get_index())
	return between


func _passes_on() -> Array:
	return _fx._passes.filter(func(made: Object) -> bool: return made.rect.visible).map(func(made: Object) -> int: return made.entries.size())


## NEIGHBOURS DRAWN IN ONE PASS are the picture they are one by one, but for a rounding step for each of them.
func _shared_pass() -> void:
	await _open_scene()
	for stack: Array in [["desaturate", "saturate"], ["saturate", "vignette", "desaturate"], ["film grain", "letterbox", "desaturate", "scanlines", "saturate"]]:
		for word: String in stack:
			_fx.add_post_effect(word, "", 0.5)
		if stack.has("film grain"):
			_fx.set_post_dial("film grain", "grain_speed", 0.0)
		await _frames(2)
		var named: String = " + ".join(stack)
		_check("%s is one pass" % named, _passes_on(), [stack.size()])
		var together: Image = _picture("shared " + named)
		var between: Array[Node] = _part_them()
		await _frames(3)
		_check("%s parted is none" % named, _passes_on(), [])
		var apart: Vector2i = _apart(together, _picture())
		print("%s seen: %s in one pass and one by one: %s" % [RESULT_PREFIX, named, apart])
		_check("%s in one pass is what it is one by one" % named, apart.x <= stack.size(), true)
		for node: Node in between:
			node.free()
		_fx.clear_look()
		await _frames(1)


## THE WINDOW CHANGES under effects that are on: its size, its stretch, and whether what is behind it shows through. And
## a dial is moved on the material of an effect, without any row.
func _shared_pass_in_a_changing_window() -> void:
	await _open_scene()
	_fx.add_post_effect("desaturate", "", 0.5)
	_fx.add_post_effect("saturate", "", 0.5)
	root.size = Vector2i(900, 500)
	await _frames(4)
	_check("a window of another size keeps the pass", [_passes_on(), _fx._passes[0].rect.size], [[2], root.get_visible_rect().size])
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = SIZE
	root.content_scale_factor = 1.3
	root.size = Vector2i(811, 603)
	await _frames(4)
	_check("and so does a stretched one", _passes_on(), [2])
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	root.content_scale_size = Vector2i.ZERO
	root.size = SIZE
	await _frames(4)
	var before: Image = _picture()
	(_fx.get_node("PostDesaturate").material as ShaderMaterial).set_shader_parameter("strength", 1.0)
	await _frames(1)
	_check("a dial moved on the material shows in the next frame", _apart(before, _picture()).x > 20, true)
	_fx.set_post_strength("desaturate", 0.5)
	_fx.set_post_strength("saturate", 0.0)
	await _frames(1)
	var alone: Image = _picture()
	_fx.set_post_strength("saturate", 0.002)
	await _frames(1)
	_check("an effect that starts from nothing brings no jump", _apart(alone, _picture()).x <= 2, true)
	_fx.clear_look()
	_fx.add_post_effect("vignette", "", 0.6)
	await _frames(2)
	var solid: Image = _picture()
	root.transparent_bg = true
	await _frames(2)
	# The Compatibility renderer keeps 8 bits instead of 10 in such a window, which is a step more without any effect.
	_check("a window that becomes see-through keeps its vignette solid", [root.get_texture().get_image().get_pixel(320, 180).a, _apart(solid, _picture()).x <= 2], [1.0, true])
	_check("which takes a pass", _passes_on(), [1])
	root.transparent_bg = false
	await _frames(2)
	_check("and none when it is not", [_passes_on(), _apart(solid, _picture()).x <= 1], [[], true])
	_fx.clear_look()


## EVERY FRAME OF A FADE, a pulse and a removal, with the shared pass and with each effect on its own rectangle. The pass
## comes, goes and moves to another place of the order while a Tween runs, and no frame may show it at the old place.
func _every_frame_of_a_moment() -> void:
	var looks: Dictionary = {
		"grayscale over fisheye, saturate and letterbox": [["fisheye", 0.8], ["saturate", 0.5], ["letterbox", 0.8]],
		"grayscale over pixelate and film grain": [["pixelate", 0.4], ["film grain", 0.3]],
		"a fade under a fisheye": [["saturate", 0.5], ["bloom", 0.6], ["desaturate", 0.0], ["vignette", 0.6], ["see as", 0.5], ["fisheye", 0.7]],
		"a removal in the middle of a fade": [["saturate", 0.5], ["fisheye", 0.5], ["see as", 0.4], ["desaturate", 0.0], ["bloom", 0.0], ["dither", 0.0]]
	}
	for named: String in looks:
		var films: Array[Array] = []
		for with_pass: bool in [false, true]:
			await _open_scene()
			if not with_pass:
				_fx._shaders["shared"] = null
			for row: Array in looks[named]:
				_fx.add_post_effect(row[0], "", row[1])
			if named.contains("film grain"):
				_fx.set_post_dial("film grain", "grain_speed", 0.0)
			if not named.begins_with("grayscale"):
				# Over the stack, one held by a plain Node and one with Top Level on, which keep their places too.
				var holder: Node = Node.new()
				_rect(holder, Rect2(300, 60, 90, 60), Color(0.2, 0.9, 0.4))
				_fx.add_child(holder)
				_rect(_rect(_fx, Rect2(320, 80, 90, 60), Color(0.9, 0.2, 0.4)), Rect2(340, 100, 90, 60), Color(0.2, 0.4, 0.9)).top_level = true
			await _frames(3)
			var film: Array = []
			var passes: Dictionary = {}
			for frame: int in range(40):
				if frame == 0 and named.begins_with("grayscale"):
					_fx.grayscale(1.0, 0.25, 0.08, 0.08)
				elif frame == 0:
					_fx.fade_post_strength("desaturate", 1.0, 0.2, 0.2)
				elif frame == 6 and named.contains("removal"):
					# Before the Tween's step, so that the rectangle is freed after it and just before the frame is drawn.
					await process_frame
					_fx.remove_post_effect("dither")
				await _frames(1)
				film.append(_picture())
				passes[_passes_on()] = true
			films.append([film, passes.size()])
		var wrong: Array = []
		for frame: int in range(40):
			var apart: Vector2i = _apart(films[0][0][frame], films[1][0][frame])
			if apart.x > looks[named].size() + 1:
				wrong.append([frame, apart])
		_check("%s: the shared pass comes or goes" % named, [films[0][1], films[1][1] > 1], [1, true])
		_check("%s: the frames that are not what they are one by one" % named, wrong, [])


## SOMETHING OF THE PROJECT'S OWN BETWEEN TWO EFFECTS is seen, also when a plain Node holds it.
func _own_rectangle_under_a_node() -> void:
	await _open_scene()
	_fx.add_post_effect("desaturate", "", 0.8)
	_fx.add_post_effect("saturate", "", 0.8)
	await _frames(2)
	var without: Image = _picture()
	var holder: Node = Node.new()
	_rect(holder, Rect2(300, 60, 40, 40), Color(0.2, 0.9, 0.4))
	_fx.add_child(holder)
	_fx.move_child(holder, _fx._stack[1].copy.get_index())
	await _frames(3)
	_check("a rectangle under a plain Node between two effects is seen", _apart(without, _picture("own_under_a_node")).x > 60, true)


## Everything twice, at rest untouched, and drifting.
func _double_vision() -> void:
	await _open_scene()
	var plain: Image = _picture()
	_fx.add_post_effect("double vision", "", 1.0)
	_fx.set_post_dial("double vision", "drift_speed", 0.0)
	await _frames(2)
	var twice: Image = _picture("double_vision")
	# 3 % of 640 is 19 pixels: the square's left edge shows once at each copy's place and is whole after both.
	var steps: PackedFloat32Array = PackedFloat32Array()
	for x: int in [95, 110, 125]:
		steps.append(snappedf(twice.get_pixel(x, 170).r, 0.1))
	_check("the square's edge is seen twice", steps, PackedFloat32Array([0.1, 0.5, 0.9]))
	_fx.set_post_dial("double vision", "drift_speed", 4.0)
	await _frames(2)
	var early: Image = _picture()
	await _frames(20)
	_check("and drifts", _apart(early, _picture()).x > 20, true)
	paused = true
	Engine.set_meta(&"effect_strength", 0.0)
	await _frames(1)
	_check("effect strength 0 ends it at once, also in a pause", _apart(plain, _picture()), Vector2i.ZERO)
	Engine.remove_meta(&"effect_strength")
	paused = false
	await _frames(1)
	_check("and it is back when that is turned up again", _apart(plain, _picture()).x > 20, true)
	_fx.set_post_strength("double vision", 0.0)
	await _frames(2)
	_check("double vision at 0 is the plain picture", _apart(plain, _picture()), Vector2i.ZERO)


## A scene with the square at its first place, both plain pictures taken, and ghosting on at full strength.
func _open_ghost(strength: float = 1.0) -> void:
	await _open_scene()
	_first = _picture()
	_jump(1)
	await _frames(2)
	_second = _picture()
	_jump(0)
	_fx.add_post_effect("ghosting", "", strength)
	await _frames(1)
	_check("the first frame of a ghost is the plain picture", _apart(_first, _picture()), Vector2i.ZERO)
	await _frames(60)


func _jump(place: int) -> void:
	_mover.position.x = [110.0, 430.0][place]


## How much of the square is left at its first place, 0 to 1.
func _left(seen: Image, at: Vector2i = Vector2i(160, 170), full: Image = null, none: Image = null) -> float:
	var high: float = (_first if full == null else full).get_pixelv(at).r
	var low: float = (_second if none == null else none).get_pixelv(at).r
	return (seen.get_pixelv(at).r - low) / (high - low)


## The square jumps, and what is left of it at its old place is read every frame: [share, seconds after the jump it was
## first seen at], one for each step of the fade.
func _fade_of(seconds: float, named: String = "") -> Array:
	_jump(1)
	var steps: Array = []
	var frame_seconds: float = root.get_process_delta_time() / maxf(Engine.time_scale, 0.001)
	var frames: int = roundi(seconds / frame_seconds)
	for frame: int in range(frames):
		await _frames(1)
		var share: float = snappedf(_left(_picture()), 0.01)
		if steps.is_empty() or absf(float(steps[-1][0]) - share) > 0.015:
			steps.append([share, snappedf(frame * frame_seconds, 0.01)])
			if not named.is_empty():
				_picture("%s_%.2fs" % [named, frame * frame_seconds])
	return steps


## The first shares of a fade, to one place, and the second it was nearly gone at.
func _say_fade(label: String, steps: Array) -> void:
	print("%s seen: %s: %s" % [RESULT_PREFIX, label, steps])


func _near(actual: float, expected: float, by: float = 0.02) -> bool:
	return absf(actual - expected) <= by


## THE FADE ITSELF: nothing while nothing moves, about half, a quarter and an eighth after each 0.1 s, then nothing.
func _ghost_fades() -> void:
	await _open_ghost()
	_check("a still picture is untouched", _apart(_first, _picture("ghost_still")), Vector2i.ZERO)
	var steps: Array = await _fade_of(1.0, "ghost")
	_say_fade("full strength", steps)
	for step: int in range(4):
		_check("step %d of the fade" % step, _near(steps[step][0], [0.51, 0.26, 0.135, 0.07][step]), true)
		if step > 1:
			_check("and it lasts 0.1 s", _near(steps[step][1] - steps[step - 1][1], 0.1, root.get_process_delta_time() + 0.001), true)
	await _frames(120)
	_check("3 s later nothing is left", _apart(_second, _picture("ghost_after")), Vector2i.ZERO)
	_fx.set_post_strength("ghosting", 0.0)
	await _frames(2)
	_check("off is the plain picture", _apart(_second, _picture()), Vector2i.ZERO)
	_check("and it holds nothing", [_fx._ghost.kept.size, _fx._ghost.kept.render_target_update_mode, _fx._ghost.is_processing()],
		[Vector2i(2, 2), SubViewport.UPDATE_DISABLED, false])
	_jump(0)
	await _frames(20)
	_fx.set_post_strength("ghosting", 1.0)
	await _frames(1)
	_check("on again starts clean", _apart(_first, _picture()), Vector2i.ZERO)
	for strength: float in [0.25, 0.5, 0.75]:
		await _open_ghost(strength)
		steps = await _fade_of(0.6)
		_say_fade("strength %.2f" % strength, steps)
		_check("strength %.2f" % strength, _near(steps[0][0], strength * 0.513), true)
	await _open_ghost()
	_fx.set_post_dial("ghosting", "linger", 1.5)
	await _frames(30)
	_say_fade("linger 1.5", await _fade_of(3.0))
	var stain: Vector2i = _apart(_second, _picture())
	print("%s seen: linger 1.5, left after 3 s: %s" % [RESULT_PREFIX, stain])
	await _frames(420)
	_check("the longest linger leaves no stain after 10 s", _apart(_second, _picture()).x <= 1, true)


## ALWAYS LAST, and over whatever else the layer plays.
func _ghost_lives_with_the_others() -> void:
	await _open_ghost()
	_fx.set_post_strength("ghosting", 0.0)
	_fx.add_post_effect("vignette", "", 0.6)
	await _frames(2)
	var shaded: Image = _picture()
	_fx.set_post_strength("ghosting", 1.0)
	await _frames(120)
	_check("a vignette added after it does not pile up", _apart(shaded, _picture()), Vector2i.ZERO)
	_fx.move_post_effect_before("ghosting", "vignette")
	await _frames(60)
	_check("nor does one it is moved under", _apart(shaded, _picture()), Vector2i.ZERO)
	_say_fade("over a vignette", await _fade_of(0.6, "ghost_and_vignette"))
	_fx.remove_post_effect("vignette")
	await _frames(120)
	for named: String in ["pulse_blur", "pulse_invert", "pulse_motion_blur"]:
		_jump(0)
		var slide: Tween = null
		await _frames(120)
		match named:
			"pulse_blur":
				_fx.pulse_blur(4.0, 0.6)
			"pulse_invert":
				_fx.pulse_invert(1.0, 0.3)
			"pulse_motion_blur":
				_fx.pulse_motion_blur(1.0, 40.0, 0.6)
				slide = _scene.create_tween()
				slide.tween_property(_scene, "position:x", 60.0, 0.2)
		await _frames(6)
		_jump(1)
		await _frames(2)
		var during: Image = _picture("ghost_and_" + named)
		_check("%s shows under a ghost" % named, _apart(during, _second).x > 20, true)
		_fx.set_post_strength("ghosting", 0.0)
		await _frames(1)
		var alone: Color = _picture().get_pixel(160, 170)
		var square: Color = during.get_pixel(160, 170)
		_check("and the ghost over it", absf(square.r - alone.r) + absf(square.g - alone.g) + absf(square.b - alone.b) > 0.1, true)
		_fx.set_post_strength("ghosting", 1.0)
		if slide != null:
			slide.kill()
		_scene.position.x = 0.0
		await _frames(240)
		_check("and nothing is left after %s" % named, _apart(_second, _picture()), Vector2i.ZERO)
	_fx.add_post_effect("double vision", "", 1.0)
	_fx.set_post_dial("double vision", "drift_speed", 0.0)
	_jump(0)
	await _frames(120)
	_jump(1)
	await _frames(1)
	var both: Image = _picture("ghost_and_double_vision")
	_check("double vision and a ghost are both seen", [_near(_left(both), 0.51, 0.03), _near(both.get_pixel(430, 170).r, 0.3, 0.05)], [true, true])


## A PAUSE, SLOW MOTION AND A FULL STOP leave a ghost its real seconds.
func _ghost_keeps_real_time() -> void:
	await _open_ghost()
	_jump(1)
	await _frames(2)
	paused = true
	await _frames(30)
	var after_half_a_second: float = _left(_picture())
	await _frames(120)
	_check("a ghost fades away in a pause", [after_half_a_second < 0.05, _apart(_second, _picture())], [true, Vector2i.ZERO])
	paused = false
	await _open_ghost()
	Engine.time_scale = 0.1
	await _frames(2)
	var steps: Array = await _fade_of(0.7)
	_say_fade("at a tenth of the speed", steps)
	_check("slow motion does not stretch it", _near(steps[3][0], 0.07) and float(steps[3][1]) < 0.45, true)
	Engine.time_scale = 1.0
	await _open_ghost()
	_jump(1)
	await _frames(2)
	Engine.time_scale = 0.0
	var started: int = Time.get_ticks_msec()
	var marks: Array = []
	while Time.get_ticks_msec() - started < 4000:
		await _frames(1)
		var share: float = snappedf(_left(_picture()), 0.01)
		if marks.is_empty() or absf(float(marks[-1][0]) - share) > 0.015:
			marks.append([share, (Time.get_ticks_msec() - started) / 1000.0])
	_say_fade("in a full stop, on the real clock", marks)
	_check("a full stop lets it finish", _apart(_second, _picture()), Vector2i.ZERO)
	Engine.time_scale = 1.0


## A CHANGE OF SCENE OR OF SIZE starts from a clean picture, and every way to stretch a window keeps a still one still.
func _ghost_forgets() -> void:
	await _open_ghost()
	_fx.reparent(root)
	await _frames(30)
	var next: Node2D = Node2D.new()
	_rect(next, Rect2(0, 0, 640, 360), Color(0.2, 0.5, 0.3)).owner = next
	var packed: PackedScene = PackedScene.new()
	packed.pack(next)
	next.free()
	change_scene_to_packed(packed)
	_scene = null
	var pictures: Array[Image] = []
	for frame: int in range(120):
		await _frames(1)
		pictures.append(_picture())
	var worst: int = 0
	for frame: int in range(12):
		worst = maxi(worst, _apart(pictures[frame], pictures[-1]).x)
	_check("the next scene is clean from its first frame under a layer that stays", worst, 0)
	_fx.free()
	current_scene.free()
	await _open_ghost()
	_jump(1)
	await _frames(1)
	root.size = Vector2i(900, 500)
	var flash: bool = false
	for frame: int in range(6):
		await _frames(1)
		flash = flash or _picture().get_pixel(20, 20).get_luminance() < 0.05
	_check("a resize does not flash", flash, false)
	await _frames(120)
	var resized: Image = _picture()
	_fx.set_post_strength("ghosting", 0.0)
	await _frames(2)
	_check("and settles to the plain picture", _apart(resized, _picture()), Vector2i.ZERO)
	for way: Array in [[Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, 1.0], [Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, 1.5], [Window.CONTENT_SCALE_MODE_VIEWPORT, 1.0]]:
		for size: Vector2i in [Vector2i(960, 540), Vector2i(800, 600)]:
			root.content_scale_mode = way[0]
			root.content_scale_size = SIZE
			root.content_scale_factor = way[1]
			root.size = size
			_fx.set_post_strength("ghosting", 0.0)
			await _frames(4)
			var plain: Image = _picture()
			_fx.set_post_strength("ghosting", 1.0)
			await _frames(40)
			_check("stretch mode %d by %.1f in %s is still" % [way[0], way[1], size], _apart(plain, _picture()), Vector2i.ZERO)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	root.content_scale_size = Vector2i.ZERO
	root.size = SIZE
	await _frames(4)


## THE PLAYER'S TWO SETTINGS, changed in the middle of a held ghost.
func _ghost_settings() -> void:
	Engine.set_meta(&"no_flashing", true)
	await _open_ghost()
	var steps: Array = await _fade_of(0.5)
	_say_fade("no flashing", steps)
	_check("no flashing leaves a faint ghost", _near(steps[0][0], 0.3 * 0.513), true)
	Engine.remove_meta(&"no_flashing")
	await _open_ghost()
	Engine.set_meta(&"effect_strength", 0.0)
	_jump(1)
	await _frames(1)
	_check("effect strength 0 ends it at once", _apart(_second, _picture()), Vector2i.ZERO)
	_check("and keeps no picture", _fx._ghost.kept.size, Vector2i(2, 2))
	Engine.set_meta(&"effect_strength", 1.0)
	await _frames(30)
	steps = await _fade_of(0.1)
	_jump(0)
	await _frames(60)
	steps = await _fade_of(0.3)
	_check("and it is back when that is turned up again", _near(steps[0][0], 0.51), true)
	Engine.remove_meta(&"effect_strength")
	await _open_ghost()
	root.use_hdr_2d = true
	await _frames(90)
	_jump(0)
	await _frames(120)
	var kept: Image = root.get_texture().get_image()
	_fx.set_post_strength("ghosting", 0.0)
	await _frames(2)
	_check("a still picture kept in 16 bits is untouched", root.get_texture().get_image().get_data() == kept.get_data(), true)
	root.use_hdr_2d = false
	await _frames(2)


## BOXES LEFT ALONE: one that changes, one that moves by a tween, one on a scaled layer over the effects, and a ninth.
func _kept_sharp() -> void:
	await _open_scene()
	var under: CanvasLayer = CanvasLayer.new()
	_scene.add_child(under)
	var over: CanvasLayer = CanvasLayer.new()
	over.layer = 101
	over.scale = Vector2(1.5, 1.5)
	over.offset = Vector2(20, 10)
	_scene.add_child(over)
	var bar: ColorRect = _rect(under, Rect2(20, 20, 120, 20), Color.RED)
	var score: ColorRect = _rect(over, Rect2(260, 20, 80, 20), Color.RED)
	var loose: ColorRect = _rect(under, Rect2(20, 60, 120, 20), Color.RED)
	_fx.keep_sharp(bar)
	_fx.keep_sharp(score)
	_fx.add_post_effect("ghosting", "", 1.0)
	await _frames(40)
	for box: ColorRect in [bar, score, loose]:
		box.color = Color.BLUE
	await _frames(1)
	var seen: Image = _picture("keep_sharp")
	_check("a kept box changes at once, over and under the effects", [seen.get_pixel(60, 30), seen.get_pixel(470, 55)], [Color.BLUE, Color.BLUE])
	_check("and one that is not kept ghosts", _near(seen.get_pixel(60, 70).r, 0.51), true)
	await _frames(120)
	var plain: Color = _picture().get_pixel(20, 100)
	_scene.create_tween().tween_property(bar, "position:x", 460.0, 0.5)
	var smeared: int = 0
	for frame: int in range(40):
		await _frames(1)
		seen = _picture("keep_sharp_moving" if frame == 15 else "")
		for x: int in range(2, 638):
			var inside: bool = x > bar.position.x and x < bar.position.x + 119.0
			var here: Color = seen.get_pixel(x, 30)
			var is_edge: bool = absf(x - bar.position.x) < 2.0 or absf(x - bar.position.x - 120.0) < 2.0
			if not is_edge and here != (Color.BLUE if inside else plain):
				smeared += 1
	_check("a kept box that moves is whole and leaves no trail", smeared, 0)
	_fx.keep_sharp(bar, false)
	await _frames(10)
	bar.color = Color.RED
	await _frames(1)
	_check("let go of, it ghosts again", _near(_picture().get_pixel(520, 30).b, 0.51), true)
	bar.free()
	score.free()
	var many: Array[ColorRect] = []
	for at: int in range(9):
		many.append(_rect(under, Rect2(10 + at * 70, 200, 40, 20), Color.RED))
		_fx.keep_sharp(many[at])
	await _frames(90)
	for box: ColorRect in many:
		box.color = Color.BLUE
	await _frames(1)
	seen = _picture()
	var sharp: Array = []
	for at: int in range(9):
		sharp.append(seen.get_pixel(30 + at * 70, 210) == Color.BLUE)
	_check("eight are kept and the ninth ghosts", sharp, [true, true, true, true, true, true, true, true, false])


## THE SAME FADE over a 3D scene, and for a game drawn inside a viewport of its own.
func _ghost_in_3d_and_inside_a_viewport() -> void:
	for inside: bool in [false, true]:
		await _open_scene()
		_fx.free()
		var place: Node = _scene
		var view: Viewport = root
		if inside:
			view = SubViewport.new()
			(view as SubViewport).size = SIZE
			(view as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
			_scene.add_child(view)
			place = view
		else:
			for child: Node in _scene.get_children():
				(child as CanvasItem).hide()
		var camera: Camera3D = Camera3D.new()
		camera.position.z = 6.0
		place.add_child(camera)
		camera.make_current()
		var box: MeshInstance3D = MeshInstance3D.new()
		box.mesh = BoxMesh.new()
		var paint: StandardMaterial3D = StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Color(0.9, 0.9, 0.9)
		box.material_override = paint
		box.position.x = -2.0
		place.add_child(box)
		_fx = (load(LAYER) as PackedScene).instantiate()
		place.add_child(_fx)
		await _frames(4)
		var at: Vector2i = Vector2i(camera.unproject_position(box.position))
		var full: Image = view.get_texture().get_image()
		box.position.x = 2.0
		await _frames(3)
		var none: Image = view.get_texture().get_image()
		box.position.x = -2.0
		_fx.add_post_effect("ghosting", "", 1.0)
		await _frames(40)
		_check("a still 3D picture is untouched", view.get_texture().get_image().get_data() == full.get_data(), true)
		box.position.x = 2.0
		await _frames(1)
		var seen: Image = view.get_texture().get_image()
		_check("the ghost over 3D, in a viewport of its own: %s" % inside, _near(_left(seen, at, full, none), 0.51), true)
		await _frames(180)
		_check("and nothing left", view.get_texture().get_image().get_data() == none.get_data(), true)


## WITHOUT THE SOFTER COPIES of the screen every effect is the picture it is with them. A layer whose shader the project has
## put there itself keeps them all the time, so it is the one to compare with.
func _without_softer_copies() -> void:
	await _open_scene()
	var plain: Image = _picture()
	var ours: Shader = _fx._screen.shader
	var always_soft: Shader = Shader.new()
	always_soft.code = (load("res://eventsheet_addons/screen_fx/screen_fx.gdshader") as Shader).code
	_fx._screen.set_shader_parameter("shock_radius", 0.3)
	for held: Array in [["fade_amount", 0.5], ["shock_strength", 1.0], ["chromatic", 1.0], ["streak", 24.0], ["zoom_streak", 0.1],
			["invert", 1.0], ["dim", 0.5], ["blur", 3.0], ["blur", 0.2], ["blur_pulse", 2.0]]:
		_fx._set_dial(held[0], held[1])
		await _frames(3)
		var seen: Image = _picture("held_%s_%s" % held)
		_fx._screen.shader = always_soft
		await _frames(3)
		_check("%s %s shows" % held, _apart(plain, seen).x > 8, true)
		_check("%s %s is the picture it always was" % held, _apart(seen, _picture()), Vector2i.ZERO)
		_fx._screen.shader = ours
		_fx._draws_soft = true
		_fx.clear_screen_effects()
	# The dial turned with no row, while another effect shows the rectangle.
	_fx._set_dial("fade_amount", 0.3)
	await _frames(2)
	var sharp: Image = _picture()
	_fx.get_node("Screen").material.set_shader_parameter("blur", 3.0)
	await _frames(1)
	var blurred: Image = _picture("blur_set_by_a_script")
	_check("a blur set by a script shows in the same frame", _apart(sharp, blurred).x > 8, true)
	_fx._screen.shader = always_soft
	await _frames(2)
	_check("as soft as it always was", _apart(blurred, _picture()), Vector2i.ZERO)


## A COPY of a layer that has played and one saved while the game runs blur like the first. So does a layer with a material
## file of the project's own, when a script turns the dial of the file. The shader without the softer copies paints
## everything green here, so a frame it draws is told from the others.
func _a_copy_a_saved_one_and_an_own_material() -> void:
	await _open_scene()
	var sharp: Shader = _fx._sharp_shader
	var said: String = sharp.code
	_fx.blur(3.0, 0.0)
	_fx._set_dial("fade_amount", 0.3)
	await _frames(2)
	var blurred: Image = _picture()
	sharp.code = said.insert(said.rfind("}"), "\tCOLOR = vec4(0.0, 1.0, 0.0, 1.0);\n")
	_fx.blur(0.0, 0.0)
	await _frames(2)
	_check("a fade is drawn without them", _picture().get_pixel(320, 180), Color.GREEN)
	var packed: PackedScene = PackedScene.new()
	packed.pack(_fx)
	var layers: Dictionary = {"a copy": _fx.duplicate(), "a saved one": packed.instantiate(), "one with a material file": (load(LAYER) as PackedScene).instantiate()}
	var own_file: ShaderMaterial = ShaderMaterial.new()
	own_file.shader = load("res://eventsheet_addons/screen_fx/screen_fx.gdshader")
	own_file.take_over_path("res://own_material_of_the_probe.tres")
	layers["one with a material file"].get_node("Screen").material = own_file
	_fx.free()
	for named: String in layers:
		_fx = layers[named]
		_scene.add_child(_fx)
		_fx._set_dial("fade_amount", 0.3)
		await _frames(2)
		if named == "one with a material file":
			own_file.set_shader_parameter("blur", 3.0)
		else:
			_check("%s fades without them" % named, _picture().get_pixel(320, 180), Color.GREEN)
			_fx.blur(3.0, 0.0)
		await _frames(1)
		_check("%s blurs" % named, _apart(blurred, _picture()), Vector2i.ZERO)
		_fx.free()
	sharp.code = said


## MADE READY UNSEEN: a see-through viewport drawn in the frame the layer loads in shows nothing of it.
func _made_ready_unseen() -> void:
	for once: bool in [true, false]:
		var view: SubViewport = SubViewport.new()
		view.size = Vector2i(64, 64)
		view.transparent_bg = true
		view.render_target_update_mode = SubViewport.UPDATE_ONCE if once else SubViewport.UPDATE_ALWAYS
		var layer: Node = (load(LAYER) as PackedScene).instantiate()
		view.add_child(layer)
		root.add_child(view)
		layer.add_post_effect("bloom", "", 0.0)
		await _frames(1)
		var seen: Image = view.get_texture().get_image()
		var marked: int = 0
		for x: int in 64:
			for y: int in 64:
				marked += int(seen.get_pixel(x, y) != Color(0, 0, 0, 0))
		_check("a layer leaves a see-through viewport empty (once %s)" % once, marked, 0)
		view.free()


## THE FIRST BLUR and the first of every other effect of the layer. Asked before anything else has drawn with them: Godot
## counts what it builds for the graphics card, in every renderer but Compatibility.
func _first_effects() -> void:
	await _open_scene()
	await _frames(30)
	var before: int = _built()
	_fx.chromatic_pulse(1.0, 0.1)
	await _frames(3)
	_check("the first effect builds nothing", _built() - before, 0)
	_fx.pulse_blur(2.0, 0.1)
	await _frames(3)
	_check("and the first blur neither", _built() - before, 0)


func _built() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS) \
			+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)


func _check(label: String, actual: Variant, expected: Variant) -> void:
	_checks += 1
	if actual != expected:
		_fails += 1
		print("%s failed: %s - expected %s, got %s" % [RESULT_PREFIX, label, expected, actual])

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


func _initialize() -> void:
	_run()


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("pictures="):
			_folder = argument.trim_prefix("pictures=")
	await process_frame
	root.size = SIZE
	print("%s renderer %s" % [RESULT_PREFIX, RenderingServer.get_current_rendering_method()])
	await _two_effects()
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


func _check(label: String, actual: Variant, expected: Variant) -> void:
	_checks += 1
	if actual != expected:
		_fails += 1
		print("%s failed: %s - expected %s, got %s" % [RESULT_PREFIX, label, expected, actual])

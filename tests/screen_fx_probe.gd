# Godot EventSheets - the pulsed screen effects on a running scene tree, which the suite does not have.
#
# screen_fx_dials_test starts this file in a process of its own: an effect started from every stage of a frame, a
# camera moved by physics on a faster screen, both ways the project can stretch its window, a scene changed in the
# middle of an effect, a Juice Player or a moment stopped in the middle of one, a look saved in the middle of one, the
# pulses of Post Kit's stack on the camera, and the Inspector's preview of a list ended by each of its buttons. It is
# started with --fixed-fps 144, so a slow machine sees the same frames in the same order.
extends SceneTree

const RESULT_PREFIX: String = "screen_fx_probe"
const LAYER: String = "res://eventsheet_addons/screen_fx/screen_fx.tscn"
const PLAYER: String = "res://eventsheet_addons/juice/juice_player.gd"
const STRIP: String = "res://addons/eventsheet/editor/inspector/feedback_player_strip.gd"
const WORDS: PackedStringArray = ["blur", "directional blur", "motion blur", "radial blur", "invert"]

var _checks: int = 0
var _fails: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.size = Vector2i(1280, 720)
	for stage: String in ["process", "physics", "tween"]:
		await _started_from(stage)
	await _camera_moved_by_physics()
	await _stretched()
	await _scene_changed()
	await _layer_that_stays()
	await _two_layers()
	await _ghost_at_rest()
	await _player_stopped()
	await _dizzy_pulses()
	await _pulses_give_back()
	await _rows_during_a_pulse()
	await _own_pulses_end()
	await _moments_end()
	await _look_saved_on_the_way()
	await _camera_pulses()
	await _preview_ended()
	await _softer_copies_only_for_a_blur()
	await _which_screen_fx()
	await _held_on_its_own_layer()
	await _kept_under_pulses()
	await _kept_under_cards()
	await _kept_without_flashing()
	await _kept_motion_blur()
	await _kept_before_ready()
	await _kept_in_a_new_layer()
	await _kept_in_copies()
	await _kept_motion_blur_stands_still()
	await _kept_motion_blur_loses_its_camera()
	print("%s checks=%d fails=%d" % [RESULT_PREFIX, _checks, _fails])
	quit(0)


## A scene of a camera, a node and a layer, saved so that it can be loaded again.
func _open_scene() -> Node:
	var scene: Node2D = Node2D.new()
	var parts: Array[Node] = [Camera2D.new(), Node2D.new(), (load(LAYER) as PackedScene).instantiate()]
	for named: int in range(3):
		parts[named].name = ["Camera", "Target", "Fx"][named]
		scene.add_child(parts[named])
		parts[named].owner = scene
	var packed: PackedScene = PackedScene.new()
	packed.pack(scene)
	scene.free()
	change_scene_to_packed(packed)
	await _frames(3)
	return current_scene


func _frames(count: int) -> void:
	for frame: int in range(count):
		await process_frame


## The numbers of the dials that are not at rest.
func _turned(layer: Node) -> String:
	var turned: PackedStringArray = PackedStringArray()
	for dial: String in layer.AT_REST:
		if absf(float(layer._screen.get_shader_parameter(dial)) - float(layer.AT_REST[dial])) > 0.0001:
			turned.append(dial)
	return ",".join(turned)


func _started_from(stage: String) -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	var start: Callable = func() -> void:
		layer.pulse_motion_blur(1.0, 300.0, 0.4)
		layer.pulse_radial_blur(0.2, scene.get_node("Target"), 0.4)
	match stage:
		"process":
			await process_frame
			start.call()
		"physics":
			await physics_frame
			start.call()
		"tween":
			scene.create_tween().tween_callback(start)
			await _frames(2)
	var centre: Vector2 = layer._screen.get_shader_parameter("zoom_centre")
	for frame: int in range(12):
		await process_frame
		(scene.get_node("Camera") as Node2D).position.x += 10.0
		(scene.get_node("Target") as Node2D).position.x += 30.0
	await process_frame
	var moved: Vector2 = layer._screen.get_shader_parameter("motion_move")
	_check("motion blur started from %s smears the camera's move" % stage, snappedf(moved.x, 0.1), -10.0)
	_check("radial blur started from %s follows its node" % stage,
		(layer._screen.get_shader_parameter("zoom_centre") as Vector2).x > centre.x + 0.05, true)
	await _frames(70)
	_check("and nothing runs once it is over", [_turned(layer), layer._rect.visible, layer.is_processing()], ["", false, false])


func _camera_moved_by_physics() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	var camera: Camera2D = scene.get_node("Camera")
	camera.zoom = Vector2(1.5, 1.5)
	camera.ignore_rotation = false
	camera.rotation = 0.4
	camera.position = Vector2(8000.0, 3000.0)
	var step: Callable = func() -> void: camera.position.x += 10.0
	physics_frame.connect(step)
	await _frames(5)
	layer.pulse_motion_blur(1.0, 300.0, 1.0)
	await _frames(8)
	var sharp: int = 0
	for frame: int in range(60):
		await process_frame
		if (layer._screen.get_shader_parameter("motion_move") as Vector2).length() < 1.0:
			sharp += 1
	physics_frame.disconnect(step)
	_check("frames with no smear on a screen faster than physics", sharp, 0)
	await _frames(20)
	_check("a camera that has stopped smears nothing", (layer._screen.get_shader_parameter("motion_move") as Vector2).length() < 0.05, true)


func _stretched() -> void:
	for row: Array in [[Window.CONTENT_SCALE_MODE_DISABLED, 20.0], [Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, 40.0], [Window.CONTENT_SCALE_MODE_VIEWPORT, 20.0]]:
		root.content_scale_mode = row[0]
		root.content_scale_size = Vector2i(640, 360) if row[0] != Window.CONTENT_SCALE_MODE_DISABLED else Vector2i.ZERO
		var scene: Node = await _open_scene()
		var layer: Node = scene.get_node("Fx")
		layer.pulse_motion_blur(1.0, 300.0, 1.0)
		for frame: int in range(6):
			await process_frame
			(scene.get_node("Camera") as Node2D).position.x += 20.0
		await process_frame
		_check("a move of 20 in stretch mode %d, in the pixels of the picture" % row[0],
			snappedf((layer._screen.get_shader_parameter("motion_move") as Vector2).length(), 0.1), row[1])
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO


func _scene_changed() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	layer.blur(3.0, 0.0)
	layer.fade_to(Color.BLACK, 0.0)
	for named: String in ["pulse_blur", "pulse_invert"]:
		layer.call(named, 1.0, 1.0)
	layer.pulse_motion_blur(1.0, 24.0, 1.0)
	await _frames(12)
	_check("the scene leaves in the middle of them", _turned(layer), "blur,fade_amount,blur_pulse,motion_amount,invert")
	change_scene_to_packed(_packed_again(scene))
	await _frames(3)
	var next: Node = current_scene.get_node("Fx")
	_check("the next scene has a layer of its own", [next != layer, _turned(next), next._rect.visible], [true, "", false])
	next.pulse_radial_blur(0.1, null, 0.1)
	await _frames(4)
	_check("which plays only what it is asked", _turned(next), "zoom_streak")
	await _frames(30)
	_check("and hides again", [_turned(next), next._rect.visible], ["", false])


## The same scene as a new file would load it: its layer comes from the pack's scene, which hands every layer the same material.
func _packed_again(scene: Node) -> PackedScene:
	var packed: PackedScene = PackedScene.new()
	packed.pack(scene)
	return packed


## A layer outside the scene, holding a fade over the change of scene, keeps it when the next scene has a layer of its own.
func _layer_that_stays() -> void:
	await _open_scene()
	var kept: Node = (load(LAYER) as PackedScene).instantiate()
	root.add_child(kept)
	kept.fade_to(Color.BLACK, 0.0)
	await _open_scene()
	_check("a fade held outside the scene stays held", [_turned(kept), kept._rect.visible], ["fade_amount", true])
	kept.clear_screen_effects()
	kept.free()


## Two layers in one scene: what one plays never shows on the other.
func _two_layers() -> void:
	var scene: Node = await _open_scene()
	var first: Node = scene.get_node("Fx")
	var second: Node = (load(LAYER) as PackedScene).instantiate()
	scene.add_child(second)
	first.blur(2.0, 0.0)
	second.pulse_invert(1.0, 0.5)
	await _frames(3)
	_check("each layer plays its own", [_turned(first), _turned(second)], ["blur", "invert"])
	first.clear_screen_effects()
	_check("and clearing one leaves the other", [first._rect.visible, second._rect.visible, _turned(second)], [false, true, "invert"])


## A ghost holds a picture only while it shows, stops with the effect-strength setting, and Keep Sharp follows its boxes.
func _ghost_at_rest() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	var holds: Callable = func() -> Array:
		return [layer._ghost.kept.size, layer._ghost.kept.render_target_update_mode != SubViewport.UPDATE_DISABLED or layer._ghost.worn != null, layer._ghost.is_processing()]
	const NOTHING: Array = [Vector2i(2, 2), false, false]
	layer.add_post_effect("ghosting", "", 0.0)
	await _frames(3)
	_check("ghosting at 0 holds nothing", holds.call(), NOTHING)
	layer.set_post_strength("ghosting", 1.0)
	await _frames(3)
	_check("and at 1 it holds the whole picture", holds.call(), [Vector2i(root.size), true, true])
	var bar: Control = Control.new()
	bar.size = Vector2(128.0, 72.0)
	scene.add_child(bar)
	layer.keep_sharp(bar)
	bar.position = Vector2(1.0, 1.0)
	var box: Vector4 = layer._boxes_to_leave()[0]
	_check("a kept box is where it is on the screen", [snappedf(box.x, 0.01), snappedf(box.y, 0.01), snappedf(box.z, 0.01), snappedf(box.w, 0.01)], [0.5, 0.5, 0.6, 0.6])
	bar.free()
	_check("and one that is gone takes no place", layer._boxes_to_leave().size(), 0)
	Engine.set_meta(&"effect_strength", 0.0)
	await _frames(2)
	_check("effect strength 0 holds nothing", [holds.call()[0], not layer._stack[0].rect.visible], [Vector2i(2, 2), true])
	Engine.remove_meta(&"effect_strength")
	await _frames(2)
	_check("and it is back when that is turned up", holds.call()[0], Vector2i(root.size))
	layer.remove_post_effect("ghosting")
	await _frames(2)
	_check("removed, it holds nothing", holds.call(), NOTHING)
	layer.pulse_post_effect("ghosting", 1.0, 0.1)
	await _frames(40)
	_check("nor after a pulse of it", [holds.call(), layer._stack.size()], [NOTHING, 0])


func _a_player(scene: Node) -> Node:
	var player: Node = (load(PLAYER) as GDScript).new()
	scene.get_node("Target").add_child(player)
	var cards: Array[Dictionary] = []
	for word: String in WORDS:
		cards.append({"verb": "pulse", "effect": word, "amount": 0.5, "seconds": 3.0})
	player.set("steps", cards)
	return player


func _player_stopped() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	const ALL: String = "blur_pulse,streak,motion_amount,zoom_streak,invert"
	for ending: String in ["stop", "restore", "revert", "free"]:
		var player: Node = _a_player(scene)
		player.play(1.0)
		await _frames(12)
		_check("all five play before %s" % ending, _turned(layer), ALL)
		player.call(ending)
		_check("and rest at once after it", [_turned(layer), layer._rect.visible], ["", false])
		if is_instance_valid(player):
			player.free()
	Engine.set_meta(&"no_flashing", true)
	var gentle: Node = _a_player(scene)
	gentle.play(1.0)
	await _frames(12)
	gentle.stop()
	_check("the slow dim ends too", _turned(layer), "")
	Engine.remove_meta(&"no_flashing")
	var other: Node = _a_player(scene)
	gentle.play(1.0)
	await _frames(6)
	other.play(1.0)
	await _frames(6)
	gentle.stop()
	_check("another player's effects play on", _turned(layer), ALL)
	layer.blur(2.0, 0.0)
	other.stop()
	_check("a held Blur is not the player's to end", _turned(layer), "blur")


## What Ghosting and Double vision show now: the strength and the own dials of each entry on the stack, by its word.
func _dizzy(layer: Node) -> Dictionary:
	var shown: Dictionary = {}
	for entry: Object in layer._stack:
		var worn: ShaderMaterial = entry.rect.material
		shown[entry.called] = [entry.strength, entry.params.duplicate(), worn.get_shader_parameter("linger"), worn.get_shader_parameter("apart")]
	return shown


func _dizzy_player(scene: Node, seconds: float) -> Node:
	var player: Node = (load(PLAYER) as GDScript).new()
	scene.get_node("Target").add_child(player)
	var cards: Array[Dictionary] = [
		{"verb": "pulse", "effect": "ghosting", "amount": 0.6, "linger": 1.2, "echo_gap": 0.1, "seconds": seconds},
		{"verb": "pulse", "effect": "double vision", "amount": 0.6, "apart": 6.0, "seconds": seconds}]
	player.set("steps", cards)
	return player


## A Pulse card of Ghosting or Double vision, with and without a Juice node beside the player, and over a game that has both on already.
func _dizzy_pulses() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	for juice: bool in [false, true]:
		if juice:
			scene.get_node("Target").add_child((load("res://eventsheet_addons/juice/juice_behavior.gd") as GDScript).new())
			await _frames(2)
		for ending: String in ["stop", "restore", "revert", "free"]:
			var player: Node = _dizzy_player(scene, 3.0)
			player.play(1.0)
			await _frames(12)
			var shown: Dictionary = _dizzy(layer)
			_check("both play with the card's own settings before %s" % ending, [shown.keys(), shown["ghosting"][2], shown["double vision"][3]],
				[["ghosting", "double vision"], 1.2, 6.0])
			player.call(ending)
			_check("and are gone at once after it", _dizzy(layer), {})
			if is_instance_valid(player):
				player.free()
	var first: Node = _dizzy_player(scene, 0.3)
	var other: Node = _dizzy_player(scene, 0.3)
	first.play(1.0)
	await _frames(10)
	other.play(1.0)
	await _frames(6)
	first.stop()
	_check("another player's effects play on", _dizzy(layer).keys(), ["ghosting", "double vision"])
	await _frames(60)
	_check("two pulses, one over the other, leave nothing", _dizzy(layer), {})
	layer.add_post_effect("ghosting", "", 0.25)
	layer.set_post_dial("ghosting", "linger", 0.7)
	layer.add_post_effect("double vision", "", 0.25)
	var before: Dictionary = _dizzy(layer)
	first.play(1.0)
	await _frames(10)
	other.play(1.0)
	await _frames(100)
	_check("a game that had both on has its own strength and dials back", str(_dizzy(layer)), str(before))
	first.play(1.0)
	await _frames(10)
	first.stop()
	_check("also when it is stopped", str(_dizzy(layer)), str(before))
	first.play(1.0)
	await _frames(10)
	layer.set_post_strength("ghosting", 0.5)
	_check("a row that sets the strength ends the pulse", [_dizzy(layer)["ghosting"][0], _dizzy(layer)["ghosting"][2]], [0.5, 0.7])
	first.stop()
	_check("and Stop leaves the row's strength", _dizzy(layer)["ghosting"][0], 0.5)
	layer.clear_look()
	first.play(1.0)
	await _frames(10)
	scene.remove_child(layer)
	scene.add_child(layer)
	_check("a layer that leaves and comes back has neither", _dizzy(layer), {})
	var moments: Node = scene.get_node("Target").get_child(0)
	moments.moment_step("pulse", 0.6, "ghosting", 0.0, 1.0)
	await _frames(10)
	_check("a moment's pulse step plays it", _dizzy(layer).keys(), ["ghosting"])
	layer.clear_look()


## One entry as the rows see it: its strength, its own dials and whether it is on. Nothing for one that is not there.
func _entry(layer: Node, called: String) -> Array:
	var at: int = layer._find(called)
	return [] if at < 0 else [snappedf(layer._stack[at].strength, 0.001), layer._stack[at].params.duplicate(), layer._stack[at].enabled]


## What is there after a pulse is what was there before it, also when something was moving the strength as it started.
func _pulses_give_back() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	for word: String in ["vignette", "ghosting"]:
		for before: Array in [[], [0.25, {"linger": 0.7}, true]]:
			var what: String = "%s that was %s" % [word, "not there" if before.is_empty() else "on"]
			var set_up: Callable = func() -> void:
				layer.clear_look()
				if not before.is_empty():
					layer.add_post_effect(word, "", 0.25)
					layer.set_post_dial(word, "linger", 0.7)
				layer.pulse_post_effect(word, 0.6, 0.3)
			set_up.call()
			for again: int in range(3):
				await _frames(20)
				layer.pulse_post_effect(word, 0.6, 0.3)
			await _frames(60)
			_check("pulses over pulses of a %s" % what, _entry(layer, word), before)
			set_up.call()
			await _frames(20)
			layer.pulse_post_effect(word, 0.4, 0.0)
			await _frames(60)
			_check("a pulse of no time stays, over one of a %s" % what, _entry(layer, word), [0.4, {} if before.is_empty() else before[1], true])
		layer.clear_look()
		layer.add_post_effect(word, "", 0.0)
		layer.fade_post_strength(word, 1.0, 0.5)
		await _frames(20)
		layer.pulse_post_effect(word, 0.6, 0.2)
		await _frames(100)
		_check("a pulse over a fade of %s ends where the fade was going" % word, _entry(layer, word), [1.0, {}, true])
		layer.blend_to_look(load("res://eventsheet_addons/screen_fx/clean.tres") as Resource, 0.5)
		await _frames(20)
		layer.pulse_post_effect(word, 0.6, 0.2)
		await _frames(100)
		_check("and over a look that is leaving with %s, it is gone" % word, _entry(layer, word), [])


## A row that sets something during a pulse has the last word on it, and the pulse gives everything else back.
func _rows_during_a_pulse() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	scene.get_node("Target").add_child((load("res://eventsheet_addons/juice/juice_behavior.gd") as GDScript).new())
	for word: String in ["vignette", "ghosting"]:
		var player: Node = _pulse_player(scene, word, 0.3)
		var look: Resource = (load("res://eventsheet_addons/screen_look_resource/screen_look_resource.gd") as GDScript).new()
		var rows: Array[Dictionary] = [{"called": word, "effect": word, "strength": 0.8, "params": {"linger": 1.0}}]
		look.set("rows", rows)
		var clean: Resource = load("res://eventsheet_addons/screen_fx/clean.tres")
		# Each row, then what is left when the effect was not there before, and when it was on at 0.25 with a linger of 0.7.
		var cases: Array = [
			["no row", func() -> void: pass, [], [0.25, {"linger": 0.7}, true]],
			["Set Post Dial", func() -> void: layer.set_post_dial(word, "linger", 1.5), [], [0.25, {"linger": 1.5}, true]],
			["Set Post Dial of another dial", func() -> void: layer.set_post_dial(word, "softness", 0.2), [], [0.25, {"linger": 0.7, "softness": 0.2}, true]],
			["Set Post Strength", func() -> void: layer.set_post_strength(word, 0.5), [0.5, {}, true], [0.5, {"linger": 0.7}, true]],
			["Add Post Effect", func() -> void: layer.add_post_effect(word, "", 0.5), [0.5, {}, true], [0.5, {"linger": 0.7}, true]],
			["Fade Post Strength", func() -> void: layer.fade_post_strength(word, 0.9, 0.1), [0.9, {}, true], [0.9, {"linger": 0.7}, true]],
			["Fade Post Strength and back", func() -> void: layer.fade_post_strength(word, 0.9, 0.1, 0.1), [], [0.25, {"linger": 0.7}, true]],
			["Hold Post Effect", func() -> void: layer.hold_post_effect(word, 0.9, 0.1), [0.9, {}, true], [0.9, {"linger": 0.7}, true]],
			["Disable Post Effect", func() -> void: layer.disable_post_effect(word), [], [0.25, {"linger": 0.7}, false]],
			["Disable and Enable", _off_and_on.bind(layer, word), [], [0.25, {"linger": 0.7}, true]],
			["Remove Post Effect", func() -> void: layer.remove_post_effect(word), [], []],
			["Move Post Effect Before", func() -> void: layer.move_post_effect_before(word, "scanlines"), [], [0.25, {"linger": 0.7}, true]],
			["Use Look", func() -> void: layer.use_look(look), [0.8, {"linger": 1.0}, true], [0.8, {"linger": 1.0}, true]],
			["Blend To Look", func() -> void: layer.blend_to_look(look, 0.1), [0.8, {"linger": 1.0}, true], [0.8, {"linger": 1.0}, true]],
			["Blend To a look without it", func() -> void: layer.blend_to_look(clean, 0.1), [], []],
			["Clear Look", func() -> void: layer.clear_look(), [], []],
		]
		for case: Array in cases:
			for on: bool in [false, true]:
				# A row's own pulse, a Pulse card left to play out, and one that is ended just after the row.
				for way: String in ["pulse", "card", "stop", "restore", "revert"]:
					layer.clear_look()
					layer.add_post_effect("scanlines", "", 0.1)
					if on:
						layer.add_post_effect(word, "", 0.25)
						layer.set_post_dial(word, "linger", 0.7)
					if way == "pulse":
						layer.pulse_post_effect(word, 0.6, 0.3)
					else:
						player.play(1.0)
					await _frames(15)
					(case[1] as Callable).call()
					if player.has_method(way):
						player.call(way)
					var after: Array = case[3] if on else case[2]
					var what: String = "%s during a %s of %s that was %s" % [case[0], {"pulse": "pulse", "card": "Pulse card"}.get(way, "Pulse card ended by %s" % way), word, "on" if on else "not there"]
					await _frames(45)
					_check(what, _entry(layer, word), after)
					if way == "card":
						for ending: String in ["stop", "restore", "revert"]:
							player.call(ending)
							_check("and %s long after %s" % [ending, what], _entry(layer, word), after)
	var ghosts: Node = _pulse_player(scene, "ghosting", 0.3)
	for on: bool in [false, true]:
		layer.clear_look()
		if on:
			layer.add_post_effect("ghosting", "", 0.25)
		ghosts.play(1.0)
		await _frames(10)
		layer.set_post_dial("ghosting", "linger", 1.5)
		ghosts.stop()
		_check("Stop gives back all but the dial a row has set", _entry(layer, "ghosting"), [0.25, {"linger": 1.5}, true] if on else [])
	for on: bool in [false, true]:
		layer.clear_look()
		if on:
			layer.add_post_effect("vignette", "", 0.25)
		layer.pulse_post_effect("vignette", 0.6, 0.3)
		for again: int in range(2):
			await _frames(10)
			layer.fade_post_strength("vignette", 0.9, 0.1, 0.1)
		await _frames(60)
		_check("a pulse and two fades there and back, one over the other", _entry(layer, "vignette"), [0.25, {}, true] if on else [])
	layer.clear_look()
	layer.pulse_post_effect("see as", 0.5, 0.2)
	await _frames(10)
	layer.see_as("tritanopia")
	await _frames(45)
	_check("See As stays after a pulse of the same entry", _entry(layer, "see as"), [1.0, {"vision": 3}, true])
	layer.clear_look()


func _off_and_on(layer: Node, word: String) -> void:
	layer.disable_post_effect(word)
	layer.enable_post_effect(word)


## A player with one Pulse card.
func _pulse_player(scene: Node, word: String, seconds: float, beside: String = "Target") -> Node:
	var player: Node = (load(PLAYER) as GDScript).new()
	scene.get_node(beside).add_child(player)
	var cards: Array[Dictionary] = [{"verb": "pulse", "effect": word, "amount": 0.6, "seconds": seconds}]
	player.set("steps", cards)
	return player


## A player ends the pulse of its own card and nothing else: not what a row did later, and not a pulse of somebody else's.
func _own_pulses_end() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	var alone: Node = _pulse_player(scene, "vignette", 0.3)
	layer.pulse_post_effect("vignette", 0.6, 1.0)
	alone.play(1.0)
	await _frames(10)
	alone.stop()
	_check("a card that plays nothing for want of a Juice node ends no pulse", layer.pulse_number("vignette") > 0, true)
	alone.post_effect_for("vignette", 0.6, 1.0)
	await _frames(10)
	alone.stop()
	_check("the pulse of the typed function is ended", _entry(layer, "vignette"), [])
	alone.free()
	scene.get_node("Target").add_child((load("res://eventsheet_addons/juice/juice_behavior.gd") as GDScript).new())
	for on: bool in [false, true]:
		var before: Array = [0.25, {}, true] if on else []
		for ending: String in ["stop", "restore", "revert", "free"]:
			var player: Node = _pulse_player(scene, "vignette", 0.3)
			var set_up: Callable = func() -> void:
				layer.clear_look()
				if on:
					layer.add_post_effect("vignette", "", 0.25)
				player.play(1.0)
			var what: String = "%s, over a vignette that was %s" % [ending, "on" if on else "not there"]
			if ending != "free":
				set_up.call()
				await _frames(60)
				layer.add_post_effect("vignette", "", 0.5)
				player.call(ending)
				_check("a row after the card is over keeps its strength through %s" % what, _entry(layer, "vignette"), [0.5, {}, true])
			set_up.call()
			await _frames(10)
			_check("the card plays before %s" % what, layer.pulse_number("vignette") > 0, true)
			player.call(ending)
			_check("all is as before at once after %s" % what, _entry(layer, "vignette"), before)
			if is_instance_valid(player):
				player.free()
	layer.clear_look()
	var first: Node = _pulse_player(scene, "vignette", 0.5)
	var other: Node = _pulse_player(scene, "vignette", 0.5)
	first.play(1.0)
	await _frames(10)
	other.play(1.0)
	await _frames(10)
	first.stop()
	_check("another player's vignette plays on", layer.pulse_number("vignette") > 0, true)
	other.stop()
	_check("until its own Stop", _entry(layer, "vignette"), [])
	var cards: Array[Dictionary] = [{"verb": "hold", "effect": "vignette", "amount": 0.8, "seconds": 0.2},
		{"verb": "pulse", "effect": "vignette", "amount": 1.0, "seconds": 0.5}]
	first.set("steps", cards)
	layer.add_post_effect("vignette", "", 0.25)
	for ending: Array in [["stop", 0.8], ["restore", 0.25]]:
		first.play(1.0)
		await _frames(10)
		first.call(ending[0])
		_check("a Hold card under a Pulse card, after %s" % ending[0], _entry(layer, "vignette"), [ending[1], {}, true])
	layer.clear_look()
	var target_3d: Node3D = Node3D.new()
	target_3d.name = "Target3D"
	scene.add_child(target_3d)
	target_3d.add_child((load("res://eventsheet_addons/juice_3d/juice_3d_behavior.gd") as GDScript).new())
	var in_3d: Node = _pulse_player(scene, "vignette", 0.5, "Target3D")
	in_3d.play(1.0)
	await _frames(10)
	_check("the card plays through the Juice node for 3D", layer.pulse_number("vignette") > 0, true)
	in_3d.stop()
	_check("and Stop ends it too", _entry(layer, "vignette"), [])


## A moment file with one Pulse step ends the way a Pulse card does: its own pulse and nothing else.
func _moments_end() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	var juice: Node = (load("res://eventsheet_addons/juice/juice_behavior.gd") as GDScript).new()
	scene.get_node("Target").add_child(juice)
	var endings: Dictionary = {"Restore": juice.moment_restore_values, "Skip": juice.moment_skip_to_end, "Revert": juice.moment_revert}
	var rows: Array = [
		["no row", func(_word: String) -> void: pass, [], [0.25, {"linger": 0.7}, true]],
		["Set Post Strength", func(word: String) -> void: layer.set_post_strength(word, 0.5), [0.5, {}, true], [0.5, {"linger": 0.7}, true]],
		["Set Post Dial", func(word: String) -> void: layer.set_post_dial(word, "linger", 1.5), [], [0.25, {"linger": 1.5}, true]],
		["Remove Post Effect", func(word: String) -> void: layer.remove_post_effect(word), [], []],
	]
	for word: String in ["vignette", "ghosting", "double vision"]:
		juice.define_moment("hit", _moment_of([{"verb": "pulse", "effect": word, "amount": 0.6, "seconds": 0.3}]))
		for row: Array in rows:
			for on: bool in [false, true]:
				for ending: String in endings:
					layer.clear_look()
					if on:
						layer.add_post_effect(word, "", 0.25)
						layer.set_post_dial(word, "linger", 0.7)
					juice.moment("hit", 1.0)
					await _frames(10)
					(row[1] as Callable).call(word)
					(endings[ending] as Callable).call("hit")
					var after: Array = row[3] if on else row[2]
					var what: String = "%s after %s during a moment's pulse of %s that was %s" % [ending, row[0], word, "on" if on else "not there"]
					if ending != "Revert":
						_check(what, _entry(layer, word), after)
					# A Revert lets the pulse fall, which is its way home, and has ended it when it is home itself.
					await _frames(45)
					_check("%s, and it stays so" % what, _entry(layer, word), after)
	for word: String in WORDS:
		juice.define_moment("hit", _moment_of([{"verb": "pulse", "effect": word, "amount": 1.0, "seconds": 0.6}]))
		for ending: String in ["Restore", "Skip"]:
			juice.moment("hit", 1.0)
			await _frames(10)
			_check("a moment's pulse of %s plays" % word, _turned(layer).is_empty(), false)
			(endings[ending] as Callable).call("hit")
			_check("%s ends a moment's pulse of %s" % [ending, word], _turned(layer), "")
	layer.clear_look()
	juice.define_moment("hit", _moment_of([{"verb": "pulse", "effect": "ghosting", "amount": 0.6}]))
	juice.moment("hit", 1.0)
	await _frames(30)
	_check("a pulse can outlast its moment", [juice.moment_is_playing("hit"), layer.pulse_number("ghosting") > 0], [false, true])
	juice.moment_restore_values("")
	_check("and Restore of every moment still ends it", _entry(layer, "ghosting"), [])
	juice.moment("hit", 1.0)
	await _frames(10)
	layer.pulse_post_effect("ghosting", 0.4, 0.5)
	juice.moment_restore_values("hit")
	_check("a row's own pulse since then plays on", layer.pulse_number("ghosting") > 0, true)
	layer.clear_look()
	layer.add_post_effect("vignette", "", 0.25)
	juice.define_moment("hit", _moment_of([{"verb": "hold", "effect": "vignette", "amount": 0.8, "seconds": 0.2},
		{"verb": "pulse", "effect": "vignette", "amount": 1.0, "seconds": 0.3}]))
	juice.moment("hit", 1.0)
	await _frames(10)
	juice.moment("hit", 1.0)
	await _frames(10)
	juice.moment_skip_to_end("hit")
	_check("a Hold step under a Pulse step lands on Skip", _entry(layer, "vignette"), [0.8, {}, true])
	juice.moment_restore_values("hit")
	_check("and goes back on Restore", _entry(layer, "vignette"), [0.25, {}, true])
	var target_3d: Node3D = Node3D.new()
	scene.add_child(target_3d)
	var in_3d: Node = (load("res://eventsheet_addons/juice/juice_behavior.gd") as GDScript).new()
	target_3d.add_child(in_3d)
	layer.clear_look()
	in_3d.define_moment("hit", _moment_of([{"verb": "pulse", "effect": "vignette", "amount": 0.6, "seconds": 0.3}]))
	in_3d.moment("hit", 1.0)
	await _frames(10)
	in_3d.moment_restore_values("hit")
	_check("a moment on a 3D node ends its pulse too", _entry(layer, "vignette"), [])
	# A Screen FX pack from before it could end a pulse: the strength from before the moment is written back, as it always was.
	scene.remove_child(layer)
	var older: Node = (load(LAYER) as PackedScene).instantiate()
	older.set_script(_older_screen_fx())
	scene.add_child(older)
	juice.define_moment("hit", _moment_of([{"verb": "pulse", "effect": "vignette", "amount": 0.6, "seconds": 0.3}]))
	for ending: String in ["Restore", "Skip"]:
		older.add_post_effect("vignette", "", 0.25)
		juice.moment("hit", 1.0)
		await _frames(10)
		(endings[ending] as Callable).call("hit")
		_check("%s with an older Screen FX pack" % ending, _entry(older, "vignette"), [0.25, {}, true])
	layer.free()


func _moment_of(steps: Array[Dictionary]) -> Resource:
	var made: Resource = (load("res://eventsheet_addons/moment_resource/moment_resource.gd") as GDScript).new()
	made.set("steps", steps)
	return made


## The layer's script without the function that ends a pulse.
func _older_screen_fx() -> GDScript:
	var lines: PackedStringArray = FileAccess.get_file_as_string("res://eventsheet_addons/screen_fx/screen_fx.gd").split("\n")
	for at: int in range(lines.size()):
		if lines[at].begins_with("class_name "):
			lines[at] = ""
		lines[at] = lines[at].replace("func end_pulse(", "func former_end(").replace("\tend_pulse(", "\tformer_end(")
	var made: GDScript = GDScript.new()
	made.source_code = "\n".join(lines)
	made.reload()
	return made


## A look saved while something is moving a strength holds what the screen comes to rest at.
func _look_saved_on_the_way() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	var arriving: Resource = (load("res://eventsheet_addons/screen_look_resource/screen_look_resource.gd") as GDScript).new()
	var arriving_rows: Array[Dictionary] = [_look_row("ghosting", 0.8, {"linger": 1.0})]
	arriving.set("rows", arriving_rows)
	var on: Dictionary = _look_row("vignette", 0.25, {"softness": 0.7})
	var ghost_pulse: Callable = func() -> void: layer.pulse_dizzy_effect("ghosting", 0.9, 0.5, {"linger": 2.0, "echo_gap": 0.2})
	# What is done, then the look it leaves to save, over scanlines at 0.1 and a vignette that is on at 0.25.
	var cases: Array = [
		["nothing", [], [on]],
		["a pulse of one that was on", [layer.pulse_post_effect.bind("vignette", 0.6, 0.5)], [on]],
		["a pulse of a borrowed one", [layer.pulse_post_effect.bind("bloom", 0.6, 0.5)], [on]],
		["a pulse of a borrowed one that a row then sets", [layer.pulse_post_effect.bind("bloom", 0.6, 0.5), layer.set_post_strength.bind("bloom", 0.4)],
			[on, _look_row("bloom", 0.4)]],
		["a pulse with dials of its own, borrowed", [ghost_pulse], [on]],
		["a pulse with dials of its own over one that was on", [layer.add_post_effect.bind("ghosting", "", 0.3), layer.set_post_dial.bind("ghosting", "linger", 0.7), ghost_pulse],
			[on, _look_row("ghosting", 0.3, {"linger": 0.7})]],
		["the same, and a row that sets one dial during it", [layer.add_post_effect.bind("ghosting", "", 0.3), ghost_pulse, layer.set_post_dial.bind("ghosting", "linger", 1.5)],
			[on, _look_row("ghosting", 0.3, {"linger": 1.5})]],
		["Fade Post Strength", [layer.fade_post_strength.bind("vignette", 0.9, 0.5)], [_look_row("vignette", 0.9, {"softness": 0.7})]],
		["Fade Post Strength and back", [layer.fade_post_strength.bind("vignette", 0.9, 0.2, 0.5)], [on]],
		["Hold Effect", [layer.hold_post_effect.bind("bloom", 0.8, 0.5)], [on, _look_row("bloom", 0.8)]],
		["Blend To Look", [layer.blend_to_look.bind(arriving, 0.5)], arriving_rows],
		["Grayscale", [layer.grayscale.bind(1.0, 1.0, 0.3)], [on]],
	]
	var path: String = "user://screen_fx_probe_%d.tres" % OS.get_process_id()
	for case: Array in cases:
		layer.clear_look()
		if case[0] != "Blend To Look":
			layer.add_post_effect("scanlines", "", 0.1)
		layer.add_post_effect("vignette", "", 0.25)
		layer.set_post_dial("vignette", "softness", 0.7)
		for act: Callable in case[1]:
			act.call()
			await _frames(10)
		var passing: Array = layer._stack.map(func(entry: Object) -> Array: return [entry.get("strength"), entry.get("params").duplicate()])
		layer.save_look(path, "Saved")
		_check("saving moves nothing on the screen, during %s" % case[0],
			layer._stack.map(func(entry: Object) -> Array: return [entry.get("strength"), entry.get("params").duplicate()]), passing)
		var wanted: Array = case[2].duplicate()
		if case[0] != "Blend To Look":
			wanted.push_front(_look_row("scanlines", 0.1))
		_check("a look saved during %s" % case[0], ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE).get("rows"), wanted)
	DirAccess.remove_absolute(path)
	layer.clear_look()


func _look_row(effect: String, strength: float, params: Dictionary = {}) -> Dictionary:
	return {"called": effect, "effect": effect, "strength": strength, "params": params}


## The camera's own post stack gives back what was there before the first pulse, and keeps what a row set meanwhile.
func _camera_pulses() -> void:
	var camera: Camera3D = Camera3D.new()
	root.add_child(camera)
	var kit: Node = (load("res://eventsheet_addons/post_kit/post_kit_behavior.gd") as GDScript).new()
	camera.add_child(kit)
	await _frames(2)
	var held: Callable = func() -> Array:
		var at: int = kit._find("vignette")
		return [] if at < 0 else [snappedf(kit._stack[at].strength, 0.001), kit._stack[at].enabled, kit.post_dial("vignette", "inner_edge")]
	var edge: float = (load("res://eventsheet_addons/post_kit/effects/post_vignette.gd") as GDScript).new().inner_edge
	var pulse: Callable = kit.pulse_post_effect.bind("vignette", 0.6, 0.3)
	# What is done one after the other, then what is left when the vignette was not there before, and when it was on at 0.25.
	var cases: Array = [
		["one pulse", [pulse], [], [0.25, true, edge]],
		["pulses over pulses", [pulse, pulse, pulse], [], [0.25, true, edge]],
		["a pulse of no time over a pulse", [pulse, kit.pulse_post_effect.bind("vignette", 0.4, 0.0)], [0.4, true, edge], [0.4, true, edge]],
		["Set Post Strength", [pulse, kit.set_post_strength.bind("vignette", 0.5)], [0.5, true, edge], [0.5, true, edge]],
		["Set Post Strength and a pulse", [pulse, kit.set_post_strength.bind("vignette", 0.5), pulse], [0.5, true, edge], [0.5, true, edge]],
		["Add Post Effect", [pulse, kit.add_post_effect.bind("vignette", "", 0.5)], [0.5, true, edge], [0.5, true, edge]],
		["Fade Post Strength", [pulse, kit.fade_post_strength.bind("vignette", 0.9, 0.1)], [0.9, true, edge], [0.9, true, edge]],
		["Fade Post Strength and a pulse", [pulse, kit.fade_post_strength.bind("vignette", 0.9, 0.5), pulse], [0.9, true, edge], [0.9, true, edge]],
		["Set Post Dial", [pulse, kit.set_post_dial.bind("vignette", "inner_edge", 0.2)], [], [0.25, true, 0.2]],
		["Disable Post Effect", [pulse, kit.disable_post_effect.bind("vignette")], [], [0.25, false, edge]],
		["Remove Post Effect", [pulse, kit.remove_post_effect.bind("vignette")], [], []],
		["Remove Post Effect and a pulse", [pulse, kit.remove_post_effect.bind("vignette"), pulse], [], []],
	]
	for case: Array in cases:
		for on: bool in [false, true]:
			kit.remove_post_effect("vignette")
			if on:
				kit.add_post_effect("vignette", "", 0.25)
			for act: Callable in case[1]:
				act.call()
				await _frames(15)
			await _frames(75)
			_check("on the camera, after %s, over a vignette that was %s" % [case[0], "on" if on else "not there"], held.call(), case[3] if on else case[2])
	camera.free()


## The buttons under a player's list. Whichever ends a preview, nothing moves afterwards and every value is as it was.
func _preview_ended() -> void:
	var scene: Node = await _open_scene()
	var target: Node2D = scene.get_node("Target")
	target.rotation = 0.25
	var blend: AnimationNodeBlendTree = AnimationNodeBlendTree.new()
	blend.add_node("Speed", AnimationNodeTimeScale.new())
	var tree: AnimationTree = AnimationTree.new()
	tree.name = "Tree"
	tree.tree_root = blend
	target.add_child(tree)
	const PARAMETER: String = "parameters/Speed/scale"
	tree.set(PARAMETER, 1.0)
	var player: Node = (load(PLAYER) as GDScript).new()
	target.add_child(player)
	var cards: Array[Dictionary] = [
		{"verb": "tween_property", "effect": "rotation", "amount": 2.0, "seconds": 1.0},
		{"verb": "animation_parameter", "node": NodePath("../Tree"), "parameter": PARAMETER, "to": 3.0, "seconds": 0.2, "back": false}]
	player.set("steps", cards)
	var strip: Control = (load(STRIP) as GDScript).new(player)
	root.add_child(strip)
	# It looks for the edited scene each frame, and there is no editor here to ask.
	strip.set_process(false)
	var values: Callable = func() -> Array: return [target.rotation, tree.get(PARAMETER)]
	var rest: Array = values.call()
	for ways: Array in [["stop"], ["play", "stop"], ["stop", "play", "stop"], ["stop", "skip"], ["skip"]]:
		strip.play()
		await _frames(50)
		var moved: Array = values.call()
		_check("the preview moves both values before %s" % ", ".join(ways), moved[0] != rest[0] and moved[1] != rest[1], true)
		for way: String in ways:
			strip.call(way)
		await _frames(50)
		_check("and all is as it was after it", values.call(), rest)
	strip.play()
	await _frames(200)
	_check("and after a pass played to its end", values.call(), rest)
	strip.free()


## THE SOFTER COPIES of the screen, which cost more than any effect, are asked for in the frames that blur and in no other,
## whoever turned the dial: a row, a script, an animation, or the scene the layer was saved in.
func _softer_copies_only_for_a_blur() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	var soft: Shader = load("res://eventsheet_addons/screen_fx/screen_fx.gdshader")
	var watched: Array[Node] = [layer]
	var wrong: Array[String] = []
	var seen: Dictionary = {}
	# Every frame of everything below: soft exactly when the dials it is drawn with say so. Without a window Godot draws
	# nothing, so what it says just before a frame is said here, when everything of the frame has moved.
	var watch: Callable = func() -> void:
		RenderingServer.frame_pre_draw.emit()
		for one: Node in watched:
			if is_instance_valid(one) and one._rect.is_visible_in_tree():
				var blurs: bool = maxf(one._dial_now("blur"), one._dial_now("blur_pulse")) > 0.0
				seen[blurs] = true
				if blurs != one._draws_soft or one._screen.shader != soft:
					wrong.append("%s at %s" % ["sharp" if blurs else "soft", _turned(one)])
	process_frame.connect(watch)
	_check("the shader without them is the same but for that", layer._sharp_shader.code, soft.code.replace("filter_linear_mipmap", "filter_linear"))
	layer.fade_to(Color.RED, 0.3)
	layer.pulse_blur(3.0, 0.1)
	await _frames(20)
	layer.blur(2.0, 0.1)
	await _frames(10)
	layer.fade_back(Color.RED, 0.2)
	await _frames(5)
	layer.pulse_blur(3.0, 0.2)
	await _frames(4)
	layer.pulse_blur(1.0, 0.1)
	layer.blur(0.0, 0.0)
	await _frames(20)
	layer.shockwave(Vector2.ZERO, 1.0)
	layer.blur(3.0, 0.2)
	await _frames(4)
	layer.clear_screen_effects()
	_check("a row that blurs, starts again, stops or is cleared", [wrong, seen.size()], [[], 2])
	# The dial turned with no row, the ways a script of a released project may.
	seen.clear()
	wrong.clear()
	var worn: ShaderMaterial = layer.get_node("Screen").material
	layer.shockwave(Vector2.ZERO, 1.0)
	await _frames(3)
	worn.set_shader_parameter("blur", 2.0)
	await _frames(3)
	worn.set_shader_parameter("blur", 0.0)
	await _frames(3)
	scene.create_tween().tween_property(worn, "shader_parameter/blur", 2.0, 0.05)
	await _frames(10)
	worn.set_shader_parameter("blur", 0.0)
	var player: AnimationPlayer = AnimationPlayer.new()
	var animation: Animation = Animation.new()
	animation.length = 0.1
	var track: int = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, "Fx/Screen:material:shader_parameter/blur")
	animation.track_insert_key(track, 0.0, 0.0)
	animation.track_insert_key(track, 0.05, 2.0)
	animation.track_insert_key(track, 0.1, 0.0)
	player.add_animation_library("", AnimationLibrary.new())
	player.get_animation_library("").add_animation("soften", animation)
	scene.add_child(player)
	player.play("soften")
	await _frames(12)
	_check("the dial turned by a script, a tween and an animation", [wrong, seen.size()], [[], 2])
	# Out of the tree and back, a second layer beside it, and one that blurs from the scene it was saved in.
	seen.clear()
	wrong.clear()
	layer.blur(2.0, 0.0)
	await _frames(2)
	scene.remove_child(layer)
	layer.blur(0.0, 0.0)
	layer.fade_back(Color.RED, 0.0)
	layer._set_dial("fade_amount", 0.5)
	scene.add_child(layer)
	await _frames(2)
	watched.append(_another_layer(scene))
	watched[1].pulse_blur(2.0, 0.1)
	await _frames(10)
	var saved: Node = (load(LAYER) as PackedScene).instantiate()
	saved.get_node("Screen").material = saved.get_node("Screen").material.duplicate()
	saved.get_node("Screen").material.set_shader_parameter("blur", 2.0)
	var packed: PackedScene = PackedScene.new()
	packed.pack(saved)
	saved.free()
	watched.append(packed.instantiate())
	scene.add_child(watched[2])
	watched[2].chromatic_pulse(1.0, 0.05)
	await _frames(10)
	_check("a layer that was away, two of them, and a blur saved with the scene", [wrong, seen.size()], [[], 2])
	_check("which shows with the first effect and stays, as it always has", [watched[2]._dial_now("blur"), watched[2]._rect.visible], [2.0, true])
	_check("the shader without them is made once", watched.map(func(one: Node) -> bool: return one._sharp_shader == layer._sharp_shader), [true, true, true])
	for one: Node in watched:
		one.clear_screen_effects()
	_check("nothing is asked in a frame without an effect", watched.map(func(one: Node) -> bool: return RenderingServer.frame_pre_draw.is_connected(one._fit_shader)), [false, false, false])
	# A copy of a layer that has played, one saved while the game runs and opened again, and one that is made ready again.
	seen.clear()
	wrong.clear()
	watched.assign([layer.duplicate()])
	scene.add_child(watched[0])
	packed = PackedScene.new()
	packed.pack(layer)
	watched.append(packed.instantiate())
	scene.add_child(watched[1])
	watched.append(layer)
	layer.blur(1.0, 0.0)
	await _frames(2)
	scene.remove_child(layer)
	layer.request_ready()
	scene.add_child(layer)
	for one: Node in watched:
		one.fade_to(Color.RED, 0.0)
		await _frames(2)
		one.blur(2.0, 0.0)
	await _frames(2)
	_check("a copy, a saved one and one ready again have the pack's shader", watched.map(func(one: Node) -> bool: return one._screen.shader == soft), [true, true, true])
	_check("and blur", [wrong, seen.size()], [[], 2])
	# A material file of the project's own is the one that is drawn, as it is.
	var own_file: ShaderMaterial = ShaderMaterial.new()
	own_file.shader = soft
	own_file.take_over_path("res://own_material_of_the_probe.tres")
	var with_file: Node = (load(LAYER) as PackedScene).instantiate()
	with_file.get_node("Screen").material = own_file
	scene.add_child(with_file)
	with_file.fade_to(Color.RED, 0.0)
	await _frames(2)
	_check("a material file of the project's own is left alone", [with_file._screen == own_file, with_file.get_node("Screen").material == own_file, with_file._draws_soft], [true, true, true])
	with_file.free()
	# A shader of the project's own keeps its place, also one that reads the softer copies all the time.
	var theirs: Shader = Shader.new()
	theirs.code = soft.code.replace("soft = max(blur, blur_pulse)", "soft = 3.0")
	layer._screen.shader = theirs
	watched.clear()
	layer.fade_to(Color.RED, 0.0)
	await _frames(2)
	layer.blur(1.0, 0.0)
	await _frames(2)
	_check("a shader of the project's own is left alone", layer._screen.shader == theirs, true)
	process_frame.disconnect(watch)


## WHICH SCREEN FX: a scene with two of them, and a player that has one chosen or none. Every kind of card goes to the same
## one, also the four the Juice node beside the player plays, and so does what puts them back.
func _which_screen_fx() -> void:
	const CARDS: Dictionary = {
		"blur": {"verb": "pulse", "effect": "blur", "amount": 2.0, "seconds": 3.0},
		"vignette": {"verb": "pulse", "effect": "vignette", "amount": 0.6, "seconds": 3.0},
		"shockwave": {"verb": "shockwave", "amount": 1.0},
		"chromatic": {"verb": "chromatic", "amount": 1.0, "seconds": 3.0},
		"hold": {"verb": "hold", "effect": "glitch", "amount": 0.8, "seconds": 0.1},
		"grayscale": {"verb": "grayscale", "amount": 1.0, "seconds": 3.0},
	}
	for kind: String in ["juice/juice_behavior.gd", "juice_3d/juice_3d_behavior.gd"]:
		var scene: Node = await _open_scene()
		var first: Node = scene.get_node("Fx")
		var second: Node = _another_layer(scene)
		# A ring goes on to its end whatever else happens, so a short one, and a wait between two cases.
		first.ring_seconds = 0.2
		second.ring_seconds = 0.2
		var host: Node = scene.get_node("Target")
		if kind.begins_with("juice_3d"):
			host = Node3D.new()
			scene.add_child(host)
		var juice: Node = (load("res://eventsheet_addons/" + kind) as GDScript).new()
		host.add_child(juice)
		var player: Node = (load(PLAYER) as GDScript).new()
		host.add_child(player)
		for card: String in CARDS:
			var list: Array[Dictionary] = [CARDS[card]]
			player.steps = list
			for chosen: Node in [null, second, first]:
				player.screen_fx = chosen
				player.play(1.0)
				await _frames(12)
				var on_second: bool = chosen == second
				_check("%s, %s, %s chosen" % [kind.get_file(), card, chosen], [_is_on(first), _is_on(second)], [not on_second, on_second])
				player.restore()
				# A ring and a kick run out by themselves, and Juice 3D leaves a Hold where it is.
				if card not in (["shockwave", "chromatic"] if juice.has_method("moment") else ["shockwave", "chromatic", "hold"]):
					_check("and %s is over after Restore" % card, [_is_on(first), _is_on(second)], [false, false])
				await _at_rest([first, second])
		# The Juice node has its own back after every card.
		_check("%s keeps what it had chosen itself" % kind.get_file(), juice.screen_fx, null)
		juice.screen_fx = second
		player.screen_fx = null
		var shock: Array[Dictionary] = [CARDS["shockwave"]]
		player.steps = shock
		player.play(1.0)
		await _frames(3)
		_check("a player with none chosen plays on the first one, whatever its Juice node has", [_is_on(first), _is_on(second), juice.screen_fx == second], [true, false, true])
		await _at_rest([first, second])
		if juice.has_method("moment"):
			juice.define_moment("ring", _moment_of([CARDS["shockwave"], CARDS["vignette"]]))
			juice.moment("ring", 1.0)
			await _frames(6)
			_check("a moment of the Juice node plays on the one it has", [_is_on(first), _is_on(second)], [false, true])
			await _at_rest([first, second])
		juice.screen_fx = null
		await _chosen_and_gone(scene, player, first, second)


## A chosen one that leaves the scene for a while, comes back, or is freed. And the copies of a player that has one.
func _chosen_and_gone(scene: Node, player: Node, first: Node, second: Node) -> void:
	var list: Array[Dictionary] = [{"verb": "shockwave", "amount": 1.0}, {"verb": "pulse", "effect": "blur", "amount": 2.0, "seconds": 3.0}]
	player.steps = list
	player.screen_fx = second
	var copy: Node = player.duplicate()
	player.get_parent().add_child(copy)
	_check("a copy has the same one", copy.screen_fx, second)
	copy.play(1.0)
	await _frames(3)
	_check("and plays on it", [_is_on(first), _is_on(second)], [false, true])
	copy.free()
	await _at_rest([first, second])
	# A list file plays on the one its player has, so one file serves two scenes.
	var file: Resource = (load("res://eventsheet_addons/moment_resource/juice_list.gd") as GDScript).new()
	file.steps = list
	for chosen: Node in [second, first]:
		player.moment_file = file
		player.screen_fx = chosen
		player.play(1.0)
		await _frames(3)
		_check("a list file on a player with %s" % chosen.name, [_is_on(first), _is_on(second)], [chosen == first, chosen == second])
		player.stop()
		await _at_rest([first, second])
	player.moment_file = null
	player.screen_fx = second
	scene.remove_child(second)
	player.play(1.0)
	await _frames(3)
	_check("while it is out of the scene nothing plays, on the other one neither", [_is_on(first), _is_on(second)], [false, false])
	player.stop()
	scene.add_child(second)
	player.play(1.0)
	await _frames(3)
	_check("back in the scene it plays again", [_is_on(first), _is_on(second)], [false, true])
	second.free()
	player.stop()
	player.play(1.0)
	await _frames(3)
	_check("freed is as if none was chosen", _is_on(first), true)
	player.restore()
	first.clear_screen_effects()
	# Saved with the scene, the way the Inspector writes it, and played again after loading.
	var kept: Node = (load(LAYER) as PackedScene).instantiate()
	kept.name = "Chosen"
	scene.add_child(kept)
	player.screen_fx = kept
	for node: Node in [kept, player.get_parent(), player]:
		node.name = {kept: "Chosen", player: "Player"}.get(node, "Host")
		node.owner = scene
	var again: Node = _packed_again(scene).instantiate()
	var loaded: Node = again.get_node("Host/Player")
	_check("a saved scene finds its own again", loaded.screen_fx, again.get_node("Chosen"))
	# An enemy scene that is spawned knows nothing of the level, until the row that spawns it says which.
	player.owner = player.get_parent()
	var spawned: Node = _packed_again(player.get_parent()).instantiate()
	_check("a scene of its own cannot name one outside it", spawned.get_node("Player").screen_fx, null)
	again.free()
	spawned.free()


## A held effect belongs to the layer it was held on. When that one is gone, or another one is chosen by then, what ends the
## play leaves every other layer as the game has it, and the layer it was held on gets its own back.
func _held_on_its_own_layer() -> void:
	const ENDINGS: PackedStringArray = ["stop", "restore", "revert", "free"]
	for ending: String in ENDINGS:
		var parts: Array = await _held_on_the_menu()
		parts[1].free()
		await _end_a_play(parts[2], ending)
		_check("the held layer is freed, then %s: the world keeps its own" % ending, _vignettes(parts), [0.5])
		parts = await _held_on_the_menu()
		parts[2].screen_fx = parts[0]
		await _end_a_play(parts[2], ending)
		_check("another one is chosen, then %s: each has its own" % ending, _vignettes(parts), [0.5, 0.8 if ending in ["stop", "free"] else 0.0])
		parts = await _held_on_the_menu()
		current_scene.remove_child(parts[1])
		await _end_a_play(parts[2], ending)
		current_scene.add_child(parts[1])
		await _frames(2)
		_check("the held layer is out of the scene during %s" % ending, _vignettes(parts), [0.5, 0.8 if ending in ["stop", "free"] else 0.0])
	# None chosen: the first one in the scene, which is freed.
	var parts: Array = await _held_on_the_menu(false)
	parts[0].free()
	parts[1].add_post_effect("vignette", "", 0.3)
	parts[2].restore()
	_check("with none chosen, the next one in the scene keeps its own too", _vignettes(parts), [0.3])
	# Held on one, then on the other: Restore gives both back.
	parts = await _held_on_the_menu()
	parts[2].screen_fx = parts[0]
	parts[2].play(1.0)
	await _frames(20)
	_check("held on both", _vignettes(parts), [0.8, 0.8])
	parts[2].restore()
	_check("and Restore gives both back", _vignettes(parts), [0.5, 0.0])
	# The moments of the Juice node, on the Screen FX it has itself.
	for ending: String in ["moment_restore_values", "moment_revert", "moment_skip_to_end"]:
		for gone: bool in [true, false]:
			parts = await _held_on_the_menu()
			parts[2].restore()
			var juice: Node = parts[3]
			juice.screen_fx = parts[1]
			juice.define_moment("menu", _moment_of([{"verb": "hold", "effect": "vignette", "amount": 0.8, "seconds": 0.2}]))
			juice.moment("menu", 1.0)
			await _frames(12)
			if gone:
				parts[1].free()
			else:
				juice.screen_fx = parts[0]
			juice.call(ending, "menu")
			await _frames(60)
			_check("%s with the layer %s" % [ending, "freed" if gone else "changed"], _vignettes(parts),
				[0.5] if gone else [0.5, 0.8 if ending == "moment_skip_to_end" else 0.0])


## A scene whose first Screen FX has a vignette of the game's own at 0.5, a second one for a menu, and a player that has
## played a Hold card on the menu's (or, with none chosen, on the first). Answers the two, the player and its Juice node.
func _held_on_the_menu(chosen: bool = true) -> Array:
	var scene: Node = await _open_scene()
	var world: Node = scene.get_node("Fx")
	var menu: Node = _another_layer(scene)
	world.add_post_effect("vignette", "", 0.5)
	var juice: Node = (load("res://eventsheet_addons/juice/juice_behavior.gd") as GDScript).new()
	scene.get_node("Target").add_child(juice)
	var player: Node = (load(PLAYER) as GDScript).new()
	scene.get_node("Target").add_child(player)
	var cards: Array[Dictionary] = [{"verb": "hold", "effect": "vignette", "amount": 0.8, "seconds": 0.05}]
	player.steps = cards
	player.screen_fx = menu if chosen else null
	player.play(1.0)
	await _frames(20)
	return [world, menu, player, juice]


## Ends a play by one of its rows, or with "free" by freeing the object the player and its Juice node are on.
func _end_a_play(player: Node, ending: String) -> void:
	if ending == "free":
		player.get_parent().queue_free()
	else:
		player.call(ending)
	await _frames(3)


## The strength of the vignette on each of the two layers that is still there.
func _vignettes(parts: Array) -> Array:
	return parts.slice(0, 2).filter(is_instance_valid).map(func(layer: Node) -> float: return snappedf(layer.post_strength("vignette"), 0.001))


func _another_layer(scene: Node) -> Node:
	var made: Node = (load(LAYER) as PackedScene).instantiate()
	made.name = "Second"
	scene.add_child(made)
	return made


## Ends what plays on some layers, and a ring that is still under way.
func _at_rest(layers: Array) -> void:
	await _frames(40)
	for layer: Node in layers:
		layer.clear_screen_effects()
		layer.clear_look()


## Whether anything shows on a layer now.
func _is_on(layer: Node) -> bool:
	return is_instance_valid(layer) and (not _turned(layer).is_empty() or layer._stack.any(func(entry: Object) -> bool: return entry.drawn))


## What a kept effect holds, by word: its dial, the amount at strength 1, and a pulse bigger than that.
func _kept_cases(layer: Node, target: Node) -> Array:
	return [
		["chromatic", "chromatic", 0.6, func(peak: float) -> void: layer.chromatic_pulse(peak, 0.3), 0.9],
		["directional blur", "streak", 12.0, func(peak: float) -> void: layer.pulse_directional_blur(peak, 90.0, 0.3), 40.0],
		["motion blur", "motion_amount", 1.0, func(peak: float) -> void: layer.pulse_motion_blur(peak, 300.0, 0.3), 2.0],
		["radial blur", "zoom_streak", 0.08, func(peak: float) -> void: layer.pulse_radial_blur(peak, target, 0.3), 0.3],
		["invert", "invert", 1.0, func(peak: float) -> void: layer.pulse_invert(peak, 0.3), 1.0],
	]


func _value(layer: Node, dial: String) -> float:
	return snappedf(float(layer._screen.get_shader_parameter(dial)), 0.001)


## The lowest and highest a dial is over a number of frames, and where it ends.
func _watched(layer: Node, dial: String, count: int = 70) -> Array:
	var lowest: float = INF
	var highest: float = -INF
	for frame: int in range(count):
		await process_frame
		lowest = minf(lowest, _value(layer, dial))
		highest = maxf(highest, _value(layer, dial))
	return [lowest, highest, _value(layer, dial)]


func _rest_again(layer: Node) -> Array:
	return [_turned(layer), layer._rect.visible, layer.is_processing()]


func _kept_under_pulses() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	(scene.get_node("Target") as Node2D).position = Vector2(200.0, 100.0)
	for case: Array in _kept_cases(layer, scene.get_node("Target")):
		var word: String = case[0]
		var dial: String = case[1]
		var held: float = case[2]
		var pulse: Callable = case[3]
		var peak: float = case[4]
		layer.set_screen_effect(word)
		await _frames(3)
		pulse.call(peak)
		var seen: Array = await _watched(layer, dial)
		_check("a pulse over a kept %s rises from it and comes back to it" % word, [seen[0], seen[1] >= held + (peak - held) * 0.9, seen[2]], [held, true, held])
		pulse.call(held * 0.25)
		_check("a smaller pulse of %s never goes below what is kept" % word, await _watched(layer, dial), [held, held, held])
		_check("and it is still on and running", [layer.screen_effect_is_on(word), layer.screen_effect_is_running(), layer._rect.visible], [true, true, true])
		pulse.call(peak)
		await _frames(10)
		layer.set_screen_effect(word, false)
		_check("turned off during a pulse, %s is not ended at once" % word, _value(layer, dial) > 0.0, true)
		await _frames(70)
		_check("and the pulse of %s ends at rest" % word, _rest_again(layer), ["", false, false])
		pulse.call(peak)
		await _frames(10)
		layer.set_screen_effect(word)
		await _frames(70)
		_check("turned on during a pulse, %s ends at the kept amount" % word, _value(layer, dial), held)
		layer.set_screen_effect(word, false)
		await _frames(3)
		_check("and off again %s rests" % word, _rest_again(layer), ["", false, false])
	layer.set_screen_effect("directional blur", true, 1.0, 0.0)
	layer.set_screen_effect("motion blur")
	layer.set_screen_effect("radial blur")
	layer.pulse_directional_blur(30.0, 90.0, 0.3)
	layer.pulse_motion_blur(1.0, 300.0, 0.3)
	layer.pulse_radial_blur(0.3, scene.get_node("Target"), 0.3)
	await _frames(5)
	_check("a pulse wears its own angle, longest and centre over kept ones", [
		(layer._screen.get_shader_parameter("streak_way") as Vector2).is_equal_approx(Vector2.DOWN), _value(layer, "motion_longest"),
		(layer._screen.get_shader_parameter("zoom_centre") as Vector2) != Vector2(0.5, 0.5)], [true, 300.0, true])
	await _frames(70)
	var kept_ways: Callable = func() -> Array: return [
		(layer._screen.get_shader_parameter("streak_way") as Vector2).is_equal_approx(Vector2.RIGHT), _value(layer, "motion_longest"),
		layer._screen.get_shader_parameter("zoom_centre")]
	_check("and gives way to the kept ones when it is over", kept_ways.call(), [true, 24.0, Vector2(0.5, 0.5)])
	layer.pulse_directional_blur(30.0, 90.0, 0.3)
	layer.pulse_radial_blur(0.3, scene.get_node("Target"), 0.3)
	await _frames(5)
	layer.end_pulse("directional blur", layer.pulse_number("directional blur"))
	layer.end_pulse("radial blur", layer.pulse_number("radial blur"))
	await _frames(3)
	_check("so does a pulse that is ended", [kept_ways.call(), _value(layer, "streak"), _value(layer, "zoom_streak")],
		[[true, 24.0, Vector2(0.5, 0.5)], 12.0, 0.08])
	for case: Array in _kept_cases(layer, scene.get_node("Target")):
		layer.set_screen_effect(case[0])
	for case: Array in _kept_cases(layer, scene.get_node("Target")):
		(case[3] as Callable).call(case[4])
	await _frames(5)
	scene.remove_child(layer)
	scene.add_child(layer)
	await _frames(40)
	_check("a layer that leaves in the middle of pulses comes back with the kept amounts",
		_kept_cases(layer, null).map(func(case: Array) -> float: return _value(layer, case[1])), [0.6, 12.0, 1.0, 0.08, 1.0])
	layer.clear_screen_effects()
	await _frames(3)
	_check("Clear Screen Effects turns every kept one off", [_rest_again(layer), layer.screen_effect_is_on("invert")], [["", false, false], false])
	# The older way of leaving an effect on: a pulse over no time, which the next pulse takes away.
	layer.pulse_directional_blur(8.0, 0.0, 0.0)
	_check("a pulse of no time still leaves its effect on", [_value(layer, "streak"), layer.screen_effect_is_on("directional blur")], [8.0, false])
	layer.pulse_directional_blur(8.0, 0.0, 0.2)
	await _frames(45)
	_check("and the next pulse still ends at rest", _rest_again(layer), ["", false, false])


func _kept_under_cards() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	for case: Array in _kept_cases(layer, null).slice(1):
		layer.set_screen_effect(case[0])
		var player: Node = _pulse_player(scene, case[0], 0.3)
		for ending: String in ["", "stop", "restore"]:
			player.play(1.0)
			await _frames(10)
			if not ending.is_empty():
				player.call(ending)
			await _frames(70)
			_check("a Pulse card of a kept %s %s leaves the kept amount" % [case[0], ending], [_value(layer, case[1]), layer.screen_effect_is_on(case[0])], [case[2], true])
		player.queue_free()
		layer.set_screen_effect(case[0], false)
		await _frames(3)


func _kept_without_flashing() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	Engine.set_meta("no_flashing", true)
	layer.set_screen_effect("invert")
	await process_frame
	var first: float = _value(layer, "dim")
	var seen: Array = await _watched(layer, "invert", 80)
	_check("no flashing: a kept invert fades in as a half dim and never flips", [first < 0.1, _value(layer, "dim"), seen], [true, 0.5, [0.0, 0.0, 0.0]])
	layer.pulse_invert(1.0, 0.3)
	_check("a pulse over it never goes below the dim", await _watched(layer, "dim", 260), [0.5, 0.5, 0.5])
	layer.set_screen_effect("invert", false)
	await _frames(10)
	_check("turned off it fades away", [_value(layer, "dim") > 0.0, _value(layer, "dim") < 0.5], [true, true])
	await _frames(80)
	_check("to nothing", _rest_again(layer), ["", false, false])
	# The choice made while an effect is kept is heard at its next write, as with Add Post Effect.
	Engine.set_meta("no_flashing", false)
	layer.set_screen_effect("invert")
	Engine.set_meta("no_flashing", true)
	await _frames(5)
	_check("no flashing chosen while invert is kept waits for the next write", _value(layer, "invert"), 1.0)
	layer.set_screen_effect("invert")
	_check("which takes the flip off at once", _value(layer, "invert"), 0.0)
	await _frames(80)
	Engine.set_meta("no_flashing", false)
	layer.pulse_invert(0.5, 0.1)
	await _frames(45)
	_check("and given up again, a pulse comes back to the flip", [_value(layer, "invert"), _value(layer, "dim")], [1.0, 0.0])
	layer.clear_screen_effects()


func _kept_motion_blur() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = scene.get_node("Fx")
	var camera: Camera2D = scene.get_node("Camera")
	var move: Callable = func() -> Vector2: return layer._screen.get_shader_parameter("motion_move")
	camera.position = Vector2(100.0, 0.0)
	layer.set_screen_effect("motion blur")
	var largest: float = 0.0
	for frame: int in range(5):
		await process_frame
		largest = maxf(largest, (move.call() as Vector2).length())
	_check("kept motion blur has nothing to smear while the camera stands", largest, 0.0)
	for frame: int in range(100):
		await process_frame
		camera.position.x += 10.0
	await process_frame
	_check("and follows the camera for as long as it is on", snappedf((move.call() as Vector2).x, 0.1), -10.0)
	var other: Camera2D = Camera2D.new()
	other.position = Vector2(5000.0, 900.0)
	scene.add_child(other)
	await process_frame
	camera.position.x += 10.0
	await process_frame
	other.make_current()
	largest = 0.0
	for frame: int in range(4):
		await process_frame
		largest = maxf(largest, (move.call() as Vector2).length())
	_check("another 2D camera taking over smears nothing", largest, 0.0)
	for frame: int in range(6):
		await process_frame
		other.position.x += 20.0
	await process_frame
	_check("and the new one is followed", snappedf((move.call() as Vector2).x, 0.1), -20.0)
	other.free()
	camera.make_current()
	await _frames(3)
	var lenses: Array[Camera3D] = [Camera3D.new(), Camera3D.new()]
	for lens: Camera3D in lenses:
		scene.add_child(lens)
	lenses[0].make_current()
	largest = 0.0
	for frame: int in range(3):
		await process_frame
		largest = maxf(largest, (move.call() as Vector2).length())
	for frame: int in range(8):
		await process_frame
		lenses[0].position.x += 0.1
	await process_frame
	_check("a 3D camera is followed", (move.call() as Vector2).x < -1.0, true)
	lenses[1].position = Vector3(30.0, 0.0, 0.0)
	lenses[1].rotation.y = 1.0
	lenses[1].make_current()
	var after: float = 0.0
	for frame: int in range(4):
		await process_frame
		after = maxf(after, (move.call() as Vector2).length())
	_check("and another one taking over smears nothing", after, 0.0)
	lenses[1].free()
	await _frames(3)
	lenses[0].free()
	await _frames(3)
	_check("still on after its cameras are gone", [layer.screen_effect_is_on("motion blur"), layer._rect.visible], [true, true])
	layer.set_screen_effect("motion blur", false)
	await _frames(3)
	_check("off, nothing runs", _rest_again(layer), ["", false, false])


func _kept_before_ready() -> void:
	var scene: Node = await _open_scene()
	var layer: Node = (load(LAYER) as PackedScene).instantiate()
	layer.set_screen_effect("directional blur")
	scene.add_child(layer)
	await _frames(3)
	_check("a row that ran before the layer was ready is heeded", [_value(layer, "streak"), layer._rect.visible], [12.0, true])


## The scene of _open_scene whose layer wears a material file of the project's own, twice in a row, as a reload gives it.
func _kept_in_a_new_layer() -> void:
	var own: ShaderMaterial = ShaderMaterial.new()
	own.shader = load("res://eventsheet_addons/screen_fx/screen_fx.gdshader")
	own.resource_path = "res://an_own_screen_material.tres"
	var scene: Node2D = Node2D.new()
	for part: Node in [Camera2D.new(), (load(LAYER) as PackedScene).instantiate()]:
		part.name = "Camera" if part is Camera2D else "Fx"
		scene.add_child(part)
		part.owner = scene
	scene.set_editable_instance(scene.get_node("Fx"), true)
	(scene.get_node("Fx/Screen") as ColorRect).material = own
	var packed: PackedScene = PackedScene.new()
	packed.pack(scene)
	scene.free()
	for calm: bool in [false, true]:
		change_scene_to_packed(packed)
		await _frames(3)
		var layer: Node = current_scene.get_node("Fx")
		_check("the material file of the project's own is the one worn", layer._screen == own, true)
		Engine.set_meta("no_flashing", calm)
		for word: String in layer.KEPT_EFFECTS:
			layer.set_screen_effect(word)
		await _frames(80)
		# A layer that is taken out and put back keeps what it was asked to keep.
		var home: Node = current_scene
		home.remove_child(layer)
		_check("a layer taken out leaves nothing in the file", _turned(layer), "")
		home.add_child(layer)
		await _frames(80)
		_check("and put back it has them all again", _turned(layer), "chromatic,streak,motion_amount,zoom_streak,%s" % ("dim" if calm else "invert"))
		change_scene_to_packed(packed)
		await _frames(3)
		Engine.set_meta("no_flashing", false)
		layer = current_scene.get_node("Fx")
		_check("the layer of the scene loaded again starts with nothing on", [_turned(layer), layer.screen_effect_is_on("invert"), layer._rect.visible], ["", false, false])
		layer.shockwave(Vector2.ZERO, 0.5)
		await _frames(120)
		_check("and nothing shows after its first shockwave", _rest_again(layer), ["", false, false])
	# The next level is put in before the last one goes, and both keep the same effect.
	var before: Node = current_scene.get_node("Fx")
	before.set_screen_effect("directional blur")
	var next: Node = packed.instantiate()
	root.add_child(next)
	await _frames(3)
	next.get_node("Fx").set_screen_effect("directional blur")
	before.free()
	await _frames(3)
	_check("a layer that goes leaves the effect of another one in the same file", [_value(next.get_node("Fx"), "streak"), next.get_node("Fx")._rect.visible], [12.0, true])
	next.free()
	_check("and the last one takes it along", float(own.get_shader_parameter("streak")), 0.0)


## A copy of a layer, and a scene saved with one, keep what the layer kept, and turn it off by themselves.
func _kept_in_copies() -> void:
	for calm: bool in [false, true]:
		var scene: Node = await _open_scene()
		var layer: Node = scene.get_node("Fx")
		Engine.set_meta("no_flashing", calm)
		for word: String in layer.KEPT_EFFECTS:
			layer.set_screen_effect(word)
		await _frames(80)
		var packed: PackedScene = PackedScene.new()
		packed.pack(layer)
		var file: String = "user://screen_fx_probe_%d.tscn" % OS.get_process_id()
		ResourceSaver.save(packed, file)
		var others: Dictionary = {"copy": layer.duplicate(), "saved layer": (ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()}
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
		for named: String in others:
			var other: Node = others[named]
			scene.add_child(other)
			await _frames(80)
			for word: String in layer.KEPT_EFFECTS:
				_check("a %s made while %s is kept has it on, and says so" % [named, word],
					[other.screen_effect_is_on(word), _value(other, layer.KEPT_EFFECTS[word][0])], [true, _value(layer, layer.KEPT_EFFECTS[word][0])])
				other.set_screen_effect(word, false)
				_check("and off turns %s off in the %s only" % [word, named], [other.screen_effect_is_on(word), layer.screen_effect_is_on(word)], [false, true])
			await _frames(80)
			_check("with all off the %s rests" % named, _rest_again(other), ["", false, false])
			other.pulse_blur(2.0, 0.1)
			await _frames(30)
			_check("and rests again after a pulse", _rest_again(other), ["", false, false])
			other.free()
		Engine.set_meta("no_flashing", false)


## A pause, a layer switched off and a clock that stands still all leave a sharp picture.
func _kept_motion_blur_stands_still() -> void:
	for way: String in ["pause", "off with its level", "time scale"]:
		var scene: Node = await _open_scene()
		var layer: Node = scene.get_node("Fx")
		var camera: Camera2D = scene.get_node("Camera")
		var move: Callable = func() -> float: return snappedf((layer._screen.get_shader_parameter("motion_move") as Vector2).x, 0.1)
		var step: Callable = func() -> void: camera.position.x += 20.0
		layer.set_screen_effect("motion blur")
		await _frames(6)
		physics_frame.connect(step)
		await _frames(30)
		var sharp: int = 0
		for frame: int in range(60):
			await process_frame
			if move.call() == 0.0:
				sharp += 1
		_check("%s: kept motion blur does not flicker on a screen faster than physics" % way, sharp, 0)
		physics_frame.disconnect(step)
		match way:
			"pause":
				paused = true
			"off with its level":
				scene.process_mode = Node.PROCESS_MODE_DISABLED
			"time scale":
				Engine.time_scale = 0.0
		await _frames(12)
		_check("%s: the picture is sharp a moment later" % way, move.call(), 0.0)
		await _frames(60)
		_check("%s: and stays sharp" % way, move.call(), 0.0)
		camera.position.x += 700.0
		if way == "time scale":
			await _frames(6)
		paused = false
		scene.process_mode = Node.PROCESS_MODE_INHERIT
		Engine.time_scale = 1.0
		var largest: float = 0.0
		for frame: int in range(12):
			await process_frame
			largest = maxf(largest, absf(move.call()))
		_check("%s: what the camera did meanwhile is no move" % way, largest, 0.0)
		for frame: int in range(12):
			await process_frame
			camera.position.x += 20.0
		await process_frame
		_check("%s: and it is followed again" % way, move.call(), -20.0)


## The current camera goes, and the next one shows its view only at its own next step.
func _kept_motion_blur_loses_its_camera() -> void:
	for callback: int in [Camera2D.CAMERA2D_PROCESS_PHYSICS, Camera2D.CAMERA2D_PROCESS_IDLE]:
		for way: String in ["free", "queue_free in physics", "disabled", "taken out", "make_current"]:
			var scene: Node = await _open_scene()
			var layer: Node = scene.get_node("Fx")
			var next: Camera2D = scene.get_node("Camera")
			next.process_callback = callback
			next.position = Vector2(-400.0, 0.0)
			var player: Node2D = Node2D.new()
			var camera: Camera2D = Camera2D.new()
			camera.process_callback = callback
			player.position = Vector2(300.0, 40.0)
			player.add_child(camera)
			scene.add_child(player)
			camera.make_current()
			layer.set_screen_effect("motion blur")
			# The player is on the move when it goes.
			var step: Callable = func() -> void: player.position.x += 5.0
			physics_frame.connect(step)
			await _frames(30)
			_check("the player's camera is followed", (layer._screen.get_shader_parameter("motion_move") as Vector2).length() > 1.0, true)
			if way == "queue_free in physics":
				await physics_frame
			physics_frame.disconnect(step)
			match way:
				"free":
					player.free()
				"queue_free in physics":
					player.queue_free()
				"disabled":
					camera.enabled = false
				"taken out":
					scene.remove_child(player)
				"make_current":
					next.make_current()
			var largest: float = 0.0
			for frame: int in range(12):
				await process_frame
				largest = maxf(largest, (layer._screen.get_shader_parameter("motion_move") as Vector2).length())
			_check("the camera goes (%s, callback %d): the next one taking over smears nothing beyond the last step" % [way, callback], largest <= 5.1, true)
			step = func() -> void: next.position.x += 10.0
			physics_frame.connect(step)
			await _frames(20)
			_check("and the next one is followed (%s, callback %d)" % [way, callback], snappedf((layer._screen.get_shader_parameter("motion_move") as Vector2).x, 0.1), -10.0)
			physics_frame.disconnect(step)
			if is_instance_valid(player) and not player.is_inside_tree():
				player.free()


func _check(label: String, actual: Variant, expected: Variant) -> void:
	_checks += 1
	if actual != expected:
		_fails += 1
		print("%s failed: %s - expected %s, got %s" % [RESULT_PREFIX, label, expected, actual])

# Pack builder - juice_3d (one pack per file; run via tools/build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## Camera game-feel for 3D: trauma-based SHAKE, weapon RECOIL (pitch kick + side spread that
## recovers), walking HEAD BOB, continuous JITTER, camera LEAN (roll, for wall rides and peeks),
## and FOV punch/zoom. The camera is AUTO-FOUND (get_viewport().get_camera_3d()) and every effect
## is applied as an ADDITIVE offset that is subtracted again next frame - so it composes with
## whatever owns the camera (the FPS Controller's mouse look, an animation, a cutscene) instead
## of fighting it. Attach anywhere; the verbs mirror the 2D Juice pack.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.behavior_mode = true
	sheet.previews = true
	sheet.preview_nudge_code = "punch_scale(0.4, 0.6)"
	sheet.host_class = "Node3D"
	sheet.custom_class_name = "Juice3DBehavior"
	sheet.class_description = "3D camera game feel on the active Camera3D: trauma-based shake, weapon recoil, directional kicks from a world point, head bob, jitter, a held lean, FOV punch/zoom, host blink and punches, screen FX (vignette, chromatic kick, speed lines), varied one-shot audio, and eased score tickers. Every camera effect is an additive offset that is removed and re-applied around whoever owns the camera, so mouse look and animations keep the real pose and your aim is never touched. A Juice Player beside it plays its shake, zoom (the field of view), punch, flash, hitstop, slowmo and screen cards over a 3D view."
	sheet.addon_category = "Juice 3D"
	sheet.ace_expose_all_mode = "node"
	sheet.addon_tags = PackedStringArray(["camera", "juice", "3d"])
	var about: CommentRow = CommentRow.new()
	about.text = "3D camera game feel: shake, recoil, head bob, jitter, lean, and FOV punch/zoom on the active Camera3D - auto-found, applied as additive offsets so they never fight the controller that owns the camera. Verbs mirror the 2D Juice pack."
	sheet.events.append(about)
	var block: RawCodeRow = RawCodeRow.new()
	block.code = "\n".join(PackedStringArray([
		"# --- Designer knobs (tune the FEEL in the Inspector) ---",
		"## Peak shake rotation, in degrees, at full trauma (pitch/yaw; roll uses a third of it).",
		"@export_range(0.0, 30.0, 0.5) var max_shake_degrees: float = 4.0",
		"## Peak positional shake, in metres, at full trauma (0 = rotation-only shake).",
		"@export_range(0.0, 1.0, 0.01) var max_shake_offset: float = 0.05",
		"## Trauma lost per second - higher means shorter, snappier shakes.",
		"@export_range(0.1, 10.0, 0.1) var shake_decay: float = 1.4",
		"## How fast the shake/jitter noise scrolls (the wobble rate).",
		"@export_range(1.0, 60.0, 1.0) var shake_frequency: float = 25.0",
		"## How fast a Recoil kick re-centres, in degrees per second.",
		"@export_range(1.0, 360.0, 1.0) var recoil_recovery: float = 30.0",
		"## How fast an FOV Punch returns to normal, in degrees per second.",
		"@export_range(5.0, 500.0, 5.0) var fov_recovery: float = 60.0",
		"## How fast a positional Kick (Kick Camera Away From Point) re-centres, in metres per second.",
		"@export_range(0.05, 20.0, 0.05) var kick_recovery: float = 0.6",
		"",
		"# --- Internal state ---",
		"## Current shake strength from 0 to 1; it decays over time.",
		"var trauma: float = 0.0",
		"## Running time that drives the shake noise.",
		"var shake_time: float = 0.0",
		"## True while a shake is running.",
		"var _shaking: bool = false",
		"## Noise generator behind the shake.",
		"var _noise: FastNoiseLite = null",
		"## Camera the effects are told to use instead of the current one.",
		"var _camera_override: Camera3D = null",
		"# The camera the offsets were last applied to - offsets are pulled off it before anything",
		"# else, so a camera switch mid-effect can never corrupt the new camera's pose.",
		"## The camera the effects last worked on.",
		"var _last_camera: Camera3D = null",
		"# What we added to the camera last frame (subtracted again at the top of every tick).",
		"## Position offset the effects added to the camera this frame.",
		"var _applied_position: Vector3 = Vector3.ZERO",
		"## Rotation offset the effects added to the camera this frame.",
		"var _applied_rotation: Vector3 = Vector3.ZERO",
		"## Field of view change the effects added this frame.",
		"var _applied_fov: float = 0.0",
		"## Upward recoil kick, in radians.",
		"var _recoil_pitch: float = 0.0",
		"## Sideways recoil kick, in radians.",
		"var _recoil_yaw: float = 0.0",
		"## True while the walking bob is running.",
		"var _bob_active: bool = false",
		"## Running time that drives the bob.",
		"var _bob_time: float = 0.0",
		"## How far the bob moves, in metres.",
		"var _bob_amplitude: float = 0.06",
		"## How fast the bob cycles, in cycles per second.",
		"var _bob_frequency: float = 2.2",
		"## True while the jitter is running.",
		"var _jitter_active: bool = false",
		"## Running time that drives the jitter.",
		"var _jitter_time: float = 0.0",
		"## How far the jitter moves, in metres.",
		"var _jitter_offset: float = 0.02",
		"## How far the jitter rolls the camera, in degrees.",
		"var _jitter_roll: float = 0.5",
		"## Current lean angle of the camera, in radians.",
		"var _lean_roll: float = 0.0",
		"## The tween easing the lean.",
		"var _lean_tween: Tween = null",
		"## Field of view kick being applied, in degrees.",
		"var _fov_kick: float = 0.0",
		"# Positional camera kick (Kick Camera Away From Point) - recovers like recoil.",
		"## Current positional kick of the camera.",
		"var _kick_vec: Vector3 = Vector3.ZERO",
		"# Blink state (visibility strobe - the 3D take on invulnerability frames).",
		"## True while the host is blinking.",
		"var _blink_active: bool = false",
		"## Running time that drives the blink.",
		"var _blink_time: float = 0.0",
		"## Blinks per second.",
		"var _blink_rate: float = 8.0",
		"# Punch state (kick out, spring back; rest captured per gesture so repeats never drift).",
		"## The host's scale before any effect changed it.",
		"var _base_scale3: Vector3 = Vector3.ONE",
		"## The tween running the position punch.",
		"var _punch_pos_tween: Tween = null",
		"## Position to settle back to after the punch.",
		"var _punch_pos_rest: Vector3 = Vector3.ZERO",
		"# Eased tickers (Count To): name -> displayed value / target / driving tween.",
		"## Number tickers by name, showing a value that counts toward its target.",
		"var _tickers: Dictionary = {}",
		"## The value each ticker is counting toward.",
		"var _ticker_targets: Dictionary = {}",
		"## The tween driving each ticker.",
		"var _ticker_tweens: Dictionary = {}",
		"",
		"## @ace_trigger",
		"## @ace_name(\"On Punch Finished\")",
		"signal punch_finished()",
		"",
		"## @ace_trigger",
		"## @ace_name(\"On Ticker Finished\")",
		"signal ticker_finished(ticker_name: String)",
		"",
		"## What a ticker currently SHOWS - the eased value Count To is rolling toward its target.",
		"## Print or draw this instead of the real variable and scores roll instead of snapping.",
		"## @ace_expression",
		"## @ace_name(\"Ticker Value\")",
		"func ticker_value(ticker_name: String) -> float:",
		"\treturn float(_tickers.get(ticker_name, 0.0))",
		"",
		"## @ace_hidden",
		"func _finish_ticker(ticker_name: String) -> void:",
		"\t_tickers[ticker_name] = _ticker_targets.get(ticker_name, _tickers.get(ticker_name, 0.0))",
		"\tticker_finished.emit(ticker_name)",
		"",
		"## Spawns a throwaway one-shot AudioStreamPlayer (frees itself when done).",
		"## @ace_hidden",
		"func _spawn_one_shot(path: String, pitch: float, volume_db: float) -> void:",
		"\tvar stream: AudioStream = load(path) as AudioStream",
		"\tif stream == null:",
		"\t\treturn",
		"\tvar player: AudioStreamPlayer = AudioStreamPlayer.new()",
		"\tplayer.stream = stream",
		"\tplayer.pitch_scale = maxf(pitch, 0.05)",
		"\tplayer.volume_db = volume_db",
		"\tadd_child(player)",
		"\t# A sound asked for during a pause is still heard: from Godot 4.8 a player that cannot process starts paused.",
		"\tif is_inside_tree() and not can_process():",
		"\t\tplayer.process_mode = Node.PROCESS_MODE_ALWAYS",
		"\tplayer.finished.connect(player.queue_free)",
		"\tplayer.play()",
		"",
		"## @ace_trigger",
		"## @ace_name(\"On Shake Stopped\")",
		"signal shake_stopped()",
		"",
		"## @ace_trigger",
		"## @ace_name(\"On Lean Finished\")",
		"signal lean_finished()",
		"",
		"## @ace_trigger",
		"## @ace_name(\"On Zoom Finished\")",
		"signal zoom_finished()",
		"",
		"## The camera the effects drive: an explicit override (Use Camera), else the active Camera3D.",
		"func _camera() -> Camera3D:",
		"\tif _camera_override != null and is_instance_valid(_camera_override):",
		"\t\treturn _camera_override",
		"\tvar vp: Viewport = get_viewport()",
		"\tif vp == null:",
		"\t\treturn null",
		"\treturn vp.get_camera_3d()",
		"",
		"## Removes last frame's additive offsets from whichever camera received them, so this frame",
		"## starts from the pose the camera's OWNER (controller/animation) wrote.",
		"func _unapply() -> void:",
		"\tif _last_camera == null or not is_instance_valid(_last_camera):",
		"\t\t_applied_position = Vector3.ZERO",
		"\t\t_applied_rotation = Vector3.ZERO",
		"\t\t_applied_fov = 0.0",
		"\t\treturn",
		"\t_last_camera.position -= _applied_position",
		"\t_last_camera.rotation -= _applied_rotation",
		"\t_last_camera.fov = clampf(_last_camera.fov - _applied_fov, 1.0, 179.0)",
		"\t_applied_position = Vector3.ZERO",
		"\t_applied_rotation = Vector3.ZERO",
		"\t_applied_fov = 0.0",
		"",
		"## @ace_condition",
		"## @ace_name(\"Is Shaking\")",
		"func is_shaking() -> bool:",
		"\treturn trauma > 0.0 or not _timed_shakes.is_empty()",
		"",
		"## @ace_expression",
		"## @ace_name(\"Trauma\")",
		"func current_trauma() -> float:",
		"\treturn trauma"
	]))
	sheet.events.append(block)
	var channels: RawCodeRow = RawCodeRow.new()
	channels.code = "\n".join(_channel_lines())
	sheet.events.append(channels)
	var on_ready: EventRow = EventRow.new()
	on_ready.trigger_provider_id = "Core"
	on_ready.trigger_id = "OnReady"
	var ready_body: RawCodeRow = RawCodeRow.new()
	ready_body.code = "\n".join(PackedStringArray([
		"_noise = FastNoiseLite.new()",
		"_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH",
		"_noise.frequency = 1.0",
		"_noise.seed = randi()",
		"if host is Node3D:",
		"\t_base_scale3 = (host as Node3D).scale",
		"# No shake, no kick, no bob on the first frame, and every verb that starts one turns",
		"# processing back on - so an idle Juice 3D costs nothing per frame.",
		"set_process(false)"
	]))
	on_ready.actions.append(ready_body)
	sheet.events.append(on_ready)
	# Leaving the tree mid-effect must hand the camera back clean.
	var teardown: EventRow = EventRow.new()
	teardown.trigger_provider_id = "Core"
	teardown.trigger_id = "OnTreeExiting"
	var teardown_body: RawCodeRow = RawCodeRow.new()
	teardown_body.code = "\n".join(PackedStringArray([
		"# The global time scale is put back ONLY if this node is the one holding it away from 1: an unrelated node",
		"# leaving the tree must not snap a slowmo or a game-owned pause back to normal.",
		"var __owned_time := _hitstop_active or (_slowmo_tween != null and is_instance_valid(_slowmo_tween) and _slowmo_tween.is_running())",
		"_hitstop_active = false",
		"if _slowmo_tween != null and is_instance_valid(_slowmo_tween):",
		"\t_slowmo_tween.kill()",
		"_slowmo_tween = null",
		"if __owned_time:",
		"\tEngine.time_scale = 1.0",
		"_unapply()"
	]))
	teardown.actions.append(teardown_body)
	sheet.events.append(teardown)
	# Per-frame: one step of the chromatic shake. It runs BEFORE the camera work because that work
	# returns early when no camera is active, while the split is drawn on the screen and has to go
	# on shaking either way.
	# Position Shake: the position of one node, shaken and put back. Its tick runs first, because the camera tick
	# below returns early when no camera is active and a shaken object has to be shaken either way.
	var position_shake_block: RawCodeRow = RawCodeRow.new()
	position_shake_block.code = POSITION_SHAKE_CODE
	sheet.events.append(position_shake_block)
	var timed_shake_block: RawCodeRow = RawCodeRow.new()
	timed_shake_block.code = TIMED_SHAKE_CODE
	sheet.events.append(timed_shake_block)
	var position_tick: EventRow = EventRow.new()
	position_tick.trigger_provider_id = "Core"
	position_tick.trigger_id = "OnProcess"
	var position_tick_body: RawCodeRow = RawCodeRow.new()
	position_tick_body.code = "_position_shake_step(delta)"
	position_tick.actions.append(position_tick_body)
	sheet.events.append(position_tick)
	var chroma_shake_tick: EventRow = EventRow.new()
	chroma_shake_tick.trigger_provider_id = "Core"
	chroma_shake_tick.trigger_id = "OnProcess"
	var chroma_shake_tick_body: RawCodeRow = RawCodeRow.new()
	chroma_shake_tick_body.code = Lib.JUICE_CHROMA_SHAKE_TICK_BODY
	chroma_shake_tick.actions.append(chroma_shake_tick_body)
	sheet.events.append(chroma_shake_tick)
	var tick: EventRow = EventRow.new()
	tick.trigger_provider_id = "Core"
	tick.trigger_id = "OnProcess"
	var tick_body: RawCodeRow = RawCodeRow.new()
	tick_body.code = "\n".join(PackedStringArray([
		"# Effect STATE advances camera-or-not (headless-safe); only the apply needs a camera.",
		"var timed_level: float = _tick_timed_shakes(delta)",
		"var shaking_now: bool = trauma > 0.0 or timed_level > 0.0 or not _timed_shakes.is_empty()",
		"if trauma > 0.0:",
		"\ttrauma = maxf(trauma - shake_decay * delta, 0.0)",
		"if shaking_now:",
		"\tshake_time += delta",
		"\t_shaking = true",
		"_shake_level = clampf(trauma + timed_level, 0.0, 1.0)",
		"if _shake_level <= 0.0 and _timed_shakes.is_empty() and _shaking:",
		"\t_shaking = false",
		"\tshake_stopped.emit()",
		"_recoil_pitch = move_toward(_recoil_pitch, 0.0, recoil_recovery * delta)",
		"_recoil_yaw = move_toward(_recoil_yaw, 0.0, recoil_recovery * delta)",
		"_fov_kick = move_toward(_fov_kick, 0.0, fov_recovery * delta)",
		"_kick_vec = _kick_vec.move_toward(Vector3.ZERO, kick_recovery * delta)",
		"if _blink_active and host is Node3D:",
		"\t_blink_time += delta * _blink_rate",
		"\t(host as Node3D).visible = fmod(_blink_time, 1.0) < 0.5",
		"if _bob_active:",
		"\t_bob_time += delta * _bob_frequency",
		"if _jitter_active:",
		"\t_jitter_time += delta * shake_frequency",
		"# A channel shake is drawn here, in a tick this behaviour was already paying for rather than",
		"# in a timer of its own.",
		"_channel_tick(delta)",
		"# Additive apply: pull last frame's offsets off first, so the pose the controller wrote",
		"# this frame is the base - the effects ride on TOP of mouse look, never against it.",
		"_unapply()",
		"# Every effect has settled and last frame's offsets are already back off the camera, so the",
		"# next frame has nothing to do: stop paying for the tick until a verb starts another effect.",
		"# A held lean is NOT settled - it is re-applied after every unapply, so it keeps the tick",
		"# alive, as does the tween still writing it.",
		"var kicks_busy: bool = _recoil_pitch != 0.0 or _recoil_yaw != 0.0 or _fov_kick != 0.0 or _kick_vec != Vector3.ZERO",
		"var effects_busy: bool = trauma > 0.0 or not _timed_shakes.is_empty() or _bob_active or _jitter_active or _blink_active or absf(_lean_roll) > 0.0001 or _chroma_shake_active",
		"var lean_running: bool = _lean_tween != null and is_instance_valid(_lean_tween) and _lean_tween.is_running()",
		"if not (kicks_busy or effects_busy or lean_running or _channel_busy() or _position_busy()):",
		"\tset_process(false)",
		"var cam: Camera3D = _camera()",
		"if cam == null:",
		"\treturn",
		"_last_camera = cam",
		"var fx_position: Vector3 = _kick_vec",
		"var fx_rotation: Vector3 = Vector3(deg_to_rad(_recoil_pitch), deg_to_rad(_recoil_yaw), deg_to_rad(_lean_roll))",
		"if _shake_level > 0.0:",
		"\t# Square the trauma so the shake ramps in perceptually (Squirrel Eiserloh's model).",
		"\tvar amount: float = _shake_level * _shake_level",
		"\tvar t: float = shake_time * shake_frequency",
		"\tfx_rotation += Vector3(deg_to_rad(max_shake_degrees) * amount * _noise.get_noise_2d(t, 0.0), deg_to_rad(max_shake_degrees) * amount * _noise.get_noise_2d(0.0, t), deg_to_rad(max_shake_degrees) * amount * _noise.get_noise_2d(t, t) / 3.0)",
		"\tfx_position += Vector3(max_shake_offset * amount * _noise.get_noise_2d(t, 50.0), max_shake_offset * amount * _noise.get_noise_2d(50.0, t), 0.0)",
		"if _jitter_active:",
		"\tfx_position += Vector3(_jitter_offset * _noise.get_noise_2d(_jitter_time, 100.0), _jitter_offset * _noise.get_noise_2d(100.0, _jitter_time), 0.0)",
		"\tfx_rotation.z += deg_to_rad(_jitter_roll) * _noise.get_noise_2d(_jitter_time, 200.0)",
		"if _bob_active:",
		"\t# A walking figure-8: side sway at half rate, one vertical dip per step.",
		"\tfx_position += Vector3(sin(_bob_time * TAU * 0.5) * _bob_amplitude * 0.5, -absf(sin(_bob_time * TAU * 0.5)) * _bob_amplitude, 0.0)",
		"# One global dial every camera effect is scaled by, so a player who gets motion sick can",
		"# turn shake, recoil, bob and lean down (or off) and keep the game. 1 when nobody has set",
		"# it, so a project that never asks is untouched.",
		"var effect_strength: float = float(Engine.get_meta(\"effect_strength\", 1.0))",
		"fx_position *= effect_strength",
		"fx_rotation *= effect_strength",
		"cam.position += fx_position",
		"cam.rotation += fx_rotation",
		"cam.fov = clampf(cam.fov + _fov_kick, 1.0, 179.0)",
		"_applied_position = fx_position",
		"_applied_rotation = fx_rotation",
		"_applied_fov = _fov_kick"
	]))
	tick.actions.append(tick_body)
	sheet.events.append(tick)

	# ── Screen tints (a CanvasLayer wash renders over the 3D view), adjustable strength ──
	var tint_block: RawCodeRow = RawCodeRow.new()
	tint_block.code = "\n".join(PackedStringArray([
		"# The tint overlay: a top CanvasLayer ColorRect built on first use - the screen",
		"# wash for damage reds, poison greens, night blues. Strength IS the opacity.",
		"## Screen layer that holds the tint.",
		"var _tint_overlay: CanvasLayer = null",
		"## Full-screen rectangle that shows the tint.",
		"var _tint_rect: ColorRect = null",
		"",
		"## @ace_hidden",
		"func _ensure_tint_overlay() -> void:",
		"\tif _tint_overlay != null or not is_inside_tree():",
		"\t\treturn",
		"\t_tint_overlay = CanvasLayer.new()",
		"\t_tint_overlay.layer = 90",
		"\tadd_child(_tint_overlay)",
		"\t_tint_rect = ColorRect.new()",
		"\t_tint_rect.color = Color(0.0, 0.0, 0.0, 0.0)",
		"\t_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE",
		"\t_tint_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)",
		"\t_tint_overlay.add_child(_tint_rect)",
		"",
		"## Washes the WHOLE SCREEN with a color at Strength opacity (0..1) over the 3D view -",
		"## damage red, poison green, night blue. Call again to retune; strength 0 clears.",
		"## @ace_action",
		"## @ace_name(\"Set Screen Tint\")",
		"func set_screen_tint(color: Color, strength: float) -> void:",
		"\t_ensure_tint_overlay()",
		"\tif _tint_rect != null:",
		"\t\t_tint_rect.color = Color(color.r, color.g, color.b, clampf(strength, 0.0, 1.0))",
		"\t\t_tint_rect.visible = _tint_rect.color.a > 0.001",
		"",
		"## Fades the screen tint's strength to zero over the given seconds - the damage-flash",
		"## pattern: Set Screen Tint red 0.4, then Fade Screen Tint 0.3.",
		"## @ace_action",
		"## @ace_name(\"Fade Screen Tint\")",
		"func fade_screen_tint(seconds: float) -> void:",
		"\tif _tint_rect == null or not _tint_rect.visible:",
		"\t\treturn",
		"\tcreate_tween().tween_property(_tint_rect, \"color:a\", 0.0, maxf(seconds, 0.01))",
		"",
		"## Removes the screen tint instantly.",
		"## @ace_action",
		"## @ace_name(\"Clear Screen Tint\")",
		"func clear_screen_tint() -> void:",
		"\tif _tint_rect != null:",
		"\t\t_tint_rect.visible = false"
	]))
	sheet.events.append(tint_block)

	# ── Screen FX overlay: one bundled shader (vignette + chromatic + speed lines) - the
	# CanvasLayer renders over the 3D view, so the same kit serves both packs. ──
	var fx_block: RawCodeRow = RawCodeRow.new()
	fx_block.code = "\n".join(Lib.juice_fx_overlay_lines())
	sheet.events.append(fx_block)

	# ── Chromatic shake: the camera Shake's twin, on the screen instead of the lens ───
	var chroma_shake_block: RawCodeRow = RawCodeRow.new()
	chroma_shake_block.code = "\n".join(Lib.juice_chroma_shake_lines())
	sheet.events.append(chroma_shake_block)

	# ── The calls a Juice Player makes: a card played through this node, a play opened, a play ended ──
	var player_calls_block: RawCodeRow = RawCodeRow.new()
	player_calls_block.code = "\n".join(_step_lines())
	sheet.events.append(player_calls_block)

	# --- Actions (fire-and-forget, mirroring the 2D Juice verbs) ---
	Lib.append_function(sheet, "shake", "Shake", "Juice 3D", "Adds screenshake to the active 3D camera (0 = none, 1 = max). Stacks and decays automatically - fire it on every hit or explosion.",
		[["strength", "float"]],
		"trauma = clampf(trauma + strength, 0.0, 1.0)\nset_process(true)")
	_default(sheet, "strength", "0.4")
	Lib.append_function(sheet, "stop_shake", "Stop Shake", "Juice 3D", "Cancels any shake immediately (other effects keep running).",
		[],
		"trauma = 0.0\n_timed_shakes.clear()\n_shake_level = 0.0\nshake_time = 0.0\n_shaking = false")
	Lib.append_function(sheet, "recoil", "Recoil", "Juice 3D", "Weapon recoil: kicks the view UP by a pitch (degrees) plus a random side spread, then re-centres at the Recoil Recovery rate. Fire on every shot - kicks stack, so sustained fire climbs. Cosmetic (rides on top of mouse look; aim is untouched).",
		[["vertical_kick", "float"], ["horizontal_spread", "float"]],
		"_recoil_pitch += vertical_kick\n_recoil_yaw += randf_range(-horizontal_spread, horizontal_spread)\nset_process(true)")
	_default(sheet, "vertical_kick", "1.5")
	_default(sheet, "horizontal_spread", "0.5")
	Lib.append_function(sheet, "start_head_bob", "Start Head Bob", "Juice 3D", "Starts a walking head-bob on the camera: a figure-8 (side sway at half rate, one downward dip per step). Amplitude is metres, frequency is steps per second. Call while your character moves; Stop Head Bob when they halt.",
		[["amplitude", "float"], ["frequency", "float"]],
		"_bob_amplitude = amplitude\n_bob_frequency = maxf(frequency, 0.01)\n_bob_active = true\nset_process(true)")
	_default(sheet, "amplitude", "0.06")
	_default(sheet, "frequency", "2.2")
	Lib.append_function(sheet, "stop_head_bob", "Stop Head Bob", "Juice 3D", "Stops the head bob.",
		[],
		"_bob_active = false")
	Lib.append_function(sheet, "start_jitter", "Start Jitter", "Juice 3D", "Starts a continuous nervous wobble (position in metres + a touch of roll) that runs until Stop Jitter - unlike Shake it never decays. Engines idling, helicopters, low health, fear.",
		[["position_amount", "float"], ["roll_degrees", "float"]],
		"_jitter_offset = position_amount\n_jitter_roll = roll_degrees\n_jitter_active = true\nset_process(true)")
	_default(sheet, "position_amount", "0.02")
	_default(sheet, "roll_degrees", "0.5")
	Lib.append_function(sheet, "stop_jitter", "Stop Jitter", "Juice 3D", "Stops the jitter wobble.",
		[],
		"_jitter_active = false")
	Lib.append_function(sheet, "lean", "Lean", "Juice 3D", "Eases the camera roll to an angle (degrees) and HOLDS it - lean into a wall ride, peek a corner, bank with a turn. Lean back to 0 to level out. Emits On Lean Finished.",
		[["degrees", "float"], ["duration", "float"]],
		"if _lean_tween != null:\n\t_lean_tween.kill()\nvar tw: Tween = create_tween()\ntw.tween_property(self, \"_lean_roll\", degrees, maxf(duration, 0.001)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)\ntw.finished.connect(func() -> void: lean_finished.emit())\n_lean_tween = tw\nset_process(true)")
	_default(sheet, "degrees", "10")
	_default(sheet, "duration", "0.25")
	Lib.append_function(sheet, "fov_punch", "FOV Punch", "Juice 3D", "Kicks the field of view wider (positive, a speed boost / dash) or tighter (negative, an impact) by an amount in degrees, then eases back at the FOV Recovery rate. Fire-and-forget.",
		[["amount", "float"]],
		"_fov_kick += amount\nset_process(true)")
	_default(sheet, "amount", "8")
	Lib.append_function(sheet, "zoom_fov_to", "Zoom FOV To", "Juice 3D", "Smoothly changes the camera's base field of view to a value in degrees and keeps it there (an aim-down-sights zoom is FOV 40, back to 75 to unzoom). Emits On Zoom Finished.",
		[["fov", "float"], ["duration", "float"]],
		"var cam: Camera3D = _camera()\nif cam == null:\n\treturn\n# Clear any active FOV punch first (unapply this frame's kick, zero it) so the tween drives a CLEAN\n# base to the exact target. Baking the current _applied_fov into the end value overshot permanently:\n# the kick decays to ~0 during the tween, so the camera settled at fov + the initial kick.\n_unapply()\n_fov_kick = 0.0\nif _zoom_tween != null and is_instance_valid(_zoom_tween):\n\t_zoom_tween.kill()\nvar tw: Tween = create_tween()\ntw.tween_property(cam, \"fov\", clampf(fov, 1.0, 179.0), maxf(duration, 0.001)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)\ntw.finished.connect(func() -> void: zoom_finished.emit())\n_zoom_tween = tw")
	_default(sheet, "fov", "40")
	_default(sheet, "duration", "0.15")
	Lib.append_function(sheet, "use_camera", "Use Camera", "Juice 3D", "Pin the effects to a specific Camera3D (by path). Leave it unused to auto-target whichever camera is active.",
		[["camera_path", "NodePath"]],
		"_unapply()\n_camera_override = get_node_or_null(camera_path) as Camera3D")

	# ── Directional camera kick from a world point ──
	Lib.append_function(sheet, "kick_away_from", "Kick Camera Away From Point", "Juice 3D", "Shoves the camera AWAY from a world position (an explosion, a hit source) and re-centres at the Kick Recovery rate - Recoil's directional sibling when you know the cause's location. Cosmetic (additive; aim untouched). Composes with Shake.",
		[["world_position", "Vector3"], ["strength", "float"]],
		"var cam: Camera3D = _camera()\nif cam == null:\n\treturn\nvar away: Vector3 = cam.global_position - world_position\naway = away.normalized() if away.length() > 0.001 else Vector3.UP\n_kick_vec += away * strength\nset_process(true)")
	_default(sheet, "strength", "0.12")

	# ── Blink (visibility strobe - the 3D take on invulnerability frames) ──
	Lib.append_function(sheet, "start_blinking", "Start Blinking", "Juice 3D", "Strobes the host's visibility - invulnerability frames, respawn grace, a targeted highlight. Runs until Stop Blinking.",
		[["times_per_second", "float"]],
		"_blink_rate = maxf(times_per_second, 0.1)\n_blink_time = 0.0\n_blink_active = true\nset_process(true)")
	_default(sheet, "times_per_second", "8")
	Lib.append_function(sheet, "stop_blinking", "Stop Blinking", "Juice 3D", "Stops the blink and makes the host visible again.",
		[],
		"_blink_active = false\nif host is Node3D:\n\t(host as Node3D).visible = true")

	# ── Punch transforms (kick out, spring back) ──
	Lib.append_function(sheet, "punch_scale", "Punch Scale", "Juice 3D", "Kicks the host's scale up (or down, negative) and springs it back elastically - pickups, flinches, beat pulses. Emits On Punch Finished.",
		[["strength", "float"], ["duration", "float"]],
		"var scaled: Node3D = host as Node3D\nif scaled == null:\n\treturn\nif _punch_scale_tween != null and is_instance_valid(_punch_scale_tween):\n\t_punch_scale_tween.kill()\nscaled.scale = _base_scale3 * (1.0 + clampf(strength, -0.9, 5.0))\nvar tw: Tween = create_tween()\ntw.tween_property(scaled, \"scale\", _base_scale3, maxf(duration, 0.001)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)\ntw.finished.connect(func() -> void: punch_finished.emit())\n_punch_scale_tween = tw")
	_default(sheet, "strength", "0.25")
	_default(sheet, "duration", "0.35")
	Lib.append_function(sheet, "punch_position", "Punch Position", "Juice 3D", "Kicks the host's position by an offset (metres) and springs it back elastically - knockback reads, impact shoves away from an attacker. Emits On Punch Finished.",
		[["offset", "Vector3"], ["duration", "float"]],
		"var shoved: Node3D = host as Node3D\nif shoved == null:\n\treturn\nif _punch_pos_tween != null and _punch_pos_tween.is_valid():\n\t_punch_pos_tween.kill()\nelse:\n\t_punch_pos_rest = shoved.position\nshoved.position = _punch_pos_rest + offset\nvar tw: Tween = create_tween()\ntw.tween_property(shoved, \"position\", _punch_pos_rest, maxf(duration, 0.001)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)\ntw.finished.connect(func() -> void: punch_finished.emit())\n_punch_pos_tween = tw")
	_default(sheet, "offset", "Vector3(0.2, 0, 0)")
	_default(sheet, "duration", "0.35")

	# ── Screen FX (one bundled shader: vignette + chromatic aberration + speed lines) ──
	Lib.append_function(sheet, "pulse_vignette", "Pulse Vignette", "Juice 3D", "Darkens the screen edges to a color at a strength (0..1), then fades back out - taking damage, a near miss, holding your breath. Composes with Fade Screen Tint for last-stand moments.",
		[["strength", "float"], ["color", "Color"], ["seconds", "float"]],
		Lib.JUICE_PULSE_VIGNETTE_BODY)
	_default(sheet, "strength", "0.6")
	_default(sheet, "color", "Color(0.4, 0, 0)")
	_default(sheet, "seconds", "0.5")
	Lib.append_function(sheet, "chromatic_kick", "Chromatic Kick", "Juice 3D", "Splits the screen's color channels for an instant and settles back - the AAA impact frame. Fire with Shake on explosions and heavy hits.",
		[["strength", "float"], ["seconds", "float"]],
		Lib.JUICE_CHROMATIC_KICK_BODY)
	_default(sheet, "strength", "0.5")
	_default(sheet, "seconds", "0.25")
	Lib.append_function(sheet, "chromatic_shake", "Chromatic Shake", "Juice 3D", "Shakes the screen's color channels apart along a direction that moves - the Shake you feel, on the screen instead of the camera. Magnitude is how far they split in pixels, and a reducing shake falls to nothing over the duration while a constant one holds and then stops dead. Leave the angle below zero and the split wanders with the same noise the camera shake uses (so the two read as one hit); give it an angle and the split stays on that line and only breathes. Firing again restarts it. It runs on the game's own time, so any change to Engine.time_scale glides it and a freeze holds it.",
		[["magnitude", "float"], ["duration", "float"], ["mode", "String"], ["angle_degrees", "float"]],
		Lib.JUICE_CHROMATIC_SHAKE_BODY,
		"Chromatic shake [b]{magnitude}[/b] px for [b]{duration}[/b] s")
	_default(sheet, "magnitude", "12")
	_default(sheet, "duration", "0.3")
	_default(sheet, "mode", "reducing")
	_param_options(sheet, "mode", ["reducing", "constant"])
	_default(sheet, "angle_degrees", "-1")
	_quoted_argument(sheet, "chromatic_shake({magnitude}, {duration}, \"{mode}\", {angle_degrees})")
	Lib.append_function(sheet, "stop_chromatic_shake", "Stop Chromatic Shake", "Juice 3D", "Takes the chromatic shake off the screen at once - the way out of a constant one, and the way to end a reducing one early (a hit interrupted by a cutscene). The overlay hides itself unless a vignette, a kick or speed lines are still on it.",
		[],
		Lib.JUICE_STOP_CHROMATIC_SHAKE_BODY)
	Lib.append_function(sheet, "set_speed_lines", "Set Speed Lines", "Juice 3D", "Radial anime-style speed streaks at an intensity (0..1) that HOLD until you set 0 - sprints, dashes, adrenaline modes. Pair with FOV Punch for full sprint feel.",
		[["intensity", "float"]],
		Lib.JUICE_SET_SPEED_LINES_BODY)
	_default(sheet, "intensity", "0.5")

	# ── Audio juice ──
	Lib.append_function(sheet, "play_sound_varied", "Play Sound Varied", "Juice 3D", "Plays a sound with a random pitch and volume wobble around the base - the #1 trick against repetitive footsteps, hits, and shots. Fire-and-forget (the player frees itself).",
		[["path", "String"], ["pitch_jitter", "float"], ["volume_jitter_db", "float"]],
		Lib.JUICE_PLAY_SOUND_VARIED_BODY)
	_default(sheet, "path", "res://sfx/hit.ogg")
	_default(sheet, "pitch_jitter", "0.08")
	_default(sheet, "volume_jitter_db", "2")
	Lib.append_function(sheet, "play_sound_intensity", "Play Sound With Intensity", "Juice 3D", "Plays a sound scaled by an intensity (0..1): quiet + lower-pitched when light, full + brighter when heavy - drive it, Shake, and Punch Scale from ONE hit-power value so light and heavy hits differ by one number.",
		[["path", "String"], ["intensity", "float"]],
		Lib.JUICE_PLAY_SOUND_INTENSITY_BODY)
	_default(sheet, "path", "res://sfx/hit.ogg")
	_default(sheet, "intensity", "0.5")

	# ── Eased tickers (score roll-ups) ──
	Lib.append_function(sheet, "count_to", "Count To", "Juice 3D", "Eases a named display value toward a target over a duration - scores and gold ROLL instead of snapping. Read it with the Ticker Value expression; emits On Ticker Finished (with the name) when it lands.",
		[["ticker_name", "String"], ["target", "float"], ["duration", "float"]],
		Lib.JUICE_COUNT_TO_BODY)
	_default(sheet, "ticker_name", "score")
	_default(sheet, "target", "100")
	_default(sheet, "duration", "0.6")
	Lib.append_function(sheet, "set_ticker", "Set Ticker", "Juice 3D", "Sets a named display value INSTANTLY (cancelling any roll) - initialise a score at 0, or snap on a reset.",
		[["ticker_name", "String"], ["value", "float"]],
		Lib.JUICE_SET_TICKER_BODY)
	_default(sheet, "ticker_name", "score")
	_default(sheet, "value", "0")

	# ── Channels: a shake said once, and heard by everything listening ──
	Lib.append_function(sheet, "shake_channel", "Shake Channel", "Juice 3D", "Says one shake to a whole CHANNEL: everything listening on it shakes, and nothing else in the game hears a thing. A channel is a GROUP - the same groups the Node dock shows - so a distant collapse reaches the hanging lamps, a hit reaches the HUD, and neither side needs a reference to the other. Each listener decides what it shakes: the camera, itself, or the screen. A 2D listener and a 3D one answer the same broadcast, so one row can shake a level and its interface together.",
		[["channel", "String"], ["magnitude", "float"], ["seconds", "float"]],
		"if not is_inside_tree():\n\treturn\nget_tree().call_group(StringName(channel), \"shake_from_channel\", magnitude, seconds)",
		"Shake channel [b]{channel}[/b] with [b]{magnitude}[/b] for [b]{seconds}[/b] s")
	_default(sheet, "channel", "props")
	_param_desc(sheet, "channel", "Which channel to shake - a group name. Everything listening on it hears this; everything else does not.")
	_default(sheet, "magnitude", "0.5")
	_param_desc(sheet, "magnitude", "How hard: 0 to 1 for a listener shaking the camera, world units for one shaking itself, pixels for one shaking the screen.")
	_default(sheet, "seconds", "0.6")
	_param_desc(sheet, "seconds", "How long the shake lasts before it has faded to nothing.")
	_quoted_argument(sheet, "shake_channel(\"{channel}\", {magnitude}, {seconds})")
	Lib.append_function(sheet, "listen_on_channel", "Listen On Channel", "Juice 3D", "Makes this node a LISTENER: whenever that channel is shaken, this node shakes too. The channel is a group, so this row is the group the Node dock shows, joined from the sheet. The second field is what this node shakes, and it is its answer on every channel it listens on - a listener has one way of shaking, and a second row on another channel does not give it a second one.",
		[["channel", "String"], ["shakes", "String"]],
		"add_to_group(StringName(channel), true)\n_channel_shakes = shakes",
		"Listen on channel [b]{channel}[/b] and shake [b]{shakes}[/b]")
	_default(sheet, "channel", "props")
	_param_desc(sheet, "channel", "Which channel to listen on - a group name. Say it once, at the start of the scene.")
	_param_options(sheet, "shakes", ["the camera", "this node", "the screen"])
	_default(sheet, "shakes", "this node")
	_param_desc(sheet, "shakes", "What this node moves when the channel speaks: the camera the player looks through, this node itself, or the screen's colour channels.")
	_quoted_argument(sheet, "listen_on_channel(\"{channel}\", \"{shakes}\")")
	Lib.append_function(sheet, "stop_listening_on_channel", "Stop Listening On Channel", "Juice 3D", "Takes this node off a channel: it stops hearing that channel's shakes and settles back to the pose it was found in. Every other channel it listens on is left alone.",
		[["channel", "String"]],
		"if is_in_group(StringName(channel)):\n\tremove_from_group(StringName(channel))\n_channel_put_back()",
		"Stop listening on channel [b]{channel}[/b]")
	_default(sheet, "channel", "props")
	_param_desc(sheet, "channel", "Which channel to stop hearing.")
	_quoted_argument(sheet, "stop_listening_on_channel(\"{channel}\")")

	# The pack's hero verbs: starred + bold at the top of their picker section.
	Lib.verb_sentences(sheet, {
		"chromatic_kick": "Chromatic kick at [b]{strength}[/b] for [b]{seconds}[/b] s",
		"fov_punch": "Punch FOV by [b]{amount}[/b]",
		"shake": "Shake at [b]{strength}[/b]",
	})
	Lib.feature_verbs(sheet, ["shake", "fov_punch", "chromatic_kick"])
	return Lib.save_pack(sheet, "res://eventsheet_addons/juice_3d/juice_3d_behavior")


## The CHANNEL half of the pack: how a broadcast arrives, what a listener moves when it does, and
## how the node is handed back the frame the shake runs out. The twin of the 2D pack's own, which
## is why the method name a broadcast reaches, the three words a listener answers with and the
## fading are spelled identically: one Shake Channel row must reach a lamp in the level and a panel
## on the interface and shake both the same way. What differs is the only thing that can - a 3D host
## is moved in three axes, and the pose it is handed back is a Vector3.
static func _channel_lines() -> PackedStringArray:
	return PackedStringArray([
		"# --- Channels: a shake said once, and heard by everything listening ---",
		"#",
		"# A CHANNEL IS A GROUP. Nothing is invented here: Shake Channel is one call_group, a listener is",
		"# a node in that group, and the Node dock already shows which groups a node is in. That is why a",
		"# collapse can reach every hanging lamp in a level without a single reference between them.",
		"",
		"## Channel target word: shake the camera the player looks through.",
		"const CHANNEL_SHAKE_CAMERA: String = \"the camera\"",
		"## Shake target word: shake the node itself.",
		"const CHANNEL_SHAKE_NODE: String = \"this node\"",
		"## Shake target word: shake the whole screen.",
		"const CHANNEL_SHAKE_SCREEN: String = \"the screen\"",
		"",
		"# One answer per node rather than one per",
		"# channel: a lamp that rattles for the quake channel and the truck channel rattles the same way,",
		"# and a node that wants to do two different things is two nodes.",
		"## Which shake target this listener answers with - the camera, this node or the screen - for every channel.",
		"var _channel_shakes: String = CHANNEL_SHAKE_CAMERA",
		"",
		"## Strength of the channel shake in progress; the camera reads it as trauma from 0 to 1.",
		"var _channel_amount: float = 0.0",
		"## Total seconds of the channel effect in progress.",
		"var _channel_span: float = 0.0",
		"## Seconds left on the channel effect.",
		"var _channel_left: float = 0.0",
		"## Offset to settle back to when the channel effect ends.",
		"var _channel_rest: Vector3 = Vector3.ZERO",
		"## True while a channel effect is moving the host.",
		"var _channel_driving: bool = false",
		"",
		"## What a broadcast arrives as. call_group reaches this by name, so the method's NAME is the",
		"## contract between a Shake Channel row and every listener - spelled the same in both Juice",
		"## packs, so one broadcast reaches a 3D prop and a 2D panel alike.",
		"##",
		"## The accessibility dial is applied HERE for the two shakes this node draws itself, and NOT for",
		"## the camera: the camera mixer applies it once already, and applying it twice would square it.",
		"## @ace_hidden",
		"func shake_from_channel(magnitude: float, seconds: float) -> void:",
		"\tif _channel_shakes == CHANNEL_SHAKE_SCREEN:",
		"\t\tchromatic_shake(magnitude * maxf(float(Engine.get_meta(\"effect_strength\", 1.0)), 0.0), seconds, \"reducing\", -1.0)",
		"\t\treturn",
		"\tif _channel_shakes == CHANNEL_SHAKE_CAMERA:",
		"\t\t_channel_amount = maxf(magnitude, 0.0)",
		"\telse:",
		"\t\t_channel_amount = maxf(magnitude, 0.0) * maxf(float(Engine.get_meta(\"effect_strength\", 1.0)), 0.0)",
		"\t_channel_span = maxf(seconds, 0.0001)",
		"\t_channel_left = _channel_span",
		"\tset_process(true)",
		"",
		"## One frame of a channel shake. A camera listener holds the trauma the mixer already reads up",
		"## to what the channel asked for, so the two never draw two shakes over each other; a node",
		"## listener rides the same noise around the pose it was found in. Both fade to nothing over the",
		"## time the broadcast named, and the node is put back the frame it runs out.",
		"## @ace_hidden",
		"func _channel_tick(delta: float) -> void:",
		"\tif _channel_left <= 0.0:",
		"\t\tif _channel_driving:",
		"\t\t\t_channel_put_back()",
		"\t\treturn",
		"\t_channel_left = maxf(_channel_left - delta, 0.0)",
		"\tvar fade: float = clampf(_channel_left / maxf(_channel_span, 0.0001), 0.0, 1.0)",
		"\tif _channel_shakes == CHANNEL_SHAKE_CAMERA:",
		"\t\ttrauma = maxf(trauma, clampf(_channel_amount * fade, 0.0, 1.0))",
		"\t\treturn",
		"\tif not (host is Node3D):",
		"\t\t_channel_left = 0.0",
		"\t\treturn",
		"\tif _noise == null:",
		"\t\t_noise = FastNoiseLite.new()",
		"\t\t_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH",
		"\t\t_noise.frequency = 1.0",
		"\t\t_noise.seed = randi()",
		"\tif not _channel_driving:",
		"\t\t_channel_driving = true",
		"\t\t_channel_rest = (host as Node3D).position",
		"\tvar t: float = (_channel_span - _channel_left) * shake_frequency",
		"\tvar offset: Vector3 = Vector3(_noise.get_noise_2d(t, 300.0), _noise.get_noise_2d(300.0, t), _noise.get_noise_2d(t, t))",
		"\t(host as Node3D).position = _channel_rest + offset * _channel_amount * fade",
		"\tif _channel_left <= 0.0:",
		"\t\t_channel_put_back()",
		"",
		"## Hands the node back exactly as it was found, and forgets the shake. Called when a shake runs",
		"## out and when a listener leaves the channel, so nothing is ever left displaced.",
		"## @ace_hidden",
		"func _channel_put_back() -> void:",
		"\tif _channel_driving and host is Node3D:",
		"\t\t(host as Node3D).position = _channel_rest",
		"\t_channel_driving = false",
		"\t_channel_amount = 0.0",
		"\t_channel_span = 0.0",
		"\t_channel_left = 0.0",
		"",
		"## Whether a channel shake is still costing anything - what the parking check asks.",
		"## @ace_hidden",
		"func _channel_busy() -> bool:",
		"\treturn _channel_left > 0.0 or _channel_driving"
	])


## Pre-fills the last-appended ACE's parameter default, so the dialog opens with a usable value
## (authoring-time metadata only - defaults never appear in the compiled .gd).
static func _default(sheet: EventSheetResource, param_id: String, value: String) -> void:
	var fn: EventFunction = sheet.functions[sheet.functions.size() - 1]
	for parameter: ACEParam in fn.params:
		if parameter.id == param_id:
			parameter.default_value = value


## Sets the help text on the last-appended ACE's parameter - the line the params dialog shows under
## the field. It is also what CARRIES the starting value into the shipped pack: the emitter writes a
## parameter's default only on the one-line @ace_param form, and only a parameter that has something
## to say gets that form. So a row whose default matters says what the field is for.
static func _param_desc(sheet: EventSheetResource, param_id: String, help: String) -> void:
	var fn: EventFunction = sheet.functions[sheet.functions.size() - 1]
	for parameter: ACEParam in fn.params:
		if parameter.id == param_id:
			parameter.description = help
			parameter.desc = help


## Sets the dropdown options[] on the last-appended ACE's parameter (append_function only sets
## id+type), so e.g. the chromatic shake's mode becomes a reducing/constant picker instead of a
## plain text field.
static func _param_options(sheet: EventSheetResource, param_id: String, choices: Array) -> void:
	var typed: Array[String] = []
	for choice: Variant in choices:
		typed.append(str(choice))
	var fn: EventFunction = sheet.functions[sheet.functions.size() - 1]
	for parameter: ACEParam in fn.params:
		if parameter.id == param_id:
			parameter.options = typed


## A dropdown key is inserted into the call verbatim, so a String argument picked from a list of words
## has to carry its own quotes in the TEMPLATE - a quoted key does not survive the annotation round
## trip (the emitter wraps it again and the scanner strips one pair back off). The call prefix is the
## pack's own class name, the same one the automatic template uses.
static func _quoted_argument(sheet: EventSheetResource, call: String) -> void:
	var fn: EventFunction = sheet.functions[sheet.functions.size() - 1]
	fn.codegen_template_override = "$%s.%s" % [sheet.custom_class_name, call]


## The lines that let a Juice Player play its cards through this node: the call it makes for each card, the one
## that opens a play, the one that ends it, and what they need. The numbers a no-flashing player is held to are the
## 2D Juice node's own (a test holds the two together), written here because this pack must work when only its own
## folder is added to a project. The Screen FX lookup is the shared one in the library of builder lines.
static func _step_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray([
		"# --- Cards played through this node: what a Juice Player calls ---",
		"#",
		"# A Juice Player beside this node plays its shake, zoom, punch, flash, hitstop, slowmo and screen cards through",
		"# moment_step, the call the 2D Juice node answers too. Each word has its meaning over a 3D view: zoom is the",
		"# field of view, punch is the scale of the Node3D, flash tints a 3D sprite or label and otherwise the whole",
		"# screen. A scene that holds BOTH Juice nodes beside a player keeps playing through the 2D one.",
		"",
		"## Highest amount a card may reach while no flashing is on, from 0 to 1. The 2D Juice node holds its cards to the same number.",
		"const STEP_FLASH_CEILING: float = 0.3",
		"## Shortest a card may last while no flashing is on, in seconds.",
		"const STEP_FLASH_FLOOR_SECONDS: float = 0.4",
		"## The least an effect lasts when its card asks for nothing, in seconds.",
		"const STEP_NATURAL_SECONDS: float = 0.05",
		"## The step words whose amount is how much of something a player SEES: only these are held to the ceiling.",
		"const STEP_AMPLITUDE_VERBS: PackedStringArray = [\"shake\", \"flash\", \"punch\", \"shockwave\",",
		"\t\t\"chromatic\", \"pulse\", \"hold\"]",
		"",
		"## True while a hit stop is freezing time.",
		"var _hitstop_active: bool = false",
		"## Time scale to put back when the hit stop ends.",
		"var _hitstop_prev_scale: float = 1.0",
		"## The tween that holds a slowmo and eases the time scale back to normal.",
		"var _slowmo_tween: Tween = null",
		"## The tween bringing the field of view to a zoom card's value.",
		"var _zoom_tween: Tween = null",
		"## The tween springing the host's scale back after a punch.",
		"var _punch_scale_tween: Tween = null",
		"## The tween fading a flash away, on the host's tint or on the whole screen.",
		"var _flash_tween: Tween = null",
		"## The tint a flash on the host fades back to.",
		"var _flash_rest: Color = Color.WHITE",
		"## True while a flash is washing the whole screen rather than tinting the host.",
		"var _flash_on_screen: bool = false",
		"## What each Juice Player's play first found, by player: the field of view, the scale, the tint and the time scale.",
		"var _step_rest: Dictionary = {}",
		"## What each Juice Player's play leaves behind when it is stopped: where its cards would have put each value.",
		"var _step_ends: Dictionary = {}",
		"",
	])
	lines.append_array(PackedStringArray([
		"## The Screen FX a Juice Player beside this node has chosen, while it plays a card here.",
		"## @ace_hidden",
		"var screen_fx: CanvasLayer = null",
		"",
	]))
	lines.append_array(Lib.juice_screen_fx_declaration_lines())
	lines.append_array(PackedStringArray([
		"",
		"## Whether this node plays only when no other Juice node sits beside the Juice Player. It does: a scene with a",
		"## Juice node for 2D beside the player plays through that one, as it always did.",
		"## @ace_hidden",
		"func yields_to_other_juice() -> bool:",
		"\treturn true",
		"",
		"## The field of view that shows a view a percent closer (100 is no change, 110 a tenth closer), measured on the",
		"## size of the view the way a lens zooms.",
		"## @ace_hidden",
		"static func fov_for_zoom(fov: float, percent: float) -> float:",
		"\tif percent <= 0.0:",
		"\t\treturn fov",
		"\treturn clampf(rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * (100.0 / percent))), 1.0, 179.0)",
		"",
		"## What an amount really becomes: scaled by the strength of the play, then held under the ceiling while no flashing is on.",
		"## @ace_hidden",
		"func _step_allowed(amount: float, strength: float) -> float:",
		"\tvar wanted: float = amount * maxf(strength, 0.0)",
		"\tif bool(Engine.get_meta(NO_FLASHING_META, false)):",
		"\t\treturn clampf(wanted, -STEP_FLASH_CEILING, STEP_FLASH_CEILING)",
		"\treturn wanted",
		"",
		"## And what a time really becomes: never quicker than the floor while no flashing is on.",
		"## @ace_hidden",
		"func _step_seconds(seconds: float) -> float:",
		"\tif bool(Engine.get_meta(NO_FLASHING_META, false)):",
		"\t\treturn maxf(seconds, STEP_FLASH_FLOOR_SECONDS)",
		"\treturn maxf(seconds, 0.0)",
		"",
		"## Plays ONE card: the same call, with the same five arguments, the 2D Juice node answers to.",
		"## @ace_hidden",
		"func moment_step(verb: String, amount: float, effect: String, seconds: float, strength: float) -> void:",
		"\tvar word: String = verb.strip_edges().to_lower()",
		"\tvar named: String = effect.strip_edges().to_lower()",
		"\tvar span: float = maxf(seconds, 0.0)",
		"\tif STEP_AMPLITUDE_VERBS.has(word):",
		"\t\tamount = _step_allowed(amount, strength)",
		"\t\tspan = _step_seconds(span)",
		"\tvar screen: CanvasLayer = null",
		"\tif word == \"shockwave\" or word == \"chromatic\" or word == \"pulse\" or word == \"hold\":",
		"\t\tscreen = _moment_screen_fx()",
		"\tmatch word:",
		"\t\t\"shake\":",
		"\t\t\tshake(amount)",
		"\t\t\"hitstop\":",
		"\t\t\t_step_hitstop(span, clampf(amount, 0.0, 1.0))",
		"\t\t\"slowmo\":",
		"\t\t\t_step_slowmo(clampf(amount, 0.0, 1.0), span)",
		"\t\t\"flash\":",
		"\t\t\t_step_flash(named, amount, maxf(span, STEP_NATURAL_SECONDS))",
		"\t\t\"punch\":",
		"\t\t\tpunch_scale(amount, maxf(span, STEP_NATURAL_SECONDS))",
		"\t\t\"zoom\":",
		"\t\t\t_step_zoom(amount, maxf(span, STEP_NATURAL_SECONDS))",
		"\t\t\"shockwave\":",
		"\t\t\tif screen != null:",
		"\t\t\t\tscreen.call(\"shockwave\", _step_here(), amount)",
		"\t\t\telse:",
		"\t\t\t\t_moment_wants_screen(word)",
		"\t\t\"chromatic\":",
		"\t\t\tif screen != null:",
		"\t\t\t\tscreen.call(\"chromatic_pulse\", amount, maxf(span, STEP_NATURAL_SECONDS))",
		"\t\t\telse:",
		"\t\t\t\tchromatic_kick(amount, maxf(span, STEP_NATURAL_SECONDS))",
		"\t\t\"pulse\":",
		"\t\t\tif screen != null:",
		"\t\t\t\tscreen.call(\"pulse_post_effect\", named, amount, maxf(span, STEP_NATURAL_SECONDS))",
		"\t\t\telif named == \"vignette\":",
		"\t\t\t\tpulse_vignette(amount, Color.BLACK, maxf(span, STEP_NATURAL_SECONDS))",
		"\t\t\telse:",
		"\t\t\t\t_moment_wants_screen(word)",
		"\t\t\"hold\":",
		"\t\t\tif screen == null:",
		"\t\t\t\t_moment_wants_screen(word)",
		"\t\t\telse:",
		"\t\t\t\tif screen.has_method(\"hold_post_effect\"):",
		"\t\t\t\t\tscreen.call(\"hold_post_effect\", named, amount, span)",
		"\t\t\t\telse:",
		"\t\t\t\t\tif float(screen.call(\"post_strength\", named)) <= 0.0001:",
		"\t\t\t\t\t\tscreen.call(\"add_post_effect\", named, named, 0.0)",
		"\t\t\t\t\tscreen.call(\"fade_post_strength\", named, amount, span, 0.0)",
		"\t\t_:",
		"\t\t\tpush_warning(\"Juice 3D: no card word is called \\\"%s\\\" here.\" % word)",
		"",
		"## Where the thing that caused a card is on the screen, in pixels: the host's place seen through the camera, or the middle of the view.",
		"## @ace_hidden",
		"func _step_here() -> Vector2:",
		"\tvar cam: Camera3D = _camera()",
		"\tif cam != null and host != null and not cam.is_position_behind(host.global_position):",
		"\t\treturn cam.unproject_position(host.global_position)",
		"\tvar view: Viewport = get_viewport()",
		"\treturn view.get_visible_rect().size * 0.5 if view != null else Vector2.ZERO",
		"",
		"## @ace_hidden",
		"func _set_time_scale(scale_now: float) -> void:",
		"\tEngine.time_scale = scale_now",
		"",
		"## A hit pause: time stops (or slows to the scale given) for a few frames, then goes back to what it was. It ignores",
		"## repeat hits already mid-freeze and holds a slowmo still for the duration.",
		"## @ace_hidden",
		"func _step_hitstop(freeze_seconds: float, freeze_scale: float) -> void:",
		"\tif _hitstop_active:",
		"\t\treturn",
		"\t_hitstop_active = true",
		"\t_hitstop_prev_scale = Engine.time_scale",
		"\tvar slowmo_held: bool = _slowmo_tween != null and _slowmo_tween.is_running()",
		"\tif slowmo_held:",
		"\t\t_slowmo_tween.pause()",
		"\tEngine.time_scale = maxf(freeze_scale, 0.0)",
		"\tawait get_tree().create_timer(maxf(freeze_seconds, 0.0), true, false, true).timeout",
		"\tif not _hitstop_active:",
		"\t\treturn",
		"\t_hitstop_active = false",
		"\tEngine.time_scale = _hitstop_prev_scale",
		"\t# Only a slowmo this freeze paused is let go on: Godot reports an error when a finished tween is played.",
		"\tif slowmo_held and _slowmo_tween != null and _slowmo_tween.is_valid():",
		"\t\t_slowmo_tween.play()",
		"",
		"## Slow motion: time eases down to the scale, holds for the seconds given, and eases back. It counts in real time.",
		"## @ace_hidden",
		"func _step_slowmo(target_scale: float, hold_seconds: float) -> void:",
		"\tif _slowmo_tween != null and is_instance_valid(_slowmo_tween):",
		"\t\t_slowmo_tween.kill()",
		"\tvar tw: Tween = create_tween()",
		"\ttw.set_ignore_time_scale(true)",
		"\ttw.tween_method(_set_time_scale, Engine.time_scale, target_scale, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)",
		"\ttw.tween_interval(maxf(hold_seconds, 0.0))",
		"\ttw.tween_method(_set_time_scale, target_scale, 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)",
		"\t_slowmo_tween = tw",
		"",
		"## A flash: a 3D sprite or label is tinted towards the colour and fades back; any other host flashes the whole screen.",
		"## @ace_hidden",
		"func _step_flash(tint_word: String, amount: float, span: float) -> void:",
		"\tvar tint: Color = Color.from_string(tint_word, Color.WHITE)",
		"\tvar share: float = clampf(amount, 0.0, 1.0)",
		"\tvar fading: bool = _flash_tween != null and is_instance_valid(_flash_tween) and _flash_tween.is_running()",
		"\tif fading:",
		"\t\t_flash_tween.kill()",
		"\tif host is SpriteBase3D or host is Label3D:",
		"\t\tif not fading or _flash_on_screen:",
		"\t\t\t_flash_rest = host.modulate",
		"\t\t_flash_on_screen = false",
		"\t\thost.modulate = _flash_rest.lerp(Color(tint.r, tint.g, tint.b, _flash_rest.a), share)",
		"\t\t_flash_tween = create_tween()",
		"\t\t_flash_tween.tween_property(host, \"modulate\", _flash_rest, span)",
		"\telse:",
		"\t\tset_screen_tint(tint, share * 0.5)",
		"\t\tif _tint_rect != null:",
		"\t\t\t_flash_on_screen = true",
		"\t\t\t_flash_tween = create_tween()",
		"\t\t\t_flash_tween.tween_property(_tint_rect, \"color:a\", 0.0, span)",
		"",
		"## A zoom: the field of view narrows to show the view this percent closer, and stays there until the play is put back.",
		"## @ace_hidden",
		"func _step_zoom(percent: float, span: float) -> void:",
		"\tvar cam: Camera3D = _camera()",
		"\tif cam == null or percent <= 0.0:",
		"\t\treturn",
		"\t_unapply()",
		"\tzoom_fov_to(fov_for_zoom(cam.fov, percent), span)",
		"",
		"## A Juice Player is opening a play: write down, ONCE for that player, what the cards will touch is worth now",
		"## (the first value is the one a Restore puts back), and what each will be worth when the cards have run.",
		"## @ace_hidden",
		"func juice_player_began(key: String, steps: Array) -> void:",
		"\tvar kept: Dictionary = _step_rest.get(key, {})",
		"\tvar ends: Dictionary = {}",
		"\tvar cam: Camera3D = _camera()",
		"\tvar tinted: bool = host is SpriteBase3D or host is Label3D",
		"\tfor step: Variant in steps:",
		"\t\tif not (step is Dictionary):",
		"\t\t\tcontinue",
		"\t\tvar card: Dictionary = step as Dictionary",
		"\t\tmatch str(card.get(\"verb\", \"\")).strip_edges().to_lower():",
		"\t\t\t\"zoom\":",
		"\t\t\t\tif cam != null:",
		"\t\t\t\t\tif not kept.has(\"fov\"):",
		"\t\t\t\t\t\tkept[\"fov\"] = cam.fov - _applied_fov",
		"\t\t\t\t\tends[\"fov\"] = fov_for_zoom(float(ends.get(\"fov\", kept[\"fov\"])), float(card.get(\"amount\", 100.0)))",
		"\t\t\t\"punch\":",
		"\t\t\t\tif host is Node3D:",
		"\t\t\t\t\tkept[\"scale\"] = _base_scale3",
		"\t\t\t\t\tends[\"scale\"] = _base_scale3",
		"\t\t\t\"flash\":",
		"\t\t\t\tif tinted:",
		"\t\t\t\t\tif not kept.has(\"tint\"):",
		"\t\t\t\t\t\tkept[\"tint\"] = _flash_rest if _flash_tween != null and is_instance_valid(_flash_tween) and _flash_tween.is_running() else host.modulate",
		"\t\t\t\t\tends[\"tint\"] = kept[\"tint\"]",
		"\t\t\t\"hitstop\", \"slowmo\":",
		"\t\t\t\tif not kept.has(\"time\"):",
		"\t\t\t\t\tkept[\"time\"] = Engine.time_scale",
		"\t\t\t\tends[\"time\"] = 1.0",
		"\t\t\t\"chromatic\", \"pulse\":",
		"\t\t\t\tkept[\"screen\"] = true",
		"\t\t\t\tends[\"screen\"] = true",
		"\t_step_rest[key] = kept",
		"\t_step_ends[key] = ends",
		"",
		"## A Juice Player stopped (put_back false) or restored (put_back true): every effect its cards set going on this node",
		"## ends now, whether or not the list has finished walking. A value lands where the cards would have left it, or goes",
		"## back to the first value the player saw. The shakes end either way.",
		"## @ace_hidden",
		"func juice_player_ended(key: String, put_back: bool) -> void:",
		"\tstop_position_shake()",
		"\tif trauma > 0.0 or _shaking:",
		"\t\tstop_shake()",
		"\tif _chroma_shake_active:",
		"\t\tstop_chromatic_shake()",
		"\tvar values: Dictionary = _step_rest.get(key, {}) if put_back else _step_ends.get(key, {})",
		"\tif values.has(\"time\"):",
		"\t\tif _slowmo_tween != null and is_instance_valid(_slowmo_tween):",
		"\t\t\t_slowmo_tween.kill()",
		"\t\t_slowmo_tween = null",
		"\t\t_hitstop_active = false",
		"\t\tEngine.time_scale = float(values[\"time\"])",
		"\tif values.has(\"fov\"):",
		"\t\tif _zoom_tween != null and is_instance_valid(_zoom_tween):",
		"\t\t\t_zoom_tween.kill()",
		"\t\tvar cam: Camera3D = _camera()",
		"\t\tif cam != null:",
		"\t\t\t_unapply()",
		"\t\t\tcam.fov = clampf(float(values[\"fov\"]), 1.0, 179.0)",
		"\tif values.has(\"scale\") and host is Node3D:",
		"\t\tif _punch_scale_tween != null and is_instance_valid(_punch_scale_tween):",
		"\t\t\t_punch_scale_tween.kill()",
		"\t\t(host as Node3D).scale = values[\"scale\"]",
		"\tif values.has(\"tint\") and (host is SpriteBase3D or host is Label3D):",
		"\t\tif _flash_tween != null and is_instance_valid(_flash_tween):",
		"\t\t\t_flash_tween.kill()",
		"\t\thost.modulate = values[\"tint\"]",
		"\tif values.has(\"screen\"):",
		"\t\t_step_clear_screen()",
		"\tif _flash_on_screen and _flash_tween != null and is_instance_valid(_flash_tween):",
		"\t\t_flash_tween.kill()",
		"\t\t_flash_on_screen = false",
		"\t\tclear_screen_tint()",
		"\tif put_back:",
		"\t\t_step_rest.erase(key)",
		"\t_step_ends.erase(key)",
		"",
		"## Ends a vignette pulse and a chromatic kick on the spot, so the screen is clear.",
		"## @ace_hidden",
		"func _step_clear_screen() -> void:",
		"\tif _fx_material == null:",
		"\t\treturn",
		"\tif _vignette_tween != null and _vignette_tween.is_valid():",
		"\t\t_vignette_tween.kill()",
		"\tif _chroma_tween != null and _chroma_tween.is_valid():",
		"\t\t_chroma_tween.kill()",
		"\t_fx_material.set_shader_parameter(\"vignette_strength\", 0.0)",
		"\t_fx_material.set_shader_parameter(\"chroma_strength\", 0.0)",
		"\t_fx_update_visibility()",
		"",
	]))
	lines.append_array(Lib.juice_screen_fx_function_lines())
	return lines


## The code of one block of this pack, as the GDScript it becomes.
const POSITION_SHAKE_CODE: String = r"""# --- Position Shake: an object's own position, shaken and put back ---
# A Position Shake moves ONLY the position of a node - never the camera, the rotation or the scale. It is an offset that is
# added to the position when a frame is built and taken off again once that frame has been drawn, so the object is at its own
# place for every script and every physics step, ends exactly where it would have been, and keeps whatever motion it had.
# Two shakes at once add. A Punch Position at the same time still works.

## The position shakes running now: the node each one moves, how hard, how long, the shape, the weights and the jump it is on.
var _position_shakes: Array[Dictionary] = []

## What is added to each node's position right now, by node: the offset and the position it was left at, so it can be taken off again.
var _position_added: Dictionary = {}

## Whether the draw hook that takes the offsets off is connected.
var _position_hooked: bool = false

## How many times a second a position shake jumps to a new place when nothing says otherwise.
const POSITION_SHAKE_JUMPS: float = 30.0

## @ace_action
## @ace_name("Shake Position")
## @ace_description("Shakes ONLY the position of the 3D object this node is on - not the camera, not its rotation or its size - for exactly this long, then puts it back where it was. Jitter, tremble, rumble or wobble a sprite, a door, a button or a crate. Fade in rises from nothing, Fade out dies away, and a Curve you drew can be the shape. Weights let it shake sideways only (Y weight 0, Z weight 0). The amount is in metres. It adds to a Position Shake already running, and Stop Position Shake ends it.")
## @ace_display_template("Shake position by [b]{amount}[/b] m for [b]{seconds}[/b] s, fade in [b]{fade_in}[/b], fade out [b]{fade_out}[/b]")
## @ace_param(amount, default: 0.1, desc: "How far the object may move from where it is, in metres, at the strongest moment.")
## @ace_param(seconds, default: 0.4, desc: "How long the shake lasts.")
## @ace_param(fade_in, default: false, desc: "On: the shake rises from nothing to the amount.")
## @ace_param(fade_out, default: true, desc: "On: the shake dies away to nothing by the end.")
## @ace_param(curve, default: null, desc: "Optional Curve file that is the shape of the shake instead of the two ticks.")
## @ace_param(x_weight, default: 1.0, desc: "How much of the amount it moves sideways. 0 shakes up and down only.")
## @ace_param(y_weight, default: 1.0, desc: "How much of the amount it moves up and down. 0 shakes sideways only.")
## @ace_param(z_weight, default: 1.0, desc: "How much of the amount it moves towards and away from the camera. 0 keeps it on its own plane.")
## @ace_param(jumps_per_second, default: 30.0, desc: "How many times a second it jumps to a new place. Lower is a slow rumble, higher a buzz.")
## @ace_codegen_template("$Juice3DBehavior.shake_position({amount}, {seconds}, {fade_in}, {fade_out}, {curve}, {x_weight}, {y_weight}, {z_weight}, {jumps_per_second})")
## Shakes the position of the 3D object this node is on, for `seconds`, by up to `amount` metres, then puts it back exactly.
func shake_position(amount: float = 0.1, seconds: float = 0.4, fade_in: bool = false, fade_out: bool = true, curve: Curve = null, x_weight: float = 1.0, y_weight: float = 1.0, z_weight: float = 1.0, jumps_per_second: float = 30.0) -> void:
	shake_position_on(host, amount, seconds, fade_in, fade_out, curve, Vector3(x_weight, y_weight, z_weight), jumps_per_second, 1.0)

## The same shake on any 3D node, scaled by `at_strength` (how a Juice Player card passes its strength). The
## effect-strength dial scales the amount, and while no flashing is on the amount is held under the ceiling and the time over
## the floor, so a player who asked for calm gets a calmer shake and not a jitter strobe. `weights` is how much of the amount
## goes along x, y and z. Gives back true when it took the shake, false when the node is not one it can shake.
## @ace_hidden
func shake_position_on(node: Node, amount: float, seconds: float, fade_in: bool = false, fade_out: bool = true,
		curve: Curve = null, weights: Vector3 = Vector3.ONE, jumps_per_second: float = POSITION_SHAKE_JUMPS, at_strength: float = 1.0) -> bool:
	if not (node is Node3D) or amount <= 0.0 or at_strength <= 0.0:
		return false
	var size: float = amount * at_strength * maxf(float(Engine.get_meta("effect_strength", 1.0)), 0.0)
	if bool(Engine.get_meta(NO_FLASHING_META, false)):
		size *= STEP_FLASH_CEILING
	_position_shakes.append({"node": node, "amount": size, "seconds": maxf(_step_seconds(seconds), STEP_NATURAL_SECONDS),
		"elapsed": 0.0, "fade_in": fade_in, "fade_out": fade_out, "curve": curve, "x": weights.x, "y": weights.y, "z": weights.z,
		"rate": maxf(jumps_per_second, 0.1), "jump": -1, "way": Vector3.ZERO})
	_position_hook()
	set_process(true)
	return true

## @ace_action
## @ace_name("Stop Position Shake")
## @ace_description("Ends every Position Shake on this node at once and puts the shaken objects back where they were.")
## @ace_codegen_template("$Juice3DBehavior.stop_position_shake()")
## Ends every position shake this node has going and puts each shaken object back where it was.
func stop_position_shake() -> void:
	_position_shakes.clear()
	_position_take_off()
	_position_unhook()

## Whether any position shake is still going, for the tick's parking check.
## @ace_hidden
func _position_busy() -> bool:
	return not _position_shakes.is_empty()

## Connects the draw hook and the exit hook the first time a shake starts.
## @ace_hidden
func _position_hook() -> void:
	if _position_hooked:
		return
	_position_hooked = true
	RenderingServer.frame_post_draw.connect(_position_take_off)
	if not tree_exiting.is_connected(_position_end):
		tree_exiting.connect(_position_end)

## Lets the hooks go once nothing is shaking.
## @ace_hidden
func _position_unhook() -> void:
	if not _position_hooked:
		return
	_position_hooked = false
	if RenderingServer.frame_post_draw.is_connected(_position_take_off):
		RenderingServer.frame_post_draw.disconnect(_position_take_off)

## This node is leaving the scene: nothing it shook may be left displaced.
## @ace_hidden
func _position_end() -> void:
	_position_shakes.clear()
	_position_take_off()
	_position_unhook()

## Takes every offset off its node. If something put the node back on its own place meanwhile (a script that sets the position
## outright), there is nothing left to take off.
## @ace_hidden
func _position_take_off() -> void:
	for node: Variant in _position_added.keys():
		var held: Dictionary = _position_added[node]
		if is_instance_valid(node):
			var now: Vector3 = (node as Node3D).position
			var added: Vector3 = held["added"]
			if now == (held["left"] as Vector3):
				(node as Node3D).position = held["base"]
			elif not now.is_equal_approx((held["left"] as Vector3) - added):
				(node as Node3D).position = now - added
	_position_added.clear()

## One frame of every position shake: the old offsets come off, the clocks move on, and the new offsets go on. Called from
## the tick, so the position is the last thing written to the object before it is drawn.
## @ace_hidden
func _position_shake_step(delta: float) -> void:
	_position_take_off()
	if _position_shakes.is_empty():
		_position_unhook()
		return
	var sums: Dictionary = {}
	for at: int in range(_position_shakes.size() - 1, -1, -1):
		var one: Dictionary = _position_shakes[at]
		var node: Node = one["node"] as Node
		one["elapsed"] = float(one["elapsed"]) + delta
		var span: float = float(one["seconds"])
		if not is_instance_valid(node) or float(one["elapsed"]) >= span:
			_position_shakes.remove_at(at)
			continue
		var jump: int = int(floor(float(one["elapsed"]) * float(one["rate"])))
		if jump != int(one["jump"]):
			one["jump"] = jump
			one["way"] = Vector3(randf_range(-1.0, 1.0) * float(one["x"]), randf_range(-1.0, 1.0) * float(one["y"]), randf_range(-1.0, 1.0) * float(one["z"]))
		var level: float = float(one["amount"]) * _shake_shape(float(one["elapsed"]) / span, bool(one["fade_in"]), bool(one["fade_out"]), one["curve"] as Curve)
		sums[node] = (sums.get(node, Vector3.ZERO) as Vector3) + (one["way"] as Vector3) * level
	for node: Variant in sums.keys():
		var offset: Vector3 = sums[node]
		var now: Vector3 = (node as Node3D).position
		(node as Node3D).position = now + offset
		_position_added[node] = {"added": offset, "left": now + offset, "base": now}
	if _position_shakes.is_empty():
		_position_unhook()"""


## The code of the timed shakes of this pack, as the GDScript it becomes.
const TIMED_SHAKE_CODE: String = r"""# --- Timed shakes: a shake that lasts the Seconds it was given and has a shape ---
# Shake adds trauma, which fades at Shake Decay whatever length a card says; a timed shake lasts exactly its length and has a
# shape (fade in, fade out, both, neither, or a curve). The shape is applied to the amount BEFORE the camera mixer squares
# it, timed shakes add to the trauma and to each other up to the same top of 1, and only the trauma decays.

## The timed shakes running now: the amount, the length, the clock and the shape of each.
var _timed_shakes: Array[Dictionary] = []

## What the camera mixer drew its shake with on the last frame, before squaring: the trauma plus every timed shake, held to 1.
var _shake_level: float = 0.0

## Starts one timed shake of `amount` that lasts `seconds` (never under a twentieth of a second) with the shape the two ticks
## and the curve ask for. A curve is the shape on its own and the ticks are not read.
## @ace_hidden
func _start_timed_shake(amount: float, seconds: float, fade_in: bool, fade_out: bool, curve: Curve) -> void:
	if amount <= 0.0:
		return
	_timed_shakes.append({"amount": amount, "seconds": maxf(seconds, STEP_NATURAL_SECONDS), "elapsed": 0.0,
		"fade_in": fade_in, "fade_out": fade_out, "curve": curve})
	set_process(true)

## Shakes the camera for `seconds` at `amount` (0 to 1) with the shape the two ticks and the curve ask for. The strength
## scales the amount, and while no flashing is on the amount is held under the ceiling and the time over the floor.
## @ace_hidden
func shake_timed(amount: float, seconds: float, fade_in: bool = false, fade_out: bool = true, curve: Curve = null, at_strength: float = 1.0) -> void:
	_start_timed_shake(_step_allowed(amount, at_strength), _step_seconds(seconds), fade_in, fade_out, curve)

## Plays a Shake card that holds a tick or a curve: reads the card and calls shake_timed. The Juice Player calls this by
## name when it finds it here.
## @ace_hidden
func shake_from_card(card: Dictionary, strength: float) -> void:
	var held: Variant = card.get("curve", "")
	var curve: Curve = held as Curve if held is Curve else null
	var kept: String = "" if held is Curve else str(held).strip_edges()
	if curve == null and not kept.is_empty():
		curve = load(kept) as Curve if ResourceLoader.exists(kept) else null
	if curve == null and not kept.is_empty():
		push_warning("Juice 3D: a Shake card keeps the curve \"%s\", which is no Curve file now, so it shakes with its ticks instead." % kept)
	shake_timed(float(card.get("amount", 1.0)), float(card.get("seconds", 0.0)), bool(card.get("fade_in", false)), bool(card.get("fade_out", false)), curve, strength)

## Moves every timed shake on by one frame and gives back the level they add to the trauma. A shake that has run its whole
## length is let go, and the ones left keep their own clocks.
## @ace_hidden
func _tick_timed_shakes(delta: float) -> float:
	var level: float = 0.0
	for at: int in range(_timed_shakes.size() - 1, -1, -1):
		var one: Dictionary = _timed_shakes[at]
		one["elapsed"] = float(one["elapsed"]) + delta
		var span: float = float(one["seconds"])
		if float(one["elapsed"]) >= span:
			_timed_shakes.remove_at(at)
			continue
		level += float(one["amount"]) * _shake_shape(float(one["elapsed"]) / span, bool(one["fade_in"]), bool(one["fade_out"]), one["curve"] as Curve)
	return level

## The share of its amount a timed shake has `through` its length (0 at the first frame, 1 at the last): the same shape the
## Juice pack draws. Fade out falls from the full amount to nothing, Fade in rises from nothing, both swell and die away, and
## a curve is the shape on its own.
## @ace_hidden
static func _shake_shape(through: float, fade_in: bool, fade_out: bool, curve: Curve = null) -> float:
	var t: float = clampf(through, 0.0, 1.0)
	if curve != null and curve.point_count > 0:
		return maxf(curve.sample(lerpf(curve.min_domain, curve.max_domain, t)), 0.0)
	if fade_in and fade_out:
		return 1.0 - absf(2.0 * t - 1.0)
	if fade_in:
		return t
	if fade_out:
		return 1.0 - t
	return 1.0

## What the camera mixer drew its shake with on the last frame, before squaring.
## @ace_hidden
func shake_level() -> float:
	return _shake_level"""

# @ace_tags(camera, juice)
# @ace_category("Juice")
# @ace_expose_all(node)
# @ace_version(1.0.0)
@tool
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceBehavior
extends Node
## Game feel from event rows: screenshake, recoil, head bob, zoom, squash and stretch, slowmo, hitstop, damage flash and blink, punch transforms, ghost trails, screen FX (vignette, chromatic kick, speed lines), varied one-shot audio, and eased score tickers in one behavior. Camera effects find the active Camera2D on their own, and every effect is fire-and-forget with an On Finished trigger so you can chain the next beat.
##
## Changes on its parent: position.

# @ace_hidden
## The node this behavior acts on. Empty: its parent.
@export var acts_on: CanvasItem = null

## The node this behavior acts on (Acts on, or else its parent). Required host: CanvasItem.
var host: CanvasItem = null

func _enter_tree() -> void:
	host = acts_on if acts_on != null else get_parent() as CanvasItem
	if host == null:
		push_warning("Juice Behavior needs a CanvasItem: put it under one, or set Acts on. This one is at " + str(get_path()) + ".")

@warning_ignore("unused_private_class_variable")
# @ace_hidden
## Plays in the editor. Your scene is not changed.
@export_tool_button("Preview", "Play") var _preview_start_button: Callable = _preview_start

@warning_ignore("unused_private_class_variable")
# @ace_hidden
## Plays in the editor. Your scene is not changed.
@export_tool_button("Stop preview", "Stop") var _preview_stop_button: Callable = _preview_stop

@warning_ignore("unused_private_class_variable")
# @ace_hidden
## Sets the effect off in the editor. Your scene is not changed.
@export_tool_button("Nudge", "ToolMove") var _preview_nudge_button: Callable = _preview_nudge

## The Engine meta key every previewing behaviour shares for its table of rest values, one entry per host.
const _PREVIEW_TABLE_META: String = "_eventsheets_previews"

## The key of a table entry's remembered rest values.
const _PREVIEW_REST: String = "rest"

## The key of a table entry's count of behaviours previewing on that host.
const _PREVIEW_USERS: String = "users"

## The key of a table entry's host values as the preview last left them, to tell a hand edit from the preview's own writes.
const _PREVIEW_SEEN: String = "seen"

## The Engine meta key that holds the editor's own low-processor setting while any preview plays, so it can be put back.
const _PREVIEW_IDLE_META: String = "_eventsheets_previews_low_processor"

## True while Preview is playing in the editor. Always false in a running game.
var _previewing: bool = false

## Counts the Preview presses, so a repeat loop from an earlier press ends.
var _preview_run: int = 0

## This behaviour's own unsaved values from when Preview started, put back on Stop.
var _preview_own: Dictionary = {}

## True when the host's values were noted since the last check for a hand edit, so the note is fresh enough to trust.
var _preview_noted: bool = false

func _validate_property(property: Dictionary) -> void:
	if property.name == "_preview_start_button" and _previewing:
		property.usage = PROPERTY_USAGE_NONE
	elif property.name == "_preview_stop_button" and not _previewing:
		property.usage = PROPERTY_USAGE_NONE

func _notification(what: int) -> void:
	if not Engine.is_editor_hint() or not _previewing:
		return
	if what == NOTIFICATION_EXIT_TREE:
		_preview_stop()
	elif what == NOTIFICATION_EDITOR_PRE_SAVE:
		_preview_keep_hand_edits()
		_preview_put_back(host, _preview_rest_of(host))
		_preview_note_seen()

static func _preview_values(node: Object, own: bool) -> Dictionary:
	var values: Dictionary = {}
	for info: Dictionary in node.get_property_list():
		var usage: int = info.usage
		var prop_name: String = info.name
		if info.type == TYPE_NIL or info.type == TYPE_CALLABLE or prop_name.contains("/") or prop_name == "script" or prop_name == "owner":
			continue
		if own:
			if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or (usage & PROPERTY_USAGE_STORAGE) or prop_name.begins_with("_preview") or prop_name == "host":
				continue
		elif not (usage & PROPERTY_USAGE_STORAGE):
			continue
		var value: Variant = node.get(prop_name)
		values[prop_name] = value.duplicate() if (value is Array or value is Dictionary) else value
	return values

static func _preview_put_back(node: Object, values: Dictionary) -> void:
	if node == null or not is_instance_valid(node):
		return
	for prop_name: String in values:
		var now: Variant = node.get(prop_name)
		var rest: Variant = values[prop_name]
		if typeof(now) != typeof(rest) or now != rest:
			node.set(prop_name, rest)

static func _preview_table() -> Dictionary:
	if not Engine.has_meta(_PREVIEW_TABLE_META):
		Engine.set_meta(_PREVIEW_TABLE_META, {})
	return Engine.get_meta(_PREVIEW_TABLE_META)

func _preview_rest_of(node: Object) -> Dictionary:
	if node == null:
		return {}
	var entry: Dictionary = _preview_table().get(node.get_instance_id(), {})
	return entry.get(_PREVIEW_REST, {})

func _preview_start() -> void:
	if not Engine.is_editor_hint() or _previewing or host == null or not is_inside_tree():
		return
	var table: Dictionary = _preview_table()
	var key: int = host.get_instance_id()
	if table.has(key):
		_preview_put_back(host, table[key][_PREVIEW_REST])
		table[key][_PREVIEW_USERS] += 1
	else:
		table[key] = {_PREVIEW_REST: _preview_values(host, false), _PREVIEW_USERS: 1}
	_preview_own = _preview_values(self, true)
	_previewing = true
	_preview_run += 1
	notify_property_list_changed()
	_preview_kick()
	_preview_watch_begin()

## Starts watching for a hand edit: notes the host as it stands now, then again just before each drawn frame, and
## checks at the start of each physics and process frame, before anything has written to the host that frame.
func _preview_watch_begin() -> void:
	if not Engine.has_meta(_PREVIEW_IDLE_META):
		Engine.set_meta(_PREVIEW_IDLE_META, OS.low_processor_usage_mode)
		OS.low_processor_usage_mode = false
	_preview_note_seen()
	var tree: SceneTree = get_tree()
	if not RenderingServer.frame_pre_draw.is_connected(_preview_note_seen):
		RenderingServer.frame_pre_draw.connect(_preview_note_seen)
	if tree != null and not tree.physics_frame.is_connected(_preview_watch):
		tree.physics_frame.connect(_preview_watch)
	if tree != null and not tree.process_frame.is_connected(_preview_watch):
		tree.process_frame.connect(_preview_watch)

func _preview_watch_end() -> void:
	_preview_noted = false
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if RenderingServer.frame_pre_draw.is_connected(_preview_note_seen):
		RenderingServer.frame_pre_draw.disconnect(_preview_note_seen)
	if tree != null and tree.physics_frame.is_connected(_preview_watch):
		tree.physics_frame.disconnect(_preview_watch)
	if tree != null and tree.process_frame.is_connected(_preview_watch):
		tree.process_frame.disconnect(_preview_watch)

## Writes the host's values down as the preview leaves them. Taken just before a frame is drawn, it is what the
## next frame's check compares the host with.
func _preview_note_seen() -> void:
	if not is_instance_valid(host):
		return
	var entry: Dictionary = _preview_table().get(host.get_instance_id(), {})
	if entry.is_empty():
		return
	entry[_PREVIEW_SEEN] = _preview_values(host, false)
	_preview_noted = true

## Takes anything on the host that is not what the preview last left there as the host's new resting value, so
## Stop and a save keep it. Returns whether there was any. A note that has not been refreshed since the last check
## is stale and proves nothing, so then there is nothing to keep.
func _preview_keep_hand_edits() -> bool:
	if not _preview_noted or not is_instance_valid(host):
		return false
	var entry: Dictionary = _preview_table().get(host.get_instance_id(), {})
	if not entry.has(_PREVIEW_SEEN):
		return false
	var seen: Dictionary = entry[_PREVIEW_SEEN]
	var rest: Dictionary = entry.get(_PREVIEW_REST, {})
	var kept: bool = false
	for prop_name: String in seen:
		var now: Variant = host.get(prop_name)
		var before: Variant = seen[prop_name]
		if typeof(now) != typeof(before) or now != before:
			rest[prop_name] = now.duplicate() if (now is Array or now is Dictionary) else now
			kept = true
	return kept

## Runs at the start of every physics and process frame, once per drawn frame: a hand edit ends the preview and keeps the edit.
func _preview_watch() -> void:
	if not _previewing or not _preview_noted:
		return
	if _preview_keep_hand_edits():
		_preview_stop()
	_preview_noted = false

func _preview_stop() -> void:
	if not _previewing:
		return
	_preview_keep_hand_edits()
	_preview_watch_end()
	_previewing = false
	_preview_kill_tweens()
	_preview_put_back(self, _preview_own)
	var table: Dictionary = _preview_table()
	var key: int = host.get_instance_id() if host != null else 0
	if table.has(key):
		_preview_put_back(host, table[key][_PREVIEW_REST])
		table[key][_PREVIEW_USERS] -= 1
		if table[key][_PREVIEW_USERS] <= 0:
			table.erase(key)
	if table.is_empty() and Engine.has_meta(_PREVIEW_IDLE_META):
		OS.low_processor_usage_mode = Engine.get_meta(_PREVIEW_IDLE_META)
		Engine.remove_meta(_PREVIEW_IDLE_META)
	notify_property_list_changed()

func _preview_kill_tweens() -> void:
	for info: Dictionary in get_property_list():
		if not (info.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or info.name == "host":
			continue
		var held: Variant = get(info.name)
		var live_tweens: Array = []
		if held is Tween:
			live_tweens.append(held)
		elif held is Dictionary:
			live_tweens.append_array((held as Dictionary).values())
		elif held is Array:
			live_tweens.append_array(held)
		for candidate: Variant in live_tweens:
			if candidate is Tween and (candidate as Tween).is_valid():
				(candidate as Tween).kill()

func _preview_kick() -> void:
	pass

func _preview_nudge() -> void:
	_preview_start()
	if not _previewing:
		return
	punch_scale(0.4, 0.6)

# @ace_trigger
# @ace_name("On Shake Stopped")
signal shake_stopped
# @ace_trigger
# @ace_name("On Zoom Finished")
signal zoom_finished
# @ace_trigger
# @ace_name("On Squash Finished")
signal squash_finished
# @ace_trigger
# @ace_name("On Slowmo Finished")
signal slowmo_finished
# @ace_trigger
# @ace_name("On Hitstop Finished")
signal hitstop_finished
# @ace_trigger
# @ace_name("On Tilt Finished")
signal tilt_finished
# @ace_trigger
# @ace_name("On Flash Finished")
signal flash_finished
# @ace_trigger
# @ace_name("On Punch Finished")
signal punch_finished
# @ace_trigger
# @ace_name("On Ticker Finished")
signal ticker_finished(ticker_name: String)
# @ace_trigger
# @ace_name("On Moment Started")
signal moment_started(moment_name: String)
# @ace_trigger
# @ace_name("On Moment Step")
signal moment_stepped(moment_name: String, step_label: String)
# @ace_trigger
# @ace_name("On Moment Skipped")
signal moment_skipped(moment_name: String)
# @ace_trigger
# @ace_name("On Moment Finished")
signal moment_finished(moment_name: String, cut_short: bool)

# --- Choices (the words the choice parameters take; saved scenes keep them) ---
## The word realtime.
const DURATION_CLOCK_REALTIME := "realtime"
## The word gametime.
const DURATION_CLOCK_GAMETIME := "gametime"
## The word reducing.
const MODE_REDUCING := "reducing"
## The word constant.
const MODE_CONSTANT := "constant"
## The word linear.
const FALLOFF_LINEAR := "linear"
## The word smooth.
const FALLOFF_SMOOTH := "smooth"
## The word none.
const FALLOFF_NONE := "none"
## The word shake.
const VERB_SHAKE := "shake"
## The word hitstop.
const VERB_HITSTOP := "hitstop"
## The word slowmo.
const VERB_SLOWMO := "slowmo"
## The word flash.
const VERB_FLASH := "flash"
## The word punch.
const VERB_PUNCH := "punch"
## The word zoom.
const VERB_ZOOM := "zoom"
## The word shockwave.
const VERB_SHOCKWAVE := "shockwave"
## The word chromatic.
const VERB_CHROMATIC := "chromatic"
## The word pulse.
const VERB_PULSE := "pulse"
## The word hold.
const VERB_HOLD := "hold"

# --- Choices (the stored words are the promise: saved scenes keep them) ---
## The slowmo fade curve - a steady fade.
const SLOWMO_TRANS_LINEAR := "linear"
## The slowmo fade curve - a gentle sine curve.
const SLOWMO_TRANS_SINE := "sine"
## The slowmo fade curve - a quadratic curve.
const SLOWMO_TRANS_QUAD := "quad"
## The slowmo fade curve - a cubic curve.
const SLOWMO_TRANS_CUBIC := "cubic"
## The slowmo fade curve - an exponential curve.
const SLOWMO_TRANS_EXPO := "expo"
## The slowmo fade curve - a circular curve.
const SLOWMO_TRANS_CIRC := "circ"
## The slowmo fade curve - overshoot a little, then settle.
const SLOWMO_TRANS_BACK := "back"
## The slowmo fade direction - start slowly.
const SLOWMO_EASE_IN := "in"
## The slowmo fade direction - end slowly.
const SLOWMO_EASE_OUT := "out"
## The slowmo fade direction - start and end slowly.
const SLOWMO_EASE_IN_OUT := "in_out"
## The slowmo fade direction - fast at the ends, slow in the middle.
const SLOWMO_EASE_OUT_IN := "out_in"

# --- Designer knobs (tune the FEEL in the Inspector) ---
## Peak camera shake offset, in pixels, at full trauma.
@export var max_offset: Vector2 = Vector2(24, 16)
## Peak camera roll (rotation) in degrees at full trauma.
@export_range(0.0, 30.0, 0.5) var max_roll_degrees: float = 3.0
## Trauma lost per second - higher means shorter, snappier shakes.
@export_range(0.1, 10.0, 0.1) var shake_decay: float = 1.4
## How fast the shake noise scrolls (the jitter rate).
@export_range(1.0, 60.0, 1.0) var shake_frequency: float = 25.0
# @inspector_side_by_side
## Clamp: the most zoomed-OUT the camera may go (smaller = further out).
@export_range(0.05, 1.0, 0.05) var min_zoom: float = 0.2
## Clamp: the most zoomed-IN the camera may go.
@export_range(1.0, 16.0, 0.5) var max_zoom: float = 5.0
## Slowmo: the curve shape the slow-down ramps IN along.
@export_enum("linear", "sine", "quad", "cubic", "expo", "circ", "back") var slowmo_fade_in_trans: String = "sine"
## Slowmo: which direction the fade-IN curve eases (in / out / in-out / out-in).
@export_enum("in", "out", "in_out", "out_in") var slowmo_fade_in_ease: String = "out"
## Slowmo: the curve shape time ramps back OUT to normal along.
@export_enum("linear", "sine", "quad", "cubic", "expo", "circ", "back") var slowmo_fade_out_trans: String = "sine"
## Slowmo: which direction the fade-OUT curve eases back to normal speed (in / out / in-out / out-in).
@export_enum("in", "out", "in_out", "out_in") var slowmo_fade_out_ease: String = "in"
## Slowmo: seconds spent easing IN to the slow speed (separate from the HOLD).
@export_range(0.0, 2.0, 0.05) var slowmo_fade_in_secs: float = 0.15
## Slowmo: seconds spent easing back OUT to normal speed (separate from the HOLD).
@export_range(0.0, 2.0, 0.05) var slowmo_fade_out_secs: float = 0.35
## Spring Squash: how hard the spring pulls the scale back to rest; higher snaps back faster.
@export_range(1.0, 1000.0, 1.0) var squash_stiffness: float = 250.0
## Spring Squash: share of the spring speed lost each second, 0 to 1; lower is bouncier.
@export_range(0.0, 1.0, 0.01) var squash_damping: float = 0.6
## How fast a Recoil kick returns to centre, in pixels per second.
@export_range(10.0, 2000.0, 5.0) var recoil_recovery: float = 140.0
# The hint is the one Godot gives a ScreenFx variable, so its node window lists those only. Written as a hint, the
# script loads in a project without the Screen FX pack too.
## The Screen FX the moments of this node play on, when there is more than one. Empty: the first one in the scene.
@export_custom(PROPERTY_HINT_NODE_TYPE, "ScreenFx") var screen_fx: CanvasLayer = null

# --- Internal state ---
## Current shake strength from 0 to 1; it decays over time.
var trauma: float = 0.0
## Running time that drives the shake noise.
var shake_time: float = 0.0
## True while a shake is running.
var _shaking: bool = false
## The timed shakes running now: a Shake For row, or a Shake card with a tick or a curve. Each holds its amount, its length, the time gone and its shape.
var _timed_shakes: Array[Dictionary] = []
## What the camera mixer drew its shake with on the last frame: the trauma plus every timed shake, held to 1.
var _shake_level: float = 0.0
# True while ANY camera effect is holding the camera away from its captured rest pose.
## True while this node is the one moving the camera.
var _cam_driving: bool = false
## Current recoil kick, in pixels.
var _recoil_vec: Vector2 = Vector2.ZERO
## True while the walking bob is running.
var _bob_active: bool = false
## Running time that drives the bob.
var _bob_time: float = 0.0
## How far the bob moves, in pixels.
var _bob_amplitude: float = 6.0
## How fast the bob cycles, in cycles per second.
var _bob_frequency: float = 2.2
## True while the jitter is running.
var _jitter_active: bool = false
## Running time that drives the jitter.
var _jitter_time: float = 0.0
## How far the jitter moves, in pixels.
var _jitter_amount: float = 3.0
## Current tilt angle applied to the host, in radians.
var _tilt_roll: float = 0.0
## The tween easing the tilt.
var _tilt_tween: Tween = null
## The host's offset before any effect moved it.
var _base_offset: Vector2 = Vector2.ZERO
## The host's rotation before any effect turned it.
var _base_rotation: float = 0.0
## The host's scale before any effect changed it.
var _base_scale: Vector2 = Vector2.ONE
## Noise generator behind the shake.
var _noise: FastNoiseLite = null
## Camera the effects are told to use instead of the current one.
var _camera_override: Camera2D = null
# The camera the rest pose was captured from - if the active camera changes mid-effect, the old
# one is handed back before the new one is driven (so it isn't left shaken, nor the new mis-based).
## The camera the effects last worked on.
var _last_camera: Camera2D = null
# Anchored-zoom (Zoom Toward Point) interpolation state.
## Camera zoom at the start of the current zoom.
var _zoom_from: Vector2 = Vector2.ONE
## Camera zoom the current zoom is heading for.
var _zoom_to: Vector2 = Vector2.ONE
## World point the zoom is centred on.
var _zoom_anchor: Vector2 = Vector2.ZERO
## Camera position at the start of the current zoom.
var _zoom_cam_from: Vector2 = Vector2.ZERO
# Slowmo state (single tween, kill-before-restart).
## The tween easing the time scale back to normal.
var _slowmo_tween: Tween = null
# Hitstop state (a brief freeze; driven by a REALTIME timer so it un-freezes even at time_scale 0).
## True while a hit stop is freezing time.
var _hitstop_active: bool = false
## Time scale to restore when the hit stop ends.
var _hitstop_prev_scale: float = 1.0
# Spring-squash state (per-frame integrator springing the scale back to rest).
## True while the squash spring is settling.
var _squash_spring_active: bool = false
## Current squash scale of the host.
var _squash_value: Vector2 = Vector2.ONE
## How fast the squash scale is changing.
var _squash_velocity: Vector2 = Vector2.ZERO
## The camera these effects drive: an explicit override (Use Camera), else the active Camera2D -
## auto-found, so Shake / Zoom just work from anywhere without wiring a path.
func _camera() -> Camera2D:
	if _camera_override != null and is_instance_valid(_camera_override):
		return _camera_override
	var vp: Viewport = get_viewport()
	if vp == null:
		return null
	return vp.get_camera_2d()

# The tint overlay: a top CanvasLayer ColorRect built on first use - the screen
# wash for damage reds, poison greens, flashback sepias. Strength IS the opacity.
## Screen layer that holds the tint.
var _tint_overlay: CanvasLayer = null
## Full-screen rectangle that shows the tint.
var _tint_rect: ColorRect = null

# A Restore or a
# Revert that only writes a value back is written over again by the tween that was still walking
# it, on the very next frame - so the beat's own tweens are stopped before the way home is
# taken. Only a moment's are held here: a Flash row fired straight from a sheet is nobody's beat
# to put back, and stopping it would be undoing something no moment did.
## The tweens a MOMENT started, kept under the name of the value each one writes.
var _moment_tweens: Dictionary = {}
# Flash / blink state (modulate-based, so both compose with Set Host Tint).
## The tween fading the flash out.
var _flash_tween: Tween = null
## Colour to put back when the flash ends.
var _flash_restore: Color = Color.WHITE
## True while the host is blinking.
var _blink_active: bool = false
## Running time that drives the blink.
var _blink_time: float = 0.0
## Blinks per second.
var _blink_rate: float = 8.0
## Opacity at the dimmest point of a blink.
var _blink_min_alpha: float = 0.15
## Opacity the host had before blinking.
var _blink_base_alpha: float = 1.0
# Punch state (kick out, spring back; rest captured per gesture so repeats never drift).
## The tween running the scale punch.
var _punch_scale_tween: Tween = null
## The tween running the camera zoom.
var _zoom_tween: Tween = null
## The tween running the rotation punch.
var _punch_rot_tween: Tween = null
## Rotation to settle back to after the punch.
var _punch_rot_rest: float = 0.0
## The tween running the position punch.
var _punch_pos_tween: Tween = null
## Position to settle back to after the punch.
var _punch_pos_rest: Vector2 = Vector2.ZERO
# Ghost-trail state (stamped fading sprite copies).
## True while the afterimage trail is running.
var _trail_active: bool = false
## Seconds between afterimages.
var _trail_interval: float = 0.05
## Seconds each afterimage takes to fade out.
var _trail_fade: float = 0.4
## Colour of the afterimages.
var _trail_tint: Color = Color.WHITE
## Seconds until the next afterimage.
var _trail_timer: float = 0.0
# The sprite to copy, resolved ONCE at Start (not re-scanned every stamp), and the live ghosts,
# capped so a high stamp rate with a long fade can't pile up thousands of nodes.
## Template sprite copied for each afterimage.
var _ghost_sprite: Node2D = null
## Afterimages currently on screen.
var _ghosts: Array = []
## The most afterimages allowed on screen at once.
const _MAX_GHOSTS: int = 48
# Eased tickers (Count To): name -> displayed value / target / driving tween.
## Number tickers by name, showing a value that counts toward its target.
var _tickers: Dictionary = {}
## The value each ticker is counting toward.
var _ticker_targets: Dictionary = {}
## The tween driving each ticker.
var _ticker_tweens: Dictionary = {}
# @ace_hidden
## Resolves the sprite the trail copies (host if it IS a sprite, else its first Sprite2D child),
## cached at Start so it is not re-scanned every stamp. Null when the host has no sprite to trail.
func _resolve_ghost_sprite() -> Node2D:
	if host is Sprite2D or host is AnimatedSprite2D:
		return host as Node2D
	if host is Node2D:
		for child in (host as Node2D).get_children():
			if child is Sprite2D:
				return child as Node2D
	return null

# The screen-FX overlay: one full-screen shader with four dials (vignette, chromatic
# aberration, the chromatic shake's directional split, radial speed lines) built on first use,
# hidden whenever every dial is 0.
## Screen layer that holds the full-screen effects.
var _fx_layer: CanvasLayer = null
## Full-screen rectangle the effect shader draws on.
var _fx_rect: ColorRect = null
## Shader material that draws the vignette and colour fringing.
var _fx_material: ShaderMaterial = null
## The tween easing the vignette.
var _vignette_tween: Tween = null
## The tween easing the colour fringing.
var _chroma_tween: Tween = null
# The Screen FX pack's Set Effect Quality row writes it. A game without that pack may set it by hand.
## Engine meta key holding how much work screen effects do: 0 is full, 1 is lighter.
const EFFECT_QUALITY_META: StringName = &"effect_quality"
## Group of the nodes that change over at once when the effect quality is set.
const EFFECT_QUALITY_GROUP: StringName = &"effect_quality"
## Shader source for the vignette and colour fringing.
const _FX_SHADER: String = """
shader_type canvas_item;
uniform sampler2D screen_texture: hint_screen_texture, filter_linear_mipmap;
uniform float vignette_strength = 0.0;
uniform vec4 vignette_color: source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float chroma_strength = 0.0;
uniform vec2 chroma_shift = vec2(0.0, 0.0);
uniform float chroma_intensity = 0.0;
uniform float speed_lines = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - vec2(0.5);
	vec2 chroma_offset = centered * chroma_strength * 0.03;
	vec3 col = vec3(
		texture(screen_texture, uv + chroma_offset).r,
		texture(screen_texture, uv).g,
		texture(screen_texture, uv - chroma_offset).b);
	// The SHAKE's split, on top of the kick's: the kick pulls the channels apart outwards from
	// the middle, while this slides the whole screen's channels along one direction that moves.
	// Red leads, green trails the other way, blue overshoots four times as far, and a fourth,
	// nearer tap ghosts behind the three - the smear that reads as impact rather than as a lens.
	// Behind a gate, because those are FOUR more reads of the screen per pixel and the overlay
	// is also on screen for a vignette or for speed lines, with no shake anywhere near it.
	if (chroma_intensity > 0.0) {
		vec3 shaken = vec3(
			texture(screen_texture, uv + chroma_shift).r,
			texture(screen_texture, uv - chroma_shift).g,
			texture(screen_texture, uv + chroma_shift * 4.0).b);
		shaken = mix(shaken, texture(screen_texture, uv + chroma_shift * 1.25).rgb, 0.25);
		col = mix(col, shaken, clamp(chroma_intensity, 0.0, 1.0));
	}
	float vignette = smoothstep(0.35, 1.0, length(centered) * 1.5) * vignette_strength;
	col = mix(col, vignette_color.rgb, clamp(vignette, 0.0, 1.0));
	float angle = atan(centered.y, centered.x);
	float streak = step(0.86, fract(sin(floor(angle * 60.0) + floor(TIME * 24.0) * 7.0) * 43758.545));
	float ring = smoothstep(0.2, 0.65, length(centered));
	col = mix(col, vec3(1.0), streak * ring * clamp(speed_lines, 0.0, 1.0) * 0.65);
	COLOR = vec4(col, 1.0);
}
"""

# --- Chromatic shake: a directional channel split that moves while it lasts ---

# A shake told which way to
# point keeps that direction, so the noise lands on the AMOUNT instead and the split breathes
# along one line rather than swinging around the screen.
## How much of the peak a fixed-angle shake can lose to the wander.
const CHROMA_SHAKE_WANDER: float = 0.35

# The Engine meta the whole project keeps the no-flashing answer in - the one the built-in Set
# No Flashing row writes. A game carrying that row needs nothing else: the split comes out half
# as wide and wanders half as fast, which is the same shake without the strobe. This is the
# pack's ONE name for that meta, read by everything here that has to obey it.
## Engine meta key holding the project's no-flashing choice.
const NO_FLASHING_META: StringName = &"no_flashing"

# The magnitude the screen is showing right now, in pixels - what the expression answers with.
## Current strength of the colour-fringe shake.
var _chroma_shake_magnitude: float = 0.0
# The magnitude the gesture was fired at, before falloff, wander and the no-flashing halving.
## Strength the colour-fringe shake started at.
var _chroma_shake_from: float = 0.0
## Seconds the colour-fringe shake lasts.
var _chroma_shake_duration: float = 0.3
## Seconds the colour-fringe shake has run.
var _chroma_shake_elapsed: float = 0.0
# True for the "constant" mode: hold the amount flat for the duration, then stop dead.
## True while the colour-fringe shake is held at full strength.
var _chroma_shake_hold: bool = false
# The direction in degrees, or below zero for a direction that wanders with the noise.
## Direction of the fringe in degrees; below 0 lets it wander with the noise.
var _chroma_shake_angle: float = -1.0
# The noise clock, advanced by delta so the wander rides the game's own time - and advanced
# ALREADY SCALED BY THE RATE, which is what lets the rate change mid-shake. Keeping a raw clock
# and multiplying the whole of it by the rate at sampling time would move every past frame's
# sample too, so turning no flashing on would teleport the split to an unrelated direction in
# that one frame: a strobe delivered by the setting that exists to prevent strobing.
## Running phase that drives the colour-fringe shake.
var _chroma_shake_phase: float = 0.0
## True while the colour-fringe shake is running.
var _chroma_shake_active: bool = false

# --- Moments: one felt beat of the game, played from a file ---

# The starter moments are ordinary files - retune them in the Inspector, rename them,
# duplicate them, delete them, or leave them where they are and point Define Moment at your own.
## Where the starter moments ship: beside the pack itself, so Moment "impact" finds impact.tres with nothing set up at all.
const MOMENT_DIRECTORY: String = "res://eventsheet_addons/juice/"

# This folder is looked in FIRST, so a project moment called
# impact is the one that plays, and the folder above stays what it is - a pack folder the
# builders regenerate. A game with no such folder never notices it.
## Where a game keeps the moments it wrote itself.
const PROJECT_MOMENT_DIRECTORY: String = "res://moments/"

# A player who has asked for
# no flashing gets the SAME moments - the hit still hits, the win still lands - with every amount
# they see held under this and every time held over the floor, so nothing a moment plays can strobe.
# The clamp lives HERE, in the layer that was added, and never inside the verbs this pack shipped
# first: their bytes are a promise.
#
# The two numbers are the moment runner's, beside this file, because a beat written as rows in a
# sheet is held to the same ceiling as one kept in a file and a game that changes its mind about
# the number should change it once. They are still named here so a game reading this pack finds
# them where it always did.
## Highest amount a flash in a moment may reach, 0 to 1, the same ceiling the post stack holds itself to.
const MOMENT_FLASH_CEILING: float = MomentRunner.FLASH_CEILING
## Shortest a flash in a moment may last, in seconds.
const MOMENT_FLASH_FLOOR_SECONDS: float = MomentRunner.FLASH_FLOOR_SECONDS

# The Engine meta the whole project keeps that answer in is NO_FLASHING_META, declared once with
# the chromatic shake above and read by both: one meta, one name for it.

## Every step word a moment may use, in the order readers meet them.
const MOMENT_VERBS: PackedStringArray = ["shake", "hitstop", "slowmo", "flash", "punch", "zoom",
	"shockwave", "chromatic", "pulse", "hold"]

# Only the amplitude words are scaled by the strength on the row and held under the ceiling: a hitstop's freeze scale,
# a slowmo's time scale and a zoom's percentage are numbers of a different kind, and doubling one of
# those would not mean twice as much of anything.
#
# The list itself lives in the moment runner beside this pack. A moment has three homes - a block
# of rows, a moment file, and the list a Juice Player holds - and a word held to the ceiling in
# one of them and not in another would be a different beat depending on where somebody wrote it
# down. The name stays here so a sheet that already reads it goes on reading it.
## The step words whose amount is an AMPLITUDE - how much of something a player sees, 0 to 1.
const MOMENT_AMPLITUDE_VERBS: PackedStringArray = MomentRunner.AMPLITUDE_VERBS

# A name nothing was defined under falls through to the file of that name beside the pack.
## Moments defined by name, shared by every juice node in the game.
static var _moments: Dictionary = {}

# Asking the tree for a group is a
# dictionary read, so a game that has no post stack at all pays nothing to be told so again.
## Group the screen effects layer joins so moments can find it.
const POST_STACK_GROUP: StringName = &"screen_fx_post_stack"

# The post stack layer is looked up lazily, and only a found layer is remembered:
# a game whose post stack arrives after the first beat has played - a level that adds its own
# effects, a pause screen built on demand - would otherwise be missed for ever, and every later
# moment would quietly fall back to this pack's own overlay.
## The Screen FX layer this game has, once one has been FOUND.
var _moment_screen: CanvasLayer = null

## The methods a moment calls on the Screen FX layer; one that lacks any is reported once, by name.
const SCREEN_FX_METHODS: PackedStringArray = ["shockwave", "chromatic_pulse", "pulse_post_effect", "post_strength", "add_post_effect", "fade_post_strength"]

## True once the Screen FX layer has been checked for the methods a moment calls.
var _moment_screen_checked: bool = false

# The missing-post-stack warning is said once per scene rather than once per step: a moment that plays on
# every hit would otherwise write the same sentence sixty times a second, which is how a warning
# stops being read at all.
## Whether the missing post stack has already been mentioned in the current scene.
var _moment_told_screen: bool = false
## Scene in which the missing post stack was last mentioned, so it is said once per scene.
var _moment_told_scene: Node = null

# The strength scale: Set Moment Strength writes it, and Play Moment At multiplies by it before the distance is paid
# for - so a scene that wants its feel turned down, or a boss fight that wants it turned up, has
# ONE number to set rather than a strength on every row. It starts at 1, which is the moment as
# its file was written.
## The strength every moment this node plays is scaled by, and the one Moment Strength answers.
var _moment_strength: float = 1.0
# @ace_hidden
## The moment a name stands for: one a row defined, or the starter file of that name beside the pack.
## A name that answers to neither plays nothing and says so.
func _moment_named(called: String) -> Resource:
	var word: String = called.strip_edges().to_lower()
	if word.is_empty():
		return null
	if _moments.has(word):
		return _moments[word] as Resource
	var word_file: String = word.replace(" ", "_") + ".tres"
	for directory: String in [PROJECT_MOMENT_DIRECTORY, MOMENT_DIRECTORY]:
		var path: String = directory + word_file
		if ResourceLoader.exists(path):
			var found: Resource = load(path)
			_moments[word] = found
			return found
	return null
## The screen effects a pulse reaches by a function of its own, with the seconds each takes when a step names none.
const SCREEN_DIAL_STARTS: Dictionary = {"blur": 0.3, "directional blur": 0.25, "motion blur": 0.6, "radial blur": 0.3, "invert": 0.08,
	"ghosting": 3.0, "double vision": 3.0}
# @ace_hidden
## The Screen FX layer this game has, or null. THE POINT OF LOOKING is that a moment must not build a
## second full-screen rectangle of its own: a hit that reads the whole screen twice costs twice as
## much and looks wrong wherever the two overlap. A game with no Screen FX layer falls back to this
## pack's own overlay for the two effects it can draw.
##
## ONLY A FOUND LAYER IS KEPT, and a layer that has left the tree is asked for again: a miss costs
## one group lookup, so re-asking on the next beat is cheaper than the mistake of never asking
## again. The layer must be in the group above, which the Screen FX pack's own layer joins as it
## enters the tree - a hand-built post layer joins it in one line to be found the same way.
##
## One that was chosen in Screen FX is the only one asked for, and nothing plays while it is out of the scene.
func _moment_screen_fx() -> CanvasLayer:
	if is_instance_valid(screen_fx):
		return screen_fx if screen_fx.is_inside_tree() and screen_fx.has_method("pulse_post_effect") else null
	if _moment_screen != null and is_instance_valid(_moment_screen) and _moment_screen.is_inside_tree():
		return _moment_screen
	_moment_screen = null
	if not is_inside_tree():
		return null
	var found: Node = get_tree().get_first_node_in_group(POST_STACK_GROUP)
	if found is CanvasLayer and found.has_method("pulse_post_effect"):
		_moment_screen = found as CanvasLayer
		if not _moment_screen_checked:
			_moment_screen_checked = true
			var missing: PackedStringArray = PackedStringArray()
			for method: String in SCREEN_FX_METHODS:
				if not found.has_method(method):
					missing.append(method)
			if not missing.is_empty():
				push_warning("Moment: the post stack layer %s has no %s - a step that needs one will not work." % [found.name, ", ".join(missing)])
	return _moment_screen
# --- A moment that talks back: what is in the air, what it wrote down, and how it is ended ---
#
# A beat used to be a list of calls and nothing else: it happened, and the sheet heard nothing.
# These four signals and the little book below are what let a sheet wait for a beat, draw a bar
# over it, turn it around half way through, or put back everything it moved. Nothing here plays
# a step - the steps are still the pack's own verbs, played by the one function above.

## One moment in the air: the steps it is made of, how long it has left, whether it is walking
## backwards, the values it found and the values it will settle on.
class MomentPlay extends RefCounted:
	## The steps the play was made of; each is a step card as the moment file spells it.
	var steps: Array = []
	## How long the whole play lasts, in seconds.
	var span: float = 0.0
	## How long the play has left, in seconds.
	var left: float = 0.0
	## The label of the step most recently taken; empty before the first.
	var step: String = ""
	## True while the play is walking its values back to where they started.
	var reverting: bool = false
	## How long the walk back takes, in seconds.
	var revert_span: float = 0.0
	## How long the walk back has left, in seconds.
	var revert_left: float = 0.0
	## What every value the play touches was worth before the play, by the name the play touches it under.
	var start: Dictionary = {}
	## What every value the play touches will be worth once it has run its course.
	var end: Dictionary = {}
	## What every value was worth when the walk back began.
	var from: Dictionary = {}

# Empty for a node that has never played one, which is what makes the tick free until a beat
# starts.
## Every moment this node has IN THE AIR, by the name it was played under.
var _moment_plays: Dictionary = {}

# The ledger outlives the play on purpose: Restore Moment Values is asked on the way out of a
# level, long after the beat that moved something has ended.
## What every moment this node has played found its values at, the FIRST time it touched each one.
var _moment_ledger: Dictionary = {}

## The last pulse each moment started of each screen effect, [layer, number] by effect, so a Restore, a Skip or a Revert can end it.
var _moment_pulses: Dictionary = {}

## Whether the last play of each name finished or was ended early.
var _moment_cut: Dictionary = {}

## What each Juice Player's cards will land on when they end, kept under the player's own key.
var _player_ends: Dictionary = {}

# This list is kept between frames and cleared
# rather than made again, so a tick allocates nothing, and filled during the walk rather than
# acted on, because closing a play erases it from the book the walk is reading.
## The names of the plays the frame just walked has ended.
var _moment_ended: Array[String] = []
# --- Channels: a shake said once, and heard by everything listening ---
#
# A CHANNEL IS A GROUP. Nothing is invented here: Shake Channel is one call_group, a listener is
# a node in that group, and the Node dock already shows which groups a node is in. That is why a
# quake can reach every prop in a level without a single reference between them, and why a game
# that has never opened this pack's docs can still read what the row does.

## Channel target word: shake the camera the player looks through.
const CHANNEL_SHAKE_CAMERA: String = "the camera"
## Shake target word: shake the node itself.
const CHANNEL_SHAKE_NODE: String = "this node"
## Shake target word: shake the whole screen.
const CHANNEL_SHAKE_SCREEN: String = "the screen"

# One answer per node rather than one per
# channel: a lamp that rattles for the quake channel and the truck channel rattles the same way,
# and a node that wants to do two different things is two nodes.
## Which target a channel shake moves: the camera, this node or the screen.
var _channel_shakes: String = CHANNEL_SHAKE_CAMERA

## Strength of the shake a channel last asked for, which fades over its length.
var _channel_amount: float = 0.0
## Total seconds of the channel effect in progress.
var _channel_span: float = 0.0
## Seconds left on the channel effect.
var _channel_left: float = 0.0
## Offset to settle back to when the channel effect ends.
var _channel_rest: Vector2 = Vector2.ZERO
## True while a channel effect is moving the host.
var _channel_driving: bool = false

# --- Position Shake: an object's own position, shaken and put back ---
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
# @ace_hidden
## The same shake on any 2D node or Control, scaled by `at_strength` (how a Juice Player card passes its strength). The
## effect-strength dial scales the amount, and while no flashing is on the amount is held under the ceiling and the time over
## the floor, so a player who asked for calm gets a calmer shake and not a jitter strobe. `weights` is how much of the amount
## goes along x and y. Gives back true when it took the shake, false when the node is not one it can shake.
func shake_position_on(node: Node, amount: float, seconds: float, fade_in: bool = false, fade_out: bool = true,
		curve: Curve = null, weights: Vector3 = Vector3.ONE, jumps_per_second: float = POSITION_SHAKE_JUMPS, at_strength: float = 1.0) -> bool:
	if not (node is Node2D or node is Control) or amount <= 0.0 or at_strength <= 0.0:
		return false
	var size: float = amount * at_strength * maxf(float(Engine.get_meta("effect_strength", 1.0)), 0.0)
	if MomentRunner.no_flashing():
		size *= MomentRunner.FLASH_CEILING
	_position_shakes.append({"node": node, "amount": size, "seconds": maxf(MomentRunner.seconds_of(seconds), MomentRunner.NATURAL_SECONDS),
		"elapsed": 0.0, "fade_in": fade_in, "fade_out": fade_out, "curve": curve, "x": weights.x, "y": weights.y,
		"rate": maxf(jumps_per_second, 0.1), "jump": -1, "way": Vector2.ZERO})
	_position_hook()
	set_process(true)
	return true

func _ready() -> void:
	tree_exiting.connect(_on_tree_exiting)
	_noise = FastNoiseLite.new()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.seed = randi()
	if host is Node2D:
		_base_scale = (host as Node2D).scale
	elif host is Control:
		_base_scale = (host as Control).scale
	# Nothing is shaking, bobbing, blinking or springing on the first frame, and every verb that
	# starts one of those turns processing back on - so an idle Juice costs nothing per frame.
	set_process(false)
	if host is RigidBody2D:
		push_warning("Juice on %s: this behaviour moves a RigidBody2D by changing its position and scale, but the physics engine moves that body too, so the two will fight (jitter, snapping back, passing through walls). Put the behaviour under a node that is not a physics body, such as the Sprite2D inside it, or move the body with apply_central_impulse() or its linear_velocity instead." % (str(get_path()) if is_inside_tree() else str(name)))

func _on_tree_exiting() -> void:
	var __owned_time := _hitstop_active or (_slowmo_tween != null and is_instance_valid(_slowmo_tween) and _slowmo_tween.is_running())
	_hitstop_active = false
	if _slowmo_tween != null and is_instance_valid(_slowmo_tween):
		_slowmo_tween.kill()
	_slowmo_tween = null
	if __owned_time:
		Engine.time_scale = 1.0
	# A camera this node was still shaking is handed back exactly as it was found.
	_timed_shakes.clear()
	if _cam_driving and _last_camera != null and is_instance_valid(_last_camera):
		_last_camera.offset = _base_offset
		_last_camera.rotation = _base_rotation
	_cam_driving = false

func _process(delta: float) -> void:
	if Engine.is_editor_hint() and not _previewing:
		return
	_chroma_shake_step(delta)
	# Effect STATE advances camera-or-not (headless-safe: trauma must decay and recoil must
	# recover even when no viewport exists); only the camera write below needs a camera.
	# A timed shake is counted by its own clock and added to the trauma; only the trauma decays, so the level
	# the mixer draws never drops to nothing in the middle of a shake and the stop is heard once.
	var timed_level: float = _tick_timed_shakes(delta)
	var shaking_now: bool = trauma > 0.0 or timed_level > 0.0 or not _timed_shakes.is_empty()
	if trauma > 0.0:
		trauma = maxf(trauma - shake_decay * delta, 0.0)
	if shaking_now:
		shake_time += delta
		_shaking = true
	_shake_level = clampf(trauma + timed_level, 0.0, 1.0)
	if _shake_level <= 0.0 and _timed_shakes.is_empty() and _shaking:
		_shaking = false
		shake_stopped.emit()
	if _recoil_vec != Vector2.ZERO:
		_recoil_vec = _recoil_vec.move_toward(Vector2.ZERO, recoil_recovery * delta)
	if _bob_active:
		_bob_time += delta * _bob_frequency
	if _jitter_active:
		_jitter_time += delta * shake_frequency
	var cam: Camera2D = _camera()
	if cam != null:
		# The active camera changed while we were driving: return the OLD camera to the pose we found
		# it in, and re-capture from the new one, so neither is left displaced.
		if _cam_driving and _last_camera != null and is_instance_valid(_last_camera) and _last_camera != cam:
			_last_camera.offset = _base_offset
			_last_camera.rotation = _base_rotation
			_cam_driving = false
		# One mixer for every camera effect: all contributions sum around ONE captured rest pose,
		# so shake + recoil + bob + jitter + tilt compose instead of fighting over the offset.
		var cam_wants: bool = _shake_level > 0.0 or not _timed_shakes.is_empty() or _bob_active or _jitter_active or _recoil_vec != Vector2.ZERO or absf(_tilt_roll) > 0.0001
		if cam_wants:
			if not _cam_driving:
				_cam_driving = true
				_last_camera = cam
				_base_offset = cam.offset
				_base_rotation = cam.rotation
			var fx_offset: Vector2 = _recoil_vec
			var fx_roll: float = deg_to_rad(_tilt_roll)
			if _shake_level > 0.0:
				# Square the level so the shake ramps in perceptually (Squirrel Eiserloh's model).
				var amount: float = _shake_level * _shake_level
				var t: float = shake_time * shake_frequency
				fx_offset += Vector2(max_offset.x * amount * _noise.get_noise_2d(t, 0.0), max_offset.y * amount * _noise.get_noise_2d(0.0, t))
				fx_roll += deg_to_rad(max_roll_degrees) * amount * _noise.get_noise_2d(t, t)
			if _jitter_active:
				fx_offset += Vector2(_jitter_amount * _noise.get_noise_2d(_jitter_time, 100.0), _jitter_amount * _noise.get_noise_2d(100.0, _jitter_time))
			if _bob_active:
				# A walking figure-8: side sway at half rate, one vertical dip per step.
				fx_offset += Vector2(sin(_bob_time * TAU * 0.5) * _bob_amplitude * 0.5, sin(_bob_time * TAU) * _bob_amplitude)
			# One global dial every camera effect is scaled by, so a player who gets motion sick
			# can turn shake, recoil, bob and tilt down (or off) and keep the game. 1 when nobody
			# has set it, so a project that never asks is untouched.
			var effect_strength: float = float(Engine.get_meta("effect_strength", 1.0))
			cam.offset = _base_offset + fx_offset * effect_strength
			cam.rotation = _base_rotation + fx_roll * effect_strength
		elif _cam_driving:
			# Every effect settled: hand the camera back exactly as we found it.
			cam.offset = _base_offset
			cam.rotation = _base_rotation
			_cam_driving = false
	if _squash_spring_active:
		# Spring the scale back to rest (semi-implicit, framerate-independent - same model as the Spring pack).
		_squash_velocity += (_base_scale - _squash_value) * squash_stiffness * delta
		_squash_velocity *= pow(1.0 - squash_damping, delta)
		_squash_value += _squash_velocity * delta
		if (_base_scale - _squash_value).length() < 0.001 and _squash_velocity.length() < 0.001:
			_squash_value = _base_scale
			_squash_velocity = Vector2.ZERO
			_squash_spring_active = false
			_apply_host_scale(_base_scale)
			squash_finished.emit()
		else:
			_apply_host_scale(_squash_value)
	if _blink_active and host is CanvasItem:
		_blink_time += delta * _blink_rate
		var blink_item: CanvasItem = host as CanvasItem
		var blink_color: Color = blink_item.modulate
		blink_color.a = _blink_base_alpha if fmod(_blink_time, 1.0) < 0.5 else _blink_min_alpha
		blink_item.modulate = blink_color
	if _trail_active:
		_trail_timer -= delta
		if _trail_timer <= 0.0:
			_trail_timer = maxf(_trail_interval, 0.01)
			_stamp_ghost()
	# A beat in the air is counted down here, and a channel shake is drawn here, so both are one
	# call in a tick this behaviour was already paying for rather than a timer of their own.
	_moment_tick(delta)
	_channel_tick(delta)
	# The frame ended with nothing left to animate: stop paying for the tick until a verb starts
	# another effect. A held camera counts as work - _cam_driving stays true until the mixer above
	# has handed the camera back to the pose it was found in - and so does a running Tilt tween,
	# which writes _tilt_roll for the mixer to apply rather than touching the camera itself.
	var camera_busy: bool = _cam_driving or trauma > 0.0 or not _timed_shakes.is_empty() or _bob_active or _jitter_active or _recoil_vec != Vector2.ZERO or absf(_tilt_roll) > 0.0001
	var tilt_running: bool = _tilt_tween != null and is_instance_valid(_tilt_tween) and _tilt_tween.is_running()
	if not (camera_busy or tilt_running or _squash_spring_active or _blink_active or _trail_active
			or _chroma_shake_active or _moment_busy() or _channel_busy() or _position_busy()):
		set_process(false)
	_position_shake_step(delta)

# @ace_action
# @ace_featured
# @ace_name("Shake")
# @ace_description("Adds screenshake to the active camera (0 = none, 1 = max). Stacks and decays automatically - fire it on every hit.")
# @ace_display_template("Shake at [b]{strength}[/b]")
# @ace_codegen_template("$JuiceBehavior.shake({strength})")
func shake(strength: float) -> void:
	trauma = clampf(trauma + strength, 0.0, 1.0)
	set_process(true)

# @ace_action
# @ace_name("Stop Shake")
# @ace_description("Cancels any shake immediately (the camera returns to rest unless another effect - recoil, bob, jitter, tilt - is still holding it).")
# @ace_codegen_template("$JuiceBehavior.stop_shake()")
func stop_shake() -> void:
	var was_shaking: bool = _shaking or trauma > 0.0 or not _timed_shakes.is_empty()
	trauma = 0.0
	_timed_shakes.clear()
	_shake_level = 0.0
	shake_time = 0.0
	_shaking = false
	var cam: Camera2D = _camera()
	if cam != null and _cam_driving and not (_bob_active or _jitter_active or _recoil_vec != Vector2.ZERO or absf(_tilt_roll) > 0.0001):
		cam.offset = _base_offset
		cam.rotation = _base_rotation
		_cam_driving = false
	if was_shaking:
		shake_stopped.emit()

# @ace_action
# @ace_name("Shake For")
# @ace_description("Shakes the active camera for exactly this long. Fade in rises from nothing to the amount, Fade out goes down from the amount to nothing, both swell and die away, and neither holds the full amount and then stops. The amount adds to a Shake already running, up to the same top of 1, and Stop Shake ends it.")
# @ace_display_template("Shake [b]{amount}[/b] for [b]{seconds}[/b] s, fade in [b]{fade_in}[/b], fade out [b]{fade_out}[/b]")
# @ace_param(amount, default: 0.4, desc: "How hard the shake is at its strongest, from 0 to 1.")
# @ace_param(seconds, default: 0.5, desc: "How long the shake lasts. It lasts exactly this long, whatever the Shake Decay says.")
# @ace_param(fade_in, default: false, desc: "On: the shake rises from nothing to the amount.")
# @ace_param(fade_out, default: true, desc: "On: the shake goes down from the amount to nothing by the end.")
# @ace_codegen_template("$JuiceBehavior.shake_for({amount}, {seconds}, {fade_in}, {fade_out})")
func shake_for(amount: float, seconds: float, fade_in: bool, fade_out: bool) -> void:
	_start_timed_shake(amount, seconds, fade_in, fade_out, null)

# @ace_action
# @ace_name("Shake With Curve")
# @ace_description("Shakes the active camera for exactly this long, following a Curve you drew: left to right is the time of the shake, and how high the line is says how much of the amount is felt. The amount adds to a Shake already running, up to the same top of 1, and Stop Shake ends it.")
# @ace_display_template("Shake [b]{amount}[/b] for [b]{seconds}[/b] s along a curve")
# @ace_param(amount, default: 0.4, desc: "How hard the shake is where the curve is at its top, from 0 to 1.")
# @ace_param(seconds, default: 0.5, desc: "How long the shake lasts: the whole curve is played over this time.")
# @ace_param(curve, default: null, desc: "The Curve that is the shape of the shake. A Curve file you made in the Inspector, loaded with load or preload.")
# @ace_codegen_template("$JuiceBehavior.shake_with_curve({amount}, {seconds}, {curve})")
func shake_with_curve(amount: float, seconds: float, curve: Curve) -> void:
	_start_timed_shake(amount, seconds, false, false, curve)

# @ace_action
# @ace_name("Use Camera")
# @ace_description("Pin the effects to a specific Camera2D (by path). Leave it unused to auto-target whichever camera is active.")
# @ace_codegen_template("$JuiceBehavior.use_camera({camera_path})")
func use_camera(camera_path: NodePath) -> void:
	_camera_override = get_node_or_null(camera_path) as Camera2D

# @ace_action
# @ace_name("Recoil")
# @ace_description("Kicks the camera a distance (pixels) in a direction (degrees: -90 = up, 0 = right) and springs it back at the Recoil Recovery rate. Fire on every shot - kicks stack, so rapid fire climbs. Composes with Shake/Bob/Jitter.")
# @ace_codegen_template("$JuiceBehavior.recoil({angle_degrees}, {strength})")
func recoil(angle_degrees: float, strength: float) -> void:
	_recoil_vec += Vector2.from_angle(deg_to_rad(angle_degrees)) * strength
	set_process(true)

# @ace_action
# @ace_name("Start Head Bob")
# @ace_description("Starts a walking head-bob on the camera: a figure-8 sway (side at half rate, one vertical dip per step). Amplitude is pixels, frequency is steps per second. Call while your character moves; Stop Head Bob when they halt.")
# @ace_codegen_template("$JuiceBehavior.start_head_bob({amplitude}, {frequency})")
func start_head_bob(amplitude: float, frequency: float) -> void:
	_bob_amplitude = amplitude
	_bob_frequency = maxf(frequency, 0.01)
	_bob_active = true
	set_process(true)

# @ace_action
# @ace_name("Stop Head Bob")
# @ace_description("Stops the head bob (the camera returns to rest once every other effect settles too).")
# @ace_codegen_template("$JuiceBehavior.stop_head_bob()")
func stop_head_bob() -> void:
	_bob_active = false

# @ace_action
# @ace_name("Start Jitter")
# @ace_description("Starts a continuous nervous wobble on the camera (pixels) that runs until Stop Jitter - unlike Shake it never decays. Great for engines idling, drunk vision, earthquakes building, low-health unease.")
# @ace_codegen_template("$JuiceBehavior.start_jitter({amount})")
func start_jitter(amount: float) -> void:
	_jitter_amount = amount
	_jitter_active = true
	set_process(true)

# @ace_action
# @ace_name("Stop Jitter")
# @ace_description("Stops the jitter wobble.")
# @ace_codegen_template("$JuiceBehavior.stop_jitter()")
func stop_jitter() -> void:
	_jitter_active = false

# @ace_action
# @ace_name("Tilt To")
# @ace_description("Eases the camera roll to an angle (degrees) and HOLDS it - lean into a drift, a hill, or a dramatic dutch angle. Tilt back to 0 to level out. Emits On Tilt Finished.")
# @ace_codegen_template("$JuiceBehavior.tilt_to({degrees}, {duration})")
func tilt_to(degrees: float, duration: float) -> void:
	if _tilt_tween != null:
		_tilt_tween.kill()
	var tw: Tween = create_tween()
	tw.tween_property(self, "_tilt_roll", degrees, maxf(duration, 0.001)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func() -> void: tilt_finished.emit())
	_tilt_tween = tw
	set_process(true)

# @ace_action
# @ace_name("Zoom By Percent")
# @ace_description("Smoothly zooms the camera (100 = no change, 150 = zoom in 1.5x, 50 = zoom out). Clamped to the min/max zoom knobs.")
# @ace_codegen_template("$JuiceBehavior.zoom_by_percent({percent}, {duration})")
func zoom_by_percent(percent: float, duration: float) -> void:
	var cam: Camera2D = _camera()
	if cam == null:
		return
	var target_zoom: Vector2 = cam.zoom * (percent / 100.0)
	target_zoom = Vector2(clampf(target_zoom.x, min_zoom, max_zoom), clampf(target_zoom.y, min_zoom, max_zoom))
	var tw: Tween = create_tween()
	tw.tween_property(cam, "zoom", target_zoom, maxf(duration, 0.001)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func() -> void: zoom_finished.emit())
	_zoom_tween = tw

# @ace_action
# @ace_name("Zoom To Position")
# @ace_description("Zooms in while gliding the camera so a world position becomes the screen CENTRE - frame a spot in one action.")
# @ace_codegen_template("$JuiceBehavior.zoom_to_position({world_position}, {percent}, {duration})")
func zoom_to_position(world_position: Vector2, percent: float, duration: float) -> void:
	var cam: Camera2D = _camera()
	if cam == null:
		return
	var target_zoom: Vector2 = cam.zoom * (percent / 100.0)
	target_zoom = Vector2(clampf(target_zoom.x, min_zoom, max_zoom), clampf(target_zoom.y, min_zoom, max_zoom))
	var seconds: float = maxf(duration, 0.001)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(cam, "zoom", target_zoom, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(cam, "global_position", world_position, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func() -> void: zoom_finished.emit())

# @ace_action
# @ace_name("Zoom Toward Point")
# @ace_description("Zooms while keeping a world position pinned under the same screen spot (mouse-wheel-to-cursor style) - great for strategy/map zoom.")
# @ace_codegen_template("$JuiceBehavior.zoom_toward_point({world_position}, {percent}, {duration})")
func zoom_toward_point(world_position: Vector2, percent: float, duration: float) -> void:
	var cam: Camera2D = _camera()
	if cam == null:
		return
	_zoom_cam_from = cam.global_position
	_zoom_from = cam.zoom
	var target_zoom: Vector2 = cam.zoom * (percent / 100.0)
	_zoom_to = Vector2(clampf(target_zoom.x, min_zoom, max_zoom), clampf(target_zoom.y, min_zoom, max_zoom))
	_zoom_anchor = world_position
	var tw: Tween = create_tween()
	tw.tween_method(_zoom_anchored_step, 0.0, 1.0, maxf(duration, 0.001)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func() -> void: zoom_finished.emit())

# @ace_action
# @ace_name("Squash & Stretch")
# @ace_description("Pops the host (Node2D or Control) with a volume-preserving stretch that springs back elastically. Positive = stretch tall (a jump), negative = squash wide (a landing).")
# @ace_codegen_template("$JuiceBehavior.squash_and_stretch({stretch}, {duration})")
func squash_and_stretch(stretch: float, duration: float) -> void:
	if host == null:
		return
	var s: float = clampf(stretch, -0.9, 5.0)
	var stretched: Vector2 = Vector2(_base_scale.x / (1.0 + s), _base_scale.y * (1.0 + s))
	if host is Node2D:
		(host as Node2D).scale = stretched
	elif host is Control:
		var c: Control = host as Control
		# Control scales from its top-left by default; centre the pivot so the pop reads right.
		c.pivot_offset = c.size / 2.0
		c.scale = stretched
	else:
		return
	var tw: Tween = create_tween()
	tw.tween_property(host, "scale", _base_scale, maxf(duration, 0.001)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func() -> void: squash_finished.emit())

# @ace_action
# @ace_name("Spring Squash")
# @ace_description("Pops the host (Node2D or Control) with a volume-preserving stretch that springs back via a real spring (the stiffness/damping knobs) - bouncier + more organic than the tween Squash & Stretch. Positive = stretch tall (a jump), negative = squash wide (a landing).")
# @ace_codegen_template("$JuiceBehavior.spring_squash({stretch})")
func spring_squash(stretch: float) -> void:
	if host == null:
		return
	var s: float = clampf(stretch, -0.9, 5.0)
	_squash_value = Vector2(_base_scale.x / (1.0 + s), _base_scale.y * (1.0 + s))
	_squash_velocity = Vector2.ZERO
	_squash_spring_active = true
	_apply_host_scale(_squash_value)
	set_process(true)

# @ace_action
# @ace_name("Slowmo")
# @ace_description("Briefly slows Engine.time_scale to the target, HOLDS for a duration, then eases back to normal. Fade curves are Inspector knobs; pick whether the hold counts in realtime or scaled game time. Emits On Slowmo Finished. The words for duration_clock are the constants DURATION_CLOCK_REALTIME, DURATION_CLOCK_GAMETIME.")
# @ace_param_options(duration_clock realtime, gametime)
# @ace_codegen_template("$JuiceBehavior.slowmo({target_scale}, {hold_duration}, "{duration_clock}")")
func slowmo(target_scale: float, hold_duration: float, duration_clock: String) -> void:
	if _slowmo_tween != null:
		_slowmo_tween.kill()
	var ts: float = clampf(target_scale, 0.0, 1.0)
	var tw: Tween = create_tween()
	tw.set_ignore_time_scale(duration_clock == "realtime")
	tw.tween_method(_set_time_scale, Engine.time_scale, ts, maxf(slowmo_fade_in_secs, 0.0001)).set_trans(_slowmo_trans(slowmo_fade_in_trans)).set_ease(_slowmo_ease(slowmo_fade_in_ease))
	tw.tween_interval(maxf(hold_duration, 0.0))
	tw.tween_method(_set_time_scale, ts, 1.0, maxf(slowmo_fade_out_secs, 0.0001)).set_trans(_slowmo_trans(slowmo_fade_out_trans)).set_ease(_slowmo_ease(slowmo_fade_out_ease))
	tw.finished.connect(func() -> void: slowmo_finished.emit())
	_slowmo_tween = tw

# @ace_action
# @ace_name("Clear Slowmo")
# @ace_description("Cancels any slowmo and snaps Engine.time_scale back to 1.0 immediately (call on scene exit if a slowmo might still be running).")
# @ace_codegen_template("$JuiceBehavior.clear_slowmo()")
func clear_slowmo() -> void:
	if _slowmo_tween != null:
		_slowmo_tween.kill()
		_slowmo_tween = null
	Engine.time_scale = 1.0

# @ace_action
# @ace_featured
# @ace_name("Hitstop")
# @ace_description("The punchy hit-pause you feel on a connecting blow: freezes Engine.time_scale (0 = full stop) for a few frames, then snaps back to what it was. Uses a realtime timer so it un-freezes even at a full stop, ignores repeat hits already mid-freeze, pauses any active Slowmo for the duration, and emits On Hitstop Finished. Fire it the instant a hit lands.")
# @ace_display_template("Hitstop for [b]{freeze_duration}[/b] s at scale [b]{freeze_scale}[/b]")
# @ace_codegen_template("$JuiceBehavior.hitstop({freeze_duration}, {freeze_scale})")
func hitstop(freeze_duration: float, freeze_scale: float) -> void:
	if _hitstop_active:
		return
	_hitstop_active = true
	_hitstop_prev_scale = Engine.time_scale
	var slowmo_held: bool = _slowmo_tween != null and _slowmo_tween.is_running()
	if slowmo_held:
		_slowmo_tween.pause()
	Engine.time_scale = maxf(freeze_scale, 0.0)
	await get_tree().create_timer(maxf(freeze_duration, 0.0), true, false, true).timeout
	if not _hitstop_active:
		return
	_hitstop_active = false
	Engine.time_scale = _hitstop_prev_scale
	# Only a slowmo this freeze paused is let go on: Godot reports an error when a finished tween is played.
	if slowmo_held and _slowmo_tween != null and _slowmo_tween.is_valid():
		_slowmo_tween.play()
	hitstop_finished.emit()

# @ace_action
# @ace_featured
# @ace_name("Flash")
# @ace_description("Pops the host to a solid color, then fades back to how it looked (tints included) - THE damage-hit read. Fire with Hitstop + Shake for a complete hit-confirm. Emits On Flash Finished.")
# @ace_display_template("Flash [b]{color}[/b] for [b]{seconds}[/b] s")
# @ace_codegen_template("$JuiceBehavior.flash({color}, {seconds})")
func flash(color: Color, seconds: float) -> void:
	var flash_item: CanvasItem = host as CanvasItem
	if flash_item == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	else:
		_flash_restore = flash_item.modulate
	flash_item.modulate = Color(color.r, color.g, color.b, _flash_restore.a)
	var tw: Tween = create_tween()
	tw.tween_property(flash_item, "modulate", _flash_restore, maxf(seconds, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.finished.connect(func() -> void: flash_finished.emit())
	_flash_tween = tw

# @ace_action
# @ace_name("Start Blinking")
# @ace_description("Strobes the host's opacity (full / faint) - the invulnerability-frames look, a low-health warning, an interactable highlight. Runs until Stop Blinking.")
# @ace_codegen_template("$JuiceBehavior.start_blinking({times_per_second}, {min_alpha})")
func start_blinking(times_per_second: float, min_alpha: float) -> void:
	if host is CanvasItem and not _blink_active:
		_blink_base_alpha = (host as CanvasItem).modulate.a
	_blink_rate = maxf(times_per_second, 0.1)
	_blink_min_alpha = clampf(min_alpha, 0.0, 1.0)
	_blink_time = 0.0
	_blink_active = true
	set_process(true)

# @ace_action
# @ace_name("Stop Blinking")
# @ace_description("Stops the blink and restores the host's opacity.")
# @ace_codegen_template("$JuiceBehavior.stop_blinking()")
func stop_blinking() -> void:
	_blink_active = false
	if host is CanvasItem:
		var restored: Color = (host as CanvasItem).modulate
		restored.a = _blink_base_alpha
		(host as CanvasItem).modulate = restored

# @ace_action
# @ace_name("Punch Scale")
# @ace_description("Kicks the host's scale up (or down, negative) and springs it back elastically - button pops, pickups, flinches, beat pulses. Composes with Flash + Hitstop for melee hits. Emits On Punch Finished.")
# @ace_codegen_template("$JuiceBehavior.punch_scale({strength}, {duration})")
func punch_scale(strength: float, duration: float) -> void:
	if host == null:
		return
	_apply_host_scale(_base_scale * (1.0 + clampf(strength, -0.9, 5.0)))
	var tw: Tween = create_tween()
	tw.tween_property(host, "scale", _base_scale, maxf(duration, 0.001)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func() -> void: punch_finished.emit())
	_punch_scale_tween = tw

# @ace_action
# @ace_name("Punch Rotation")
# @ace_description("Kicks the host's rotation by an angle (degrees) and springs it back elastically - wobbling signs, chest-opening jolts, portrait reactions. Emits On Punch Finished.")
# @ace_codegen_template("$JuiceBehavior.punch_rotation({degrees}, {duration})")
func punch_rotation(degrees: float, duration: float) -> void:
	if not (host is CanvasItem):
		return
	if host is Control:
		(host as Control).pivot_offset = (host as Control).size / 2.0
	if _punch_rot_tween != null and _punch_rot_tween.is_valid():
		_punch_rot_tween.kill()
	else:
		_punch_rot_rest = (host as CanvasItem).rotation
	(host as CanvasItem).rotation = _punch_rot_rest + deg_to_rad(degrees)
	var tw: Tween = create_tween()
	tw.tween_property(host, "rotation", _punch_rot_rest, maxf(duration, 0.001)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func() -> void: punch_finished.emit())
	_punch_rot_tween = tw

# @ace_action
# @ace_name("Punch Position")
# @ace_description("Kicks the host's position by an offset (pixels) and springs it back elastically - knockback reads, UI nudges, impact shoves away from an attacker. Emits On Punch Finished.")
# @ace_codegen_template("$JuiceBehavior.punch_position({offset}, {duration})")
func punch_position(offset: Vector2, duration: float) -> void:
	if not (host is Node2D or host is Control):
		return
	if _punch_pos_tween != null and _punch_pos_tween.is_valid():
		_punch_pos_tween.kill()
	else:
		_punch_pos_rest = host.position
	host.position = _punch_pos_rest + offset
	var tw: Tween = create_tween()
	tw.tween_property(host, "position", _punch_pos_rest, maxf(duration, 0.001)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func() -> void: punch_finished.emit())
	_punch_pos_tween = tw

# @ace_action
# @ace_name("Kick Camera Away From Point")
# @ace_description("Kicks the camera AWAY from a world position (an explosion, a hit source) and springs back - Recoil's directional sibling when you know the cause's location, so the kick always reads as pushback. Composes with Shake.")
# @ace_codegen_template("$JuiceBehavior.kick_away_from({world_position}, {strength})")
func kick_away_from(world_position: Vector2, strength: float) -> void:
	var cam: Camera2D = _camera()
	if cam == null:
		return
	var away: Vector2 = cam.get_screen_center_position() - world_position
	away = away.normalized() if away.length() > 0.001 else Vector2.UP
	_recoil_vec += away * strength
	set_process(true)

# @ace_action
# @ace_name("Start Ghost Trail")
# @ace_description("Starts stamping fading afterimages of the host's sprite behind it - dashes, teleports, speed power-ups, bullet-time evades. Works on a Sprite2D/AnimatedSprite2D host or the host's first Sprite2D child. Runs until Stop Ghost Trail.")
# @ace_codegen_template("$JuiceBehavior.start_ghost_trail({stamps_per_second}, {fade_seconds}, {tint})")
func start_ghost_trail(stamps_per_second: float, fade_seconds: float, tint: Color) -> void:
	_ghost_sprite = _resolve_ghost_sprite()
	_trail_interval = 1.0 / maxf(stamps_per_second, 0.1)
	_trail_fade = maxf(fade_seconds, 0.05)
	_trail_tint = tint
	_trail_timer = 0.0
	_trail_active = true
	set_process(true)

# @ace_action
# @ace_name("Stop Ghost Trail")
# @ace_description("Stops stamping afterimages (the ones already out finish fading on their own).")
# @ace_codegen_template("$JuiceBehavior.stop_ghost_trail()")
func stop_ghost_trail() -> void:
	_trail_active = false

# @ace_action
# @ace_name("Pulse Vignette")
# @ace_description("Darkens the screen edges to a color at a strength (0..1), then fades back out - taking damage, a near miss, holding your breath. Composes with Slowmo + Fade Screen Tint for last-stand moments.")
# @ace_codegen_template("$JuiceBehavior.pulse_vignette({strength}, {color}, {seconds})")
func pulse_vignette(strength: float, color: Color, seconds: float) -> void:
	_ensure_fx_overlay()
	if _fx_material == null:
		return
	if _vignette_tween != null and _vignette_tween.is_valid():
		_vignette_tween.kill()
	_fx_material.set_shader_parameter("vignette_color", Color(color.r, color.g, color.b, 1.0))
	_fx_material.set_shader_parameter("vignette_strength", clampf(strength, 0.0, 1.0))
	_fx_rect.visible = true
	var tw: Tween = create_tween()
	tw.tween_property(_fx_material, "shader_parameter/vignette_strength", 0.0, maxf(seconds, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.finished.connect(_fx_update_visibility)
	_vignette_tween = tw

# @ace_action
# @ace_name("Chromatic Kick")
# @ace_description("Splits the screen's color channels for an instant and settles back - the AAA impact frame. Fire with Shake + Hitstop on explosions and heavy hits.")
# @ace_codegen_template("$JuiceBehavior.chromatic_kick({strength}, {seconds})")
func chromatic_kick(strength: float, seconds: float) -> void:
	_ensure_fx_overlay()
	if _fx_material == null:
		return
	if _chroma_tween != null and _chroma_tween.is_valid():
		_chroma_tween.kill()
	_fx_material.set_shader_parameter("chroma_strength", clampf(strength, 0.0, 1.0))
	_fx_rect.visible = true
	var tw: Tween = create_tween()
	tw.tween_property(_fx_material, "shader_parameter/chroma_strength", 0.0, maxf(seconds, 0.01)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.finished.connect(_fx_update_visibility)
	_chroma_tween = tw

# @ace_action
# @ace_name("Chromatic Shake")
# @ace_description("Shakes the screen's color channels apart along a direction that moves - the Shake you feel, on the screen instead of the camera. Magnitude is how far they split in pixels, and a reducing shake falls to nothing over the duration while a constant one holds and then stops dead. Leave the angle below zero and the split wanders with the same noise the camera shake uses (so the two read as one hit); give it an angle and the split stays on that line and only breathes. Firing again restarts it. Slow motion glides it, a hitstop freezes it. The words for mode are the constants MODE_REDUCING, MODE_CONSTANT.")
# @ace_display_template("Chromatic shake [b]{magnitude}[/b] px for [b]{duration}[/b] s")
# @ace_param_options(mode reducing, constant)
# @ace_codegen_template("$JuiceBehavior.chromatic_shake({magnitude}, {duration}, "{mode}", {angle_degrees})")
func chromatic_shake(magnitude: float, duration: float, mode: String, angle_degrees: float) -> void:
	_ensure_fx_overlay()
	_chroma_shake_from = maxf(magnitude, 0.0)
	_chroma_shake_duration = maxf(duration, 0.01)
	_chroma_shake_hold = mode == "constant"
	_chroma_shake_angle = angle_degrees
	# Firing again RESTARTS the shake rather than stacking a second one on it: the same split, from
	# the top. The noise clock deliberately keeps running, so a second hit carries the wander on
	# instead of snapping the split back to where the first one started.
	_chroma_shake_elapsed = 0.0
	_chroma_shake_active = true
	if _fx_rect != null:
		_fx_rect.visible = true
	_chroma_shake_write()
	set_process(true)

# @ace_action
# @ace_name("Stop Chromatic Shake")
# @ace_description("Takes the chromatic shake off the screen at once - the way out of a constant one, and the way to end a reducing one early (a hit interrupted by a cutscene). The overlay hides itself unless a vignette, a kick or speed lines are still on it.")
# @ace_codegen_template("$JuiceBehavior.stop_chromatic_shake()")
func stop_chromatic_shake() -> void:
	_chroma_shake_active = false
	_chroma_shake_elapsed = 0.0
	_chroma_shake_magnitude = 0.0
	if _fx_material == null:
		return
	_fx_material.set_shader_parameter("chroma_shift", Vector2.ZERO)
	_fx_material.set_shader_parameter("chroma_intensity", 0.0)
	# Hands the overlay back: it hides itself unless a vignette, a kick or speed lines are still on it.
	_fx_update_visibility()

# @ace_action
# @ace_name("Set Speed Lines")
# @ace_description("Radial anime-style speed streaks at an intensity (0..1) that HOLD until you set 0 - sprints, dashes, adrenaline modes. Pair with Zoom By Percent or FOV punches for full sprint feel.")
# @ace_codegen_template("$JuiceBehavior.set_speed_lines({intensity})")
func set_speed_lines(intensity: float) -> void:
	_ensure_fx_overlay()
	if _fx_material == null:
		return
	_fx_material.set_shader_parameter("speed_lines", clampf(intensity, 0.0, 1.0))
	_fx_update_visibility()

# @ace_action
# @ace_name("Play Sound Varied")
# @ace_description("Plays a sound with a random pitch and volume wobble around the base - the #1 trick against repetitive footsteps, hits, coins, and clicks. Fire-and-forget (the player frees itself).")
# @ace_codegen_template("$JuiceBehavior.play_sound_varied({path}, {pitch_jitter}, {volume_jitter_db})")
func play_sound_varied(path: String, pitch_jitter: float, volume_jitter_db: float) -> void:
	_spawn_one_shot(path, 1.0 + randf_range(-pitch_jitter, pitch_jitter), randf_range(-absf(volume_jitter_db), 0.0))

# @ace_action
# @ace_name("Play Sound With Intensity")
# @ace_description("Plays a sound scaled by an intensity (0..1): quiet + lower-pitched when light, full + brighter when heavy - drive it, Shake, and Punch Scale from ONE hit-power value so light and heavy hits differ by one number.")
# @ace_codegen_template("$JuiceBehavior.play_sound_intensity({path}, {intensity})")
func play_sound_intensity(path: String, intensity: float) -> void:
	var power: float = clampf(intensity, 0.0, 1.0)
	_spawn_one_shot(path, lerpf(0.85, 1.15, power) * (1.0 + randf_range(-0.03, 0.03)), lerpf(-14.0, 0.0, power))

# @ace_action
# @ace_name("Count To")
# @ace_description("Eases a named display value toward a target over a duration - scores and gold ROLL instead of snapping. Read it with the Ticker Value expression; emits On Ticker Finished (with the name) when it lands.")
# @ace_codegen_template("$JuiceBehavior.count_to({ticker_name}, {target}, {duration})")
func count_to(ticker_name: String, target: float, duration: float) -> void:
	var from: float = float(_tickers.get(ticker_name, 0.0))
	_ticker_targets[ticker_name] = target
	var old_tween: Tween = _ticker_tweens.get(ticker_name, null)
	if old_tween != null and is_instance_valid(old_tween):
		old_tween.kill()
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: _tickers[ticker_name] = v, from, target, maxf(duration, 0.001)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.finished.connect(_finish_ticker.bind(ticker_name))
	_ticker_tweens[ticker_name] = tw

# @ace_action
# @ace_name("Set Ticker")
# @ace_description("Sets a named display value INSTANTLY (cancelling any roll) - initialise a score at 0, or snap on a reset.")
# @ace_codegen_template("$JuiceBehavior.set_ticker({ticker_name}, {value})")
func set_ticker(ticker_name: String, value: float) -> void:
	var old_tween: Tween = _ticker_tweens.get(ticker_name, null)
	if old_tween != null and is_instance_valid(old_tween):
		old_tween.kill()
	_tickers[ticker_name] = value
	_ticker_targets[ticker_name] = value

# @ace_action
# @ace_featured
# @ace_name("Moment")
# @ace_description("Plays a moment - a whole beat of feedback written down as a file: a hit's shake and freeze and flash, a win's swell, danger draining the colour out. The strength scales every amount in it, so a light hit and a heavy one are one moment at two numbers. Six starters ship beside the pack (impact, kill, triumph, danger, calm, cut); edit them, or name your own with Define Moment.")
# @ace_display_template("Moment [b]{moment_name}[/b] at [b]{strength}[/b]")
# @ace_param(moment_name, default: impact, desc: "Which moment to play. The six that ship are impact, kill, triumph, danger, calm and cut; Define Moment adds your own.")
# @ace_param(strength, default: 1, desc: "Scales every amount in the moment. 1 is the moment as written, 0.5 a lighter version of the same beat.")
# @ace_codegen_template("$JuiceBehavior.moment("{moment_name}", {strength})")
func moment(moment_name: String, strength: float) -> void:
	if _play_moment_block(moment_name, strength):
		return
	var played: Resource = _moment_named(moment_name)
	if played == null:
		push_warning("Moment: nothing is called \"%s\" - define it with Define Moment, or put a moment file of that name in %s." % [moment_name, PROJECT_MOMENT_DIRECTORY])
		return
	_moment_walk(_moment_key(moment_name), _moment_steps(played), strength, false)

# @ace_action
# @ace_name("Define Moment")
# @ace_description("Points a name at a moment file, for the whole game: every Juice node's Moment row finds it afterwards. Use it to play a moment you keep somewhere else in the project, or to swap which file a name means (a boss fight that hits harder). An empty slot takes the name away again.")
# @ace_display_template("Define moment [b]{moment_name}[/b] as [b]{moment}[/b]")
# @ace_param(moment_name, default: impact, desc: "The name every Moment row will use for this file afterwards.")
# @ace_param(moment, hint: resource_path, default: preload("res://eventsheet_addons/juice/impact.tres"), desc: "The moment file. Pick one with the browse button, or leave it empty to take the name away again.")
# @ace_codegen_template("$JuiceBehavior.define_moment("{moment_name}", {moment})")
@warning_ignore("shadowed_variable")  # `moment` is this row's frozen parameter name
func define_moment(moment_name: String, moment: Resource) -> void:
	var word: String = moment_name.strip_edges().to_lower()
	if word.is_empty():
		return
	if moment == null:
		_moments.erase(word)
		return
	_moments[word] = moment

# @ace_action
# @ace_name("Play Moment At")
# @ace_description("Plays a moment WHERE it happened, so a far explosion is felt less than a near one. The strength falls off between that place and the edge of the range, and a moment that happened outside the range does not play at all. Leave the range at 0 and it plays everywhere at full strength, exactly as Moment does. Whatever is left is scaled by Set Moment Strength before anything is felt. The words for falloff are the constants FALLOFF_LINEAR, FALLOFF_SMOOTH, FALLOFF_NONE.")
# @ace_display_template("Moment [b]{moment_name}[/b] at [b]{strength}[/b] from [i]{from}[/i] within [b]{within}[/b]")
# @ace_param(moment_name, default: impact, desc: "Which moment to play - the same name Moment takes.")
# @ace_param(strength, default: 1, desc: "The strength before the distance is paid for. 1 is the moment as written.")
# @ace_param(from, desc: "Where it happened: the node the moment belongs to. Empty means everywhere, at full strength.")
# @ace_param(within, default: 600, desc: "How far the moment reaches, in the same units the game measures in. 0 = everywhere.")
# @ace_param(falloff, options: linear|smooth|none, default: linear, desc: "How the strength fades across the range: linear is a straight line, smooth rounds the shoulders, none holds full strength right up to the edge.")
# @ace_codegen_template("$JuiceBehavior.play_moment_at("{moment_name}", {strength}, {from}, {within}, "{falloff}")")
func play_moment_at(moment_name: String, strength: float, from: Node, within: float, falloff: String) -> void:
	var here: float = MomentRunner.strength_at(host, strength * _moment_strength, from, within, falloff)
	if here <= 0.0:
		return
	moment(moment_name, here)

# @ace_action
# @ace_name("Set Moment Strength")
# @ace_description("Turns down what Play Moment At feels, by one number - a quiet scene at 0.4, a boss fight at 1.5, an accessibility setting at whatever the player chose. It is the strength THAT row hands on, and only that row: a plain Moment row plays a beat at the strength written on it, and the moments themselves are untouched either way.")
# @ace_display_template("Set moment strength to [b]{value}[/b]")
# @ace_param(value, default: 1, desc: "1 is Play Moment At as written, 0.5 half as much of everything it feels, 0 nothing felt at all.")
# @ace_codegen_template("$JuiceBehavior.set_moment_strength({value})")
func set_moment_strength(value: float) -> void:
	_moment_strength = maxf(value, 0.0)

# @ace_expression
# @ace_name("Moment Strength")
# @ace_description("The number Play Moment At scales a moment by before the distance is paid for - what Set Moment Strength last wrote, and 1 until it has been written. A plain Moment row does not read it: that row plays a beat at the strength written on the row itself.")
# @ace_codegen_template("$JuiceBehavior.moment_strength()")
func moment_strength() -> float:
	return _moment_strength

# @ace_action
# @ace_name("Moment Step")
# @ace_description("Plays ONE step of a moment - a shake, a hitstop, a flash - with no file behind it. It is the same step a moment file holds, played by the same code, so a beat written as rows and a beat kept as a file do exactly the same thing. Use it to write a beat straight into a sheet, or as the step of a Moment block. The strength scales the amounts a player sees, exactly as it does inside a moment. The words for verb are the constants VERB_SHAKE, VERB_HITSTOP, VERB_SLOWMO, VERB_FLASH, VERB_PUNCH, VERB_ZOOM, VERB_SHOCKWAVE, VERB_CHROMATIC, VERB_PULSE, VERB_HOLD.")
# @ace_display_template("Moment step [b]{verb}[/b] at [b]{amount}[/b] for [b]{seconds}[/b] s")
# @ace_param(verb, options: shake|hitstop|slowmo|flash|punch|zoom|shockwave|chromatic|pulse|hold, default: shake, desc: "What this step does - the same ten words a moment file's steps are made of.")
# @ace_param(amount, default: 0.4, desc: "How much of it: a shake's amplitude, a flash's distance towards the colour, a zoom's percentage, for a hitstop the time scale it freezes to (0 is a full stop, 1 changes nothing), and for a slowmo the time scale it slows to.")
# @ace_param(effect, desc: "The extra word two steps need: the colour a flash goes to, and the name of the post effect a pulse or a hold reaches for. Leave it empty for the rest.")
# @ace_param(seconds, default: 0, desc: "How long it lasts. 0 lets the step use its own natural length.")
# @ace_param(strength, default: 1, desc: "Scales what a player sees, exactly as a moment's own strength does. 1 is the step as written.")
# @ace_codegen_template("$JuiceBehavior.moment_step("{verb}", {amount}, "{effect}", {seconds}, {strength})")
func moment_step(verb: String, amount: float, effect: String, seconds: float, strength: float) -> void:
	_play_moment_step({"verb": verb, "amount": amount, "effect": effect, "seconds": seconds}, strength)

# @ace_action
# @ace_name("Play Moment Backwards")
# @ace_description("Plays a moment from its LAST step to its first. A hover-out is the hover-in read the other way, a door closing is the door opening backwards, and neither needs a second moment kept in step with the first by hand. Every step is played either way - a beat in reverse is still the whole beat - and the amounts are scaled and held to the no-flashing ceiling exactly as they are forwards.")
# @ace_display_template("Play moment [b]{moment_name}[/b] backwards at [b]{strength}[/b]")
# @ace_param(moment_name, default: hover, desc: "Which moment to play in reverse - the same name Moment takes.")
# @ace_param(strength, default: 1, desc: "Scales every amount in the moment, exactly as playing it forwards does.")
# @ace_codegen_template("$JuiceBehavior.moment_backwards("{moment_name}", {strength})")
func moment_backwards(moment_name: String, strength: float) -> void:
	var written: String = _moment_block_method(moment_name, "_backwards")
	if not written.is_empty():
		host.call(written, strength, null)
		return
	if not _moment_block_method(moment_name, "").is_empty():
		push_warning("Moment: the beat \"%s\" is written as rows, and rows have no way back of their own - write a moment_%s_backwards on the host, or keep that beat as a file." % [moment_name, moment_name.strip_edges().replace(" ", "_")])
		return
	var played: Resource = _moment_named(moment_name)
	if played == null:
		push_warning("Moment: nothing is called \"%s\" - define it with Define Moment, or put a moment file of that name in %s." % [moment_name, PROJECT_MOMENT_DIRECTORY])
		return
	_moment_walk(_moment_key(moment_name), _moment_steps(played), strength, true)

# @ace_action
# @ace_name("Revert Moment")
# @ace_description("Turns a moment that is still playing around from WHERE IT IS: every value its steps wrote walks home to what it was when the beat began, over the beat's own length, and the steps that cannot be undone - a shake already felt, a hitstop already let go - are stepped over rather than fired again. This is the hover-out that does not have to know how far the hover-in got.")
# @ace_display_template("Revert moment [b]{moment_name}[/b]")
# @ace_param(moment_name, default: hover, desc: "Which moment to turn around. A moment that is not playing is left alone.")
# @ace_codegen_template("$JuiceBehavior.moment_revert("{moment_name}")")
func moment_revert(moment_name: String) -> void:
	var key: String = _moment_key(moment_name)
	if not _moment_plays.has(key):
		return
	var play: MomentPlay = _moment_plays[key]
	# The beat's own tweens are stopped before the way home is walked: a value being lerped back
	# while the tween that took it out is still writing would be two hands on the same number.
	_moment_let_go(play.start.keys())
	var from: Dictionary = {}
	for touched: String in play.start.keys():
		var now: Variant = _moment_value_of(touched)
		if now != null:
			from[touched] = now
	play.from = from
	play.reverting = true
	play.revert_span = maxf(play.span, 0.001)
	play.revert_left = play.revert_span
	for at: int in MomentRunner.revert_order(play.steps):
		var step: Variant = play.steps[at]
		if step is Dictionary:
			_moment_stepping(key, MomentRunner.step_label(step as Dictionary, at))
	set_process(true)

# @ace_action
# @ace_name("Skip Moment To End")
# @ace_description("Ends a moment NOW, on the values it would have finished on: a held effect lands at its full strength, a freeze lets time go, a shake settles. The way out of an intro somebody has seen twenty times, and the way a cutscene skip leaves nothing half-played. It fires On Moment Skipped, then On Moment Finished with Moment Was Cut Short true.")
# @ace_display_template("Skip moment [b]{moment_name}[/b] to the end")
# @ace_param(moment_name, default: intro, desc: "Which moment to jump to the end of. A moment that is not playing is left alone.")
# @ace_codegen_template("$JuiceBehavior.moment_skip_to_end("{moment_name}")")
func moment_skip_to_end(moment_name: String) -> void:
	var key: String = _moment_key(moment_name)
	if not _moment_plays.has(key):
		return
	var play: MomentPlay = _moment_plays[key]
	_moment_end_pulses(key)
	var ends: Dictionary = play.end
	for touched: String in ends.keys():
		_moment_write_value(touched, ends[touched])
	for step: Variant in play.steps:
		if step is Dictionary and str((step as Dictionary).get("verb", "")).strip_edges().to_lower() == "shake":
			stop_shake()
			break
	moment_skipped.emit(key)
	_moment_end(key, true)

# @ace_action
# @ace_name("Restore Moment Values")
# @ace_description("Puts back every value a moment moved, to what it was the first time that moment touched it - the tint, the scale, the zoom, the time scale, the effects held on the screen. Leave the name empty and every moment this node has played is put back, which is what a scene wants on the way out. It plays nothing and undoes nothing that was not a moment's doing.")
# @ace_display_template("Restore what moment [b]{moment_name}[/b] changed")
# @ace_param(moment_name, desc: "Which moment's values to put back. Leave it empty for every moment this node has played.")
# @ace_codegen_template("$JuiceBehavior.moment_restore_values("{moment_name}")")
func moment_restore_values(moment_name: String) -> void:
	var key: String = _moment_key(moment_name)
	if key.is_empty():
		for named: Variant in _moment_ledger.keys():
			_moment_put_back(str(named))
		return
	_moment_put_back(key)

# @ace_condition
# @ace_name("Moment Is Playing")
# @ace_description("True while a moment is still in the air on this node - between its first step and the end of its longest one. Leave the name empty to ask about any moment at all.")
# @ace_param(moment_name, desc: "Which moment to ask about. Empty asks whether any moment is playing.")
# @ace_codegen_template("$JuiceBehavior.moment_is_playing("{moment_name}")")
func moment_is_playing(moment_name: String) -> bool:
	var key: String = _moment_key(moment_name)
	if key.is_empty():
		return not _moment_plays.is_empty()
	return _moment_plays.has(key)

# @ace_condition
# @ace_name("Moment Is Reverting")
# @ace_description("True while a moment is walking back to where it started, rather than playing forwards - so a hover-in row can refuse to fire again while the hover-out is still on its way home.")
# @ace_param(moment_name, desc: "Which moment to ask about. Empty asks whether any moment is reverting.")
# @ace_codegen_template("$JuiceBehavior.moment_is_reverting("{moment_name}")")
func moment_is_reverting(moment_name: String) -> bool:
	var key: String = _moment_key(moment_name)
	if key.is_empty():
		for play: MomentPlay in _moment_plays.values():
			if play.reverting:
				return true
		return false
	if not _moment_plays.has(key):
		return false
	return (_moment_plays[key] as MomentPlay).reverting

# @ace_condition
# @ace_name("Moment Was Cut Short")
# @ace_description("True when the LAST play of this moment did not run its course - it was skipped to the end, or reverted - and false when it played all the way through. Ask it inside On Moment Finished to tell the beat that landed from the beat somebody walked out of.")
# @ace_param(moment_name, default: intro, desc: "Which moment's last play to ask about.")
# @ace_codegen_template("$JuiceBehavior.moment_was_cut_short("{moment_name}")")
func moment_was_cut_short(moment_name: String) -> bool:
	return bool(_moment_cut.get(_moment_key(moment_name), false))

# @ace_expression
# @ace_name("Moment Progress")
# @ace_description("How far through a moment this node is, from 0 at its first frame to 1 at its last. A moment that is not playing answers 0, and a beat of instant steps is over the moment it begins.")
# @ace_param(moment_name, default: intro, desc: "Which moment to measure.")
# @ace_codegen_template("$JuiceBehavior.moment_progress("{moment_name}")")
func moment_progress(moment_name: String) -> float:
	var key: String = _moment_key(moment_name)
	if not _moment_plays.has(key):
		return 0.0
	var play: MomentPlay = _moment_plays[key]
	return MomentRunner.progress_of(play.span - play.left, play.span)

# @ace_expression
# @ace_name("Moment Elapsed")
# @ace_description("How many seconds a moment has been playing. A moment that is not playing answers 0. Use it to draw a bar over a long beat, or to hold a row back until a beat is a certain way in.")
# @ace_param(moment_name, default: intro, desc: "Which moment to measure.")
# @ace_codegen_template("$JuiceBehavior.moment_elapsed("{moment_name}")")
func moment_elapsed(moment_name: String) -> float:
	var key: String = _moment_key(moment_name)
	if not _moment_plays.has(key):
		return 0.0
	var play: MomentPlay = _moment_plays[key]
	return maxf(play.span - play.left, 0.0)

# @ace_expression
# @ace_name("Moment Step Name")
# @ace_description("What the LAST step of a moment was called - its own label when it was given one, else the word it is made of. It is the same name On Moment Step carries, so a debug line and a trigger say the same thing about the same step.")
# @ace_param(moment_name, default: intro, desc: "Which moment to ask about.")
# @ace_codegen_template("$JuiceBehavior.moment_step_name("{moment_name}")")
func moment_step_name(moment_name: String) -> String:
	var key: String = _moment_key(moment_name)
	if not _moment_plays.has(key):
		return ""
	return (_moment_plays[key] as MomentPlay).step

# @ace_action
# @ace_name("Shake Channel")
# @ace_description("Says one shake to a whole CHANNEL: everything listening on it shakes, and nothing else in the game hears a thing. A channel is a GROUP - the same groups the Node dock shows - so a passing truck reaches the props, a hit reaches the HUD panels, and neither side needs a reference to the other. Each listener decides what it shakes: the camera, itself, or the screen.")
# @ace_display_template("Shake channel [b]{channel}[/b] with [b]{magnitude}[/b] for [b]{seconds}[/b] s")
# @ace_param(channel, default: props, desc: "Which channel to shake - a group name. Everything listening on it hears this; everything else does not.")
# @ace_param(magnitude, default: 0.5, desc: "How hard: 0 to 1 for a listener shaking the camera, pixels for one shaking itself or the screen.")
# @ace_param(seconds, default: 0.6, desc: "How long the shake lasts before it has faded to nothing.")
# @ace_codegen_template("$JuiceBehavior.shake_channel("{channel}", {magnitude}, {seconds})")
func shake_channel(channel: String, magnitude: float, seconds: float) -> void:
	if not is_inside_tree():
		return
	get_tree().call_group(StringName(channel), "shake_from_channel", magnitude, seconds)

# @ace_action
# @ace_name("Listen On Channel")
# @ace_description("Makes this node a LISTENER: whenever that channel is shaken, this node shakes too. The channel is a group, so this row is the group the Node dock shows, joined from the sheet. The second field is what this node shakes, and it is its answer on every channel it listens on - a listener has one way of shaking, and a second row on another channel does not give it a second one.")
# @ace_display_template("Listen on channel [b]{channel}[/b] and shake [b]{shakes}[/b]")
# @ace_param(channel, default: props, desc: "Which channel to listen on - a group name. Say it once, at the start of the scene.")
# @ace_param(shakes, options: the camera|this node|the screen, default: this node, desc: "What this node moves when the channel speaks: the camera the player looks through, this node itself, or the screen's colour channels.")
# @ace_codegen_template("$JuiceBehavior.listen_on_channel("{channel}", "{shakes}")")
func listen_on_channel(channel: String, shakes: String) -> void:
	add_to_group(StringName(channel), true)
	_channel_shakes = shakes

# @ace_action
# @ace_name("Stop Listening On Channel")
# @ace_description("Takes this node off a channel: it stops hearing that channel's shakes and settles back to the pose it was found in. Every other channel it listens on is left alone.")
# @ace_display_template("Stop listening on channel [b]{channel}[/b]")
# @ace_param(channel, default: props, desc: "Which channel to stop hearing.")
# @ace_codegen_template("$JuiceBehavior.stop_listening_on_channel("{channel}")")
func stop_listening_on_channel(channel: String) -> void:
	if is_in_group(StringName(channel)):
		remove_from_group(StringName(channel))
	_channel_put_back()

## Drives an ANCHORED zoom: keeps _zoom_anchor pinned under the same screen point as the zoom
## interpolates (mouse-wheel-to-cursor feel). Called by Zoom Toward Point's tween each frame.
func _zoom_anchored_step(f: float) -> void:
	var cam: Camera2D = _camera()
	if cam == null:
		return
	var z: Vector2 = _zoom_from.lerp(_zoom_to, f)
	z.x = maxf(z.x, 0.001)
	z.y = maxf(z.y, 0.001)
	cam.zoom = z
	cam.global_position = _zoom_anchor - (_zoom_anchor - _zoom_cam_from) * (_zoom_from / z)

# @ace_condition
# @ace_name("Is Shaking")
# @ace_codegen_template("$JuiceBehavior.is_shaking()")
func is_shaking() -> bool:
	return trauma > 0.0 or not _timed_shakes.is_empty()

# @ace_expression
# @ace_name("Trauma")
# @ace_codegen_template("$JuiceBehavior.current_trauma()")
func current_trauma() -> float:
	return trauma

# @ace_condition
# @ace_name("Is Hitstopped")
# @ace_codegen_template("$JuiceBehavior.is_hitstopped()")
func is_hitstopped() -> bool:
	return _hitstop_active

func _set_time_scale(s: float) -> void:
	Engine.time_scale = s

## Maps a slowmo easing-curve name (Inspector enum) to a Tween.TransitionType.
func _slowmo_trans(easing_name: String) -> int:
	match easing_name:
		SLOWMO_TRANS_LINEAR: return Tween.TRANS_LINEAR
		SLOWMO_TRANS_QUAD: return Tween.TRANS_QUAD
		SLOWMO_TRANS_CUBIC: return Tween.TRANS_CUBIC
		SLOWMO_TRANS_EXPO: return Tween.TRANS_EXPO
		SLOWMO_TRANS_CIRC: return Tween.TRANS_CIRC
		SLOWMO_TRANS_BACK: return Tween.TRANS_BACK
		_: return Tween.TRANS_SINE

## Maps a slowmo easing-direction name (Inspector enum) to a Tween.EaseType.
func _slowmo_ease(easing_name: String) -> int:
	match easing_name:
		SLOWMO_EASE_IN: return Tween.EASE_IN
		SLOWMO_EASE_IN_OUT: return Tween.EASE_IN_OUT
		SLOWMO_EASE_OUT_IN: return Tween.EASE_OUT_IN
		_: return Tween.EASE_OUT

## Applies a scale to the host whether it's a Node2D or a Control (centring a Control's pivot so
## it scales from the middle). Used by Spring Squash's per-frame integrator.
func _apply_host_scale(s: Vector2) -> void:
	if host is Node2D:
		(host as Node2D).scale = s
	elif host is Control:
		var c: Control = host as Control
		c.pivot_offset = c.size / 2.0
		c.scale = s

# @ace_hidden
func _ensure_tint_overlay() -> void:
	if _tint_overlay != null or not is_inside_tree():
		return
	_tint_overlay = CanvasLayer.new()
	_tint_overlay.layer = 90
	add_child(_tint_overlay)
	_tint_rect = ColorRect.new()
	_tint_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tint_overlay.add_child(_tint_rect)

# @ace_action
# @ace_name("Set Host Tint")
# @ace_codegen_template("$JuiceBehavior.set_host_tint({color}, {strength})")
## Tints the HOST object: blends its color toward the tint by Strength (0 = its own
## colors untouched, 1 = fully the tint color) - the classic object tint, with the
## strength as your opacity dial. Children inherit (modulate).
func set_host_tint(color: Color, strength: float) -> void:
	if host is CanvasItem:
		(host as CanvasItem).modulate = Color.WHITE.lerp(Color(color.r, color.g, color.b, 1.0), clampf(strength, 0.0, 1.0))

# @ace_action
# @ace_name("Clear Host Tint")
# @ace_codegen_template("$JuiceBehavior.clear_host_tint()")
## Removes the host tint (back to its own colors).
func clear_host_tint() -> void:
	if host is CanvasItem:
		(host as CanvasItem).modulate = Color.WHITE

# @ace_action
# @ace_name("Set Screen Tint")
# @ace_codegen_template("$JuiceBehavior.set_screen_tint({color}, {strength})")
## Washes the WHOLE SCREEN with a color at Strength opacity (0..1) - damage red,
## poison green, night blue, flashback sepia. Call again to retune; strength 0 clears.
func set_screen_tint(color: Color, strength: float) -> void:
	_ensure_tint_overlay()
	if _tint_rect != null:
		_tint_rect.color = Color(color.r, color.g, color.b, clampf(strength, 0.0, 1.0))
		_tint_rect.visible = _tint_rect.color.a > 0.001

# @ace_action
# @ace_name("Fade Screen Tint")
# @ace_codegen_template("$JuiceBehavior.fade_screen_tint({seconds})")
## Fades the screen tint's strength to zero over the given seconds - the damage-flash
## pattern: Set Screen Tint red 0.4, then Fade Screen Tint 0.3.
func fade_screen_tint(seconds: float) -> void:
	if _tint_rect == null or not _tint_rect.visible:
		return
	create_tween().tween_property(_tint_rect, "color:a", 0.0, maxf(seconds, 0.01))

# @ace_action
# @ace_name("Clear Screen Tint")
# @ace_codegen_template("$JuiceBehavior.clear_screen_tint()")
## Removes the screen tint instantly.
func clear_screen_tint() -> void:
	if _tint_rect != null:
		_tint_rect.visible = false

# @ace_expression
# @ace_name("Ticker Value")
# @ace_codegen_template("$JuiceBehavior.ticker_value({ticker_name})")
## What a ticker currently SHOWS - the eased value Count To is rolling toward its target.
## Print or draw this instead of the real variable and scores roll instead of snapping.
func ticker_value(ticker_name: String) -> float:
	return float(_tickers.get(ticker_name, 0.0))

# @ace_hidden
func _finish_ticker(ticker_name: String) -> void:
	_tickers[ticker_name] = _ticker_targets.get(ticker_name, _tickers.get(ticker_name, 0.0))
	ticker_finished.emit(ticker_name)

# @ace_hidden
## Stamps one fading copy of the cached sprite behind it - the trail's per-tick brush. Live
## ghosts are capped (oldest freed) so a high stamp rate with a long fade can't pile up.
func _stamp_ghost() -> void:
	var trail_host: Node2D = host as Node2D
	if _ghost_sprite == null or not is_instance_valid(_ghost_sprite) or trail_host == null or not trail_host.is_inside_tree() or trail_host.get_parent() == null:
		return
	# Drop freed ghosts, then cap: free the oldest until there is room for one more.
	_ghosts = _ghosts.filter(func(g: Variant) -> bool: return is_instance_valid(g))
	while _ghosts.size() >= _MAX_GHOSTS:
		var oldest: Node = _ghosts.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var ghost: Sprite2D = Sprite2D.new()
	if _ghost_sprite is Sprite2D:
		var sprite: Sprite2D = _ghost_sprite as Sprite2D
		ghost.texture = sprite.texture
		ghost.hframes = sprite.hframes
		ghost.vframes = sprite.vframes
		ghost.frame = sprite.frame
		ghost.region_enabled = sprite.region_enabled
		ghost.region_rect = sprite.region_rect
		ghost.flip_h = sprite.flip_h
		ghost.flip_v = sprite.flip_v
		ghost.centered = sprite.centered
		ghost.offset = sprite.offset
	elif _ghost_sprite is AnimatedSprite2D:
		var animated: AnimatedSprite2D = _ghost_sprite as AnimatedSprite2D
		if animated.sprite_frames == null:
			ghost.queue_free()
			return
		ghost.texture = animated.sprite_frames.get_frame_texture(animated.animation, animated.frame)
		ghost.flip_h = animated.flip_h
		ghost.flip_v = animated.flip_v
		ghost.centered = animated.centered
		ghost.offset = animated.offset
	if ghost.texture == null:
		ghost.queue_free()
		return
	ghost.modulate = _trail_tint
	ghost.z_index = _ghost_sprite.z_index - 1
	# Parent to the host's parent (a sibling), NOT the sprite, so a ghost STAYS PUT as the host
	# moves on - a trail behind it, positioned at the sprite's current world transform.
	trail_host.get_parent().add_child(ghost)
	ghost.global_transform = _ghost_sprite.global_transform
	_ghosts.append(ghost)
	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, maxf(_trail_fade, 0.05))
	tw.finished.connect(ghost.queue_free)

# @ace_hidden
## Spawns a throwaway one-shot AudioStreamPlayer (frees itself when done).
func _spawn_one_shot(path: String, pitch: float, volume_db: float) -> void:
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream
	player.pitch_scale = maxf(pitch, 0.05)
	player.volume_db = volume_db
	add_child(player)
	# A sound asked for during a pause is still heard: from Godot 4.8 a player that cannot process starts paused.
	if is_inside_tree() and not can_process():
		player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.finished.connect(player.queue_free)
	player.play()

# @ace_hidden
func _ensure_fx_overlay() -> void:
	if _fx_layer != null or not is_inside_tree():
		return
	_fx_layer = CanvasLayer.new()
	_fx_layer.layer = 91
	add_child(_fx_layer)
	_fx_rect = ColorRect.new()
	_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_material = ShaderMaterial.new()
	_fx_material.shader = Shader.new()
	add_to_group(EFFECT_QUALITY_GROUP)
	# The quality can change while this node is out of the tree.
	tree_entered.connect(follow_effect_quality)
	follow_effect_quality()
	# Seed every uniform so get_shader_parameter never returns null: reading an un-set uniform
	# returns null (NOT the shader default), and _fx_update_visibility's float() would fault on it
	# whenever only one of the effects had been used.
	_fx_material.set_shader_parameter("vignette_strength", 0.0)
	_fx_material.set_shader_parameter("chroma_strength", 0.0)
	_fx_material.set_shader_parameter("chroma_shift", Vector2.ZERO)
	_fx_material.set_shader_parameter("chroma_intensity", 0.0)
	_fx_material.set_shader_parameter("speed_lines", 0.0)
	_fx_rect.material = _fx_material
	_fx_rect.visible = false
	_fx_layer.add_child(_fx_rect)

# @ace_hidden
## Puts the overlay at the effect quality the game has chosen.
func follow_effect_quality() -> void:
	# A shader that asks for a mipmap filter makes Godot work out a row of softer copies of the screen in every frame it is
	# drawn, which is about half of what the overlay costs. Lighter does without them.
	if _fx_material == null:
		return
	var code: String = _FX_SHADER
	if int(Engine.get_meta(EFFECT_QUALITY_META, 0)) == 1:
		code = code.replace("filter_linear_mipmap", "filter_linear")
	if _fx_material.shader.code != code:
		_fx_material.shader.code = code

# @ace_hidden
func _fx_update_visibility() -> void:
	if _fx_rect == null or _fx_material == null:
		return
	_fx_rect.visible = float(_fx_material.get_shader_parameter("vignette_strength")) > 0.001 \
			or float(_fx_material.get_shader_parameter("chroma_strength")) > 0.001 \
			or float(_fx_material.get_shader_parameter("chroma_intensity")) > 0.001 \
			or float(_fx_material.get_shader_parameter("speed_lines")) > 0.001

# @ace_hidden
## Whether this player has asked for no flashing.
func _chroma_shake_quiet() -> bool:
	return bool(Engine.get_meta(NO_FLASHING_META, false))

# @ace_hidden
## How fast the split's direction wanders: the same knob the camera shake scrolls its noise at,
## halved while no flashing is on.
func _chroma_shake_rate() -> float:
	return shake_frequency * (0.5 if _chroma_shake_quiet() else 1.0)

# @ace_hidden
## One sample of the shared noise at the shake's own clock - what makes the split move.
func _chroma_shake_wander() -> float:
	if _noise == null:
		return 0.0
	return _noise.get_noise_2d(_chroma_shake_phase, 0.0)

# @ace_hidden
## How much of the shake is left: all of it while a constant one holds, and a straight line down
## to nothing while a reducing one runs.
func _chroma_shake_fade() -> float:
	if not _chroma_shake_active:
		return 0.0
	if _chroma_shake_hold:
		return 1.0
	return clampf(1.0 - _chroma_shake_elapsed / maxf(_chroma_shake_duration, 0.0001), 0.0, 1.0)

# @ace_hidden
## Which way the split points this frame: the angle it was told, or the shared noise walking it
## around. Without a seeded noise (a shake fired before _ready) it points right rather than
## nowhere, so the effect is still visible.
##
## It is a UNIT direction whichever way it came, because the magnitude beside it is the whole
## promise: 12 pixels asked for is 12 pixels wide on screen, and the expression that answers 12
## is answering about the same split. The noise therefore picks the ANGLE - one full turn per
## unit of noise - rather than the vector. Reading a PAIR of samples as the vector instead would
## hand back a direction shorter than one almost always, and nothing at all in the frames where
## both samples crossed zero together, so the split would quietly be a fraction of what the row
## and the expression both said it was.
func _chroma_shake_direction() -> Vector2:
	if _chroma_shake_angle >= 0.0:
		return Vector2.from_angle(deg_to_rad(_chroma_shake_angle))
	if _noise == null:
		return Vector2.RIGHT
	return Vector2.from_angle(_chroma_shake_wander() * TAU)

# @ace_hidden
## The magnitude the shake itself is at this frame, in pixels: what was asked for, less the
## falloff spent, less the wander a fixed angle leaves on the amount, halved while no flashing
## is on. The player's effect-strength dial is spent on top of this, where the frame is written.
func _chroma_shake_amount() -> float:
	var amount: float = _chroma_shake_from * _chroma_shake_fade()
	if _chroma_shake_angle >= 0.0:
		amount *= 1.0 - CHROMA_SHAKE_WANDER * absf(_chroma_shake_wander())
	if _chroma_shake_quiet():
		amount *= 0.5
	return amount

# @ace_hidden
## Writes this frame of the shake onto the overlay shader. The shift is in pixels here and in
## screen fractions there, so it is divided by the viewport - a 12-pixel split is 12 pixels wide
## on every resolution. The magnitude is kept whether or not there is a shader to write to, so
## the expression answers off-tree (and headless) exactly as it does on screen - and it is
## stored AFTER the effect-strength dial, because the expression's promise is to answer with
## the width the screen is showing, not the width the row asked for before the player's
## setting was spent on it.
func _chroma_shake_write() -> void:
	# The same global dial the camera effects are scaled by, so a player who turned the shake
	# down turned this down with it.
	var effect_strength: float = float(Engine.get_meta("effect_strength", 1.0))
	_chroma_shake_magnitude = _chroma_shake_amount() * effect_strength
	if _fx_material == null:
		return
	var span: Vector2 = Vector2(1.0, 1.0)
	var vp: Viewport = get_viewport()
	if vp != null:
		span = vp.get_visible_rect().size
	span = Vector2(maxf(span.x, 1.0), maxf(span.y, 1.0))
	var shift: Vector2 = _chroma_shake_direction() * _chroma_shake_magnitude
	_fx_material.set_shader_parameter("chroma_shift", shift / span)
	# The falloff is spent ONCE, and it is spent on the shift above. This dial is how far the
	# shaken taps are mixed in at all, so writing the fade here as well would square the curve:
	# a reducing shake would be a quarter of itself half way through while the row, the docs and
	# the expression all promised half. It is a GATE - on while a shake runs, and put back to 0
	# by Stop Chromatic Shake - which is also what the overlay's visibility check reads it as.
	_fx_material.set_shader_parameter("chroma_intensity", 1.0)

# @ace_hidden
## One frame of the shake. The clock is advanced by DELTA, which the engine has already scaled
## by time: slow motion glides the split, a hitstop freezes it mid-frame, and the duration
## stretches with them - the shake belongs to the game's time, not the wall clock. The noise
## clock takes the wander rate on the way in, so a rate that changes mid-shake bends the walk
## from here on rather than moving where the whole walk so far was read from.
func _chroma_shake_step(delta: float) -> void:
	if not _chroma_shake_active:
		return
	_chroma_shake_phase += delta * _chroma_shake_rate()
	_chroma_shake_elapsed += delta
	if _chroma_shake_elapsed >= _chroma_shake_duration:
		# A reducing shake has reached nothing and a constant one has held long enough: both end
		# here, the overlay is put back to clean, and the tick parks itself on the next pass.
		stop_chromatic_shake()
		return
	_chroma_shake_write()

# @ace_condition
# @ace_name("Is Chromatic Shaking")
# @ace_codegen_template("$JuiceBehavior.is_chromatic_shaking()")
## Whether a chromatic shake is running right now - true from the row that fires it until the
## duration is up or Stop Chromatic Shake takes it off.
func is_chromatic_shaking() -> bool:
	return _chroma_shake_active

# @ace_expression
# @ace_name("Chromatic Shake Magnitude")
# @ace_codegen_template("$JuiceBehavior.chromatic_shake_magnitude()")
## How wide the split is right now, in pixels: the magnitude after the falloff, the wander, the
## no-flashing halving and the player's effect-strength dial - the width the screen is showing,
## not the width the row asked for. Zero when nothing is shaking. Drive a rumble or a HUD wobble
## from it and the whole hit reads as one thing.
func chromatic_shake_magnitude() -> float:
	return _chroma_shake_magnitude

# @ace_hidden
## A moment written as ROWS rather than as a file. A Moment block compiles to one coroutine on the
## host - `func moment_<name>(strength, from)` - so a name the host answers to that way is played by
## the very same rows that play a file, and a game can keep some of its beats in files and write the
## rest down in the sheet without either row knowing the difference.
##
## The beat is STARTED and not waited for, which is what a Moment row has always done: it runs on its
## own clock while the event that fired it carries on. Nothing is handed to the block as a place,
## because a row that has a place of its own has already paid for the distance and paying twice would
## quieten a near hit for being near.
##
## IT STILL OPENS A PLAY, so On Moment Started, On Moment Finished and Moment Is Playing answer for
## a beat written as rows exactly as they do for one written as a file. What that play cannot have is
## a book of values: a block's rows are the host's own code, and nothing here can know what they
## wrote, so Revert and Restore have nothing of a block beat to put back. The play closes when the
## coroutine says it is done - a block with no waits in it is over the moment it is called.
func _play_moment_block(moment_name: String, strength: float) -> bool:
	var word: String = moment_name.strip_edges().replace(" ", "_")
	if host == null or not word.is_valid_identifier():
		return false
	var written: String = "moment_" + word
	if not host.has_method(written):
		return false
	var key: String = _moment_key(moment_name)
	_moment_begin(key, [])
	var running: Variant = host.call(written, strength, null)
	if running is Signal:
		# A coroutine called and not awaited hands back the signal it finishes on.
		(running as Signal).connect(_moment_block_done.bind(key), CONNECT_ONE_SHOT)
		return true
	_moment_end(key, false)
	return true

# @ace_hidden
## The end of a block beat, reached when its coroutine returns. A named method rather than a closure,
## so the connection does not keep the play it closes alive.
func _moment_block_done(key: String) -> void:
	_moment_end(key, false)

# @ace_hidden
## A moment's steps, whatever it was made of - the moment resource class, or anything else carrying a
## `steps` array of the same shape. Read through `get` so this pack never has to name that class, and
## goes on working in a game that only installed Juice.
func _moment_steps(played: Resource) -> Array:
	if played == null:
		return []
	var steps: Variant = played.get("steps")
	if steps is Array:
		return MomentRunner.steps_of(played)
	return []

# @ace_hidden
## One step of a moment. Every arm is one of this pack's own verbs or one row of the post stack, so a
## moment can do nothing a sheet could not have done by hand - it is those same rows, written down.
func _play_moment_step(step: Dictionary, strength: float) -> void:
	var word: String = str(step.get("verb", "")).strip_edges().to_lower()
	var effect: String = str(step.get("effect", "")).strip_edges().to_lower()
	var amount: float = float(step.get("amount", 1.0))
	var seconds: float = maxf(float(step.get("seconds", 0.0)), 0.0)
	amount = _moment_amount(word, amount, strength)
	seconds = _moment_seconds(word, seconds)
	var screen: CanvasLayer = _moment_screen_fx()
	match word:
		"shake":
			shake(amount)
		"hitstop":
			hitstop(seconds, clampf(amount, 0.0, 1.0))
		"slowmo":
			slowmo(clampf(amount, 0.0, 1.0), seconds, "realtime")
		"flash":
			# The amount is how far the host goes towards the flash colour, so a light hit tints and
			# a heavy one washes out - and the ceiling above means a player who asked for no
			# flashing gets the tint rather than the wash.
			var tint: Color = Color.from_string(effect, Color.WHITE)
			if host is CanvasItem:
				tint = (host as CanvasItem).modulate.lerp(tint, clampf(amount, 0.0, 1.0))
			flash(tint, maxf(seconds, 0.05))
			_moment_tweens[MomentRunner.TOUCH_HOST_TINT] = _flash_tween
		"punch":
			punch_scale(amount, maxf(seconds, 0.05))
			_moment_tweens[MomentRunner.TOUCH_HOST_SCALE] = _punch_scale_tween
		"zoom":
			zoom_by_percent(amount, maxf(seconds, 0.05))
			_moment_tweens[MomentRunner.TOUCH_CAMERA_ZOOM] = _zoom_tween
		"shockwave":
			if screen != null:
				screen.call("shockwave", _moment_here(), amount)
			else:
				_moment_wants_screen(word)
		"chromatic":
			if screen != null:
				screen.call("chromatic_pulse", amount, maxf(seconds, 0.05))
			else:
				chromatic_kick(amount, maxf(seconds, 0.05))
		"pulse":
			if SCREEN_DIAL_STARTS.has(effect):
				_moment_screen_dial(screen, effect, float(step.get("amount", 1.0)) * maxf(strength, 0.0), float(step.get("seconds", 0.0)))
			elif screen != null:
				screen.call("pulse_post_effect", effect, amount, maxf(seconds, 0.05))
			elif effect == "vignette":
				pulse_vignette(amount, Color.BLACK, maxf(seconds, 0.05))
			else:
				_moment_wants_screen(word)
		"hold":
			if screen == null:
				_moment_wants_screen(word)
			else:
				if screen.has_method("hold_post_effect"):
					screen.call("hold_post_effect", effect, amount, seconds)
				else:
					if float(screen.call("post_strength", effect)) <= 0.0001:
						screen.call("add_post_effect", effect, effect, 0.0)
					screen.call("fade_post_strength", effect, amount, seconds, 0.0)
		_:
			push_warning("Moment: no step word is called \"%s\" - the words are %s." % [
				word, ", ".join(MOMENT_VERBS)])

# @ace_hidden
## A pulse of one of those, with the settings a moment has no room for at their usual values. The layer applies the
## player's effect strength and no flashing choices itself, so neither is applied here a second time.
func _moment_screen_dial(screen: CanvasLayer, effect: String, amount: float, seconds: float) -> void:
	if screen == null or not screen.has_method("pulse_invert"):
		_moment_wants_screen("pulse")
		return
	var lasts: float = seconds if seconds > 0.0 else float(SCREEN_DIAL_STARTS[effect])
	match effect:
		"blur":
			screen.call("pulse_blur", amount, lasts)
		"directional blur":
			screen.call("pulse_directional_blur", amount, 30.0, lasts)
		"motion blur":
			screen.call("pulse_motion_blur", amount, 24.0, lasts)
		"radial blur":
			screen.call("pulse_radial_blur", amount, host, lasts)
		"invert":
			screen.call("pulse_invert", amount, lasts)
		"ghosting", "double vision":
			screen.call("pulse_post_effect", effect, amount, lasts)

# @ace_hidden
## What one step's amount really becomes: the strength on the row scales the amounts a PLAYER
## SEES, and only those - a hitstop's freeze, a slowmo's time scale and a zoom's percentage are
## numbers of another kind - and the ceiling then holds down what is left. Its own function
## because it is the fact a reader can check without a screen, a camera or a frame.
func _moment_amount(word: String, amount: float, strength: float) -> float:
	if not MOMENT_AMPLITUDE_VERBS.has(word):
		return amount
	return _moment_allowed(amount * maxf(strength, 0.0))

# @ace_hidden
## And what one step's time really becomes: the floor under the same words, for the same reason.
func _moment_seconds(word: String, seconds: float) -> float:
	if not MOMENT_AMPLITUDE_VERBS.has(word):
		return maxf(seconds, 0.0)
	return _moment_slowed(seconds)

# @ace_hidden
## Where the moment happened: the object this behaviour is attached to, in world coordinates, so a
## shockwave rides the thing that caused it instead of the middle of the screen.
func _moment_here() -> Vector2:
	if host is Node2D:
		return (host as Node2D).global_position
	if host is Control:
		return (host as Control).global_position
	return Vector2.ZERO

# @ace_hidden
## Says, ONCE PER SCENE, that a step asked for the post stack and this game has none. The three
## steps that reach the screen are the only ones that can want it, and without it a shockwave and a
## hold do nothing at all while a pulse draws only its vignette - each of them silently, which is a
## moment that looks broken and says nothing about why. The sentence names the step and the way out.
func _moment_wants_screen(word: String) -> void:
	if not _first_time_without_a_screen():
		return
	push_warning(("Moment: the \"%s\" step needs a post stack and this scene has none - add the "
		+ "Screen FX pack's screen_fx.tscn to the scene, or take the step out of the moment.") % word)

# @ace_hidden
## Whether this is the FIRST time in this scene that a step has gone without the post stack -
## true once, then false until the scene changes. Its own function so the once-ness is a value
## that can be asked for, rather than a line in a log somebody has to notice.
func _first_time_without_a_screen() -> bool:
	var here: Node = null
	if is_inside_tree():
		here = get_tree().current_scene
	if _moment_told_screen and _moment_told_scene == here:
		return false
	_moment_told_screen = true
	_moment_told_scene = here
	return true

# @ace_hidden
## What a step's amount really becomes: held under the ceiling while no flashing is on. ONE function,
## so no step can be the one that forgot. The effect-strength dial is deliberately NOT applied here -
## whichever layer draws applies it (the camera mixer for a shake, the post stack for the screen),
## and applying it twice over would square it.
##
## The arithmetic is the moment runner's, beside this file - the same call a moment written as
## rows makes - so the ceiling is one number in one place and a beat is held to it whichever of
## its homes it was written in.
func _moment_allowed(amount: float) -> float:
	return MomentRunner.scaled(amount, 1.0)

# @ace_hidden
## And what a step's TIME really becomes: never quicker than the floor while no flashing is on,
## because a small amplitude arriving ten times a second is still a strobe. The same runner
## answers it, for the same reason.
func _moment_slowed(seconds: float) -> float:
	return MomentRunner.seconds_of(seconds)

# @ace_hidden
## The name a play is filed under: the moment's own name, tidied the same way the lookup tidies
## it, so "Impact" and "impact " are one beat rather than two.
func _moment_key(moment_name: String) -> String:
	return moment_name.strip_edges().to_lower()

# @ace_hidden
## The method on the host a moment written as ROWS compiled to, or an empty string when this
## game wrote that beat as a file instead. The suffix is how a variant is asked for - a block
## that compiled a backwards walk of itself answers to its own name with "_backwards" on it.
func _moment_block_method(moment_name: String, suffix: String) -> String:
	var word: String = moment_name.strip_edges().replace(" ", "_")
	if host == null or not word.is_valid_identifier():
		return ""
	var written: String = "moment_" + word + suffix
	return written if host.has_method(written) else ""

# @ace_hidden
## One whole play, forwards or backwards: open the book, take each step in the order the runner
## gives, and then either finish at once or hold the beat open for as long as its longest step.
## ONE function, so Moment and Play Moment Backwards can only differ in the order they walk.
func _moment_walk(key: String, steps: Array, strength: float, backwards: bool) -> void:
	_moment_begin(key, steps)
	for at: int in MomentRunner.walk_order(steps, backwards):
		var step: Variant = steps[at]
		if step is Dictionary:
			_moment_stepping(key, MomentRunner.step_label(step as Dictionary, at))
			var pulse_before: int = _moment_pulse_number(step as Dictionary)
			_play_moment_step(step as Dictionary, strength)
			_moment_keep_pulse(key, step as Dictionary, pulse_before)
	_moment_launched(key)

# @ace_hidden
## Opens a play: what it is made of, how long it lasts, and - before a single step has run -
## what every value it is about to write was worth. Recording FIRST is the whole of Restore:
## a value read after the beat has touched it is the beat's own doing, not the game's.
##
## A beat fired again while the last one is still in the air CLOSES that one first, cut short,
## because a sheet that pairs a Started with a Finished must get both: two hits in quick
## succession are two beats, and the first of them did not run its course.
func _moment_begin(key: String, steps: Array) -> void:
	_moment_end(key, true)
	var play: MomentPlay = MomentPlay.new()
	play.steps = steps
	play.span = MomentRunner.length_of(steps)
	play.left = play.span
	_moment_remember(key, play, steps)
	_moment_plays[key] = play
	_moment_cut[key] = false
	moment_started.emit(key)

# @ace_hidden
## The book a Restore reads from: for every value this beat will write, what it is worth now.
## The play keeps its own copy (that is what a Revert walks home to) and the node keeps the
## FIRST one it ever saw under that name, because a beat played twice must still put back what
## the game had before the first play, not what the first play left behind. A pulse step is left
## out when the Screen FX layer can end a pulse: the layer gives back what the pulse borrowed, and
## keeps what a row has set since.
func _moment_remember(key: String, play: MomentPlay, steps: Array) -> void:
	var start: Dictionary = play.start
	var ends: Dictionary = play.end
	var kept: Dictionary = _moment_ledger.get(key, {})
	var screen: CanvasLayer = _moment_screen_fx()
	if screen != null and screen.has_method("end_pulse"):
		steps = steps.filter(func(step: Variant) -> bool: return not _moment_step_pulses(step))
	for touched: String in MomentRunner.touched_by_steps(steps):
		var place: String = _moment_place(touched)
		var was: Variant = _moment_value_of(place)
		if was == null:
			continue
		start[place] = was
		ends[place] = _moment_settled(touched, was, steps)
		if not kept.has(place):
			kept[place] = was
	_moment_ledger[key] = kept

# @ace_hidden
## Whether a step is a pulse of a screen effect.
func _moment_step_pulses(step: Variant) -> bool:
	return step is Dictionary and str((step as Dictionary).get("verb", "")).strip_edges().to_lower() == "pulse"

# @ace_hidden
## The number of the pulse the Screen FX layer is playing of a pulse step's effect, or 0.
func _moment_pulse_number(step: Dictionary) -> int:
	var screen: CanvasLayer = _moment_screen_fx() if _moment_step_pulses(step) else null
	if screen == null or not screen.has_method("end_pulse"):
		return 0
	return int(screen.call("pulse_number", str(step.get("effect", "")).strip_edges().to_lower()))

# @ace_hidden
## Remembers the pulse a step has just started. `before` is the number from before the step: the same
## one still means that the step played nothing, and the pulse is somebody else's.
func _moment_keep_pulse(key: String, step: Dictionary, before: int) -> void:
	var number: int = _moment_pulse_number(step)
	if number == 0 or number == before:
		return
	var started: Dictionary = _moment_pulses.get_or_add(key, {})
	started[str(step.get("effect", "")).strip_edges().to_lower()] = [_moment_screen_fx(), number]

# @ace_hidden
## Ends the pulses a moment started that are still playing. One that something else has started since is left alone.
func _moment_end_pulses(key: String) -> void:
	var started: Dictionary = _moment_pulses.get(key, {})
	_moment_pulses.erase(key)
	for effect: String in started:
		var screen: Variant = started[effect][0]
		if is_instance_valid(screen):
			screen.call("end_pulse", effect, started[effect][1])

# @ace_hidden
## The name a value is recorded under. The strength of a screen effect belongs to one Screen FX layer, so its name has
## the number Godot gave that layer in it: "post 1234 vignette". It is written back to that layer and to no other, also
## when another one has been chosen since. Empty when there is no layer.
func _moment_place(touched: String) -> String:
	if not touched.begins_with(MomentRunner.TOUCH_POST_PREFIX):
		return touched
	var screen: CanvasLayer = _moment_screen_fx()
	if screen == null:
		return ""
	return "%s%d %s" % [MomentRunner.TOUCH_POST_PREFIX, screen.get_instance_id(), touched.trim_prefix(MomentRunner.TOUCH_POST_PREFIX)]

# @ace_hidden
## What one recorded value is worth right now. Every reach a moment has is here and nowhere
## else, so the layer that records a value, the one that walks it home and the one that puts it
## back are reading the same five answers. A value this game has no way to reach - a camera zoom
## with no camera, a post effect with no stack - answers null and is simply not recorded.
func _moment_value_of(key: String) -> Variant:
	if key == MomentRunner.TOUCH_HOST_TINT:
		if host is CanvasItem:
			return (host as CanvasItem).modulate
		return null
	if key == MomentRunner.TOUCH_HOST_SCALE:
		if host is Node2D:
			return (host as Node2D).scale
		if host is Control:
			return (host as Control).scale
		return null
	if key == MomentRunner.TOUCH_TIME_SCALE:
		return Engine.time_scale
	if key == MomentRunner.TOUCH_CAMERA_ZOOM:
		var cam: Camera2D = _camera()
		if cam != null:
			return cam.zoom
		return null
	if key.begins_with(MomentRunner.TOUCH_POST_PREFIX):
		var layer_and_effect: PackedStringArray = key.split(" ", true, 2)
		var screen: Object = instance_from_id(layer_and_effect[1].to_int())
		if screen == null:
			return null
		return float(screen.call("post_strength", layer_and_effect[2]))
	return null

# @ace_hidden
## And the way back: one recorded value, written where it came from. The mirror of the reader
## above, arm for arm, and it goes through the pack's own writers where there is one so a
## restored scale lands on the host the same way a squash does.
func _moment_write_value(key: String, value: Variant) -> void:
	if value == null:
		return
	if key == MomentRunner.TOUCH_HOST_TINT:
		if host is CanvasItem:
			(host as CanvasItem).modulate = value
		return
	if key == MomentRunner.TOUCH_HOST_SCALE:
		_apply_host_scale(value)
		return
	if key == MomentRunner.TOUCH_TIME_SCALE:
		_set_time_scale(float(value))
		return
	if key == MomentRunner.TOUCH_CAMERA_ZOOM:
		var cam: Camera2D = _camera()
		if cam != null:
			cam.zoom = value
		return
	if key.begins_with(MomentRunner.TOUCH_POST_PREFIX):
		var layer_and_effect: PackedStringArray = key.split(" ", true, 2)
		var screen: Object = instance_from_id(layer_and_effect[1].to_int())
		if screen != null:
			screen.call("fade_post_strength", layer_and_effect[2], float(value), 0.0, 0.0)

# @ace_hidden
## What one recorded value will be worth once the beat has run its course - which is where a
## Skip To End lands. Time always ends unfrozen; a held effect ends at the strength the step
## asked for; a zoom ends where the percentage took it; everything else comes back by itself,
## so it ends where it started.
func _moment_settled(key: String, was: Variant, steps: Array) -> Variant:
	if key == MomentRunner.TOUCH_TIME_SCALE:
		return 1.0
	for step: Variant in steps:
		if not (step is Dictionary):
			continue
		var card: Dictionary = step as Dictionary
		var word: String = str(card.get("verb", "")).strip_edges().to_lower()
		if MomentRunner.touched_by(word, str(card.get("effect", ""))) != key:
			continue
		if word == "hold":
			return _moment_amount(word, float(card.get("amount", 1.0)), 1.0)
		if word == "zoom" and was is Vector2:
			var wanted: Vector2 = (was as Vector2) * (float(card.get("amount", 100.0)) / 100.0)
			return Vector2(clampf(wanted.x, min_zoom, max_zoom), clampf(wanted.y, min_zoom, max_zoom))
	return was

# @ace_hidden
## Says that one step of a play has just been taken, and remembers which - the name Moment Step
## Name answers with and On Moment Step carries.
func _moment_stepping(key: String, label: String) -> void:
	if not _moment_plays.has(key):
		return
	(_moment_plays[key] as MomentPlay).step = label
	moment_stepped.emit(key, label)

# @ace_hidden
## The end of the opening frame: a beat whose steps are all instant is already over and says so,
## and one with a length holds the tick open until it has run out.
func _moment_launched(key: String) -> void:
	if not _moment_plays.has(key):
		return
	if (_moment_plays[key] as MomentPlay).span <= 0.0:
		_moment_end(key, false)
		return
	set_process(true)

# @ace_hidden
## Closes a play and says so, with the one fact a sheet cannot work out for itself: whether the
## beat ran its course or was ended early.
func _moment_end(key: String, cut_short: bool) -> void:
	if not _moment_plays.has(key):
		return
	_moment_plays.erase(key)
	_moment_cut[key] = cut_short
	moment_finished.emit(key, cut_short)

# @ace_hidden
## Puts back everything one moment moved, and forgets it - so a second Restore of the same name
## does nothing rather than writing a stale value over whatever the game has since done.
func _moment_put_back(key: String) -> void:
	if not _moment_ledger.has(key):
		return
	var kept: Dictionary = _moment_ledger[key]
	_moment_end_pulses(key)
	_moment_let_go(kept.keys())
	for touched: String in kept.keys():
		_moment_write_value(touched, kept[touched])
	_moment_ledger.erase(key)

# @ace_hidden
## Stops the tweens a moment set walking on the values about to be written. A value put back
## while the tween that moved it is still running is written over on the very next frame, so a
## Restore or a Revert that did not stop them first would look like a row that does nothing.
## Only the walks a MOMENT started are held, so nothing a sheet fired on its own is touched.
func _moment_let_go(touched_keys: Array) -> void:
	for touched: Variant in touched_keys:
		var walking: Tween = _moment_tweens.get(str(touched), null) as Tween
		if walking != null and walking.is_valid():
			walking.kill()
		_moment_tweens.erase(str(touched))

# @ace_hidden
## A Juice Player is opening a play: write down, ONCE for that player, what every value its cards will
## touch is worth now (the first-touch rule the moments use), and what each will be worth once the
## cards have run their course. Stop lands there; Restore goes back to the first.
func juice_player_began(key: String, steps: Array) -> void:
	var kept: Dictionary = _moment_ledger.get(key, {})
	var ends: Dictionary = {}
	for touched: String in MomentRunner.touched_by_steps(steps):
		var place: String = _moment_place(touched)
		var was: Variant = _moment_value_of(place)
		if was == null:
			continue
		ends[place] = _moment_settled(touched, was, steps)
		if not kept.has(place):
			kept[place] = was
	_moment_ledger[key] = kept
	_player_ends[key] = ends

# @ace_hidden
## A Juice Player stopped (put_back false) or restored (put_back true): every effect its cards set going
## ends now, whether or not the list has finished walking. A value lands where the cards would have
## left it, or goes back to the first value the player saw. The shake, the slowmo and the hold on
## the clock end either way.
func juice_player_ended(key: String, put_back: bool) -> void:
	stop_position_shake()
	if not _player_ends.has(key) and not _moment_ledger.has(key):
		return
	var values: Dictionary = _moment_ledger.get(key, {}) if put_back else _player_ends.get(key, {})
	_moment_let_go(values.keys())
	if _shaking or _timed_shakes.size() > 0 or trauma > 0.0:
		stop_shake()
	if _slowmo_tween != null and is_instance_valid(_slowmo_tween):
		_slowmo_tween.kill()
		_slowmo_tween = null
	_hitstop_active = false
	for touched: String in values.keys():
		_moment_write_value(touched, values[touched])
	if put_back:
		_moment_ledger.erase(key)
	_player_ends.erase(key)

# @ace_hidden
## One frame of every beat in the air. A forward play only has to count down; a reverting one
## walks each value it recorded from where the beat left it back to where the game had it, over
## the beat's own length, which is what makes a revert read as the same path travelled home.
## Keys are copied before the walk because ending a play erases it from the book.
func _moment_tick(delta: float) -> void:
	if _moment_plays.is_empty():
		return
	# The book is walked WITHOUT copying its keys - a frame of a beat in the air must allocate
	# nothing - and the plays that ran out are closed afterwards, because closing one erases it
	# from the book and raises a signal a game may start another beat from.
	_moment_ended.clear()
	for key: Variant in _moment_plays:
		var play: MomentPlay = _moment_plays[key]
		if play.reverting:
			play.revert_left = maxf(play.revert_left - delta, 0.0)
			var span: float = maxf(play.revert_span, 0.0001)
			var walked: float = clampf(1.0 - play.revert_left / span, 0.0, 1.0)
			var from: Dictionary = play.from
			var start: Dictionary = play.start
			for touched: Variant in from:
				if start.has(touched):
					_moment_write_value(str(touched), lerp(from[touched], start[touched], walked))
			if play.revert_left <= 0.0:
				_moment_ended.append(str(key))
			continue
		play.left = maxf(play.left - delta, 0.0)
		if play.left <= 0.0:
			_moment_ended.append(str(key))
	for ended: String in _moment_ended:
		var ending: MomentPlay = _moment_plays.get(ended, null) as MomentPlay
		var cut: bool = ending != null and ending.reverting
		if cut:
			# A pulse falls home by itself, so a revert only ends one that would outlast it.
			_moment_end_pulses(ended)
		_moment_end(ended, cut)

# @ace_hidden
## Whether any beat is still in the air - the one thing the tick's parking check has to ask.
func _moment_busy() -> bool:
	return not _moment_plays.is_empty()

# @ace_hidden
## What a broadcast arrives as. call_group reaches this by name, so the method's NAME is the
## contract between a Shake Channel row and every listener - which is why it is spelled out here
## rather than hidden behind a signal nobody could connect to without a reference.
##
## The accessibility dial is applied HERE for the two shakes this node draws itself, and NOT for
## the camera: the camera mixer applies it once already, and applying it twice would square it.
func shake_from_channel(magnitude: float, seconds: float) -> void:
	if _channel_shakes == CHANNEL_SHAKE_SCREEN:
		chromatic_shake(magnitude * maxf(float(Engine.get_meta("effect_strength", 1.0)), 0.0), seconds, "reducing", -1.0)
		return
	if _channel_shakes == CHANNEL_SHAKE_CAMERA:
		_channel_amount = maxf(magnitude, 0.0)
	else:
		_channel_amount = maxf(magnitude, 0.0) * maxf(float(Engine.get_meta("effect_strength", 1.0)), 0.0)
	_channel_span = maxf(seconds, 0.0001)
	_channel_left = _channel_span
	set_process(true)

# @ace_hidden
## One frame of a channel shake. A camera listener holds the trauma the mixer already reads up
## to what the channel asked for, so the two never draw two shakes over each other; a node
## listener rides the same noise around the pose it was found in. Both fade to nothing over the
## time the broadcast named, and the node is put back the frame it runs out.
func _channel_tick(delta: float) -> void:
	if _channel_left <= 0.0:
		if _channel_driving:
			_channel_put_back()
		return
	_channel_left = maxf(_channel_left - delta, 0.0)
	var fade: float = clampf(_channel_left / maxf(_channel_span, 0.0001), 0.0, 1.0)
	if _channel_shakes == CHANNEL_SHAKE_CAMERA:
		trauma = maxf(trauma, clampf(_channel_amount * fade, 0.0, 1.0))
		return
	if host == null:
		_channel_left = 0.0
		return
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 1.0
		_noise.seed = randi()
	if not _channel_driving:
		_channel_driving = true
		_channel_rest = _channel_place()
	var t: float = (_channel_span - _channel_left) * shake_frequency
	_channel_move(_channel_rest + Vector2(_noise.get_noise_2d(t, 300.0), _noise.get_noise_2d(300.0, t)) * _channel_amount * fade)
	if _channel_left <= 0.0:
		_channel_put_back()

# @ace_hidden
## Where the node is resting, and where a shaken frame writes it.
func _channel_place() -> Vector2:
	if host is Node2D:
		return (host as Node2D).position
	if host is Control:
		return (host as Control).position
	return Vector2.ZERO

# @ace_hidden
func _channel_move(to: Vector2) -> void:
	if host is Node2D:
		(host as Node2D).position = to
	elif host is Control:
		(host as Control).position = to

# @ace_hidden
## Hands the node back exactly as it was found, and forgets the shake. Called when a shake runs
## out and when a listener leaves the channel, so nothing is ever left displaced.
func _channel_put_back() -> void:
	if _channel_driving:
		_channel_move(_channel_rest)
	_channel_driving = false
	_channel_amount = 0.0
	_channel_span = 0.0
	_channel_left = 0.0

# @ace_hidden
## Whether a channel shake is still costing anything - the second thing the parking check asks.
func _channel_busy() -> bool:
	return _channel_left > 0.0 or _channel_driving

# @ace_hidden
## Starts one timed shake of `amount` that lasts `seconds` (never under a twentieth of a second) with the
## shape the two ticks and the curve ask for. A curve is the shape on its own and the ticks are not read.
func _start_timed_shake(amount: float, seconds: float, fade_in: bool, fade_out: bool, curve: Curve) -> void:
	if amount <= 0.0:
		return
	_timed_shakes.append({"amount": amount, "seconds": maxf(seconds, MomentRunner.NATURAL_SECONDS), "elapsed": 0.0,
		"fade_in": fade_in, "fade_out": fade_out, "curve": curve})
	set_process(true)

# @ace_hidden
## Shakes the camera for `seconds` at `amount` with the shape the two ticks and the curve ask for: a timed shake. The
## strength scales the amount and the no-flashing ceiling and floor hold it, exactly as a card's shake is held. Shake For and
## Shake With Curve are the same shake without the strength and the ceiling.
func shake_timed(amount: float, seconds: float, fade_in: bool = false, fade_out: bool = true, curve: Curve = null, at_strength: float = 1.0) -> void:
	# A TIMED SHAKE is the other kind of shake. Shake adds trauma, which fades at Shake Decay whatever length a
	# card says; a timed shake lasts exactly its length and has a shape (fade in, fade out, both, neither, or a
	# curve). The shape is applied to the amount BEFORE the camera mixer squares it, timed shakes add to the
	# trauma and to each other up to the same top of 1, and only the trauma decays.
	_start_timed_shake(_moment_amount("shake", amount, at_strength), _moment_seconds("shake", maxf(seconds, 0.0)), fade_in, fade_out, curve)

# @ace_hidden
## Plays a Shake card that holds a tick or a curve: reads the card and calls shake_timed. The Juice Player calls this by
## name when it finds it here, so an older copy of this pack without it keeps shaking the old way.
func shake_from_card(card: Dictionary, strength: float) -> void:
	var curve: Curve = MomentRunner.curve_of(card)
	var kept: String = str(card.get("curve", "")).strip_edges()
	if curve == null and not kept.is_empty():
			push_warning("Juice: a Shake card keeps the curve \"%s\", which is no Curve file now, so it shakes with its ticks instead." % kept)
	shake_timed(float(card.get("amount", 1.0)), float(card.get("seconds", 0.0)), bool(card.get("fade_in", false)), bool(card.get("fade_out", false)), curve, strength)

# @ace_hidden
## Moves every timed shake on by one frame and gives back the level they add to the trauma. A shake that has
## run its whole length is let go, and the ones left keep their own clocks.
func _tick_timed_shakes(delta: float) -> float:
	var level: float = 0.0
	for at: int in range(_timed_shakes.size() - 1, -1, -1):
		var one: Dictionary = _timed_shakes[at]
		one["elapsed"] = float(one["elapsed"]) + delta
		var span: float = float(one["seconds"])
		if float(one["elapsed"]) >= span:
			_timed_shakes.remove_at(at)
			continue
		level += float(one["amount"]) * MomentRunner.shake_shape(float(one["elapsed"]) / span, bool(one["fade_in"]), bool(one["fade_out"]), one["curve"] as Curve)
	return level

# @ace_hidden
## What the camera mixer drew its shake with on the last frame, before squaring: the trauma plus every
## timed shake, held to 1.
func shake_level() -> float:
	return _shake_level

# @ace_action
# @ace_name("Shake Position")
# @ace_description("Shakes ONLY the position of the object this node is on - not the camera, not its rotation or its size - for exactly this long, then puts it back where it was. Jitter, tremble, rumble or wobble a sprite, a door, a button or a crate. Fade in rises from nothing, Fade out dies away, and a Curve you drew can be the shape. Weights let it shake sideways only (Y weight 0). The amount is in pixels. It adds to a Position Shake already running, and Stop Position Shake ends it.")
# @ace_display_template("Shake position by [b]{amount}[/b] px for [b]{seconds}[/b] s, fade in [b]{fade_in}[/b], fade out [b]{fade_out}[/b]")
# @ace_param(amount, default: 8.0, desc: "How far the object may move from where it is, in pixels, at the strongest moment.")
# @ace_param(seconds, default: 0.4, desc: "How long the shake lasts.")
# @ace_param(fade_in, default: false, desc: "On: the shake rises from nothing to the amount.")
# @ace_param(fade_out, default: true, desc: "On: the shake dies away to nothing by the end.")
# @ace_param(curve, default: null, desc: "Optional Curve file that is the shape of the shake instead of the two ticks.")
# @ace_param(x_weight, default: 1.0, desc: "How much of the amount it moves sideways. 0 shakes up and down only.")
# @ace_param(y_weight, default: 1.0, desc: "How much of the amount it moves up and down. 0 shakes sideways only.")
# @ace_param(jumps_per_second, default: 30.0, desc: "How many times a second it jumps to a new place. Lower is a slow rumble, higher a buzz.")
# @ace_codegen_template("$JuiceBehavior.shake_position({amount}, {seconds}, {fade_in}, {fade_out}, {curve}, {x_weight}, {y_weight}, {jumps_per_second})")
## Shakes the position of the object this node is on, for `seconds`, by up to `amount` pixels, then puts it back exactly.
func shake_position(amount: float = 8.0, seconds: float = 0.4, fade_in: bool = false, fade_out: bool = true, curve: Curve = null, x_weight: float = 1.0, y_weight: float = 1.0, jumps_per_second: float = 30.0) -> void:
	shake_position_on(host, amount, seconds, fade_in, fade_out, curve, Vector3(x_weight, y_weight, 0.0), jumps_per_second, 1.0)

# @ace_action
# @ace_name("Stop Position Shake")
# @ace_description("Ends every Position Shake on this node at once and puts the shaken objects back where they were.")
# @ace_codegen_template("$JuiceBehavior.stop_position_shake()")
## Ends every position shake this node has going and puts each shaken object back where it was.
func stop_position_shake() -> void:
	_position_shakes.clear()
	_position_take_off()
	_position_unhook()

# @ace_hidden
## Whether any position shake is still going, for the tick's parking check.
func _position_busy() -> bool:
	return not _position_shakes.is_empty()

# @ace_hidden
## Connects the draw hook and the exit hook the first time a shake starts.
func _position_hook() -> void:
	if _position_hooked:
		return
	_position_hooked = true
	RenderingServer.frame_post_draw.connect(_position_take_off)
	if not tree_exiting.is_connected(_position_end):
		tree_exiting.connect(_position_end)

# @ace_hidden
## Lets the hooks go once nothing is shaking.
func _position_unhook() -> void:
	if not _position_hooked:
		return
	_position_hooked = false
	if RenderingServer.frame_post_draw.is_connected(_position_take_off):
		RenderingServer.frame_post_draw.disconnect(_position_take_off)

# @ace_hidden
## This node is leaving the scene: nothing it shook may be left displaced.
func _position_end() -> void:
	_position_shakes.clear()
	_position_take_off()
	_position_unhook()

# @ace_hidden
## Takes every offset off its node. If something put the node back on its own place meanwhile (a script that sets the position
## outright), there is nothing left to take off.
func _position_take_off() -> void:
	for node: Variant in _position_added.keys():
		var held: Dictionary = _position_added[node]
		if is_instance_valid(node):
			var now: Vector2 = (node as Node).get("position")
			var added: Vector2 = held["added"]
			if now == (held["left"] as Vector2):
				(node as Node).set("position", held["base"])
			elif not now.is_equal_approx((held["left"] as Vector2) - added):
				(node as Node).set("position", now - added)
	_position_added.clear()

# @ace_hidden
## One frame of every position shake: the old offsets come off, the clocks move on, and the new offsets go on. Called from
## the tick, so the position is the last thing written to the object before it is drawn.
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
			one["way"] = Vector2(randf_range(-1.0, 1.0) * float(one["x"]), randf_range(-1.0, 1.0) * float(one["y"]))
		var level: float = float(one["amount"]) * MomentRunner.shake_shape(float(one["elapsed"]) / span, bool(one["fade_in"]), bool(one["fade_out"]), one["curve"] as Curve)
		sums[node] = (sums.get(node, Vector2.ZERO) as Vector2) + (one["way"] as Vector2) * level
	for node: Variant in sums.keys():
		var offset: Vector2 = sums[node]
		var now: Vector2 = (node as Node).get("position")
		(node as Node).set("position", now + offset)
		_position_added[node] = {"added": offset, "left": now + offset, "base": now}
	if _position_shakes.is_empty():
		_position_unhook()

# Game feel, batteries included: screenshake, recoil, head bob, jitter, camera tilt, smooth zoom, and squash & stretch. The camera is found automatically - attach this anywhere and call Shake / Recoil / Zoom; all camera effects compose around one rest pose. Squash & Stretch animates the node it's attached to. (3D camera? Use the Juice 3D pack - same verbs on the active Camera3D.) A whole beat of feedback is one row: Moment plays a file of steps - impact, kill, triumph, danger, calm and cut ship beside this pack as starters to edit.

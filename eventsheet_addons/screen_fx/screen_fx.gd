# @ace_tags(effects, shader, juice, camera, visual)
# @ace_category("Screen FX")
# @ace_expose_all(node)
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/screen_fx/icon.svg")
class_name ScreenFx
extends CanvasLayer
## Full-screen effects on one rectangle: a shockwave ring from a point in the world, a fade to a colour you can wait on, a blur, and a chromatic pulse. Add the pack's own scene to a scene once and the verbs are ordinary rows. The rectangle hides itself whenever every effect is idle, so a layer nobody is using costs nothing.

## The ColorRect the effects are drawn on, by the name the shipped scene gives it.
const RECT_NAME: String = "Screen"

# A rectangle whose dials all read these draws the screen back exactly as it arrived,
# which is the moment it is worth switching off. fade_color and shock_center are not here:
# they say what an effect looks like rather than whether one is happening.
## Every dial screen_fx.gdshader declares that can be RUNNING, with the value that means it is not.
const AT_REST: Dictionary = {"blur": 0.0, "fade_amount": 0.0, "shock_strength": 0.0, "chromatic": 0.0,
	"blur_pulse": 0.0, "streak": 0.0, "motion_amount": 0.0, "zoom_streak": 0.0, "invert": 0.0, "dim": 0.0}

## Seconds a shockwave ring takes to cross the screen.
@export_range(0.05, 3.0, 0.05) var ring_seconds: float = 0.55

## Full-screen rectangle the effect is drawn on.
var _rect: ColorRect = null
## Shader material that draws the effect.
var _screen: ShaderMaterial = null

## The pack's own shader, or null when the project has put a shader or a material file on the rectangle.
var _soft_shader: Shader = null

## Whether the rectangle is drawn with the softer copies of the screen.
var _draws_soft: bool = true

## The same shader without the softer copies of the screen, made once for every layer.
static var _sharp_shader: Shader = null

## The effects Set Screen Effect takes: the dial each turns, how far a strength of 1 turns it, and the shader's limit.
const KEPT_EFFECTS: Dictionary = {"chromatic": ["chromatic", 0.6, 1.0], "directional blur": ["streak", 12.0, INF],
	"motion blur": ["motion_amount", 1.0, INF], "radial blur": ["zoom_streak", 0.08, 1.0], "invert": ["invert", 1.0, 1.0]}
## The longest smear of a motion blur that is kept on, in screen pixels.
const KEPT_LONGEST: float = 24.0

## How much of each effect is kept on, by dial name, and the way a directional blur points. Stored, so a copy or a saved layer keeps it too.
@export_storage var _kept: Dictionary = {}

## Dial changes running now, by dial name; a new call replaces the old.
var _walks: Dictionary = {}

## Pulses started so far, which numbers each one.
var _pulses_started: int = 0

## Number of the last pulse on each dial, by dial name, so a pulse can be ended by whoever started it.
var _pulse_numbers: Dictionary = {}

## Node the radial blur keeps its centre on while it plays, or null for the middle of the screen.
var _zoom_follow: Node = null

## Camera the motion blur measured on the last frame; a change of camera is not a movement.
var _motion_camera: Object = null

## Place of the 3D camera on the last frame, which the motion blur measures the move from.
var _motion_from_3d: Transform3D = Transform3D.IDENTITY

## Middle of the 2D view in the world on the last frame, which the motion blur measures the move from.
var _motion_from_2d: Vector2 = Vector2.ZERO

## The last move the camera made, in pixels, kept over the frames that fall between two physics steps.
var _motion_last: Vector2 = Vector2.ZERO

## Whether the 2D view has yet to jump to a camera that took over, while motion blur is kept on.
var _motion_jump_due: bool = false

## The physics step the camera last moved in, counted from the start of the game.
var _motion_step: int = 0

## Seconds the camera has been still.
var _motion_still: float = 0.0
## Dials each pulse turns, by the word a Pulse card uses for it.
const PULSE_DIALS: Dictionary = {"blur": ["blur_pulse"], "directional blur": ["streak"], "motion blur": ["motion_amount"],
	"radial blur": ["zoom_streak"], "invert": ["invert", "dim"]}
## Walks one dial to a value over a number of seconds, hands the tween back, and re-checks the
## rectangle when it lands. No time at all is a straight set rather than a tween nobody sees.
func _walk_dial(dial: String, to_value: float, seconds: float) -> Tween:
	if _screen == null:
		return null
	_stop_walk(dial)
	if seconds <= 0.0 or not is_inside_tree():
		_screen.set_shader_parameter(dial, to_value)
		_settle()
		return null
	if _rect != null:
		_rect.visible = true
	var walk: Tween = create_tween()
	walk.tween_property(_screen, "shader_parameter/" + dial, to_value, seconds)
	walk.finished.connect(_settle)
	_walks[dial] = walk
	return walk

## Folder holding the pack's shaders once installed.
const POST_DIRECTORY: String = "res://eventsheet_addons/screen_fx/"

## Prefix of a shader file name; the effect word with spaces closed up.
const POST_PREFIX: String = "post_"

# Each effect is one full-screen shader with a
# `strength` dial and a few of its own. What one costs is mostly the COPY OF THE SCREEN it starts from, so
# the stack takes as few as it can: the three that only cover the picture are blended over it and need none, and
# neighbours that only change the colour of each pixel share one (see THE SHARED PASS below). The rest take one each.
# Bloom is the dear one: it reads the screen nine times over rather than once, which is what gathering a spill from
# around each pixel costs.
#
# Bloom, saturate and desaturate are what a moment is made of: a win swells the bloom and lifts the
# colour, and danger drains it away again.
#
# Ghosting and double vision are the drunk and dizzy pair. Ghosting is the only one that needs more than the picture
# of this frame, which is what GhostMemory below keeps for it.
## The fourteen effects the stack ships, by the word a row uses.
const POST_EFFECTS: PackedStringArray = ["vignette", "film grain", "scanlines", "pixelate",
	"colour grade", "dither", "fisheye", "glitch", "letterbox", "bloom", "saturate", "desaturate",
	"ghosting", "double vision"]

# The two colour-vision effects are ordinary stack entries under reserved names, so
# Save Look records them, Clear Look takes them away, and Move Post Effect Before can put the
# correction last where it belongs - none of which needs a second mechanism.
## Reserved effect word for the colour-vision simulation pass.
const SEE_AS_EFFECT: String = "see as"
## Reserved effect word for the colour-vision correction pass.
const CORRECT_EFFECT: String = "correct colours"

# A colour-vision correction is not an amplitude
# that can strobe - it is the thing that makes the screen readable at all - so the effect-strength
# dial does not fade it away and the no-flashing ceiling does not hold it down. Every other entry
# obeys both.
## Effect words the effect-strength dial and the flash ceiling leave alone.
const UNDIALLED_EFFECTS: PackedStringArray = [SEE_AS_EFFECT, CORRECT_EFFECT]

## The four colour-vision kinds, in the order the shaders number them.
const VISION_KINDS: PackedStringArray = ["normal", "protanopia", "deuteranopia", "tritanopia"]

## Name of the strength dial every effect shader declares.
const STRENGTH_DIAL: String = "strength"

## The dial the two vision shaders take their kind of vision on.
const VISION_DIAL: String = "vision"

# A player who has asked for no flashing gets the same rows - a pulse
# still pulses, a look still lands - with the amplitude held under this and the time held over
# FLASH_FLOOR_SECONDS, so nothing the stack draws can strobe. The six verbs this pack shipped first
# are deliberately untouched by it: their bytes are a promise. The clamp lives in the new layer.
## Highest strength any effect may reach while no-flashing is on, 0 to 1.
const FLASH_CEILING: float = 0.3
## Shortest a flash may last while no-flashing is on, in seconds.
const FLASH_FLOOR_SECONDS: float = 0.4

# A game that already sets these two Engine meta keys needs
# nothing else for the stack to obey them.
## Engine meta key that, when true, holds every effect under the flash ceiling and floor.
const NO_FLASHING_META: StringName = &"no_flashing"
## Engine meta key holding a 0 to 1 dial that scales every effect's strength.
const EFFECT_STRENGTH_META: StringName = &"effect_strength"

# The Juice pack's
# moments ask for the post layer by this name - one name, spelled the same in both packs - and a game that has
# built its own post layer joins the group in one line to be found the same way.
## Group this layer joins so other packs can find it.
const POST_STACK_GROUP: StringName = &"screen_fx_post_stack"

# Drawn over by anything else, its memory would take that in and darken or tint the screen a little more every time.
## The effect that keeps older pictures. It is always drawn last on this layer, wherever it sits in the stack.
const GHOSTING: String = "ghosting"
# These are the ones that can make a player feel sick. The others follow the setting at the next row that sets them.
## The effects that follow the effect-strength setting the moment it changes.
const DIZZY_EFFECTS: PackedStringArray = [GHOSTING, "double vision"]
## Seconds between two old pictures while no row has set the `echo_gap` dial.
const ECHO_GAP: float = 0.1
## The most boxes ghosting can leave alone at once.
const SHARP_MOST: int = 8

## The effects that only cover the picture: their shaders blend over it, so they need no copy of the screen.
const COVERING_EFFECTS: PackedStringArray = ["vignette", "letterbox", "scanlines"]

# Each reads nothing but its own pixel, so several of them in a row can be worked out one after the other without going
# back to the screen in between. The order here is the number post_shared.gdshader knows each one by, and the order of
# the dials is the order it takes them in. The values are the ones the effect's own shader starts with.
## The effects a shared pass can draw, each with its own dials and what they rest at.
const SHARED_DIALS: Dictionary = {
	"vignette": {"vignette_color": Color.BLACK, "softness": 0.7},
	"letterbox": {"bar_colour": Color.BLACK, "bar_depth": 0.12, "feather": 0.0},
	"scanlines": {"line_count": 240.0, "roll_speed": 0.0},
	"desaturate": {"drain_towards": Color.WHITE, "reach": -1.0, "softness": 0.2, "colour_inside": false, "centre": Vector2(0.5, 0.5)},
	"saturate": {"saturation": 1.8},
	"colour grade": {"lut_size": 0.0},
	"correct colours": {"vision": 0, "spread_green": 0.7, "spread_blue": 0.7},
	"see as": {"vision": 0},
	"dither": {"levels": 4.0, "dot_size": 1.0},
	"film grain": {"grain_size": 2.0, "grain_speed": 24.0}
}

## The colour grade's lookup image, the one dial that is a texture. A shared pass has room for one.
const TABLE_DIAL: String = "grade_table"

## The most effects one shared pass draws. A longer row of them takes a second pass.
const SHARED_MOST: int = 8

# A project may have changed one of these files. Its version is then the one to draw, on a rectangle of its own, because
# the shared pass only knows the effect as it shipped.
## What the code of each of those shader files hashes to as it ships.
const SHIPPED_CODE: Dictionary = {
	"vignette": 1154477151,
	"letterbox": 1227140404,
	"scanlines": 3796249027,
	"desaturate": 3401991612,
	"saturate": 1787320620,
	"colour grade": 3039421714,
	"correct colours": 2345738748,
	"see as": 2828996830,
	"dither": 1746386234,
	"film grain": 2288919946
}

## Path of the look resource script, loaded by path.
const LOOK_SCRIPT: String = "res://eventsheet_addons/screen_look_resource/screen_look_resource.gd"

# An entry is a small record rather than a node, because the order, the names and the strengths are
# what rows ask about, and a rectangle is only how one reaches the screen.
## One effect on the stack: what a row asked for, and the rectangle wearing it.
class PostEntry extends RefCounted:
	## The name rows address this entry by (its effect word, when nobody said otherwise).
	var called: String = ""
	## Which of the shipped effects it is.
	var effect: String = ""
	## How far the row ASKED it to go, 0 to 1 - the request, not what reached the screen. The two
	## accessibility dials are applied once, on the way to the shader, so a walk that moves this value
	## cannot scale it a second time and a look saved from it holds what the game asked for.
	var strength: float = 0.0
	## Whether it draws at all.
	var enabled: bool = true
	## The effect's own dials, by the uniform name the shader declares. Those names are the shader's,
	## not this pack's, so this stays a dictionary.
	var params: Dictionary = {}
	## The full-screen ColorRect wearing it, once there is one.
	var rect: ColorRect = null
	## Takes the screen as it is just before this effect, so the effect draws over the ones under it. Godot copies the
	## screen for a layer once; without this every effect would start from the plain game and only the last would show.
	var copy: BackBufferCopy = null
	## Whether it is on the screen now, on its own rectangle or in a shared pass.
	var drawn: bool = false
	## Whether a shared pass draws it. Its own rectangle is hidden then, and its material still holds its dials.
	var shared: bool = false
	## Whether its shader and its dials were ones a shared pass knows when the stack was last grouped.
	var plain: bool = false

## THE SHARED PASS: one rectangle that draws several neighbours of the stack, over the copy of the screen the first of
## them takes.
class SharedPass extends RefCounted:
	## The rectangle, just after the last effect it draws.
	var rect: ColorRect = null
	## What it draws, in the order of the stack.
	var entries: Array[PostEntry] = []
	## What the shader was last given, so that nothing is sent again while nothing changes.
	var given: Array = []

## A strength change that is running on one entry, and how it leaves that entry.
class StackWalk extends RefCounted:
	## What moves the strength.
	var tween: Tween = null
	## The strength the entry has when it is over.
	var ends_at: float = 0.0
	## Whether the entry goes when it is over.
	var drops: bool = false
	## The number of the pulse it is, or 0 for a fade a row asked for.
	var pulse: int = 0
	## The dials that pulse set, each with the value it goes back to. null for one the entry did not have.
	var dials: Dictionary = {}

## Keeps the old picture for Ghosting: a second, hidden drawing surface that takes a copy of the screen every
## `echo_gap` seconds. The picture on the screen already holds the older ones, fainter, so one copy carries them all.
##
## A node of its own because it runs while the game is paused, or a ghost would freeze on the screen; the layer's own
## fades still stop with the game. It counts real seconds, so slow motion does not stretch a ghost and a full stop does
## not hold one.
class GhostMemory extends Node:
	## Asked every frame for what shows now.
	var each_frame: Callable
	## Asked just before a frame is drawn for the boxes to leave alone, when everything has moved to its place.
	var sharp_boxes: Callable
	## The surface the old picture is kept on: 2 by 2 and never drawn while there is no ghost.
	var kept: SubViewport = SubViewport.new()
	## Draws the screen onto that surface.
	var copy: TextureRect = TextureRect.new()
	## The material the ghost is drawn with now, or null.
	var worn: ShaderMaterial = null
	## Frames since the ghost started, or since the last forget.
	var frames_on: int = 0
	## Real seconds since the last copy.
	var since_copy: float = 0.0
	## The scene the kept picture is of.
	var scene_id: int = 0
	## The clock at the last frame, in microseconds.
	var last_tick: int = 0
	## Changes every frame, so the shader's rounding falls differently each time.
	var roll: int = 0
	## The boxes left alone in the picture on the screen.
	var boxes_shown: PackedVector4Array = PackedVector4Array()
	## Where they were in the kept picture.
	var boxes_kept: PackedVector4Array = PackedVector4Array()

	func _init() -> void:
		name = "GhostMemory"
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = 1000
		kept.disable_3d = true
		kept.gui_disable_input = true
		kept.size = Vector2i(2, 2)
		kept.render_target_update_mode = SubViewport.UPDATE_DISABLED
		copy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		kept.add_child(copy)
		add_child(kept)

	func _enter_tree() -> void:
		get_viewport().size_changed.connect(forget)
		if get_tree().has_signal("scene_changed"):
			get_tree().connect("scene_changed", forget)

	func _exit_tree() -> void:
		get_viewport().size_changed.disconnect(forget)
		if get_tree().has_signal("scene_changed"):
			get_tree().disconnect("scene_changed", forget)
		rest()

	func _process(delta: float) -> void:
		each_frame.call(delta)

	## Drops the old picture. The next frame is drawn clean.
	func forget() -> void:
		frames_on = 0
		if worn != null:
			worn.set_shader_parameter("aged", 0.0)

	## Holds nothing and draws nothing until the next ghost.
	func rest() -> void:
		if worn == null:
			return
		forget()
		worn = null
		kept.render_target_update_mode = SubViewport.UPDATE_DISABLED
		kept.size = Vector2i(2, 2)
		copy.texture = null
		RenderingServer.frame_pre_draw.disconnect(_leave_boxes)

	## One frame of a ghost drawn with this material, on a picture of this many pixels.
	func follow(material: ShaderMaterial, pixels: Vector2i, gap: float, delta: float) -> void:
		var tick: int = Time.get_ticks_usec()
		since_copy += delta / Engine.time_scale if Engine.time_scale > 0.0 else float(tick - last_tick) / 1000000.0
		last_tick = tick
		if worn == null:
			RenderingServer.frame_pre_draw.connect(_leave_boxes)
		var scene: Node = get_tree().current_scene
		var scene_now: int = 0 if scene == null else int(scene.get_instance_id())
		var shown: Viewport = get_viewport()
		if material != worn or scene_now != scene_id or kept.size != pixels or kept.use_hdr_2d != shown.use_hdr_2d:
			forget()
		worn = material
		scene_id = scene_now
		kept.size = pixels
		kept.use_hdr_2d = shown.use_hdr_2d
		copy.texture = shown.get_texture()
		copy.size = Vector2(pixels)
		if frames_on == 0:
			# Before its first copy the surface can hold nonsense, so nothing is read from it yet.
			since_copy = 0.0
			kept.render_target_update_mode = SubViewport.UPDATE_DISABLED
			worn.set_shader_parameter("older", kept.get_texture())
			worn.set_shader_parameter("deep", shown.use_hdr_2d)
		elif frames_on == 1 or since_copy >= gap - 0.0005:
			kept.render_target_update_mode = SubViewport.UPDATE_ONCE
			worn.set_shader_parameter("aged", maxf(since_copy, gap))
			since_copy = 0.0
			boxes_kept = boxes_shown.duplicate()
		frames_on += 1
		roll = (roll + 1) % 1000003
		worn.set_shader_parameter("roll", roll)

	## Hands the shader the boxes to leave alone: where each is now, and where it was in the kept picture, so that a box
	## that moves leaves no trail behind it either.
	func _leave_boxes() -> void:
		boxes_shown = sharp_boxes.call()
		var both: PackedVector4Array = boxes_shown.duplicate()
		both.append_array(boxes_kept)
		worn.set_shader_parameter("sharp_count", both.size())
		both.resize(SHARP_MOST * 2)
		worn.set_shader_parameter("sharp_boxes", both)

## THE STACK, in the order the effects are drawn: the first entry is applied to the screen first and the last one has the last word.
var _stack: Array[PostEntry] = []

## The shaders loaded so far, by effect word. A project that only ever uses a vignette loads one.
var _shaders: Dictionary = {}

## Whether each shader file a shared pass can stand in for is still the one that shipped, by effect word.
var _as_shipped: Dictionary = {}

## Strength changes running now, a StackWalk by entry; a new row replaces the old.
var _stack_walks: Dictionary = {}

## Keeps the old picture for Ghosting, or null until a row first asks for one.
var _ghost: GhostMemory = null

## The Controls ghosting leaves alone, by instance id, so one that is freed is simply not found.
var _sharp: Array[int] = []

## Whether a ninth box has been warned about.
var _sharp_warned: bool = false

## The shared passes made so far. One that is not needed now is hidden and used again later.
var _passes: Array[SharedPass] = []

## Whether something the stack is grouped by has changed: the order of the nodes under this layer, or a shader.
var _regroup_due: bool = false

## Whether the viewport was see-through when the stack was last grouped.
var _see_through: bool = false

## Name of the look last worn, or empty if the stack was built row by row.
var _look_name: String = ""
## The stack as look rows: what Save Look writes and what Use Look reads back, in stack order. The
## strength recorded is the one the ROWS ASKED FOR, never the one one player's accessibility dials
## allowed at the moment of saving - otherwise a look saved under a half-strength dial would come
## back at a quarter, and one saved while no flashing was on would carry that ceiling for ever.
##
## An entry whose strength is moving is written as the walk will leave it: at the strength it ends at, with the dials it
## had before a pulse, and not at all when it goes at the end.
func _look_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry: PostEntry in _stack:
		var walk: StackWalk = _stack_walks.get(entry.called, null)
		if walk != null and walk.drops:
			continue
		var dials: Dictionary = entry.params.duplicate(true)
		if walk != null:
			for dial: String in walk.dials:
				if walk.dials[dial] == null:
					dials.erase(dial)
				else:
					dials[dial] = walk.dials[dial]
		rows.append({
			"called": entry.called,
			"effect": entry.effect,
			"strength": entry.strength if walk == null else walk.ends_at,
			"params": dials
		})
	return rows
## The shader one effect wears, loaded once and kept. A project that only ever uses a vignette loads
## one file.
func _shader_for(effect: String) -> Shader:
	if _shaders.has(effect):
		return _shaders[effect] as Shader
	var path: String = POST_DIRECTORY + POST_PREFIX + effect.replace(" ", "_") + ".gdshader"
	var found: Shader = null
	if ResourceLoader.exists(path):
		found = load(path) as Shader
	else:
		push_warning("Screen FX has no shader file for the \"%s\" effect at %s." % [effect, path])
	_shaders[effect] = found
	return found
## Makes the rectangle of a shared pass.
func _new_pass() -> SharedPass:
	if not child_order_changed.is_connected(_note_order):
		child_order_changed.connect(_note_order)
	var made: SharedPass = SharedPass.new()
	made.rect = ColorRect.new()
	made.rect.name = "SharedPass"
	made.rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	made.rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.rect.material = ShaderMaterial.new()
	(made.rect.material as ShaderMaterial).shader = _shader_for("shared")
	add_child(made.rect)
	return made
## Where the boxes Keep Sharp named are on the screen now, 0 to 1 across and down: left, top, right, bottom. A turned
## one is its whole upright box. One that is hidden or gone takes no place.
func _boxes_to_leave() -> PackedVector4Array:
	var boxes: PackedVector4Array = PackedVector4Array()
	var seen: Vector2 = get_viewport().get_visible_rect().size
	for id: int in _sharp:
		var box: Control = instance_from_id(id) as Control
		if box == null or not box.is_visible_in_tree():
			continue
		if boxes.size() == SHARP_MOST:
			if not _sharp_warned:
				push_warning("Keep Sharp leaves %d boxes alone at once. The rest are ghosted." % SHARP_MOST)
			_sharp_warned = true
			break
		var area: Rect2 = (box.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, box.size)).grow(1.0)
		boxes.append(Vector4(area.position.x / seen.x, area.position.y / seen.y, area.end.x / seen.x, area.end.y / seen.y))
	return boxes
## The stack entry the Grayscale rows wear: Desaturate under its own name, so your own Desaturate entry is left alone.
const GRAYSCALE_ENTRY: String = "grayscale"

func _ready() -> void:
	# Findable by name rather than by a walk of the tree: a layer added after the game has started
	# is in the group the moment it is in the tree, which is what lets another pack ask again
	# cheaply instead of remembering that it once looked and found nothing.
	add_to_group(POST_STACK_GROUP)
	_rect = get_node_or_null(RECT_NAME) as ColorRect
	if _rect == null:
		push_warning("Screen FX expects a ColorRect named %s under it - add the pack's own screen_fx.tscn rather than a bare CanvasLayer." % RECT_NAME)
		return
	# Every layer of the pack's scene is given the same material, so each takes one of its own: what one plays
	# never shows on another, and nothing is left in it for the next scene. A material file of the project's own
	# stays the one that is drawn, so a script that turns its dials is seen.
	if _rect.material is ShaderMaterial and _rect.material.is_built_in():
		_rect.material = _rect.material.duplicate()
	_screen = _rect.material as ShaderMaterial
	_seed_dials()
	_draw_once(_shader_for("shared"))
	if _screen != null:
		_draw_once(_screen.shader)
		_prepare_sharp_shader()
	# The camera and a followed node are read after they have moved, and only while something needs them.
	process_priority = 1000
	set_process(false)
	# Whatever the scene was saved with, a layer starts at rest: nothing is running yet, so
	# nothing should be drawing.
	_rect.visible = false
	# What a row asked to keep on before the layer was ready, or what the layer this one is a copy of kept.
	_show_all_kept()

# @ace_action
# @ace_featured
# @ace_name("Shockwave")
# @ace_display_template("Shockwave at [b]{at}[/b], strength [b]{strength}[/b]")
# @ace_codegen_template("$ScreenFx.shockwave({at}, {strength})")
## Sends out a ring from a point in the WORLD - a boss that has just died, an explosion, a
## landing. The camera transform is applied, so the ring stays on the thing that caused it
## however the camera is moving.
func shockwave(at: Vector2 = Vector2.ZERO, strength: float = 1.0) -> void:
	if _screen == null:
		return
	_screen.set_shader_parameter("shock_center", _screen_point(at))
	_screen.set_shader_parameter("shock_radius", 0.0)
	_set_dial("shock_strength", clampf(strength, 0.0, 1.0))
	# The ring travels and fades at once, which is why the two walks are parallel: a ring that
	# faded after it had arrived would sit at the edge of the screen for half its life.
	var ring: Tween = _walk_dial("shock_radius", 1.4, ring_seconds)
	if ring != null:
		ring.set_parallel(true)
		ring.tween_property(_screen, "shader_parameter/shock_strength", 0.0, ring_seconds)

# @ace_action
# @ace_featured
# @ace_name("Fade To")
# @ace_display_template("Fade to [b]{colour}[/b] over [b]{seconds}[/b] s")
# @ace_codegen_template("await $ScreenFx.fade_to({colour}, {seconds})")
## Fades the whole screen to a colour and WAITS for it to land, so the rows under it are what
## happens next: change the scene, show the credits, start the level. That is the scene
## transition, spelled as two rows in one event.
func fade_to(colour: Color = Color.BLACK, seconds: float = 1.0) -> void:
	if _screen == null:
		return
	_screen.set_shader_parameter("fade_color", colour)
	var walk: Tween = _walk_dial("fade_amount", 1.0, maxf(seconds, 0.0))
	if walk != null:
		await walk.finished

# @ace_action
# @ace_name("Fade Back")
# @ace_display_template("Fade back from [b]{colour}[/b] over [b]{seconds}[/b] s")
# @ace_codegen_template("await $ScreenFx.fade_back({colour}, {seconds})")
## Fades the screen back from a colour to the game, and waits for that too - the other half of
## a transition, run once the new scene is up.
func fade_back(colour: Color = Color.BLACK, seconds: float = 1.0) -> void:
	if _screen == null:
		return
	_screen.set_shader_parameter("fade_color", colour)
	_set_dial("fade_amount", 1.0)
	var walk: Tween = _walk_dial("fade_amount", 0.0, maxf(seconds, 0.0))
	if walk != null:
		await walk.finished

# @ace_action
# @ace_name("Blur")
# @ace_display_template("Blur to [b]{amount}[/b] over [b]{seconds}[/b] s")
# @ace_codegen_template("$ScreenFx.blur({amount}, {seconds})")
## Blurs the whole screen over a time - the world going soft behind a pause menu, a knockout,
## a dream. 0 is sharp again.
func blur(amount: float = 2.0, seconds: float = 0.3) -> void:
	_walk_dial("blur", maxf(amount, 0.0), maxf(seconds, 0.0))

# @ace_action
# @ace_name("Chromatic Pulse")
# @ace_display_template("Chromatic pulse at [b]{strength}[/b]")
# @ace_codegen_template("$ScreenFx.chromatic_pulse({strength}, {seconds})")
## Pulls the colour channels apart and lets them snap back - the one-frame lens error that
## reads as impact.
func chromatic_pulse(strength: float = 0.6, seconds: float = 0.35) -> void:
	if _screen == null:
		return
	var peak: float = maxf(clampf(strength, 0.0, 1.0), _rest_of("chromatic"))
	_set_dial("chromatic", peak)
	if seconds <= 0.0 or not is_inside_tree():
		_set_dial("chromatic", _rest_of("chromatic"))
		return
	if _rect != null:
		_rect.visible = true
	var walk: Tween = create_tween()
	walk.set_meta(&"pulse", true)
	walk.tween_method(_return_dial.bind("chromatic", peak), 0.0, 1.0, seconds)
	walk.finished.connect(_pulse_over.bind("chromatic"))
	_walks["chromatic"] = walk

# @ace_action
# @ace_name("Pulse Blur")
# @ace_display_template("Pulse blur [b]{amount}[/b] for [b]{seconds}[/b] s")
# @ace_param(amount, default: 2.0, desc: "How soft, 0 to 6. The effect-strength dial scales it.")
# @ace_param(seconds, default: 0.3, desc: "How long the whole effect lasts, in and out, on the game clock.")
# @ace_param(real_time, default: false, desc: "On: the seconds are real ones, whatever the game's time scale is.")
# @ace_codegen_template("$ScreenFx.pulse_blur({amount}, {seconds}, {real_time})")
## Makes the whole screen go soft for a moment and come back sharp: a knock to the head, a menu opening over the game.
## The amount is the one Blur takes, and a Blur that is being held is left as it is.
func pulse_blur(amount: float = 2.0, seconds: float = 0.3, real_time: bool = false) -> void:
	_pulse_dial("blur_pulse", clampf(amount, 0.0, 6.0) * _strength(), seconds, real_time)

# @ace_action
# @ace_name("Pulse Directional Blur")
# @ace_display_template("Pulse directional blur [b]{amount}[/b] px at [b]{angle}[/b] degrees for [b]{seconds}[/b] s")
# @ace_param(amount, default: 12.0, desc: "Length of the smear in screen pixels. The effect-strength dial scales it.")
# @ace_param(angle, default: 30.0, desc: "Which way it smears, in degrees: 0 is sideways, 90 is up and down.")
# @ace_param(seconds, default: 0.25, desc: "How long the whole effect lasts, in and out, on the game clock.")
# @ace_param(real_time, default: false, desc: "On: the seconds are real ones, whatever the game's time scale is.")
# @ace_codegen_template("$ScreenFx.pulse_directional_blur({amount}, {angle}, {seconds}, {real_time})")
## Smears everything one way for a moment: a dash, a sideways hit, a fast lift.
func pulse_directional_blur(amount: float = 12.0, angle: float = 30.0, seconds: float = 0.25, real_time: bool = false) -> void:
	if _screen == null:
		return
	_screen.set_shader_parameter("streak_way", Vector2.from_angle(deg_to_rad(angle)))
	_pulse_dial("streak", maxf(amount, 0.0) * _strength(), seconds, real_time)

# @ace_action
# @ace_name("Pulse Motion Blur")
# @ace_display_template("Pulse motion blur [b]{amount}[/b], up to [b]{longest}[/b] px, for [b]{seconds}[/b] s")
# @ace_param(amount, default: 1.0, desc: "How much of the camera's move in one frame becomes smear. 1 is the whole move. The effect-strength dial scales it.")
# @ace_param(longest, default: 24.0, desc: "The longest the smear may get, in screen pixels.")
# @ace_param(seconds, default: 0.6, desc: "How long the whole effect lasts, in and out, on the game clock.")
# @ace_param(real_time, default: false, desc: "On: the seconds are real ones, whatever the game's time scale is.")
# @ace_codegen_template("$ScreenFx.pulse_motion_blur({amount}, {longest}, {seconds}, {real_time})")
## Smears the screen along the way the current camera moves, longer the faster it goes: a boost, a fall, a whip pan.
## A camera standing still smears nothing. It follows the 3D camera when there is one, and the 2D view otherwise.
func pulse_motion_blur(amount: float = 1.0, longest: float = 24.0, seconds: float = 0.6, real_time: bool = false) -> void:
	if _screen == null:
		return
	if not _is_playing("motion_amount"):
		_forget_motion()
	_screen.set_shader_parameter("motion_longest", maxf(longest, 0.0) * _strength())
	_pulse_dial("motion_amount", maxf(amount, 0.0) * _strength(), seconds, real_time)
	set_process(true)

# @ace_action
# @ace_name("Pulse Radial Blur")
# @ace_display_template("Pulse radial blur [b]{amount}[/b] from [b]{from}[/b] for [b]{seconds}[/b] s")
# @ace_param(amount, default: 0.08, desc: "How far it reaches towards the point, as a part of the distance, 0 to 1. The effect-strength dial scales it.")
# @ace_param(from, default: null, desc: "The node it rushes out from (a Node2D, a Node3D or a Control). null is the middle of the screen.")
# @ace_param(seconds, default: 0.3, desc: "How long the whole effect lasts, in and out, on the game clock.")
# @ace_param(real_time, default: false, desc: "On: the seconds are real ones, whatever the game's time scale is.")
# @ace_codegen_template("$ScreenFx.pulse_radial_blur({amount}, {from}, {seconds}, {real_time})")
## Rushes out from one point for a moment: a charge, a warp, a big hit seen from where it landed. Give it a node
## and the point stays on that node while the effect plays, in 2D or in 3D; give it nothing for the middle of the screen.
func pulse_radial_blur(amount: float = 0.08, from: Node = null, seconds: float = 0.3, real_time: bool = false) -> void:
	if _screen == null:
		return
	_zoom_follow = from
	_screen.set_shader_parameter("zoom_centre", _place_of(from))
	_pulse_dial("zoom_streak", clampf(amount, 0.0, 1.0) * _strength(), seconds, real_time)
	set_process(from != null or is_processing())

# @ace_action
# @ace_name("Pulse Invert")
# @ace_display_template("Invert the colours to [b]{amount}[/b] for [b]{seconds}[/b] s")
# @ace_param(amount, default: 1.0, desc: "How far the colours flip, 0 to 1. The effect-strength dial scales it.")
# @ace_param(seconds, default: 0.08, desc: "How long the colours stay flipped, on the game clock.")
# @ace_param(real_time, default: false, desc: "On: the seconds are real ones, whatever the game's time scale is.")
# @ace_codegen_template("$ScreenFx.pulse_invert({amount}, {seconds}, {real_time})")
## Flips the colours of the screen for a moment: the classic heavy hit, or a world that turns wrong. A player who has
## asked for no flashing never gets the flip: the screen dims slowly instead, at most half way, over 0.4 s each way.
func pulse_invert(amount: float = 1.0, seconds: float = 0.08, real_time: bool = false) -> void:
	var peak: float = clampf(amount, 0.0, 1.0) * _strength()
	if bool(Engine.get_meta(&"no_flashing", false)):
		_set_dial("invert", 0.0)
		_pulse_dial("dim", peak * 0.5, maxf(seconds - 0.4, 0.0) + 0.8, real_time, 0.4, 0.4)
		return
	_set_dial("dim", 0.0)
	_pulse_dial("invert", peak, seconds, real_time, 0.0, 0.0)

# @ace_action
# @ace_name("Set Screen Effect")
# @ace_display_template("Set screen effect [b]{effect}[/b] on: [b]{on}[/b]")
# @ace_param(effect, options: chromatic=Chromatic|directional blur=Directional blur|motion blur=Motion blur|radial blur=Radial blur|invert=Invert, default: motion blur, desc: "Which effect. Each one costs graphics card time while it is on.")
# @ace_param(on, hint: expression, default: true, desc: "On or off. A checkbox or a variable can say which.")
# @ace_param(strength, hint: expression, default: 1.0, desc: "1 is the amount the effect's pulse starts with, 0.5 half of it, 2 twice. The effect-strength dial scales it.")
# @ace_param(angle, hint: expression, default: 30.0, desc: "Read by Directional blur only: which way it smears, in degrees. 0 is sideways, 90 is up and down.")
# @ace_codegen_template("$ScreenFx.set_screen_effect("{effect}", {on}, {strength}, {angle})")
## Keeps one effect on until it is turned off, or turns it off again: the row for an options checkbox, or for a state
## that lasts, such as being drunk. A pulse of a kept effect rises from the kept amount and comes back to it.
func set_screen_effect(effect: String = "motion blur", on: bool = true, strength: float = 1.0, angle: float = 30.0) -> void:
	var word: String = effect.strip_edges().to_lower()
	if not KEPT_EFFECTS.has(word):
		push_warning("Set Screen Effect: no effect is called \"%s\" - the words are %s." % [effect, ", ".join(KEPT_EFFECTS.keys())])
		return
	var dial: String = KEPT_EFFECTS[word][0]
	if on:
		if dial == "motion_amount" and not _is_playing(dial):
			_forget_motion()
		_kept[dial] = clampf(float(KEPT_EFFECTS[word][1]) * strength, 0.0, float(KEPT_EFFECTS[word][2]))
		if dial == "streak":
			_kept["streak_way"] = Vector2.from_angle(deg_to_rad(angle))
	elif not _kept.erase(dial):
		return
	elif dial == "streak":
		_kept.erase("streak_way")
	_show_kept(dial)

# @ace_condition
# @ace_name("Screen Effect Is On")
# @ace_param(effect, options: chromatic=Chromatic|directional blur=Directional blur|motion blur=Motion blur|radial blur=Radial blur|invert=Invert, default: motion blur, desc: "Which effect.")
# @ace_codegen_template("$ScreenFx.screen_effect_is_on("{effect}")")
## True while the effect is kept on by Set Screen Effect. A pulse that is only passing does not count.
func screen_effect_is_on(effect: String = "motion blur") -> bool:
	var word: String = effect.strip_edges().to_lower()
	return KEPT_EFFECTS.has(word) and _kept.has(KEPT_EFFECTS[word][0])

# @ace_action
# @ace_name("Clear Screen Effects")
# @ace_codegen_template("$ScreenFx.clear_screen_effects()")
## Ends every effect at once and puts the screen back the way it was, which is the row a pause
## menu closing or a scene change wants.
func clear_screen_effects() -> void:
	_kept.clear()
	for dial: String in AT_REST:
		_set_dial(dial, float(AT_REST[dial]))

# @ace_condition
# @ace_name("Screen Effect Is Running")
# @ace_codegen_template("$ScreenFx.screen_effect_is_running()")
## True while any effect is running - a fade held on, a blur, a ring still travelling.
func screen_effect_is_running() -> bool:
	if _screen == null:
		return false
	if not _kept.is_empty():
		return true
	for dial: String in AT_REST:
		var held: Variant = _screen.get_shader_parameter(dial)
		if held != null and absf(float(held) - float(AT_REST[dial])) > 0.001:
			return true
	return false

# @ace_hidden
## The number of the last pulse of one effect, 0 when there was none. A Juice Player keeps it, so that its Stop ends
## its own pulse and never a later one of somebody else's.
func pulse_number(effect: String) -> int:
	var latest: int = _pulse_on(effect)
	for dial: String in PULSE_DIALS.get(effect, []):
		latest = maxi(latest, int(_pulse_numbers.get(dial, 0)))
	return latest

# @ace_hidden
## Ends the pulse with that number at once. Nothing happens when a later pulse of the effect has taken its place.
func end_pulse(effect: String, number: int) -> void:
	if number <= 0 or pulse_number(effect) != number:
		return
	if _pulse_on(effect) > 0:
		_end_pulse_on(effect)
	for dial: String in PULSE_DIALS.get(effect, []):
		_set_dial(dial, _rest_of(dial))
		_put_way_of(dial)

## A layer that leaves in the middle of a pulse ends it, so one that comes back does not start blurred or inverted.
## What is kept on leaves with it too: a material file of the project's own is still there when the next scene opens.
func _exit_tree() -> void:
	for effect: String in _stack_walks.keys():
		end_pulse(effect, pulse_number(effect))
	for effect: String in PULSE_DIALS:
		for dial: String in PULSE_DIALS[effect]:
			if _walk_runs(dial):
				_set_dial(dial, 0.0)
	if _kept.is_empty() or _screen == null:
		return
	for word: String in KEPT_EFFECTS:
		if _kept.has(KEPT_EFFECTS[word][0]):
			for dial: String in PULSE_DIALS.get(word, [word]):
				_set_dial(dial, 0.0)
	_forget_motion()
	# Another layer that wears the same file keeps its own.
	for other: Node in get_tree().get_nodes_in_group(POST_STACK_GROUP):
		if other != self and other.get("_screen") == _screen:
			other.call("_show_all_kept")

## A layer that is put back wears what it kept again.
func _enter_tree() -> void:
	_show_all_kept()

## A layer that stands still, in a pause or with its level switched off, would hold the last smear for as long.
func _notification(what: int) -> void:
	if (what == NOTIFICATION_PAUSED or what == NOTIFICATION_DISABLED) and _kept.has("motion_amount"):
		_forget_motion()

## The player's effect-strength dial, 0 to 1 (the Engine meta effect_strength), which scales the pulsed effects.
func _strength() -> float:
	return clampf(float(Engine.get_meta(&"effect_strength", 1.0)), 0.0, 1.0)

## What a number dial holds now.
func _dial_now(dial: String) -> float:
	var held: Variant = null if _screen == null else _screen.get_shader_parameter(dial)
	return 0.0 if held == null else float(held)

## Whether a dial is on its way somewhere.
func _walk_runs(dial: String) -> bool:
	var walk: Tween = _walks.get(dial, null)
	return walk != null and walk.is_valid()

## Whether an effect is playing. A pulse that has only just started still has its dial at 0, so the walk is asked too.
func _is_playing(dial: String) -> bool:
	return _walk_runs(dial) or _dial_now(dial) > 0.0

## Takes one dial up to a peak and back to rest inside `seconds`. Left alone the way in is short and the way out long;
## give both (0 and 0 jumps there, holds and drops). No time at all, or no tree to run in, sets the peak and leaves it.
func _pulse_dial(dial: String, peak: float, seconds: float, real_time: bool, way_in: float = -1.0, way_out: float = -1.0) -> void:
	if _screen == null:
		return
	_stop_walk(dial)
	_pulses_started += 1
	_pulse_numbers[dial] = _pulses_started
	# A kept effect is the floor of its own pulse.
	peak = maxf(peak, _rest_of(dial))
	if peak <= 0.0 or seconds <= 0.0 or not is_inside_tree():
		_screen.set_shader_parameter(dial, maxf(peak, 0.0))
		_settle()
		return
	var into: float = minf(seconds * 0.2, 0.1) if way_in < 0.0 else way_in
	var out: float = seconds - into if way_out < 0.0 else way_out
	var hold: float = maxf(seconds - into - out, 0.0)
	var walk: Tween = create_tween()
	walk.set_meta(&"pulse", true)
	walk.set_ignore_time_scale(real_time)
	# The way there and back is worked out at every step, so an effect turned on or off meanwhile is heeded.
	if into > 0.0:
		walk.tween_method(_rise_dial.bind(dial, _dial_now(dial), peak), 0.0, 1.0, into).set_trans(Tween.TRANS_SINE)
	else:
		_screen.set_shader_parameter(dial, peak)
	if hold > 0.0:
		walk.tween_interval(hold)
	if out > 0.0:
		walk.tween_method(_return_dial.bind(dial, peak), 0.0, 1.0, out).set_trans(Tween.TRANS_SINE)
	else:
		walk.tween_callback(_return_dial.bind(1.0, dial, peak))
	walk.finished.connect(_pulse_over.bind(dial))
	_walks[dial] = walk
	if _rect != null:
		_rect.visible = true

## One step of a pulse on its way in.
func _rise_dial(weight: float, dial: String, from: float, peak: float) -> void:
	_screen.set_shader_parameter(dial, maxf(lerpf(from, peak, weight), _rest_of(dial)))

## One step of a pulse on its way out, down to whatever is kept at this moment.
func _return_dial(weight: float, dial: String, peak: float) -> void:
	var rest: float = _rest_of(dial)
	_screen.set_shader_parameter(dial, maxf(lerpf(peak, rest, weight), rest))

## A pulse has run out: what is kept takes its angle, longest smear and centre back.
func _pulse_over(dial: String) -> void:
	_put_way_of(dial)
	# Both halves of a kept invert, in case no flashing was chosen or given up while the pulse ran.
	if (dial == "invert" or dial == "dim") and _kept.has("invert"):
		_screen.set_shader_parameter("invert", _rest_of("invert"))
		_screen.set_shader_parameter("dim", _rest_of("dim"))
	_settle()

## What a dial comes back to: 0, or what is kept on, through the effect-strength dial. A kept invert is a half dim
## while no flashing is on, and never the flip.
func _rest_of(dial: String) -> float:
	var calm: bool = bool(Engine.get_meta(&"no_flashing", false))
	if dial == "dim":
		return float(_kept.get("invert", 0.0)) * _strength() * 0.5 if calm else 0.0
	if dial == "invert" and calm:
		return 0.0
	return float(_kept.get(dial, 0.0)) * _strength()

## Gives a kept effect its own angle, longest smear or centre back.
func _put_way_of(dial: String) -> void:
	if _screen == null or not _kept.has(dial):
		return
	match dial:
		"streak":
			_screen.set_shader_parameter("streak_way", _kept["streak_way"])
		"motion_amount":
			_screen.set_shader_parameter("motion_longest", KEPT_LONGEST * _strength())
			set_process(true)
		"zoom_streak":
			_zoom_follow = null
			_screen.set_shader_parameter("zoom_centre", Vector2(0.5, 0.5))

## Puts every kept effect on the screen.
func _show_all_kept() -> void:
	for dial: String in _kept:
		if AT_REST.has(dial):
			_show_kept(dial)

## Puts an effect that was just turned on or off on the screen. A pulse that is running is left to finish, and ends
## where the effect now is.
func _show_kept(dial: String) -> void:
	if _screen == null:
		return
	for turned: String in (["invert", "dim"] if dial == "invert" else [dial]):
		var walk: Tween = _walks.get(turned, null)
		if walk != null and walk.is_valid() and walk.has_meta(&"pulse"):
			_settle()
			return
	if dial != "invert":
		_set_dial(dial, _rest_of(dial))
		_put_way_of(dial)
		return
	_set_dial("invert", _rest_of("invert"))
	# The dim a flip becomes while no flashing is on comes and goes slowly.
	var dimmed: float = _rest_of("dim")
	if dimmed != _dial_now("dim") or _walk_runs("dim"):
		_walk_dial("dim", dimmed, 0.4)
	else:
		_settle()

## The next camera move is measured from here, so a motion blur that starts has nothing to smear yet.
func _forget_motion() -> void:
	_motion_camera = null
	_motion_last = Vector2.ZERO
	_motion_jump_due = false
	if _screen != null:
		_screen.set_shader_parameter("motion_move", Vector2.ZERO)

## Where a node shows on the screen, 0 to 1 across and down. The middle for no node, and for a 3D one behind the camera.
func _place_of(node: Node) -> Vector2:
	var middle: Vector2 = Vector2(0.5, 0.5)
	if node == null or not is_inside_tree():
		return middle
	var size: Vector2 = get_viewport().get_visible_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		return middle
	if node is Node3D:
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera == null or camera.is_position_behind((node as Node3D).global_position):
			return middle
		return camera.unproject_position((node as Node3D).global_position) / size
	if node is Control:
		var control: Control = node as Control
		return control.get_global_transform_with_canvas() * (control.size * 0.5) / size
	if node is Node2D:
		return (node as Node2D).get_global_transform_with_canvas().origin / size
	return middle

## How far the view moved since the last frame, in screen pixels, along the 3D camera when there is one.
func _camera_move() -> Vector2:
	var view: Viewport = get_viewport()
	var middle: Vector2 = view.get_visible_rect().size * 0.5
	var moved: Vector2 = Vector2.ZERO
	var camera: Camera3D = view.get_camera_3d()
	if camera != null:
		if _motion_camera == camera:
			# A point that was straight ahead on the last frame, and where it shows now.
			var ahead: Vector3 = _motion_from_3d.origin - _motion_from_3d.basis.z * 10.0
			if not camera.is_position_behind(ahead):
				moved = camera.unproject_position(ahead) - middle
		elif _kept.has("motion_amount"):
			_motion_last = Vector2.ZERO
		_motion_camera = camera
		_motion_from_3d = camera.global_transform
	else:
		var seen: Transform2D = view.get_canvas_transform()
		# While motion blur is kept on, another 2D camera taking over is not a movement either.
		var watched: Object = view
		if _kept.has("motion_amount") and view.get_camera_2d() != null:
			watched = view.get_camera_2d()
		if _motion_camera == watched:
			moved = seen * _motion_from_2d - middle
			# A camera that is updated by physics shows its view one step after it took over: that jump is no movement.
			if _motion_jump_due and moved.length() >= 0.05:
				_motion_jump_due = false
				moved = Vector2.ZERO
		elif _kept.has("motion_amount"):
			_motion_last = Vector2.ZERO
			_motion_jump_due = true
		_motion_camera = watched
		_motion_from_2d = seen.affine_inverse() * middle
	# The smear is measured in the pixels the shader reads.
	return moved * _picture_scale(view)

## Runs only while a motion blur or a followed radial blur is playing, and switches itself off after.
func _process(delta: float) -> void:
	var moving: bool = _is_playing("motion_amount")
	if moving:
		var moved: Vector2 = _camera_move()
		# A camera moved by physics stands still on the frames between two steps; the last move is kept
		# over those, so the smear does not flicker on a fast screen. Rounding leaves a trace of a pixel there.
		if moved.length() < 0.05:
			_motion_still += delta
			var between_steps: bool = _motion_still < 1.0 / float(Engine.physics_ticks_per_second)
			# A kept one counts the steps themselves, because the clock stands still at a time scale of 0.
			if _kept.has("motion_amount"):
				between_steps = Engine.get_physics_frames() == _motion_step
			if between_steps:
				moved = _motion_last
		else:
			_motion_step = Engine.get_physics_frames()
			_motion_still = 0.0
			_motion_last = moved
		_screen.set_shader_parameter("motion_move", moved)
	var following: bool = _zoom_follow != null and is_instance_valid(_zoom_follow) and _is_playing("zoom_streak")
	if following:
		_screen.set_shader_parameter("zoom_centre", _place_of(_zoom_follow))
	if not moving and not following:
		set_process(false)

## A world point as the shader wants it: 0 to 1 across the viewport. The canvas transform is
## whatever the camera did, so the ring lands where the thing was on screen.
func _screen_point(world: Vector2) -> Vector2:
	var view: Viewport = get_viewport()
	if view == null:
		return Vector2(0.5, 0.5)
	var size: Vector2 = view.get_visible_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		return Vector2(0.5, 0.5)
	return (view.get_canvas_transform() * world) / size

## Turns one dial straight away and wakes the rectangle if the dial says something is running.
func _set_dial(dial: String, value: float) -> void:
	if _screen == null:
		return
	_stop_walk(dial)
	_screen.set_shader_parameter(dial, value)
	_settle()

## Ends the walk on one dial, if there is one, leaving the dial wherever it had got to.
func _stop_walk(dial: String) -> void:
	var walk: Tween = _walks.get(dial, null)
	if walk != null and walk.is_valid():
		walk.kill()
	_walks.erase(dial)

## THE SWITCH. A rectangle covering the viewport redraws every pixel of it through the shader
## every frame, so one left on with nothing to do is a whole screen of work for no change at
## all. Asked after every change and at the end of every walk: running means visible, at rest
## means hidden, and a hidden Control is not drawn.
func _settle() -> void:
	if _rect != null:
		_rect.visible = screen_effect_is_running()

## Makes the shader without the softer copies ready. A shader or a material file of the project's own is left alone.
func _prepare_sharp_shader() -> void:
	# A shader that asks for a mipmap filter makes Godot work out a row of softer copies of the screen in every frame it is
	# drawn. That is most of what these effects cost, and only a blur reads them.
	if not _screen.is_built_in() or _screen.shader == null or _screen.shader.resource_path != POST_DIRECTORY + "screen_fx.gdshader":
		return
	_soft_shader = _screen.shader
	_draws_soft = true
	if _sharp_shader == null:
		_sharp_shader = Shader.new()
		_sharp_shader.code = _soft_shader.code.replace("filter_linear_mipmap", "filter_linear")
	_draw_once(_sharp_shader)
	if not _rect.visibility_changed.is_connected(_watch_blur):
		_rect.visibility_changed.connect(_watch_blur)

## Looks at the blur in every frame the rectangle is drawn in, and in no other.
func _watch_blur() -> void:
	if _rect.visible and not RenderingServer.frame_pre_draw.is_connected(_fit_shader):
		RenderingServer.frame_pre_draw.connect(_fit_shader)
	elif not _rect.visible and RenderingServer.frame_pre_draw.is_connected(_fit_shader):
		RenderingServer.frame_pre_draw.disconnect(_fit_shader)

## Runs just before a frame is drawn: the softer copies while something blurs, whoever turned the dial.
func _fit_shader() -> void:
	# Only the RenderingServer is told. The material keeps the pack's own shader, and so does a copy of the layer or a
	# scene saved while the game runs.
	var blurs: bool = maxf(_dial_now("blur"), _dial_now("blur_pulse")) > 0.0
	if blurs != _draws_soft and _screen.shader == _soft_shader:
		_draws_soft = blurs
		RenderingServer.material_set_shader(_screen.get_rid(), (_soft_shader if blurs else _sharp_shader).get_rid())

## Writes every dial the shader declares, once, before anything reads or walks one. An un-set
## uniform reads back as null rather than as the shader's own value, and a tween cannot even
## address `shader_parameter/<dial>` until it has been written.
func _seed_dials() -> void:
	if _screen == null or _screen.shader == null:
		return
	for declared: Dictionary in _screen.shader.get_shader_uniform_list():
		var dial: String = str(declared.get("name", ""))
		if dial.is_empty() or _screen.get_shader_parameter(dial) != null:
			continue
		var starts_at: Variant = RenderingServer.shader_get_parameter_default(
			_screen.shader.get_rid(), dial)
		# A renderer that draws nothing - a headless run, a dedicated server - knows no shader
		# defaults and answers null. The declared TYPE is still known, so an empty one of that is
		# written instead: the dial is addressable, and its value is never seen because nothing
		# is being drawn.
		if starts_at == null:
			starts_at = type_convert(starts_at, int(declared.get("type", TYPE_NIL)))
		_screen.set_shader_parameter(dial, starts_at)

# @ace_action
# @ace_featured
# @ace_name("Add Post Effect")
# @ace_display_template("Add [b]{effect}[/b] at [b]{strength}[/b]")
# @ace_param(effect, options: vignette=Vignette|film grain=Film grain|scanlines=Scanlines|pixelate=Pixelate|colour grade=Colour grade|dither=Dither|fisheye=Fisheye|glitch=Glitch|letterbox=Letterbox|bloom=Bloom|saturate=Saturate|desaturate=Desaturate|ghosting=Ghosting|double vision=Double vision, default: vignette, desc: "Which effect. Each one costs graphics card time while it is on.")
# @ace_param(called, default_word: "", desc: "What later rows address it by. Empty names it after its effect, which is what one of each wants.")
# @ace_param(strength, default: 0.6, desc: "How far it goes, 0 to 1. Scaled by the effect-strength dial, and held under a ceiling while no flashing is on.")
# @ace_codegen_template("$ScreenFx.add_post_effect("{effect}", "{called}", {strength})")
## Adds one effect to the top of the post stack and turns it on. The fourteen words are vignette, film
## grain, scanlines, pixelate, colour grade, dither, fisheye, glitch, letterbox, bloom, saturate,
## desaturate, ghosting and double vision; leave the name empty and the entry is called after its effect, which is what one of
## each wants.
##
## Every effect costs graphics card time while it is on. Two or three is a look; all of them is a bill.
##
## Ghosting is always drawn last, wherever it sits in the stack, and only shows when something on the screen moves.
func add_post_effect(effect: String = "vignette", called: String = "", strength: float = 0.6) -> void:
	var word: String = effect.strip_edges().to_lower()
	if not _is_an_effect(word):
		push_warning("Add Post Effect: no effect is called \"%s\" - the words are %s." % [
			effect, ", ".join(effect_words())])
		return
	var name_of_it: String = called.strip_edges().to_lower()
	if name_of_it.is_empty():
		name_of_it = word
	var at: int = _find(name_of_it)
	if at >= 0:
		var changed: bool = _stack[at].effect != word
		_stack[at].effect = word
		_stack[at].enabled = true
		set_post_strength(name_of_it, strength)
		if changed:
			_reorder()
		return
	var added: PostEntry = PostEntry.new()
	added.called = name_of_it
	added.effect = word
	added.strength = clampf(strength, 0.0, 1.0)
	_stack.append(added)
	_apply(_stack.size() - 1)

# @ace_action
# @ace_name("Remove Post Effect")
# @ace_display_template("Remove post effect [b]{called}[/b]")
# @ace_param(called, default: vignette, desc: "The name the entry was added under.")
# @ace_codegen_template("$ScreenFx.remove_post_effect("{called}")")
## Takes one effect off the stack and frees its rectangle, so it stops costing anything at all.
func remove_post_effect(called: String = "vignette") -> void:
	var at: int = _find(called)
	if at < 0:
		return
	_stop_walk_on(_stack[at].called)
	var rect: ColorRect = _stack[at].rect if is_instance_valid(_stack[at].rect) else null
	if rect != null and is_instance_valid(rect):
		rect.queue_free()
	if is_instance_valid(_stack[at].copy):
		_stack[at].copy.queue_free()
	_stack.remove_at(at)
	_group()

# @ace_action
# @ace_name("Enable Post Effect")
# @ace_display_template("Enable post effect [b]{called}[/b]")
# @ace_param(called, default: vignette, desc: "The name the entry was added under.")
# @ace_codegen_template("$ScreenFx.enable_post_effect("{called}")")
## Turns one entry back on at the strength it already holds - the other half of Disable, for an
## effect a look should keep but a moment should hide.
func enable_post_effect(called: String = "vignette") -> void:
	_set_enabled(called, true)

# @ace_action
# @ace_name("Disable Post Effect")
# @ace_display_template("Disable post effect [b]{called}[/b]")
# @ace_param(called, default: vignette, desc: "The name the entry was added under.")
# @ace_codegen_template("$ScreenFx.disable_post_effect("{called}")")
## Turns one entry off without forgetting it: its rectangle stops drawing, its strength is kept, and
## Enable brings it back exactly as it was.
func disable_post_effect(called: String = "vignette") -> void:
	_set_enabled(called, false)

# @ace_action
# @ace_name("Set Post Strength")
# @ace_display_template("Set [b]{called}[/b] strength to [b]{strength}[/b]")
# @ace_param(called, default: vignette, desc: "The name the entry was added under.")
# @ace_param(strength, default: 1.0, desc: "How far it goes, 0 to 1.")
# @ace_codegen_template("$ScreenFx.set_post_strength("{called}", {strength})")
## Sets how far one entry goes, at once. The effect-strength dial scales it and the no-flashing
## ceiling holds it down, so the number a row asks for is a request rather than a command.
func set_post_strength(called: String = "vignette", strength: float = 1.0) -> void:
	_stop_walk_on(called.strip_edges().to_lower())
	_write_strength(called, strength)

# @ace_action
# @ace_name("Set Post Dial")
# @ace_display_template("Set [b]{called}[/b] [b]{dial}[/b] to [b]{value}[/b]")
# @ace_param(called, default: vignette, desc: "The name the entry was added under.")
# @ace_param(dial, default: softness, desc: "Which of that effect's own dials - the uniform the shader declares. The pack guide lists them per effect.")
# @ace_param(value, default: 0.5, desc: "What to set it to: a number, a Color, or a texture loaded with preload(...) for the colour grade's table.")
# @ace_codegen_template("$ScreenFx.set_post_dial("{called}", "{dial}", {value})")
## Sets ONE OF AN EFFECT'S OWN DIALS - the vignette's colour, the letterbox's depth, the glitch's
## band height, the colour grade's lookup image. Strength is how far the effect goes; this is what
## the effect is, and it is the row that sits one dropdown deeper than the quick form.
##
## A colour grade in particular DOES NOTHING until it has been given one: with no image its table is
## empty and the shader hands the screen straight back, because mapping every pixel through a blank
## image would paint the screen white. Set its `grade_table` to your lookup image and its `lut_size`
## to the number of levels that image holds, and the grade starts grading.
##
## The dial names are the uniforms the shader declares, which the pack guide lists per effect. A name
## the shader does not have is kept rather than refused: a look saved by a newer version of the pack
## must not lose what this one cannot draw.
func set_post_dial(called: String = "vignette", dial: String = "softness", value: Variant = 0.5) -> void:
	var dial_name: String = dial.strip_edges()
	if dial_name.is_empty():
		return
	_write_params(called, {dial_name: value})

# @ace_expression
# @ace_name("Post Dial")
# @ace_display_template("[b]{called}[/b] [b]{dial}[/b]")
# @ace_param(called, default: vignette, desc: "The name the entry was added under.")
# @ace_param(dial, default: softness, desc: "Which of that effect's own dials to read back.")
# @ace_codegen_template("$ScreenFx.post_dial("{called}", "{dial}")")
## What one of an effect's own dials currently holds - the other half of Set Post Dial, for a row
## that nudges a value rather than naming one. Nothing at all for an entry or a dial the stack has
## never been given.
func post_dial(called: String = "vignette", dial: String = "softness") -> Variant:
	var at: int = _find(called)
	if at < 0:
		return null
	return _stack[at].params.get(dial.strip_edges(), null)

# @ace_action
# @ace_name("Fade Post Strength")
# @ace_display_template("Fade [b]{called}[/b] to [b]{to}[/b] over [b]{seconds}[/b] s")
# @ace_param(called, default: vignette, desc: "The name the entry was added under.")
# @ace_param(to, default: 1.0, desc: "The strength to arrive at, 0 to 1.")
# @ace_param(seconds, default: 0.5, desc: "How long the walk there takes.")
# @ace_param(then_back_seconds, default: 0.0, desc: "How long to walk back to where it started afterwards. 0 stays where it landed.")
# @ace_codegen_template("$ScreenFx.fade_post_strength("{called}", {to}, {seconds}, {then_back_seconds})")
## Walks one entry's strength to a value over a time, and back again afterwards if a second time is
## given - which is the shape of a held breath: in, hold, out, all in one row.
func fade_post_strength(called: String = "vignette", to: float = 1.0, seconds: float = 0.5, then_back_seconds: float = 0.0) -> void:
	var at: int = _find(called)
	if at < 0:
		return
	if seconds <= 0.0 and then_back_seconds <= 0.0:
		set_post_strength(called, to)
		return
	var name_of_it: String = _stack[at].called
	var back_to: float = _stack[at].strength
	var drops: bool = false
	# Over a pulse, back is what was there before the pulse, not where its fall had got to.
	var running: StackWalk = _stack_walks.get(name_of_it, null)
	if running != null and then_back_seconds > 0.0:
		back_to = running.ends_at
		drops = running.drops
	_walk_strength(name_of_it, clampf(to, 0.0, 1.0), _slowed(seconds),
		back_to, _slowed(then_back_seconds) if then_back_seconds > 0.0 else 0.0, drops)

# @ace_action
# @ace_featured
# @ace_name("Pulse Post Effect")
# @ace_display_template("Pulse [b]{effect}[/b] at [b]{strength}[/b] for [b]{seconds}[/b] s")
# @ace_param(effect, options: vignette=Vignette|film grain=Film grain|scanlines=Scanlines|pixelate=Pixelate|colour grade=Colour grade|dither=Dither|fisheye=Fisheye|glitch=Glitch|letterbox=Letterbox|bloom=Bloom|saturate=Saturate|desaturate=Desaturate|ghosting=Ghosting|double vision=Double vision, default: vignette, desc: "Which effect to flash up and let fall.")
# @ace_param(strength, default: 0.6, desc: "How far up it goes, 0 to 1. Held under a ceiling while no flashing is on.")
# @ace_param(seconds, default: 0.35, desc: "How long it takes to fall back to where it was.")
# @ace_codegen_template("$ScreenFx.pulse_post_effect("{effect}", {strength}, {seconds})")
## THE ONE-SHOT: turns an effect all the way up and lets it fall back, in one row. If the stack does
## not hold that effect yet the pulse borrows one and takes it away again afterwards, so a hit, a
## boom or a win is one row and leaves nothing behind.
##
## A pulse with no time at all is a set that stays, because that is the only thing "pulse for zero
## seconds" can honestly mean.
func pulse_post_effect(effect: String = "vignette", strength: float = 0.6, seconds: float = 0.35) -> void:
	var word: String = effect.strip_edges().to_lower()
	if not _is_an_effect(word):
		push_warning("Pulse Post Effect: no effect is called \"%s\" - the words are %s." % [
			effect, ", ".join(effect_words())])
		return
	if seconds > 0.0:
		_pulse(word, strength, seconds)
		return
	if _find(word) < 0:
		add_post_effect(word, word, 0.0)
	set_post_strength(word, strength)

# @ace_hidden
## Pulses Ghosting or Double vision with dials of its own for this one time: `linger` and `echo_gap`, or `apart`.
func pulse_dizzy_effect(effect: String = "ghosting", strength: float = 0.6, seconds: float = 3.0, dials: Dictionary = {}, real_time: bool = false) -> void:
	var word: String = effect.strip_edges().to_lower()
	if DIZZY_EFFECTS.has(word):
		_pulse(word, strength, seconds, dials, real_time)

## One pulse. When it is over, or ended by its number, the entry has the strength and the dials it had before, and one that
## was only borrowed is gone. One started over another pulse or over a fade goes to where that one was going. A row that sets the
## strength ends it, and one that sets a dial keeps that dial.
func _pulse(word: String, strength: float, seconds: float, dials: Dictionary = {}, real_time: bool = false) -> void:
	var back_to: float = post_strength(word)
	var borrowed: bool = _find(word) < 0
	if borrowed:
		add_post_effect(word, word, 0.0)
	var running: StackWalk = _stack_walks.get(word, null)
	if running != null:
		back_to = running.ends_at
		borrowed = running.drops
		_stop_walk_on(word)
	var held: Dictionary = {}
	for dial: String in dials:
		held[dial] = post_dial(word, dial)
	_write_params(word, dials)
	_write_strength(word, strength)
	_walk_strength(word, clampf(strength, 0.0, 1.0), 0.0, back_to, _slowed(seconds), borrowed)
	var walk: StackWalk = _stack_walks.get(word, null)
	if walk == null:
		_put_dials_back(word, held)
		return
	_pulses_started += 1
	walk.pulse = _pulses_started
	walk.dials = held
	walk.tween.set_ignore_time_scale(real_time)

## The number of the pulse playing on an entry now, or 0.
func _pulse_on(word: String) -> int:
	var walk: StackWalk = _stack_walks.get(word, null)
	return 0 if walk == null else walk.pulse

## Ends the pulse playing on an entry at once.
func _end_pulse_on(word: String) -> void:
	var walk: StackWalk = _stack_walks[word]
	if walk.drops:
		remove_post_effect(word)
	else:
		set_post_strength(word, walk.ends_at)

## Gives an entry the values some of its dials had before a pulse. One it did not have goes back to what its shader starts with.
func _put_dials_back(called: String, dials: Dictionary) -> void:
	var at: int = _find(called)
	if at < 0 or dials.is_empty():
		return
	var rect: ColorRect = _stack[at].rect if is_instance_valid(_stack[at].rect) else null
	for dial: String in dials:
		if dials[dial] != null:
			_stack[at].params[dial] = dials[dial]
			continue
		_stack[at].params.erase(dial)
		if rect != null:
			(rect.material as ShaderMaterial).set_shader_parameter(dial, null)
	_apply(at)

# @ace_action
# @ace_name("Move Post Effect Before")
# @ace_display_template("Draw [b]{called}[/b] before [b]{before}[/b]")
# @ace_param(called, default: vignette, desc: "The entry to move.")
# @ace_param(before, default_word: "", desc: "The entry it should be drawn before. Empty moves it to the very end, so it has the last word.")
# @ace_codegen_template("$ScreenFx.move_post_effect_before("{called}", "{before}")")
## Moves one entry so it is drawn BEFORE another - which is what decides whose look wins. A grade
## under a vignette grades the game; a grade over one grades the vignette too. Ghosting is drawn last
## wherever it is moved to.
func move_post_effect_before(called: String = "vignette", before: String = "") -> void:
	var at: int = _find(called)
	if at < 0:
		return
	var moved: PostEntry = _stack[at]
	_stack.remove_at(at)
	var landing: int = _find(before)
	if landing < 0:
		_stack.append(moved)
	else:
		_stack.insert(landing, moved)
	_reorder()

# @ace_action
# @ace_name("Draw Post Effects Below")
# @ace_display_template("Draw post effects below [i]{other}[/i]")
# @ace_param(other, hint: node_path, default: $Hud, desc: "The CanvasLayer the effects should stay under - usually the one the interface is on.")
# @ace_codegen_template("$ScreenFx.draw_post_effects_below({other})")
## Draws the whole post stack UNDER this layer, so the interface on it stays sharp and unfiltered
## while the game behind it is graded, blurred or dimmed. This is the row a health-bar layer wants.
func draw_post_effects_below(other: CanvasLayer) -> void:
	if other == null:
		return
	layer = other.layer - 1

# @ace_action
# @ace_name("Draw Post Effects Above")
# @ace_display_template("Draw post effects above [i]{other}[/i]")
# @ace_param(other, hint: node_path, default: $Hud, desc: "The CanvasLayer the effects should cover - usually the one the interface is on.")
# @ace_codegen_template("$ScreenFx.draw_post_effects_above({other})")
## Draws the whole post stack OVER this layer, so the interface is graded and dimmed along with the
## game. That is what a cutscene letterbox or a full-screen colour change usually wants.
func draw_post_effects_above(other: CanvasLayer) -> void:
	if other == null:
		return
	layer = other.layer + 1

# @ace_action
# @ace_name("Keep Sharp")
# @ace_display_template("Keep [i]{box}[/i] sharp under ghosting: [b]{on}[/b]")
# @ace_param(box, hint: node_path, default: $Hud, desc: "The part of the interface to leave alone: a label, a bar or a panel. Up to 8 at once.")
# @ace_param(on, default: true, desc: "On keeps it sharp. Off lets it ghost with the game again.")
# @ace_codegen_template("$ScreenFx.keep_sharp({box}, {on})")
## Leaves one part of the interface out of Ghosting: no old picture is drawn inside its box, so a score or a health bar
## stays easy to read. The box is followed as it moves, and up to 8 that are showing can be kept sharp at once. Say it
## once, before or after Ghosting is added. Double vision still doubles it: put the interface over the effects with
## Draw Post Effects Below for that.
func keep_sharp(box: Control, on: bool = true) -> void:
	if box == null:
		return
	var id: int = box.get_instance_id()
	_sharp.erase(id)
	if on:
		_sharp.append(id)

# @ace_condition
# @ace_name("Post Effect Is On")
# @ace_display_template("[b]{called}[/b] is on")
# @ace_param(called, default: vignette, desc: "The name the entry was added under.")
# @ace_codegen_template("$ScreenFx.post_effect_is_on("{called}")")
## True while that entry is on the stack, enabled and actually drawing something.
func post_effect_is_on(called: String = "vignette") -> bool:
	var at: int = _find(called)
	if at < 0:
		return false
	return _stack[at].enabled and _dialled(_stack[at]) > 0.001

# @ace_expression
# @ace_name("Post Strength")
# @ace_param(called, default: vignette, desc: "The name the entry was added under.")
# @ace_codegen_template("$ScreenFx.post_strength("{called}")")
## How far one entry has been ASKED to go, 0 to 1 - the strength the rows set, before the
## effect-strength setting and the no-flashing ceiling are applied on the way to the shader. That is
## the number a sheet's own arithmetic means: Set Post Strength to Post Strength + 0.1 walks up in
## tenths whatever a player's accessibility dials are doing, where reading the dialled value back
## would fold those dials in again on every round trip and the effect would sink towards nothing.
## Post Effect Is On is the row that asks whether it is actually drawing. 0 for one that is not there.
func post_strength(called: String = "vignette") -> float:
	var at: int = _find(called)
	if at < 0:
		return 0.0
	return _stack[at].strength

# @ace_expression
# @ace_name("Post Effect Count")
# @ace_codegen_template("$ScreenFx.post_effect_count()")
## How many effects the stack is drawing right now - the number a reader wants when the frame rate
## has gone, because every one of them is work for the whole screen.
func post_effect_count() -> int:
	var drawing: int = 0
	for entry: PostEntry in _stack:
		if entry.enabled and _dialled(entry) > 0.001:
			drawing += 1
	return drawing

# @ace_action
# @ace_name("See As")
# @ace_display_template("See as [b]{vision}[/b]")
# @ace_param(vision, options: normal=Normal|protanopia=Protanopia|deuteranopia=Deuteranopia|tritanopia=Tritanopia, default: deuteranopia, desc: "Which kind of vision to simulate. Normal turns the simulation off.")
# @ace_codegen_template("$ScreenFx.see_as("{vision}")")
## SHOWS YOU what a player with one of the three common kinds of colour blindness sees. This is the
## designer's row: turn it on, walk the level, and the health bar that vanishes into the background
## is the bug you came to find. Normal takes it off again.
func see_as(vision: String = "deuteranopia") -> void:
	_wear_vision(SEE_AS_EFFECT, vision, "See As")

# @ace_action
# @ace_name("Correct Colours For")
# @ace_display_template("Correct colours for [b]{vision}[/b]")
# @ace_param(vision, options: normal=Normal|protanopia=Protanopia|deuteranopia=Deuteranopia|tritanopia=Tritanopia, default: deuteranopia, desc: "Which kind of vision to correct for. Normal turns the correction off.")
# @ace_codegen_template("$ScreenFx.correct_colours_for("{vision}")")
## CORRECTS the screen so a player with one of the three common kinds of colour blindness can tell
## apart the colours that would otherwise land on top of each other. This is the player's row, and it
## belongs behind a settings choice rather than on by default. Normal takes it off again.
func correct_colours_for(vision: String = "deuteranopia") -> void:
	_wear_vision(CORRECT_EFFECT, vision, "Correct Colours For")

# @ace_action
# @ace_name("Save Look")
# @ace_display_template("Save the look as [b]{path}[/b]")
# @ace_param(path, hint: file_path, default: res://looks/my_look.tres, desc: "Where to write it. res:// is your project, so the look is a file you can edit and share; user:// is the player's own folder, for a look a running game saves.")
# @ace_param(called, default: My look, desc: "The name the look answers to, which is what Look Is and Current Look compare.")
# @ace_codegen_template("$ScreenFx.save_look("{path}", "{called}")")
## Writes the LIVE stack out as a look file: every entry, in order, with its strength and its own
## dials. That is how a look is authored - build it with rows until the screen is right, save it
## once, and every later row picks it by file. An effect that is fading is saved at the strength it
## is going to, and a pulse is left out.
func save_look(path: String = "res://looks/my_look.tres", called: String = "My look") -> void:
	if not ResourceLoader.exists(LOOK_SCRIPT):
		push_warning("Save Look needs the Screen Look Resource pack, which is not installed.")
		return
	var made: Resource = (load(LOOK_SCRIPT) as GDScript).new()
	made.set("look_name", called)
	made.set("rows", _look_rows())
	var folder: String = path.get_base_dir()
	if not folder.is_empty() and not DirAccess.dir_exists_absolute(folder):
		DirAccess.make_dir_recursive_absolute(folder)
	if ResourceSaver.save(made, path) != OK:
		push_warning("Save Look could not write %s." % path)

# @ace_action
# @ace_featured
# @ace_name("Use Look")
# @ace_display_template("Use the look [b]{look}[/b]")
# @ace_param(look, hint: resource_path, default: preload("res://eventsheet_addons/screen_fx/clean.tres"), desc: "A look file. Build one with rows and Save Look, or make one in the Inspector from the Screen Look Resource class. Clean is the empty one the pack ships.")
# @ace_codegen_template("$ScreenFx.use_look({look})")
## Wears a look at once: the stack becomes exactly what the look says, in the look's own order.
func use_look(look: Resource) -> void:
	clear_look()
	if look == null:
		return
	for row: Variant in _rows_of(look):
		var entry: Dictionary = row as Dictionary
		if entry == null:
			continue
		var word: String = str(entry.get("effect", "")).strip_edges().to_lower()
		if not _is_an_effect(word):
			continue
		var name_of_it: String = str(entry.get("called", word)).strip_edges().to_lower()
		add_post_effect(word, name_of_it, float(entry.get("strength", 0.0)))
		_write_params(name_of_it, entry.get("params", {}) as Dictionary)
	_look_name = str(look.get("look_name"))

# @ace_action
# @ace_name("Blend To Look")
# @ace_display_template("Blend to the look [b]{look}[/b] over [b]{seconds}[/b] s")
# @ace_param(look, hint: resource_path, default: preload("res://eventsheet_addons/screen_fx/clean.tres"), desc: "The look to arrive at. Clean is the empty one the pack ships, which is how a row crosses back to the plain screen.")
# @ace_param(seconds, default: 1.0, desc: "How long the crossing takes.")
# @ace_codegen_template("await $ScreenFx.blend_to_look({look}, {seconds})")
## Walks from the look on the screen to another one over a time: the effects both looks hold fade
## from one strength to the other, the ones only the old look had fade out and go, and the ones only
## the new look has fade in from nothing. Nothing cuts.
func blend_to_look(look: Resource, seconds: float = 1.0) -> void:
	if look == null:
		clear_look()
		return
	var span: float = _slowed(maxf(seconds, 0.0))
	var wanted: Dictionary = {}
	for row: Variant in _rows_of(look):
		var entry: Dictionary = row as Dictionary
		if entry == null:
			continue
		var word: String = str(entry.get("effect", "")).strip_edges().to_lower()
		if not _is_an_effect(word):
			continue
		var name_of_it: String = str(entry.get("called", word)).strip_edges().to_lower()
		wanted[name_of_it] = entry
		if _find(name_of_it) < 0:
			add_post_effect(word, name_of_it, 0.0)
		_write_params(name_of_it, entry.get("params", {}) as Dictionary)
	var leaving: PackedStringArray = PackedStringArray()
	for entry: PostEntry in _stack:
		var name_of_it: String = entry.called
		if wanted.has(name_of_it):
			var arriving: Dictionary = wanted[name_of_it]
			_walk_strength(name_of_it, clampf(float(arriving.get("strength", 0.0)), 0.0, 1.0), span,
				0.0, 0.0, false)
		else:
			leaving.append(name_of_it)
	for name_of_it: String in leaving:
		_walk_strength(name_of_it, 0.0, span, 0.0, 0.0, true)
	_look_name = str(look.get("look_name"))
	if span > 0.0 and is_inside_tree():
		await get_tree().create_timer(span).timeout

# @ace_action
# @ace_name("Clear Look")
# @ace_codegen_template("$ScreenFx.clear_look()")
## Takes every effect off the stack at once and puts the screen back the way the game drew it. The
## empty stack IS the Clean look, which is why the starter look file the pack ships holds no rows.
func clear_look() -> void:
	for entry: PostEntry in _stack.duplicate():
		remove_post_effect(entry.called)
	_look_name = ""

# @ace_condition
# @ace_name("Look Is")
# @ace_display_template("The look is [b]{look}[/b]")
# @ace_param(look, hint: resource_path, default: preload("res://eventsheet_addons/screen_fx/clean.tres"), desc: "The look to compare against what is on the screen.")
# @ace_codegen_template("$ScreenFx.look_is({look})")
## True while that look is the one on the screen - compared by the look's own name, so a look
## reloaded from disk is still the same look.
func look_is(look: Resource) -> bool:
	if look == null:
		return _look_name.is_empty()
	return _look_name == str(look.get("look_name"))

# @ace_expression
# @ace_name("Current Look")
# @ace_codegen_template("$ScreenFx.current_look()")
## The name of the look on the screen, or "" when the stack was built row by row rather than worn
## from a file.
func current_look() -> String:
	return _look_name

# @ace_expression
# @ace_name("Post Effect Words")
# @ace_codegen_template("$ScreenFx.effect_words()")
## Every effect word the stack knows, in the order the picker offers them - what a warning prints,
## and what a settings screen can list without keeping a second copy of the list.
func effect_words() -> PackedStringArray:
	var words: PackedStringArray = POST_EFFECTS.duplicate()
	words.append(SEE_AS_EFFECT)
	words.append(CORRECT_EFFECT)
	return words

## Whether this word is one of the effects the pack ships - the fourteen, plus the two the
## colour-vision rows wear.
func _is_an_effect(word: String) -> bool:
	return POST_EFFECTS.has(word) or word == SEE_AS_EFFECT or word == CORRECT_EFFECT

## Where an entry sits in the stack, or -1. Names are compared trimmed and lower-cased, so a row that
## says "Vignette" and one that says "vignette" mean the same entry.
func _find(called: String) -> int:
	var wanted: String = called.strip_edges().to_lower()
	if wanted.is_empty():
		return -1
	for at: int in _stack.size():
		if _stack[at].called == wanted:
			return at
	return -1

## What a row's requested strength really becomes: scaled by the effect-strength dial the whole
## project shares, then held under the ceiling while no flashing is on. ONE function, so no row can
## be the one that forgot.
func _allowed(strength: float) -> float:
	var dial: float = clampf(float(Engine.get_meta(EFFECT_STRENGTH_META, 1.0)), 0.0, 1.0)
	var wanted: float = clampf(strength, 0.0, 1.0) * dial
	if bool(Engine.get_meta(NO_FLASHING_META, false)):
		wanted = minf(wanted, FLASH_CEILING)
	return wanted

## And what a row's requested TIME really becomes: never quicker than the floor while no flashing is
## on, because a small amplitude arriving ten times a second is still a strobe.
func _slowed(seconds: float) -> float:
	if bool(Engine.get_meta(NO_FLASHING_META, false)):
		return maxf(seconds, FLASH_FLOOR_SECONDS)
	return maxf(seconds, 0.0)

## What ONE ENTRY puts on the screen: the strength its row asked for, through the dials - except for
## the two colour-vision entries, which are exempt. This is the only place a request becomes a screen
## value, which is what stops a walk over requests from being scaled a second time per step.
func _dialled(entry: PostEntry) -> float:
	var asked: float = clampf(entry.strength, 0.0, 1.0)
	if UNDIALLED_EFFECTS.has(entry.effect):
		return asked
	return _allowed(asked)

## Remembers what one entry's row ASKED for and pushes it at the screen. The dials have their say in
## _apply, once, on the way to the shader.
func _write_strength(called: String, strength: float) -> void:
	var at: int = _find(called)
	if at < 0:
		return
	_stack[at].strength = clampf(strength, 0.0, 1.0)
	_apply(at)

## Writes an entry's own dials - the vignette's colour, the grade's table, the letterbox's depth -
## and pushes them at the screen. A dial the shader does not declare is kept anyway: a look saved by
## a newer version of the pack should not lose what this one cannot draw. A dial set during a pulse is no longer the
## pulse's to put back.
func _write_params(called: String, dials: Dictionary) -> void:
	var at: int = _find(called)
	if at < 0 or dials.is_empty():
		return
	var held: Dictionary = _stack[at].params
	var walk: StackWalk = _stack_walks.get(_stack[at].called, null)
	for dial: Variant in dials:
		held[str(dial)] = dials[dial]
		if walk != null:
			walk.dials.erase(str(dial))
	_apply(at)

## Turns one entry on or off without forgetting how far up it was.
func _set_enabled(called: String, on: bool) -> void:
	var at: int = _find(called)
	if at < 0:
		return
	_stack[at].enabled = on
	_apply(at)

## One of the two colour-vision entries, wearing a kind of vision - or gone, when the kind is normal.
## Both are UNDIALLED_EFFECTS, so the correction lands whole: a player who has turned the effect
## strength down, or asked for no flashing, still gets the colours told apart.
func _wear_vision(effect: String, vision: String, row_name: String) -> void:
	var kind: String = vision.strip_edges().to_lower()
	var which: int = VISION_KINDS.find(kind)
	if which < 0:
		push_warning("%s: no vision is called \"%s\" - the words are %s." % [
			row_name, vision, ", ".join(VISION_KINDS)])
		return
	if which == 0:
		remove_post_effect(effect)
		return
	if _find(effect) < 0:
		add_post_effect(effect, effect, 1.0)
	_write_params(effect, {VISION_DIAL: which})
	set_post_strength(effect, 1.0)

## A look's rows, whatever it was made of - the pack's own resource class, or anything else carrying
## a `rows` array of the same shape. Read through `get` so this pack never has to name that class.
func _rows_of(look: Resource) -> Array:
	if look == null:
		return []
	var rows: Variant = look.get("rows")
	if rows is Array:
		return rows as Array
	return []

## Draws with a shader for one frame. The first frame with a new shader is a long one: a tenth of a second in a
## browser, or the first time a game runs on a PC. This way it is a frame of the loading scene, and not the one in which
## the effect starts. The rectangle is far smaller than a pixel and covers the middle of none, so nothing of it is seen.
func _draw_once(shader: Shader) -> void:
	var worn: ShaderMaterial = ShaderMaterial.new()
	worn.shader = shader
	var dot: ColorRect = ColorRect.new()
	dot.size = Vector2(0.001, 0.001)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.material = worn
	add_child(dot, false, Node.INTERNAL_MODE_FRONT)
	RenderingServer.frame_post_draw.connect(dot.queue_free, CONNECT_ONE_SHOT)

## Pushes one entry at the screen: the rectangle it is drawn on, the shader it wears, its strength
## and its own dials - and then the switch, because an entry at rest should not be drawn at all.
func _apply(at: int) -> void:
	if at < 0 or at >= _stack.size():
		return
	var entry: PostEntry = _stack[at]
	var rect: ColorRect = entry.rect if is_instance_valid(entry.rect) else null
	if rect == null or not is_instance_valid(rect):
		rect = ColorRect.new()
		rect.name = "Post" + entry.called.capitalize().replace(" ", "")
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.material = ShaderMaterial.new()
		if not is_instance_valid(entry.copy):
			entry.copy = BackBufferCopy.new()
			entry.copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
			add_child(entry.copy)
		rect.visible = false
		entry.copy.visible = false
		entry.drawn = false
		add_child(rect)
		entry.rect = rect
		_reorder()
	var worn: ShaderMaterial = rect.material as ShaderMaterial
	if worn == null:
		return
	var is_new: bool = not _shaders.has(entry.effect)
	var shader: Shader = _shader_for(entry.effect)
	if worn.shader != shader:
		worn.shader = shader
		_regroup_due = true
	var showing: float = _dialled(entry)
	if not entry.enabled:
		showing = 0.0
	worn.set_shader_parameter(STRENGTH_DIAL, showing)
	var dials: Dictionary = entry.params
	for dial: Variant in dials:
		worn.set_shader_parameter(str(dial), dials[dial])
	_show_entry(entry, shader != null and showing > 0.001)
	if is_new and showing <= 0.001:
		_draw_once(shader)
	if DIZZY_EFFECTS.has(entry.effect):
		_wake_ghost()

## Draws an entry or not.
func _show_entry(entry: PostEntry, on: bool) -> void:
	if entry.drawn != on or _regroup_due:
		entry.drawn = on
		_group()
	elif not entry.shared:
		entry.rect.visible = on

## Says how every effect that is on reaches the screen: blended over it, in a shared pass with its neighbours, or on its
## own rectangle over a copy of its own. Read from the order the nodes are really in, so something of the project's own
## placed between two effects is still drawn between them.
func _group() -> void:
	var moved: bool = _regroup_due
	_regroup_due = false
	_see_through = is_inside_tree() and get_viewport().transparent_bg
	var entry_of: Dictionary = {}
	var copies: Array = _stack.map(func(entry: PostEntry) -> BackBufferCopy: return entry.copy if is_instance_valid(entry.copy) else null)
	for entry: PostEntry in _stack:
		if is_instance_valid(entry.rect):
			entry_of[entry.rect] = entry
			entry.shared = false
			entry.plain = entry.drawn and not _shared_dials(entry).is_empty()
	_passes = _passes.filter(func(made: SharedPass) -> bool: return is_instance_valid(made.rect) and not made.rect.is_queued_for_deletion())
	var pass_rects: Array = _passes.map(func(made: SharedPass) -> ColorRect: return made.rect)
	var runs: Array[Array] = [[]]
	for child: Node in get_children():
		var entry: PostEntry = entry_of.get(child, null)
		if entry != null and entry.drawn:
			var run: Array = runs[-1]
			var second_table: bool = entry.effect == "colour grade" and run.any(func(other: PostEntry) -> bool: return other.effect == "colour grade")
			if not entry.plain or second_table or run.size() == SHARED_MOST:
				runs.append([])
			if entry.plain:
				runs[-1].append(entry)
		elif entry == null and not copies.has(child) and not pass_rects.has(child) and not child is GhostMemory and not child.is_queued_for_deletion():
			# Any node, not only one that draws: a plain Node may hold something that does.
			runs.append([])
	var used: int = 0
	for run: Array in runs:
		# A covering effect costs less blended than anything else, so it only joins when it stands between two others.
		# A see-through viewport is the exception: these effects have always made it solid, and blending cannot.
		while not _see_through and not run.is_empty() and COVERING_EFFECTS.has(run[0].effect):
			run.pop_front()
		while not _see_through and not run.is_empty() and COVERING_EFFECTS.has(run[-1].effect):
			run.pop_back()
		var alone: bool = run.size() == 1 and not COVERING_EFFECTS.has(run[0].effect)
		if run.is_empty() or alone or _shader_for("shared") == null:
			continue
		if used == _passes.size():
			_passes.append(_new_pass())
		_place_pass(_passes[used], run)
		used += 1
	for spare: SharedPass in _passes.slice(used):
		spare.entries.clear()
		spare.rect.visible = false
	var watch: bool = used > 0
	for entry: PostEntry in entry_of.values():
		var blended: bool = entry.plain and not entry.shared and COVERING_EFFECTS.has(entry.effect)
		watch = watch or blended
		entry.rect.visible = entry.drawn and not entry.shared
		if is_instance_valid(entry.copy):
			entry.copy.visible = entry.rect.visible and not blended
	for shared: SharedPass in _passes.slice(0, used):
		if is_instance_valid(shared.entries[0].copy):
			shared.entries[0].copy.visible = true
	# Placing a pass has set it again.
	if is_inside_tree() and (moved or _regroup_due):
		_draw_in_order(self, 0)
	_regroup_due = false
	if watch != RenderingServer.frame_pre_draw.is_connected(_keep_passes):
		if watch:
			RenderingServer.frame_pre_draw.connect(_keep_passes)
		else:
			RenderingServer.frame_pre_draw.disconnect(_keep_passes)

## Tells the renderer the order of everything on this layer now. Godot does it by itself, but after a change made by a
## Tween only in the next frame, and until then a rectangle that was moved would be drawn at its old place. Counts the way
## Godot does: every CanvasItem that has none over it, also one under a plain Node, and every one with Top Level on.
## Answers the next free number.
func _draw_in_order(under: Node, next: int) -> int:
	for child: Node in under.get_children(true):
		if child is CanvasLayer or child is Viewport:
			continue
		var item: CanvasItem = child as CanvasItem
		if item != null and (item.top_level or not under is CanvasItem):
			RenderingServer.canvas_item_set_draw_index(item.get_canvas_item(), next)
			next += 1
		next = _draw_in_order(child, next)
	return next

## Gives a shared pass the effects it draws, and puts it just after the last of them.
func _place_pass(shared: SharedPass, run: Array) -> void:
	shared.entries.assign(run)
	for entry: PostEntry in run:
		entry.shared = true
	var after: int = (run[-1] as PostEntry).rect.get_index()
	var now: int = shared.rect.get_index()
	if now != after + 1:
		move_child(shared.rect, after if now < after else after + 1)
	shared.rect.visible = true
	_fill_pass(shared)

## Remembers that the nodes under this layer have changed places.
func _note_order() -> void:
	_regroup_due = true

## Runs just before a frame is drawn, while an effect is blended or shared. A dial set straight on the material of an
## effect reaches the shared pass here. The stack is grouped again for the next frame when something it was grouped by has
## changed: the order of the nodes, a material or a shader of the project's own, or a viewport that has become see-through.
func _keep_passes() -> void:
	if not visible:
		return
	var see_through: bool = is_inside_tree() and get_viewport().transparent_bg
	var changed: bool = _regroup_due or see_through != _see_through
	for entry: PostEntry in _stack:
		if entry.plain and entry.drawn and (not is_instance_valid(entry.rect) or _shared_dials(entry).is_empty()):
			entry.plain = false
			changed = true
	for shared: SharedPass in _passes:
		changed = changed or not is_instance_valid(shared.rect)
	if changed:
		# Not now: a rectangle shown from here has nothing drawn on it until the next frame.
		_regroup_due = true
		_group.call_deferred()
	for shared: SharedPass in _passes:
		# One that has lost an effect keeps the dials it had for this frame.
		if is_instance_valid(shared.rect) and not shared.entries.is_empty() and shared.entries.all(func(entry: PostEntry) -> bool: return entry.plain):
			_fill_pass(shared)

## Hands the shader of a shared pass the dials its effects have now.
func _fill_pass(shared: SharedPass) -> void:
	var kinds: PackedInt32Array = PackedInt32Array()
	var numbers: PackedVector4Array = PackedVector4Array()
	var colours: PackedColorArray = PackedColorArray()
	var table: Texture2D = null
	for entry: PostEntry in shared.entries:
		var colour: Color = Color.WHITE
		var held: PackedFloat32Array = PackedFloat32Array()
		for value: Variant in _shared_dials(entry):
			if value is Color:
				colour = value
			elif value is Vector2:
				held.append_array([value.x, value.y])
			else:
				held.append(float(value))
		held.resize(8)
		kinds.append(SHARED_DIALS.keys().find(entry.effect))
		numbers.append(Vector4(held[0], held[1], held[2], held[3]))
		numbers.append(Vector4(held[4], held[5], held[6], held[7]))
		colours.append(colour)
		if entry.effect == "colour grade":
			table = (entry.rect.material as ShaderMaterial).get_shader_parameter(TABLE_DIAL) as Texture2D
	# Effects drawn one by one are rounded to what the screen can hold after each, and some of them show it: a dither
	# falls the other way on a pixel that sits on the edge. The pass rounds the same way: not at all in HDR 2D, to 10 bits
	# where the Compatibility renderer keeps 10, and to 8 bits everywhere else.
	var view: Viewport = get_viewport() if is_inside_tree() else null
	var levels: float = 255.0
	if view != null and view.use_hdr_2d:
		levels = 0.0
	elif not _see_through and RenderingServer.get_current_rendering_method() == "gl_compatibility":
		levels = 1023.0
	var given: Array = [kinds, numbers, colours, table, levels]
	if given == shared.given:
		return
	shared.given = given
	var worn: ShaderMaterial = shared.rect.material as ShaderMaterial
	worn.set_shader_parameter("effect_count", kinds.size())
	worn.set_shader_parameter("effect_kinds", _filled(kinds, SHARED_MOST))
	worn.set_shader_parameter("effect_dials", _filled(numbers, SHARED_MOST * 2))
	worn.set_shader_parameter("effect_colours", _filled(colours, SHARED_MOST))
	worn.set_shader_parameter(TABLE_DIAL, table)
	worn.set_shader_parameter("levels_kept", levels)

## A packed array made as long as the shader's own.
func _filled(values: Variant, count: int) -> Variant:
	var full: Variant = values.duplicate()
	full.resize(count)
	return full

## The strength of an entry and its dials, in the order the shared shader takes them, read from the material its rectangle
## wears. Empty when a shared pass cannot stand in for that rectangle: another effect, a shader or a material of the
## project's own, a dial that holds something else than it should, or a rectangle that was moved, resized or tinted.
func _shared_dials(entry: PostEntry) -> Array:
	var rect: ColorRect = entry.rect
	var worn: ShaderMaterial = rect.material as ShaderMaterial
	if worn == null or not _is_as_shipped(entry.effect, worn.shader):
		return []
	if rect.position != Vector2.ZERO or rect.scale != Vector2.ONE or rect.rotation != 0.0 \
			or rect.modulate != Color.WHITE or rect.self_modulate != Color.WHITE:
		return []
	# Outside the tree there is no screen to be the size of.
	if rect.is_inside_tree() and rect.size.distance_to(rect.get_parent_area_size()) > 1.0:
		return []
	var held: Variant = worn.get_shader_parameter(STRENGTH_DIAL)
	var values: Array = [0.0 if held == null else held]
	var rests: Dictionary = SHARED_DIALS[entry.effect]
	for dial: String in rests:
		held = worn.get_shader_parameter(dial)
		var is_number: bool = held is float or held is int or held is bool
		if held == null:
			held = rests[dial]
		elif typeof(held) != typeof(rests[dial]) and not (is_number and not (rests[dial] is Color or rests[dial] is Vector2)):
			return []
		values.append(held)
	return values

## Whether a shader is the file the pack ships for an effect a shared pass knows, unchanged.
func _is_as_shipped(effect: String, shader: Shader) -> bool:
	if shader == null or not SHARED_DIALS.has(effect) or shader != _shaders.get(effect, null):
		return false
	if not _as_shipped.has(effect):
		_as_shipped[effect] = shader.code.replace("\r", "").hash() == SHIPPED_CODE[effect]
	return _as_shipped[effect]

## Puts the rectangles back in stack order. Each one is moved to the end in turn, so the stack's own
## order becomes the tail of this layer's children, each with its copy of the screen just before it - and the
## pack's Screen rectangle, which the six older verbs draw on, keeps its place underneath them all. Ghosting comes
## after every other one.
func _reorder() -> void:
	var drawn: Array[PostEntry] = _stack.filter(func(entry: PostEntry) -> bool: return entry.effect != GHOSTING)
	drawn.append_array(_stack.filter(func(entry: PostEntry) -> bool: return entry.effect == GHOSTING))
	for entry: PostEntry in drawn:
		var rect: ColorRect = entry.rect if is_instance_valid(entry.rect) else null
		if rect != null and is_instance_valid(rect) and rect.get_parent() == self:
			if is_instance_valid(entry.copy) and entry.copy.get_parent() == self:
				move_child(entry.copy, get_child_count() - 1)
			move_child(rect, get_child_count() - 1)
	_group()

## Starts the node that asks for a frame of the dizzy effects and keeps the ghost's picture, making it the first time.
func _wake_ghost() -> void:
	if not is_instance_valid(_ghost):
		_ghost = GhostMemory.new()
		_ghost.each_frame = _ghost_frame
		_ghost.sharp_boxes = _boxes_to_leave
		add_child(_ghost)
	_ghost.set_process(true)

## One frame of the ghost, or its end. The strength of both dizzy effects is read here every frame while they are on, so
## an options menu that turns the effect-strength setting to 0 ends them at once, also in a pause, and one that turns it
## up again brings them back.
func _ghost_frame(delta: float) -> void:
	var showing: PostEntry = null
	var waiting: bool = false
	for entry: PostEntry in _stack:
		if not DIZZY_EFFECTS.has(entry.effect) or not is_instance_valid(entry.rect):
			continue
		var strength: float = _dialled(entry) if entry.enabled else 0.0
		(entry.rect.material as ShaderMaterial).set_shader_parameter(STRENGTH_DIAL, strength)
		# There is one memory, so a second ghosting entry waits until the first is gone.
		var is_ghost: bool = entry.effect == GHOSTING
		_show_entry(entry, strength > 0.001 and not (is_ghost and showing != null))
		if is_ghost and entry.drawn:
			showing = entry
		waiting = waiting or (entry.enabled and entry.strength > 0.001)
	if showing == null:
		_ghost.rest()
		_ghost.set_process(waiting)
		return
	var view: Viewport = get_viewport()
	# Asking the viewport's own texture for its size is wrong while the window is stretched as canvas items.
	var pixels: Vector2i = Vector2i((view.get_visible_rect().size * _picture_scale(view)).round())
	_ghost.follow(showing.rect.material as ShaderMaterial, pixels,
		clampf(float(showing.params.get("echo_gap", ECHO_GAP)), 0.05, 0.2), delta)

## How many pixels of the picture one unit of the screen is drawn on. A viewport stretched as a whole is drawn before it
## is stretched, so only the stretch the viewport itself draws at counts.
func _picture_scale(view: Viewport) -> Vector2:
	if view.has_method("get_stretch_transform"):
		return (view.call("get_stretch_transform") as Transform2D).get_scale()
	return view.get_final_transform().get_scale()

## Ends the walk on one entry, if there is one, leaving its strength wherever it had got to. The dials a pulse brought go
## with it.
func _stop_walk_on(called: String) -> void:
	var walk: StackWalk = _stack_walks.get(called, null)
	if walk == null:
		return
	walk.tween.kill()
	_stack_walks.erase(called)
	_put_dials_back(called, walk.dials)

## Remembers a walk that has started on one entry and how it leaves it: at a strength, or gone.
func _keep_walk(called: String, tween: Tween, ends_at: float, drops: bool) -> void:
	var walk: StackWalk = StackWalk.new()
	walk.tween = tween
	walk.ends_at = ends_at
	walk.drops = drops
	_stack_walks[called] = walk
	tween.finished.connect(remove_post_effect.bind(called) if drops else _stop_walk_on.bind(called))

## Walks one entry's strength - there, and optionally back - and takes it off the stack afterwards
## when it was only borrowed for a moment.
##
## WITH NO TREE TO RUN A TWEEN IN (a headless run, a layer built but not added yet) the walk lands on
## its final value at once, which is the same answer a moment later.
func _walk_strength(called: String, to_value: float, seconds: float, back_to: float, back_seconds: float, drop_after: bool) -> void:
	var at: int = _find(called)
	if at < 0:
		return
	_stop_walk_on(called)
	var ends_at: float = back_to if back_seconds > 0.0 else to_value
	if not is_inside_tree() or (seconds <= 0.0 and back_seconds <= 0.0):
		_write_strength(called, ends_at)
		if drop_after:
			remove_post_effect(called)
		return
	var walk: Tween = create_tween()
	if seconds > 0.0:
		walk.tween_method(func(value: float) -> void: _write_strength(called, value),
			_stack[at].strength, to_value, seconds)
	if back_seconds > 0.0:
		walk.tween_method(func(value: float) -> void: _write_strength(called, value),
			to_value, back_to, back_seconds)
	_keep_walk(called, walk, ends_at, drop_after)

# @ace_action
# @ace_featured
# @ace_name("Grayscale")
# @ace_display_template("Grayscale the screen to [b]{amount}[/b] for [b]{seconds}[/b] s")
# @ace_param(amount, default: 1.0, desc: "How grey, 0 to 1. 1 is black and white; 0 puts the colour back. Grey, gray, black and white, monochrome, desaturate.")
# @ace_param(seconds, default: 1.0, desc: "How long the whole effect lasts: the drain in, the stay and the colour coming back.")
# @ace_param(fade_in, default: 0.2, desc: "Seconds the colour takes to drain out.")
# @ace_param(fade_out, default: 0.4, desc: "Seconds the colour takes to come back.")
# @ace_param(stay, default: false, desc: "On: the screen stays grey until Clear Grayscale (a death moment, a flashback). Seconds and Fade out are then ignored.")
# @ace_codegen_template("$ScreenFx.grayscale({amount}, {seconds}, {fade_in}, {fade_out}, {stay})")
## Puts the colour out of the whole screen: it drains over `fade_in` seconds, stays grey, and comes back over `fade_out`
## seconds so that all of it lasts `seconds`. `amount` is how grey, 0 to 1. With `stay` on the screen stays grey until
## Clear Grayscale, a Grayscale of amount 0, or a Juice Player's Stop puts the colour back. It is the Desaturate effect of
## the post stack, so the effect-strength dial scales it and while no flashing is on it is held under the ceiling and its
## times over the floor. Use the Grayscale behaviour to grey ONE object instead of the screen.
func grayscale(amount: float = 1.0, seconds: float = 1.0, fade_in: float = 0.2, fade_out: float = 0.4, stay: bool = false) -> void:
	if amount <= 0.0:
		clear_grayscale(fade_in)
		return
	_grayscale_entry(Vector2(0.5, 0.5), -1.0, 0.2, false)
	_stop_walk_on(GRAYSCALE_ENTRY)
	var drain: float = _slowed(fade_in)
	var back: float = _slowed(fade_out)
	var hold: float = maxf(_slowed(seconds) - drain - back, 0.0)
	var wanted: float = clampf(amount, 0.0, 1.0)
	if not is_inside_tree():
		_write_strength(GRAYSCALE_ENTRY, wanted)
		if not stay:
			remove_post_effect(GRAYSCALE_ENTRY)
		return
	var walk: Tween = create_tween()
	walk.tween_method(func(value: float) -> void: _write_strength(GRAYSCALE_ENTRY, value), 0.0, wanted, maxf(drain, 0.001))
	if not stay:
		walk.tween_interval(hold)
		walk.tween_method(func(value: float) -> void: _write_strength(GRAYSCALE_ENTRY, value), wanted, 0.0, maxf(back, 0.001))
	_keep_walk(GRAYSCALE_ENTRY, walk, wanted if stay else 0.0, not stay)

# @ace_action
# @ace_name("Grayscale From Point")
# @ace_display_template("Grayscale spreading from [b]{point}[/b] to [b]{reach}[/b] px in [b]{seconds}[/b] s")
# @ace_param(point, default: Vector2(0, 0), desc: "Where the circle starts: a place in the world, the way Shockwave takes one.")
# @ace_param(reach, default: 800.0, desc: "How far the circle grows, in screen pixels from its middle. A circle about the screen's width covers the screen. Grey, gray, black and white, radial, expanding.")
# @ace_param(seconds, default: 1.0, desc: "How long the circle takes to grow.")
# @ace_param(amount, default: 1.0, desc: "How grey it goes inside the circle, 0 to 1.")
# @ace_param(softness, default: 0.2, desc: "How soft the edge is, 0 sharp to 1 fading across the whole radius.")
# @ace_param(colour_inside, default: false, desc: "On: colour inside the circle and grey outside it.")
# @ace_param(fade_out, default: 0.4, desc: "Seconds the grey takes to fade away once the circle has grown.")
# @ace_param(stay, default: false, desc: "On: the grey stays until Clear Grayscale.")
# @ace_param(in_screen, default: false, desc: "On: the point is a place on the screen, 0 to 1 across and down, instead of a place in the world.")
# @ace_codegen_template("$ScreenFx.grayscale_from({point}, {reach}, {seconds}, {amount}, {softness}, {colour_inside}, {fade_out}, {stay}, {in_screen})")
## Puts the colour out of the screen in a circle that grows from a point: grey inside the circle and colour outside, the
## circle widening from nothing to `reach` pixels over `seconds`. `point` is a place in the world (a screen place, 0 to 1
## across and down, when `in_screen` is on). `softness` is how soft the edge is, 0 to 1 of the radius. `colour_inside` turns
## it round: colour inside the circle and grey outside, so a bright patch opens in a grey world. When the circle has grown
## the grey fades out over `fade_out` seconds, unless `stay` is on, which holds it until Clear Grayscale. The same ceiling,
## floor and effect-strength dial as Grayscale apply.
func grayscale_from(point: Vector2 = Vector2.ZERO, reach: float = 800.0, seconds: float = 1.0, amount: float = 1.0, softness: float = 0.2, colour_inside: bool = false, fade_out: float = 0.4, stay: bool = false, in_screen: bool = false) -> void:
	if amount <= 0.0:
		clear_grayscale(fade_out)
		return
	var centre: Vector2 = point if in_screen else _screen_point(point)
	_grayscale_entry(centre, 0.0, softness, colour_inside)
	_stop_walk_on(GRAYSCALE_ENTRY)
	_write_strength(GRAYSCALE_ENTRY, clampf(amount, 0.0, 1.0))
	var grow: float = _slowed(seconds)
	var back: float = _slowed(fade_out)
	if not is_inside_tree():
		_write_params(GRAYSCALE_ENTRY, {"reach": maxf(reach, 0.0)})
		if not stay:
			remove_post_effect(GRAYSCALE_ENTRY)
		return
	var walk: Tween = create_tween()
	walk.tween_method(func(value: float) -> void: _write_params(GRAYSCALE_ENTRY, {"reach": value}), 0.0, maxf(reach, 0.0), maxf(grow, 0.001))
	if not stay:
		walk.tween_method(func(value: float) -> void: _write_strength(GRAYSCALE_ENTRY, value), clampf(amount, 0.0, 1.0), 0.0, maxf(back, 0.001))
	_keep_walk(GRAYSCALE_ENTRY, walk, clampf(amount, 0.0, 1.0) if stay else 0.0, not stay)

# @ace_action
# @ace_name("Clear Grayscale")
# @ace_display_template("Bring the colour back over [b]{seconds}[/b] s")
# @ace_param(seconds, default: 0.4, desc: "Seconds the colour takes to come back. 0 is at once.")
# @ace_codegen_template("$ScreenFx.clear_grayscale({seconds})")
## Brings the colour back after Grayscale or Grayscale From Point, over `seconds`, and takes the entry away. Nothing happens
## when the screen is not grey.
func clear_grayscale(seconds: float = 0.4) -> void:
	var at: int = _find(GRAYSCALE_ENTRY)
	if at < 0:
		return
	_stop_walk_on(GRAYSCALE_ENTRY)
	var back: float = _slowed(seconds)
	if back <= 0.0 or not is_inside_tree():
		remove_post_effect(GRAYSCALE_ENTRY)
		return
	var walk: Tween = create_tween()
	walk.tween_method(func(value: float) -> void: _write_strength(GRAYSCALE_ENTRY, value), _stack[at].strength, 0.0, back)
	_keep_walk(GRAYSCALE_ENTRY, walk, 0.0, true)

## Makes the entry the Grayscale rows wear, at nothing, with the circle's own dials: where it starts (0 to 1 across the
## screen), how far it reaches (below 0 is the whole screen), how soft the edge is and which side is grey.
func _grayscale_entry(centre: Vector2, reach: float, softness: float, colour_inside: bool) -> void:
	if _find(GRAYSCALE_ENTRY) < 0:
		add_post_effect("desaturate", GRAYSCALE_ENTRY, 0.0)
	_write_params(GRAYSCALE_ENTRY, {"centre": centre, "reach": reach, "softness": clampf(softness, 0.0, 1.0), "colour_inside": colour_inside})

# @ace_hidden
## Holds an effect of the stack at a strength for a time the way a moment's Hold step does: an effect the stack does not hold
## yet is added at nothing first, so the walk has somewhere to start from, and one it already holds keeps its place in the order.
func hold_post_effect(effect: String = "vignette", to: float = 1.0, seconds: float = 0.5) -> void:
	if post_strength(effect) <= 0.0001:
		add_post_effect(effect, effect, 0.0)
	fade_post_strength(effect, to, seconds, 0.0)

# Screen FX: add screen_fx.tscn to your scene once (the pack does it for you when you add it to an object) and the four verbs are rows - Shockwave at a world point, Fade To a colour, Blur, Chromatic Pulse. Fade To is awaited, so the rows after it run when the fade lands: that is the scene transition. The rectangle turns itself off whenever nothing is running. On top of those sits the post stack: Add Post Effect and Pulse Post Effect wear one of fourteen shaders each, in order, and a whole stack saves as one look file you own. This pack is an event sheet - extend it by editing it.

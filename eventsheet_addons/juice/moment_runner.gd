# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name MomentRunner
extends RefCounted
## The one runner behind every moment: the waits a moment block is timed by, the strength an amount is scaled by, and the falloff that makes a far impact quieter.

# THE ONE RUNNER BEHIND EVERY MOMENT.
#
# A moment is a beat of feedback - the shake and the freeze and the flash of a hit - and this
# project can write one down in three places: as a block of rows in a sheet (which compiles to a
# coroutine calling the waits below), as a moment FILE the Juice pack's Moment row plays, and as
# a list a node holds. All three run through this file, so a beat behaves the same wherever it
# was written and a fix lands once instead of three times.
#
# WHAT IT KNOWS, and nothing else:
#   the waits      at / then / hold, each on the clock the step chose. A moment's schedule is
#                  worked out when the sheet compiles, so what arrives here is one number.
#   the strength   what an amount really becomes once the play's strength has scaled it and the
#                  no-flashing ceiling has held it down.
#   the range      how much of the strength survives the distance between where the moment
#                  happened and whoever is watching.
#
# PLAIN GDSCRIPT, AND NOT THE PLUGIN'S. Nothing here touches an editor, a sheet, or any class the
# plugin declares. It allocates nothing per frame - a wait looks once a frame while it is open, and the strength
# maths is arithmetic - so a moment costs the same on a phone and in a browser as it does on a
# desktop.

## Clock word that follows time scale, so slow motion stretches waits.
const CLOCK_GAME: String = "game"
## Clock word: waits run on real time and ignore the time scale.
const CLOCK_REAL: String = "real"

## Falloff word: strength fades in a straight line toward the edge of the range.
const FALLOFF_LINEAR: String = "linear"
## Falloff word: strength eases off smoothly toward the edge of the range.
const FALLOFF_SMOOTH: String = "smooth"
## Falloff word: full strength everywhere inside the range.
const FALLOFF_NONE: String = "none"

## The project-wide answer to "this player has asked for no flashing", spelled the same here as everywhere else that reads it.
const NO_FLASHING_META: StringName = &"no_flashing"

# These are the same numbers the moment layer already holds itself to:
# the hit still hits, it just cannot strobe.
## Highest amount a player sees while no flashing is on, from 0 to 1.
const FLASH_CEILING: float = 0.3
## Shortest a flash may last while no-flashing is on, in seconds.
const FLASH_FLOOR_SECONDS: float = 0.4

# A shake has already been felt, a
# hitstop has already let the frame go, a shockwave has already crossed the screen: there is no
# half of one of those to undo, so the way back steps over them rather than playing them again.
# Every other word writes a value, and a value can be walked home.
#
# This is NOT the same question as touched_by below, and punch and hitstop answer both. One
# way is about the way BACK: there is no half of a punch or a freeze to play in reverse, so
# the revert walk steps over them. Touched by is about the value each one WROTE: a punch left
# a scale behind and a hitstop left a time scale, and a Restore puts those back. A step can
# leave nothing to replay and still leave something to put right.
## The step words that leave NOTHING to walk back through.
const ONE_WAY_VERBS: PackedStringArray = ["shake", "hitstop", "punch", "shockwave", "chromatic"]

# ONLY these are held under the ceiling and over the floor above, because
# only these are what a no-flashing setting is about. A hitstop's freeze fraction, a slowmo's
# time scale, a zoom's percentage and the value a property is walked to are numbers of other
# kinds: holding one of those to 0.3 would not be less flashing, it would be the wrong number.
#
# ONE list, here, because a moment has three homes - a block of rows, a moment file, and the
# list a Juice Player holds - and a word held to the ceiling in one of them and not in another
# would be a different beat depending on where somebody wrote it down.
## The step words whose amount is an AMPLITUDE - how much of something a player SEES, from none of it to all of it.
const AMPLITUDE_VERBS: PackedStringArray = ["shake", "flash", "punch", "shockwave",
	"chromatic", "pulse", "hold"]

## Touch word: the step changes the host's tint.
const TOUCH_HOST_TINT: String = "host tint"
## Touch word: the step changes the host's scale.
const TOUCH_HOST_SCALE: String = "host scale"
## Touch word: the step changes the camera zoom.
const TOUCH_CAMERA_ZOOM: String = "camera zoom"
## Touch word: the step changes the time scale.
const TOUCH_TIME_SCALE: String = "time scale"
# A post effect's key carries the effect's own
# name after the prefix, because a moment may hold several of them at once.
## Prefix of touch words that name a post-processing effect.
const TOUCH_POST_PREFIX: String = "post "
## Wait until `seconds` after the step above started - the At word. The number is the GAP the
## compiler worked out, never the absolute time, so nothing here has to remember when a moment began.
static func at(host: Node, seconds: float, clock: String = CLOCK_GAME) -> Signal:
	return wait(host, seconds, clock)
## Wait `seconds` after the previous step started - the Then word.
static func then(host: Node, seconds: float, clock: String = CLOCK_GAME) -> Signal:
	return wait(host, seconds, clock)
## Wait for the slowest step above to finish, then `delay` - the Hold word. `longest` is how much
## of that step is still to run when the Hold is reached, which the compiler folded out of the
## durations the rows declared; a moment whose steps are all instant passes 0 and waits only the delay.
static func hold(host: Node, longest: float, delay: float, clock: String = CLOCK_GAME) -> Signal:
	return wait(host, maxf(longest, 0.0) + maxf(delay, 0.0), clock)
## The one wait the three words go through. A zero wait is still a wait of one frame, which is what
## makes a Hold a beat rather than a no-op. A longer wait is measured from the moment it was asked for
## (see JuiceStopwatch), so a slow frame that happened BEFORE the ask can never shorten it.
static func wait(host: Node, seconds: float, clock: String = CLOCK_GAME) -> Signal:
	var tree: SceneTree = _tree(host)
	if tree == null:
		push_warning("Moment: a step asked to wait with no scene tree to wait in - the wait was skipped.")
		return Signal()
	if seconds <= 0.0:
		return tree.create_timer(0.0, true, false, clock == CLOCK_REAL).timeout
	return JuiceStopwatch.new(tree, clock == CLOCK_REAL).until(seconds)
## A clock that starts the moment it is made, for a run of waits that must all be measured from ONE start:
## the passes of a repeating card, each one `every` seconds after the first with no drift. The game clock
## follows the time scale and the real clock does not; neither stops while the tree is paused. A scene
## tree's own timer is credited the whole length of the frame it is made in, so after a slow frame (a first
## play loading what it needs) it fires early by that much. This one adds up the lengths the engine gives the
## frames that begin after it was made, so it cannot. In a game those follow real time, and a wait holds on when they
## run ahead of it. With Movie Maker or --fixed-fps they are the film's own time: half a second is half a second of
## film, however long it took to make.
static func stopwatch(host: Node, clock: String = CLOCK_GAME) -> JuiceStopwatch:
	return JuiceStopwatch.new(_tree(host), clock == CLOCK_REAL)
## The counting behind stopwatch(). It looks once a frame, and only while a wait is open.
class JuiceStopwatch:
	extends RefCounted
	## How early, in seconds, a frame may land and still count as reaching the time: the clock reads a few
	## thousandths either side, and a pass that falls on a frame should not wait for the next one.
	const REACHED_WITHIN: float = 0.002
	## How long the engine timer that adds up the frames can run, in seconds: over a hundred days.
	const ENGINE_COUNT: float = 10000000.0
	## The furthest, in seconds, a wait holds on for frames that are counted ahead of real time.
	const MOST_LEAD: float = 0.25
	## A frame shorter than this, in seconds, is a game's: no film is made at over a thousand frames a second.
	const SHORTEST_FILM_FRAME: float = 0.0009
	## Said when the open wait is reached.
	signal reached
	## Seconds of this clock counted since it was made.
	var elapsed: float = 0.0
	# One timer for all of them that ignores the time scale and the pause: what it has lost is the length of
	# every frame so far. A frame's own delta will not do, the engine cuts that short after a hitch.
	static var _engine_timer: SceneTreeTimer = null
	# The length of the last frame counted, and whether two of them have shown that this run keeps real time.
	static var _last_length: float = -1.0
	static var _is_in_real_time: bool = false
	var _real: bool = false
	var _tree: SceneTree = null
	var _made_usec: int = 0
	# The number of the frame it was made in, -1 before the first frame of the game.
	var _made_frame: int = 0
	# What the engine timer had lost when it was last counted, -1 until a new frame has begun.
	var _counted_to: float = -1.0
	# How long after the making the first new frame began, -1 once that frame is counted.
	var _until_new_frame: float = -1.0
	# The frames counted so far, without the time scale, and how far they are ahead of real time on this clock.
	var _frames_seconds: float = 0.0
	var _ahead: float = 0.0
	# On this clock: how much shorter than it was the first frame was counted, and how long the last frame was.
	var _left_out: float = 0.0
	var _last_worth: float = 0.0
	var _goal: float = -1.0
	# Calls _look at the end of each frame, null while no wait is open.
	var _looker: Tween = null


	func _init(tree: SceneTree, real: bool) -> void:
		_tree = tree
		_real = real
		if tree == null:
			return
		_made_usec = Time.get_ticks_usec()
		_made_frame = Engine.get_process_frames()
		if _made_frame == 0 and tree.root.get_process_delta_time() == 0.0 and not Engine.is_in_physics_frame() and not OS.has_feature("movie"):
			_made_frame = -1
		if _engine_timer == null:
			_engine_timer = tree.create_timer(ENGINE_COUNT, true, false, true)
		tree.physics_frame.connect(_on_frame_began)
		tree.process_frame.connect(_on_frame_began)
		_look_each_frame()


	## Counts `seconds` of frame time, worth `seconds * time_scale` on the game clock, and ends the wait it reaches.
	func tick(seconds: float, time_scale: float = 1.0) -> void:
		elapsed += maxf(seconds, 0.0) * (1.0 if _real else maxf(time_scale, 0.0))
		if _goal >= 0.0 and _is_reached(_goal):
			_goal = -1.0
			reached.emit()


	## A signal that fires once the clock has counted `seconds` since it was made, and never before the next
	## frame. A time that has passed already fires with the timer of a zero wait. One wait is open at a time.
	func until(seconds: float) -> Signal:
		_goal = -1.0
		_count()
		if _tree != null and _is_reached(seconds):
			return _tree.create_timer(0.0, true, false, true).timeout
		_goal = seconds
		_look_each_frame()
		return reached


	## Seconds counted up to the last whole frame, for a clock that is asked now and then. On the real clock.
	func passed() -> float:
		_count()
		return elapsed


	## The seconds the first new frame counts for: its length holds what came before the ask as well, a slow load say,
	## so never more than the time since the ask. A film made faster than it plays may end one frame later for it.
	## Nobody sees a frame before the game's first one, so there a film's frame must not count as a whole one.
	static func first_seconds(length: float, since_made: float, before_the_game: bool) -> float:
		return minf(length - REACHED_WITHIN * 2.0 if before_the_game else length, since_made)


	## What a frame of `length` seconds is worth on the game clock. The engine's delta has the time scale the frame
	## began with, but is cut short when the frame is longer than the physics steps allowed in one.
	static func scale_of(length: float, delta: float, physics_steps: int, physics_rate: int, time_scale: float) -> float:
		return time_scale if length * physics_rate > physics_steps - 1 else delta / length


	## How far the counted frames are ahead of real time. The engine evens out the lengths it gives, so in a game they
	## can lead by several frames, and a wait holds on for those.
	static func lead_of(counted: float, since_made: float) -> float:
		return clampf(counted - since_made, 0.0, MOST_LEAD)


	## Whether a frame and the one before it show that the run keeps real time. A film's frames are all one length, give
	## or take what the engine moves to fit the physics steps: one step at most, and half a step between frames that
	## are shorter than one. A larger jump is a game's.
	static func shows_real_time(length: float, before: float, physics_rate: int) -> bool:
		var step: float = 1.0 / physics_rate
		var film_jump: float = step if minf(length, before) > step - 0.0001 else step / 2.0
		return length < SHORTEST_FILM_FRAME or absf(length - before) > film_jump + REACHED_WITHIN


	# Until the run has shown that it keeps real time it may be a film, whose own time is the right one: there a wait
	# holds on for one frame more than its frames add up to, and no longer.
	func _is_reached(seconds: float) -> bool:
		if elapsed - _ahead + REACHED_WITHIN >= seconds:
			return true
		return not _is_in_real_time and elapsed + _left_out - _last_worth + REACHED_WITHIN >= seconds


	# The first signal of a frame that began after the ask, before anything in that frame can take time.
	func _on_frame_began() -> void:
		if Engine.get_process_frames() == _made_frame:
			return
		_tree.physics_frame.disconnect(_on_frame_began)
		_tree.process_frame.disconnect(_on_frame_began)
		_counted_to = ENGINE_COUNT - _engine_timer.time_left
		if not OS.has_feature("movie"):
			_until_new_frame = _since_made()


	# Tweens run at the end of a frame, after the engine timer has taken its length off. This one only calls back, once a
	# frame. Its lambda holds this object, so a wait nobody else keeps is not freed while it is open.
	func _look_each_frame() -> void:
		if _looker != null or _tree == null:
			return
		_looker = _tree.create_tween().set_ignore_time_scale().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_looker.tween_method(func(_done: float) -> void: _look(), 0.0, 1.0, ENGINE_COUNT)


	func _look() -> void:
		_count(true)
		if _goal < 0.0 and _counted_to >= 0.0:
			_looker.kill()
			_looker = null


	# Counts what the engine timer has lost since the last count: `one_frame` when that is exactly the frame now ending.
	func _count(one_frame: bool = false) -> void:
		if _counted_to < 0.0:
			return
		var lost: float = ENGINE_COUNT - _engine_timer.time_left
		var length: float = lost - _counted_to
		if length <= 0.0:
			return
		_counted_to = lost
		var time_scale: float = Engine.time_scale
		if one_frame:
			time_scale = scale_of(length, _tree.root.get_process_delta_time(), Engine.max_physics_steps_per_frame, Engine.physics_ticks_per_second, time_scale)
			if _last_length >= 0.0 and shows_real_time(length, _last_length, Engine.physics_ticks_per_second):
				_is_in_real_time = true
			_last_length = length
		var worth: float = 1.0 if _real else maxf(time_scale, 0.0)
		_last_worth = length * worth
		if _until_new_frame >= 0.0:
			length = first_seconds(length, _until_new_frame, _made_frame < 0)
			_left_out = _last_worth - length * worth
			_until_new_frame = -1.0
		_frames_seconds += length
		# A stopped game clock keeps the lead it had.
		if worth > 0.0 and not OS.has_feature("movie"):
			_ahead = lead_of(_frames_seconds, _since_made()) * worth
		tick(length, time_scale)


	func _since_made() -> float:
		return float(Time.get_ticks_usec() - _made_usec) / 1000000.0
## The strength a play really has once the distance has been paid for: full strength with no range
## and no place, less the further away the moment happened, and nothing at all past the edge.
##
## `from` may be a node or a point (Vector2 / Vector3). Who is watching is the active camera, and
## the host itself when there is none - a game with no camera still hears its own hits.
static func strength_at(host: Node, strength: float, from: Variant, within: float,
		falloff: String = FALLOFF_LINEAR) -> float:
	if within <= 0.0:
		return strength
	var place: Variant = place_of(from)
	var listener: Variant = place_of(listener_of(host))
	if place == null or listener == null:
		return strength
	var apart: float = _distance(place, listener)
	if apart < 0.0:
		return strength
	return strength * falloff_factor(apart, within, falloff)
## Whoever the distance is measured to: the camera the player is looking through, or the host
## itself when this game has none.
static func listener_of(host: Node) -> Node:
	var tree: SceneTree = _tree(host)
	if tree == null:
		return host
	var viewport: Viewport = host.get_viewport() if host != null and host.is_inside_tree() else tree.root
	if viewport == null:
		return host
	var camera_3d: Camera3D = viewport.get_camera_3d()
	if camera_3d != null:
		return camera_3d
	var camera_2d: Camera2D = viewport.get_camera_2d()
	if camera_2d != null:
		return camera_2d
	return host
## The tree a wait happens in: the host's own, or the running one when the host is not in it yet.
static func _tree(host: Node) -> SceneTree:
	if host != null and host.is_inside_tree():
		return host.get_tree()
	return Engine.get_main_loop() as SceneTree
# The layer that plays these words holds them to this floor, so the book has to
# count the same number: a beat counted as instant is over in the book while the flash it
# started is still on the screen, which turns On Moment Finished into a lie and makes Revert
# impossible for exactly as long as there is something to revert.
## The shortest a step of these words really lasts when its card asks for 0 - "let it use its own natural length".
const NATURAL_SECONDS: float = 0.05
## Steps that already have a length of their own, so a moment does not stretch them.
const NATURALLY_TIMED_VERBS: PackedStringArray = ["flash", "punch", "zoom", "chromatic", "pulse"]
## Where a holder keeps the steps its cards stand for. An underscore keeps the Inspector from listing it as Metadata.
const CARD_STEPS: StringName = &"_juice_card_steps"
## The cards a holder is listening to, kept so they can be let go when its cards are replaced.
const CARDS_WATCHED: StringName = &"_juice_cards_watched"
## The Curve a card holds under its curve word: one made inside the card, or the file its path names, or null.
static func curve_of(card: Dictionary) -> Curve:
	var held: Variant = card.get("curve", "")
	if held is Curve:
		return held as Curve
	var kept: String = str(held).strip_edges()
	return load(kept) as Curve if not kept.is_empty() and ResourceLoader.exists(kept) else null

## What one amount really becomes: scaled by the strength this play has, then held under the
## ceiling while no flashing is on. ONE function, so no step can be the one that forgot.
static func scaled(amount: float, strength: float) -> float:
	var wanted: float = amount * maxf(strength, 0.0)
	if no_flashing():
		return clampf(wanted, -FLASH_CEILING, FLASH_CEILING)
	return wanted

## And what one duration really becomes: never quicker than the floor while no flashing is on,
## because a small amplitude arriving ten times a second is still a strobe.
static func seconds_of(seconds: float) -> float:
	if no_flashing():
		return maxf(seconds, FLASH_FLOOR_SECONDS)
	return maxf(seconds, 0.0)

## Whether this player has asked for no flashing.
static func no_flashing() -> bool:
	return bool(Engine.get_meta(NO_FLASHING_META, false))

## Whether one step word's amount is an amplitude, and so whether the ceiling and the floor have
## anything to say about it at all. The one question every home of a moment asks before clamping.
static func is_amplitude(verb: String) -> bool:
	return AMPLITUDE_VERBS.has(verb.strip_edges().to_lower())

## How much of the strength survives one distance. Pure arithmetic, so it is the piece a test can
## pin without a camera, a viewport or a frame: 1 at the middle, 0 at the edge and beyond, and the
## smooth word rounds the shoulders of the line between.
static func falloff_factor(distance: float, within: float, falloff: String = FALLOFF_LINEAR) -> float:
	if within <= 0.0:
		return 1.0
	if distance >= within:
		return 0.0
	if falloff == FALLOFF_NONE:
		return 1.0
	var near: float = clampf(1.0 - distance / within, 0.0, 1.0)
	if falloff == FALLOFF_SMOOTH:
		return near * near * (3.0 - 2.0 * near)
	return near

## Where something is: a point is already the answer, a node is asked for its own place, and
## anything else has none.
static func place_of(what: Variant) -> Variant:
	if what is Vector2 or what is Vector3:
		return what
	if what is Node2D:
		return (what as Node2D).global_position
	if what is Node3D:
		return (what as Node3D).global_position
	if what is Control:
		return (what as Control).global_position
	return null

## The distance between two places, or -1 when they are not the same kind of place (a 2D moment
## and a 3D camera cannot be measured against each other, and guessing would be worse than saying so).
static func _distance(place: Variant, listener: Variant) -> float:
	if place is Vector2 and listener is Vector2:
		return (place as Vector2).distance_to(listener as Vector2)
	if place is Vector3 and listener is Vector3:
		return (place as Vector3).distance_to(listener as Vector3)
	return -1.0

## The order a moment's steps are taken in: top to bottom, or bottom to top when the play was
## asked for backwards. EVERY step is in it either way - playing a beat in reverse is still
## playing the whole beat, which is what makes a hover-out the hover-in read the other way.
static func walk_order(steps: Array, backwards: bool = false) -> PackedInt32Array:
	var order: PackedInt32Array = PackedInt32Array()
	for index: int in steps.size():
		order.append(steps.size() - 1 - index if backwards else index)
	return order

## The order the way BACK is walked: bottom to top, with the one-way words left out. A revert is
## not a second play - it is the beat undoing itself - so a step that only ever happened once is
## stepped over rather than fired again on the way home.
static func revert_order(steps: Array) -> PackedInt32Array:
	var order: PackedInt32Array = PackedInt32Array()
	for index: int in steps.size():
		var step_index: int = steps.size() - 1 - index
		var step: Variant = steps[step_index]
		if step is Dictionary and not is_one_way(str((step as Dictionary).get("verb", ""))):
			order.append(step_index)
	return order

## Whether one step word leaves nothing behind to walk home.
static func is_one_way(verb: String) -> bool:
	return ONE_WAY_VERBS.has(verb.strip_edges().to_lower())

## What one step is CALLED - the name a trigger carries and a debug view prints. Its own label
## when it was given one, else the word it is made of, else where it sits in the list, so a step
## always has something to be called and no sheet has to count rows to find out which fired.
static func step_label(step: Dictionary, index: int) -> String:
	var named: String = str(step.get("label", "")).strip_edges()
	if not named.is_empty():
		return named
	var verb: String = str(step.get("verb", "")).strip_edges()
	if not verb.is_empty():
		return verb
	return "step %d" % (index + 1)

## How long ONE step lasts: what its card says, or the natural length of its word when the card
## says nothing. A word with no natural length of its own is instant, which is the honest answer.
static func step_seconds(verb: String, seconds: float) -> float:
	if seconds > 0.0:
		return seconds
	return NATURAL_SECONDS if NATURALLY_TIMED_VERBS.has(verb.strip_edges().to_lower()) else 0.0

## How long a beat LASTS: the longest of its steps, because a moment's steps all begin together
## and the beat is over when the slowest one is. A moment of instant steps has no length at all,
## which is the honest answer rather than a made-up tail.
static func length_of(steps: Array) -> float:
	var longest: float = 0.0
	for step: Variant in steps:
		if step is Dictionary:
			var card: Dictionary = step as Dictionary
			var lasts: float = step_seconds(str(card.get("verb", "")), maxf(float(card.get("seconds", 0.0)), 0.0))
			longest = maxf(longest, lasts)
	return longest

## How far through a play is, from 0 at its first frame to 1 at its last. A beat with no length
## is finished the instant it begins, so it answers 1 rather than dividing by nothing.
static func progress_of(elapsed: float, length: float) -> float:
	if length <= 0.0:
		return 1.0
	return clampf(elapsed / length, 0.0, 1.0)

## What ONE step writes: the key naming the value a Restore has to put back, or an empty string
## for a step that leaves nothing behind. This is the whole of the first-touch rule in one place,
## so the layer that records a value and the row that returns it can never drift apart.
static func touched_by(verb: String, effect: String = "") -> String:
	match verb.strip_edges().to_lower():
		"flash":
			return TOUCH_HOST_TINT
		"punch":
			return TOUCH_HOST_SCALE
		"zoom":
			return TOUCH_CAMERA_ZOOM
		"slowmo", "hitstop":
			return TOUCH_TIME_SCALE
		"pulse", "hold":
			var named: String = effect.strip_edges().to_lower()
			return "" if named.is_empty() else TOUCH_POST_PREFIX + named
	return ""

## Every value a whole moment will write, once each and in the order a reader meets them. The
## order is the steps' own, so a Restore puts a beat back the way it was taken apart.
static func touched_by_steps(steps: Array) -> PackedStringArray:
	var keys: PackedStringArray = PackedStringArray()
	for step: Variant in steps:
		if not (step is Dictionary):
			continue
		var card: Dictionary = step as Dictionary
		var key: String = touched_by(str(card.get("verb", "")), str(card.get("effect", "")))
		if not key.is_empty() and not keys.has(key):
			keys.append(key)
	return keys

## The steps a holder of juice cards plays (a Juice Player, a Juice list, a moment file): its typed cards as the
## plain steps they stand for, then its plain steps. A holder with no typed cards answers with its own list, the very
## same array, so a list kept the older way costs nothing more to read. A holder with typed cards is read ONCE (when its
## cards are assigned, or when it enters the scene) and again only after a card says it changed, so playing a typed list
## costs what playing a list of plain steps does.
static func steps_of(holder: Object) -> Array:
	var typed: Variant = holder.get("cards")
	var plain: Variant = holder.get("steps")
	if not (typed is Array) or (typed as Array).is_empty():
		return plain as Array if plain is Array else []
	var held: Variant = holder.get_meta(CARD_STEPS, null) if holder.has_meta(CARD_STEPS) else null
	# The list itself can change without telling anybody (a script appends a card), which its hash shows.
	if not (held is Dictionary) or int((held as Dictionary)["hash"]) != (typed as Array).hash():
		watch(holder)
		held = holder.get_meta(CARD_STEPS, null) if holder.has_meta(CARD_STEPS) else null
	var made: Array = (held as Dictionary)["steps"] as Array if held is Dictionary else []
	if plain is Array and not (plain as Array).is_empty():
		var joined: Array = made.duplicate()
		joined.append_array(plain as Array)
		return joined
	return made

## Starts listening to the cards of a holder and reads them now: called when its cards are assigned and when it enters
## the scene, so the first play finds them read. The holder needs a method called _cards_changed that calls `stale`.
static func watch(holder: Object) -> void:
	if not is_instance_valid(holder):
		return
	var listener: Callable = Callable(holder, "_cards_changed")
	if holder.has_meta(CARDS_WATCHED):
		for old: Variant in holder.get_meta(CARDS_WATCHED) as Array:
			if is_instance_valid(old) and (old as Resource).changed.is_connected(listener):
				(old as Resource).changed.disconnect(listener)
		holder.remove_meta(CARDS_WATCHED)
	if holder.has_meta(CARD_STEPS):
		holder.remove_meta(CARD_STEPS)
	var typed: Variant = holder.get("cards")
	if not (typed is Array) or (typed as Array).is_empty():
		return
	var heard: Array = []
	var made: Array = []
	for card: Variant in typed as Array:
		if card is Resource:
			heard.append(card)
			if not (card as Resource).changed.is_connected(listener):
				(card as Resource).changed.connect(listener)
			made.append(step_of_card(card as Resource))
	holder.set_meta(CARDS_WATCHED, heard)
	holder.set_meta(CARD_STEPS, {"hash": (typed as Array).hash(), "steps": made})

## A card of the holder changed: what was read of the cards is let go, and read again at the next look.
static func stale(holder: Object) -> void:
	if is_instance_valid(holder) and holder.has_meta(CARD_STEPS):
		holder.remove_meta(CARD_STEPS)

## The plain step one typed card stands for: what its kind writes, then its name, whether it is switched off and
## its timing. A card of your own (a script that extends JuiceCard) is written as the script and its exports.
static func step_of_card(card: Resource) -> Dictionary:
	var step: Dictionary = card.call("to_step") as Dictionary if card.has_method("to_step") else own_step(card)
	if not card.resource_name.is_empty():
		step["label"] = card.resource_name
	if bool(card.get("turned_off")):
		step["active"] = false
	var timing: Variant = card.get("timing")
	if timing is Resource and (timing as Resource).has_method("write_into"):
		(timing as Resource).call("write_into", step)
	return step

## A card of your own as a step: the address of its script and each of its exports, the form the player makes a fresh copy from.
static func own_step(card: Resource) -> Dictionary:
	var script: Script = card.get_script() as Script
	var address: String = script.resource_path if script != null else ""
	var uid: int = ResourceLoader.get_resource_uid(address) if not address.is_empty() else ResourceUID.INVALID_ID
	var step: Dictionary = {"card_script": ResourceUID.id_to_text(uid) if uid != ResourceUID.INVALID_ID else address}
	if script == null:
		return step
	for property: Dictionary in script.get_script_property_list():
		var export_name: String = str(property.get("name", ""))
		if int(property.get("usage", 0)) & PROPERTY_USAGE_STORAGE and not export_name.is_empty() and export_name != "turned_off" and export_name != "timing":
			var held: Variant = card.get(export_name)
			step[export_name] = (held as Resource).resource_path if held is Resource and not (held as Resource).resource_path.is_empty() and not (held as Resource).resource_path.contains("::") else held
	return step

## Whether a shake card is a TIMED shake: it holds a Fade in tick, a Fade out tick (ticked or not) or a
## curve, so its Seconds is the real length of the shake. A card with none of those keys shakes as it always
## has - trauma that fades at the Juice node's Shake Decay - and Seconds does not set how long that lasts.
static func is_timed_shake(card: Dictionary) -> bool:
	return card.has("fade_in") or card.has("fade_out") or holds_curve(card)

## Whether a card holds a curve at all, as a Curve or as a path.
static func holds_curve(card: Dictionary) -> bool:
	var held: Variant = card.get("curve", "")
	return held is Curve or not str(held).strip_edges().is_empty()

## The share of its amount a timed shake has `through` its length (0 at the first frame, 1 at the last).
## Fade out falls from the full amount to nothing, Fade in rises from nothing, both swell and die away in
## a straight rise and fall, and neither holds the full amount and then stops. A curve is the shape on its
## own and the ticks are not read: its x runs over the time and its y is the share of the amount. This is
## the one place the shape is written, so the running shake and the editor's preview cannot disagree.
static func shake_shape(through: float, fade_in: bool, fade_out: bool, curve: Curve = null) -> float:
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

# Godot EventSheets - a repeating juice card starts every pass on time, whatever the frames were doing.
#
# THE ONE THING THIS FILE IS ABOUT: pass k of a card with Repeat and Every starts k * Every after the first
# pass, counted on the card's own clock from the instant the first pass started. A scene tree's own timer is
# credited the whole length of the frame it is made in, so a first play that followed a slow frame (a scene
# that had just loaded) had its second pass arrive early by that much: Every 0.5 gave a gap of 0.37 seconds
# once, then 0.50 for the rest of the game. The player now counts with a Stopwatch, and the counting is one
# function, `tick`, so this file drives it with chosen frame lengths instead of a running tree.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")

const TEST_NAME: String = "juice_repeat_timing"

const RUNNER: GDScript = preload("res://eventsheet_addons/juice/moment_runner.gd")
const PLAYER_PATH: String = "res://eventsheet_addons/juice/juice_player.gd"

## A frame of 1/16 second: exact in binary, so no pin below depends on rounding.
const FRAME: float = 0.0625


static func run() -> bool:
	var ok: bool = true
	# 16 frames a second, Every 0.5, three passes: the second and third start at 0.5 and 1.0.
	ok = SUPPORT.check(TEST_NAME, "even frames: passes 2 and 3 start at 0.5 and 1.0", _starts(false, 1.0, [], FRAME, 0.5, 3), [0.5, 1.0]) and ok
	# One long frame (0.3 s) right after the first pass: the clock counts it as the time it was, so pass 2
	# starts at the first frame that reaches 0.5 and pass 3 is still 0.5 later than that ONE start, not later.
	ok = SUPPORT.check(TEST_NAME, "a long first frame: passes at 0.55 and 1.05", _starts(false, 1.0, [0.3], FRAME, 0.5, 3), [0.55, 1.05]) and ok
	# A long frame in the middle moves the pass it falls in; the passes after it keep their own times, each one
	# the same short distance past its k * Every and never further.
	ok = SUPPORT.check(TEST_NAME, "a long middle frame: later passes stay a whole Every apart", _starts(false, 1.0, [FRAME * 4.0, 0.3], FRAME, 0.5, 4), [0.55, 1.05, 1.55]) and ok
	# Slow motion stretches the game clock and leaves the real clock alone.
	ok = SUPPORT.check(TEST_NAME, "game clock at half speed: twice as long", _starts(false, 0.5, [], FRAME, 0.5, 3), [1.0, 2.0]) and ok
	ok = SUPPORT.check(TEST_NAME, "real clock at half speed: unchanged", _starts(true, 0.5, [], FRAME, 0.5, 3), [0.5, 1.0]) and ok
	# A stopped game clock never reaches the pass.
	ok = SUPPORT.check(TEST_NAME, "game clock stopped: no pass starts", _starts(false, 0.0, [], FRAME, 0.5, 3), []) and ok
	# Every 0: the next pass is the next frame, as a zero wait always was.
	ok = SUPPORT.check(TEST_NAME, "Every 0 is a frame apart", _starts(false, 1.0, [], FRAME, 0.0, 3), [FRAME, FRAME * 2.0]) and ok
	# The player counts its passes with the stopwatch it started with the first pass, not a timer per gap.
	var player_text: String = FileAccess.get_file_as_string(PLAYER_PATH)
	ok = SUPPORT.check(TEST_NAME, "the player measures each pass from the first", player_text.contains("await started.until(float(pass_index) * MomentRunner.seconds_of(interval))"), true) and ok
	ok = SUPPORT.check(TEST_NAME, "the player starts that stopwatch before the first pass", player_text.find("MomentRunner.stopwatch(self, clock)") < player_text.find("_do_step(card, at_strength)\n\tawait _repeat_rest"), true) and ok
	ok = _film_frames() and ok
	ok = _an_older_pack_is_counted() and ok
	return ok


## When each pass after the first starts, in seconds from the first, for a card with `count` passes Every
## `every` seconds. `time_scale` is what the game ran at; `early` is the lengths of the frames that come
## first, and every frame after them is `frame` long. The run gives up after 200 frames.
static func _starts(real: bool, time_scale: float, early: Array, frame: float, every: float, count: int) -> Array:
	var watch: Object = RUNNER.JuiceStopwatch.new(null, real)
	var found: Array = []
	var state: Array = [0.0, 1]
	watch.reached.connect(func() -> void:
		found.append(snappedf(float(state[0]), 0.0001))
		state[1] = int(state[1]) + 1
		if int(state[1]) < count:
			watch.until(float(state[1]) * every))
	if count > 1:
		watch.until(every)
	var lengths: Array = early.duplicate()
	for index: int in range(200):
		lengths.append(frame)
	for length: Variant in lengths:
		state[0] = float(state[0]) + float(length)
		watch.tick(float(length), time_scale)
		if found.size() >= count - 1:
			break
	return found


## How frames are counted, driven with chosen frames: [wall seconds, the length the engine gave the frame before].
## A game run as usual counts the time that passed, slow frames included, though a smooth screen gives every frame
## the same length and a slow frame is only reported two frames later. A film counts its frames.
static func _film_frames() -> bool:
	var smooth: float = 1.0 / 120.0
	var frame: float = 1.0 / 60.0
	var steady: Array = _times([smooth, smooth], 8)
	var hitch: Array = steady + [[0.3, smooth], [0.001, smooth], [0.001, 0.293]] + _times([smooth, smooth], 60)
	var hidden: Array = _times([smooth, smooth], 4) + _times([frame, smooth], 1) + _times([0.0001, smooth], 1) + _times([smooth, smooth], 80)
	return SUPPORT.pins(TEST_NAME, [
		["a smooth game counts a frame made slow in a physics step", _frames_until(0.5, hitch, false), 27],
		["and ends at once when that frame reached the time", _frames_until(0.2, hitch, false), 11],
		["a small slip that evens out makes no film", _frames_until(0.5, hidden, false), 60],
		["frames made faster than real time count as film", _frames_until(0.5, _times([0.001, frame], 60), false), 30],
		["frames made slower than real time count as film", _frames_until(0.5, _times([0.03, frame], 60), false), 30],
		["a slow frame in a film that keeps pace is one frame", _frames_until(0.5, _times([frame, frame], 5) + [[0.4, frame]] + _times([frame, frame], 60), false), 30],
		["Movie Maker counts frames from the first", _frames_until(0.05, [[0.2, 0.0]] + _times([0.2, frame], 20), true), 3],
		["measured frames are real time", _frames_until(0.5, _alternating(0.016667, 0.016652, 60), false), 30],
	])


static func _times(frame: Array, count: int) -> Array:
	var frames: Array = []
	for index: int in count:
		frames.append(frame)
	return frames


static func _alternating(one: float, other: float, count: int) -> Array:
	var frames: Array = []
	for index: int in count:
		var length: float = one if index % 2 == 0 else other
		frames.append([length, length])
	return frames


## The frame a wait of `seconds` ends on, 0 when it never does. What a run has shown itself to be is put back after.
static func _frames_until(seconds: float, frames: Array, movie: bool) -> int:
	var watch_class: GDScript = RUNNER.JuiceStopwatch
	var kept: Array = [watch_class.film_step, watch_class.measured, watch_class._only_step]
	watch_class.film_step = 0.0
	watch_class.measured = false
	watch_class._only_step = 0.0
	var watch: Object = watch_class.new(null, true)
	var ended: Array[bool] = [false]
	var goal: Signal = watch.call("until", seconds)
	goal.connect(func() -> void: ended[0] = true)
	var found: int = 0
	for index: int in frames.size():
		watch.call("count", frames[index][0], 1, frames[index][1], 1.0, movie)
		if ended[0]:
			found = index + 1
			break
	watch_class.film_step = kept[0]
	watch_class.measured = kept[1]
	watch_class._only_step = kept[2]
	return found


## The card editor reads a holder of a Juice pack from before typed cards without asking it for what it lacks.
static func _an_older_pack_is_counted() -> bool:
	var steps_reader: GDScript = load("res://addons/eventsheet/editor/inspector/juice_list_steps.gd")
	var holder: Node = (load(PLAYER_PATH) as GDScript).new()
	var cards: Array[Dictionary] = [{"verb": "flash"}, {"verb": "punch"}]
	holder.set("steps", cards)
	var older: GDScript = GDScript.new()
	older.source_code = "extends RefCounted\n"
	older.reload()
	var ok: bool = SUPPORT.check(TEST_NAME, "a pack with no steps_of: the plain steps", steps_reader.call("steps_with", older, holder), cards)
	holder.free()
	return ok

# Godot EventSheets - a repeating juice card starts every pass on time, whatever the frames were doing.
#
# THE ONE THING THIS FILE IS ABOUT: pass k of a card with Repeat and Every starts k * Every after the first
# pass, counted on the card's own clock from the instant the first pass started. A scene tree's own timer is
# credited the whole length of the frame it is made in, so a first play that followed a slow frame (a scene
# that had just loaded) had its second pass arrive early by that much: Every 0.5 gave a gap of 0.37 seconds
# once, then 0.50 for the rest of the game. The player now counts with a Stopwatch, and the counting is one
# function, `tick`, so this file drives it with chosen frame lengths instead of a running tree. What the frame
# lengths are in a real run, as a game and as a film, juice_waits_probe.gd shows with many waits open at once.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")

const TEST_NAME: String = "juice_repeat_timing"

const RUNNER: GDScript = preload("res://eventsheet_addons/juice/moment_runner.gd")
const PLAYER_PATH: String = "res://eventsheet_addons/juice/juice_player.gd"
const PROBE: String = "res://tests/juice_waits_probe.gd"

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
	ok = _frames_are_counted() and ok
	ok = _several_waits_at_once() and ok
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


## The three small rules the stopwatch counts a frame by.
static func _frames_are_counted() -> bool:
	var watch: GDScript = RUNNER.JuiceStopwatch
	var frame: float = 1.0 / 60.0
	return SUPPORT.pins(TEST_NAME, [
		["the first frame after a slow load counts from the ask", watch.first_seconds(0.4, 0.05, true), 0.05],
		["a film's first frame counts whole on a slow machine", watch.first_seconds(frame, 0.2, false), frame],
		["asked before the first frame of a film, not quite", watch.first_seconds(frame, 0.2, true) < frame, true],
		["a frame in slow motion", watch.scale_of(0.02, 0.01, 8, 60, 1.0), 0.5],
		["a frame that began in a hit stop", watch.scale_of(0.02, 0.0, 8, 60, 1.0), 0.0],
		["a frame the engine cut short", watch.scale_of(0.3, 0.15, 8, 60, 1.0), 1.0],
		["a count several frames ahead of real time holds on", snappedf(watch.lead_of(0.5, 0.46), 0.0001), 0.04],
		["a count behind real time does not", watch.lead_of(0.5, 0.6), 0.0],
		["a frame after a hitch shows a game", watch.shows_real_time(0.1, frame, 60), true],
		["a frame of no length shows a game", watch.shows_real_time(0.0003, 0.011, 60), true],
		["the even frames of a film do not", watch.shows_real_time(frame, frame, 60), false],
		["a film's long frame moved by a whole physics step does not", watch.shows_real_time(0.05, 0.05 - frame, 60), false],
		["a film's short frame moved by half a step does not", watch.shows_real_time(1.0 / 120.0, frame, 60), false],
		["a short frame moved by more shows a game", watch.shows_real_time(0.003, frame, 60), true],
		["a film of a thousand frames a second does not", watch.shows_real_time(0.001, 0.001 + frame / 2.0, 60), false],
	])


## Several waits open at once in a real run, after a long first frame. As a game none ends before its time, and none
## later than the longest frame allows. As a film each takes its own number of frames, one more at most, also when the
## machine makes the film at about the speed it plays.
static func _several_waits_at_once() -> bool:
	var game: Dictionary = _probe(["--max-fps", "60"])
	var film: Dictionary = _probe(["--fixed-fps", "60"])
	var even_film: Dictionary = _probe(["--fixed-fps", "60", "--", "slow=14"])
	var early: PackedStringArray = PackedStringArray()
	var late: PackedStringArray = PackedStringArray()
	for which: String in game.waits:
		var wait: Dictionary = game.waits[which]
		if wait.took < wait.asked - 0.003:
			early.append("%s took %.3f of %.2f" % [which, wait.took, wait.asked])
		# The hit stop of the second round lasts six frames, and holds up the game clock only.
		if wait.took > wait.asked + game.longest * (8.0 if which.begins_with("physics") and which.contains("game") else 2.0) + 0.05:
			late.append("%s took %.3f of %.2f" % [which, wait.took, wait.asked])
	return SUPPORT.pins(TEST_NAME, [
		["a game: every wait of every round ended", game.waits.size(), 27],
		["a game: none ended early", "\n".join(early), ""],
		["a game: none ended late", "\n".join(late), ""],
		["a film: every wait of every round ended", film.waits.size(), 27],
		["a film: each took its number of frames", _off_by_frames(film), ""],
		["a film made as fast as it plays: each took its number of frames", _off_by_frames(even_film), ""],
		["a looping player: the first card is about half way in the first pass", _is_half_way(film.loops.get(1, -1.0)), true],
		["a looping player: and in the second", _is_half_way(film.loops.get(2, -1.0)), true],
		["100 open waits make nothing new each frame", film.made >= 0 and film.made < 100, true],
	])


## The waits of a film that did not take their own number of frames, or one more.
static func _off_by_frames(film: Dictionary) -> String:
	var off: PackedStringArray = PackedStringArray()
	for which: String in film.waits:
		var wait: Dictionary = film.waits[which]
		var due: int = roundi(wait.asked * 60.0) + (6 if which.begins_with("physics") and which.contains("game") else 0)
		if wait.frames < due or wait.frames > due + 1:
			off.append("%s took %d frames, not %d" % [which, wait.frames, due])
	return "\n".join(off)


## Nine frames into a card of 0.3 seconds, of which six to nine have been counted.
static func _is_half_way(progress: float) -> bool:
	return progress > 0.3 and progress < 0.55


## What the probe says of each wait, by "<when> <which>", of each pass of the looping player, of the objects made
## while waits were open, and how long its longest frame was.
static func _probe(arguments: Array) -> Dictionary:
	var output: Array = []
	OS.execute(OS.get_executable_path(), PackedStringArray(["--headless", "--audio-driver", "Dummy", "--path",
		ProjectSettings.globalize_path("res://"), "--script", PROBE] + arguments), output, true)
	var said: Dictionary = {"waits": {}, "loops": {}, "made": -1, "longest": 0.0}
	var wait_line: RegEx = RegEx.create_from_string("juice_waits (\\w+ \\w+) asked=([\\d.]+) took=([\\d.]+) frames=(\\d+)")
	var longest_line: RegEx = RegEx.create_from_string("juice_waits longest_frame=([\\d.]+)")
	var text: String = "\n".join(output)
	for found: RegExMatch in wait_line.search_all(text):
		said.waits[found.get_string(1)] = {"asked": float(found.get_string(2)), "took": float(found.get_string(3)), "frames": int(found.get_string(4))}
	for found: RegExMatch in RegEx.create_from_string("juice_loop pass=(\\d+) progress=([\\d.]+)").search_all(text):
		said.loops[int(found.get_string(1))] = float(found.get_string(2))
	var made: RegExMatch = RegEx.create_from_string("juice_waits objects_made=(\\d+)").search(text)
	if made != null:
		said.made = int(made.get_string(1))
	var longest: RegExMatch = longest_line.search(text)
	if longest != null:
		said.longest = float(longest.get_string(1))
	return said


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

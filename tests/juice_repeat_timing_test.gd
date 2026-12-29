# Godot EventSheets - a repeating juice card starts every pass on time, whatever the frames were doing.
#
# THE ONE THING THIS FILE IS ABOUT: pass k of a card with Repeat and Every starts k * Every after the first
# pass, counted on the card's own clock from the instant the first pass started. A scene tree's own timer is
# credited the whole length of the frame it is made in, so a first play that followed a slow frame (a scene
# that had just loaded) had its second pass arrive early by that much: Every 0.5 gave a gap of 0.37 seconds
# once, then 0.50 for the rest of the game. The player now counts with a Stopwatch, and the counting is one
# function, `tick`, so this file drives it with chosen frame lengths instead of a running tree. A real run, as a
# game and as a film, is juice_waits_probe.gd: many waits open at once, waits in a row, a loop and a cooldown.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")

const TEST_NAME: String = "juice_repeat_timing"

const RUNNER: GDScript = preload("res://eventsheet_addons/juice/moment_runner.gd")
const PLAYER_PATH: String = "res://eventsheet_addons/juice/juice_player.gd"
const PROBE: String = "res://tests/juice_waits_probe.gd"

## A frame of 1/16 second: exact in binary, so no pin below depends on rounding.
const FRAME: float = 0.0625

## The waits the probe tells of: three rounds of nine, twenty in a row, four passes of a loop and a cooldown.
const WAITS: int = 52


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
	# In a run that makes no film the one clock is the wall clock.
	ok = SUPPORT.check(TEST_NAME, "a game reads the wall clock", absi(RUNNER.now_usec() - Time.get_ticks_usec()) < 1000000, true) and ok
	ok = _a_cooldown() and ok
	ok = _a_game() and ok
	ok = _a_film() and ok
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


## The frame that lands on the end of a cooldown can read a few microseconds under it. It plays, as it ends a wait.
static func _a_cooldown() -> bool:
	return SUPPORT.pins(TEST_NAME, [
		["a cooldown of 0.5: a play a thousandth early is taken", _plays_after(0.499), true],
		["a cooldown of 0.5: a play at 0.4 is refused", _plays_after(0.4), false],
	])


## Whether a Juice Player with a cooldown of half a second plays again `seconds` after its last play.
static func _plays_after(seconds: float) -> bool:
	var player: Node = (load(PLAYER_PATH) as GDScript).new()
	player.set("cooldown", 0.5)
	player.set("_last_played_at", RUNNER.now_usec() - roundi(seconds * 1000000.0))
	var plays: bool = player.call("_may_start")
	player.free()
	return plays


## A real run after a long first frame, with 8 milliseconds of work in each frame. No wait ends before its time, a loop's
## Wait Between aside, and none takes more frames than its time has sixtieths of a second. The probe makes no frame
## shorter than that, so on a slow machine a wait takes fewer frames and never more.
static func _a_game() -> bool:
	var game: Dictionary = _probe(["--", "paced"])
	var early: PackedStringArray = PackedStringArray()
	var late: Dictionary = {"row": PackedStringArray(), "loop": PackedStringArray(), "other": PackedStringArray()}
	for which: String in game.waits:
		var wait: Dictionary = game.waits[which]
		# Wait Between is a scene tree timer, which a slow frame before it makes short. The film pins the frames of a pass.
		if wait.early > 0.003 and not which.contains("loop"):
			early.append("%s ended %.4f s early" % [which, wait.early])
		# The waits of the third round are asked for after the work of a frame, so the end of that frame comes on top.
		var due: int = _due(which, wait) + (1 if which.begins_with("process") else 0)
		if wait.frames > due:
			var kind: String = which.get_slice(" ", 1).get_slice("_", 0)
			late[kind if late.has(kind) else "other"].append("%s took %d frames, not %d" % [which, wait.frames, due])
	return SUPPORT.pins(TEST_NAME, [
		["a game: every wait of every round ended", game.waits.size(), WAITS],
		["a game: no wait ended early, the cooldown at three times the speed too", "\n".join(early), ""],
		["a game: twenty waits in a row do not drift", "\n".join(late.row), ""],
		["a game: a looping player keeps its period", "\n".join(late.loop), ""],
		["a game: no other wait ended late", "\n".join(late.other), ""],
		["100 open waits make nothing new each frame", game.made >= 0 and game.made < 100, true],
	])


## The same run as a film of 60 frames a second: each wait takes its own number of frames, however long they took to make.
static func _a_film() -> bool:
	var film: Dictionary = _probe(["--fixed-fps", "60", "--", "film"])
	var off: PackedStringArray = PackedStringArray()
	for which: String in film.waits:
		var wait: Dictionary = film.waits[which]
		if wait.frames != _due(which, wait):
			off.append("%s took %d frames, not %d" % [which, wait.frames, _due(which, wait)])
	return SUPPORT.pins(TEST_NAME, [
		["a film: every wait of every round ended", film.waits.size(), WAITS],
		["a film: each took its number of frames", "\n".join(off), ""],
		["a looping player: the first card is about half way in the first pass", _is_half_way(film.loops.get(1, -1.0)), true],
		["a looping player: and in the second", _is_half_way(film.loops.get(2, -1.0)), true],
		["a looping player: and in the third", _is_half_way(film.loops.get(3, -1.0)), true],
	])


## How many frames of a sixtieth of a second a wait of the probe takes.
static func _due(which: String, wait: Dictionary) -> int:
	var due: int = roundi(wait.asked * 60.0)
	# The hit stop of the second round lasts six frames, holds up the game clock only, and comes after its first repeat.
	if which.begins_with("physics") and which.contains("game") and not which.ends_with("game_1"):
		due += 6
	# The wait between two passes ends at the end of a frame, so from the second pass on there is a part of one more.
	if which.contains("loop") and not which.ends_with("loop_2"):
		due += 1
	return due


## Nine frames into a card of 0.3 seconds, of which eight or nine have been counted.
static func _is_half_way(progress: float) -> bool:
	return progress > 0.44 and progress < 0.51


## What the probe says of each wait, by "<when> <which>", of each pass of the looping player, and of the objects made
## while waits were open.
static func _probe(arguments: Array) -> Dictionary:
	var output: Array = []
	OS.execute(OS.get_executable_path(), PackedStringArray(["--headless", "--audio-driver", "Dummy", "--path",
		ProjectSettings.globalize_path("res://"), "--script", PROBE] + arguments), output, true)
	var said: Dictionary = {"waits": {}, "loops": {}, "made": -1}
	var wait_line: RegEx = RegEx.create_from_string("juice_waits (\\w+ \\w+) asked=([\\d.]+) early=([-\\d.]+) frames=(\\d+)")
	var text: String = "\n".join(output)
	for found: RegExMatch in wait_line.search_all(text):
		said.waits[found.get_string(1)] = {"asked": float(found.get_string(2)), "early": float(found.get_string(3)), "frames": int(found.get_string(4))}
	for found: RegExMatch in RegEx.create_from_string("juice_loop pass=(\\d+) progress=([\\d.]+)").search_all(text):
		said.loops[int(found.get_string(1))] = float(found.get_string(2))
	var made: RegExMatch = RegEx.create_from_string("juice_waits objects_made=(\\d+)").search(text)
	if made != null:
		said.made = int(made.get_string(1))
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

# Godot EventSheets - what juice_repeat_timing_test runs in a process of its own, because a wait needs a scene tree.
#
# Several waits open at once after a long first frame: plain ones, delayed cards and a repeating card, on the game clock
# and the real clock, asked for in _ready of the first scene, again from a physics step and again from _process. A slow
# physics step and a hit stop fall in the second round. One line says how each ended:
#   juice_waits <when> <which> asked=<seconds> early=<seconds> frames=<process frames>
# `early` is how much of its time was missing when it ended. Then, in the same words, twenty waits in a row, the passes
# of a looping Juice Player, and its cooldown at three times the speed. A looping player also says how far its first
# card is, nine frames after each pass began:
#   juice_loop pass=<number> progress=<0 to 1>
# and the last line says how many objects 100 open waits made in ten frames. `-- film` tells the runner that a run
# with --fixed-fps is a film, because Movie Maker itself needs a screen. `-- paced` gives each frame 8 milliseconds of
# work and makes it last a sixtieth of a second or more, never less: then a slow machine means fewer frames, not more.
extends SceneTree

const RUNNER := preload("res://eventsheet_addons/juice/moment_runner.gd")
const PLAYER := preload("res://eventsheet_addons/juice/juice_player.gd")


func _initialize() -> void:
	if OS.get_cmdline_user_args().has("film"):
		(RUNNER as GDScript).set("_in_film", true)
	root.add_child(Waits.new())


class Waits extends Node:

	const LOAD_MSEC: int = 300
	const STOP_FRAMES: int = 6
	const WORK_MSEC: int = 8
	const FRAME_USEC: int = 16667

	var _when: String = ""
	var _open: int = 0
	var _steps: int = -1
	var _stopped_at: int = -1
	var _is_paced: bool = OS.get_cmdline_user_args().has("paced")
	## When this frame began, and how long the game clock had been stopped by then.
	var _began: int = 0
	var _stopped: int = 0
	var _quiet_waits: Array = []
	# Said at the end, because one line can take half a frame to print.
	var _lines: PackedStringArray = PackedStringArray()


	func _enter_tree() -> void:
		OS.delay_msec(LOAD_MSEC)


	func _ready() -> void:
		_began = Time.get_ticks_usec()
		get_tree().process_frame.connect(_on_frame)
		_ask("ready")
		# The rest of the scene is still loading while the waits are open.
		OS.delay_msec(50)


	func _on_frame() -> void:
		if _stopped_at >= 0 and Engine.get_process_frames() >= _stopped_at + STOP_FRAMES:
			Engine.time_scale = 1.0
			_stopped_at = -1
		var now: int = Time.get_ticks_usec()
		if Engine.time_scale == 0.0:
			_stopped += now - _began
		_began = now


	func _process(_delta: float) -> void:
		if _is_paced:
			OS.delay_msec(WORK_MSEC)
			while Time.get_ticks_usec() < _began + FRAME_USEC:
				pass
		if _when == "physics" and _open == 0:
			_ask("process")


	func _physics_process(_delta: float) -> void:
		if _open > 0 or _when == "":
			if _steps >= 0:
				_steps += 1
				if _steps == 5:
					OS.delay_msec(150)
				elif _steps == 20:
					Engine.time_scale = 0.0
					_stopped_at = Engine.get_process_frames()
			return
		if _when == "ready":
			_steps = 0
			_ask("physics")
		elif _when == "process":
			_when = "after"
			_open += 1
			_one_after_another()


	func _one_after_another() -> void:
		for index: int in range(20):
			_open += 1
			await _wait("row_%d" % index, 0.1, RUNNER.CLOCK_REAL)
		await _loop()
		await _cooldown()
		for index: int in range(100):
			_quiet_waits.append(RUNNER.wait(self, 5.0, RUNNER.CLOCK_REAL))
		await get_tree().process_frame
		var before: int = _objects_made()
		for frame: int in range(10):
			await get_tree().process_frame
		_lines.append("juice_waits objects_made=%d" % (_objects_made() - before))
		print("\n".join(_lines))
		get_tree().quit()


	# A pass of 0.3 seconds and 0.09 between two of them: neither falls on the edge of a frame.
	func _loop() -> void:
		var player: Node = PLAYER.new()
		var steps: Array[Dictionary] = [{"verb": "emit_signal", "label": "first", "seconds": 0.3}, {"verb": "pause", "seconds": 0.3}]
		player.steps = steps
		player.loop = true
		player.loop_wait = 0.09
		add_child(player)
		var asked: Dictionary = _now()
		player.play(1.0)
		for pass_number: int in range(1, 6):
			if pass_number > 1:
				await player.on_feedbacks_started
				_say("loop_%d" % pass_number, 0.39, asked, RUNNER.CLOCK_REAL)
				asked = _now()
			for frame: int in range(9):
				await get_tree().process_frame
			_lines.append("juice_loop pass=%d progress=%.4f" % [pass_number, player.feedback_progress("first")])
		player.stop()


	# Asks to play every frame: refused until the cooldown is over.
	func _cooldown() -> void:
		var player: Node = PLAYER.new()
		var steps: Array[Dictionary] = [{"verb": "emit_signal", "label": "one"}]
		player.steps = steps
		player.cooldown = 0.5
		add_child(player)
		var plays: Array[int] = [0]
		player.on_feedbacks_started.connect(func(_strength: float) -> void: plays[0] += 1)
		Engine.time_scale = 3.0
		var before: int = Time.get_ticks_usec()
		player.play(1.0)
		var asked_frame: int = Engine.get_process_frames()
		while plays[0] < 2:
			await get_tree().process_frame
			player.play(1.0)
		_print("cooldown", 0.5, 0.5 - (Time.get_ticks_usec() - before) / 1000000.0, asked_frame)
		Engine.time_scale = 1.0


	# An object's id holds the running number the engine gave it above the 24 bits of its slot.
	func _objects_made() -> int:
		return (RefCounted.new().get_instance_id() & 0x7FFFFFFFFFFFFFFF) >> 24


	func _ask(when: String) -> void:
		_when = when
		_open += 3
		_wait("game", 0.5, RUNNER.CLOCK_GAME)
		_wait("real", 0.5, RUNNER.CLOCK_REAL)
		_wait("real_long", 0.8, RUNNER.CLOCK_REAL)
		_play("card_game", 0.5, RUNNER.CLOCK_GAME)
		_play("card_real", 0.5, RUNNER.CLOCK_REAL)
		_repeat("repeat_game", RUNNER.CLOCK_GAME)
		_repeat("repeat_real", RUNNER.CLOCK_REAL)


	func _wait(which: String, seconds: float, clock: String) -> void:
		var asked: Dictionary = _now()
		await RUNNER.wait(self, seconds, clock)
		_say(which, seconds, asked, clock)
		_open -= 1


	func _repeat(which: String, clock: String) -> void:
		_open += 1
		var asked: Dictionary = _now()
		var watch: RefCounted = RUNNER.stopwatch(self, clock)
		for pass_index: int in [1, 2]:
			await watch.until(pass_index * 0.25)
			_say("%s_%d" % [which, pass_index], pass_index * 0.25, asked, clock)
		_open -= 1


	func _play(which: String, delay: float, clock: String) -> void:
		_open += 1
		var player: Node = PLAYER.new()
		var steps: Array[Dictionary] = [{"verb": "emit_signal", "label": which, "delay": delay, "clock": clock}]
		player.steps = steps
		add_child(player)
		var asked: Dictionary = _now()
		player.on_feedback_started.connect(func(_label: String) -> void:
			_say(which, delay, asked, clock)
			_open -= 1)
		player.play(1.0)


	func _now() -> Dictionary:
		return {"usec": Time.get_ticks_usec(), "stopped": _stopped, "frame": Engine.get_process_frames()}


	func _say(which: String, seconds: float, asked: Dictionary, clock: String) -> void:
		var counted: int = Time.get_ticks_usec() - asked.usec - (0 if clock == RUNNER.CLOCK_REAL else _stopped - asked.stopped)
		_print(which, seconds, seconds - counted / 1000000.0, asked.frame)


	func _print(which: String, seconds: float, early: float, asked_frame: int) -> void:
		_lines.append("juice_waits %s %s asked=%.2f early=%.4f frames=%d" % [_when, which, seconds, early, Engine.get_process_frames() - asked_frame])

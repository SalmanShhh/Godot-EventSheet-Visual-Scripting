# Godot EventSheets - what juice_repeat_timing_test runs in a process of its own, because a wait needs a scene tree.
#
# Several waits open at once after a long first frame: plain ones, delayed cards and a repeating card, on the game clock
# and the real clock, asked for in _ready of the first scene, again from a physics step and again from _process. One
# line says how each ended:
#   juice_waits <when> <which> asked=<seconds> took=<seconds> frames=<process frames>
# Then a looping Juice Player says how far its first card is, nine frames after each pass began:
#   juice_loop pass=<number> progress=<0 to 1>
# and the last lines say how many objects 100 open waits made in ten frames, and how long the longest frame was, which
# is how late a wait may be in a normal run. `-- slow=<msec>` makes every frame take at least that long.
extends SceneTree

const RUNNER := preload("res://eventsheet_addons/juice/moment_runner.gd")
const PLAYER := preload("res://eventsheet_addons/juice/juice_player.gd")


func _initialize() -> void:
	root.add_child(Waits.new())


class Waits extends Node:

	const LOAD_MSEC: int = 300
	const STOP_FRAMES: int = 6

	var _asked_usec: int = 0
	var _asked_frame: int = 0
	var _when: String = ""
	var _open: int = 0
	var _steps: int = -1
	var _stopped_at: int = -1
	var _last_frame_usec: int = 0
	var _longest_usec: int = 0
	var _slow_msec: int = 0
	var _quiet_waits: Array = []


	func _enter_tree() -> void:
		OS.delay_msec(LOAD_MSEC)
		for argument: String in OS.get_cmdline_user_args():
			_slow_msec = int(argument.trim_prefix("slow="))


	func _ready() -> void:
		_last_frame_usec = Time.get_ticks_usec()
		get_tree().process_frame.connect(_on_frame)
		_ask("ready")
		# The rest of the scene is still loading while the waits are open.
		OS.delay_msec(50)


	func _on_frame() -> void:
		var now: int = Time.get_ticks_usec()
		_longest_usec = maxi(_longest_usec, now - _last_frame_usec)
		_last_frame_usec = now
		if _stopped_at >= 0 and Engine.get_process_frames() >= _stopped_at + STOP_FRAMES:
			Engine.time_scale = 1.0
			_stopped_at = -1


	func _process(_delta: float) -> void:
		OS.delay_msec(_slow_msec)
		if _when == "physics" and _open == 0:
			_ask("process")


	func _physics_process(_delta: float) -> void:
		if _open > 0 or _when == "":
			if _steps >= 0:
				_steps += 1
				# A hit stop and a slow physics step while the waits of the second round are open.
				if _steps == 5:
					OS.delay_msec(150)
					Engine.time_scale = 0.0
					_stopped_at = Engine.get_process_frames()
			return
		if _when == "ready":
			_steps = 0
			_ask("physics")
		elif _when == "process":
			_when = "loop"
			_open += 1
			_loop()


	func _loop() -> void:
		var player: Node = PLAYER.new()
		var steps: Array[Dictionary] = [{"verb": "signal", "label": "first", "seconds": 0.3}, {"verb": "pause", "seconds": 0.3}]
		player.steps = steps
		player.loop = true
		player.loop_times = 2
		player.loop_wait = 0.1
		add_child(player)
		player.play(1.0)
		for pass_number: int in [1, 2]:
			if pass_number > 1:
				await player.on_feedbacks_started
			for frame: int in range(9):
				await get_tree().process_frame
			print("juice_loop pass=%d progress=%.4f" % [pass_number, player.feedback_progress("first")])
		player.stop()
		for index: int in range(100):
			_quiet_waits.append(RUNNER.wait(self, 5.0, RUNNER.CLOCK_REAL))
		await get_tree().process_frame
		var before: int = _objects_made()
		for frame: int in range(10):
			await get_tree().process_frame
		print("juice_waits objects_made=%d" % (_objects_made() - before))
		print("juice_waits longest_frame=%.4f" % (_longest_usec / 1000000.0))
		get_tree().quit()


	# An object's id holds the running number the engine gave it above the 24 bits of its slot.
	func _objects_made() -> int:
		return (RefCounted.new().get_instance_id() & 0x7FFFFFFFFFFFFFFF) >> 24


	func _ask(when: String) -> void:
		_when = when
		_asked_usec = Time.get_ticks_usec()
		_asked_frame = Engine.get_process_frames()
		_wait("game", 0.5, RUNNER.CLOCK_GAME)
		_wait("real", 0.5, RUNNER.CLOCK_REAL)
		_wait("real_long", 0.8, RUNNER.CLOCK_REAL)
		_play([
			{"verb": "signal", "label": "card_game", "delay": 0.5},
			{"verb": "signal", "label": "card_real", "delay": 0.5, "clock": "real"},
		], {"card_game": 0.5, "card_real": 0.5})
		_repeat("repeat_game", RUNNER.CLOCK_GAME)
		_repeat("repeat_real", RUNNER.CLOCK_REAL)


	func _wait(which: String, seconds: float, clock: String) -> void:
		_open += 1
		await RUNNER.wait(self, seconds, clock)
		_ended(which, seconds)


	func _repeat(which: String, clock: String) -> void:
		_open += 2
		var watch: RefCounted = RUNNER.stopwatch(self, clock)
		for pass_index: int in [1, 2]:
			await watch.until(pass_index * 0.25)
			_ended("%s_%d" % [which, pass_index], pass_index * 0.25)


	func _play(steps: Array[Dictionary], lengths: Dictionary) -> void:
		var player: Node = PLAYER.new()
		player.steps = steps
		add_child(player)
		_open += steps.size()
		player.on_feedback_started.connect(func(label: String) -> void: _ended(label, lengths[label]))
		player.play(1.0)


	func _ended(which: String, seconds: float) -> void:
		_open -= 1
		print("juice_waits %s %s asked=%.2f took=%.4f frames=%d" % [_when, which, seconds,
			(Time.get_ticks_usec() - _asked_usec) / 1000000.0, Engine.get_process_frames() - _asked_frame])

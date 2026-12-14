# Godot EventSheets - what the Timer behavior does on a real clock, observed in a running scene.
#
# Run as its own process with `--fixed-fps 60` (every frame is exactly one sixtieth of a second, so a
# count of frames IS a time and nothing depends on how busy the machine is), or with `slow` as an
# argument, which runs the one scenario that needs a real long frame. Each scenario prints
# `timer_obs <name>=<value>` lines; `timer_clock_smoke_test.gd` holds the expected value of every
# line. Durations are chosen to land between two frames, never on one, so the same value comes out
# whatever the clock underneath is built on.
extends SceneTree

const PACK: String = "res://eventsheet_addons/timer/timer_behavior.gd"

var _frame: int = 0
var _lines: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	process_frame.connect(func() -> void: _frame += 1)
	if OS.get_cmdline_user_args().has("slow"):
		await _slow_frame()
	else:
		await _scenarios()
	for line: String in _lines:
		print("timer_obs %s" % line)
	print("timer_obs_done")
	quit(0)


func _obs(name: String, value: Variant) -> void:
	_lines.append("%s=%s" % [name, str(value)])


## A host with the behavior under it, both in the tree. `fired` collects the frame of each On Timer.
func _make(repeating: bool = false, duration: float = 1.0) -> Dictionary:
	var host: Node = Node.new()
	var clock: Node = (load(PACK) as GDScript).new()
	clock.set("repeating", repeating)
	clock.set("duration", duration)
	host.add_child(clock)
	root.add_child(host)
	var fired: Array[int] = []
	clock.connect("timer_finished", func() -> void: fired.append(_frame))
	return {"host": host, "clock": clock, "fired": fired}


func _skip(count: int) -> void:
	for _i in count:
		await process_frame


func _r(value: float) -> float:
	return snappedf(value, 0.01)


func _scenarios() -> void:
	await process_frame
	# A fresh clock.
	var a: Dictionary = _make()
	await _skip(5)
	_obs("fresh.running", a.clock.running)
	_obs("fresh.remaining", a.clock.remaining)
	_obs("fresh.fired", a.fired.size())

	# A one-shot of 0.52 s: fires once, about 32 frames in, then stops.
	var start: int = _frame
	a.clock.start_timer(0.52)
	await _skip(20)
	_obs("oneshot.running_midway", a.clock.running)
	_obs("oneshot.remaining_midway", _r(a.clock.remaining))
	_obs("oneshot.fired_midway", a.fired.size())
	await _skip(20)
	_obs("oneshot.fired", a.fired.size())
	_obs("oneshot.frames_to_fire", a.fired[0] - start if a.fired.size() > 0 else -1)
	_obs("oneshot.running_after", a.clock.running)
	_obs("oneshot.remaining_after_not_positive", a.clock.remaining <= 0.0)
	await _skip(60)
	_obs("oneshot.fired_later", a.fired.size())

	# Repeating 0.27 s: a beat every 17 frames or so, and the overshoot is dropped each time.
	var r: Dictionary = _make(true, 0.27)
	start = _frame
	r.clock.start_timer(0.27)
	await _skip(70)
	var gaps: Array[int] = []
	for i in r.fired.size():
		gaps.append(r.fired[i] - (start if i == 0 else r.fired[i - 1]))
	_obs("repeat.fired", r.fired.size())
	_obs("repeat.gaps", gaps)
	_obs("repeat.running", r.clock.running)
	r.clock.stop_timer()

	# Restarting a running clock replaces its countdown.
	var s: Dictionary = _make()
	start = _frame
	s.clock.start_timer(0.52)
	await _skip(15)
	s.clock.start_timer(0.52)
	await _skip(60)
	_obs("restart.fired", s.fired.size())
	_obs("restart.frames_to_fire", s.fired[0] - start if s.fired.size() > 0 else -1)

	# Stop: nothing fires, what was left stays readable, and a later start begins afresh.
	var t: Dictionary = _make()
	t.clock.start_timer(1.02)
	await _skip(30)
	t.clock.stop_timer()
	_obs("stop.running", t.clock.running)
	_obs("stop.remaining_kept", _r(t.clock.remaining))
	await _skip(90)
	_obs("stop.fired", t.fired.size())
	_obs("stop.remaining_later", _r(t.clock.remaining))
	start = _frame
	t.clock.start_timer(0.2)
	await _skip(30)
	_obs("stop.start_again_fired", t.fired.size())

	# Zero and negative seconds fire on the next frame, once.
	var z: Dictionary = _make()
	start = _frame
	z.clock.start_timer(0.0)
	await _skip(5)
	_obs("zero.fired", z.fired.size())
	_obs("zero.frames_to_fire", z.fired[0] - start if z.fired.size() > 0 else -1)
	_obs("zero.running", z.clock.running)
	var n: Dictionary = _make()
	start = _frame
	n.clock.start_timer(-1.0)
	await _skip(5)
	_obs("negative.fired", n.fired.size())
	_obs("negative.frames_to_fire", n.fired[0] - start if n.fired.size() > 0 else -1)

	# Starting again from inside On Timer, on a one-shot.
	var h: Dictionary = _make()
	var again: Array[int] = [0]
	h.clock.connect("timer_finished", func() -> void:
		again[0] += 1
		if again[0] == 1:
			h.clock.start_timer(0.3))
	h.clock.start_timer(0.2)
	await _skip(60)
	_obs("inside.oneshot_restart_fired", h.fired.size())
	_obs("inside.oneshot_restart_running", h.clock.running)

	# Stopping from inside On Timer, on a repeating clock.
	var k: Dictionary = _make(true, 0.2)
	k.clock.connect("timer_finished", func() -> void: k.clock.stop_timer())
	k.clock.start_timer(0.2)
	await _skip(60)
	_obs("inside.repeat_stop_fired", k.fired.size())
	_obs("inside.repeat_stop_running", k.clock.running)

	# A repeating clock whose duration changes while it runs takes the new one on the next beat.
	var d: Dictionary = _make(true, 0.27)
	start = _frame
	d.clock.start_timer(0.27)
	await _skip(10)
	d.clock.duration = 0.52
	await _skip(120)
	var dgaps: Array[int] = []
	for i in d.fired.size():
		dgaps.append(d.fired[i] - (start if i == 0 else d.fired[i - 1]))
	_obs("duration.gaps", dgaps)
	d.clock.stop_timer()

	# Writing the two read-write variables from a script.
	var w: Dictionary = _make()
	w.clock.start_timer(2.02)
	await _skip(10)
	w.clock.remaining = 0.25
	await _skip(30)
	_obs("write.remaining_down_fired", w.fired.size())
	var w2: Dictionary = _make()
	w2.clock.start_timer(2.02)
	await _skip(10)
	w2.clock.running = false
	await _skip(10)
	_obs("write.running_false_remaining", _r(w2.clock.remaining))
	await _skip(150)
	_obs("write.running_false_fired", w2.fired.size())
	var w3: Dictionary = _make()
	w3.clock.remaining = 0.2
	w3.clock.running = true
	await _skip(30)
	_obs("write.running_true_fired", w3.fired.size())
	var w4: Dictionary = _make()
	w4.clock.running = true
	await _skip(10)
	_obs("write.running_true_alone_fired", w4.fired.size())

	# Time scale: at twice the speed a 0.52 s clock takes about half the frames.
	var q: Dictionary = _make()
	Engine.time_scale = 2.0
	start = _frame
	q.clock.start_timer(0.52)
	await _skip(40)
	_obs("scale.frames_to_fire_at_2x", q.fired[0] - start if q.fired.size() > 0 else -1)
	Engine.time_scale = 1.0

	# Pause: a paused tree holds the countdown; an always-running host keeps it going.
	var p: Dictionary = _make()
	var pa: Dictionary = _make()
	pa.host.process_mode = Node.PROCESS_MODE_ALWAYS
	p.clock.start_timer(0.52)
	pa.clock.start_timer(0.52)
	paused = true
	await _skip(60)
	_obs("pause.normal_fired", p.fired.size())
	_obs("pause.always_fired", pa.fired.size())
	paused = false
	await _skip(40)
	_obs("pause.normal_fired_after_resume", p.fired.size())

	# Leaving the tree and coming back keeps the countdown where it was.
	var l: Dictionary = _make()
	start = _frame
	l.clock.start_timer(0.52)
	await _skip(10)
	root.remove_child(l.host)
	await _skip(60)
	_obs("tree.fired_while_out", l.fired.size())
	_obs("tree.remaining_while_out", _r(l.clock.remaining))
	root.add_child(l.host)
	await _skip(40)
	_obs("tree.fired_after_return", l.fired.size())
	_obs("tree.running_after_return", l.clock.running)

	# Freed while running: nothing fires, nothing complains.
	var f: Dictionary = _make()
	f.clock.start_timer(0.2)
	await _skip(3)
	f.host.free()
	await _skip(30)
	_obs("freed.fired", f.fired.size())


	# Started before the node is in the tree: it counts from the moment it enters.
	var loose: Node = (load(PACK) as GDScript).new()
	var loose_fired: Array[int] = [0]
	loose.connect("timer_finished", func() -> void: loose_fired[0] += 1)
	loose.call("start_timer", 0.2)
	_obs("early.running_before_tree", loose.running)
	_obs("early.remaining_before_tree", _r(loose.remaining))
	var loose_host: Node = Node.new()
	loose_host.add_child(loose)
	root.add_child(loose_host)
	await _skip(30)
	_obs("early.fired_after_entering", loose_fired[0])

	# The two options the Timer node gives for free.
	var ig: Dictionary = _make()
	ig.clock.ignore_time_scale = true
	Engine.time_scale = 2.0
	start = _frame
	ig.clock.start_timer(0.52)
	await _skip(40)
	_obs("scale.frames_to_fire_ignoring_scale", ig.fired[0] - start if ig.fired.size() > 0 else -1)
	Engine.time_scale = 1.0
	var ph: Dictionary = _make()
	ph.clock.run_on_physics = true
	start = _frame
	ph.clock.start_timer(0.52)
	await _skip(45)
	_obs("physics.fired", ph.fired.size())
	_obs("physics.frames_to_fire", ph.fired[0] - start if ph.fired.size() > 0 else -1)

	# The clock is a hidden child: it is not in the host's child list, and a copy keeps one.
	var hd: Dictionary = _make()
	hd.clock.start_timer(1.0)
	var inner: int = 0
	for child: Node in hd.clock.get_children(true):
		if child is Timer:
			inner += 1
	_obs("hidden.children_listed", hd.clock.get_child_count())
	_obs("hidden.timer_children", inner)
	var copy: Node = hd.clock.duplicate()
	hd.host.add_child(copy)
	copy.call("start_timer", 1.0)
	inner = 0
	for child: Node in copy.get_children(true):
		if child is Timer:
			inner += 1
	_obs("hidden.copy_timer_children", inner)

	# Saved state mid-countdown resumes in a new clock.
	var o: Dictionary = _make(true, 1.02)
	o.clock.start_timer(1.02)
	await _skip(30)
	var saved: Dictionary = o.clock.save_state()
	var o2: Dictionary = _make()
	o2.clock.load_state(saved)
	_obs("save.loaded_running", o2.clock.running)
	_obs("save.loaded_repeating", o2.clock.repeating)
	_obs("save.loaded_remaining", _r(o2.clock.remaining))
	await _skip(40)
	_obs("save.loaded_fired", o2.fired.size())
	_obs("save.saved_keys", ",".join(PackedStringArray(saved.keys())))


## One long frame on a repeating clock: it fires once for it, not once per missed beat.
func _slow_frame() -> void:
	await process_frame
	var c: Dictionary = _make(true, 0.05)
	c.clock.start_timer(0.05)
	await process_frame
	OS.delay_msec(400)
	await process_frame
	await process_frame
	_obs("slow.fired_after_long_frame", c.fired.size() <= 3)
	_obs("slow.fired_at_least_once", c.fired.size() >= 1)
	var before: int = c.fired.size()
	OS.delay_msec(400)
	await process_frame
	await process_frame
	_obs("slow.one_beat_per_long_frame", c.fired.size() - before <= 2)

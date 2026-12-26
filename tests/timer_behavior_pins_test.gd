# Godot EventSheets - what the Timer behavior holds still for a sheet, pinned without a main loop.
#
# The countdown itself is kept by a Timer node, which only counts in a running scene; that half
# (frames to fire, repeating, restart, pause, time scale, the tree) is pinned by
# `timer_clock_smoke_test.gd`. This file holds the half a sheet addresses and a bare node can show:
# the verbs and their ids, the trigger, the exported and read-write variables, what Start and Stop
# do to them, that nothing is counting while the node is out of the tree, and the saved state's
# shape. Each pin is a VALUE on a real node.
@tool
class_name TimerBehaviorPinsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PREFIX := "timer_behavior_pins_test"
const PACK := "res://eventsheet_addons/timer/timer_behavior.gd"


static func run() -> bool:
	var rows: Array = []
	var script: GDScript = load(PACK) as GDScript
	rows.append(["the pack loads", script != null, true])
	if script == null:
		return SUPPORT.pins(PREFIX, rows)
	var source: String = FileAccess.get_file_as_string(PACK)
	# The surface a sheet addresses: names, never counts.
	for needle: String in ["signal timer_finished", "@export var duration: float = 1.0", "@export var repeating: bool = false",
			"var remaining: float = 0.0:", "var running: bool = false:", "func start_timer(seconds: float) -> void:",
			"func stop_timer() -> void:", "@ace_name(\"On Timer\")", "@ace_name(\"Start Timer\")",
			"@ace_name(\"Stop Timer\")", "@ace_codegen_template(\"$TimerBehavior.start_timer({seconds})\")",
			"@ace_codegen_template(\"$TimerBehavior.stop_timer()\")", "@ace_expose_all(node)",
			"@export var ignore_time_scale: bool = false", "@export var run_on_physics: bool = false"]:
		rows.append(["the pack keeps %s" % needle, source.contains(needle), true])
	# The countdown is a Timer node's, not a per-frame script: nothing here may count by hand.
	rows.append(["the pack has no per-frame callback of its own", source.contains("func _process("), false])
	rows.append(["the pack counts on a Timer node", source.contains("Timer.new()"), true])
	rows.append(["the pack is not a tool script", source.contains("@tool"), false])

	# A fresh clock is stopped, and out of the tree it has no child clock yet.
	var clock: Node = script.new()
	rows.append(["a fresh clock is stopped", clock.get("running"), false])
	rows.append(["a fresh clock has nothing left", clock.get("remaining"), 0.0])
	rows.append(["a fresh clock lasts one second", clock.get("duration"), 1.0])
	rows.append(["a fresh clock is a one-shot", clock.get("repeating"), false])
	rows.append(["a fresh clock keeps real time off", clock.get("ignore_time_scale"), false])
	rows.append(["a fresh clock counts on drawn frames", clock.get("run_on_physics"), false])
	rows.append(["a fresh clock is not processing", clock.is_processing(), false])

	# Start sets all three, with or without a tree to count in.
	clock.start_timer(2.0)
	rows.append(["start sets the duration", clock.get("duration"), 2.0])
	rows.append(["start sets the time left", clock.get("remaining"), 2.0])
	rows.append(["start sets running", clock.get("running"), true])
	rows.append(["a clock outside the tree does not count", clock.get("remaining"), 2.0])

	# Stop keeps what was left; starting again replaces it.
	clock.stop_timer()
	rows.append(["stop clears running", clock.get("running"), false])
	rows.append(["stop keeps the seconds that were left", clock.get("remaining"), 2.0])
	clock.start_timer(5.0)
	clock.start_timer(3.0)
	rows.append(["starting again restarts the countdown", clock.get("remaining"), 3.0])
	clock.start_timer(0.0)
	rows.append(["a zero-second start is running", clock.get("running"), true])
	rows.append(["a zero-second start has nothing left", clock.get("remaining"), 0.0])

	# The two variables are writable by a script.
	clock.stop_timer()
	clock.set("remaining", 4.5)
	rows.append(["remaining can be written while stopped", clock.get("remaining"), 4.5])
	clock.set("running", true)
	rows.append(["running can be written on", clock.get("running"), true])
	clock.set("running", false)
	rows.append(["running can be written off", clock.get("running"), false])
	rows.append(["a write of off keeps the time left", clock.get("remaining"), 4.5])

	# Saved state: plain data, and a mid-countdown load resumes it.
	clock.start_timer(4.0)
	clock.set("repeating", true)
	var saved: Dictionary = clock.save_state()
	rows.append(["the saved state names its four values", ",".join(PackedStringArray(saved.keys())), "remaining,running,duration,repeating"])
	rows.append(["the saved time left", saved.get("remaining"), 4.0])
	var restored: Node = script.new()
	restored.load_state(saved)
	rows.append(["a loaded clock has the time left", restored.get("remaining"), 4.0])
	rows.append(["a loaded mid-countdown clock is running", restored.get("running"), true])
	rows.append(["a loaded clock keeps repeating", restored.get("repeating"), true])
	var stopped_clone: Node = script.new()
	stopped_clone.load_state({"remaining": 0.0, "running": false, "duration": 1.0, "repeating": false})
	rows.append(["a loaded stopped clock is not running", stopped_clone.get("running"), false])
	var untouched: Node = script.new()
	untouched.load_state({})
	rows.append(["an empty state changes nothing", untouched.get("duration"), 1.0])

	# A script that extends the behavior and calls super() in its own _ready is refused by Godot when
	# there is no _ready to call.
	var extending: GDScript = GDScript.new()
	extending.source_code = "extends TimerBehavior\n\n\nfunc _ready() -> void:\n\tsuper()\n"
	rows.append(["a script that calls super() in _ready loads", extending.reload(), OK])
	clock.free()
	restored.free()
	stopped_clone.free()
	untouched.free()
	return SUPPORT.pins(PREFIX, rows)

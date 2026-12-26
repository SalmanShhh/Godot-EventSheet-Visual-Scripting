# Godot EventSheets - the Timer behavior pinned on a running clock.
#
# `timer_clock_probe.gd` runs as a process of its own with a real main loop and a fixed 60 frames
# a second, builds Timer behaviors under real hosts and prints what each scenario saw: frames to
# fire, how often, what `remaining` and `running` read, what a pause, a time scale, leaving the
# tree, being started out of it or being freed does to the countdown. This test holds the expected value of every line. A
# value that moves is a change in how a clock a game relies on behaves, so it is changed here on
# purpose, with the reason beside it, and listed in the guide.
@tool
class_name TimerClockSmokeTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PROBE: String = "res://tests/timer_clock_probe.gd"

## What every scenario prints, line by line. Frames are sixtieths of a second.
const EXPECTED: Dictionary = {
	"fresh.running": "false",
	"fresh.remaining": "0.0",
	"fresh.fired": "0",
	"oneshot.running_midway": "true",
	"oneshot.remaining_midway": "0.19",
	"oneshot.fired_midway": "0",
	"oneshot.fired": "1",
	"oneshot.frames_to_fire": "31",
	"oneshot.running_after": "false",
	"oneshot.remaining_after_not_positive": "true",
	"oneshot.fired_later": "1",
	"repeat.fired": "4",
	"repeat.gaps": "[16, 17, 17, 17]",
	"repeat.running": "true",
	"restart.fired": "1",
	"restart.frames_to_fire": "46",
	"stop.running": "false",
	"stop.remaining_kept": "0.52",
	"stop.fired": "0",
	"stop.remaining_later": "0.52",
	"stop.start_again_fired": "1",
	"zero.fired": "1",
	"zero.frames_to_fire": "0",
	"zero.running": "false",
	"negative.fired": "1",
	"negative.frames_to_fire": "0",
	# Changed on purpose: a Start Timer made from inside On Timer on a one-shot now sticks (it used to be undone when the handler returned).
	"inside.oneshot_restart_fired": "2",
	"inside.oneshot_restart_running": "false",
	"inside.repeat_stop_fired": "1",
	"inside.repeat_stop_running": "false",
	"duration.gaps": "[16, 32, 32, 32]",
	"write.remaining_down_fired": "1",
	"write.running_false_remaining": "1.85",
	"write.running_false_fired": "0",
	# Changed on purpose: writing running = true starts the countdown (it used to do nothing while the clock was parked).
	"write.running_true_fired": "1",
	"write.running_true_alone_fired": "1",
	"scale.frames_to_fire_at_2x": "16",
	"pause.normal_fired": "0",
	"pause.always_fired": "1",
	"pause.normal_fired_after_resume": "1",
	"tree.fired_while_out": "0",
	"tree.remaining_while_out": "0.35",
	"tree.fired_after_return": "1",
	"tree.running_after_return": "false",
	"out.started_remaining": "0.52",
	"out.started_fired_while_out": "0",
	"out.started_remaining_after_return": "0.35",
	"out.started_fired": "1",
	"out.started_frames_to_fire": "31",
	"out.started_running_after": "false",
	"out.restarted_remaining": "0.52",
	"out.restarted_fired": "1",
	"out.restarted_frames_to_fire": "31",
	"out.twice_remaining_while_out": "0.35",
	"out.twice_fired": "1",
	"out.twice_frames_to_fire": "31",
	"out.reparent_remaining": "0.19",
	"out.reparent_fired": "1",
	"out.reparent_frames_to_fire": "31",
	"out.reparent_inside_fired": "1",
	"out.reparent_inside_running": "false",
	"out.stopped_remaining": "0.35",
	"out.stopped_fired": "0",
	"out.started_and_stopped_fired": "0",
	"out.started_and_stopped_remaining": "0.3",
	"out.repeat_gaps": "[16, 17, 17, 17]",
	"out.physics_fired": "1",
	"out.physics_frames_to_fire": "31",
	"out.paused_fired": "0",
	"out.paused_fired_after_resume": "1",
	"out.before_ready_fired_while_out": "0",
	"out.before_ready_fired": "1",
	"out.loaded_fired": "1",
	"freed.fired": "0",
	"early.running_before_tree": "true",
	"early.remaining_before_tree": "0.2",
	"early.fired_after_entering": "1",
	"scale.frames_to_fire_ignoring_scale": "31",
	"physics.fired": "1",
	"physics.frames_to_fire": "31",
	"hidden.children_listed": "0",
	"hidden.timer_children": "1",
	"hidden.copy_timer_children": "1",
	"save.loaded_running": "true",
	"save.loaded_repeating": "true",
	"save.loaded_remaining": "0.52",
	"save.loaded_fired": "1",
	"save.saved_keys": "remaining,running,duration,repeating",
}

## The one scenario that needs a real long frame, so it runs without the fixed frame rate.
const EXPECTED_SLOW: Dictionary = {
	"slow.fired_after_long_frame": "true",
	"slow.fired_at_least_once": "true",
	"slow.one_beat_per_long_frame": "true",
}


static func run() -> bool:
	var ok: bool = _compare("fixed", EXPECTED, _observe(["--fixed-fps", "60"], []))
	ok = _compare("slow", EXPECTED_SLOW, _observe([], ["--", "slow"])) and ok
	return ok


## Runs the probe and returns its `name=value` lines (empty when it printed none).
static func _observe(engine_args: Array, trailing: Array) -> Dictionary:
	var output: Array = []
	var arguments: PackedStringArray = PackedStringArray(["--headless", "--path",
		ProjectSettings.globalize_path("res://")])
	arguments.append_array(PackedStringArray(engine_args))
	arguments.append_array(PackedStringArray(["--script", PROBE]))
	arguments.append_array(PackedStringArray(trailing))
	OS.execute(OS.get_executable_path(), arguments, output, true)
	var seen: Dictionary = {}
	for chunk: Variant in output:
		for line: String in str(chunk).split("\n"):
			line = line.strip_edges()
			if line.begins_with("timer_obs ") and line.contains("="):
				var pair: String = line.trim_prefix("timer_obs ")
				var cut: int = pair.find("=")
				seen[pair.substr(0, cut)] = pair.substr(cut + 1)
			elif line == "timer_obs_done":
				seen["_done"] = "true"
	return seen


static func _compare(label: String, expected: Dictionary, seen: Dictionary) -> bool:
	var ok: bool = SUPPORT.check("timer_clock_smoke_test", "the %s probe ran to its end" % label, seen.get("_done", "false"), "true")
	if not ok:
		return false
	for key: String in expected:
		ok = SUPPORT.check("timer_clock_smoke_test", "%s: %s" % [label, key], seen.get(key, "<not printed>"), expected[key]) and ok
	return ok

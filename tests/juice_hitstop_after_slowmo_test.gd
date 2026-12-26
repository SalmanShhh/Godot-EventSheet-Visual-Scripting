# Godot EventSheets - a hitstop once a slowmo has ended.
#
# THE ONE THING THIS FILE IS ABOUT: a hitstop lets go of the slowmo it held, and of nothing else. A slowmo that has
# ended leaves its finished tween behind, and Godot reports an error when a finished tween is played. The freeze and
# the slowmo need a scene tree, so juice_hitstop_probe.gd plays both packs in a process of its own.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")

const TEST_NAME: String = "juice_hitstop_after_slowmo"
const PROBE: String = "res://tests/juice_hitstop_probe.gd"
const PREFIX: String = "juice_hitstop_probe "

## What the probe says of each pack, in order.
const MOMENTS: PackedStringArray = [
	"as a slowmo ends: slowed=false frozen=false running=false",
	"after a finished slowmo: slowed=false frozen=false running=false",
	"frozen inside a slowmo: slowed=true frozen=true running=false",
	"let go inside a slowmo: slowed=true frozen=false running=true",
	"slowmo ended: slowed=false frozen=false running=false",
]


static func run() -> bool:
	var output: Array = []
	OS.execute(OS.get_executable_path(), PackedStringArray(["--headless", "--audio-driver", "Dummy", "--path",
		ProjectSettings.globalize_path("res://"), "--script", PROBE]), output, true)
	var said: PackedStringArray = PackedStringArray()
	var wrong: PackedStringArray = PackedStringArray()
	for line: String in "\n".join(output).split("\n"):
		if line.begins_with(PREFIX):
			said.append(line.trim_prefix(PREFIX).strip_edges())
		elif line.contains("Tween") or line.contains("SCRIPT ERROR"):
			wrong.append(line.strip_edges())
	var expected: PackedStringArray = PackedStringArray()
	for pack: String in ["2D", "3D"]:
		for moment: String in MOMENTS:
			expected.append("%s %s" % [pack, moment])
	expected.append("finished")
	return SUPPORT.pins(TEST_NAME, [
		["no finished tween is played", "\n".join(wrong), ""],
		["a slowmo is held through the freeze, then goes on to its end", "\n".join(said), "\n".join(expected)],
	])

# What the game starters promise, read off the script each one writes: the knobs a user may change are
# the only exported values, the values a starter keeps for itself are not, and the lines that make each
# promise true are there. A starter also reopens as the sheet it was made from, byte for byte.
@tool
class_name StarterPromisesTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME: String = "starter_promises"
const TEMPLATES := preload("res://addons/eventsheet/editor/dock/starter_templates.gd")


static func run() -> bool:
	var rows: Array = []
	var promised: Dictionary = {
		1: {"knobs": ["speed", "jump_velocity", "coyote_time"], "lines": ["get_gravity() * delta", "coyote_left = coyote_time", "velocity.y = jump_velocity", "* speed"]},
		2: {"knobs": ["speed"], "lines": ["* speed", "move_and_slide()"]},
		26: {"knobs": ["base_chance", "pity_step", "pity_cap"], "lines": ["pity >= pity_cap"]},
		27: {"knobs": ["target", "sight_range", "detect_rate", "calm_rate"], "lines": ["var state: State = State.PATROLLING", "target.get(\"is_hidden\") == true"]},
		28: {"knobs": ["max_hp", "invulnerable_time"], "lines": ["hp = max_hp", "invulnerable = true", "hp = maxf(hp - amount, 0.0)"]},
		29: {"knobs": ["mission_time", "time_label"], "lines": ["@export var time_label: Label", "mission_time_left = mission_time"]},
	}
	var export_line: RegEx = RegEx.create_from_string("(?m)^@export var (\\w+)")
	for id: int in promised:
		var output: String = str(EventSheetCompiler.echo(TEMPLATES.build_starter(id), true, true, true).get("output", ""))
		var knobs: Array = []
		for hit: RegExMatch in export_line.search_all(output):
			knobs.append(hit.get_string(1))
		rows.append(["starter %d exports its knobs and nothing else" % id, knobs, promised[id]["knobs"]])
		for line: String in promised[id]["lines"]:
			rows.append(["starter %d writes %s" % [id, line], output.contains(line), true])
		var path: String = SUPPORT.own_path("starter_promises_%d.gd" % id)
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		file.store_string(output)
		file.close()
		var reopened: EventSheetResource = EventSheetGDScriptImporter.new().import_external(path)
		rows.append(["starter %d reopens as it was written" % id,
			str(EventSheetCompiler.echo(reopened, true, true, true).get("output", "")), output])
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return SUPPORT.pins(TEST_NAME, rows)

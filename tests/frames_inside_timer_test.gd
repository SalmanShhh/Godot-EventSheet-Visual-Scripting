# EventForge - nothing the plugin starts from a scene tree timer makes Godot run frames inside it.
#
# Godot goes through its list of SceneTreeTimers while it emits their `timeout`. A call that shows the
# progress window (a reimport, a save, Play) runs whole frames before it returns, and those go through the
# same list and take the timer out of it. Godot then takes it out a second time, and the editor closes on
# damaged memory, at once or a little later. Awaiting the next `process_frame` first is safe.
# The suite has no running editor, so the rule is read off the source: a function connected to a timer may
# reach such a call, itself or through functions of its own file, only after that await.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "frames_inside_timer_test"
const FOLDERS: Array[String] = ["res://addons/eventforge", "res://addons/eventsheet"]
## The editor's calls that show the progress window and return only after frames of their own.
const RUNS_FRAMES: Array[String] = [".reimport_files(", ".save_scene(", ".save_scene_as(", ".save_all_scenes(",
	".play_main_scene(", ".play_current_scene(", ".play_custom_scene(", ".open_scene_from_path(", ".reload_scene_from_path("]
const NEXT_FRAME := "process_frame"


static func run() -> bool:
	var found: PackedStringArray = PackedStringArray()
	var handlers: Array[int] = [0]
	for folder: String in FOLDERS:
		_read_folder(folder, found, handlers)
	var direct: String = "func a() -> void:\n\tt.create_timer(1.0).timeout.connect(_due)\n\n\nfunc _due() -> void:\n\t%s_work()\n\n\nfunc _work() -> void:\n\tfiles.reimport_files(paths)\n"
	return SUPPORT.pins(TEST_NAME, [
		["a reimport reached from a timer is found", offenders(direct % "", handlers), PackedStringArray(["_due"])],
		["one that waits for the next frame first is fine", offenders(direct % "await get_tree().process_frame\n\t", handlers), PackedStringArray()],
		["the plugin has functions on timers to read", handlers[0] > 8, true],
		["none of them runs frames inside its timer", found, PackedStringArray()],
	])


static func _read_folder(folder: String, found: PackedStringArray, handlers: Array[int]) -> void:
	for file_name: String in DirAccess.get_files_at(folder):
		if file_name.get_extension() == "gd":
			for handler: String in offenders(FileAccess.get_file_as_string(folder.path_join(file_name)), handlers):
				found.append("%s %s" % [folder.path_join(file_name), handler])
	for child: String in DirAccess.get_directories_at(folder):
		_read_folder(folder.path_join(child), found, handlers)


## The functions of `source` connected to a scene tree timer that run frames inside it. `handlers` counts
## the functions looked at.
static func offenders(source: String, handlers: Array[int]) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not source.contains("create_timer("):
		return out
	var bodies: Dictionary = {}
	for part: String in ("\n" + source).split("\nfunc ").slice(1):
		bodies[part.get_slice("(", 0).strip_edges()] = part.get_slice("\n\n\n", 0)
	var connected: RegEx = RegEx.create_from_string("create_timer\\([^\\n]*\\)\\.timeout\\.connect\\((\\w+)")
	for link: RegExMatch in connected.search_all(source):
		var handler: String = link.get_string(1)
		if bodies.has(handler):
			handlers[0] += 1
			if runs_frames(handler, bodies, {}):
				out.append(handler)
	return out


## True when `named` reaches a call that runs frames before it has waited for the next frame.
static func runs_frames(named: String, bodies: Dictionary, seen: Dictionary) -> bool:
	seen[named] = true
	for line: String in str(bodies[named]).split("\n").slice(1):
		var code: String = line.strip_edges()
		if code.begins_with("#"):
			continue
		if code.begins_with("await ") and code.contains(NEXT_FRAME):
			return false
		if RUNS_FRAMES.any(func(call: String) -> bool: return code.contains(call) and not code.contains(".bind(")):
			return true
		for other: String in bodies:
			if not seen.has(other) and code.contains(other + "(") and not code.contains("." + other + "(") and runs_frames(other, bodies, seen):
				return true
	return false

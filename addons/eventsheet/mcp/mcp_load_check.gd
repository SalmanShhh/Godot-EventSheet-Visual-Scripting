# Godot EventSheets - MCP server: whether Godot loads a script text that has not been written yet.
#
# The verdict is Godot's own, given by a second Godot (run_load_check.gd says why it is a second one), so
# nothing here can call a script fine that the game then refuses to run. One ask takes a fraction of a
# second. An ask that gets no answer is said to have none: the callers write nothing then.
@tool
extends RefCounted

const RUNNER := "addons/eventsheet/mcp/run_load_check.gd"
const MARK := "eventsheets-load-check"
## Past this the second Godot is stopped and the ask has no answer.
const WAIT_MSEC := 60000


## One list of {line, message, file} for each of `texts`, read as the script at `path` (empty = it
## loads), or an empty Array when Godot could not be asked.
static func ask(path: String, texts: Array) -> Array:
	var folder: String = ProjectSettings.globalize_path("user://eventsheets_load_check_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return []
	var file: FileAccess = FileAccess.open(folder.path_join("ask.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"path": path, "texts": texts}))
		file.close()
		_run(folder)
	var answer: Variant = null
	if FileAccess.file_exists(folder.path_join("answer.json")):
		answer = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("answer.json")))
	for left: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(left))
	DirAccess.remove_absolute(folder)
	return answer as Array if answer is Array and (answer as Array).size() == texts.size() else []


## Runs the second Godot on `folder` and waits for it. Its log goes into the folder too, so it never
## pushes one of the game's own logs out of user://logs.
static func _run(folder: String) -> void:
	var process: int = OS.create_process(OS.get_executable_path(), PackedStringArray([
		"--headless", "--quiet", "--log-file", folder.path_join("check.log"),
		"--path", ProjectSettings.globalize_path("res://"),
		"--check-only", "--script", RUNNER, "--", MARK, folder]))
	if process <= 0:
		return
	var started: int = Time.get_ticks_msec()
	while OS.is_process_running(process):
		if Time.get_ticks_msec() - started > WAIT_MSEC:
			OS.kill(process)
			return
		OS.delay_msec(10)


## The first of `problems` in words, with the line of `text` it names.
static func words(problems: Array, path: String, text: String) -> String:
	if problems.is_empty():
		return ""
	var first: Dictionary = problems[0]
	var number: int = int(first.get("line", 0))
	var message: String = str(first.get("message", ""))
	var file: String = str(first.get("file", path))
	if file != path and not file.is_empty():
		return "%s, which it uses, does not load: line %d: %s" % [file, number, message]
	var lines: PackedStringArray = text.split("\n")
	if number < 1 or number > lines.size():
		return message
	return "line %d, `%s`: %s" % [number, lines[number - 1].strip_edges(), message]

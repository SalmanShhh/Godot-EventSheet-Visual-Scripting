# Godot EventSheets - MCP server: asks Godot, in a process of its own, whether a script would load.
#
# mcp_load_check.gd starts it, on a text that has not been written yet:
#
#   <godot> --headless --quiet --path <project> --check-only --script <this file> -- eventsheets-load-check <folder>
#
# <folder>/ask.json holds {"path": the script's own res:// path, "texts": [text, ...]}; the answer goes
# to <folder>/answer.json as one [{line, message, file}] list per text, empty for a text that loads.
#
# WHY A PROCESS OF ITS OWN. A script is judged as the file it will be: its class_name, its own name used
# as a type, and other scripts that hand it back all depend on the path it has. Giving a script that path
# registers it in Godot's script cache, and a refused one prints its errors - in the running editor that
# is the person's open script and their Output. Here both go away with the process, which also reads the
# project's class list fresh.
#
# WHY IN `_static_init`. With --check-only Godot loads this script and leaves: the project's autoloads
# are never started, so asking runs none of the game.
@tool
extends SceneTree

const MARK := "eventsheets-load-check"


## Hears what Godot says while a script loads: the only place its line and its words ever go.
class Ear extends Logger:
	var heard: Array = []

	func _log_error(function: String, file: String, line: int, code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_SCRIPT and function == "GDScript::reload":
			heard.append({"line": line, "message": code, "file": file})


static func _static_init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.size() < 2 or arguments[0] != MARK:
		return
	var folder: String = arguments[1]
	var asked: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("ask.json")))
	if not (asked is Dictionary):
		return
	var answers: Array = []
	for text: Variant in (asked as Dictionary).get("texts", []):
		answers.append(problems(str(text), str((asked as Dictionary).get("path", ""))))
	var file: FileAccess = FileAccess.open(folder.path_join("answer.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(answers))
		file.close()


## What stops `text` loading as the script at `path`: [{line, message, file}], empty when it loads.
##
## The probe carries the compiled spelling of the path (`.gdc`), which Godot counts as the same script:
## the class_name is the file's own, and its cached copy is never touched.
static func problems(text: String, path: String) -> Array:
	var ear: Ear = Ear.new()
	var probe: GDScript = GDScript.new()
	var spelled: String = path.get_basename() + ".gdc"
	probe.resource_path = spelled
	probe.source_code = text
	OS.add_logger(ear)
	var verdict: Error = probe.reload(true)
	OS.remove_logger(ear)
	probe.resource_path = ""
	if verdict == OK:
		return []
	return blocking(ear.heard, spelled, path, verdict)


## The entries of `heard` that really stop the script. Godot looks an autoload's name up in the running
## game, and none is running here, so a name the project lists as an autoload is not a problem - nor is a
## script that only failed because one it uses names an autoload.
static func blocking(heard: Array, spelled: String, path: String, verdict: Error) -> Array:
	var found: Array = []
	var excused: bool = false
	for entry: Dictionary in heard:
		var message: String = str(entry.get("message", ""))
		if message.begins_with("Compile Error: Identifier not found: ") \
				and ProjectSettings.has_setting("autoload/%s" % message.get_slice(": ", 2)):
			excused = true
			continue
		if message.begins_with("Compile Error: Failed to compile depended scripts"):
			continue
		var file: String = path if str(entry.get("file", "")) == spelled else str(entry.get("file", ""))
		found.append({"line": int(entry.get("line", 0)), "file": file,
			"message": message.trim_prefix("Parse Error: ").trim_prefix("Compile Error: ")})
	if found.is_empty() and not (excused and verdict == ERR_COMPILATION_FAILED):
		found.append({"line": 0, "file": path, "message": error_string(verdict)})
	return found

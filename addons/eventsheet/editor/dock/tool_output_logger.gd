@tool
extends Logger

# Listens to the editor's own output for the length of one tool run. A tool's prints and its script
# errors reach every attached Logger as they happen, so Output no longer depends on a log file the
# editor does not write. Attach it with `OS.add_logger` just before the run and ALWAYS remove it
# after (`capture` below does both, also when the callable fails). Calls can arrive from another
# thread, so every write goes through the mutex.

## What the run printed, one entry per line, blank lines dropped. Script errors are written in the
## same list as "Error: <message> (<file>:<line>)" so Output shows them in order with the prints.
var lines: PackedStringArray = PackedStringArray()

## The script errors alone, as {message, file, line}, so a caller can tie each to the event whose
## code raised it when the line is known.
var errors: Array[Dictionary] = []

var _mutex: Mutex = Mutex.new()


func _log_message(message: String, _error: bool) -> void:
	_mutex.lock()
	for line: String in message.split("\n"):
		if not line.strip_edges().is_empty():
			lines.append(line)
	_mutex.unlock()


func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	var message: String = rationale if not rationale.is_empty() else code
	# An error a script raises with push_error is reported where the ENGINE wrote it; the line a reader wants
	# is the one in the script, which is the first frame of the backtrace.
	var where_file: String = file
	var where_line: int = line
	for backtrace: ScriptBacktrace in script_backtraces:
		if backtrace != null and backtrace.get_frame_count() > 0:
			where_file = backtrace.get_frame_file(0)
			where_line = backtrace.get_frame_line(0)
			break
	_mutex.lock()
	errors.append({"message": message, "file": where_file, "line": where_line})
	lines.append("Error: %s (%s:%d)" % [message, where_file.get_file(), where_line])
	_mutex.unlock()


## Runs `work` with a fresh logger attached and returns the logger once `work` has returned. The
## logger is detached again whether or not the work raised errors (a failing tool must not leave an
## open listener behind).
static func capture(work: Callable) -> Object:
	var listener: Object = (load("res://addons/eventsheet/editor/dock/tool_output_logger.gd") as GDScript).new()
	OS.add_logger(listener)
	work.call()
	OS.remove_logger(listener)
	return listener

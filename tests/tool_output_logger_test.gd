@tool
extends RefCounted

# Output listens while a tool runs: a Logger is attached for the run and removed after, so a tool's
# prints and errors reach Output without reading any log file. The probe is a real script run for
# real, not lines filled in by the test.

const SUPPORT := preload("res://tests/support.gd")
const P := "tool_output_logger_test"
const LOGGER_PATH := "res://addons/eventsheet/editor/dock/tool_output_logger.gd"


static func run() -> bool:
	var path: String = SUPPORT.own_path("tool_output_probe.gd")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("extends RefCounted\n\n\nfunc _run() -> void:\n\tprint(\"hello from the tool\")\n\tpush_error(\"the tool broke\")\n")
	file.close()
	var script: GDScript = load(path) as GDScript
	var instance: Object = script.new()
	var listener: Object = load(LOGGER_PATH).capture(func() -> void:
		instance.call("_run"))
	var shown: String = "\n".join(listener.lines)
	var again: Object = load(LOGGER_PATH).capture(func() -> void:
		pass)
	return SUPPORT.pins(P, [
		["a print is captured", shown.contains("hello from the tool"), true],
		["an error is captured with its words", shown.contains("Error: the tool broke"), true],
		["the error is listed alone with its words", str(listener.errors[0].get("message", "")), "the tool broke"],
		["a run that prints nothing captures nothing", again.lines.size(), 0],
	])

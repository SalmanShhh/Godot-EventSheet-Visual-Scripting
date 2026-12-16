# EventSheets - an error a tool raises while it runs is tied to the row whose code raised it.
#
# The tool is compiled from a sheet and run for real, with the same Logger Run now attaches, so the line
# the error names is a line of the file the compiler wrote; the source map then says which event holds it.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "tool_errors_tied_to_events_test"
const LOGGER_PATH := "res://addons/eventsheet/editor/dock/tool_output_logger.gd"


static func _event(code: String) -> EventRow:
	var event: EventRow = EventRow.new()
	var action: RawCodeRow = RawCodeRow.new()
	action.code = code
	event.actions.append(action)
	return event


## Compiles `sheet`, runs `entry` on a fresh instance under the Logger, and answers what the tie says.
static func _run_and_tie(sheet: EventSheetResource, file_name: String, entry: String) -> Dictionary:
	var path: String = SUPPORT.own_path(file_name)
	var made: Dictionary = EventSheetCompiler.compile(sheet, path)
	var script: GDScript = ResourceLoader.load(path, "GDScript", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	var instance: Object = script.new()
	var listener: Object = load(LOGGER_PATH).capture(func() -> void:
		instance.call(entry))
	var source_map: Array = made.get("source_map", [])
	var line: int = int(listener.errors[0].get("line", 0)) if not listener.errors.is_empty() else 0
	var tied: PackedStringArray = EventSheetEditorToolBar.tie_errors_to_events(listener.lines, listener.errors, path, sheet, source_map)
	if instance is Node:
		(instance as Node).free()
	return {"errors": listener.errors.size(), "line": line, "text": "\n".join(tied),
		"where": EventSheetEditorToolBar.where_for_line(sheet, source_map, line),
		"elsewhere": EventSheetEditorToolBar.where_for_line(sheet, source_map, 9999)}


static func run() -> bool:
	var in_event: EventSheetResource = EventSheetResource.new()
	in_event.host_class = "Node"
	var ready: EventRow = _event("print(\"fine\")")
	ready.trigger_provider_id = "Core"
	ready.trigger_id = "OnReady"
	in_event.events.append(ready)
	var broken: EventRow = _event("push_error(\"boom\")")
	broken.trigger_provider_id = "Core"
	broken.trigger_id = "OnReady"
	in_event.events.append(broken)
	var event_run: Dictionary = _run_and_tie(in_event, "tied_event.gd", "_ready")
	var in_function: EventSheetResource = EventSheetResource.new()
	in_function.host_class = "RefCounted"
	var chore: EventFunction = EventFunction.new()
	chore.function_name = "_run"
	chore.events.append(_event("print(\"fine\")"))
	chore.events.append(_event("push_error(\"boom\")"))
	in_function.functions.append(chore)
	var function_run: Dictionary = _run_and_tie(in_function, "tied_function.gd", "_run")
	return SUPPORT.pins(P, [
		["an event's run raised one error", event_run["errors"], 1],
		["the error says which event", event_run["where"], "in event 2"],
		["and the Output line carries it", str(event_run["text"]).contains(" - %s" % event_run["where"]), true],
		["a function's run raised one error", function_run["errors"], 1],
		["the error in a function's event names the function", function_run["where"], "in function _run"],
		["and the Output line carries it", str(function_run["text"]).contains("Error: boom (tied_function.gd:%d) - in function _run" % int(function_run["line"])), true],
		["a line the map does not hold is nowhere", function_run["elsewhere"], ""],
		["a print stays as it was", str(function_run["text"]).contains("fine"), true],
	])

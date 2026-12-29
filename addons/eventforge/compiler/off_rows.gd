# EventForge - the rows that are off in a sheet that is its own .gd.
#
# A .tres sheet holds a row that is off as the row it is. A script has only its lines, so an event stands
# behind a false guard, an action behind OFF_CELL_PREFIX, a comment behind it too, and a group says so in its
# header. No class_name and no state: the compiler loads this by path.
@tool
extends RefCounted


## Writes an action that is off as the lines it would run, each behind OFF_CELL_PREFIX: comments,
## so it never runs, and the lift reads them back as the same action, off.
static func write_action(action: ACEAction, node_target: String, host: String, indent: String, lines: PackedStringArray, source_map: Array) -> void:
	var switched_on: ACEAction = action.duplicate() as ACEAction
	switched_on.enabled = true
	var code: String = EventSheetActionCodegen.generate_action(switched_on, node_target, host)
	if code.is_empty():
		return
	var code_lines: PackedStringArray = code.split("\n")
	if action.is_awaited or action.await_call:
		code_lines[code_lines.size() - 1] = "await %s" % code_lines[code_lines.size() - 1]
	code_lines[code_lines.size() - 1] += EventSheetCompiler.action_note_suffix(action)
	var start: int = lines.size() + 1
	lines.append_array(action.note_above_lines(indent))
	for code_line: String in code_lines:
		lines.append(indent + EventSheetCompiler.OFF_CELL_PREFIX + code_line)
	source_map.append({"uid": str(action.get_instance_id()), "start": start, "end": lines.size(), "kind": "action"})


## Puts the lines from `from` on, written at `indent` as a row runs, behind OFF_CELL_PREFIX.
static func hold_off(lines: PackedStringArray, from: int, indent: String) -> void:
	for index: int in range(from, lines.size()):
		lines[index] = indent + EventSheetCompiler.OFF_CELL_PREFIX + lines[index].trim_prefix(indent)

# EventForge - the rows that are off in a sheet that is its own .gd.
#
# A .tres sheet holds a row that is off as the row it is. A script has only its lines, so an event stands
# behind a false guard, an action behind OFF_CELL_PREFIX, a comment behind it too, and a group says so in its
# header. Any other row has no place in a script while it is off, and left_out() names those a save as a
# script would lose. No class_name and no state: the compiler and the editor load this by path.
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


## The rows of `sheet` that are off and that a script cannot keep while they are, each by its own words.
static func left_out(sheet: EventSheetResource) -> PackedStringArray:
	var named: PackedStringArray = PackedStringArray()
	_name_left_out(sheet.events, false, named)
	_name_left_out(sheet.functions, false, named)
	return named


static func _name_left_out(rows: Array, among_actions: bool, named: PackedStringArray) -> void:
	for row: Variant in rows:
		if not (row is Resource):
			continue
		if row.get("enabled") == false and not _is_kept(row, among_actions):
			var words: String = _words_of(row).strip_edges()
			if not words.is_empty():
				named.append(words)
		elif row is EventRow:
			_name_left_out(row.conditions, false, named)
			_name_left_out(row.pick_filters, false, named)
			_name_left_out(row.actions, true, named)
			_name_left_out(row.sub_events, false, named)
		elif row is EventGroup:
			_name_left_out(row.child_rows(), false, named)
		elif row is EventFunction:
			_name_left_out(EventSheetCompiler._function_body_rows(row), false, named)
		elif row is MatchRow:
			_name_left_out(row.cases, false, named)
		elif row is MatchCase:
			_name_left_out(row.events, false, named)
		elif row is TimelineRow or row is MomentBlockRow:
			_name_left_out(row.steps, false, named)
		elif row is TimelineStep:
			_name_left_out([row.action], false, named)
		elif row is MomentStepRow:
			_name_left_out(row.actions, false, named)


## Whether a row that is off is still in the script: a block writes its line whether or not a flag says otherwise,
## and an action's lines are kept in an event's own list, not in a branch of a match or a step.
static func _is_kept(row: Resource, among_actions: bool) -> bool:
	if row is ACECondition:
		return not EventSheetCompiler._keeps_state(row)
	if row is EventRow:
		return not is_code_else(row)
	return row is EventGroup or row is CommentRow or row is CustomBlockRow or among_actions


## An event that is the `else:` or `elif` of the one above as a line of code (`else:  # words`): behind the false
## guard of an event that is off, that line would stand under an `if` it does not go on from.
static func is_code_else(event: EventRow) -> bool:
	var first: Variant = null if event.actions.is_empty() else event.actions[0]
	return first is RawCodeRow and (first.code.begins_with("else:") or first.code.begins_with("elif "))


static func _words_of(row: Resource) -> String:
	if row is EventRow:
		return _words_of(row.actions[0])
	if row is SignalRow:
		return "signal " + row.signal_name
	if row is EnumRow:
		return "enum " + row.enum_name
	if row is EventFunction:
		return "func %s()" % row.function_name if not row.function_name.strip_edges().is_empty() else ""
	if row is RawCodeRow:
		return row.code.strip_edges().get_slice("\n", 0).left(40)
	if row is MatchRow:
		return "match " + row.match_expression
	if row is MatchCase:
		return row.pattern
	if row is PickFilter:
		return "for %s in %s" % [row.iterator_name, row.collection_value]
	if row is MomentBlockRow:
		return row.moment_name
	if row is TimelineStep:
		return _words_of(row.action) if row.action != null else ""
	if row is ACEAction or row is ACECondition:
		return row.ace_id.capitalize()
	return row.get_row_kind() if row.has_method("get_row_kind") else ""

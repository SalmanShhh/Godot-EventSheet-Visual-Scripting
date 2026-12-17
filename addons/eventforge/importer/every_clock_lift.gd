# EventForge - the clock of an Every X Seconds row, read back as part of the row.
#
# An Every X Seconds row is written as three pieces of GDScript:
#
#     __every_beat += delta                        # the clock, an ordinary statement above the `if`
#     if __every_beat >= 0.5:                      # the question
#         __every_beat = fmod(__every_beat, 0.5)   # the restart, the first line of the body
#
# The question reads back as the row on its own (the general reverse index claims it, `{uid}` slot and
# all). The other two lines are statements, so a file that was written by the row used to reopen with
# an event of its own for the clock above it and a Set variable row for the restart inside it: three
# rows saying one thing, and the clock row standing alone where a group's rows should be.
#
# THIS FOLDS THE THREE BACK INTO ONE. When an event holds nothing but the clock of an Every row, and
# the event right after it asks that very clock and restarts it first thing, the clock event goes and
# the restart row goes, and the Every condition carries both lines itself (`codegen_prelude`,
# `codegen_on_true`), exactly as a row placed from the picker does. The member declaration stays the
# file's own variable row, so the condition declares nothing of its own.
#
# WHAT IS CLAIMED. Only the exact spelling the row writes, the clock name being the row's `uid` and
# the restart saying the row's own seconds. Someone's own `elapsed += delta` is not a clock, and an
# `if` that asks a different clock is not the row's question.
#
# BYTE-GATED BY THE CALLER. This decides what can be folded and returns what it changed; the caller
# compiles the sheet once and gives the rows back when the bytes are not the file's.
@tool
class_name EventForgeEveryClockLift
extends RefCounted

const ACE_ID: String = "EveryXSeconds"
const CLOCK_PREFIX: String = "__every_"
## The two spellings of the frame's seconds a clock line is written with.
const FRAME_SECONDS: PackedStringArray = ["delta", "get_process_delta_time()"]
const LiteralFold := preload("res://addons/eventforge/compiler/literal_fold.gd")


## Folds every clock it finds in the sheet. Returns one record per list it changed, for `restore`.
static func adopt(sheet: EventSheetResource) -> Array[Dictionary]:
	var undo: Array[Dictionary] = []
	if sheet == null:
		return undo
	_adopt_in(sheet.events, undo)
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction:
			var function_rows: Array = (function_entry as EventFunction).events
			if function_rows.is_empty():
				function_rows = (function_entry as EventFunction).rows
			_adopt_in(function_rows, undo)
	return undo


## Puts every folded clock back as it was found.
static func restore(undo: Array[Dictionary]) -> void:
	for record: Dictionary in undo:
		var kind: String = str(record["kind"])
		if kind == "list":
			var list: Array = record["list"]
			list.clear()
			list.append_array(record["items"])
		elif kind == "row":
			var event_row: EventRow = record["row"] as EventRow
			var kept_actions: Array = record["actions"]
			event_row.actions.clear()
			event_row.actions.append_array(kept_actions)
			for key: Variant in (record["meta"] as Dictionary).keys():
				event_row.remove_meta(str(key))
		elif kind == "condition":
			var condition: ACECondition = record["condition"] as ACECondition
			condition.codegen_prelude = ""
			condition.codegen_on_true = ""


## The same fold over one list of rows a handler was just read into (before it is written back and judged),
## so the group a pair of clocked rows sit in is not split by the clock lines between them.
static func fold_list(rows: Array) -> void:
	_adopt_in(rows, [] as Array[Dictionary])


static func _adopt_in(rows: Array, undo: Array[Dictionary]) -> void:
	var index: int = 0
	var snapshot: Array = rows.duplicate()
	var changed: bool = false
	while index < rows.size() - 1:
		var clock: EventRow = rows[index] as EventRow
		var asked: EventRow = rows[index + 1] as EventRow
		if clock != null and asked != null and _fold(clock, asked, undo):
			rows.remove_at(index)
			changed = true
			continue
		index += 1
	if changed:
		undo.append({"kind": "list", "list": rows, "items": snapshot})
	for entry: Variant in rows:
		if entry is EventRow:
			_adopt_in((entry as EventRow).sub_events, undo)
		elif entry is EventGroup:
			_adopt_in((entry as EventGroup).child_rows(), undo)


## Folds `clock` into `asked` when `clock` is the clock line of the Every row `asked` holds.
static func _fold(clock: EventRow, asked: EventRow, undo: Array[Dictionary]) -> bool:
	var name: String = _clock_name(clock)
	if name.is_empty() or not _same_trigger(clock, asked):
		return false
	if asked.else_mode != EventRow.ElseMode.NONE or not asked.enabled or asked.actions.is_empty():
		return false
	var every: ACECondition = _every_of(asked, name.trim_prefix(CLOCK_PREFIX))
	if every == null:
		return false
	var restart: ACEAction = asked.actions[0] as ACEAction
	if restart == null or restart.ace_id != "SetVar" or not restart.enabled or not restart.comment.is_empty():
		return false
	if str(restart.params.get("var_name", "")) != name:
		return false
	# The restart as the row would write it with the spelling its question has: short when the question is short.
	var restart_line: String = "%s = fmod(%s, maxf({seconds}, 0.001))" % [name, name]
	if every.folds_literals:
		restart_line = LiteralFold.fold_template(restart_line, every.params)
	if "%s = %s" % [name, str(restart.params.get("value", ""))] != restart_line.replace("{seconds}", str(every.params.get("seconds", ""))):
		return false
	var added_meta: Dictionary = {}
	for key: Variant in clock.get_meta_list():
		if not asked.has_meta(key):
			asked.set_meta(key, clock.get_meta(key))
			added_meta[str(key)] = true
	undo.append({"kind": "row", "row": asked, "actions": asked.actions.duplicate(), "meta": added_meta})
	asked.actions.remove_at(0)
	every.codegen_prelude = "%s += %s" % [name, str(((clock.actions[0] as ACEAction).params.get("amount", "delta")))]
	every.codegen_on_true = "%s = fmod(%s, maxf({seconds}, 0.001))" % [name, name]
	undo.append({"kind": "condition", "condition": every})
	return true


## The clock a row is nothing but the line of, or "".
static func _clock_name(row: EventRow) -> String:
	if not row.enabled or not row.conditions.is_empty() or row.actions.size() != 1 or not row.sub_events.is_empty():
		return ""
	if row.else_mode != EventRow.ElseMode.NONE or not row.comment.is_empty() or not row.local_variables.is_empty() or not row.pick_filters.is_empty():
		return ""
	var action: ACEAction = row.actions[0] as ACEAction
	if action == null or action.ace_id != "AddVar" or not action.enabled or not action.comment.is_empty():
		return ""
	var name: String = str(action.params.get("var_name", ""))
	if not name.begins_with(CLOCK_PREFIX) or name.length() == CLOCK_PREFIX.length():
		return ""
	if not FRAME_SECONDS.has(str(action.params.get("amount", ""))):
		return ""
	return name


static func _same_trigger(first: EventRow, second: EventRow) -> bool:
	return first.trigger_provider_id == second.trigger_provider_id and first.trigger_id == second.trigger_id \
		and first.trigger_params == second.trigger_params and first.trigger_args == second.trigger_args


## The only Every condition of the row, when it asks the clock `uid` and nothing else here is stateful.
static func _every_of(row: EventRow, uid: String) -> ACECondition:
	var found: ACECondition = null
	for condition: ACECondition in row.conditions:
		if condition.ace_id != ACE_ID:
			continue
		if found != null or not condition.enabled or condition.negated:
			return null
		if str(condition.params.get("uid", "")) != uid or not condition.codegen_prelude.is_empty():
			return null
		found = condition
	return found

# Godot EventSheets - the row of the open sheet that a held one stands for.
#
# Every edit puts a copy of the sheet in its place, so a window that was opened on an event holds one that is
# in no sheet once anything else is edited behind it: a variable added from the window's own button is enough.
# What it was opened on is found again here before anything is written. Loaded by path.
@tool
extends RefCounted

## The modes that write into the row they were opened on. The others add a row of their own.
const WRITING_MODES: PackedStringArray = ["append_", "replace_", "new_sub_"]


## `context` with its event, its place and its batch as the sheet holds them now. {} when the row it writes into
## is no longer there.
static func live_context(sheet: EventSheetResource, context: Dictionary) -> Dictionary:
	var live: Dictionary = context.duplicate()
	var mode: String = str(context.get("mode", ""))
	var writes: bool = Array(WRITING_MODES).any(func(start: String) -> bool: return mode.begins_with(start))
	for key: String in ["selected_resource", "insert_into"]:
		var held: Variant = context.get(key)
		if not _is_a_place(held):
			continue
		var now: Resource = find(sheet, held as Resource)
		if now != null:
			live[key] = now
		elif writes or key == "insert_into":
			return {}
	if context.get("batch_targets") is Array:
		live["batch_targets"] = (context["batch_targets"] as Array).map(func(target: Variant) -> Variant:
			if not (target is Dictionary) or not _is_a_place((target as Dictionary).get("event")):
				return target
			return (target as Dictionary).merged({"event": find(sheet, (target as Dictionary)["event"])}, true))
	return live


static func _is_a_place(held: Variant) -> bool:
	return held is EventRow or held is EventGroup or held is EventFunction or held is MatchCase or held is EventSheetResource


## The row of `sheet` that `held` is, or was before an edit copied the sheet. Null when there is none.
static func find(sheet: EventSheetResource, held: Resource) -> Resource:
	if sheet == null or held == null or held is EventSheetResource:
		return sheet
	var wanted: String = _identity(held)
	var same: Array[Resource] = []
	var pending: Array = [sheet.events, sheet.functions]
	while not pending.is_empty():
		for row: Variant in pending.pop_back():
			if row == held:
				return held
			if row is Resource and not wanted.is_empty() and _identity(row as Resource) == wanted and not same.has(row):
				same.append(row)
			if row is EventRow:
				pending.append((row as EventRow).sub_events)
				pending.append((row as EventRow).actions)
			elif row is EventGroup or row is EventFunction:
				pending.append(row.events)
				pending.append(row.rows)
			elif row is MatchRow:
				pending.append((row as MatchRow).cases)
			elif row is MatchCase:
				pending.append((row as MatchCase).events)
	# A branch of a match has no id of its own, so two alike are not told apart by a guess.
	return same[0] if same.size() == 1 or not same.is_empty() and not (held is MatchCase) else null


## What tells a row from every other of its kind and is kept by a copy, "" when nothing does.
static func _identity(row: Resource) -> String:
	if row is EventRow and not (row as EventRow).event_uid.is_empty():
		return "event " + (row as EventRow).event_uid
	if row is EventGroup and not (row as EventGroup).group_uid.is_empty():
		return "group " + (row as EventGroup).group_uid
	if row is EventFunction:
		return "function " + (row as EventFunction).function_name
	if row is MatchCase:
		return "case %s %d" % [(row as MatchCase).pattern, (row as MatchCase).events.size()]
	return ""

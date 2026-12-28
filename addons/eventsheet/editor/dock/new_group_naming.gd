# Godot EventSheets - the naming window a new group opens (editor-only).
#
# The editor's undo manager runs the step it commits, which puts a copy of the sheet in place of the one that was
# edited. The group to name is the one that copy holds, found by its place among the groups. The window is asked
# for on the next idle moment, after the sheet has been drawn again.
#
# Reached by path, never named, so the first open of the editor does not compile it.
@tool
extends RefCounted


static func name_after(dock: Control, edited: EventSheetResource, made: EventGroup) -> void:
	dock.call_deferred("_begin_group_rename", live_group(edited, dock.get_current_sheet(), made))


## The group of `now` standing where `made` stands in `edited`, and `made` itself when nothing was replaced.
static func live_group(edited: EventSheetResource, now: EventSheetResource, made: EventGroup) -> EventGroup:
	var place: int = _groups_of(edited).find(made)
	var held: Array[EventGroup] = _groups_of(now)
	return held[place] if place >= 0 and place < held.size() else made


## Every group of a sheet in reading order: its events, then its functions' bodies.
static func _groups_of(sheet: EventSheetResource) -> Array[EventGroup]:
	var found: Array[EventGroup] = []
	_walk(sheet.events, found)
	for function_entry: Variant in sheet.functions:
		var event_function: EventFunction = function_entry as EventFunction
		if event_function != null:
			_walk(event_function.events if not event_function.events.is_empty() else event_function.rows, found)
	return found


static func _walk(rows: Array, found: Array[EventGroup]) -> void:
	for row: Variant in rows:
		if row is EventGroup:
			var group: EventGroup = row
			found.append(group)
			_walk(group.events if not group.events.is_empty() else group.rows, found)
		elif row is EventRow:
			_walk((row as EventRow).sub_events, found)

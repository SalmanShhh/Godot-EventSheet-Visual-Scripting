# Where a new condition or action goes in an event that already has some: just under the selected one.
# The picker, the quick-add rows, a typed line of GDScript and a paste of cells all ask here. Loaded by
# path the first time something is added.
@tool
extends RefCounted


## The place in `event`'s "condition" or "action" list just under the selected cell of that list, or -1
## for the end: nothing selected inside this event, the other list selected, or a "+ Add" link. A
## condition added with the trigger selected goes first. `cell` is the right-clicked cell's metadata
## when a cell's own menu asked, and then it is that cell, selected or not.
static func under_selected(dock: Control, event: EventRow, lane: String, cell: Dictionary = {}) -> int:
	var view: EventSheetViewport = dock._active_view()
	if view == null or event == null:
		return -1
	var metadata: Dictionary = cell
	if metadata.is_empty():
		var context: Dictionary = view.get_selected_context()
		if view.ace_owner(context.get("source_resource", null)) != event:
			return -1
		metadata = context.get("span_metadata", {})
	var kind: String = str(metadata.get("kind", ""))
	if lane == "condition" and kind == "trigger":
		return 0
	var index: int = int(metadata.get("ace_index", -1))
	var size: int = event.conditions.size() if lane == "condition" else event.actions.size()
	return index + 1 if kind == lane and index >= 0 and index < size else -1


## Puts `entry` into `list` at `at`, or at the end. Returns where it went.
static func put(list: Array, entry: Resource, at: int) -> int:
	if at < 0 or at > list.size():
		list.append(entry)
		return list.size() - 1
	list.insert(at, entry)
	return at


## The cell that was just added, on the sheet as it is after the edit (the undo step's commit replaces
## the resources): {row, ace, lane, index}, or {} when its event is not there.
static func landed(dock: Control, event_uid: String, lane: String, index: int) -> Dictionary:
	var sheet: EventSheetResource = dock.get_current_sheet()
	if sheet == null or event_uid.is_empty() or index < 0:
		return {}
	var waiting: Array = sheet.events.duplicate()
	for function: Variant in sheet.functions:
		if function is EventFunction:
			waiting.append_array((function as EventFunction).events)
	while not waiting.is_empty():
		var entry: Variant = waiting.pop_back()
		if entry is EventGroup:
			waiting.append_array((entry as EventGroup).events)
			waiting.append_array((entry as EventGroup).rows)
		elif entry is EventRow:
			var event: EventRow = entry as EventRow
			if event.event_uid == event_uid:
				var list: Array = event.conditions if lane == "condition" else event.actions
				return {"row": event, "ace": list[index], "lane": lane, "index": index} if index < list.size() else {}
			waiting.append_array(event.sub_events)
	return {}


## The cell of the kind just added that a new event holds, or {}: what the follow-up editor opens on.
static func first_of(dock: Control, event: EventRow) -> Dictionary:
	for lane: String in ["condition", "action"]:
		var found: Dictionary = landed(dock, event.event_uid, lane, 0)
		if not found.is_empty():
			return found
	return {}


## Selects that cell, so the next one added lands under it.
static func select(dock: Control, cell: Dictionary) -> void:
	var view: EventSheetViewport = dock._active_view()
	if view == null or cell.is_empty() or not view.reveal_resource(cell["row"], true):
		return
	var row_data: EventRowData = view.get_selected_row_data()
	for span_index: int in row_data.spans.size():
		var metadata: Variant = row_data.spans[span_index].metadata
		if metadata is Dictionary and str(metadata.get("kind", "")) == str(cell["lane"]) \
				and int(metadata.get("ace_index", -1)) == int(cell["index"]):
			view._select_row(view.get_selected_row_index(), span_index)
			return

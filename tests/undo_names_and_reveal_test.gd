# EventForge - an undo says which step it took back and which event changed, a found row lands in the
# middle of the view, and closing a tab behind the front one leaves the front sheet alone.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "undo_names_and_reveal_test"
const STEP_SAID := "res://addons/eventsheet/editor/dock/step_said.gd"
const ROW_CENTRE := "res://addons/eventsheet/editor/interaction/row_centre.gd"


static func run() -> bool:
	var passed: bool = _closing_behind_keeps_the_front()
	passed = _saving_a_tab_behind_comes_back() and passed
	passed = _undo_and_redo_name_the_step() and passed
	passed = _compare_finds_the_row() and passed
	passed = _compare_sees_a_change_of_level() and passed
	passed = _compare_counts_only_changed_rows() and passed
	passed = _adding_keeps_the_edge_rule() and passed
	passed = _live_edit_looks_inside() and passed
	return _off_screen_rows_are_centred() and passed


static func _event(uid: String, message: String) -> EventRow:
	var row := EventRow.new()
	row.event_uid = uid
	row.trigger_provider_id = "Core"
	row.trigger_id = "OnProcess"
	var action := ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = "PrintLog"
	action.codegen_template = "print({message})"
	action.params = {"message": "\"%s\"" % message}
	row.actions.append(action)
	return row


static func _sheet(count: int = 3) -> EventSheetResource:
	var sheet := EventSheetResource.new()
	sheet.host_class = "Node"
	for i: int in range(1, count + 1):
		sheet.events.append(_event("e%d" % i, "step %d" % i))
	return sheet


static func _dock() -> EventSheetDock:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.set_undo_redo_manager(UndoRedo.new())
	return dock


static func _closing_behind_keeps_the_front() -> bool:
	var dock: EventSheetDock = _dock()
	var front: EventSheetResource = _sheet()
	dock.setup(_sheet())
	dock._open_sheet_in_tab(_sheet(), "")
	dock._open_sheet_in_tab(front, "")
	dock._active_view().reveal_resource(dock._current_sheet.events[1])
	dock._mark_dirty("edited")
	dock._close_tab(0)
	var selected: EventRowData = dock._active_view().get_selected_row_data()
	var rows: Array = [
		["the front sheet stays in front", dock._current_sheet == front, true],
		["its index follows the strip", dock._active_tab_index, 1],
		["its selection is kept", selected != null and selected.source_resource == front.events[1], true],
		["it is still unsaved", dock._dirty, true],
		["two tabs are left", dock._open_tabs.size(), 2],
	]
	dock._close_tab(1)
	rows.append(["closing the front tab goes to its neighbour", dock._active_tab_index, 0])
	dock.free()
	return SUPPORT.pins(TEST_NAME, rows)


static func _saving_a_tab_behind_comes_back() -> bool:
	var dock: EventSheetDock = _dock()
	var behind_path: String = SUPPORT.own_path("behind_tab.tres")
	ResourceSaver.save(_sheet(), behind_path)
	var front: EventSheetResource = _sheet()
	dock._open_sheet_in_tab(load(behind_path), behind_path)
	dock._mark_dirty("edited")
	dock._open_sheet_in_tab(_sheet(), "")
	dock._open_sheet_in_tab(front, "")
	dock._pending_close_index = 0
	dock._on_unsaved_close_save()
	var rows: Array = [
		["the saved tab was closed", dock._open_tabs.size(), 2],
		["and the sheet that was in front is in front again", dock._current_sheet == front, true],
	]
	dock.free()
	return SUPPORT.pins(TEST_NAME, rows)


static func _undo_and_redo_name_the_step() -> bool:
	var dock: EventSheetDock = _dock()
	dock.setup(_sheet())
	dock._perform_undoable_sheet_edit("Add Action", func() -> bool:
		(dock._current_sheet.events[1] as EventRow).actions.append(ACEAction.new())
		return true)
	dock._undo_redo_adapter.undo()
	var undone: String = dock._status_label.text
	dock._undo_redo_adapter.redo()
	var redone: String = dock._status_label.text
	dock._perform_undoable_sheet_edit("Delete Rows", func() -> bool:
		dock._current_sheet.events.remove_at(0)
		dock._current_sheet.events.remove_at(0)
		return true)
	dock._undo_redo_adapter.redo()
	dock._undo_redo_adapter.undo()
	var two_back: String = dock._status_label.text
	dock._perform_undoable_sheet_edit("Add Variable", func() -> bool:
		dock._current_sheet.variables["hp"] = {"type": "int", "default": "3"}
		return true)
	dock._undo_redo_adapter.undo()
	var no_row: String = dock._status_label.text
	dock._open_sheet_in_tab(_sheet(), "")
	dock._undo_redo_adapter.undo()
	var elsewhere: String = dock._status_label.text
	dock.free()
	return SUPPORT.pins(TEST_NAME, [
		["undo names the step and the event", undone, "Undid: Add Action, event 2 *"],
		["redo does too", redone, "Redid: Add Action, event 2 *"],
		["many rows say how many", two_back, "Undid: Delete Rows, event 1 (2 rows changed) *"],
		["a step with no row names only itself", no_row, "Undid: Add Variable *"],
		["a step on another tab keeps naming the sheet", elsewhere, "Undid: Add Action, event 2, in (unsaved EventSheet) *"],
	])


static func _compare_finds_the_row() -> bool:
	if not ResourceLoader.exists(STEP_SAID):
		return SUPPORT.check(TEST_NAME, "the comparison is there", false, true)
	var said: GDScript = load(STEP_SAID)
	var before: EventSheetResource = _sheet(4)
	var group := EventGroup.new()
	group.events.append(_event("in_group", "a"))
	before.events.append(group)
	var function := EventFunction.new()
	function.function_name = "heal"
	function.events.append(_event("in_function", "b"))
	before.functions.append(function)

	var same: Dictionary = said.compare(before, before.duplicate(true))
	var in_group: EventSheetResource = before.duplicate(true)
	(in_group.events[4].events[0] as EventRow).enabled = false
	var in_function: EventSheetResource = before.duplicate(true)
	(in_function.functions[0].events[0] as EventRow).enabled = false
	var deleted: EventSheetResource = before.duplicate(true)
	deleted.events.remove_at(1)
	var moved: EventSheetResource = before.duplicate(true)
	var taken: Resource = moved.events.pop_at(0)
	moved.events.insert(2, taken)
	return SUPPORT.pins(TEST_NAME, [
		["a copy has no changed row", same.is_empty(), true],
		["a row inside a group is found", said.compare(before, in_group).get("row") == in_group.events[4].events[0], true],
		["a row inside a function is found", said.compare(before, in_function).get("row") == in_function.functions[0].events[0], true],
		["a deleted row answers with the row in its place", said.compare(before, deleted).get("row") == deleted.events[1], true],
		["a moved row is the one found", said.compare(before, moved).get("row") == moved.events[2], true],
		["a move is one row", said.compare(before, moved).get("count"), 1],
	])


static func _uids(from: int, to: int) -> Array:
	var out: Array = []
	for i: int in range(from, to + 1):
		out.append(_event("e%d" % i, "step %d" % i))
	return out


## [uid of the row the line names and pulses, how many rows it says changed].
static func _found(before: EventSheetResource, after: EventSheetResource) -> Array:
	var found: Dictionary = load(STEP_SAID).compare(before, after)
	var row: Resource = found.get("row")
	return [(row as EventRow).event_uid if row is EventRow else "", found.get("count", 0)]


static func _compare_sees_a_change_of_level() -> bool:
	var flat: EventSheetResource = _sheet(4)
	var nested: EventSheetResource = flat.duplicate(true)
	(nested.events[1] as EventRow).sub_events.append(nested.events.pop_at(2))
	var grouped: EventSheetResource = _sheet(1)
	var group := EventGroup.new()
	group.events.assign(_uids(2, 3))
	grouped.events.append(group)
	var left_group: EventSheetResource = grouped.duplicate(true)
	left_group.events.append((left_group.events[1] as EventGroup).events.pop_back())
	return SUPPORT.pins(TEST_NAME, [
		["nesting a row is one changed row", _found(flat, nested), ["e3", 1]],
		["un-nesting the last sub-event is one too", _found(nested, flat), ["e3", 1]],
		["a group's last row moved out below it", _found(grouped, left_group), ["e3", 1]],
		["and moved back in", _found(left_group, grouped), ["e3", 1]],
	])


static func _compare_counts_only_changed_rows() -> bool:
	var ten: EventSheetResource = _sheet(10)
	var two_gone: EventSheetResource = ten.duplicate(true)
	two_gone.events.remove_at(8)
	two_gone.events.remove_at(1)
	# e14 and its three sub-events, moved up to stand just above e11.
	var long: EventSheetResource = _sheet(20)
	(long.events[13] as EventRow).sub_events.assign(_uids(31, 33))
	var moved: EventSheetResource = long.duplicate(true)
	moved.events.insert(10, moved.events.pop_at(13))
	# The same block moved past one event only, which is fewer rows than the block holds.
	var past_one: EventSheetResource = long.duplicate(true)
	past_one.events.insert(12, past_one.events.pop_at(13))
	return SUPPORT.pins(TEST_NAME, [
		["two rows deleted far apart come back as two", _found(two_gone, ten), ["e2", 2]],
		["and go again as two", _found(ten, two_gone), ["e3", 2]],
		["a moved event with sub-events is the one named", _found(long, moved), ["e14", 4]],
		["and on its way back", _found(moved, long), ["e14", 4]],
		["also past fewer rows than it holds", _found(long, past_one), ["e14", 4]],
		["and back past them", _found(past_one, long), ["e14", 4]],
	])


## A cell added by typing or from the picker keeps the edge rule: a row cut by the bottom edge moves up
## just far enough, and is not thrown to the middle.
static func _adding_keeps_the_edge_rule() -> bool:
	var dock: EventSheetDock = _dock()
	dock.setup(_sheet(60))
	var view: EventSheetViewport = dock._active_view()
	var scroll: ScrollContainer = view.get_parent() as ScrollContainer
	scroll.size = Vector2(900, 400)
	scroll.get_v_scroll_bar().max_value = 100000.0
	var event: EventRow = dock._current_sheet.events[30]
	view.reveal_resource(event)
	var metrics: RefCounted = view._row_metrics_helper
	var index: int = view.get_selected_row_index()
	var bottom: int = int(round((metrics.row_top(index) + metrics.row_height(index)) * view._zoom_factor))
	var at_the_edge: int = bottom - 400
	var cut: int = at_the_edge - 10
	scroll.scroll_vertical = cut
	load("res://addons/eventsheet/editor/dock/insert_place.gd").select(dock,
		{"row": event, "ace": event.actions[0], "lane": "action", "index": 0})
	var after_insert: int = scroll.scroll_vertical
	view._select_row(0, -1)
	scroll.scroll_vertical = cut
	var definition := ACEDefinition.new()
	definition.id = "PrintLog"
	dock._ace_apply.last_landed = {"row": event, "ace": event.actions[0]}
	dock._ghost_row._continue_into_params(definition, {})
	var after_typing: int = scroll.scroll_vertical
	dock.free()
	return SUPPORT.pins(TEST_NAME, [
		["the landed cell moves the view to the edge only", after_insert, at_the_edge],
		["a typed row does too", after_typing, at_the_edge],
	])


static func _live_edit_looks_inside() -> bool:
	var before: EventSheetResource = _sheet(1)
	var group := EventGroup.new()
	group.events.append(_event("in_group", "a"))
	before.events.append(group)
	var function := EventFunction.new()
	function.events.append(_event("in_function", "b"))
	before.functions.append(function)
	var after: EventSheetResource = before.duplicate(true)
	(after.events[1].events[0] as EventRow).enabled = false
	(after.functions[0].events[0] as EventRow).enabled = false
	return SUPPORT.check(TEST_NAME, "changed events inside a group and a function are listed",
		Array(EventSheetLiveEdit.changed_event_uids(before, after)), ["in_function", "in_group"])


static func _off_screen_rows_are_centred() -> bool:
	if not ResourceLoader.exists(ROW_CENTRE):
		return SUPPORT.check(TEST_NAME, "the centring is there", false, true)
	var centre: GDScript = load(ROW_CENTRE)
	return SUPPORT.pins(TEST_NAME, [
		["a row on screen leaves the view alone", centre.offset(200, 50, 100, 600), 100],
		["a row below lands in the middle", centre.offset(2000, 50, 100, 600), 1725],
		["a row above lands in the middle", centre.offset(400, 50, 1000, 600), 125],
		["a row cut by the edge lands in the middle", centre.offset(680, 50, 100, 600), 405],
		["a row taller than the view shows its top", centre.offset(2000, 900, 100, 600), 2000],
		["near the top the view stops at the start", centre.offset(20, 50, 1000, 600), 0],
	])

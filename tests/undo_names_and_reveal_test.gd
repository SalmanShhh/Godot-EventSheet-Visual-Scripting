# EventForge - an undo says which step it took back and which event changed, a found row lands in the
# middle of the view, and closing a tab behind the front one leaves the front sheet alone.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "undo_names_and_reveal_test"
const STEP_SAID := "res://addons/eventsheet/editor/dock/step_said.gd"
const ROW_CENTRE := "res://addons/eventsheet/editor/interaction/row_centre.gd"


## Stands in for the add window, which waits on frames a headless run does not have.
class ClosedPicker:
	extends RefCounted

	func open(_mode: String, _signals_only: bool, _selected: Resource, _context: Dictionary = {}) -> void:
		pass


static func run() -> bool:
	var passed: bool = _closing_behind_keeps_the_front()
	passed = _saving_a_tab_behind_comes_back() and passed
	passed = _undo_and_redo_name_the_step() and passed
	passed = _compare_finds_the_row() and passed
	passed = _compare_sees_a_change_of_level() and passed
	passed = _compare_counts_only_changed_rows() and passed
	passed = _adding_keeps_the_edge_rule() and passed
	passed = _own_edits_keep_the_edge_rule() and passed
	passed = _a_named_row_keeps_the_edge_rule() and passed
	passed = _a_moved_row_stays_in_view() and passed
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
		["the view stays when one of the rows it swapped, or one beside them, is in it", said.compare(before, moved).get("beside"), moved.events.slice(0, 4)],
		["or one beside a deleted row", said.compare(before, deleted).get("beside"), deleted.events.slice(0, 2)],
		["a row changed where it stands is shown itself", said.compare(before, in_group).get("beside"), []],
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


## A dock on 60 events, with a sheet window 400 px high that can scroll as far as asked.
static func _long_dock(sheet: EventSheetResource) -> EventSheetDock:
	var dock: EventSheetDock = _dock()
	dock.setup(sheet)
	var scroll: ScrollContainer = dock._active_view().get_parent() as ScrollContainer
	scroll.size = Vector2(900, 400)
	scroll.get_v_scroll_bar().max_value = 100000.0
	# Rows measured at this width, as they are again after an edit.
	dock._active_view()._refresh_rows()
	return dock


## The scroll that puts the bottom of the selected row on the bottom edge.
static func _selected_at_the_edge(dock: EventSheetDock) -> int:
	var view: EventSheetViewport = dock._active_view()
	var metrics: RefCounted = view._row_metrics_helper
	var index: int = view.get_selected_row_index()
	return int(round((metrics.row_top(index) + metrics.row_height(index)) * view._zoom_factor)) - 400


## Selects `row` and scrolls until the bottom edge cuts 10 px off it.
static func _cut(dock: EventSheetDock, row: Resource) -> void:
	dock._active_view().reveal_resource(row)
	(dock._active_view().get_parent() as ScrollContainer).scroll_vertical = _selected_at_the_edge(dock) - 10


## [whether `row` is the selected one, how far the view stands from having it on the bottom edge].
static func _landed(dock: EventSheetDock, row: Resource) -> Array:
	var view: EventSheetViewport = dock._active_view()
	return [view.get_selected_context().get("source_resource", null) == row,
		(view.get_parent() as ScrollContainer).scroll_vertical - _selected_at_the_edge(dock)]


## An event the reader changed or added moves the view just far enough to show it.
static func _own_edits_keep_the_edge_rule() -> bool:
	var rows: Array = []
	var dock: EventSheetDock = _long_dock(_sheet(60))
	var event: EventRow = dock._current_sheet.events[30]
	var lines: PackedStringArray = PackedStringArray()
	for line: String in EventSheetPracticeCheck.event_code(dock._current_sheet, event)["lines"]:
		lines.append("\t" + line)
	_cut(dock, event)
	dock._code_edit = CodeEdit.new()
	dock._code_edit.text = "\n".join(lines).replace("step 31", "step 32")
	dock._panel_edit._uid = event.event_uid
	dock._panel_edit._range = Vector2i(0, lines.size() - 1)
	rows.append(["the lines typed in the side panel are applied", dock._panel_edit.apply(), true])
	rows.append(["and their event keeps its place", _landed(dock, dock._current_sheet.events[30]), [true, 0]])
	if is_instance_valid(dock._code_edit) and dock._code_edit.get_parent() == null:
		dock._code_edit.free()
	dock.free()

	dock = _long_dock(_sheet(60))
	# The commit of a real editor's history is what builds the new event's row.
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	_cut(dock, dock._current_sheet.events[30])
	rows.append(["the quick add takes the sentence", dock._quick_add("on process"), true])
	rows.append(["and the new event is shown at the edge", _landed(dock, dock._current_sheet.events[31]), [true, 0]])
	dock.free()

	# A trigger added with an event inside another selected goes after the outer one, which is led to first.
	var nested: EventSheetResource = _sheet(60)
	(nested.events[30] as EventRow).sub_events.assign(_uids(61, 61))
	dock = _long_dock(nested)
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	var outer: EventRow = dock._current_sheet.events[30]
	_cut(dock, outer)
	dock._active_view()._select_row(dock._active_view().get_selected_row_index() + 1, -1)
	dock._quick_add("on process")
	rows.append(["the one after an outer event is shown at the edge", _landed(dock, dock._current_sheet.events[31]), [true, 0]])
	dock.free()

	# With the outer one cut by the top edge, being led to it moves the view up by the cut only.
	dock = _long_dock(nested)
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	var view: EventSheetViewport = dock._active_view()
	var scroll: ScrollContainer = view.get_parent() as ScrollContainer
	view.reveal_resource(outer)
	var outer_index: int = view.get_selected_row_index()
	var outer_top: int = int(round(view._row_metrics_helper.row_top(outer_index) * view._zoom_factor))
	view._select_row(outer_index + 1, -1)
	scroll.scroll_vertical = outer_top + 20
	dock._quick_add("on process")
	rows.append(["and the outer event cut by the top edge is shown whole", scroll.scroll_vertical, outer_top])
	dock.free()
	return SUPPORT.pins(TEST_NAME, rows)


## A row the reader renames, or drops an object on, moves the view just far enough to show it.
static func _a_named_row_keeps_the_edge_rule() -> bool:
	var rows: Array = []
	var sheet: EventSheetResource = _sheet(60)
	var opener := CustomBlockRow.new()
	opener.kind_id = "region"
	opener.fields = {"label": "Doors", "is_end": false}
	var closer := CustomBlockRow.new()
	closer.kind_id = "region"
	closer.fields = {"label": "", "is_end": true}
	sheet.events.insert(30, opener)
	sheet.events.insert(32, closer)
	var group := EventGroup.new()
	group.group_name = "Coins"
	sheet.events.insert(40, group)
	var dock: EventSheetDock = _long_dock(sheet)
	var view: EventSheetViewport = dock._active_view()

	_cut(dock, opener)
	dock._context_row = view.get_selected_row_data()
	dock._begin_region_rename()
	rows.append(["a region being renamed keeps its place", _landed(dock, opener), [true, 0]])
	view._cancel_edit()

	_cut(dock, group)
	dock._begin_group_rename(group)
	rows.append(["a new group being named does too", _landed(dock, group), [true, 0]])
	dock._quick_prompts._group_edit_dialog.hide()

	var event: EventRow = sheet.events[50]
	_cut(dock, event)
	dock._ace_picker = ClosedPicker.new()
	dock.apply_object_bar_drop("Player", event, false)
	rows.append(["and an event an object is dropped on", _landed(dock, event), [true, 0]])

	view._select_row(0, -1)
	(view.get_parent() as ScrollContainer).scroll_vertical = 0
	view.select_resource(event)
	rows.append(["a row that is only led to still lands in the middle", _landed(dock, event)[1] > 100, true])
	dock.free()
	return SUPPORT.pins(TEST_NAME, rows)


## A row moved out of the top of the view is followed, and its undo and redo show it: by the edge rule, and only
## when no part worth reading of it is left in view.
static func _a_moved_row_stays_in_view() -> bool:
	var rows: Array = []
	var dock: EventSheetDock = _long_dock(_sheet(60))
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	var view: EventSheetViewport = dock._active_view()
	var scroll: ScrollContainer = view.get_parent() as ScrollContainer
	view.reveal_resource(dock._current_sheet.events[30])
	var top: Callable = func() -> int: return int(round(view._row_metrics_helper.row_top(view.get_selected_row_index()) * view._zoom_factor))
	scroll.scroll_vertical = top.call()
	dock._move_selected_row(-1)
	rows.append(["a row moved past the top edge is at the edge", scroll.scroll_vertical, top.call()])
	dock._undo_redo_adapter.undo()
	scroll.scroll_vertical = top.call()
	dock._undo_redo_adapter.redo()
	rows.append(["the redo shows the moved row, not only the one it passed", scroll.scroll_vertical <= top.call(), true])
	var still: int = scroll.scroll_vertical
	dock._undo_redo_adapter.undo()
	rows.append(["an undo in view leaves the view alone", scroll.scroll_vertical, still])
	dock.free()
	return SUPPORT.pins(TEST_NAME, rows)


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

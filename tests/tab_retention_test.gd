# EventForge - a tab keeps its reading: what a switch between two open sheets costs.
#
# A switch used to be a full load - every row rebuilt through the reading layers, the vocabulary
# rebuilt from the addon folder, the undo log cleared, the code panel recompiled. Each pin below is
# one half of the new promise: a tab keeps what was built for it, and builds again only when the
# sheet changed in memory or on disk.
#
#  1. Switching between two unchanged tabs builds ZERO rows (the viewport's own build counter,
#     which is monotonic and never restored, so a kept reading cannot flatter it).
#  2. An edit rebuilds once, and the switch after it still builds nothing; a tab whose revision
#     moved while it was away rebuilds exactly once when it comes back.
#  3. A file that changed on disk behind a tab rebuilds it once and says so; an unchanged one says
#     nothing at all, because a switch is not a load.
#  4. The undo stack outlives a switch, and an undo of an edit made on another tab brings that tab
#     back and lands there rather than on the sheet in front of the reader. Opening a sheet from
#     disk keeps every open tab's history, and a step whose tab has been closed says why it
#     restored nothing.
#  5. The vocabulary is kept when the sources match: the registry is not rebuilt and the definition
#     objects on the other side of the switch are the same objects.
#  6. The code panel's output is kept against the same revision - a switch back shows it without
#     compiling, and an edit makes it stale.
#  7. Selection and scroll come back exactly as they were left.
#  8. In a real window, a long sheet returned to from a short one has its own scroll range on every
#     return, and the place it was left at: also after a rebuild while it was away, after a zoom that wraps
#     its rows to other heights, and at the foot of a sheet whose selected row brings a line under the view.
#  9. In a real window, Ctrl+mouse wheel keeps the row under the pointer under it, at the same share of its
#     height and the same place across, for one notch or several in a frame, up to the ends of the sheet.
# 10. In the same window, an edit leaves the row at the top of the view there on every frame, also when rows
#     come and go above it, in both panes of a split view, and while the rows' words are still being built.
@tool
class_name TabRetentionTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var all_passed: bool = true
	all_passed = _run_switch_costs_nothing() and all_passed
	all_passed = _run_stamp_rebuilds() and all_passed
	all_passed = _run_undo_survives() and all_passed
	all_passed = _run_open_keeps_other_tabs() and all_passed
	all_passed = _run_undo_of_a_closed_tab_says_so() and all_passed
	all_passed = _run_registry_kept() and all_passed
	all_passed = _run_code_panel_cached() and all_passed
	all_passed = _run_selection_and_scroll() and all_passed
	all_passed = _run_scroll_range_in_a_window() and all_passed
	return all_passed


# ── 1. A switch between two unchanged tabs builds nothing ────────────────────


static func _run_switch_costs_nothing() -> bool:
	var all_passed: bool = true
	var dock: EventSheetDock = _dock()
	var first: EventSheetResource = _sheet("first")
	var second: EventSheetResource = _sheet("second")
	dock.setup(first)
	dock._open_sheet_in_tab(second, "")
	var viewport: EventSheetViewport = dock.get_viewport_control()
	var built_before: int = viewport.row_builds()
	dock._activate_tab(0)
	var row_count: int = viewport.get_total_row_count()
	dock._activate_tab(1)
	dock._activate_tab(0)
	all_passed = _check("four switches between two unchanged tabs build no rows",
		viewport.row_builds(), built_before) and all_passed
	all_passed = _check("the tab that came back is the one on screen",
		dock.get_current_sheet(), first) and all_passed
	all_passed = _check("its rows are still there",
		viewport.get_total_row_count(), row_count) and all_passed
	# And they are ITS rows: the lists a reading is kept in are emptied in place by the next
	# build, so a kept reading that shared one came back holding the other tab's rows.
	all_passed = _check("and they are this sheet's rows, not the other tab's",
		viewport.get_row_data(0).source_resource, first.events[0]) and all_passed
	dock._set_status("")
	dock._activate_tab(1)
	all_passed = _check("a switch says nothing - it is not a load",
		dock._status_label.text, "") and all_passed
	dock.free()
	return all_passed


# ── 2 and 3. What the stamp rebuilds, and what it says ───────────────────────


static func _run_stamp_rebuilds() -> bool:
	var all_passed: bool = true
	var dock: EventSheetDock = _dock()
	var first: EventSheetResource = _sheet("first")
	dock.setup(first)
	dock._open_sheet_in_tab(_sheet("second"), "")
	var viewport: EventSheetViewport = dock.get_viewport_control()
	dock._activate_tab(0)

	# An edit builds the rows once, and the switch away and back after it builds nothing more.
	var before_edit: int = viewport.row_builds()
	var edited: bool = dock._perform_undoable_sheet_edit("Add hp", func() -> bool:
		dock._current_sheet.variables["hp"] = {"type": "int", "default": "3"}
		return true)
	all_passed = _check("the edit went through the funnel", edited, true) and all_passed
	all_passed = _check("an edit rebuilds the rows once",
		viewport.row_builds(), before_edit + 1) and all_passed
	var after_edit: int = viewport.row_builds()
	dock._activate_tab(1)
	dock._activate_tab(0)
	all_passed = _check("the switch after an edit builds nothing",
		viewport.row_builds(), after_edit) and all_passed
	all_passed = _check("the edit is still on the sheet that came back",
		dock._current_sheet.variables.has("hp"), true) and all_passed

	# A tab whose sheet changed in memory while it was away rebuilds exactly once.
	dock._activate_tab(1)
	dock._open_tabs[0]["rev"] = int(dock._open_tabs[0].get("rev", 0)) + 1
	var before_stale: int = viewport.row_builds()
	dock._activate_tab(0)
	all_passed = _check("a revision that moved while the tab was away rebuilds once",
		viewport.row_builds(), before_stale + 1) and all_passed
	dock._activate_tab(1)
	dock._activate_tab(0)
	all_passed = _check("and only once - the rebuilt reading is kept in its turn",
		viewport.row_builds(), before_stale + 1) and all_passed

	# A file that changed on disk behind the tab rebuilds it once and says which it was.
	dock._activate_tab(1)
	dock._open_tabs[0]["view"]["built_disk"] = int(dock._open_tabs[0]["view"].get("built_disk", 0)) + 7
	var before_disk: int = viewport.row_builds()
	dock._set_status("")
	dock._activate_tab(0)
	all_passed = _check("a file changed on disk rebuilds the tab once",
		viewport.row_builds(), before_disk + 1) and all_passed
	# The rows were rebuilt from the sheet the EDITOR is holding, not read back off the disk,
	# so the line says that rather than claiming a reload nobody did.
	all_passed = _check("and the status line says which it was",
		dock._status_label.text,
		"Changed on disk: (unsaved EventSheet) - these rows are the editor's copy.") and all_passed
	dock.free()
	return all_passed


# ── 4. The undo stack outlives a switch ──────────────────────────────────────


static func _run_undo_survives() -> bool:
	var all_passed: bool = true
	var dock: EventSheetDock = _dock()
	dock.setup(_sheet("first"))
	dock._open_sheet_in_tab(_sheet("second"), "")
	dock._activate_tab(0)
	dock._perform_undoable_sheet_edit("Add hp", func() -> bool:
		dock._current_sheet.variables["hp"] = {"type": "int", "default": "3"}
		return true)
	dock._activate_tab(1)
	dock._activate_tab(0)
	all_passed = _check("the edit survives the round trip",
		dock._current_sheet.variables.has("hp"), true) and all_passed
	all_passed = _check("and so does the step that made it",
		dock._undo_redo_adapter.has_undo(), true) and all_passed
	dock._undo_redo_adapter.undo()
	all_passed = _check("undo after a switch takes the edit back",
		dock._current_sheet.variables.has("hp"), false) and all_passed

	# And an undo pressed on the OTHER tab lands where the edit was made, never over the sheet in
	# front of the reader.
	dock._perform_undoable_sheet_edit("Add mana", func() -> bool:
		dock._current_sheet.variables["mana"] = {"type": "int", "default": "5"}
		return true)
	dock._activate_tab(1)
	all_passed = _check("the other tab is the one on screen",
		dock._active_tab_index, 1) and all_passed
	dock._undo_redo_adapter.undo()
	all_passed = _check("an undo of another tab's edit brings that tab back",
		dock._active_tab_index, 0) and all_passed
	all_passed = _check("and takes the edit back there",
		dock._current_sheet.variables.has("mana"), false) and all_passed
	all_passed = _check("the tab it was pressed on is untouched",
		(dock._open_tabs[1].get("sheet") as EventSheetResource).variables.has("mana"), false) and all_passed
	dock.free()
	return all_passed


# ── 4b. An open from disk keeps the tabs already open ───────────────────────


## The stack is the host editor's, one for the whole dock, and every open from disk used to
## clear it - so opening a third sheet took the first two tabs' history with it. Nothing clears
## it now: the owner tag on each step is what keeps one tab's undo off another tab's sheet.
static func _run_open_keeps_other_tabs() -> bool:
	var all_passed: bool = true
	var dock: EventSheetDock = _dock()
	dock.setup(_sheet("first"))
	dock._perform_undoable_sheet_edit("Add hp", func() -> bool:
		dock._current_sheet.variables["hp"] = {"type": "int", "default": "3"}
		return true)
	var opened_path: String = _write_sheet_file()
	dock._load_sheet_from_path(opened_path)
	all_passed = _check("the file opened in a tab of its own",
		dock._open_tabs.size(), 2) and all_passed
	all_passed = _check("and the first tab's edit is still on the stack",
		dock._undo_redo_adapter.has_undo(), true) and all_passed
	dock._undo_redo_adapter.undo()
	all_passed = _check("undoing it brings its own tab back",
		dock._active_tab_index, 0) and all_passed
	all_passed = _check("and takes the edit back there",
		dock._current_sheet.variables.has("hp"), false) and all_passed
	# ...and it says so, because the tab under the reader has just changed for them.
	all_passed = _check("and says which sheet it landed on",
		dock._status_label.text.begins_with("Undid: Add hp, in "), true) and all_passed
	dock.free()
	return all_passed


## A step whose tab has been closed restores nothing - there is nowhere for it to go - and the
## reader is told that rather than watching Ctrl+Z do nothing at all.
static func _run_undo_of_a_closed_tab_says_so() -> bool:
	var all_passed: bool = true
	var dock: EventSheetDock = _dock()
	dock.setup(_sheet("first"))
	dock._open_sheet_in_tab(_sheet("second"), "")
	dock._perform_undoable_sheet_edit("Add hp", func() -> bool:
		dock._current_sheet.variables["hp"] = {"type": "int", "default": "3"}
		return true)
	dock._close_tab(1)
	dock._set_status("")
	dock._undo_redo_adapter.undo()
	all_passed = _check("an undo whose tab is gone says why nothing moved",
		dock._status_label.text,
		"⚠  That step belongs to a tab that has been closed - there is nothing to put it back into.") and all_passed
	all_passed = _check("and the tab still open is untouched",
		dock._current_sheet.variables.has("hp"), false) and all_passed
	dock.free()
	return all_passed


# ── 5. The vocabulary is kept when the sources match ─────────────────────────


static func _run_registry_kept() -> bool:
	var all_passed: bool = true
	var dock: EventSheetDock = _dock()
	dock.setup(_sheet("first"))
	dock._open_sheet_in_tab(_sheet("second"), "")
	var registry: EventSheetACERegistry = dock.get_ace_registry()
	var sample: ACEDefinition = _first_definition(registry)
	var builds_before: int = dock._tab_state.registry_builds()
	dock._activate_tab(0)
	dock._activate_tab(1)
	all_passed = _check("two switches with the same sources build no vocabulary",
		dock._tab_state.registry_builds(), builds_before) and all_passed
	all_passed = _check("the registry is the same object",
		dock.get_ace_registry(), registry) and all_passed
	all_passed = _check("and so is the definition it answers with",
		dock.get_ace_registry().find_definition(sample.provider_id, sample.id), sample) and all_passed

	# A sheet that lists a provider of its own is a different vocabulary, and says so.
	var sheet_with_provider: EventSheetResource = _sheet("third")
	sheet_with_provider.ace_provider_scripts = ["res://addons/eventsheet/runtime/demo_gameplay_actor.gd"]
	dock._open_sheet_in_tab(sheet_with_provider, "")
	all_passed = _check("a sheet with its own providers rebuilds the vocabulary",
		dock._tab_state.registry_builds(), builds_before + 1) and all_passed
	dock.free()
	return all_passed


# ── 6. The code panel's output is kept against the same revision ─────────────


static func _run_code_panel_cached() -> bool:
	var all_passed: bool = true
	var dock: EventSheetDock = _dock()
	dock.setup(_sheet("first"))
	dock._open_sheet_in_tab(_sheet("second"), "")
	dock._activate_tab(0)
	dock._code_panel_glue.toggle_code_panel()
	dock._code_panel_glue.refresh_code_panel()
	var shown: String = dock._code_edit.text
	all_passed = _check("the panel compiled something", shown.is_empty(), false) and all_passed
	all_passed = _check("and the tab kept that compile",
		str(dock._tab_state.cached_code().get("text", "")), shown) and all_passed
	dock._activate_tab(1)
	dock._activate_tab(0)
	all_passed = _check("the switch back shows the same output without compiling again",
		dock._code_edit.text, shown) and all_passed
	all_passed = _check("which is the kept one",
		str(dock._tab_state.cached_code().get("text", "")), shown) and all_passed
	var edited: bool = dock._perform_undoable_sheet_edit("Add hp", func() -> bool:
		dock._current_sheet.variables["hp"] = {"type": "int", "default": "3"}
		return true)
	all_passed = _check("the edit went through the funnel", edited, true) and all_passed
	all_passed = _check("an edit makes the kept output stale, so the panel compiles again",
		dock._code_edit.text.contains("hp"), true) and all_passed
	dock.free()
	return all_passed


# ── 7. Selection and scroll come back as they were ───────────────────────────


static func _run_selection_and_scroll() -> bool:
	var all_passed: bool = true
	var dock: EventSheetDock = _dock()
	var first: EventSheetResource = _sheet("first")
	dock.setup(first)
	dock._open_sheet_in_tab(_sheet("second"), "")
	dock._activate_tab(0)
	var viewport: EventSheetViewport = dock.get_viewport_control()
	var target: Resource = first.events[2] as Resource
	all_passed = _check("the row to select was found", viewport.select_resource(target), true) and all_passed
	var selected_index: int = viewport.get_selected_row_index()
	viewport.set_scroll_offset(24)
	var scroll_left_at: int = viewport.get_scroll_offset()
	dock._activate_tab(1)
	dock._activate_tab(0)
	all_passed = _check("the selection is the row it was left on",
		viewport.get_selected_context().get("source_resource", null), target) and all_passed
	all_passed = _check("at the same index",
		viewport.get_selected_row_index(), selected_index) and all_passed
	all_passed = _check("and the scroll is where it was left",
		viewport.get_scroll_offset(), scroll_left_at) and all_passed
	dock.free()
	return all_passed


# ── 8. The scroll range is laid out again on the way back ────────────────────

const SCROLL_PROBE := """extends SceneTree

signal frame_begun

var dock: EventSheetDock = null
var long_sheet: EventSheetResource = null
var short_sheet: EventSheetResource = null


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


# Runs before process_frame, so what stands here is what the frame before it drew.
func _process(_delta: float) -> bool:
	frame_begun.emit()
	return false


func _frames() -> void:
	for index: int in 4:
		await process_frame


# A tree restores the tabs of an earlier session, so a tab is found by its sheet and not by its number.
func _tab_of(sheet: EventSheetResource) -> int:
	for index: int in dock._open_tabs.size():
		if dock._open_tabs[index].get("sheet") == sheet:
			return index
	return -1


func _go(sheet: EventSheetResource, said: String = "") -> void:
	dock._activate_tab(_tab_of(sheet))
	# Before any frame is drawn: the place has to be right already.
	var first: String = "" if said.is_empty() else _place()
	await _frames()
	if not said.is_empty():
		var view: Control = dock.get_viewport_control()
		var scroll: ScrollContainer = view.get_parent()
		print("PROBE %s: whole %s, at %s%s" % [said, is_equal_approx(scroll.get_v_scroll_bar().max_value, view.size.y),
			first, "" if first == _place() else " then " + _place()])


# The row at the top of the view and how much of it is above the view, as the pixel says too little: a zoom
# wraps the rows to other heights. To the nearest 5 percent, as a scroll position is a whole pixel.
func _place() -> String:
	var view: EventSheetViewport = dock.get_viewport_control()
	var y: float = view.get_scroll_offset() / view.get_zoom_factor()
	var row: int = view._row_metrics_helper.row_index_at_y(y)
	return "row %d and %d%%" % [row, snappedi(
		(y - view._row_metrics_helper.row_top(row)) / view._row_metrics_helper.row_height(row) * 100.0, 5)]


func _to_row(row: int) -> void:
	var view: EventSheetViewport = dock.get_viewport_control()
	view.set_scroll_offset(roundi((view._row_metrics_helper.row_top(row)
		+ view._row_metrics_helper.row_height(row) * 0.25) * view.get_zoom_factor()))


func _there_and_back(said: String) -> void:
	await _frames()
	_to_row(190)
	await _frames()
	var width: float = (dock.get_viewport_control().get_parent() as Control).size.x
	await _go(short_sheet)
	var wider: bool = (dock.get_viewport_control().get_parent() as Control).size.x > width
	await _go(long_sheet, "%s, wider while away %s" % [said, wider])


func _say_whole(said: String) -> void:
	var view: Control = dock.get_viewport_control()
	print("PROBE %s: whole %s" % [said,
		is_equal_approx((view.get_parent() as ScrollContainer).get_v_scroll_bar().max_value, view.size.y)])


func _sheet(rows: int) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	for index: int in rows:
		var comment: CommentRow = CommentRow.new()
		# Many lengths, so that some rows wrap anew when the view is only a little narrower.
		comment.text = "row %d %s%s" % [index, "says more than one line holds ".repeat(index % 4 * 4), "on ".repeat(index % 37)]
		sheet.events.append(comment)
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	sheet.events.append(event)
	return sheet


func _run() -> void:
	dock = EventSheetEditor.new() as EventSheetDock
	root.size = Vector2i(1200, 700)
	root.add_child(dock)
	dock.size = Vector2(1200, 700)
	long_sheet = _sheet(200)
	short_sheet = _sheet(2)
	await _frames()
	dock._open_sheet_in_tab(long_sheet, "")
	await _frames()
	dock._open_sheet_in_tab(short_sheet, "")
	await _frames()
	await _go(long_sheet)
	var view: EventSheetViewport = dock.get_viewport_control()
	_to_row(31)
	for turn: int in 3:
		await _go(short_sheet)
		await _go(long_sheet, "return %d" % turn)
	# The long sheet has the minimap beside it and the short one has not, so the view is narrower on the way back.
	print("PROBE the minimap: %s" % dock._minimap.visible)
	for zoom: float in [1.25, 1.5]:
		view.set_zoom_factor(zoom)
		await _frames()
		_to_row(101)
		await _frames()
		await _go(short_sheet)
		await _go(long_sheet, "left and back at %d%%" % roundi(zoom * 100.0))
	# The code panel and the split view each put a container of their own around the sheet, and the panel's stays
	# when it is closed.
	dock._code_panel_glue.toggle_code_panel()
	await _there_and_back("the code panel open")
	dock._code_panel_glue.toggle_code_panel()
	await _there_and_back("the code panel closed again")
	root.size = Vector2i(2400, 700)
	dock.size = Vector2(2400, 700)
	view.set_zoom_factor(1.0)
	dock._multi_view._toggle_split_view()
	await _there_and_back("split view")
	dock._code_panel_glue.toggle_code_panel()
	await _there_and_back("split view and the code panel")
	dock._code_panel_glue.toggle_code_panel()
	dock._multi_view._toggle_split_view()
	root.size = Vector2i(1200, 700)
	dock.size = Vector2(1200, 700)
	await _frames()
	_to_row(31)
	for zoom: float in [2.0, 0.5, 1.0]:
		await _go(short_sheet)
		view.set_zoom_factor(zoom)
		await _frames()
		await _go(long_sheet, "at %d%% while away" % roundi(zoom * 100.0))
	await _go(short_sheet)
	var tab: Dictionary = dock._open_tabs[_tab_of(long_sheet)]
	tab["rev"] = int(tab.get("rev", 0)) + 1
	await _go(long_sheet, "rebuilt while away")
	view.zoom_in(Vector2(300.0, 200.0))
	await _frames()
	_say_whole("zoomed in front by the wheel")
	dock._apply_sheet_zoom(1.0)
	await _frames()
	dock._multi_view._toggle_split_view()
	await _frames()
	dock._multi_view._toggle_split_view()
	await _frames()
	_say_whole("split closed")
	_to_row(31)
	view.select_resource(long_sheet.events[200])
	await _frames()
	view.set_scroll_offset(1000000)
	var foot: int = view.get_scroll_offset()
	var height: float = (view.get_parent() as Control).size.y
	await _go(short_sheet)
	var grew: bool = (view.get_parent() as Control).size.y > height
	await _go(long_sheet)
	print("PROBE at the foot: the view was taller away %s, moved by %d" % [grew, view.get_scroll_offset() - foot])
	await _wheel_keeps_the_pointer_row()
	await _words_finish_under_the_view()
	await _edits_leave_the_top_row()
	quit()


# Where a view stood in every frame drawn while `what` was done to it, until the words of all its rows were
# built: the row at its top by what it says, and the share of it above the view.
func _frames_of(view: EventSheetViewport, what: Callable) -> String:
	await frame_begun
	var places: PackedStringArray = [_top_of(view)]
	what.call()
	var rest: int = 0
	while rest < 6:
		rest += int(view._word_filler.is_done())
		await frame_begun
		if places[-1] != _top_of(view):
			places.append(_top_of(view))
	return " then ".join(places)


func _top_of(view: EventSheetViewport) -> String:
	var area: Control = view.get_parent()
	var y: float = (area.global_position.y - view.global_position.y) / view.get_zoom_factor()
	var index: int = view._row_metrics_helper.row_index_at_y(y)
	var resource: Resource = view._row_at(index).source_resource
	var said: String = "a row"
	if resource is CommentRow:
		said = resource.text.left(8).strip_edges()
	elif resource is EventRow:
		said = "event %d" % view._row_at(index).event_number
	return "%s at %d%%" % [said, snappedi((y - view._row_metrics_helper.row_top(index)) / view._row_metrics_helper.row_height(index) * 100.0, 5)]


# An edit as the undo funnel ends one: the sheet is changed and the view is given a copy of it.
func _edit(change: Callable) -> void:
	change.call(dock._current_sheet.events)
	dock._restore_sheet_snapshot(dock._capture_sheet_snapshot())


func _new_comment() -> CommentRow:
	var comment: CommentRow = CommentRow.new()
	comment.text = "one more " + "that says more than one line holds ".repeat(12)
	return comment


# An event says what it prints and a comment stands over each, so both kinds of row come to the top.
func _long_sheet() -> EventSheetResource:
	var sheet: EventSheetResource = _sheet(0)
	sheet.events.clear()
	for index: int in 300:
		var comment: CommentRow = CommentRow.new()
		comment.text = "note %d %s" % [index, "says more than one line holds ".repeat(8 + index % 4 * 4)]
		sheet.events.append(comment)
		var event: EventRow = EventRow.new()
		event.trigger_provider_id = "Core"
		event.trigger_id = "OnProcess"
		var action: ACEAction = ACEAction.new()
		action.provider_id = "Core"
		action.ace_id = "PrintLog"
		action.codegen_template = "print({message})"
		action.params = {"message": "\\"%s\\"" % "a long line to print ".repeat(8 + index % 5 * 3)}
		event.actions.append(action)
		sheet.events.append(event)
	return sheet


func _edits_leave_the_top_row() -> void:
	dock._open_sheet_in_tab(_long_sheet(), "")
	dock._apply_sheet_zoom(1.0)
	await _frames()
	var view: EventSheetViewport = dock.get_viewport_control()
	view._word_filler.pump(100000000)
	await _frames()
	var steps: Array = [
		["an edit in view", 0, _edit.bind(func(rows: Array) -> void: rows[rows.size() - 180].enabled = false)],
		["an edit, an event at the top", 1, _edit.bind(func(rows: Array) -> void: rows[rows.size() - 180].enabled = false)],
		["a comment added above", 0, _edit.bind(func(rows: Array) -> void: rows.insert(20, _new_comment()))],
		["a comment added right above", 0, _edit.bind(func(rows: Array) -> void: rows.insert(rows.find(_at_top()), _new_comment()))],
		["three rows deleted above", 0, _edit.bind(func(rows: Array) -> void:
			for turn: int in 3:
				rows.remove_at(30))],
		["the top comment typed in", 0, _edit.bind(func(rows: Array) -> void:
			var comment: CommentRow = _at_top()
			comment.text += " and a few more words in it that need a line".repeat(3))],
		["the top row deleted", 0, _edit.bind(func(rows: Array) -> void: rows.erase(_at_top()))],
		["the top event moved below the next three", 1, _edit.bind(func(rows: Array) -> void: rows.insert(rows.find(_at_top()) + 6, rows.pop_at(rows.find(_at_top()))))],
		["the top event and the next two rows gone", 1, _edit.bind(func(rows: Array) -> void:
			var at: int = rows.find(_at_top())
			for turn: int in 3:
				rows.remove_at(at))],
		["the rows built again before the words are", 0, func() -> void:
			view.rebuild_rows()
			process_frame.connect(view.rebuild_rows, CONNECT_ONE_SHOT)],
	]
	for step: Array in steps:
		_to_row(_comment_from(400) + int(step[1]))
		await _frames()
		print("PROBE %s: %s" % [step[0], await _frames_of(view, step[2])])
	view.set_scroll_offset(1000000)
	await _frames()
	print("PROBE an edit at the foot: %s" % await _frames_of(view, _edit.bind(func(rows: Array) -> void: rows[5].enabled = false)))
	root.size = Vector2i(2400, 700)
	dock.size = Vector2(2400, 700)
	dock._multi_view._toggle_split_view()
	await _frames()
	var second: EventSheetViewport = dock._multi_view._split_viewport
	second.set_scroll_offset(9000)
	_to_row(_comment_from(400))
	await _frames()
	print("PROBE the first pane, edited in the second: %s" % await _frames_of(view,
		_edit.bind(func(rows: Array) -> void: rows[60].enabled = false)))
	second.set_scroll_offset(9000)
	await _frames()
	var kept: String = _top_of(second)
	print("PROBE the second pane, edited in the first: %s" % (await _frames_of(second,
		_edit.bind(func(rows: Array) -> void: rows[60].enabled = false)) == kept))
	dock._multi_view._toggle_split_view()
	root.size = Vector2i(1200, 700)
	dock.size = Vector2(1200, 700)
	await _frames()
	# Another sheet does not look for the row the last one was at: it stays at the pixel.
	_to_row(_comment_from(400))
	await _frames()
	var pixel: int = view.get_scroll_offset()
	dock._open_sheet_in_tab(_long_sheet(), "")
	print("PROBE another sheet starts where it did: %s" % (view.get_scroll_offset() == pixel))


func _comment_from(row: int) -> int:
	while not dock.get_viewport_control()._row_at(row).source_resource is CommentRow:
		row += 1
	return row


func _at_top() -> Resource:
	var view: EventSheetViewport = dock.get_viewport_control()
	return view._row_at(view._row_metrics_helper.row_index_at_y(view.get_scroll_offset() / view.get_zoom_factor())).source_resource


# Rows are measured from their line count until their words are built, and finishing them all moves the view
# by what stood above it. Near the foot that is past where the sheet ended before it grew.
func _words_finish_under_the_view() -> void:
	var sheet: EventSheetResource = _sheet(0)
	for index: int in 600:
		var event: EventRow = EventRow.new()
		event.trigger_provider_id = "Core"
		event.trigger_id = "OnProcess"
		var action: ACEAction = ACEAction.new()
		action.provider_id = "Core"
		action.ace_id = "PrintLog"
		action.codegen_template = "print({message})"
		action.params = {"message": "\\"%s\\"" % "a long line to print ".repeat(12)}
		event.actions.append(action)
		sheet.events.append(event)
	dock._open_sheet_in_tab(sheet, "")
	await _frames()
	var view: EventSheetViewport = dock.get_viewport_control()
	_to_row(540)
	await process_frame
	await process_frame
	_to_row(540)
	var pending: bool = not view._word_filler.is_done()
	var before: String = _place()
	view.settle_all_row_heights()
	var after: String = _place()
	await _frames()
	print("PROBE words finished near the foot: pending %s, kept %s" % [pending,
		before == after and after == _place()])


func _wheel_keeps_the_pointer_row() -> void:
	var sheet: EventSheetResource = _sheet(0)
	for index: int in 120:
		var comment: CommentRow = CommentRow.new()
		comment.text = "note %d %s" % [index, "says more than one line holds ".repeat(index % 4 * 4)]
		sheet.events.append(comment)
		var event: EventRow = EventRow.new()
		event.trigger_provider_id = "Core"
		event.trigger_id = "OnProcess"
		for line: int in 1 + index % 3:
			var action: ACEAction = ACEAction.new()
			action.provider_id = "Core"
			action.ace_id = "PrintLog"
			action.codegen_template = "print({message})"
			action.params = {"message": "\\"%s\\"" % "a long line to print ".repeat(index % 5 * 3)}
			event.actions.append(action)
		sheet.events.append(event)
	dock._open_sheet_in_tab(sheet, "")
	await _frames()
	dock._apply_sheet_zoom(1.0)
	await _frames()
	var view: EventSheetViewport = dock.get_viewport_control()
	var area: ScrollContainer = view.get_parent() as ScrollContainer
	var middle: Vector2 = area.global_position + Vector2(400.0, 300.0)
	_to_row(140)
	await _frames()
	await _wheel("in once, mid sheet", middle, MOUSE_BUTTON_WHEEL_UP, 1)
	await _wheel("out once, mid sheet", middle, MOUSE_BUTTON_WHEEL_DOWN, 1)
	await _wheel("out twice in a frame", middle, MOUSE_BUTTON_WHEEL_DOWN, 2)
	await _wheel("in four times in a frame", middle, MOUSE_BUTTON_WHEEL_UP, 4)
	await _wheel("in at the right edge, sideways", area.global_position + Vector2(area.size.x - 100.0, 200.0),
		MOUSE_BUTTON_WHEEL_UP, 1)
	await _wheel("out sideways", area.global_position + Vector2(area.size.x - 100.0, 200.0), MOUSE_BUTTON_WHEEL_DOWN, 2)
	dock._apply_sheet_zoom(1.0)
	await _frames()
	view.set_scroll_offset(1000000)
	await _frames()
	var low: Vector2 = area.global_position + Vector2(300.0, area.size.y - 60.0)
	await _wheel("in near the foot", low, MOUSE_BUTTON_WHEEL_UP, 1)
	await _wheel("in again near the foot", low, MOUSE_BUTTON_WHEEL_UP, 1)
	# The words of the rows above finish while the reader zooms, which moves the view by what those rows grew:
	# in the frame of the notch, and in the last one before the place is read.
	for frame: int in [0, 4]:
		await _hold_words()
		await _wheel("words finished %d frames after a notch" % frame, low, MOUSE_BUTTON_WHEEL_UP, 1, frame)


# At the foot of the sheet as it is just after a rebuild, with only the words in view built until told.
func _hold_words() -> void:
	dock._apply_sheet_zoom(1.0)
	var view: EventSheetViewport = dock.get_viewport_control()
	view.rebuild_rows()
	if process_frame.is_connected(view._word_filler._on_frame):
		process_frame.disconnect(view._word_filler._on_frame)
		view._word_filler._scheduled = false
	await _frames()
	view.set_scroll_offset(1000000)
	await _frames()


func _under(point: Vector2) -> Array:
	var view: EventSheetViewport = dock.get_viewport_control()
	var local: Vector2 = view.get_global_transform().affine_inverse() * point
	var y: float = local.y / view.get_zoom_factor()
	var row: int = view._row_metrics_helper.row_index_at_y(y)
	return [row, (y - view._row_metrics_helper.row_top(row)) / view._row_metrics_helper.row_height(row),
		local.x / view.get_zoom_factor()]


func _wheel(said: String, point: Vector2, button: MouseButton, notches: int, finish_words: int = -1) -> void:
	# A place is read as a frame begins. Later in it the words may finish, and the scroll position has then
	# moved on while the canvas follows only before the frame is drawn.
	await frame_begun
	var view: EventSheetViewport = dock.get_viewport_control()
	var area: ScrollContainer = view.get_parent() as ScrollContainer
	var before: Array = _under(point)
	var zoom_before: float = view.get_zoom_factor()
	for notch: int in notches:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = button
		event.ctrl_pressed = true
		event.pressed = true
		event.position = point
		event.global_position = point
		root.push_input(event)
	var pending: bool = not view._word_filler.is_done()
	for frame: int in 5:
		if frame > 0:
			await process_frame
		if frame == finish_words:
			view._word_filler.pump(100000000)
	await frame_begun
	var after: Array = _under(point)
	var zoom: float = view.get_zoom_factor()
	var height: float = view._row_metrics_helper.row_height(after[0]) * zoom
	var down: bool = after[0] == before[0] and absf(after[1] - before[1]) * height <= 3.0
	var across: float = (after[2] - before[2]) * zoom
	var bar: HScrollBar = area.get_h_scroll_bar()
	# A sheet that cannot scroll further sideways stops at its end.
	var sideways: bool = absf(across) <= 3.0 or (across > 0.0 and bar.value <= 0.0) \\
		or (across < 0.0 and bar.value >= bar.max_value - bar.page)
	var kept: String = "kept" if down and sideways and zoom != zoom_before else \\
		"lost: row %d %.2f %d to row %d %.2f %d" % [before[0], before[1], before[2], after[0], after[1], after[2]]
	print("PROBE %s: %s%s" % [said, "" if finish_words < 0 else "pending %s, " % pending, kept])
"""


## A test runs before there is a tree, and only a tree lays a scroll container out, so a process of its own asks.
static func _run_scroll_range_in_a_window() -> bool:
	var path: String = SUPPORT.own_path("tab_scroll_probe.gd")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(SCROLL_PROBE)
	file.close()
	var output: Array = []
	OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", ProjectSettings.globalize_path(path)], output, true)
	var said: PackedStringArray = []
	for line: String in str(output[0]).split("\n"):
		if line.begins_with("PROBE "):
			said.append(line.strip_edges().trim_prefix("PROBE "))
	return _check("every return shows the whole sheet where it was left", said, PackedStringArray([
		"return 0: whole true, at row 31 and 25%",
		"return 1: whole true, at row 31 and 25%",
		"return 2: whole true, at row 31 and 25%",
		"the minimap: true",
		"left and back at 125%: whole true, at row 101 and 25%",
		"left and back at 150%: whole true, at row 101 and 25%",
		"the code panel open, wider while away true: whole true, at row 190 and 25%",
		"the code panel closed again, wider while away true: whole true, at row 190 and 25%",
		"split view, wider while away true: whole true, at row 190 and 25%",
		"split view and the code panel, wider while away true: whole true, at row 190 and 25%",
		"at 200% while away: whole true, at row 31 and 25%",
		"at 50% while away: whole true, at row 31 and 25%",
		"at 100% while away: whole true, at row 31 and 25%",
		"rebuilt while away: whole true, at row 31 and 25%",
		"zoomed in front by the wheel: whole true",
		"split closed: whole true",
		"at the foot: the view was taller away true, moved by 0",
		"in once, mid sheet: kept",
		"out once, mid sheet: kept",
		"out twice in a frame: kept",
		"in four times in a frame: kept",
		"in at the right edge, sideways: kept",
		"out sideways: kept",
		"in near the foot: kept",
		"in again near the foot: kept",
		"words finished 0 frames after a notch: pending true, kept",
		"words finished 4 frames after a notch: pending true, kept",
		"words finished near the foot: pending true, kept true",
		"an edit in view: note 200 at 25%",
		"an edit, an event at the top: event 201 at 25%",
		"a comment added above: note 200 at 25%",
		"a comment added right above: note 200 at 25%",
		"three rows deleted above: one more at 25%",
		"the top comment typed in: note 201 at 25%",
		"the top row deleted: note 201 at 25% then note 200 at 60%",
		"the top event moved below the next three: event 201 at 25% then note 202 at 55%",
		"the top event and the next two rows gone: note 203 at 25% then note 200 at 95%",
		"the rows built again before the words are: note 202 at 25%",
		"an edit at the foot: event 296 at 95%",
		"the first pane, edited in the second: note 202 at 25%",
		"the second pane, edited in the first: true",
		"another sheet starts where it did: true"]))


# ── Fixtures ─────────────────────────────────────────────────────────────────


static func _dock() -> EventSheetDock:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	return dock


## A small sheet the canvas draws a row for per entry, so the selection pins have rows to land on.
static func _sheet(name_hint: String) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	for index: int in range(4):
		var comment: CommentRow = CommentRow.new()
		comment.text = "%s row %d" % [name_hint, index]
		sheet.events.append(comment)
	return sheet


## A real file on disk for the pins that must go through the OPEN path rather than round a tab
## in memory - the open is where the undo log used to be cleared.
static func _write_sheet_file() -> String:
	var path: String = "user://tab_retention_opened.gd"
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("extends Node" + "\n")
	file.close()
	return path


## The definition the identity pin uses: the first the registry lists once they are sorted, so the
## walk names none of them by hand and cannot depend on registration order.
static func _first_definition(registry: EventSheetACERegistry) -> ACEDefinition:
	var by_key: Dictionary = {}
	var keys: Array[String] = []
	for definition: ACEDefinition in registry.get_all_definitions():
		if definition == null:
			continue
		var key: String = "%s.%s" % [definition.provider_id, definition.id]
		by_key[key] = definition
		keys.append(key)
	keys.sort()
	return by_key.get(keys[0]) if not keys.is_empty() else null


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("tab_retention_test", label, actual, expected)

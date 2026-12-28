@tool
class_name EventSheetPanelEdit
extends RefCounted

# Editing the selected event in the GDScript panel (an event inside another event as well as one at the top).
#
# The panel beside the sheet shows the whole file as the GDScript it is. While an event at the top of a
# script is selected, the lines THAT EVENT writes become editable and everything else stays read only
# (a CodeEdit cannot be part read-only, so every change is checked against the lines outside the event
# and put back at once if it touched one). Ctrl+Enter, or clicking away, reads the lines back with the
# importer that opens .gd files and replaces the event's rows with what they now say, as one undo step.
#
# A line that reads as no row stays a GDScript block inside the event; a line the reader cannot
# make the same code of (the rows would write something else) keeps the whole edit as one block holding
# the lines exactly as typed. Nothing typed is dropped and the rest of the file is never touched, so a
# file that opens and saves untouched still does so byte for byte.

const CHECK_PATH := "res://addons/eventsheet/editor/interaction/practice_check.gd"
const LINT_PATH := "res://addons/eventsheet/ace/gdscript_lint.gd"

var _dock: Control = null
## The event being edited, by uid (an edit elsewhere replaces every resource with a copy).
var _uid: String = ""
## The editable lines, 0-based and inclusive, in the panel's text as it is now.
var _range: Vector2i = Vector2i(-1, -1)
## The whole panel text as of the last accepted state: what a refused change goes back to.
var _snapshot: String = ""
## The editable lines as they were when the event was selected, to know whether anything changed.
var _original: String = ""
var _lines_after: int = 0
## How many tabs the event's lines sit in: 1 at the top of a function, more for an event inside another.
var _indent: int = 1
var _busy: bool = false
var _warned: bool = false
var _wired: bool = false


func init(dock: Control) -> void:
	_dock = dock


func is_active() -> bool:
	return _range.x >= 0


func is_dirty() -> bool:
	return is_active() and _range_text() != _original


## The text of the editable lines.
func _range_text() -> String:
	var edit: CodeEdit = _dock._code_edit
	var lines: PackedStringArray = PackedStringArray()
	for line: int in range(_range.x, _range.y + 1):
		lines.append(edit.get_line(line))
	return "\n".join(lines)


# ── The panel's own writes (the sheet recompiled into it) are not the reader's edits ───────────────


func begin_replace() -> void:
	_busy = true


func end_replace() -> void:
	_busy = false
	_range = Vector2i(-1, -1)
	if _dock._code_edit != null:
		_snapshot = _dock._code_edit.text
		_dock._code_edit.editable = false


# ── Following the selection ────────────────────────────────────────────────────────────────────────


## Called by the panel just before it moves its highlight: an edit that is still waiting is applied
## first, to the event it was made on.
func before_highlight() -> bool:
	return is_dirty() and apply()


## Whether `selected` is the event whose lines are being edited right now.
func keeps_editing(selected: Resource) -> bool:
	return is_dirty() and selected is EventRow and (selected as EventRow).event_uid == _uid


## Called with the line range the selected row writes ({-1,-1} for none). Makes those lines editable
## when the row is an event of a script or inside another event, and nothing otherwise.
func after_highlight(selected: Resource, lines: Vector2i) -> void:
	var edit: CodeEdit = _dock._code_edit
	if edit == null:
		return
	_wire(edit)
	var event: EventRow = selected as EventRow
	if event == null or lines.x < 0 or _dock._current_sheet == null \
			or EventSheetPracticeCheck.find_event(_dock._current_sheet.events, event.event_uid) == null \
			or not bool(load(CHECK_PATH).can_practise(_dock._current_sheet, event)):
		clear()
		return
	_uid = event.event_uid
	_range = lines
	_snapshot = edit.text
	_original = _range_text()
	_indent = 1
	for first: String in _original.split("\n"):
		if not first.strip_edges().is_empty():
			_indent = maxi(1, first.length() - first.lstrip("\t").length())
			break
	_lines_after = edit.get_line_count() - 1 - _range.y
	_warned = false
	edit.editable = true
	_show_hint(true)


func clear() -> void:
	_range = Vector2i(-1, -1)
	_uid = ""
	if _dock._code_edit != null:
		_dock._code_edit.editable = false
	_show_hint(false)


## The panel says one thing about itself at a time, in the line above it: what it is, or which lines of it
## can be typed in.
func _show_hint(on: bool) -> void:
	if _dock._side_panel == null:
		return
	var hint: Label = _dock._side_panel.get_node_or_null("EventSheetPanelHint") as Label
	if hint == null:
		return
	hint.text = EventSheetL10n.translate("The selected event's lines are editable; the rest stay read only. Ctrl+Enter or clicking away applies.") if on \
		else EventSheetL10n.translate("The plain GDScript your sheet compiles to, refreshed as you edit. Your game ships this, with no runtime dependency.")


func _wire(edit: CodeEdit) -> void:
	if _wired:
		return
	_wired = true
	edit.text_changed.connect(_on_text_changed)
	edit.focus_exited.connect(_on_focus_exited)
	edit.gui_input.connect(_on_gui_input)


# ── The guard: a change outside the event's lines is put back ──────────────────────────────────────


func _on_text_changed() -> void:
	if _busy or not is_active():
		return
	var edit: CodeEdit = _dock._code_edit
	var before: PackedStringArray = _snapshot.split("\n")
	var now: PackedStringArray = edit.text.split("\n")
	var held: bool = now.size() >= _range.x + _lines_after + 1
	if held:
		for line: int in range(_range.x):
			if now[line] != before[line]:
				held = false
				break
	if held:
		for offset: int in range(1, _lines_after + 1):
			if now[now.size() - offset] != before[before.size() - offset]:
				held = false
				break
	if not held:
		var caret_line: int = edit.get_caret_line()
		var caret_column: int = edit.get_caret_column()
		_busy = true
		edit.text = _snapshot
		_busy = false
		edit.set_caret_line(clampi(caret_line, _range.x, _range.y))
		edit.set_caret_column(caret_column)
		if not _warned:
			_warned = true
			_dock._set_status(EventSheetL10n.translate("Only the selected event's lines can be edited here; the rest of the file stays as it is."))
		return
	_snapshot = edit.text
	_range.y = now.size() - _lines_after - 1


func _on_focus_exited() -> void:
	if is_dirty():
		apply()


func _on_gui_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and key.is_command_or_control_pressed() \
			and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER) and is_active():
		_dock._code_edit.accept_event()
		if is_dirty():
			apply()


# ── Applying ───────────────────────────────────────────────────────────────────────────────────────


## The edited lines as typed, taken out to the margin the way the reader takes them.
func edited_text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for line: String in _range_text().split("\n"):
		lines.append(EventSheetPracticeCheck.dedent(line, _indent))
	return "\n".join(lines).strip_edges(false, true)


## Reads the edited lines back and replaces the event's rows with what they say. One undo step. A text
## that is not valid GDScript changes nothing and says so; the panel keeps what was typed.
func apply() -> bool:
	if not is_active() or _dock._current_sheet == null:
		return false
	var event: EventRow = EventSheetPracticeCheck.find_event(_dock._current_sheet.events, _uid)
	if event == null:
		clear()
		return false
	var text: String = edited_text()
	var failure: String = str(load(LINT_PATH).structural_syntax_error(text))
	if not failure.is_empty():
		_dock._set_status(EventSheetL10n.translate("Not applied - %s") % failure, true)
		return false
	var before_lines: PackedStringArray = _original.split("\n")
	var made: Array = EventSheetPracticeCheck.rows_for_edit(_dock._current_sheet, event, text)
	if made.is_empty():
		_dock._set_status(EventSheetL10n.translate("Not applied: those lines would change the file outside this event, so it is unchanged.")
			if EventSheetPracticeCheck.refused_outside
			else EventSheetL10n.translate("Those lines could not be read, so the event is unchanged."), true)
		return false
	var uid: String = _uid
	var summary: String = receipt(before_lines, text.split("\n"))
	var number: int = _event_number(event)
	_original = _range_text()
	var changed: bool = _dock._perform_undoable_sheet_edit("Edit Event In Panel", func() -> bool:
		return EventSheetPracticeCheck.replace_event(_dock._current_sheet.events, uid, made))
	if not changed:
		return false
	_dock._refresh_after_edit()
	_dock._mark_dirty(EventSheetL10n.translate("Event %d: %s") % [number, summary] if number > 0
		else EventSheetL10n.translate("Event edited: %s") % summary)
	var first: EventRow = made[0] as EventRow
	if first != null:
		_dock._idea_strip.note_edit_receipt(first.event_uid, number, summary, _idea_of_first_added(before_lines, text.split("\n")))
	if first != null and _dock._viewport != null:
		var live: EventRow = EventSheetPracticeCheck.find_event(_dock._current_sheet.events, first.event_uid)
		if live != null:
			_dock._viewport.select_resource(live, true)
			if _dock._idea_strip.has_receipt():
				_dock._update_row_help_strip(_dock._viewport.get_selected_row_data())
	return true


## The idea (an id in the idea table) of the first line the edit ADDED, not one it only changed: a line
## that replaced another is the same line changed. "" when the edit added none.
static func _idea_of_first_added(before: PackedStringArray, after: PackedStringArray) -> String:
	var left: Array = []
	for line: String in before:
		left.append(line.strip_edges())
	var added: Array = []
	for line: String in after:
		var at: int = left.find(line.strip_edges())
		if at >= 0:
			left.remove_at(at)
		elif not line.strip_edges().is_empty():
			added.append(line.strip_edges())
	var net_new: Array = added.slice(mini(added.size(), left.size()))
	if net_new.is_empty():
		return ""
	return str(EventSheetPracticeCheck.idea_of(PackedStringArray([str(net_new[0])])).get("id", ""))


func _event_number(event: EventRow) -> int:
	var view: Variant = _dock._active_view()
	if view == null:
		return 0
	var found: Dictionary = view.rows_for_resources([event])
	var rows: Array = found.get("rows", [])
	return (rows[0] as EventRowData).event_number if not rows.is_empty() else 0


## What an edit did, in words: how many lines changed, were added or were taken out, and the idea
## the first line added is.
static func receipt(before: PackedStringArray, after: PackedStringArray) -> String:
	# Lines are matched by their words, so a line put in the middle is one added, not every line after it changed.
	var left: Array = []
	for line: String in before:
		left.append(line.strip_edges())
	var added: int = 0
	for line: String in after:
		var at: int = left.find(line.strip_edges())
		if at >= 0:
			left.remove_at(at)
		else:
			added += 1
	var gone: int = left.size()
	var changed: int = mini(added, gone)
	added -= changed
	gone -= changed
	var parts: PackedStringArray = PackedStringArray()
	# The first part carries the noun ("1 line changed"); the ones after it are short ("1 added"), so
	# the whole answer stays short enough for the status line.
	if changed > 0:
		parts.append(EventSheetL10n.counted("1 line changed", "%d lines changed", changed))
	if added > 0:
		parts.append(EventSheetL10n.counted("1 line added", "%d lines added", added) if parts.is_empty() else EventSheetL10n.translate("%d added") % added)
	if gone > 0:
		parts.append(EventSheetL10n.counted("1 line taken out", "%d lines taken out", gone) if parts.is_empty() else EventSheetL10n.translate("%d taken out") % gone)
	if parts.is_empty():
		return EventSheetL10n.translate("nothing changed")
	return ", ".join(parts)

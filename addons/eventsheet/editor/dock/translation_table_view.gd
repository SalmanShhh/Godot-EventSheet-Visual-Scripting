# Godot EventSheets - the translation table: one catalog at a time, and only the rows on screen.
#
# A toolbar (which catalog when there are several, the window's own buttons, a filter box and Missing
# only), a custom-drawn grid and one line under it. The grid is ONE Control that draws the forty-odd
# rows it has room for straight from the table model, so a catalog of a million lines costs what a
# catalog of forty does: no Tree item or ItemList entry exists per line, and a row is only split into
# cells when it scrolls into view. It is drawn in the look of a Tree: the text the game shows (the
# English, the key in its tooltip when they differ), then one column for every language a player can
# be offered, its progress in the title. A cell still empty reads "Missing" in the warning colour,
# and a line the last scan did not find in the game is greyed. A language cell is typed into where it
# is: double-click or Enter, then Enter keeps it and Escape puts it away. A text with a line break in
# it is typed on one line, its breaks written \n.
#
# THE API A WINDOW BINDS TO: show_catalogs() fills the picker, open_catalog() shows one file,
# set_filter() / set_search() drive the toolbar from code, say() puts a result on the line under the
# grid, line_opened(row) fires on a right-click (or Enter on the text), cell_typed(row, language)
# after a typed cell is saved, step_line() moves to the next or previous shown line, and `table` is
# the model to read and write the line through (key, cells, cell, set_cell).
#
# DELIBERATELY NO `class_name`: the window that shows it loads it by path when it opens.
@tool
extends VBoxContainer

## A line was asked for: right-clicked, or Enter on its text. `row` is its index in the catalog file.
signal line_opened(row: int)
## A cell typed in the grid was written to the catalog.
signal cell_typed(row: int, language: String)
## The Missing only tick was pressed.
signal missing_toggled(on: bool)

const ReadingDoors := preload("res://addons/eventsheet/editor/interaction/reading_doors.gd")
const TABLE_PATH := "res://addons/eventsheet/editor/translation_table.gd"
## The text column takes this much of a language column.
const KEY_SHARE := 1.1
const CELL_PAD := 7.0
const WHEEL_ROWS := 3

## The model: the catalog on show, read in pages.
var table: RefCounted = null
## The folder the catalogs live under, so the picker can name each by its place in it.
var catalog_root: String = ""
## The keys the last scan did not find anywhere in the game, as a set.
var unfound: Dictionary = {}
## The row above the grid; the window puts its own buttons in it, before the filter box.
var tool_bar: HBoxContainer = null

var _picker: OptionButton = null
var _search: LineEdit = null
var _missing_only: CheckBox = null
var _canvas: Control = null
var _scroll: VScrollBar = null
var _status: Label = null
## The field typed into, over the cell it was opened on.
var _field: LineEdit = null
var _field_row: int = -1
var _field_language: String = ""
var _field_opened_with: String = ""
var _field_key: String = ""
## True while the open cell's text has line breaks, which the field shows and takes as \n.
var _field_breaks: bool = false
## The file's fingerprint when it was read, so a cell is never written over a newer file.
var _read_as: String = ""
var _filter: String = "all"
## True while every row is shown; otherwise `_rows` lists the shown ones in file order.
var _every: bool = true
var _rows: PackedInt32Array = PackedInt32Array()
var _selected: int = -1
## The picked column: 0 the text, then the languages.
var _column: int = 0
var _hovered: int = -1
## What the last button said, until the reader searches, filters or turns to another file.
var _said: String = ""
var _said_warns: bool = false
var _said_tip: String = ""


func _init() -> void:
	table = load(TABLE_PATH).new()
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	tool_bar = HBoxContainer.new()
	_picker = EventSheetPopupUI.described_option()
	_picker.fit_to_longest_item = false
	_picker.custom_minimum_size.x = EventSheetPalette.scaled_f(130.0)
	_picker.clip_text = true
	_picker.accessibility_name = EventSheetL10n.translate("File")
	_picker.item_selected.connect(func(index: int) -> void:
		_said = ""
		open_catalog(str(_picker.get_item_metadata(index))))
	_picker.visible = false
	tool_bar.add_child(_picker)
	_search = LineEdit.new()
	_search.placeholder_text = EventSheetL10n.translate("Filter Text")
	_search.accessibility_name = _search.placeholder_text
	_search.clear_button_enabled = true
	_search.right_icon = EventSheetEditorIcons.icon("Search")
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.custom_minimum_size.x = EventSheetPalette.scaled_f(110.0)
	_search.text_changed.connect(func(_text: String) -> void:
		_said = ""
		_refilter())
	tool_bar.add_child(_search)
	_missing_only = CheckBox.new()
	_missing_only.text = EventSheetL10n.translate("Missing only")
	_missing_only.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(
		"Only the lines a language still has no text for. Ticking it also looks for lines the game no longer says."))
	_missing_only.toggled.connect(func(on: bool) -> void:
		_said = ""
		set_filter("missing" if on else "all")
		missing_toggled.emit(on))
	tool_bar.add_child(_missing_only)
	add_child(tool_bar)
	# The grid sits on the ground a list has in this editor, a margin inside it.
	var ground: MarginContainer = MarginContainer.new()
	ground.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "top", "right", "bottom"]:
		ground.add_theme_constant_override("margin_%s" % side, roundi(EventSheetPalette.scaled_f(6.0)))
	ground.draw.connect(func() -> void:
		var variation: StringName = &"TreeSecondary" if ground.has_theme_stylebox("panel", &"TreeSecondary") else &"Tree"
		ground.draw_style_box(ground.get_theme_stylebox("panel", variation), Rect2(Vector2.ZERO, ground.size)))
	var body: HBoxContainer = HBoxContainer.new()
	_canvas = Control.new()
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size = Vector2(0.0, EventSheetPalette.scaled_f(260.0))
	_canvas.clip_contents = true
	_canvas.focus_mode = Control.FOCUS_ALL
	_canvas.accessibility_name = EventSheetL10n.translate("Lines")
	# Its tooltips are the game's own words and names, and already translated sentences.
	_canvas.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_canvas.draw.connect(_draw_rows)
	_canvas.gui_input.connect(_on_canvas_input)
	_canvas.resized.connect(func() -> void:
		finish_typing(true)
		_redraw())
	_canvas.focus_entered.connect(func() -> void: _canvas.queue_redraw())
	_canvas.focus_exited.connect(func() -> void: _canvas.queue_redraw())
	_canvas.mouse_exited.connect(func() -> void:
		_hovered = -1
		_canvas.queue_redraw())
	body.add_child(_canvas)
	_scroll = VScrollBar.new()
	_scroll.step = 1.0
	_scroll.value_changed.connect(func(_value: float) -> void:
		finish_typing(true)
		_redraw())
	body.add_child(_scroll)
	ground.add_child(body)
	add_child(ground)
	_field = LineEdit.new()
	_field.visible = false
	_field.text_submitted.connect(func(_text: String) -> void: finish_typing(true, true))
	_field.focus_exited.connect(func() -> void: finish_typing(true))
	_field.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			_field.accept_event()
			finish_typing(false, true))
	_canvas.add_child(_field)
	_status = Label.new()
	_status.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# The line gives way with an ellipsis rather than widening the window around it.
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_status)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			finish_typing(true))


## Fills the catalog picker with `paths` (each named by its place under `root`) and opens `chosen`,
## or the first one.
func show_catalogs(paths: PackedStringArray, root: String = "", chosen: String = "") -> void:
	finish_typing(true)
	catalog_root = root
	_picker.clear()
	for path: String in paths:
		var place: String = path.trim_prefix(root.rstrip("/")).lstrip("/") if not root.is_empty() else path.get_file()
		# A studio catalog made beside a hand-made one says the same folder's text.
		var folder: String = place.get_basename().trim_suffix(_scan().EXTRACTED_SUFFIX)
		EventSheetPopupUI.add_described_item(_picker, place,
			EventSheetL10n.translate("The text the files at the top of the project say.") if folder == "strings"
			else EventSheetL10n.translate("The text the files in %s say.") % ("res://%s/" % folder), path)
	_picker.visible = paths.size() > 1
	var start: String = chosen if paths.has(chosen) else (paths[0] if not paths.is_empty() else "")
	if not start.is_empty():
		_picker.select(paths.find(start))
		EventSheetPopupUI.follow_description(_picker)
	open_catalog(start)


## Shows one catalog. {ok, message, rows} from the model.
func open_catalog(path: String) -> Dictionary:
	finish_typing(true)
	var outcome: Dictionary = table.open(path)
	_read_as = FileAccess.get_md5(path) if FileAccess.file_exists(path) else ""
	_selected = -1
	_column = 0
	_refilter()
	return outcome


## "all" or "missing".
func set_filter(filter: String) -> void:
	_filter = filter
	_missing_only.set_pressed_no_signal(filter == "missing")
	_refilter()


func set_search(text: String) -> void:
	_search.text = text
	_said = ""
	_refilter()


## Puts a button's result on the line under the grid. `warns` when something was left out, with what
## it was in `tip`.
func say(text: String, warns: bool = false, tip: String = "") -> void:
	_said = text
	_said_warns = warns
	_said_tip = tip
	_show_line()


## How many lines the toolbar choice shows, and the catalog row of the n-th of them.
func shown_count() -> int:
	return table.row_count() if _every else _rows.size()


func shown_row(index: int) -> int:
	return index if _every else _rows[index]


## Selects the next (step 1) or previous (step -1) shown line, scrolls it into view, opens it, and
## returns its row (-1 when nothing is shown). Previous from the first wraps to the last.
func step_line(step: int) -> int:
	var count: int = shown_count()
	if count == 0:
		return -1
	var at: int = _shown_index(_selected)
	at = posmod(at + step, count) if at >= 0 else (0 if step > 0 else count - 1)
	select_row(shown_row(at))
	line_opened.emit(_selected)
	return _selected


## Marks `row` as the chosen line and scrolls it into view.
func select_row(row: int) -> void:
	_selected = row
	var at: int = _shown_index(row)
	if at >= 0 and (at < int(_scroll.value) or at >= int(_scroll.value) + _visible_rows()):
		_scroll.value = clampi(at - _visible_rows() / 2, 0, maxi(0, count_scrollable()))
	_describe_selection()
	_redraw()


## The line under the grid as it reads now.
func status_text() -> String:
	return _status.text


## What stands in the grid's place while it has no line to show, or nothing.
func empty_text() -> String:
	if shown_count() > 0:
		return ""
	if table.row_count() == 0:
		return EventSheetL10n.translate("No lines yet - Scan Project fills it.")
	if not _search.text.strip_edges().is_empty():
		return EventSheetL10n.translate("No line holds that text.")
	return EventSheetL10n.translate("Nothing is missing.")


func count_scrollable() -> int:
	return shown_count() - _visible_rows()

# ── Typing into a cell ──────────────────────────────────────────────────────────────


## Opens the text field over the picked line's cell of the `column`-th column. A catalog made by hand
## is never written, so it opens nothing there and says why.
func type_into(row: int, column: int) -> void:
	finish_typing(true)
	var columns: Array = _layout(_canvas.size.x)
	if _shown_index(row) < 0 or column < 1 or column >= columns.size():
		return
	select_row(row)
	_column = column
	if not _scan().is_studio_catalog(table.path):
		say(EventSheetL10n.translate("%s was made by hand, so nothing is written to it.") % table.path.get_file(), true)
		return
	var box: Rect2 = _cell_rect(row, columns[column])
	_field_row = row
	_field_language = str(columns[column].column)
	_field_key = table.key(row)
	_field_opened_with = table.cell(row, _field_language)
	_field_breaks = _source(row).contains("\n") or _field_opened_with.contains("\n")
	if _field_breaks:
		_field_opened_with = _field_opened_with.replace("\n", "\\n")
	_field.placeholder_text = EventSheetL10n.translate("Write %s for a line break.") % "\\n" if _field_breaks else ""
	_field.tooltip_text = _field.placeholder_text
	_field.text = _field_opened_with
	_field.accessibility_name = "%s, %s" % [_source(row), _language_name(_field_language)]
	_field.position = box.position
	_field.size = Vector2(box.size.x, maxf(box.size.y, _field.get_combined_minimum_size().y))
	_field.show()
	_hold_escape(true)
	if _field.is_inside_tree():
		_field.grab_focus()
		_field.select_all()


## Closes the field. `keep` writes what it holds, only where it changed: a cell opened and left writes
## nothing. `back` hands the keyboard to the grid again.
func finish_typing(keep: bool, back: bool = false) -> void:
	if _field_row < 0:
		return
	var row: int = _field_row
	var typed: String = _field.text
	_field_row = -1
	_field.hide()
	if keep and typed != _field_opened_with:
		_write(row, _field_language, typed.replace("\\n", "\n") if _field_breaks else typed, back)
	if back and _canvas.is_inside_tree():
		_canvas.grab_focus()
	_hold_escape.call_deferred(false)


## Writes one typed cell. `go_on` is Enter: the list is filtered again, and a line that no longer
## belongs in it hands the pick to the line that took its place. A click elsewhere leaves the list as it
## is until it is next filtered, so no line moves away from under the pointer.
func _write(row: int, language: String, typed: String, go_on: bool) -> void:
	# The file changed since it was read: read it again, and find the line by its key.
	if FileAccess.get_md5(table.path) != _read_as:
		go_on = true
		table.open(table.path)
		if row >= table.row_count() or table.key(row) != _field_key:
			row = -1
			for index: int in table.row_count():
				if table.key(index) == _field_key:
					row = index
					break
	var saved: Dictionary = table.set_cell(row, language, typed)
	_read_as = FileAccess.get_md5(table.path)
	if go_on:
		var at: float = _scroll.value
		_refilter()
		_scroll.value = at
	if row >= 0 and _shown_index(row) < 0:
		select_row(shown_row(mini(_rows.bsearch(row), _rows.size() - 1)) if not _rows.is_empty() else -1)
	else:
		_selected = row
		_describe_selection()
		_redraw()
	if bool(saved.get("ok", false)):
		_said = ""
		_show_line()
		cell_typed.emit(row, language)
	else:
		say(str(saved.get("message", "")), true)


## While a field is open Escape is the field's and not the window's.
func _hold_escape(held: bool) -> void:
	if not is_inside_tree() or (not held and _field_row >= 0):
		return
	var window: AcceptDialog = get_window() as AcceptDialog
	if window != null:
		window.dialog_close_on_escape = not held

# ── Drawing ─────────────────────────────────────────────────────────────────────────


func _refilter() -> void:
	var shown: Dictionary = table.shown(_search.text, _filter)
	_every = bool(shown.get("every", true))
	_rows = shown.get("rows", PackedInt32Array())
	_scroll.value = 0.0
	_redraw()


## Brings the scroll range and the line under the grid up to date, then asks for a draw.
func _redraw() -> void:
	var count: int = shown_count()
	_scroll.max_value = float(count)
	_scroll.page = float(_visible_rows())
	_scroll.visible = count > _visible_rows()
	_show_line()
	_canvas.queue_redraw()


func _show_line() -> void:
	var said: String = _said
	var tip: String = _said_tip
	if said.is_empty():
		tip = ""
		var file: String = table.path.trim_prefix(catalog_root.rstrip("/")).lstrip("/") if not catalog_root.is_empty() else table.path.get_file()
		if not _search.text.strip_edges().is_empty():
			said = EventSheetL10n.translate("%s of %s lines hold \"%s\" · in %s") % [_grouped(shown_count()), _grouped(table.row_count()), _search.text.strip_edges(), file]
		elif file.is_empty():
			said = ""
		else:
			said = EventSheetL10n.translate("Saved at once in %s. Undo does not work here.") % file
	_status.text = said
	_status.tooltip_text = EventSheetPopupUI.wrapped_tooltip(said if tip.is_empty() else "%s\n%s" % [said, tip])
	var warns: bool = _said_warns and not _said.is_empty()
	_status.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_WARNING)
		if warns else EventSheetPopupUI.muted_text_color())


func _draw_rows() -> void:
	var font: Font = _canvas.get_theme_font("font", "Tree")
	var font_size: int = _canvas.get_theme_font_size("font_size", "Tree")
	var row_height: float = _row_height()
	var text: Color = EventSheetPopupUI.text_color()
	var muted: Color = EventSheetPopupUI.muted_text_color()
	var warn: Color = EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_WARNING)
	var pad: float = EventSheetPalette.scaled_f(CELL_PAD)
	var columns: Array = _layout(_canvas.size.x)
	var item: RID = _canvas.get_canvas_item()
	for column: Dictionary in columns:
		var head: Rect2 = Rect2(float(column.x), 0.0, float(column.width) - 2.0, row_height)
		_canvas.get_theme_stylebox("title_button_normal", "Tree").draw(item, head)
		_draw_cell(font, font_size, str(column.title), head.grow_individual(-pad, 0.0, -pad, 0.0), text)
	var empty: String = empty_text()
	if not empty.is_empty():
		_canvas.draw_string(font, Vector2(pad, row_height * 2.0), empty, HORIZONTAL_ALIGNMENT_CENTER, _canvas.size.x - pad * 2.0, font_size, muted)
		return
	var first: int = int(_scroll.value)
	var picked: StyleBox = _canvas.get_theme_stylebox("selected_focus" if _canvas.has_focus() else "selected", "Tree")
	for index: int in range(first, mini(shown_count(), first + _visible_rows())):
		var row: int = shown_row(index)
		var top: float = row_height * float(index - first + 1)
		if row == _selected:
			picked.draw(item, Rect2(0.0, top, _canvas.size.x, row_height))
		elif row == _hovered:
			_canvas.get_theme_stylebox("hovered", "Tree").draw(item, Rect2(0.0, top, _canvas.size.x, row_height))
		if row == _selected and _canvas.has_focus() and _column < columns.size():
			_canvas.get_theme_stylebox("cursor", "Tree").draw(item, _cell_rect(row, columns[_column]))
		for column: Dictionary in columns:
			var value: String = ""
			var color: Color = text
			if str(column.kind) == "key":
				value = _source(row)
				if unfound.has(table.key(row)):
					color = Color(muted, muted.a * 0.6)
			else:
				value = table.cell(row, str(column.column))
				if value.strip_edges().is_empty():
					value = EventSheetL10n.translate("Missing")
					color = warn
			_draw_cell(font, font_size, value, Rect2(float(column.x) + pad, top, float(column.width) - pad * 2.0, row_height), color)


## One cell's words on one line, centred in the row and cut with an ellipsis where they run out of
## room - the way a spreadsheet shows a long line.
func _draw_cell(font: Font, font_size: int, value: String, box: Rect2, color: Color) -> void:
	var line: TextLine = TextLine.new()
	line.add_string(value.replace("\n", " "), font, font_size)
	line.width = maxf(0.0, box.size.x)
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.draw(_canvas.get_canvas_item(), Vector2(box.position.x, box.position.y + (box.size.y - line.get_size().y) / 2.0), color)


## The columns across `width`: [{kind, title, tip, x, width, column}].
func _layout(width: float) -> Array:
	var columns: Array = [{"kind": "key", "column": "", "title": EventSheetL10n.translate("Text in the game"), "tip": ""}]
	var total: int = table.row_count()
	var lacking: Dictionary = table.missing_by_language() if total > 0 else {}
	for language: String in table.languages:
		if language == _scan().SOURCE_COLUMN:
			continue
		var missing: int = int(lacking.get(language, 0))
		columns.append({"kind": "language", "column": language,
			"title": EventSheetL10n.translate("%s (%s of %s)") % [_language_name(language), _grouped(total - missing), _grouped(total)],
			"tip": "%s (%s)\n%s" % [_language_name(language), language,
				EventSheetL10n.translate("%d of %d lines. %d missing.") % [total - missing, total, missing]]})
	var unit: float = maxf(0.0, width) / (KEY_SHARE + float(columns.size() - 1))
	var x: float = 0.0
	for column: Dictionary in columns:
		column["x"] = x
		column["width"] = unit * KEY_SHARE if column.kind == "key" else unit
		x += float(column.width)
	# Alone, the text column does not stretch over the whole grid.
	if columns.size() == 1:
		columns[0]["width"] = width
	return columns


func _cell_rect(row: int, column: Dictionary) -> Rect2:
	var top: float = _row_height() * float(_shown_index(row) - int(_scroll.value) + 1)
	return Rect2(float(column.x), top, float(column.width), _row_height())


func _on_canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_WHEEL_DOWN or button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll.value += WHEEL_ROWS * (1 if button.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			_canvas.accept_event()
			return
		var row: int = _row_at(button.position.y)
		if row < 0 or not (button.button_index == MOUSE_BUTTON_LEFT or button.button_index == MOUSE_BUTTON_RIGHT):
			return
		_canvas.grab_focus()
		_column = _column_at(button.position.x)
		select_row(row)
		_canvas.accept_event()
		if button.button_index == MOUSE_BUTTON_RIGHT or (button.double_click and _column == 0):
			line_opened.emit(row)
		elif button.double_click:
			type_into(row, _column)
	elif event is InputEventMouseMotion:
		var at: Vector2 = (event as InputEventMouseMotion).position
		var hovered: int = _row_at(at.y)
		_canvas.tooltip_text = _tooltip_at(hovered, _column_at(at.x), at.y < _row_height())
		if hovered != _hovered:
			_hovered = hovered
			_canvas.queue_redraw()
	elif event is InputEventKey and (event as InputEventKey).pressed:
		var key: InputEventKey = event as InputEventKey
		match key.keycode:
			KEY_DOWN, KEY_UP:
				var at_index: int = _shown_index(_selected)
				var count: int = shown_count()
				if count > 0:
					select_row(shown_row(clampi(at_index + (1 if key.keycode == KEY_DOWN else -1), 0, count - 1)))
				_canvas.accept_event()
			KEY_LEFT, KEY_RIGHT:
				_column = clampi(_column + (1 if key.keycode == KEY_RIGHT else -1), 0, _layout(_canvas.size.x).size() - 1)
				_describe_selection()
				_canvas.queue_redraw()
				_canvas.accept_event()
			KEY_ENTER, KEY_KP_ENTER:
				if _shown_index(_selected) >= 0:
					if _column == 0:
						line_opened.emit(_selected)
					else:
						type_into(_selected, _column)
				_canvas.accept_event()
			KEY_MENU, KEY_F10:
				if _shown_index(_selected) >= 0 and (key.keycode == KEY_MENU or key.shift_pressed):
					line_opened.emit(_selected)
					_canvas.accept_event()


## What a screen reader is told the grid is on.
func _describe_selection() -> void:
	var columns: Array = _layout(_canvas.size.x)
	if _selected < 0 or _column >= columns.size():
		_canvas.accessibility_name = EventSheetL10n.translate("Lines")
		return
	var said: String = _source(_selected)
	if _column > 0:
		var value: String = table.cell(_selected, str(columns[_column].column))
		said = "%s, %s: %s" % [said, _language_name(str(columns[_column].column)),
			value if not value.is_empty() else EventSheetL10n.translate("Missing")]
	_canvas.accessibility_name = said


## The tooltip of the header or cell under the pointer.
func _tooltip_at(row: int, column: int, over_head: bool) -> String:
	var columns: Array = _layout(_canvas.size.x)
	if over_head:
		return str(columns[column].tip) if column < columns.size() else ""
	if row < 0:
		return ""
	var said: PackedStringArray = PackedStringArray()
	if column == 0:
		if table.key(row) != _source(row):
			said.append(EventSheetL10n.translate("Key: %s") % table.key(row))
		if unfound.has(table.key(row)):
			said.append(EventSheetL10n.translate("Not found in the game. Text built while the game runs cannot be seen, so check before you delete it."))
	elif column < columns.size():
		said.append(table.cell(row, str(columns[column].column)))
	var notes: String = table.cell(row, _scan().NOTES_COLUMN)
	if not notes.is_empty():
		said.append(EventSheetL10n.translate("Where it is said: %s") % notes)
	return EventSheetPopupUI.wrapped_tooltip("\n".join(said).strip_edges())


func _column_at(x: float) -> int:
	var columns: Array = _layout(_canvas.size.x)
	for index: int in columns.size():
		if x < float(columns[index].x) + float(columns[index].width):
			return index
	return columns.size() - 1


## The catalog row under a y position on the grid, or -1 (the header, or past the last line).
func _row_at(y: float) -> int:
	var index: int = int(_scroll.value) + int(floor(y / _row_height())) - 1
	return shown_row(index) if y >= _row_height() and index < shown_count() else -1


## Where `row` sits among the shown lines, or -1.
func _shown_index(row: int) -> int:
	if row < 0:
		return -1
	if _every:
		return row if row < table.row_count() else -1
	var at: int = _rows.bsearch(row)
	return at if at < _rows.size() and _rows[at] == row else -1


func _row_height() -> float:
	return _canvas.get_theme_font("font", "Tree").get_height(_canvas.get_theme_font_size("font_size", "Tree")) \
		+ EventSheetPalette.scaled_f(CELL_PAD)


## Lines that fit under the header.
func _visible_rows() -> int:
	return maxi(1, int(floor(_canvas.size.y / _row_height())) - 1)


## A language column's name as a reader says it ("French" for fr), or the code when Godot has none.
static func _language_name(code: String) -> String:
	var name: String = TranslationServer.get_locale_name(code)
	return name if not name.is_empty() else code


func _source(row: int) -> String:
	var source: String = table.cell(row, _scan().SOURCE_COLUMN)
	return source if not source.is_empty() else table.key(row)


## The translation scanner, for its column names - reached by path like everything this window reads.
func _scan() -> Script:
	return ReadingDoors.translation_scan()


## 1234567 -> "1,234,567": a line count a reader takes in at a glance.
static func _grouped(number: int) -> String:
	var digits: String = str(absi(number))
	var grouped: String = ""
	while digits.length() > 3:
		grouped = ",%s%s" % [digits.right(3), grouped]
		digits = digits.left(digits.length() - 3)
	return "%s%s%s" % ["-" if number < 0 else "", digits, grouped]

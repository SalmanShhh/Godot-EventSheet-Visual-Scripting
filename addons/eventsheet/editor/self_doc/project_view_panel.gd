# Godot EventSheets - the Project View window: every open sheet in one list, with its notes to do and
# its search hits under it.
#
# The window is a VIEW and nothing else. Every number it shows was computed by the model beside it,
# out of data that already existed; the window's whole job is to lay that out, and its whole rule is
# that opening it costs one join. Nothing here scans res://, nothing here runs the Doctor, and
# nothing here recomputes anything per frame - the rows are built once when the window opens or a
# search is asked, and then they are just rows in a Tree.
#
# Double-click (or Enter) on a note or a hit opens its sheet at the row. A sheet's own manual page is
# in its right-click menu (or the Menu key), composed from the open sheet when it is asked for: a
# page that was stored could be wrong, and a page composed on demand cannot be.
@tool
class_name EventSheetProjectViewPanel
extends RefCounted

## The columns, in the order a reader scans them: what it is, how big, how much of it is described,
## and then what else is known about it. Each is a catalog key, translated where the header is set.
const COLUMN_TITLES: PackedStringArray = ["Open sheet", "Class", "Events", "Described", "Problems", "Time"]

## The facet dropdown's words, in the order of EventSheetProjectViewModel.FACETS, whose own words are
## what the search is asked with.
const FACET_TITLES: PackedStringArray = ["Anywhere", "Written", "Read", "Compared", "Node", "Animation", "Mode"]

const NAME_COLUMN := 0
const CLASS_COLUMN := 1
const PROBLEMS_COLUMN := 4
const TIME_COLUMN := 5
const MENU_PAGE := 0

## The fixed columns' least widths, at 1x, and the longest fixed words each can show under its title.
const FIXED_WIDTHS: Dictionary = {2: 70, 3: 100, 4: 110, 5: 90}
const FIXED_WORDS: Dictionary = {4: "Not checked", 5: "Not run"}

var _dock: Control = null
var _window: AcceptDialog = null
var _tree: Tree = null
var _find_edit: LineEdit = null
var _facet_button: OptionButton = null
var _menu: PopupMenu = null
var _page_window: AcceptDialog = null
var _rows: Array[Dictionary] = []
var _sheets: Dictionary = {}
var _checked: bool = false


func _init(dock: Control) -> void:
	_dock = dock


## Opens the window, joining the sheets handed in once. `findings` and `timings` are whatever the
## caller already has; `checked` says whether the Project Doctor has run, so that a sheet nobody
## checked never reads as one with no problems.
func open(sheets: Dictionary, findings: Array = [], timings: Dictionary = {}, checked: bool = false) -> void:
	_sheets = sheets
	_checked = checked
	_rows = EventSheetProjectViewModel.rows(sheets, findings, timings)
	_ensure_window()
	_fill_rows()
	EventSheetPopupUI.popup_fitted(_window)
	if _window.is_inside_tree():
		_find_edit.grab_focus.call_deferred()


## Builds the window on first open and reuses it after, so reopening costs nothing but the join.
func _ensure_window() -> void:
	if _window != null:
		return
	_window = AcceptDialog.new()
	_window.title = EventSheetL10n.translate("Project View")
	_window.ok_button_text = EventSheetL10n.translate("Close")
	_window.exclusive = false
	_window.visible = false
	var box: VBoxContainer = EventSheetPopupUI.form_box()

	var find_row: HBoxContainer = HBoxContainer.new()
	_find_edit = LineEdit.new()
	_find_edit.placeholder_text = EventSheetL10n.translate("Find in Open Sheets")
	_find_edit.accessibility_name = _find_edit.placeholder_text
	_find_edit.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("A name, a node, an animation or a mode. Enter searches."))
	_find_edit.clear_button_enabled = true
	_find_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_find_edit.right_icon = EventSheetPopupUI._editor_icon("Search")
	_find_edit.text_submitted.connect(func(_text: String) -> void: _run_find())
	_find_edit.text_changed.connect(func(text: String) -> void:
		if text.is_empty():
			_run_find())
	find_row.add_child(_find_edit)
	_facet_button = OptionButton.new()
	for title: String in FACET_TITLES:
		_facet_button.add_item(EventSheetL10n.translate(title))
	_facet_button.accessibility_name = EventSheetL10n.translate("Where to look")
	_facet_button.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("Where to look: a name written, read or compared, or used as a node, an animation or a mode."))
	_facet_button.item_selected.connect(func(_index: int) -> void: _run_find())
	find_row.add_child(_facet_button)
	box.add_child(find_row)

	_tree = EventSheetPopupUI.table(COLUMN_TITLES, 300.0, FIXED_WIDTHS)
	_tree.accessibility_name = EventSheetL10n.translate("Open sheets")
	_tree.custom_minimum_size.x = EventSheetPalette.scaled_f(840.0)
	_tree.select_mode = Tree.SELECT_ROW
	_tree.allow_rmb_select = true
	_tree.set_column_expand_ratio(NAME_COLUMN, 2)
	for column: int in _tree.columns:
		_tree.set_column_clip_content(column, true)
		_tree.set_column_title_alignment(column, HORIZONTAL_ALIGNMENT_LEFT)
	_tree.set_column_title_tooltip_text(NAME_COLUMN, EventSheetL10n.translate("Only the sheets open in a tab. Right-click one for its page."))
	_tree.set_column_title_tooltip_text(PROBLEMS_COLUMN, EventSheetL10n.translate("What the last Project Doctor run found."))
	_tree.set_column_title_tooltip_text(TIME_COLUMN, EventSheetL10n.translate("What the last profiled run cost."))
	_tree.item_activated.connect(_on_activated)
	_tree.item_mouse_selected.connect(func(at: Vector2, button: int) -> void:
		if button == MOUSE_BUTTON_RIGHT:
			_open_menu(at))
	_tree.gui_input.connect(_on_tree_input)
	box.add_child(_tree)

	_menu = PopupMenu.new()
	_menu.id_pressed.connect(func(id: int) -> void:
		if id == MENU_PAGE:
			_show_page())
	_window.add_child(_menu)
	_window.add_child(EventSheetPopupUI.margined(box))
	_dock.add_child(_window)
	_fit_columns()
	_tree.theme_changed.connect(_fit_columns)


## Widens a fixed column to its title and its words in the language on show: neither may be cut.
func _fit_columns() -> void:
	var font: Font = _tree.get_theme_font("font", "Tree")
	var font_size: int = _tree.get_theme_font_size("font_size", "Tree")
	var title_font: Font = _tree.get_theme_font("title_button_font", "Tree")
	var title_size: int = _tree.get_theme_font_size("title_button_font_size", "Tree")
	var title_room: float = _tree.get_theme_stylebox("title_button_normal", "Tree").get_minimum_size().x
	var cell_room: float = _tree.get_theme_constant("inner_item_margin_left", "Tree") \
		+ _tree.get_theme_constant("inner_item_margin_right", "Tree") + _tree.get_theme_constant("h_separation", "Tree") * 4
	for column: int in FIXED_WIDTHS:
		var room: float = title_font.get_string_size(_tree.get_column_title(column), HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x + title_room
		if FIXED_WORDS.has(column):
			var words: String = EventSheetL10n.translate(FIXED_WORDS[column])
			room = maxf(room, font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + cell_room)
		_tree.set_column_custom_minimum_width(column, maxi(roundi(EventSheetPalette.scaled_f(float(FIXED_WIDTHS[column]))),
			ceili(room + EventSheetPalette.scaled_f(8.0))))


## Fills the list: one line per sheet, and under it its notes to do, then what the search found in it.
func _fill_rows() -> void:
	_tree.clear()
	var root: TreeItem = _tree.create_item()
	var by_path: Dictionary = {}
	for row: Dictionary in _rows:
		var path: String = str(row.get("path", ""))
		var item: TreeItem = _tree.create_item(root)
		by_path[path] = item
		item.set_text(NAME_COLUMN, path.get_file())
		item.set_icon(NAME_COLUMN, EventSheetPopupUI._editor_icon("GDScript"))
		item.set_tooltip_text(NAME_COLUMN, path)
		item.set_metadata(NAME_COLUMN, {"path": path})
		var sheet: EventSheetResource = _sheets.get(path) as EventSheetResource
		item.set_text(CLASS_COLUMN, str(row.get("scene", "")))
		item.set_tooltip_text(CLASS_COLUMN, "%s\n%s" % [str(row.get("scene", "")), _class_tip(sheet)])
		item.set_text(2, str(int(row.get("events", 0))))
		item.set_text(3, EventSheetL10n.translate("%d of %d") % [int(row.get("described", 0)), int(row.get("describable", 0))])
		var found: int = int(row.get("findings", 0))
		if not _checked:
			_quiet(item, PROBLEMS_COLUMN, EventSheetL10n.translate("Not checked"))
			item.set_tooltip_text(PROBLEMS_COLUMN, EventSheetL10n.translate("Run Tools > Project Doctor to check."))
		else:
			item.set_text(PROBLEMS_COLUMN, str(found))
			if found > 0:
				item.set_custom_color(PROBLEMS_COLUMN, EventSheetPopupUI.readable_on_panel(
					EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_WARNING)))
		# Nobody measured it, which is not the same as costing nothing.
		if row.get("milliseconds") == null:
			_quiet(item, TIME_COLUMN, EventSheetL10n.translate("Not run"))
		else:
			item.set_text(TIME_COLUMN, "%.2f ms" % float(row.get("milliseconds")))
	if _rows.is_empty():
		_quiet(_tree.create_item(root), NAME_COLUMN, EventSheetL10n.translate("No sheets are open."))
		return
	var nth: Dictionary = {}
	for note: Dictionary in EventSheetProjectViewModel.tasks(_sheets):
		_add_under(by_path, note, "NodeInfo", str(note.get("text", "")), false, nth)
	var needle: String = _find_edit.text.strip_edges()
	if needle.is_empty():
		return
	var hits: Array[Dictionary] = EventSheetProjectViewModel.find(_sheets, needle, _facet())
	for hit: Dictionary in hits:
		_add_under(by_path, hit, "Search", "%s - %s" % [str(hit.get("name", "")), str(hit.get("text", ""))], true, nth)
	if hits.is_empty():
		_quiet(_tree.create_item(root), NAME_COLUMN, EventSheetL10n.translate("Nothing found."))


## One note or hit under its sheet. It is remembered by what it says and which one of those it is,
## never by its row: an edit replaces the sheet's resources while this window stays as it was.
func _add_under(by_path: Dictionary, entry: Dictionary, icon: String, words: String, is_hit: bool,
		nth: Dictionary) -> void:
	var path: String = str(entry.get("path", ""))
	if not by_path.has(path):
		return
	var key: Array = _key_of(entry)
	var seen: String = str([path, is_hit, key])
	var ordinal: int = int(nth.get(seen, 0))
	nth[seen] = ordinal + 1
	var item: TreeItem = _tree.create_item(by_path[path])
	item.set_text(NAME_COLUMN, words)
	item.set_icon(NAME_COLUMN, EventSheetPopupUI._editor_icon(icon))
	item.set_tooltip_text(NAME_COLUMN, EventSheetPopupUI.wrapped_tooltip(words))
	item.set_metadata(NAME_COLUMN, {"path": path, "hit": is_hit, "key": key, "nth": ordinal,
		"needle": _find_edit.text.strip_edges(), "facet": _facet()})
	# "sheet" is the model's word for a place with no function or group around it: nothing to name.
	var where: String = str(entry.get("where", ""))
	_quiet(item, CLASS_COLUMN, "" if where == "sheet" else where)


static func _key_of(entry: Dictionary) -> Array:
	return [str(entry.get("name", "")), str(entry.get("where", "")), str(entry.get("text", ""))]


static func _quiet(item: TreeItem, column: int, words: String) -> void:
	item.set_text(column, words)
	item.set_custom_color(column, EventSheetPopupUI.muted_text_color())


## What the Class column's word is, which differs from sheet to sheet.
static func _class_tip(sheet: EventSheetResource) -> String:
	if sheet == null:
		return ""
	if not sheet.custom_class_name.strip_edges().is_empty():
		return EventSheetL10n.translate("The class name the script declares.")
	if sheet.autoload_mode and not sheet.autoload_name.strip_edges().is_empty():
		return EventSheetL10n.translate("The autoload name.")
	return EventSheetL10n.translate("No class name: the node type it extends.")


## The search is part of the list, so asking it again fills the list again.
func _run_find() -> void:
	_fill_rows()


func _facet() -> String:
	var chosen: int = _facet_button.selected
	return EventSheetProjectViewModel.FACETS[chosen] if chosen >= 0 else EventSheetProjectViewModel.FACET_ANY


## Opens the picked note or hit's sheet and shows its row. A sheet's own line folds and unfolds.
func _on_activated() -> void:
	var item: TreeItem = _tree.get_selected()
	if item == null:
		return
	var meta: Variant = item.get_metadata(NAME_COLUMN)
	if not meta is Dictionary or not (meta as Dictionary).has("key"):
		item.collapsed = not item.collapsed
		return
	if open_at(meta as Dictionary):
		_window.hide()


## Brings the sheet's tab forward and selects the row. False when the sheet is no longer open.
func open_at(meta: Dictionary) -> bool:
	var path: String = str(meta.get("path", ""))
	var tabs: Array = _dock._open_tabs
	for index: int in tabs.size():
		var sheet: EventSheetResource = tabs[index].get("sheet") as EventSheetResource
		if sheet == null:
			continue
		var tab_path: String = str(tabs[index].get("path", "")).strip_edges()
		if (tab_path if not tab_path.is_empty() else sheet.resource_path) != path:
			continue
		if index != _dock._active_tab_index:
			_dock._activate_tab(index)
		var row: Resource = row_of(_dock._current_sheet, meta)
		var view: Variant = _dock._active_view()
		if row != null and view != null:
			# A function whose body is one plain event is shown by its head row.
			if not view.reveal_resource(row) and row is EventRow:
				for entry: Variant in _dock._current_sheet.functions:
					if entry is EventFunction and (entry as EventFunction).lane_event() == row:
						view.reveal_resource(entry)
		return true
	return false


## The row a remembered note or hit sits in, asked of the sheet as it is now; null when it is gone or
## is not a row (a sheet variable).
static func row_of(sheet: EventSheetResource, meta: Dictionary) -> Resource:
	var path: String = str(meta.get("path", ""))
	var entries: Array[Dictionary] = EventSheetProjectViewModel.find({path: sheet}, str(meta.get("needle", "")),
		str(meta.get("facet", ""))) if bool(meta.get("hit", false)) else EventSheetProjectViewModel.tasks({path: sheet})
	var left: int = int(meta.get("nth", 0))
	for entry: Dictionary in entries:
		if _key_of(entry) != meta.get("key"):
			continue
		if left == 0:
			return entry.get("row") as Resource
		left -= 1
	return null


func _on_tree_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or _tree.get_selected() == null:
		return
	if key.keycode != KEY_MENU and not (key.keycode == KEY_F10 and key.shift_pressed):
		return
	_open_menu(_tree.get_item_area_rect(_tree.get_selected()).position + Vector2(24, 8))
	_tree.accept_event()


## The sheet of the picked line: its own, or the one a note or hit sits under.
func _picked_path() -> String:
	var item: TreeItem = _tree.get_selected()
	var meta: Variant = item.get_metadata(NAME_COLUMN) if item != null else null
	return str((meta as Dictionary).get("path", "")) if meta is Dictionary else ""


func _open_menu(at: Vector2) -> void:
	if _picked_path().is_empty():
		return
	_menu.clear()
	_menu.add_item(EventSheetL10n.translate("Show Its Page"), MENU_PAGE)
	EventSheetWindowPlacement.popup_at(_menu, Vector2i(_tree.get_screen_position() + at))


## The picked sheet's manual page, composed now from the open sheet.
func _show_page() -> void:
	var path: String = _picked_path()
	var sheet: EventSheetResource = _sheets.get(path) as EventSheetResource
	if sheet == null:
		return
	if _page_window == null:
		_page_window = AcceptDialog.new()
		_page_window.ok_button_text = EventSheetL10n.translate("Close")
		var view: TextEdit = TextEdit.new()
		view.name = "PageView"
		view.editable = false
		view.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		view.custom_minimum_size = EventSheetPalette.scaled_f(1.0) * Vector2(640.0, 360.0)
		load("res://addons/eventsheet/editor/plain_form.gd").let_tab_pass(view)
		_page_window.add_child(EventSheetPopupUI.margined(view))
		_window.add_child(_page_window)
	_page_window.title = path.get_file()
	var page: TextEdit = _page_window.find_child("PageView", true, false) as TextEdit
	page.accessibility_name = path.get_file()
	page.text = EventSheetProjectManual.page_for(sheet)
	EventSheetPopupUI.popup_fitted(_page_window)

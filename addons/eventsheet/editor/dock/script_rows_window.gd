# Godot EventSheets - "Scripts in Event Sheets": one window for the scripts of yours that sheets read.
# One list: each script, and under it what sheets can use from it, ticked. What is unticked is left out
# of the picker (`## @ace_hidden`, written above the member), and a member the script already leaves out
# is listed too, so unticking is never a one-way door.
#
# NOTHING IS WRITTEN UNTIL SAVE. Scripts added and removed, ticks, sentences and old names are held
# here; Cancel drops them all. Save writes every script that changed, each with a backup, and leaves
# the window open for one it could not write.
#
# Loaded by path by the provider registry glue when someone opens it, so the first open of a sheet
# never compiles it. No class_name. Every decision (names, sentences, lines, findings) comes from the
# one scan, EventSheetProviderPreview.scan; this only puts it on screen.
@tool
extends RefCounted

const PROVIDER_PREVIEW_PATH := "res://addons/eventsheet/ace/provider_preview.gd"
const SHIPPED_SCRIPTS_PATH := "res://addons/eventsheet/ace/shipped_scripts.gd"
const SENTENCE_BOX_PATH := "res://addons/eventsheet/editor/dock/sentence_box.gd"
const SCRIPT_READER_PATH := "res://addons/eventsheet/ace/script_reader.gd"
const SAVE_PATH := "res://addons/eventsheet/editor/dock/script_rows_save.gd"
const PLAIN := preload("res://addons/eventsheet/editor/plain_form.gd")

## The columns of the list: the ticks under their script's arrow and icon, the sentences under its
## name, and the kinds under which sheets read it, with the buttons.
const TICK_COLUMN := 0
const WORDS_COLUMN := 1
const WHERE_COLUMN := 2

## The width and the list's height at 1x.
const WIDTH := 600.0
const LIST_HEIGHT := 290.0
const WHERE_WIDTH := 180.0
## The buttons at the end of a line.
const OPEN_BUTTON := 0
const REMOVE_BUTTON := 1
const SENTENCE_BUTTON := 2
const OLD_NAME_BUTTON := 3
## The entries of a line's right-click menu.
const MENU_SENTENCE := 0
const MENU_LINE := 1
const MENU_OLD_NAME := 2
const MENU_OPEN := 3
const MENU_REMOVE := 4
## Scan notes that are true of every script of their kind: said in the script's tooltip, not flagged.
const QUIET_NOTES: PackedStringArray = ["node_target"]

## {path: true} for the scripts with unsaved changes in Godot's script editor.
var unsaved_scripts: Callable = func() -> Dictionary: return load(SENTENCE_BOX_PATH).unsaved_scripts()

var _dock: Control = null
var _window: ConfirmationDialog = null
var _filter: LineEdit = null
var _tree: Tree = null
var _line: Label = null
var _menu: PopupMenu = null
var _file_dialog: FileDialog = null
## One record per script: {path, in_sheet, taught, was_in_sheet, was_taught, asked, scan, text,
## shipped, hidden: {key: bool}, sentences: {ace_id: edit}, old_names: {function: old name}, collapsed}.
var _records: Array[Dictionary] = []
## What the last Save or Add could not do, until the next one.
var _problems: PackedStringArray = PackedStringArray()
var _saving: bool = false
var _marked_button_row: TreeItem = null


## The script of the selected line ("" when there is none).
func shown_path() -> String:
	return str(_meta(_tree.get_selected() if _tree != null else null).get("path", ""))


func window() -> ConfirmationDialog:
	return _window


func tree() -> Tree:
	return _tree


## Opens the window on `path`, or on the first script the open sheet or the project uses.
func open(dock: Control, path: String = "") -> void:
	_dock = dock
	if _window == null:
		_build()
	if not _window.visible:
		_records.clear()
		_problems.clear()
		_filter.text = ""
	_read_lists()
	if not path.is_empty():
		var record: Dictionary = _record(path)
		if record.is_empty():
			record = _new_record(path)
			_records.append(record)
		record["asked"] = true
	_rebuild(path)
	EventSheetPopupUI.popup_fitted(_window)
	if _tree.is_inside_tree():
		_tree.grab_focus.call_deferred()


func _build() -> void:
	var parts: Dictionary = EventSheetPopupUI.panel_window(EventSheetL10n.translate("Scripts in Event Sheets"),
		Vector2i.ZERO, _dock, EventSheetL10n.translate("Save"), _apply, false)
	_window = parts["window"]
	var form: VBoxContainer = parts["box"]
	form.custom_minimum_size.x = EventSheetPalette.scaled_f(WIDTH)
	var bar: HBoxContainer = HBoxContainer.new()
	_filter = LineEdit.new()
	_filter.placeholder_text = EventSheetL10n.translate("Filter Rows")
	_filter.accessibility_name = _filter.placeholder_text
	_filter.clear_button_enabled = true
	_filter.right_icon = EventSheetEditorIcons.icon("Search")
	_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter.text_changed.connect(func(_text: String) -> void: _rebuild(shown_path()))
	bar.add_child(_filter)
	var add_button: Button = Button.new()
	add_button.text = EventSheetL10n.translate("Add Script...")
	add_button.icon = EventSheetEditorIcons.icon("Add")
	add_button.pressed.connect(func() -> void:
		EventSheetWindowPlacement.popup_centered(_file_dialog, Vector2i(720, 520)))
	bar.add_child(add_button)
	form.add_child(bar)

	_tree = EventSheetPopupUI.table(PackedStringArray(), LIST_HEIGHT)
	_tree.columns = 3
	PLAIN.tick_column(_tree)
	_tree.set_column_expand(WHERE_COLUMN, false)
	_tree.set_column_custom_minimum_width(WHERE_COLUMN, roundi(EventSheetPalette.scaled_f(WHERE_WIDTH)))
	_tree.set_column_clip_content(WORDS_COLUMN, true)
	_tree.select_mode = Tree.SELECT_ROW
	_tree.allow_rmb_select = true
	_tree.accessibility_name = EventSheetL10n.translate("Scripts")
	form.add_child(_tree)

	_line = Label.new()
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size.x = EventSheetPalette.scaled_f(WIDTH)
	_line.max_lines_visible = 3
	_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_line.mouse_filter = Control.MOUSE_FILTER_STOP
	form.add_child(_line)

	_tree.item_edited.connect(func() -> void: _on_ticked(_tree.get_edited()))
	_tree.item_selected.connect(_on_selected)
	_tree.item_activated.connect(func() -> void: _on_activated(_tree.get_selected()))
	_tree.button_clicked.connect(func(item: TreeItem, _column: int, id: int, button: int) -> void:
		if button == MOUSE_BUTTON_LEFT:
			item.select(WORDS_COLUMN)
			_act(item, id))
	_tree.item_mouse_selected.connect(func(at: Vector2, button: int) -> void:
		if button == MOUSE_BUTTON_RIGHT:
			_open_menu(at))
	_tree.item_collapsed.connect(func(item: TreeItem) -> void:
		var record: Dictionary = _record(str(_meta(item).get("path", "")))
		if not record.is_empty() and not _meta(item).has("row"):
			record["collapsed"] = item.collapsed)
	_tree.gui_input.connect(_on_tree_input)

	_menu = PopupMenu.new()
	_menu.id_pressed.connect(func(id: int) -> void: _on_menu(_tree.get_selected(), id))
	_window.add_child(_menu)

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_RESOURCES
	_file_dialog.filters = PackedStringArray(["*.gd ; GDScript"])
	_file_dialog.file_selected.connect(add_script)
	_window.add_child(_file_dialog)


# ── The scripts the window holds ────────────────────────────────────────────────────


func _record(path: String) -> Dictionary:
	for record: Dictionary in _records:
		if str(record["path"]) == path:
			return record
	return {}


func _new_record(path: String) -> Dictionary:
	var record: Dictionary = {"path": path, "in_sheet": false, "taught": false, "was_in_sheet": false,
		"was_taught": false, "asked": false, "hidden": {}, "sentences": {}, "old_names": {}, "collapsed": false}
	_scan_into(record)
	return record


func _scan_into(record: Dictionary) -> void:
	var path: String = str(record["path"])
	record["text"] = FileAccess.get_file_as_string(path)
	record["scan"] = load(PROVIDER_PREVIEW_PATH).scan(path)
	record["shipped"] = load(SHIPPED_SCRIPTS_PATH).is_shipped(path)


## Takes in the scripts the sheet reads and the project's own. A script already held keeps what was
## changed here and not saved yet.
func _read_lists() -> void:
	var sheet_scripts: PackedStringArray = _dock._providers_glue.get_ace_provider_scripts()
	var taught: PackedStringArray = PackedStringArray(ProjectSettings.get_setting(EventSheetDock.TAUGHT_PROVIDERS_SETTING, PackedStringArray()))
	var listed: PackedStringArray = sheet_scripts.duplicate()
	listed.append_array(taught)
	for path: String in listed:
		if _record(path).is_empty():
			_records.append(_new_record(path))
	for record: Dictionary in _records:
		var path: String = str(record["path"])
		# A side the reader changed here stays as they left it; the other follows the project.
		for side: Array in [["in_sheet", "was_in_sheet", sheet_scripts.has(path)], ["taught", "was_taught", taught.has(path)]]:
			if record[side[0]] == record[side[1]]:
				record[side[0]] = side[2]
			record[side[1]] = side[2]


static func _is_listed(record: Dictionary) -> bool:
	if record["in_sheet"] or record["taught"]:
		return true
	return record["asked"] and not (record["was_in_sheet"] or record["was_taught"])


static func _has_changes(record: Dictionary) -> bool:
	return not ((record["hidden"] as Dictionary).is_empty() and (record["sentences"] as Dictionary).is_empty()
		and (record["old_names"] as Dictionary).is_empty())


## Adds a script to the sheet, on Save. One removed here a moment ago comes back as it was.
func add_script(path: String) -> void:
	_problems.clear()
	var record: Dictionary = _record(path)
	if record.is_empty() or not _is_listed(record):
		if not record.is_empty() and (record["was_in_sheet"] or record["was_taught"]):
			record["in_sheet"] = record["was_in_sheet"]
			record["taught"] = record["was_taught"]
		else:
			var probe: Object = _dock._instantiate_provider_script(path)
			if probe == null:
				_problems.append(EventSheetL10n.translate("%s is not a script sheets can use.") % path.get_file())
				_say_line()
				return
			if probe is Node:
				(probe as Node).free()
			if record.is_empty():
				record = _new_record(path)
				_records.append(record)
			record["in_sheet"] = true
	record["collapsed"] = false
	_filter.text = ""
	_rebuild(path)


## Takes a script off the list, on Save.
func remove_script(path: String) -> void:
	var record: Dictionary = _record(path)
	if record.is_empty():
		return
	_problems.clear()
	if record["in_sheet"]:
		record["in_sheet"] = false
	elif record["taught"]:
		record["taught"] = false
	else:
		record["asked"] = false
	_rebuild(path if _is_listed(record) else "")


# ── The list ────────────────────────────────────────────────────────────────────────


static func _meta(item: TreeItem) -> Dictionary:
	if item == null or not (item.get_metadata(TICK_COLUMN) is Dictionary):
		return {}
	return item.get_metadata(TICK_COLUMN)


## A row of one member: what one tick and one sentence reach. One variable gives four rows.
static func _family(row: Dictionary) -> String:
	var source: String = str(row.get("source", "method"))
	return "%s:%s" % ["var" if source.begins_with("property") else source, str(row.get("member", ""))]


static func _is_hidden(record: Dictionary, row: Dictionary) -> bool:
	return (record["hidden"] as Dictionary).get(_family(row), bool(row.get("left_out", false)))


## The sentence a row reads as, its slots in braces: the one typed here, else the script's.
static func _reading(record: Dictionary, row: Dictionary) -> String:
	var typed: Dictionary = (record["sentences"] as Dictionary).get(str(row.get("ace_id", "")), {})
	if typed.is_empty():
		return str(row.get("sentence", row.get("label", "")))
	var sentence: String = str(typed.get("display_template", ""))
	return sentence if not sentence.is_empty() else str(row.get("label", ""))


static func _icon(icon_name: String) -> Texture2D:
	var found: Texture2D = EventSheetEditorIcons.icon(icon_name)
	if found != null:
		return found
	# Without an editor theme there is no picture, and a button still has to be there.
	var blank: PlaceholderTexture2D = PlaceholderTexture2D.new()
	blank.size = Vector2(16, 16)
	return blank


func _add_button(item: TreeItem, id: int, icon_name: String, words: String) -> void:
	var at: int = item.get_button_count(WHERE_COLUMN)
	item.add_button(WHERE_COLUMN, _icon(icon_name), id, false, words)
	item.set_button_description(WHERE_COLUMN, at, words)


func _rebuild(select_path: String, select_ace: String = "") -> void:
	_tree.clear()
	_marked_button_row = null
	var root: TreeItem = _tree.create_item()
	var wanted: String = _filter.text.strip_edges()
	var to_select: TreeItem = null
	for record: Dictionary in _records:
		if not _is_listed(record):
			continue
		var head: TreeItem = _head_item(root, record)
		var named: bool = wanted.is_empty() or str(record["path"]).get_file().containsn(wanted)
		var shown: int = 0
		for entry: Variant in (record["scan"] as Dictionary).get("entries", []):
			var row: Dictionary = entry
			if not named and not _reading(record, row).containsn(wanted) and not str(row.get("member", "")).containsn(wanted):
				continue
			var item: TreeItem = _row_item(head, record, row)
			shown += 1
			if str(record["path"]) == select_path and str(row.get("ace_id", "")) == select_ace:
				to_select = item
		head.collapsed = record["collapsed"] and wanted.is_empty()
		if not named and shown == 0:
			head.free()
			continue
		if to_select == null and (str(record["path"]) == select_path):
			to_select = head
	if root.get_first_child() == null:
		var empty: TreeItem = _tree.create_item(root)
		PLAIN.wide_line(empty, EventSheetL10n.translate("No script yet. Add one to see what sheets can use from it.")
			if wanted.is_empty() else EventSheetL10n.translate("No row matches."))
		empty.set_custom_color(TICK_COLUMN, EventSheetPopupUI.muted_text_color())
		empty.set_tooltip_text(TICK_COLUMN, empty.get_text(TICK_COLUMN))
		for column: int in 3:
			empty.set_selectable(column, false)
	elif to_select == null:
		to_select = root.get_first_child()
	if to_select != null:
		to_select.select(WORDS_COLUMN)
		_tree.scroll_to_item(to_select)
	_on_selected()


func _head_item(root: TreeItem, record: Dictionary) -> TreeItem:
	var path: String = str(record["path"])
	var head: TreeItem = _tree.create_item(root)
	head.set_metadata(TICK_COLUMN, {"path": path})
	head.set_text(WORDS_COLUMN, path.get_file())
	head.set_text(WHERE_COLUMN, EventSheetL10n.translate("This sheet") if record["in_sheet"]
		else EventSheetL10n.translate("Every sheet") if record["taught"] else "")
	var scan: Dictionary = record["scan"]
	var tip: PackedStringArray = PackedStringArray([path])
	var findings: PackedStringArray = _findings(record)
	for warning: Variant in scan.get("warnings", []):
		if QUIET_NOTES.has(str((warning as Dictionary).get("kind", ""))):
			tip.append(str((warning as Dictionary).get("text", "")))
	if record["shipped"]:
		tip.append(_shipped_words())
	tip.append_array(findings)
	for column: int in 3:
		head.set_tooltip_text(column, EventSheetPopupUI.wrapped_tooltip("\n\n".join(tip)))
	head.set_icon(TICK_COLUMN, _icon("GDScript" if findings.is_empty() else "StatusWarning"))
	_add_button(head, OPEN_BUTTON, "Script", EventSheetL10n.translate("Open in Godot Script Editor"))
	if record["in_sheet"] or record["taught"]:
		_add_button(head, REMOVE_BUTTON, "Remove", EventSheetL10n.translate("Remove from every sheet")
			if not record["in_sheet"] else EventSheetL10n.translate("Remove from this sheet"))
	return head


func _row_item(head: TreeItem, record: Dictionary, row: Dictionary) -> TreeItem:
	var item: TreeItem = _tree.create_item(head)
	var hidden: bool = _is_hidden(record, row)
	PLAIN.tick(item, not hidden, not record["shipped"], _reading(record, row))
	item.set_text(WORDS_COLUMN, _reading(record, row))
	item.set_text(WHERE_COLUMN, EventSheetL10n.translate(str(row.get("kind_label", ""))))
	item.set_metadata(TICK_COLUMN, {"path": record["path"], "row": row})
	var tip: String = "%s - %s `%s`" % [str(row.get("ace_id", "")), str(row.get("source", "")), str(row.get("member", ""))]
	var old_name: String = str((record["old_names"] as Dictionary).get(str(row.get("member", "")), ""))
	if record["shipped"]:
		tip = _shipped_words() + "\n\n" + tip
		for column: int in 3:
			item.set_custom_color(column, EventSheetPopupUI.muted_text_color())
	for column: int in 3:
		item.set_tooltip_text(column, EventSheetPopupUI.wrapped_tooltip(tip))
	if not old_name.is_empty() and str(row.get("source", "")) == "method":
		_add_button(item, OLD_NAME_BUTTON, "Rename", EventSheetL10n.translate("Save keeps %s working.") % old_name)
	_show_pencil(item, record, not hidden)
	return item


## An unticked row, and a row of a shipped behaviour, has no pencil.
func _show_pencil(item: TreeItem, record: Dictionary, ticked: bool) -> void:
	var at: int = item.get_button_by_id(WHERE_COLUMN, SENTENCE_BUTTON)
	var wanted: bool = ticked and not record["shipped"]
	if wanted and at < 0:
		_add_button(item, SENTENCE_BUTTON, "Edit", EventSheetL10n.translate("How should this read?"))
	elif not wanted and at >= 0:
		item.erase_button(WHERE_COLUMN, at)


static func _shipped_words() -> String:
	return EventSheetL10n.translate("This script belongs to a behaviour that ships with the plugin, so it is shown but never changed here.")


## What is worth flagging about a script, one sentence each.
static func _findings(record: Dictionary) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var scan: Dictionary = record["scan"]
	if not bool(scan.get("ok", false)):
		found.append(str(scan.get("reason", "")))
	for warning: Variant in scan.get("warnings", []):
		if not QUIET_NOTES.has(str((warning as Dictionary).get("kind", ""))):
			found.append(str((warning as Dictionary).get("text", "")))
	return found


## One finding as the line says it: a missing return type has a short form, its tooltip the whole of it.
static func _short(record: Dictionary, finding: String) -> String:
	for warning: Variant in (record["scan"] as Dictionary).get("warnings", []):
		var note: Dictionary = warning
		if str(note.get("kind", "")) == "untyped" and str(note.get("text", "")) == finding:
			var names: String = str(note.get("names", ""))
			return EventSheetL10n.translate("%s has no return type, so it is shown as an action." if not names.contains(",")
				else "%s have no return type, so they are shown as actions.") % names
	return finding


## The yellow line: what Save will take away or could not do, else what was found in the script of the
## selected line.
func _say_line() -> void:
	var said: PackedStringArray = _problems.duplicate()
	for record: Dictionary in _records:
		if _is_listed(record) and not (record["was_taught"] and not record["taught"]):
			continue
		var file: String = str(record["path"]).get_file()
		if record["was_taught"] and not record["taught"]:
			said.append(EventSheetL10n.translate("Save removes %s from every sheet.") % file)
		if not _is_listed(record) and _has_changes(record):
			said.append(EventSheetL10n.translate("The unsaved changes to %s are dropped with it.") % file)
	var chosen: Dictionary = _record(shown_path())
	var found: PackedStringArray = PackedStringArray() if chosen.is_empty() else _findings(chosen)
	var everything: PackedStringArray = said.duplicate()
	everything.append_array(found)
	if said.is_empty() and not found.is_empty():
		said.append(_short(chosen, found[0]) if found.size() == 1 else EventSheetL10n.translate("%d notes") % found.size())
	_line.text = " ".join(said)
	_line.tooltip_text = EventSheetPopupUI.wrapped_tooltip("\n\n".join(everything))
	_line.visible = not said.is_empty()
	var theme: Theme = EventSheetPopupUI.editor_theme()
	_line.add_theme_color_override("font_color", theme.get_color("warning_color", "Editor")
		if theme != null and theme.has_color("warning_color", "Editor") else EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_WARNING))


func _on_selected() -> void:
	_say_line()


# ── What a line does ────────────────────────────────────────────────────────────────


func _on_ticked(item: TreeItem) -> void:
	var meta: Dictionary = _meta(item)
	if not meta.has("row"):
		return
	var record: Dictionary = _record(str(meta["path"]))
	var row: Dictionary = meta["row"]
	var hidden: bool = not item.is_checked(TICK_COLUMN)
	if hidden == bool(row.get("left_out", false)):
		(record["hidden"] as Dictionary).erase(_family(row))
	else:
		(record["hidden"] as Dictionary)[_family(row)] = hidden
	# The rows of one variable tick and untick together.
	var other: TreeItem = item.get_parent().get_first_child()
	while other != null:
		if _family(_meta(other).get("row", {})) == _family(row):
			other.set_checked(TICK_COLUMN, not hidden)
			_show_pencil(other, record, not hidden)
		other = other.get_next()
	_problems.clear()
	_say_line()


func _on_activated(item: TreeItem) -> void:
	var meta: Dictionary = _meta(item)
	if meta.has("row"):
		change_reading(item)
	elif not meta.is_empty():
		item.collapsed = not item.collapsed


## Space ticks or folds, Enter opens the sentence or folds, whichever column was clicked last. F2 changes
## the sentence, Delete removes a script, the Menu key asks for the menu.
func _on_tree_input(event: InputEvent) -> void:
	var item: TreeItem = _tree.get_selected()
	var meta: Dictionary = _meta(item)
	if meta.is_empty():
		return
	var key: InputEventKey = event as InputEventKey
	var pressed: bool = key != null and key.pressed and not key.echo
	if event.is_action_pressed("ui_select"):
		if not meta.has("row"):
			item.collapsed = not item.collapsed
		elif item.is_editable(TICK_COLUMN):
			item.set_checked(TICK_COLUMN, not item.is_checked(TICK_COLUMN))
			_on_ticked(item)
	elif event.is_action_pressed("ui_accept"):
		_on_activated(item)
	elif pressed and key.keycode == KEY_F2 and meta.has("row"):
		change_reading(item)
	elif pressed and key.keycode == KEY_DELETE and not meta.has("row"):
		remove_script(str(meta["path"]))
	elif pressed and (key.keycode == KEY_MENU or (key.keycode == KEY_F10 and key.shift_pressed)):
		_open_menu(_tree.get_item_area_rect(item).position + Vector2(24, 8))
	else:
		return
	_tree.accept_event()


func _open_menu(at: Vector2) -> void:
	var item: TreeItem = _tree.get_selected()
	var meta: Dictionary = _meta(item)
	if meta.is_empty():
		return
	_menu.clear()
	var record: Dictionary = _record(str(meta["path"]))
	if meta.has("row"):
		var row: Dictionary = meta["row"]
		_menu.add_item(EventSheetL10n.translate("How should this read?"), MENU_SENTENCE)
		_menu.set_item_disabled(_menu.get_item_index(MENU_SENTENCE), item.get_button_by_id(WHERE_COLUMN, SENTENCE_BUTTON) < 0)
		_menu.add_item(EventSheetL10n.translate("Go to the Line"), MENU_LINE)
		_menu.set_item_disabled(_menu.get_item_index(MENU_LINE), int(row.get("line", -1)) < 0)
		if str(row.get("source", "")) == "method" and not record["shipped"]:
			_menu.add_item(EventSheetL10n.translate("Keep Old Name…"), MENU_OLD_NAME)
			_menu.set_item_tooltip(_menu.get_item_index(MENU_OLD_NAME), EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(
				"Renamed this function? Add a deprecated stand-in under its old name so sheets that already use it keep working.")))
	else:
		_menu.add_item(EventSheetL10n.translate("Open in Godot Script Editor"), MENU_OPEN)
		if record["in_sheet"] or record["taught"]:
			_menu.add_item(EventSheetL10n.translate("Remove from every sheet") if not record["in_sheet"]
				else EventSheetL10n.translate("Remove from this sheet"), MENU_REMOVE)
	_menu.reset_size()
	if _tree.is_inside_tree():
		EventSheetWindowPlacement.popup_at(_menu, Vector2i(_tree.get_screen_position() + at))


func _on_menu(item: TreeItem, id: int) -> void:
	var meta: Dictionary = _meta(item)
	if meta.is_empty():
		return
	match id:
		MENU_SENTENCE:
			change_reading(item)
		MENU_LINE:
			_open_in_godot(str(meta["path"]), int((meta.get("row", {}) as Dictionary).get("line", -1)))
		MENU_OLD_NAME:
			ask_old_name(item)
		MENU_OPEN:
			_open_in_godot(str(meta["path"]), -1)
		MENU_REMOVE:
			remove_script(str(meta["path"]))


## A button at the end of a line.
func _act(item: TreeItem, id: int) -> void:
	var path: String = str(_meta(item).get("path", ""))
	match id:
		OPEN_BUTTON:
			_open_in_godot(path, -1)
		REMOVE_BUTTON:
			remove_script(path)
		SENTENCE_BUTTON:
			change_reading(item)
		OLD_NAME_BUTTON:
			ask_old_name(item)


func _open_in_godot(path: String, line: int) -> void:
	if not path.is_empty():
		_dock._preview_glue._open_gdscript_path_in_godot(path, line)


## Opens the box for a row's sentence. What is typed there is held until Save.
func change_reading(item: TreeItem) -> Window:
	var meta: Dictionary = _meta(item)
	if not meta.has("row") or item.get_button_by_id(WHERE_COLUMN, SENTENCE_BUTTON) < 0:
		return null
	var path: String = str(meta["path"])
	var record: Dictionary = _record(path)
	var row: Dictionary = meta["row"]
	var script: Script = load(path) as Script
	if script == null:
		return null
	var provider_id: String = str((record["scan"] as Dictionary).get("provider_id", ""))
	for candidate: ACEDefinition in load(SCRIPT_READER_PATH).definitions_for(provider_id, script, ""):
		if candidate.id != str(row.get("ace_id", "")):
			continue
		var shown: ACEDefinition = candidate.copy()
		if (record["sentences"] as Dictionary).has(candidate.id):
			shown.metadata["display_template"] = _reading(record, row)
		return load(SENTENCE_BOX_PATH).open(_window, shown, Callable(), Callable(), path,
			func(sentence: String) -> void: hold_sentence(path, row, sentence))
	return null


func hold_sentence(path: String, row: Dictionary, sentence: String) -> void:
	var record: Dictionary = _record(path)
	if record.is_empty():
		return
	var held: Dictionary = record["sentences"]
	# One variable has one sentence above it, so the last typed is the one held.
	for ace_id: Variant in held.keys():
		if _family({"source": held[ace_id]["source_kind"], "member": held[ace_id]["member"]}) == _family(row):
			held.erase(ace_id)
	if sentence != str(row.get("sentence", "")):
		held[str(row.get("ace_id", ""))] = {"source_kind": str(row.get("source", "method")),
			"member": str(row.get("member", "")), "display_template": sentence}
	_problems.clear()
	_rebuild(path, str(row.get("ace_id", "")))


## Asks what a renamed function used to be called. The stand-in is added on Save.
func ask_old_name(item: TreeItem) -> ConfirmationDialog:
	var meta: Dictionary = _meta(item)
	if not meta.has("row"):
		return null
	var path: String = str(meta["path"])
	var row: Dictionary = meta["row"]
	var member: String = str(row.get("member", ""))
	return _dock._providers_glue.open_shim_question(path, member, func(old_name: String) -> void:
		var record: Dictionary = _record(path)
		if record.is_empty():
			return
		(record["old_names"] as Dictionary)[member] = old_name
		_rebuild(path, str(row.get("ace_id", ""))), _window)


# ── Save ────────────────────────────────────────────────────────────────────────────


## The ticks Save will write into one script (the selected one's, unless another is named).
func collect_edits(path: String = "") -> Array:
	var record: Dictionary = _record(path if not path.is_empty() else shown_path())
	var edits: Array = []
	if record.is_empty():
		return edits
	var done: Dictionary = {}
	for entry: Variant in (record["scan"] as Dictionary).get("entries", []):
		var row: Dictionary = entry
		var family: String = _family(row)
		if done.has(family) or not (record["hidden"] as Dictionary).has(family):
			continue
		done[family] = true
		edits.append({"source_kind": str(row.get("source", "method")), "member": str(row.get("member", "")),
			"hidden": (record["hidden"] as Dictionary)[family]})
	return edits


## Save: every script that changed is written, then the sheet's list and the project's. What could not
## be written stays held, is named in the yellow line, and keeps the window open.
func _apply() -> void:
	_saving = true
	_problems.clear()
	var said: PackedStringArray = PackedStringArray()
	var unsaved: Dictionary = unsaved_scripts.call()
	var save: GDScript = load(SAVE_PATH)
	for record: Dictionary in _records:
		if not _is_listed(record) or not _has_changes(record):
			continue
		var path: String = str(record["path"])
		var result: Dictionary = save.write(path, str(record["text"]), (record["sentences"] as Dictionary).values(),
			collect_edits(path), record["old_names"], unsaved)
		if result["ok"]:
			for held: String in ["hidden", "sentences", "old_names"]:
				(record[held] as Dictionary).clear()
			_scan_into(record)
			if not (result["said"] as PackedStringArray).is_empty():
				said.append(EventSheetL10n.translate("Written to %s: %s") % [path.get_file(), "; ".join(result["said"])])
			continue
		_problems.append(str(result["reason"]))
		if result["changed_on_disk"]:
			_scan_into(record)
			_drop_what_is_gone(record)
	_apply_lists(said)
	if not said.is_empty():
		load(SENTENCE_BOX_PATH).refresh_after_write(_dock)
	var message: PackedStringArray = said.duplicate()
	message.append_array(_problems)
	if not message.is_empty():
		_dock._set_status(" ".join(message), not _problems.is_empty())
	_saving = false
	if _problems.is_empty():
		_window.hide()
	else:
		_rebuild(shown_path())


func _apply_lists(said: PackedStringArray) -> void:
	var added: PackedStringArray = PackedStringArray()
	var removed: PackedStringArray = PackedStringArray()
	var untaught: PackedStringArray = PackedStringArray()
	for record: Dictionary in _records:
		var path: String = str(record["path"])
		if record["in_sheet"] and not record["was_in_sheet"]:
			added.append(path)
		elif record["was_in_sheet"] and not record["in_sheet"]:
			removed.append(path)
		if record["was_taught"] and not record["taught"]:
			untaught.append(path)
		if not _is_listed(record):
			for held: String in ["hidden", "sentences", "old_names"]:
				(record[held] as Dictionary).clear()
	if not (added.is_empty() and removed.is_empty()):
		if _dock._providers_glue.change_provider_scripts(added, removed):
			for path: String in added:
				said.append(EventSheetL10n.translate("Added %s.") % path.get_file())
			for path: String in removed:
				said.append(EventSheetL10n.translate("Removed %s.") % path.get_file())
		else:
			_problems.append(EventSheetL10n.translate("The sheet's list of scripts could not be changed."))
			return
	for path: String in untaught:
		_dock._providers_glue.unteach_provider(path)
		said.append(EventSheetL10n.translate("Removed %s.") % path.get_file())
	for record: Dictionary in _records:
		record["was_in_sheet"] = record["in_sheet"]
		record["was_taught"] = record["taught"]


## After a script was read again: a change to a member it no longer has is dropped and said.
func _drop_what_is_gone(record: Dictionary) -> void:
	var families: Dictionary = {}
	var ids: Dictionary = {}
	var left_out: Dictionary = {}
	for entry: Variant in (record["scan"] as Dictionary).get("entries", []):
		families[_family(entry)] = true
		ids[str((entry as Dictionary).get("ace_id", ""))] = true
		left_out[_family(entry)] = bool((entry as Dictionary).get("left_out", false))
	var gone: PackedStringArray = PackedStringArray()
	for family: Variant in (record["hidden"] as Dictionary).keys():
		if not families.has(family):
			gone.append(str(family).get_slice(":", 1))
			(record["hidden"] as Dictionary).erase(family)
		elif (record["hidden"] as Dictionary)[family] == left_out[family]:
			(record["hidden"] as Dictionary).erase(family)
	for ace_id: Variant in (record["sentences"] as Dictionary).keys():
		if not ids.has(ace_id):
			gone.append(str((record["sentences"] as Dictionary)[ace_id]["member"]))
			(record["sentences"] as Dictionary).erase(ace_id)
	for member: Variant in (record["old_names"] as Dictionary).keys():
		if not families.has("method:%s" % member):
			gone.append(str(member))
			(record["old_names"] as Dictionary).erase(member)
	if not gone.is_empty():
		_problems.append(EventSheetL10n.translate("%s no longer has %s, so that change was dropped.")
			% [str(record["path"]).get_file(), ", ".join(gone)])


## Takes in a script that was added or taken away from outside while the window is open.
func open_refresh() -> void:
	if _saving or not _window.visible:
		return
	_read_lists()
	_rebuild(shown_path())

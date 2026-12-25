@tool
class_name EventSheetTranslationStudio
extends RefCounted
# Translation Studio (Tools menu), the window "Translations": a toolbar, one table and one line. Scan
# Project finds the text (a sweep of the scripts AND the .tres data assets Godot's POT route cannot
# see, merged so a finished cell is never clobbered), Add Language gives a language its column (its
# last entry is a fake, longer, accented language to test with), Import takes a translator's file,
# and Missing only shows what is left and greys what the game no longer says. A language cell is typed
# into in the table, a right-clicked line opens in its own window, and each button says its result on
# the line under the table. Turning a finished language on is Godot's own door, Project Settings >
# Localization > Translations. The work is EventSheetTranslationScan / EventSheetGameCatalog on the
# grid codec: this is the form around it.

const TABLE_VIEW_PATH := "res://addons/eventsheet/editor/dock/translation_table_view.gd"
const PLAIN := preload("res://addons/eventsheet/editor/plain_form.gd")
## Coverage at or above this reads as nearly done.
const NEARLY_DONE := 80
## The folder Scan Project sweeps; the sweep itself skips the plugin's own code and the bundled packs.
var scan_folder: String = "res://"
## The catalog every step works on: one .csv, or a folder of them (one per folder of the game).
## Empty is the project's own: its i18n/strings.csv when it has one, else the i18n folder.
var catalog_target: String = ""
var _dock: Control = null
var _window: Window = null
var _add: Button = null
## The table: one catalog file at a time, with its own picker, filter and line of text under it.
var _table: VBoxContainer = null
## The languages that were complete when last looked, so completing one is said only once.
var _complete: Dictionary = {}
var _line_window: Window = null
var _line_box: VBoxContainer = null
## The catalog row the line window shows, and its key.
var _line_row: int = -1
var _line_key: String = ""


func init(dock: Control) -> void:
	_dock = dock


func open() -> void:
	if _window == null:
		_build_window()
	_table.unfound = {}
	_table.say("")
	refresh()
	_complete = _complete_now()
	EventSheetPopupUI.popup_fitted(_window, Vector2i(EventSheetPalette.scaled(780), 0))
	if _window.is_inside_tree():
		_table._canvas.grab_focus.call_deferred()


## The catalog every step works on, so the window can never find text into one file and turn on
## another by accident.
func catalog_path() -> String:
	return catalog_target if not catalog_target.strip_edges().is_empty() else EventSheetTranslationScan.default_catalog_target()


## Rereads the catalog into the table.
func refresh() -> void:
	if _window == null:
		return
	var target: String = catalog_path()
	_table.show_catalogs(EventSheetTranslationScan.catalog_files(target),
		"" if EventSheetTranslationScan.is_single_catalog(target) else target, _table.table.path)


func _clear(parent: Node) -> void:
	for old: Node in parent.get_children():
		parent.remove_child(old)
		old.queue_free()


func _button(text: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(action)
	return button

# ── The window ──────────────────────────────────────────────────────────────────────


func _build_window() -> void:
	var dialog: AcceptDialog = AcceptDialog.new()
	dialog.title = EventSheetL10n.translate("Translations")
	dialog.ok_button_text = EventSheetL10n.translate("Close")
	dialog.visible = false
	# The editor stays usable beside it: a line's "Open where it is used" shows a script there.
	dialog.exclusive = false
	_window = dialog
	_table = load(TABLE_VIEW_PATH).new()
	_table.line_opened.connect(open_line)
	_table.cell_typed.connect(func(_row: int, _language: String) -> void: _say_complete())
	_table.missing_toggled.connect(func(on: bool) -> void:
		if on and not EventSheetTranslationScan.catalog_files(catalog_path()).is_empty() and FileAccess.file_exists(_first_catalog()):
			run_check())
	var scan: Button = _button(EventSheetL10n.translate("Scan Project"), run_extract)
	scan.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(
		"Collects the text your scripts and resources mark for translation into the table. A finished cell is never overwritten."))
	_add = _button(EventSheetL10n.translate("Add Language..."), _pick_language)
	_add.icon = EventSheetEditorIcons.icon("Add")
	_add.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(
		"Each language is one more column. Turn a language on in Project Settings > Localization > Translations."))
	var bring: Button = _button(EventSheetL10n.translate("Import..."),
		func() -> void: EventSheetPopupUI.browse_file(_window, PackedStringArray(["*.csv ; CSV"]), run_import))
	bring.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(
		"Brings in a spreadsheet from a translator. Its blank cells leave yours alone."))
	var at: int = 1
	for button: Button in [scan, _add, bring]:
		_table.tool_bar.add_child(button)
		_table.tool_bar.move_child(button, at)
		at += 1
	_window.add_child(EventSheetPopupUI.margined(_table))
	_dock.add_child(_window)


## Shows all lines ("all") or only the lines some language still misses ("missing").
func show_filter(filter: String) -> void:
	_table.set_filter(filter)

# ── Progress ────────────────────────────────────────────────────────────────────────


## The languages with no line missing, over every catalog.
func _complete_now() -> Dictionary:
	var done: Dictionary = {}
	for entry: Variant in EventSheetTranslationScan.coverage(catalog_path()):
		var locale: String = str((entry as Dictionary).get("locale", ""))
		if _languages_of(PackedStringArray([locale])).has(locale) and int((entry as Dictionary).get("total", 0)) > 0 \
				and int((entry as Dictionary).get("missing", 0)) == 0:
			done[locale] = true
	return done


## A language that has just reached every line is told where it is turned on, once.
func _say_complete() -> void:
	var lacking: Dictionary = _table.table.missing_by_language()
	if not lacking.keys().any(func(code: String) -> bool: return int(lacking[code]) == 0 and not _complete.has(code)):
		return
	var names: PackedStringArray = PackedStringArray()
	for locale: String in _complete_now():
		if not _complete.has(locale):
			_complete[locale] = true
			names.append(TranslationServer.get_locale_name(locale))
	if not names.is_empty():
		_table.say(EventSheetL10n.translate("%s is complete. Turn it on in Project Settings > Localization > Translations.") % ", ".join(names))


## What one language's card says, from its coverage entry: {name, percent, state, tone, detail,
## }. `tone` is a window-kit tone; empty reads in the accent, for a language under way.
func language_state(entry: Dictionary) -> Dictionary:
	var locale: String = str(entry.get("locale", ""))
	var total: int = int(entry.get("total", 0))
	var covered: int = int(entry.get("covered", 0))
	var percent: int = 100 if total == 0 else floori(100.0 * covered / total)
	var source: bool = locale == EventSheetTranslationScan.SOURCE_COLUMN
	var state: Array = [EventSheetL10n.translate("Not started"), EventSheetPopupUI.TONE_WARNING]
	if source:
		state = [EventSheetL10n.translate("Source"), EventSheetPopupUI.TONE_OK]
	elif percent >= 100:
		state = [EventSheetL10n.translate("Done"), EventSheetPopupUI.TONE_OK]
	elif percent >= NEARLY_DONE:
		state = [EventSheetL10n.translate("Nearly done"), ""]
	elif percent > 0:
		state = [EventSheetL10n.translate("In progress"), ""]
	return {"name": TranslationServer.get_locale_name(locale), "percent": percent, "state": state[0], "tone": state[1],
		"detail": EventSheetL10n.translate("%d of %d lines. %d missing.") % [covered, total, total - covered]}


## A label whose words are already translated or are the game's own, so it never auto-translates them.
func _label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return label


## The language picker: every language Godot knows, searched as it is typed, and last the fake one.
func _pick_language() -> ConfirmationDialog:
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size.x = EventSheetPalette.scaled_f(360.0)
	var search: LineEdit = LineEdit.new()
	search.placeholder_text = EventSheetL10n.translate("Search languages…")
	box.add_child(search)
	var list: ItemList = EventSheetPopupUI.sized_list(EventSheetPalette.scaled_f(220.0))
	list.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	box.add_child(list)
	var fill: Callable = func(wanted: String) -> void:
		list.clear()
		for code: String in TranslationServer.get_all_languages():
			var name: String = TranslationServer.get_language_name(code)
			if wanted.is_empty() or name.containsn(wanted) or code.containsn(wanted):
				list.set_item_metadata(list.add_item("%s  (%s)" % [name, code]), code)
		list.sort_items_by_text()
		var fake: int = list.add_item(EventSheetL10n.translate("Fake Language (for testing)"))
		list.set_item_metadata(fake, EventSheetGameCatalog.PSEUDO_LOCALE)
		list.set_item_tooltip(fake, EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(
			"Accented and longer text, to find what gets cut off or was never marked. Players are never offered it.")))
	search.text_changed.connect(fill)
	fill.call("")
	var prompt: ConfirmationDialog = load("res://addons/eventsheet/editor/small_prompt.gd").open(_window,
		{"title": EventSheetL10n.translate("Add a language"), "body": box, "glyph": "i",
		"main": EventSheetL10n.translate("Add"),
		"on_main": func() -> void:
			if not list.get_selected_items().is_empty():
				add_picked(str(list.get_item_metadata(list.get_selected_items()[0])))})
	(prompt.find_child("Say", true, false) as Control).visible = false
	list.item_activated.connect(func(_index: int) -> void: prompt.get_ok_button().pressed.emit())
	return prompt


## What the picker's Add does with the entry picked.
func add_picked(locale: String) -> Dictionary:
	return run_pseudo() if locale == EventSheetGameCatalog.PSEUDO_LOCALE else run_add_language(locale)

# ── The buttons (each one is exactly what the suite drives) ─────────────────────────


## Scan Project: sweeps and writes the translator CSV.
func run_extract() -> Dictionary:
	var outcome: Dictionary = EventSheetTranslationScan.extract(scan_folder, catalog_path())
	if _failed(outcome):
		return outcome
	var keys: int = int(outcome.get("keys", 0))
	var added: int = int(outcome.get("added", 0))
	refresh()
	_mark_unfound()
	var said: PackedStringArray = PackedStringArray([EventSheetL10n.translate("%d new lines, %d kept as they were.") % [added, keys - added]])
	var lost: PackedStringArray = PackedStringArray(_table.unfound.keys())
	if not lost.is_empty():
		said.append(EventSheetL10n.translate("%d not found in the game.") % lost.size())
	_say(said, lost, outcome)
	return outcome


## Add Language: one more empty language column.
func run_add_language(locale: String) -> Dictionary:
	var outcome: Dictionary = EventSheetTranslationScan.add_locale(catalog_path(), locale)
	if _failed(outcome):
		return outcome
	refresh()
	_say(PackedStringArray([EventSheetL10n.translate("Added %s. Turn it on in Project Settings > Localization > Translations once it is filled in.")
		% TranslationServer.get_locale_name(locale)]), PackedStringArray(), outcome)
	return outcome


## Import: merges a file a translator sent back. A blank cell in it never overwrites anything.
func run_import(returned: String) -> Dictionary:
	var outcome: Dictionary = EventSheetTranslationScan.import_catalog(returned, catalog_path())
	if _failed(outcome):
		return outcome
	refresh()
	var unknown: PackedStringArray = outcome.get("unknown", PackedStringArray())
	var said: PackedStringArray = PackedStringArray([EventSheetL10n.translate("%d cells filled from %s.")
		% [int(outcome.get("filled", 0)), returned.get_file()]])
	if not unknown.is_empty():
		said.append(EventSheetL10n.translate("%d lines were not added: no script says them.") % unknown.size())
	_say(said, unknown, outcome)
	_say_complete()
	return outcome


## Missing only: how much of each language is done and which keys no script says any more; the table
## switches to the missing lines. Returns {ok, coverage, orphans}.
func run_check() -> Dictionary:
	var catalog: Dictionary = EventSheetTranslationScan.read_catalog(_first_catalog())
	if _failed(catalog):
		return catalog
	var report: Array = EventSheetTranslationScan.coverage(catalog_path())
	var orphans: PackedStringArray = _mark_unfound()
	show_filter("missing")
	if _languages_of(EventSheetTranslationScan.locales_of(catalog.get("columns", PackedStringArray()))).is_empty():
		_say(PackedStringArray([EventSheetL10n.translate("The table has no language besides the English yet: Add a language gives it one.")]), PackedStringArray(), {})
	elif not orphans.is_empty():
		_say(PackedStringArray([EventSheetL10n.translate("%d lines were not found in the game. They are greyed in the full list.") % orphans.size()]), orphans, {})
	return {"ok": true, "coverage": report, "orphans": orphans}


## Fake Language: writes the fake column. It refuses a real language's column, so fake text can never
## end up in a locale a player picks.
func run_pseudo() -> Dictionary:
	var outcome: Dictionary = EventSheetGameCatalog.write_pseudo_column(catalog_path())
	if _failed(outcome):
		return outcome
	refresh()
	_say(PackedStringArray([EventSheetL10n.translate("Wrote the fake language. Play the game with Set Language (qps); leave it out of the languages players pick.")]),
		PackedStringArray(), outcome)
	return outcome


## Greys the lines the game no longer says, and returns their keys.
func _mark_unfound() -> PackedStringArray:
	var orphans: PackedStringArray = EventSheetTranslationScan.orphans(catalog_path(), scan_folder)
	_table.unfound = {}
	for key: String in orphans:
		_table.unfound[key] = true
	return orphans


## Says a failed outcome on the line and on the status bar; true when it failed, or when every catalog
## was hand-made and so nothing was written (the line then says how many, and its tooltip which).
func _failed(outcome: Dictionary) -> bool:
	var ok: bool = bool(outcome.get("ok", false))
	if _dock != null:
		_dock._set_status(str(outcome.get("message", "")), not ok)
	if not ok:
		_table.say(str(outcome.get("message", "")), true)
	elif bool(outcome.get("wrote_nothing", false)):
		refresh()
		_say(PackedStringArray(), PackedStringArray(), outcome)
	return not ok or bool(outcome.get("wrote_nothing", false))


## One button's result on the line under the table. What was left out turns it the warning colour and
## is named in its tooltip; so are hand-made catalogs, which the studio never writes.
func _say(said: PackedStringArray, left_out: PackedStringArray, outcome: Dictionary) -> void:
	var places: PackedStringArray = PackedStringArray()
	for path: String in (outcome.get("left_alone", PackedStringArray()) as PackedStringArray):
		places.append(path.trim_prefix(catalog_path().rstrip("/") + "/"))
	var names: PackedStringArray = left_out.slice(0, 20)
	if left_out.size() > 20:
		names.append("…")
	if not places.is_empty():
		said.append(EventSheetL10n.translate("%d catalogs made by hand were not written to.") % places.size())
		names.append_array(places)
	_table.say(" ".join(said), not left_out.is_empty() or not places.is_empty(), "\n".join(names))


## The real languages of a column list: no source column, no fake one.
func _languages_of(locales: PackedStringArray) -> PackedStringArray:
	var real: PackedStringArray = PackedStringArray()
	for locale: String in locales:
		if locale != EventSheetTranslationScan.SOURCE_COLUMN and not EventSheetGameCatalog.is_pseudo_locale(locale):
			real.append(locale)
	return real


## The first catalog file the target names (the target itself while it has none), which is what a
## single-file step reads and what a result card names.
func _first_catalog() -> String:
	var files: PackedStringArray = EventSheetTranslationScan.catalog_files(catalog_path())
	return files[0] if not files.is_empty() else catalog_path()


func _source_of(record: Dictionary) -> String:
	var source: String = str(record.get(EventSheetTranslationScan.SOURCE_COLUMN, ""))
	return source if not source.is_empty() else str(record.get(EventSheetTranslationScan.KEY_COLUMN, ""))

# ── The line window ─────────────────────────────────────────────────────────────────


## What one line's window says: {key, source, where, who, note, room, languages: [{locale, text,
## status}]}. The notes column reads "file:line - note context: who"; who says it is the tr()
## context when the line has one, else the file that says it. The room a line has is the English
## plus the stretch the fake language tests, so a line that would be cut off says so before anyone
## plays it.
func line_details(record: Dictionary) -> Dictionary:
	var notes: String = str(record.get(EventSheetTranslationScan.NOTES_COLUMN, ""))
	var where: String = notes.get_slice(" - ", 0)
	var note: String = notes.substr(where.length() + 3).strip_edges()
	var context: String = note.get_slice("context: ", 1) if note.contains("context: ") else ""
	var room: int = ceili(_source_of(record).length() * (1.0 + EventSheetGameCatalog.DEFAULT_EXPANSION))
	var languages: Array = []
	for locale: String in _languages_of(EventSheetTranslationScan.locales_of(PackedStringArray(record.keys()))):
		var text: String = str(record.get(locale, ""))
		languages.append({"locale": locale, "text": text, "status": "missing" if text.strip_edges().is_empty()
			else ("too_long" if text.length() > room else "done")})
	return {"key": str(record.get(EventSheetTranslationScan.KEY_COLUMN, "")), "source": _source_of(record), "where": where,
		"who": context.strip_edges() if not context.is_empty() else where.get_slice(":", 0),
		"note": note.get_slice("context: ", 0).strip_edges(), "room": room, "languages": languages}


## Opens catalog row `row` of the file on show in its own window. Previous and Next walk the lines
## the table shows, so after Check they walk the missing ones.
func open_line(row: int) -> void:
	if row < 0 or row >= _table.table.row_count():
		return
	_line_row = row
	_table.select_row(row)
	if _line_window == null:
		_line_window = Window.new()
		_line_window.visible = false
		_line_window.close_requested.connect(_line_window.hide)
		var column: VBoxContainer = EventSheetPopupUI.form_box()
		_line_box = EventSheetPopupUI.form_box()
		_line_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_line_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(_line_box)
		var buttons: HBoxContainer = HBoxContainer.new()
		for spec: Array in [[EventSheetL10n.translate("◀ Previous line"), _table.step_line.bind(-1)],
				[EventSheetL10n.translate("Next line ▶"), _table.step_line.bind(1)],
				[EventSheetL10n.translate("Open where it is used"), _open_where_used], [EventSheetL10n.translate("Done"), _line_window.hide]]:
			buttons.add_child(_button(str(spec[0]), spec[1] as Callable))
		buttons.get_child(2).size_flags_horizontal = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
		column.add_child(buttons)
		_line_window.add_child(EventSheetPopupUI.window_body(column))
		_window.add_child(_line_window)
	var record: Dictionary = {}
	var cells: PackedStringArray = _table.table.cells(row)
	for index: int in range(_table.table.columns.size()):
		record[_table.table.columns[index]] = cells[index]
	_fill_line(line_details(record))
	if _line_window.is_inside_tree() and not _line_window.visible:
		EventSheetWindowPlacement.popup_centered(_line_window, Vector2i(EventSheetPalette.scaled(640), EventSheetPalette.scaled(420)))


## Where the swept folder first says catalog key `key`: [path, line] for a script (line from 1), [path,
## 0] for a data asset's own text, [] when nothing under it says the key any more. Read fresh on each
## press rather than kept from the last Find text, so a line moved since then is still found.
func first_place(key: String) -> Array:
	for entry: Variant in EventSheetTranslationScan.scan_scripts(scan_folder) + EventSheetTranslationScan.scan_data_assets(scan_folder):
		var record: Dictionary = entry as Dictionary
		if str(record.get("key", "")) == key:
			return [str(record.get("path", "")), int(record.get("line", 0))]
	return []


## The line window's Open where it is used: the script in Godot's script editor at the line that says
## it, or the data asset in the Inspector.
func _open_where_used() -> void:
	var place: Array = first_place(_line_key)
	if place.is_empty():
		_dock._set_status(EventSheetL10n.translate("Nothing under %s says this line any more.") % scan_folder, true)
	elif str(place[0]).get_extension() == "gd":
		_dock._preview_glue._open_gdscript_path_in_godot(str(place[0]), int(place[1]))
	elif Engine.is_editor_hint():
		EditorInterface.edit_resource(load(str(place[0])))


func _fill_line(line: Dictionary) -> void:
	_line_key = str(line["key"])
	_line_window.title = EventSheetL10n.translate("Line %s  #%d") % [line["key"], _line_row + 1]
	_clear(_line_box)
	var grid: GridContainer = PLAIN.grid(_line_box)
	var rows: Array = [[EventSheetL10n.translate("English"), str(line["source"])]]
	if not str(line["where"]).is_empty():
		rows.append([EventSheetL10n.translate("Said at"), "%s (%s)" % [line["where"], line["who"]]])
	if not str(line["note"]).is_empty():
		rows.append([EventSheetL10n.translate("Note"), str(line["note"])])
	for pair: Array in rows:
		var said: Label = _label(str(pair[1]))
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		said.custom_minimum_size.x = EventSheetPalette.scaled_f(PLAIN.WIDTH)
		PLAIN.row(grid, str(pair[0]), said)
	var languages: Tree = EventSheetPopupUI.table(PackedStringArray(["Language", "Text", "State"]), 160.0,
		{0: 130.0, 2: 130.0})
	languages.accessibility_name = EventSheetL10n.translate("Every language")
	for column: int in 3:
		languages.set_column_clip_content(column, true)
	var root: TreeItem = languages.create_item()
	var room: String = EventSheetL10n.translate("Each line has the room of its English plus 40%, the stretch the fake language tests.")
	for language: Variant in (line["languages"] as Array):
		var entry: Dictionary = language as Dictionary
		var text: String = str(entry["text"])
		var item: TreeItem = languages.create_item(root)
		item.set_text(0, "%s (%s)" % [TranslationServer.get_locale_name(str(entry["locale"])), entry["locale"]])
		item.set_autowrap_mode(1, TextServer.AUTOWRAP_WORD_SMART)
		item.set_text(1, text)
		item.set_tooltip_text(1, EventSheetPopupUI.wrapped_tooltip(text))
		var state: String = EventSheetL10n.translate("Done")
		if entry["status"] == "missing":
			state = EventSheetL10n.translate("Missing")
		elif entry["status"] == "too_long":
			state = EventSheetL10n.translate("Too long")
		item.set_text(2, state)
		if entry["status"] != "done":
			item.set_custom_color(2, EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_WARNING))
		var count: String = "" if entry["status"] == "missing" else EventSheetL10n.translate("%d / %d characters") % [text.length(), line["room"]]
		item.set_tooltip_text(2, EventSheetPopupUI.wrapped_tooltip(("%s\n%s" % [count, room]).strip_edges()))
	_line_box.add_child(languages)

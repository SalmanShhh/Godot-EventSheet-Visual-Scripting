@tool
extends "res://addons/eventsheet/editor/dock/global_variables.gd"
# The Add global variable window, what it writes, and every global a sheet can be offered.
#
# Apart from the readings it extends, so that the first open of a sheet compiles none of it. Loaded by
# path by the dock, the picker and the parameters window.

## Where a plugin keeps its own autoloads: their variables are its business, not the game's.
const PLUGIN_FOLDER: String = "res://addons/"
const AUTOLOAD_GUARD_PATH: String = "res://addons/eventsheet/editor/dock/autoload_guard.gd"

## script path -> {"stamp": modified time, "rows": the variables it declares}. See offered_globals.
static var _offered_cache: Dictionary = {}


## Every variable a row of `sheet` can be offered: its own, then every global of every autoload
## script, used here or not, then the locals. The first use of a global is the one that needs it offered.
static func offered_entries(sheet: EventSheetResource) -> Array[Dictionary]:
	var entries: Array[Dictionary] = EventSheetVariableOwners.own_entries(sheet)
	entries.append_array(offered_globals(sheet))
	entries.append_array(EventSheetVariableOwners.local_entries(sheet))
	return entries


## One catalog entry per variable of each autoload script, in project order. A script is read again only
## when its file changed. Constants, names that start with "_", a plugin's own autoloads and the sheet
## itself are left out.
static func offered_globals(sheet: EventSheetResource) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if sheet == null:
		return entries
	for autoload_entry: Dictionary in autoload_sheets():
		var owner: String = str(autoload_entry.get("name", ""))
		var path: String = str(autoload_entry.get("path", ""))
		if path.begins_with(PLUGIN_FOLDER) or path == sheet.external_source_path or path.get_extension() != "gd":
			continue
		for row: Dictionary in _variables_of_script(path):
			var type_name: String = str(row["type"])
			entries.append({
				"name": row["name"],
				"type_name": type_name,
				"type_word": EventSheetViewportRowBuilder.friendly_type_word(type_name),
				"value": row["value"],
				"scope": EventSheetVariableSentence.SCOPE_GLOBAL,
				"owner": owner,
				"group": EventSheetVariableOwners.GROUP_GLOBAL,
				"inspector": false,
				"description": "",
				"insert_text": "%s.%s" % [owner, row["name"]],
				"resource": null,
				"autoload": owner
			})
	return entries


static func _variables_of_script(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var stamp: String = "%d:%d" % [FileAccess.get_modified_time(path), FileAccess.get_size(path)]
	var cached: Variant = _offered_cache.get(path)
	if cached is Dictionary and str((cached as Dictionary).get("stamp", "")) == stamp:
		return (cached as Dictionary)["rows"]
	var rows: Array = []
	var line_pattern: RegEx = RegEx.create_from_string(
		"(?m)^(?:@export[\\w]*(?:\\([^)\\n]*\\))?[ \\t]+)?(?:static )?var +([A-Za-z]\\w*) *(?::[ \\t]*([A-Za-z_][\\w.]*(?:\\[[\\w., ]*\\])?))? *(?::?= *([^#\\r\\n]*))?")
	for found: RegExMatch in line_pattern.search_all(FileAccess.get_file_as_string(path)):
		var value_text: String = found.get_string(3).strip_edges()
		var type_name: String = found.get_string(2)
		rows.append({"name": found.get_string(1), "value": value_text,
			"type": type_name if not type_name.is_empty() else type_of_value(value_text)})
	_offered_cache[path] = {"stamp": stamp, "rows": rows}
	return rows


## The type a value written in code is, or "" when it cannot be told from the text.
static func type_of_value(text: String) -> String:
	if text == "true" or text == "false":
		return "bool"
	if text.is_valid_int():
		return "int"
	if text.is_valid_float():
		return "float"
	if text.begins_with("\"") or text.begins_with("'"):
		return "String"
	if text.begins_with("["):
		return "Array"
	if text.begins_with("{"):
		return "Dictionary"
	return ""


var _dock: Control = null
var _dialog: ConfirmationDialog = null
var _name_edit: LineEdit = null
var _type_picker: OptionButton = null
var _value_edit: LineEdit = null
var _target_picker: OptionButton = null
var _preview: Label = null
var _new_sheet_note: EventSheetPopupUI.StateNote = null


func init(dock: Control) -> void:
	_dock = dock


## Add ▸ Global variable… (V). Offered on ANY sheet: a global belongs to the project, so the sheet
## you happen to be looking at is never the reason you cannot declare one.
func open() -> void:
	if _dock == null or not _dock.is_inside_tree():
		return
	_build_dialog()
	_refresh_targets()
	_name_edit.text = ""
	_value_edit.text = "0"
	# Counting is what a first global is for, and a plain "number" would show a score as 1.0.
	_type_picker.selected = EventSheetVariableSentence.TYPE_WORD_ORDER.find("whole number")
	_refresh_preview()
	EventSheetWindowPlacement.popup_centered(_dialog, Vector2i(int(EventSheetPalette.scaled_f(460.0)), int(EventSheetPalette.scaled_f(280.0))))
	_name_edit.grab_focus()


func _build_dialog() -> void:
	if _dialog != null:
		return
	var parts: Dictionary = EventSheetPopupUI.panel_window(EventSheetL10n.translate("Add global variable"), Vector2i.ZERO,
		_dock, EventSheetL10n.translate("Add"), _on_confirmed, true)
	_dialog = parts["window"]
	var form: VBoxContainer = parts["box"]
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "score"
	_name_edit.text_changed.connect(func(_text: String) -> void: _refresh_preview())
	_dialog.register_text_enter(_name_edit)
	form.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Name"), _name_edit))
	_type_picker = OptionButton.new()
	for word: String in EventSheetVariableSentence.TYPE_WORD_ORDER:
		_type_picker.add_item(EventSheetL10n.translate(word))
		_type_picker.set_item_metadata(_type_picker.item_count - 1,
			str(EventSheetVariableSentence.TYPE_WORD_TO_GDSCRIPT.get(word, "Variant")))
	_type_picker.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	form.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Type"), _type_picker))
	_value_edit = LineEdit.new()
	_value_edit.text_changed.connect(func(_text: String) -> void: _refresh_preview())
	_dialog.register_text_enter(_value_edit)
	form.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Value"), _value_edit))
	_target_picker = OptionButton.new()
	_target_picker.item_selected.connect(func(_index: int) -> void:
		_refresh_preview()
		_new_sheet_note.say(EventSheetL10n.translate("This makes a new global sheet and adds it to Project Settings > Globals. Edit > Undo in Godot takes the global out again. The new file stays.")
			if (_target_picker.get_item_metadata(_index) as Dictionary).is_empty() else "", EventSheetPopupUI.TONE_WARNING))
	form.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Write into"), _target_picker))
	_new_sheet_note = EventSheetPopupUI.StateNote.new()
	form.add_child(_new_sheet_note)
	_preview = Label.new()
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A width of its own: with none, the first layout wraps it a letter a line and the window opens
	# twice the height of its form.
	_preview.custom_minimum_size.x = EventSheetPalette.scaled_f(EventSheetPopupUI.HINT_WRAP_WIDTH)
	form.add_child(EventSheetPopupUI.panel_section(_preview))
	form.add_child(EventSheetPopupUI.hint_label(EventSheetL10n.translate(
		"A global lives on an autoload - one file the whole project can read.")))
	EventSheetL10n.apply_to(_dialog)


func _refresh_targets() -> void:
	_target_picker.clear()
	for entry: Dictionary in autoload_sheets():
		_target_picker.add_item("%s  (%s)" % [str(entry.get("name", "")), str(entry.get("path", "")).get_file()])
		_target_picker.set_item_metadata(_target_picker.item_count - 1, entry)
	_target_picker.add_item(EventSheetWords.new_global_sheet_label())
	_target_picker.set_item_metadata(_target_picker.item_count - 1, {})
	_target_picker.selected = 0


## The row the sheet will show, live, in the shape - the same preview the Add variable dialog
## gives, because the dialog's whole job is to write one row.
func _refresh_preview() -> void:
	var word: String = str(EventSheetVariableSentence.TYPE_WORD_ORDER[maxi(_type_picker.selected, 0)])
	_preview.text = "%s %s = %s" % [
		EventSheetVariableSentence.chip_text(EventSheetVariableSentence.SCOPE_GLOBAL, word),
		_name_edit.text.strip_edges() if not _name_edit.text.strip_edges().is_empty() else "score",
		_value_edit.text.strip_edges()
	]


func _on_confirmed() -> void:
	var picked: Dictionary = _target_picker.get_item_metadata(_target_picker.selected)
	add_global(_name_edit.text, str(_type_picker.get_item_metadata(_type_picker.selected)), _value_edit.text, picked)


## Writes one global into `target` ({} = "make me a global sheet"), the only path that puts a global
## anywhere. THIS dialog calls it with what its fields hold; the Add variable dialog calls it
## with what ITS fields hold when its Scope dropdown says Global - so a global written from either
## place lands as the same line, in the same file, under the same one undo step.
func add_global(raw_name: String, type_name: String, value_text: String, target: Dictionary) -> void:
	var variable_name: String = EventSheetIdentifierRules.sanitize(raw_name)
	if variable_name.is_empty() or not EventSheetIdentifierRules.is_valid(variable_name):
		_dock._set_status("\"%s\" can't be a variable name (letters/digits/underscores, not a GDScript keyword)." % raw_name, true)
		return
	var value: Variant = ReadingDoors.variable_dialog()._parse_default(type_name, value_text)
	if target.is_empty():
		# "New global sheet…". The new file is written with the variable already in it, so one Edit >
		# Undo takes out what was added, and the person stays on their own sheet.
		_create_global_sheet(variable_name, type_name, value)
		return
	# The sheet the person is in: they are brought back to it once the line is written.
	var origin: EventSheetResource = _dock._current_sheet
	var path: String = str(target.get("path", ""))
	# Open (or focus) the autoload as a sheet FIRST, then write into it through the ordinary funnel:
	# the user sees where their global went, and the undo step lands on the tab that owns the file.
	_dock._navigate.record_current()
	_dock._navigate.open_or_focus(path)
	# A .gd is read on a worker thread: an edit made before that ends is kept apart from the read and its
	# "Opening ..." line would cover the line this adds, so the write waits for the read (a few frames).
	while _dock.is_inside_tree() and _dock._open_progress.is_opening(path):
		await _dock.get_tree().process_frame
	_dock._navigate.open_or_focus(path)
	var sheet: EventSheetResource = _dock._current_sheet
	if sheet == null or str(sheet.get("external_source_path")) != path:
		_dock._set_status("Open %s and add %s there - it could not be opened from here." % [path.get_file(), variable_name], true)
		return
	# A sheet with no unsaved work of its own is saved with the new line in it, so the game, the search
	# and the script editor know the name at once. One holding other changes is left for the person to save.
	var was_clean: bool = not _dock._dirty
	if not _dock._perform_undoable_sheet_edit("Add global variable %s" % variable_name, func() -> bool:
			return write_global(_dock._current_sheet, variable_name, type_name, value)):
		_dock._set_status("%s already declares %s." % [str(target.get("name", "")), variable_name], true)
		return
	_dock._refresh_after_edit()
	var said: String = "Added global variable %s to %s." % [variable_name, str(target.get("name", ""))]
	_dock._mark_dirty(said)
	if was_clean:
		_dock._sheet_io._on_save_requested()
	if was_clean and _dock._dirty:
		return  # the save refused, and said why
	if not was_clean:
		said += " %s has other unsaved changes: save it before you play." % path.get_file()
	for index: int in range(_dock._open_tabs.size()):
		if origin != null and _dock._open_tabs[index].get("sheet") == origin and index != _dock._active_tab_index:
			_dock._activate_tab(index)
			break
	_dock._set_status(said, not was_clean)


## Creates a fresh autoload sheet that declares the global and registers it in the project's [autoload]
## list.
##
## Nothing new is invented here: it builds the sheet the Autoload starter builds, saves it where a
## Godot project keeps its globals, and registers it through the SAME _register_autoload_entry() the
## compile-and-register path the dock owns - so a sheet made this way is indistinguishable from one
## made by hand, and the autoload stays the single truth about where a global lives.
##
## The name is chosen rather than asked for, because the dialog's question is "what global do you
## want", not "what shall the file be called" - and a second one lands as Globals2, Globals3, so the
## gesture never fails on a name that is taken. Rename it later like any other sheet.
func _create_global_sheet(variable_name: String, type_name: String, value: Variant) -> void:
	# What another editor or a pull wrote into project.godot counts as taken, and is kept.
	load(AUTOLOAD_GUARD_PATH).adopt_from_disk()
	var autoload_name: String = _fresh_global_name()
	var path: String = "res://%s.gd" % autoload_name.to_snake_case()
	var sheet: EventSheetResource = build_global_sheet(autoload_name, path)
	write_global(sheet, variable_name, type_name, value)
	var problem: String = _dock._register_autoload_entry(sheet, path, true)
	if not problem.is_empty():
		_dock._set_status(problem, true)
		return
	# The reading caches which names are autoloads; a global added a moment ago has to read as one.
	EventSheetSentence.clear_autoload_cache()
	if Engine.is_editor_hint():
		load("res://addons/eventsheet/editor/project_reading.gd").tell(PackedStringArray([path]))
	_dock._set_status("Added global variable %s to %s, a new autoload (Project Settings > Globals > Autoload). Edit > Undo in Godot takes the autoload out again." % [variable_name, autoload_name])


## The first `Globals`, `Globals2`, `Globals3`… that is neither a registered autoload nor a file on
## disk, so the gesture never fails on a name somebody already used.
func _fresh_global_name() -> String:
	var taken: Dictionary = {}
	for entry: Dictionary in autoload_sheets():
		taken[str(entry.get("name", ""))] = true
	var attempt: int = 1
	while attempt < 100:
		var candidate: String = "Globals" if attempt == 1 else "Globals%d" % attempt
		if not taken.has(candidate) and not ProjectSettings.has_setting("autoload/%s" % candidate) \
				and not FileAccess.file_exists("res://%s.gd" % candidate.to_snake_case()):
			return candidate
		attempt += 1
	return "Globals"

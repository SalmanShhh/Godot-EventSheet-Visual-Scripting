@tool
class_name EventSheetHeadActions
extends RefCounted
# The gestures on the sheet's HEAD bands - the dock side of the band stack.
#
# Each band of the head stands for exactly one line of the file, so each gesture writes exactly that
# line: F2 on the name band renames the class everywhere, "change…" on the extends band opens the
# host picker, the icon swatch opens a file dialog, the `@tool` switch writes or removes the
# annotation, the description edits in place, and "+ add" offers only the lines this sheet could
# have and does not.
#
# The rewrite itself is `rewrite_prelude()` - pure, static and testable: a block of prelude text and
# one band goes in, the same text with that one line written goes out. Nothing here stores a fact
# anywhere but in the file (and, for a `.tres` sheet whose prelude the compiler writes, in the
# matching sheet field), so a band can never disagree with the line it echoes.

## Loaded only when a class rename asks, so opening a sheet never reads it.
const SAVE_CHOICES_PATH: String = "res://addons/eventforge/compiler/save_choices.gd"
## The model of classes and their kinds, loaded when a gesture on one asks.
const CLASS_KINDS_PATH: String = "res://addons/eventsheet/editor/dock/class_kinds.gd"
## The Class window a click on the head's name opens, loaded only when that click asks.
const CLASS_WINDOW_PATH: String = "res://addons/eventsheet/editor/dock/class_window.gd"
## The Manual's patterns page, loaded only when an event number's card door asks for it.
const PATTERN_MANUAL_PATH: String = "res://addons/eventsheet/editor/docs/doc_patterns.gd"

const SAFE_FILE_PATH: String = "res://addons/eventforge/safe_file.gd"
## The files a class rename writes, as one undo step holds them.
const CLASS_RENAME_EDITS_PATH: String = "res://addons/eventsheet/editor/dock/class_rename_edits.gd"

var _dock: Control = null
var _add_menu: PopupMenu = null
var _file_menu: PopupMenu = null
var _add_offers: PackedStringArray = PackedStringArray()
var _rename_dialog: ConfirmationDialog = null
var _text_dialog: ConfirmationDialog = null
var _text_edit: LineEdit = null
var _text_band: String = ""
var _class_window: RefCounted = null
var _start_dialog: ConfirmationDialog = null
var _replace_menu: PopupMenu = null
var _replace_name: String = ""
var _tab_menu: PopupMenu = null
var _tab_class: String = ""
var _tab_folder: String = ""


func init(dock: Control) -> void:
	_dock = dock


## One band's gesture. The viewport names the band; everything a gesture needs (the sheet, the
## dialogs, the undo funnel) lives here.
func handle(action: String) -> void:
	if _dock._current_sheet == null:
		return
	# The bands that stand for a fact of the SCENE name the node they are about after
	# a colon. All of them mean the same gesture: the other editor of that fact - the Replication
	# panel, the Inspector - is over there, so open the scene and select the node. Asked of the band
	# model rather than listed here, so a scene band a later pass adds arrives already clickable.
	# The spawns band is about a FILE rather than about a node of a scene, so its gesture is the one
	# a file wants: show it where it lives. Answered before the loop below because it is the one scene
	# band whose reference is a scene path on its own, with no node inside it to select.
	# An event number's card names the pattern the event was read as; its door opens the pattern's
	# page in the Manual, the same page F1 on the selected event opens.
	if action.begins_with(EventSheetViewportTooltipHelper.PATTERN_PAGE_ACTION):
		load(PATTERN_MANUAL_PATH).open_page(action.trim_prefix(EventSheetViewportTooltipHelper.PATTERN_PAGE_ACTION))
		return
	if action.begins_with("%s:" % EventSheetHeadBands.BAND_SPAWNS):
		browse_to_scene(action.trim_prefix("%s:" % EventSheetHeadBands.BAND_SPAWNS))
		return
	for scene_band: Variant in EventSheetHeadBands.SCENE_BANDS.keys():
		if not action.begins_with("%s:" % scene_band):
			continue
		var reference: String = action.trim_prefix("%s:" % scene_band)
		reveal_scene_node(reference.get_slice("|", 0), reference.get_slice("|", 1))
		return
	match action:
		EventSheetHeadBands.BAND_NAME:
			open_class_window()
		EventSheetHeadBands.BAND_EXTENDS:
			_dock._open_sheet_type_dialog()
		EventSheetHeadBands.BAND_ICON:
			open_icon_dialog()
		EventSheetHeadBands.BAND_TOOL:
			toggle_tool_mode()
		EventSheetHeadBands.BAND_DESCRIPTION:
			_prompt_for_text(EventSheetHeadBands.BAND_DESCRIPTION, "Description", description_words())
		EventSheetHeadBands.BAND_AUTOLOAD:
			_dock._set_status(EventSheetL10n.translate(
				"Project Settings ▸ Autoload is where this name lives - it is not in this file."))
		EventSheetHeadBands.BAND_INCLUDE:
			_dock._set_status(EventSheetL10n.translate(
				"Sheet ▸ Sheet Type… ▸ More is where the included sheets are listed."))
		EventSheetHeadBands.BAND_MODES:
			_dock.open_modes_dialog()
		EventSheetHeadBands.BAND_STATES:
			_dock.open_states_dialog()
		EventSheetHeadBands.BAND_MIGRATION:
			# The one door out of the counting line, and the only place Apply exists. It opens a
			# receipt; nothing is rewritten until somebody reads it and presses the button on it.
			_dock.open_migrate_dialog()
		EventSheetHeadBands.BAND_ATTACH:
			_dock._attach_behavior_to_selection()
		"add":
			open_add_menu()
		"change_function_reading":
			load("res://addons/eventsheet/editor/dock/sentence_box.gd").function_requested(_dock)
		"file_options":
			open_file_options()
		# The doors on the head bar's hover cards.
		"open_script_editor":
			_dock._preview_glue._open_generated_in_godot()
		"show_in_filesystem":
			var shown: String = str(_dock._current_sheet.external_source_path).strip_edges()
			browse_to_scene(shown if not shown.is_empty() else _dock._current_sheet.resource_path)
		"file_settings":
			_dock._new_addon_panel.open_settings(str(_dock._current_sheet.external_source_path))
		"add_behaviour":
			_dock.open_add_behavior_dialog(str(EventSheetObjectFacts.sheet_object_title(
				_dock._current_sheet, str(_dock._current_sheet.external_source_path)).get("name", "")))
		_:
			# A behaviour's kind on the behaviours card opens that behaviour as a sheet of its own.
			if action == "inherited_fold":
				toggle_inherited_fold()
			elif action.begins_with("inherited_start:"):
				open_start_prompt(action.trim_prefix("inherited_start:"))
			elif action.begins_with("open_sheet:"):
				_dock._navigate.record_current()
				_dock._navigate.open_or_focus(action.trim_prefix("open_sheet:"))


## Shows a spawned scene where it lives, in Godot's own FileSystem dock. Browsing rather than
## opening on purpose: a spawns band lists several scenes and a click meant "which file is that" far
## more often than it meant "close what I am editing". A band with no file behind it - the one that
## counts the scenes it did not name, or a scene the sheet builds a path for at run time - says so
## rather than doing nothing quietly.
func browse_to_scene(scene_path: String) -> void:
	var path: String = scene_path.strip_edges()
	if path.is_empty():
		_dock._set_status(EventSheetL10n.translate(
			"This one is named by an expression the sheet works out as it runs, so there is no file to show."))
		return
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var editor_interface: Object = Engine.get_singleton("EditorInterface")
		if editor_interface.has_method("select_file"):
			editor_interface.call("select_file", path)
	_dock._set_status(EventSheetL10n.translate("%s - shown in the FileSystem dock.") % path.get_file())


## Opens the scene a replication fact lives in and selects the node that holds it, so Godot's
## own Replication panel and Inspector open on it. Says so on the status line either way: a node that
## is not there any more is a fact the sheet read from a file somebody has since changed.
func reveal_scene_node(scene_path: String, node_path: String) -> void:
	if EventSheetSceneReplication.reveal_node(scene_path, node_path):
		_dock._set_status(EventSheetL10n.translate("%s selected in %s - its panels are the Inspector and Replication.")
			% [node_path.get_file(), scene_path.get_file()])
		return
	_dock._set_status(EventSheetL10n.translate("%s is not in %s any more.")
		% [node_path.get_file(), scene_path.get_file()], true)


## What a class rename would touch, before anything is written: {"uses": N, "sheets": M}. The count
## is the whole point of the gesture - a rename nobody can see the blast radius of is a rename
## nobody presses.
##
## Counted BY DOING IT: the very walk the button runs, on throwaway copies, so the number before the
## button and the files after it cannot disagree. `extra_sheets` are the open tabs (this sheet among
## them), `skip_paths` files that are not sheets of their own (a `.tres` sheet's generated script),
## and `sheet_paths` the closed sheets to walk - every sheet in the project, both formats, when null.
static func rename_reach(class_name_text: String, extra_sheets: Dictionary = {},
		skip_paths: PackedStringArray = PackedStringArray(), sheet_paths: Variant = null) -> Dictionary:
	var wanted: String = class_name_text.strip_edges()
	if not wanted.is_valid_identifier():
		return {"uses": 0, "sheets": 0}
	var walked: PackedStringArray = sheet_paths if sheet_paths is PackedStringArray \
		else EventSheetProjectFind.list_all_project_sheets()
	var uses: int = 0
	var sheets: int = 0
	# Any other name gives the same count; nothing is written on this walk.
	for entry: Dictionary in rename_class_across(wanted, wanted + "_", extra_sheets, skip_paths,
			walked, false):
		var count: int = int(entry.get("count", 0))
		if count <= 0:
			continue
		uses += count
		sheets += 1
	return {"uses": uses, "sheets": sheets}


## Every sheet that names the class, rewritten by the rename the class line gets: [{path, count,
## open, saved}] in path order. Open tabs (`open_sheets`, {path: sheet}) are rewritten in memory - the
## live version of their file, left unsaved like any other edit. Closed sheets are rewritten and
## SAVED, in both formats: a `.tres` through the same model rename, a `.gd` as the text it is, with
## node paths, texts and a name the file declares itself left alone. Each closed file's pre-save bytes go to the backup
## ring first, and `saved` is false for a file that could not be written. Paths in `skip_paths` are
## never touched, and neither is a behaviour pack's script (EventSheetProjectFind.is_pack_script).
## With `write` false the same walk runs on throwaway copies and writes nothing.
static func rename_class_across(old_name: String, new_name: String, open_sheets: Dictionary,
		skip_paths: PackedStringArray, sheet_paths: PackedStringArray, write: bool) -> Array[Dictionary]:
	var done: Array[Dictionary] = []
	if not old_name.is_valid_identifier() or not new_name.is_valid_identifier() or old_name == new_name:
		return done
	var paths: PackedStringArray = sheet_paths.duplicate()
	for open_path: Variant in open_sheets.keys():
		if not paths.has(str(open_path)):
			paths.append(str(open_path))
	paths.sort()
	for path: String in paths:
		if path.is_empty() or skip_paths.has(path):
			continue
		if open_sheets.has(path):
			var live: EventSheetResource = open_sheets[path] as EventSheetResource
			if live == null:
				continue
			var target: EventSheetResource = live if write else live.duplicate(true)
			var moved: int = EventSheetRefactor.rename_class(target, old_name, new_name)
			if moved > 0:
				done.append({"path": path, "count": moved, "open": true, "saved": true})
			continue
		if path.get_extension().to_lower() == "gd":
			if EventSheetProjectFind.is_pack_script(path):
				continue
			var source: String = FileAccess.get_file_as_string(path)
			if not source.contains(old_name):
				continue
			var renamed: Dictionary = EventSheetRefactor.rename_class_in_script(source, old_name, new_name)
			if int(renamed["count"]) <= 0:
				continue
			# A script that is not UTF-8 text cannot be written back as it was, so it is only named.
			var written: bool = not load(SAFE_FILE_PATH).is_foreign_text(path)
			if write and written:
				EventSheetBackups.backup_sheet(path)
				written = EventSheetProjectFind.write_script_text(path, str(renamed["text"]))
			done.append({"path": path, "count": int(renamed["count"]), "open": false, "saved": written})
			continue
		var closed: EventSheetResource = load(path) as EventSheetResource
		if closed == null:
			continue
		var copy: EventSheetResource = closed if write else closed.duplicate(true)
		var count: int = EventSheetRefactor.rename_class(copy, old_name, new_name)
		if count <= 0:
			continue
		var saved: bool = true
		if write:
			EventSheetBackups.backup_sheet(path)
			saved = ResourceSaver.save(copy, path) == OK
		done.append({"path": path, "count": count, "open": false, "saved": saved})
	return done


## True when the project already answers to `name` as a type: an engine class, a built-in type, or a
## `class_name` another script declares. Two classes sharing one name is a parse error for every
## script that names it. `own_paths` are this sheet's own files, whose current name is no clash.
static func class_name_taken(name: String, own_paths: PackedStringArray = PackedStringArray()) -> bool:
	if ClassDB.class_exists(name):
		return true
	for type_index: int in range(TYPE_MAX):
		if type_string(type_index) == name:
			return true
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if str(entry.get("class", "")) == name and not own_paths.has(str(entry.get("path", ""))):
			return true
	return false


## The sentence the rename dialog says before it writes anything.
static func rename_reach_text(reach: Dictionary) -> String:
	var uses: int = int(reach.get("uses", 0))
	var sheets: int = int(reach.get("sheets", 0))
	if uses <= 0:
		return EventSheetL10n.translate("renames nothing else - this name is used nowhere yet")
	var use_words: String = EventSheetL10n.translate("renames %d use") % uses if uses == 1 \
		else EventSheetL10n.translate("renames %d uses") % uses
	var sheet_words: String = EventSheetL10n.translate("in %d sheet") % sheets if sheets == 1 \
		else EventSheetL10n.translate("in %d sheets") % sheets
	return "%s %s" % [use_words, sheet_words]


## The scripts a rename of the class reaches, {path: code}, read once until forgotten.
var _class_scripts: Dictionary = {}
var _class_scripts_of: String = ""


func forget_class_scripts() -> void:
	_class_scripts_of = ""


## The line that stops a rename of the class, "" when the new name is free wherever the old one is said:
## this sheet and every sheet and script that names the class.
func class_clash_line(old_name: String, new_name: String) -> String:
	if _dock._current_sheet == null or old_name.is_empty() or old_name == new_name \
			or not new_name.is_valid_unicode_identifier() or not old_name.is_valid_identifier():
		return ""
	var clash: GDScript = load("res://addons/eventsheet/editor/rename_clash.gd")
	if old_name != _class_scripts_of:
		_class_scripts_of = old_name
		_class_scripts = {clash.path_of(_dock._current_sheet): str(EventSheetCompiler.echo(_dock._current_sheet).get("output", ""))}
		var held: Dictionary = _sheets_in_memory()
		_class_scripts.merge(_scripts_at(rename_class_across(old_name, old_name + "_", held, _generated_paths(),
			EventSheetProjectFind.list_all_project_sheets(), false), held))
	var names: GDScript = EventSheetRefactor.code_names()
	for file: String in _class_scripts:
		if not str(_class_scripts[file]).contains(new_name):
			continue
		var reader: RefCounted = names.of(names.CLASS, old_name, new_name)
		reader.in_notes = false
		reader.read_script(_class_scripts[file])
		var said: String = clash.line(clash.taken(reader, _class_scripts[file], new_name), file.get_file(), new_name)
		if not said.is_empty():
			return said
	return ""


## The code of each file a class rename changes besides this sheet, {path: code}: two of them may share a
## file name.
func _scripts_at(entries: Array[Dictionary], held: Dictionary) -> Dictionary:
	var scripts: Dictionary = {}
	for entry: Dictionary in entries:
		var path: String = str(entry["path"])
		var sheet: EventSheetResource = held.get(path) as EventSheetResource
		if sheet == null and path.get_extension().to_lower() != "gd":
			sheet = load(path) as EventSheetResource
		if sheet != _dock._current_sheet:
			scripts[path] = FileAccess.get_file_as_string(path) if sheet == null \
				else str(EventSheetCompiler.echo(sheet).get("output", ""))
	return scripts


## The head's name band, renamed everywhere: the class line of this file plus every row of every
## sheet that names the class.
## The question names every file the rename will change before it changes any of them, and refuses
## a name that is not a class name or that another class already has. A form that changes more than
## the name asks the same question: `current` is the name being replaced (this sheet's class name
## unless given - a global's is its autoload name), `seed` the name the field starts on, and
## `on_rename` what Rename does with the typed name (the class rename unless given).
func open_class_rename(current: String = "", seed: String = "", on_rename: Callable = Callable()) -> void:
	forget_class_scripts()
	if current.is_empty():
		current = _current_class_name()
	var edit: LineEdit = LineEdit.new()
	edit.text = seed if not seed.is_empty() else current
	var body: VBoxContainer = VBoxContainer.new()
	body.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Class name"), edit))
	# The class name is the section its saved variables live under, so renaming it moves them. Only the
	# plain class rename offers the fallback: a form with its own `on_rename` writes its own edit.
	var old_section: String = current if not current.is_empty() else "vars"
	var moved_values: PackedStringArray = PackedStringArray() if on_rename.is_valid() else values_under_section(_dock._current_sheet)
	var keep_old: CheckBox = null
	if not moved_values.is_empty():
		var note: EventSheetPopupUI.StateNote = EventSheetPopupUI.StateNote.new()
		note.say(class_left_behind_text(moved_values, old_section), EventSheetPopupUI.TONE_WARNING)
		body.add_child(note)
		keep_old = CheckBox.new()
		keep_old.text = EventSheetL10n.translate("Keep loading the old name")
		keep_old.tooltip_text = EventSheetL10n.translate("The save code reads the old name once, while the new name has nothing saved yet. It is plain code at the end of the script.")
		body.add_child(keep_old)
	_rename_dialog = load(_dock.SMALL_PROMPT_PATH).open(_dock, {
		# The walk reads every script in the project, so the question shows first and the places
		# follow a frame later - a big project never stalls the click.
		"list": [[EventSheetL10n.translate("Looking for every place it is used..."), ""]],
		"body": body,
		"note": class_rename_note(),
		"main": EventSheetL10n.translate("Rename"),
		"on_main": func() -> void:
			if on_rename.is_valid():
				on_rename.call(edit.text.strip_edges())
			elif keep_old != null and keep_old.button_pressed:
				apply_class_rename_to(edit.text, "Rename Class", func() -> void:
					for variable_name: String in moved_values:
						load(SAVE_CHOICES_PATH).keep_loading(_dock._current_sheet, variable_name, old_section, variable_name))
			else:
				apply_class_rename_to(edit.text),
	})
	edit.text_changed.connect(func(typed: String) -> void: _sync_class_rename(current, typed))
	_sync_class_rename(current, edit.text)
	if edit.is_inside_tree():
		# After the frame that draws the question, not merely later in the same one.
		RenderingServer.frame_post_draw.connect(fill_class_rename_places.bind(_rename_dialog, current),
			CONNECT_ONE_SHOT)
		edit.grab_focus()
		edit.select_all()


## The Class window: a click on the head's name. Name, "A kind of" / "Extends", Icon and Description
## in one window, each field one line of the file, Apply one undo step. Loaded by path the first time
## a click asks, so opening a sheet never reads it.
func open_class_window() -> void:
	if _class_window == null:
		_class_window = load(CLASS_WINDOW_PATH).new()
		_class_window.init(_dock, self)
	_class_window.open()


## The "From <parent>" bar's triangle: folds the inherited group to its one bar, or unfolds it.
func toggle_inherited_fold() -> void:
	var view: EventSheetViewport = _dock._viewport
	view.inherited_folded = not view.inherited_folded
	view.rebuild_rows()


## The class this sheet is, as the rows about it say it: its `class_name`, else its file's name the way
## GDScript styles a class.
func own_class_text() -> String:
	var named: String = _current_class_name()
	if not named.is_empty():
		return named
	return str(_dock._current_sheet.external_source_path).get_file().get_basename().to_pascal_case()


## A double-click on an inherited variable: a one-field question for the value this kind starts it at.
## It is written in `_init`, where GDScript puts a subclass's starting values, so the parent's own
## value is never touched.
func open_start_prompt(variable_name: String) -> void:
	var kinds: GDScript = load(CLASS_KINDS_PATH)
	var have: Dictionary = kinds.inherited_for(_dock._current_sheet)
	var seed_text: String = ""
	for variable: Dictionary in (have.get("variables", []) as Array):
		if str(variable["name"]) == variable_name:
			seed_text = str(variable["starts"]) if not str(variable["starts"]).is_empty() else str(variable["value"])
	var edit: LineEdit = LineEdit.new()
	edit.text = seed_text
	var body: VBoxContainer = EventSheetPopupUI.form_box()
	body.add_child(EventSheetPopupUI.form_row(variable_name, edit))
	var kind_text: String = own_class_text()
	_start_dialog = load(_dock.SMALL_PROMPT_PATH).open(_dock, {
		"title": EventSheetL10n.translate("Start %s at another value") % variable_name,
		"glyph": "i",
		"say": EventSheetL10n.translate("Written in _init: %s starts it here, %s keeps its own value.") % [
			kind_text, str(have.get("parent", ""))],
		"body": body,
		"main": EventSheetL10n.translate("Apply"),
		"on_main": func() -> void: apply_start(variable_name, edit.text.strip_edges()),
	})
	if edit.is_inside_tree():
		edit.grab_focus()
		edit.select_all()


## Writes the starting value, one undo step.
func apply_start(variable_name: String, value_text: String) -> void:
	if value_text.is_empty() or _dock._current_sheet == null:
		return
	var kinds: GDScript = load(CLASS_KINDS_PATH)
	var done: bool = _dock._perform_undoable_sheet_edit("Start Variable", func() -> bool:
		kinds.start_variable_at(_dock._current_sheet, variable_name, value_text)
		return true)
	if not done:
		return
	_dock._refresh_after_edit()
	_dock._mark_dirty(EventSheetL10n.translate("%s now starts %s at %s.") % [own_class_text(), variable_name, value_text])


## The class a sheet names, as the tab's menu reads it: its `class_name`, else the one its file
## declares in the project's class list, "" for a sheet that names none.
static func class_of_sheet(sheet: EventSheetResource) -> String:
	if sheet == null:
		return ""
	var named: String = sheet.custom_class_name.strip_edges()
	if not named.is_empty():
		return named
	var path: String = str(sheet.external_source_path)
	for info: Dictionary in ProjectSettings.get_global_class_list():
		if not path.is_empty() and str(info.get("path", "")) == path:
			return str(info.get("class", ""))
	return ""


## The tab menu's one item in the words the sheet reads in.
static func new_kind_text(class_text: String, familiar: bool) -> String:
	if familiar:
		return EventSheetL10n.translate("New kind of %s…") % class_text
	return EventSheetL10n.translate("New script extending %s…") % class_text


## A right-click on a sheet's tab: "New kind of <class>…" when the sheet names a class, so a kind can
## be made from the sheet that is open as well as from the FileSystem.
func open_tab_menu(tab_index: int) -> void:
	if tab_index < 0 or tab_index >= _dock._open_tabs.size():
		return
	var sheet: EventSheetResource = _dock._open_tabs[tab_index].get("sheet") as EventSheetResource
	var class_text: String = class_of_sheet(sheet)
	if class_text.is_empty():
		return
	var folder: String = str(sheet.external_source_path).get_base_dir() if not str(sheet.external_source_path).is_empty() \
		else str(_dock._open_tabs[tab_index].get("path", "res://")).get_base_dir()
	if _tab_menu == null:
		_tab_menu = PopupMenu.new()
		_tab_menu.id_pressed.connect(func(_id: int) -> void: _dock.new_kind_requested.emit(_tab_folder, _tab_class))
		_dock.add_child(_tab_menu)
	_tab_class = class_text
	_tab_folder = folder
	_tab_menu.clear()
	_tab_menu.add_item(new_kind_text(class_text, EventSheetWords.familiar_words_enabled()), 0)
	_tab_menu.reset_size()
	EventSheetWindowPlacement.popup_at(_tab_menu, EventSheetWindowPlacement.pointer_for(_tab_menu))


## A right-click on a row that names its own menu: today the inherited function's "Replace in <kind>".
func open_context_door(action: String, screen_position: Vector2) -> void:
	if not action.begins_with("inherited_function:"):
		return
	_replace_name = action.trim_prefix("inherited_function:")
	if _replace_menu == null:
		_replace_menu = PopupMenu.new()
		_replace_menu.id_pressed.connect(func(_id: int) -> void: replace_inherited_function(_replace_name))
		_dock.add_child(_replace_menu)
	_replace_menu.clear()
	var familiar: bool = EventSheetWords.familiar_words_enabled()
	var label: String = EventSheetL10n.translate("Replace in %s") if familiar else EventSheetL10n.translate("Override in %s")
	_replace_menu.add_item(label % own_class_text(), 0)
	_replace_menu.reset_size()
	EventSheetWindowPlacement.popup_at(_replace_menu, Vector2i(screen_position))


## "Replace in <kind>": a function event with the parent's name and parameters that already runs the
## parent's version first. A kind that has replaced it already is told so instead of getting a twin.
func replace_inherited_function(function_name: String) -> void:
	var kinds: GDScript = load(CLASS_KINDS_PATH)
	if kinds.own_function(_dock._current_sheet, function_name) != null:
		_dock._set_status(EventSheetL10n.translate("%s already replaces %s.") % [own_class_text(), function_name])
		return
	var have: Dictionary = kinds.inherited_for(_dock._current_sheet)
	var entry: Dictionary = {}
	for candidate: Dictionary in (have.get("functions", []) as Array):
		if str(candidate["name"]) == function_name:
			entry = candidate
	if entry.is_empty():
		return
	var done: bool = _dock._perform_undoable_sheet_edit("Replace Function", func() -> bool:
		_dock._current_sheet.functions.append(kinds.replace_function(entry))
		return true)
	if not done:
		return
	_dock._refresh_after_edit()
	_dock._mark_dirty(EventSheetL10n.translate("%s now replaces %s and runs the parent's version first.") % [
		own_class_text(), function_name])


## The variables of `sheet` that load from the class's own section of user://remembered.cfg (Save choice
## Auto or Load only) - the ones whose players' values a class rename leaves under the old name.
static func values_under_section(sheet: EventSheetResource) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for variable: Dictionary in load(SAVE_CHOICES_PATH).variables_of(sheet):
		if str(variable["choice"]) in ["auto", "load"]:
			names.append(str(variable["name"]))
	return names


## What a class rename does to values players already saved, in plain words.
static func class_left_behind_text(names: PackedStringArray, old_section: String) -> String:
	return EventSheetL10n.translate("Values players already saved for %s will not load after the rename: their save files keep them under %s.") % [
		", ".join(names), old_section]


## What Ctrl+Z reaches after a class rename: only this sheet's edit is an undo step. Other open tabs
## are rewritten in memory and left unsaved; closed files are written, each backed up first.
static func class_rename_note() -> String:
	return EventSheetL10n.translate("Ctrl+Z undoes it, except in a tab with unsaved changes.")


## Lists every file the class rename would change, with its count - the very walk the button runs,
## on throwaway copies. Once per open: retyping the name does not walk the project again.
func fill_class_rename_places(dialog: ConfirmationDialog, current: String) -> void:
	if not is_instance_valid(dialog):
		return
	load(_dock.SMALL_PROMPT_PATH).set_list(dialog, class_rename_places(current))


## One line per file the class rename changes, as [file, what is said about it].
func class_rename_places(current: String) -> Array:
	return load(CLASS_RENAME_EDITS_PATH).places(rename_class_across(current, current + "_", _sheets_in_memory(),
		_generated_paths(), EventSheetProjectFind.list_all_project_sheets(), false), unsaved_open_sheets())


## The sheets a class rename changes in memory: this one, under its own file, and unsaved_open_sheets().
func _sheets_in_memory() -> Dictionary:
	var held: Dictionary = unsaved_open_sheets()
	var own: PackedStringArray = _own_paths()
	if not own.is_empty():
		held[own[own.size() - 1]] = _dock._current_sheet
	return held


## Words the class-rename question to the name typed so far: the title asks it, the sentence says
## what it will do or why it cannot, and Rename is only pressable for a name it would accept.
func _sync_class_rename(current: String, typed: String) -> void:
	# The question frees itself once it closes; the reference outlives it.
	if not is_instance_valid(_rename_dialog):
		return
	var wanted: String = typed.strip_edges()
	var problem: String = ""
	if not wanted.is_empty() and not EventSheetIdentifierRules.is_valid(wanted):
		problem = EventSheetL10n.translate("\"%s\" cannot be a class name.") % wanted
	elif wanted != current and class_name_taken(wanted, class_name_own_paths()):
		problem = EventSheetL10n.translate("\"%s\" is already the name of another class.") % wanted
	elif wanted != current:
		problem = class_clash_line(current, wanted)
	var renaming: bool = problem.is_empty() and not wanted.is_empty() and wanted != current
	_rename_dialog.title = EventSheetL10n.translate("Rename %s to %s?") % [current, wanted] if renaming and not current.is_empty() \
		else EventSheetL10n.translate("Rename %s?") % current if not current.is_empty() \
		else EventSheetL10n.translate("Name this class?")
	(_rename_dialog.find_child("Say", true, false) as Label).text = problem if not problem.is_empty() \
		else EventSheetL10n.translate("%s will be the class name everywhere %s is used.") % [wanted, current] if renaming \
		else EventSheetL10n.translate("Type the new name; every place listed changes with it.")
	_rename_dialog.get_ok_button().disabled = not renaming


## What renaming this sheet's class would touch, as the sentence a rename dialog says before it
## writes anything. Every surface that offers the rename reads it here, so they cannot disagree.
func class_rename_reach_text() -> String:
	var current: String = _current_class_name()
	var said: String = rename_reach_text(rename_reach(current, _sheets_in_memory(), _generated_paths()))
	return load(CLASS_RENAME_EDITS_PATH).with_tabs_that_stay(said, rename_class_across(current, current + "_",
		unsaved_open_sheets(), PackedStringArray(), PackedStringArray(), false))


## The class name this sheet answers to now: the one its sheet records, else the one its file declares.
func _current_class_name() -> String:
	var current: String = _dock._current_sheet.custom_class_name.strip_edges()
	if current.is_empty():
		current = str(head_facts().get("class_name", ""))
	return current


## Renames the sheet's class to new_name_text and every use with it - the class line, this sheet's
## rows and every other sheet that names it. Every surface that changes the class name comes through
## here, so a relabel can never leave the old name behind in the rows that use it. False when nothing
## was renamed (an empty, invalid or taken name, or the name it already has).
##
## `action_name` and `also` let a dialog that changes more than the name make it ONE undo step:
## `also` runs inside the same edit, after the rename, so a single Ctrl+Z takes back both.
func apply_class_rename_to(new_name_text: String, action_name: String = "Rename Class",
		also: Callable = Callable()) -> bool:
	var new_name: String = new_name_text.strip_edges()
	if new_name.is_empty():
		return false
	if not EventSheetIdentifierRules.is_valid(new_name):
		_dock._set_status(EventSheetL10n.translate("\"%s\" cannot be a class name.") % new_name, true)
		return false
	var old_name: String = _current_class_name()
	if old_name == new_name:
		return false
	var own_paths: PackedStringArray = _own_paths()
	if class_name_taken(new_name, class_name_own_paths()):
		_dock._set_status(EventSheetL10n.translate("\"%s\" is already the name of another class.") % new_name, true)
		return false
	forget_class_scripts()
	var clash: String = class_clash_line(old_name, new_name)
	if not clash.is_empty():
		_dock._set_status(clash, true)
		return false
	# Every OTHER sheet that names the class. A file on disk - open in a clean tab or not - is written
	# inside this step, so Ctrl+Z puts it back; a tab with unsaved changes is renamed in memory.
	var elsewhere: Array[Dictionary] = []
	var file_edits: Dictionary = {}
	if not old_name.is_empty():
		var skip: PackedStringArray = own_paths.duplicate()
		skip.append_array(_generated_paths())
		var held: Dictionary = unsaved_open_sheets()
		var paths: PackedStringArray = EventSheetProjectFind.list_all_project_sheets()
		for open_path: Variant in EventSheetFindReferences.open_sheets_of(_dock):
			if not held.has(open_path) and not paths.has(str(open_path)):
				paths.append(str(open_path))
		elsewhere = rename_class_across(old_name, new_name, held, skip, paths, false)
		file_edits = load(CLASS_RENAME_EDITS_PATH).of(elsewhere, old_name, new_name)
	var written: bool = _dock._perform_undoable_sheet_edit(action_name, func() -> bool:
		write_head_line(EventSheetHeadBands.BAND_NAME, new_name)
		_dock._current_sheet.custom_class_name = new_name
		if not old_name.is_empty():
			EventSheetRefactor.rename_class(_dock._current_sheet, old_name, new_name)
		if also.is_valid():
			also.call()
		return true
	, file_edits)
	if not written:
		return false
	for entry: Dictionary in elsewhere:
		if bool(entry.get("open", false)):
			var live: EventSheetResource = unsaved_open_sheets().get(str(entry.get("path", ""))) as EventSheetResource
			if live != null:
				EventSheetRefactor.rename_class(live, old_name, new_name)
	mark_open_tabs_unsaved(elsewhere)
	_dock._refresh_after_edit()
	_dock._refresh_title_strip()
	var said: String = EventSheetL10n.translate("Named this class %s.") % new_name
	if not old_name.is_empty():
		said = EventSheetL10n.translate("Renamed %s to %s.") % [old_name, new_name]
	_dock._mark_dirty(said + class_rename_elsewhere_text(old_name, elsewhere))
	return true


## The open tabs that hold changes not yet saved, {path: sheet}: the ones a rename leaves in memory.
func unsaved_open_sheets() -> Dictionary:
	var held: Dictionary = {}
	var open_sheets: Dictionary = EventSheetFindReferences.open_sheets_of(_dock)
	for path: Variant in open_sheets:
		if _dock._external_watcher.held_unsaved(str(path)) and open_sheets[path] != _dock._current_sheet:
			held[path] = open_sheets[path]
	return held


## What the status line adds after a class rename: the other files it rewrote, each with its count,
## and - said apart, because it is the part that broke something - any file it could not save.
static func class_rename_elsewhere_text(old_name: String, elsewhere: Array[Dictionary]) -> String:
	var touched: PackedStringArray = PackedStringArray()
	var failed: PackedStringArray = PackedStringArray()
	for entry: Dictionary in elsewhere:
		var file: String = str(entry.get("path", "")).get_file()
		if bool(entry.get("saved", true)):
			touched.append("%s (%d)" % [file, int(entry.get("count", 0))])
		else:
			failed.append(file)
	var text: String = "" if touched.is_empty() else " (%s)" % ", ".join(touched)
	if not failed.is_empty():
		text += " " + EventSheetL10n.translate("Could not save %s - still says %s.") % [
			", ".join(failed), old_name]
	return text


## This sheet's own files: the tab path and, for a sheet opened from a `.gd`, that file. The rename
## of their class line is the undoable edit itself, so the project walk leaves them alone.
func _own_paths() -> PackedStringArray:
	var own: PackedStringArray = PackedStringArray()
	if not str(_dock._current_sheet_path).is_empty():
		own.append(str(_dock._current_sheet_path))
	if not _dock._current_sheet.external_source_path.is_empty():
		own.append(_dock._current_sheet.external_source_path)
	return own


## The files whose `class_name` is this sheet's own, so a name one of them declares is no clash:
## its own files plus, for a `.tres` sheet, the script it compiles to - which still declares the OLD
## name until the next compile, so renaming A to B and straight back to A is not a clash with anybody.
func class_name_own_paths() -> PackedStringArray:
	var own: PackedStringArray = _own_paths()
	own.append_array(_generated_paths())
	return own


## The script a `.tres` sheet compiles to. It is this sheet's own output, not a sheet that uses the
## class, so neither the count nor the walk treats it as one - the next compile rewrites it anyway.
func _generated_paths() -> PackedStringArray:
	var generated: PackedStringArray = PackedStringArray()
	if _dock._current_sheet.external_source_path.is_empty() \
			and not _dock._current_sheet.resource_path.is_empty():
		var output: String = EventSheetSheetDiff.saved_path_for(_dock._current_sheet)
		if not output.is_empty():
			generated.append(output)
	return generated


## Marks each open tab the class rename rewrote in memory as unsaved, so its new text is saved with
## the tab rather than lost when it closes.
func mark_open_tabs_unsaved(elsewhere: Array[Dictionary]) -> void:
	var open_sheets: Dictionary = EventSheetFindReferences.open_sheets_of(_dock)
	var changed: bool = false
	for entry: Dictionary in elsewhere:
		if not bool(entry.get("open", false)):
			continue
		var sheet: EventSheetResource = open_sheets.get(str(entry.get("path", ""))) as EventSheetResource
		for tab_index: int in range(_dock._open_tabs.size()):
			if _dock._open_tabs[tab_index].get("sheet") == sheet and sheet != null:
				_dock._open_tabs[tab_index]["dirty"] = true
				changed = true
	if changed:
		_dock._refresh_tab_bar()


## The `@icon` band's swatch: a file dialog filtered to images, writing the annotation.
func open_icon_dialog() -> void:
	EventSheetPopupUI.browse_file(_dock, ["*.svg, *.png, *.webp"], func(path: String) -> void:
		apply_band_value(EventSheetHeadBands.BAND_ICON, path))


## The `@tool` band's switch: the annotation goes in or comes out, in one undo step.
func toggle_tool_mode() -> void:
	var switching_on: bool = not _dock._current_sheet.tool_mode
	apply_band_value(EventSheetHeadBands.BAND_TOOL, "true" if switching_on else "false")


## True while the sheet could still gain one of the lines "+ add" offers.
func has_lines_to_add() -> bool:
	if _dock._current_sheet == null:
		return false
	return not EventSheetHeadBands.addable(head_facts()).is_empty()


## "+ add" under the stack (or the canvas menu's "Add to Class Head…" under a quiet class head): only
## the lines this sheet could have and does not.
func open_add_menu() -> void:
	_add_offers = EventSheetHeadBands.addable(head_facts())
	if _add_offers.is_empty():
		return
	if _add_menu == null:
		_add_menu = PopupMenu.new()
		_add_menu.id_pressed.connect(_on_add_menu_pressed)
		_dock.add_child(_add_menu)
	_add_menu.clear()
	for index: int in range(_add_offers.size()):
		_add_menu.add_item(EventSheetHeadBands.add_label(_add_offers[index]), index)
	_add_menu.reset_size()
	EventSheetWindowPlacement.popup_at(_add_menu, Vector2i(_dock.get_screen_position() + _dock.size * 0.5))


func _on_add_menu_pressed(index: int) -> void:
	if index < 0 or index >= _add_offers.size():
		return
	handle(_add_offers[index])


## What a click on a behaviour's or a global's name offers: the form it was made with, reopened with
## its answers filled in, the same file in Godot's own script editor, or the file shown where it lives
## in the FileSystem dock.
func open_file_options() -> void:
	var path: String = str(_dock._current_sheet.external_source_path)
	if path.is_empty():
		return
	if _file_menu == null:
		_file_menu = PopupMenu.new()
		_file_menu.id_pressed.connect(func(id: int) -> void:
			if id == 2:
				_dock._new_addon_panel.open_settings(str(_dock._current_sheet.external_source_path))
			elif id == 0:
				_dock._preview_glue._open_generated_in_godot()
			else:
				browse_to_scene(str(_dock._current_sheet.external_source_path)))
		_dock.add_child(_file_menu)
	_file_menu.clear()
	_file_menu.add_item(EventSheetL10n.translate("Global settings…") if EventSheetViewportRowBuilder.is_autoload(_dock._current_sheet)
		else EventSheetL10n.translate("Behaviour settings…"), 2)
	_file_menu.add_item(EventSheetL10n.translate("Open in the script editor"), 0)
	_file_menu.add_item(EventSheetL10n.translate("Show in FileSystem"), 1)
	if _dock.is_inside_tree():
		_file_menu.reset_size()
		EventSheetWindowPlacement.popup_at(_file_menu, Vector2i(_dock.get_screen_position() + _dock.get_local_mouse_position()))


## A one-field prompt for a band whose value is free text (the description). Kept here rather than
## in the Sheet Type dialog so "+ add ▸ description" answers where it was asked.
func _prompt_for_text(band_kind: String, label_text: String, seed_text: String) -> void:
	_text_band = band_kind
	if _text_dialog == null:
		var parts: Dictionary = EventSheetPopupUI.panel_window("", Vector2i.ZERO, _dock, "OK",
			func() -> void: apply_band_value(_text_band, _text_edit.text), true)
		_text_dialog = parts["window"]
		_text_edit = LineEdit.new()
		(parts["box"] as VBoxContainer).add_child(EventSheetPopupUI.form_row("Text", _text_edit))
	_text_dialog.title = label_text
	_text_edit.text = seed_text
	EventSheetPopupUI.popup_fitted(_text_dialog, Vector2i(460, 0))
	_text_edit.grab_focus()


## Writes one band's line and the sheet field that mirrors it, in one undo step. The sheet field
## exists because a `.tres` sheet has no prelude text of its own - the compiler writes those lines
## from the fields - so both are kept in step and neither can go stale.
func apply_band_value(band_kind: String, new_value: String) -> void:
	if _dock._current_sheet == null:
		return
	var written: bool = _dock._perform_undoable_sheet_edit("Edit Sheet Head", func() -> bool:
		return write_head_line(band_kind, new_value)
	)
	if not written:
		return
	_dock._refresh_after_edit()
	_dock._refresh_title_strip()
	_dock._mark_dirty(head_status_text(band_kind, new_value))


## What the status line says after a band was written - one sentence per band, so the reader is told
## which line of the file just changed.
static func head_status_text(band_kind: String, new_value: String) -> String:
	match band_kind:
		EventSheetHeadBands.BAND_ICON:
			return EventSheetL10n.translate("Icon set to %s.") % new_value
		EventSheetHeadBands.BAND_TOOL:
			return EventSheetL10n.translate("This sheet runs in the editor too.") if new_value == "true" \
				else EventSheetL10n.translate("This sheet no longer runs in the editor.")
		EventSheetHeadBands.BAND_DESCRIPTION:
			return EventSheetL10n.translate("Description updated.")
		EventSheetHeadBands.BAND_EXTENDS:
			return EventSheetL10n.translate("This sheet now extends %s.") % new_value
		EventSheetHeadBands.BAND_NAME:
			return EventSheetL10n.translate("Renamed to %s.") % new_value
	return EventSheetL10n.translate("Sheet head updated.")


## Writes one band's line into the sheet - the prelude row it lives in for a `.gd` sheet, the
## matching field for both. Runs INSIDE the undo funnel, and re-reads the live sheet rather than
## holding a row from before the edit.
func write_head_line(band_kind: String, new_value: String) -> bool:
	var sheet: EventSheetResource = _dock._current_sheet
	if sheet == null:
		return false
	match band_kind:
		EventSheetHeadBands.BAND_NAME:
			sheet.custom_class_name = new_value.strip_edges()
		EventSheetHeadBands.BAND_EXTENDS:
			sheet.host_class = new_value.strip_edges()
		EventSheetHeadBands.BAND_ICON:
			sheet.custom_class_icon = new_value.strip_edges()
		EventSheetHeadBands.BAND_TOOL:
			sheet.tool_mode = new_value == "true"
		EventSheetHeadBands.BAND_DESCRIPTION:
			# One home: the text the head's card shows is changed where it stands. The field holds the block right
			# under `extends` too, and there the band is the block's first line.
			var shown: String = description_text()
			if shown.is_empty() or not _described_by_field(shown):
				# Its `@tutorial` and other `@` lines are in no one-line field, so they stay below the new words.
				return new_value.strip_edges() != description_words() and write_description("\n".join([new_value] \
					+ Array(shown.split("\n")).filter(func(line: String) -> bool: return line.strip_edges().begins_with("@"))))
			sheet.class_description = EventSheetHeadBands.replace_description_line(sheet.class_description, new_value)
			if EventSheetHeadBands.description_place(EventSheetHeadBands.prelude_text(sheet)) == Vector2i.ZERO:
				return true
	var target: RawCodeRow = _prelude_row_for(sheet, band_kind)
	if target == null:
		return true
	var rewritten: String = rewrite_prelude(target.code, band_kind, new_value)
	if rewritten == target.code:
		return true
	# A block that was that one line goes with it, or it would leave an empty line behind.
	if rewritten.is_empty() and not target.code.contains("\n"):
		sheet.events.erase(target)
	target.code = rewritten
	return true


## The description as its one-line fields open with it: every word of it, the words the name's card shows,
## but only the first line of a block right under `extends`.
func description_words() -> String:
	var said: String = description_text()
	if _described_by_field(said):
		return EventSheetHeadBands.description_line(said)
	return " ".join(Array(said.split("\n")).map(func(line: String) -> String: return line.strip_edges()) \
		.filter(func(line: String) -> bool: return not line.is_empty() and not line.begins_with("@")))


## The whole class description, one line per line of the file.
func description_text() -> String:
	return str(head_facts()["description"])


## True when `said` is the description the sheet's own field holds: the `##` block right under `extends`, or
## that of a sheet that is no script.
func _described_by_field(said: String) -> bool:
	return EventSheetHeadBands.description_line(said) \
		== EventSheetHeadBands.description_line(_dock._current_sheet.class_description)


## Writes the whole description where it stands: the comment row or the `##` block among the script's first
## lines, else the sheet's field, whose other lines stay. "" takes it out. False when it says that already.
func write_description(words: String) -> bool:
	var sheet: EventSheetResource = _dock._current_sheet
	var said: String = description_text()
	if words.strip_edges() == said:
		return false
	var note: CommentRow = head_facts()["description_note"] as CommentRow
	if note != null:
		return write_description_note(sheet, note, words)
	if said.is_empty() and _add_description(sheet, words):
		return true
	var held: PackedStringArray = sheet.class_description.split("\n")
	var size: int = 0 if said.is_empty() else said.split("\n").size()
	for first: int in range(held.size()):
		if "\n".join(held.slice(first, first + size)).strip_edges() == said:
			sheet.class_description = "\n".join(held.slice(0, first) + PackedStringArray([words.strip_edges()]) + held.slice(first + size)).strip_edges()
			break
	var place: Vector2i = EventSheetHeadBands.description_place(EventSheetHeadBands.prelude_text(sheet))
	if place == Vector2i.ZERO or said.is_empty():
		return true
	var at: int = 0
	for entry: Resource in sheet.events.slice(0, sheet.events.find(EventSheetHeadBands.prelude_rows(sheet)[-1]) + 1):
		if entry is CommentRow:
			at += 1
			continue
		var kept: PackedStringArray = PackedStringArray()
		for line: String in (entry as RawCodeRow).code.split("\n"):
			if at == place.x and not words.strip_edges().is_empty():
				kept.append_array(_description_lines(words))
			if at < place.x or at >= place.y:
				kept.append(line)
			at += 1
		(entry as RawCodeRow).code = "\n".join(kept)
		if kept.is_empty():
			sheet.events.erase(entry)
	return true


static func _description_lines(words: String) -> PackedStringArray:
	return PackedStringArray(Array(words.strip_edges().split("\n")).map(
		func(line: String) -> String: return "##" if line.is_empty() else "## " + line))


## Writes the first description of a script without its own `extends` line, above `class_name` or as the first
## line. False for any other sheet, whose save writes the field under `extends`.
func _add_description(sheet: EventSheetResource, words: String) -> bool:
	var named: RawCodeRow = null
	for entry: Variant in sheet.events:
		var raw: RawCodeRow = entry as RawCodeRow
		# An inner class's line is indented, and one inside a text stands below three quotes.
		var above: PackedStringArray = PackedStringArray() if raw == null else ("\n" + raw.code).split("\nextends ")
		if above.size() > 1 and not above[0].contains("\"\"\"") and not above[0].contains("'''"):
			return false
		if raw != null and named == null and _block_carries(raw.code, EventSheetHeadBands.BAND_NAME):
			named = raw
	if sheet.external_source_path.is_empty():
		return false
	var written: String = "\n".join(_description_lines(words))
	if named != null:
		named.code = "\n".join(_insert_head_line(named.code.split("\n"), EventSheetHeadBands.BAND_DESCRIPTION, written))
		return true
	var first: RawCodeRow = RawCodeRow.new()
	first.code = written + "\n"
	sheet.events.insert(0, first)
	return true


## Writes the class description into the comment row the script keeps it in, or takes that row out for "" and
## leaves the empty lines above it. Always true.
static func write_description_note(sheet: EventSheetResource, note: CommentRow, words: String) -> bool:
	note.text = words.strip_edges()
	if note.text.is_empty():
		var at: int = sheet.events.find(note)
		sheet.events.remove_at(at)
		if note.blank_lines_before > 0:
			var gap: RawCodeRow = RawCodeRow.new()
			gap.code = "\n".repeat(note.blank_lines_before - 1)
			sheet.events.insert(at, gap)
	return true


## The prelude row a band's line lives in: the one already carrying that line, else the identity row
## (the block with `class_name` / `extends`), else the first block of scaffolding. null when this
## sheet has no prelude text at all, which is a `.tres` sheet - its fields are the whole answer.
func _prelude_row_for(sheet: EventSheetResource, band_kind: String) -> RawCodeRow:
	var identity: RawCodeRow = null
	var rows: Array[RawCodeRow] = EventSheetHeadBands.prelude_rows(sheet)
	for raw: RawCodeRow in rows:
		if _block_carries(raw.code, band_kind):
			return raw
		if identity == null and (raw.code.contains("class_name ") or raw.code.contains("extends ")):
			identity = raw
	return identity if identity != null or rows.is_empty() else rows[0]


## True when this block of prelude text already carries the line a band stands for.
static func _block_carries(code: String, band_kind: String) -> bool:
	for raw_line: String in code.split("\n"):
		if EventSheetHeadBands.line_is(raw_line.strip_edges(), band_kind):
			return true
	return false


## One block of prelude text with one band's line written into it: replaced where it is there,
## inserted where GDScript wants it when it is not, removed when the new value is empty (or "false"
## for the `@tool` switch). PURE - the whole head-writing contract, testable without a dock.
static func rewrite_prelude(code: String, band_kind: String, new_value: String) -> String:
	var wanted: String = EventSheetHeadBands.line_text(band_kind, new_value)
	var lines: PackedStringArray = code.split("\n")
	var kept: PackedStringArray = PackedStringArray()
	var replaced: bool = false
	for line: String in lines:
		# ONE line is written: the FIRST the band matches. Every later one is left exactly as it was,
		# because the band never stood for it - a `##` block of several lines is several lines of
		# prose, and dropping the ones the band does not show rewrote a hand-written file behind its
		# author's back, which is the one thing the lossless rule forbids.
		if replaced or not EventSheetHeadBands.line_is(line.strip_edges(), band_kind):
			kept.append(line)
			continue
		replaced = true
		if wanted.is_empty():
			continue  # the line goes away
		kept.append(wanted)
	if wanted.is_empty() or replaced:
		return "\n".join(kept)
	return "\n".join(_insert_head_line(kept, band_kind, wanted))


## Where a line GDScript has rules about goes when the file does not have it yet: `@tool` opens the
## file, `@icon` and the `##` description sit directly above `class_name`, and `class_name` sits
## directly above `extends`.
static func _insert_head_line(lines: PackedStringArray, band_kind: String, wanted: String) -> PackedStringArray:
	var at: int = lines.size()
	match band_kind:
		EventSheetHeadBands.BAND_TOOL:
			at = 0
			while at < lines.size() and lines[at].strip_edges().begins_with("#"):
				at += 1
		EventSheetHeadBands.BAND_NAME:
			at = _index_of_line(lines, EventSheetHeadBands.BAND_EXTENDS, lines.size())
		_:
			at = _index_of_line(lines, EventSheetHeadBands.BAND_NAME,
				_index_of_line(lines, EventSheetHeadBands.BAND_EXTENDS, lines.size()))
	var out: PackedStringArray = PackedStringArray()
	for index: int in range(lines.size()):
		if index == at:
			out.append(wanted)
		out.append(lines[index])
	if at >= lines.size():
		out.append(wanted)
	return out


## The index of the line a band stands for, or `fallback` when the block has no such line.
static func _index_of_line(lines: PackedStringArray, band_kind: String, fallback: int) -> int:
	for index: int in range(lines.size()):
		if EventSheetHeadBands.line_is(lines[index].strip_edges(), band_kind):
			return index
	return fallback


## What the open sheet's head says now - class name, extends, icon, @tool, description, file - read
## the way the bands read it, so every surface that shows one of those lines shows the same value.
func head_facts() -> Dictionary:
	return EventSheetHeadBands.facts(_dock._current_sheet, EventSheetHeadBands.prelude_text(_dock._current_sheet))

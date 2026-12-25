@tool
class_name EventSheetSaveStudio
extends RefCounted
# Saving Your Game (Tools menu, "Save Studio"), three tabs: What Gets Saved (one Save and Load choice
# per variable, which compiler/save_choices.gd turns into code), Save File (the Save System node's own
# settings, on the scene the SaveSystem autoload names) and Save Slots (the files in user:// and what
# each holds, or what the selected node or a bundled pack would save). Everything shown is read through
# the shipping code - the Save System's backends and Godot's ConfigFile - so the window cannot drift
# from what a game really writes. Which step writes which file, and the files a game keeps apart from
# the slots, are a Manual page, opened by the documentation button on the first tab.
#
# A script that still carries the code an older Remember Between Runs wrote shows those variables as
# the older style, with Update to Auto: one undo step, the same file and keys.
#
# The seam this window teaches: a node joins a save by exposing `save_state() -> Dictionary` and
# `load_state(state: Dictionary)`. No base class, no registration - the Save System duck-types it.

const SAVE_SYSTEM_SCRIPT: String = "res://eventsheet_addons/save_system/save_system_addon.gd"
const SAVE_AUTOLOAD: String = "SaveSystem"
## Where the Save System keeps the snapshot of every node in its persist group, keyed by node path.
const PERSIST_KEY: String = "__persist"
## The key the Save System stores a slot's card under (the load menu's header).
const CARD_KEY: String = "__card"
## Where "Keep them in a scene" puts the Save System node when the autoload is a bare script.
const SETTINGS_SCENE: String = "res://save_system.tscn"
const AUTOLOAD_GUARD_PATH: String = "res://addons/eventsheet/editor/dock/autoload_guard.gd"
const FORMATS: PackedStringArray = ["config", "json", "binary", "csv", "ini", "xml"]
const FORMAT_EXTENSIONS: Dictionary = {"config": ".cfg", "json": ".json", "binary": ".sav", "csv": ".csv", "ini": ".ini", "xml": ".xml"}
## The Save System properties this window reads: its node's own, so the Inspector shows the same.
const SETTINGS: PackedStringArray = ["format", "file_pattern", "save_directory", "encryption_key",
	"backup_count", "autosave_interval", "section"]
## One object's everyday values: what a format preview writes, so every format shows the same save.
const SAMPLE_STATE: Dictionary = {"health": 3, "coins": 42, "position": Vector2(120, 64)}
## The pack's Open Save Folder row, as the picker files it - what "For your players" hides.
const OPEN_FOLDER_PROVIDER: String = "SaveSystemAddon"
const OPEN_FOLDER_ACE: String = "method:open_save_folder"
const SMALL_PROMPT_PATH: String = "res://addons/eventsheet/editor/small_prompt.gd"
const SAVE_CHOICES := preload("res://addons/eventforge/compiler/save_choices.gd")
const NativeVariableMarks := preload("res://addons/eventsheet/editor/interaction/native_variable_marks.gd")
## The Save and Load choices in their order; "" is Never, which stores nothing.
const SAVE_CHOICE_ORDER: PackedStringArray = ["", "auto", "load", "save", "manual"]
## What an older version wrote for Remember Between Runs: its load and store functions, and the boot
## member that runs them.
const OLDER_STYLE: PackedStringArray = ["_ef_recall_remembered", "_ef_store_remembered", "__ef_remember_boot"]

## The Manual page, and its section, that the documentation button opens.
const MANUAL_PAGE: String = "guide:GUIDE-USING-THE-SAVE-STUDIO"
const MANUAL_SECTION: String = "6-where-each-step-is-kept"

var _dock: Control = null
var _window: AcceptDialog = null
var _tabs: TabContainer = null
var _settings: Dictionary = {}

# What Gets Saved.
var _object: OptionButton = null
var _update: Button = null
var _manual: Button = null
var _variables: Tree = null
var _nothing: Label = null
var _choice_menu: PopupMenu = null
var _choosing: String = ""

# Save File.
var _missing: VBoxContainer = null
var _file_side: VBoxContainer = null
var _reason: Label = null
var _scene_button: Button = null
var _format_pick: OptionButton = null
var _folder: LineEdit = null
var _folder_button: Button = null
var _key: LineEdit = null
var _backups: SpinBox = null
var _autosave: SpinBox = null
var _undo_note: Label = null

# Save Slots.
var _slots: Tree = null
var _no_slots: Label = null
var _slot_menu: PopupMenu = null
var _copy: Button = null
var _delete: Button = null
var _heading: Label = null
var _as_text: CheckBox = null
var _values: Tree = null
var _no_values: Label = null
var _raw: CodeEdit = null
var _packs: PackedStringArray = PackedStringArray()
var _others_folded: bool = true


func init(dock: Control) -> void:
	_dock = dock


## What each format is and when it is the right one - the line the open list shows on hover. Each
## sentence is written out inside its translate() call so the translation harvest finds it.
static func format_description(fmt: String) -> String:
	match fmt:
		"config":
			return EventSheetL10n.translate("Godot's ConfigFile: plain text, one section per object. Readable and easy to fix by hand. The default, good for most games.")
		"json":
			return EventSheetL10n.translate("Plain text that almost every tool and website can read. Good when a server, a website or another program reads the saves too.")
		"binary":
			return EventSheetL10n.translate("Godot's compact binary form. Smallest and fastest; not readable in a text editor. Good for big saves (open worlds, many objects).")
		"csv":
			return EventSheetL10n.translate("One row per value, which opens in a spreadsheet. Good for checking balance numbers in a spreadsheet.")
		"ini":
			return EventSheetL10n.translate("The classic settings-file layout, readable by many older tools. Good when modders expect a familiar file.")
		"xml":
			return EventSheetL10n.translate("Tagged text that many tools can check against a schema. Good when another tool needs to validate the file.")
	return ""


## A format's name as the dropdown shows it, with the ending its files get: "JSON (.json)".
static func format_label(fmt: String) -> String:
	var words: String = fmt.to_upper()
	if fmt == "config":
		words = EventSheetL10n.translate("Godot settings file")
	elif fmt == "binary":
		words = EventSheetL10n.translate("Binary")
	return "%s (%s)" % [words, FORMAT_EXTENSIONS.get(fmt, "")]


func open() -> void:
	if _window == null:
		_build_window()
	_packs = EventSheets.save_capable_scripts()
	_load_settings()
	_refresh_what()
	# The window starts on a slot, not on the head of what is not in a file.
	if _chosen().get("key", "") == "others":
		_slots.deselect_all()
	_refresh_slots()
	EventSheetWindowPlacement.popup_centered(_window, Vector2i(EventSheetPalette.scaled(740), EventSheetPalette.scaled(440)))


# ── Window construction ─────────────────────────────────────────────────────────────


func _build_window() -> void:
	_window = AcceptDialog.new()
	_window.title = EventSheetL10n.translate("Saving Your Game")
	_window.ok_button_text = EventSheetL10n.translate("Close")
	_window.visible = false
	# Not exclusive: the sheet and the Manual stay usable beside it.
	_window.exclusive = false
	_tabs = TabContainer.new()
	for page: Array in [[EventSheetL10n.translate("What Gets Saved"), _build_what_tab()],
			[EventSheetL10n.translate("Save File"), _build_file_tab()],
			[EventSheetL10n.translate("Save Slots"), _build_slots_tab()]]:
		_tabs.add_child(page[1])
		_tabs.set_tab_title(_tabs.get_tab_count() - 1, str(page[0]))
	_window.add_child(_tabs)
	_dock.add_child(_window)
	# Coming back to the window: an undo or a choice made from the sheet, or new slots a game run wrote.
	_window.focus_entered.connect(func() -> void:
		_refresh_what()
		_refresh_slots())


static func _muted(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = EventSheetPalette.scaled_f(200.0)
	return label


static func _button(text: String, pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(pressed)
	return button


## A button that is only an icon: its words are its tooltip and its name for a screen reader.
static func _icon_button(icon_name: String, words: String, pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.flat = true
	button.icon = EventSheetEditorIcons.icon(icon_name)
	button.tooltip_text = words
	button.accessibility_name = words
	button.pressed.connect(pressed)
	return button


## True for the two ways a keyboard asks for a list's menu: the Menu key and Shift+F10.
static func _asks_for_menu(event: InputEvent) -> bool:
	var key: InputEventKey = event as InputEventKey
	return key != null and key.pressed and not key.echo \
		and (key.keycode == KEY_MENU or (key.keycode == KEY_F10 and key.shift_pressed))


# ── Save File: the Save System node's own settings ──────────────────────────────────


func _build_file_tab() -> Control:
	var page: VBoxContainer = EventSheetPopupUI.form_box()
	_missing = EventSheetPopupUI.form_box()
	_missing.add_child(_muted(EventSheetL10n.translate("The Save System pack is not installed.")))
	var library: Button = _button(EventSheetL10n.translate("Open the Behaviour Library"), func() -> void:
		_window.hide()
		_dock.open_library_pack("save_system"))
	library.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_missing.add_child(library)
	page.add_child(_missing)
	_file_side = EventSheetPopupUI.form_box()
	page.add_child(_file_side)
	_reason = _muted("")
	_file_side.add_child(_reason)
	_scene_button = _button(EventSheetL10n.translate("Keep Them in a Scene"), _keep_settings_in_scene)
	_scene_button.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("Saves the Save System node as save_system.tscn and points the SaveSystem global at it, so its settings can change here and in the Inspector."))
	_scene_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_file_side.add_child(_scene_button)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	_file_side.add_child(grid)
	_format_pick = OptionButton.new()
	for fmt: String in FORMATS:
		EventSheetPopupUI.add_described_item(_format_pick, format_label(fmt), format_description(fmt), fmt)
	_format_pick.item_selected.connect(func(index: int) -> void: _choose_format(str(_format_pick.get_item_metadata(index))))
	_field(grid, EventSheetL10n.translate("Format:"), _format_pick, "")
	_folder = LineEdit.new()
	_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_folder_button = _icon_button("Folder", EventSheetL10n.translate("Choose a Folder"), _browse_folder)
	var folder_row: HBoxContainer = HBoxContainer.new()
	folder_row.add_child(_folder)
	folder_row.add_child(_folder_button)
	var folder_help: String = EventSheetL10n.translate("Where save files go. user:// is the player's own data folder.")
	_folder.tooltip_text = folder_help
	_field(grid, EventSheetL10n.translate("Folder:"), folder_row, folder_help)
	_key = LineEdit.new()
	_key.placeholder_text = EventSheetL10n.translate("None, so players can read the file")
	_field(grid, EventSheetL10n.translate("Encryption key:"), _key,
		EventSheetL10n.translate("Optional. With a key, the file is encrypted, so players cannot read or edit it in a text editor."))
	_backups = _counter(50.0, 1.0)
	_field(grid, EventSheetL10n.translate("Backups:"), _backups,
		EventSheetL10n.translate("How many older copies of each slot to keep, for Restore Slot From Backup."))
	_autosave = _counter(600.0, 1.0)
	_autosave.suffix = EventSheetL10n.translate("s (0 is off)")
	_field(grid, EventSheetL10n.translate("Autosave every:"), _autosave,
		EventSheetL10n.translate("Save by itself every few seconds. 0 means only when your events say Save Game."))
	# A typed setting is written when it is submitted or left; a number as soon as it changes.
	for typed: Array in [[_folder, "save_directory"], [_key, "encryption_key"]]:
		var edit: LineEdit = typed[0]
		edit.text_submitted.connect(func(_text: String) -> void: _write_field(typed[1], edit.text.strip_edges()))
		edit.focus_exited.connect(func() -> void: _write_field(typed[1], edit.text.strip_edges()))
	for counted: Array in [[_backups, "backup_count"], [_autosave, "autosave_interval"]]:
		(counted[0] as SpinBox).value_changed.connect(func(value: float) -> void: _write_field(counted[1], value))
	_undo_note = _muted("")
	_file_side.add_child(_undo_note)
	return page


static func _counter(most: float, step: float) -> SpinBox:
	var box: SpinBox = SpinBox.new()
	box.max_value = most
	box.step = step
	box.allow_greater = true
	return box


## One named field of the Save File grid; its help is the tooltip of the name and of the field.
static func _field(grid: GridContainer, words: String, field: Control, help: String) -> void:
	var label: Label = Label.new()
	label.text = words
	if not help.is_empty():
		label.tooltip_text = EventSheetPopupUI.wrapped_tooltip(help)
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		if field.tooltip_text.is_empty():
			field.tooltip_text = label.tooltip_text
	field.accessibility_name = words.trim_suffix(":")
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(label)
	grid.add_child(field)


## The folder button: a folder inside the player's data folder, written like a typed one.
func _browse_folder() -> void:
	var browser: EditorFileDialog = EditorFileDialog.new()
	browser.file_mode = EditorFileDialog.FILE_MODE_OPEN_DIR
	browser.access = EditorFileDialog.ACCESS_USERDATA
	browser.title = EventSheetL10n.translate("Choose a Folder")
	browser.dir_selected.connect(func(path: String) -> void:
		_folder.text = path
		_write_field("save_directory", path)
		browser.queue_free())
	browser.canceled.connect(browser.queue_free)
	_window.add_child(browser)
	EventSheetWindowPlacement.popup_centered_ratio(browser, 0.5)


## Where the Save System's settings live: the scene the SaveSystem autoload names, or "" when the
## autoload is a bare script or is not registered at all.
static func settings_scene(autoload_value: String) -> String:
	var path: String = autoload_value.trim_prefix("*")
	return path if path.get_extension() in ["tscn", "scn"] else ""


## The settings as the game will run them: the pack script's defaults, overlaid by whatever the
## scene's root node changes. Read off the scene's state, so nothing is instantiated to ask.
## `pack_script` is the Save System's script, a parameter so a project without the pack can be asked.
static func read_settings(scene_path: String, pack_script: String = SAVE_SYSTEM_SCRIPT) -> Dictionary:
	var values: Dictionary = {}
	var pack: Script = load(pack_script) as Script if ResourceLoader.exists(pack_script) else null
	# Without the pack there is no default to read, and a setting left out falls back to the studio's
	# own (save_{slot}.cfg in user://). Written as null instead, the first project with no packs - the
	# Quick start's two folders - opened this window on a script error and a search of "<null>".
	if pack != null:
		for property: String in SETTINGS:
			values[property] = pack.get_property_default_value(property)
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return values
	var state: SceneState = (ResourceLoader.load(scene_path, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene).get_state()
	for index: int in range(state.get_node_property_count(0)):
		if SETTINGS.has(str(state.get_node_property_name(0, index))):
			values[str(state.get_node_property_name(0, index))] = state.get_node_property_value(0, index)
	return values


## Writes one setting onto the scene's root node and saves the scene. Returns the save's error.
static func write_setting(scene_path: String, property: String, value: Variant) -> Error:
	var scene: PackedScene = ResourceLoader.load(scene_path, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	if scene == null:
		return ERR_FILE_NOT_FOUND
	var node: Node = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	node.set(property, value)
	var packed: Error = scene.pack(node)
	node.free()
	return packed if packed != OK else ResourceSaver.save(scene, scene_path)


## Saves the Save System node as a scene and points the SaveSystem global at it - the way Godot keeps
## a node's settings, so they change here and in its Inspector alike. Returns "" or the problem.
static func make_settings_scene(scene_path: String, global_name: String = SAVE_AUTOLOAD) -> String:
	# A file of that name may be the reader's own: it is never written over. One this button made
	# earlier, and already running as the global, needs nothing.
	if FileAccess.file_exists(scene_path):
		if str(ProjectSettings.get_setting("autoload/%s" % SAVE_AUTOLOAD, "")) == "*%s" % scene_path:
			return ""
		return EventSheetL10n.translate("%s already exists, so nothing was changed. Rename or delete that file, or point the SaveSystem global at it yourself in Project Settings > Globals.") % scene_path
	# A global of that name that loads something else is the reader's: it is never re-pointed.
	var guard: GDScript = load(AUTOLOAD_GUARD_PATH)
	var held: String = guard.held_elsewhere(global_name, scene_path)
	if not held.is_empty():
		return guard.clash_words(global_name, held)
	var node: Node = Node.new()
	node.name = global_name
	node.set_script(load(SAVE_SYSTEM_SCRIPT))
	var scene: PackedScene = PackedScene.new()
	scene.pack(node)
	node.free()
	var saved: Error = ResourceSaver.save(scene, scene_path)
	if saved != OK:
		return load("res://addons/eventforge/failure_words.gd").save_failed(scene_path, saved)
	# One step of Godot's own undo, so Edit > Undo takes the global back off.
	load("res://addons/eventforge/editor/undo_steps.gd").call("project_setting_step", "autoload/%s" % global_name,
		"*%s" % scene_path, EventSheetL10n.translate("Add global %s") % global_name)
	return ""


## The slot file pattern with its ending swapped for the format's: save_{slot}.cfg -> save_{slot}.json.
static func pattern_for_format(pattern: String, fmt: String) -> String:
	var stem: String = pattern.get_basename() if not pattern.get_extension().is_empty() else pattern
	return stem + str(FORMAT_EXTENSIONS.get(fmt, ".%s" % pattern.get_extension()))


func _scene_path() -> String:
	return settings_scene(str(ProjectSettings.get_setting("autoload/%s" % SAVE_AUTOLOAD, "")))


func _pattern() -> String:
	return str(_settings.get("file_pattern", "save_{slot}.cfg"))


func _load_settings() -> void:
	var scene_path: String = _scene_path()
	_settings = read_settings(scene_path)
	var installed: bool = ResourceLoader.exists(SAVE_SYSTEM_SCRIPT)
	_missing.visible = not installed
	_file_side.visible = installed
	var editable: bool = not scene_path.is_empty()
	_reason.visible = not editable
	_scene_button.visible = not editable
	_reason.text = EventSheetL10n.translate("The SaveSystem global is a script, so these cannot change here.") \
		if ProjectSettings.has_setting("autoload/%s" % SAVE_AUTOLOAD) \
		else EventSheetL10n.translate("The Save System is not a global yet, so these cannot change here.")
	var fmt: String = str(_settings.get("format", "config"))
	EventSheetPopupUI.select_option(_format_pick, format_label(fmt))
	_format_pick.disabled = not editable
	var file_name: String = _pattern().replace("{slot}", "0")
	_format_pick.tooltip_text = "%s\n\n%s\n\n%s" % [EventSheetPopupUI.wrapped_tooltip(format_description(fmt)),
		EventSheetL10n.translate("File name: %s") % file_name,
		_short_lines(EventSheets.preview_save(SAMPLE_STATE, fmt, "player"))] if installed else ""
	for edit: LineEdit in [_folder, _key]:
		edit.editable = editable
	_folder_button.disabled = not editable
	_folder.text = str(_settings.get("save_directory", "user://"))
	_key.text = str(_settings.get("encryption_key", ""))
	for counted: Array in [[_backups, "backup_count"], [_autosave, "autosave_interval"]]:
		(counted[0] as SpinBox).editable = editable
		var held: float = float(_settings.get(counted[1], 0))
		# Whole numbers read whole ("60 s"); a fraction the scene holds is still shown as it is.
		(counted[0] as SpinBox).step = 1.0 if is_equal_approx(held, roundf(held)) else 0.01
		(counted[0] as SpinBox).set_value_no_signal(held)
	_undo_note.visible = editable
	_undo_note.text = EventSheetL10n.translate("Saved at once in %s. Undo does not work here.") % scene_path.get_file()


## A sample cut to what a tooltip can show: a few lines, none wider than one.
static func _short_lines(text: String, most: int = 10, width: int = 64) -> String:
	var lines: PackedStringArray = text.strip_edges().split("\n")
	var kept: PackedStringArray = PackedStringArray()
	for line: String in lines.slice(0, most):
		kept.append(line if line.length() <= width else line.left(width) + "...")
	if lines.size() > most:
		kept.append("...")
	return "\n".join(kept)


func _choose_format(fmt: String) -> void:
	if write_setting(_scene_path(), "file_pattern", pattern_for_format(_pattern(), fmt)) == OK:
		_write("format", fmt)


## Writes what a field now says, when it can be written and differs from the scene's.
func _write_field(property: String, value: Variant) -> void:
	if not _scene_path().is_empty() and differs(value, _settings.get(property, "")):
		_write(property, value)


## True when a field's value is not what the scene holds. Numbers compare as numbers, so a scene's
## 600 is the spin box's 600.0 and leaving the field rewrites nothing; anything else compares as text.
static func differs(value: Variant, current: Variant) -> bool:
	if (value is float or value is int) and (current is float or current is int):
		return not is_equal_approx(float(value), float(current))
	return str(value) != str(current)


func _write(property: String, value: Variant) -> void:
	var scene_path: String = _scene_path()
	if scene_path.is_empty():
		return
	var error: Error = write_setting(scene_path, property, value)
	if error == OK:
		_dock._set_status(EventSheetL10n.translate("Saved %s into %s.") % [property, scene_path.get_file()])
	else:
		_dock._set_status(load("res://addons/eventforge/failure_words.gd").save_failed(scene_path, error), true)
	_load_settings()
	_refresh_slots()


func _keep_settings_in_scene() -> void:
	# A global already named SaveSystem that loads something else is the reader's: ask before going on.
	var guard: GDScript = load(AUTOLOAD_GUARD_PATH)
	var held: String = guard.held_elsewhere(SAVE_AUTOLOAD, SETTINGS_SCENE)
	if not held.is_empty() and not FileAccess.file_exists(SETTINGS_SCENE):
		guard.ask(_dock, SAVE_AUTOLOAD, held, func(chosen: String) -> void: _keep_settings_in_scene_as(chosen))
		return
	_keep_settings_in_scene_as(SAVE_AUTOLOAD)


func _keep_settings_in_scene_as(global_name: String) -> void:
	var problem: String = make_settings_scene(SETTINGS_SCENE, global_name)
	_dock._set_status(problem if not problem.is_empty() else EventSheetL10n.translate("The %s global now runs save_system.tscn; its settings change here and in its Inspector. Edit > Undo in Godot takes the global off again.") % global_name, not problem.is_empty())
	_load_settings()


# ── Save Slots ─────────────────────────────────────────────────────────────────────


func _build_slots_tab() -> Control:
	var split: HSplitContainer = HSplitContainer.new()
	var left: VBoxContainer = EventSheetPopupUI.form_box()
	left.custom_minimum_size.x = EventSheetPalette.scaled_f(360.0)
	split.add_child(left)
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_child(_button(EventSheetL10n.translate("Open Folder"), func() -> void:
		OS.shell_show_in_file_manager(ProjectSettings.globalize_path(_save_directory()))))
	_copy = _button(EventSheetL10n.translate("Copy To..."), func() -> void: _copy_slot_out(_chosen_file()))
	bar.add_child(_copy)
	_delete = _icon_button("Remove", EventSheetL10n.translate("Delete This Save"), func() -> void: _ask_delete(_chosen_file()))
	bar.add_child(_delete)
	left.add_child(bar)
	_no_slots = _muted(EventSheetL10n.translate("No saves yet. Run the game and save, and each slot shows here."))
	left.add_child(_no_slots)
	_slots = EventSheetPopupUI.table(PackedStringArray([EventSheetL10n.translate("Slot"),
		EventSheetL10n.translate("Saved"), EventSheetL10n.translate("Size")]), 220.0, {2: 64.0})
	_slots.select_mode = Tree.SELECT_ROW
	_slots.allow_rmb_select = true
	# The slot column keeps its number in every language; only the date may be shortened.
	_slots.set_column_expand(0, false)
	_slots.set_column_custom_minimum_width(0, roundi(EventSheetPalette.scaled_f(100.0)))
	_slots.set_column_clip_content(1, true)
	_slots.item_selected.connect(_show_chosen)
	_slots.item_collapsed.connect(func(item: TreeItem) -> void:
		if item.has_meta("others"):
			_others_folded = item.collapsed)
	_slots.item_activated.connect(_fold_others)
	_slots.item_mouse_selected.connect(func(at: Vector2, button: int) -> void:
		if button == MOUSE_BUTTON_RIGHT:
			_open_slot_menu(at))
	_slots.empty_clicked.connect(func(at: Vector2, button: int) -> void:
		if button == MOUSE_BUTTON_RIGHT:
			_open_slot_menu(at))
	_slots.gui_input.connect(func(event: InputEvent) -> void:
		var key: InputEventKey = event as InputEventKey
		if event.is_action_pressed("ui_select") and _fold_others():
			_slots.accept_event()
		elif _asks_for_menu(event):
			var item: TreeItem = _slots.get_selected()
			_open_slot_menu(_slots.get_item_area_rect(item).get_center() if item != null else Vector2.ZERO)
			_slots.accept_event()
		elif key != null and key.pressed and key.keycode == KEY_DELETE and not _chosen_file().is_empty():
			_ask_delete(_chosen_file())
			_slots.accept_event())
	left.add_child(_slots)
	_slot_menu = PopupMenu.new()
	_slot_menu.id_pressed.connect(func(_id: int) -> void: _set_players_open(not _players_can_open()))
	left.add_child(_slot_menu)
	var right: VBoxContainer = EventSheetPopupUI.form_box()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	var head: HBoxContainer = HBoxContainer.new()
	_heading = EventSheetPopupUI.section_header("")
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_heading.clip_text = true
	_heading.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_child(_heading)
	_as_text = CheckBox.new()
	_as_text.text = EventSheetL10n.translate("As text")
	_as_text.tooltip_text = EventSheetL10n.translate("Show the file as Godot writes it")
	_as_text.toggled.connect(func(_on: bool) -> void: _show_chosen())
	head.add_child(_as_text)
	right.add_child(head)
	_no_values = _muted("")
	right.add_child(_no_values)
	_values = EventSheetPopupUI.table(PackedStringArray([EventSheetL10n.translate("Name"), EventSheetL10n.translate("Value")]), 220.0)
	_values.select_mode = Tree.SELECT_ROW
	for column: int in 2:
		_values.set_column_clip_content(column, true)
	right.add_child(_values)
	_raw = CodeEdit.new()
	EventSheetPopupUI.configure_code_editor(_raw)
	_raw.editable = false
	_raw.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_raw.custom_minimum_size.y = EventSheetPalette.scaled_f(220.0)
	right.add_child(_raw)
	return split


## Folds or unfolds the second group when its head is the chosen row (Enter, Space, a double-click), and
## says whether it was.
func _fold_others() -> bool:
	var item: TreeItem = _slots.get_selected()
	if item == null or not item.has_meta("others"):
		return false
	item.collapsed = not item.collapsed
	return true


func _save_directory() -> String:
	return str(_settings.get("save_directory", "user://"))


func _slot_paths() -> PackedStringArray:
	var paths: PackedStringArray = PackedStringArray()
	for file: String in slot_files(DirAccess.get_files_at(_save_directory()), _pattern()):
		paths.append(_save_directory().path_join(file))
	return paths


## What the chosen row of the first list is: {file}, {node, label} or {script, label}, each with its key;
## the head of the second group has only a key, and {} is no row.
func _chosen() -> Dictionary:
	var item: TreeItem = _slots.get_selected() if _slots != null else null
	var entry: Variant = item.get_metadata(0) if item != null else null
	return entry if entry is Dictionary else {}


func _chosen_file() -> String:
	return str(_chosen().get("file", ""))


## The slot files, then what is not in a file: the selected scene node (with its behavior children) and
## every bundled pack that snapshots itself, so a composition is seen before it is ever saved. The row
## chosen before stays chosen; with none, the first slot is.
func _refresh_slots() -> void:
	if _slots == null:
		return
	var before: String = str(_chosen().get("key", ""))
	_slots.clear()
	var root: TreeItem = _slots.create_item()
	var paths: PackedStringArray = _slot_paths()
	_no_slots.visible = paths.is_empty()
	var file_icon: Texture2D = EventSheetEditorIcons.icon("File")
	var now: int = int(Time.get_unix_time_from_system())
	for path: String in paths:
		var item: TreeItem = _slots.create_item(root)
		item.set_text(0, EventSheetL10n.translate("Slot %s") % slot_number(path.get_file(), _pattern()))
		item.set_icon(0, file_icon)
		item.set_text(1, slot_when(FileAccess.get_modified_time(path), now))
		item.set_text(2, "%.1f KB" % (FileAccess.get_file_as_bytes(path).size() / 1024.0))
		item.set_text_alignment(2, HORIZONTAL_ALIGNMENT_RIGHT)
		for column: int in [1, 2]:
			item.set_custom_color(column, EventSheetPopupUI.muted_text_color())
		for column: int in 3:
			item.set_tooltip_text(column, "%s\n%s" % [path, item.get_text(column)])
		item.set_metadata(0, {"key": path, "file": path})
	var others: Array = []
	if Engine.is_editor_hint() and _dock.is_inside_tree():
		var selection: Array[Node] = EditorInterface.get_selection().get_selected_nodes()
		if not selection.is_empty():
			others.append({"key": "node", "label": str(selection[0].name), "node": selection[0],
				"row": EventSheetL10n.translate("Selected node: %s") % selection[0].name,
				"help": EventSheetL10n.translate("What Save Game would write for this node and its behaviors right now.")})
	for path: String in _packs:
		var label: String = path.get_base_dir().get_file().capitalize()
		others.append({"key": path, "label": label, "script": path, "row": label,
			"help": EventSheetL10n.translate("What this pack saves of itself, from its default values.")})
	if not others.is_empty():
		var group: TreeItem = _slots.create_item(root)
		group.set_text(0, EventSheetL10n.translate("Not in a file"))
		group.set_tooltip_text(0, EventSheetL10n.translate("What the selected node or a bundled pack would save."))
		group.set_meta("others", true)
		group.set_metadata(0, {"key": "others"})
		group.collapsed = _others_folded
		group.set_expand_right(0, true)
		for entry: Dictionary in others:
			var item: TreeItem = _slots.create_item(group)
			item.set_text(0, str(entry["row"]))
			item.set_expand_right(0, true)
			item.set_tooltip_text(0, str(entry["help"]))
			item.set_metadata(0, entry)
	var wanted: TreeItem = null
	for item: TreeItem in _all_items(root):
		var entry: Variant = item.get_metadata(0)
		if entry is Dictionary and (str(entry["key"]) == before or (wanted == null and entry.has("file"))):
			wanted = item
			if str(entry["key"]) == before:
				break
	if wanted != null:
		wanted.select(0)
	_show_chosen()


static func _all_items(item: TreeItem) -> Array[TreeItem]:
	var found: Array[TreeItem] = []
	for child: TreeItem in item.get_children():
		found.append(child)
		found.append_array(_all_items(child))
	return found


## What the chosen row holds, read the way the game reads it: a file through the Save System's
## backends, a node through the same walk Save Node State takes (the node and its behavior children).
func _show_chosen() -> void:
	var entry: Dictionary = _chosen()
	_copy.disabled = not entry.has("file")
	_delete.disabled = not entry.has("file")
	_values.clear()
	_raw.text = ""
	if not (entry.has("file") or entry.has("node") or entry.has("script")) or not ResourceLoader.exists(SAVE_SYSTEM_SCRIPT):
		_heading.text = EventSheetL10n.translate("Nothing to look inside yet." if entry.is_empty() else "Not in a file")
		_heading.tooltip_text = _heading.text
		_as_text.disabled = true
		_values.visible = true
		_raw.visible = false
		_no_values.visible = false
		return
	_as_text.disabled = false
	var reader: Node = _save_system(_settings)
	var data: Dictionary = {}
	if entry.has("file"):
		var path: String = str(entry["file"])
		data = reader.call("read_file", path, reader.call("save_file_format", path))
		_heading.text = EventSheetL10n.translate("In %s:") % path.get_file()
		_raw.text = file_text(FileAccess.get_file_as_bytes(path))
	else:
		if entry.has("node"):
			if is_instance_valid(entry["node"]):
				data = reader.call("_collect_node_state", entry["node"])
		else:
			var instance: Node = (load(str(entry["script"])) as GDScript).new()
			data = instance.call("save_state")
			instance.free()
		_heading.text = EventSheetL10n.translate("A save of %s now:") % entry["label"]
		_raw.text = EventSheets.preview_save(data, str(_settings.get("format", "config")), str(entry["label"]))
	reader.free()
	_heading.tooltip_text = _heading.text
	var split: Dictionary = split_slot_card(plain_rows(data))
	var root: TreeItem = _values.create_item()
	for row: PackedStringArray in split["game"]:
		_value_row(root, row)
	# The slot card is the Save System's own header for the load menu, not a variable of the game: a
	# group of its own, so it is never read as one of the game's values.
	if not (split["card"] as Array).is_empty():
		var group: TreeItem = _values.create_item(root)
		group.set_text(0, EventSheetL10n.translate("Load menu card"))
		group.set_tooltip_text(0, EventSheetL10n.translate("The slot card, which the Save System keeps for the load menu."))
		group.set_expand_right(0, true)
		for column: int in 2:
			group.set_selectable(column, false)
		for row: PackedStringArray in split["card"]:
			_value_row(group, row)
	var holds_nothing: bool = root.get_child_count() == 0
	_no_values.visible = holds_nothing and not _as_text.button_pressed
	_no_values.text = EventSheetL10n.translate("It holds nothing yet. A node joins a save by exposing save_state(); a Save choice on its variables writes the pair.")
	_values.visible = not holds_nothing and not _as_text.button_pressed
	_raw.visible = _as_text.button_pressed


func _value_row(parent: TreeItem, row: PackedStringArray) -> void:
	var item: TreeItem = _values.create_item(parent)
	for column: int in 2:
		item.set_text(column, row[column])
		item.set_tooltip_text(column, row[column])


## The save files among `file_names`: the ones the Save System's slot pattern names
## ("save_{slot}.cfg" makes save_0.cfg, save_1.cfg...), in that pattern's extension or any other
## save format's. The editor's own settings files and anything else in user:// stay out.
static func slot_files(file_names: PackedStringArray, pattern: String) -> PackedStringArray:
	var stem: String = pattern.get_basename()
	var extensions: Array = FORMAT_EXTENSIONS.values()
	if not pattern.get_extension().is_empty():
		extensions.append(".%s" % pattern.get_extension())
	var found: PackedStringArray = PackedStringArray()
	for file: String in file_names:
		# The slot is all digits, and the name is exactly the stem with that number in it.
		var number: String = slot_number(file, pattern)
		var digits: bool = number.lstrip("0123456789").is_empty() and (not number.is_empty() or not stem.contains("{slot}"))
		if extensions.has(".%s" % file.get_extension()) and digits and file.get_basename() == stem.replace("{slot}", number):
			found.append(file)
	return found


## The slot number a file name carries under the pattern: "save_12.json" under "save_{slot}.cfg" is "12".
static func slot_number(file_name: String, pattern: String) -> String:
	var stem: String = pattern.get_basename()
	return file_name.get_basename().trim_prefix(stem.get_slice("{slot}", 0)).trim_suffix(stem.get_slice("{slot}", 1))


## When a slot was saved, in the reader's own clock: today, yesterday, or the date and time.
static func slot_when(saved_unix: int, now_unix: int) -> String:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var saved: String = Time.get_datetime_string_from_unix_time(saved_unix + bias, true)
	var clock: String = saved.substr(11, 5)
	if saved.begins_with(Time.get_date_string_from_unix_time(now_unix + bias)):
		return EventSheetL10n.translate("Today at %s") % clock
	if saved.begins_with(Time.get_date_string_from_unix_time(now_unix + bias - 86400)):
		return EventSheetL10n.translate("Yesterday at %s") % clock
	return saved.substr(0, 16)


func _ask_delete(path: String) -> void:
	var delete: Callable = func() -> void:
		DirAccess.remove_absolute(path)
		_dock._set_status(EventSheetL10n.translate("Deleted %s.") % path.get_file())
		_refresh_slots()
	load(SMALL_PROMPT_PATH).open(_dock, {
		"title": EventSheetL10n.translate("Delete this save?"),
		"say": EventSheetL10n.translate("The slot's file is removed from the save folder. The next Load Game of that slot finds nothing."),
		"list": [[path.get_file(), path.get_base_dir()]],
		"glyph": "!",
		"main": EventSheetL10n.translate("Keep it"),
		"danger": EventSheetL10n.translate("Delete"),
		"note": EventSheetL10n.translate("Ctrl+Z cannot bring a deleted save back."),
		"on_danger": delete,
	})


func _copy_slot_out(source: String) -> void:
	var filters: PackedStringArray = PackedStringArray()
	for fmt: String in FORMATS:
		filters.append("*%s ; %s" % [FORMAT_EXTENSIONS[fmt], format_label(fmt)])
	var copy: Callable = func(destination: String) -> void:
		var problem: String = copy_slot(source, destination, _settings)
		_dock._set_status(problem if not problem.is_empty() else EventSheetL10n.translate("Copied %s to %s.") % [source.get_file(), destination], not problem.is_empty())
	EventSheetPopupUI.browse_file(_window, filters, copy, {"save": true, "disk": true, "title": EventSheetL10n.translate("Copy a slot out")})


## Copies a slot file to `destination`. When the copy's ending names another format it is read and
## rewritten through the Save System's own backends, so the conversion is the shipping code path.
## Returns "" or the problem, in the reader's words.
static func copy_slot(source: String, destination: String, settings: Dictionary) -> String:
	var from_format: String = format_for_extension(source)
	var to_format: String = format_for_extension(destination)
	if from_format == to_format:
		var copied: Error = DirAccess.copy_absolute(source, destination)
		return "" if copied == OK else load("res://addons/eventforge/failure_words.gd").copy_failed(destination, copied)
	var reader: Node = _save_system(settings)
	var data: Dictionary = reader.call("read_file", source, from_format)
	reader.free()
	if data.is_empty():
		return EventSheetL10n.translate("Nothing readable in %s.") % source.get_file()
	var writer: Node = _save_system(settings)
	writer.set("save_directory", destination.get_base_dir())
	writer.set("file_pattern", destination.get_file())
	writer.set("format", to_format)
	var written: bool = writer.call("_write_all", data)
	writer.free()
	return "" if written else EventSheetL10n.translate("Could not write %s.") % destination


## A throwaway Save System node with these settings, for reading and converting files as the game would.
static func _save_system(settings: Dictionary) -> Node:
	var node: Node = (load(SAVE_SYSTEM_SCRIPT) as GDScript).new()
	for property: String in settings:
		if settings[property] != null:
			node.set(property, settings[property])
	return node


static func format_for_extension(path: String) -> String:
	var fmt: Variant = FORMAT_EXTENSIONS.find_key(".%s" % path.get_extension().to_lower())
	return "binary" if fmt == null else str(fmt)


## Whether the pack's Open Save Folder action is offered in Add Action.
func _players_can_open() -> bool:
	return not EventSheetVocabularyCatalog.hidden_keys().has(
		EventSheetVocabularyCatalog.key_for(OPEN_FOLDER_PROVIDER, OPEN_FOLDER_ACE))


## The slot list's own menu, at `at` in the list: the switch for the players' Open Save Folder action.
func _open_slot_menu(at: Vector2) -> void:
	var shown: bool = _players_can_open()
	_slot_menu.clear()
	_slot_menu.add_check_item(EventSheetL10n.translate("Players Can Open Their Save Folder"), 0)
	_slot_menu.set_item_checked(0, shown)
	_slot_menu.set_item_tooltip(0, "%s\n\n%s" % [
		EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("Adds an Open Save Folder action. A button in your menu can then show players the folder that holds their saves in their own file manager (Explorer, Finder, Files), so they can back up, share or delete them.")),
		EventSheetPopupUI.wrapped_tooltip(players_detail(shown, _save_directory()))])
	_slot_menu.reset_size()
	EventSheetWindowPlacement.popup_at(_slot_menu, Vector2i(_slots.get_screen_position() + at))


## Shows or hides the pack's Open Save Folder row in Add Action - the reader's own hide, the same
## one the picker's "Hide this entry" writes, so it is undone the same way.
func _set_players_open(shown: bool) -> void:
	EventSheetVocabularyCatalog.set_override(OPEN_FOLDER_PROVIDER, OPEN_FOLDER_ACE, {"hidden": null if shown else true})


static func players_detail(shown: bool, directory: String) -> String:
	if not shown:
		return EventSheetL10n.translate("Off: the action stays out of Add Action, and players never see where saves are kept.")
	return EventSheetL10n.translate("Opens %s, which on this computer is %s. Works on Windows, macOS and Linux. On the web and on phones there is no folder to show: the action does nothing there, and the Can Open Save Folder condition lets you hide the button.") % [
		directory, ProjectSettings.globalize_path(directory)]


## A file's bytes as the reader can see them: its text, or the head of a binary file in hex.
static func file_text(bytes: PackedByteArray) -> String:
	if bytes.is_empty() or bytes.slice(0, mini(256, bytes.size())).find(0) != -1:
		return EventSheetL10n.translate("Binary file, %d bytes (not text). First bytes:") % bytes.size() \
			+ "\n" + bytes.slice(0, mini(160, bytes.size())).hex_encode()
	return bytes.get_string_from_utf8()


## A save's values as [name, value in plain words] rows. Nested snapshots read as paths
## ("Health/current"); a node's own part ("." in a snapshot) reads under no name at all. The scene-tree
## snapshot a Save choice writes (stored under __persist, keyed by each node's path) reads as the variable
## names themselves ("coins"), with the node's name in front only when more than one node is saved.
static func plain_rows(data: Dictionary, prefix: String = "") -> Array:
	var rows: Array = []
	for key: Variant in data:
		var value: Variant = data[key]
		if prefix.is_empty() and str(key) == PERSIST_KEY and value is Dictionary:
			var nodes: Dictionary = value
			for node_path: Variant in nodes:
				var states: Variant = nodes[node_path]
				if not (states is Dictionary):
					continue
				var node_name: String = str(node_path).get_file() if nodes.size() > 1 else ""
				rows.append_array(plain_rows(states, node_name if node_name.is_empty() else node_name + "/"))
			continue
		var name: String = prefix if str(key) == "." else prefix + str(key)
		if value is Dictionary and not (value as Dictionary).is_empty():
			rows.append_array(plain_rows(value, name if name.is_empty() or str(key) == "." else name + "/"))
		else:
			rows.append(PackedStringArray([name, plain_words(value)]))
	return rows


## `rows` (from plain_rows) split into {"game": the game's own values, "card": the slot card's fields}.
## The card is what the Save System writes under `__card` for a load menu (chapter, hero, percent,
## playtime); its rows lose the key's prefix, so they read as the field names.
static func split_slot_card(rows: Array) -> Dictionary:
	var game: Array = []
	var card: Array = []
	var prefix: String = CARD_KEY + "/"
	for row: Variant in rows:
		var cells: PackedStringArray = row
		if cells[0].begins_with(prefix):
			card.append(PackedStringArray([cells[0].trim_prefix(prefix), cells[1]]))
		else:
			game.append(row)
	return {"game": game, "card": card}


## One saved value, said plainly: a position as "Vector2(120, 64)", a list by its length, a flag as yes/no.
static func plain_words(value: Variant) -> String:
	match typeof(value):
		TYPE_BOOL:
			return EventSheetL10n.translate("yes") if value else EventSheetL10n.translate("no")
		TYPE_FLOAT:
			return _number(value)
		TYPE_VECTOR2:
			return "Vector2(%s, %s)" % [_number(value.x), _number(value.y)]
		TYPE_VECTOR2I:
			return "Vector2i(%s, %s)" % [_number(value.x), _number(value.y)]
		TYPE_VECTOR3:
			return "Vector3(%s, %s, %s)" % [_number(value.x), _number(value.y), _number(value.z)]
		TYPE_VECTOR3I:
			return "Vector3i(%s, %s, %s)" % [_number(value.x), _number(value.y), _number(value.z)]
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_FLOAT32_ARRAY:
			return EventSheetL10n.translate("a list of %d") % value.size()
		TYPE_DICTIONARY:
			return EventSheetL10n.translate("nothing")
	return str(value)


## A number without a trailing ".0" when it is whole: 120, not 120.0.
static func _number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) and absf(value) < 1e15 else str(snappedf(value, 0.01))


# ── What Gets Saved ─────────────────────────────────────────────────────────────────


func _build_what_tab() -> Control:
	var page: VBoxContainer = EventSheetPopupUI.form_box()
	var head: HBoxContainer = HBoxContainer.new()
	var name_label: Label = Label.new()
	name_label.text = EventSheetL10n.translate("Object:")
	head.add_child(name_label)
	_object = OptionButton.new()
	_object.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_object.clip_text = true
	_object.accessibility_name = EventSheetL10n.translate("Object")
	_object.item_selected.connect(func(index: int) -> void:
		_dock.activate_open_tab(index)
		_refresh_what())
	head.add_child(_object)
	_update = _button(EventSheetL10n.translate("Update to Auto"), _update_older)
	head.add_child(_update)
	_manual = _icon_button("Help", EventSheetL10n.translate("Where Each Step Is Kept (Manual)"), func() -> void:
		_dock.open_documentation(MANUAL_PAGE, MANUAL_SECTION))
	head.add_child(_manual)
	page.add_child(head)
	_nothing = _muted("")
	page.add_child(_nothing)
	_variables = EventSheetPopupUI.table(PackedStringArray([EventSheetL10n.translate("Variable"),
		EventSheetL10n.translate("Description"), EventSheetL10n.translate("Save and Load")]), 220.0, {2: 150.0})
	_variables.select_mode = Tree.SELECT_ROW
	_variables.allow_rmb_select = true
	_variables.set_column_expand_ratio(1, 2)
	for column: int in 3:
		_variables.set_column_clip_content(column, true)
	# A click on the choice, or Enter on the row, opens the list of choices with each one's tooltip.
	_variables.custom_popup_edited.connect(func(_arrow: bool) -> void: _open_choices(_variables.get_edited()))
	_variables.item_mouse_selected.connect(func(at: Vector2, _button: int) -> void:
		if _variables.get_column_at_position(at) == 2:
			_open_choices.call_deferred(_variables.get_selected()))
	_variables.item_activated.connect(func() -> void: _open_choices(_variables.get_selected()))
	_variables.gui_input.connect(func(event: InputEvent) -> void:
		if _asks_for_menu(event):
			_open_choices(_variables.get_selected())
			_variables.accept_event())
	page.add_child(_variables)
	_choice_menu = PopupMenu.new()
	_choice_menu.id_pressed.connect(func(id: int) -> void: _choose_save(_choosing, SAVE_CHOICE_ORDER[id]))
	page.add_child(_choice_menu)
	return page


## Lists the open sheets in the Object picker and the active one's variables, each with its choice.
func _refresh_what() -> void:
	if _variables == null:
		return
	_object.clear()
	for tab: Dictionary in _dock._open_tabs:
		var path: String = str(tab.get("path", ""))
		var tab_sheet: EventSheetResource = tab.get("sheet") as EventSheetResource
		var named: String = object_name(tab_sheet, path)
		_object.add_item("%s (%s)" % [named, path.get_file()] if not path.is_empty() else named)
		if tab_sheet != null:
			_object.set_item_icon(_object.item_count - 1, EventSheetEditorIcons.icon(tab_sheet.host_class))
	_object.select(_dock._active_tab_index)
	var chosen: TreeItem = _variables.get_selected()
	var before: String = str(chosen.get_metadata(0)) if chosen != null else ""
	_variables.clear()
	var root: TreeItem = _variables.create_item()
	var sheet: EventSheetResource = _dock._current_sheet
	var variables: Array = savable_variables(sheet)
	var older: Dictionary = older_style_remembered(sheet)
	for variable: Dictionary in variables:
		var item: TreeItem = _variables.create_item(root)
		var variable_name: String = str(variable["name"])
		item.set_text(0, variable_name)
		item.set_icon(0, EventSheetEditorIcons.icon(str(variable["type"]).get_slice("[", 0)))
		item.set_metadata(0, variable_name)
		item.set_tooltip_text(0, "%s %s" % [variable["type"], variable_name])
		var description: String = str(variable["description"])
		item.set_text(1, description)
		item.set_tooltip_text(1, EventSheetPopupUI.wrapped_tooltip(description))
		item.set_custom_color(1, EventSheetPopupUI.muted_text_color())
		if older.has(variable_name):
			# Loaded and stored every run by the older code, which behaves as Auto: said so, not Never.
			item.set_text(2, EventSheetL10n.translate("Older style"))
			item.set_tooltip_text(2, EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("Loaded and saved every run by the Remember Between Runs code an older version wrote. Update to Auto to choose its Save here.")))
		else:
			var choice: String = str(variable["choice"])
			item.set_cell_mode(2, TreeItem.CELL_MODE_CUSTOM)
			item.set_editable(2, true)
			item.set_text(2, save_choice_name(choice))
			item.set_tooltip_text(2, _choice_tooltip(choice))
		if variable_name == before:
			item.select(0)
	_variables.visible = not variables.is_empty()
	_nothing.visible = variables.is_empty()
	_nothing.text = saving_line(object_name(sheet, _dock._current_sheet_path), variables) if sheet != null \
		else EventSheetL10n.translate("Open a sheet to choose what it saves.")
	_update.visible = not older.is_empty()
	_update.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("An older version wrote code into this script that saves %s. Update to Auto turns that code into the Auto Save choice in one step (Ctrl+Z undoes it), with the same file and names, so values players already saved keep loading.") % ", ".join(PackedStringArray(older.keys())))


static func _choice_tooltip(choice: String) -> String:
	return "%s\n%s" % [EventSheetPopupUI.wrapped_tooltip(save_choice_description(choice)),
		EventSheetPopupUI.wrapped_tooltip(save_choice_use(choice))]


## Opens the list of choices under `item`'s own cell. A row in the older style has none to open.
func _open_choices(item: TreeItem) -> void:
	if item == null or not item.is_editable(2) or _choice_menu.visible:
		return
	item.select(0)
	_choosing = str(item.get_metadata(0))
	_choice_menu.clear()
	var current: int = 0
	for index: int in SAVE_CHOICE_ORDER.size():
		var choice: String = SAVE_CHOICE_ORDER[index]
		_choice_menu.add_radio_check_item(save_choice_name(choice), index)
		_choice_menu.set_item_tooltip(index, _choice_tooltip(choice))
		if save_choice_name(choice) == item.get_text(2):
			current = index
	_choice_menu.set_item_checked(current, true)
	_choice_menu.reset_size()
	var cell: Rect2 = _variables.get_item_area_rect(item, 2)
	EventSheetWindowPlacement.popup_at(_choice_menu, Vector2i(_variables.get_screen_position() + Vector2(cell.position.x, cell.end.y)))
	_choice_menu.set_focused_item(current)


func _choose_save(variable_name: String, choice: String) -> void:
	var changed: bool = _dock._perform_undoable_sheet_edit("Set Save Choice", func() -> bool:
		return set_save_choice(_dock._current_sheet, variable_name, choice))
	if changed:
		_dock._mark_dirty(EventSheetL10n.translate("%s is now saved: %s.") % [variable_name, save_choice_name(choice)])
	_refresh_what()
	_variables.grab_focus()


func _update_older() -> void:
	var names: String = ", ".join(PackedStringArray(older_style_remembered(_dock._current_sheet).keys()))
	if _dock._perform_undoable_sheet_edit("Update to Auto", func() -> bool:
			return update_to_auto(_dock._current_sheet)):
		_dock._mark_dirty(EventSheetL10n.translate("%s now use the Auto Save choice - values players already saved keep loading.") % names)
	_refresh_what()


## The name a Save choice shows in its list.
static func save_choice_name(choice: String) -> String:
	return _choice_words(choice)[0]


## What a Save choice does, in one sentence - the line its choice shows on hover.
static func save_choice_description(choice: String) -> String:
	return _choice_words(choice)[1]


## What a Save choice is usually for - the second line of its choice's hover.
static func save_choice_use(choice: String) -> String:
	return _choice_words(choice)[2]


## A Save choice's [name, what it does, what it is for]. Each sentence is written out inside its
## translate() call so the translation harvest finds it.
static func _choice_words(choice: String) -> Array:
	match choice:
		"auto":
			return [EventSheetL10n.translate("Auto"), EventSheetL10n.translate("Loaded when the object enters the game, saved when it leaves (and when the game quits). The easy default."),
				EventSheetL10n.translate("Use for: health, coins, unlocked doors.")]
		"load":
			return [EventSheetL10n.translate("Load only"), EventSheetL10n.translate("Loaded automatically, but only saved when your events say Save Game."),
				EventSheetL10n.translate("Use for: settings you write yourself at a menu.")]
		"save":
			return [EventSheetL10n.translate("Save only"), EventSheetL10n.translate("Saved automatically, never loaded back: good for stats or play time."),
				EventSheetL10n.translate("Use for: play time, total jumps, stats you read elsewhere.")]
		"manual":
			return [EventSheetL10n.translate("Manually"), EventSheetL10n.translate("Only when your events say Save Game / Load Game: checkpoints and save slots."),
				EventSheetL10n.translate("Use for: checkpoint position, save-slot games.")]
	return [EventSheetL10n.translate("Never"), EventSheetL10n.translate("Not saved. It starts from its default every time."),
		EventSheetL10n.translate("Use for: timers, cooldowns, anything worked out again each run.")]


## The variables of `sheet` a Save choice can be given: every variable but the constants and the
## object references (a Node, a Texture...), which point at things rather than hold state.
##
## Each is typed as Godot types it: `var run_time := 0.0` is a float, the word the value gives away,
## and never "Variant" - which is also what keeps `var sprite := $Sprite2D`-style references out.
static func savable_variables(sheet: EventSheetResource) -> Array:
	var inferred: Dictionary = {}
	if sheet != null:
		for entry: Variant in sheet.events:
			var declared: LocalVariable = entry as LocalVariable
			if declared != null and declared.inferred_type:
				inferred[declared.name] = NativeVariableMarks.gdscript_type_word(declared.type_name,
					declared.default_value, true)
	var found: Array = []
	for variable: Dictionary in SAVE_CHOICES.variables_of(sheet):
		if inferred.has(variable["name"]):
			variable["type"] = inferred[variable["name"]]
		if not ClassDB.class_exists(str(variable["type"])) and str(variable["name"]) != OLDER_STYLE[2]:
			found.append(variable)
	return found


## The whole saving story of `object_name` in one sentence, from its variables' choices: who comes back
## by itself, who waits for Save Game / Load Game, who only loads, who is only written.
static func saving_line(object_name: String, variables: Array) -> String:
	var by_choice: Dictionary = {}
	for variable: Dictionary in variables:
		var names: PackedStringArray = by_choice.get(variable["choice"], PackedStringArray())
		names.append(str(variable["name"]))
		by_choice[variable["choice"]] = names
	var parts: PackedStringArray = PackedStringArray()
	_say_names(parts, by_choice.get("auto", PackedStringArray()), EventSheetL10n.translate("%s comes back by itself"),
		EventSheetL10n.translate("%s come back by themselves"))
	_say_names(parts, by_choice.get("manual", PackedStringArray()), EventSheetL10n.translate("%s only at your Save Game / Load Game"),
		EventSheetL10n.translate("%s only at your Save Game / Load Game"))
	_say_names(parts, by_choice.get("load", PackedStringArray()), EventSheetL10n.translate("%s loads by itself"),
		EventSheetL10n.translate("%s load by themselves"))
	_say_names(parts, by_choice.get("save", PackedStringArray()), EventSheetL10n.translate("%s is only written"),
		EventSheetL10n.translate("%s are only written"))
	if parts.is_empty():
		return EventSheetL10n.translate("Nothing is saved: %s starts fresh every time.") % object_name
	return EventSheetL10n.translate("%s: %s.") % [object_name, "; ".join(parts)]


static func _say_names(parts: PackedStringArray, names: PackedStringArray, one: String, many: String) -> void:
	if not names.is_empty():
		parts.append((one if names.size() == 1 else many) % ", ".join(names))


## Gives `variable_name` on `sheet` the Save choice `choice` ("" for Never). False when the sheet has no
## such variable or it already had that choice, so the undo funnel records nothing.
static func set_save_choice(sheet: EventSheetResource, variable_name: String, choice: String) -> bool:
	if sheet == null:
		return false
	if sheet.variables.get(variable_name) is Dictionary:
		var descriptor: Dictionary = sheet.variables[variable_name]
		var attributes: Dictionary = (descriptor.get("attributes") as Dictionary).duplicate() if descriptor.get("attributes") is Dictionary else {}
		if SAVE_CHOICES.choice_of(attributes) == choice:
			return false
		SAVE_CHOICES.set_choice(attributes, choice)
		if attributes.is_empty():
			descriptor.erase("attributes")
		else:
			descriptor["attributes"] = attributes
		sheet.variables[variable_name] = descriptor
		return true
	for entry: Variant in sheet.events:
		if entry is LocalVariable and (entry as LocalVariable).name == variable_name:
			var row_attributes: Dictionary = (entry as LocalVariable).attributes.duplicate()
			if SAVE_CHOICES.choice_of(row_attributes) == choice:
				return false
			SAVE_CHOICES.set_choice(row_attributes, choice)
			(entry as LocalVariable).attributes = row_attributes
			return true
	return false


## {name: [section, key]} for every variable a script loads through the code an older version wrote for
## Remember Between Runs: _ef_recall_remembered() and _ef_store_remembered(), run by the boot member
## __ef_remember_boot. A script written then still carries the three as code, so its variables read
## as Never here although they come back every run. Empty when the sheet has no such code.
static func older_style_remembered(sheet: EventSheetResource) -> Dictionary:
	var found: Dictionary = {}
	if sheet == null:
		return found
	for entry: Variant in sheet.functions:
		if entry is EventFunction and (entry as EventFunction).function_name == OLDER_STYLE[0]:
			var read: RegEx = RegEx.create_from_string("(\\w+) = __remember_cfg\\.get_value\\(\"([^\"]*)\", \"(\\w+)\"")
			for hit: RegExMatch in read.search_all(EventSheetCompiler.emit_function_block_text(entry, sheet)):
				found[hit.get_string(1)] = [hit.get_string(2), hit.get_string(3)]
	return found


## Rewrites the older Remember Between Runs code as the Auto Save choice: the three are removed and
## each variable they loaded is given Auto, whose block reads and writes the same file under the same
## section and names - so values players already saved keep loading. A variable whose values sit under
## another section or key (the class was renamed since) keeps loading that one. False when the sheet
## has none of that code.
static func update_to_auto(sheet: EventSheetResource) -> bool:
	var remembered: Dictionary = older_style_remembered(sheet)
	if remembered.is_empty():
		return false
	for index: int in range(sheet.functions.size() - 1, -1, -1):
		if sheet.functions[index] is EventFunction and OLDER_STYLE.has((sheet.functions[index] as EventFunction).function_name):
			sheet.functions.remove_at(index)
	var kept: Array[Resource] = []
	for row: Resource in sheet.events:
		if row is FunctionAnchorRow and OLDER_STYLE.has((row as FunctionAnchorRow).function_name):
			continue
		if row is LocalVariable and (row as LocalVariable).name == OLDER_STYLE[2]:
			# The blank line the older code was written after goes with it.
			if not kept.is_empty() and kept.back() is RawCodeRow and (kept.back() as RawCodeRow).code.is_empty():
				kept.pop_back()
			continue
		kept.append(row)
	sheet.events = kept
	var section: String = SAVE_CHOICES.section_of(sheet)
	for variable_name: String in remembered:
		set_save_choice(sheet, variable_name, "auto")
		var stored_at: Array = remembered[variable_name]
		if stored_at[0] != section or stored_at[1] != variable_name:
			SAVE_CHOICES.keep_loading(sheet, variable_name, stored_at[0], stored_at[1])
	return true


## How a sheet is named in the Object picker and the sentence of a sheet that saves nothing: its class name, else the name the
## project's globals know it by (a `game_state.gd` autoloaded as GameState is GameState - the name its
## events and every other script write), else its file's name.
static func object_name(sheet: EventSheetResource, path: String) -> String:
	var named: String = sheet.custom_class_name.strip_edges() if sheet != null else ""
	if named.is_empty() and not path.is_empty():
		named = EventSheetACEGenerator.autoload_name_for_path(path)
	if named.is_empty():
		named = path.get_file().get_basename() if not path.is_empty() else EventSheetL10n.translate("This sheet")
	return named

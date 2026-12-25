@tool
class_name EventSheetWelcomeWindow
extends RefCounted

# First-run welcome window (Tools ▸ Welcome…): one question, how do you usually make games?
#
# Shown once per project on first run (tracked in editor metadata - nothing committed), and
# reopenable any time from Tools → Welcome or the command palette. Three answers as radio choices,
# each with one line saying what it does; Start applies the chosen one and closes, Skip changes
# nothing. The answer the project gave last time is the one chosen when the window reopens.
#
# The dock owns one instance, calls init(self), and keeps two thin delegates (show_welcome /
# show_welcome_if_first_run) so the menu, the command palette, and the plugin's startup hook all
# keep calling the dock unchanged.

## The three answers to "how do you usually make games?", and exactly what each one sets. One table,
## read by the choices, their lines and the tests - so what the window says and what it writes cannot
## drift apart. Every value is an existing, reversible setting: the window invents no mode of its own.
const CAME_FROM_NEW := "new"
const CAME_FROM_SHEETS := "sheets"
const CAME_FROM_GDSCRIPT := "gdscript"
const CAME_FROM_CHOICES: Array[String] = [CAME_FROM_NEW, CAME_FROM_SHEETS, CAME_FROM_GDSCRIPT]
## Where "this project has been welcomed" is kept. Spelled once, in a file that names nothing, so
## the workspace can ask the same question on every first open without compiling this window.
const DOCK_REGISTRY := preload("res://addons/eventsheet/api/dock_registry.gd")
## The Classic sheet starter's own file - the look another event-sheet editor's users already know.
const CLASSIC_THEME_PATH := "res://addons/eventsheet/themes/classic_sheet_theme.tres"
## The guide a reader from another event-sheet editor is handed, opened in the Manual.
const MIGRATION_GUIDE_ID := "guide:GUIDE-MOVING-FROM-ANOTHER-EVENT-SHEET-EDITOR"
## The width the answers are laid out at, at 1x.
const ANSWERS_WIDTH := 400.0
## How far a line under an answer is indented, to start where the answer's words do, at 1x.
const NOTE_INDENT := 24.0
const EVENTSHEETS_API_PATH: String = "res://addons/eventsheet/api/eventsheets.gd"

var _dock: Control = null
var _welcome_window: ConfirmationDialog = null
## The radio choices by answer.
var _answers: Dictionary = {}
## Writes the project's settings to disk after an answer, so they are still there next time Godot
## starts. A test swaps it to watch what would be written.
var save_project: Callable = _save_project_settings


static func _save_project_settings() -> void:
	if Engine.is_editor_hint():
		ProjectSettings.save()


## What one answer sets: {label, says, words, theme, code_panel, guide, tour}. `says` is the line
## under the answer; `theme` is a theme file ("" keeps the editor-matching default); `words` is a
## words preset name.
##
## Every answer sets the Godot words: nobody is switched to the words other event-sheet editors use
## by an answer here. A reader who wants them turns the Familiar preset on in Tools > Words, and the
## migration guide the second answer opens says where.
static func choice_settings(choice: String) -> Dictionary:
	match choice:
		CAME_FROM_SHEETS:
			return {"label": EventSheetL10n.translate("I use another event sheet editor"),
				"says": EventSheetL10n.translate("Familiar look, and a guide to what's different"),
				"words": EventSheetWords.PRESET_GODOT, "theme": CLASSIC_THEME_PATH,
				"code_panel": false, "guide": MIGRATION_GUIDE_ID, "tour": false}
		CAME_FROM_GDSCRIPT:
			return {"label": EventSheetL10n.translate("I write GDScript"),
				"says": EventSheetL10n.translate("Shows the code beside each sheet"),
				"words": EventSheetWords.PRESET_GODOT, "theme": "",
				"code_panel": true, "guide": "", "tour": false}
	return {"label": EventSheetL10n.translate("I'm new to event sheets"),
		"says": EventSheetL10n.translate("Starts the two-minute tour"),
		"words": EventSheetWords.PRESET_GODOT, "theme": "",
		"code_panel": false, "guide": "", "tour": true}


## Wires the dock reference used to parent the window.
func init(dock: Control) -> void:
	_dock = dock


## Called by the plugin at startup: first run per project (editor metadata, nothing committed) pops
## the welcome; after that it lives in Tools → Welcome….
func show_if_first_run() -> void:
	if not Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	# An editor a tool or a render harness started with --script is not a person opening the project:
	# its first run must not switch the project to Simple Mode behind the reader's back.
	if is_scripted_run(OS.get_cmdline_args()):
		return
	var editor_settings: EditorSettings = EditorInterface.get_editor_settings()
	var welcomed: Array = DOCK_REGISTRY.WELCOMED_METADATA
	if bool(editor_settings.get_project_metadata(welcomed[0], welcomed[1], false)):
		return
	editor_settings.set_project_metadata(welcomed[0], welcomed[1], true)
	# First run in a project starts in Simple Mode: the newcomer surface should be the default
	# surface, and View > Simple Mode flips it back in one click.
	_dock.set_simple_mode(true)
	show()


## Whether the editor was started to run a script (`--script` / `-s`) rather than opened by a person.
static func is_scripted_run(arguments: PackedStringArray) -> bool:
	return EventSheetEditorSettings.is_scripted_run(arguments)


func show() -> void:
	if _welcome_window == null:
		_build()
	var remembered: String = _remembered_choice()
	_pick(remembered if CAME_FROM_CHOICES.has(remembered) else CAME_FROM_NEW)
	# Rescan the translation folders on every open, so "drop a CSV in, open the Welcome" is the
	# whole flow for a new language - no registration step, no restart.
	EventSheetL10n.rescan()
	EventSheetPopupUI.popup_fitted(_welcome_window)


func _build() -> void:
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = EventSheetL10n.translate("Welcome to EventSheets")
	dialog.ok_button_text = EventSheetL10n.translate("Start")
	dialog.cancel_button_text = EventSheetL10n.translate("Skip")
	dialog.confirmed.connect(func() -> void: apply_choice(picked()))
	_welcome_window = dialog
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size.x = EventSheetPalette.scaled_f(ANSWERS_WIDTH)
	var question: Label = Label.new()
	question.text = EventSheetL10n.translate("How do you usually make games?")
	box.add_child(question)
	var group: ButtonGroup = ButtonGroup.new()
	for choice: String in CAME_FROM_CHOICES:
		var settings: Dictionary = choice_settings(choice)
		var pair: VBoxContainer = VBoxContainer.new()
		pair.add_theme_constant_override("separation", int(EventSheetPalette.scaled_f(-4.0)))
		var answer: CheckBox = CheckBox.new()
		answer.text = str(settings["label"])
		answer.button_group = group
		pair.add_child(answer)
		var indent: MarginContainer = MarginContainer.new()
		indent.add_theme_constant_override("margin_left", int(EventSheetPalette.scaled_f(NOTE_INDENT)))
		var says: Label = Label.new()
		says.text = str(settings["says"])
		says.add_theme_color_override("font_color", EventSheetPopupUI.secondary_text_color())
		indent.add_child(says)
		pair.add_child(indent)
		box.add_child(pair)
		_answers[choice] = answer
	dialog.add_child(box)
	_dock.add_child(dialog)


## The answer chosen in the window right now.
func picked() -> String:
	for choice: String in _answers:
		if (_answers[choice] as CheckBox).button_pressed:
			return choice
	return CAME_FROM_NEW


func _pick(choice: String) -> void:
	(_answers[choice] as CheckBox).button_pressed = true


## Applies one answer through the settings the rest of the editor already owns. The guide and the
## tour open a moment later, once this window has closed over them.
func apply_choice(choice: String) -> void:
	var settings: Dictionary = choice_settings(choice)
	EventSheetWords.apply_preset(str(settings["words"]))
	if _dock != null and _dock.get("_theme_manager") != null:
		var theme_path: String = str(settings["theme"])
		if theme_path.is_empty():
			_dock._theme_manager.use_default_theme()
		else:
			_dock._theme_manager.load_theme_style_from_path(theme_path)
		_dock._theme_manager._refresh_theme_menu_selection()
	ProjectSettings.set_setting("eventsheets/editor/open_code_panel_by_default",
		true if bool(settings["code_panel"]) else null)
	save_project.call()
	# The sheet already open follows the answer at once, not only the next one to be opened.
	if _dock != null and _dock.get("_current_sheet") != null \
			and _dock.is_code_panel_visible() != bool(settings["code_panel"]):
		_dock._code_panel_glue.toggle_code_panel()
	# A reader of GDScript is not shown the shortened menus; the other two answers are.
	if _dock != null and _dock.has_method("set_simple_mode"):
		_dock.set_simple_mode(not bool(settings["code_panel"]))
	if Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		EditorInterface.get_editor_settings().set_project_metadata("eventsheets", "came_from", choice)
	if not str(settings["guide"]).is_empty():
		(func() -> void: load(EVENTSHEETS_API_PATH).open_docs(str(settings["guide"]))).call_deferred()
	if bool(settings["tour"]) and _dock != null:
		_dock.start_tour.call_deferred()


func _remembered_choice() -> String:
	if not Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return ""
	return str(EditorInterface.get_editor_settings().get_project_metadata("eventsheets", "came_from", ""))

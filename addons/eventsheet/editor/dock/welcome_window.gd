@tool
class_name EventSheetWelcomeWindow
extends RefCounted

# First-run welcome window (Tools ▸ Welcome…): one question to a page, three pages.
#
# Shown once per project on first run (tracked in editor metadata - nothing committed), and
# reopenable any time from Tools → Welcome or the command palette. How do you make games, what are you
# making, and what to start with: each answer is a radio choice with one line saying what it does.
# Nothing is set, added or opened until Start on the last page; Skip and closing the window change
# nothing. The first answer the project gave last time is the one chosen when the window reopens.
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
## The second page: the behaviours each kind of game adds to the project, by their library folder.
const MAKING_PLATFORMER := "platformer"
const MAKING_TOP_DOWN := "top_down"
const MAKING_OTHER := "other"
const MAKING_BEHAVIOURS: Dictionary = {
	MAKING_PLATFORMER: ["platformer_movement", "health"],
	MAKING_TOP_DOWN: ["eight_direction", "bullet", "health"],
	MAKING_OTHER: [],
}
## The third page: what Start opens.
const START_TOUR := "tour"
const START_SCENE := "scene"
const START_SHOOTER := "shooter"
const START_SHEET := "sheet"
const START_NOTHING := "nothing"
const PAGE_CAME_FROM := 0
const PAGE_MAKING := 1
const PAGE_START := 2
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
const SHOOTER_TOUR_PATH := "res://addons/eventsheet/editor/dock/shooter_tour.gd"
const ATTACH_AND_RUN_PATH := "res://addons/eventsheet/editor/attach_and_run.gd"
const WORKSPACE_DOOR_PATH := "res://addons/eventforge/editor/workspace_door.gd"

var _dock: Control = null
var _welcome_window: ConfirmationDialog = null
## The radio choices of each page, by answer.
var _answers: Dictionary = {}
var _making: Dictionary = {}
var _starts: Dictionary = {}
var _stack: VBoxContainer = null
var _pages: Array[VBoxContainer] = []
var _page: int = PAGE_CAME_FROM
var _back_button: Button = null
## Writes the project's settings to disk after an answer, so they are still there next time Godot
## starts. A test swaps it to watch what would be written.
var save_project: Callable = _save_project_settings


static func _save_project_settings() -> void:
	if Engine.is_editor_hint():
		ProjectSettings.save()


## What one answer sets: {label, says, words, theme, code_panel, guide, start}. `says` is the line
## under the answer; `theme` is a theme file ("" keeps the editor-matching default); `words` is a
## words preset name; `start` is what the last page offers first.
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
				"code_panel": false, "guide": MIGRATION_GUIDE_ID, "start": START_NOTHING}
		CAME_FROM_GDSCRIPT:
			return {"label": EventSheetL10n.translate("I write GDScript"),
				"says": EventSheetL10n.translate("Shows the code beside each sheet"),
				"words": EventSheetWords.PRESET_GODOT, "theme": "",
				"code_panel": true, "guide": "", "start": START_NOTHING}
	return {"label": EventSheetL10n.translate("I'm new to event sheets"),
		"says": EventSheetL10n.translate("Shorter menus"),
		"words": EventSheetWords.PRESET_GODOT, "theme": "",
		"code_panel": false, "guide": "", "start": START_TOUR}


## Wires the dock reference used to parent the window.
func init(dock: Control) -> void:
	_dock = dock


## Called by the plugin at startup: first run per project (editor metadata, nothing committed) pops
## the welcome; after that it lives in Tools → Welcome…. Nothing is set by showing it: Simple Mode
## comes on only from the first answer.
func show_if_first_run() -> void:
	if not Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	# An editor a tool or a render harness started with --script is not a person opening the project.
	if is_scripted_run(OS.get_cmdline_args()):
		return
	var editor_settings: EditorSettings = EditorInterface.get_editor_settings()
	var welcomed: Array = DOCK_REGISTRY.WELCOMED_METADATA
	if bool(editor_settings.get_project_metadata(welcomed[0], welcomed[1], false)):
		return
	editor_settings.set_project_metadata(welcomed[0], welcomed[1], true)
	show()


## Whether the editor was started to run a script (`--script` / `-s`) rather than opened by a person.
static func is_scripted_run(arguments: PackedStringArray) -> bool:
	return EventSheetEditorSettings.is_scripted_run(arguments)


func show() -> void:
	# Built again on each open: the last page offers what the open scene and the project hold now,
	# and a translation dropped in since is read - "drop a CSV in, open the Welcome" is the whole flow.
	EventSheetL10n.rescan()
	if _welcome_window != null:
		_welcome_window.queue_free()
		_welcome_window = null
	_build()
	EventSheetPopupUI.popup_fitted(_welcome_window)
	(_answers[picked()] as CheckBox).grab_focus()


func _build() -> void:
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	dialog.dialog_hide_on_ok = false
	dialog.confirmed.connect(_next)
	_back_button = dialog.add_button(EventSheetL10n.translate("Back"), false)
	_back_button.pressed.connect(_back)
	dialog.cancel_button_text = EventSheetL10n.translate("Skip")
	_welcome_window = dialog
	var stack: VBoxContainer = VBoxContainer.new()
	stack.custom_minimum_size.x = EventSheetPalette.scaled_f(ANSWERS_WIDTH)
	_pages = []
	var came_from: Array = []
	for choice: String in CAME_FROM_CHOICES:
		came_from.append([choice, choice_settings(choice)["label"], choice_settings(choice)["says"]])
	var remembered: String = _remembered_choice()
	_answers = _add_page(stack, EventSheetL10n.translate("How do you usually make games?"), came_from,
		remembered if CAME_FROM_CHOICES.has(remembered) else CAME_FROM_NEW)
	_making = _add_page(stack, EventSheetL10n.translate("What are you making?"), _making_rows(), MAKING_OTHER)
	_stack = stack
	_add_start_page(START_NOTHING)
	dialog.add_child(stack)
	_dock.add_child(dialog)
	_show_page(PAGE_CAME_FROM)


func _add_start_page(chosen: String) -> void:
	_starts = _add_page(_stack, EventSheetL10n.translate("Start with something"), _start_rows(), chosen)


## One page: its question, then `rows` of [answer, words, line under them]. Returns the radios by answer.
func _add_page(stack: VBoxContainer, question_text: String, rows: Array, chosen: String) -> Dictionary:
	var box: VBoxContainer = VBoxContainer.new()
	var question: Label = Label.new()
	question.text = question_text
	box.add_child(question)
	var group: ButtonGroup = ButtonGroup.new()
	var radios: Dictionary = {}
	for row: Array in rows:
		var pair: VBoxContainer = VBoxContainer.new()
		pair.add_theme_constant_override("separation", int(EventSheetPalette.scaled_f(-4.0)))
		var answer: CheckBox = CheckBox.new()
		answer.text = str(row[1])
		answer.button_group = group
		answer.accessibility_description = str(row[2])
		answer.button_pressed = str(row[0]) == chosen
		pair.add_child(answer)
		var indent: MarginContainer = MarginContainer.new()
		indent.add_theme_constant_override("margin_left", int(EventSheetPalette.scaled_f(NOTE_INDENT)))
		var says: Label = Label.new()
		says.text = str(row[2])
		says.add_theme_color_override("font_color", EventSheetPopupUI.secondary_text_color())
		indent.add_child(says)
		pair.add_child(indent)
		box.add_child(pair)
		radios[row[0]] = answer
	stack.add_child(box)
	_pages.append(box)
	return radios


## The second page's rows. Each kind of game is said with the names its behaviours carry in the library.
func _making_rows() -> Array:
	return [
		[MAKING_PLATFORMER, EventSheetL10n.translate("A platformer"), behaviour_names(MAKING_PLATFORMER)],
		[MAKING_TOP_DOWN, EventSheetL10n.translate("A top-down game"), behaviour_names(MAKING_TOP_DOWN)],
		[MAKING_OTHER, EventSheetL10n.translate("Something else"), EventSheetL10n.translate("Adds nothing")],
	]


## "Adds Platformer Movement, Health", from the library's own names.
static func behaviour_names(making: String) -> String:
	var names: PackedStringArray = PackedStringArray()
	for folder: String in MAKING_BEHAVIOURS.get(making, []):
		names.append(str(EventSheetPackCatalog.describe(folder, EventSheetPackLibrary.LIBRARY_ROOT).get("name", folder)))
	return EventSheetL10n.translate("Adds %s") % ", ".join(names)


## The third page's rows: only what can be done in this project, now.
func _start_rows() -> Array:
	var rows: Array = [[START_TOUR, EventSheetL10n.translate("The first tour"),
		EventSheetL10n.translate("Seven short steps, ending in a running game")]]
	var root: Node = _open_scene()
	if root != null and not load(ATTACH_AND_RUN_PATH).attachable(root, "Node").is_empty():
		var scene_name: String = root.scene_file_path.get_file() if not root.scene_file_path.is_empty() else str(root.name)
		rows.append([START_SCENE, EventSheetL10n.translate("My open scene: %s") % scene_name,
			EventSheetL10n.translate("Makes a sheet on a node you choose")])
	if load(SHOOTER_TOUR_PATH).is_offered():
		rows.append([START_SHOOTER, EventSheetL10n.translate("Build a top-down shooter"),
			EventSheetL10n.translate("Ten small steps, playable at the end")])
	rows.append([START_SHEET, EventSheetL10n.translate("A starter sheet"), EventSheetL10n.translate("A finished one to change")])
	rows.append([START_NOTHING, EventSheetL10n.translate("Nothing yet"), EventSheetL10n.translate("Just the editor")])
	return rows


func _open_scene() -> Node:
	return EditorInterface.get_edited_scene_root() if Engine.is_editor_hint() else null


## The pages in the order they are shown: the second only where there is a library to add from.
func _page_order() -> Array[int]:
	if EventSheetPackLibrary.exists():
		return [PAGE_CAME_FROM, PAGE_MAKING, PAGE_START]
	return [PAGE_CAME_FROM, PAGE_START]


func _show_page(page: int) -> void:
	_page = page
	for index: int in range(_pages.size()):
		_pages[index].visible = index == page
	var order: Array[int] = _page_order()
	var at: int = order.find(page)
	_welcome_window.title = EventSheetL10n.translate("Welcome to EventSheets - %d of %d") % [at + 1, order.size()]
	_welcome_window.ok_button_text = EventSheetL10n.translate("Start" if at == order.size() - 1 else "Next")
	_back_button.visible = at > 0
	_welcome_window.get_cancel_button().visible = at == 0


func _next() -> void:
	var order: Array[int] = _page_order()
	var at: int = order.find(_page)
	if at == order.size() - 1:
		_welcome_window.hide()
		finish()
		return
	# The last page is filled on the way to it: a scene Godot was still opening when the window came up
	# is offered, and the first answer says which row is chosen.
	if order[at + 1] == PAGE_START:
		var old: VBoxContainer = _pages.pop_back()
		_stack.remove_child(old)
		old.queue_free()
		_add_start_page(str(choice_settings(picked())["start"]))
	_turn_to(order[at + 1])


func _back() -> void:
	var order: Array[int] = _page_order()
	_turn_to(order[maxi(0, order.find(_page) - 1)])


func _turn_to(page: int) -> void:
	_show_page(page)
	_welcome_window.reset_size()
	if _welcome_window.is_inside_tree():
		for radios: Dictionary in [_answers, _making, _starts]:
			for radio: CheckBox in radios.values():
				if radio.button_pressed and radio.is_visible_in_tree():
					radio.grab_focus()


## The answer chosen in the window right now.
func picked() -> String:
	return _chosen(_answers, CAME_FROM_NEW)


func picked_making() -> String:
	return _chosen(_making, MAKING_OTHER)


func picked_start() -> String:
	return _chosen(_starts, START_NOTHING)


static func _chosen(radios: Dictionary, otherwise: String) -> String:
	for choice: String in radios:
		if (radios[choice] as CheckBox).button_pressed:
			return choice
	return otherwise


func _pick(choice: String) -> void:
	(_answers[choice] as CheckBox).button_pressed = true


## Start: the first answer's settings, then the behaviours, then what was chosen to start with. A
## coroutine: adding behaviours waits for Godot to import them.
func finish() -> void:
	var start: String = picked_start()
	var folders: Array = MAKING_BEHAVIOURS.get(picked_making(), [])
	apply_choice(picked())
	if _dock != null and _dock._library_flow.must_wait():
		# The behaviours come once Godot has read the project; what was chosen to start with opens now.
		_open_start.call_deferred(start)
		start = START_NOTHING
	if not folders.is_empty() and _dock != null:
		await _dock._library_flow.add_folders_to_project(PackedStringArray(folders))
	_open_start.call_deferred(start)


func _open_start(start: String) -> void:
	if _dock == null or start == START_NOTHING:
		return
	# The sheet and its tour are in the workspace, which a first run has not been to yet.
	if Engine.is_editor_hint():
		load(WORKSPACE_DOOR_PATH).show_screen("EventSheet")
	match start:
		START_TOUR:
			_dock.start_tour()
		START_SCENE:
			load(ATTACH_AND_RUN_PATH).offer_new_sheet(_dock)
		START_SHOOTER:
			load(EVENTSHEETS_API_PATH).start_tour(load(SHOOTER_TOUR_PATH).steps())
		START_SHEET:
			_dock._open_start_page()


## Applies the first answer through the settings the rest of the editor already owns. The open sheet
## is left as it was: a look is given to the project, for every sheet with none of its own.
func apply_choice(choice: String) -> void:
	var settings: Dictionary = choice_settings(choice)
	EventSheetWords.apply_preset(str(settings["words"]))
	if _dock != null and _dock.get("_theme_manager") != null:
		_dock._theme_manager.give_every_sheet(str(settings["theme"]), CLASSIC_THEME_PATH)
	ProjectSettings.set_setting("eventsheets/editor/open_code_panel_by_default",
		true if bool(settings["code_panel"]) else null)
	save_project.call()
	# The sheet already open follows the answer at once, not only the next one to be opened.
	if _dock != null and _dock.get("_current_sheet") != null \
			and _dock.is_code_panel_visible() != bool(settings["code_panel"]):
		_dock._code_panel_glue.toggle_code_panel()
	# Only the answer that says it shortens the menus does so.
	if _dock != null and _dock.has_method("set_simple_mode"):
		_dock.set_simple_mode(choice == CAME_FROM_NEW)
	if Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		EditorInterface.get_editor_settings().set_project_metadata("eventsheets", "came_from", choice)
	if not str(settings["guide"]).is_empty():
		(func() -> void: load(EVENTSHEETS_API_PATH).open_docs(str(settings["guide"]))).call_deferred()


func _remembered_choice() -> String:
	if not Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return ""
	return str(EditorInterface.get_editor_settings().get_project_metadata("eventsheets", "came_from", ""))

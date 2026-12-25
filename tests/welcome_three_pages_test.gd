@tool
class_name WelcomeThreePagesTest
extends RefCounted

# The Welcome window asks one question a page. These pins hold the pages apart, hold what each
# offers to what can be done, and hold Start to leaving the open sheet as it was.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "welcome_three_pages_test"
const THEMES := preload("res://addons/eventsheet/theme/theme_files.gd")


static func run() -> bool:
	var host: Control = Control.new()
	var welcome: EventSheetWelcomeWindow = EventSheetWelcomeWindow.new()
	welcome.init(host)
	welcome._build()
	var titles: Array = [_said(welcome)]
	welcome._next()
	titles.append(_said(welcome))
	(welcome._making[EventSheetWelcomeWindow.MAKING_TOP_DOWN] as CheckBox).button_pressed = true
	welcome._next()
	titles.append(_said(welcome))
	var offered: Array = welcome._starts.keys()
	var chosen: String = welcome.picked_start()
	welcome._back()
	var kept: String = welcome.picked_making()
	var library: PackedStringArray = EventSheetPackLibrary.folders()
	var unknown: Array = []
	for folders: Array in EventSheetWelcomeWindow.MAKING_BEHAVIOURS.values():
		unknown.append_array(folders.filter(func(folder: String) -> bool: return not library.has(folder)))
	var ok: bool = SUPPORT.pins(NAME, [
		["one question to a page, with its own buttons", titles, [
			["How do you usually make games?", 1, "Next", true, false],
			["What are you making?", 1, "Next", false, true],
			["Start with something", 1, "Start", false, true]]],
		["with no scene open the last page offers no scene", offered,
			["tour", "shooter", "sheet", "nothing"]],
		["someone new is offered the tour first", chosen, "tour"],
		["Back keeps the answer", kept, "top_down"],
		["every behaviour offered is in the library", unknown, []],
		["the shooter tour is offered only where its scenes are",
			[EventSheetShooterTour.is_offered(), EventSheetShooterTour.is_offered("res://no_such_scene.tscn")], [true, false]],
		["the shooter tour is titled for itself", EventSheetShooterTour.steps()[0]["tour"], "Build a top-down shooter"],
	])
	host.free()
	return _start_leaves_the_tab() and ok


static func _said(welcome: EventSheetWelcomeWindow) -> Array:
	var shown: Array = welcome._pages.filter(func(page: VBoxContainer) -> bool: return page.visible)
	return [(shown[0].get_child(0) as Label).text, shown.size(), welcome._welcome_window.ok_button_text,
		welcome._welcome_window.get_cancel_button().visible, welcome._back_button.visible]


## Start on the answer of another event-sheet editor's user: the look goes to the project, the open
## sheet keeps no style of its own and is not marked unsaved.
static func _start_leaves_the_tab() -> bool:
	var before: String = THEMES.project_default_path()
	var code_panel: Variant = ProjectSettings.get_setting("eventsheets/editor/open_code_panel_by_default", null)
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(EventSheetResource.new())
	dock._dirty = false
	var welcome: EventSheetWelcomeWindow = EventSheetWelcomeWindow.new()
	welcome.init(dock)
	welcome.save_project = func() -> void: pass
	welcome.apply_choice(EventSheetWelcomeWindow.CAME_FROM_SHEETS)
	var given: Array = [THEMES.project_default_path(), dock._current_sheet.editor_style, dock._dirty]
	welcome.apply_choice(EventSheetWelcomeWindow.CAME_FROM_NEW)
	var taken_back: String = THEMES.project_default_path()
	var shortened: Dictionary = {}
	for choice: String in EventSheetWelcomeWindow.CAME_FROM_CHOICES:
		welcome.apply_choice(choice)
		shortened[choice] = dock.is_simple_mode()
	dock.free()
	ProjectSettings.set_setting(THEMES.DEFAULT_SETTING, before if not before.is_empty() else null)
	ProjectSettings.set_setting("eventsheets/editor/open_code_panel_by_default", code_panel)
	return SUPPORT.pins(NAME, [
		["the look goes to every sheet and the tab is left alone", given,
			[EventSheetWelcomeWindow.CLASSIC_THEME_PATH, null, false]],
		["another answer takes it back", taken_back, ""],
		["only the answer that says so shortens the menus", shortened, {"new": true, "sheets": false, "gdscript": false}],
	])

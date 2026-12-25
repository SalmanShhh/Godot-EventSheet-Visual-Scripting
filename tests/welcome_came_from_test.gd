@tool
class_name WelcomeCameFromTest
extends RefCounted

# EventForge - the Welcome window's first question: how do you usually make games?
#
# Each answer sets settings the editor already owns - the words preset, the sheet theme, the
# GDScript panel - and says in one line what it does. These pins hold the table and the lines
# to each other, by value, so the window can never promise one thing and set another:
#   1. what each answer sets;
#   2. each answer and the line under it, word for word;
#   3. the theme an answer names is a file that ships, and the guide it opens is a page that ships.

const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var sheets: Dictionary = EventSheetWelcomeWindow.choice_settings(EventSheetWelcomeWindow.CAME_FROM_SHEETS)
	var godot: Dictionary = EventSheetWelcomeWindow.choice_settings(EventSheetWelcomeWindow.CAME_FROM_GDSCRIPT)
	var fresh: Dictionary = EventSheetWelcomeWindow.choice_settings(EventSheetWelcomeWindow.CAME_FROM_NEW)
	return SUPPORT.pins("welcome_came_from_test", [
		["from another event-sheet editor: still Godot's words, nobody is switched", sheets["words"], EventSheetWords.PRESET_GODOT],
		["and the Classic sheet look", sheets["theme"], "res://addons/eventsheet/themes/classic_sheet_theme.tres"],
		["and the migration guide", sheets["guide"], "guide:GUIDE-MOVING-FROM-ANOTHER-EVENT-SHEET-EDITOR"],
		["from GDScript: Godot's words and the code beside the sheet", [godot["words"], godot["code_panel"]],
			[EventSheetWords.PRESET_GODOT, true]],
		["new: Godot's words, and the last page offers the tour", [fresh["words"], fresh["start"]],
			[EventSheetWords.PRESET_GODOT, EventSheetWelcomeWindow.START_TOUR]],
		["the answer for someone new", [fresh["label"], fresh["says"]],
			["I'm new to event sheets", "Shorter menus"]],
		["the answer for another event-sheet editor", [sheets["label"], sheets["says"]],
			["I use another event sheet editor", "Familiar look, and a guide to what's different"]],
		["the answer for GDScript", [godot["label"], godot["says"]],
			["I write GDScript", "Shows the code beside each sheet"]],
		["the theme it names ships", ResourceLoader.exists(str(sheets["theme"])), true],
		["the guide it opens ships in the Manual", EventSheetDocLibrary.has_page(str(sheets["guide"]).trim_prefix("guide:")), true],
		["and is an id the Manual opens", EventSheetDocExplain.resolve(str(sheets["guide"]))["valid"], true],
	])

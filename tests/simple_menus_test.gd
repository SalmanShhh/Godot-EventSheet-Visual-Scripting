@tool
extends RefCounted
# Simple Mode shortens the five menus of the Menu button and leaves them exactly as they were when it
# goes off.

const SUPPORT := preload("res://tests/support.gd")
const NAMES: Array[String] = ["Sheet", "Add", "Edit", "View", "Tools"]


static func run() -> bool:
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.setup(EventSheetResource.new())
	editor.set_simple_mode(false)
	var root: PopupMenu = editor._view_popup.get_parent() as PopupMenu
	var full: Dictionary = _listing(root)
	editor.set_simple_mode(true)
	var short: Dictionary = _listing(root)
	var ok: bool = SUPPORT.pins("simple_menus_test", [
		["Sheet", short["Sheet"], ["New…", "Open…", "Save", "Save As…", "Sheet Type…", "Behaviour library…",
			"Start page", "Show everything"]],
		["Edit", short["Edit"], ["Copy", "Paste", "Undo", "Redo", "Find References…", "Show everything"]],
		["Add", short["Add"], ["Event", "Condition", "Action", _text(editor, "Add", 15), "Comment",
			"Signal Event…", "Variable…", "Local Variable…", "Global Variable…", "Declare", "Function…",
			"Add blank sub-event", "Make 'Or' block", "Add 'Else'", "Show everything"]],
		["View", short["View"], ["Simple Mode (beginner-friendly)", "Manual beside the sheet", "Collapse and expand",
			"Zoom", "Sheet theme", "Show everything"]],
		["Tools", short["Tools"], ["Find in Project…", "Check Sheet for Errors", "Attach to Selected Node",
			"Welcome…", "Start the Tour…", "Report an Issue…", "Show everything"]],
	])
	ok = _tours_name_shown_entries(root) and ok
	ok = _kept_from_another_session() and ok
	# A pick from a short menu presses the same item of the full one.
	var pressed: Array[int] = []
	var full_edit: PopupMenu = root.find_child("EventSheetEditMenu", false, false) as PopupMenu
	full_edit.id_pressed.connect(func(id: int) -> void: pressed.append(id))
	var short_edit: PopupMenu = root.find_child("EventSheetEditMenuSimple", false, false) as PopupMenu
	short_edit.id_pressed.emit(0)
	ok = SUPPORT.check("simple_menus_test", "a pick reaches the full menu", pressed, [0]) and ok
	short_edit.id_pressed.emit(9870)
	ok = SUPPORT.check("simple_menus_test", "Show everything turns Simple Mode off",
		editor.is_simple_mode(), false) and ok
	ok = SUPPORT.check("simple_menus_test", "and the menus are what they were", _listing(root), full) and ok
	print("simple_menus_test entries: full %d, simple %d" % [_count(full), _count(short)])
	editor.free()
	return ok


## An editor whose project was left in Simple Mode.
class LeftInSimpleMode extends EventSheetEditor:
	func _saved_simple_mode() -> bool:
		return true


## Reopened, the menus are short, the tick is on and the Add toolbar is there without anything pressed.
static func _kept_from_another_session() -> bool:
	var editor: EventSheetEditor = LeftInSimpleMode.new()
	editor.setup(EventSheetResource.new())
	var root: PopupMenu = editor._view_popup.get_parent() as PopupMenu
	var ok: bool = SUPPORT.pins("simple_menus_test", [
		["the menus are short after a restart", _listing(root)["Edit"],
			["Copy", "Paste", "Undo", "Redo", "Find References…", "Show everything"]],
		["the entry is ticked", editor._view_popup.is_item_checked(editor._view_popup.get_item_index(11)), true],
		["the Add toolbar is there", editor._beginner_toolbar._strip.visible, true],
		["the sheet reads as it did", editor._viewport.reading_mode, true],
		["and the bottom line says only what was opened", editor._status_label.text, "Loaded: (unsaved EventSheet)"],
	])
	editor.free()
	return ok


## Every menu path a tour's words send the reader to is an entry of the short menus `root` shows now: the
## answer that offers the tours is the one that shortens the menus.
static func _tours_name_shown_entries(root: PopupMenu) -> bool:
	var steps: Array[Dictionary] = load("res://addons/eventsheet/editor/dock/tour_window.gd").steps()
	steps.append_array(EventSheetShooterTour.steps())
	for tour: Dictionary in EventSheetGDScriptTours.tours():
		steps.append_array(EventSheetGDScriptTours.steps(str(tour["id"])))
	var named: RegEx = RegEx.create_from_string("\\b(Sheet|Add|Edit|View|Tools) [>▸] ([A-Z][A-Za-z ']*?)(?: [>▸] ([A-Z]\\w*))?(?=[:.,;)]| gives| and|$)")
	var found: Array = []
	var missing: Array = []
	for step: Dictionary in steps:
		for path: RegExMatch in named.search_all("%s\n%s" % [step.get("body", ""), step.get("task", "")]):
			if found.has(path.get_string()):
				continue
			found.append(path.get_string())
			var menu: PopupMenu = root
			for part: int in range(1, 4):
				if path.get_string(part).is_empty():
					continue
				var at: int = _index_of(menu, path.get_string(part)) if menu != null else -1
				if at < 0:
					missing.append(path.get_string())
					break
				menu = menu.get_item_submenu_node(at)
	return SUPPORT.pins("simple_menus_test", [
		["the menu paths the tours name", found, ["Add > Variable", "Tools > Start the Tour", "Add > Function",
			"Add > Declare > Signal", "Add > Declare > Enum"]],
		["each is in the short menus", missing, []],
	])


static func _index_of(menu: PopupMenu, words: String) -> int:
	for index: int in range(menu.item_count):
		if menu.get_item_text(index).trim_suffix("…") == words:
			return index
	return -1


## Each group's name -> the words of the entries it shows, rules left out.
static func _listing(root: PopupMenu) -> Dictionary:
	var found: Dictionary = {}
	for index: int in range(root.item_count):
		var menu: PopupMenu = root.get_item_submenu_node(index)
		if menu == null or not NAMES.has(root.get_item_text(index)):
			continue
		var words: Array = []
		for item: int in range(menu.item_count):
			if not menu.is_item_separator(item):
				words.append(menu.get_item_text(item))
		found[root.get_item_text(index)] = words
	return found


static func _text(editor: EventSheetEditor, group: String, id: int) -> String:
	var menu: PopupMenu = (editor._view_popup.get_parent() as PopupMenu).find_child(
		"EventSheet%sMenu" % group, false, false) as PopupMenu
	return menu.get_item_text(menu.get_item_index(id))


static func _count(listing: Dictionary) -> int:
	var total: int = 0
	for words: Variant in listing.values():
		total += (words as Array).size()
	return total

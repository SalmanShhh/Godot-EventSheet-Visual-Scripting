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
			"Signal Event…", "Variable…", "Local Variable…", "Global Variable…", "Function…",
			"Add blank sub-event", "Make 'Or' block", "Add 'Else'", "Show everything"]],
		["View", short["View"], ["Simple Mode (beginner-friendly)", "Manual beside the sheet", "Collapse and expand",
			"Zoom", "Sheet theme", "Show everything"]],
		["Tools", short["Tools"], ["Find in Project…", "Check Sheet for Errors", "Attach to Selected Node",
			"Welcome…", "Start the Tour…", "Report an Issue…", "Show everything"]],
	])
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

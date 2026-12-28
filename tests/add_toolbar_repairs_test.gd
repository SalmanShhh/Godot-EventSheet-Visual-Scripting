# Godot EventSheets - what the Add toolbar says on hover, and what its Group button does
#
# Every button names a key, the key is read as the mouse arrives so a rebound one shows, the Variable
# button names the field its window really has, and the naming window a new group asks for is asked by
# a method that exists, of the group the sheet holds after the edit.
@tool
class_name AddToolbarRepairsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "add_toolbar_repairs_test"
const REQUESTS_PATH := "res://addons/eventsheet/editor/dock/add_row_requests.gd"
const NAMING_PATH := "res://addons/eventsheet/editor/dock/new_group_naming.gd"


static func run() -> bool:
	var ok: bool = true
	ok = _test_every_button_names_a_key() and ok
	ok = _test_a_rebound_key_shows_on_the_next_hover() and ok
	ok = _test_the_variable_button_names_what_its_window_has() and ok
	ok = _test_the_deferred_calls_name_methods_that_exist() and ok
	ok = _test_the_new_group_is_the_one_the_sheet_holds() and ok
	return ok


static func _test_every_button_names_a_key() -> bool:
	var keyless: PackedStringArray = PackedStringArray()
	for entry: Variant in EventSheetBeginnerToolbar.BUTTONS:
		var id: String = str((entry as Array)[0])
		var action: String = str((entry as Array)[2])
		var binding: String = "" if action.is_empty() else EventSheetShortcuts.binding_for(action)
		if binding.is_empty() or not EventSheetBeginnerToolbar.tooltip_for(id).ends_with("(%s)" % binding):
			keyless.append(id)
	return SUPPORT.check(TEST_NAME, "every button names its key on hover", keyless, PackedStringArray())


static func _test_a_rebound_key_shows_on_the_next_hover() -> bool:
	var root: Node = Node.new()
	var strip: Control = EventSheetBeginnerToolbar.new().build(root)
	var action: Button = strip.get_children().filter(func(child: Node) -> bool: return child is Button)[3]
	var before: String = action.tooltip_text.get_slice("  (", 1)
	EventSheetShortcuts.set_binding("add_action", "K")
	action.mouse_entered.emit()
	var rebound: String = action.tooltip_text.get_slice("  (", 1)
	EventSheetShortcuts.reset("add_action")
	action.mouse_entered.emit()
	var back: String = action.tooltip_text.get_slice("  (", 1)
	root.free()
	return SUPPORT.pins(TEST_NAME, [
		["the Action button starts on A", before, "A)"],
		["a key bound since shows as the mouse arrives", rebound, "K)"],
		["and so does the key put back", back, "A)"],
	])


static func _test_the_variable_button_names_what_its_window_has() -> bool:
	var tooltip: String = EventSheetBeginnerToolbar.tooltip_for("add_variable")
	return SUPPORT.pins(TEST_NAME, [
		["no Scope list is promised", tooltip.contains("Scope list"), false],
		["it names the switch, the field and the answer the window has",
			[tooltip.contains("Advanced"), tooltip.contains("Belongs to"), tooltip.contains("The whole project")],
			[true, true, true]],
	])


static func _test_the_deferred_calls_name_methods_that_exist() -> bool:
	var dock: EventSheetEditor = EventSheetEditor.new()
	var requests: Object = dock._add_rows
	var pattern: RegEx = RegEx.create_from_string("(\\b_?dock\\.)?\\bcall_deferred\\(\"(\\w+)\"")
	var missing: PackedStringArray = PackedStringArray()
	var text: String = FileAccess.get_file_as_string(REQUESTS_PATH)
	if FileAccess.file_exists(NAMING_PATH):
		text += FileAccess.get_file_as_string(NAMING_PATH)
	for found: RegExMatch in pattern.search_all(text):
		var target: Object = dock if not found.get_string(1).is_empty() else requests
		if not target.has_method(found.get_string(2)):
			missing.append(found.get_string(2))
	dock.free()
	return SUPPORT.check(TEST_NAME, "every deferred call of the add paths names a method its object has",
		missing, PackedStringArray())


static func _test_the_new_group_is_the_one_the_sheet_holds() -> bool:
	var naming: GDScript = load(NAMING_PATH) if ResourceLoader.exists(NAMING_PATH) else null
	if naming == null:
		return SUPPORT.check(TEST_NAME, "there is something to find the new group after the edit", false, true)
	var sheet: EventSheetResource = EventSheetResource.new()
	var outer: EventGroup = EventGroup.new()
	var earlier: EventGroup = EventGroup.new()
	var made: EventGroup = EventGroup.new()
	var holder: EventRow = EventRow.new()
	outer.events.append(earlier)
	holder.sub_events.append(made)
	sheet.events.append(outer)
	sheet.events.append(holder)
	# The editor's undo manager runs the step it commits, which puts a copy of the sheet in place.
	var now: EventSheetResource = sheet.duplicate(true)
	var twin: EventGroup = (now.events[1] as EventRow).sub_events[0]
	return SUPPORT.pins(TEST_NAME, [
		["the copy's group is found, not the one that was made", naming.call("live_group", sheet, now, made) == twin, true],
		["an edit that replaced nothing keeps it", naming.call("live_group", sheet, sheet, made) == made, true],
	])

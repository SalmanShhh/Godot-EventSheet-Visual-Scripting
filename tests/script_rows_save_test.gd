# Godot EventSheets - the scripts window writes nothing until Save, and Save loses nothing.
#
# Ticks, sentences, old names, added and removed scripts are held in the window: Cancel drops them and
# leaves every file, the sheet and the project setting as they were. Save writes each script that
# changed once; one with unsaved changes in Godot's script editor, one that is read-only and one that
# changed on disk are left as they are, named, and keep what was chosen.
@tool
class_name ScriptRowsSaveTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const WINDOW_PATH := "res://addons/eventsheet/editor/dock/script_rows_window.gd"
const FIRST: String = "extends Node\n\n\nfunc jump(height: int) -> void:\n\tpass\n\n\nfunc land() -> void:\n\tpass\n"
const SECOND: String = "extends Node\n\n\n@export var coins: int = 0\n"


static func run() -> bool:
	ProjectSettings.set_setting(EventSheetDock.TAUGHT_PROVIDERS_SETTING, null)
	var first: String = SUPPORT.own_path("script_rows_first.gd")
	var second: String = SUPPORT.own_path("script_rows_second.gd")
	_put(first, FIRST)
	# A byte order mark and Windows line ends, which a write has to keep.
	_put(second, "\ufeff" + SECOND.replace("\n", "\r\n"))
	var second_bytes: PackedByteArray = FileAccess.get_file_as_bytes(second)

	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.setup(EventSheetResource.new())
	dock.add_ace_provider_script(first)
	var window: RefCounted = load(WINDOW_PATH).new()
	var unsaved: Dictionary = {}
	window.unsaved_scripts = func() -> Dictionary: return unsaved

	# Every kind of change, then Cancel.
	window.open(dock, first)
	_tick(window, first, "land", false)
	window.hold_sentence(first, _row(window, first, "jump"), "Jump {height} high")
	window.ask_old_name(_item(window, first, "jump"))
	(window._record(first)["old_names"] as Dictionary)["jump"] = "hop"
	window.add_script(second)
	_tick(window, second, "coins", false)
	window.remove_script(first)
	var ok: bool = SUPPORT.pins("script_rows_save_test", [
		["removing and adding only change the list", [_listed(window), dock._providers_glue.get_ace_provider_scripts()], [[second.get_file()], PackedStringArray([first])]],
		["and no file", [_text(first), FileAccess.get_file_as_bytes(second)], [FIRST, second_bytes]],
	])
	window.window().canceled.emit()
	window.open(dock, first)
	ok = SUPPORT.pins("script_rows_save_test", [
		["after Cancel the list is the sheet's own", _listed(window), [first.get_file()]],
		["every row is as the script says", [_item(window, first, "land").is_checked(0), _item(window, first, "jump").get_text(window.WORDS_COLUMN)], [true, "Jump {height}"]],
	]) and ok

	# A tick survives adding, removing and a sentence; the rows of one variable tick together.
	_tick(window, first, "land", false)
	window.add_script(second)
	_tick(window, second, "coins", false)
	window.hold_sentence(first, _row(window, first, "jump"), "Jump {height} high")
	var together: Array = []
	var item: TreeItem = _head(window, second).get_first_child()
	while item != null:
		together.append([item.is_checked(0), item.get_button_by_id(window.WHERE_COLUMN, window.SENTENCE_BUTTON)])
		item = item.get_next()
	ok = SUPPORT.pins("script_rows_save_test", [
		["the tick is still held", _item(window, first, "land").is_checked(0), false],
		["an unticked row has no pencil", _item(window, first, "land").get_button_by_id(window.WHERE_COLUMN, window.SENTENCE_BUTTON), -1],
		["the rows of one variable untick together", together, [[false, -1], [false, -1], [false, -1], [false, -1]]],
	]) and ok

	# Save with the first open and unsaved in Godot's script editor: it is left alone, the other is written.
	unsaved[first] = true
	window._apply()
	var written_second: PackedByteArray = FileAccess.get_file_as_bytes(second)
	ok = SUPPORT.pins("script_rows_save_test", [
		["the unsaved script is not written", _text(first), FIRST],
		["it is named", window._line.text.contains(first.get_file()) and window._line.text.contains("not saved"), true],
		["the other one is", _text(second).contains("@ace_hidden"), true],
		["with its byte order mark and line ends", [written_second[0], written_second.get_string_from_utf8().count("\r\n"), written_second.get_string_from_utf8().count("\n")], [0xEF, 5, 5]],
		["the sheet takes the added script", dock._providers_glue.get_ace_provider_scripts(), PackedStringArray([first, second])],
		["what was not written is still chosen", [_item(window, first, "land").is_checked(0), _item(window, first, "jump").get_text(window.WORDS_COLUMN)], [false, "Jump {height} high"]],
	]) and ok

	ok = SUPPORT.pins("script_rows_save_test", [["a sentence written is named in the line, not as members shown again",
		[window._line.text.contains("members are shown again"),
			load("res://addons/eventsheet/ace/annotation_writer.gd").annotation_lines({"member": "jump", "display_template": "Jump {height} high"})],
		[false, PackedStringArray(["# @ace_display_template(\"Jump {height} high\")"])]]]) and ok

	# Read-only.
	unsaved.clear()
	if OS.get_name() in ["Windows", "macOS"]:
		FileAccess.set_read_only_attribute(first, true)
		window._apply()
		FileAccess.set_read_only_attribute(first, false)
		ok = SUPPORT.pins("script_rows_save_test", [
			["a read-only script is left whole", _text(first), FIRST],
			["and said", window._line.text.contains(first.get_file()), true],
			["with no temporary file beside it", FileAccess.file_exists(first + ".efwrite.tmp"), false],
		]) and ok

	# Changed on disk while the window is open: read again, then written over the new text.
	var changed: String = FIRST + "\n\nfunc roll() -> void:\n\tpass\n"
	_put(first, changed)
	(window._record(first)["old_names"] as Dictionary)["jump"] = "hop"
	window._apply()
	ok = SUPPORT.pins("script_rows_save_test", [
		["a script changed on disk is not written at once", _text(first), changed],
		["and said", window._line.text.contains("changed on disk"), true],
	]) and ok
	window._apply()
	ok = SUPPORT.pins("script_rows_save_test", [
		["the next Save writes the tick and the sentence over the new text", [_text(first).contains("@ace_hidden\nfunc land"),
			_text(first).contains("@ace_display_template(\"Jump {height} high\")\nfunc jump"), _text(first).contains("func roll() -> void:\n\tpass\n")], [true, true, true]],
		["and the old name is added as a stand-in", _text(first).contains("func hop(height: int) -> void:\n\tjump(height)"), true],
		["and nothing is left to say", window._problems, PackedStringArray()],
	]) and ok

	# Removing from every sheet waits for Save too, and is said first.
	ProjectSettings.set_setting(EventSheetDock.TAUGHT_PROVIDERS_SETTING, PackedStringArray([second]))
	dock.remove_ace_provider_script(second)
	window.open(dock, second)
	window.remove_script(second)
	ok = SUPPORT.pins("script_rows_save_test", [
		["said before Save", window._line.text, "Save removes %s from every sheet." % second.get_file()],
		["the setting waits", PackedStringArray(ProjectSettings.get_setting(EventSheetDock.TAUGHT_PROVIDERS_SETTING, PackedStringArray())).size(), 1],
	]) and ok

	# The buttons at the end of a line (a tree reads the real pointer, so the click is given as its signal).
	var head: TreeItem = _head(window, first)
	window.tree().button_clicked.emit(head, 1, window.REMOVE_BUTTON, MOUSE_BUTTON_LEFT)
	ok = SUPPORT.pins("script_rows_save_test", [["the remove button takes its script off the list", _head(window, first) == null, true]]) and ok

	window.window().free()
	dock.free()
	ProjectSettings.set_setting(EventSheetDock.TAUGHT_PROVIDERS_SETTING, null)
	return ok


static func _put(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


static func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


static func _listed(window: RefCounted) -> Array:
	var found: Array = []
	var head: TreeItem = window.tree().get_root().get_first_child()
	while head != null:
		found.append(head.get_text(window.WORDS_COLUMN))
		head = head.get_next()
	return found


static func _head(window: RefCounted, path: String) -> TreeItem:
	var head: TreeItem = window.tree().get_root().get_first_child()
	while head != null and head.get_text(window.WORDS_COLUMN) != path.get_file():
		head = head.get_next()
	return head


static func _item(window: RefCounted, path: String, member: String) -> TreeItem:
	var item: TreeItem = _head(window, path).get_first_child()
	while item != null:
		if str((item.get_metadata(0) as Dictionary)["row"].get("member", "")) == member:
			return item
		item = item.get_next()
	return null


static func _row(window: RefCounted, path: String, member: String) -> Dictionary:
	return (_item(window, path, member).get_metadata(0) as Dictionary)["row"]


static func _tick(window: RefCounted, path: String, member: String, on: bool) -> void:
	var item: TreeItem = _item(window, path, member)
	item.set_checked(0, on)
	window._on_ticked(item)

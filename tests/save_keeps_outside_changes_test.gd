# Godot EventSheets - a save never writes over a file that changed outside without a word
#
# Every write of a sheet compares the file's bytes with what the tab was opened from or last saved as.
# A save by hand asks; a save that cannot ask leaves the sheet, keeps its edits and names it; taking
# the file on disk leaves one tab, not unsaved, and nothing later writes the rejected edits back.
@tool
class_name SaveKeepsOutsideChangesTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const UNSAVED := preload("res://addons/eventsheet/editor/dock/unsaved_sheets.gd")
const P := "save_keeps_outside_changes_test"
const OPENED := "extends Node\n\nvar hp: int = 1\n"
const THEIRS := "extends Node\n\nvar hp: int = 2\n"


class NoopUndoManager:
	extends RefCounted

	func create_action(_name: String, _merge_mode: int = 0, _custom_context: Object = null) -> void:
		pass

	func add_do_method(_object: Variant, _method: StringName = &"", _a: Variant = null, _b: Variant = null) -> void:
		pass

	func add_undo_method(_object: Variant, _method: StringName = &"", _a: Variant = null, _b: Variant = null) -> void:
		pass

	func commit_action(_execute: bool = true) -> void:
		pass


static func run() -> bool:
	var rows: Array = []
	var first: String = SUPPORT.own_path("outside_first.gd")
	var second: String = SUPPORT.own_path("outside_second.gd")
	_put(first, OPENED)
	_put(second, OPENED)
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.set_undo_redo_manager(NoopUndoManager.new())
	editor.setup(EventSheetResource.new())
	var watcher: RefCounted = editor._external_watcher

	# A change nobody told the editor about, then Ctrl+S.
	_open_and_edit(editor, first)
	_put(first, THEIRS)
	editor._sheet_io._on_save_requested()
	var asked: ConfirmationDialog = watcher._external_reload_dialog
	rows.append_array([
		["a save by hand leaves the newer file alone", _read(first), THEIRS],
		["and keeps the edits", editor._dirty, true],
		["and asks, saying nothing was saved",
			(asked.find_child("Say", true, false) as Label).text.begins_with("Nothing was saved") if asked != null else false, true],
		["naming the file", asked.title if asked != null else "", "%s changed outside the editor" % first.get_file()],
		["keeping is the blue answer", asked.ok_button_text if asked != null else "", "Keep mine"],
	])

	# Closing the question chooses nothing; Keep mine is what allows the next save.
	asked.canceled.emit()
	editor._sheet_io._on_save_requested()
	rows.append(["after Esc a save still leaves the file alone", _read(first), THEIRS])
	watcher._external_reload_dialog.confirmed.emit()
	rows.append(["Keep mine writes nothing by itself", _read(first), THEIRS])
	editor._sheet_io._on_save_requested()
	rows.append(["the next save writes mine", [_read(first).contains("# mine"), editor._dirty], [true, false]])
	var kept: PackedStringArray = EventSheetBackups.list_backups(first)
	rows.append(["and the other version is in Sheet Backups",
		FileAccess.get_file_as_string(kept[0]) if not kept.is_empty() else "no backup", THEIRS])

	# Save All, with the changed sheet in a background tab.
	_put(first, OPENED)
	_open_and_edit(editor, second)
	var first_tab: int = _tab_of(editor, first)
	editor._activate_tab(first_tab)
	editor._load_sheet_from_path(first)
	first_tab = editor._active_tab_index
	watcher.remember()
	editor._current_sheet.read_only = false
	editor._current_sheet.events.append(_comment("# mine too"))
	editor._dirty = true
	editor._activate_tab(_tab_of(editor, second))
	_put(first, THEIRS)
	var failed: PackedStringArray = UNSAVED.save_dirty_tabs(editor)
	rows.append_array([
		["Save All leaves the changed file alone", _read(first), THEIRS],
		["and names it", failed.size() == 1 and failed[0].begins_with(first.get_file() + ": "), true],
		["and keeps its edits", bool(editor._open_tabs[first_tab].get("dirty", false)), true],
		["and writes the other one", _read(second).contains("# mine"), true],
		["and raises no question", is_instance_valid(watcher._external_reload_dialog) and watcher._external_reload_dialog.visible, false],
		["Godot's own question names why", UNSAVED.status_text(editor).contains("changed on disk"), true],
	])

	# Taking the file on disk: one tab for it, not unsaved, and a later save run changes nothing.
	editor._activate_tab(first_tab)
	var tabs: int = editor._open_tabs.size()
	var replaced_id: String = editor._tab_state.tab_id(editor._active_tab_index)
	watcher.use_file_on_disk()
	rows.append_array([
		["using the file on disk adds no tab", editor._open_tabs.size(), tabs],
		["and leaves it not unsaved", editor._dirty, false],
		["and unlocked, as it was", editor._current_sheet.read_only, false],
		["and showing the file", str(EventSheetCompiler.echo(editor._current_sheet).get("output", "")), THEIRS],
	])
	UNSAVED.save_dirty_tabs(editor)
	rows.append(["a save run after it leaves the bytes alone", _read(first), THEIRS])

	rows.append(["an undo step of the replaced version says what replaced it",
		watcher.gone_step_words(replaced_id).contains("the file on disk replaced"), true])

	# Only the time moved (a checkout): quiet. Two writes within one second: seen.
	_put(first, THEIRS)
	editor._external_mtime = 1
	rows.append(["the same bytes at another time are not a change", watcher.sheet_changed_on_disk(), false])
	_put(first, OPENED)
	rows.append(["other bytes within the same second are", watcher.sheet_changed_on_disk(), true])

	# The file already says what the save would write: nothing would be lost, so nothing is asked.
	_put(first, THEIRS)
	editor._current_sheet.events.append(_comment("# both"))
	editor._dirty = true
	var same: String = str(EventSheetCompiler.echo(editor._current_sheet).get("output", ""))
	_put(first, same)
	watcher._external_reload_dialog = null
	editor._sheet_io._on_save_requested()
	rows.append(["a file already holding the save is saved without a question",
		[editor._dirty, watcher._external_reload_dialog == null], [false, true]])

	# A preview that changed outside is read again in its own tab.
	_put(second, OPENED)
	editor._activate_tab(_tab_of(editor, second))
	editor._current_sheet.read_only = true
	editor._dirty = false
	_put(second, THEIRS)
	tabs = editor._open_tabs.size()
	watcher.prompt_external_reload_if_changed()
	rows.append(["a changed preview stays one tab", [editor._open_tabs.size(), editor._dirty, editor._current_sheet.read_only],
		[tabs, false, true]])

	# A resource sheet is held to the same rule.
	var resource_path: String = SUPPORT.own_path("outside_resource.tres")
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.variables = {"hp": {"type": "int", "default": 1, "exported": false}}
	ResourceSaver.save(sheet, resource_path)
	editor._load_sheet_from_path(resource_path)
	var other: EventSheetResource = EventSheetResource.new()
	other.variables = {"hp": {"type": "int", "default": 7, "exported": false}}
	ResourceSaver.save(other, resource_path)
	var theirs: String = _read(resource_path)
	editor._dirty = true
	editor._sheet_io._on_save_requested()
	rows.append(["a changed .tres is not written over", [_read(resource_path) == theirs, editor._dirty], [true, true]])

	# Godot writes an edited resource itself before the plugin is asked to save: that write is not a change
	# made outside, so the script is compiled and nothing is asked.
	var own: String = SUPPORT.own_path("outside_own.tres")
	ResourceSaver.save(sheet, own)
	editor._load_sheet_from_path(own)
	editor._current_sheet.events.append(_comment("# after the edit"))
	editor._dirty = true
	ResourceSaver.save(editor._current_sheet, own)
	watcher._external_reload_dialog = null
	var named: PackedStringArray = UNSAVED.save_dirty_tabs(editor)
	rows.append_array([
		["Godot's own write of a .tres is not taken for an outside change", Array(named).filter(
			func(line: String) -> bool: return line.begins_with(own.get_file())), []],
		["so the tab is saved", editor._dirty, false],
		["its script is compiled", _read(own.get_basename() + "_generated.gd").contains("# after the edit"), true],
		["and nothing is asked", watcher._external_reload_dialog == null, true],
	])

	# With backups switched off, each answer of the question still keeps the version it throws away.
	var off: String = SUPPORT.own_path("outside_off.gd")
	var was: Variant = ProjectSettings.get_setting("eventsheets/editor/backup_count", null)
	ProjectSettings.set_setting("eventsheets/editor/backup_count", 0)
	_put(off, OPENED)
	_open_and_edit(editor, off)
	var mine: String = str(EventSheetCompiler.echo(editor._current_sheet).get("output", ""))
	_put(off, THEIRS)
	watcher._external_reload_dialog = null
	editor._sheet_io._on_save_requested()
	watcher._external_reload_dialog.confirmed.emit()
	var copies: PackedStringArray = EventSheetBackups.list_backups(off)
	rows.append(["Keep mine keeps the file's version with backups off",
		FileAccess.get_file_as_string(copies[0]) if not copies.is_empty() else "none", THEIRS])
	_put(off, OPENED)
	watcher.use_file_on_disk()
	copies = EventSheetBackups.list_backups(off)
	rows.append_array([
		["and using the file keeps the edits", FileAccess.get_file_as_string(copies[0]) if not copies.is_empty() else "none", mine],
		["without dropping the older copy", copies.size(), 2],
	])
	ProjectSettings.set_setting("eventsheets/editor/backup_count", was)

	editor.free()
	for made: String in [first, second, resource_path, off, own]:
		for backup: String in EventSheetBackups.list_backups(made):
			DirAccess.remove_absolute(backup)
	return SUPPORT.pins(P, rows)


static func _open_and_edit(editor: EventSheetEditor, path: String) -> void:
	editor._load_sheet_from_path(path)
	editor._current_sheet.read_only = false
	editor._current_sheet.events.append(_comment("# mine"))
	editor._dirty = true


static func _comment(text: String) -> RawCodeRow:
	var row: RawCodeRow = RawCodeRow.new()
	row.code = text
	return row


static func _tab_of(editor: EventSheetEditor, path: String) -> int:
	for index: int in range(editor._open_tabs.size()):
		if str(editor._open_tabs[index].get("path", "")) == path:
			return index
	return -1


static func _put(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


static func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path)

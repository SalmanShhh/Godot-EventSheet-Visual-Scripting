# Godot EventSheets - a script that is not UTF-8 text is shown and never written
#
# Reading it replaces the letters that are not UTF-8, so one added row would write those replacements over
# lines nobody touched. It opens read-only, says why, takes no edit, and no save writes it.
@tool
class_name NonUtf8ScriptReadOnlyTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "non_utf8_script_read_only_test"


static func run() -> bool:
	var path: String = SUPPORT.own_path("latin1.gd")
	var bytes: PackedByteArray = "extends Node\n\nvar name_of: String = \"caf".to_ascii_buffer()
	bytes.append_array(PackedByteArray([0xE9, 0x22, 0x0A]))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.setup(EventSheetResource.new())
	editor._load_sheet_from_path(path)
	var said: String = editor._status_label.tooltip_text
	editor._preview_glue._on_preview_edit_requested()
	var rows: Array = [
		["opening says why", said.contains("not UTF-8"), true],
		["it stays read-only", editor._current_sheet.read_only, true],
		["an edit is refused", editor._perform_undoable_sheet_edit("x", func() -> bool: return true), false],
	]
	editor._sheet_io._on_save_requested()
	rows.append(["Save says why, not to edit it first", editor._status_label.tooltip_text.contains("not UTF-8"), true])
	editor._current_sheet.read_only = false
	editor._dirty = true
	editor._sheet_io._on_save_requested()
	rows.append_array([
		["no save writes it", FileAccess.get_file_as_bytes(path), bytes],
		["and Save All names why", str(load("res://addons/eventsheet/editor/dock/unsaved_sheets.gd")
			.refusal_reason(editor._current_sheet, path)).contains("not UTF-8"), true],
	])
	editor.free()
	return SUPPORT.pins(P, rows)

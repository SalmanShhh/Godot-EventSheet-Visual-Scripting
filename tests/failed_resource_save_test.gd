# Godot EventSheets - a .tres save that does not reach the file is not reported as saved
#
# In the editor ResourceSaver answers OK when the rename of its temporary file fails. The tab must stay
# unsaved, say so, and leave no temporary file behind. A read-only file stands for that here, where the
# system keeps the mark; the temporary file a failed rename leaves is told by its name.
@tool
class_name FailedResourceSaveTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "failed_resource_save_test"


static func run() -> bool:
	var folder: String = SUPPORT.own_path("failed_resource_save")
	DirAccess.make_dir_recursive_absolute(folder)
	var path: String = folder.path_join("held.tres")
	ResourceSaver.save(EventSheetResource.new(), path)
	var opened: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.setup(EventSheetResource.new())
	editor._load_sheet_from_path(path)
	var comment: CommentRow = CommentRow.new()
	comment.text = "# edit"
	editor._current_sheet.events.append(comment)
	editor._dirty = true
	var rows: Array = []
	if OS.get_name() in ["Windows", "macOS"]:
		FileAccess.set_read_only_attribute(path, true)
		editor._sheet_io._on_save_requested()
		FileAccess.set_read_only_attribute(path, false)
		rows.append_array([
			["a read-only file leaves the tab unsaved", editor._dirty, true],
			["and its bytes alone", FileAccess.get_file_as_bytes(path), opened],
			["and the line names it", editor._status_label.tooltip_text.contains("held.tres"), true],
			["and no temporary file is left", Array(DirAccess.get_files_at(folder)).filter(
				func(name: String) -> bool: return name.ends_with(".tmp")), []],
		])
	_put(folder.path_join("held.tres123.tmp"))
	_put(folder.path_join("held.tres.efwrite.tmp"))
	rows.append(["only the safe save's own leftovers are taken for one",
		Array(load("res://addons/eventsheet/editor/dock/sheet_resource_file.gd")._leftovers(path)), ["held.tres123.tmp"]])
	editor._sheet_io._on_save_requested()
	rows.append_array([
		["once free it saves", editor._dirty, false],
		["and the file holds the sheet", load("res://addons/eventsheet/editor/dock/sheet_resource_file.gd").holds(path, editor._current_sheet), true],
	])
	editor.free()
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
	return SUPPORT.pins(P, rows)


static func _put(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.close()

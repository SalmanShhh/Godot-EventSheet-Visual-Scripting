# EventForge - Save As a .tres from a sheet opened from a .gd.
#
# The .gd stays on disk and every scene that uses it keeps running it, while the new .tres writes a
# generated script of its own that nothing uses yet. The status line says so and names the script to
# attach. A save that fails leaves the tab linked to the .gd it came from instead of unlinking it first.
@tool
class_name SaveAsTresFromGdTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
static var folder: String = SUPPORT.own_path("save_as_tres_fixture")
static var source_gd: String = SUPPORT.own_path("save_as_tres_fixture/mover.gd")
const SOURCE: String = "extends Node2D\n\n\nfunc _ready() -> void:\n\tprint(\"hi\")\n"


static func run() -> bool:
	var ok: bool = true
	DirAccess.make_dir_recursive_absolute(folder)
	var file: FileAccess = FileAccess.open(source_gd, FileAccess.WRITE)
	file.store_string(SOURCE)
	file.close()
	var dock: EventSheetEditor = EventSheetEditor.new()
	dock._load_sheet_from_path(source_gd)
	dock._preview_glue._on_preview_edit_requested()

	# A save that fails: the tab is still the .gd's sheet, and the line says which file and why.
	dock._sheet_io._save_sheet_to_path(folder + "/no_such_folder/mover_copy.tres")
	ok = _check("a failed save leaves the sheet linked to its .gd", dock._current_sheet.external_source_path, source_gd) and ok
	ok = _check("and says so in plain words", _said(dock).contains("mover_copy.tres") and _said(dock).contains("still linked to mover.gd"), true) and ok
	ok = _check("and is shown as a problem", dock._status_label.text.begins_with("⚠"), true) and ok

	# A save that works: scenes still run the .gd, and the line names the script that is written for the .tres.
	dock._sheet_io._save_sheet_to_path(folder + "/mover_copy.tres")
	ok = _check("the sheet is no longer linked to the .gd", dock._current_sheet.external_source_path, "") and ok
	ok = _check("the line says scenes still run the .gd", _said(dock).contains("Scenes still run mover.gd"), true) and ok
	ok = _check("and names the script to attach instead", _said(dock).contains("mover_copy_generated.gd"), true) and ok
	ok = _check("the .gd was left as it was", FileAccess.get_file_as_string(source_gd), SOURCE) and ok

	# The script written for the .tres has one header, and Godot reads it.
	var headed: String = folder + "/headed.gd"
	var headed_file: FileAccess = FileAccess.open(headed, FileAccess.WRITE)
	headed_file.store_string("@tool\nextends Node2D\n## A headed script.\n\nvar hp: int = 3\n\n\nfunc _ready() -> void:\n\thp = 2\n")
	headed_file.close()
	dock._load_sheet_from_path(headed)
	dock._preview_glue._on_preview_edit_requested()
	dock._sheet_io._save_sheet_to_path(folder + "/headed_copy.tres")
	dock._sheet_io._on_save_requested()
	var written: String = FileAccess.get_file_as_string(folder + "/headed_copy_generated.gd")
	var script: GDScript = GDScript.new()
	script.source_code = written
	ok = _check("extends is written once", written.count("\nextends Node2D"), 1) and ok
	ok = _check("so is @tool", written.count("\n@tool"), 1) and ok
	ok = _check("and Godot reads the script", script.reload(), OK) and ok

	# With Windows line ends too, on every line or on all but one: none of its first lines is written twice.
	var first_lines: String = "@tool\n@icon(\"res://icon.svg\")\n## @ace_tags(a, b)\nclass_name HeadedCopyProbe\nextends Node2D\n## A headed script.\n"
	var windows: String = (first_lines + "\nvar hp: int = 3\n\n\nfunc _ready() -> void:\n\thp = 2\n").replace("\n", "\r\n")
	for ends: Array in [["windows", windows], ["mixed", windows.replace("hp = 2\r\n", "hp = 2\n")]]:
		var windows_file: FileAccess = FileAccess.open(headed, FileAccess.WRITE)
		windows_file.store_string(ends[1])
		windows_file.close()
		dock._load_sheet_from_path(headed)
		dock._preview_glue._on_preview_edit_requested()
		dock._sheet_io._save_sheet_to_path("%s/%s_copy.tres" % [folder, ends[0]])
		dock._sheet_io._on_save_requested()
		var copied: String = FileAccess.get_file_as_string("%s/%s_copy_generated.gd" % [folder, ends[0]])
		ok = _check("%s line ends: each first line is written once" % ends[0], Array(first_lines.strip_edges().split("\n")).map(
			func(line: String) -> int: return copied.count(line)), [1, 1, 1, 1, 1, 1]) and ok
		var copied_script: GDScript = GDScript.new()
		copied_script.source_code = copied
		ok = _check("%s line ends: and Godot reads the script" % ends[0], copied_script.reload(), OK) and ok

	dock.free()
	var dir: DirAccess = DirAccess.open(folder)
	for name: String in dir.get_files():
		DirAccess.remove_absolute(ProjectSettings.globalize_path("%s/%s" % [folder, name]))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	return ok


## The whole sentence the status line holds (its tooltip carries the text without the warning mark).
static func _said(dock: EventSheetEditor) -> String:
	return dock._status_label.tooltip_text


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("save_as_tres_from_gd_test", label, actual, expected)

# Saving a sheet as a script for the first time, or under another name, puts a freshly read sheet in its tab.
# Ctrl+Z still reaches the steps made before that save: the step comes back on the file the tab stands on now,
# and saving it writes what saving that state would have written. The same holds after Save As to a .tres,
# where an older step must not tie the sheet to the script again.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME: String = "first_save_undo_test"


static func run() -> bool:
	var ok: bool = _steps_reach_past_the_first_save()
	ok = _steps_follow_a_save_under_another_name() and ok
	return _steps_stay_off_the_script_after_a_tres_save() and ok


static func _dock() -> Array:
	var manager: EventSheetEditorTest.FakeEditorUndoRedoManager = EventSheetEditorTest.FakeEditorUndoRedoManager.new()
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.set_undo_redo_manager(manager)
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	dock.setup(sheet)
	return [dock, manager]


static func _add(dock: EventSheetDock, name: String) -> void:
	dock._perform_undoable_sheet_edit("Add Variable", func() -> bool:
		var variable: LocalVariable = LocalVariable.new()
		variable.name = name
		variable.type_name = "int"
		variable.type = TYPE_INT
		variable.default_value = 3
		dock._current_sheet.events.append(variable)
		return true)


static func _declares(text: String) -> Array:
	var found: Array = []
	for name: String in ["a1", "a2", "a3"]:
		if text.contains("var %s: int" % name):
			found.append(name)
	return found


static func _saved(dock: EventSheetDock, path: String) -> String:
	dock._sheet_io._on_save_requested()
	return FileAccess.get_file_as_string(path)


static func _steps_reach_past_the_first_save() -> bool:
	var path: String = SUPPORT.own_path("first_save.gd")
	var opened: Array = _dock()
	var dock: EventSheetDock = opened[0]
	var manager: EventSheetEditorTest.FakeEditorUndoRedoManager = opened[1]
	_add(dock, "a1")
	_add(dock, "a2")
	dock._sheet_io._save_sheet_to_path(path)
	var two: String = FileAccess.get_file_as_string(path)
	_add(dock, "a3")
	var three: String = _saved(dock, path)
	manager.undo()
	var rows: Array = [["a step made after the save is taken back", _saved(dock, path), two]]
	manager.undo()
	var one: String = _saved(dock, path)
	rows.append(["a step made before the save is taken back too", _declares(one), ["a1"]])
	rows.append(["and writes what a first save of that state writes", one, _first_save_of_one()])
	rows.append(["the script keeps its first line", one.begins_with("extends Node2D"), true])
	rows.append(["the sheet is still the script's", dock._current_sheet.external_source_path, path])
	manager.undo()
	rows.append(["back to the empty sheet", _declares(_saved(dock, path)), []])
	manager.redo()
	rows.append(["redo writes the same bytes", _saved(dock, path), one])
	manager.redo()
	rows.append(["up to the first save", _saved(dock, path), two])
	manager.redo()
	rows.append(["and past it", _saved(dock, path), three])
	dock.free()
	return SUPPORT.pins(TEST_NAME, rows)


## The bytes a first save writes for a new sheet holding the first variable alone.
static func _first_save_of_one() -> String:
	var path: String = SUPPORT.own_path("only_one.gd")
	var dock: EventSheetDock = _dock()[0]
	_add(dock, "a1")
	dock._sheet_io._save_sheet_to_path(path)
	var text: String = FileAccess.get_file_as_string(path)
	dock.free()
	return text


static func _steps_follow_a_save_under_another_name() -> bool:
	var first: String = SUPPORT.own_path("named_first.gd")
	var second: String = SUPPORT.own_path("named_second.gd")
	var opened: Array = _dock()
	var dock: EventSheetDock = opened[0]
	var manager: EventSheetEditorTest.FakeEditorUndoRedoManager = opened[1]
	_add(dock, "a1")
	dock._sheet_io._save_sheet_to_path(first)
	_add(dock, "a2")
	var left: String = _saved(dock, first)
	dock._sheet_io._save_sheet_to_path(second)
	manager.undo()
	var rows: Array = [
		["after Save As, undo writes the new file", _declares(_saved(dock, second)), ["a1"]],
		["and leaves the old one as it was", FileAccess.get_file_as_string(first), left],
		["the sheet stands on the new file", dock._current_sheet.external_source_path, second],
	]
	dock.free()
	return SUPPORT.pins(TEST_NAME, rows)


static func _steps_stay_off_the_script_after_a_tres_save() -> bool:
	var script: String = SUPPORT.own_path("then_tres.gd")
	var resource: String = SUPPORT.own_path("then_tres.tres")
	var opened: Array = _dock()
	var dock: EventSheetDock = opened[0]
	var manager: EventSheetEditorTest.FakeEditorUndoRedoManager = opened[1]
	_add(dock, "a1")
	dock._sheet_io._save_sheet_to_path(script)
	_add(dock, "a2")
	var left: String = _saved(dock, script)
	dock._sheet_io._save_sheet_to_path(resource)
	manager.undo()
	var rows: Array = [["the sheet is not tied to the script again", dock._current_sheet.external_source_path, ""]]
	dock._sheet_io._on_save_requested()
	rows.append(["the script is left alone", FileAccess.get_file_as_string(script), left])
	var written: String = str(load("res://addons/eventforge/compiler/sheet_compiler.gd").echo(dock._current_sheet).get("output", ""))
	rows.append(["the sheet writes one header", written.count("extends Node2D"), 1])
	rows.append(["and holds the step before", _declares(written), ["a1"]])
	dock.free()
	return SUPPORT.pins(TEST_NAME, rows)

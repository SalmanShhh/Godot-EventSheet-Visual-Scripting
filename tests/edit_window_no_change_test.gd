# Godot EventSheets - opening a variable or a function of a showcase in its window and pressing the
# main button with nothing changed leaves the sheet's compiled text byte for byte as it was.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "edit_window_no_change_test"
const SHOWCASES := "res://demo/showcase"


static func run() -> bool:
	var paths: PackedStringArray = PackedStringArray()
	_scripts_under(SHOWCASES, paths)
	var variables: int = 0
	var functions: int = 0
	var changed: Array = []
	for path: String in paths:
		var sheet: EventSheetResource = SUPPORT.reopen(FileAccess.get_file_as_string(path), true, path)
		if sheet == null:
			continue
		var out: String = SUPPORT.own_path("%s_%s" % [path.get_base_dir().get_file(), path.get_file()])
		sheet.external_source_path = out
		var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
		dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
		dock.setup(sheet)
		var before: String = SUPPORT.compile_output(dock.get_current_sheet(), out)
		var index: int = 0
		while index < _variables(dock.get_current_sheet()).size():
			var entry: Dictionary = _variables(dock.get_current_sheet())[index]
			index += 1
			dock._variables._context_variable = entry
			dock._variables._edit_context_variable()
			dock._variable_dlg._on_confirmed()
			variables += 1
			if SUPPORT.compile_output(dock.get_current_sheet(), out) != before:
				changed.append("%s variable %s" % [path, entry["name"]])
				before = SUPPORT.compile_output(dock.get_current_sheet(), out)
		for at: int in range(dock.get_current_sheet().functions.size()):
			var event_function: EventFunction = dock.get_current_sheet().functions[at] as EventFunction
			if event_function == null:
				continue
			var function_name: String = event_function.function_name
			dock._function_dialog_glue._open_function_dialog_for(event_function)
			dock._function_dialog_glue._function_dialog._on_confirmed()
			functions += 1
			if SUPPORT.compile_output(dock.get_current_sheet(), out) != before:
				changed.append("%s function %s" % [path, function_name])
				before = SUPPORT.compile_output(dock.get_current_sheet(), out)
		dock.free()
	print("%s: %d scripts, %d variables, %d functions" % [NAME, paths.size(), variables, functions])
	return SUPPORT.pins(NAME, [
		["the showcases hold variables and functions to open", [variables > 100, functions > 20], [true, true]],
		["none of them changed the compiled text", changed, []],
	])


## Every variable the sheet holds, as the edit door hears of it: the sheet's table, the rows among
## the events, and each event's and group's locals.
static func _variables(sheet: EventSheetResource) -> Array:
	var found: Array = []
	for name: Variant in sheet.variables:
		var descriptor: Dictionary = sheet.variables[name]
		found.append({"scope": "global", "name": str(name), "type": str(descriptor.get("type", "Variant")),
			"default": descriptor.get("default", null),
			"is_constant": bool(descriptor.get("const", descriptor.get("is_constant", false))),
			"exported": bool(descriptor.get("exported", true)),
			"options": descriptor.get("options", []),
			"attributes": (descriptor.get("attributes", {}) as Dictionary).duplicate(true)})
	_walk(sheet.events, found)
	for event_function: Variant in sheet.functions:
		if event_function is EventFunction:
			_walk((event_function as EventFunction).events, found)
	return found


static func _walk(rows: Array, found: Array) -> void:
	for row: Variant in rows:
		if row is LocalVariable:
			found.append({"scope": "tree", "name": (row as LocalVariable).name, "resource": row})
		elif row is EventGroup:
			var group: EventGroup = row as EventGroup
			for at: int in range(group.local_variables.size()):
				var local: LocalVariable = group.local_variables[at] as LocalVariable
				if local != null:
					found.append({"scope": "local", "name": local.name, "type": local.type_name,
						"default": local.default_value, "is_constant": local.is_constant, "group": group, "index": at})
			_walk(group.events, found)
			_walk(group.rows, found)
		elif row is EventRow:
			var event: EventRow = row as EventRow
			for at: int in range(event.local_variables.size()):
				var local: LocalVariable = event.local_variables[at] as LocalVariable
				if local != null:
					found.append({"scope": "local", "name": local.name, "type": local.type_name,
						"default": local.default_value, "is_constant": local.is_constant,
						"static_local": local.static_local, "event_row": event, "index": at})
			_walk(event.sub_events, found)


static func _scripts_under(folder: String, into: PackedStringArray) -> void:
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			into.append(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		_scripts_under(folder.path_join(child), into)

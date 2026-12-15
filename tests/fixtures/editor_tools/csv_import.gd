@tool
extends EditorImportPlugin

enum Presets { DEFAULT }


func _get_importer_name() -> String:
	return "kit.csv"


func _get_visible_name() -> String:
	return "CSV table"


func _get_recognized_extensions() -> PackedStringArray:
	return ["csv"]


func _get_save_extension() -> String:
	return "res"


func _get_resource_type() -> String:
	return "Resource"


func _get_preset_count() -> int:
	return Presets.size()


func _get_preset_name(preset_index: int) -> String:
	match preset_index:
		Presets.DEFAULT:
			return "Default"
		_:
			return "Unknown"


func _get_import_options(path: String, preset_index: int) -> Array[Dictionary]:
	match preset_index:
		Presets.DEFAULT:
			return [{
				"name": "has_header",
				"default_value": true,
			}]
		_:
			return []


func _get_option_visibility(path: String, option_name: StringName, options: Dictionary) -> bool:
	return true


func _get_priority() -> float:
	return 2.0


func _get_import_order() -> int:
	return 0


func _import(source_file: String, save_path: String, options: Dictionary, platform_variants: Array[String], gen_files: Array[String]) -> Error:
	var file: FileAccess = FileAccess.open(source_file, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var rows: Array[PackedStringArray] = []
	while not file.eof_reached():
		rows.append(file.get_csv_line())
	if options.has_header:
		rows.pop_front()
	var table: Resource = Resource.new()
	table.set_meta("rows", rows)
	return ResourceSaver.save(table, "%s.%s" % [save_path, _get_save_extension()])

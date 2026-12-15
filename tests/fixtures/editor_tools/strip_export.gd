@tool
extends EditorExportPlugin


func _get_name() -> String:
	return "StripDebug"


func _export_begin(features: PackedStringArray, is_debug: bool, path: String, flags: int) -> void:
	if not is_debug:
		add_file("res://build.txt", Time.get_date_string_from_system().to_utf8_buffer(), false)


func _export_file(path: String, type: String, features: PackedStringArray) -> void:
	if path.begins_with("res://debug/") and not features.has("debug"):
		skip()


func _export_end() -> void:
	print("Export finished")

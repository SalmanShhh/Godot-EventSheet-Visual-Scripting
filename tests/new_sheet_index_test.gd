# EventForge - a sheet the plugin writes is listed by itself, never by a rescan of the project.
#
# Create New > Event Sheet and Attach Event Sheet asked for a full rescan and built the workspace
# straight after. In a project's first session that closed the editor. Only a real editor shows it;
# this pins that both doors index the one new file.
@tool
class_name NewSheetIndexTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME: String = "new_sheet_index_test"
const PLUGIN_PATH: String = "res://addons/eventforge/plugin.gd"


static func run() -> bool:
	return SUPPORT.pins(NAME, [
		["a new sheet is indexed alone", _body("_finish_create_sheet").contains("_index_new_file(sheet_path)"), true],
		["a new sheet rescans nothing", _body("_finish_create_sheet").contains(".scan()"), false],
		["an attached sheet is indexed alone",
			_body("_attach_sheet_to_node").contains("_index_new_file(str(result.get(\"sheet_path\")))"), true],
		["an attached sheet rescans nothing", _body("_attach_sheet_to_node").contains(".scan()"), false],
		["indexing is of the one file", _body("_index_new_file").contains("update_file(path)"), true],
	])


## The text of one of the plugin's functions, from its own line to the next two blank lines.
static func _body(function: String) -> String:
	var source: String = FileAccess.get_file_as_string(PLUGIN_PATH)
	var from: int = source.find("\nfunc %s(" % function)
	if from < 0:
		return ""
	var to: int = source.find("\n\n\n", from + 1)
	return source.substr(from, to - from if to > 0 else -1)

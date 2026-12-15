# EventSheets - a variable row states the value its code holds.
#
# A local declared as `var from: Vector3 = camera.project_ray_origin(screen_pos)` was drawn `from = 0, 0`:
# the sheet put the type's own zero on the declaring row and moved the work to a Set row beside it, and
# for a point the zero even had the wrong number of parts. Nothing the code held was on that row.
#
# The rule is held two ways. A table of declarations of every type a local can have is opened and the
# row each one draws must carry the code it was written with, and the scripts of the tool fixtures are
# opened and every local declaration they draw is checked: a row that states a type's zero must be written
# with that zero. The same check runs over the whole population of the plugin's scripts in code_rows_test.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const LINES := preload("res://tools/reading_lines.gd")
const ROWS := preload("res://tests/code_rows_support.gd")
const P := "variable_values_honest_test"

## Declarations whose value the code works out, one for each type a local can have.
const WORKED_OUT: Dictionary = {
	"Vector3": "camera.project_ray_origin(screen_pos)",
	"Vector2": "get_global_mouse_position() - global_position",
	"Vector2i": "Vector2i(get_viewport().size)",
	"Vector3i": "Vector3i(position.round())",
	"Color": "base.lerp(other, 0.5)",
	"Rect2": "get_viewport_rect().grow(4.0)",
	"Basis": "global_transform.basis.rotated(Vector3.UP, angle)",
	"Transform2D": "get_global_transform().translated(offset)",
	"Array": "get_children().filter(is_valid)",
	"Dictionary": "load_table(path).duplicate()",
	"String": "name.to_upper()",
	"int": "get_child_count()",
	"float": "velocity.length()",
	"bool": "is_on_floor()",
}


static func run() -> bool:
	var ok: bool = true
	# The reading of one declaration line, for every type a local can have: the row carries the code and the
	# type's zero is nowhere on it.
	for type_name: String in WORKED_OUT:
		var line: String = "var value_of: %s = %s" % [type_name, WORKED_OUT[type_name]]
		var rows: Dictionary = EventSheetSentence.declaration_rows(EventSheetSentence.declaration(line))
		var shown: String = str(rows.get("value", ""))
		ok = SUPPORT.check(P, "a %s worked out by the code is not drawn as a zero" % type_name,
			not shown.is_empty() and not ROWS.ZEROES.has(shown) and str(rows.get("set_value", "")).is_empty(), true) and ok
	var camera_rows: Dictionary = EventSheetSentence.declaration_rows(EventSheetSentence.declaration(
		"var from: Vector3 = camera.project_ray_origin(screen_pos)"))
	ok = SUPPORT.check(P, "the Vector3 from the camera is drawn with the call the code makes",
		str(camera_rows.get("value", "")).contains("project_ray_origin"), true) and ok
	# A declaration written with the zero keeps it.
	var zero_rows: Dictionary = EventSheetSentence.declaration_rows(EventSheetSentence.declaration("var count: int = 0"))
	ok = SUPPORT.check(P, "a count written as 0 is drawn as 0", str(zero_rows.get("value", "")), "0") and ok
	var wrong: PackedStringArray = PackedStringArray()
	for path: String in LINES.scripts_under("res://tests/fixtures/editor_tools"):
		wrong.append_array(ROWS.read_source(FileAccess.get_file_as_string(path).replace("\r\n", "\n"), path)["untrue"])
	ok = SUPPORT.check(P, "no local declaration in the sample scripts is drawn with a value its code does not hold", wrong, PackedStringArray()) and ok
	return ok

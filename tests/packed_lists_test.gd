# Godot EventSheets - an exported packed list starts as its constructor, and a script that has the bare list
# keeps it until its owner agrees.
#
# The editor opens `@export var names: PackedStringArray = []` empty, and the next save of a scene or resource
# drops what was saved in it. Pinned here: what a sheet writes for every packed type (empty and filled, the
# variable row and the sheet's variable table), that a plain `var` and a typed array are left alone, the byte
# exact reopen of BOTH spellings, the flag a bare list carries and what clears it, the text test the Doctor
# runs and the rewrite its fix makes, and that the shipped packs hold no bare packed starting value.
@tool
class_name PackedListsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const PREFIX := "packed_lists_test"
const LISTS := "res://addons/eventforge/packed_lists.gd"
const DOCTOR := "res://addons/eventforge/packed_list_doctor.gd"


static func run() -> bool:
	var rows: Array = []
	var lists: GDScript = load(LISTS)
	# One row per packed type, empty and with an item, written by the variable row.
	var samples: Dictionary = {
		"PackedByteArray": 7, "PackedInt32Array": 3, "PackedInt64Array": 4, "PackedFloat32Array": 1.5,
		"PackedFloat64Array": 2.5, "PackedStringArray": "a", "PackedVector2Array": Vector2(1, 2),
		"PackedVector3Array": Vector3(1, 2, 3), "PackedVector4Array": Vector4(1, 2, 3, 4), "PackedColorArray": Color(1, 0, 0, 1),
	}
	for type_name: String in samples:
		var empty_var: LocalVariable = _variable(type_name, [])
		rows.append(["%s empty" % type_name, EventSheetCompiler._emit_tree_variable_line(empty_var), "@export var items: %s = %s()" % [type_name, type_name]])
		var filled_var: LocalVariable = _variable(type_name, [samples[type_name]])
		var written: String = EventSheetCompiler._emit_tree_variable_line(filled_var)
		rows.append(["%s filled starts as the constructor" % type_name, written.begins_with("@export var items: %s = %s([" % [type_name, type_name]), true])
		rows.append(["%s filled holds its item" % type_name, written.ends_with("])"), true])
	# A packed VALUE a sheet holds is written as its constructor too.
	rows.append(["a packed value", lists.value_literal(PackedStringArray(["x", "y"])), "PackedStringArray([\"x\", \"y\"])"])
	rows.append(["an empty packed value", lists.value_literal(PackedInt32Array()), "PackedInt32Array()"])
	# A bare list typed into the dialog as code is wrapped, never left bare.
	var typed_as_code: LocalVariable = _variable("PackedStringArray", "[\"a\"]")
	typed_as_code.expression_default = true
	rows.append(["a bare list written as code", EventSheetCompiler._emit_tree_variable_line(typed_as_code), "@export var items: PackedStringArray = PackedStringArray([\"a\"])"])
	# Left alone: a plain var, a typed Array, a constructor already there.
	var plain: LocalVariable = _variable("PackedStringArray", [])
	plain.exported = false
	rows.append(["a plain var keeps []", EventSheetCompiler._emit_tree_variable_line(plain), "var items: PackedStringArray = []"])
	rows.append(["a typed array keeps []", EventSheetCompiler._emit_tree_variable_line(_variable("Array[String]", [])), "@export var items: Array[String] = []"])
	var made: LocalVariable = _variable("PackedStringArray", "PackedStringArray()")
	made.expression_default = true
	rows.append(["a constructor stays", EventSheetCompiler._emit_tree_variable_line(made), "@export var items: PackedStringArray = PackedStringArray()"])

	# The sheet's variable table (what a pack builder writes).
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "PackedListsProbe"
	sheet.variables = {"names": {"type": "PackedStringArray", "default": [], "exported": true},
		"scores": {"type": "PackedFloat32Array", "default": PackedFloat32Array([1.5]), "exported": true},
		"hidden": {"type": "PackedStringArray", "default": [], "exported": false}}
	var output: String = SUPPORT.compile_output(sheet)
	rows.append(["table: empty exported", output.contains("@export var names: PackedStringArray = PackedStringArray()"), true])
	rows.append(["table: a packed value", output.contains("@export var scores: PackedFloat32Array = PackedFloat32Array([1.5])"), true])
	rows.append(["table: not exported keeps []", output.contains("var hidden: PackedStringArray = []"), true])

	# Both spellings reopen byte for byte, and the bare one carries the flag.
	var source: String = "extends Resource\n\n@export var a: PackedStringArray = []\n@export var b: PackedStringArray = PackedStringArray()\n@export var c: PackedStringArray = [\"x\"]\n@export var d: PackedFloat32Array = PackedFloat32Array([1.0, 2.0])\n@export var e: PackedColorArray = []\nvar f: PackedStringArray = []\n"
	var again: String = SUPPORT.reemit(source, SUPPORT.own_path("packed_lists_reopen.gd"))
	rows.append(["reopen both spellings, untouched", again.ends_with(source.trim_prefix("extends Resource\n\n")) or again.contains(source.substr(source.find("@export"))), true])
	var reopened: EventSheetResource = SUPPORT.reopen(source)
	var flags: Dictionary = {}
	for row: Variant in reopened.events:
		if row is LocalVariable:
			flags[(row as LocalVariable).name] = (row as LocalVariable).kept_list_spelling
	rows.append(["flags", flags, {"a": true, "b": false, "c": true, "d": false, "e": true, "f": false}])
	# Clearing the flag writes the safe line and nothing else moves.
	for row: Variant in reopened.events:
		if row is LocalVariable and (row as LocalVariable).kept_list_spelling:
			(row as LocalVariable).kept_list_spelling = false
	reopened.external_source_path = SUPPORT.own_path("packed_lists_fixed.gd")
	var fixed_output: String = SUPPORT.compile_output(reopened, reopened.external_source_path)
	rows.append(["fixed a", fixed_output.contains("@export var a: PackedStringArray = PackedStringArray()\n"), true])
	rows.append(["fixed c", fixed_output.contains("@export var c: PackedStringArray = PackedStringArray([\"x\"])\n"), true])
	rows.append(["fixed e", fixed_output.contains("@export var e: PackedColorArray = PackedColorArray()\n"), true])
	rows.append(["a plain var is untouched", fixed_output.contains("\nvar f: PackedStringArray = []\n"), true])

	# What the Doctor reads and the rewrite its fix makes.
	rows.append(["safe line, empty", lists.safe_line("@export var a: PackedStringArray = []"), "@export var a: PackedStringArray = PackedStringArray()"])
	rows.append(["safe line, filled, with a comment", lists.safe_line("@export var a: PackedInt32Array = [1, 2] # ids"), "@export var a: PackedInt32Array = PackedInt32Array([1, 2]) # ids"])
	rows.append(["safe line, hinted", lists.safe_line("@export_storage var a: PackedStringArray = []"), "@export_storage var a: PackedStringArray = PackedStringArray()"])
	rows.append(["not a line: plain var", lists.safe_line("var a: PackedStringArray = []"), ""])
	rows.append(["not a line: typed array", lists.safe_line("@export var a: Array[String] = []"), ""])
	rows.append(["not a line: constructor", lists.safe_line("@export var a: PackedStringArray = PackedStringArray()"), ""])
	rows.append(["count in the source", lists.count_in(source), 3])
	var rewrite: Dictionary = lists.fixed_source(source)
	rows.append(["rewrite count", rewrite.get("count"), 3])
	rows.append(["rewrite leaves nothing bare", lists.count_in(str(rewrite.get("source", ""))), 0])
	rows.append(["rewrite keeps a windows line ending", str(lists.fixed_source("@export var a: PackedStringArray = []\r\n").get("source")), "@export var a: PackedStringArray = PackedStringArray()\r\n"])
	var doctor: GDScript = load(DOCTOR)
	var found: Array[Dictionary] = doctor.report(PackedStringArray(["res://a.gd", "res://b.gd"]), {"res://a.gd": 1, "res://b.gd": 2})
	rows.append(["the Doctor names one finding per script", found.size(), 2])
	rows.append(["the Doctor says what can be lost", str(found[0].get("message")).contains("Lists saved in this variable can be lost when the file is opened in the editor."), true])
	rows.append(["the Doctor offers the fix", str(found[0].get("fix_label")).is_empty(), false])
	rows.append(["no scripts, no findings", doctor.report(PackedStringArray(), {}).size(), 0])
	# The fix on real files, undone and redone by hand.
	var path: String = SUPPORT.own_path("packed_lists_doctor_fix.gd")
	var handle: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	handle.store_string(source)
	handle.close()
	var bulk: RefCounted = doctor.Bulk.new()
	bulk.set("paths", PackedStringArray([path]))
	bulk.call("apply")
	rows.append(["the fix wrote the file", lists.count_in(FileAccess.get_file_as_string(path)), 0])
	bulk.call("revert")
	rows.append(["the undo put the bytes back", FileAccess.get_file_as_string(path), source])

	# The shipped packs hold no bare packed starting value.
	var bare_in_packs: int = 0
	for pack: String in ["color_palette_resource/color_palette_resource.gd", "floating_text_styles_resource/floating_text_styles.gd", "damage_type_set_resource/damage_type_set.gd"]:
		bare_in_packs += lists.count_in(FileAccess.get_file_as_string("res://eventsheet_addons/%s" % pack))
		bare_in_packs += lists.count_in(FileAccess.get_file_as_string("res://addons/eventsheet_library/%s" % pack))
	rows.append(["the three packs hold no bare packed list", bare_in_packs, 0])
	return SUPPORT.pins(PREFIX, rows)


static func _variable(type_name: String, default_value: Variant) -> LocalVariable:
	var variable: LocalVariable = LocalVariable.new()
	variable.name = "items"
	variable.type_name = type_name
	variable.default_value = default_value
	variable.exported = true
	return variable

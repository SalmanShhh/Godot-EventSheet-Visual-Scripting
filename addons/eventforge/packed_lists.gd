# Godot EventSheets - the starting value of an exported packed list.
#
# Godot's editor opens `@export var names: PackedStringArray = []` (any Packed type, empty or filled) as
# an empty list, and the next save of a scene or a resource drops whatever was saved in it. The same
# line written as `PackedStringArray()` or `PackedStringArray(["a"])` keeps the rows. Everything that
# WRITES such a line (the compiler for a sheet's variable, a pack, a data table) asks this file for the
# constructor spelling, and the Doctor and the variable row ask it which lines of a script already have
# the bare-list spelling. A script that has the line keeps it byte for byte until its owner agrees to
# change it: reading never rewrites.
#
# Loaded by path (no class name), like the sections of the Doctor, so it adds nothing to the editor's
# start.
@tool
extends RefCounted

## Every packed list type GDScript has.
const TYPES: PackedStringArray = [
	"PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array",
	"PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedVector4Array", "PackedColorArray",
]


static var _line_re: RegEx = null


## True for the name of a packed list type.
static func is_packed(type_name: String) -> bool:
	return TYPES.has(type_name.strip_edges())


## `PackedStringArray()` for no items, `PackedStringArray(["a", "b"])` for some. `items` is a plain
## array (or any packed one); the items are written the way the compiler writes any literal.
static func constructor_for(type_name: String, items: Variant) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for item: Variant in items:
		parts.append(load("res://addons/eventforge/compiler/sheet_compiler.gd")._to_code_literal(item))
	if parts.is_empty():
		return "%s()" % type_name
	return "%s([%s])" % [type_name, ", ".join(parts)]


## The literal for a packed VALUE held by a sheet (a pack builder's default, say).
static func value_literal(value: Variant) -> String:
	return constructor_for(type_string(typeof(value)), value)


## The starting value to write for a variable of `type_name` whose stored default is `value`: the
## constructor when the type is a packed list and the value an array or packed value, else "".
static func default_for(type_name: String, value: Variant) -> String:
	if not is_packed(type_name):
		return ""
	if value is Array:
		return constructor_for(type_name.strip_edges(), value)
	return ""


## Whether `line` is an exported packed list declared with a bare list as its starting value, and
## the same line written the safe way (empty when it is not such a line).
static func safe_line(line: String) -> String:
	if _line_re == null:
		_line_re = RegEx.create_from_string("^((?:@export\\w*(?:\\([^)]*\\))?\\s+)+var\\s+[A-Za-z_]\\w*\\s*:\\s*)(Packed\\w+Array)(\\s*=\\s*)(\\[.*\\])(\\s*(?:#.*)?)$")
	var hit: RegExMatch = _line_re.search(line)
	if hit == null or not is_packed(hit.get_string(2)):
		return ""
	var list_text: String = hit.get_string(4)
	var inner: String = list_text.substr(1, list_text.length() - 2).strip_edges()
	var constructor: String = "%s()" % hit.get_string(2) if inner.is_empty() else "%s(%s)" % [hit.get_string(2), list_text]
	return hit.get_string(1) + hit.get_string(2) + hit.get_string(3) + constructor + hit.get_string(5)


## The source with every such line written the safe way, and how many were.
static func fixed_source(source: String) -> Dictionary:
	var lines: PackedStringArray = source.split("\n")
	var count: int = 0
	for index: int in lines.size():
		var carriage: String = "\r" if lines[index].ends_with("\r") else ""
		var safe: String = safe_line(lines[index].trim_suffix("\r"))
		if not safe.is_empty():
			lines[index] = safe + carriage
			count += 1
	return {"source": "\n".join(lines), "count": count}


## How many lines of `source` are such lines (the cheap text test the Doctor uses).
static func count_in(source: String) -> int:
	if not source.contains("Packed") or not source.contains("= ["):
		return 0
	return int(fixed_source(source).get("count", 0))


## A starting value written as code: a bare list (`[]`, `["a"]`) becomes the constructor around it, anything
## else (`PackedStringArray()`, `names.duplicate()`) is returned as it is.
static func expression_for(type_name: String, text: String) -> String:
	var trimmed: String = text.strip_edges()
	if not is_packed(type_name) or not (trimmed.begins_with("[") and trimmed.ends_with("]")):
		return text
	if trimmed.substr(1, trimmed.length() - 2).strip_edges().is_empty():
		return "%s()" % type_name.strip_edges()
	return "%s(%s)" % [type_name.strip_edges(), trimmed]

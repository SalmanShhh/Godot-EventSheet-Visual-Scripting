# Godot EventSheets - a typed list of Resources read as the rows of a table.
#
# A table look draws `@export var drops: Array[LootTableEntry]` as a grid: one column for each exported field of
# the entry's script, the field's `##` comment as its note, one row for each entry. This file is the part with no
# screen in it: which class the list holds, the columns that class has, an entry as a row of plain values, and rows
# of plain values made back into entries.
#
# The entry scripts are plain Resources with no @tool, so in the editor an entry is a placeholder: its values can be
# read and written, its methods cannot be called. Nothing here calls one. Loaded BY PATH from the doors that use it
# and given no class_name, so nothing that names it compiles it at boot.
@tool
extends RefCounted

## The cell kinds an exported field can be drawn as, by the field's type.
const COLUMN_TYPES: Dictionary = {TYPE_STRING: "String", TYPE_INT: "int", TYPE_FLOAT: "float", TYPE_BOOL: "bool"}


## The class a typed list of Resources holds ("LootTableEntry"), or "" when `property` is not one.
static func entry_class_of(object: Object, property: String) -> String:
	if object == null:
		return ""
	for info: Dictionary in object.get_property_list():
		if str(info.get("name", "")) != property:
			continue
		if int(info.get("type", TYPE_NIL)) != TYPE_ARRAY or int(info.get("hint", PROPERTY_HINT_NONE)) != PROPERTY_HINT_TYPE_STRING:
			return ""
		var hint_string: String = str(info.get("hint_string", ""))
		var head: String = "%d/%d:" % [TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE]
		return hint_string.substr(head.length()) if hint_string.begins_with(head) else ""
	return ""


## The script a global class name stands for, or null.
static func script_of(entry_class: String) -> Script:
	if entry_class.is_empty():
		return null
	for info: Dictionary in ProjectSettings.get_global_class_list():
		if str(info.get("class", "")) == entry_class:
			return load(str(info.get("path", ""))) as Script
	return null


## The columns of an entry class, in the order its script declares them: {name, type, about, default}. A field of a
## kind the grid cannot draw is left out. Empty when the class is unknown.
static func columns_of(entry_class: String) -> Array:
	var script: Script = script_of(entry_class)
	if script == null:
		return []
	var notes: Dictionary = notes_in(script.source_code)
	var columns: Array = []
	for info: Dictionary in script.get_script_property_list():
		var field: String = str(info.get("name", ""))
		if (int(info.get("usage", 0)) & PROPERTY_USAGE_EDITOR) == 0 or not COLUMN_TYPES.has(int(info.get("type", TYPE_NIL))):
			continue
		var column: Dictionary = {"name": field, "type": COLUMN_TYPES[int(info.get("type", TYPE_NIL))]}
		# A whole number that is a real enum is a dropdown of its members, and keeps being stored as the number.
		if int(info.get("type", TYPE_NIL)) == TYPE_INT and int(info.get("hint", PROPERTY_HINT_NONE)) == PROPERTY_HINT_ENUM:
			column["type"] = "enum"
			column["int_enum"] = true
			column["options"] = enum_options(str(info.get("hint_string", "")))
		if notes.has(field):
			column["about"] = notes[field]
		var default_value: Variant = script.get_property_default_value(field)
		if default_value != null:
			column["default"] = str(default_value)
		columns.append(column)
	return columns


## The members of an enum export as dropdown options: "AT_LEAST:0,MORE_THAN:1" becomes [{key: "0", label: "At Least"}, ...].
static func enum_options(hint_string: String) -> Array:
	var options: Array = []
	var next: int = 0
	for part: String in hint_string.split(","):
		var name: String = part.get_slice(":", 0).strip_edges()
		var number: int = int(part.get_slice(":", 1)) if part.contains(":") else next
		next = number + 1
		options.append({"key": str(number), "label": name.capitalize()})
	return options


## What an entry class holds beyond its plain columns, for a grid whose rows open: the lists of Resources it holds
## (`lists`, each {field, class}), the single Resources it points at (`refs`), its lists of words (`words`), its
## dictionaries of words (`maps`), and its longer texts (`texts`). All empty for a flat entry.
static func schema_of(entry_class: String) -> Dictionary:
	var out: Dictionary = {"columns": [], "lists": [], "refs": [], "words": [], "maps": [], "texts": []}
	var script: Script = script_of(entry_class)
	if script == null:
		return out
	out["columns"] = columns_of(entry_class)
	var long_texts: Array = []
	for info: Dictionary in script.get_script_property_list():
		if (int(info.get("usage", 0)) & PROPERTY_USAGE_EDITOR) == 0:
			continue
		var field: String = str(info.get("name", ""))
		var hint_string: String = str(info.get("hint_string", ""))
		match int(info.get("type", TYPE_NIL)):
			TYPE_STRING:
				if int(info.get("hint", PROPERTY_HINT_NONE)) == PROPERTY_HINT_MULTILINE_TEXT:
					(out["texts"] as Array).append(field)
			TYPE_ARRAY:
				var head: String = "%d/%d:" % [TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE]
				if int(info.get("hint", PROPERTY_HINT_NONE)) == PROPERTY_HINT_TYPE_STRING and hint_string.begins_with(head):
					(out["lists"] as Array).append({"field": field, "class": hint_string.substr(head.length())})
				elif int(info.get("hint", PROPERTY_HINT_NONE)) == PROPERTY_HINT_TYPE_STRING and hint_string.begins_with("%d:" % TYPE_STRING):
					(out["words"] as Array).append(field)
			TYPE_DICTIONARY:
				(out["maps"] as Array).append(field)
			TYPE_OBJECT:
				if int(info.get("hint", PROPERTY_HINT_NONE)) == PROPERTY_HINT_RESOURCE_TYPE:
					(out["refs"] as Array).append({"field": field, "class": hint_string})
	return out


## Whether rows of this class open: it holds lists of Resources, words, a dictionary or a Resource of its own.
static func is_nested_class(entry_class: String) -> bool:
	var schema: Dictionary = schema_of(entry_class)
	return not ((schema["lists"] as Array).is_empty() and (schema["refs"] as Array).is_empty() and (schema["words"] as Array).is_empty() and (schema["maps"] as Array).is_empty())


## {field: the `##` lines above its @export line, joined with spaces}, read off a script's text.
static func notes_in(source: String) -> Dictionary:
	var found: Dictionary = {}
	var pending: PackedStringArray = PackedStringArray()
	for raw: String in source.split("\n"):
		var line: String = raw.strip_edges()
		if line.begins_with("##"):
			pending.append(line.substr(2).strip_edges())
			continue
		if line.begins_with("@export") and line.contains(" var "):
			var after: String = line.substr(line.find(" var ") + 5)
			var field: String = after.get_slice(":", 0).get_slice("=", 0).strip_edges()
			if not pending.is_empty() and not field.is_empty():
				found[field] = " ".join(pending)
		pending = PackedStringArray()
	return found


## One row as plain values: an entry becomes {column: value}; a Dictionary is copied; anything else is an empty row.
static func row_of(row: Variant, columns: Array) -> Dictionary:
	if row is Dictionary:
		return (row as Dictionary).duplicate(true)
	var out: Dictionary = {}
	if row is Object:
		for column: Variant in columns:
			var field: String = str((column as Dictionary).get("name", ""))
			out[field] = (row as Object).get(field)
	return out


## Every row of a list as plain values.
static func rows_of(rows: Variant, columns: Array) -> Array:
	var out: Array = []
	if rows is Array:
		for row: Variant in (rows as Array):
			out.append(row_of(row, columns))
	return out


## A value in the kind its column holds; an enum column that keeps its members as numbers holds a number.
static func cell_for(value: Variant, column: Dictionary) -> Variant:
	if bool(column.get("int_enum", false)):
		return int(str(value))
	return cell_as(value, str(column.get("type", "String")))


## A value in the kind its column holds.
static func cell_as(value: Variant, type_name: String) -> Variant:
	match type_name:
		"int":
			return int(value)
		"float":
			return float(value)
		"bool":
			return bool(value)
	return str(value)


## Rows of plain values made back into entries of `script`, as a typed list ready to be set on the property. An entry
## already in `previous` at the same place whose values are the same is KEPT (same object), so editing one row does
## not replace its neighbours; every other row is a new entry, never shared with another row or another table.
static func entries_from(rows: Array, entry_class: String, columns: Array, previous: Variant = null) -> Array:
	var script: Script = script_of(entry_class)
	var typed: Array = Array([], TYPE_OBJECT, &"Resource", script)
	var kept: Array = previous as Array if previous is Array else []
	var used: Dictionary = {}
	for index: int in rows.size():
		var wanted: Dictionary = rows[index] as Dictionary if rows[index] is Dictionary else {}
		if index < kept.size() and kept[index] is Object and not used.has(kept[index]) and row_of(kept[index], columns) == _as_columns(wanted, columns, kept[index]):
			used[kept[index]] = true
			typed.append(kept[index])
			continue
		# A row that holds parts of its own (a storylet and its choices) and is edited keeps them: its entry is copied
		# and only its plain values change.
		var made: Resource = clone_entry(kept[index]) if index < kept.size() and kept[index] is Object and not used.has(kept[index]) and is_nested_class(entry_class) else null
		if made != null:
			used[kept[index]] = true
		else:
			made = Resource.new()
			made.set_script(script)
		for column: Variant in columns:
			var field: String = str((column as Dictionary).get("name", ""))
			if wanted.has(field):
				made.set(field, cell_for(wanted[field], column as Dictionary))
		typed.append(made)
	return typed


## A copy of an entry with the same script and the same stored values. A list or a Resource it holds is the same object, so
## a copy is changed by giving it a new list, never by changing the one it shares.
static func clone_entry(entry: Object) -> Resource:
	var script: Script = entry.get_script() as Script
	var made: Resource = Resource.new()
	made.set_script(script)
	for info: Dictionary in script.get_script_property_list():
		if (int(info.get("usage", 0)) & PROPERTY_USAGE_STORAGE) != 0:
			made.set(str(info.get("name", "")), entry.get(str(info.get("name", ""))))
	if entry is Resource:
		made.resource_name = (entry as Resource).resource_name
	return made


## `wanted` read as `entry` would hold it: every column, the wanted value or the entry's own where none is named.
static func _as_columns(wanted: Dictionary, columns: Array, entry: Object) -> Dictionary:
	var out: Dictionary = {}
	for column: Variant in columns:
		var field: String = str((column as Dictionary).get("name", ""))
		out[field] = cell_for(wanted[field], column as Dictionary) if wanted.has(field) else entry.get(field)
	return out

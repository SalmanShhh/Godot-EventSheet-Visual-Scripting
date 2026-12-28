# EventForge - whether a For Each's freed-object guard may be written.
#
# A loop whose event waits writes `if item is Object and not is_instance_valid(item): continue`, so an
# object freed during the wait is skipped. Godot refuses that line, and with it the whole script, when
# it knows the item is a plain value (an int of an `Array[int]`, a String of a `split()`, an enum). So
# the guard is left out where the list is KNOWN to hand out plain values, and kept everywhere else.
#
# What is known is read off the script's own lines, the same text Godot reads. No class_name and no
# state: the compiler and the lift load this by path.
@tool
extends RefCounted

## Ends a guard line the compiler has written and not yet judged.
const MARK := "\u0001"
## On a loop read from a file: [whether the file wrote the guard, the list it was read with]. The file's
## own spelling is kept until the list is changed.
const META := "eventforge_freed_guard"
const PLAIN_ITERABLES: PackedStringArray = ["String", "int", "float", "Vector2", "Vector2i", "Vector3", "Vector3i"]
const GLOBAL_ENUMS: PackedStringArray = ["Key", "MouseButton", "JoyButton", "JoyAxis", "Side", "Corner", "Orientation", "Error", "Variant.Type"]


## Marks `line` to be judged by settle(), or writes it (or nothing) as the file the loop was read from did.
static func add(lines: PackedStringArray, pick: PickFilter, line: String) -> void:
	var kept: Array = pick.get_meta(META, [])
	if kept.size() == 2 and str(kept[1]) == pick.collection_value:
		if bool(kept[0]):
			lines.append(line)
		return
	lines.append(line + MARK)


## Judges every marked guard of a written script: unmarked where it stays, removed where the list is
## plain, the source map moving up with the text.
static func settle(lines: PackedStringArray, source_map: Array = []) -> void:
	var at: int = lines.size() - 1
	while at >= 0:
		if lines[at].ends_with(MARK):
			lines[at] = lines[at].trim_suffix(MARK)
			if is_plain(_collection_above(lines, at), lines, at):
				# The budgeted loop's guard is two lines, its `continue` under the `if`.
				var count: int = 1 if lines[at].ends_with(": continue") else 2
				for _line: int in count:
					lines.remove_at(at)
				for entry: Variant in source_map:
					for key: String in ["start", "end"]:
						if entry is Dictionary and int((entry as Dictionary).get(key, 0)) > at + 1:
							(entry as Dictionary)[key] = int((entry as Dictionary)[key]) - count
		at -= 1


## True when the loop read from a file, whose body waits, wrote no guard over a list of plain values.
static func note_read(pick: PickFilter, written: bool, file_lines: PackedStringArray, function_lines: PackedStringArray) -> void:
	var lines: PackedStringArray = file_lines + function_lines
	if written or is_plain(pick.collection_value, lines, lines.size() - 1):
		pick.set_meta(META, [written, pick.collection_value])


## True when every item of `expression`, as written at line `at`, is known to be a plain value.
static func is_plain(expression: String, lines: PackedStringArray, at: int) -> bool:
	var type: String = _type_of(expression, lines, at, 0)
	if PLAIN_ITERABLES.has(type) or (type.begins_with("Packed") and type.ends_with("Array")):
		return true
	if not type.ends_with("]") or not (type.begins_with("Array[") or type.begins_with("Dictionary[")):
		return false
	# A typed Dictionary hands out its keys.
	var inside: String = type.substr(type.find("[") + 1, type.length() - type.find("[") - 2)
	return _is_plain_value(_split(inside, ",")[0].strip_edges(), lines)


static func _is_plain_value(type: String, lines: PackedStringArray) -> bool:
	var base: String = type.get_slice("[", 0)
	for id: int in range(1, TYPE_MAX):
		if id != TYPE_OBJECT and type_string(id) == base:
			return true
	if GLOBAL_ENUMS.has(type) or _has_enum(lines, type) or ClassDB.class_has_enum(_host(lines), type):
		return true
	var owner: String = type.get_slice(".", 0)
	var member: String = type.get_slice(".", 1)
	return type.contains(".") and (ClassDB.class_exists(owner) and ClassDB.class_has_enum(owner, member) \
		or _has_enum(_class_lines(owner), member))


static func _has_enum(lines: PackedStringArray, name: String) -> bool:
	for line: String in lines:
		if line.strip_edges().begins_with("enum %s " % name) or line.strip_edges().begins_with("enum %s{" % name):
			return true
	return false


## The list the loop around the guard at `at` walks, "" when it cannot be read off.
static func _collection_above(lines: PackedStringArray, at: int) -> String:
	var depth: int = lines[at].length() - lines[at].lstrip("\t").length()
	var snapshot: String = ""
	for index: int in range(at - 1, -1, -1):
		var text: String = lines[index].lstrip("\t")
		if not snapshot.is_empty():
			if text.begins_with(snapshot):
				return text.substr(snapshot.length()).trim_suffix(")")
		elif text.begins_with("var ") and text.contains(" = __loop_items_"):
			snapshot = "__loop_items_%s = Array(" % text.get_slice(" = __loop_items_", 1).get_slice("[", 0)
		elif text.begins_with("for ") and lines[index].length() - text.length() < depth:
			var head: String = _code(text).trim_suffix(":")
			return head.substr(head.find(" in ") + 4) if head.contains(" in ") else ""
	return ""


## The type Godot knows `expression` to have at line `at`, "" when it is not told.
static func _type_of(expression: String, lines: PackedStringArray, at: int, seen: int) -> String:
	var text: String = expression.strip_edges().trim_prefix("self.")
	if text.is_empty() or seen > 6:
		return ""
	for operator: String in ["+", "-", "*"]:
		var operands: PackedStringArray = _split(text, operator)
		if operands.size() > 1 and not operands[0].strip_edges().is_empty():
			var first: String = _type_of(operands[0], lines, at, seen + 1)
			for operand: String in operands.slice(1):
				if _type_of(operand, lines, at, seen + 1) != first:
					return ""
			return first
	if text.begins_with("\"") or text.begins_with("'"):
		return "String" if text.ends_with(text[0]) else ""
	if text.is_valid_int():
		return "int"
	if text.is_valid_float():
		return "float"
	if text.begins_with("["):
		return "Array"
	if text.is_valid_identifier():
		return _declared(text, lines, at, seen)
	var open: int = _last_open(text)
	var head: String = text.substr(0, open) if open >= 0 else text
	var dot: int = head.rfind(".")
	var receiver: String = head.substr(0, dot) if dot >= 0 else ""
	var member: String = head.substr(dot + 1)
	if not member.is_valid_identifier():
		return ""
	if open >= 0 and receiver.is_empty():
		if member == "range":
			return "Array[int]"
		if member in ["str", "len"]:
			return "String" if member == "str" else "int"
		if PLAIN_ITERABLES.has(member) or (member.begins_with("Packed") and member.ends_with("Array")):
			return member
		var returned: String = _returned(member, lines)
		return returned if not returned.is_empty() else _engine_type(_host(lines), member)
	if receiver.is_empty():
		return ""
	if ClassDB.class_exists(receiver):
		return _engine_type(receiver, member) if open >= 0 else ""
	if open >= 0:
		if member in ["split", "rsplit"]:
			return "PackedStringArray"
		if member == "split_floats":
			return "PackedFloat64Array"
		if member.begins_with("to_") and member.ends_with("_buffer"):
			return "PackedByteArray"
	var owner: String = _type_of(receiver, lines, at, seen + 1)
	if open >= 0 and owner.begins_with("Packed") and member in ["slice", "duplicate"]:
		return owner
	# A member of a class of the project, or of an autoload, is read off that class's own lines.
	var other: PackedStringArray = _class_lines(owner if not owner.is_empty() else receiver)
	if other.is_empty():
		if not ClassDB.class_exists(owner):
			return ""
		return _engine_type(owner, member) if open >= 0 else _property_type(owner, member)
	return _returned(member, other) if open >= 0 else _declared(member, other, -1, seen + 1)


## The declared (or `:=` inferred) type of a name seen from line `at`: a local or a parameter of the
## function around it first, then a member of the script.
static func _declared(name: String, lines: PackedStringArray, at: int, seen: int) -> String:
	var declaration: RegEx = RegEx.create_from_string("^(?:@\\w+(?:\\(.*\\))?\\s+)*(?:static\\s+)?(var|const)\\s+%s\\b(.*)$" % name)
	var index: int = at
	while index >= 0 and (lines[index].begins_with("\t") or lines[index].strip_edges().is_empty()):
		var local: RegExMatch = declaration.search(lines[index].strip_edges())
		if local != null:
			return _written_type(local, lines, index, seen)
		index -= 1
	if index >= 0:
		var head: String = _code(lines[index])
		if head.contains("func ") and head.contains("("):
			var inside: String = head.substr(head.find("(") + 1, head.rfind(")") - head.find("(") - 1)
			for parameter: String in _split(inside, ","):
				var colon: int = parameter.find(":")
				if parameter.get_slice(":", 0).get_slice("=", 0).strip_edges() == name:
					return parameter.substr(colon + 1).get_slice("=", 0).strip_edges() if colon >= 0 else ""
	for member: int in lines.size():
		var found: RegExMatch = declaration.search(lines[member])
		if found != null:
			return _written_type(found, lines, member, seen)
	# Nothing in the script declares it: a property of the class the script extends, or nothing known.
	return _property_type(_host(lines), name)


static func _written_type(found: RegExMatch, lines: PackedStringArray, at: int, seen: int) -> String:
	var rest: String = _code(found.get_string(2)).strip_edges()
	var value: String = ""
	if rest.begins_with(":="):
		value = rest.substr(2)
	elif rest.begins_with(":"):
		return _split(rest.substr(1), "=")[0].strip_edges().trim_suffix(":").strip_edges()
	elif rest.begins_with("=") and found.get_string(1) == "const":
		value = rest.substr(1)
	return _type_of(value, lines, at - 1, seen + 1)


static func _returned(function: String, lines: PackedStringArray) -> String:
	for line: String in lines:
		if line.begins_with("func %s(" % function) or line.begins_with("static func %s(" % function):
			var head: String = _code(line)
			return head.get_slice("->", 1).strip_edges().trim_suffix(":").strip_edges() if head.contains("->") else ""
	return ""


static func _engine_type(class_text: String, method: String) -> String:
	for entry: Dictionary in ClassDB.class_get_method_list(class_text):
		if str(entry["name"]) == method:
			return _info_type(entry["return"])
	return ""


static func _property_type(class_text: String, property: String) -> String:
	for entry: Dictionary in ClassDB.class_get_property_list(class_text):
		if str(entry["name"]) == property:
			return _info_type(entry)
	return ""


## The type a property or a returned value is described with by the engine.
static func _info_type(info: Dictionary) -> String:
	if int(info["type"]) == TYPE_ARRAY and int(info["hint"]) == PROPERTY_HINT_ARRAY_TYPE:
		return "Array[%s]" % str(info["hint_string"])
	return type_string(int(info["type"])) if int(info["type"]) != TYPE_NIL else ""


static func _host(lines: PackedStringArray) -> String:
	for line: String in lines:
		if line.begins_with("extends "):
			return line.substr(8).strip_edges()
	return "Node"


## The lines of a project class or an autoload script by its name, empty for anything else.
static func _class_lines(name: String) -> PackedStringArray:
	var path: String = str(ProjectSettings.get_setting("autoload/" + name, "")).trim_prefix("*")
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if str(entry["class"]) == name:
			path = str(entry["path"])
	if not path.ends_with(".gd") or not FileAccess.file_exists(path):
		return PackedStringArray()
	return FileAccess.get_file_as_string(path).split("\n")


## `text` without a comment at its end.
static func _code(text: String) -> String:
	return _split(text, "#")[0].strip_edges(false, true)


## `text` cut at every `separator` that is outside brackets and quotes.
static func _split(text: String, separator: String) -> PackedStringArray:
	var parts: PackedStringArray = PackedStringArray()
	var level: int = 0
	var quote: String = ""
	var from: int = 0
	for index: int in text.length():
		var character: String = text[index]
		if not quote.is_empty():
			if character == quote and text[index - 1] != "\\":
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
		elif character in ["(", "[", "{"]:
			level += 1
		elif character in [")", "]", "}"]:
			level -= 1
		elif character == separator and level == 0:
			parts.append(text.substr(from, index - from))
			from = index + 1
	parts.append(text.substr(from))
	return parts


## Where the bracket that `text` ends by closing was opened, -1 when it does not end in a call.
static func _last_open(text: String) -> int:
	if not text.ends_with(")"):
		return -1
	var level: int = 0
	for index: int in range(text.length() - 1, -1, -1):
		if text[index] == ")":
			level += 1
		elif text[index] == "(":
			level -= 1
			if level == 0:
				return index
	return -1

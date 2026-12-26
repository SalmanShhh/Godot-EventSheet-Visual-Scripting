# Godot EventSheets - whether a name a rename would write already means something else where it lands.
#
# `health` renamed to `amount` turns `health -= amount` into `amount -= amount` in a function that has an
# `amount` of its own: it loads, and means something else. So every door that renames asks here before it
# writes, over each script the rename reaches. A declaration of the new name is followed only as far as
# GDScript sees it: a parameter through its function, a variable from its line to the end of its block, a
# loop variable or a pattern's binding through the lines under it, a lambda's parameter through the lambda,
# a `set` value through the `set`. A use outside that, or one said on `self` or another object, is no clash.
# Loaded by path, so nothing that never renames compiles it.
@tool
extends RefCounted

## How a place that is a variable's own `set` or `get`, not a function, starts.
const ACCESSOR := "@"


## The places of a script, read as `reader` (code_names.gd) reads it, where a use of the name it renames
## would come to mean a declaration of `new_name`. A function's name, or ACCESSOR and a variable's.
static func taken(reader: RefCounted, script: String, new_name: String) -> PackedStringArray:
	return at_offsets(script, reader.uses(script, true)["mine"], reader.old_name, new_name)


## The same for the offsets of `script` that will be rewritten.
static func at_offsets(script: String, offsets: PackedInt32Array, old_name: String, new_name: String) -> PackedStringArray:
	var places: PackedStringArray = PackedStringArray()
	if offsets.is_empty() or not script.contains(new_name):
		return places
	var code: Dictionary = _code(script)
	var declared: Array[Vector2i] = _declared(code, new_name)
	for at: int in offsets:
		if _is_use(code, at, old_name) and _inside(declared, at):
			_add(places, _place(code, at))
	return places


## A name that belongs to some lines alone (a parameter, a variable of one event), renamed within lines
## `first` to `last` of the script (counted from 1). Both ways round: a use of the old name where the new
## one is declared, and a read of the new name where the renamed one would take it over.
static func local(script: String, first: int, last: int, old_name: String, new_name: String) -> PackedStringArray:
	var places: PackedStringArray = PackedStringArray()
	if old_name == new_name or not script.contains(new_name):
		return places
	var code: Dictionary = _code(script)
	var starts: PackedInt32Array = code["starts"]
	if first < 1 or first > starts.size():
		return places
	var from: int = starts[first - 1]
	var to: int = starts[last] if last < starts.size() else str(code["plain"]).length()
	var new_declared: Array[Vector2i] = _declared(code, new_name)
	for found: RegExMatch in _re("\\b%s\\b" % old_name).search_all(code["plain"]):
		var at: int = found.get_start()
		if at >= from and at < to and _is_use(code, at, old_name) and _inside(new_declared, at):
			_add(places, _place(code, at))
	var old_declared: Array[Vector2i] = _declared(code, old_name).filter(
		func(span: Vector2i) -> bool: return span.x < to and span.y > from)
	for found: RegExMatch in _re("\\b%s\\b" % new_name).search_all(code["plain"]):
		var at: int = found.get_start()
		if _inside(old_declared, at) and not _inside(new_declared, at) and _is_use(code, at, new_name) \
				and not _declares_at(code, at):
			_add(places, _place(code, at))
	return places


## The one line every door says: which function of which file already uses the name.
static func line(places: PackedStringArray, file: String, new_name: String) -> String:
	if places.is_empty():
		return ""
	var place: String = places[0]
	place = EventSheetL10n.translate("the set or get of %s") % place.substr(1) if place.begins_with(ACCESSOR) else place + "()"
	return EventSheetL10n.translate("%s in %s already uses the name %s.") % [place, file, new_name]


## The line for a rename of a member of `sheet` in its own script, "" when the name is free there.
static func member_line(sheet: EventSheetResource, old_name: String, new_name: String, file: String = "",
		reader: RefCounted = null) -> String:
	if sheet == null or old_name == new_name or not new_name.is_valid_unicode_identifier() \
			or not old_name.is_valid_unicode_identifier():
		return ""
	var asked: RefCounted = reader
	if asked == null:
		var names: GDScript = EventSheetRefactor.code_names()
		asked = names.of(names.MEMBER, old_name, old_name, sheet.custom_class_name.strip_edges())
		asked.look(sheet)
	var notes: bool = asked.in_notes
	asked.in_notes = false
	var places: PackedStringArray = taken(asked, str(asked.echo.get("output", "")), new_name)
	asked.in_notes = notes
	return line(places, file if not file.is_empty() else file_of(sheet), new_name)


## The line for a parameter of `function_name` renamed, "" when the name is free in it.
static func parameter_line(sheet: EventSheetResource, function_name: String, old_name: String, new_name: String) -> String:
	if sheet == null or not new_name.is_valid_unicode_identifier() or old_name == new_name:
		return ""
	var script: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	var code: Dictionary = _code(script)
	for block: Dictionary in code["blocks"]:
		if str(block["name"]) == function_name:
			var span: Vector2i = block["span"]
			return line(local(script, script.count("\n", 0, span.x) + 1, script.count("\n", 0, span.y) + 1,
				old_name, new_name), file_of(sheet), new_name)
	return ""


## The line for a variable of one event renamed, "" when the name is free there.
static func event_local_line(sheet: EventSheetResource, event_row: Resource, old_name: String, new_name: String) -> String:
	if sheet == null or event_row == null or not new_name.is_valid_unicode_identifier():
		return ""
	var echo: Dictionary = EventSheetCompiler.echo(sheet)
	var span: Vector2i = EventSheetLineRowMapper.range_for_resource(echo.get("source_map", []), event_row)
	if span.x < 1:
		return ""
	return line(local(str(echo.get("output", "")), span.x, span.y, old_name, new_name), file_of(sheet), new_name)


## The line for the sheets at `paths` that include the renamed one and are rewritten with it.
static func includers_line(paths: PackedStringArray, old_name: String, new_name: String) -> String:
	for path: String in paths:
		var sheet: EventSheetResource = load(path) as EventSheetResource
		var said: String = member_line(sheet, old_name, new_name, path.get_file()) if sheet != null else ""
		if not said.is_empty():
			return said
	return ""


## The line for a parameter of `function_name` bound to the name a call passes, when its body is inlined:
## a use of the parameter under a variable of that name in the body would read that variable instead.
static func argument_line(sheet: EventSheetResource, function_name: String, parameter: String, argument: String) -> String:
	if parameter == argument or not argument.is_valid_unicode_identifier():
		return ""
	var script: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	var code: Dictionary = _code(script)
	for block: Dictionary in code["blocks"]:
		if str(block["name"]) == function_name:
			var span: Vector2i = block["span"]
			var offsets: PackedInt32Array = PackedInt32Array()
			for found: RegExMatch in _re("\\b%s\\b" % parameter).search_all(code["plain"], span.x, span.y):
				offsets.append(found.get_start())
			return line(at_offsets(script, offsets, parameter, argument), file_of(sheet), argument)
	return ""


## The name a sheet's code is known by: the script it opened or writes.
static func file_of(sheet: EventSheetResource) -> String:
	var path: String = sheet.external_source_path
	if path.is_empty() and not sheet.resource_path.is_empty():
		path = EventSheetProjectDoctor.output_path_for(sheet.resource_path)
	return path.get_file() if not path.is_empty() else EventSheetL10n.translate("This sheet")


# -- reading ----------------------------------------------------------------------------------------


static func _re(pattern: String) -> RegEx:
	return RegEx.create_from_string("(*UCP)" + pattern)


static func _add(places: PackedStringArray, place: String) -> void:
	if not place.is_empty() and not places.has(place):
		places.append(place)


static func _inside(spans: Array[Vector2i], at: int) -> bool:
	for span: Vector2i in spans:
		if at >= span.x and at < span.y:
			return true
	return false


## The script blanked of texts and comments, where each line starts, and its functions and accessors.
static func _code(script: String) -> Dictionary:
	var plain: String = str(EventSheetRefactor.code_names().read(script)["plain"])
	var starts: PackedInt32Array = PackedInt32Array([0])
	var depths: PackedInt32Array = PackedInt32Array([0])
	var depth: int = 0
	for index: int in range(plain.length()):
		var character: String = plain[index]
		if character == "(" or character == "[" or character == "{":
			depth += 1
		elif character == ")" or character == "]" or character == "}":
			depth -= 1
		elif character == "\n":
			starts.append(index + 1)
			depths.append(depth)
	var code: Dictionary = {"plain": plain, "starts": starts, "depths": depths, "blocks": []}
	# Named functions, lambdas, and a property's `set(value):` and `get:`.
	for found: RegExMatch in _re("\\bfunc\\b[ \\t]*(\\w*)[ \\t]*\\(|(?<![\\w.])set[ \\t]*(\\()(?=[ \\t]*\\w+[ \\t]*\\)[ \\t]*:)|(?<![\\w.])get(?=[ \\t]*:[ \\t]*(?:\\n|$))").search_all(plain):
		var open: int = found.get_end() - 1 if plain[found.get_end() - 1] == "(" else -1
		var close: int = _closing(plain, open) if open >= 0 else found.get_end() - 1
		(code["blocks"] as Array).append({"name": found.get_string(1), "span": Vector2i(found.get_start(), _header_end(code, found.get_start(), close)),
			"open": open, "close": close})
	return code


static func _closing(plain: String, open: int) -> int:
	return EventSheetRefactor.code_names()._closing(plain, open)


static func _line_of(code: Dictionary, at: int) -> int:
	return (code["starts"] as PackedInt32Array).bsearch(at + 1) - 1


static func _indent(plain: String, start: int) -> int:
	var at: int = start
	while at < plain.length() and (plain[at] == " " or plain[at] == "\t"):
		at += 1
	return -1 if at >= plain.length() or plain[at] == "\n" or plain[at] == "\r" else at - start


static func _depth_at(code: Dictionary, at: int) -> int:
	var plain: String = code["plain"]
	var number: int = _line_of(code, at)
	var depth: int = (code["depths"] as PackedInt32Array)[number]
	for index: int in range((code["starts"] as PackedInt32Array)[number], at):
		if plain[index] in ["(", "[", "{"]:
			depth += 1
		elif plain[index] in [")", "]", "}"]:
			depth -= 1
	return depth


## Where the block that starts at `at` ends: the first later line indented less than `at`'s line (or as
## much, with `deeper`), or the close of a bracket around `at`.
static func _block_end(code: Dictionary, at: int, deeper: bool) -> int:
	var plain: String = code["plain"]
	var starts: PackedInt32Array = code["starts"]
	var depths: PackedInt32Array = code["depths"]
	var number: int = _line_of(code, at)
	var own: int = _indent(plain, starts[number])
	var depth: int = _depth_at(code, at)
	var end: int = plain.length()
	for later: int in range(number + 1, starts.size()):
		var indent: int = _indent(plain, starts[later])
		if indent < 0 or depths[later] > depth or plain[starts[later] - 2] == "\\":
			continue
		if indent < own or (deeper and indent == own):
			end = starts[later]
			break
	if depth > 0:
		var running: int = depth
		for index: int in range(at, end):
			if plain[index] in ["(", "[", "{"]:
				running += 1
			elif plain[index] in [")", "]", "}"]:
				running -= 1
				if running < depth:
					return index
	return end


## Where a function, a lambda or an accessor that starts at `at` ends, its parameters closing at `close`.
static func _header_end(code: Dictionary, at: int, close: int) -> int:
	var plain: String = code["plain"]
	var colon: int = plain.find(":", close + 1)
	var end: int = _block_end(code, at, true)
	if colon < 0:
		return end
	var rest: int = colon + 1
	while rest < plain.length() and (plain[rest] == " " or plain[rest] == "\t"):
		rest += 1
	if rest >= plain.length() or plain[rest] == "\n" or plain[rest] == "\r":
		return end
	# Written on its own line: it ends with the line, a comma beside it or the bracket around it.
	var running: int = 0
	for index: int in range(rest, plain.length()):
		if plain[index] in ["(", "[", "{"]:
			running += 1
		elif plain[index] in [")", "]", "}"]:
			running -= 1
			if running < 0:
				return index
		elif running == 0 and (plain[index] == "\n" or (plain[index] == "," and _depth_at(code, at) > 0)):
			return index
	return plain.length()


## The stretches of the script in which `name` means something declared inside a function.
static func _declared(code: Dictionary, name: String) -> Array[Vector2i]:
	var plain: String = code["plain"]
	var spans: Array[Vector2i] = []
	for block: Dictionary in code["blocks"]:
		var open: int = block["open"]
		if open >= 0 and _re("(?:^|,)\\s*%s\\b" % name).search(plain.substr(open + 1, int(block["close"]) - open - 1)) != null:
			spans.append(block["span"])
	for found: RegExMatch in _re("\\b(var|const|for)[ \\t]+%s\\b" % name).search_all(plain):
		var at: int = found.get_start()
		if not (code["blocks"] as Array).any(func(block: Dictionary) -> bool:
				return at > (block["span"] as Vector2i).x and at < (block["span"] as Vector2i).y):
			continue  # a member of the script or of a class in it
		var start: int = (code["starts"] as PackedInt32Array)[_line_of(code, at)]
		var before: String = plain.substr(start, at - start).strip_edges()
		var binding: bool = not (before.is_empty() or before == "static" or before.begins_with("@")) \
			or _re("\\G[ \\t]*(?::[ \\t]*(?:\\r?\\n|$)|when\\b)").search(plain, found.get_end()) != null
		spans.append(Vector2i(start, _block_end(code, at, binding or found.get_string(1) == "for")))
	return spans


## True where the word at `at` is a bare use of `name` that a local of the new name could take over: not
## said on something, not a call (a call finds the function whatever else wears the name), not a key.
static func _is_use(code: Dictionary, at: int, name: String) -> bool:
	var plain: String = code["plain"]
	if plain.substr(at, name.length()) != name:
		return false
	var names: GDScript = EventSheetRefactor.code_names()
	var before: int = names._before(plain, at)
	if before >= 0 and plain[before] == "." and (before == 0 or plain[before - 1] != "."):
		return false
	if before >= 0 and (plain[before] == "{" or plain[before] == ",") and names._is_key(plain, at, before):
		return false
	if before >= 0 and names._word_ending_at(plain, before) in ["func", "signal", "class", "enum"]:
		return false
	return _re("\\G[ \\t]*\\(").search(plain, at + name.length()) == null


static func _declares_at(code: Dictionary, at: int) -> bool:
	var names: GDScript = EventSheetRefactor.code_names()
	var before: int = names._before(code["plain"], at)
	return before >= 0 and names._word_ending_at(code["plain"], before) in ["var", "const", "for"]


## The function `at` stands in, else the variable whose `set` or `get` it stands in, else "".
static func _place(code: Dictionary, at: int) -> String:
	for block: Dictionary in code["blocks"]:
		var span: Vector2i = block["span"]
		if not str(block["name"]).is_empty() and at >= span.x and at < span.y:
			return str(block["name"])
	var found: Array[RegExMatch] = _re("\\bvar[ \\t]+(\\w+)[^\\n]*:[ \\t]*\\n(?:[ \\t]+[^\\n]*\\n)*?[ \\t]+(?:set|get)\\b").search_all(str(code["plain"]))
	for index: int in range(found.size() - 1, -1, -1):
		if found[index].get_start() < at:
			return ACCESSOR + found[index].get_string(1)
	return ""

# Godot EventSheets - whether a name a rename would write already means something else where it lands.
#
# `health` renamed to `amount` turns `health -= amount` into `amount -= amount` in a function that has an
# `amount` of its own: it loads, and means something else. So every door that renames asks here before it
# writes, over each script the rename reaches. A declaration of the new name is followed only as far as
# GDScript sees it: a parameter from the next one through its function or lambda, a variable from the line
# after its own to the end of its block, a loop variable from its colon through the lines under it, a
# pattern's binding from its guard or colon through the branch. A use outside that is no clash, and neither
# is one said on another object. A name the script or a class in it declares in its own body holds there.
# Loaded by path, so nothing that never renames compiles it.
@tool
extends RefCounted

## How a place that is a variable's own `set` or `get`, not a function, starts.
const ACCESSOR := "@"
## How a place that is the body of a class of the script starts, alone where it is the script's own.
const BODY := "#"


## The places of a script, read as `reader` (code_names.gd) reads it, where a use of the name it renames
## would come to mean a declaration of `new_name`. A function's name, ACCESSOR and a variable's, or BODY
## and a class's. A name the script never declares is a misspelling, and giving it the name of a member puts
## it right, so the bodies are only asked where it is declared.
static func taken(reader: RefCounted, script: String, new_name: String) -> PackedStringArray:
	return at_offsets(script, reader.uses(script, true)["mine"], reader.old_name, new_name,
		reader.kind == reader.CLASS or reader.declares_it())


## The same for the offsets of `script` that will be rewritten, `in_bodies` asking its classes too.
static func at_offsets(script: String, offsets: PackedInt32Array, old_name: String, new_name: String,
		in_bodies: bool = true) -> PackedStringArray:
	var places: PackedStringArray = PackedStringArray()
	if offsets.is_empty() or not script.contains(new_name):
		return places
	var code: Dictionary = _code(script)
	var declared: Array[Dictionary] = _declared(code, new_name)
	var bodies: Array[Dictionary] = []
	if in_bodies:
		bodies = _bodies(code, new_name)
	for at: int in offsets:
		if _is_use(code, at, old_name) and _innermost(declared, at) >= 0:
			_add(places, _place(code, at))
		elif in_bodies:
			_add(places, _body_over(code, bodies, at, old_name))
	return places


## A name that belongs to some lines alone (a parameter, a variable of one event), renamed between the
## offsets `from` and `to` of the script. Both ways round: a use of the old name where the new one is
## declared nearer, and a read of the new name where the renamed one would take it over. And a variable of
## the new name where the renamed one still holds, which Godot refuses to load.
static func local(script: String, from: int, to: int, old_name: String, new_name: String) -> PackedStringArray:
	var places: PackedStringArray = PackedStringArray()
	if old_name == new_name or not script.contains(new_name):
		return places
	var code: Dictionary = _code(script)
	var new_declared: Array[Dictionary] = _declared(code, new_name)
	var old_declared: Array[Dictionary] = _declared(code, old_name).filter(func(entry: Dictionary) -> bool:
		return int(entry["at"]) >= from and int(entry["at"]) < to)
	for found: RegExMatch in _re("\\b%s\\b" % old_name).search_all(code["plain"]):
		var at: int = found.get_start()
		if at >= from and at < to and _is_use(code, at, old_name) and not _is_parameter(old_declared, at) \
				and _innermost(new_declared, at) > _innermost(old_declared, at):
			_add(places, _place(code, at))
	for found: RegExMatch in _re("\\b%s\\b" % new_name).search_all(code["plain"]):
		var at: int = found.get_start()
		if _is_use(code, at, new_name) and not _is_parameter(new_declared, at) \
				and _innermost(old_declared, at) > _innermost(new_declared, at):
			_add(places, _place(code, at))
	return places


## The one line every door says: which function of which file already uses the name.
static func line(places: PackedStringArray, file: String, new_name: String) -> String:
	if places.is_empty():
		return ""
	var place: String = places[0]
	if place == BODY:
		return EventSheetL10n.translate("%s already uses the name %s.") % [file, new_name]
	if place.begins_with(BODY):
		return EventSheetL10n.translate("%s in %s already uses the name %s.") % [place.substr(1), file, new_name]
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
	var span: Vector2i = _function_span(_code(script), function_name)
	return line(local(script, span.x, span.y, old_name, new_name), file_of(sheet), new_name)


## The line for a variable of one event renamed, "" when the name is free there.
static func event_local_line(sheet: EventSheetResource, event_row: Resource, old_name: String, new_name: String) -> String:
	if sheet == null or event_row == null or not new_name.is_valid_unicode_identifier():
		return ""
	var echo: Dictionary = EventSheetCompiler.echo(sheet)
	var span: Vector2i = EventSheetLineRowMapper.range_for_resource(echo.get("source_map", []), event_row)
	if span.x < 1:
		return ""
	var script: String = str(echo.get("output", ""))
	return line(local(script, _line_start(script, span.x), _line_start(script, span.y + 1), old_name, new_name),
		file_of(sheet), new_name)


## The line for the sheets at `paths` that include the renamed one. Each is read as the script it writes
## with the renamed sheet's rows in it, so a name it declares itself is one that script already has.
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
	var span: Vector2i = _function_span(code, function_name)
	var declared: Array[Dictionary] = _declared(code, argument)
	var places: PackedStringArray = PackedStringArray()
	for found: RegExMatch in _re("\\b%s\\b" % parameter).search_all(code["plain"], span.x, span.y):
		if _is_use(code, found.get_start(), parameter) and _innermost(declared, found.get_start()) >= 0:
			_add(places, _place(code, found.get_start()))
	return line(places, file_of(sheet), argument)


## Gives the variables of `rows`, copies just put into `sheet`, names of their own where the function they run in
## has the name already: declared twice, Godot does not load the script. The rows that say the name follow; texts,
## notes and the rows that were there do not. The line to refuse the copies with when a block of code says the
## name, or when what a row says would no longer be the same variable, else "".
static func copies_line(sheet: EventSheetResource, rows: Array) -> String:
	var copies: Array = []
	var pending: Array = rows.duplicate()
	while not pending.is_empty():
		var row: Variant = pending.pop_front()
		if row is EventGroup:
			pending.append_array((row as EventGroup).child_rows())
		else:
			copies.append(row)
	var twice: String = _declared_twice(sheet, copies)
	if not twice.is_empty():
		return EventSheetL10n.translate("Nothing added: %s is already declared in this sheet. Rename one of them first, then try again.") % twice
	var held: Dictionary = {}
	var given: Dictionary = {}
	while true:
		var echo: Dictionary = EventSheetCompiler.echo(sheet)
		var script: String = str(echo.get("output", ""))
		var spans: Array[Vector2i] = []
		var names: Dictionary = {}
		for copy: Resource in copies:
			var lines: Vector2i = EventSheetLineRowMapper.range_for_resource(echo.get("source_map", []), copy)
			var span: Vector2i = Vector2i(_line_start(script, lines.x), _line_start(script, lines.y + 1)) if lines.x > 0 else Vector2i.ZERO
			spans.append(span)
			for found: RegExMatch in _re("\\b(?:var|const|for)[ \\t]+(\\w+)").search_all(script, span.x, span.y):
				names[found.get_string(1)] = true
		if names.is_empty():
			return ""
		var code: Dictionary = _code(script)
		var renamed: int = 0
		# A row may write `coin_spot` from its `coin`, so the short name goes first.
		var shortest_first: Array = names.keys()
		shortest_first.sort_custom(func(one: String, two: String) -> bool: return one.length() < two.length())
		for name: String in shortest_first:
			var declared: Array[Dictionary] = _declared(code, name)
			var clashing: Array = declared.filter(func(entry: Dictionary) -> bool:
				var own: int = _span_over(spans, int(entry["at"]))
				return own >= 0 and not bool(entry["parameter"]) and declared.any(func(other: Dictionary) -> bool:
					return _span_over(spans, int(other["at"])) != own and (_over(other["span"], int(entry["at"])) \
						or (not bool(other["parameter"]) and _over(entry["span"], int(other["at"]))))))
			if clashing.is_empty():
				continue
			# The last one first: two copies may both declare the name, and the later one is a variable of its own.
			var last: Dictionary = clashing[-1]
			var its: int = _span_over(spans, int(last["at"]))
			held[name] = (held.get(name, []) as Array) + [copies[its]]
			var attempt: int = 2
			while given.has("%s%d" % [name, attempt]) or _re("\\b%s%d\\b" % [name, attempt]).search(script) != null:
				attempt += 1
			var code_names: GDScript = EventSheetRefactor.code_names()
			var renamer: RefCounted = code_names.of(code_names.LOCAL, name, "%s%d" % [name, attempt])
			renamer.stand_in(sheet)
			renamer.in_notes = false
			# The copies after it in the same block say the same variable.
			for index: int in copies.size():
				if index == its or _over(last["span"], spans[index].x):
					renamer.rows([copies[index]])
			# One written from a name just given up is read again under its new name.
			if renamer.in_blocks > 0 or (renamer.count == 0 and renamed == 0):
				return _kept_name_line(name)
			renamed += renamer.count
			if renamer.count > 0:
				given[renamer.new_name] = name
		if renamed == 0:
			return _no_longer_said(code, copies, spans, held, given)
	return ""


## The first name that a variable, signal, enum or class among `copies` declares and another row of the sheet too.
static func _declared_twice(sheet: EventSheetResource, copies: Array) -> String:
	var by_name: Dictionary = {}
	for name: Variant in sheet.variables:
		by_name[str(name)] = [null]
	var pending: Array = sheet.events.duplicate()
	while not pending.is_empty():
		var row: Variant = pending.pop_front()
		if row is EventGroup:
			pending.append_array((row as EventGroup).child_rows())
			continue
		if row.get("enabled") == false:
			continue  # a row that is off declares nothing
		var name: String = ""
		if row is LocalVariable:
			name = (row as LocalVariable).name
		elif row is SignalRow:
			name = (row as SignalRow).signal_name
		elif row is EnumRow:
			name = (row as EnumRow).enum_name
		elif row is InnerClassRow:
			name = (row as InnerClassRow).inner_class_name()
		if not name.is_empty():
			by_name[name] = (by_name.get(name, []) as Array) + [row]
	for name: String in by_name:
		if (by_name[name] as Array).size() > 1 and (by_name[name] as Array).any(func(row: Resource) -> bool: return copies.has(row)):
			return name
	return ""


## The line for the first variable of the copies that a row of theirs would now read from elsewhere: a use of the
## `given` name outside its variable, or of a `held` one that finds the variable of the rows already there.
static func _no_longer_said(code: Dictionary, copies: Array, spans: Array[Vector2i], held: Dictionary, given: Dictionary) -> String:
	for name: String in given.keys() + held.keys():
		var declared: Array[Dictionary] = _declared(code, name)
		for found: RegExMatch in _re("\\b%s\\b" % name).search_all(code["plain"]):
			var at: int = found.get_start()
			if not _is_use(code, at, name) or declared.any(func(entry: Dictionary) -> bool: return int(entry["at"]) == at):
				continue
			var own: int = _span_over(spans, at)
			var bound: bool = _innermost(declared, at) >= 0
			if (given.has(name) and not bound) or (not given.has(name) and bound and own >= 0 and (held[name] as Array).has(copies[own])):
				return _kept_name_line(str(given.get(name, name)))
	return ""


static func _kept_name_line(name: String) -> String:
	return EventSheetL10n.translate("Nothing added: %s is already a variable where the copy would run, and the copy uses it in a way that cannot be renamed for you. Rename one of them first, then try again.") % name


static func _over(span: Vector2i, at: int) -> bool:
	return at >= span.x and at < span.y


## Which of `spans` holds `at`, or -1.
static func _span_over(spans: Array[Vector2i], at: int) -> int:
	for index: int in spans.size():
		if _over(spans[index], at):
			return index
	return -1


## The script a sheet's code is known by, the one it opened or writes: its path, or words for a new sheet.
static func path_of(sheet: EventSheetResource) -> String:
	var path: String = sheet.external_source_path
	if path.is_empty() and not sheet.resource_path.is_empty():
		path = EventSheetProjectDoctor.output_path_for(sheet.resource_path)
	return path if not path.is_empty() else EventSheetL10n.translate("This sheet")


static func file_of(sheet: EventSheetResource) -> String:
	return path_of(sheet).get_file()


# -- reading ----------------------------------------------------------------------------------------


static func _re(pattern: String) -> RegEx:
	return RegEx.create_from_string("(*UCP)" + pattern)


static func _add(places: PackedStringArray, place: String) -> void:
	if not place.is_empty() and not places.has(place):
		places.append(place)


## Where the nearest of the declarations that hold at `at` begins to hold, or -1.
static func _innermost(declared: Array[Dictionary], at: int) -> int:
	var nearest: int = -1
	for entry: Dictionary in declared:
		var span: Vector2i = entry["span"]
		if at >= span.x and at < span.y:
			nearest = maxi(nearest, span.x)
	return nearest


## True where `at` is a parameter's own name. One may wear the name of something around its function, which
## a variable inside the function may not.
static func _is_parameter(declared: Array[Dictionary], at: int) -> bool:
	return declared.any(func(entry: Dictionary) -> bool: return int(entry["at"]) == at and bool(entry["parameter"]))


## Where line `number` of the script starts, counted from 1.
static func _line_start(script: String, number: int) -> int:
	var at: int = 0
	for passed: int in range(number - 1):
		at = script.find("\n", at) + 1
		if at == 0:
			return script.length()
	return at


## The stretch of the function of this name, the script's own before one of a class written in it.
static func _function_span(code: Dictionary, function_name: String) -> Vector2i:
	var span: Vector2i = Vector2i.ZERO
	for block: Dictionary in code["blocks"]:
		var line_start: int = (code["starts"] as PackedInt32Array)[_line_of(code, (block["span"] as Vector2i).x)]
		if str(block["name"]) == function_name and (span == Vector2i.ZERO or _indent(code["plain"], line_start) == 0):
			span = block["span"]
	return span


## The script blanked of texts and comments, where each line starts (a line inside a text starts none),
## and its functions and accessors.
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
## much, with `deeper`), or the comma or closing bracket that ends a lambda written between brackets.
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
			elif plain[index] == "," and running == depth and not _in_match(code, starts[_line_of(code, index)]):
				return index  # the next argument beside a lambda
	return end


## Where a function, a lambda or an accessor that starts at `at` ends, its parameters closing at `close`.
static func _header_end(code: Dictionary, at: int, close: int) -> int:
	var plain: String = code["plain"]
	var colon: int = plain.find(":", close + 1)
	var end: int = _block_end(code, at, true)
	if colon < 0 or colon >= end:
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


## What the functions of the script declare as `name`: {"at": where the name stands, "span": the stretch in
## which it means this one, "parameter": whether it is one}.
static func _declared(code: Dictionary, name: String) -> Array[Dictionary]:
	var plain: String = code["plain"]
	var declared: Array[Dictionary] = []
	var is_name: RegEx = _re("\\G[\\s.]*(%s)\\b" % name)
	for block: Dictionary in code["blocks"]:
		var from: int = int(block["open"]) + 1
		while from > 0 and from <= int(block["close"]):
			var end: int = mini(_until(plain, from, ","), int(block["close"]))
			var found: RegExMatch = is_name.search(plain, from)
			if found != null and found.get_end() <= end:
				declared.append({"at": found.get_start(1), "span": Vector2i(end, (block["span"] as Vector2i).y), "parameter": true})
			from = end + 1
	for found: RegExMatch in _re("\\b(var|const|for)[ \\t]+(%s)\\b" % name).search_all(plain):
		var around: Vector2i = _function_around(code, found.get_start())
		# In no function it is a member of the script or of a class in it.
		if around.y > 0:
			var span: Vector2i = _held(code, found.get_start(), found.get_end(), found.get_string(1), around)
			declared.append({"at": found.get_start(2), "span": Vector2i(span.x, mini(span.y, around.y)), "parameter": false})
	return declared


## The stretch in which the variable, loop variable or binding declared at `at` holds: its value, the list
## its loop walks and the pattern it stands in are read before it is there.
static func _held(code: Dictionary, at: int, name_end: int, word: String, around: Vector2i) -> Vector2i:
	var plain: String = code["plain"]
	var from: int = at
	var open: int = EventSheetRefactor.code_names()._open_bracket(plain, at) if _depth_at(code, at) > 0 else -1
	# Inside a pattern, as in `[var a, {"k": var b}]`, it is the whole pattern that counts.
	while open > around.x and plain[open] != "(":
		from = open
		open = EventSheetRefactor.code_names()._open_bracket(plain, open)
	var line_start: int = (code["starts"] as PackedInt32Array)[_line_of(code, from)]
	if word == "var" and (from < at or _in_match(code, line_start)):
		return Vector2i(_pattern_end(plain, name_end if from == at else from), _block_end(code, from, true))
	if word == "for":
		var walked: RegExMatch = _re("\\bin\\b").search(plain, name_end)
		return Vector2i(_until(plain, name_end if walked == null else walked.get_end(), ":"), _block_end(code, at, true))
	var end: int = _until(plain, name_end, ";\n")
	# A value that is a lambda over lines ends with it.
	for block: Dictionary in code["blocks"]:
		var span: Vector2i = block["span"]
		if span.x > at and span.x < end and span.y > end:
			end = span.y
	# On the line of what it depends on, as in `if ready: var a = 1`, it ends with that line.
	var beside: bool = _re("^\\s*(?:if|elif|else|for|while)\\b").search(plain.substr(line_start, at - line_start)) != null \
		and around.x < line_start
	return Vector2i(end, _block_end(code, at, beside))


## True when the line that starts at `line_start` is a pattern: the line it stands under is a `match`.
static func _in_match(code: Dictionary, line_start: int) -> bool:
	var plain: String = code["plain"]
	var starts: PackedInt32Array = code["starts"]
	var number: int = _line_of(code, line_start)
	var own: int = _indent(plain, line_start)
	for earlier: int in range(number - 1, -1, -1):
		var indent: int = _indent(plain, starts[earlier])
		if indent >= 0 and indent < own and (code["depths"] as PackedInt32Array)[earlier] <= (code["depths"] as PackedInt32Array)[number]:
			return _re("\\G[ \\t]*match\\b").search(plain, starts[earlier]) != null
	return false


## Where the pattern that `from` stands in ends: its guard, else the colon before its branch.
static func _pattern_end(plain: String, from: int) -> int:
	var colon: int = _until(plain, from, ":")
	var depth: int = 0
	for index: int in range(from, colon):
		if plain[index] in ["(", "[", "{"]:
			depth += 1
		elif plain[index] in [")", "]", "}"]:
			depth -= 1
		elif depth == 0 and plain[index] == "w" and _re("\\G(?<!\\w)when\\b").search(plain, index) != null:
			return index
	return colon


## The first of the characters `ends` at or after `from` in the same brackets, or the bracket that closes
## around it. A line break after a `\` is none.
static func _until(plain: String, from: int, ends: String) -> int:
	var depth: int = 0
	for index: int in range(from, plain.length()):
		var character: String = plain[index]
		if depth == 0 and ends.contains(character) and not (character == "\n" and plain.substr(from, index - from).strip_edges(false).ends_with("\\")):
			return index
		if character in ["(", "[", "{"]:
			depth += 1
		elif character in [")", "]", "}"]:
			depth -= 1
			if depth < 0:
				return index
	return plain.length()


## The innermost function, lambda or accessor `at` stands in, zero where it is in none.
static func _function_around(code: Dictionary, at: int) -> Vector2i:
	var around: Vector2i = Vector2i.ZERO
	for block: Dictionary in code["blocks"]:
		var span: Vector2i = block["span"]
		if at > span.x and at < span.y:
			around = span
	return around


## The script and the classes written in it, in the order they start: {"place", "span", "declares": whether
## `name` is declared in its own body, as a variable, constant, function, signal, class, enum or enum value}.
static func _bodies(code: Dictionary, name: String) -> Array[Dictionary]:
	var plain: String = code["plain"]
	var bodies: Array[Dictionary] = [{"place": BODY, "span": Vector2i(-1, plain.length()), "declares": false}]
	for found: RegExMatch in _re("(?m)^[ \\t]*class[ \\t]+(\\w+)").search_all(plain):
		bodies.append({"place": BODY + found.get_string(1), "declares": false,
			"span": Vector2i(found.get_start(), _block_end(code, found.get_start(), true))})
	var lines: Array[RegExMatch] = _re("(?m)^[ \\t]*(?:@\\w+(?:\\([^\\n]*?\\))?[ \\t]*)*(?:static[ \\t]+)?(?:var|const|func|signal|class|enum)[ \\t]+%s\\b" % name).search_all(plain)
	lines.append_array(_re("(?m)^[ \\t]*enum\\s*\\{(?:[^}]*,)?\\s*%s\\b" % name).search_all(plain))
	for found: RegExMatch in lines:
		if _function_around(code, found.get_start()).y == 0:
			_body_at(bodies, found.get_start())["declares"] = true
	return bodies


static func _body_at(bodies: Array[Dictionary], at: int) -> Dictionary:
	for index: int in range(bodies.size() - 1, 0, -1):
		var span: Vector2i = bodies[index]["span"]
		if at > span.x and at < span.y:
			return bodies[index]
	return bodies[0]


## The body around `at` that declares the new name itself, where a bare `name` or one on self is written
## there, else "".
static func _body_over(code: Dictionary, bodies: Array[Dictionary], at: int, name: String) -> String:
	var plain: String = code["plain"]
	if plain.substr(at, name.length()) != name:
		return ""
	var names: GDScript = EventSheetRefactor.code_names()
	var before: int = names._before(plain, at)
	if before >= 0 and plain[before] == "." and (before == 0 or plain[before - 1] != "."):
		var own: Dictionary = _body_at(bodies, at)
		return str(own["place"]) if bool(own["declares"]) and names._word_ending_at(plain, names._before(plain, before)) == "self" else ""
	for index: int in range(bodies.size() - 1, -1, -1):
		var span: Vector2i = bodies[index]["span"]
		if bool(bodies[index]["declares"]) and at > span.x and at < span.y:
			return str(bodies[index]["place"])
	return ""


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

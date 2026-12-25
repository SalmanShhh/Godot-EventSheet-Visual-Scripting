# Godot EventSheets - MCP server: whole functions sent for a sheet, read as if they stood in it.
#
# The text is put into the script the sheet writes - its class, variables, functions and connections all
# around it - and opened there, so a function reads the way it would after typing it into the file.
#
# WHERE EACH FUNCTION GOES.
#   - One the script does not have yet goes in as its own events, or as a function of the sheet.
#   - A `_ready` that connects a handler sent with it makes that handler the event of its signal.
#   - A trigger function the sheet already has (`_process`, a signal's handler) is not written twice: what
#     the sent one does becomes new events of that trigger, after the ones already there.
#   - A function of the sheet that is no trigger is left alone, and the answer says how to change it.
#
# Works on the sheet it is handed and nothing else, like mcp_row_edits.gd.
@tool
extends RefCounted

const ROW_EDITS := preload("res://addons/eventsheet/mcp/mcp_row_edits.gd")
const STATEMENTS := preload("res://addons/eventsheet/mcp/mcp_statements.gd")
const CODE_SCAN := preload("res://addons/eventforge/code_scan.gd")
const UNUSED_PARAMS := preload("res://addons/eventforge/compiler/unused_params.gd")
const SCENE_WIRING := preload("res://addons/eventforge/compiler/scene_wiring.gd")

## The first words of the lines that say what a script is. The sheet has its own.
const IDENTITY_WORDS: PackedStringArray = ["extends", "class_name"]
const IDENTITY_MARKS: PackedStringArray = ["@tool", "@icon"]
## What a function read from a file remembers of the blank lines above it.
const BLANKS_ABOVE := &"__source_leading_blanks"
## Put between what a function does and what is added to it, so the two are not read as one event.
const DIVIDER: PackedStringArray = ["\tif true:", "\t\tpass"]


## Whether `text` (tidied) holds a whole function at its outermost level.
static func holds_functions(text: String) -> bool:
	return not STATEMENTS.function_names(text).is_empty()


## What `text` (tidied) becomes in `sheet`: {"rows": the top-level rows it adds, "functions": the functions
## it adds, "joined": what goes into functions the script has, [{"name", "rows", and "lead": the uid of an
## event already there, or "function" when the sheet holds it as a function}], "left_out": the lines not taken
## (what a script is, where it differs from this one, and connections it makes already), "wrote": the lines
## the edited script must end up holding} or {"error"}.
static func read(sheet: EventSheetResource, text: String) -> Dictionary:
	var written: Dictionary = _written(sheet)
	var lines: PackedStringArray = written["lines"]
	var pieces: Dictionary = _pieces(text)
	var answer: Dictionary = {"rows": [], "functions": [], "joined": [], "left_out": [], "wrote": ""}
	for line: String in pieces["identity"]:
		if not lines.has(line):
			(answer["left_out"] as Array).append(line)
	var fresh: Array = []
	var seen: Dictionary = {}
	var loose: PackedStringArray = PackedStringArray()
	var wrote: PackedStringArray = PackedStringArray()
	for piece: Dictionary in pieces["pieces"]:
		var name: String = str(piece["name"])
		if name.is_empty():
			loose.append_array(piece["lines"] as PackedStringArray)
			wrote.append_array(piece["lines"] as PackedStringArray)
			continue
		if seen.has(name):
			return {"error": "The text holds two functions named %s. Send one. Nothing was changed." % name}
		seen[name] = true
		var at: int = _function_line(lines, name)
		if at < 0:
			var whole: PackedStringArray = _with_notes_inside(piece)
			fresh.append({"name": name, "lines": whole, "body": _body_of(piece, "")})
			for line: String in whole:
				# The compiler may write a head another way (`_delta` for a delta nothing uses).
				if not line.trim_prefix("static ").begins_with("func "):
					wrote.append(line)
			continue
		var lead: Resource = _event_at(sheet, written, at)
		if lead == null and is_trigger(name):
			lead = ROW_EDITS.function_of(sheet, ROW_EDITS.FUNCTION_PREFIX + name)
			if lead == null and name == "_ready" and EventSheetLineRowMapper.resource_for_line(written["map"] as Array, at + 1) == null:
				# A `_ready` that only connects handlers has no row of its own: each handler writes its line.
				lead = _ready_event()
		if lead == null:
			return {"error": _already_there(sheet, name, at, written)}
		var body: PackedStringArray = _body_of(piece, lines[at])
		if name == "_ready":
			# Connecting a handler a second time is an error when the game runs.
			for line: String in body.duplicate():
				if line.contains(".connect(") and lines.slice(at, _function_end(lines, at)).has(line):
					body.remove_at(body.find(line))
					(answer["left_out"] as Array).append(line.strip_edges())
		if body.is_empty() and not (answer["left_out"] as Array).is_empty():
			continue
		if body.is_empty():
			return {"error": "The sent %s does nothing, and the script already has that function. Nothing was changed." % name}
		(answer["joined"] as Array).append({"name": name, "lead": (lead as EventRow).event_uid if lead is EventRow else "",
			"place": lead, "body": body, "at": at})
		wrote.append_array(body)
	answer["wrote"] = "\n".join(wrote).strip_edges()
	answer["loose"] = loose
	var last_trigger: int = _last_trigger_end(sheet, written)
	if not _read_wired(sheet, lines, last_trigger, fresh, answer):
		_read_in_place(sheet, lines, last_trigger, fresh, answer)
		for function: Dictionary in fresh:
			if str(function["name"]) == "_ready" and (answer["functions"] as Array).any(
					func(added: EventFunction) -> bool: return added.function_name == "_ready"):
				_ready_as_event(sheet, function["body"], answer)
	answer.erase("loose")
	for one: Dictionary in answer["joined"]:
		if not one.has("rows"):
			var alone: Dictionary = STATEMENTS.rows_in(sheet, one["place"], STATEMENTS.tidy("\n".join(one["body"] as PackedStringArray)))
			if alone.has("error"):
				return alone
			one["rows"] = alone["rows"]
		if one["place"] is EventFunction:
			for row: Variant in one["rows"]:
				STATEMENTS.place_under(row, null)
			one["function"] = one["name"]
		for row: Variant in one["rows"]:
			if row is EventRow:
				# How the function is written is known by the events that were there.
				SCENE_WIRING.forget(row as EventRow)
		one.erase("place")
	return answer


## Whether `name` is a function a trigger is written as: one the engine calls, or a signal's handler.
static func is_trigger(name: String) -> bool:
	return name.begins_with("_on_") or name == "_notification" or EventSheetACELifter.LIFECYCLE_TRIGGERS.keys().any(
		func(head: String) -> bool: return head.begins_with("func %s(" % name))


## An event of `_ready` with nothing in it, for reading lines into that function.
static func _ready_event() -> EventRow:
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	return event


## Reads the case of `_ready` lines that connect handlers sent with them: the connections stand first in
## `_ready`, where a handler opens as the event of its signal and writes its own line. False, with `answer`
## as it was, when there are none or the edited script would not come out whole.
static func _read_wired(sheet: EventSheetResource, lines: PackedStringArray, last_trigger: int, fresh: Array, answer: Dictionary) -> bool:
	var ready: Dictionary = {}
	for one: Dictionary in answer["joined"] + fresh:
		if str(one["name"]) == "_ready" and not (one.get("place") is EventFunction):
			ready = one
	if ready.is_empty():
		return false
	# Only a node's path or a signal of the object's own: a name could be given its value further down.
	var simple: RegEx = RegEx.create_from_string("^\t(?:[$%][^ ()]+\\.)?[A-Za-z_][A-Za-z0-9_]*\\.connect\\(([A-Za-z_][A-Za-z0-9_]*)\\)$")
	var names: Array = fresh.map(func(function: Dictionary) -> String: return str(function["name"]))
	var wires: PackedStringArray = PackedStringArray()
	var rest: PackedStringArray = PackedStringArray()
	for line: String in ready["body"] as PackedStringArray:
		var wire: RegExMatch = simple.search(line)
		if wire != null and names.has(wire.get_string(1)):
			wires.append(line)
		else:
			rest.append(line)
	if wires.is_empty():
		return false
	var nothing_else: bool = "\n".join(rest).strip_edges().is_empty()
	var tried: Dictionary = answer.duplicate()
	var sent: Array = fresh
	if ready.has("at"):
		tried["joined"] = (answer["joined"] as Array).filter(func(one: Dictionary) -> bool: return one != ready or not nothing_else).map(
			func(one: Dictionary) -> Dictionary: return one.merged({"body": rest}, true) if one == ready else one.duplicate())
	else:
		var head: PackedStringArray = (ready["lines"] as PackedStringArray).slice(0, _function_line(ready["lines"], "_ready") + 1)
		var first: Dictionary = ready.merged({"lines": head + wires + rest, "body": rest}, true)
		sent = fresh.map(func(one: Dictionary) -> Dictionary: return first if one == ready else one)
	tried["rows"] = []
	tried["functions"] = []
	_read_in_place(sheet, lines, last_trigger, sent, tried, wires if ready.has("at") else PackedStringArray(), int(ready.get("at", -1)))
	if not ready.has("at"):
		_ready_as_event(sheet, PackedStringArray() if nothing_else else rest, tried)
	if (tried["joined"] as Array).any(func(one: Dictionary) -> bool: return not one.has("rows")) or not _all_wired(tried["rows"] as Array, wires):
		return false
	var trial: EventSheetResource = sheet.duplicate(true)
	add(trial, "", -1, copy_of(tried))
	var output: PackedStringArray = _written(trial)["lines"]
	if _count(output, "func _ready(") != 1 or Array(wires).any(func(wire: String) -> bool: return output.count(wire) != 1):
		return false
	answer.merge(tried, true)
	return true


## Makes sure the `_ready` in `answer` is events that do `body` and nothing more: a connection that a handler
## writes itself is not written twice, and a `_ready` the reader took for a helper is the trigger it is.
static func _ready_as_event(sheet: EventSheetResource, body: PackedStringArray, answer: Dictionary) -> void:
	var others: Callable = func(row: Resource) -> bool:
		if row is EventRow:
			return (row as EventRow).trigger_id != "OnReady"
		return not (row is EventFunction and (row as EventFunction).function_name == "_ready") \
			and not (row is RawCodeRow and _function_line((row as RawCodeRow).code.split("\n"), "_ready") >= 0)
	var kept: Array = (answer["rows"] as Array).filter(others)
	var events: Array = (answer["rows"] as Array).filter(func(row: Resource) -> bool: return row is EventRow and not others.call(row))
	answer["functions"] = (answer["functions"] as Array).filter(others)
	if body.is_empty():
		events = []
	elif events.is_empty():
		var alone: Dictionary = STATEMENTS.rows_in(sheet, _ready_event(), STATEMENTS.tidy("\n".join(body)))
		if alone.has("error"):
			return
		events = alone["rows"]
		for row: Variant in events:
			if row is EventRow:
				(row as EventRow).set_meta(BLANKS_ABOVE, 2)
				break
	var at: int = 0
	while at < kept.size() and not (kept[at] is EventRow):
		at += 1
	answer["rows"] = kept.slice(0, at) + events + kept.slice(at)


## Whether every one of `wires` is the line an event of `rows` is connected by.
static func _all_wired(rows: Array, wires: PackedStringArray) -> bool:
	return Array(wires).all(func(wire: String) -> bool:
		return rows.any(func(row: Resource) -> bool:
			return str(row.get_meta(&"__source_connect_line", "")).strip_edges() == wire.strip_edges()))


static func _count(lines: PackedStringArray, opening: String) -> int:
	return Array(lines).filter(func(line: String) -> bool: return line.begins_with(opening)).size()


## Puts what `read` found into `sheet`: rows at `position` of the level `parent` names, or - with no
## position - joined rows under the events they join and the others at the end. "" or the reason.
static func add(sheet: EventSheetResource, parent: String, position: int, found: Dictionary) -> String:
	var target: Dictionary = ROW_EDITS.resolve(sheet, parent)
	if target.has("error"):
		return str(target["error"])
	var children: Variant = ROW_EDITS.children_of(target["row"] as Object)
	if children == null or target["row"] is EventRow or target["row"] is EventFunction:
		return "Row %s is not a place for a whole function: send it for the top level or a group." % parent
	var level: Array = children as Array
	var at: int = position
	for one: Dictionary in found["joined"]:
		if one.has("function"):
			ROW_EDITS.insert(sheet, ROW_EDITS.FUNCTION_PREFIX + str(one["function"]), -1, one["rows"] as Array)
			continue
		var place: int = at if position >= 0 else _after_function(level, str(one["lead"]))
		var refused: String = ROW_EDITS.insert(sheet, parent, place, one["rows"] as Array)
		if not refused.is_empty():
			return refused
		at += (one["rows"] as Array).size()
	sheet.functions.append_array(found["functions"] as Array)
	return ROW_EDITS.insert(sheet, parent, at if position >= 0 else -1, found["rows"] as Array)


## Puts what `read` found where the row at `address` is, with its functions in the sheet. In a script a
## function sent alone is written where that row was. "" or the reason.
static func put_in_place(sheet: EventSheetResource, address: String, found: Dictionary) -> String:
	var rows: Array = []
	for one: Dictionary in found["joined"]:
		if one.has("function"):
			ROW_EDITS.insert(sheet, ROW_EDITS.FUNCTION_PREFIX + str(one["function"]), -1, one["rows"] as Array)
		else:
			rows.append_array(one["rows"] as Array)
	rows.append_array(found["rows"] as Array)
	if rows.is_empty():
		for function: EventFunction in found["functions"]:
			var anchor: FunctionAnchorRow = FunctionAnchorRow.new()
			anchor.function_name = function.function_name
			rows.append(anchor)
	sheet.functions.append_array(found["functions"] as Array)
	return ROW_EDITS.replace(sheet, address, rows)


## `found` with rows and functions that are objects of their own.
static func copy_of(found: Dictionary) -> Dictionary:
	var copied: Dictionary = found.duplicate()
	var fresh: Callable = func(row: Resource) -> Resource: return row.duplicate(true)
	copied["rows"] = (found["rows"] as Array).map(fresh)
	copied["functions"] = (found["functions"] as Array).map(fresh)
	copied["joined"] = (found["joined"] as Array).map(func(one: Dictionary) -> Dictionary:
		return one.merged({"rows": (one["rows"] as Array).map(fresh)}, true))
	return copied


## Every row and function `found` adds, in the order it was sent as far as rows go: joined first.
static func everything(found: Dictionary) -> Array:
	var all: Array = []
	for one: Dictionary in found["joined"]:
		all.append_array(one["rows"] as Array)
	return all + (found["rows"] as Array) + (found["functions"] as Array)


## The place in `level` right after the last event of the function the event `lead` belongs to, or -1.
static func _after_function(level: Array, lead: String) -> int:
	var key: String = ""
	for row: Variant in level:
		if row is EventRow and (row as EventRow).event_uid == lead:
			key = EventSheetTriggerResolver.get_trigger_key(row as EventRow)
	if key.is_empty():
		return -1
	for index: int in range(level.size() - 1, -1, -1):
		if level[index] is EventRow and EventSheetTriggerResolver.get_trigger_key(level[index] as EventRow) == key:
			return index + 1
	return -1


## The script `sheet` writes: {"lines", "map"}, with newlines alone and tabs, however the file is laid out.
static func _written(sheet: EventSheetResource) -> Dictionary:
	var emitted: Dictionary = EventSheetCompiler.echo(sheet)
	return {"lines": STATEMENTS.FILE_LAYOUT.read(str(emitted.get("output", "")))["text"].split("\n"), "map": emitted.get("source_map", [])}


## `text` cut at its functions: {"identity": the lines that say what a script is, "pieces": [{"name": the
## function's, or "" for anything else, "above": how many comment and annotation lines it opens with, "lines"}]}.
static func _pieces(text: String) -> Dictionary:
	var lines: PackedStringArray = text.split("\n")
	var identity: PackedStringArray = PackedStringArray()
	var pieces: Array = []
	var loose: PackedStringArray = PackedStringArray()
	var index: int = 0
	while index < lines.size():
		var end: int = _statement_end(lines, index)
		var line: String = lines[index]
		var word: String = STATEMENTS._first_word(line)
		if word in IDENTITY_WORDS or line.get_slice("(", 0).strip_edges() in IDENTITY_MARKS:
			identity.append(line.strip_edges())
		elif line.trim_prefix("static ").begins_with("func "):
			var above: int = 0
			while above < loose.size() and _belongs_below(loose[loose.size() - 1 - above]):
				above += 1
			var head: PackedStringArray = loose.slice(loose.size() - above)
			loose.resize(loose.size() - above)
			pieces.append({"name": "", "above": 0, "lines": loose})
			loose = PackedStringArray()
			pieces.append({"name": line.trim_prefix("static ").trim_prefix("func ").get_slice("(", 0).strip_edges(),
				"above": above, "lines": head + lines.slice(index, end)})
		else:
			loose.append_array(lines.slice(index, end))
		index = end
	pieces.append({"name": "", "above": 0, "lines": loose})
	return {"identity": identity, "pieces": pieces}


## A comment, or an annotation with nothing after it, belongs to the declaration under it.
static func _belongs_below(line: String) -> bool:
	if line.begins_with("#region") or line.begins_with("#endregion"):
		return false
	return line.begins_with("#") or (line.begins_with("@") and not CODE_SCAN.mask(line, {"quote": ""}).contains(" var "))


## What the function `piece` does, one tab in, its values called what `existing_head` calls them. The comments
## over it open it, since the function they stood over is already there.
static func _body_of(piece: Dictionary, existing_head: String) -> PackedStringArray:
	var own_lines: PackedStringArray = _on_lines_of_its_own(piece)
	var at: int = int(piece["above"])
	var state: Dictionary = {"quote": ""}
	var head: String = ""
	while at < own_lines.size() and _head_end(head) < 0:
		head += CODE_SCAN.mask(own_lines[at], state)
		at += 1
	var lines: PackedStringArray = own_lines.slice(at)
	var names: PackedStringArray = _parameter_names(head)
	var wanted: PackedStringArray = _parameter_names(existing_head)
	for index: int in range(mini(names.size(), wanted.size())):
		if names[index].trim_prefix("_") != wanted[index].trim_prefix("_"):
			CODE_SCAN.rename(lines, 0, lines.size(), names[index], wanted[index])
	while not lines.is_empty() and lines[lines.size() - 1].strip_edges().is_empty():
		lines.remove_at(lines.size() - 1)
	var body: PackedStringArray = PackedStringArray()
	for line: String in (piece["lines"] as PackedStringArray).slice(0, int(piece["above"])):
		if line.begins_with("#"):
			body.append("\t" + line)
	body.append_array(lines)
	return PackedStringArray() if "\n".join(body).strip_edges() in ["", "pass"] else body


## The lines of the function `piece`, with the plain comments over it first in its body: there a comment is a
## row of its own, above what the function does. A `##` description stays where it is.
static func _with_notes_inside(piece: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = _on_lines_of_its_own(piece)
	var above: PackedStringArray = PackedStringArray()
	var notes: PackedStringArray = PackedStringArray()
	for line: String in lines.slice(0, int(piece["above"])):
		if line.begins_with("#") and not line.begins_with("##"):
			notes.append("\t" + line)
		else:
			above.append(line)
	var at: int = int(piece["above"])
	var state: Dictionary = {"quote": ""}
	var head: String = ""
	while at < lines.size() and _head_end(head) < 0:
		head += CODE_SCAN.mask(lines[at], state)
		at += 1
	while lines[lines.size() - 1].strip_edges().is_empty():
		lines.remove_at(lines.size() - 1)
	return above + lines.slice(int(piece["above"]), at) + notes + lines.slice(at)


## The lines of the function `piece`, a body written behind its head's colon put on the line below.
static func _on_lines_of_its_own(piece: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = (piece["lines"] as PackedStringArray).duplicate()
	var state: Dictionary = {"quote": ""}
	var head: String = ""
	for index: int in range(int(piece["above"]), lines.size()):
		var code: String = CODE_SCAN.mask(lines[index], state)
		var colon: int = _head_end(head + code) - head.length()
		if colon >= 0:
			if not code.substr(colon + 1).strip_edges().is_empty():
				lines.insert(index + 1, "\t" + lines[index].substr(colon + 1).strip_edges())
				lines[index] = lines[index].left(colon + 1)
			break
		head += code
	return lines


## Where in a function's masked head its closing colon is, or -1 while the head goes on.
static func _head_end(head: String) -> int:
	var depth: int = 0
	for index: int in range(head.length()):
		if head[index] in ["(", "[", "{"]:
			depth += 1
		elif head[index] in [")", "]", "}"]:
			depth -= 1
		elif head[index] == ":" and depth == 0:
			return index
	return -1


static func _parameter_names(head: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	var depth: int = 0
	var open: bool = false
	for index: int in range(maxi(head.find("("), 0), head.length()):
		var letter: String = head[index]
		if letter in ["(", "[", "{"]:
			depth += 1
			open = open or depth == 1
		elif letter in [")", "]", "}"]:
			depth -= 1
			if depth == 0:
				break
		elif letter == "," and depth == 1:
			open = true
		elif open and (letter == "_" or letter.is_valid_identifier()):
			names.append(STATEMENTS._first_word(head.substr(index)))
			open = false
	return names


## The index of the line that opens the function `name`, or -1.
static func _function_line(lines: PackedStringArray, name: String) -> int:
	for index: int in range(lines.size()):
		if lines[index].trim_prefix("static ").begins_with("func %s(" % name):
			return index
	return -1


## The index of the line after the statement that opens at `at`: open brackets and texts written over several
## lines are followed to their close, and lines indented under it belong to it.
static func _statement_end(lines: PackedStringArray, at: int) -> int:
	var quote: String = ""
	var depth: int = 0
	var end: int = at
	while end < lines.size():
		var goes_on: bool = false
		if quote.is_empty():
			var code: String = STATEMENTS._without_texts(lines[end])
			depth = maxi(0, depth + code.count("(") + code.count("[") + code.count("{")
				- code.count(")") - code.count("]") - code.count("}"))
			goes_on = code.strip_edges(false, true).ends_with("\\")
		quote = EventForgeValueLines.open_quote_after(lines[end], quote)
		end += 1
		if not quote.is_empty() or depth > 0 or goes_on:
			continue
		var next: int = end
		while next < lines.size() and (lines[next].strip_edges().is_empty() or lines[next].begins_with("#")):
			next += 1
		if next == lines.size() or lines[at].strip_edges().is_empty() or lines[at].begins_with("#") \
				or not (lines[next].begins_with("\t") or lines[next].begins_with(" ")):
			break
		end = next
	return end


## The index of the line after the last one of the function that opens at `at`.
static func _function_end(lines: PackedStringArray, at: int) -> int:
	var end: int = _statement_end(lines, at)
	while end > at + 1 and lines[end - 1].strip_edges().is_empty():
		end -= 1
	return end


## The first top-level event written in the function that opens at line `at` (0-based), or null.
static func _event_at(sheet: EventSheetResource, written: Dictionary, at: int) -> EventRow:
	var end: int = _function_end(written["lines"], at)
	for row: EventRow in ROW_EDITS.top_events(sheet):
		var first: int = EventSheetLineRowMapper.range_for_resource(written["map"] as Array, row).x
		if first > at and first <= end:
			return row
	return null


## The index of the line after the last function that events are written in, or -1 when there is none.
static func _last_trigger_end(sheet: EventSheetResource, written: Dictionary) -> int:
	var lines: PackedStringArray = written["lines"]
	var last: int = -1
	for row: EventRow in ROW_EDITS.top_events(sheet):
		var at: int = EventSheetLineRowMapper.range_for_resource(written["map"] as Array, row).x - 1
		while at >= 0 and at < lines.size() and not lines[at].begins_with("func "):
			at -= 1
		if at >= 0:
			last = maxi(last, _function_end(lines, at))
	return last


## Why a function the script has already is not added, and what to send instead.
static func _already_there(sheet: EventSheetResource, name: String, at: int, written: Dictionary) -> String:
	for function: Variant in sheet.functions:
		if function is EventFunction and (function as EventFunction).function_name == name:
			var address: String = ROW_EDITS.FUNCTION_PREFIX + name
			return "This script already has a function %s. To add to it, use apply_snippet with parent %s and only the new lines; to change a row of it, use edit_row on %s/0 and so on. Nothing was changed." % [name, address, address]
	var row: Resource = EventSheetLineRowMapper.resource_for_line(written["map"] as Array, at + 1)
	return "This script already has a function %s, in row %s, which holds it as code. To change it, send the whole function with edit_row for that row. Nothing was changed." % [name, ROW_EDITS.address_of(sheet, row)]


## Opens the script with everything sent in its place, and takes out the rows those lines opened as:
## `answer` gets its rows and functions, and each joined function its rows when they can be told apart.
##
## The places are the ones the compiler writes: declarations over the functions, trigger functions after
## `last_trigger` (the line under the last one there), helpers at the end. `wires` = lines to stand first in
## the function that opens at `wired_at`. A function that cannot be read there is kept as code.
static func _read_in_place(sheet: EventSheetResource, base: PackedStringArray, last_trigger: int, fresh: Array, answer: Dictionary,
		wires: PackedStringArray = PackedStringArray(), wired_at: int = -1) -> void:
	var first_function: int = 0
	while first_function < base.size() and not base[first_function].trim_prefix("static ").begins_with("func "):
		first_function += 1
	while first_function > 0 and first_function < base.size() and _belongs_below(base[first_function - 1]):
		first_function -= 1
	var put: Dictionary = {}
	var heads: Dictionary = {}
	for one: Dictionary in answer["joined"]:
		if one["place"] is EventRow:
			# A value nothing read until now (`_event`) has its own name in the lines that read it.
			heads[int(one["at"])] = UNUSED_PARAMS.strip_underscores(base[int(one["at"])])
		put[_function_end(base, int(one["at"]))] = DIVIDER + (one["body"] as PackedStringArray)
	var declared: PackedStringArray = PackedStringArray()
	for line: String in answer["loose"] as PackedStringArray:
		if not line.strip_edges().is_empty() and not line.begins_with("#"):
			declared.append(line)
	if not declared.is_empty():
		put[first_function] = declared + PackedStringArray(["", ""]) + (put.get(first_function, PackedStringArray()) as PackedStringArray)
	for function: Dictionary in fresh:
		var place: int = base.size()
		if str(function["name"]).begins_with("_"):
			place = last_trigger if last_trigger >= 0 else first_function
		var gap: PackedStringArray = PackedStringArray(["", ""])
		var block: PackedStringArray = function["lines"]
		put[place] = (put.get(place, PackedStringArray()) as PackedStringArray) + \
			(block + gap if place == first_function and place < base.size() else gap + block)
	var lines: PackedStringArray = PackedStringArray()
	for index: int in range(base.size() + 1):
		if index == base.size():
			while not lines.is_empty() and lines[lines.size() - 1].strip_edges().is_empty():
				lines.remove_at(lines.size() - 1)
		lines.append_array(put.get(index, PackedStringArray()) as PackedStringArray)
		if index < base.size():
			lines.append(str(heads.get(index, base[index])))
		if index == wired_at:
			lines.append_array(wires)
	var text: String = "\n".join(lines).strip_edges(false, true) + "\n"
	var opened: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(text, true, sheet.external_source_path)
	opened.external_source_path = sheet.external_source_path if not sheet.external_source_path.is_empty() else STATEMENTS.PROBE_PATH
	var emitted: Dictionary = EventSheetCompiler.echo(opened)
	var whole: bool = str(emitted.get("output", "")) == text
	var ranges: Dictionary = {}
	for entry: Variant in emitted.get("source_map", []):
		ranges.get_or_add(str((entry as Dictionary).get("uid", "")), [int(entry["start"]), int(entry["end"])])
	for one: Dictionary in answer["joined"]:
		var last: int = _function_end(lines, _function_line(lines, str(one["name"])))
		var first: int = last - (one["body"] as PackedStringArray).size() + 1
		var rows: Array = []
		STATEMENTS._collect(opened.events, ranges, first, last, rows)
		if whole and STATEMENTS._covers(rows, ranges, lines, first, last):
			one["rows"] = rows
	answer["rows"] = ROW_EDITS.rows_from_text("\n".join(answer["loose"] as PackedStringArray).strip_edges()).filter(
		func(row: Resource) -> bool: return not (row is RawCodeRow and (row as RawCodeRow).code.strip_edges().is_empty()))
	for function: Dictionary in fresh:
		_take_function(opened, ranges if whole else {}, lines, function, answer)


## Puts what the function `sent` opened as into `answer`: its events, the function itself, or its code.
static func _take_function(opened: EventSheetResource, ranges: Dictionary, lines: PackedStringArray, sent: Dictionary, answer: Dictionary) -> void:
	var name: String = str(sent["name"])
	for function: Variant in opened.functions:
		if not ranges.is_empty() and function is EventFunction and (function as EventFunction).function_name == name:
			(function as EventFunction).set_meta(BLANKS_ABOVE, 2)
			(answer["functions"] as Array).append(function)
			return
	var block: PackedStringArray = sent["lines"]
	var last: int = _function_end(lines, _function_line(lines, name))
	var rows: Array = []
	STATEMENTS._collect(opened.events, ranges, last - block.size() + 1, last, rows)
	if not rows.any(func(row: Resource) -> bool: return row is EventRow):
		var code: RawCodeRow = RawCodeRow.new()
		code.code = "\n".join(block)
		rows = [code]
	for row: Resource in rows:
		if row is EventRow:
			row.set_meta(BLANKS_ABOVE, 2)
			break
	(answer["rows"] as Array).append_array(rows)

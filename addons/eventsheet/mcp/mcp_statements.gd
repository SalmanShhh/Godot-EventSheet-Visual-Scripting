# Godot EventSheets - MCP server: GDScript statements sent for a place inside an event.
#
# `health = 9` or `if health > 4: ...` stands at no level of a script file, only inside a function. When
# an edit names a place inside an event, the statements belong to the function that event is written in:
# they are read there - in the sheet's own text, with its class, variables and functions around them -
# and come back as the rows that function's lines open as.
#
# WHAT AN EDIT OF AN EVENT KEEPS. Its trigger and its If / Else If / Else place, always.
#   - One if chain, or one loop, stands in the event's place: its conditions and what it does are new.
#   - Any other statements become what the event does, under the conditions it already has.
# Text that opens with `elif` or `else:` names its own place in the chain and keeps that.
#
# Works on the sheet it is handed and nothing else, like mcp_row_edits.gd.
@tool
extends RefCounted

const ROW_EDITS := preload("res://addons/eventsheet/mcp/mcp_row_edits.gd")
const FILE_LAYOUT := preload("res://addons/eventforge/file_layout.gd")
const SCENE_WIRING := preload("res://addons/eventforge/compiler/scene_wiring.gd")

## The words a line at the top level of a script file starts with. Any other line is a statement.
const CLASS_WORDS: PackedStringArray = ["func", "static", "signal", "enum", "class", "class_name", "extends", "abstract"]
## The words that open a line both a file and a function body can hold.
const EITHER_WORDS: PackedStringArray = ["var", "const"]
## The path a stored sheet's script is read under here, so it is written as a script's own sheet. Never written.
const PROBE_PATH := "user://__eventsheets_statements.gd"
## An if that says nothing, put in front of text that opens with elif or else so it can be read.
const CHAIN_OPENER := "if true:\n\tpass\n"


## `text` the way a sheet writes lines: newlines alone, tabs for indentation, and no indentation shared
## by every line (a passage copied out of a function has some).
static func tidy(text: String) -> String:
	return str(FILE_LAYOUT.read(str(FILE_LAYOUT.read(text)["text"]).dedent())["text"])


## Whether `text` (tidied) is statements: nothing in it declares a member, and at least one line could
## not stand at the top level of a script.
static func are_statements(text: String) -> bool:
	var found: bool = false
	for line: String in _outer_lines(text):
		var word: String = _first_word(line)
		if word in CLASS_WORDS or line.begins_with("@"):
			return false
		found = found or not (word in EITHER_WORDS)
	return found


## The lines of `text` that stand at its outermost level: no blank, comment or indented line, and no
## line that goes on from the one above (inside brackets, a text, or after a backslash).
static func _outer_lines(text: String) -> PackedStringArray:
	var outer: PackedStringArray = PackedStringArray()
	var quote: String = ""
	var depth: int = 0
	var goes_on: bool = false
	for line: String in text.split("\n"):
		var starts: bool = quote.is_empty() and depth == 0 and not goes_on
		if starts and not line.strip_edges().is_empty() and not line.begins_with("\t") and not line.begins_with(" ") \
				and not line.begins_with("#"):
			outer.append(line)
		if quote.is_empty():
			var code: String = _without_texts(line)
			depth = maxi(0, depth + code.count("(") + code.count("[") + code.count("{")
				- code.count(")") - code.count("]") - code.count("}"))
			goes_on = code.strip_edges(false, true).ends_with("\\")
		quote = EventForgeValueLines.open_quote_after(line, quote)
	return outer


## `line` with every text and its comment taken out, so the brackets left are code.
static func _without_texts(line: String) -> String:
	var code: String = ""
	var quote: String = ""
	var index: int = 0
	while index < line.length():
		var character: String = line[index]
		if not quote.is_empty():
			if character == "\\":
				index += 1
			elif character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
		elif character == "#":
			break
		else:
			code += character
		index += 1
	return code


static func _first_word(line: String) -> String:
	var length: int = 0
	while length < line.length() and (line[length] == "_" or line[length].is_valid_identifier()):
		length += 1
	return line.left(length)


## The statements inside `text` (tidied) when it is one whole function and `event` is written in that very
## function, or "": sent for a place in it, the function's own line only says where its body goes.
static func body_for(text: String, place: Resource) -> String:
	var outer: PackedStringArray = _outer_lines(text)
	var opening: String = "func %s(" % _function_name(place)
	if outer.size() != 1 or not outer[0].trim_prefix("static ").begins_with(opening) or not _without_texts(outer[0]).strip_edges().ends_with(":"):
		return ""
	var body: String = tidy(text.substr(text.find(outer[0]) + outer[0].length() + 1))
	return "" if body.strip_edges().is_empty() else body


## The name of the function `place` is written in: an event's handler, or an event function's own.
static func _function_name(place: Resource) -> String:
	if place is EventFunction:
		return (place as EventFunction).function_name
	return str(EventSheetTriggerResolver.resolve_trigger(place as EventRow).get("function_name", ""))


## The names of the functions `text` (tidied) declares at its outermost level.
static func function_names(text: String) -> Array:
	var names: Array = []
	for line: String in _outer_lines(text):
		var declared: String = line.trim_prefix("static ")
		if declared.begins_with("func "):
			names.append(declared.trim_prefix("func ").get_slice("(", 0).strip_edges())
	return names


## The first outer line of `text` (tidied) that only a whole script can hold - a function, a signal, an
## exported variable - or "": such a line cannot go inside an event.
static func member_line(text: String) -> String:
	for line: String in _outer_lines(text):
		if _first_word(line) in CLASS_WORDS or line.begins_with("@"):
			return line.strip_edges()
	return ""


## Why statements cannot go where the call asked, with the two things that can be sent instead.
static func no_place(where: String, text: String) -> String:
	return "These lines are statements, and %s is not inside an event, so nothing would ever run them. Send them inside a function, for example:\nfunc _ready() -> void:\n%s\nor use apply_snippet with the address of an event as parent. Nothing was changed." \
		% [where, _indented(text.strip_edges(false, true))]


static func _indented(text: String) -> String:
	var lines: PackedStringArray = PackedStringArray()
	var quote: String = ""
	for line: String in text.split("\n"):
		lines.append(line if line.is_empty() or not quote.is_empty() else "\t" + line)
		quote = EventForgeValueLines.open_quote_after(line, quote)
	return "\n".join(lines)


## Whose function statements sent for `address` are read in: the event function the address opens in,
## the event of a handler (see event_around), or null.
static func around(sheet: EventSheetResource, address: String) -> Resource:
	if address.strip_edges().begins_with(ROW_EDITS.FUNCTION_PREFIX):
		return ROW_EDITS.function_of(sheet, address)
	return event_around(sheet, address)


## The top-level event whose function holds the place `address` names, or null: the event itself, the
## outermost event around a nested row, or - for a comment written between the lines of a function - an
## event of that function.
static func event_around(sheet: EventSheetResource, address: String) -> EventRow:
	var indices: Variant = ROW_EDITS.parse_address(address)
	if indices == null or address.strip_edges().begins_with(ROW_EDITS.FUNCTION_PREFIX):
		return null
	var current: Object = sheet
	for step: int in indices as Array[int]:
		var children: Variant = ROW_EDITS.children_of(current)
		if children == null or step >= (children as Array).size():
			return null
		current = (children as Array)[step]
		if current is EventRow:
			return current as EventRow
	return _event_of_comment(sheet, current as CommentRow) if current is CommentRow else null


static func _event_of_comment(sheet: EventSheetResource, comment: CommentRow) -> EventRow:
	var emitted: Dictionary = EventSheetCompiler.echo(sheet)
	var lines: PackedStringArray = str(FILE_LAYOUT.read(str(emitted.get("output", "")))["text"]).split("\n")
	var at: int = EventSheetLineRowMapper.range_for_resource(emitted.get("source_map", []) as Array, comment).x - 1
	if at < 0 or at >= lines.size() or not lines[at].begins_with("\t"):
		return null
	while at >= 0 and not lines[at].begins_with("func "):
		at -= 1
	for row: EventRow in ROW_EDITS.top_events(sheet):
		if at >= 0 and lines[at].begins_with("func %s(" % str(EventSheetTriggerResolver.resolve_trigger(row).get("function_name", ""))):
			return row
	return null


## The rows `statements` (tidied) open as inside the function `event` is written in: {"rows": Array,
## "error": String}. Read in the sheet's own text with that function's body replaced by them. Lines no
## event can say come back as one code row, so nothing is lost.
static func rows_in(sheet: EventSheetResource, event: Resource, statements: String) -> Dictionary:
	if event.has_meta(EventSheetCompiler.LAMBDA_CONNECT_META) or event.has_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META):
		return {"error": "This event is the function written inside a connect() call, so single statements cannot be read into it. Edit it with a whole snippet, or in the editor. Nothing was changed."}
	var opener: String = CHAIN_OPENER if _first_word(statements) in ["elif", "else"] else ""
	var body: String = _indented((opener + statements).strip_edges(false, true))
	var placed: Dictionary = _with_body(sheet, event, body)
	if placed.is_empty():
		return {"error": "The function %s is not written in this script, so lines cannot be read into it. Nothing was changed." % _function_name(event)}
	var first: int = int(placed["first"]) + opener.count("\n")
	var last: int = int(placed["first"]) + body.count("\n")
	var text: String = str(placed["text"])
	var read: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(text, true, sheet.external_source_path)
	if read != null:
		read.external_source_path = sheet.external_source_path if not sheet.external_source_path.is_empty() else PROBE_PATH
		var emitted: Dictionary = EventSheetCompiler.echo(read)
		if str(emitted.get("output", "")) == text:
			var ranges: Dictionary = {}
			for entry: Variant in emitted.get("source_map", []):
				ranges.get_or_add(str((entry as Dictionary).get("uid", "")), [int(entry["start"]), int(entry["end"])])
			var rows: Array = []
			_collect(read.events, ranges, first, last, rows)
			for function: Variant in read.functions:
				if function is EventFunction:
					_collect((function as EventFunction).events, ranges, first, last, rows)
			if _covers(rows, ranges, text.split("\n"), first, last):
				return {"rows": rows}
	if not opener.is_empty():
		return {"error": "These lines could not be read as the next branch of an If. Send the whole if / elif / else, for the row that holds the If. Nothing was changed."}
	var block: RawCodeRow = RawCodeRow.new()
	block.code = statements.strip_edges(false, true)
	var holder: EventRow = EventRow.new()
	holder.actions.append(block)
	return {"rows": [holder]}


## The sheet's text with the body of `event`'s function replaced by `body`, or with that function added
## at the end when the sheet writes none yet: {"text", "first": the 1-based line the body starts on}.
static func _with_body(sheet: EventSheetResource, event: Resource, body: String) -> Dictionary:
	var lines: PackedStringArray = str(FILE_LAYOUT.read(str(EventSheetCompiler.echo(sheet).get("output", "")))["text"]).split("\n")
	var opening: String = "func %s(" % _function_name(event)
	var at: int = 0
	while at < lines.size() and not (lines[at].trim_prefix("static ").begins_with(opening) and _without_texts(lines[at]).strip_edges().ends_with(":")):
		at += 1
	if at == lines.size():
		if event is EventFunction:
			return {}
		var signature: Dictionary = EventSheetTriggerResolver.resolve_trigger(event as EventRow)
		var added: String = "\n".join(lines).strip_edges(false, true) + "\n\n\n%s%s) -> %s:\n" % [
			opening, str(signature.get("args", "")), str(signature.get("return_type", "void"))]
		return {"text": added + body + "\n", "first": added.count("\n") + 1}
	var end: int = at + 1
	var quote: String = ""
	while end < lines.size() and (not quote.is_empty() or lines[end].is_empty() or lines[end].begins_with("\t")):
		quote = EventForgeValueLines.open_quote_after(lines[end], quote)
		end += 1
	while end > at + 1 and lines[end - 1].is_empty():
		end -= 1
	return {"text": "\n".join(lines.slice(0, at + 1)) + "\n" + body + "\n" + "\n".join(lines.slice(end)), "first": at + 2}


## The outermost rows written wholly on lines `first` to `last`, into `into`, in the file's order.
static func _collect(rows: Array, ranges: Dictionary, first: int, last: int, into: Array) -> void:
	for row: Variant in rows:
		if not (row is Object):
			continue
		var lines: Array = ranges.get(str((row as Object).get_instance_id()), [])
		if not lines.is_empty() and int(lines[0]) >= first and int(lines[1]) <= last:
			into.append(row)
		elif row is EventGroup:
			_collect(ROW_EDITS.children_of(row as EventGroup) as Array, ranges, first, last, into)


## Whether `rows` are events and comments that between them write every line from `first` to `last`.
static func _covers(rows: Array, ranges: Dictionary, lines: PackedStringArray, first: int, last: int) -> bool:
	var written: Dictionary = {}
	for row: Variant in rows:
		if not (row is EventRow or row is CommentRow):
			return false
		var span: Array = ranges[str((row as Object).get_instance_id())]
		for number: int in range(int(span[0]), int(span[1]) + 1):
			written[number] = true
	for number: int in range(first, last + 1):
		if not written.has(number) and not lines[number - 1].strip_edges().is_empty():
			return false
	return not rows.is_empty()


## Puts `rows` (from rows_in) where the event at `address` is.
## {"kinds", "kept_conditions"} or {"error"}.
static func edit_event(sheet: EventSheetResource, address: String, rows: Array) -> Dictionary:
	var target: Dictionary = ROW_EDITS.resolve(sheet, address)
	var event: EventRow = target["row"] as EventRow
	var nested: bool = target["parent"] is EventRow
	var first: EventRow = rows[0] as EventRow
	var branches: bool = not event.conditions.is_empty() or not event.pick_filters.is_empty()
	var plain: bool = event.else_mode == EventRow.ElseMode.NONE
	var stands_in: bool = false
	if first != null:
		var names_place: bool = first.else_mode != EventRow.ElseMode.NONE
		var one_block: bool = _is_one_block(rows)
		var fits_else_if: bool = not plain and not event.conditions.is_empty() and not first.conditions.is_empty()
		stands_in = names_place or (one_block and (plain or fits_else_if)) or (plain and not branches)
		if stands_in and not names_place:
			first.else_mode = event.else_mode
	elif plain and not branches:
		stands_in = true
	if not stands_in:
		event.actions = []
		event.sub_events = []
		event.local_variables = []
		pour_into(event, rows, -1)
		return {"kinds": ROW_EDITS.kinds_of(rows), "kept_conditions": branches}
	for row: Variant in rows:
		place_under(row, null if nested else event)
		if row is EventRow:
			# How the function's head is written is known by the events that were there, not by these lines.
			SCENE_WIRING.forget(row as EventRow)
	if first != null:
		_carry_over(event, first)
	var refused: String = ROW_EDITS.replace(sheet, address, rows)
	return {"kinds": ROW_EDITS.kinds_of(rows), "kept_conditions": false} if refused.is_empty() else {"error": refused}


## Whether `rows` are one if with its branches, or one loop: what can stand in an event's place whole.
static func _is_one_block(rows: Array) -> bool:
	for index: int in range(rows.size()):
		var event: EventRow = rows[index] as EventRow
		if event == null or (index > 0 and event.else_mode == EventRow.ElseMode.NONE):
			return false
	return not (rows[0] as EventRow).conditions.is_empty() or not (rows[0] as EventRow).pick_filters.is_empty()


## What the new first row keeps of the event it replaces: which event it is, whether it is on, its
## comment, and how the lines around it were written.
static func _carry_over(from: EventRow, to: EventRow) -> void:
	to.event_uid = from.event_uid
	to.enabled = from.enabled
	if to.comment.is_empty():
		to.comment = from.comment
	for key: StringName in from.get_meta_list():
		if key == &"__source_body_blanks" or (not to.has_meta(key) and key != StringName(EventSheetCompiler.SOURCE_HEADER_META)):
			to.set_meta(key, from.get_meta(key))


## Gives `row` the trigger of `event`, or none (null) for a row inside another event.
static func place_under(row: Variant, event: EventRow) -> void:
	if not (row is EventRow):
		return
	var placed: EventRow = row as EventRow
	var blank: EventRow = event if event != null else EventRow.new()
	for field: String in ["trigger_provider_id", "trigger_id", "trigger_params", "trigger_source_path",
			"connect_short", "readable_handler_name", "trigger_args", "trigger"]:
		placed.set(field, blank.get(field))


## Puts `rows` inside `event` at `position` among its rows. An event that holds no rows yet takes the
## leading statements as its own actions, which is how the same lines open from a file.
static func pour_into(event: EventRow, rows: Array, position: int) -> void:
	var waiting: Array = rows.duplicate()
	if event.sub_events.is_empty() and waiting[0] is EventRow:
		var lead: EventRow = waiting[0] as EventRow
		if lead.conditions.is_empty() and lead.pick_filters.is_empty() and lead.local_variables.is_empty() \
				and lead.else_mode == EventRow.ElseMode.NONE:
			event.actions.append_array(lead.actions)
			event.sub_events.append_array(lead.sub_events)
			waiting.pop_front()
	var at: int = event.sub_events.size() if position < 0 or position > event.sub_events.size() else position
	for row: Variant in waiting:
		place_under(row, null)
		event.sub_events.insert(at, row)
		at += 1


## The first line of `statements` that `output` does not hold, or "": the last look before an edit is
## kept, so a line that no row writes is never lost without a word.
static func lost_line(statements: String, output: String) -> String:
	var written: Dictionary = {}
	for line: String in output.split("\n"):
		written[line.strip_edges().trim_prefix("el")] = true
	for line: String in statements.split("\n"):
		if not written.has(line.strip_edges().trim_prefix("el")):
			return line.strip_edges()
	return ""

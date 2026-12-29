# Godot EventSheets - `signal.connect(func(): …)` read as an event, and written back as it was.
#
# A handler written as a named function opens as a trigger event through the connect line that names it. A
# LAMBDA in the connect call, which is how most people wire a button or a timer, has no name to find.
#
# WHAT IS READ AND WHAT IS KEPT. The signal, the emitter and the lambda's own parameters are read, because
# they are what the event row says. Everything else is KEPT VERBATIM - the receiver spelling (`$Timer`,
# `%Health`, `get_node("UI/Bar")`, a bare member), the spacing, the single-line-versus-block shape - so
# re-emitting is substituting the body back in, and can be held to the bytes.
#
# WHERE IT SITS. A lambda at the top of `_ready` becomes an event of its own beside On ready, because emission
# writes connections there. One anywhere else is the same event read IN PLACE, written back at its own position.
#
# WHAT IS REFUSED stays the statement it already is: a body that cannot be read, an inline form without the
# ordinary space after the colon, a blank line inside the body, a call with more after the lambda.
#
# NOT A LIFT-TABLE ENTRY: a table entry claims whole statements and hands back a row with a template. This
# claims a statement and the region under it, whose lines are lifted as the event's own rows, and hands back
# the two halves of the spelling to put round them again (emitted_lines, which the compiler calls).
#
# PURE + STATIC: text in, plain values out. It never sees a sheet, a row or an editor.
@tool
class_name EventForgeConnectLambdaLift
extends RefCounted

## The receiver spellings a connect line may name, all kept verbatim: the set the named-handler reader admits.
const _SOURCE_PATTERN: String = "get_node\\(\"[^\"]+\"\\)|\\$\"[^\"]+\"|%\"[^\"]+\"|\\$[A-Za-z0-9_/]+|%[A-Za-z0-9_]+|[A-Za-z_][A-Za-z0-9_]*"

## One statement, matched: the prefix through `func(…):` or `func(…) -> Type:` (group 1), the emitter
## (2), the signal (3), the lambda's parameters (4), and whatever follows the colon on the same line (5).
const _STATEMENT_PATTERN: String = "^(\\t+(?:(%s)\\.)?([A-Za-z_][A-Za-z0-9_]*)\\.connect\\(func\\(([^)]*)\\)(?: -> [A-Za-z_][A-Za-z0-9_.\\[\\]]*)?:)(.*)$"

## What stands between the open and an action that is off, when both share one line.
const _OFF_ON_ONE_LINE: String = " pass)  "


## Reads the connect-lambda statement starting at `index`, or {} when that line is not one.
##
## The answer:
##   {"open", "close", "inline", "signal", "source", "params", "body_start", "body_end", "next"}
## `open`/`close` are the kept spelling (emission puts the body between them); `body_start` and
## `body_end` bound the body INSIDE `lines`, already at the indent the body grammar expects, and
## `next` is the line after the whole statement. An inline body has no lines of its own, so
## `body_start == body_end` and the statement text rides in `inline_body` instead. A `glued` close is
## the last body line's own final `)`, which body_lines takes off before the body is read.
static func match_statement(lines: PackedStringArray, index: int) -> Dictionary:
	if index < 0 or index >= lines.size():
		return {}
	var statement: RegEx = RegEx.create_from_string(_STATEMENT_PATTERN % _SOURCE_PATTERN)
	var found: RegExMatch = statement.search(lines[index])
	if found == null:
		return {}
	var open: String = found.get_string(1)
	var depth: int = open.length() - open.lstrip("\t").length()
	var parts: Dictionary = {
		"signal": found.get_string(3),
		"source": _plain_source(found.get_string(2)),
		"params": found.get_string(4),
		"depth": depth,
	}
	var tail: String = found.get_string(5)
	if tail.is_empty():
		# The block form: indented body lines, then the paren that closes `connect(` - alone on the statement's
		# indent, or glued to the end of the last body line. The brackets are counted to tell the two apart.
		var close: String = "%s)" % "\t".repeat(depth)
		var open_brackets: int = 1
		var cursor: int = index + 1
		# The quote a text written over several lines is still inside at the end of a line: its next lines are
		# part of that text, whatever column they start at.
		var open_text: String = ""
		while cursor < lines.size() and (not open_text.is_empty() or lines[cursor] != close):
			if open_text.is_empty() and not lines[cursor].begins_with("\t".repeat(depth + 1)):
				return {}
			open_brackets += _bracket_delta(lines[cursor], open_text)
			open_text = EventForgeValueLines.open_quote_after(lines[cursor], open_text)
			if open_brackets <= 0 and open_text.is_empty():
				break
			cursor += 1
		if cursor >= lines.size():
			return {}
		if lines[cursor] == close:
			# An aligned close straight after the open is an empty body; a GLUED close there is a
			# one-statement body, which is the common spelling and reads like any other.
			if open_brackets != 1 or cursor == index + 1:
				return {}
			parts.merge({"open": open, "close": close, "inline": false, "glued": false, "inline_body": "",
				"body_start": index + 1, "body_end": cursor, "next": cursor + 1})
			return parts
		# Glued: this line ends the call, so it has to end in that paren and nothing after it.
		if open_brackets != 0 or not lines[cursor].ends_with(")"):
			return {}
		parts.merge({"open": open, "close": ")", "inline": false, "glued": true, "inline_body": "",
			"body_start": index + 1, "body_end": cursor + 1, "next": cursor + 1})
		return parts
	# The single-line form whose one action is off: `pass` holds its place and the action stands after the call.
	if tail.begins_with(_OFF_ON_ONE_LINE + EventSheetCompiler.OFF_CELL_PREFIX):
		tail = " %s)" % tail.substr(_OFF_ON_ONE_LINE.length())
	# The single-line form: one space, one statement, one closing paren. Any other spacing is left alone.
	if not tail.begins_with(" ") or not tail.ends_with(")") or tail.length() < 3:
		return {}
	parts.merge({"open": "%s " % open, "close": ")", "inline": true, "glued": false,
		"inline_body": tail.substr(1, tail.length() - 2),
		"body_start": index + 1, "body_end": index + 1, "next": index + 1})
	return parts


## The kept spelling, without the parts that are read as row values - what a row stores so emission
## can put the body back between them.
static func spelling_of(parts: Dictionary) -> Dictionary:
	return {"open": str(parts.get("open", "")), "close": str(parts.get("close", "")),
		"inline": bool(parts.get("inline", false)), "glued": bool(parts.get("glued", false))}


## The body of a block-form statement as the body grammar reads it: the lines between the open and
## the close, without a glued close and the `pass` emitted_lines puts it on when a note ends the body.
static func body_lines(lines: PackedStringArray, parts: Dictionary) -> PackedStringArray:
	var body: PackedStringArray = lines.slice(int(parts.get("body_start", 0)), int(parts.get("body_end", 0)))
	if bool(parts.get("glued", false)) and not body.is_empty():
		var last: int = body.size() - 1
		body[last] = body[last].trim_suffix(")")
		if last > 0 and body[last] == "\t".repeat(int(parts.get("depth", 1)) + 1) + "pass" and _ends_in_note(body.slice(0, last)):
			body.resize(last)
	return body


## The statement written back out: the kept spelling with `body_lines` (the event's own emitted body,
## at the indent the source used) substituted in.
##
## An inline statement whose body no longer fits on one line takes the block form, which means the same.
## The close never lands in a note: a one-line body that ends in one takes the block form too, a glued close
## goes on a `pass` of its own, and a one-line body that is one action switched off stands after the call.
## A body of notes alone gets the `pass` GDScript asks for.
static func emitted_lines(spelling: Dictionary, body_lines: PackedStringArray) -> PackedStringArray:
	var open: String = str(spelling.get("open", ""))
	var depth: int = open.length() - open.lstrip("\t").length()
	var body: PackedStringArray = body_lines.duplicate()
	var inline: bool = bool(spelling.get("inline", false))
	var in_note: bool = _ends_in_note(body)
	if inline and body.size() == 1 and body[0].lstrip("\t").begins_with(EventSheetCompiler.OFF_CELL_PREFIX):
		return PackedStringArray([open.rstrip(" ") + _OFF_ON_ONE_LINE + body[0].lstrip("\t")])
	if not EventSheetCompiler._has_statement(body, 0) or (in_note and bool(spelling.get("glued", false))):
		body.append("%spass" % "\t".repeat(depth + 1))
	if inline and body.size() == 1 and not in_note:
		return PackedStringArray(["%s%s%s" % [open, body[0].strip_edges(), str(spelling.get("close", ""))]])
	var written: PackedStringArray = PackedStringArray([open.rstrip(" ") if inline else open])
	written.append_array(body)
	if bool(spelling.get("glued", false)):
		written[written.size() - 1] += ")"
	else:
		written.append("%s)" % "\t".repeat(depth) if inline else str(spelling.get("close", "")))
	return written


## True when the last of `lines` ends in a note, so nothing written after it on that line would run.
static func _ends_in_note(lines: PackedStringArray) -> bool:
	var open_text: String = ""
	var noted: bool = false
	for line: String in lines:
		# A quote put after a note opens nothing.
		noted = EventForgeValueLines.open_quote_after(line + " '", open_text).is_empty()
		open_text = EventForgeValueLines.open_quote_after(line, open_text)
	return noted and open_text.is_empty()


## How many brackets `line` opens, less how many it closes, outside string literals and notes. `quote_in` is the
## quote the line begins inside when a text runs over from the line above.
static func _bracket_delta(line: String, quote_in: String = "") -> int:
	var delta: int = 0
	var quote: String = quote_in
	var index: int = 0
	while index < line.length():
		var character: String = line[index]
		if not quote.is_empty():
			if character == "\\":
				index += 2
				continue
			if line.substr(index, quote.length()) == quote:
				index += quote.length()
				quote = ""
				continue
		elif character == "\"" or character == "'":
			quote = character.repeat(3) if line.substr(index, 3) == character.repeat(3) else character
			index += quote.length()
			continue
		elif character == "#":
			break
		elif character in ["(", "[", "{"]:
			delta += 1
		elif character in [")", "]", "}"]:
			delta -= 1
		index += 1
	return delta


## The emitter as a row would name it: `$Timer` and `get_node("UI/Bar")` both mean the node path,
## and a bare identifier means itself. Only ever used for what the row SAYS - the line written back
## is the kept spelling, never this.
static func _plain_source(source: String) -> String:
	if source.begins_with("get_node("):
		return source.trim_prefix("get_node(\"").trim_suffix("\")")
	return source.trim_prefix("$").trim_prefix("%").trim_prefix("\"").trim_suffix("\"")

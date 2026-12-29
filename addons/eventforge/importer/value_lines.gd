# Godot EventSheets - a value written over several lines, read on one.
#
#	var top_speed: float = (base_speed
#		* boost
#		+ wind)
#
# is one variable row whose value reads `(base_speed * boost + wind)`. The row holds the value on ONE
# line - that is what it shows and what an edit changes - and remembers the lines it was written over
# beside it, as {"one_line": the joined text, "written": the text as the file has it}. Writing the row
# out puts the written lines back for as long as the value still reads as the one line they were
# joined into; once somebody edits it, the edit is written as they typed it.
#
# Joining never changes what the lines say. Inside open brackets, or after a `\`, GDScript reads a
# line break as a space, so the lines are joined with one space - none after an opening bracket or
# before a closing one - and the indentation of each continued line is dropped. Lines that cannot be
# joined that way are refused: a comment inside them (joined, it would swallow the rest), a
# triple-quoted string, whose line breaks are part of the value, or a function written inside the
# value, whose lines are read by their indentation.
#
# PURE + STATIC: text in, plain values out.
@tool
class_name EventForgeValueLines
extends RefCounted


## The lines of one statement joined onto one: {"text": the one line, "written": the lines as written,
## "map": where each character of the one line came from in the written text}. {} when they cannot be
## read on one line without changing what they say.
static func join(lines: PackedStringArray) -> Dictionary:
	if lines.size() < 2:
		return {}
	var written: String = "\n".join(lines)
	var text: String = ""
	var map: PackedInt32Array = PackedInt32Array()
	var line_start: int = 0
	# The quote a line ends inside, when a plain text is written over several lines: the line break in it is
	# part of the text, so it is read as the `\n` it stands for and the next line is taken as it is written.
	var open_quote: String = ""
	for line_index: int in lines.size():
		var line: String = lines[line_index]
		var inside_text: bool = not open_quote.is_empty()
		if not inside_text and _has_comment(line):
			return {}
		# A line ending in `:` opens a block - a function written inside the value - whose lines are
		# read by their indentation, so joining them would change what they say.
		if not inside_text and line_index < lines.size() - 1 and line.strip_edges(false, true).ends_with(":") and open_quote_after(line, "").is_empty():
			return {}
		var first: int = 0
		if line_index > 0 and not inside_text:
			while first < line.length() and (line[first] == "\t" or line[first] == " "):
				first += 1
		var last: int = line.length()
		var ends_open: String = open_quote_after(line, open_quote)
		if line_index < lines.size() - 1 and line.ends_with("\\") and ends_open.is_empty():
			last -= 1
		while ends_open.is_empty() and last > first and (line[last - 1] == " " or line[last - 1] == "\t"):
			last -= 1
		if line_index > 0 and last > first and not inside_text:
			var opens: bool = not text.is_empty() and (text[text.length() - 1] in "([{")
			if not opens and not (line[first] in ")]}"):
				text += " "
				map.append(line_start - 1)  # the line break the space stands for
		for column: int in range(first, last):
			text += line[column]
			map.append(line_start + column)
		if not ends_open.is_empty() and line_index < lines.size() - 1:
			if line.ends_with("\\"):
				return {}  # a backslash before the break joins the lines in the text itself
			text += "\\n"
			map.append(line_start + line.length())
			map.append(line_start + line.length())
		open_quote = ends_open
		line_start += line.length() + 1
	if not open_quote.is_empty():
		return {}
	return {"text": text, "written": written, "map": map}


## The quote a line leaves open, given the one it began inside ("" when it began outside every text): `"` or
## `'` when the line ends inside a plain text, the same tripled when it ends inside a triple-quoted one, so
## the statement goes on below it, and "" when it ends outside one. A `#` outside a text ends the scan, and
## `\\` skips the character after it.
static func open_quote_after(line: String, quote_in: String) -> String:
	var quote: String = quote_in
	var index: int = 0
	while index < line.length():
		var character: String = line[index]
		if not quote.is_empty():
			if character == "\\":
				index += 2
				continue
			if quote.length() == 3:
				if line.substr(index, 3) == quote:
					quote = ""
					index += 3
					continue
			elif character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			if line.substr(index, 3) == character.repeat(3):
				quote = character.repeat(3)
				index += 3
				continue
			quote = character
		elif character == "#":
			return ""
		index += 1
	return quote


## Which lines sit INSIDE a text written over several lines, plain or triple-quoted: 1 for each of them. Such a
## text is ONE value however its content is indented, and its body routinely starts at column 0, so without this
## a split point lands in the middle of it. Quotes in a `#` comment open no text; a `#` inside a text is no comment.
static func interior_mask(lines: PackedStringArray) -> PackedInt32Array:
	var mask: PackedInt32Array = PackedInt32Array()
	var open_text: String = ""
	for line: String in lines:
		mask.append(0 if open_text.is_empty() else 1)
		if not open_text.is_empty() or line.contains("\"") or line.contains("'"):
			open_text = open_quote_after(line, open_text)
	return mask


## The key an action's whole statement is kept under in its written_params, beside the parameter ids: the
## lines a call was written over when they cannot be kept value by value. Its layout reads like any other,
## {"one_line": the statement as the row writes it, "written": the lines as the file has them}.
const STATEMENT: String = "__statement"


## The written text that `part` - a piece of the joined line, found once in it - was joined from, or ""
## when the piece is not in the line exactly once. A piece that sits right after an opening bracket takes
## the line break and indent written there with it, and one right before a closing bracket takes the ones
## written there, so a call whose `)` stands on a line of its own writes that line back too.
static func written_part(joined: Dictionary, part: String) -> String:
	var text: String = str(joined.get("text", ""))
	var at: int = text.find(part)
	if part.is_empty() or at < 0 or text.find(part, at + 1) >= 0:
		return ""
	var map: PackedInt32Array = joined.get("map", PackedInt32Array())
	var written_text: String = str(joined.get("written", ""))
	var start: int = map[at]
	var last: int = map[at + part.length() - 1]
	if at > 0 and text[at - 1] in "([{":
		while start > 0 and written_text[start - 1] in " \t\n":
			start -= 1
	var after: int = at + part.length()
	if after < text.length() and text[after] in ")]}":
		while last + 1 < written_text.length() and written_text[last + 1] in " \t\n":
			last += 1
	return written_text.substr(start, last - start + 1)


## The layout one value keeps: {"one_line", "written"} when `part` of the joined line was written over
## several lines, {} when it sits on one line as written (there is nothing to keep).
static func layout_of(joined: Dictionary, part: String) -> Dictionary:
	var written: String = written_part(joined, part)
	if written.is_empty() or written == part:
		return {}
	return {"one_line": part, "written": written}


## What `value` is written as: the lines it was written over while it still reads as the one line they
## were joined into, and the value itself once it has been edited.
static func written(value: String, layout: Dictionary) -> String:
	if layout.is_empty() or value != str(layout.get("one_line", "")):
		return value
	return str(layout.get("written", value))


## A layout after a text edit (a rename, a Replace All) went through both of its texts: the new one,
## or {} when the edited lines no longer join into the edited one line - the edit reached across a
## line break - so the value is written as it now reads, on one line.
static func rewritten(layout: Dictionary, rewrite: Callable) -> Dictionary:
	var one_line: String = str(rewrite.call(str(layout.get("one_line", ""))))
	var written_text: String = str(rewrite.call(str(layout.get("written", ""))))
	# The line break a layout keeps right inside a bracket is no part of the one line it reads as.
	var joined: Dictionary = join(written_text.strip_edges().split("\n"))
	if joined.is_empty() or str(joined["text"]) != one_line:
		return {}
	return {"one_line": one_line, "written": written_text}


## A value typed with line breaks - in the parameters window, where it shows as written - as the row
## keeps it: {"one_line": the value read on one line, "layout": {"one_line", "written"}}, or {} when the
## breaks are not all inside open brackets (or after a `\`) and so are not layout but part of the code.
static func settle(value: String) -> Dictionary:
	if not value.strip_edges().contains("\n") or not breaks_inside_brackets(value.strip_edges()):
		return {}
	var joined: Dictionary = join(value.strip_edges().split("\n"))
	if joined.is_empty():
		return {}
	var one_line: String = str(joined["text"])
	return {"one_line": one_line, "layout": {"one_line": one_line, "written": value}}


## Whether every line break of `text` stands inside an open bracket or after a trailing `\`: the only
## places GDScript reads a break as a space, so the text is one value however it is laid out. A
## triple-quoted string, whose breaks are part of the value, is not.
static func breaks_inside_brackets(text: String) -> bool:
	if text.contains("\"\"\"") or text.contains("'''"):
		return false
	var depth: int = 0
	var quote: String = ""
	var index: int = 0
	while index < text.length():
		var character: String = text[index]
		if not quote.is_empty():
			if character == "\\":
				index += 2
				continue
			if character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
		elif character == "#":
			return false
		elif character in "([{":
			depth += 1
		elif character in ")]}":
			depth -= 1
		elif character == "\n" and depth <= 0 and not text.substr(0, index).rstrip(" \t").ends_with("\\"):
			return false
		index += 1
	return depth == 0


## How many entries a list or table literal holds (`[a, b, c]` gives 3, a trailing comma allowed), or
## -1 when `value` is not one literal list or table.
static func entry_count(value: String) -> int:
	var text: String = value.strip_edges()
	if text.length() < 2 or not ((text.begins_with("[") and text.ends_with("]")) or (text.begins_with("{") and text.ends_with("}"))):
		return -1
	var depth: int = 0
	var quote: String = ""
	var entries: int = 0
	var since_comma: bool = false
	var index: int = 1
	while index < text.length() - 1:
		var character: String = text[index]
		if not quote.is_empty():
			if character == "\\":
				index += 1
			elif character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
			since_comma = true
		elif character in "([{":
			depth += 1
			since_comma = true
		elif character in ")]}":
			depth -= 1
			if depth < 0:
				return -1  # the opening bracket closed early: two literals, not one
		elif character == "," and depth == 0:
			entries += 1
			since_comma = false
		elif character != " " and character != "\t":
			since_comma = true
		index += 1
	return entries + (1 if since_comma else 0)


## Whether a line carries a `#` comment: a `#` outside every string on it.
static func _has_comment(line: String) -> bool:
	var quote: String = ""
	var index: int = 0
	while index < line.length():
		var character: String = line[index]
		if not quote.is_empty():
			if character == "\\":
				index += 2
				continue
			if character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
		elif character == "#":
			return true
		index += 1
	return false

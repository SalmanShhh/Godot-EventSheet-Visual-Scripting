@tool
extends RefCounted

# How a file's lines are written, where that differs from what a sheet writes: a byte order mark,
# Windows line endings, no newline after the last line, spaces for indentation, and blank lines that
# hold spaces or tabs. The reader takes the differences out, reads the plain text, and the compiler puts
# them back, so the file opens as events, an untouched save writes the same bytes, and a new line is
# written the way the rest of the file is.
#
# The importer keeps a layout only when writing the sheet back with it gives the file exactly. Loaded by
# path, so nothing that never reads or writes a file compiles it.
#
# The keys of a layout, all optional:
#   bom      true: the file starts with a byte order mark (written by the file writer, never in the text)
#   no_eol   true: no newline after the last line
#   crlf     true: every line ends with a carriage return and a newline
#   indent   int: the number of spaces that stand for one tab
#   blanks   Array of [line above, what the blank line holds, line below]
#   mixed    true: the file ends its lines two ways, which nothing here can write back
#   unread   true: it could not be read past and written back, so it was read as it stands

const BOM: Array = [0xEF, 0xBB, 0xBF]


## {"text": the plain text, "layout": what was taken out}. An empty layout means the text is as given.
static func read(source: String) -> Dictionary:
	var layout: Dictionary = {}
	var text: String = source
	if text.contains("\r"):
		var pairs: int = text.count("\r\n")
		if pairs == text.count("\r") and pairs == text.count("\n"):
			layout["crlf"] = true
			text = text.replace("\r\n", "\n")
		else:
			layout["mixed"] = true
	if not text.ends_with("\n"):
		layout["no_eol"] = true
		text += "\n"
	if layout.has("mixed"):
		return {"text": text, "layout": layout}
	var lines: PackedStringArray = text.split("\n")
	var inside: PackedByteArray = _inside_strings(lines)
	var unit: int = _space_unit(lines, inside)
	if unit > 0:
		layout["indent"] = unit
		for index: int in range(lines.size()):
			if inside[index] == 0 and lines[index].begins_with(" "):
				var spaces: int = lines[index].length() - lines[index].lstrip(" ").length()
				if spaces < lines[index].length() and not lines[index].strip_edges().is_empty():
					@warning_ignore("integer_division")
					lines[index] = "\t".repeat(spaces / unit) + lines[index].substr((spaces / unit) * unit)
	var blanks: Array = []
	var held: bool = false
	var above: String = ""
	var waiting: Array = []
	for index: int in range(lines.size() - 1):
		var line: String = lines[index]
		if inside[index] == 0 and line.strip_edges().is_empty():
			waiting.append([above, line, ""])
			held = held or not line.is_empty()
			lines[index] = ""
			continue
		for blank: Array in waiting:
			blank[2] = line
		blanks.append_array(waiting)
		waiting.clear()
		above = line
	blanks.append_array(waiting)
	if held:
		layout["blanks"] = blanks
	return {"text": "\n".join(lines), "layout": layout}


## The part of `source`'s layout that holds whatever the rest of the file looks like: the last newline,
## and the note that the endings are mixed. {"text", "layout"}.
static func read_frame(source: String) -> Dictionary:
	var layout: Dictionary = {}
	var text: String = source
	if text.contains("\r") and not (text.count("\r\n") == text.count("\r") and text.count("\r\n") == text.count("\n")):
		layout["mixed"] = true
	if not text.ends_with("\n"):
		layout["no_eol"] = true
		text += "\n"
	return {"text": text, "layout": layout}


## The text a sheet with `layout` was read from, for a reader handed the file's own text again.
static func plain_text(layout: Dictionary, source: String) -> String:
	if layout.has("crlf") or layout.has("indent") or layout.has("blanks"):
		return str(read(source)["text"])
	if layout.has("no_eol") and not source.ends_with("\n"):
		return source + "\n"
	return source


## `text` (tabs, newlines, a newline at the end) written the way the file was.
static func write(layout: Dictionary, text: String) -> String:
	var written: String = text
	if layout.has("crlf"):
		# A line typed or pasted with its own carriage return must not get a second one.
		written = written.replace("\r\n", "\n")
	if layout.has("indent") or layout.has("blanks"):
		var lines: PackedStringArray = written.split("\n")
		var inside: PackedByteArray = _inside_strings(lines)
		var holds: Array = _blank_holds(layout.get("blanks", []), lines, inside)
		var unit: int = int(layout.get("indent", 0))
		for index: int in range(lines.size()):
			if unit > 0 and inside[index] == 0 and lines[index].begins_with("\t"):
				var tabs: int = lines[index].length() - lines[index].lstrip("\t").length()
				lines[index] = " ".repeat(tabs * unit) + lines[index].substr(tabs)
		for hold: Array in holds:
			lines[hold[0]] = hold[1]
		written = "\n".join(lines)
	if layout.has("no_eol") and written.ends_with("\n"):
		written = written.left(written.length() - 1)
	if layout.has("crlf"):
		written = written.replace("\n", "\r\n")
	return written


## True when the file at `path` starts with a byte order mark, which reading it as text takes off.
static func starts_with_bom(path: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < BOM.size():
		return false
	return Array(file.get_buffer(BOM.size())) == BOM


## [line index, what it holds] for every blank line of `lines` the file kept something on. A blank line
## is known by the lines around it; after an edit, by the one below it, then by the one above.
static func _blank_holds(blanks: Array, lines: PackedStringArray, inside: PackedByteArray) -> Array:
	var found: Array = []
	if blanks.is_empty():
		return found
	var by_both: Dictionary = {}
	var by_below: Dictionary = {}
	var by_above: Dictionary = {}
	for blank: Array in blanks:
		by_both.get_or_add("%s\n%s" % [blank[0], blank[2]], []).append(blank[1])
		by_below.get_or_add(blank[2], []).append(blank[1])
		by_above.get_or_add(blank[0], []).append(blank[1])
	var used: Dictionary = {}
	var above: String = ""
	var waiting: PackedInt32Array = PackedInt32Array()
	for index: int in range(lines.size()):
		var last: bool = index == lines.size() - 1
		if not last and inside[index] == 0 and lines[index].is_empty():
			waiting.append(index)
			continue
		var below: String = "" if last else lines[index]
		for at: int in waiting:
			var key: String = "%s\n%s" % [above, below]
			var held: Array = by_both.get(key, by_below.get(below, by_above.get(above, [])))
			var seen: int = int(used.get(key, 0))
			used[key] = seen + 1
			if seen < held.size() and not str(held[seen]).is_empty():
				found.append([at, held[seen]])
		waiting.clear()
		above = below
	return found


## The spaces one level of indentation takes in a file indented with spaces alone, 0 for any other.
static func _space_unit(lines: PackedStringArray, inside: PackedByteArray) -> int:
	var unit: int = 0
	var opens_block: bool = false
	for index: int in range(lines.size()):
		var line: String = lines[index]
		if inside[index] == 1 or line.strip_edges().is_empty():
			continue
		if line.begins_with("\t"):
			return 0
		if line.strip_edges().begins_with("#"):
			continue
		if unit == 0 and opens_block and line.begins_with(" "):
			unit = line.length() - line.lstrip(" ").length()
		opens_block = line.strip_edges().ends_with(":")
	return unit


## 1 for every line that starts inside a string literal, so it is content and not layout.
static func _inside_strings(lines: PackedStringArray) -> PackedByteArray:
	var inside: PackedByteArray = PackedByteArray()
	inside.resize(lines.size())
	var quote: String = ""
	for index: int in range(lines.size()):
		var line: String = lines[index]
		inside[index] = 0 if quote.is_empty() else 1
		if quote.is_empty() and not line.contains("\"") and not line.contains("'"):
			continue
		var at: int = 0
		while at < line.length():
			var character: String = line[at]
			if not quote.is_empty():
				if character == "\\":
					at += 1
				elif line.substr(at, quote.length()) == quote:
					at += quote.length() - 1
					quote = ""
			elif character == "\"" or character == "'":
				quote = character
				if line.substr(at, 3) == character.repeat(3):
					quote = character.repeat(3)
					at += 2
			elif character == "#":
				break
			at += 1
	return inside

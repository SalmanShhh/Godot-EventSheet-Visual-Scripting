@tool
extends RefCounted
# The one writer of a script's first lines: the name, the base, the icon, @tool, the ## description and a
# behaviour's category line. Every form that edits one of them comes through write().
#
# It is held to the rule the importer is held to: prove the result or do not do it. edit_of() works one edit out on the
# text the sheet would save. The rows that hold those lines are changed in a copy, and only when that copy saves exactly
# the edited text, and the text reads back what was typed, does the sheet take them. Anything else is REFUSED, with the
# sheet as it was.
#
# Loaded by path when an edit asks, so opening a sheet never reads it.

const Bands := preload("res://addons/eventsheet/editor/interaction/sheet_head_bands.gd")

const UNCHANGED := 0
const WRITTEN := 1
const REFUSED := 2

## The sheet field that mirrors each band. A sheet that is no script has nothing but these.
const FIELDS: Dictionary = {
	Bands.BAND_NAME: "custom_class_name",
	Bands.BAND_EXTENDS: "host_class",
	Bands.BAND_ICON: "custom_class_icon",
	Bands.BAND_TOOL: "tool_mode",
	Bands.BAND_DESCRIPTION: "class_description",
	Bands.BAND_CATEGORY: "addon_category",
}

## The word each part follows and what a line of its own looks like.
const WORDS: Dictionary = {
	Bands.BAND_NAME: ["class_name", "class_name %s"],
	Bands.BAND_EXTENDS: ["extends", "extends %s"],
	Bands.BAND_ICON: ["@icon", "@icon(\"%s\")"],
	Bands.BAND_TOOL: ["@tool", "%s"],
	Bands.BAND_CATEGORY: ["## @ace_category", "## @ace_category(\"%s\")"],
}


## Writes `changes` ({band: its new value, "" to take it out}) into the sheet, all of them or none. The
## description is the whole of it, one line per line; @tool is "true" or "false".
static func write(sheet: EventSheetResource, changes: Dictionary) -> int:
	var script: bool = not sheet.external_source_path.is_empty()
	var trial: EventSheetResource = sheet.duplicate(false)
	# The proof reads the plain spelling and layout; the sheet keeps the ones of its file.
	trial.file_layout = {}
	trial.annotation_gate_canonical = true
	# A sheet that is no script has its first lines written from its fields: only a line its rows hold is changed.
	var text: PackedStringArray = _saved_lines(trial) if script else Bands.prelude_text(trial).split("\n")
	var wanted: Dictionary = {}
	for band: String in changes:
		var value: Variant = str(changes[band]).strip_edges()
		var line_value: String = value
		if band == Bands.BAND_TOOL:
			value = str(changes[band]) == "true"
			line_value = "@tool" if value else ""
		var places: Dictionary = Bands.places(text)
		var said: String = Bands.said_by(text, places, band)
		if said == line_value if script else (trial.get(FIELDS[band]) == value and said in ["", line_value]):
			continue
		wanted[band] = line_value
		trial.set(FIELDS[band], value)
		if band == Bands.BAND_TOOL and value and sheet.typed_node_variables and not sheet.tool_mode:
			# The declarations of the nodes the script calls stay in it.
			trial.node_variable_types = load(EventSheetCompiler.NODE_VARIABLES_PATH).classes_of(sheet)
		if not script and not places.has(band):
			continue
		if script and band != Bands.BAND_DESCRIPTION:
			# What the compiler writes from the field further down is its own: an icon line on each function in the
			# picker, the undo lines of a tool script. The edit is held to the text that has them. The field of the
			# description is read back from the text below.
			text = _saved_lines(trial)
		var edit: Array = edit_of(text, band, line_value)
		if edit.is_empty() or not _splice_rows(trial, edit):
			return REFUSED
		text = _spliced(text, edit)
	if wanted.is_empty():
		return UNCHANGED
	if script:
		trial.class_description = EventSheetCompiler.description_under_extends(text)
		if _saved_lines(trial) != text:
			return REFUSED
		for band: String in wanted:
			var read: String = Bands.said_by(text, Bands.places(text), band)
			# The `@tutorial` and other `@` lines typed below a description are no words of it.
			if read != wanted[band] and (read.is_empty() or not str(wanted[band]).begins_with(read + "\n@")):
				return REFUSED
	for field: String in FIELDS.values() + ["events", "node_variable_types"]:
		sheet.set(field, trial.get(field))
	return WRITTEN


## The same edit on a text of its own, "" when it cannot be made.
static func rewritten(code: String, band: String, value: String) -> String:
	var lines: PackedStringArray = code.split("\n")
	if Bands.said_by(lines, Bands.places(lines), band) == value:
		return code
	var edit: Array = edit_of(lines, band, value)
	return "" if edit.is_empty() else "\n".join(_spliced(lines, edit))


## One band's edit of a script's lines as [the line it starts at, how many go, the lines put there], [] when these
## first lines cannot take it.
static func edit_of(lines: PackedStringArray, band: String, value: String) -> Array:
	var found: Dictionary = Bands.places(lines)
	if not found.has(band) and _is_unread(lines, found, band):
		return []
	if band == Bands.BAND_DESCRIPTION:
		return _description_edit(lines, found, value)
	if found.has(band):
		var part: Vector3i = found[band]
		var line: String = lines[part.x]
		if not value.is_empty():
			return [part.x, 1, PackedStringArray([line.substr(0, part.y) + value + line.substr(part.z)])]
		# Out goes the word with its value; what shares the line stays.
		var stop: int = part.z if band in [Bands.BAND_NAME, Bands.BAND_EXTENDS, Bands.BAND_TOOL] else line.find(")", part.z) + 1
		var rest: String = (line.substr(0, line.rfind(WORDS[band][0], part.y)) + line.substr(stop).strip_edges()).strip_edges()
		return [part.x, 1, PackedStringArray() if rest.is_empty() else PackedStringArray([rest])]
	return [_place_for(lines, found, band), 0, PackedStringArray([WORDS[band][1] % value])]


## True when a `class_name` or `extends` the edit has to know about may stand where the first lines could not be
## read: a second one would be one too many, and a description added without it would stand in the wrong place.
static func _is_unread(lines: PackedStringArray, found: Dictionary, band: String) -> bool:
	var needed: Array = [band]
	if band == Bands.BAND_DESCRIPTION:
		needed = [] if found.has(Bands.BAND_NAME) or found.has(Bands.BAND_EXTENDS) else [Bands.BAND_NAME, Bands.BAND_EXTENDS]
	elif not band in [Bands.BAND_NAME, Bands.BAND_EXTENDS]:
		return false
	for index: int in range(lines.size()):
		if index < int(found["end"]) and lines[index].ends_with("\\"):
			return true
		for word: String in needed:
			if index >= int(found["end"]) and lines[index].begins_with(WORDS[word][0] + " "):
				return true
	return false


## Where GDScript wants a line the script does not have yet.
static func _place_for(lines: PackedStringArray, found: Dictionary, band: String) -> int:
	# The top of the file, under the comment that opens it - unless that comment is the first member's own.
	var top: int = 0
	while top < int(found["end"]) and lines[top].begins_with("#"):
		top += 1
	if top == int(found["end"]) and top < lines.size():
		top = 0
	var class_line: int = mini((found.get(Bands.BAND_NAME, Vector3i(lines.size(), 0, 0)) as Vector3i).x,
		(found.get(Bands.BAND_EXTENDS, Vector3i(lines.size(), 0, 0)) as Vector3i).x)
	if band == Bands.BAND_TOOL:
		return top
	if band == Bands.BAND_ICON or band == Bands.BAND_CATEGORY:
		return class_line if class_line < lines.size() else top
	if band == Bands.BAND_NAME and class_line < lines.size() and not lines[class_line].begins_with("@"):
		return class_line
	return int(found["last"]) + 1 if int(found["last"]) >= 0 else top


static func _description_edit(lines: PackedStringArray, found: Dictionary, words: String) -> Array:
	var put: PackedStringArray = PackedStringArray()
	for line: String in (words.split("\n") if not words.is_empty() else PackedStringArray()):
		put.append(("## " + line) if not line.is_empty() else "##")
	if found.has(Bands.BAND_DESCRIPTION):
		var block: Vector2i = found[Bands.BAND_DESCRIPTION]
		var gone: int = block.y - block.x
		# One of the empty lines around a paragraph goes with it.
		if put.is_empty() and block.y < lines.size() and lines[block.y].is_empty():
			if block.x == 0:
				return [0, gone + 1, put]
			if lines[block.x - 1].is_empty():
				return [block.x - 1, gone + 1, put]
		return [block.x, gone, put]
	var at: int = 0
	var named: Vector3i = found.get(Bands.BAND_NAME, Vector3i(-1, 0, 0))
	var base: Vector3i = found.get(Bands.BAND_EXTENDS, Vector3i(-1, 0, 0))
	if base.x >= 0 and base.x != named.x:
		at = base.x + 1
	elif named.x >= 0:
		return [named.x, 0, put]
	# An empty line keeps it from reading as the comment of what follows. The `## @` lines of the class need none.
	var below: int = at
	while below < int(found["end"]) and lines[below].begins_with("##"):
		below += 1
	var tags_of_class: bool = below > at and lines[at].begins_with("## @") and (below < int(found["end"]) or below == lines.size())
	if at < lines.size() and not lines[at].is_empty() and not tags_of_class:
		put.append("")
	return [at, 0, put]


static func _spliced(lines: PackedStringArray, edit: Array) -> PackedStringArray:
	return lines.slice(0, edit[0]) + (edit[2] as PackedStringArray) + lines.slice(int(edit[0]) + int(edit[1]))


## The text the sheet would save, as lines.
static func _saved_lines(sheet: EventSheetResource) -> PackedStringArray:
	return str(EventSheetCompiler.echo(sheet).get("output", "")).split("\n")


## Makes the edit in the rows that hold the lines: a row whose lines change is replaced by one that writes the new
## ones. False when a line belongs to a row that is no code block and no comment.
static func _splice_rows(sheet: EventSheetResource, edit: Array) -> bool:
	var rows: Array = Bands.head_rows(sheet)
	var at: int = edit[0]
	var until: int = at + int(edit[1])
	# The row that takes the new lines: the one holding the first line that goes, else the code block the place
	# is in or at the end of. Without one they are a code block of their own, at or inside a comment.
	var target: int = -1
	var start: int = 0
	for index: int in range(rows.size()):
		var end: int = start + (rows[index][1] as PackedStringArray).size()
		var holds: bool = at >= start and at < end
		if until > at and holds:
			target = index
		elif until == at and rows[index][0] is RawCodeRow and (holds or at == end) and target < 0:
			target = index
		start = end
	var events: Array[Resource] = []
	start = 0
	for index: int in range(rows.size()):
		var lines: PackedStringArray = rows[index][1]
		var kept: PackedStringArray = PackedStringArray()
		for line_index: int in range(lines.size() + 1):
			if index == target and start + line_index == at:
				kept.append_array(edit[2])
			if line_index < lines.size() and (start + line_index < at or start + line_index >= until):
				kept.append(lines[line_index])
		if target < 0 and at >= start and at < start + lines.size():
			if at > start:
				events.append(_row_of(rows[index][0], lines.slice(0, at - start)))
			events.append(_code_row(edit[2] + lines.slice(at - start) if at > start else edit[2]))
			if at == start:
				events.append(rows[index][0])
		elif kept == lines:
			events.append(rows[index][0])
		elif not (rows[index][0] is RawCodeRow or rows[index][0] is CommentRow):
			return false
		elif not kept.is_empty():
			events.append(_row_of(rows[index][0], kept))
		start += lines.size()
	if target < 0 and start == at:
		events.append(_code_row(edit[2]))
	events.append_array(sheet.events.slice(rows.size()))
	sheet.events = events
	return true


static func _code_row(lines: PackedStringArray) -> RawCodeRow:
	var row: RawCodeRow = RawCodeRow.new()
	row.code = "\n".join(lines)
	return row


## `row` writing `lines` instead: a code block with that code, a comment with those words. A comment left without
## words, or given an empty `##` line (which reads as code when the file is opened), becomes a code block.
static func _row_of(row: Resource, lines: PackedStringArray) -> Resource:
	if row is RawCodeRow:
		var block: RawCodeRow = row.duplicate()
		block.code = "\n".join(lines)
		return block
	var note: CommentRow = row.duplicate()
	var first: int = 0
	while first < lines.size() and lines[first].is_empty():
		first += 1
	var after: int = lines.size()
	while after > first and lines[after - 1].is_empty():
		after -= 1
	var words: PackedStringArray = PackedStringArray()
	for line: String in lines.slice(first, after):
		if not line.begins_with(note.emit_marker()):
			return _code_row(lines)
		words.append(line.substr(note.emit_marker().length()))
	if words.is_empty():
		return _code_row(lines)
	note.blank_lines_before = first
	note.blank_lines_after = lines.size() - after
	note.text = "\n".join(words)
	return note

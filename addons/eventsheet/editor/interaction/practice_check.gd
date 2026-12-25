# Godot EventSheets - the pure half of "Write this event in GDScript"
#
# A reader practises GDScript on one of their own events: the event's code is hidden, they type the
# lines they think it writes, and this answers - the same, or what differs, in plain words. Nothing
# here draws or edits; a test pins every answer without a window.
#
#   event_code(sheet, event)        -> {ok, header, lines}   what the event writes, one level in
#   read_back(sheet, header, text)  -> {ok, rows, source}    typed lines read as rows, by the importer
#   check(sheet, event, text)       -> {verdict, parts, matched, notes, idea, said}
#   hints(sheet, event)             -> [name, first line, the answer]
#
# The comparison is by the parts the sheet draws: the conditions of the `if` line, then each line
# of its body. A line wrapped over several (inside brackets, or ending in a backslash) is one line,
# and brackets around a whole condition are set aside, on the first line and on every `if`, `elif`
# and `while` under it. A part is equal when it is the same words with the spaces collapsed; a text
# that differs only in spacing or brackets is still the same when the importer reads it back to the
# very lines the event writes.
@tool
class_name EventSheetPracticeCheck
extends RefCounted

const ReadingDoors := preload("res://addons/eventsheet/editor/interaction/reading_doors.gd")

const VERDICT_SAME := "same"
const VERDICT_ALMOST := "almost"
const VERDICT_DIFFERENT := "different"
const VERDICT_UNREADABLE := "unreadable"
const VERDICT_EMPTY := "empty"

## What a handler read from a file remembers about its wiring, its header and where it sits, beside the
## lists scene_wiring.gd keeps. Rows made from typed lines take all of it from the event they replace.
const HANDLER_METAS: Array[String] = ["__source_leading_blanks", "__source_ready_blanks", "__source_ready_header",
	"__source_retire_guard", "__source_guard_lines", "__source_lambda_connect", "__lambda_connect_id",
	"__source_lambda_in_place", "__notification_if_chain", "__group_slug", "__region_before"]
const SCENE_WIRING_PATH := "res://addons/eventforge/compiler/scene_wiring.gd"

## True when the last rows asked for were refused because they would have changed lines outside the event.
static var refused_outside: bool = false

## Near misses that deserve their own sentence: the line the reader wrote has `wrote`, the event has
## `wanted`. The sentence says why they are not the same thing. English code words, translated frame.
## A miss that links pages (`pages`) links Godot's pages on the idea that was missed, not the event's own idea.
const NEAR_MISSES: Array[Dictionary] = [
	{"wrote": "is_action_pressed", "wanted": "is_action_just_pressed",
		"say": "%s is true on every frame the key is held, so it would fire again and again. The event uses %s, true only on the frame the key goes down.", "pages": "input"},
	{"wrote": "is_action_just_pressed", "wanted": "is_action_pressed",
		"say": "%s is true only on the frame the key goes down. The event uses %s, true on every frame the key is held.", "pages": "input"},
	{"wrote": "is_action_released", "wanted": "is_action_just_released",
		"say": "%s stays true while the key is up. The event uses %s, true only on the frame it is let go.", "pages": "input"},
	{"wrote": "is_action_just_released", "wanted": "is_action_released",
		"say": "%s is true only on the frame the key is let go. The event uses %s, true while it stays up.", "pages": "input"},
]


## The docs pages of the Input idea: title and path under the docs root.
static func input_pages() -> Array:
	return [
		[EventSheetL10n.translate("Godot docs: Input"), "classes/class_input.html"],
		[EventSheetL10n.translate("Godot docs: Input examples"), "tutorials/inputs/input_examples.html"],
	]


static func _plain(sheet: EventSheetResource, output: String) -> String:
	if sheet.file_layout.is_empty():
		return output
	return load("res://addons/eventforge/file_layout.gd").plain_text(sheet.file_layout, output)


## What `event` writes: the lines of its own block, taken out to the margin, and the function header
## they sit under. An event inside another event writes its lines deeper in the same function, so the
## answer also says how far in they were (`indent`, 1 for an event at the top of its function).
## {ok: false} for an event the source map has no lines for.
static func event_code(sheet: EventSheetResource, event: EventRow) -> Dictionary:
	if sheet == null or event == null:
		return {"ok": false}
	var compiled: Dictionary = ReadingDoors.compiler().echo(sheet, true)
	# Read with tabs and plain newlines, whatever the file it is written to uses.
	var output: String = _plain(sheet, str(compiled.get("output", "")))
	var range_lines: Vector2i = EventSheetLineRowMapper.range_for_resource(compiled.get("source_map", []), event)
	if range_lines.x <= 0:
		return {"ok": false}
	var lines: PackedStringArray = output.split("\n")
	var first: int = range_lines.x - 1
	var last: int = mini(range_lines.y - 1, lines.size() - 1)
	var header: String = ""
	for index: int in range(first, -1, -1):
		if lines[index].begins_with("func "):
			header = lines[index]
			break
	if header.is_empty():
		return {"ok": false}
	var body: PackedStringArray = PackedStringArray()
	for index: int in range(first, last + 1):
		body.append(lines[index])
	# An event that is a whole function (a signal handler) starts at its own header: its body is what is under it.
	if not body.is_empty() and body[0].begins_with("func "):
		header = body[0]
		body.remove_at(0)
	while not body.is_empty() and body[body.size() - 1].strip_edges().is_empty():
		body.remove_at(body.size() - 1)
	var indent: int = 1
	for line: String in body:
		if not line.strip_edges().is_empty():
			indent = maxi(1, line.length() - line.lstrip("\t").length())
			break
	var dedented: PackedStringArray = PackedStringArray()
	for line: String in body:
		dedented.append(dedent(line, indent))
	return {"ok": not dedented.is_empty(), "header": header, "lines": dedented, "indent": indent}


## `line` with up to `tabs` leading tabs taken off.
static func dedent(line: String, tabs: int) -> String:
	var cut: int = 0
	while cut < tabs and cut < line.length() and line[cut] == "\t":
		cut += 1
	return line.substr(cut)


## Whether an event can be practised: the compiled script holds lines of its own for it, wherever it
## sits - at the top of a function, in a group, or inside another event.
static func can_practise(sheet: EventSheetResource, event: EventRow) -> bool:
	return bool(event_code(sheet, event).get("ok", false))


## The typed lines as the file would hold them: under the event's function header, in a script that
## extends the sheet's host. `text` is the lines as typed, one level out.
static func source_for(sheet: EventSheetResource, header: String, text: String) -> String:
	var indented: PackedStringArray = PackedStringArray()
	for line: String in text.split("\n"):
		indented.append(("\t" + line) if not line.strip_edges().is_empty() else "")
	var host: String = sheet.host_class if sheet != null and not sheet.host_class.is_empty() else "Node"
	return "extends %s\n\n\n%s\n%s\n" % [host, header, "\n".join(indented)]


## The typed lines read as rows by the importer that opens a `.gd` file: {ok, rows, source}. The rows
## are everything the reading made after the script's own `extends` line.
static func read_back(sheet: EventSheetResource, header: String, text: String) -> Dictionary:
	var source: String = source_for(sheet, header, text)
	var opened: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(source, true, "")
	if opened == null:
		return {"ok": false, "source": source, "rows": []}
	var rows: Array = []
	for row: Variant in opened.events:
		if row is RawCodeRow and (row as RawCodeRow).code.strip_edges().begins_with("extends") \
				and (row as RawCodeRow).code.strip_edges().count("\n") == 0:
			continue
		rows.append(row)
	return {"ok": not rows.is_empty(), "rows": rows, "source": source, "sheet": opened}


## What a reading compiles to under its function: the lines of the function the reading holds, one
## level in. Used to say two spellings are one event.
static func compiled_lines(reading: EventSheetResource) -> PackedStringArray:
	var output: String = str(ReadingDoors.compiler().echo(reading, true).get("output", ""))
	var found: PackedStringArray = PackedStringArray()
	var inside: bool = false
	for line: String in output.split("\n"):
		if line.begins_with("func "):
			inside = true
			continue
		if inside:
			if not line.is_empty() and not line.begins_with("\t"):
				break
			found.append(line.substr(1) if line.begins_with("\t") else line)
	while not found.is_empty() and found[found.size() - 1].strip_edges().is_empty():
		found.remove_at(found.size() - 1)
	return found


## Spaces collapsed, ends trimmed: what two spellings of one part share.
static func normal(line: String) -> String:
	return " ".join(line.replace("\t", " ").strip_edges().split(" ", false))


## A part with every space outside quotes removed: `x=-1` and `x = -1` are one part, `a and b` is not
## `ab` only because the words keep their letters. What two spellings of one line share.
static func squash(line: String) -> String:
	var kept: String = ""
	var quote: String = ""
	for letter: String in line:
		if quote != "":
			kept += letter
			if letter == quote:
				quote = ""
		elif letter == "\"" or letter == "'":
			quote = letter
			kept += letter
		elif letter != " " and letter != "\t":
			kept += letter
	return kept


## The parts of a block of lines: the conditions of a leading `if` (split where `and` / `or` sits
## outside brackets and quotes), then each line of the body as one part. {conditions, joiner, body}.
static func parts_of(wrapped: PackedStringArray) -> Dictionary:
	var lines: PackedStringArray = joined_lines(wrapped)
	var conditions: PackedStringArray = PackedStringArray()
	var joiner: String = ""
	var body: PackedStringArray = PackedStringArray()
	var start: int = 0
	if not lines.is_empty():
		var head: String = lines[0].strip_edges()
		if (head.begins_with("if ") or head.begins_with("if(")) and head.ends_with(":") and not lines[0].begins_with("\t"):
			var split: Dictionary = _split_joined(without_outer_brackets(head.substr(2, head.length() - 3)))
			conditions = split["parts"]
			joiner = str(split["joiner"])
			start = 1
	for index: int in range(start, lines.size()):
		var line: String = lines[index]
		if line.strip_edges().is_empty():
			continue
		body.append(_without_condition_brackets(normal(line)))
	return {"conditions": conditions, "joiner": joiner, "body": body}


## A body line with the brackets of its condition set aside: `elif (a and b):` is `elif a and b:`, and so
## is `elif (a) and (b):`. A bracket that holds an `and`, an `or` or an `if` of its own decides something
## and stays. Any other line comes back as it is.
static func _without_condition_brackets(line: String) -> String:
	for word: String in ["if", "elif", "while"]:
		if not (line.begins_with(word + " ") or line.begins_with(word + "(")) or not line.ends_with(":"):
			continue
		var split: Dictionary = _split_joined(without_outer_brackets(line.substr(word.length(), line.length() - word.length() - 1)))
		var terms: PackedStringArray = split["written"]
		var bare: PackedStringArray = split["parts"]
		var joiners: PackedStringArray = split["joiners"]
		var condition: String = ""
		for index: int in range(terms.size()):
			var decides: bool = bare[index].contains(" if ") or (_split_joined(bare[index])["parts"] as PackedStringArray).size() > 1
			condition += (" %s " % joiners[index - 1] if index > 0 else "") + (terms[index] if decides else bare[index])
		return "%s %s:" % [word, condition]
	return line


## Each statement on one line: a line that leaves a bracket open, or ends in a backslash, takes the
## lines after it, with no space put inside a bracket. Quotes and comments hold no brackets.
static func joined_lines(lines: PackedStringArray) -> PackedStringArray:
	var joined: PackedStringArray = PackedStringArray()
	var current: String = ""
	var depth: int = 0
	var open: bool = false
	for line: String in lines:
		var quote: String = ""
		var code: String = line
		for index: int in range(line.length()):
			var letter: String = line[index]
			if quote != "":
				if letter == quote and (index == 0 or line[index - 1] != "\\"):
					quote = ""
			elif letter == "\"" or letter == "'":
				quote = letter
			elif letter == "#":
				code = line.substr(0, index).strip_edges(false, true)
				break
			elif letter in "([{":
				depth += 1
			elif letter in ")]}":
				depth -= 1
		var carried: bool = code.ends_with("\\")
		if carried:
			code = code.left(-1).strip_edges(false, true)
		if open:
			var piece: String = code.strip_edges()
			var tight: bool = current.ends_with("(") or current.ends_with("[") or piece.begins_with(")") or piece.begins_with("]")
			current += piece if tight or piece.is_empty() else " " + piece
		else:
			current = code
		open = depth > 0 or carried
		if not open:
			joined.append(current)
	if open:
		joined.append(current)
	return joined


## `text` without the brackets that hold the whole of it: `(a and b)` is `a and b`, and
## `(a) and (b)` stays as it is.
static func without_outer_brackets(text: String) -> String:
	var bare: String = text.strip_edges()
	while bare.begins_with("(") and bare.ends_with(")"):
		var depth: int = 0
		var quote: String = ""
		for index: int in range(bare.length() - 1):
			var letter: String = bare[index]
			if quote != "":
				if letter == quote and bare[index - 1] != "\\":
					quote = ""
			elif letter == "\"" or letter == "'":
				quote = letter
			elif letter == "(":
				depth += 1
			elif letter == ")":
				depth -= 1
				if depth == 0:
					return bare
		bare = bare.substr(1, bare.length() - 2).strip_edges()
	return bare


## A condition cut where `and` / `or` sits outside brackets and quotes: `parts` without the brackets that
## hold the whole of one, `written` with them, `joiners` between them and `joiner`, the last of those.
static func _split_joined(test: String) -> Dictionary:
	var parts: PackedStringArray = PackedStringArray()
	var written: PackedStringArray = PackedStringArray()
	var joiners: PackedStringArray = PackedStringArray()
	var depth: int = 0
	var quote: String = ""
	var joiner: String = ""
	var current: String = ""
	var index: int = 0
	while index < test.length():
		var letter: String = test[index]
		if quote != "":
			if letter == quote:
				quote = ""
		elif letter == "\"" or letter == "'":
			quote = letter
		elif letter in "([{":
			depth += 1
		elif letter in ")]}":
			depth -= 1
		elif depth == 0 and letter == " ":
			var word: String = ""
			if test.substr(index, 5) == " and ":
				word = "and"
			elif test.substr(index, 4) == " or ":
				word = "or"
			if word != "":
				written.append(normal(current))
				parts.append(without_outer_brackets(normal(current)))
				joiners.append(word)
				current = ""
				joiner = word
				index += word.length() + 2
				continue
		current += letter
		index += 1
	written.append(normal(current))
	parts.append(without_outer_brackets(normal(current)))
	return {"parts": parts, "joiner": joiner, "written": written, "joiners": joiners}


## The whole answer to one typed attempt:
##   verdict   same | almost | different | unreadable | empty
##   parts     how many parts the event has
##   matched   how many of them the attempt has the same
##   notes     plain sentences, one per difference (and the near-miss sentence where one applies)
##   said      the verdict as one short line
##   idea      {id, phrase, search} the event is, for the words and the docs link
static func check(sheet: EventSheetResource, event: EventRow, attempt: String) -> Dictionary:
	var answer: Dictionary = event_code(sheet, event)
	var idea: Dictionary = idea_of(answer.get("lines", PackedStringArray()))
	if not bool(answer.get("ok", false)):
		return {"verdict": VERDICT_UNREADABLE, "parts": 0, "matched": 0, "notes": PackedStringArray(),
			"said": EventSheetL10n.translate("This event has no lines of its own to write."), "idea": idea}
	var wanted: PackedStringArray = answer["lines"]
	var wanted_parts: Dictionary = parts_of(wanted)
	var shape: Dictionary = {"conditions": (wanted_parts["conditions"] as PackedStringArray).size(),
		"lines": (wanted_parts["body"] as PackedStringArray).size()}
	var total: int = int(shape["conditions"]) + int(shape["lines"])
	if attempt.strip_edges().is_empty():
		return {"verdict": VERDICT_EMPTY, "parts": total, "matched": 0, "notes": PackedStringArray(),
			"said": EventSheetL10n.translate("Type the lines you think this event writes, then press Check."), "idea": idea}
	var lint_error: String = str(load("res://addons/eventsheet/ace/gdscript_lint.gd").structural_syntax_error(attempt))
	if not lint_error.is_empty():
		return {"verdict": VERDICT_UNREADABLE, "parts": total, "matched": 0, "notes": PackedStringArray([lint_error]),
			"said": EventSheetL10n.translate("That is not valid GDScript yet."), "idea": idea}
	var typed_parts: Dictionary = parts_of(attempt.split("\n"))
	var matched: int = 0
	var notes: PackedStringArray = PackedStringArray()
	matched += _compare("condition", wanted_parts["conditions"], typed_parts["conditions"], notes)
	matched += _compare("line", wanted_parts["body"], typed_parts["body"], notes)
	var same_joiner: bool = str(wanted_parts["joiner"]) == str(typed_parts["joiner"])
	if matched == total and notes.is_empty() and same_joiner:
		return {"verdict": VERDICT_SAME, "parts": total, "matched": total, "notes": notes, "said": "", "idea": idea,
			"conditions": shape["conditions"], "lines": shape["lines"]}
	# A different spelling of the same event: read it back and compare what the reading writes.
	var reading: Dictionary = read_back(sheet, str(answer["header"]), attempt)
	if bool(reading.get("ok", false)) and reading.get("sheet") != null:
		var written: PackedStringArray = compiled_lines(reading["sheet"])
		var spelled: PackedStringArray = PackedStringArray()
		for line: String in written:
			spelled.append(normal(line))
		var want: PackedStringArray = PackedStringArray()
		for line: String in wanted:
			want.append(normal(line))
		if spelled == want:
			return {"verdict": VERDICT_SAME, "parts": total, "matched": total, "notes": PackedStringArray(), "said": "", "idea": idea,
				"conditions": shape["conditions"], "lines": shape["lines"]}
	if str(wanted_parts["joiner"]) != str(typed_parts["joiner"]) and not (typed_parts["conditions"] as PackedStringArray).is_empty() \
			and (wanted_parts["conditions"] as PackedStringArray).size() > 1:
		notes.append(EventSheetL10n.translate("The event joins its checks with %s; you joined yours with %s.") % [
			str(wanted_parts["joiner"]), str(typed_parts["joiner"]) if not str(typed_parts["joiner"]).is_empty() else "nothing"])
	return {"verdict": VERDICT_ALMOST if matched > 0 else VERDICT_DIFFERENT, "parts": total, "matched": matched,
		"notes": notes, "said": "", "idea": idea, "near_miss": near_miss(wanted, attempt.split("\n"))}


## The idea that was missed when a typed line is the near neighbour of a wanted one (a held key against
## the frame it goes down): {search, pages: [{title, url}]}, or {} when no such pair is there. The window
## links these pages in place of the event's own idea page.
static func near_miss(wanted: PackedStringArray, typed: PackedStringArray) -> Dictionary:
	for miss: Dictionary in NEAR_MISSES:
		var wrote_has: bool = false
		var wanted_has: bool = false
		for line: String in typed:
			wrote_has = wrote_has or line.contains(str(miss["wrote"]) + "(")
		for line: String in wanted:
			wanted_has = wanted_has or line.contains(str(miss["wanted"]) + "(")
		if wrote_has and wanted_has:
			var pages: Array = []
			for page: Array in input_pages():
				pages.append({"title": str(page[0]), "url": str(ReadingDoors.idea_names().DOCS_ROOT) + str(page[1])})
			return {"search": "Godot " + str(miss["wanted"]), "pages": pages}
	return {}


## Pairs the event's parts of one kind with the typed ones in order, counts what is the same and
## says each difference. Returns the number the same.
static func _compare(kind: String, wanted: PackedStringArray, typed: PackedStringArray, notes: PackedStringArray) -> int:
	var matched: int = 0
	var used: Dictionary = {}
	for index: int in range(wanted.size()):
		var found: int = -1
		for other: int in range(typed.size()):
			if not used.has(other) and squash(typed[other]) == squash(wanted[index]):
				found = other
				break
		if found >= 0:
			used[found] = true
			matched += 1
			continue
		# Not there as written: pair it with the typed part that most resembles it, so the sentence can say how.
		var closest: int = -1
		var best: float = 0.0
		for other: int in range(typed.size()):
			if used.has(other):
				continue
			var score: float = wanted[index].similarity(typed[other])
			if score > best:
				best = score
				closest = other
		if closest >= 0 and best > 0.3:
			used[closest] = true
			notes.append(_difference(kind, index + 1, typed[closest], wanted[index]))
		else:
			notes.append(EventSheetL10n.translate("The event has %s %d: %s - there is nothing like it in yours.") % [kind_word(kind), index + 1, wanted[index]])
	for other: int in range(typed.size()):
		if not used.has(other):
			notes.append(EventSheetL10n.translate("You wrote %s that the event does not have: %s") % [EventSheetL10n.translate("a check") if kind == "condition" else EventSheetL10n.translate("a line"), typed[other]])
	return matched


static func kind_word(kind: String) -> String:
	return EventSheetL10n.translate("check") if kind == "condition" else EventSheetL10n.translate("line")


static func _difference(kind: String, number: int, wrote: String, wanted: String) -> String:
	for miss: Dictionary in NEAR_MISSES:
		if wrote.contains(str(miss["wrote"]) + "(") and wanted.contains(str(miss["wanted"]) + "("):
			var head: String = _plain_difference(kind, number, wrote, wanted)
			return head + " " + EventSheetL10n.translate(str(miss["say"])) % [str(miss["wrote"]), str(miss["wanted"])]
	return _plain_difference(kind, number, wrote, wanted)


static func _plain_difference(kind: String, number: int, wrote: String, wanted: String) -> String:
	return EventSheetL10n.translate("Your %s %d is %s; the event has %s.") % [kind_word(kind), number, wrote, wanted]


## What the event's own lines are, named for the idea: the statement its first line opens with.
## {id, phrase, search} for the words and the docs link; an `if` with two or more checks says how
## they are joined.
static func idea_of(lines: PackedStringArray) -> Dictionary:
	var names: Script = ReadingDoors.idea_names()
	var first: String = lines[0].strip_edges() if not lines.is_empty() else ""
	var id: String = "assignment"
	if first.begins_with("if "):
		id = "if_statement"
	elif first.begins_with("for "):
		id = "for_loop"
	elif first.begins_with("while "):
		id = "while_loop"
	elif first.begins_with("match "):
		id = "match_statement"
	elif first.begins_with("await ") or first.contains(" await "):
		id = "await"
	elif not first.contains("=") and first.contains("("):
		id = "function"
	var phrase: String = str(names.ENTRIES[id]["name"])
	if id == "if_statement":
		var parts: Dictionary = parts_of(lines)
		var joined: int = (parts["conditions"] as PackedStringArray).size()
		if joined >= int(names.JOINED_FROM):
			phrase = EventSheetL10n.translate("%s with %d conditions joined by %s") % [phrase, joined, str(parts["joiner"])]
	return {"id": id, "phrase": phrase, "search": str(names.ENTRIES[id]["search"])}


## The three hints, each one asked for: what the event is called (never the line), its first line, all of it.
static func hints(sheet: EventSheetResource, event: EventRow) -> PackedStringArray:
	var answer: Dictionary = event_code(sheet, event)
	if not bool(answer.get("ok", false)):
		return PackedStringArray()
	var idea: Dictionary = idea_of(answer.get("lines", PackedStringArray()))
	var lines: PackedStringArray = answer["lines"]
	var parts: Dictionary = parts_of(lines)
	var name_hint: String = EventSheetL10n.translate("The idea here is: %s, with %d lines under it.") % [
		str(idea.get("phrase", "if statement")), (parts["body"] as PackedStringArray).size()]
	return PackedStringArray([name_hint, lines[0], "\n".join(lines)])


## The event with this uid, wherever it sits (the sheet's list, a group, inside another event).
static func find_event(rows: Array, uid: String) -> EventRow:
	for entry: Variant in rows:
		if entry is EventRow:
			var event: EventRow = entry
			if event.event_uid == uid:
				return event
			var inner: EventRow = find_event(event.sub_events, uid)
			if inner != null:
				return inner
		elif entry is EventGroup:
			var group: EventGroup = entry
			var found: EventRow = find_event(group.events if not group.events.is_empty() else group.rows, uid)
			if found != null:
				return found
	return null


## Puts `made` where the event with `uid` stands in its list (the sheet's, a group's, or the
## sub-events of the event that holds it). True when found.
static func replace_event(rows: Array, uid: String, made: Array) -> bool:
	for index: int in range(rows.size()):
		var entry: Variant = rows[index]
		if entry is EventRow and (entry as EventRow).event_uid == uid:
			rows.remove_at(index)
			for offset: int in range(made.size()):
				rows.insert(index + offset, made[offset])
			return true
		if entry is EventRow and replace_event((entry as EventRow).sub_events, uid, made):
			return true
		if entry is EventGroup:
			var group: EventGroup = entry
			if replace_event(group.events if not group.events.is_empty() else group.rows, uid, made):
				return true
	return false


## The rows typed lines become, for the event they replace: the importer's rows when every one is an
## event of the same function, otherwise ONE event of the original's trigger holding the lines as a
## GDScript block, so nothing typed is lost.
static func rows_for_text(sheet: EventSheetResource, event: EventRow, text: String) -> Array:
	refused_outside = false
	var answer: Dictionary = event_code(sheet, event)
	if not bool(answer.get("ok", false)) or text.strip_edges().is_empty():
		return []
	var reading: Dictionary = read_back(sheet, str(answer["header"]), text)
	if _reads_cleanly(reading, event, sheet):
		return _only_inside(sheet, event, _as_event_of(reading.get("rows", []), event, sheet))
	return _only_inside(sheet, event, [_kept_in_place(sheet, event, text)])


## The same, with one more gate for an edit made in the panel: the rows must write the lines that
## were typed (spacing apart). A reading that would change what the lines mean is refused for a block
## holding them exactly as typed, so an edit can never change what the file does behind its writer's back.
static func rows_for_edit(sheet: EventSheetResource, event: EventRow, text: String) -> Array:
	refused_outside = false
	var answer: Dictionary = event_code(sheet, event)
	if not bool(answer.get("ok", false)) or text.strip_edges().is_empty():
		return []
	var reading: Dictionary = read_back(sheet, str(answer["header"]), text)
	if _reads_cleanly(reading, event, sheet) and reading.get("sheet") != null \
			and same_code(text.split("\n"), compiled_lines(reading["sheet"])):
		return _only_inside(sheet, event, _as_event_of(reading.get("rows", []), event, sheet))
	return _only_inside(sheet, event, [_kept_in_place(sheet, event, text)])


static func _kept_in_place(sheet: EventSheetResource, event: EventRow, text: String) -> EventRow:
	var kept: EventRow = _kept_as_block(event, text)
	_keep_place(kept, event, sheet)
	return kept


## `made` when putting it in place of `event` leaves every line outside the event's own as it was, else
## nothing. The one header change allowed is a parameter the typed lines now use losing its underscore.
static func _only_inside(sheet: EventSheetResource, event: EventRow, made: Array) -> Array:
	var compiler: GDScript = ReadingDoors.compiler()
	var compiled: Dictionary = compiler.echo(sheet, true)
	var own: Vector2i = EventSheetLineRowMapper.range_for_resource(compiled.get("source_map", []), event)
	var trial: EventSheetResource = sheet.duplicate(true)
	var copies: Array = made.map(func(row: Variant) -> Variant: return (row as Resource).duplicate(true))
	if own.x <= 0 or trial == null or not replace_event(trial.events, event.event_uid, copies):
		refused_outside = true
		return []
	var before: PackedStringArray = str(compiled.get("output", "")).split("\n")
	var after: PackedStringArray = str(compiler.echo(trial, true).get("output", "")).split("\n")
	var head: int = own.x - 1
	if before[head].begins_with("func "):
		head += 1
	var tail: int = before.size() - mini(own.y, before.size())
	var kept: bool = after.size() >= head + tail
	for line: int in range(head if kept else 0):
		if before[line] != after[line] and not (before[line].begins_with("func ") and _used_names(before[line]) == _used_names(after[line])):
			kept = false
	for offset: int in range(1, (tail if kept else 0) + 1):
		if before[before.size() - offset] != after[after.size() - offset]:
			kept = false
	refused_outside = not kept
	return made if kept else []


## A function header with its parameters' unused marks taken off.
static func _used_names(header: String) -> String:
	return header.replace("(_", "(").replace(", _", ", ")


## Whether two blocks of lines are the same code: the same lines, each with its spaces (outside
## quotes) set aside, empty lines ignored.
static func same_code(typed: PackedStringArray, written: PackedStringArray) -> bool:
	var left: PackedStringArray = PackedStringArray()
	var right: PackedStringArray = PackedStringArray()
	for line: String in typed:
		if not line.strip_edges().is_empty():
			left.append(squash(line))
	for line: String in written:
		if not line.strip_edges().is_empty():
			right.append(squash(line))
	return left == right


## Whether the reading made only events of the function the practised event sits in. An event inside
## another one is read the same way: as events of its top-level event's function.
static func _reads_cleanly(reading: Dictionary, event: EventRow, sheet: EventSheetResource) -> bool:
	if not bool(reading.get("ok", false)):
		return false
	var top: EventRow = _top_event_of(sheet.events, event) if sheet != null else event
	if top == null:
		top = event
	for row: Variant in reading.get("rows", []):
		if not (row is EventRow) or (row as EventRow).trigger_id != top.trigger_id \
				or (row as EventRow).trigger_provider_id != top.trigger_provider_id:
			return false
	return true


## The top-level event (the one that owns the function) that `event` is, or sits inside.
static func _top_event_of(rows: Array, event: EventRow) -> EventRow:
	for entry: Variant in rows:
		if entry is EventRow:
			if entry == event or find_event((entry as EventRow).sub_events, event.event_uid) != null:
				return entry
		elif entry is EventGroup:
			var group: EventGroup = entry
			var found: EventRow = _top_event_of(group.events if not group.events.is_empty() else group.rows, event)
			if found != null:
				return found
	return null


## The rows a reading made, given the practised event's own trigger (a sub-event has none, so the rows
## that replace it have none either).
static func _as_event_of(rows: Array, event: EventRow, sheet: EventSheetResource) -> Array:
	for index: int in range(rows.size()):
		if rows[index] is EventRow:
			_carry_trigger(rows[index] as EventRow, event, index == 0)
			if index == 0:
				_keep_place(rows[index] as EventRow, event, sheet)
	return rows


## A handler in the middle of an opened file is held in its place by its event's uid, so the first row
## made for such an event keeps that uid.
static func _keep_place(made: EventRow, event: EventRow, sheet: EventSheetResource) -> void:
	for row: Variant in sheet.events:
		if row is EventAnchorRow and (row as EventAnchorRow).event_uids.has(event.event_uid):
			made.event_uid = event.event_uid


## Everything that names `event`'s trigger, its handler and its wiring, put on `made`.
static func _carry_trigger(made: EventRow, event: EventRow, first: bool) -> void:
	made.trigger_provider_id = event.trigger_provider_id
	made.trigger_id = event.trigger_id
	made.trigger = event.trigger
	made.trigger_params = event.trigger_params.duplicate(true)
	made.trigger_args = event.trigger_args
	made.trigger_source_path = event.trigger_source_path
	made.connect_short = event.connect_short
	made.readable_handler_name = event.readable_handler_name
	var wiring: Array[String] = []
	wiring.assign(load(SCENE_WIRING_PATH).SOURCE_METAS + HANDLER_METAS)
	for meta: String in wiring:
		if event.has_meta(meta) and (first or meta != "__region_before"):
			made.set_meta(meta, event.get_meta(meta))
		elif made.has_meta(meta):
			made.remove_meta(meta)


static func _kept_as_block(event: EventRow, text: String) -> EventRow:
	var kept: EventRow = EventRow.new()
	_carry_trigger(kept, event, true)
	var raw: RawCodeRow = RawCodeRow.new()
	raw.code = text.strip_edges(false, true)
	kept.actions.append(raw)
	return kept

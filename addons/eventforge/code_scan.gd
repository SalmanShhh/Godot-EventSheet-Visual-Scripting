@tool
extends RefCounted

## Reads GDScript lines just far enough to tell code from what is inside a string or a comment.


## The line with what its strings hold and its comment blanked out, the same length as the line. `state`
## ({"quote": ""}) carries a triple-quoted string on to the next line.
static func mask(line: String, state: Dictionary) -> String:
	var out: String = ""
	var quote: String = state.get("quote", "")
	var index: int = 0
	while index < line.length():
		var letter: String = line[index]
		if not quote.is_empty():
			if letter == "\\":
				out += "  ".left(mini(2, line.length() - index))
				index += 2
			elif line.substr(index, quote.length()) == quote:
				out += quote
				index += quote.length()
				quote = ""
			else:
				out += " "
				index += 1
		elif letter == "#":
			out += " ".repeat(line.length() - index)
			break
		elif letter == "\"" or letter == "'":
			quote = letter.repeat(3) if line.substr(index, 3) == letter.repeat(3) else letter
			out += quote
			index += quote.length()
		else:
			out += letter
			index += 1
	# Only a triple-quoted string goes on over the end of a line.
	state["quote"] = quote if quote.length() == 3 or line.ends_with("\\") else ""
	return out


## The line after the statement that starts at `index`: its open brackets and triple-quoted strings are
## followed to their close, and blank and comment lines belong to it when an indented line comes after.
static func statement_end(lines: PackedStringArray, index: int) -> int:
	if lines[index].strip_edges().is_empty() or lines[index].begins_with("#"):
		return index + 1
	var state: Dictionary = {"quote": ""}
	var depth: int = 0
	var end: int = index
	while end < lines.size():
		var code: String = mask(lines[end], state)
		end += 1
		for letter: String in code:
			if letter in ["(", "[", "{"]:
				depth += 1
			elif letter in [")", "]", "}"]:
				depth -= 1
		if depth > 0 or not str(state["quote"]).is_empty() or code.strip_edges(false, true).ends_with("\\"):
			continue
		var next: int = end
		while next < lines.size() and (lines[next].strip_edges().is_empty() or lines[next].begins_with("#")):
			next += 1
		if next >= lines.size() or not (lines[next].begins_with("\t") or lines[next].begins_with(" ")):
			break
		end = next
	return end


## Writes `to` for every use of the bare name `from` in lines[first..last - 1], leaving strings, comments
## and members of other things alone. True when there was one.
static func rename(lines: PackedStringArray, first: int, last: int, from: String, to: String) -> bool:
	var word: RegEx = RegEx.create_from_string("(?<![A-Za-z0-9_.$%%])%s(?![A-Za-z0-9_])" % from)
	var state: Dictionary = {"quote": ""}
	var found: bool = false
	for index: int in range(first, last):
		var matches: Array[RegExMatch] = word.search_all(mask(lines[index], state))
		matches.reverse()
		for match_here: RegExMatch in matches:
			found = true
			lines[index] = lines[index].left(match_here.get_start()) + to + lines[index].substr(match_here.get_end())
	return found


## A frame function kept under its own head may name the time step its own way (`dt`, `_delta`). The lines
## written under it say `delta`, so they are given that name, or the head gives up its underscore. Returns
## the head; `lines` is changed in place. Left alone where the file declares a `delta` of its own.
static func use_own_delta(head: String, lines: PackedStringArray, first: int, file_lines: PackedStringArray) -> String:
	var parts: RegExMatch = RegEx.create_from_string("^func (_process|_physics_process)\\(\\s*([A-Za-z_][A-Za-z0-9_]*)").search(head)
	if parts == null or parts.get_string(2) == "delta":
		return head
	var own: String = parts.get_string(2)
	var declares: RegEx = RegEx.create_from_string("(^|\\s)(var|const|for) delta\\b")
	for line: String in lines.slice(first):
		if declares.search(line) != null:
			return head
	for line: String in file_lines:
		if not line.begins_with("\t") and declares.search(line) != null:
			return head
	var used: PackedStringArray = lines.slice(first)
	if not rename(used, 0, used.size(), "delta", "delta"):
		return head
	var named: String = own.trim_prefix("_")
	if named != "delta":
		rename(lines, first, lines.size(), "delta", named)
	return head.left(parts.get_start(2)) + named + head.substr(parts.get_end(2))

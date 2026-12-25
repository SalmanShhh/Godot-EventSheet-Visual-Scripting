@tool
extends RefCounted

## Deleting the last event of a signal handler takes the function with it. A line of the file's own code
## that still connects the signal to it would then name nothing, and Godot would not load the script.


## The handler names the signal events among `rows` (and inside their groups) are written under.
static func names_of(rows: Array) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for row: Variant in rows:
		if row is EventGroup:
			names.append_array(names_of((row as EventGroup).child_rows()))
		elif row is EventRow and not (row as EventRow).has_meta(EventSheetCompiler.LAMBDA_CONNECT_META):
			var signature: Dictionary = EventSheetTriggerResolver.resolve_trigger(row)
			if str(signature.get("signal_name", "")).is_empty():
				continue
			var head: String = str((row as EventRow).get_meta("__source_trigger_header", ""))
			var name: String = str(signature.get("function_name", "")) if head.is_empty() \
					else head.get_slice("(", 0).trim_prefix("func ").strip_edges()
			if not name.is_empty() and not names.has(name):
				names.append(name)
	return names


## Takes the exact connect lines of the handlers in `names` that nothing writes any more out of the
## sheet's code, and says what it did or what is left to change. "" when there is nothing to say.
static func drop(sheet: EventSheetResource, names: PackedStringArray) -> String:
	if sheet.external_source_path.is_empty() or names.is_empty():
		return ""
	var written: PackedStringArray = names_of(sheet.events)
	var blocks: Array[RawCodeRow] = []
	_code_rows(sheet.events, blocks)
	var notes: PackedStringArray = PackedStringArray()
	for name: String in names:
		if written.has(name) or _declared(sheet, blocks, name):
			continue
		var connects: RegEx = RegEx.create_from_string(
			"^\\s*(get_node\\(\"[^\"]*\"\\)|\\$\"[^\"]*\"|[^\\s=#(])[^\\s=#]*\\.connect\\(\\s*%s\\s*\\)\\s*(#.*)?$" % name)
		var mention: RegEx = RegEx.create_from_string("(?<![A-Za-z0-9_])%s(?![A-Za-z0-9_])" % name)
		var taken: bool = false
		var left: bool = false
		for block: RawCodeRow in blocks:
			var lines: PackedStringArray = block.code.split("\n")
			for index: int in range(lines.size() - 1, -1, -1):
				if connects.search(lines[index]) != null:
					_take_line(lines, index)
					taken = true
				elif mention.search(lines[index].get_slice("#", 0)) != null:
					left = true
			block.code = "\n".join(lines)
		if left:
			notes.append(EventSheetL10n.translate("%s is still named in your code, so change that line before saving.") % name)
		elif taken:
			notes.append(EventSheetL10n.translate("Also took out the line that connected %s.") % name)
	return " ".join(notes)


## Removes one line, or leaves `pass` where it was the only thing its block held.
static func _take_line(lines: PackedStringArray, index: int) -> void:
	var indent: String = lines[index].left(lines[index].length() - lines[index].strip_edges(true, false).length())
	var above: int = index - 1
	while above >= 0 and _is_blank(lines[above]):
		above -= 1
	var below: int = index + 1
	while below < lines.size() and _is_blank(lines[below]):
		below += 1
	var opens: bool = above >= 0 and lines[above].get_slice("#", 0).strip_edges().ends_with(":")
	if opens and (below >= lines.size() or not lines[below].begins_with(indent)):
		lines[index] = indent + "pass"
	else:
		lines.remove_at(index)


static func _is_blank(line: String) -> bool:
	return line.strip_edges().is_empty() or line.strip_edges().begins_with("#")


static func _declared(sheet: EventSheetResource, blocks: Array[RawCodeRow], name: String) -> bool:
	for entry: Variant in sheet.functions:
		if entry is EventFunction and (entry as EventFunction).function_name == name:
			return true
	return blocks.any(func(block: RawCodeRow) -> bool:
		return ("\n" + block.code).contains("\nfunc %s(" % name))


static func _code_rows(rows: Array, into: Array[RawCodeRow]) -> void:
	for row: Variant in rows:
		if row is RawCodeRow:
			into.append(row)
		elif row is EventGroup:
			_code_rows((row as EventGroup).child_rows(), into)
		elif row is EventRow:
			_code_rows((row as EventRow).actions, into)
			_code_rows((row as EventRow).sub_events, into)

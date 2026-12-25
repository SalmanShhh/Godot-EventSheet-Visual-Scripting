# Godot EventSheets - the lines of another script that a rename in this one reaches. A use on a
# variable typed as this class is certain; any other line that says the name in code is offered and
# left unticked. Text inside quotes is never a use. Loaded by path by the rename window.
@tool
extends RefCounted


## The lines of `source` that say `old_name` in code, as [{line, text, certain}]. `class_word` is the
## class the renamed name belongs to ("" when it has none, so nothing is certain).
static func uses(source: String, old_name: String, class_word: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var word: RegEx = RegEx.create_from_string("\\b%s\\b" % old_name)
	var sure: RegEx = null
	if not class_word.is_empty():
		var holders: PackedStringArray = PackedStringArray([class_word])
		var typed: RegEx = RegEx.create_from_string("\\b(\\w+)\\s*:\\s*%s\\b" % class_word)
		for declared: RegExMatch in typed.search_all(source):
			if not holders.has(declared.get_string(1)):
				holders.append(declared.get_string(1))
		var pattern: String = "(?:\\b(?:%s)|\\bas\\s+%s\\s*\\))\\s*\\.\\s*%s\\b" % ["|".join(holders), class_word, old_name]
		# A script that extends the class says the name bare, and it is this one unless it declares its own.
		if RegEx.create_from_string("(?m)^(?:class_name\\s+\\w+\\s+)?extends\\s+%s\\b" % class_word).search(source) != null \
				and RegEx.create_from_string("(?m)\\b(?:var|func|const|signal)\\s+%s\\b" % old_name).search(source) == null:
			pattern += "|(?<![\\w.])%s\\b|\\bself\\.%s\\b" % [old_name, old_name]
		sure = RegEx.create_from_string(pattern)
	var lines: PackedStringArray = source.split("\n")
	for index: int in range(lines.size()):
		var line: String = lines[index]
		if line.strip_edges().begins_with("#") or word.search(line) == null \
				or EventSheetRefactor.rename_in_code(line, old_name, old_name + "_") == line:
			continue
		found.append({"line": index, "text": line.strip_edges(), "certain": sure != null and sure.search(line) != null})
	return found


## `source` with `old_name` rewritten on the lines numbered in `lines`, everything else untouched.
static func rewritten(source: String, old_name: String, new_name: String, lines: Array) -> String:
	var split: PackedStringArray = source.split("\n")
	for index: Variant in lines:
		if int(index) >= 0 and int(index) < split.size():
			split[int(index)] = EventSheetRefactor.rename_in_code(split[int(index)], old_name, new_name)
	return "\n".join(split)

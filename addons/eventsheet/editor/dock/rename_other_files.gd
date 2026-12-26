# Godot EventSheets - the lines of another script that a rename in this one reaches. A use on a
# variable typed as this class is certain; any other line that says the name in code is offered and
# left unticked. A text, a node path and a key are never a use. Loaded by path by the rename window.
@tool
extends RefCounted


## The lines of `source` that say `old_name` in code, as [{line, text, certain}]. `class_word` is the
## class the renamed name belongs to ("" when it has none, so nothing is certain).
static func uses(source: String, old_name: String, class_word: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var lines: PackedStringArray = source.split("\n")
	var said: Dictionary = _reader(source, old_name, old_name + "_", class_word).uses(source, true)
	var certain: Dictionary = _lines_of(source, said["mine"])
	var offered: Dictionary = _lines_of(source, said["left"])
	for index: int in range(lines.size()):
		if certain.has(index) or offered.has(index):
			found.append({"line": index, "text": lines[index].strip_edges(), "certain": certain.has(index)})
	return found


## Where `rewritten` writes the new name for the lines numbered in `lines`, in order.
static func places_of(source: String, old_name: String, lines: Array, class_word: String = "") -> PackedInt32Array:
	var said: Dictionary = _reader(source, old_name, old_name + "_", class_word).uses(source, true)
	var certain: Dictionary = _lines_of(source, said["mine"])
	var offered: Dictionary = _lines_of(source, said["left"])
	var places: PackedInt32Array = PackedInt32Array()
	for index: Variant in lines:
		places.append_array(PackedInt32Array(certain.get(int(index), offered.get(int(index), []))))
	places.sort()
	return places


## `source` with `old_name` rewritten on the lines numbered in `lines`, everything else untouched. A line
## that uses it for certain changes there only; one that was offered and ticked changes every use it has.
static func rewritten(source: String, old_name: String, new_name: String, lines: Array, class_word: String = "") -> String:
	var places: PackedInt32Array = places_of(source, old_name, lines, class_word)
	var out: String = source
	for at: int in range(places.size() - 1, -1, -1):
		out = out.substr(0, places[at]) + new_name + out.substr(int(places[at]) + old_name.length())
	return out


## A script that extends the class says the name bare, and it is this one unless it declares its own.
static func _reader(source: String, old_name: String, new_name: String, class_word: String) -> RefCounted:
	var names: GDScript = EventSheetRefactor.code_names()
	var reader: RefCounted = names.of(names.MEMBER, old_name, new_name, class_word)
	reader.in_notes = false
	reader.read_script(source)
	reader.own = not class_word.is_empty() and not reader.declares_it() \
		and RegEx.create_from_string("(*UCP)(?m)^(?:class_name\\s+\\w+\\s+)?extends\\s+%s\\b" % class_word).search(source) != null
	return reader


## The offsets by the line each stands on.
static func _lines_of(source: String, offsets: PackedInt32Array) -> Dictionary:
	var by_line: Dictionary = {}
	var line: int = 0
	var from: int = 0
	for at: int in offsets:
		line += source.count("\n", from, at) if at > from else 0
		from = at
		if not by_line.has(line):
			by_line[line] = []
		(by_line[line] as Array).append(at)
	return by_line

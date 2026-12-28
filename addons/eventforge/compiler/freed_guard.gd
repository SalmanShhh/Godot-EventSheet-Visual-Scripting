# EventForge - the check a waiting For Each makes for objects freed during the wait.
#
# The check is `if typeof(item) == TYPE_OBJECT and not is_instance_valid(item)`: Godot takes it whatever
# the list holds. Sheets used to write `item is Object`, which Godot refuses, and the whole script with
# it, when it knows the item is a plain value, and which stops the event on a freed item in a debug run.
# A file read from disk keeps the spelling it has, or its lack of one, until the loop's list is changed.
#
# Over a member the script itself declares to hold plain values the check has nothing to find, so it is
# left out. That is a nicety: any list this file does not recognise gets the check, which does no harm.
# No class_name and no state: the compiler and the lift load this by path.
@tool
extends RefCounted

## Stands between a check the compiler has written and the list its loop walks, until settle() judges it.
## Words of its own, because a script may hold a control character in a text.
const MARK := "\u0001freed check over\u0001"
## On a loop read from a file: [the spelling the file has, "" for no check, the list it was read with].
const META := "eventforge_freed_guard"
const SPELLING := "if typeof(%s) == TYPE_OBJECT and not is_instance_valid(%s):"
const OLD_SPELLING := "if %s is Object and not is_instance_valid(%s):"


## Writes the check first in the body of a For Each over `iterator`, spelled as the file it was read from.
static func add(lines: PackedStringArray, pick: PickFilter, indent: String, iterator: String) -> void:
	var kept: Array = pick.get_meta(META, [])
	if kept.size() == 2 and str(kept[1]) == pick.collection_value:
		if not str(kept[0]).is_empty():
			lines.append(indent + str(kept[0]) % [iterator, iterator] + " continue")
		return
	lines.append(indent + SPELLING % [iterator, iterator] + " continue" + MARK + pick.collection_value.strip_edges())


## The same for a loop that takes its items out of an untyped copy, a slice each frame.
static func add_to_slice(lines: PackedStringArray, indent: String, iterator: String) -> void:
	lines.append(indent + SPELLING % [iterator, iterator])
	lines.append(indent + "\tcontinue")


## Judges every marked check once the whole script is written: unmarked where it stays, removed where the
## list is plain, the source map moving up with the text.
static func settle(lines: PackedStringArray, source_map: Array = []) -> void:
	for at: int in range(lines.size() - 1, -1, -1):
		var mark: int = lines[at].find(MARK)
		if mark < 0:
			continue
		var list: String = lines[at].substr(mark + MARK.length())
		lines[at] = lines[at].substr(0, mark)
		if not is_plain(list, lines):
			continue
		lines.remove_at(at)
		for entry: Variant in source_map:
			for key: String in ["start", "end"]:
				if entry is Dictionary and int((entry as Dictionary).get(key, 0)) > at + 1:
					(entry as Dictionary)[key] = int((entry as Dictionary)[key]) - 1


## The spelling of the check that `line`, the first of a loop's body, makes over `iterator`; "" for none.
static func spelling_of(line: String, indent: String, iterator: String) -> String:
	for spelling: String in [SPELLING, OLD_SPELLING]:
		if line == indent + spelling % [iterator, iterator] + " continue":
			return spelling
	return ""


## Has a waiting loop read from a file write the check as the file does, "" being a file with none.
static func keep(pick: PickFilter, spelling: String) -> void:
	pick.set_meta(META, [spelling, pick.collection_value])


## Whether every item of `list` is sure to be a plain value: a count, or a member this script types so and
## declares under that name once, so no parameter or local can stand in its place.
static func is_plain(list: String, lines: PackedStringArray) -> bool:
	if list.is_valid_int() or RegEx.create_from_string("^range\\([^()]*\\)$").search(list) != null:
		return true
	if not list.is_valid_ascii_identifier():
		return false
	var declared: RegEx = RegEx.create_from_string(
		"\\b(?:var|const|for)\\s+%s\\b|\\bfunc\\b.*[(,]\\s*%s\\s*[:=,)]|^\\s+%s\\s*(?::(?!=).*)?,?$".replace("%s", list))
	var member: RegEx = RegEx.create_from_string("^(?:@.*\\s)?(?:static\\s+)?(?:var|const)\\s+%s\\s*:\\s*(\\w+(?:\\[[^\\]]*\\])?)" % list)
	var type: String = ""
	var times: int = 0
	for line: String in lines:
		if declared.search(line) != null:
			times += 1
			var found: RegExMatch = member.search(line)
			type = found.get_string(1) if found != null else ""
	return times == 1 and _holds_plain(type, lines)


static func _holds_plain(type: String, lines: PackedStringArray) -> bool:
	if type in ["String", "int"] or (type.begins_with("Packed") and type.ends_with("Array")):
		return true
	if not (type.begins_with("Array[") or type.begins_with("Dictionary[")):
		return false
	# A Dictionary hands out its keys.
	var item: String = type.get_slice("[", 1).trim_suffix("]").get_slice(",", 0).strip_edges()
	for id: int in range(1, TYPE_MAX):
		if id != TYPE_OBJECT and type_string(id) == item:
			return true
	for line: String in lines:
		if line.begins_with("enum %s " % item) or line.begins_with("enum %s{" % item):
			return true
	return false

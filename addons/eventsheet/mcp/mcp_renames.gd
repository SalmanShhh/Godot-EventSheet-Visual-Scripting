# Godot EventSheets - MCP server: what a rename would reach, read before anything is renamed.
#
# A rename can be wrong where Godot still loads the result: a new name that a function already uses for
# something of its own makes `health -= amount` into `amount -= amount`. And a name that is used but not
# renamed must be said to be used, with its rows, or an assistant believes there is nothing left to do.
# The sheet is read as the script it writes, by the reader the rename itself uses.
@tool
extends RefCounted

const ROW_EDITS := preload("res://addons/eventsheet/mcp/mcp_row_edits.gd")
const CLASH := preload("res://addons/eventsheet/editor/rename_clash.gd")
## How many places an answer names before it only counts them.
const NAMED_PLACES := 6


## {"refused": why `old_name` may not become `new_name` here, or "", "left_note": what the uses are that a
## rename leaves as they are, or "", "none": what to say when the rename found nothing to change}.
static func look_ahead(sheet: EventSheetResource, old_name: String, new_name: String) -> Dictionary:
	if not old_name.is_valid_unicode_identifier():
		return {"refused": "\"%s\" is not the name of a variable or function." % old_name}
	var refused: String = EventSheetRefactor.validate_new_name(sheet, old_name, new_name)
	if not refused.is_empty():
		return {"refused": refused}
	var names: GDScript = EventSheetRefactor.code_names()
	var reader: RefCounted = names.of(names.MEMBER, old_name, new_name, sheet.custom_class_name.strip_edges())
	reader.in_notes = false
	reader.look(sheet)
	var script: String = str(reader.echo.get("output", ""))
	var found: Dictionary = reader.uses(script, true)
	var elsewhere: String = _places(sheet, reader, script, Array(found["left"]) + Array(found["left_texts"]))
	var none: String = _not_a_member(sheet, reader, script, elsewhere)
	# A sheet that writes no script has nothing to be read in: the rename itself then says whether it found any.
	if (found["mine"] as PackedInt32Array).is_empty() and bool(reader.echo.get("success", false)):
		return {"refused": none}
	var taken: PackedStringArray = PackedStringArray()
	for place: String in CLASH.taken(reader, script, new_name):
		if place.begins_with(CLASH.BODY):
			return {"refused": "%s is already declared in %s, where %s is used. Choose another name. Nothing was changed."
				% [new_name, "this script" if place == CLASH.BODY else "the class %s" % place.substr(1), old_name]}
		taken.append("the set or get of %s" % place.substr(1) if place.begins_with(CLASH.ACCESSOR) else place)
	if not taken.is_empty():
		refused = "%s is already a parameter or a variable of its own in %s, where %s is used: after this rename those lines would mean that one instead. Choose another name. Nothing was changed." \
			% [new_name, ", ".join(taken), old_name]
	return {"refused": refused, "none": none, "left_note": "" if elsewhere.is_empty() else
		"Left as written, because they are on another object or in quotes: %s. If one of them means the name you changed, change it with edit_row." % elsewhere}


static func _not_a_member(sheet: EventSheetResource, reader: RefCounted, script: String, elsewhere: String) -> String:
	if not elsewhere.is_empty():
		return "%s is used here only on another object or in quotes: %s. rename leaves those as they are; change them with edit_row. Nothing was changed." % [reader.old_name, elsewhere]
	var named: String = _places(sheet, reader, script, reader.named_at(script))
	if not named.is_empty():
		return "%s is named here, but it is not a variable or function of this sheet, which is what rename changes: %s. A trigger's own function, a parameter, and a name inside a class written in the file are not. Nothing was changed." % [reader.old_name, named]
	return "%s is not named anywhere on this sheet." % reader.old_name


## The uses at `offsets` of the script, each as it is written with the row it is in: "player.speed (row 6)".
static func _places(sheet: EventSheetResource, reader: RefCounted, script: String, offsets: Array) -> String:
	offsets.sort()
	var addresses: Dictionary = ROW_EDITS.places(sheet)
	var said: PackedStringArray = PackedStringArray()
	for at: int in offsets:
		var number: int = script.substr(0, at).count("\n") + 1
		var place: String = reader.said_at(script, at)
		for entry: Dictionary in EventSheetLineRowMapper.entries_for_line(reader.echo.get("source_map", []), number):
			var row: Object = instance_from_id(int(str(entry.get("uid", "0"))))
			if addresses.has(row):
				place += " (row %s)" % addresses[row]
				break
		if not said.has(place):
			said.append(place)
	if said.size() > NAMED_PLACES:
		return "%s and %d more" % [", ".join(said.slice(0, NAMED_PLACES)), said.size() - NAMED_PLACES]
	return ", ".join(said)

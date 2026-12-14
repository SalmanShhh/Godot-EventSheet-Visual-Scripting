# Godot EventSheets - the Doctor's Old tables section.
#
# One note, and one door: how many of this project's own loot and random tables still hold their rows the older way
# (in `entries`, a list of Dictionaries), the files named, and a fix that moves every one of them to its typed list in
# place - same path, same uid, so every scene and script pointing at the file keeps working - as ONE undo step that
# writes the old bytes back. It reads the conversion in `table_conversion.gd`, which a table of any other pack joins
# by one row.
#
# A NOTE AND NOT A WARNING. An old table rolls exactly as it always did; nothing is wrong with it. The first edit of
# one in the Inspector moves it anyway, so this is only the way to do the rest at once. The words say the one thing
# that can bite: take the plugin out of a project and an old table's rows are still kept and still rolled, but its
# list shows as empty in the Inspector until the table has been moved. A table the move could not keep whole (a row
# with a key the entry has no field for) is named and left exactly as it is.
#
# A sheet that reads `table.entries` itself is named too, when the table it reads has been moved: its rows are in the
# typed list now, and the new spelling is offered where it can be proven safe (a line that is exactly
# `for <name> in <table>.entries:`).
#
# Read from each file's first line, then loaded only when it names a table class. Nothing is written until the fix is
# chosen. It rides the same extension seam a pack's check does.
@tool
class_name EventSheetTableFilesDoctor
extends EventSheetDoctorSection

const CHECK_ID := "old-tables"
const CONVERSION_PATH: String = "res://addons/eventforge/table_conversion.gd"


static func ensure_registered() -> void:
	EventSheetProjectDoctor.register_check(CHECK_ID, Callable(EventSheetTableFilesDoctor, "check"))


static func check(_sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	var own: PackedStringArray = own_paths(EventSheetProjectDoctor._list_files_with_extension("tres"))
	var conversion: GDScript = load(CONVERSION_PATH)
	var named: PackedStringArray = PackedStringArray()
	for path: String in own:
		if (conversion.TABLES as Dictionary).has(conversion.class_of_file(path)):
			named.append(path)
	var old_files: PackedStringArray = conversion.old_files_among(named)
	var kept_back: Dictionary = conversion.kept_back_among(old_files)
	var movable: PackedStringArray = PackedStringArray()
	for path: String in old_files:
		if not kept_back.has(path):
			movable.append(path)
	findings.append_array(report(movable, kept_back))
	findings.append_array(older_list_readers(named, own_paths(EventSheetProjectDoctor._list_files_with_extension("gd"))))


## A note for each of the reader's own scripts that loads a table which has been moved to its typed list and then
## reads `.entries` of it: that list is empty now, so the loop runs over nothing. The lines are named, and the new
## spelling is said in words; it is not offered as a fix, because the loop's body reads each row as a Dictionary
## (`row["item"]`) and a typed row is read as `drop.item`, which no single-line rewrite can prove safe.
static func older_list_readers(table_paths: PackedStringArray, script_paths: PackedStringArray) -> Array[Dictionary]:
	var findings: Array[Dictionary] = []
	var conversion: GDScript = load(CONVERSION_PATH)
	var moved: Dictionary = {}
	for path: String in table_paths:
		var file: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE)
		var spec: Dictionary = conversion.spec_of(file)
		if file == null or spec.is_empty() or conversion.is_old_table(file):
			continue
		var typed: Variant = file.get(str(spec["typed"]))
		if typed is Array and not (typed as Array).is_empty():
			moved[path] = str(spec["typed"])
	if moved.is_empty():
		return findings
	for script_path: String in script_paths:
		var text: String = EventSheetProjectDoctor.source_of(script_path)
		if not text.contains(".entries"):
			continue
		var names: PackedStringArray = PackedStringArray()
		var new_list: String = ""
		for table_path: Variant in moved.keys():
			var held: RegEx = RegEx.create_from_string("(?:var|const)\\s+([A-Za-z_][A-Za-z0-9_]*)[^=\n]*=\\s*(?:pre)?load\\(\"%s\"\\)" % str(table_path).replace(".", "\\."))
			for found: RegExMatch in held.search_all(text):
				names.append(found.get_string(1))
				new_list = str(moved[table_path])
		if names.is_empty():
			continue
		var hits: Dictionary = readers_of_older_list({script_path: text}, names)
		if hits.has(script_path):
			var lines: PackedStringArray = PackedStringArray()
			for number: Variant in hits[script_path]:
				lines.append(str(number))
			findings.append(_finding("info", CHECK_ID, script_path,
				EventSheetL10n.translate("%s reads .entries of a table that has been turned over (line %s). Its rows are in .%s now, one entry each, so read a row as drop.item rather than row[\"item\"].") % [
					script_path.get_file(), ", ".join(lines), new_list], ""))
	return findings


## The section as findings, pure over what it is handed: one note naming the files that can move with a fix, and one
## note naming the files that cannot be moved whole and why.
static func report(movable: PackedStringArray, kept_back: Dictionary) -> Array[Dictionary]:
	var findings: Array[Dictionary] = []
	if not movable.is_empty():
		var finding: Dictionary = _finding("info", CHECK_ID, movable[0], message_for(movable), "")
		finding["fix"] = Callable(EventSheetTableFilesDoctor, "convert_all").bind(movable)
		finding["fix_label"] = fix_label_for(movable.size())
		findings.append(finding)
	if not kept_back.is_empty():
		var paths: Array = kept_back.keys()
		paths.sort()
		var lines: PackedStringArray = PackedStringArray()
		for path: String in paths:
			lines.append("%s: %s" % [path.get_file(), str(kept_back[path])])
		findings.append(_finding("info", CHECK_ID, str(paths[0]),
			EventSheetL10n.translate("These tables hold rows that cannot be moved to the new list without losing something, so they are left exactly as they are: %s") % "; ".join(lines), ""))
	return findings


static func message_for(files: PackedStringArray) -> String:
	var names: PackedStringArray = PackedStringArray()
	for path: String in files:
		names.append(path.get_file())
	var shown: String = ", ".join(names.slice(0, 5)) + (" ..." if names.size() > 5 else "")
	return EventSheetL10n.translate("%d tables still hold their rows the older way and roll as they always did: %s. Moving them keeps each path and every row. Do it before taking the plugin out of a project: without it an old table's rows are kept and rolled but not shown in the Inspector.") % [files.size(), shown]


static func fix_label_for(count: int) -> String:
	return EventSheetL10n.translate("Turn it over") if count == 1 else EventSheetL10n.translate("Turn all %d over") % count


## The fix: every file moves in one undo step. The finding the panel hands back is ignored.
static func convert_all(_finding_arg: Dictionary, files: PackedStringArray) -> int:
	return load(CONVERSION_PATH).convert_files(files, EventSheetL10n.translate("Turn old tables over"))


## The scripts that read `.entries` of a table that has been moved, as {path: [line numbers]}: a line naming
## `<word>.entries` where the project holds a table of a known class with no older rows. `sources` is {path: text}.
static func readers_of_older_list(sources: Dictionary, moved_names: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	var pattern: RegEx = RegEx.create_from_string("\\b([A-Za-z_][A-Za-z0-9_]*)\\.entries\\b")
	for path: Variant in sources.keys():
		var hits: Array = []
		var lines: PackedStringArray = str(sources[path]).split("\n")
		for index: int in lines.size():
			for found: RegExMatch in pattern.search_all(lines[index]):
				if moved_names.has(found.get_string(1)):
					hits.append(index + 1)
					break
		if not hits.is_empty():
			out[path] = hits
	return out


## The line with its loop written the new way, or "" when it is not exactly `for <name> in <table>.entries:`.
static func new_spelling(line: String, new_list: String) -> String:
	var pattern: RegEx = RegEx.create_from_string("^(\\s*for\\s+[A-Za-z_][A-Za-z0-9_]*(?:\\s*:\\s*[A-Za-z_][A-Za-z0-9_]*)?\\s+in\\s+[A-Za-z_][A-Za-z0-9_]*)\\.entries(\\s*:\\s*)$")
	var found: RegExMatch = pattern.search(line)
	return "" if found == null else found.get_string(1) + "." + new_list + found.get_string(2)

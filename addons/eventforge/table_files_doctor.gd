# Godot EventSheets - the Doctor's Old tables section.
#
# One note, and one door: how many of this project's own tables (loot, random, price, stat sheet, ability set, skin
# catalog, quest, skill tree, encounter, storybook, guard plan, drawing prefab) still hold their rows the older way (in `entries`, `bases`, `skills` ... a list
# of Dictionaries), the files named, and a fix that moves every one of them to its typed list in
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
	findings.append_array(report_leftovers(named))
	findings.append_array(older_list_readers(named, own_paths(EventSheetProjectDoctor._list_files_with_extension("gd"))))
	var scenes: Dictionary = {}
	for scene_path: String in own_paths(EventSheetProjectDoctor._list_files_with_extension("tscn")):
		scenes[scene_path] = EventSheetProjectDoctor.source_of(scene_path)
	findings.append_array(report_scene_tables(scene_tables(scenes, table_script_paths())))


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
		if file == null or conversion.spec_of(file).is_empty():
			continue
		for list: Variant in conversion.lists_of(file):
			var typed: Variant = file.get(str((list as Dictionary)["typed"]))
			if typed is Array and not (typed as Array).is_empty() and not conversion.list_is_old(file, list as Dictionary):
				if not moved.has(path):
					moved[path] = []
				(moved[path] as Array).append(list)
	if moved.is_empty():
		return findings
	for script_path: String in script_paths:
		var text: String = EventSheetProjectDoctor.source_of(script_path)
		var held: Dictionary = {}
		for table_path: Variant in moved.keys():
			var loaded: RegEx = RegEx.create_from_string("(?:var|const)\\s+([A-Za-z_][A-Za-z0-9_]*)[^=\n]*=\\s*(?:pre)?load\\(\"%s\"\\)" % str(table_path).replace(".", "\\."))
			for found: RegExMatch in loaded.search_all(text):
				for list: Variant in (moved[table_path] as Array):
					var older: String = str((list as Dictionary)["older"])
					if not text.contains("." + older):
						continue
					if not held.has(older):
						held[older] = {"names": PackedStringArray(), "typed": str((list as Dictionary)["typed"])}
					(held[older]["names"] as PackedStringArray).append(found.get_string(1))
		for older: Variant in held.keys():
			var hits: Dictionary = readers_of_older_list({script_path: text}, held[older]["names"], str(older))
			if not hits.has(script_path):
				continue
			var lines: PackedStringArray = PackedStringArray()
			for number: Variant in hits[script_path]:
				lines.append(str(number))
			findings.append(_finding("info", CHECK_ID, script_path,
				EventSheetL10n.translate("%s reads .%s of a table that has been turned over (line %s). Its rows are in .%s now, one entry each, so read a row as an entry's own field (drop.item) rather than row[\"item\"].") % [
					script_path.get_file(), str(older), ", ".join(lines), str(held[older]["typed"])], ""))
	return findings


## {table class: the path of its script} for every table class the conversion knows that this project has.
static func table_script_paths() -> Dictionary:
	var found: Dictionary = {}
	var conversion: GDScript = load(CONVERSION_PATH)
	for info: Dictionary in ProjectSettings.get_global_class_list():
		if (conversion.TABLES as Dictionary).has(str(info.get("class", ""))):
			found[str(info["class"])] = str(info.get("path", ""))
	return found


## The tables held INSIDE scenes that still keep their rows the older way, as {scene path: [table class, ...]}.
## `scenes` is {path: text} and `scripts` is {table class: script path}. A table in a scene is a sub-resource whose
## script is a table class and whose older list has rows (`entries = [` with something in it) while its typed list is
## absent or empty. It cannot be moved from here (the scene is not loaded), and does not need to be: it moves on its
## first edit in the Inspector, and until then it rolls as it always did.
static func scene_tables(scenes: Dictionary, scripts: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var conversion: GDScript = load(CONVERSION_PATH)
	for path: Variant in scenes.keys():
		var text: String = str(scenes[path])
		var ids: Dictionary = {}
		for label: Variant in scripts.keys():
			var held: RegEx = RegEx.create_from_string("\\[ext_resource[^\\]]*path=\"%s\"[^\\]]*\\bid=\"([^\"]+)\"|\\[ext_resource[^\\]]*\\bid=\"([^\"]+)\"[^\\]]*path=\"%s\"" % [str(scripts[label]).replace(".", "\\."), str(scripts[label]).replace(".", "\\.")])
			for found: RegExMatch in held.search_all(text):
				ids[found.get_string(1) if not found.get_string(1).is_empty() else found.get_string(2)] = str(label)
		if ids.is_empty():
			continue
		var named: Array = []
		for block: String in text.split("\n[").slice(1):
			if not block.begins_with("sub_resource"):
				continue
			var lines: PackedStringArray = block.split("\n")
			var label_here: String = ""
			for line: String in lines:
				if line.begins_with("script = ExtResource(\""):
					label_here = str(ids.get(line.substr(22).get_slice("\"", 0), ""))
			if label_here.is_empty():
				continue
			var has_older: bool = false
			for list: Variant in ((conversion.TABLES as Dictionary)[label_here]["lists"] as Array):
				var older_name: String = str((list as Dictionary)["older"])
				var typed_name: String = str((list as Dictionary)["typed"])
				var older_held: bool = false
				var typed_held: bool = false
				for line: String in lines:
					if line.begins_with(older_name + " = ") and not line.begins_with(older_name + " = []"):
						older_held = true
					if line.begins_with(typed_name + " = ") and not line.contains("([])"):
						typed_held = true
				if older_held and not typed_held:
					has_older = true
			if has_older and not named.has(label_here):
				named.append(label_here)
		if not named.is_empty():
			out[str(path)] = named
	return out


## One note for each scene holding an older table: it is named, and told it moves on its first edit.
static func report_scene_tables(held: Dictionary) -> Array[Dictionary]:
	var findings: Array[Dictionary] = []
	var paths: Array = held.keys()
	paths.sort()
	for path: Variant in paths:
		findings.append(_finding("info", CHECK_ID, str(path),
			EventSheetL10n.translate("%s holds a table inside it (%s) that still keeps its rows the older way. It rolls as it always did, and moves to the new list on its first change in the Inspector.") % [
				str(path).get_file(), ", ".join(PackedStringArray(held[path]))], ""))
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
			EventSheetL10n.translate("These files hold rows that cannot be moved to the new list without losing something, so they are left exactly as they are: %s") % "; ".join(lines), ""))
	return findings


## One note for each storybook or plan that still holds rows which cannot sit inside a storylet or a task: a row whose
## name matches nothing, a row adding to a storylet another book defines, a compound task with no ways. The rows stay
## where they are and keep working; the note names each, in words.
static func report_leftovers(paths: PackedStringArray) -> Array[Dictionary]:
	var findings: Array[Dictionary] = []
	var conversion: GDScript = load(CONVERSION_PATH)
	for path: String in paths:
		var file: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE)
		if file == null or not conversion.is_nested(file):
			continue
		var notes: PackedStringArray = load(conversion.NESTED_PATH).leftovers(file)
		if notes.is_empty():
			continue
		findings.append(_finding("info", CHECK_ID, path,
			EventSheetL10n.translate("%s keeps %d rows that cannot sit inside a part. They work as they always did: %s") % [path.get_file(), notes.size(), " ".join(notes)], ""))
	return findings


static func message_for(files: PackedStringArray) -> String:
	var names: PackedStringArray = PackedStringArray()
	for path: String in files:
		names.append(path.get_file())
	var shown: String = ", ".join(names.slice(0, 5)) + (" ..." if names.size() > 5 else "")
	return EventSheetL10n.translate("%d tables and drawings still hold their rows the older way and work as they always did: %s. Moving them keeps each path and every row. Do it before taking the plugin out of a project: without it an old file's rows are kept and used but not shown in the Inspector.") % [files.size(), shown]


static func fix_label_for(count: int) -> String:
	return EventSheetL10n.translate("Turn it over") if count == 1 else EventSheetL10n.translate("Turn all %d over") % count


## The fix: every file moves in one undo step. The finding the panel hands back is ignored.
static func convert_all(_finding_arg: Dictionary, files: PackedStringArray) -> int:
	return load(CONVERSION_PATH).convert_files(files, EventSheetL10n.translate("Turn old tables over"))


## The scripts that read `.entries` of a table that has been moved, as {path: [line numbers]}: a line naming
## `<word>.entries` where the project holds a table of a known class with no older rows. `sources` is {path: text}.
static func readers_of_older_list(sources: Dictionary, moved_names: PackedStringArray, older: String = "entries") -> Dictionary:
	var out: Dictionary = {}
	var pattern: RegEx = RegEx.create_from_string("\\b([A-Za-z_][A-Za-z0-9_]*)\\.%s\\b" % older)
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

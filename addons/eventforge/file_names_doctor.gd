# Godot EventSheets - the Ship It note about a file name written with other capitals than the file has.
#
# Windows opens `res://art/hero.png` when the file is `res://Art/Hero.png`, so the game works in the editor there.
# An exported game reads its files from a pack that is searched by the exact name, on every system and on Windows
# too, and finds nothing. Godot says so in Output while the game runs, but only for a file the run happened to
# open. This reads every place at once.
#
# WHAT IS READ: scripts, scenes, resources, shaders, project.godot and the import settings, as text. A path counts
# when a whole quoted text is the path and the project holds that file under other capitals. A file that does not
# exist under any capitals is not this note's business, a path put together from pieces cannot be known here, and a
# path in a comment is not a path.
#
# TWO SENTENCES, because two things happen (both measured with 4.7 and 4.8):
#   the game's own path      load, preload, extends, an #include, a setting: every exported game fails to find it.
#   an `[ext_resource]` line exporting on Windows often puts the right name in, and a line whose `uid://` the project
#                            knows is found through that in the editor and in the game, so it is not named at all.
#                            Without one the line fails where capitals count: the editor on Linux. An `@icon` and an
#                            import setting are read by the editor alone, so they get the same sentence.
#
# The disk is not asked about any path: the names come from the listing the audit already holds.
#
# DELIBERATELY NO `class_name`: the Ship It section loads it by path.
@tool
extends "res://addons/eventforge/doctor_section.gd"

const CHECK_ID := "ship-file-names"
const PROJECT_FILE := "res://project.godot"
const FIX_ID := "use_real_name"
const ProjectFiles := preload("res://addons/eventforge/project_files.gd")
const ProjectListing := preload("res://addons/eventforge/project_listing.gd")

## The files read beside project.godot, by extension.
const READ_EXTENSIONS: PackedStringArray = ["gd", "tscn", "tres", "gdshader", "gdshaderinc", "import"]
const SHADER_EXTENSIONS: PackedStringArray = ["gdshader", "gdshaderinc"]
## The sections of project.godot that only the editor reads.
const EDITOR_SECTIONS: PackedStringArray = ["editor", "editor_plugins", "eventsheets"]

## The three words that take a path beside the file they are written in.
const _BESIDE := "(?:\\bpreload\\s*\\(\\s*|\\bextends\\s+|#include\\s+)(\"([^\":\\\\\\n]+)\")"
## What opens a text or a comment in a script, a shader and a scene, the longer mark first, so a path in a comment is
## told from one in code.
const _SCRIPT_MARKS: PackedStringArray = ["\"\"\"", "'''", "\"", "'", "#"]
const _SHADER_MARKS: PackedStringArray = ["\"", "//", "/*"]
const _RESOURCE_MARKS: PackedStringArray = ["\"", "\n;"]
## Where a mark that is not a quote closes.
const _COMMENT_ENDS: Dictionary = {"#": "\n", "//": "\n", "\n;": "\n", "/*": "*/"}
const _QUOTES: PackedInt32Array = [34, 39]
const _BACKSLASH: int = 92
## How far a path is read before it is taken for something else.
const _LONGEST_PATH: int = 512


## Every wrong name in the project, read a few files at a time.
static func report_in_turns() -> Array[Dictionary]:
	var skipped: PackedStringArray = EventSheetProjectDoctor.declared_skipped_folders()
	skipped.append_array(ProjectFiles.PLUGIN_DIRECTORIES)
	var gathered: Dictionary = await EventSheetProjectDoctor.in_background(func() -> Dictionary:
		var everything: PackedStringArray = ProjectFiles.walk(PackedStringArray(), func(_path: String) -> bool: return true)
		var read: PackedStringArray = PackedStringArray([PROJECT_FILE])
		for path: String in everything:
			if READ_EXTENSIONS.has(path.get_extension()) and not _is_shipped(path) \
					and not ProjectListing.inside_skipped(path.get_base_dir(), skipped):
				read.append(path)
		return {"names": names_of(everything), "read": read})
	var names: Dictionary = gathered["names"]
	var found: Array[Dictionary] = twin_findings(names)
	# The names are looked up on a worker; the sentences are made here, where the words of the editor's language are.
	var wrong_by_file: Array = await EventSheetProjectDoctor.in_batches(gathered["read"], func(batch: PackedStringArray) -> Array:
		var out: Array = []
		for path: String in batch:
			# An import file is read by no other check, so its text is not kept for one.
			var text: String = FileAccess.get_file_as_string(path) if path.get_extension() == "import" \
				else EventSheetProjectDoctor.source_of(path)
			var wrong: Array[Dictionary] = wrong_names(path, text, names)
			if not wrong.is_empty():
				out.append([path, wrong])
		return out)
	for entry: Array in wrong_by_file:
		found.append_array(_worded(entry[0], entry[1]))
	return found


## The names of the project's files, ready to be asked: "exact" holds every file and folder, "folded" each file
## under its small letters, "twins" the pairs that differ only in capitals.
static func names_of(paths: PackedStringArray) -> Dictionary:
	var exact: Dictionary = {}
	var folded: Dictionary = {}
	var folders: Dictionary = {}
	var twins: Array = []
	for path: String in paths:
		# The folders come from the files in them; one already seen needs no second look.
		for name: String in [path.get_base_dir(), path]:
			if exact.has(name):
				continue
			exact[name] = true
			var seen: Dictionary = folded if name == path else folders
			var small: String = name.to_lower()
			if seen.has(small):
				twins.append([seen[small], name])
			else:
				seen[small] = name
	return {"exact": exact, "folded": folded, "twins": twins}


## Two files or folders that differ only in capitals: Linux holds both, Windows and macOS one.
static func twin_findings(names: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for twin: Array in names["twins"]:
		if not str(twin[1]).begins_with(PLUGIN_DIRECTORY):
			found.append(_finding("warning", CHECK_ID, str(twin[1]),
				EventSheetL10n.translate("%s and %s differ only in capitals. Windows cannot hold both, so one is lost when the project is copied there.") % twin, str(twin[0])))
	return found


## One finding for each path a file gets wrong, naming the first line and counting the rest.
static func findings_of(path: String, text: String, names: Dictionary, uid_known: Callable = _knows_uid) -> Array[Dictionary]:
	return _worded(path, wrong_names(path, text, names, uid_known))


static func _worded(path: String, wrong_ones: Array[Dictionary]) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var held: Dictionary = {}
	for wrong: Dictionary in wrong_ones:
		var key: String = "%s|%s|%s" % [wrong["written"], wrong["in_game"], wrong["setting"]]
		if held.has(key):
			held[key]["more"] += 1
			continue
		held[key] = wrong
		wrong["more"] = 0
	for wrong: Dictionary in held.values():
		var message: String = EventSheetL10n.translate("Line %d says \"%s\", but the file is \"%s\".") % [wrong["line"], wrong["written"], wrong["real"]]
		if int(wrong["more"]) > 0:
			message += " " + EventSheetL10n.translate("%d more like it in this file.") % wrong["more"]
		message += " " + (EventSheetL10n.translate("The editor on Windows finds it anyway, but an exported game does not, on any system.") if wrong["in_game"]
			else EventSheetL10n.translate("Windows finds it anyway. The editor on Linux does not, and an exported game can miss it too."))
		var finding: Dictionary = _finding("warning", CHECK_ID, path, message, str(wrong["written"]))
		finding["line"] = wrong["line"]
		finding["setting"] = wrong["setting"]
		finding["real"] = wrong["real"]
		# An import setting is changed in the Import dock, which imports the file again as well.
		if path.get_extension() != "import" and not respelled(str(wrong["written"]), str(wrong["real"])).is_empty():
			finding["doors"] = [{"id": FIX_ID, "label": EventSheetL10n.translate("Use the real name")}]
		found.append(finding)
	return found


## Every wrong name in one file, in the order of its lines, each {"at", "line", "written", "real", "in_game", "setting"}.
## `at` is the place of the quote in front of it (of the backslash that quote has in code kept inside a text),
## `written` is the path as the file spells it and `setting` the project setting that holds it ("" elsewhere).
static func wrong_names(path: String, text: String, names: Dictionary, uid_known: Callable = _knows_uid) -> Array[Dictionary]:
	var extension: String = path.get_extension()
	var found: Array[Dictionary] = []
	if extension == "gd" or SHADER_EXTENSIONS.has(extension):
		found = _in_script(text, path.get_base_dir(), names, SHADER_EXTENSIONS.has(extension))
	else:
		found = _in_resource(path, text, names, uid_known)
	found.sort_custom(func(left: Dictionary, right: Dictionary) -> bool: return int(left["at"]) < int(right["at"]))
	return found


## The wrong names in a script or a shader. A name is looked up first, and only one that is wrong is asked whether it
## stands in code: nearly every path in a project is right, so nearly every file costs one search.
static func _in_script(text: String, folder: String, names: Dictionary, shader: bool) -> Array[Dictionary]:
	var suspects: Array[Dictionary] = []
	_whole_paths(suspects, text, 0, names)
	if text.contains("#include") if shader else (text.contains("preload") or text.contains("extends \"")):
		for hit: RegExMatch in _beside().search_all(text):
			_suspect(suspects, hit.get_start(1), hit.get_string(2), folder.path_join(hit.get_string(2)), names)
	if suspects.is_empty():
		return suspects
	var ends: Dictionary = _parts(text, _SHADER_MARKS if shader else _SCRIPT_MARKS)
	return suspects.filter(func(wrong: Dictionary) -> bool:
		var at: int = wrong["at"]
		if not ends.has(at) or _is_pieced(text, at, ends[at]):
			return false
		wrong["line"] = _line_of(text, at)
		wrong["in_game"] = not text.substr(0, at).strip_edges().ends_with("@icon(")
		return true)


## The wrong names in a scene, a resource, project.godot or an import file. Code a scene or a sheet keeps inside a text
## (a built-in script, a parameter of a row, a shader) is read as the code it is.
static func _in_resource(path: String, text: String, names: Dictionary, uid_known: Callable) -> Array[Dictionary]:
	var suspects: Array[Dictionary] = []
	# Above its parameters an import file holds its own bookkeeping, which Godot writes again by itself.
	var importing: bool = path.get_extension() == "import"
	var from: int = maxi(text.find("[params]"), 0) if importing else 0
	_whole_paths(suspects, text, from, names)
	if suspects.is_empty():
		return suspects
	var ends: Dictionary = _parts(text, _RESOURCE_MARKS)
	var found: Array[Dictionary] = []
	var read_inside: Dictionary = {}
	for wrong: Dictionary in suspects:
		var at: int = wrong["at"]
		if ends.has(at):
			var line_start: int = text.rfind("\n", at) + 1
			var line: String = text.substr(line_start, at - line_start)
			var is_link: bool = line.begins_with("[ext_resource")
			if is_link and bool(uid_known.call(_uid_in(text.substr(line_start, text.find("\n", at) - line_start)))):
				continue
			wrong["line"] = _line_of(text, at)
			wrong["in_game"] = not is_link and not importing
			if path == PROJECT_FILE:
				wrong["setting"] = _setting_at(text, at)
				wrong["in_game"] = not EDITOR_SECTIONS.has(str(wrong["setting"]).get_slice("/", 0))
			found.append(wrong)
			continue
		var outer: int = _part_around(ends, at)
		if outer < 0 or text[outer] != "\"" or read_inside.has(outer):
			continue
		read_inside[outer] = true
		var kept_text: String = text.substr(outer + 1, int(ends[outer]) - outer - 2)
		var inside: String = kept_text.replace("\\\"", "\"").replace("\\\\", "\\")
		var is_shader: bool = text.substr(0, outer).ends_with("\ncode = ")
		for kept: Dictionary in _in_script(inside, path.get_base_dir(), names, is_shader):
			kept["line"] = int(kept["line"]) + _line_of(text, outer) - 1
			kept["at"] = outer + 1 + _place_kept(kept_text, int(kept["at"]))
			found.append(kept)
	return found


## Where the letter at `place` of a code stands in the text that keeps it, which writes a quote and a backslash as two.
static func _place_kept(kept_text: String, place: int) -> int:
	var at: int = place
	var slash: int = kept_text.find("\\")
	while slash >= 0 and slash < at:
		var doubled: bool = kept_text.unicode_at(slash + 1) == _BACKSLASH or kept_text.unicode_at(slash + 1) == 34
		at += int(doubled)
		slash = kept_text.find("\\", slash + 1 + int(doubled))
	return at


## Looks up every res:// path that stands at the start of a quoted text, an autoload's star aside.
static func _whole_paths(suspects: Array[Dictionary], text: String, from: int, names: Dictionary) -> void:
	var at: int = text.find("res://", from)
	while at >= 0:
		var quote_at: int = at - 1
		if quote_at > 0 and text.unicode_at(quote_at) == 42:
			quote_at -= 1
		if quote_at >= 0 and _QUOTES.has(text.unicode_at(quote_at)):
			var rest: String = text.substr(at, _LONGEST_PATH).get_slice("\n", 0).get_slice(char(text.unicode_at(quote_at)), 0).get_slice("\\", 0)
			_suspect(suspects, quote_at, rest, rest, names)
		at = text.find("res://", at + 6)


## Adds a path to `suspects` when the project holds that file under other capitals only.
static func _suspect(suspects: Array[Dictionary], at: int, written: String, path: String, names: Dictionary) -> void:
	var exact: Dictionary = names["exact"]
	if exact.has(path):
		return
	# What follows a colon is a part of the file ("scene.tscn::1") or the language of a remap ("a.png:fr").
	var colon: int = path.find(":", 6)
	if colon >= 0:
		written = written.left(written.length() - (path.length() - colon))
		path = path.left(colon)
	path = path.simplify_path()
	if exact.has(path):
		return
	var real: String = str((names["folded"] as Dictionary).get(path.to_lower(), ""))
	if not real.is_empty():
		suspects.append({"at": at, "line": 0, "written": written, "real": real, "in_game": true, "setting": ""})


## A path that is only a piece of one: joined to something before or after it, or filled in.
static func _is_pieced(text: String, start: int, end: int) -> bool:
	var after: String = text.substr(end, 80).strip_edges()
	return after.begins_with("+") or after.begins_with("%") or after.begins_with(".format(") \
		or after.begins_with(".path_join(") or text.substr(maxi(start - 80, 0), mini(start, 80)).strip_edges().ends_with("+")


## Where each text and comment of a file starts and ends: {start: end}. It goes from mark to mark with the engine's own
## search, so a file of half a megabyte takes about ten milliseconds.
static func _parts(text: String, marks: PackedStringArray) -> Dictionary:
	var ends: Dictionary = {}
	var at: int = 0
	if marks.has("\n;") and text.begins_with(";"):
		at = maxi(text.find("\n"), 0)
	var next: PackedInt32Array = PackedInt32Array()
	for mark: String in marks:
		next.append(text.find(mark, at))
	while true:
		var first: int = -1
		for index: int in range(marks.size()):
			if next[index] >= 0 and (first < 0 or next[index] < next[first]):
				first = index
		if first < 0:
			return ends
		var start: int = next[first]
		at = _end_of(text, marks[first], start + marks[first].length())
		ends[start] = at
		for index: int in range(marks.size()):
			if next[index] >= 0 and next[index] < at:
				next[index] = text.find(marks[index], at)
	return ends


## The place just after the text or comment that `mark` opened before `from`. A comment to the end of its line stops
## in front of the line break.
static func _end_of(text: String, mark: String, from: int) -> int:
	if _COMMENT_ENDS.has(mark):
		var closed: int = text.find(_COMMENT_ENDS[mark], from)
		return text.length() if closed < 0 else closed + (2 if mark == "/*" else 0)
	var at: int = text.find(mark, from)
	while at >= 0:
		var slashes: int = 0
		while text.unicode_at(at - 1 - slashes) == _BACKSLASH and at - 1 - slashes >= from:
			slashes += 1
		if slashes % 2 == 0:
			return at + mark.length()
		at = text.find(mark, at + 1)
	return text.length()


static func _part_around(ends: Dictionary, at: int) -> int:
	for start: int in ends:
		if start < at and at < int(ends[start]):
			return start
	return -1


static func _line_of(text: String, at: int) -> int:
	return text.substr(0, at).count("\n") + 1


static func _uid_in(line: String) -> String:
	var at: int = line.find("uid=\"")
	return "" if at < 0 else line.substr(at + 5).get_slice("\"", 0)


static func _knows_uid(uid: String) -> bool:
	return not uid.is_empty() and ResourceUID.has_id(ResourceUID.text_to_id(uid))


## The setting a place in project.godot belongs to, "application/config/icon".
static func _setting_at(text: String, at: int) -> String:
	var section: String = ""
	var key: String = ""
	for line: String in text.substr(0, at).split("\n"):
		if line.begins_with("["):
			section = line.trim_prefix("[").get_slice("]", 0)
		elif line.contains("=") and not line.begins_with("\"") and not line.begins_with(";"):
			key = line.get_slice("=", 0)
	return "%s/%s" % [section, key]


## `written` with the capitals of the real file: the same text, letter for letter, in the real name's case. "" when the
## two do not line up (a path with ".." in the middle of it), where only the person can say what was meant.
static func respelled(written: String, real: String) -> String:
	var tail: String = written
	while tail.begins_with("./") or tail.begins_with("../"):
		tail = tail.substr(tail.find("/") + 1)
	var name: String = real.right(tail.length())
	return written.left(written.length() - tail.length()) + name if name.to_lower() == tail.to_lower() else ""


## The file's text with one wrong name put right at every place this note names it for, and nothing else touched.
static func corrected(path: String, text: String, written: String, real: String, uid_known: Callable = _knows_uid) -> String:
	var spelled: String = respelled(written, real)
	if spelled.is_empty():
		return text
	# The two names are equally long, so a place stays where it was found while the ones before it are put right.
	for wrong: Dictionary in wrong_names(path, text, names_of(PackedStringArray([real])), uid_known):
		if wrong["written"] == written:
			var at: int = text.find(written, wrong["at"])
			text = text.left(at) + spelled + text.substr(at + written.length())
	return text


static func _beside() -> RegEx:
	return RegEx.create_from_string(_BESIDE)

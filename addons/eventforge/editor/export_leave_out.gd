# EventForge - leaves the plugin's own files out of an exported game
#
# A sheet compiles to plain GDScript, so a game does not need the editor plugin. Godot's default export
# preset ships every resource in the project all the same, this plugin's folders included. The export
# integrity hook asks this script about each file as the export reaches it.
#
# A file of the plugin that something of the game's own depends on is KEPT, with everything that file
# depends on in turn. The game's files are read for the ways one file can need another: the paths and
# uids written in them, the plugin's class names used in code, and the dependencies Godot lists for a
# binary or imported resource. Where the answer is not certain the file is kept.
#
# A saved sheet, a sheet theme or a snippet is a resource whose script is the plugin's, so loading it needs
# most of the plugin. It counts as needed only when something of the game names it, or names the start of its
# path: such files are editor documents, and one that nothing names is never loaded by the game.
#
# Loaded by path, and only when an export starts, so it costs the start of the editor nothing.
@tool
extends RefCounted

const SETTING: String = "eventsheets/export/leave_out_plugin_files"
const PLUGIN_FOLDERS: PackedStringArray = ["res://addons/eventforge/", "res://addons/eventsheet/"]

## Text files Godot exports as resources. Any other text file ships only when the preset's include filter
## names it.
const TEXT_RESOURCES: PackedStringArray = ["gd", "tscn", "tres", "cs", "gdshader", "gdshaderinc", "json"]
## Sections of project.godot that name files only for the editor: its own settings, the plugins, the
## colours of folders in the FileSystem dock and the folders whose script warnings are off.
const EDITOR_SECTIONS: PackedStringArray = ["editor", "editor_plugins", "eventsheets", "file_customization", "debug"]
## Named as the reason when the preset itself asks for a file of the plugin.
const PRESET_REASON: String = "the export preset"
const REASONS_SHOWN: int = 3
const BINARY_CHUNK: int = 1048576
## A file with a zero byte this early is not text.
const TEXT_SAMPLE: int = 4096
## How much of one piece of a binary file is read again with the next, in hex digits.
const LONGEST_PATH: int = 2048
## In a binary resource, the name of the property that holds the source of a script built into it.
const SCRIPT_MARK: String = "script/source"

## Every file in the plugin's folders.
var _plugin_files: Dictionary[String, bool] = {}
## The plugin files the game needs, each with the file of the game that needs it.
var _needed: Dictionary[String, String] = {}
var _waiting: PackedStringArray = []
var _class_paths: Dictionary[String, String] = {}
var _class_bases: Dictionary[String, String] = {}
## Every path the game's own files name, up to the place where a part is filled in while the game runs.
var _named_by_game: Dictionary[String, bool] = {}
## True when a script of the game works out a path while the game runs, so any saved sheet can be meant.
var _reaches_any_document: bool = false
var _include: PackedStringArray = []
var _exclude: PackedStringArray = []
var _picks_files: bool = false
var _enabled: bool = true
var _ready_to_answer: bool = false

var _left_count: int = 0
var _left_bytes: int = 0
var _kept_count: int = 0
var _kept_bytes: int = 0
var _kept_for: Dictionary[String, bool] = {}

## Strings and comments of GDScript, so a class name in a sentence is not taken for code.
var _quoted: RegEx = RegEx.create_from_string("(?s)\"\"\"(?:[^\"\\\\]|\\\\.|\"(?!\"\"))*+\"\"\"|'''(?:[^'\\\\]|\\\\.|'(?!''))*+'''|\"(?:[^\"\\\\]|\\\\.)*+\"|'(?:[^'\\\\]|\\\\.)*+'|#[^\\n]*+")
var _plugin_path: RegEx = RegEx.create_from_string("addons/(?:eventforge|eventsheet)(?![A-Za-z0-9_])[^\\s\"'\\\\,;:*?<>|()\\[\\]]*")
## The folder every plugin of a project sits in, or the start of a name in it, where the text stops and the
## rest is added later: at a quote, at the end of a line or a cell, or at a gap.
var _addons_start: RegEx = RegEx.create_from_string("(res://addons(?:/\\w*)?)(?:[\"'\\\\\\t\\r\\n,;<%{]|$)")
var _any_path: RegEx = RegEx.create_from_string("(?:res|user)://[^\"'\\t\\r\\n\\\\,;<%{]*")
## A saved resource named in data or in a scene, with or without res:// in front. It is looked for only where
## a name can start, or one long packed value would be gone through from each of its letters.
var _saved_resource: RegEx = RegEx.create_from_string("(?<![^\"'\\t\\r\\n\\\\,;<>=])[^\"'\\t\\r\\n\\\\,;<>=]+\\.tres")
## Where a script, a scene or a resource is saved, and the same with another ending put on it.
var _own_path: RegEx = RegEx.create_from_string("\\b(?:scene_file_path|resource_path|get_script\\(\\)\\.get_path\\(\\))")
var _own_path_renamed: RegEx = RegEx.create_from_string(_own_path.get_pattern() + "\\.(?:replace|trim_suffix|get_basename)\\(")
## The source of a script built into a scene or a resource.
var _built_in_script: RegEx = RegEx.create_from_string("(?s)script/source = \"((?:[^\"\\\\]|\\\\.)*+)\"")
## The same paths, and uids, in the hex form of a binary file.
var _packed_path: RegEx = RegEx.create_from_string("(?:7265733a2f2f|7569643a2f2f)(?:(?!22)[2-7][0-9a-f])+")
var _document_head: RegEx = RegEx.create_from_string("^\\[gd_resource [^\\]]*script_class=\"(\\w+)\"")
var _uid: RegEx = RegEx.create_from_string("uid://[a-z0-9]+")
var _section: RegEx = RegEx.create_from_string("(?m)^\\[([A-Za-z0-9_]+)\\]\\s*$")
var _extends_line: RegEx = RegEx.create_from_string("(?m)^(?:class_name\\s+\\w+\\s+)?extends\\s+(?:([A-Za-z_]\\w*)|\"([^\"]+)\")")
var _class_name: RegEx = null


## `preset` may be null: then the whole project counts as the game.
func _init(preset: EditorExportPreset = null) -> void:
	_enabled = bool(ProjectSettings.get_setting(SETTING, true))
	if preset != null:
		_include = filters(preset.get_include_filter())
		_exclude = filters(preset.get_exclude_filter())
		_picks_files = preset.get_export_filter() in [
			EditorExportPreset.EXPORT_SELECTED_SCENES, EditorExportPreset.EXPORT_SELECTED_RESOURCES]


## Asked once for every file an export reaches: true when it is the plugin's and the game does not need it.
func leaves_out(path: String) -> bool:
	if not _enabled or not is_plugin_file(path):
		return false
	# A preset that picks its scenes or resources ships only those and what Godot finds they depend on.
	if _picks_files:
		_count_kept(path, PRESET_REASON)
		return false
	if not _ready_to_answer:
		_ready_to_answer = true
		find_needed()
	if _needed.has(path):
		_count_kept(path, _needed[path])
		return false
	_left_count += 1
	_left_bytes += project_size(path)
	return true


## The one line for the Output panel. Empty when no file of the plugin came up.
func summary() -> String:
	var parts: PackedStringArray = []
	if _left_count > 0:
		parts.append("left out %d of the plugin's own files (%s in the project folder), which the game does not need." % [
			_left_count, String.humanize_size(_left_bytes)])
	if _kept_count > 0:
		var reasons: Array = _kept_for.keys()
		var named: String = ", ".join(reasons.slice(0, REASONS_SHOWN))
		if reasons.size() > REASONS_SHOWN:
			named += " and %d more" % (reasons.size() - REASONS_SHOWN)
		parts.append("%s %d (%s) because of %s." % ["Kept" if _left_count > 0 else "kept",
			_kept_count, String.humanize_size(_kept_bytes), named])
	return "" if parts.is_empty() else "[Godot EventSheets] export: %s" % " ".join(parts)


static func is_plugin_file(path: String) -> bool:
	return path.begins_with(PLUGIN_FOLDERS[0]) or path.begins_with(PLUGIN_FOLDERS[1])


static func filters(text: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for filter: String in text.split(",", false):
		if not filter.strip_edges().is_empty():
			out.append(filter.strip_edges())
	return out


## The preset's filters, matched the way Godot matches them: with and without res:// in front.
static func matches_any(path: String, among: PackedStringArray) -> bool:
	for filter: String in among:
		if path.matchn(filter) or path.trim_prefix("res://").matchn(filter):
			return true
	return false


## The size on disk of what the export takes for a file: what the importer made of it, or the file itself.
static func project_size(path: String) -> int:
	var settings: ConfigFile = ConfigFile.new()
	if settings.load(path + ".import") != OK or not settings.has_section_key("deps", "dest_files"):
		return FileAccess.get_size(path)
	var bytes: int = 0
	for made: String in settings.get_value("deps", "dest_files"):
		# A translation table is imported into files that stand beside it, and the export asks about each.
		if made.begins_with("res://.godot/"):
			bytes += FileAccess.get_size(made)
	return bytes


func _count_kept(path: String, reason: String) -> void:
	_kept_count += 1
	_kept_bytes += project_size(path)
	_kept_for[reason] = true


## Reads the game under `root` and returns the plugin files it needs, each with the game file that needs it.
func find_needed(root: String = "res://") -> Dictionary[String, String]:
	find_named(root)
	# What a kept file needs is kept as well, for the same reason as the file itself.
	while not _waiting.is_empty():
		var kept: String = _waiting[_waiting.size() - 1]
		_waiting.remove_at(_waiting.size() - 1)
		_read_file(kept, _needed[kept])
	return _needed


## The first half of that: the plugin files the game itself names, without what those need in turn.
func find_named(root: String = "res://") -> Dictionary[String, String]:
	for folder: String in PLUGIN_FOLDERS:
		for path: String in _files_under(folder):
			_plugin_files[path] = true
	var names: PackedStringArray = []
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		var class_id: String = str(entry.get("class", ""))
		_class_bases[class_id] = str(entry.get("base", ""))
		if is_plugin_file(str(entry.get("path", ""))):
			_class_paths[class_id] = str(entry.get("path", ""))
			names.append(class_id)
	if not names.is_empty():
		_class_name = RegEx.create_from_string("\\b(?:%s)\\b" % "|".join(names))
	for path: String in _plugin_files:
		if Array(_include).any(func(filter: String) -> bool:
				return _plugin_path.search(filter) != null and matches_any(path, [filter])):
			_need(path, PRESET_REASON)
	_read_project_settings()
	var documents: PackedStringArray = []
	for path: String in _files_under(root):
		if is_plugin_file(path) or matches_any(path, _exclude):
			continue
		if _is_editor_document(path):
			documents.append(path)
		else:
			_read_file(path, path)
	# One document can name another, so they are gone through until no more of them are named.
	var open_before: int = -1
	while documents.size() != open_before:
		open_before = documents.size()
		for path: String in documents.duplicate():
			if _is_named_by_game(path):
				documents.erase(path)
				_read_file(path, path)
	return _needed


## Every file under `folder`, leaving out what Godot does not list either.
static func _files_under(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var folders: PackedStringArray = [folder.trim_suffix("/") if folder != "res://" else folder]
	while not folders.is_empty():
		var current: String = folders[folders.size() - 1]
		folders.remove_at(folders.size() - 1)
		if FileAccess.file_exists(current.path_join(".gdignore")):
			continue
		for entry: String in DirAccess.get_directories_at(current):
			if not entry.begins_with("."):
				folders.append(current.path_join(entry))
		for entry: String in DirAccess.get_files_at(current):
			if not entry.get_extension() in ["import", "uid"]:
				found.append(current.path_join(entry))
	found.sort()
	return found


## A resource whose own script is the plugin's: a sheet saved as a resource, a sheet theme, a snippet.
func _is_editor_document(path: String) -> bool:
	if path.get_extension().to_lower() != "tres":
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	var head: RegExMatch = _document_head.search(file.get_line()) if file != null else null
	return head != null and _class_paths.has(head.get_string(1))


func _is_named_by_game(path: String) -> bool:
	return _reaches_any_document or _named_by_game.keys().any(func(named: String) -> bool: return path.begins_with(named))


func _need(path: String, reason: String) -> void:
	if _plugin_files.has(path) and not _needed.has(path):
		_needed[path] = reason
		_waiting.append(path)


func _read_project_settings() -> void:
	var text: String = FileAccess.get_file_as_string("res://project.godot")
	var sections: Array[RegExMatch] = _section.search_all(text)
	for index: int in sections.size():
		if sections[index].get_string(1) in EDITOR_SECTIONS:
			continue
		var end: int = sections[index + 1].get_start() if index + 1 < sections.size() else text.length()
		_read_code(text.substr(sections[index].get_end(), end - sections[index].get_end()), "res://project.godot", "res://project.godot")


func _read_file(path: String, reason: String) -> void:
	var extension: String = path.get_extension().to_lower()
	if _is_kept_file(path):
		if _is_text(path):
			_read_text(FileAccess.get_file_as_bytes(path).get_string_from_ascii(), path, reason)
	elif FileAccess.file_exists(path + ".import"):
		_need_listed(path, reason)
	elif extension == "gd":
		_read_script(path, reason)
	elif extension in TEXT_RESOURCES:
		_read_text(FileAccess.get_file_as_string(path), path, reason)
	elif matches_any(path, _include) and _is_text(path):
		_read_text(FileAccess.get_file_as_bytes(path).get_string_from_ascii(), path, reason)
	elif path != "res://project.godot":
		_read_binary(path, reason)


## True for a file imported as "Keep File (exported as is)": the game reads the file itself.
static func _is_kept_file(path: String) -> bool:
	var settings: ConfigFile = ConfigFile.new()
	return FileAccess.file_exists(path + ".import") and settings.load(path + ".import") == OK \
			and str(settings.get_value("remap", "importer", "")) == "keep"


func _need_listed(path: String, reason: String) -> void:
	for listed: String in ResourceLoader.get_dependencies(path):
		_need_paths(listed, path, reason)


## A resource saved in Godot's binary form. Its dependencies are listed by Godot, all but the names used in
## a script built into it, so one with a script inside is read as the text it would be saved as.
func _read_binary(path: String, reason: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var kind: PackedByteArray = file.get_buffer(4)
	if kind != "RSCC".to_ascii_buffer() and kind != "RSRC".to_ascii_buffer():
		return
	_need_listed(path, reason)
	var unpacked: Unpacked = Unpacked.new(file, kind == "RSCC".to_ascii_buffer())
	var mark: String = SCRIPT_MARK.to_ascii_buffer().hex_encode()
	var holds_script: bool = false
	var tail: String = ""
	while true:
		var part: PackedByteArray = unpacked.next()
		if part.is_empty():
			break
		var chunk: String = tail + part.hex_encode()
		holds_script = holds_script or chunk.contains(mark)
		for used: RegExMatch in _packed_path.search_all(chunk):
			_need_paths(used.get_string().hex_decode().get_string_from_ascii(), path, reason)
		tail = chunk.right(LONGEST_PATH)
	file.close()
	if not holds_script and not unpacked.unreadable:
		return
	var resource: Resource = ResourceLoader.load(path)
	var copy: String = "user://export_reading_%d.%s" % [OS.get_process_id(), "tscn" if resource is PackedScene else "tres"]
	if resource != null and ResourceSaver.save(resource, copy) == OK:
		_read_text(FileAccess.get_file_as_string(copy), path, reason)
		DirAccess.remove_absolute(copy)


static func _is_text(path: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	return file != null and not file.get_buffer(TEXT_SAMPLE).has(0)


## A scene, a resource, a shader or data: the paths in it, and all that a script built into it asks for.
func _read_text(text: String, path: String, reason: String) -> void:
	_need_paths(text, path, reason)
	for named: RegExMatch in _saved_resource.search_all(text):
		_need_paths(named.get_string().strip_edges(), path, reason)
	if text.contains("script/source"):
		_need_classes(text, reason)
		for built_in: RegExMatch in _built_in_script.search_all(text):
			_read_code(built_in.get_string(1).replace("\\\"", "\"").replace("\\\\", "\\"), path, reason)


func _read_script(path: String, reason: String) -> void:
	var text: String = FileAccess.get_file_as_string(path)
	# Most of a game's scripts name nothing of the plugin's, and one search says so.
	if not is_plugin_file(path) and not text.contains("uid://") and not text.contains("res://") \
			and not text.contains("load(") and not text.contains("load_threaded_request(") \
			and not text.contains(".tres") and not text.contains("get_base_dir(") and not text.contains("eventforge") \
			and not text.contains("eventsheet") and (_class_name == null or _class_name.search(text) == null):
		return
	if _is_editor_script(text):
		return
	_read_code(text, path, reason)


## GDScript, or the settings file, which quotes the same way: class names in the code, paths in the strings.
func _read_code(text: String, path: String, reason: String) -> void:
	var pieces: PackedStringArray = []
	var strings: Array[RegExMatch] = []
	var from: int = 0
	for quoted: RegExMatch in _quoted.search_all(text):
		var piece: String = quoted.get_string()
		pieces.append(text.substr(from, quoted.get_start() - from))
		# Blanked to the same length, so a place in the code is the same place in the text. A string leaves
		# quotes behind, so a line that starts with one keeps its depth.
		pieces.append((" " if piece.begins_with("#") else "\"").repeat(piece.length()))
		from = quoted.get_end()
		if not piece.begins_with("#"):
			strings.append(quoted)
	pieces.append(text.substr(from))
	var code: String = "".join(pieces)
	_need_classes(code, reason)
	# A script that works out a path from where it or its scene is saved can reach any saved sheet.
	if (code.contains("get_base_dir(") and _own_path.search(code) != null) \
			or (text.contains("tres") and _own_path_renamed.search(code) != null):
		_reaches_any_document = _reaches_any_document or not is_plugin_file(path)
	var editor_only: Array[Vector2i] = _editor_only_parts(code) if path.get_extension() == "gd" else ([] as Array[Vector2i])
	for quoted: RegExMatch in strings:
		var place: int = quoted.get_start()
		if editor_only.any(func(part: Vector2i) -> bool: return place >= part.x and place < part.y) \
				and not code.substr(maxi(0, place - 16), mini(16, place)).strip_edges().ends_with("preload("):
			continue
		var words: String = quoted.get_string().lstrip("\"'").rstrip("\"'")
		# Asking whether a path is one of the project's names no file.
		if words == "res://" and (code.substr(0, place).ends_with("begins_with(") or code.substr(0, place).ends_with("trim_prefix(")):
			continue
		if _class_paths.has(words):
			_need(_class_paths[words], reason)
		_need_paths(words, path, reason)


func _need_classes(code: String, reason: String) -> void:
	if _class_name == null:
		return
	for used: RegExMatch in _class_name.search_all(code):
		_need(_class_paths[used.get_string()], reason)


## The plugin files `text` names: by path, by uid, or by a path relative to the file it stands in. A path
## that names a folder, or that is put together while the game runs, keeps everything in that folder.
func _need_paths(text: String, path: String, reason: String) -> void:
	for used: RegExMatch in _uid.search_all(text):
		var id: int = ResourceUID.text_to_id(used.get_string())
		if ResourceUID.has_id(id):
			_need(ResourceUID.get_id_path(id), reason)
			_name(ResourceUID.get_id_path(id), path)
	for used: RegExMatch in _any_path.search_all(text):
		_name(used.get_string(), path)
	for used: RegExMatch in _plugin_path.search_all(text):
		_need_path("res://" + used.get_string(), reason)
	for used: RegExMatch in _addons_start.search_all(text):
		_need_path(used.get_string(1), reason)
	# A slash in front is what joins a name to a folder worked out while the game runs.
	text = text.trim_prefix("/")
	if text.contains("://") or text.contains("\n") or not text.is_relative_path():
		return
	if text.contains("."):
		_need(path.get_base_dir().path_join(text).simplify_path(), reason)
	if not text.get_extension().is_empty():
		_name(path.get_base_dir().path_join(text).simplify_path(), path)
	# load() takes a path without res:// in front as well.
	if text.contains(".") or text.contains("/"):
		_name("res://" + text.get_slice("%", 0).get_slice("{", 0), path)


func _name(named: String, by: String) -> void:
	if not is_plugin_file(by):
		_named_by_game[named] = true


func _need_path(named: String, reason: String) -> void:
	if _plugin_files.has(named):
		_need(named, reason)
		return
	var start: String = named.get_slice("%", 0).get_slice("{", 0).rstrip(".")
	if DirAccess.dir_exists_absolute(start):
		start = start.trim_suffix("/") + "/"
	for file: String in _plugin_files:
		if file.begins_with(start):
			_need(file, reason)


## True for a script built on an editor class (an editor plugin, an editor tool, an Inspector look). An
## exported game has no such classes, so nothing in it can run that script or what the script asks for.
func _is_editor_script(text: String) -> bool:
	var seen: int = 0
	while seen < 32:
		seen += 1
		var found: RegExMatch = _extends_line.search(text)
		if found == null:
			return false
		if not found.get_string(2).is_empty():
			text = FileAccess.get_file_as_string(found.get_string(2)) if found.get_string(2).begins_with("res://") else ""
			continue
		var base: String = found.get_string(1)
		while _class_bases.has(base):
			base = _class_bases[base]
		return ClassDB.class_exists(base) and ClassDB.class_get_api_type(base) == ClassDB.API_EDITOR
	return false


## The parts of a script that only run in the editor: the rest of a function after an
## `if not Engine.is_editor_hint():` with a return under it, and the lines under `if Engine.is_editor_hint():`.
## A path that is loaded there is never loaded by a game. The return itself is what a game runs.
static func _editor_only_parts(code: String) -> Array[Vector2i]:
	var parts: Array[Vector2i] = []
	if not code.contains("Engine.is_editor_hint()"):
		return parts
	var lines: PackedStringArray = code.split("\n")
	var start: int = 0
	var open_from: int = -1
	var open_depth: int = 0
	# Set while a return that only a game reaches is passed over, up to the first line that is not part of it.
	var return_depth: int = -1
	var open_brackets: int = 0
	for index: int in lines.size():
		var line: String = lines[index]
		var bare: String = line.strip_edges()
		var depth: int = line.length() - line.lstrip("\t ").length()
		if return_depth >= 0:
			if bare.is_empty() or open_brackets > 0 or depth > return_depth:
				open_brackets += _brackets_left_open(bare)
				start += line.length() + 1
				continue
			open_from = start
			open_depth = return_depth
			return_depth = -1
		if open_from >= 0 and not bare.is_empty() and depth < open_depth:
			parts.append(Vector2i(open_from, start))
			open_from = -1
		if open_from < 0 and bare.begins_with("if ") and bare.ends_with(":"):
			var asked: String = bare.trim_prefix("if ").trim_suffix(":").strip_edges()
			var next: String = lines[index + 1].strip_edges() if index + 1 < lines.size() else ""
			if (next == "return" or next.begins_with("return ") or next.begins_with("return(")) \
					and _asks_plainly(asked, "or", "and", "not Engine.is_editor_hint()"):
				return_depth = depth
				open_brackets = 0
			elif _asks_plainly(asked, "and", "or", "Engine.is_editor_hint()"):
				open_from = start + line.length()
				open_depth = depth + 1
		start += line.length() + 1
	if open_from >= 0:
		parts.append(Vector2i(open_from, code.length()))
	return parts


## True when `term` is one of the parts of a condition that are joined by `joiner` alone. A joiner inside
## brackets splits them, and a condition with such a part is not judged.
static func _asks_plainly(asked: String, joiner: String, other_joiner: String, term: String) -> bool:
	for word: String in [" %s " % other_joiner, " else ", "&&", "||"]:
		if asked.contains(word):
			return false
	var terms: Array = Array(asked.split(" %s " % joiner)).map(func(part: String) -> String: return part.strip_edges())
	return terms.has(term) and terms.all(func(part: String) -> bool: return _brackets_left_open(part) == 0)


static func _brackets_left_open(code: String) -> int:
	return code.count("(") + code.count("[") + code.count("{") - code.count(")") - code.count("]") - code.count("}")


## Hands out a binary resource piece by piece, unpacked. Godot packs one in blocks: the method, the size of
## a block, the size of the whole and the size of each packed block come first.
class Unpacked:
	extends RefCounted

	var unreadable: bool = false
	var _file: FileAccess = null
	var _packed_sizes: PackedInt32Array = []
	var _is_packed: bool = false
	var _method: int = 0
	var _block_size: int = 0
	var _left: int = 0
	var _next_block: int = 0

	func _init(file: FileAccess, is_packed: bool) -> void:
		_file = file
		_is_packed = is_packed
		if not is_packed:
			return
		_method = file.get_32()
		_block_size = file.get_32()
		_left = file.get_32()
		if _block_size <= 0:
			unreadable = true
			return
		for index: int in ceili(float(_left) / _block_size):
			_packed_sizes.append(file.get_32())
		# The list holds one more block, an empty one, when the last block is full.
		if _left % _block_size == 0:
			file.get_32()

	## Empty at the end, and when the file cannot be unpacked.
	func next() -> PackedByteArray:
		if not _is_packed:
			return _file.get_buffer(BINARY_CHUNK)
		var out: PackedByteArray = []
		while not unreadable and _next_block < _packed_sizes.size() and out.size() < BINARY_CHUNK:
			var size: int = mini(_block_size, _left)
			var block: PackedByteArray = _file.get_buffer(_packed_sizes[_next_block]).decompress(size, _method)
			if block.size() != size:
				unreadable = true
				break
			out.append_array(block)
			_left -= size
			_next_block += 1
		return out

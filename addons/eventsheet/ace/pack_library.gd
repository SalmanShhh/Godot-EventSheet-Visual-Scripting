@tool
class_name EventSheetPackLibrary
extends RefCounted

# The behaviour library: every pack the plugin ships, waiting in a folder Godot cannot see.
#
# A project holds only the behaviours it asked for, as ordinary folders under eventsheet_addons/. The
# rest sit in addons/eventsheet_library/, and that folder holds a `.gdignore` file, so Godot never
# imports it: none of its classes reach Create Node, the class list, the picker, an import or an
# exported game, and the editor boots no slower for it. This file reads the library straight from
# disk, and only when something asks - the Behaviour library window, the Welcome's "What are you
# making?", the Doctor's Tidy behaviours and the picker's empty search. Nothing here runs at boot.
#
# Adding a behaviour is copying its folder in; removing one is sending its folder to the system
# trash. There is no switch and no list to keep in step: a pack in the project is a folder there.
#
# Every function takes the library and project folders as parameters with the real ones as defaults,
# so a test hands it a library and a project of its own under user:// and the rule it pins is the
# rule the editor runs.

## Where the library lives, inside the plugin so updating the plugin updates it.
const LIBRARY_ROOT := "res://addons/eventsheet_library"
## Where a project's own behaviours live. The same folder EventSheetPackCatalog lists.
const PROJECT_ROOT := "res://eventsheet_addons"
## The file that makes Godot skip a folder: no import, no class registration, no export.
const IGNORE_FILE := ".gdignore"
## The library folder holding the loose runtime scripts a few rows and packs call (free spot, retire and
## the rest). It is not a pack and is never listed as one; HELPERS_PATH copies in what is needed.
const HELPERS_FOLDER := "_runtime"
const HELPERS_PATH := "res://addons/eventforge/runtime_helpers.gd"
## Files a folder copy leaves behind: Godot writes them itself on import, for this machine only.
const GENERATED_EXTENSIONS: PackedStringArray = ["import", "translation"]
## The one import a pack ships: the sidecar beside its icon. It asks Godot to draw the icon in the editor's
## own icon colours, so it reads on a light editor as well as a dark one. A pack copied into a project
## without it is imported with the colours as drawn, which leaves the neutral ink nearly invisible on a
## light editor until a later start of the editor puts it right.
const ICON_SIDECARS: PackedStringArray = ["icon.svg.import", "icon_3d.svg.import"]


## The lines Godot 4.8 adds to every texture import, each holding the engine's default. Godot 4.6 and 4.7
## write none of them, so a sidecar that differs only by these says the same thing under all three.
const ENGINE_IMPORT_LINES: PackedStringArray = [
	"compress/high_quality_mode=0\n",
	"mipmaps/preserve_alpha_test_coverage=false\n",
	"mipmaps/alpha_test_threshold=0.5\n",
]


## A texture import's text as Godot 4.7 writes it: the default lines a newer engine adds are taken out. A
## line holding any other value is somebody's choice and stays.
static func without_engine_lines(import_text: String) -> String:
	var out: String = import_text
	for line: String in ENGINE_IMPORT_LINES:
		out = out.replace("\n" + line, "\n")
	return out


## True for a file Godot writes itself on import and a folder copy leaves behind (the icon sidecars are
## shipped, so they are not generated).
static func is_generated(file_name: String) -> bool:
	if ICON_SIDECARS.has(file_name):
		return false
	return GENERATED_EXTENSIONS.has(file_name.get_extension())
## The fewest behaviours a kit lists. A tag fewer packs share is a detail of one pack, not a kind of
## game somebody is making.
const KIT_SMALLEST := 4
## The files a project's own work is read from when the question is "who uses this behaviour".
const USAGE_EXTENSIONS: PackedStringArray = ["gd", "tscn", "tres"]

## The folders under `addons/` that are this plugin's own, which no usage question reads.
const OWN_ADDON_FOLDERS: PackedStringArray = ["eventforge", "eventsheet", "eventsheet_library"]

static var _class_index_cache: Dictionary = {}
static var _search_index_cache: Dictionary = {}
## The worker reading the search list, the library it is reading, and what it made. -1 when none is out.
static var _search_task: int = -1
static var _search_task_root: String = ""
static var _search_task_made: Array = []
## Set while stop_warm waits, so the worker gives up at its next pack.
static var _stop: bool = false


## True when the plugin carries a library: the folder and its `.gdignore` are both there.
static func exists(root: String = LIBRARY_ROOT) -> bool:
	return DirAccess.dir_exists_absolute(root) and FileAccess.file_exists(root.path_join(IGNORE_FILE))


## Every pack folder in the library, sorted by name.
static func folders(root: String = LIBRARY_ROOT) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(root):
		return out
	for entry: String in DirAccess.get_directories_at(root):
		if not entry.begins_with(".") and entry != HELPERS_FOLDER:
			out.append(entry)
	out.sort()
	return out


## Every library pack, described the way the project's own packs are (EventSheetPackCatalog), plus
## "tags" (its `@ace_tags`) and "state" - "project" when the project already holds a folder of that
## name, else "library".
static func packs(root: String = LIBRARY_ROOT, project_root: String = PROJECT_ROOT) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pack_dir: String in folders(root):
		var pack: Dictionary = EventSheetPackCatalog.describe(pack_dir, root)
		if pack.is_empty():
			continue
		pack["tags"] = tags_of(str(pack.get("path", "")))
		pack["data"] = is_data_script(str(pack.get("path", "")))
		pack["state"] = "project" if in_project(pack_dir, project_root, root) else "library"
		out.append(pack)
	return out


## The project's packs and the library's together, as the Behaviour library window lists them: every
## project pack marked "project", then every library pack the project does not hold, marked
## "library". A pack the project holds is always its own copy, never the library's.
static func combined(project_packs: Array[Dictionary], library_packs: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var held: Dictionary = {}
	for pack: Dictionary in project_packs:
		var own: Dictionary = pack.duplicate()
		own["state"] = "project"
		held[str(own.get("dir", ""))] = true
		out.append(own)
	for pack: Dictionary in library_packs:
		if held.has(str(pack.get("dir", ""))):
			continue
		var waiting: Dictionary = pack.duplicate()
		waiting["state"] = "library"
		out.append(waiting)
	return out


## True when the project holds a folder of this name. One that only has pictures of the library's in it does not
## count: the editor was closed before the scripts came.
static func in_project(pack_dir: String, project_root: String = PROJECT_ROOT, root: String = LIBRARY_ROOT) -> bool:
	var held: DirAccess = DirAccess.open(project_root.path_join(pack_dir)) if not pack_dir.is_empty() else null
	return held != null and (Array(held.get_files()).any(func(file: String) -> bool: return file.ends_with(".gd")) \
		or not load("res://addons/eventsheet/ace/pack_update.gd").is_unfinished(pack_dir, root, project_root))


## True for a pack whose script is data rather than a node - it extends an engine class that is not
## a Node (Resource, RefCounted). Such a pack is read by a sheet and arrives with the packs that
## need it, so it is never a kit's answer by itself.
static func is_data_script(script_path: String) -> bool:
	if script_path.is_empty() or not FileAccess.file_exists(script_path):
		return false
	var found: RegExMatch = RegEx.create_from_string("(?m)^extends\\s+([A-Za-z_][A-Za-z0-9_]*)").search(
		FileAccess.get_file_as_string(script_path))
	if found == null:
		return false
	var base: String = found.get_string(1)
	return ClassDB.class_exists(base) and base != "Node" and not ClassDB.is_parent_class(base, "Node")


## A pack's `@ace_tags`, read off its class header.
static func tags_of(script_path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if script_path.is_empty() or not FileAccess.file_exists(script_path):
		return out
	var header: String = EventSheetPackCatalog._class_header(FileAccess.get_file_as_string(script_path))
	var found: RegExMatch = RegEx.create_from_string("(?m)^\\s*#+\\s*@ace_tags\\(([^)]*)\\)").search(header)
	if found == null:
		return out
	for tag: String in found.get_string(1).split(","):
		if not tag.strip_edges().is_empty():
			out.append(tag.strip_edges())
	return out


# --- what a pack drags along -------------------------------------------------------------------


## Every entry a pack folder's scripts name in `## @ace_requires(...)`, in file order, once each, then
## `pack:folder` for every other pack whose files its `.tres` and `.tscn` files name.
static func requirement_entries(folder_path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var pattern: RegEx = RegEx.create_from_string("(?m)^\\s*#+\\s*@ace_requires\\(([^)]*)\\)")
	for script_path: String in _scripts_in(folder_path):
		for found: RegExMatch in pattern.search_all(FileAccess.get_file_as_string(script_path)):
			for entry: String in found.get_string(1).split(","):
				var said: String = entry.strip_edges().trim_prefix("\"").trim_suffix("\"")
				if not said.is_empty() and not out.has(said):
					out.append(said)
	var named: RegEx = RegEx.create_from_string("\"res://eventsheet_addons/([^/\"]+)/")
	for file_path: String in _scripts_in(folder_path, ["tres", "tscn"]):
		for found: RegExMatch in named.search_all(FileAccess.get_file_as_string(file_path)):
			if found.get_string(1) != folder_path.get_file() and not out.has("pack:" + found.get_string(1)):
				out.append("pack:" + found.get_string(1))
	return out


## class_name -> the library folder that declares it, for every script in every library folder.
## Read once per library per session: the library only changes when the plugin is updated.
static func class_index(root: String = LIBRARY_ROOT) -> Dictionary:
	if _class_index_cache.has(root):
		return _class_index_cache[root]
	var index: Dictionary = {}
	var pattern: RegEx = _class_line_pattern()
	for pack_dir: String in folders(root):
		for script_path: String in _scripts_in(root.path_join(pack_dir)):
			_note_declared(index, script_path, pack_dir, pattern)
	_class_index_cache[root] = index
	return index


## The same table, read a few scripts at a time: `after_script` is awaited after each one with how many
## have been read, so a caller that draws (the Project Doctor) can give the editor a frame between them.
## Opening a hundred and eighty files is a quarter of a second on a machine that checks each open.
static func class_index_in_turns(after_script: Callable, root: String = LIBRARY_ROOT) -> Dictionary:
	if _class_index_cache.has(root):
		return _class_index_cache[root]
	var index: Dictionary = {}
	var pattern: RegEx = _class_line_pattern()
	var read: int = 0
	for pack_dir: String in folders(root):
		for script_path: String in _scripts_in(root.path_join(pack_dir)):
			_note_declared(index, script_path, pack_dir, pattern)
			read += 1
			await after_script.call(read)
	_class_index_cache[root] = index
	return index


static func _class_line_pattern() -> RegEx:
	return RegEx.create_from_string("^class_name\\s+([A-Za-z_][A-Za-z0-9_]*)")


## Files the class a script declares under `pack_dir`, unless an earlier folder already holds that name.
static func _note_declared(index: Dictionary, script_path: String, pack_dir: String, line_pattern: RegEx) -> void:
	var declared: String = _declared_class(script_path, line_pattern)
	if not declared.is_empty() and not index.has(declared):
		index[declared] = pack_dir


## The class a script declares: the first line of it that starts `class_name`, or "". The declaration sits
## in the first lines of a script, so the file is read a line at a time and left as soon as it is found
## instead of being read whole - the library is some five megabytes and most of it is never needed.
static func _declared_class(script_path: String, line_pattern: RegEx) -> String:
	var file: FileAccess = FileAccess.open(script_path, FileAccess.READ)
	if file == null:
		return ""
	while not file.eof_reached():
		var line: String = file.get_line()
		if not line.begins_with("class_name"):
			continue
		var found: RegExMatch = line_pattern.search(line)
		if found != null:
			return found.get_string(1)
	return ""


## The library folders a pack needs, read from its own `requirement_entries` and theirs in turn - a
## class name is the folder declaring that class, `pack:folder` is that folder. An engine class or an
## `autoload:` entry is not a folder, so it brings nothing. The pack itself is not in the list.
static func needs(pack_dir: String, root: String = LIBRARY_ROOT) -> PackedStringArray:
	var index: Dictionary = class_index(root)
	var out: PackedStringArray = PackedStringArray()
	var queue: PackedStringArray = PackedStringArray([pack_dir])
	while not queue.is_empty():
		var current: String = queue[0]
		queue.remove_at(0)
		for entry: String in requirement_entries(root.path_join(current)):
			var folder: String = entry.trim_prefix("pack:").strip_edges() if entry.begins_with("pack:") else str(index.get(entry, ""))
			if folder.is_empty() or folder == pack_dir or out.has(folder):
				continue
			if not DirAccess.dir_exists_absolute(root.path_join(folder)):
				continue
			out.append(folder)
			queue.append(folder)
	return out


## The folders adding `pack_dir` copies in: the pack, then what it needs, leaving out every folder
## the project already holds - a folder that exists is never overwritten.
static func folders_to_add(pack_dir: String, root: String = LIBRARY_ROOT,
		project_root: String = PROJECT_ROOT) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var wanted: PackedStringArray = PackedStringArray([pack_dir])
	wanted.append_array(needs(pack_dir, root))
	for folder: String in wanted:
		if not in_project(folder, project_root, root) and not out.has(folder):
			out.append(folder)
	return out


# --- class name clashes ------------------------------------------------------------------------


## The most clashes a message lists by name; the rest are counted.
const CLASH_LINES_SHOWN := 5


## class_name -> the library script declaring it, for the scripts of the given library folders. A
## plain text read of each script's `class_name` line; no script is loaded.
static func declared_classes(wanted: PackedStringArray, root: String = LIBRARY_ROOT) -> Dictionary:
	var out: Dictionary = {}
	var pattern: RegEx = RegEx.create_from_string("(?m)^class_name\\s+([A-Za-z_][A-Za-z0-9_]*)")
	for folder: String in wanted:
		for script_path: String in _scripts_in(root.path_join(folder)):
			var found: RegExMatch = pattern.search(FileAccess.get_file_as_string(script_path))
			if found != null and not out.has(found.get_string(1)):
				out[found.get_string(1)] = {"folder": folder, "script": script_path}
	return out


## The names adding these library folders would bring that the project already uses, as
## {"name", "folder", "pack", "file"} - `pack` is the behaviour's display name, `file` being the project script that holds the name. Godot keeps one
## list of class names for the whole project and a second script with a name in it fails to parse, so
## the add must not happen. `class_list` is Godot's own list (`ProjectSettings.get_global_class_list()`
## by default); a class sitting in the folder a wanted pack would copy to is that pack's own earlier
## copy, not a clash.
static func clashes(wanted: PackedStringArray, root: String = LIBRARY_ROOT, project_root: String = PROJECT_ROOT,
		class_list: Array = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var held: Array = class_list if not class_list.is_empty() else ProjectSettings.get_global_class_list()
	var owners: Dictionary = {}
	for entry: Variant in held:
		if entry is Dictionary:
			var held_name: String = str((entry as Dictionary).get("class", ""))
			if not held_name.is_empty() and not owners.has(held_name):
				owners[held_name] = str((entry as Dictionary).get("path", ""))
	var declared: Dictionary = declared_classes(wanted, root)
	var names: Array = declared.keys()
	names.sort()
	for class_label: String in names:
		var file: String = str(owners.get(class_label, ""))
		var folder: String = str(declared[class_label]["folder"])
		if file.is_empty() or file.begins_with(project_root.path_join(folder) + "/") or file.begins_with(root + "/"):
			continue
		out.append({"name": class_label, "folder": folder, "pack": str(EventSheetPackCatalog.describe(folder, root).get("name", folder)), "file": file})
	return out


## What the Behaviour library says when an add would clash, in plain words. Empty when nothing clashes.
static func clash_message(found: Array[Dictionary]) -> String:
	if found.is_empty():
		return ""
	var lines: PackedStringArray = PackedStringArray(
		[EventSheetL10n.translate("Nothing was copied. Godot allows one class per name, and this project already has:")])
	for index: int in mini(found.size(), CLASH_LINES_SHOWN):
		var clash: Dictionary = found[index]
		lines.append(EventSheetL10n.translate("%s in %s - %s would bring a second one.") % [
			clash["name"], clash["file"], clash["pack"]])
	if found.size() > CLASH_LINES_SHOWN:
		lines.append(EventSheetL10n.translate("and %d more.") % (found.size() - CLASH_LINES_SHOWN))
	lines.append(EventSheetL10n.translate("Rename your class, or do not add this behaviour."))
	return "\n".join(lines)


# --- copying in and taking out -----------------------------------------------------------------


## Copies library folders into the project, one by one. A folder the project already holds is
## left exactly as it is and listed under "kept": the project's copy is the reader's, and an update
## of the plugin never reaches into it. Returns {"ok", "copied", "kept", "message"}.
##
## `scripts_later` copies everything but the scripts (and their `.uid`): the editor copies a pack in
## two steps, so the pictures a script's `@icon` names are imported before Godot registers the script
## and goes looking for them. `copy_scripts` is the second step.
static func copy_into_project(wanted: PackedStringArray, root: String = LIBRARY_ROOT,
		project_root: String = PROJECT_ROOT, scripts_later: bool = false) -> Dictionary:
	var copied: PackedStringArray = PackedStringArray()
	var kept: PackedStringArray = PackedStringArray()
	for folder: String in wanted:
		var source: String = root.path_join(folder)
		if not DirAccess.dir_exists_absolute(source):
			return {"ok": false, "copied": copied, "kept": kept,
				"message": EventSheetL10n.translate("%s is not in the library.") % folder}
		if in_project(folder, project_root, root):
			kept.append(folder)
			continue
		var error: Error = _copy_tree(source, project_root.path_join(folder), 1 if scripts_later else 0)
		if error != OK:
			# All or nothing: a half-copied folder would be "already in the project" on the next try,
			# and a folder that exists is never overwritten - so it would stay broken for good.
			var made: PackedStringArray = copied.duplicate()
			made.append(folder)
			take_back(made, project_root)
			return {"ok": false, "copied": PackedStringArray(), "kept": kept,
				"message": EventSheetL10n.translate("%s could not be copied into the project (%s).") % [folder, error_string(error)]}
		copied.append(folder)
	if not scripts_later:
		load(HELPERS_PATH).ensure_for_packs(copied, root, project_root)
	return {"ok": true, "copied": copied, "kept": kept, "message": ""}


## Takes back folders a copy made, after it failed part way. Only for folders the failed call
## created itself, which were not in the project before it ran: each is a copy of a library folder
## that still holds every file, so removing it loses nothing - and the trash would only fill with
## half-copies. A path that is not a folder (a file in the way of the copy) is never touched.
static func take_back(folders: PackedStringArray, project_root: String = PROJECT_ROOT) -> void:
	for folder: String in folders:
		if folder.is_empty() or folder.contains("/") or folder.contains("\\") or folder.begins_with("."):
			continue
		var path: String = project_root.path_join(folder)
		if DirAccess.dir_exists_absolute(path):
			_remove_tree(path)


static func _remove_tree(path: String) -> void:
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	for child: String in DirAccess.get_directories_at(path):
		# Of a link only the link goes, never what it leads to.
		if DirAccess.open(path).is_link(path.path_join(child)):
			DirAccess.remove_absolute(path.path_join(child))
		else:
			_remove_tree(path.path_join(child))
	DirAccess.remove_absolute(path)


## Sends one project folder to the system trash, where it can be restored from. Never deletes
## outright: when the trash refuses, the folder stays and the error says so.
static func send_to_trash(pack_dir: String, project_root: String = PROJECT_ROOT) -> Error:
	if pack_dir.is_empty() or pack_dir.contains("/") or pack_dir.contains("\\") or pack_dir.begins_with("."):
		return ERR_INVALID_PARAMETER
	var folder: String = project_root.path_join(pack_dir)
	if not DirAccess.dir_exists_absolute(folder):
		return ERR_DOES_NOT_EXIST
	return OS.move_to_trash(ProjectSettings.globalize_path(folder))


## The second step of a two-step copy: the scripts (and their `.uid`) of folders whose other files
## `copy_into_project(..., true)` already copied. On a failure every one of those folders is taken
## back (`take_back`), because the first step made them all.
static func copy_scripts(folders: PackedStringArray, root: String = LIBRARY_ROOT,
		project_root: String = PROJECT_ROOT) -> Error:
	for folder: String in folders:
		var error: Error = _copy_tree(root.path_join(folder), project_root.path_join(folder), 2)
		if error != OK:
			# The folders' other files came in with the first step; a pack without its scripts is no
			# pack, so the whole add is taken back.
			take_back(folders, project_root)
			return error
	load(HELPERS_PATH).ensure_for_packs(folders, root, project_root)
	return OK


## True for a file the second step of a two-step copy carries: a script, or a script's `.uid`.
static func is_script_file(file_name: String) -> bool:
	return file_name.get_extension() == "gd" or file_name.ends_with(".gd.uid")


## `part` 0 copies every file, 1 every file but the scripts, 2 only the scripts.
static func _copy_tree(source: String, destination: String, part: int = 0) -> Error:
	var made: Error = DirAccess.make_dir_recursive_absolute(destination)
	if made != OK:
		return made
	for file_name: String in DirAccess.get_files_at(source):
		if is_generated(file_name):
			continue
		if (part == 1 and is_script_file(file_name)) or (part == 2 and not is_script_file(file_name)):
			continue
		var copy_error: Error = DirAccess.copy_absolute(source.path_join(file_name), destination.path_join(file_name))
		if copy_error != OK:
			return copy_error
	for child: String in DirAccess.get_directories_at(source):
		var nested: Error = _copy_tree(source.path_join(child), destination.path_join(child), part)
		if nested != OK:
			return nested
	return OK


static func _scripts_in(folder_path: String, extensions: PackedStringArray = ["gd"]) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder_path):
		return out
	for file_name: String in DirAccess.get_files_at(folder_path):
		if extensions.has(file_name.get_extension()):
			out.append(folder_path.path_join(file_name))
	for child: String in DirAccess.get_directories_at(folder_path):
		out.append_array(_scripts_in(folder_path.path_join(child), extensions))
	out.sort()
	return out


# --- who uses a behaviour ----------------------------------------------------------------------


## The project's own files as lines, read once for every usage question asked of them: every
## `.gd`, `.tscn` and `.tres` under `scan_root`, leaving out `.godot`, this plugin's own folders under
## `addons/` and hidden folders. A user's own addon IS read, and so are the project's packs: one pack
## needing another is a use, and so is an addon that reaches for one.
static func usage_corpus(scan_root: String = "res://") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_collect_usage(scan_root, out)
	return out


static func _collect_usage(folder: String, out: Array[Dictionary]) -> void:
	for file_name: String in DirAccess.get_files_at(folder):
		if USAGE_EXTENSIONS.has(file_name.get_extension()):
			var path: String = folder.path_join(file_name)
			out.append({"path": path, "lines": FileAccess.get_file_as_string(path).split("\n")})
	for child: String in DirAccess.get_directories_at(folder):
		if child.begins_with(".") or (folder.get_file() == "addons" and OWN_ADDON_FOLDERS.has(child)):
			continue
		if FileAccess.file_exists(folder.path_join(child).path_join(IGNORE_FILE)):
			continue
		_collect_usage(folder.path_join(child), out)


## What a project file must say to be using a pack: the pack folder's own path, a class its scripts
## declare, or the node its rows reach (`$PlatformerMovement` - the name each row's template uses).
static func usage_pattern(pack_dir: String, project_root: String = PROJECT_ROOT) -> RegEx:
	var words: PackedStringArray = PackedStringArray()
	var class_pattern: RegEx = RegEx.create_from_string("(?m)^class_name\\s+([A-Za-z_][A-Za-z0-9_]*)")
	var node_pattern: RegEx = RegEx.create_from_string("@ace_codegen_template\\(\"[^\\n]*?\\$([A-Za-z_][A-Za-z0-9_]*)")
	for script_path: String in _scripts_in(project_root.path_join(pack_dir)):
		var source: String = FileAccess.get_file_as_string(script_path)
		var declared: RegExMatch = class_pattern.search(source)
		if declared != null and not words.has("\\b%s\\b" % declared.get_string(1)):
			words.append("\\b%s\\b" % declared.get_string(1))
		for reached: RegExMatch in node_pattern.search_all(source):
			var node_word: String = "[$%%]%s\\b" % reached.get_string(1)
			if not words.has(node_word):
				words.append(node_word)
	words.append(_escaped(project_root.get_file().path_join(pack_dir) + "/"))
	return RegEx.create_from_string("|".join(words))


## Every project file that uses a pack, as {"path", "rows"} - rows being the lines that mention it -
## sorted by path. The pack's own folder is not a user of itself.
static func users(pack_dir: String, corpus: Array[Dictionary], project_root: String = PROJECT_ROOT) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pattern: RegEx = usage_pattern(pack_dir, project_root)
	var own_folder: String = project_root.path_join(pack_dir) + "/"
	for entry: Dictionary in corpus:
		var path: String = str(entry.get("path", ""))
		if path.begins_with(own_folder):
			continue
		var rows: int = 0
		for line: String in entry.get("lines", PackedStringArray()):
			if pattern.search(line) != null:
				rows += 1
		if rows > 0:
			out.append({"path": path, "rows": rows})
	# An autoload is a use as well, and it lives in project.godot rather than in a file of the game.
	var autoload_folder: String = own_folder
	for path: String in EventSheetAutoloads.all().values():
		if path.begins_with(autoload_folder):
			out.append({"path": "res://project.godot", "rows": 1})
			break
	out.sort_custom(func(first: Dictionary, second: Dictionary) -> bool: return str(first["path"]) < str(second["path"]))
	return out


## The project's packs as the Tidy behaviours window lists them: {"dir", "name", "users", "in_library"}
## for each, used ones and unused alike, by folder name.
static func tidy_rows(project_packs: Array[Dictionary], corpus: Array[Dictionary],
		root: String = LIBRARY_ROOT, project_root: String = PROJECT_ROOT) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var library: PackedStringArray = folders(root)
	for pack: Dictionary in project_packs:
		var pack_dir: String = str(pack.get("dir", ""))
		out.append({"dir": pack_dir, "name": str(pack.get("name", pack_dir)),
			"users": users(pack_dir, corpus, project_root), "in_library": library.has(pack_dir)})
	# A pack only unused packs use is unused too, and so are two packs that only have each other.
	var unused: Array = out.map(func(row: Dictionary) -> String: return project_root.path_join(str(row["dir"])) + "/")
	var from_used: Callable = func(entry: Dictionary) -> bool:
		return not unused.any(func(folder: String) -> bool: return str(entry["path"]).begins_with(folder))
	var before: int = -1
	while before != unused.size():
		before = unused.size()
		for row: Dictionary in out:
			if (row["users"] as Array).any(from_used):
				unused.erase(project_root.path_join(str(row["dir"])) + "/")
	for row: Dictionary in out:
		row["users"] = (row["users"] as Array).filter(from_used)
	return out


## The line under a row in Tidy behaviours: "unused", or "used by player.gd, enemy.gd".
static func used_by_text(found_users: Array) -> String:
	if found_users.is_empty():
		return EventSheetL10n.translate("unused")
	var names: PackedStringArray = PackedStringArray()
	for entry: Dictionary in found_users:
		names.append(str(entry.get("path", "")).get_file())
	return EventSheetL10n.translate("used by %s") % ", ".join(names)


static func _escaped(text: String) -> String:
	var out: String = ""
	for character: String in text:
		out += ("\\" + character) if "\\^$.|?*+()[]{}".contains(character) else character
	return out


# --- kits: "What are you making?" ---------------------------------------------------------------


## The Welcome's kits, derived from the packs' own `@ace_tags`: one kit per tag that at least
## KIT_SMALLEST library packs carry, named by the tag exactly as written, listing those packs. A data
## pack (`is_data_script`) is never listed: it comes along with the packs that need it. Two
## tags carrying the very same packs make one kit (the first in name order names it). Largest first,
## then by name. Each kit is {"tag", "dirs", "names"}.
static func kits(library_packs: Array[Dictionary]) -> Array[Dictionary]:
	var by_tag: Dictionary = {}
	var names: Dictionary = {}
	for pack: Dictionary in library_packs:
		names[str(pack.get("dir", ""))] = str(pack.get("name", ""))
		if bool(pack.get("data", false)):
			continue
		for tag: String in pack.get("tags", PackedStringArray()):
			# A PackedStringArray is copied on read, so the grown list is written back.
			var tagged: PackedStringArray = by_tag.get(tag, PackedStringArray())
			tagged.append(str(pack.get("dir", "")))
			by_tag[tag] = tagged
	var tags: Array = by_tag.keys()
	tags.sort()
	var seen_sets: Dictionary = {}
	var out: Array[Dictionary] = []
	for tag: String in tags:
		var dirs: PackedStringArray = by_tag[tag]
		dirs.sort()
		var key: String = ",".join(dirs)
		if dirs.size() < KIT_SMALLEST or seen_sets.has(key):
			continue
		seen_sets[key] = true
		var listed: PackedStringArray = PackedStringArray()
		for pack_dir: String in dirs:
			listed.append(str(names.get(pack_dir, pack_dir)))
		out.append({"tag": tag, "dirs": dirs, "names": listed})
	out.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		var first_size: int = (first["dirs"] as PackedStringArray).size()
		var second_size: int = (second["dirs"] as PackedStringArray).size()
		return first_size > second_size or (first_size == second_size and str(first["tag"]) < str(second["tag"])))
	return out


## Every folder ticking these kits copies in: each kit's packs and what they need, once each, minus
## what the project already holds.
static func kit_folders(chosen: Array[Dictionary], root: String = LIBRARY_ROOT,
		project_root: String = PROJECT_ROOT) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for kit: Dictionary in chosen:
		for pack_dir: String in kit.get("dirs", PackedStringArray()):
			for folder: String in folders_to_add(pack_dir, root, project_root):
				if not out.has(folder):
					out.append(folder)
	return out


# --- the picker's empty search ------------------------------------------------------------------


## The library packs whose words match `query`, for a picker search that found nothing in the
## project: {"dir", "name", "said"} where "said" is the action, condition or expression name that
## matched (or the pack's pitch when its own name did). Packs the project holds are never offered.
## The words are the ones the picker searches: each member's `@ace_name`.
static func search(query: String, root: String = LIBRARY_ROOT, project_root: String = PROJECT_ROOT) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var needle: String = query.strip_edges().to_lower()
	if needle.is_empty() or not exists(root):
		return out
	for entry: Dictionary in _search_index(root):
		var pack_dir: String = str(entry.get("dir", ""))
		if DirAccess.dir_exists_absolute(project_root.path_join(pack_dir)):
			continue
		var said: String = ""
		for verb: String in entry.get("verbs", PackedStringArray()):
			if verb.to_lower().contains(needle):
				said = verb
				break
		if said.is_empty() and str(entry.get("name", "")).to_lower().contains(needle):
			said = str(entry.get("pitch", ""))
		if not said.is_empty() or str(entry.get("name", "")).to_lower().contains(needle):
			out.append({"dir": pack_dir, "name": str(entry.get("name", "")), "said": said})
	return out


## The library's packs the project does not hold, each with its members' names and kinds, for a search that
## ranks them itself: {"dir", "name", "pitch", "members": [[name, kind]], "is_3d" (it acts on a 3D node)}.
static func search_members(root: String = LIBRARY_ROOT, project_root: String = PROJECT_ROOT) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not exists(root):
		return out
	for entry: Dictionary in _search_index(root):
		if not DirAccess.dir_exists_absolute(project_root.path_join(str(entry.get("dir", "")))):
			out.append(entry)
	return out


## Reading the search list opens every script of the library, which takes seconds, so it is read on a worker
## thread. This starts that read once; `search_ready` says when a search will no longer stop for it.
static func warm_search(root: String = LIBRARY_ROOT) -> void:
	if _search_task >= 0 or _search_index_cache.has(root) or not exists(root):
		return
	_search_task_root = root
	# A static method with plain data bound, never a lambda: see _read_on_worker.
	_search_task = WorkerThreadPool.add_task(_read_on_worker.bind(root), false, "event sheet behaviour search list")


## The worker's side of `warm_search`. A lambda, or a bound script or object, is kept by a task nobody takes
## back until after the script language has shut down, and releasing it there takes the closing editor down.
static func _read_on_worker(root: String) -> void:
	_search_task_made = _read_search_index(root)


## True when `search` over this library answers at once.
static func search_ready(root: String = LIBRARY_ROOT) -> bool:
	if _search_task >= 0 and WorkerThreadPool.is_task_completed(_search_task):
		finish_warm()
	return _search_index_cache.has(root) or not exists(root)


## Waits for the worker and keeps what it read. Nothing to do when none is out.
static func finish_warm() -> void:
	if _search_task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_search_task)
	_search_index_cache[_search_task_root] = _search_task_made
	_search_task = -1
	_search_task_made = []


## For a teardown: asks the worker to stop between two packs, waits for it and keeps nothing it read. A task
## still running when the editor closes takes the process down, and nobody is left to use what it reads.
static func stop_warm() -> void:
	if _search_task < 0:
		return
	_stop = true
	WorkerThreadPool.wait_for_task_completion(_search_task)
	_stop = false
	_search_task = -1
	_search_task_made = []


static func _search_index(root: String) -> Array:
	if _search_task_root == root:
		finish_warm()
	if not _search_index_cache.has(root):
		_search_index_cache[root] = _read_search_index(root)
	return _search_index_cache[root]


## Plain file reads and nothing shared, so a worker thread may run it.
static func _read_search_index(root: String) -> Array:
	var index: Array = []
	var name_pattern: RegEx = RegEx.create_from_string("(?m)^\\s*#{1,2}\\s*@ace_name\\(\"([^\"]+)\"\\)")
	var host_pattern: RegEx = RegEx.create_from_string("(?m)^var host: \\w+3D\\b")
	# A member's kind is written in the same run of annotation lines, above its name.
	var kind_pattern: RegEx = RegEx.create_from_string(
		"(?m)^\\s*#{1,2}\\s*@ace_(action|condition|trigger|expression)\\b[^\\n]*\\n(?:\\s*#[^\\n]*\\n)*?\\s*#{1,2}\\s*@ace_name\\(\"([^\"]+)\"\\)")
	for pack_folder: String in folders(root):
		if _stop:
			break
		var pack: Dictionary = EventSheetPackCatalog.describe(pack_folder, root)
		if pack.is_empty():
			continue
		var verbs: PackedStringArray = PackedStringArray()
		var members: Array = []
		var is_3d: bool = str(pack.get("dir", "")).ends_with("_3d")
		for script_path: String in _scripts_in(root.path_join(str(pack.get("dir", "")))):
			var source: String = FileAccess.get_file_as_string(script_path)
			var body: String = source.substr(EventSheetPackCatalog._class_header(source).length())
			for found: RegExMatch in name_pattern.search_all(body):
				if not verbs.has(found.get_string(1)):
					verbs.append(found.get_string(1))
			for found: RegExMatch in kind_pattern.search_all(body):
				members.append([found.get_string(2), found.get_string(1)])
			is_3d = is_3d or host_pattern.search(body) != null
		index.append({"dir": str(pack.get("dir", "")), "name": str(pack.get("name", "")),
			"pitch": str(pack.get("pitch", "")), "verbs": verbs, "members": members, "is_3d": is_3d})
	return index


## Forgets what was read, for a test that rewrites a library under the same path.
static func forget() -> void:
	finish_warm()
	_class_index_cache.clear()
	_search_index_cache.clear()

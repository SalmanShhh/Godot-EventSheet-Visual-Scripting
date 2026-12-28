# Godot EventSheets - is Godot still reading the project's scripts for its help?
#
# An editor that finds no help cache of the project's scripts (`editor_script_doc_cache.res`: in a project's
# very first start, and after an editor that was not closed normally) reads every script on a thread of its
# own, which can take a minute or more. That thread walks the file list the editor holds. A scan of the
# project replaces the list, and in Godot 4.7 the editor then crashes. So nothing of the behaviour library asks
# for a scan before the thread is done.
#
# Godot does not say when that is. What can be seen is `read_by_godot.gd`: the thread goes through the folders
# in the order of the file list and leaves that script loaded. The scripts that come after it in the list get
# the time they need at the speed measured until then.
#
# DELIBERATELY NO `class_name`: the plugin reaches it by path at boot, where every class named is compiled.
@tool
extends RefCounted

const HELP_CACHE := "res://.godot/editor/editor_script_doc_cache.res"
const MARK := "res://addons/eventsheet/read_by_godot.gd"
## What Godot reads as it is. Anything else is imported, which only a scan of the project does.
const READ_AS_IS: PackedStringArray = ["gd", "tres", "res", "tscn", "scn", "cfg", "md", "json", "txt", "gdshader"]
## Added to the measured time, in milliseconds.
const SPARE := 3000
## How long to wait when the mark was read by the main thread, which says nothing about the other one.
const NO_MARK_WAIT := 120000
## And how long after the end of the first scan at least: the reading goes on past it, however long it took.
const NO_MARK_AFTER_SCAN := 60000
## After this long the wait ends whatever was seen, so it can never go on for good.
const GIVE_UP := 600000

## When the plugin started, in milliseconds since the editor did; -1 before that.
static var _began: int = -1
static var _reading: bool = false
## True when Godot had never listed this project's files: the main thread then reads every script itself
## before the first scan ends.
static var _first_start: bool = false
static var _scan_ended: int = -1
## What the last `tell` returned, for a status line built right after it.
static var later: String = ""
## The scripts Godot reads before the mark and after it, counted once.
static var _counts: Array[int] = []


## Called once by the plugin when it starts, while Godot's help cache of the last session is still there.
## A plugin switched on later, in an editor that is up, finds no first scan and waits for nothing.
static func begin() -> void:
	if _began >= 0:
		return
	_began = Time.get_ticks_msec()
	_reading = EditorInterface.get_resource_filesystem().is_scanning() and not FileAccess.file_exists(HELP_CACHE)
	_first_start = not Array(DirAccess.get_files_at(HELP_CACHE.get_base_dir())).any(
		func(file_name: String) -> bool: return file_name.begins_with("filesystem_cache"))
	if _reading:
		_note_scan_end()


## The end of the first scan, noted when it happens: the first question may come much later, and a wait counted
## from that would start over.
static func _note_scan_end() -> void:
	while EditorInterface.get_resource_filesystem().is_scanning():
		await EditorInterface.get_base_control().get_tree().process_frame
	if _scan_ended < 0:
		_scan_ended = Time.get_ticks_msec()


## True while a scan of the project could crash Godot.
static func is_reading() -> bool:
	if not _reading:
		return false
	var files: EditorFileSystem = EditorInterface.get_resource_filesystem()
	var now: int = Time.get_ticks_msec()
	if _scan_ended < 0:
		if files.is_scanning():
			return true
		_scan_ended = now
	if _counts.is_empty():
		_counts = [0, 0]
		count_scripts(files.get_filesystem(), _counts)
	var mark: GDScript = load(MARK) as GDScript if ResourceLoader.has_cached(MARK) else null
	_reading = now < done_at(_began, _scan_ended, mark.seen_at if mark != null else -1,
		mark != null and mark.by_main_thread, _first_start, _counts)
	return _reading


## When the reading is over, in the same milliseconds as `began`. `seen_at` is when the mark was read, -1 for
## not yet; `counts` the scripts before the mark and after it.
static func done_at(began: int, scan_ended: int, seen_at: int, by_main_thread: bool, first_start: bool, counts: Array[int]) -> int:
	if seen_at < 0:
		return began + GIVE_UP
	if by_main_thread and not first_start:
		return maxi(began + NO_MARK_WAIT, scan_ended + NO_MARK_AFTER_SCAN)
	var rest: int = (seen_at - began) * counts[1] / maxi(counts[0], 1)
	return mini(maxi(scan_ended, seen_at + rest) + SPARE, began + GIVE_UP)


## Counts the scripts of `folder` in the order Godot reads them (folders first, then files): `counts` holds
## those up to the mark and those after it.
static func count_scripts(folder: EditorFileSystemDirectory, counts: Array[int], passed: bool = false) -> bool:
	for index: int in range(folder.get_subdir_count()):
		passed = count_scripts(folder.get_subdir(index), counts, passed)
	for index: int in range(folder.get_file_count()):
		if str(folder.get_file_type(index)).ends_with("Script"):
			counts[1 if passed else 0] += 1
			passed = passed or folder.get_file_path(index) == MARK
	return passed


## Waits until the reading is over; at once in every other session. A coroutine: await it.
static func over() -> void:
	while is_reading():
		await EditorInterface.get_base_control().get_tree().process_frame


## Asks Godot to look for new files, as soon as that is safe.
static func scan_when_over() -> void:
	await over()
	EditorInterface.get_resource_filesystem().scan()


## Tells Godot about files just written or deleted the way its own docks do, one by one. A new folder, or a
## file Godot imports, is only found by a scan of the project, which waits until that is safe. Returns what the
## status line adds when the files show up later, "" when nothing has to wait.
static func tell(paths: PackedStringArray) -> String:
	later = ""
	if not Engine.is_editor_hint():
		return ""
	var files: EditorFileSystem = EditorInterface.get_resource_filesystem()
	var scan_needed: bool = false
	for path: String in paths:
		if takes_one_by_one(path, files.get_filesystem_path(path.get_base_dir()) != null):
			files.update_file(path)
		else:
			scan_needed = true
	if not scan_needed:
		return ""
	later = tail()
	scan_when_over()
	return later


## Reads open scenes again from disk with their scripts as they are on disk now, which a scan would do.
static func reread(scenes: PackedStringArray) -> void:
	for scene: String in scenes:
		for dependency: String in ResourceLoader.get_dependencies(scene):
			var path: String = dependency.get_slice("::", 2) if dependency.contains("::") else dependency
			if path.ends_with(".gd") and ResourceLoader.has_cached(path):
				var script: GDScript = load(path) as GDScript
				var source: String = FileAccess.get_file_as_string(path)
				if script != null and script.source_code != source:
					script.source_code = source
					script.reload(true)
		EditorInterface.reload_scene_from_path.call_deferred(scene)


## True for a file Godot takes in when told of it alone: in a folder it lists, and not one it imports.
static func takes_one_by_one(path: String, folder_listed: bool) -> bool:
	return folder_listed and READ_AS_IS.has(path.get_extension().to_lower())


## What a status line adds after a scan was asked for: nothing, unless it has to wait.
static func tail() -> String:
	return " " + waiting_words() if is_reading() else ""


## The one sentence for a person who would otherwise wonder why nothing has happened yet.
static func waiting_words() -> String:
	return load("res://addons/eventsheet/editor/l10n.gd").translate("Godot is still reading the project. This goes on by itself when it is done.")

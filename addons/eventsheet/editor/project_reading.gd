# Godot EventSheets - is Godot still reading the project's scripts for its help?
#
# An editor that finds no help cache of the project's scripts (`editor_script_doc_cache.res`: in a project's
# very first start, and after an editor that was not closed normally) reads every script on a thread of its
# own, which can take a minute or more. That thread walks the file list the editor holds. A scan of the
# project replaces the list, and in Godot 4.7 the editor then crashes. So nothing of the behaviour library asks
# for a scan before the thread is done.
#
# Godot does not say when that is, but it keeps every script it has read loaded, one that does not parse too.
# So the reading is over when every script the editor lists is loaded, whichever thread read it. A script counts
# as loaded once it has been read to the end, with everything it preloads (one that another script names by type
# can count a moment before that). The ten seconds waited after the last one are a margin.
#
# DELIBERATELY NO `class_name`: the plugin reaches it by path at boot, where every class named is compiled.
@tool
extends RefCounted

const HELP_CACHE := "res://.godot/editor/editor_script_doc_cache.res"
## What Godot reads as it is. Anything else is imported, which only a scan of the project does.
const READ_AS_IS: PackedStringArray = ["gd", "tres", "res", "tscn", "scn", "cfg", "md", "json", "txt", "gdshader"]
## Seconds between two looks at which scripts are still to come.
const LOOK := 0.5
## Looks after the last script was seen: ten seconds. Looks and not time, so that a stretch in which the editor is
## stuck counts as one look and cannot use up a wait by itself.
const LOOKS_AFTER_LAST := 20
## Looks without any script more while some are missing, a minute: those are not going to be read (a script in
## a language that lets go of what it has read), so the wait can never go on for good.
const LOOKS_WITHOUT_MORE := 120

static var _begun: bool = false
static var _reading: bool = false
## What the last `tell` returned, for a status line built right after it.
static var later: String = ""


## Called once by the plugin when it starts, while Godot's help cache of the last session is still there.
## A plugin switched on later, in an editor that is up, finds no first scan and waits for nothing.
static func begin() -> void:
	if _begun:
		return
	_begun = true
	_reading = EditorInterface.get_resource_filesystem().is_scanning() and not FileAccess.file_exists(HELP_CACHE)
	if _reading:
		_watch()


## Looks every half second which scripts are not loaded yet, from the end of the first scan on: only then does the
## editor hold the list of files.
static func _watch() -> void:
	var tree: SceneTree = EditorInterface.get_base_control().get_tree()
	var files: EditorFileSystem = EditorInterface.get_resource_filesystem()
	while files.is_scanning():
		await tree.process_frame
	var missing: Array[String] = []
	list_scripts(files.get_filesystem(), missing)
	var looks: int = 0
	while not is_over(missing.size(), looks):
		await tree.create_timer(LOOK).timeout
		var before: int = missing.size()
		missing = missing.filter(func(path: String) -> bool: return not ResourceLoader.has_cached(path))
		looks = looks + 1 if missing.size() == before else 0
	_reading = false


## True while a scan of the project could crash Godot.
static func is_reading() -> bool:
	return _reading


## Whether the reading is over, with `missing` scripts not loaded and that number unchanged for `looks` looks.
static func is_over(missing: int, looks: int) -> bool:
	return looks >= (LOOKS_AFTER_LAST if missing == 0 else LOOKS_WITHOUT_MORE)


## Adds the path of every script in `folder` and below it to `paths`.
static func list_scripts(folder: EditorFileSystemDirectory, paths: Array[String]) -> void:
	for index: int in range(folder.get_subdir_count()):
		list_scripts(folder.get_subdir(index), paths)
	for index: int in range(folder.get_file_count()):
		if str(folder.get_file_type(index)).ends_with("Script"):
			paths.append(folder.get_file_path(index))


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
	var seen: Dictionary = {}
	for scene: String in scenes:
		_reload_scripts(scene, seen)
		EditorInterface.reload_scene_from_path.call_deferred(scene)


## Reloads every loaded script `path` stands on, through the scenes and resources it instances and the
## scripts its scripts stand on, each one after what it stands on.
static func _reload_scripts(path: String, seen: Dictionary) -> void:
	for dependency: String in ResourceLoader.get_dependencies(path):
		var at: String = dependency.get_slice("::", 2) if dependency.contains("::") else dependency
		if seen.has(at):
			continue
		seen[at] = true
		_reload_scripts(at, seen)
		if at.ends_with(".gd") and ResourceLoader.has_cached(at):
			var script: GDScript = load(at) as GDScript
			var source: String = FileAccess.get_file_as_string(at)
			if script != null and script.source_code != source:
				script.source_code = source
				script.reload(true)


## True for a file Godot takes in when told of it alone: in a folder it lists, and not one it imports.
static func takes_one_by_one(path: String, folder_listed: bool) -> bool:
	return folder_listed and READ_AS_IS.has(path.get_extension().to_lower())


## What a status line adds after a scan was asked for: nothing, unless it has to wait.
static func tail() -> String:
	return " " + waiting_words() if is_reading() else ""


## The one sentence for a person who would otherwise wonder why nothing has happened yet.
static func waiting_words() -> String:
	return load("res://addons/eventsheet/editor/l10n.gd").translate("Godot is still reading the project. This goes on by itself when it is done.")

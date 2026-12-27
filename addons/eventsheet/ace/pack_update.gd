@tool
extends RefCounted

# Updating behaviours that are already in the project.
#
# A behaviour is copied into the project once and is the project's own from then on, so a newer version of
# the plugin leaves an older copy where it is. This file finds the copies that differ from the library and
# puts the library's version in, together with what that version needs. It is loaded by path, only when
# somebody asks, and it never starts by itself.
#
# WHAT IS COMPARED. The files the library ships, by what they say: a different line ending is no
# difference, and `.uid` and `.import` files are never compared, because Godot writes those itself. Whether
# a file differs because an older version wrote it or because somebody changed it cannot be told apart, so
# every one that will be replaced is named (`plan`).
#
# WHAT STAYS. Everything in the folder the library does not ship, and the project's own `.uid` and `.import`
# files: scenes name a script by the id in its `.uid`. A script an older version shipped and the newer one
# has not is such a file too, so a scene that uses it keeps it. Only when the newer version declares the
# same class in another file is there no way to have both, and then nothing is updated.
#
# THE ORDER OF STEPS. Whatever goes wrong, a folder is the old one or the new one, never a mixture:
#   1. `prepare` builds every new folder beside the packs, in a hidden folder Godot does not read, with a copy
#      of every old one, and reads each file back. The project is not touched.
#   2. `swap` first moves each old folder away and back, so one that is in use stops the update here.
#   3. Then one after another the old folder goes to the system trash and the new one is moved into its
#      place. A step that fails puts the old folders back, those already replaced as well.
#   4. The hidden folder is removed, but never while it holds the only copy of something: what was in the project
#      has to be there again, or in the trash. When it is still there at the next start, the editor was closed
#      half way or a folder could not be put back, and `recover` puts back what is missing.
#
# LINKS. A folder with a link in it is not updated: the link would be replaced by a copy. Nothing here walks into
# a link to remove files, so what a link leads to is never touched.
#
# Every function takes the library and project folders as parameters with the real ones as defaults, so a
# test hands it folders of its own, and a stand-in for the trash.

const LIBRARY := preload("res://addons/eventsheet/ace/pack_library.gd")
## Where the new folders are made and the old ones copied. Beside the packs, so moving a folder from here is
## one rename on the same disk; Godot reads no folder whose name starts with a dot.
const STAGE := ".eventsheet_update"
## The files compared by what they say, whatever their line endings. Any other file is compared byte for byte.
const TEXT_EXTENSIONS: PackedStringArray = ["gd", "tres", "tscn", "gdshader", "gdshaderinc", "glsl", "svg", "csv", "txt", "md", "json", "cfg"]
## Runs a piece of work on a thread while the editor draws, and is stopped with the editor.
const BACKGROUND_PATH := "res://addons/eventforge/doctor_background.gd"


# --- which copies differ ---------------------------------------------------------------------------


## Every behaviour whose copy in the project differs from the library's: folder -> {"changed", "missing"},
## paths inside the folder. Loose helper scripts are listed under LIBRARY.HELPERS_FOLDER. A folder that only
## shares its name with a behaviour is the project's own and is not listed. Plain file reads, some hundreds
## of them: an editor asks `differing_in_background`.
static func differing(root: String = LIBRARY.LIBRARY_ROOT, project_root: String = LIBRARY.PROJECT_ROOT) -> Dictionary:
	var out: Dictionary = {}
	for folder: String in LIBRARY.folders(root):
		if LIBRARY.in_project(folder, project_root, root) and is_librarys(folder, root, project_root):
			var found: Dictionary = differences(folder, root, project_root)
			if not found["changed"].is_empty() or not found["missing"].is_empty():
				out[folder] = found
	var helpers: PackedStringArray = PackedStringArray()
	for file_name: String in _files_in(root.path_join(LIBRARY.HELPERS_FOLDER)):
		if not _is_godots(file_name) and FileAccess.file_exists(project_root.path_join(file_name)) \
				and is_librarys(file_name, root, project_root) \
				and not same_file(_library_path(file_name, root), project_root.path_join(file_name)):
			helpers.append(file_name)
	if not helpers.is_empty():
		out[LIBRARY.HELPERS_FOLDER] = {"changed": helpers, "missing": PackedStringArray()}
	return out


## `differing` read on a worker thread, so the editor keeps drawing. A coroutine: await it.
static func differing_in_background(tree: SceneTree) -> Dictionary:
	return await load(BACKGROUND_PATH).run_work(func() -> Dictionary: return differing(), tree)


## `offers` read on a worker thread, for a window that lists the updates. A coroutine: await it.
static func offers_in_background(tree: SceneTree) -> Dictionary:
	var classes: Array = ProjectSettings.get_global_class_list()
	return await load(BACKGROUND_PATH).run_work(func() -> Dictionary: return offers(LIBRARY.LIBRARY_ROOT, LIBRARY.PROJECT_ROOT, classes), tree)


## `plan`'s answer for each entry of `differing`, by itself.
static func offers(root: String = LIBRARY.LIBRARY_ROOT, project_root: String = LIBRARY.PROJECT_ROOT, class_list: Array = []) -> Dictionary:
	var out: Dictionary = {}
	for folder: String in differing(root, project_root):
		out[folder] = plan(PackedStringArray([folder]), root, project_root, class_list)
	return out


## The shipped files of one folder the project holds another version of ("changed") or not at all ("missing").
static func differences(folder: String, root: String = LIBRARY.LIBRARY_ROOT, project_root: String = LIBRARY.PROJECT_ROOT) -> Dictionary:
	var changed: PackedStringArray = PackedStringArray()
	var missing: PackedStringArray = PackedStringArray()
	for relative: String in _files_in(root.path_join(folder)):
		var held: String = project_root.path_join(folder).path_join(relative)
		if _is_godots(relative):
			continue
		if not FileAccess.file_exists(held):
			missing.append(relative)
		elif not same_file(root.path_join(folder).path_join(relative), held):
			changed.append(relative)
	return {"changed": changed, "missing": missing}


## True when two files say the same.
static func same_file(first: String, second: String) -> bool:
	var one: PackedByteArray = FileAccess.get_file_as_bytes(first)
	var other: PackedByteArray = FileAccess.get_file_as_bytes(second)
	if one == other:
		return true
	return TEXT_EXTENSIONS.has(first.get_extension()) \
		and one.get_string_from_utf8().replace("\r\n", "\n") == other.get_string_from_utf8().replace("\r\n", "\n")


## True when what the project holds under this name came from the library: one of the library's scripts is
## there, in the same place, declaring the same class. `item` is a folder, or the file name of a loose helper.
static func is_librarys(item: String, root: String = LIBRARY.LIBRARY_ROOT, project_root: String = LIBRARY.PROJECT_ROOT) -> bool:
	var source: String = _library_path(item, root)
	var scripts: PackedStringArray = PackedStringArray([source]) if FileAccess.file_exists(source) else LIBRARY._scripts_in(source)
	for script_path: String in scripts:
		var held: String = project_root.path_join(item) + script_path.trim_prefix(source)
		if FileAccess.file_exists(held) and _class_in(held) == _class_in(script_path):
			return true
	return false


## True for a folder an add or an update left when the editor was closed in it: the pictures come first, so it has
## no script, and nothing the library does not ship. There is nothing in it to keep, and it is no behaviour yet.
static func is_unfinished(folder: String, root: String = LIBRARY.LIBRARY_ROOT, project_root: String = LIBRARY.PROJECT_ROOT) -> bool:
	var held: String = project_root.path_join(folder)
	if not DirAccess.dir_exists_absolute(held) or not DirAccess.dir_exists_absolute(root.path_join(folder)) \
			or _is_link(held) or not _link_in(held).is_empty():
		return false
	for relative: String in _files_in(held):
		if relative.get_extension() == "gd":
			return false
		if not _is_godots(relative) and not LIBRARY.is_generated(relative) \
				and not (FileAccess.file_exists(root.path_join(folder).path_join(relative))
				and same_file(root.path_join(folder).path_join(relative), held.path_join(relative))):
			return false
	return true


# --- what an update does ---------------------------------------------------------------------------


## What updating these behaviours does, before anything is touched. LIBRARY.HELPERS_FOLDER among `wanted`
## asks for every loose helper that differs. Returns:
##   "items"    the folders and loose helper files that are put in, what others need first;
##   "added"    those of them the project does not hold yet;
##   "replaced" every file that is replaced, as a path under eventsheet_addons/;
##   "message"  why it cannot be done, in plain words, and "" when it can.
## `class_list` is Godot's own list of classes unless a test hands in one.
static func plan(wanted: PackedStringArray, root: String = LIBRARY.LIBRARY_ROOT, project_root: String = LIBRARY.PROJECT_ROOT,
		class_list: Array = []) -> Dictionary:
	var folders: PackedStringArray = PackedStringArray()
	for folder: String in wanted:
		if folder == LIBRARY.HELPERS_FOLDER:
			continue
		var along: PackedStringArray = LIBRARY.needs(folder, root)
		along.reverse()
		along.append(folder)
		for each: String in along:
			if not folders.has(each):
				folders.append(each)
	var asked: PackedStringArray = load(LIBRARY.HELPERS_PATH).files_for_packs(folders, root) if not folders.is_empty() else PackedStringArray()
	if wanted.has(LIBRARY.HELPERS_FOLDER):
		for file_name: String in LIBRARY._scripts_in(root.path_join(LIBRARY.HELPERS_FOLDER)):
			if FileAccess.file_exists(project_root.path_join(file_name.get_file())) and not asked.has(file_name.get_file()):
				asked.append(file_name.get_file())
	asked.append_array(folders)
	var out: Dictionary = {"items": PackedStringArray(), "added": PackedStringArray(), "replaced": PackedStringArray(), "message": ""}
	for item: String in asked:
		var held: String = project_root.path_join(item)
		if not _is_there(held) or is_unfinished(item, root, project_root):
			out["added"].append(item)
			out["items"].append(item)
			continue
		if _is_link(held) or not is_librarys(item, root, project_root):
			out["message"] = EventSheetL10n.translate("Nothing was updated: %s is this project's own, not a copy from the library.") % held
			return out
		var found: Dictionary = differences(item, root, project_root) if DirAccess.dir_exists_absolute(held) \
			else {"changed": [] if same_file(_library_path(item, root), held) else [""], "missing": []}
		for relative: String in found["changed"]:
			out["replaced"].append(item.path_join(relative) if not relative.is_empty() else item)
		if not found["changed"].is_empty() or not found["missing"].is_empty():
			out["items"].append(item)
			var link: String = _link_in(held)
			if not link.is_empty():
				out["message"] = EventSheetL10n.translate("Nothing was updated: %s is a link to another place, and an update would put a copy there instead.") % link
				return out
	out["message"] = _clash(out["items"], root, project_root, class_list)
	if str(out["message"]).is_empty():
		out["message"] = _waiting_words(project_root)
	# Windows has no recycle bin for a network path, and says that the trash took what it deleted.
	if str(out["message"]).is_empty() and out["items"].size() > out["added"].size() \
			and ProjectSettings.globalize_path(project_root).begins_with("//"):
		out["message"] = EventSheetL10n.translate("Nothing was updated: this project is on a network drive, where the old files would be deleted permanently instead of going to the system trash.")
	return out


## The one sentence for a class name an update would bring a second time, "" when there is none: Godot keeps
## one list of class names, and a second script with a name in it does not run.
static func _clash(items: PackedStringArray, root: String, project_root: String, class_list: Array) -> String:
	var owners: Dictionary = {}
	for entry: Dictionary in class_list if not class_list.is_empty() else ProjectSettings.get_global_class_list():
		owners[str(entry.get("class", ""))] = [str(entry.get("path", ""))]
	var brought: Dictionary = {}
	for item: String in items:
		var source: String = _library_path(item, root)
		for script_path: String in ([source] if FileAccess.file_exists(source) else LIBRARY._scripts_in(source)):
			brought[project_root.path_join(item) + script_path.trim_prefix(source)] = _class_in(script_path)
		# Read from the disk as well: a script that was only just added is not in Godot's list yet.
		for script_path: String in LIBRARY._scripts_in(project_root.path_join(item)):
			owners.get_or_add(_class_in(script_path), []).append(script_path)
	for target: String in brought:
		for owner: String in owners.get(brought[target], []) if not str(brought[target]).is_empty() else []:
			if owner != target and not brought.has(owner) and FileAccess.file_exists(owner):
				return EventSheetL10n.translate("Nothing was updated. Godot allows one class per name, and %s already has the class %s.") % [owner, brought[target]]
	return ""


## Updates these behaviours, start to finish, and says what it did: `plan`'s answer with "ok" and, when a
## step failed, its "message". `trash` takes a path and returns an Error; without one it is the system trash.
## The editor runs the same steps with an import between them (behaviour_library_flow.gd).
static func update(wanted: PackedStringArray, root: String = LIBRARY.LIBRARY_ROOT, project_root: String = LIBRARY.PROJECT_ROOT,
		trash: Callable = Callable(), class_list: Array = []) -> Dictionary:
	recover(project_root)
	var planned: Dictionary = plan(wanted, root, project_root, class_list)
	if str(planned["message"]).is_empty():
		planned["message"] = prepare(planned, root, project_root)
	if str(planned["message"]).is_empty():
		planned["message"] = swap(planned, project_root, trash)
	planned["ok"] = str(planned["message"]).is_empty()
	return planned


## Copies in the pictures and tables the project does not hold yet, and nothing else, so Godot has imported them
## before the scripts that name them arrive. Returns the paths it wrote, for `take_out` when the update stops.
static func bring_pictures(planned: Dictionary, root: String = LIBRARY.LIBRARY_ROOT, project_root: String = LIBRARY.PROJECT_ROOT) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for item: String in planned["items"]:
		for relative: String in _files_in(_library_path(item, root)):
			var target: String = project_root.path_join(item).path_join(relative)
			var picture: String = target.trim_suffix(".import")
			if not ["svg", "png", "csv", "glsl", "wav", "ogg", "ttf"].has(picture.get_extension()) or FileAccess.file_exists(target):
				continue
			if target != picture and not out.has(picture):
				continue
			DirAccess.make_dir_recursive_absolute(target.get_base_dir())
			if DirAccess.copy_absolute(_library_path(item, root).path_join(relative), target) == OK:
				out.append(target)
	return out


## Takes out what `bring_pictures` wrote, with the imports Godot made of it.
static func take_out(paths: PackedStringArray, planned: Dictionary, project_root: String = LIBRARY.PROJECT_ROOT) -> void:
	for path: String in paths:
		for each: String in [path, path + ".import"]:
			if FileAccess.file_exists(each):
				DirAccess.remove_absolute(each)
	for item: String in planned["added"]:
		if DirAccess.dir_exists_absolute(project_root.path_join(item)) and _files_in(project_root.path_join(item)).is_empty():
			_remove_stage(project_root.path_join(item))


## Step 1: every new folder and a copy of every old one, made in the hidden folder and read back. The project
## itself is not touched. Returns why it failed, "" when everything is ready.
static func prepare(planned: Dictionary, root: String = LIBRARY.LIBRARY_ROOT, project_root: String = LIBRARY.PROJECT_ROOT) -> String:
	var stage: String = project_root.path_join(STAGE)
	# `recover` ran before this. What it could not clear away would end up among the new files.
	if DirAccess.dir_exists_absolute(stage):
		return _failed_words(stage)
	for item: String in planned["items"]:
		var held: String = project_root.path_join(item)
		var made: String = stage.path_join("new").path_join(item)
		var source: String = _library_path(item, root)
		var failed: String = _copy(held, stage.path_join("copies").path_join(item))
		if failed.is_empty():
			failed = _copy(held, made)
		if failed.is_empty():
			failed = _copy(source, made, true)
		if not failed.is_empty():
			_remove_stage(stage)
			return _failed_words(failed)
	return ""


## Steps 2 to 4: puts the prepared folders into the project. Nothing else runs in between, so the editor sees
## the old folders or the new ones. Returns why it failed, "" when everything is in.
static func swap(planned: Dictionary, project_root: String = LIBRARY.PROJECT_ROOT, trash: Callable = Callable()) -> String:
	var stage: String = project_root.path_join(STAGE)
	var to_trash: Callable = trash if trash.is_valid() else func(path: String) -> Error:
		return OS.move_to_trash(ProjectSettings.globalize_path(path))
	DirAccess.make_dir_recursive_absolute(stage.path_join("moved"))
	for item: String in planned["items"]:
		var held: String = project_root.path_join(item)
		var away: String = stage.path_join("moved").path_join(item)
		if _is_there(held) and (DirAccess.rename_absolute(held, away) != OK or DirAccess.rename_absolute(away, held) != OK):
			return _stopped(held, project_root)
	# Until here the project was untouched, and the copies are worth nothing. From here on they are what is put back.
	if DirAccess.dir_exists_absolute(stage.path_join("copies")) \
			and DirAccess.rename_absolute(stage.path_join("copies"), stage.path_join("old")) != OK:
		return _stopped(stage, project_root)
	var begun: PackedStringArray = PackedStringArray()
	for item: String in planned["items"]:
		var held: String = project_root.path_join(item)
		var trashed: Error = OK
		begun.append(item)
		if _is_there(held):
			# A folder the project did not hold before has nothing in it but the pictures that came first.
			if planned["added"].has(item):
				DirAccess.make_dir_recursive_absolute(stage.path_join("pictures"))
				DirAccess.rename_absolute(held, stage.path_join("pictures").path_join(item))
			else:
				trashed = to_trash.call(held)
				if trashed == OK and not _is_there(held):
					_mark_safe(stage.path_join("old").path_join(item))
		if trashed != OK or _is_there(held) or DirAccess.rename_absolute(stage.path_join("new").path_join(item), held) != OK:
			for each: String in begun:
				_put_back(each, planned["added"].has(each), project_root)
			return _stopped(held, project_root)
		# A loose helper is one file, and its `.uid` lies beside it. The project's own stays.
		if FileAccess.file_exists(stage.path_join("new").path_join(item) + ".uid") and not FileAccess.file_exists(held + ".uid"):
			DirAccess.rename_absolute(stage.path_join("new").path_join(item) + ".uid", held + ".uid")
	_remove_stage(stage)
	return ""


## Takes a folder (or helper) an update had begun to replace out of the way, so `recover` puts the old one there.
## One that cannot be moved, because a file in it is in use, gets the old files written back one by one.
static func _put_back(item: String, was_added: bool, project_root: String) -> void:
	var stage: String = project_root.path_join(STAGE)
	var held: String = project_root.path_join(item)
	var kept: String = stage.path_join("old").path_join(item)
	DirAccess.make_dir_recursive_absolute(stage.path_join("undone"))
	if FileAccess.file_exists(_safe_mark(kept)):
		DirAccess.remove_absolute(_safe_mark(kept))
	if _is_there(held):
		DirAccess.rename_absolute(held, stage.path_join("undone").path_join(item))
	if was_added and FileAccess.file_exists(held + ".uid"):
		DirAccess.remove_absolute(held + ".uid")
	if not was_added and _is_there(held):
		_restore(kept, held)


## Ends an update that failed at `path`: puts back what is missing, and says what happened.
static func _stopped(path: String, project_root: String) -> String:
	recover(project_root)
	var waiting: String = _waiting_words(project_root)
	return waiting if not waiting.is_empty() else _failed_words(path)


## Clears up after an update that did not end: a folder that is missing from the project gets its old copy back.
## Returns the names it put back. What it cannot put back stays in the hidden folder, and the next start of the
## editor tries again. Costs one look at the disk when there is nothing.
static func recover(project_root: String = LIBRARY.PROJECT_ROOT) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var stage: String = project_root.path_join(STAGE)
	if not DirAccess.dir_exists_absolute(stage):
		return out
	for kept: String in _kept_in(stage):
		var held: String = project_root.path_join(kept.get_file())
		if not _is_there(held):
			if _restore(kept, held):
				out.append(kept.get_file())
				_mark_safe(kept)
			elif FileAccess.file_exists(_safe_mark(kept)):
				DirAccess.remove_absolute(_safe_mark(kept))
		elif _holds(held, kept):
			_mark_safe(kept)
	var waiting: String = _waiting_words(project_root)
	if waiting.is_empty():
		_remove_stage(stage)
	else:
		push_warning(waiting)
	return out


# --- what the hidden folder still holds ------------------------------------------------------------


## The folders and files in the hidden folder that came out of the project, those moved away first.
static func _kept_in(stage: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for place: String in [stage.path_join("moved"), stage.path_join("old")]:
		for item: String in _names_in(place, true) + _names_in(place, false):
			out.append(place.path_join(item))
	return out


## An empty file beside "old" or "moved" says that what is kept there is in the trash or in the project again.
static func _safe_mark(kept: String) -> String:
	return "%s_%s.safe" % [kept.get_base_dir(), kept.get_file()]


static func _mark_safe(kept: String) -> void:
	FileAccess.open(_safe_mark(kept), FileAccess.WRITE)


## The one sentence for what an update could not put back, with the folder it is kept in. "" when there is nothing.
static func _waiting_words(project_root: String) -> String:
	var stage: String = project_root.path_join(STAGE)
	var names: PackedStringArray = PackedStringArray()
	for kept: String in _kept_in(stage):
		if not FileAccess.file_exists(_safe_mark(kept)) and not names.has(kept.get_file()):
			names.append(kept.get_file())
	if names.is_empty():
		return ""
	return EventSheetL10n.translate("Nothing was updated, and %s could not be put back. What you had is kept in %s. Close other programs that use it and start Godot again, or move it back yourself.") \
		% [", ".join(names), ProjectSettings.globalize_path(stage)]


## Puts what is kept into the project's place: moved when it can be, else copied file by file, each where the project
## has another one. True when every file is there. What was missing is missing again when that fails, never half there.
static func _restore(kept: String, held: String) -> bool:
	var missing: bool = not _is_there(held)
	if missing and DirAccess.rename_absolute(kept, held) == OK:
		return true
	for pair: Array in _pairs(kept, held):
		if not FileAccess.file_exists(pair[1]) or FileAccess.get_file_as_bytes(pair[0]) != FileAccess.get_file_as_bytes(pair[1]):
			var made: Error = DirAccess.make_dir_recursive_absolute(str(pair[1]).get_base_dir())
			if (made != OK or DirAccess.copy_absolute(pair[0], pair[1]) != OK) and missing:
				break
	if _holds(held, kept):
		return true
	if missing:
		_remove_stage(held)
	return false


## True when every file of `kept` is in `held` too, byte for byte.
static func _holds(held: String, kept: String) -> bool:
	return _is_there(held) and _pairs(kept, held).all(func(pair: Array) -> bool:
		return FileAccess.file_exists(pair[1]) and FileAccess.get_file_as_bytes(pair[0]) == FileAccess.get_file_as_bytes(pair[1]))


# --- files -----------------------------------------------------------------------------------------


static func _failed_words(path: String) -> String:
	return EventSheetL10n.translate("Nothing was updated: %s could not be written or moved. Is it open in another program, or is the disk full?") % path


## Where the library keeps a folder, or a loose helper by its file name.
static func _library_path(item: String, root: String) -> String:
	return root.path_join(LIBRARY.HELPERS_FOLDER if item.get_extension() == "gd" else "").path_join(item)


static func _is_there(path: String) -> bool:
	return FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)


## A file Godot writes itself, for this project: never compared, and never replaced when the project has one.
static func _is_godots(path: String) -> bool:
	return ["import", "uid"].has(path.get_extension())


static func _class_in(script_path: String) -> String:
	return LIBRARY._declared_class(script_path, LIBRARY._class_line_pattern())


## The files or the folders directly in a folder. DirAccess.get_files_at leaves the hidden ones out: a name that
## starts with a dot on Linux and macOS, a file marked hidden on Windows. An update must not lose those.
static func _names_in(folder: String, folders: bool) -> PackedStringArray:
	var access: DirAccess = DirAccess.open(folder)
	if access == null:
		return PackedStringArray()
	access.include_hidden = true
	return access.get_directories() if folders else access.get_files()


## True for a link: a symbolic link, or a junction on Windows.
static func _is_link(path: String) -> bool:
	var access: DirAccess = DirAccess.open(path.get_base_dir())
	return access != null and access.is_link(path)


## The first link anywhere in a folder, "" when there is none.
static func _link_in(folder: String) -> String:
	for entry: String in _names_in(folder, false) + _names_in(folder, true):
		if _is_link(folder.path_join(entry)):
			return folder.path_join(entry)
	for child: String in _names_in(folder, true):
		var found: String = _link_in(folder.path_join(child))
		if not found.is_empty():
			return found
	return ""


## Removes a folder an update made, with the hidden files that were copied into it. Of a link only the link goes,
## never what it leads to. The files go last: when a folder in it is in use, the marks beside it stay as well.
static func _remove_stage(folder: String) -> void:
	if not _is_link(folder):
		for child: String in _names_in(folder, true):
			_remove_stage(folder.path_join(child))
		if not _names_in(folder, true).is_empty():
			return
		for file_name: String in _names_in(folder, false):
			DirAccess.remove_absolute(folder.path_join(file_name))
	DirAccess.remove_absolute(folder)


## Every file under a folder, as paths inside it, hidden ones too.
static func _files_in(folder: String, inside: String = "") -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder.path_join(inside)):
		return out
	for file_name: String in _names_in(folder.path_join(inside), false):
		out.append(inside.path_join(file_name))
	for child: String in _names_in(folder.path_join(inside), true):
		out.append_array(_files_in(folder, inside.path_join(child)))
	return out


## Copies a file with its `.uid`, or a folder, and reads every file back. A path that does not exist copies
## nothing. `over` lays the library's files over a copy of the project's: what says the same is left, and a
## `.uid` or `.import` the project has is kept. Returns the path that could not be written, "" when all were.
static func _copy(source: String, target: String, over: bool = false) -> String:
	for pair: Array in _pairs(source, target):
		if over and FileAccess.file_exists(pair[1]) and (_is_godots(pair[1]) or same_file(pair[0], pair[1])):
			continue
		DirAccess.make_dir_recursive_absolute(str(pair[1]).get_base_dir())
		if DirAccess.copy_absolute(pair[0], pair[1]) != OK \
				or FileAccess.get_file_as_bytes(pair[0]) != FileAccess.get_file_as_bytes(pair[1]):
			return pair[1]
	return ""


## Each file of a folder, or a file and its `.uid`, with the place it has in `target`.
static func _pairs(source: String, target: String) -> Array:
	var out: Array = []
	if FileAccess.file_exists(source):
		out = [[source, target]]
		if FileAccess.file_exists(source + ".uid"):
			out.append([source + ".uid", target + ".uid"])
	for relative: String in _files_in(source):
		out.append([source.path_join(relative), target.path_join(relative)])
	return out

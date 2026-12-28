@tool
class_name EventSheetBehaviourLibraryFlow
extends RefCounted

# The editor's half of the behaviour library: copying a pack in and attaching it, updating one, taking
# one out, tidying away the ones nothing uses. EventSheetPackLibrary answers the
# questions (what a pack needs, who uses it); this file does the work in
# the open editor - the copy, Godot's import of what was copied, the node, the undo step, the trash -
# and says what it did in the dock's status line.
#
# The dock owns one instance and calls init(self). Nothing here is built until somebody adds,
# removes or tidies, so a session that never does pays nothing for it.

## How long an import may take before the flow stops waiting for it and attaches anyway. Godot says
## when a scan has finished; this only stops a scan that never says so from holding the window.
const IMPORT_WAIT_SECONDS := 60.0
## The files a pack folder holds that Godot reads as they are, with no import step.
const READ_AS_IS: PackedStringArray = ["gd", "uid", "gdshader", "gdshaderinc", "tres", "tscn", "res", "md", "txt", "cfg", "json"]

## Finds the copies that differ from the library and replaces them.
const UPDATE_PATH := "res://addons/eventsheet/ace/pack_update.gd"
const UNDO_STEPS_PATH := "res://addons/eventforge/editor/undo_steps.gd"
const BACKGROUND_PATH := "res://addons/eventforge/doctor_background.gd"
## Says whether Godot is still reading the project's scripts, when a scan could crash it.
const READING_PATH := "res://addons/eventsheet/editor/project_reading.gd"
## The most behaviours the sentence after an update names; more are counted.
const UPDATED_NAMES_SHOWN := 3
## Set on the dock while behaviour scripts are being put in; the dock asks for it by this name.
const HELD := &"packs_coming_in"

var _dock: Control = null
var _remove_window: ConfirmationDialog = null
var _remove_pack: Dictionary = {}
var _remove_title: Label = null
var _remove_body: Label = null
var _remove_users: EventSheetPopupUI.StateNote = null
var _tidy_window: ConfirmationDialog = null
var _tidy_summary: Label = null
var _tidy_list: VBoxContainer = null
var _tidy_ticks: Dictionary = {}
## Called after a pack is added or removed, so a window that lists packs can show the change.
var on_changed: Callable = Callable()


func init(dock: Control) -> void:
	_dock = dock


## True while Godot is still reading the project: nothing is copied, imported or taken out until it is done.
static func must_wait() -> bool:
	return Engine.is_editor_hint() and load(READING_PATH).is_reading()


## Every way in passes here. One that did not come from the library's window, whose buttons are off until then,
## says why nothing happens yet and goes on by itself. A coroutine: await it.
func _when_read() -> void:
	if must_wait():
		_dock._set_status(waiting_words(), false)
		await load(READING_PATH).over()


static func waiting_words() -> String:
	return EventSheetL10n.translate("Godot is still reading the project. This goes on by itself when it is done.")


# --- adding -------------------------------------------------------------------------------------


## The sentence the Behaviour library window and the status line say once a library pack is in: the
## pack, what came along because it needs it, and how many folders Godot imported.
static func added_sentence(pack_name: String, needed_names: PackedStringArray, imported: int) -> String:
	var folders_said: String = EventSheetL10n.translate("Godot imported 1 folder.") if imported == 1 \
		else EventSheetL10n.translate("Godot imported %d folders.") % imported
	if needed_names.is_empty():
		return EventSheetL10n.translate("Added %s to the project.") % pack_name + " " + folders_said
	return EventSheetL10n.translate("Added %s to the project, with %s it needs.") % [pack_name, _and_list(needed_names)] \
		+ " " + folders_said


## "A", "A and B", "A, B and C".
static func _and_list(names: PackedStringArray) -> String:
	if names.size() <= 1:
		return "".join(names)
	return EventSheetL10n.translate("%s and %s") % [", ".join(names.slice(0, names.size() - 1)), names[names.size() - 1]]


## Copies a library pack and what it needs into the project and waits for Godot to import them. That
## is all: the pack then shows in Godot's own Create Node window, and the person adds it with Add Child
## Node under the node it should act on. One undo step takes the copied folders out again (to the
## trash, where they can be restored) and Ctrl+Y puts them back. Returns {"ok", "message", "copied"}.
## A coroutine: await it.
func add_to_project(pack: Dictionary) -> Dictionary:
	var pack_dir: String = str(pack.get("dir", ""))
	var wanted: PackedStringArray = EventSheetPackLibrary.folders_to_add(pack_dir)
	var copied: Dictionary = await copy_and_import(wanted)
	if not bool(copied.get("ok", false)):
		# A clash is said on the Behaviour library window itself, beside the button; the status line
		# is for failures the window has no room for.
		if not bool(copied.get("clash", false)):
			_dock._set_status(str(copied.get("message", "")), true)
		return copied
	var added: PackedStringArray = copied.get("copied", PackedStringArray())
	var needed_names: PackedStringArray = PackedStringArray()
	for folder: String in added:
		if folder != pack_dir:
			needed_names.append(str(EventSheetPackCatalog.describe(folder).get("name", folder)))
	var said: String = added_sentence(str(pack.get("name", pack_dir)), needed_names, added.size())
	if not added.is_empty():
		_record_added(EventSheetL10n.translate("Add behaviour %s to the project") % str(pack.get("name", pack_dir)), added)
	_after_change()
	_dock._set_status(said, false)
	return {"ok": true, "message": said, "copied": added}


## Several library packs at once, with what they need: one import and one undo step. A coroutine: await it.
func add_folders_to_project(pack_dirs: PackedStringArray) -> void:
	var wanted: PackedStringArray = PackedStringArray()
	for pack_dir: String in pack_dirs:
		for folder: String in EventSheetPackLibrary.folders_to_add(pack_dir):
			if not wanted.has(folder):
				wanted.append(folder)
	var copied: Dictionary = await copy_and_import(wanted)
	if not bool(copied.get("ok", false)):
		_dock._set_status(str(copied.get("message", "")), true)
		return
	var added: PackedStringArray = copied.get("copied", PackedStringArray())
	if added.is_empty():
		return
	_record_added(EventSheetL10n.translate("Add behaviours to the project"), added)
	_after_change()
	var names: PackedStringArray = PackedStringArray()
	for folder: String in added:
		names.append(str(EventSheetPackCatalog.describe(folder).get("name", folder)))
	_dock._set_status(EventSheetL10n.translate("Added %s to the project.") % _and_list(names), false)


## The undo step of an add. The folders are already in; the step only teaches Ctrl+Z to send them to the trash
## and Ctrl+Y to copy them in again. `undo` is a manager a test hands in; the editor's own is used otherwise.
func _record_added(label: String, added: PackedStringArray, undo: Object = null) -> void:
	var steps: GDScript = load(UNDO_STEPS_PATH)
	var manager: Object = steps.manager_for(undo)
	if manager == null:
		return
	steps.open_written_step(manager, label)
	manager.call("add_do_method", self, "_restore_folders", added)
	manager.call("add_undo_method", self, "_trash_folders", added)
	manager.call("commit_action", false)


## Copies the folders back in from the library, for the redo of an add.
func _restore_folders(folders: PackedStringArray) -> void:
	copy_and_import(folders)
	_after_change()


## Sends the folders an add copied in to the trash, for its undo.
func _trash_folders(folders: PackedStringArray) -> void:
	for folder: String in folders:
		EventSheetPackLibrary.send_to_trash(folder)
	import_folders(PackedStringArray())
	_after_change()


## Copies library folders in, in two steps with an import after each: first everything but the
## scripts, so the pictures a script's `@icon` names are imported, then the scripts. Copying both at
## once had Godot register each script and look for its icon before the icon was imported - one
## "Failed loading resource" per pack, and on a large add an editor that crashed part way. Returns
## what copy_into_project returns. A coroutine: await it.
func copy_and_import(wanted: PackedStringArray) -> Dictionary:
	await _when_read()
	_hold(1)
	var copied: Dictionary = await _copy_in(wanted)
	_hold(-1)
	return copied


## While behaviour scripts are being put in, the dock builds no vocabulary: the build loads every pack's
## scripts, and one loaded before Godot has registered its classes prints a parse error for each. A count,
## since an add can start while another copy is still waiting.
func _hold(step: int) -> void:
	if _dock == null:
		return
	var held: int = int(_dock.get_meta(HELD, 0)) + step
	if held > 0:
		_dock.set_meta(HELD, held)
		return
	_dock.remove_meta(HELD)
	# A change of files that came in meanwhile was not answered.
	if _dock.has_method("_on_translations_maybe_changed") and _dock.is_inside_tree():
		_dock._on_translations_maybe_changed.call_deferred()


func _copy_in(wanted: PackedStringArray) -> Dictionary:
	# A class name the project already uses would make one of two scripts fail to parse, so the add
	# stops before anything is copied and says which name and which file.
	var clashing: Array[Dictionary] = EventSheetPackLibrary.clashes(wanted)
	if not clashing.is_empty():
		return {"ok": false, "clash": true, "copied": PackedStringArray(), "kept": PackedStringArray(),
			"message": EventSheetPackLibrary.clash_message(clashing)}
	var copied: Dictionary = EventSheetPackLibrary.copy_into_project(wanted, EventSheetPackLibrary.LIBRARY_ROOT,
		EventSheetPackLibrary.PROJECT_ROOT, true)
	var added: PackedStringArray = copied.get("copied", PackedStringArray())
	if added.is_empty():
		return copied
	await import_folders(added)
	var scripts_error: Error = EventSheetPackLibrary.copy_scripts(added)
	if scripts_error != OK:
		# copy_scripts took every one of these folders back out: nothing half-copied stays behind.
		copied["ok"] = false
		copied["copied"] = PackedStringArray()
		copied["message"] = EventSheetL10n.translate("%s could not be copied into the project (%s).") % [", ".join(added), error_string(scripts_error)]
		await import_folders(PackedStringArray())
		return copied
	await import_folders(added)
	await _classes_registered(added)
	return copied


## Waits until Godot's class list holds every class the copied scripts declare: a script loaded
## before then (the vocabulary's rebuild loads them) cannot find a base class from the same pack.
func _classes_registered(folders: PackedStringArray) -> void:
	if not Engine.is_editor_hint() or _dock == null or not _dock.is_inside_tree():
		return
	var wanted: Dictionary = {}
	var declared: RegEx = RegEx.create_from_string("(?m)^class_name\\s+([A-Za-z_][A-Za-z0-9_]*)")
	for folder: String in folders:
		for script_path: String in EventSheetPackLibrary._scripts_in(EventSheetPackLibrary.PROJECT_ROOT.path_join(folder)):
			var found: RegExMatch = declared.search(FileAccess.get_file_as_string(script_path))
			if found != null:
				wanted[found.get_string(1)] = true
	var give_up: SceneTreeTimer = _dock.get_tree().create_timer(IMPORT_WAIT_SECONDS)
	while not wanted.is_empty() and give_up.time_left > 0.0:
		for entry: Dictionary in ProjectSettings.get_global_class_list():
			wanted.erase(str(entry.get("class", "")))
		if not wanted.is_empty():
			await _dock.get_tree().process_frame


## Asks Godot to import what changed under eventsheet_addons/ and waits until it says it has, so a
## class the copied packs declare is known before anything uses it. A coroutine: await it.
##
## The scan finds the new files but imports their pictures and sounds a step later, and a rebuild of
## the vocabulary in between loads a pack icon that is not imported yet. So once the scan is done,
## this also waits until every copied file Godot imports has its import.
##
## `files` are single files to wait for in the same way.
func import_folders(folders: PackedStringArray, files: PackedStringArray = PackedStringArray()) -> void:
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface") or _dock == null or not _dock.is_inside_tree():
		return
	await _when_read()
	var filesystem: EditorFileSystem = EditorInterface.get_resource_filesystem()
	var finished: Array[bool] = [false]
	filesystem.filesystem_changed.connect(func() -> void: finished[0] = true, CONNECT_ONE_SHOT)
	filesystem.scan()
	var give_up: SceneTreeTimer = _dock.get_tree().create_timer(IMPORT_WAIT_SECONDS)
	while (not finished[0] or filesystem.is_scanning()) and give_up.time_left > 0.0:
		await _dock.get_tree().process_frame
	# Godot refuses a second import started while its own runs, so this waits for the files it is
	# importing to arrive rather than importing them itself.
	while give_up.time_left > 0.0 and not (_all_imported(folders) and Array(files).all(_is_imported)):
		await _dock.get_tree().process_frame


static func _all_imported(folders: PackedStringArray) -> bool:
	for folder: String in folders:
		if not unimported_files(EventSheetPackLibrary.PROJECT_ROOT.path_join(folder)).is_empty():
			return false
	return true


## Every file under `folder` Godot imports (a picture, a sound, a compute shader, a table) that has
## no `.import` beside it yet. Scripts, shaders, scenes and resources are read as they are.
static func unimported_files(folder: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder):
		return out
	for file_name: String in DirAccess.get_files_at(folder):
		var extension: String = file_name.get_extension()
		if READ_AS_IS.has(extension) or extension == "import" or EventSheetPackLibrary.is_generated(file_name):
			continue
		if not _is_imported(folder.path_join(file_name)):
			out.append(folder.path_join(file_name))
	for child: String in DirAccess.get_directories_at(folder):
		out.append_array(unimported_files(folder.path_join(child)))
	return out


## True when `path` has its import and Godot has written the imported copy that import names. A shipped
## icon sidecar is there from the start, so the sidecar alone does not say the icon was imported.
static func _is_imported(path: String) -> bool:
	var import_path: String = path + ".import"
	if not FileAccess.file_exists(import_path):
		return false
	var config: ConfigFile = ConfigFile.new()
	if config.load(import_path) != OK:
		return true
	var imported: String = str(config.get_value("remap", "path", ""))
	return imported.is_empty() or FileAccess.file_exists(imported)


func _after_change() -> void:
	# The pack listing is keyed by the folders' modification times, so a folder copied in or trashed
	# is seen by the rebuild without being told.
	if _dock != null and _dock.has_method("_refresh_ace_registry"):
		_dock._refresh_ace_registry()
	if on_changed.is_valid():
		on_changed.call()


# --- updating ----------------------------------------------------------------------------------


## Puts the library's version of behaviours the project already holds in place, with what they need, and
## lets Godot, the open sheets and the Script editor read the new files. pack_update.gd holds the rules and
## the order of steps. `wanted` are folder names, EventSheetPackLibrary.HELPERS_FOLDER for the loose scripts.
## Returns `plan`'s answer with "ok" and the "message" that was said, "" when there was nothing to do.
## `trash` stands in for the system trash in a test.
## A coroutine: await it.
func update_in_project(wanted: PackedStringArray, trash: Callable = Callable()) -> Dictionary:
	await _when_read()
	var updater: GDScript = load(UPDATE_PATH)
	var background: GDScript = load(BACKGROUND_PATH)
	updater.recover()
	var classes: Array = ProjectSettings.get_global_class_list()
	var planned: Dictionary = await background.run_work(func() -> Dictionary: return updater.plan(wanted, EventSheetPackLibrary.LIBRARY_ROOT,
		EventSheetPackLibrary.PROJECT_ROOT, classes), _dock.get_tree())
	var items: PackedStringArray = planned["items"]
	var failed: String = str(planned["message"])
	if failed.is_empty() and not items.is_empty():
		failed = _unsaved_words()
	if failed.is_empty() and not items.is_empty():
		# The dock builds its vocabulary again whenever files change; here it does once, when all are in.
		var files: Signal = EditorInterface.get_resource_filesystem().filesystem_changed if Engine.is_editor_hint() else Signal()
		var listening: bool = not files.is_null() and files.is_connected(_dock._on_translations_maybe_changed)
		if listening:
			files.disconnect(_dock._on_translations_maybe_changed)
		# Other news reaches the dock too (the scene index), so the vocabulary itself is held.
		_hold(1)
		# The new pictures first, for the reason copy_and_import gives.
		var pictures: PackedStringArray = updater.bring_pictures(planned)
		if not pictures.is_empty():
			await import_folders(PackedStringArray(), PackedStringArray(Array(pictures).filter(
				func(path: String) -> bool: return path.get_extension() != "import")))
		failed = await background.run_work(func() -> String: return updater.prepare(planned), _dock.get_tree())
		if failed.is_empty():
			failed = updater.swap(planned, EventSheetPackLibrary.PROJECT_ROOT, trash)
		if not failed.is_empty():
			updater.take_out(pictures, planned)
		await import_folders(PackedStringArray())
		await _classes_registered(items)
		_hold(-1)
		if listening:
			files.connect(_dock._on_translations_maybe_changed)
	planned["ok"] = failed.is_empty()
	if bool(planned["ok"]) and items.is_empty():
		return planned
	planned["message"] = failed if not failed.is_empty() else updated_sentence(items)
	if bool(planned["ok"]):
		_reload_in_order(items)
		_after_change()
		_read_again(items)
	_dock._set_status(str(planned["message"]), not bool(planned["ok"]))
	return planned


## What is said once an update is in: the behaviours by name, or the helper scripts when it was only those.
static func updated_sentence(items: PackedStringArray) -> String:
	var names: PackedStringArray = PackedStringArray()
	for item: String in items:
		if item.get_extension() != "gd":
			names.append(str(EventSheetPackCatalog.describe(item).get("name", item)))
	names.reverse()
	if names.is_empty():
		names = items
	var said: String = EventSheetL10n.translate("Updated %s.") % _and_list(names) if names.size() <= UPDATED_NAMES_SHOWN \
		else EventSheetL10n.translate("Updated %d behaviours.") % names.size()
	return said + " " + EventSheetL10n.translate("The old files went to the system trash, or were deleted permanently on a drive without one.")


## Why an update waits: a sheet, scene or script is open with changes that are not saved, "" when none is. Any of
## them, not only a file of these behaviours: Godot reads changed scripts again in the open editor, and right
## after an editor starts that has closed it, which would take what was not saved with it.
func _unsaved_words() -> String:
	var open: PackedStringArray = PackedStringArray()
	_dock._sync_active_tab_state()
	for index: int in range(_dock._open_tabs.size()):
		if bool(_dock._open_tabs[index].get("dirty", false)):
			open.append(_dock._external_watcher.file_of(index))
	# Asked for by name: Godot 4.6 does not have them all.
	for asked: Array in [[EditorInterface, "get_unsaved_scenes"], [EditorInterface.get_script_editor(), "get_unsaved_files"]] if Engine.is_editor_hint() else []:
		if (asked[0] as Object).has_method(asked[1]):
			open.append_array((asked[0] as Object).call(asked[1]))
	return unsaved_sentence(open)


## The refusal for these open, unsaved files, "" for none. A sheet or scene never saved has no path yet.
static func unsaved_sentence(open: PackedStringArray) -> String:
	if open.is_empty():
		return ""
	return EventSheetL10n.translate("Nothing was updated: %s has changes that are not saved. Save it or close it first.") \
		% (open[0] if not open[0].is_empty() else EventSheetL10n.translate("Untitled"))


## The updated scripts that are in use, read again, each after the one it extends. Godot reads changed scripts
## by itself, but in the order of their names, so one can be left standing on the old version of the script it
## extends.
static func _reload_in_order(items: PackedStringArray) -> void:
	var in_use: Array[Script] = []
	for path: String in _scripts_of(items):
		if ResourceLoader.has_cached(path):
			in_use.append(load(path) as Script)
	in_use.sort_custom(func(first: Script, second: Script) -> bool: return _bases_of(first) < _bases_of(second))
	for script: Script in in_use:
		script.source_code = FileAccess.get_file_as_string(script.resource_path)
		script.reload(true)


## The scripts of these folders and loose helpers in the project.
static func _scripts_of(items: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for item: String in items:
		var held: String = EventSheetPackLibrary.PROJECT_ROOT.path_join(item)
		out.append_array(EventSheetPackLibrary._scripts_in(held) if item.get_extension() != "gd" else PackedStringArray([held]))
	return out


## The open sheets and the open scripts that show an updated file read it again. None has unsaved changes.
func _read_again(items: PackedStringArray) -> void:
	var paths: Dictionary = {}
	for path: String in _scripts_of(items):
		paths[path] = true
	_dock._external_watcher.reread_clean_tabs(paths)
	if _dock._external_watcher.sheet_changed_on_disk() and paths.has(_dock._external_watcher.watched_path()):
		_dock._external_watcher.reload_external_sheet()
	if Engine.is_editor_hint() and EditorInterface.get_script_editor().has_method("reload_open_files"):
		EditorInterface.get_script_editor().call("reload_open_files")


static func _bases_of(script: Script) -> int:
	var base: Script = script.get_base_script()
	return 0 if base == null else 1 + _bases_of(base)


# --- removing ----------------------------------------------------------------------------------


## The warning a removal shows, from the files that use the pack: {"heading", "lines", "after"}, all
## empty when nothing does. "after" says what becomes of those rows, and only what is true of every
## sheet: a `.gd` sheet (the default) reads a line naming a missing behaviour as plain code, and no
## check lists such lines, so the sentence promises neither a mark on the row nor a list.
static func remove_warning(found_users: Array[Dictionary]) -> Dictionary:
	if found_users.is_empty():
		return {"heading": "", "lines": PackedStringArray(), "after": ""}
	var all_sheets: bool = true
	var lines: PackedStringArray = PackedStringArray()
	for entry: Dictionary in found_users:
		var path: String = str(entry.get("path", ""))
		var rows: int = int(entry.get("rows", 0))
		if path.get_extension() != "gd":
			all_sheets = false
		var count: String = EventSheetL10n.translate("1 row") if rows == 1 else EventSheetL10n.translate("%d rows") % rows
		lines.append("%s · %s" % [path.get_file(), count])
	var heading: String = ""
	if found_users.size() == 1:
		heading = EventSheetL10n.translate("Used by 1 sheet") if all_sheets else EventSheetL10n.translate("Used by 1 file")
	else:
		heading = (EventSheetL10n.translate("Used by %d sheets") if all_sheets else EventSheetL10n.translate("Used by %d files")) % found_users.size()
	return {"heading": heading, "lines": lines,
		"after": EventSheetL10n.translate("Those rows stay as written, and they need it back to run.")}


## Right-click an In project behaviour > Remove from project…: says which files use it first, and
## sends its folder to the trash only on Remove.
func confirm_remove(pack: Dictionary) -> void:
	_remove_pack = pack
	if _remove_window == null:
		var parts: Dictionary = EventSheetPopupUI.panel_window("", Vector2i(EventSheetPalette.scaled(520), 0), _dock,
			EventSheetL10n.translate("Remove"), _remove_confirmed, true)
		_remove_window = parts["window"]
		_remove_window.cancel_button_text = EventSheetL10n.translate("Keep it")
		var box: VBoxContainer = parts["box"]
		_remove_body = EventSheetPopupUI.hint_label("", EventSheetPalette.scaled_f(480.0))
		_remove_body.add_theme_color_override("font_color", EventSheetPopupUI.text_color())
		box.add_child(_remove_body)
		_remove_users = EventSheetPopupUI.StateNote.new(EventSheetPalette.scaled_f(460.0))
		box.add_child(_remove_users)
	var pack_dir: String = str(pack.get("dir", ""))
	var pack_name: String = str(pack.get("name", pack_dir))
	_remove_window.title = EventSheetL10n.translate("Remove %s from the project?") % pack_name
	var kept: String = EventSheetL10n.translate("It stays in the library, so you can add it back at any time.") \
		if EventSheetPackLibrary.folders().has(pack_dir) \
		else EventSheetL10n.translate("It is not in the library, so the trash is where it can be restored from.")
	_remove_body.text = EventSheetL10n.translate("Its folder %s goes to the system trash.") % ("eventsheet_addons/%s/" % pack_dir) + " " + kept
	var warning: Dictionary = remove_warning(EventSheetPackLibrary.users(pack_dir, EventSheetPackLibrary.usage_corpus()))
	if str(warning["heading"]).is_empty():
		_remove_users.say("")
	else:
		_remove_users.say("%s\n%s\n%s" % [warning["heading"], "\n".join(warning["lines"]), warning["after"]],
			EventSheetPopupUI.TONE_WARNING)
	EventSheetPopupUI.popup_fitted(_remove_window)


func _remove_confirmed() -> void:
	var pack_dir: String = str(_remove_pack.get("dir", ""))
	var error: Error = EventSheetPackLibrary.send_to_trash(pack_dir)
	if error != OK:
		_dock._set_status(EventSheetL10n.translate("%s could not be sent to the trash (%s); it is still in the project.") % [
			"eventsheet_addons/%s/" % pack_dir, error_string(error)], true)
		return
	await import_folders(PackedStringArray())
	_after_change()
	_dock._set_status(EventSheetL10n.translate("Removed %s: its folder is in the system trash.") % str(_remove_pack.get("name", pack_dir)))


# --- tidying -----------------------------------------------------------------------------------


## The Tidy behaviours summary line for a project holding `held` packs, `unused` of them unused.
static func tidy_summary(held: int, unused: int) -> String:
	return EventSheetL10n.translate("This project holds %d behaviours. No sheet uses %d of them. Ticked ones go to the trash and stay in the library.") % [held, unused]


## The main button's words for `ticked` packs.
static func tidy_button_text(ticked: int) -> String:
	return EventSheetL10n.translate("Remove %d unused") % ticked


## Project Doctor > Tidy behaviours…: every pack the project holds, the unused ones ticked and the
## used ones locked, with who uses them. Only packs the library also holds can be ticked - one the
## project made itself has no copy anywhere else.
func open_tidy() -> void:
	if _tidy_window == null:
		var parts: Dictionary = EventSheetPopupUI.panel_window(EventSheetL10n.translate("Tidy behaviours"),
			Vector2i(EventSheetPalette.scaled(600), EventSheetPalette.scaled(460)), _dock, tidy_button_text(0), _tidy_confirmed, true)
		_tidy_window = parts["window"]
		_tidy_window.cancel_button_text = EventSheetL10n.translate("Not now")
		var box: VBoxContainer = parts["box"]
		_tidy_summary = EventSheetPopupUI.hint_label("", EventSheetPalette.scaled_f(560.0))
		_tidy_summary.add_theme_color_override("font_color", EventSheetPopupUI.text_color())
		box.add_child(_tidy_summary)
		_tidy_list = VBoxContainer.new()
		_tidy_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(560.0), EventSheetPalette.scaled_f(300.0))
		scroll.add_child(_tidy_list)
		box.add_child(EventSheetPopupUI.panel_section(scroll))
	for child: Node in _tidy_list.get_children():
		child.free()
	_tidy_ticks.clear()
	var rows: Array[Dictionary] = EventSheetPackLibrary.tidy_rows(EventSheetPackCatalog.packs(), EventSheetPackLibrary.usage_corpus())
	var unused: int = 0
	for row: Dictionary in rows:
		var found_users: Array = row.get("users", [])
		var line: HBoxContainer = HBoxContainer.new()
		var tick: CheckBox = CheckBox.new()
		tick.text = str(row.get("name", ""))
		tick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var removable: bool = found_users.is_empty() and bool(row.get("in_library", false))
		tick.button_pressed = removable
		tick.disabled = not removable
		if found_users.is_empty() and not bool(row.get("in_library", false)):
			tick.tooltip_text = EventSheetL10n.translate("Made in this project: the library has no copy to add it back from.")
		tick.toggled.connect(func(_on: bool) -> void: _refresh_tidy_button())
		line.add_child(tick)
		var note: Label = Label.new()
		note.text = EventSheetPackLibrary.used_by_text(found_users)
		note.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
		line.add_child(note)
		_tidy_list.add_child(line)
		_tidy_ticks[str(row.get("dir", ""))] = tick
		if removable:
			unused += 1
	_tidy_summary.text = tidy_summary(rows.size(), unused)
	_refresh_tidy_button()
	EventSheetPopupUI.popup_fitted(_tidy_window, Vector2i(EventSheetPalette.scaled(600), EventSheetPalette.scaled(460)))


func _refresh_tidy_button() -> void:
	var ticked: int = ticked_for_tidy().size()
	_tidy_window.ok_button_text = tidy_button_text(ticked)
	_tidy_window.get_ok_button().disabled = ticked == 0


## The folders ticked in Tidy behaviours right now.
func ticked_for_tidy() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for pack_dir: String in _tidy_ticks:
		var tick: CheckBox = _tidy_ticks[pack_dir]
		if tick.button_pressed and not tick.disabled:
			out.append(pack_dir)
	return out


func _tidy_confirmed() -> void:
	var removed: int = 0
	var refused: PackedStringArray = PackedStringArray()
	for pack_dir: String in ticked_for_tidy():
		if EventSheetPackLibrary.send_to_trash(pack_dir) == OK:
			removed += 1
		else:
			refused.append(pack_dir)
	await import_folders(PackedStringArray())
	_after_change()
	var said: String = EventSheetL10n.translate("Sent %d unused behaviours to the trash; each stays in the library.") % removed
	if not refused.is_empty():
		said += " " + EventSheetL10n.translate("Still in the project (the trash refused them): %s.") % ", ".join(refused)
	_dock._set_status(said, not refused.is_empty())

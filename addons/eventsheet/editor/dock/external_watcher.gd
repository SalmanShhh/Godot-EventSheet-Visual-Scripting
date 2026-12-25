@tool
class_name EventSheetExternalWatcher
extends RefCounted

# Watches each tab's file on disk (a script sheet's .gd, or a .tres) against the BYTES that tab was
# opened from or last saved as. Every save asks here first, so a file changed outside is never written
# over without a word: a save by hand asks which version to keep, a save that cannot ask (Save All,
# before a run, on quit) skips the sheet and names it. Times are not compared: a checkout that only
# touches the time is not a change, and two writes inside one second are two.
#
# Godot writes an edited resource itself before it asks the plugin to save. So a .tres whose bytes moved is
# first compared by what it holds, and one changed outside has its edited mark cleared before Godot gets
# to it, which leaves its write to the guarded save here.
#
# The digest is kept in the tab's own entry (BASELINE_KEY), so a background tab answers for itself.
# `_external_mtime` stays on the dock and says only that the file existed, for the deleted-file path.

const SHEET_COMPILER_PATH := "res://addons/eventforge/compiler/sheet_compiler.gd"
const RESOURCE_FILE_PATH := "res://addons/eventsheet/editor/dock/sheet_resource_file.gd"
const RELOAD_FROM_DISK_PATH := "res://addons/eventsheet/editor/dock/reload_from_disk.gd"
## The file the unsaved version is compiled into before it joins the backup ring; removed straight after.
const UNSAVED_COPY := "user://eventsheet_unsaved_before_reload.gd"
## The custom action of the question's What Changed… button.
const WHAT_CHANGED_ACTION: StringName = &"what_changed"
## Tab entry: the digest of the file as this tab last read or wrote it.
const BASELINE_KEY := "disk_md5"
## Tab entry: the digest whose question was closed without an answer, so it is not asked again by itself.
## A save still asks.
const DISMISSED_KEY := "disk_dismissed"

## True while something that cannot ask is saving (Save All, play, quit), so no question is raised.
var quiet: bool = false

var _dock: Control = null
## The ids of the tabs whose version was replaced by their file's, so an undo step of one can say so.
var _replaced: Dictionary = {}
var _external_reload_dialog: ConfirmationDialog = null


func init(dock: Control) -> void:
	_dock = dock


## The file the open tab stands on: a script sheet's .gd, or the .tres a resource sheet was opened from
## or saved to. "" for a sheet with no file yet.
func watched_path() -> String:
	var sheet: EventSheetResource = _dock._current_sheet
	if sheet == null:
		return ""
	if not sheet.external_source_path.is_empty():
		return sheet.external_source_path
	var path: String = _dock._current_sheet_path if not _dock._current_sheet_path.is_empty() else sheet.resource_path
	return path if path.get_extension() == "tres" else ""


## The file a tab stands on, spelled as `watched_path` spells the front one.
func file_of(index: int) -> String:
	if index < 0 or index >= _dock._open_tabs.size():
		return ""
	if index == _dock._active_tab_index:
		return watched_path()
	var sheet: EventSheetResource = _dock._open_tabs[index].get("sheet") as EventSheetResource
	if sheet == null:
		return ""
	if not sheet.external_source_path.is_empty():
		return sheet.external_source_path
	var path: String = str(_dock._open_tabs[index].get("path", ""))
	if path.is_empty():
		path = sheet.resource_path
	return path if path.get_extension() in ["tres", "res"] else ""


## The digest of a file as it is now, "" when there is none.
static func digest(path: String) -> String:
	return FileAccess.get_md5(path) if not path.is_empty() and FileAccess.file_exists(path) else ""


## The front tab has just read or written its file: this is what it stands on from now. `read` is the
## digest taken before a read, when the file could have changed while it was being read.
func remember(read: String = "") -> void:
	var path: String = watched_path()
	if path.is_empty():
		var sheet: EventSheetResource = _dock._current_sheet
		path = sheet.resource_path if sheet != null else ""
	_dock._external_mtime = FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0
	remember_tab(_dock._active_tab_index, read)


func remember_tab(index: int, read: String = "") -> void:
	if index < 0 or index >= _dock._open_tabs.size():
		return
	var tab: Dictionary = _dock._open_tabs[index]
	var path: String = file_of(index) if index != _dock._active_tab_index else watched_path()
	if path.is_empty():
		path = str(tab.get("path", ""))
	tab[BASELINE_KEY] = read if not read.is_empty() else digest(path)
	tab.erase(DISMISSED_KEY)


## True when a tab's file holds other bytes than the tab was opened from or saved as. A file that is gone
## is not "changed": the dock has its own answer for that. Nor is a .tres that holds exactly the tab's
## sheet, as one Godot has just saved does: it is taken as read.
func differs(index: int) -> bool:
	if index < 0 or index >= _dock._open_tabs.size():
		return false
	var was: String = str(_dock._open_tabs[index].get(BASELINE_KEY, ""))
	var now: String = digest(file_of(index))
	if was.is_empty() or now.is_empty() or was == now:
		return false
	var sheet: EventSheetResource = _sheet_of(index)
	if sheet != null and sheet.external_source_path.is_empty() and load(RESOURCE_FILE_PATH).holds(file_of(index), sheet):
		remember_tab(index, now)
		return false
	return true


func _sheet_of(index: int) -> EventSheetResource:
	return _dock._current_sheet if index == _dock._active_tab_index \
		else _dock._open_tabs[index].get("sheet") as EventSheetResource


## Asked just before Godot writes the resources it holds as edited. A resource sheet it must not write,
## because its file changed outside or is read-only, loses that mark: the save that follows here asks or
## names it. One Godot may write has the file it is about to replace put in Sheet Backups first.
func before_godot_saves() -> void:
	_dock._sync_active_tab_state()
	for index: int in range(_dock._open_tabs.size()):
		var sheet: EventSheetResource = _sheet_of(index)
		var path: String = file_of(index)
		if sheet == null or not sheet.external_source_path.is_empty() or not FileAccess.file_exists(path):
			continue
		if differs(index) or load("res://addons/eventforge/safe_file.gd").is_read_only(path):
			_forget_edits(sheet, path)
		elif bool(_dock._open_tabs[index].get("dirty", false)):
			EventSheetBackups.backup_sheet(path)


## Clears Godot's edited mark on a tab's sheet, and on the copy of it the resource cache holds.
func _forget_edits(sheet: Resource, path: String) -> void:
	if not Engine.is_editor_hint():
		return
	var held: Array[Resource] = [sheet]
	if ResourceLoader.has_cached(path):
		held.append(ResourceLoader.load(path))
	for resource: Resource in held:
		if resource != null:
			Engine.get_singleton(&"EditorInterface").call(&"set_object_edited", resource, false)


## True only when a tab's file is known to hold the bytes it was opened from or saved as, so a time that
## moved on its own says nothing.
func same_bytes(index: int) -> bool:
	if index < 0 or index >= _dock._open_tabs.size():
		return false
	var was: String = str(_dock._open_tabs[index].get(BASELINE_KEY, ""))
	return not was.is_empty() and was == digest(file_of(index))


## True when writing a tab would lose what somebody else put in its file. A script the save would leave
## exactly as it now is on disk loses nothing, and is taken as read.
func would_write_over(index: int) -> bool:
	if not differs(index):
		return false
	var sheet: EventSheetResource = _sheet_of(index)
	if sheet != null and not sheet.external_source_path.is_empty() and str(load(SHEET_COMPILER_PATH).echo(sheet).get("output", "")) \
			== FileAccess.get_file_as_string(sheet.external_source_path):
		remember_tab(index)
		return false
	return true


## Why a save that cannot ask leaves a tab unwritten, "" when it may write it.
func skip_reason(index: int) -> String:
	if not would_write_over(index):
		return ""
	return EventSheetL10n.translate("its file changed on disk since it was opened - open its tab and press Save to choose")


## The gate in front of every write of the front tab's file. True when the write must not happen; a save
## by hand is asked which version to keep.
func refuse_save() -> bool:
	if not would_write_over(_dock._active_tab_index):
		return false
	if not quiet:
		ask(true)
	_dock._set_status(EventSheetL10n.translate("%s was not saved: the file changed on disk since it was opened.") % watched_path().get_file(), true)
	return true


## True when the active sheet's file changed on disk since open/save.
func sheet_changed_on_disk() -> bool:
	return differs(_dock._active_tab_index)


## Re-reads the active sheet from disk (a script: fresh lossless import + ACE lift; a .tres: a fresh load),
## into the tab it is in.
func reload_external_sheet() -> void:
	if watched_path().is_empty():
		return
	var name: String = watched_path().get_file()
	# The version here is being left for the file's: a recovered sheet in this tab has been decided.
	_dock._sheet_io._settle_kept()
	_replaced[_dock._tab_state.tab_id(_dock._active_tab_index)] = true
	if _dock._current_sheet.external_source_path.is_empty():
		load(RELOAD_FROM_DISK_PATH).reload(_dock, watched_path())
	else:
		_dock._sheet_io.reload_in_place(_dock._active_tab_index, _dock._current_sheet.external_source_path)
	_dock._set_status("Reloaded from disk: %s" % name)


## Reads again every clean tab, the front one aside, whose file is one of `paths`: a step that writes
## other files leaves no tab holding the text from before it.
func reread_clean_tabs(paths: Dictionary) -> void:
	var front: int = _dock._active_tab_index
	for index: int in range(_dock._open_tabs.size()):
		var path: String = file_of(index)
		if index == front or not paths.has(path) or bool(_dock._open_tabs[index].get("dirty", false)):
			continue
		if path.get_extension().to_lower() == "gd":
			_dock._sheet_io.reload_in_place(index, path)
		else:
			_dock._open_tabs[index]["sheet"] = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
		_dock._tab_state.invalidate(index)
		remember_tab(index)
	# Reading a script into its tab brings that tab forward: the reader stays where they were.
	if _dock._active_tab_index != front:
		_dock._activate_tab(front)


## Why an undo step of a tab that is no longer there cannot be put back.
func gone_step_words(tab_id: String) -> String:
	if _replaced.has(tab_id):
		return EventSheetL10n.translate("That step belongs to the version that the file on disk replaced - there is nothing to put it back into.")
	return EventSheetL10n.translate("That step belongs to a tab that has been closed - there is nothing to put it back into.")


## Asked when the editor is focused again and when a tab comes to the front.
func prompt_external_reload_if_changed() -> void:
	if quiet or not sheet_changed_on_disk():
		return
	# A read-only PREVIEW has no editor changes to lose, so it re-renders LIVE: silently re-import the
	# file the moment it changes on disk (edit the .gd in the script editor, refocus the Event Sheets
	# tab, and the rows track it). The confirm dialog is only for an unlocked, editable sheet.
	if _dock._current_sheet != null and _dock._current_sheet.read_only:
		reload_external_sheet()
		return
	if str(_dock._open_tabs[_dock._active_tab_index].get(DISMISSED_KEY, "")) == digest(watched_path()):
		return
	ask(false)


## The question. `saving` says it was raised by a save, which then has not happened.
func ask(saving: bool) -> void:
	# Focus comes back to the editor while the question is still open; asking twice helps nobody.
	if is_instance_valid(_external_reload_dialog) and _external_reload_dialog.visible:
		return
	var dirty: bool = bool(_dock._dirty)
	var index: int = _dock._active_tab_index
	var tab_id: String = _dock._tab_state.tab_id(index)
	var path: String = watched_path()
	var asked_about: String = digest(path)
	var question: Dictionary = load(RELOAD_FROM_DISK_PATH).reload_prompt(path.get_file(), dirty, FileAccess.get_modified_time(path), saving)
	# Keeping the editor version takes the file as it was when asked: a later change is asked about again.
	var keep: Callable = func() -> void:
		var at: int = _dock._tab_state.index_of_tab_id(tab_id)
		if at < 0:
			return
		_dock._open_tabs[at][BASELINE_KEY] = asked_about
		# The next save writes over what is on disk now: it is kept first, as the question says.
		if FileAccess.file_exists(path):
			EventSheetBackups.backup_bytes(path, FileAccess.get_file_as_bytes(path), true)
		if saving:
			_dock._set_status(EventSheetL10n.translate("Kept the version here. Save again to write it over %s.") % path.get_file())
	# Closing the question chooses nothing: a save still asks.
	question["on_cancel"] = func() -> void:
		var at: int = _dock._tab_state.index_of_tab_id(tab_id)
		if at >= 0:
			_dock._open_tabs[at][DISMISSED_KEY] = asked_about
	question["on_also"] = keep
	question["on_main"] = keep if dirty else reload_external_sheet
	question["on_danger"] = use_file_on_disk
	_external_reload_dialog = load(_dock.SMALL_PROMPT_PATH).open(_dock, question)
	if _dock._current_sheet.external_source_path.is_empty():
		return  # What Changed reads a script sheet's file; a .tres has no such diff
	# What Changed… opens the row-language diff OVER the question, so it is read before choosing; it
	# sits beside the blue answer and never closes the question by itself.
	var dialog: ConfirmationDialog = _external_reload_dialog
	var look: Button = dialog.add_button(EventSheetL10n.translate("What Changed…"), true, WHAT_CHANGED_ACTION)
	look.get_parent().move_child(look, dialog.get_ok_button().get_index())
	dialog.custom_action.connect(func(action: StringName) -> void:
		if action == WHAT_CHANGED_ACTION:
			_dock._sheet_diff.open(dialog))


# ── Writes this editor makes to other sheets' files (project-wide renames) ──────────────────────


## A project-wide write landed in `path` as `sheet`: a clean tab holding that file now shows what was
## written, so its next save neither asks nor puts the old text back.
func wrote(path: String, sheet: EventSheetResource) -> void:
	_dock._sync_active_tab_state()
	for index: int in range(_dock._open_tabs.size()):
		if file_of(index) != path:
			continue
		_dock._open_tabs[index]["sheet"] = sheet
		_dock._tab_state.invalidate(index)
		remember_tab(index)
		if index == _dock._active_tab_index:
			_dock._activate_tab(index)


## True when a tab holds edits of `path` that are not saved: a project-wide write leaves that file alone.
func held_unsaved(path: String) -> bool:
	_dock._sync_active_tab_state()
	for index: int in range(_dock._open_tabs.size()):
		if bool(_dock._open_tabs[index].get("dirty", false)) and file_of(index) == path:
			return true
	return false


## "Use the file on disk": the version in the editor goes into the backup ring first, as the question
## promised. When it cannot be kept (the sheet does not compile, or the backup cannot be written),
## nothing is reloaded - the edits stay on screen and the status says why. Returns whether it reloaded.
func use_file_on_disk() -> bool:
	if keep_unsaved_in_backups().is_empty():
		_dock._set_status(EventSheetL10n.translate("Your unsaved edits could not be kept as a backup, so the file on disk was not loaded. Save this version, or fix what stops it compiling, and choose again."), true)
		return false
	reload_external_sheet()
	return true


## Puts the version in the editor - unsaved edits and all - into the file's backup ring, so taking
## the file on disk loses nothing for good. Returns the backup's path, "" when it could not be kept.
func keep_unsaved_in_backups() -> String:
	return keep_sheet_in_backups(_dock._current_sheet, watched_path())


## The same for any open sheet, under the file name its ring is kept by: the unsaved version of `sheet`
## goes into `ring_path`'s backup ring. "" when it could not be kept.
func keep_sheet_in_backups(sheet: EventSheetResource, ring_path: String) -> String:
	if sheet == null or ring_path.is_empty():
		return ""
	if sheet.external_source_path.is_empty():
		return load(RELOAD_FROM_DISK_PATH).keep_unsaved(sheet, ring_path)
	var compiled: Dictionary = load(SHEET_COMPILER_PATH).compile(sheet, UNSAVED_COPY)
	var kept: String = ""
	if bool(compiled.get("success", false)):
		kept = EventSheetBackups.backup_bytes(ring_path, FileAccess.get_file_as_bytes(UNSAVED_COPY), true)
	DirAccess.remove_absolute(UNSAVED_COPY)
	return kept

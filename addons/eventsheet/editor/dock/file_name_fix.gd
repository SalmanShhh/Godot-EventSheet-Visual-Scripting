# Godot EventSheets - "Use the real name", the door on a file name written with other capitals than the file has.
#
# Only the capitals of that one path change, on the lines the note names. A project setting goes through Godot's own
# undo, one step. Any other file goes into the backups before it is written, and the answer says what was written
# and what it reads now. A file with changes somebody has not saved, or a scene that is open, is left
# alone: the editor would write its own version back over the correction.
#
# Loaded by path when the door is pressed, so nothing compiles it before.
@tool
extends RefCounted

const FileNames := preload("res://addons/eventforge/file_names_doctor.gd")
const SAFE_FILE_PATH := "res://addons/eventforge/safe_file.gd"
const UNDO_STEPS_PATH := "res://addons/eventforge/editor/undo_steps.gd"


## Puts the name of one finding right. Answers {"ok", "message"}, as every door does.
static func apply(finding: Dictionary, dock: Variant) -> Dictionary:
	var path: String = str(finding.get("path", ""))
	var written: String = str(finding.get("subject", ""))
	var real: String = str(finding.get("real", ""))
	var spelled: String = FileNames.respelled(written, real)
	if spelled.is_empty():
		return _refused(EventSheetL10n.translate("That line no longer says it - nothing to change."))
	if path == FileNames.PROJECT_FILE:
		return _change_setting(str(finding.get("setting", "")), written, spelled)
	if _is_being_edited(path, dock):
		return _refused(EventSheetL10n.translate("%s is open in the editor. Save and close it, then press this again.") % path.get_file())
	var safe_file: GDScript = load(SAFE_FILE_PATH)
	var before: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if not safe_file.is_utf8(before):
		return _refused(EventSheetL10n.translate("%s could not be read, so it was not changed.") % path.get_file())
	var text: String = before.get_string_from_utf8()
	var corrected: String = FileNames.corrected(path, text, written, real)
	if corrected == text:
		return _refused(EventSheetL10n.translate("That line no longer says it - nothing to change."))
	EventSheetBackups.backup_bytes(path, before, true)
	if int(safe_file.write(path, safe_file.text_bytes(corrected, safe_file.starts_with_bom(before)))) != safe_file.WRITTEN:
		return _refused(EventSheetL10n.translate("%s could not be written.") % path.get_file())
	_show_again(path, dock)
	var message: String = EventSheetL10n.translate("%s, line %d: %s is now %s.") % [path.get_file(), int(finding.get("line", 0)), written, spelled]
	# That window shows the older versions of the open sheet, so only what can be opened as one is found there.
	if path.get_extension() in ["gd", "tres"]:
		message += " " + EventSheetL10n.translate("The old file is in Sheet Backups.")
	return {"ok": true, "message": message}


static func _refused(message: String) -> Dictionary:
	return {"ok": false, "message": message}


## One project setting put right as one step of Godot's undo.
static func _change_setting(setting: String, written: String, spelled: String) -> Dictionary:
	var before: Variant = ProjectSettings.get_setting(setting, null)
	var after: Variant = renamed(before, written, spelled)
	if before == after:
		return _refused(EventSheetL10n.translate("That line no longer says it - nothing to change."))
	load(UNDO_STEPS_PATH).project_setting_step(setting, after, EventSheetL10n.translate("Use the real name"))
	return {"ok": true, "message": EventSheetL10n.translate("%s is now %s in the Project Settings. Ctrl+Z takes it back.") % [written, spelled]}


## A setting's value with the path put right wherever it stands in it: a text, a list of texts, a table of them.
static func renamed(value: Variant, written: String, spelled: String) -> Variant:
	if value is String or value is StringName:
		return _renamed_text(str(value), written, spelled)
	if value is PackedStringArray:
		var texts: PackedStringArray = PackedStringArray()
		for text: String in value:
			texts.append(_renamed_text(text, written, spelled))
		return texts
	if value is Array:
		return (value as Array).map(func(entry: Variant) -> Variant: return renamed(entry, written, spelled))
	if value is Dictionary:
		var table: Dictionary = {}
		for key: Variant in value:
			table[renamed(key, written, spelled)] = renamed(value[key], written, spelled)
		return table
	return value


## One text of a setting: the path itself, with the star of an autoload in front or the language of a remap behind, or
## code that has the path in quotes. The path inside a longer name or a sentence is not one the note found.
static func _renamed_text(text: String, written: String, spelled: String) -> String:
	var path: String = text.trim_prefix("*")
	if path == written or path.begins_with(written + ":"):
		return text.left(text.length() - path.length()) + spelled + path.substr(written.length())
	return FileNames.corrected("res://setting.gd", text, written, spelled)


## Whether writing the file could cost somebody unsaved work: a scene that is open, a script with unsaved text, a sheet
## with unsaved rows.
static func _is_being_edited(path: String, dock: Variant) -> bool:
	if dock != null and dock.get("_external_watcher") != null and bool(dock.get("_external_watcher").held_unsaved(path)):
		return true
	if dock != null and dock.has_method("_scripts_with_unsaved_changes") and (dock.call("_scripts_with_unsaved_changes") as Dictionary).has(path):
		return true
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return false
	return (Engine.get_singleton("EditorInterface").call("get_open_scenes") as PackedStringArray).has(path)


## Tells Godot and any open sheet that the file reads differently now.
static func _show_again(path: String, dock: Variant) -> void:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		(Engine.get_singleton("EditorInterface").call("get_resource_filesystem") as Object).call("update_file", path)
	var watcher: Object = dock.get("_external_watcher") if dock != null else null
	if watcher == null:
		return
	if str(watcher.call("watched_path")) == path:
		watcher.call("reload_external_sheet")
	watcher.call("reread_clean_tabs", {path: true})

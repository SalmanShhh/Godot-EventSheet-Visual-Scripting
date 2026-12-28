# Godot EventSheets - the one way a file of the project is written over.
#
# The new bytes go to a temporary file beside the target, are read back, and are then renamed over it.
# On Windows that rename removes the target first and moves the temporary file afterwards, so a scanner or
# a sync client holding the temporary file open can leave no file at all: the rename is tried again for a
# moment, and if the target is gone the old bytes are put back. The answer says which of the two a failed
# write left, so no message claims a file is untouched without it being so.
#
# A script written over is told to Godot at once (`tell_godot`): the editor otherwise reads it again only when its
# window gets the focus back, and until then its Script tab shows, and saves, the text from before the write.
#
# Loaded by path, so nothing that never writes a file compiles it.
@tool
extends RefCounted

## The file holds the new bytes.
const WRITTEN := 0
## Nothing was written and the file is as it was (or there was none and there is none).
const REFUSED := 1
## Nothing was written and the file does NOT hold what it held. The new bytes are in the temporary file.
const DAMAGED := 2

const TEMP_ENDING := ".efwrite.tmp"
const BOM: Array = [0xEF, 0xBB, 0xBF]
const RETRIES := 20
const RETRY_MSEC := 50
## The plugin's own scripts, which the running editor is made of: saving one reloads the plugin by its own road.
const OWN_SCRIPTS: PackedStringArray = ["res://addons/eventsheet/", "res://addons/eventforge/"]


static func write(path: String, bytes: PackedByteArray) -> int:
	var had: bool = FileAccess.file_exists(path)
	if had and is_read_only(path):
		return REFUSED
	var before: PackedByteArray = FileAccess.get_file_as_bytes(path) if had else PackedByteArray()
	var written_before: int = FileAccess.get_modified_time(path) if had else 0
	var temp_path: String = path + TEMP_ENDING
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return REFUSED
	file.store_buffer(bytes)
	file.close()
	var absolute_temp: String = ProjectSettings.globalize_path(temp_path)
	# Read back before it replaces anything, which catches a disk that filled up without saying so.
	if FileAccess.get_file_as_bytes(temp_path) != bytes:
		DirAccess.remove_absolute(absolute_temp)
		return REFUSED
	for attempt: int in range(RETRIES):
		if DirAccess.rename_absolute(absolute_temp, ProjectSettings.globalize_path(path)) == OK:
			tell_godot(path, written_before)
			return WRITTEN
		OS.delay_msec(RETRY_MSEC)
	if had and not _holds(path, before):
		var back: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if back != null:
			back.store_buffer(before)
			back.close()
		if not _holds(path, before):
			return DAMAGED
	DirAccess.remove_absolute(absolute_temp)
	return REFUSED


## Brings the editor's copy of a script written from here up to date: an open Script tab, or else the text of the
## loaded script, which is what a tab opened later shows and saves. A tab holding typing that is not saved is not
## replaced: Godot asks which to keep. Call it after any write of a `.gd` that does not go through `write`. Nothing
## happens outside the editor, or for a script nothing has loaded.
## Godot is deliberately not told through its file list (`update_file`): every listener then reads the project's
## files again, most of a second on a large project. `written_before` is the time the file had until this write.
static func tell_godot(path: String, written_before: int = 0) -> void:
	if not Engine.is_editor_hint() or not Engine.has_singleton(&"EditorInterface") or not is_told_about(path):
		return
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		tell_godot.call_deferred(path, written_before)
		return
	var scripts: Object = Engine.get_singleton(&"EditorInterface").call(&"get_script_editor")
	if scripts != null and scripts.has_method(&"reload_open_files"):
		for open: Script in scripts.call(&"get_open_scripts"):
			if open.resource_path == path:
				_reload_tab.call_deferred(path, written_before)
				return
	refresh_loaded(path)


## Godot's own reading of changed files, which asks first where the tab holds typing. It goes by the time of a
## file, in whole seconds, so a tab read or saved in the same second as this write is not seen to be out of date.
## Such a tab is given the text here, as Godot would have done. Where Godot has to ask, the same bytes are written
## once more when the second is over, and it asks then.
static func _reload_tab(path: String, written_before: int) -> void:
	Engine.get_singleton(&"EditorInterface").call(&"get_script_editor").call(&"reload_open_files")
	if not _is_tab_behind(path):
		return
	var tab: TextEdit = _tab_of(path)
	if tab.get_version() == tab.get_saved_version() and _reloads_unasked():
		give_text(load(path) as Script, tab, FileAccess.get_file_as_string(path))
	elif written_before == FileAccess.get_modified_time(path):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		await (Engine.get_main_loop() as SceneTree).create_timer(1.0).timeout
		if _holds(path, bytes) and _is_tab_behind(path):
			write(path, bytes)


## The text of the Script tab showing `path`, or null. Godot lists its tabs and its open scripts in the same
## order, the tabs of other text files among the first only.
static func _tab_of(path: String) -> TextEdit:
	var scripts: Object = Engine.get_singleton(&"EditorInterface").call(&"get_script_editor")
	var tabs: Array = scripts.call(&"get_open_script_editors").filter(func(tab: Object) -> bool:
		return tab.get_class() == "ScriptTextEditor")
	var open: Array = scripts.call(&"get_open_scripts")
	if tabs.size() != open.size():
		return null
	for index: int in range(open.size()):
		if (open[index] as Script).resource_path == path:
			return tabs[index].call(&"get_base_editor") as TextEdit
	return null


## True when a tab shows `path` with another text than the file has, line endings aside.
static func _is_tab_behind(path: String) -> bool:
	var tab: TextEdit = _tab_of(path)
	return tab != null and FileAccess.file_exists(path) and other_text(tab.text, FileAccess.get_file_as_string(path))


static func other_text(shown: String, held: String) -> bool:
	return shown.replace("\r", "") != held.replace("\r", "")


## False when the reader has asked Godot to ask before it reads any changed script again.
static func _reloads_unasked() -> bool:
	return bool(Engine.get_singleton(&"EditorInterface").call(&"get_editor_settings").call(
		&"get_setting", "text_editor/behavior/files/auto_reload_scripts_on_external_change"))


## Puts the text a file holds in its script and in the tab, which stays at its line and counts as saved.
static func give_text(script: Script, tab: TextEdit, text: String) -> void:
	script.source_code = text
	script.reload(true)
	var at: Vector2i = Vector2i(tab.get_caret_column(), tab.get_caret_line())
	var scrolled: Vector2 = Vector2(tab.scroll_horizontal, tab.scroll_vertical)
	tab.text = text
	tab.set_caret_line(at.y)
	tab.set_caret_column(at.x)
	tab.scroll_horizontal = int(scrolled.x)
	tab.scroll_vertical = scrolled.y
	tab.tag_saved_version()


## Gives a script Godot has loaded, and no tab shows, the text its file now holds. The script is not reloaded, so
## a running `@tool` script or autoload goes on as it was until Godot reads it again, as it always has.
static func refresh_loaded(path: String) -> void:
	if not ResourceLoader.has_cached(path):
		return
	var script: GDScript = load(path) as GDScript
	if script != null:
		script.source_code = FileAccess.get_file_as_string(path)


## True for a script Godot may hold a copy of: a `.gd` of the project that is not the plugin's own.
static func is_told_about(path: String) -> bool:
	if not path.begins_with("res://") or path.get_extension().to_lower() != "gd":
		return false
	for folder: String in OWN_SCRIPTS:
		if path.begins_with(folder):
			return false
	return true


static func _holds(path: String, bytes: PackedByteArray) -> bool:
	return FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path) == bytes


## True for a file marked read-only, where the system keeps such a mark that a rename would not respect.
static func is_read_only(path: String) -> bool:
	return OS.get_name() in ["Windows", "macOS"] and FileAccess.get_read_only_attribute(path)


## `text` as UTF-8, with a byte order mark in front when `bom`: reading a file as a string takes it off.
static func text_bytes(text: String, bom: bool = false) -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray(BOM) if bom else PackedByteArray()
	bytes.append_array(text.to_utf8_buffer())
	return bytes


static func starts_with_bom(bytes: PackedByteArray) -> bool:
	return bytes.size() >= 3 and bytes[0] == BOM[0] and bytes[1] == BOM[1] and bytes[2] == BOM[2]


## True when `bytes` are UTF-8 text. Asked of the bytes, because reading them as a string replaces what it
## cannot read and writing that string back would change lines nobody touched.
static func is_utf8(bytes: PackedByteArray) -> bool:
	var size: int = bytes.size()
	var at: int = 0
	while at < size:
		var lead: int = bytes[at]
		if lead < 0x80:
			if lead == 0:
				return false
			at += 1
			continue
		var more: int = 0
		var low: int = 0x80
		var high: int = 0xBF
		if lead >= 0xC2 and lead <= 0xDF:
			more = 1
		elif lead >= 0xE0 and lead <= 0xEF:
			more = 2
			low = 0xA0 if lead == 0xE0 else 0x80
			high = 0x9F if lead == 0xED else 0xBF
		elif lead >= 0xF0 and lead <= 0xF4:
			more = 3
			low = 0x90 if lead == 0xF0 else 0x80
			high = 0x8F if lead == 0xF4 else 0xBF
		if more == 0 or at + more >= size:
			return false
		if bytes[at + 1] < low or bytes[at + 1] > high:
			return false
		for next: int in range(2, more + 1):
			if bytes[at + next] < 0x80 or bytes[at + next] > 0xBF:
				return false
		at += more + 1
	return true


## True for a file that exists and is not UTF-8 text.
static func is_foreign_text(path: String) -> bool:
	return FileAccess.file_exists(path) and not is_utf8(FileAccess.get_file_as_bytes(path))

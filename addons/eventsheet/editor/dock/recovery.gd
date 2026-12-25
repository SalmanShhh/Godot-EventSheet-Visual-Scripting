# Godot EventSheets - sheets that had unsaved changes when the workspace went away
#
# Godot closes without ever calling the plugin's save hook when its own shared undo history is unsaved:
# it asks "Save modified resources before closing?" instead, and Save & Quit saves only resources. An
# untitled sheet has no file to save at all, and switching the plugin off asks nothing. So before the
# workspace is freed, every unsaved sheet is copied here, and the next start OFFERS them. Nothing is
# applied by itself: the person may have answered Don't Save, and only they know.
#
# One folder per closing: each sheet as the script it would have written and as a resource (the whole
# sheet, whether it compiles or not), and a manifest written last, so a folder cut short by a crash is
# never offered. A script sheet comes back from its text, which keeps every byte; the resource copy
# sorts the keys of every dictionary, so it is used only for a sheet with no script or one that does not
# compile. Folders are kept after they are answered, the newest KEPT_SETS of them.
#
# A sheet opened from here stays offered until its tab is saved or closed, so an editor that dies first
# asks again. The tab carries which kept sheet it holds (TAB_KEY).
#
# user:// is shared by every project of the same name, so each folder says which project's it is and only
# that project is offered it.
#
# Loaded by path by the plugin: when the workspace is freed, and at start only if the folder exists.
@tool
extends RefCounted

const ROOT := "user://eventsheet_recovery"
const MANIFEST := "manifest.json"
const KEPT_SETS := 10
## Tab entry: the kept sheet this tab holds, {folder, index}, until it is saved or closed.
const TAB_KEY := "kept_from"
const COMPILER_PATH := "res://addons/eventforge/compiler/sheet_compiler.gd"
const UNSAVED_PATH := "res://addons/eventsheet/editor/dock/unsaved_sheets.gd"
const RESOURCE_FILE_PATH := "res://addons/eventsheet/editor/dock/sheet_resource_file.gd"
const SMALL_PROMPT_PATH := "res://addons/eventsheet/editor/small_prompt.gd"

## Where the copies go when something other than the default is wanted (a test's own folder).
static var root_override: String = ""


static func root() -> String:
	return root_override if not root_override.is_empty() else ROOT


## Copies every unsaved sheet of `dock` into a new folder. Returns how many were kept.
static func keep(dock: Control) -> int:
	var indexes: Array[int] = load(UNSAVED_PATH).unsaved_indexes(dock)
	if indexes.is_empty():
		return 0
	var folder: String = "%s/%d-%d" % [root(), int(Time.get_unix_time_from_system()), Time.get_ticks_usec()]
	var entries: Array = []
	var held: Array[Dictionary] = []
	for index: int in indexes:
		var tab: Dictionary = dock._open_tabs[index]
		var sheet: EventSheetResource = tab.get("sheet") as EventSheetResource
		if sheet == null:
			continue
		var stem: String = "%02d" % entries.size()
		var file: String = sheet.external_source_path
		if file.is_empty():
			file = str(tab.get("path", ""))
		if file.is_empty():
			file = sheet.resource_path
		if _nothing_to_lose(sheet, file):
			settle(tab)
			continue
		DirAccess.make_dir_recursive_absolute(folder)
		var kept_as: String = ""
		if ResourceSaver.save(sheet.duplicate(true), "%s/%s.tres" % [folder, stem]) == OK:
			kept_as = stem + ".tres"
		var compiled: Dictionary = load(COMPILER_PATH).echo(sheet)
		var text: String = str(compiled.get("output", ""))
		var text_file: FileAccess = FileAccess.open("%s/%s.gd.txt" % [folder, stem], FileAccess.WRITE)
		if text_file != null:
			text_file.store_string(text)
			text_file.close()
		if kept_as.is_empty() and text_file == null:
			push_warning("EventSheets: the unsaved changes of %s could not be kept." % load(UNSAVED_PATH).file_name(tab))
			continue
		held.append(tab)
		entries.append({"name": load(UNSAVED_PATH).file_name(tab), "file": file, "sheet": kept_as,
			"text": stem + ".gd.txt", "script": not sheet.external_source_path.is_empty(),
			"compiles": bool(compiled.get("success", false)),
			"opened": str(tab.get("disk_md5", ""))})
	if entries.is_empty():
		return 0
	_write_manifest(folder, {"at": int(Time.get_unix_time_from_system()), "sheets": entries, "answered": false,
		"project": project()})
	# The copies just written replace the ones these tabs were opened from.
	for tab: Dictionary in held:
		settle(tab)
	_prune()
	return entries.size()


## The open project's own folder, spelled the same way on every start.
static func project() -> String:
	var folder: String = ProjectSettings.globalize_path("res://").simplify_path()
	return folder.to_lower() if OS.get_name() == "Windows" else folder


## True for a manifest of this project. One written before folders said whose they were counts as this one.
static func _is_ours(manifest: Dictionary) -> bool:
	return str(manifest.get("project", project())) == project()


## The sheets still to be offered, oldest closing first: each the manifest's entry with its "folder" and
## the time "at". A sheet whose file already holds exactly what was kept has lost nothing and is left out.
static func pending() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for folder: String in _sets():
		var manifest: Dictionary = _read_manifest(folder)
		if manifest.is_empty() or bool(manifest.get("answered", false)) or not _is_ours(manifest):
			continue
		var sheets: Array = manifest.get("sheets", [])
		for index: int in range(sheets.size()):
			var entry: Dictionary = (sheets[index] as Dictionary).duplicate()
			if bool(entry.get("answered", false)):
				continue
			entry["index"] = index
			var file: String = str(entry.get("file", ""))
			if bool(entry.get("script", false)) and FileAccess.file_exists(file) \
					and FileAccess.get_file_as_string(file) == FileAccess.get_file_as_string("%s/%s" % [folder, entry.get("text", "")]):
				continue
			if not bool(entry.get("script", false)) and not str(entry.get("sheet", "")).is_empty() \
					and _nothing_to_lose(_read_resource(folder, str(entry.get("sheet", ""))), file):
				continue
			entry["folder"] = folder
			entry["at"] = int(manifest.get("at", 0))
			found.append(entry)
	return found


## True for a sheet whose loss would lose nothing: an untitled one with no rows, or a resource sheet whose
## file already holds it. A script sheet is compared by its text, where it is offered.
static func _nothing_to_lose(sheet: EventSheetResource, file: String) -> bool:
	if sheet == null or not sheet.external_source_path.is_empty():
		return false
	if file.is_empty():
		return sheet.events.is_empty() and sheet.functions.is_empty() and sheet.variables.is_empty()
	return load(RESOURCE_FILE_PATH).holds(file, sheet)


static func _read_resource(folder: String, file_name: String) -> EventSheetResource:
	return ResourceLoader.load("%s/%s" % [folder, file_name], "", ResourceLoader.CACHE_MODE_IGNORE) as EventSheetResource


## These kept sheets have been answered: their copies stay, and they are not offered again. A folder is
## done once every sheet in it is.
static func answered(entries: Array[Dictionary]) -> void:
	for entry: Dictionary in entries:
		var folder: String = str(entry.get("folder", ""))
		var manifest: Dictionary = _read_manifest(folder)
		var sheets: Array = manifest.get("sheets", [])
		var index: int = int(entry.get("index", -1))
		if index < 0 or index >= sheets.size():
			continue
		(sheets[index] as Dictionary)["answered"] = true
		manifest["answered"] = sheets.all(func(sheet: Dictionary) -> bool: return bool(sheet.get("answered", false)))
		_write_manifest(folder, manifest)


## The tab was saved or closed, so the kept sheet it was opened from is not offered again.
static func settle(tab: Dictionary) -> void:
	if not tab.has(TAB_KEY):
		return
	answered([tab[TAB_KEY]] as Array[Dictionary])
	tab.erase(TAB_KEY)


## Opens each kept sheet in a tab of `dock`, unsaved, so only a Save writes it. A sheet whose file is
## open with nothing unsaved takes that tab. Returns how many opened.
static func open_in(dock: Control, entries: Array[Dictionary]) -> int:
	var opened: int = 0
	for entry: Dictionary in entries:
		var sheet: EventSheetResource = _read_sheet(entry)
		if sheet == null:
			dock._set_status(EventSheetL10n.translate("The kept copy of %s could not be read. It is still in %s.") % [str(entry.get("name", "")), str(entry.get("folder", ""))], true)
			continue
		var file: String = str(entry.get("file", ""))
		sheet.read_only = false
		dock._sync_active_tab_state()
		var at: int = -1
		for index: int in range(dock._open_tabs.size()):
			if not file.is_empty() and dock._external_watcher.file_of(index) == file \
					and not bool(dock._open_tabs[index].get("dirty", false)):
				at = index
				break
		if not file.is_empty() and not bool(entry.get("script", false)):
			sheet.take_over_path(file)
		if at >= 0:
			dock._open_tabs[at] = {"sheet": sheet, "path": file, "dirty": true, "group": dock._open_tabs[at].get("group", "")}
			dock._activate_tab(at)
		else:
			dock._open_sheet_in_tab(sheet, file)
		dock._dirty = true
		dock._sync_active_tab_state()
		dock._open_tabs[dock._active_tab_index][TAB_KEY] = {"folder": entry.get("folder", ""), "index": entry.get("index", 0)}
		# What the sheet was opened from then, not what the file holds now: a file changed since is asked about.
		var was: String = str(entry.get("opened", ""))
		dock._external_watcher.remember(was)
		dock._refresh_tab_bar()
		dock._refresh_title_strip()
		dock._preview_glue._refresh_preview_banner()
		opened += 1
	if opened > 0:
		dock._set_status(EventSheetL10n.translate("Opened %d sheet(s) with their unsaved changes. Press Save to keep them.") % opened)
	return opened


## The question at start. `workspace` builds and shows the sheet editor and answers it.
static func offer(host: Node, workspace: Callable) -> ConfirmationDialog:
	var entries: Array[Dictionary] = pending()
	if entries.is_empty():
		return null
	var list: Array = []
	var zone: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	for entry: Dictionary in entries:
		list.append([str(entry.get("name", "")), Time.get_datetime_string_from_unix_time(int(entry.get("at", 0)) + zone, true).left(16)])
	return load(SMALL_PROMPT_PATH).open(host, {
		"title": EventSheetL10n.translate("Open the sheets that had unsaved changes?"),
		"say": EventSheetL10n.translate("These sheets had changes that were not saved when Godot closed or the plugin was switched off."),
		"list": list,
		"note": EventSheetL10n.translate("Open them shows each in a tab, still unsaved: no file is written until you press Save. Later asks again at the next start. Stop asking keeps the copies in %s.") % ROOT,
		"main": EventSheetL10n.translate("Open them"),
		"cancel": EventSheetL10n.translate("Later"),
		"also": EventSheetL10n.translate("Stop asking"),
		"on_also": func() -> void: answered(entries),
		"on_main": func() -> void:
			var dock: Control = await workspace.call()
			if dock != null:
				open_in(dock, entries),
	})


static func _read_sheet(entry: Dictionary) -> EventSheetResource:
	var folder: String = str(entry.get("folder", ""))
	if bool(entry.get("script", false)) and bool(entry.get("compiles", false)):
		var text: String = FileAccess.get_file_as_string("%s/%s" % [folder, entry.get("text", "")])
		var read: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(text, true, str(entry.get("file", "")))
		if read != null:
			read.external_source_path = str(entry.get("file", ""))
			if str(load(COMPILER_PATH).echo(read).get("output", "")) == text:
				return read
	var kept: String = str(entry.get("sheet", ""))
	if kept.is_empty():
		return null
	var whole: EventSheetResource = _read_resource(folder, kept)
	if whole != null:
		whole.resource_path = ""
	return whole


static func _sets() -> PackedStringArray:
	var folders: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(root()):
		return folders
	for name: String in DirAccess.get_directories_at(root()):
		folders.append("%s/%s" % [root(), name])
	folders.sort()
	return folders


static func _prune() -> void:
	var folders: PackedStringArray = PackedStringArray()
	for folder: String in _sets():
		if _is_ours(_read_manifest(folder)):
			folders.append(folder)
	for index: int in range(folders.size() - KEPT_SETS):
		# An unanswered set is never dropped: nobody has been asked about it yet.
		if not bool(_read_manifest(folders[index]).get("answered", false)):
			continue
		for name: String in DirAccess.get_files_at(folders[index]):
			DirAccess.remove_absolute("%s/%s" % [folders[index], name])
		DirAccess.remove_absolute(folders[index])


static func _read_manifest(folder: String) -> Dictionary:
	var path: String = "%s/%s" % [folder, MANIFEST]
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## Written beside and renamed into place, so it is whole or absent.
static func _write_manifest(folder: String, manifest: Dictionary) -> void:
	var writer: GDScript = load("res://addons/eventforge/safe_file.gd")
	writer.write("%s/%s" % [folder, MANIFEST], writer.text_bytes(JSON.stringify(manifest, "\t")))

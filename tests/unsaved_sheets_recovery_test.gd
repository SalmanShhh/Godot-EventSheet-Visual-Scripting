# Godot EventSheets - unsaved sheets are kept when the workspace goes away, and only offered
#
# Godot can close without calling the plugin's save hook, an untitled sheet has no file to save, and
# switching the plugin off asks nothing. Every unsaved sheet is copied before the workspace is freed.
# The next workspace can open them, unsaved; no file is written until the person presses Save.
@tool
class_name UnsavedSheetsRecoveryTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const RECOVERY := preload("res://addons/eventsheet/editor/dock/recovery.gd")
const P := "unsaved_sheets_recovery_test"
const OPENED := "extends Node\n\nconst REST: Dictionary = {\"zoom\": 1.0, \"blur\": 0.0}\n\nvar hp: int = 1\n\n\nfunc _ready() -> void:\n\thp = 2\n"


static func run() -> bool:
	var rows: Array = []
	RECOVERY.root_override = SUPPORT.own_path("recovery")
	var path: String = SUPPORT.own_path("recovery_sheet.gd")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(OPENED)
	file.close()

	var closing: EventSheetEditor = EventSheetEditor.new()
	closing.setup(EventSheetResource.new())
	rows.append(["nothing unsaved keeps nothing", RECOVERY.keep(closing), 0])
	var untitled: EventSheetResource = closing._current_sheet
	untitled.events.append(_line("# only in an untitled sheet"))
	closing._dirty = true
	closing._load_sheet_from_path(path)
	closing._current_sheet.read_only = false
	closing._current_sheet.events.append(_line("# added and not saved"))
	closing._dirty = true
	var written: String = str(EventSheetCompiler.echo(closing._current_sheet).get("output", ""))
	rows.append(["both unsaved sheets are kept", RECOVERY.keep(closing), 2])
	closing.free()

	var entries: Array[Dictionary] = RECOVERY.pending()
	rows.append_array([
		["both are offered", entries.size(), 2],
		["and nothing was written over the file", FileAccess.get_file_as_string(path), OPENED],
	])

	var next: EventSheetEditor = EventSheetEditor.new()
	next.setup(EventSheetResource.new())
	next._load_sheet_from_path(path)
	var tabs: int = next._open_tabs.size()
	rows.append(["both open", RECOVERY.open_in(next, entries), 2])
	rows.append(["opened and not saved, they are still offered", RECOVERY.pending().size(), 2])
	var script_tab: int = -1
	var untitled_text: String = ""
	for index: int in range(next._open_tabs.size()):
		var sheet: EventSheetResource = next._open_tabs[index]["sheet"]
		if sheet.external_source_path == path:
			script_tab = index
		elif bool(next._open_tabs[index].get("dirty", false)):
			untitled_text = str(EventSheetCompiler.echo(sheet).get("output", ""))
	rows.append_array([
		["the script takes its own clean tab, the untitled one a new tab", next._open_tabs.size(), tabs + 1],
		["the untitled sheet holds its line", untitled_text.contains("# only in an untitled sheet"), true],
		["the script's tab is unsaved", bool(next._open_tabs[script_tab].get("dirty", false)), true],
		["and reads exactly as it was left", str(EventSheetCompiler.echo(next._open_tabs[script_tab]["sheet"]).get("output", "")), written],
		["opening wrote nothing", FileAccess.get_file_as_string(path), OPENED],
	])
	next._activate_tab(script_tab)
	next._sheet_io._on_save_requested()
	rows.append(["Save then writes it", FileAccess.get_file_as_string(path), written])
	rows.append(["and only the other is still offered", RECOVERY.pending().size(), 1])
	for index: int in range(next._open_tabs.size()):
		if next._open_tabs[index].has(RECOVERY.TAB_KEY) and index != script_tab:
			next._close_tab(index)
			break
	rows.append(["closing its tab answers that one", RECOVERY.pending().size(), 0])
	next.free()

	# A file changed after the sheet was kept is not written over without the question.
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(OPENED)
	file.close()
	var third: EventSheetEditor = EventSheetEditor.new()
	third.setup(EventSheetResource.new())
	third._load_sheet_from_path(path)
	third._current_sheet.read_only = false
	third._current_sheet.events.append(_line("# kept"))
	third._dirty = true
	RECOVERY.keep(third)
	third.free()
	var theirs: String = OPENED.replace("hp = 2", "hp = 3")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(theirs)
	file.close()
	var fourth: EventSheetEditor = EventSheetEditor.new()
	fourth.setup(EventSheetResource.new())
	RECOVERY.open_in(fourth, RECOVERY.pending())
	fourth._sheet_io._on_save_requested()
	rows.append(["a kept sheet does not write over a newer file", FileAccess.get_file_as_string(path), theirs])
	fourth.free()

	# Another project of the same name shares user://, and is offered nothing of this one's.
	RECOVERY.answered(RECOVERY.pending())
	var fifth: EventSheetEditor = EventSheetEditor.new()
	fifth.setup(EventSheetResource.new())
	fifth._current_sheet.events.append(_line("# from elsewhere"))
	fifth._dirty = true
	RECOVERY.keep(fifth)
	fifth.free()
	var manifest_path: String = str(RECOVERY.pending()[0]["folder"]).path_join(RECOVERY.MANIFEST)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	manifest["project"] = "c:/somewhere/else/"
	file = FileAccess.open(manifest_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(manifest))
	file.close()
	rows.append(["another project's sheets are not offered", RECOVERY.pending().size(), 0])

	# Nothing to lose, nothing to ask: an emptied untitled sheet, and a .tres that already is its file.
	RECOVERY.root_override = SUPPORT.own_path("recovery_nothing")
	var resource_path: String = SUPPORT.own_path("recovery_resource.tres")
	var stored: EventSheetResource = EventSheetResource.new()
	stored.events.append(_line("# stored"))
	ResourceSaver.save(stored, resource_path)
	var sixth: EventSheetEditor = EventSheetEditor.new()
	sixth.setup(EventSheetResource.new())
	sixth._dirty = true
	sixth._load_sheet_from_path(resource_path)
	sixth._dirty = true
	rows.append(["neither is kept", RECOVERY.keep(sixth), 0])
	sixth._current_sheet.events.append(_line("# not in the file"))
	rows.append(["a .tres that differs from its file is", RECOVERY.keep(sixth), 1])
	ResourceSaver.save(sixth._current_sheet, resource_path)
	rows.append(["and is not offered once the file holds it", RECOVERY.pending().size(), 0])
	sixth.free()

	for backup: String in EventSheetBackups.list_backups(path):
		DirAccess.remove_absolute(backup)
	RECOVERY.root_override = ""
	return SUPPORT.pins(P, rows)


static func _line(text: String) -> RawCodeRow:
	var row: RawCodeRow = RawCodeRow.new()
	row.code = text
	return row

# EventForge test - a door that builds the workspace opens its file while last session's tabs are
# still coming back. The file must not be read into a second tab, and the tab the person asked for
# stays in front.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var first: String = SUPPORT.own_path("session_first.gd")
	var asked: String = SUPPORT.own_path("session_asked.gd")
	var last: String = SUPPORT.own_path("session_last.gd")
	for path: String in [first, asked, last]:
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		file.store_string("extends Node\n")
		file.close()
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup()
	var session_file: String = SUPPORT.own_path("session_tabs.cfg")
	var saved: ConfigFile = ConfigFile.new()
	saved.set_value("session", "paths", PackedStringArray([first, asked, last]))
	saved.set_value("session", "active", 2)
	saved.save(session_file)
	dock._session.session_path = session_file
	# The door's open, then the restore that was waiting behind it.
	dock.open_or_focus_sheet(asked)
	dock._session.restore()
	var copies: int = 0
	for tab: Dictionary in dock._open_tabs:
		var sheet: EventSheetResource = tab.get("sheet")
		if sheet != null and sheet.external_source_path == asked:
			copies += 1
	var passed: bool = SUPPORT.check("session_restore_open_door_test",
		"a file a door opened is restored into its own tab", copies, 1)
	passed = SUPPORT.check("session_restore_open_door_test",
		"the tab the person asked for stays in front", str(dock._current_sheet_path), asked) and passed
	dock.free()
	return passed

# The editor keeps its own copy of every script it has loaded, and reads a changed file again only when its
# window gets the focus back. So a script written from the plugin is told to it at once: otherwise the Script
# tab shows the text from before the write, and saving there takes the written rows out of the file. The
# editor's half is seen only in a running editor; held here are which files it is asked about, and that every
# place writing a script past the one safe writer asks too.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "script_refresh_test"
const SAFE_FILE := preload("res://addons/eventforge/safe_file.gd")

## The files that write a script with FileAccess of their own.
const OWN_WRITERS: PackedStringArray = [
	"res://addons/eventforge/packed_list_doctor.gd",
	"res://addons/eventsheet/api/eventsheets.gd",
	"res://addons/eventsheet/editor/dock/author_loop.gd",
	"res://addons/eventsheet/editor/dock/path_references.gd",
	"res://addons/eventsheet/editor/dock/project_find.gd",
]


static func run() -> bool:
	var rows: Array = [
		["a script of the project is told", SAFE_FILE.is_told_about("res://player.gd"), true],
		["whatever the case of its ending", SAFE_FILE.is_told_about("res://Player.GD"), true],
		["a sheet saved as a resource is not a script", SAFE_FILE.is_told_about("res://player.tres"), false],
		["a preview outside the project is not", SAFE_FILE.is_told_about("user://preview.gd"), false],
		["the plugin's own editor scripts keep their own road",
			SAFE_FILE.is_told_about("res://addons/eventsheet/editor/l10n.gd"), false],
		["and its compiler", SAFE_FILE.is_told_about("res://addons/eventforge/safe_file.gd"), false],
		["a pack is a script like any other",
			SAFE_FILE.is_told_about("res://eventsheet_addons/juice/juice_addon.gd"), true],
	]
	for path: String in OWN_WRITERS:
		rows.append(["%s tells the editor what it wrote" % path.get_file(),
			FileAccess.get_file_as_string(path).contains("tell_godot("), true])
	# Outside the editor the call does nothing, so a game, a test or a command line tool may make it freely.
	var written: String = SUPPORT.own_path("told.gd")
	var bytes: PackedByteArray = SAFE_FILE.text_bytes("extends Node\n")
	rows.append(["a write still answers that it wrote", SAFE_FILE.write(written, bytes), SAFE_FILE.WRITTEN])
	rows.append(["and the file holds the bytes", FileAccess.get_file_as_string(written), "extends Node\n"])
	return SUPPORT.pins(TEST_NAME, rows)

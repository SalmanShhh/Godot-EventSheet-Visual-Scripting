# Godot EventSheets - nothing of the plugin asks for a scan of the project while Godot reads its scripts.
#
# A scan in that time can crash Godot 4.7. So every scan goes through project_reading.gd, which waits, and the
# files an action has just written are told to Godot one by one.
@tool
class_name ScanGuardTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "scan_guard_test"
const READING_PATH := "res://addons/eventsheet/editor/project_reading.gd"

## The lines that may name a scan, per file: the guarded one itself, the library's (it waits first), an open
## scene's in a session that is not reading, and the shipped text of the action Rescan Project Files.
const ALLOWED: Dictionary = {
	"res://addons/eventsheet/editor/project_reading.gd": 1,
	"res://addons/eventsheet/editor/dock/behaviour_library_flow.gd": 1,
	"res://addons/eventsheet/editor/dock/scene_values.gd": 1,
	"res://addons/eventforge/registration/modules/tooling_aces.gd": 1,
}


static func run() -> bool:
	var reading: GDScript = load(READING_PATH)
	var found: Dictionary = {}
	_count("res://addons", RegEx.create_from_string("(?i)(filesystem(\\(\\))?|file_system|files|scanned\\w*)\\.(scan|scan_sources)\\b|[\"'](scan|scan_sources)[\"']\\s*[,)]"), found)
	var done_at: Callable = reading.done_at
	var counts: Array[int] = [400, 100]
	var one_by_one: Callable = reading.takes_one_by_one
	return SUPPORT.pins(P, [
		["no other file of the plugin asks for a scan", found, ALLOWED],
		["a script in a folder Godot lists is told alone", one_by_one.call("res://a.gd", true), true],
		["a new folder takes a scan", one_by_one.call("res://new/a.gd", false), false],
		["and so does a picture, which is imported", one_by_one.call("res://icon.png", true), false],
		["a first scan that outlasts the two minutes does not end the wait", done_at.call(8000, 200000, 8500, true, false, counts), 260000],
		["one that ends just before them does not either", done_at.call(8000, 110000, 8500, true, false, counts), 170000],
		["a short one leaves two minutes", done_at.call(8000, 9000, 8500, true, false, counts), 128000],
	])


## Lines that match, per script under `folder`. A comment is not a call.
static func _count(folder: String, pattern: RegEx, found: Dictionary) -> void:
	for file_name: String in DirAccess.get_files_at(folder):
		if not file_name.ends_with(".gd"):
			continue
		var path: String = folder.path_join(file_name)
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if not line.strip_edges().begins_with("#") and pattern.search(line) != null:
				found[path] = int(found.get(path, 0)) + 1
	for child: String in DirAccess.get_directories_at(folder):
		_count(folder.path_join(child), pattern, found)

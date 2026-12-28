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
	var is_over: Callable = reading.is_over
	var one_by_one: Callable = reading.takes_one_by_one
	return SUPPORT.pins(P, [
		["no other file of the plugin asks for a scan", found, ALLOWED],
		["a script in a folder Godot lists is told alone", one_by_one.call("res://a.gd", true), true],
		["a new folder takes a scan", one_by_one.call("res://new/a.gd", false), false],
		["and so does a picture, which is imported", one_by_one.call("res://icon.png", true), false],
		["with scripts still to come the wait goes on", is_over.call(300, 119), false],
		["also with one", is_over.call(1, 20), false],
		["when nothing more has come for a minute it ends", is_over.call(1, 120), true],
		["the last script has only just been seen", is_over.call(0, 19), false],
		["ten seconds after it the wait is over", is_over.call(0, 20), true],
		["Godot keeps the scripts it has read loaded, which the wait counts on", _kept_after_reading(), [false, true, false, true]],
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


## Whether a script nobody holds is loaded before it is read and after: a sound one, then one that does not parse.
static func _kept_after_reading() -> Array[bool]:
	var kept: Array[bool] = []
	var sources: PackedStringArray = ["extends Node\n", "extends Node\nvar broken: = = 1\n"]
	for index: int in range(sources.size()):
		var path: String = SUPPORT.own_path("kept_%d.gd" % index)
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		file.store_string(sources[index])
		file.close()
		kept.append(ResourceLoader.has_cached(path))
		load(path)
		kept.append(ResourceLoader.has_cached(path))
	return kept

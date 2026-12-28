# Godot EventSheets - the Save System makes its save folder before it writes.
#
# A Save Directory such as user://saves that nobody made used to save nothing at all. Every road that writes a
# file is driven here into folders that are not there yet, and into one that cannot be made.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME: String = "save_folder_made_test"
const PACK := "res://eventsheet_addons/save_system/save_system_addon.gd"


static func run() -> bool:
	var ok: bool = true
	for format: String in ["config", "json", "binary", "csv", "ini", "xml"]:
		var saver: Node = _saver(SUPPORT.own_path("save_folder_%s" % format).path_join("deeper"))
		saver.set("format", format)
		saver.call("save_value", "gems", 7)
		ok = SUPPORT.check(TEST_NAME, "%s: a value is saved into a new folder" % format, saver.call("load_value", "gems", 0), 7) and ok
		saver.call("delete_slot")
		saver.free()
	var copier: Node = _saver(SUPPORT.own_path("save_folder_copy").path_join("deeper"))
	copier.call("save_value", "gems", 7)
	copier.call("copy_slot", 0, 1)
	ok = SUPPORT.check(TEST_NAME, "a slot is copied there", copier.call("slot_exists", 1), true) and ok
	copier.free()
	# A file stands where the folder should be, so no folder can be made.
	var blocker: String = SUPPORT.own_path("save_folder_blocker")
	FileAccess.open(blocker, FileAccess.WRITE).close()
	var blocked: Node = _saver(blocker.path_join("saves"))
	var reasons: Array = []
	blocked.connect("save_failed", func(_slot: int, reason: String) -> void: reasons.append(reason))
	blocked.call("save_game")
	ok = SUPPORT.check(TEST_NAME, "a folder that cannot be made fails the save, and says so", reasons,
		["slot 0 could not be written - the save folder %s could not be made." % blocker.path_join("saves")]) and ok
	blocked.free()
	return ok


static func _saver(folder: String) -> Node:
	var saver: Node = (load(PACK) as GDScript).new()
	saver.set("save_directory", folder)
	return saver

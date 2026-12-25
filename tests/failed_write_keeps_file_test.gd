# Godot EventSheets - a write that fails never leaves the file missing
#
# On Windows the rename over a file removes it first and moves the temporary file afterwards. Another
# program holding the temporary file open between the two used to leave no file at all, under a message
# saying nothing was overwritten. The test holds the temporary file open itself; where the system lets the
# rename through anyway, the file holds the new text instead. Either way it is never missing.
@tool
class_name FailedWriteKeepsFileTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const SAFE := preload("res://addons/eventforge/safe_file.gd")
const P := "failed_write_keeps_file_test"


static func run() -> bool:
	var rows: Array = []
	var path: String = SUPPORT.own_path("held.gd")
	var temp: String = path + SAFE.TEMP_ENDING
	_put(path, "old\n")
	_put(temp, "stale\n")
	var held: FileAccess = FileAccess.open(temp, FileAccess.READ)
	var wrote: bool = EventSheetCompiler._write_output_if_changed(path, "new\n")
	held.close()
	rows.append_array([
		["the file is still there", FileAccess.file_exists(path), true],
		["holding what the answer says", FileAccess.get_file_as_string(path), "new\n" if wrote else "old\n"],
	])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	rows.append(["a free write then lands", EventSheetCompiler._write_output_if_changed(path, "third\n", true), true])
	rows.append_array([
		["with its byte order mark", SAFE.starts_with_bom(FileAccess.get_file_as_bytes(path)), true],
		["and no temporary file is left", FileAccess.file_exists(temp), false],
		["plain text is UTF-8", SAFE.is_utf8("a € 𝄞\n".to_utf8_buffer()), true],
		["a Latin-1 letter is not", SAFE.is_utf8(PackedByteArray([0x61, 0xE9, 0x0A])), false],
		["a cut sequence is not", SAFE.is_utf8(PackedByteArray([0xE2, 0x82])), false],
		["an overlong one is not", SAFE.is_utf8(PackedByteArray([0xC0, 0xAF])), false],
	])
	return SUPPORT.pins(P, rows)


static func _put(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

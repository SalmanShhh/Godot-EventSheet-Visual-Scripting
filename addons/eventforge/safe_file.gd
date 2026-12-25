# Godot EventSheets - the one way a file of the project is written over.
#
# The new bytes go to a temporary file beside the target, are read back, and are then renamed over it.
# On Windows that rename removes the target first and moves the temporary file afterwards, so a scanner or
# a sync client holding the temporary file open can leave no file at all: the rename is tried again for a
# moment, and if the target is gone the old bytes are put back. The answer says which of the two a failed
# write left, so no message claims a file is untouched without it being so.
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


static func write(path: String, bytes: PackedByteArray) -> int:
	var had: bool = FileAccess.file_exists(path)
	if had and is_read_only(path):
		return REFUSED
	var before: PackedByteArray = FileAccess.get_file_as_bytes(path) if had else PackedByteArray()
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

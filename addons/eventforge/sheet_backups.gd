# Godot EventSheets - save-time backup ring for sheets
#
# Every save of an existing sheet (.tres, .res, or a GDScript-backed .gd) first copies the
# file's pre-save bytes into a per-sheet ring under user://eventsheet_backups/ (outside the project: no git noise,
# no export pollution). The ring keeps the newest N (eventsheets/editor/backup_count,
# default 10; 0 disables) so a bad save, a wrong-sheet overwrite or an editor crash
# never costs more than one save's worth of work - git-grade safety for the
# non-programmer half of the audience who won't have git discipline yet.
#
# Restore goes through the dock (Tools → Sheet Backups…): a backup loads INTO the
# editor as an unsaved change - the user reviews and saves to keep it, so a restore
# never silently rewrites a file (and the pre-restore state is itself backed up by
# the save that follows).
@tool
class_name EventSheetBackups
extends RefCounted

const BACKUPS_ROOT := "user://eventsheet_backups"


static func backup_count() -> int:
	return int(ProjectSettings.get_setting("eventsheets/editor/backup_count", 10))


## Where the rings live when something other than the default is wanted: a test keeps them inside its own
## folder so a run leaves nothing in the shared user folder. Empty means the default root above.
static var root_override: String = ""


## The folder every ring lives under.
static func backups_root() -> String:
	return root_override if not root_override.is_empty() else BACKUPS_ROOT


## One folder per sheet path, flattened so res:// and user:// sheets can't collide.
static func backup_dir_for(sheet_path: String) -> String:
	var sanitized: String = sheet_path.replace("://", "_").replace("/", "_").replace(":", "_")
	return "%s/%s" % [backups_root(), sanitized]


## A sheet's file was renamed or moved: its backup ring goes with it, so Sheet Backups still lists the
## older saves under the new name. Nothing moves when the new name already has a ring of its own.
static func follow(old_path: String, new_path: String) -> void:
	var from: String = backup_dir_for(old_path)
	var to: String = backup_dir_for(new_path)
	if from == to or not DirAccess.dir_exists_absolute(from) or DirAccess.dir_exists_absolute(to):
		return
	DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to))


## All backups of a file, newest first. Filenames are zero-padded sequence numbers
## ("0002.player.tres") so lexicographic order IS age order - timestamps would collide
## on same-second saves.
##
## The ring is keyed on the SEQUENCE PREFIX rather than on a list of sheet extensions, because a
## pack update backs up everything it is about to overwrite - a guide, an icon, a translation table -
## and an extension list silently wrote those into the ring and then never listed them again, so
## nothing pruned them and nothing could restore them. Each file has its own ring folder, so a
## sheet's list is unchanged by this.
static func list_backups(sheet_path: String) -> PackedStringArray:
	var dir_path: String = backup_dir_for(sheet_path)
	var backups: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return backups
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if not dir.current_is_dir() and _is_ring_entry(entry):
			backups.append("%s/%s" % [dir_path, entry])
		entry = dir.get_next()
	dir.list_dir_end()
	backups.sort()
	backups.reverse()
	return backups


## True for a file this ring wrote: four digits, a dot, and the original file's whole name after it.
## Anything else in the folder was not put there by `backup_sheet` and is left alone.
static func _is_ring_entry(entry: String) -> bool:
	if entry.length() < 6 or entry[4] != ".":
		return false
	for index: int in range(4):
		if not entry[index].is_valid_int():
			return false
	return true


## Copies the sheet file's CURRENT bytes into the ring and prunes past backup_count.
## Returns the backup path, or "" when disabled or there's nothing to back up yet.
static func backup_sheet(sheet_path: String) -> String:
	if not FileAccess.file_exists(sheet_path):
		return ""
	return backup_bytes(sheet_path, FileAccess.get_file_as_bytes(sheet_path))


## Puts `current_bytes` into `sheet_path`'s ring as its newest backup - for a version that is not on
## disk, such as the unsaved edits a reload is about to replace. Same pruning and dedup as above.
## `even_when_off` is for a version about to be thrown away: it is kept whatever the setting says, and with
## the setting off nothing older is pruned to make room.
static func backup_bytes(sheet_path: String, current_bytes: PackedByteArray, even_when_off: bool = false) -> String:
	var keep: int = backup_count()
	if keep <= 0 and not even_when_off:
		return ""
	var dir_path: String = backup_dir_for(sheet_path)
	DirAccess.make_dir_recursive_absolute(dir_path)
	var existing: PackedStringArray = list_backups(sheet_path)
	var next_index: int = 1
	if not existing.is_empty():
		# Identical to the newest backup: nothing new to protect - don't churn the ring
		# (GDScript-backed sheets back up on EVERY save now, most of which are no-ops).
		if FileAccess.get_file_as_bytes(existing[0]) == current_bytes:
			return existing[0]
		next_index = int(existing[0].get_file().get_slice(".", 0)) + 1
	var backup_path: String = "%s/%04d.%s" % [dir_path, next_index, sheet_path.get_file()]
	var out: FileAccess = FileAccess.open(backup_path, FileAccess.WRITE)
	if out == null:
		return ""
	out.store_buffer(current_bytes)
	out.close()
	var all_backups: PackedStringArray = list_backups(sheet_path)
	for index in range(keep if keep > 0 else all_backups.size(), all_backups.size()):
		DirAccess.remove_absolute(all_backups[index])
	return backup_path

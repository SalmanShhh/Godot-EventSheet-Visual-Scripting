# Godot EventSheets - the other files a class rename writes, as {path: {"before", "after"}} for the
# one undo step that renames the class: Ctrl+Z then puts every one of them back. Nothing is left
# written by asking. Loaded by path.
@tool
extends RefCounted


## `entries` is what EventSheetHeadActions.rename_class_across() answered for files on disk.
static func of(entries: Array[Dictionary], old_name: String, new_name: String) -> Dictionary:
	var edits: Dictionary = {}
	for entry: Dictionary in entries:
		if bool(entry.get("open", false)):
			continue
		var path: String = str(entry.get("path", ""))
		var before: String = FileAccess.get_file_as_string(path)
		var after: String = before
		if path.get_extension().to_lower() == "gd":
			var lines: PackedStringArray = before.split("\n")
			for index: int in range(lines.size()):
				lines[index] = EventSheetRefactor.rename_in_code(lines[index], old_name, new_name)
			after = "\n".join(lines)
		else:
			# A resource sheet is written the way Godot writes it, read back, and put back as it was.
			var copy: EventSheetResource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as EventSheetResource
			if copy == null or EventSheetRefactor.rename_symbol(copy, old_name, new_name, true) <= 0 \
					or ResourceSaver.save(copy, path) != OK:
				continue
			after = FileAccess.get_file_as_string(path)
			var restore: FileAccess = FileAccess.open(path, FileAccess.WRITE)
			if restore != null:
				restore.store_string(before)
				restore.close()
		if after != before:
			EventSheetBackups.backup_sheet(path)
			edits[path] = {"before": before, "after": after}
	return edits

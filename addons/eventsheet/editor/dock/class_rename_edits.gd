# Godot EventSheets - the other files a class rename writes, as {path: {"before", "after"}} for the
# one undo step that renames the class: Ctrl+Z then puts every one of them back. Nothing is left
# written by asking. Loaded by path.
@tool
extends RefCounted


## `entries` is what EventSheetHeadActions.rename_class_across() answered for files on disk.
static func of(entries: Array[Dictionary], old_name: String, new_name: String) -> Dictionary:
	var edits: Dictionary = {}
	for entry: Dictionary in entries:
		if bool(entry.get("open", false)) or not bool(entry.get("saved", true)):
			continue
		var path: String = str(entry.get("path", ""))
		var before: String = FileAccess.get_file_as_string(path)
		var after: String = before
		if path.get_extension().to_lower() == "gd":
			after = str(EventSheetRefactor.rename_class_in_script(before, old_name, new_name)["text"])
		else:
			# A resource sheet is written the way Godot writes it, read back, and put back as it was.
			var copy: EventSheetResource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as EventSheetResource
			if copy == null or EventSheetRefactor.rename_class(copy, old_name, new_name) <= 0 \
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


## One line per entry for the window that asks, as [file, what is said about it]. `unsaved` holds the
## tabs with changes not saved yet, {path: sheet}: Ctrl+Z does not bring those back.
static func places(entries: Array[Dictionary], unsaved: Dictionary) -> Array:
	var said: Array = []
	for entry: Dictionary in entries:
		var count: int = int(entry.get("count", 0))
		var words: String = EventSheetL10n.translate("1 place") if count == 1 else EventSheetL10n.translate("%d places") % count
		if not bool(entry.get("saved", true)):
			words = EventSheetL10n.translate("not changed: not UTF-8 text")
		elif unsaved.has(entry.get("path", "")):
			words = EventSheetL10n.translate("%s - Ctrl+Z will not undo it (unsaved tab)") % words
		said.append([str(entry.get("path", "")).get_file(), words])
	return said


## The warning line of a window, with the tabs that Ctrl+Z will not bring back named after it.
static func with_tabs_that_stay(line: String, entries: Array[Dictionary]) -> String:
	if entries.is_empty():
		return line
	var files: PackedStringArray = PackedStringArray()
	for entry: Dictionary in entries:
		files.append(str(entry.get("path", "")).get_file())
	return "%s. %s" % [line, EventSheetL10n.translate("Ctrl+Z will not undo it in %s (unsaved tab).") % ", ".join(files)]

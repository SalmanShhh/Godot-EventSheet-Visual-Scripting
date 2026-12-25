@tool
extends SceneTree

## Makes small edits on many real scripts by itself and counts the lines of the saved file that changed
## outside each edit. Nothing on disk is touched: every save is only asked for its text.
##   godot --headless --path . --script tools/edit_footprint.gd -- [folders or files...]
## `list` after the paths names every edit that changed something outside itself.

const Footprint := preload("res://tools/edit_footprint_edits.gd")


func _init() -> void:
	var roots: PackedStringArray = OS.get_cmdline_user_args()
	var list_all: bool = roots.has("list")
	var files: PackedStringArray = PackedStringArray()
	for root_path: String in roots:
		if root_path != "list":
			_collect(root_path, files)
	if files.is_empty():
		_collect("res://demo/showcase", files)
		_collect("res://eventsheet_addons", files)
	var edits: Dictionary = {}
	var outside: Dictionary = {}
	var touched: Dictionary = {}
	var astray: Dictionary = {}
	var read: int = 0
	var skipped: int = 0
	for path: String in files:
		var source: String = FileAccess.get_file_as_string(path)
		# Empty and binary files have no lines to keep.
		if source.strip_edges().is_empty() or Footprint.saved(Footprint.opened(source), source) != source:
			skipped += 1
			continue
		read += 1
		for kind: String in Footprint.KINDS:
			var sheet: EventSheetResource = Footprint.opened(source)
			if not Footprint.edit(sheet, kind):
				continue
			var written: String = Footprint.saved(sheet, source)
			var count: int = Footprint.lines_outside(source, written, kind)
			var wrong: int = Footprint.misplaced(source, written, kind)
			astray[kind] = int(astray.get(kind, 0)) + wrong
			if wrong > 0 and list_all:
				print("  %s %s: in the wrong place" % [kind, path])
			edits[kind] = int(edits.get(kind, 0)) + 1
			outside[kind] = int(outside.get(kind, 0)) + count
			if count > 0:
				touched[kind] = int(touched.get(kind, 0)) + 1
				if list_all:
					print("  %s %s: %d" % [kind, path, count])
	print("files read=%d not byte exact when untouched=%d" % [read, skipped])
	for kind: String in Footprint.KINDS:
		print("%-22s edits=%d with changes outside=%d lines outside=%d in the wrong place=%d" % [kind,
			int(edits.get(kind, 0)), int(touched.get(kind, 0)), int(outside.get(kind, 0)), int(astray.get(kind, 0))])
	quit()


func _collect(root_path: String, into: PackedStringArray) -> void:
	if root_path.ends_with(".gd"):
		into.append(root_path)
		return
	for folder: String in DirAccess.get_directories_at(root_path):
		if not folder.begins_with(".") and not folder in ["addons", "tests", "tools"]:
			_collect(root_path.path_join(folder), into)
	for file_name: String in DirAccess.get_files_at(root_path):
		if file_name.ends_with(".gd"):
			into.append(root_path.path_join(file_name))

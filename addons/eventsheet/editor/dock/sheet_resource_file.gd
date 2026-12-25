# Godot EventSheets - a sheet kept as a resource (.tres / .res) and what its file holds
#
# ResourceSaver answers OK when the rename of its temporary file fails, so a read-only or held file used
# to count as saved: the save here checks. And Godot writes an edited resource itself before it asks the
# plugin to save, so a file whose bytes moved is compared by what it holds before it is called a change
# made outside. Loaded by path by the save paths.
@tool
extends RefCounted

const SAFE_FILE_PATH := "res://addons/eventforge/safe_file.gd"


## ResourceSaver.save, answering with an error when the file was not written. The temporary file a failed
## save leaves beside it is removed.
static func save(sheet: Resource, path: String) -> Error:
	if FileAccess.file_exists(path) and load(SAFE_FILE_PATH).is_read_only(path):
		return ERR_FILE_NO_PERMISSION
	var before: PackedStringArray = _leftovers(path)
	var error: Error = ResourceSaver.save(sheet, path)
	for left: String in _leftovers(path):
		if not before.has(left):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path.get_base_dir().path_join(left)))
			error = ERR_FILE_CANT_WRITE
	return error


## The temporary files Godot's safe save has beside `path`: its name, digits, ".tmp".
static func _leftovers(path: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var file_name: String = path.get_file()
	for name: String in DirAccess.get_files_at(path.get_base_dir()):
		if name.begins_with(file_name) and name.ends_with(".tmp") \
				and name.substr(file_name.length()).trim_suffix(".tmp").is_valid_int():
			found.append(name)
	return found


## True when the resource file at `path` holds what `sheet` holds, whatever its bytes are.
static func holds(path: String, sheet: Resource) -> bool:
	if sheet == null or not FileAccess.file_exists(path):
		return false
	var written: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	return written != null and _same_stored(written, sheet)


## True when two resources hold the same stored values, sub-resources compared by what they hold.
static func _same_stored(a: Resource, b: Resource) -> bool:
	if a.get_class() != b.get_class() or a.get_script() != b.get_script():
		return false
	for property: Dictionary in a.get_property_list():
		var name: String = str(property.get("name", ""))
		if int(property.get("usage", 0)) & PROPERTY_USAGE_STORAGE == 0 or name == "script" or name.begins_with("resource_"):
			continue
		if not _same(a.get(name), b.get(name)):
			return false
	return true


static func _same(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	if a is Resource:
		var path: String = (a as Resource).resource_path
		# A resource with a file of its own is that file, not a part of this one.
		if a == b or not (path.is_empty() or path.contains("::")):
			return a == b or path == (b as Resource).resource_path
		return _same_stored(a, b)
	if a is Array:
		if a.size() != b.size():
			return false
		for index: int in range(a.size()):
			if not _same(a[index], b[index]):
				return false
		return true
	if a is Dictionary:
		if a.size() != b.size():
			return false
		for key: Variant in a:
			if not b.has(key) or not _same(a[key], b[key]):
				return false
		return true
	return a == b

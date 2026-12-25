# Godot EventSheets - the parts of a documentation picture's fingerprint that are bytes on disk.
#
# Split from fingerprints.gd so a script can ask them without loading the editor: the icons a picture
# shows, the source files it lists and the picture file itself are hashed here, and fingerprints.gd
# adds what the sheets and the look say. No class_name: this is a tool and stays out of the boot path.
@tool
extends RefCounted

## Where a list of shots lives unless a caller says otherwise.
const DEFAULT_LIST: String = "res://tools/doc_shots/shots.json"


## Every sheet a shot opens: its own `source`, and the `source` of each of its parts.
static func sources_of(shot: Dictionary) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if shot.has("source"):
		found.append(str(shot["source"]))
	for part: Variant in shot.get("parts", []):
		var path: String = str((part as Dictionary).get("source", ""))
		if not path.is_empty() and not found.has(path):
			found.append(path)
	return found


## The byte fields of a shot's fingerprint. `png_path` is the picture it describes.
static func of_shot(shot: Dictionary, png_path: String) -> Dictionary:
	var result: Dictionary = {}
	if shot.has("icons"):
		result["icons"] = icons(shot["icons"])
	if shot.has("files"):
		result["files"] = files(shot["files"])
		result["coarse"] = true
	if FileAccess.file_exists(png_path):
		result["png"] = FileAccess.get_sha256(png_path)
	return result


## The bytes of the listed icon files, in the order listed; "sections" stands for every section icon.
static func icons(listed: Variant) -> String:
	var paths: PackedStringArray = PackedStringArray()
	for entry: Variant in (listed as Array):
		if str(entry) == "sections":
			var directory: DirAccess = DirAccess.open("res://addons/eventsheet/icons/sections")
			var names: PackedStringArray = directory.get_files() if directory != null else PackedStringArray()
			names.sort()
			for name: String in names:
				if name.get_extension() == "svg":
					paths.append("res://addons/eventsheet/icons/sections".path_join(name))
		else:
			paths.append(str(entry))
	return _hash_files(paths)


## The bytes of the listed source files.
static func files(listed: Variant) -> String:
	var paths: PackedStringArray = PackedStringArray()
	for entry: Variant in (listed as Array):
		paths.append(str(entry))
	return _hash_files(paths)


static func _hash_files(paths: PackedStringArray) -> String:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	for path: String in paths:
		context.update(path.to_utf8_buffer())
		context.update(FileAccess.get_file_as_bytes(path))
	return context.finish().hex_encode()

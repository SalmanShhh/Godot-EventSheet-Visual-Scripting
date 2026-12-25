# Godot EventSheets - WHAT A DOCUMENTATION PICTURE SHOWS, written down as a few short hashes (dev tool).
#
# A picture goes stale when the thing it shows changes, not when a file it was once drawn from is
# touched (the sheet canvas files change several times a day for reasons no picture can show). So each
# picture records, when it is taken, one hash per thing that decides what is in its frame, and a test
# computes them again and compares:
#
#   reading  the words of every row of the sheet(s) the picture opens, written by the same writer the
#            reading dump uses (object word, lane, segments, chip marks)
#   look     every colour and metric of the default sheet look for the dark editor base
#   icons    the bytes of the icon files the picture shows (a list in the shot, or "sections")
#   files    the bytes of source files the shot lists. COARSE: any edit to them moves it, shown or not;
#            used for a menu or a window nothing here can build without an editor
#   godot    the engine's version string, recorded so a picture says which engine took it; a different
#            one is a warning, since what the picture shows is what the other fields ask
#   png      the picture file's own bytes, so a picture replaced without its entry is caught
#
# WHAT IT CANNOT SEE: a change that reaches the pixels without reaching any of these (a stylebox
# margin in a window, the editor theme of a newer Godot), and a menu or window whose texts only an
# editor can build. A picture whose shot lists `files` is marked coarse in its entry.
#
# No class_name: this is a tool and stays out of the boot path.
@tool
extends RefCounted

const LINES := preload("res://tools/reading_lines.gd")
## The fields that are bytes on disk, which tools/before_push.gd also asks without loading the editor.
const BYTES := preload("res://tools/doc_shots/picture_bytes.gd")

## Where a list of shots lives unless a caller says otherwise.
const DEFAULT_LIST: String = BYTES.DEFAULT_LIST


## The fingerprint of a shot: every field that applies to it. `png_path` is the picture it describes.
static func of_shot(shot: Dictionary, png_path: String) -> Dictionary:
	var result: Dictionary = {"godot": Engine.get_version_info()["string"], "look": look()}
	var sources: PackedStringArray = BYTES.sources_of(shot)
	if not sources.is_empty():
		result["reading"] = reading(sources)
	result.merge(BYTES.of_shot(shot, png_path))
	return result


## A sheet's finished words, by its path and the bytes it held: many pictures show the same sheet, and a file
## rewritten since is read again.
static var _read_texts: Dictionary = {}


## The words of every row of each sheet, as one hash.
static func reading(sources: PackedStringArray) -> String:
	var text: String = ""
	for path: String in sources:
		var held_as: String = "%s|%s" % [path, FileAccess.get_md5(path)]
		if _read_texts.has(held_as):
			text += str(_read_texts[held_as])
			continue
		var sheet: EventSheetResource = null
		match path.get_extension():
			"tres":
				sheet = _load_stashed(path)
			"tscn":
				sheet = EventSheetSceneSheet.build(path)
			_:
				sheet = EventSheetGDScriptImporter.new().import_external(path)
		if sheet == null:
			text += "%s: does not open as a sheet\n" % path
			continue
		var read: String = LINES.text(LINES.readings_of_sheet(sheet, path))
		_read_texts[held_as] = read
		text += read
	return text.sha256_text()


## Every colour and metric of the default look, drawn for the dark editor base.
static func look() -> String:
	var style: EventSheetEditorStyle = EventSheetEditorThemeDeriver.native_style(
		EventSheetEditorThemeDeriver.NATIVE_DARK_REFERENCE_BASE)
	return _dump(style).sha256_text()


## A resource written down property by property, sorted, nested resources included, with no path and no
## id in it, so the same look gives the same text on every machine.
static func _dump(value: Variant, depth: int = 0) -> String:
	if depth > 8:
		return "..."
	if value is Resource:
		var resource: Resource = value
		var rows: PackedStringArray = PackedStringArray()
		for property: Dictionary in resource.get_property_list():
			if (int(property["usage"]) & PROPERTY_USAGE_STORAGE) == 0:
				continue
			if str(property["name"]) in ["script", "resource_path", "resource_name"]:
				continue
			rows.append("%s=%s" % [property["name"], _dump(resource.get(str(property["name"])), depth + 1)])
		rows.sort()
		return "{%s}" % ";".join(rows)
	if value is Array:
		var items: PackedStringArray = PackedStringArray()
		for item: Variant in value:
			items.append(_dump(item, depth + 1))
		return "[%s]" % ",".join(items)
	if value is Dictionary:
		var keys: Array = (value as Dictionary).keys()
		keys.sort()
		var pairs: PackedStringArray = PackedStringArray()
		for key: Variant in keys:
			pairs.append("%s:%s" % [var_to_str(key), _dump(value[key], depth + 1)])
		return "{%s}" % ",".join(pairs)
	return var_to_str(value)


## A sheet resource, read from the file or, when it is kept as `<name>.tres.txt`, from a copy of that text.
static func _load_stashed(path: String) -> EventSheetResource:
	if FileAccess.file_exists(path):
		return load(path) as EventSheetResource
	if not FileAccess.file_exists(path + ".txt"):
		return null
	var probe: String = "user://doc_shots_probe.tres"
	var copy: FileAccess = FileAccess.open(probe, FileAccess.WRITE)
	copy.store_string(FileAccess.get_file_as_string(path + ".txt"))
	copy.close()
	return ResourceLoader.load(probe, "", ResourceLoader.CACHE_MODE_IGNORE) as EventSheetResource

# Godot EventSheets - a behaviour asks for every other behaviour whose class it names.
#
# Adding a behaviour copies its folder, the folders `@ace_requires` asks for, the folders its `.tres` and
# `.tscn` files name and the loose helper scripts it loads, nothing else. A script
# that names a class of a folder nobody asked for does not load in the project it was added to: the two
# scripts of the Moment files typed their cards `Array[JuiceCard]` and came without Juice. A `.tres` made
# from a script nobody brought prints errors in every export: Juice came without the Moment files. Nothing here
# is a list to maintain: the classes are read off the library, the uses off each script's own code (its
# comments and strings are taken out first), and what a folder brings is asked of the library itself.
@tool
class_name PackAsksForWhatItUsesTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const HELPERS := preload("res://addons/eventforge/runtime_helpers.gd")
const P: String = "pack_asks_for_what_it_uses_test"
## The files of a pack that are text and name other files by their path.
const TEXT_EXTENSIONS: PackedStringArray = ["gd", "tres", "tscn", "gdshader", "gdshaderinc", "glsl", "json", "cfg"]


static func run() -> bool:
	var library: String = EventSheetPackLibrary.LIBRARY_ROOT
	var classes: Dictionary = EventSheetPackLibrary.class_index(library)
	var folders: PackedStringArray = EventSheetPackLibrary.folders(library)
	var not_asked: PackedStringArray = PackedStringArray()
	var not_brought: PackedStringArray = PackedStringArray()
	var named: int = 0
	for folder: String in folders:
		var needs: PackedStringArray = EventSheetPackLibrary.needs(folder, library)
		var helpers: PackedStringArray = HELPERS.files_for_packs(PackedStringArray([folder]), library)
		for file_path: String in _files_under(library.path_join(folder), TEXT_EXTENSIONS):
			for path: String in paths_named(FileAccess.get_file_as_string(file_path), file_path.get_extension() == "gd"):
				named += 1
				var in_folder: bool = path.contains("/")
				var owner: String = path.get_slice("/", 0)
				var brought: bool = owner == folder or needs.has(owner) if in_folder else helpers.has(path)
				if not brought or not FileAccess.file_exists((library if in_folder else HELPERS.LIBRARY_DIR).path_join(path)):
					not_brought.append("%s names %s" % [file_path.trim_prefix(library + "/"), path])
		for script_path: String in _files_under(library.path_join(folder), ["gd"]):
			for used: String in uses(FileAccess.get_file_as_string(script_path), classes, folder):
				if not needs.has(str(classes.get(used, used))):
					not_asked.append("%s names %s" % [script_path.trim_prefix(library + "/"), used])
	var sample: String = "# Painter\nvar a: Array[Painter] = []\nvar b := \"Stamp\"\nvar c: Own = null\nconst D := preload(\"res://eventsheet_addons/brushes/brushes.gd\")\n"
	return SUPPORT.pins(P, [
		["the library was read", folders.size() > 100 and classes.size() > 100, true],
		["every class of another behaviour a script names is asked for with @ace_requires", not_asked, PackedStringArray()],
		["the files of the packs name other files", named > 20, true],
		["every file a pack's files name comes with the pack", not_brought, PackedStringArray()],
		["the Moment files bring Juice", EventSheetPackLibrary.needs("moment_resource", library), PackedStringArray(["juice"])],
		["and Juice brings the Moment files, which its own are made of", EventSheetPackLibrary.needs("juice", library), PackedStringArray(["moment_resource"])],
		["and the two helpers a Juice Player loads", HELPERS.files_for_packs(PackedStringArray(["juice"]), library), PackedStringArray(["bus_mix.gd", "pooled_nodes.gd"])],
		["Screen FX brings the class its look is made of", EventSheetPackLibrary.needs("screen_fx", library), PackedStringArray(["screen_look_resource"])],
		["a path is read from a data file, and from a script only where it is loaded or is a loose helper",
			[paths_named("path=\"res://eventsheet_addons/a/b.gd\"", false),
				paths_named("var x := load(\"res://eventsheet_addons/a/b.gd\")\nconst C := \"res://eventsheet_addons/c/d.gd\"\nconst H := \"res://eventsheet_addons/h.gd\"\n", true)],
			[PackedStringArray(["a/b.gd"]), PackedStringArray(["a/b.gd", "h.gd"])]],
		["a use is a name in the code or a preloaded file, never a comment, a string or the folder's own class",
			uses(sample, {"Painter": "painter", "Stamp": "stamp", "Own": "here"}, "here"), PackedStringArray(["Painter", "brushes"])],
	])


## What a script uses of other folders: the class names in its code, and the folders it preloads from.
static func uses(source: String, classes: Dictionary, own_folder: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var said: RegEx = RegEx.create_from_string("\"\"\"[\\s\\S]*?\"\"\"|\"(?:\\\\.|[^\"\\\\\\n])*\"|'(?:\\\\.|[^'\\\\\\n])*'|#[^\\n]*")
	for hit: RegExMatch in RegEx.create_from_string("\\b[A-Z][A-Za-z0-9_]*\\b").search_all(said.sub(source, "\"\"", true)):
		var word: String = hit.get_string()
		if classes.has(word) and str(classes[word]) != own_folder and not out.has(word):
			out.append(word)
	for hit: RegExMatch in RegEx.create_from_string("(?m)^[^#\\n]*preload\\(\"res://eventsheet_addons/([a-z0-9_]+)/").search_all(source):
		if hit.get_string(1) != own_folder and not out.has(hit.get_string(1)):
			out.append(hit.get_string(1))
	return out


## The files under eventsheet_addons/ a text names, without that prefix. A script may ask whether an
## optional file is there before it reads it, so of a script only what it loads outright counts, and a
## loose helper always (it is one small file, and what it is for does nothing without it).
static func paths_named(text: String, is_script: bool) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var pattern: String = "\"res://eventsheet_addons/([A-Za-z0-9_./]+)\""
	if is_script:
		pattern = "(?m)^[^#\\n]*(?:load\\(\"res://eventsheet_addons/|\"res://eventsheet_addons/(?=[a-z0-9_]+\\.gd\"))([A-Za-z0-9_./]+)\""
	for hit: RegExMatch in RegEx.create_from_string(pattern).search_all(text):
		if not out.has(hit.get_string(1)):
			out.append(hit.get_string(1))
	return out


static func _files_under(folder: String, extensions: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for file_name: String in DirAccess.get_files_at(folder):
		if extensions.has(file_name.get_extension()):
			out.append(folder.path_join(file_name))
	for child: String in DirAccess.get_directories_at(folder):
		out.append_array(_files_under(folder.path_join(child), extensions))
	return out

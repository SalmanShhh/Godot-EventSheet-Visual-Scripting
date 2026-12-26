# Godot EventSheets - a behaviour asks for every other behaviour whose class it names.
#
# Adding a behaviour copies its folder and the folders `@ace_requires` asks for, nothing else. A script
# that names a class of a folder nobody asked for does not load in the project it was added to: the two
# scripts of the Moment files typed their cards `Array[JuiceCard]` and came without Juice. Nothing here
# is a list to maintain: the classes are read off the library, the uses off each script's own code (its
# comments and strings are taken out first), and what a folder brings is asked of the library itself.
@tool
class_name PackAsksForWhatItUsesTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P: String = "pack_asks_for_what_it_uses_test"


static func run() -> bool:
	var library: String = EventSheetPackLibrary.LIBRARY_ROOT
	var classes: Dictionary = EventSheetPackLibrary.class_index(library)
	var folders: PackedStringArray = EventSheetPackLibrary.folders(library)
	var not_asked: PackedStringArray = PackedStringArray()
	var circular: PackedStringArray = PackedStringArray()
	for folder: String in folders:
		var needs: PackedStringArray = EventSheetPackLibrary.needs(folder, library)
		for script_path: String in _scripts_under(library.path_join(folder)):
			for used: String in uses(FileAccess.get_file_as_string(script_path), classes, folder):
				if not needs.has(str(classes.get(used, used))):
					not_asked.append("%s names %s" % [script_path.trim_prefix(library + "/"), used])
		for needed: String in needs:
			if EventSheetPackLibrary.needs(needed, library).has(folder):
				circular.append("%s and %s" % [folder, needed])
	var sample: String = "# Painter\nvar a: Array[Painter] = []\nvar b := \"Stamp\"\nvar c: Own = null\nconst D := preload(\"res://eventsheet_addons/brushes/brushes.gd\")\n"
	return SUPPORT.pins(P, [
		["the library was read", folders.size() > 100 and classes.size() > 100, true],
		["every class of another behaviour a script names is asked for with @ace_requires", not_asked, PackedStringArray()],
		["no two behaviours ask for each other", circular, PackedStringArray()],
		["the Moment files bring Juice", EventSheetPackLibrary.needs("moment_resource", library), PackedStringArray(["juice"])],
		["and Juice brings nothing", EventSheetPackLibrary.needs("juice", library), PackedStringArray()],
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


static func _scripts_under(folder: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for file_name: String in DirAccess.get_files_at(folder):
		if file_name.get_extension() == "gd":
			out.append(folder.path_join(file_name))
	for child: String in DirAccess.get_directories_at(folder):
		out.append_array(_scripts_under(folder.path_join(child)))
	return out

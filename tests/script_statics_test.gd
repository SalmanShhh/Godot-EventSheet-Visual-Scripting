# EventForge - no script of the plugin assigns another script's static variable from outside it.
#
# In the editor such an assignment (and `set()` on a script) marks the other script's resource as edited, so the
# next Save or Play writes it to disk and reloads it, and everything built on it is compiled again while Godot's
# own background threads may be compiling too. That is where Play printed "Could not find script for class" and a
# script of the plugin stayed broken until the editor was restarted. A call (a static func, or a method of the
# Dictionary the variable holds) marks nothing.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "script_statics_test"
## What runs inside the editor process.
const ROOTS: PackedStringArray = ["res://addons/eventforge/", "res://addons/eventsheet/"]


static func run() -> bool:
	var sources: Dictionary = {}
	for root: String in ROOTS:
		_read(root, sources)
	return SUPPORT.pins(TEST_NAME, [
		["the sweep read the plugin", sources.size() > 200, true],
		["the sweep sees an assignment through a loaded script",
			assignments({"res://a.gd": "static var held: int = 0\n", "res://b.gd": "var other: GDScript = load(A)\n\tother.held = 1\n\tload(A).set(\"held\", 2)\n"}).size(), 2],
		["and leaves a property of an object with the same name, and a call",
			assignments({"res://a.gd": "static var held: int = 0\n", "res://b.gd": "row.held = 1\n\tload(A).held.assign({})\n"}), PackedStringArray()],
		["no script assigns another script's static variable", assignments(sources), PackedStringArray()],
	])


## "file:line" for every place that assigns a static variable through a script: a class name, a `load()` or
## `preload()`, or a name this file declares as holding one.
static func assignments(sources: Dictionary) -> PackedStringArray:
	var names: Dictionary = {}
	var classes: Dictionary = {}
	for path: String in sources:
		for found: RegExMatch in RegEx.create_from_string("(?m)^static var (\\w+)").search_all(sources[path]):
			names[found.get_string(1)] = true
		for found: RegExMatch in RegEx.create_from_string("(?m)^class_name (\\w+)").search_all(sources[path]):
			classes[found.get_string(1)] = true
	var holder: RegEx = RegEx.create_from_string(
		"(?:var|const) (\\w+)(?:\\s*:\\s*(?:GDScript|Script)\\b|\\s*:?=\\s*(?:pre)?load\\([^)]*(?:\\.gd\"|PATH|SCRIPT)\\))|(\\w+)\\s*:\\s*(?:GDScript|Script)\\b")
	var write: RegEx = RegEx.create_from_string(
		"((?:\\b(?:pre)?load\\([^()]*\\))|\\b\\w+)(?:\\.(\\w+)\\s*(?:[-+*/|&]?=)(?!=)|\\.set\\(\\s*&?\"(\\w+)\")")
	var places: PackedStringArray = PackedStringArray()
	for path: String in sources:
		var scripts: Dictionary = classes.duplicate()
		for found: RegExMatch in holder.search_all(sources[path]):
			scripts[found.get_string(1) + found.get_string(2)] = true
		var lines: PackedStringArray = (sources[path] as String).split("\n")
		for index: int in range(lines.size()):
			var line: String = lines[index].strip_edges()
			if line.begins_with("#"):
				continue
			for found: RegExMatch in write.search_all(line):
				var base: String = found.get_string(1)
				if names.has(found.get_string(2) + found.get_string(3)) and (scripts.has(base) or base.ends_with(")")):
					places.append("%s:%d" % [path, index + 1])
	return places


static func _read(folder: String, into: Dictionary) -> void:
	for file_name: String in DirAccess.get_files_at(folder):
		if file_name.ends_with(".gd"):
			into[folder + file_name] = FileAccess.get_file_as_string(folder + file_name)
	for sub_folder: String in DirAccess.get_directories_at(folder):
		_read(folder.path_join(sub_folder) + "/", into)

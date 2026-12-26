# Godot EventSheets - a game's autoload never stops a behaviour from loading.
#
# In GDScript a type is read as an autoload before it is read as an enum of the same script. A pack that
# says `var mode: Mode` therefore stops loading in a game with an autoload called Mode. Three spellings
# keep a pack safe, and all are checked here without a list to maintain:
#   * the type is written through the class (`DragDropBehavior.Directions`),
#   * the type is left to the value (`var _mode := ShotMode.NONE`), or
#   * the enum starts with the first word of its class (`JuiceTimeSource`, `StoryletRuleKind`).
# An inner class cannot be written around - Godot refuses it beside an autoload of its name - so its name
# is at least two words, never a plain Walker or Beat.
#
# `pack_types_beside_autoloads_probe.gd` reads the names off the packs and does the loading, in one
# Godot process of its own (about five seconds): a script already loaded in this one would not be read
# again. The second run points it at two small scripts, so the gate is seen to refuse what it must.
@tool
class_name PackTypesBesideAutoloadsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P: String = "pack_types_beside_autoloads_test"
const PROBE: String = "res://tests/pack_types_beside_autoloads_probe.gd"


static func run() -> bool:
	var packs: Dictionary = _observe("")
	var one_word: PackedStringArray = PackedStringArray()
	for inner_class: String in packs["inner_class"]:
		if not _is_two_words(inner_class):
			one_word.append(inner_class)
	var ok: bool = SUPPORT.pins(P, [
		["the packs were read to the end", packs["done"], true],
		["no pack script was loaded before the autoloads were named", packs["too_early"], ["0"]],
		["many scripts and many names were asked", [int(packs["scripts"][0]) > 200, int(packs["autoloads"][0]) > 100] if packs["done"] else [], [true, true]],
		["every pack script loads beside autoloads named like its types (write the type through its class, or start its name with the pack's word)",
			packs["refused"], []],
		["no inner class of a pack has a one-word name", Array(one_word), []],
	])
	return _the_gate_can_refuse() and ok


## Two scripts of our own: one with a plain enum as a type, which must be refused, and one whose enum
## starts with the word of its class, which must load.
static func _the_gate_can_refuse() -> bool:
	var folder: String = SUPPORT.own_path("types_beside_autoloads")
	DirAccess.make_dir_recursive_absolute(folder)
	_write(folder.path_join("plain.gd"), "extends Node\nenum Mode { A, B }\nvar mode: Mode = Mode.A\n")
	_write(folder.path_join("named.gd"), "class_name GatePairBehavior\nextends Node\nenum GatePairMode { A, B }\nvar mode: GatePairMode = GatePairMode.A\n")
	var seen: Dictionary = _observe(ProjectSettings.globalize_path(folder))
	for file_name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file_name))
	DirAccess.remove_absolute(folder)
	return SUPPORT.check(P, "a plain enum used as a type is refused beside its autoload", seen["refused"], ["plain.gd"])


static func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


static func _is_two_words(type_name: String) -> bool:
	return RegEx.create_from_string("[A-Z][a-z0-9]*").search_all(type_name).size() > 1


## Runs the probe over a folder ("" for the packs): every value it printed, by the word before the `=`.
static func _observe(folder: String) -> Dictionary:
	var arguments: PackedStringArray = PackedStringArray(["--headless", "--path",
		ProjectSettings.globalize_path("res://"), "--script", PROBE])
	if not folder.is_empty():
		arguments.append_array(PackedStringArray(["--", folder]))
	var output: Array = []
	OS.execute(OS.get_executable_path(), arguments, output, true)
	var seen: Dictionary = {"done": false, "refused": [], "inner_class": [], "scripts": [], "autoloads": [], "too_early": []}
	for chunk: Variant in output:
		for line: String in str(chunk).split("\n"):
			var said: String = line.strip_edges()
			if said == "autoload_obs_done":
				seen["done"] = true
			elif said.begins_with("autoload_obs "):
				var pair: PackedStringArray = said.trim_prefix("autoload_obs ").split("=")
				(seen[pair[0]] as Array).append(pair[1])
	return seen

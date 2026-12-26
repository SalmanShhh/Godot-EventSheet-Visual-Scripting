# Godot EventSheets - which pack scripts still load when a game's autoloads carry the names of their types.
#
# Run as a process of its own, so no pack script is loaded yet when the autoloads are named. Godot reads
# a type as an autoload BEFORE it looks at the script's own enums: `var mode: Mode` means the game's
# autoload `Mode` when there is one, and Godot refuses the whole script. This names one autoload after
# every enum and constant the scripts declare (in this process only, nothing is saved), loads every
# script and prints the ones Godot refused.
#
# Left out are the enums named after their own pack (`JuiceTimeSource` in a Juice script), which no game
# gives to an autoload, and the inner classes, which Godot refuses beside an autoload of the same name
# however they are used: those are printed for the test to judge by their names.
#
# After `--`: the folder to read (the shipped packs when none is given).
extends SceneTree

const PACKS: String = "res://eventsheet_addons"
const AUTOLOAD: String = "*res://tests/fixtures/empty_autoload.gd"


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var scripts: PackedStringArray = PackedStringArray()
	_collect_scripts(PACKS if arguments.is_empty() else arguments[0], scripts)
	# A script loaded before the autoloads are named would pass without being asked, so it is counted.
	var too_early: int = 0
	var names: Dictionary = {}
	var inner_classes: PackedStringArray = PackedStringArray()
	for path: String in scripts:
		too_early += int(ResourceLoader.has_cached(path))
		_read_names(FileAccess.get_file_as_string(path), names, inner_classes)
	for type_name: String in names:
		ProjectSettings.set_setting("autoload/" + type_name, AUTOLOAD)
	for path: String in scripts:
		var script: GDScript = load(path) as GDScript
		if script == null or not (script.can_instantiate() or script.is_abstract()):
			print("autoload_obs refused=%s" % path.get_file())
	for inner_class: String in inner_classes:
		print("autoload_obs inner_class=%s" % inner_class)
	print("autoload_obs scripts=%d" % scripts.size())
	print("autoload_obs autoloads=%d" % names.size())
	print("autoload_obs too_early=%d" % too_early)
	print("autoload_obs_done")
	quit(0)


static func _collect_scripts(folder: String, into: PackedStringArray) -> void:
	for file_name: String in DirAccess.get_files_at(folder):
		if file_name.get_extension() == "gd":
			into.append(folder.path_join(file_name))
	for child: String in DirAccess.get_directories_at(folder):
		_collect_scripts(folder.path_join(child), into)


## Adds what one script declares: its enums and constants to `names`, its inner classes to `inner_classes`.
static func _read_names(source: String, names: Dictionary, inner_classes: PackedStringArray) -> void:
	var own_class: RegExMatch = RegEx.create_from_string("(?m)^class_name\\s+([A-Z]+(?=[A-Z][a-z])|[A-Z][a-z]+)").search(source)
	var pack_word: String = own_class.get_string(1) if own_class != null else ""
	var declaration: RegEx = RegEx.create_from_string("(?m)^\\s*(enum|class|const)\\s+([A-Za-z_][A-Za-z0-9_]*)")
	for hit: RegExMatch in declaration.search_all(source):
		var type_name: String = hit.get_string(2)
		if hit.get_string(1) == "class":
			inner_classes.append(type_name)
		elif pack_word.is_empty() or type_name == pack_word or not type_name.begins_with(pack_word):
			names[type_name] = true

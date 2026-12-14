# Godot EventSheets - the loose runtime scripts a few rows call (free spot, retire, bus mix...).
#
# A project made from addons/ alone holds none of them, so a row calling one would emit a call to a
# class that does not exist. Pinned by VALUE against a small library and project written under
# user:// (every function takes its folders as parameters), plus the real tree: the library carries
# every script the shipped-folders file names, and every class a built-in row's template names is
# one the library can supply.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const HELPERS := preload("res://addons/eventforge/runtime_helpers.gd")
const DOCTOR := preload("res://addons/eventforge/runtime_helper_doctor.gd")
const SHIPPED := preload("res://addons/eventforge/shipped_pack_folders.gd")
const P := "runtime_helpers_test"
static var root: String = SUPPORT.own_path("runtime_helpers_test")
static var lib: String = root + "/library"
static var own_project: String = root + "/project"


static func run() -> bool:
	_clear(root)
	_write(lib.path_join("spot.gd"), "class_name FreeSpotX\nextends RefCounted\nvar p: OtherHelper = null\n")
	_write(lib.path_join("spot.gd.uid"), "uid://spot1\n")
	_write(lib.path_join("other.gd"), "class_name OtherHelper\nextends RefCounted\n")
	_write(lib.path_join("alone.gd"), "class_name AloneHelper\nextends RefCounted\n")
	var row_text: String = "var at: Vector2 = FreeSpotX.find(self)"
	var named: PackedStringArray = HELPERS.files_named_in(row_text, lib)
	var lacking_before: PackedStringArray = HELPERS.lacking_for_text(row_text, lib, own_project)
	var copied: PackedStringArray = HELPERS.ensure_for_text(row_text, lib, own_project)
	_write(own_project.path_join("alone.gd"), "# the project's own\n")
	var ok: bool = SUPPORT.pins(P, [
		["a class named in a row brings its file, then the helper that file names", named, PackedStringArray(["other.gd", "spot.gd"])],
		["a longer identifier is not the class", HELPERS.files_named_in("FreeSpotXY.find()", lib), PackedStringArray()],
		["before anything is copied both are lacking", lacking_before, PackedStringArray(["other.gd", "spot.gd"])],
		["ensure copies them", copied, PackedStringArray(["other.gd", "spot.gd"])],
		["the file arrives", FileAccess.file_exists(own_project.path_join("spot.gd")), true],
		["its uid sidecar arrives with it", FileAccess.get_file_as_string(own_project.path_join("spot.gd.uid")), "uid://spot1\n"],
		["after that nothing is lacking", HELPERS.lacking_for_text(row_text, lib, own_project), PackedStringArray()],
		["a second ensure copies nothing", HELPERS.ensure_for_text(row_text, lib, own_project), PackedStringArray()],
		["a file the project holds is never overwritten",
			HELPERS.copy_into_project(PackedStringArray(["alone.gd"]), lib, own_project), PackedStringArray()],
		["...and keeps its own text", FileAccess.get_file_as_string(own_project.path_join("alone.gd")), "# the project's own\n"],
	])
	# A name the project already uses: nothing is copied and the user's script is left alone.
	_clear(own_project)
	var theirs: Array = [{"class": "FreeSpotX", "path": "res://mine/my_spot.gd"}]
	var taken: Array[Dictionary] = HELPERS.clashes(PackedStringArray(["spot.gd", "other.gd"]), lib, own_project, theirs)
	ok = SUPPORT.pins(P, [
		["a class the project already has is a clash, naming the file", taken,
			[{"name": "FreeSpotX", "file": "res://mine/my_spot.gd", "helper": "spot.gd"}]],
		["the helper's own earlier copy is not a clash",
			HELPERS.clashes(PackedStringArray(["spot.gd"]), lib, own_project, [{"class": "FreeSpotX", "path": own_project.path_join("spot.gd")}]), []],
		["the sentence names the class and the file", HELPERS.clash_message(taken).contains("FreeSpotX in res://mine/my_spot.gd"), true],
		["no clash, no sentence", HELPERS.clash_message([] as Array[Dictionary]), ""],
	]) and ok
	# The Doctor's other-pack comparison.
	var pack_text: String = "## Counts quests. Ships as the Quests autoload, one per game."
	var pack_path: String = "res://eventsheet_addons/quests/quests_addon.gd"
	var found_names: Array[Dictionary] = DOCTOR.autoload_name_findings({pack_path: pack_text}, {"Quests": "res://mine/quests.gd"})
	ok = SUPPORT.pins(P, [
		["a global the pack wants, held by another script, is named", found_names.size(), 1],
		["...with the global and the script in the sentence",
			str(found_names[0]["message"]).contains("Quests") and str(found_names[0]["message"]).contains("res://mine/quests.gd") if found_names.size() > 0 else false, true],
		["the pack's own script holding the name is quiet", DOCTOR.autoload_name_findings({pack_path: pack_text}, {"Quests": pack_path}).size(), 0],
		["a name nobody registered is quiet", DOCTOR.autoload_name_findings({pack_path: pack_text}, {}).size(), 0],
		["Settings has a check of its own", DOCTOR.autoload_name_findings({pack_path: "Ships as the Settings autoload"}, {"Settings": "res://x.gd"}).size(), 0],
	]) and ok
	# The real tree.
	var library_classes: Dictionary = HELPERS.class_files()
	var shipped_files: Array = library_classes.values()
	shipped_files.sort()
	var manifest: Array = SHIPPED.HELPER_FILES.duplicate()
	manifest.sort()
	var in_templates: PackedStringArray = PackedStringArray()
	for module: String in ["spawn_aces", "removal_aces", "audio_server_aces", "world_look_aces", "vibration_aces", "sequencer_aces"]:
		in_templates.append_array(HELPERS.files_named_in(
			FileAccess.get_file_as_string("res://addons/eventforge/registration/modules/%s.gd" % module)))
	ok = SUPPORT.pins(P, [
		["the library's helpers are exactly the shipped manifest", shipped_files, manifest],
		["the free-spot row's module brings free_spot.gd",
			HELPERS.files_named_in(FileAccess.get_file_as_string("res://addons/eventforge/registration/modules/spawn_aces.gd")).has("free_spot.gd"), true],
		["the rows' modules ask for helpers the library has", in_templates.size() > 0, true],
	]) and ok
	_clear(root)
	return ok


static func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


static func _clear(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	for child: String in DirAccess.get_directories_at(path):
		_clear(path.path_join(child))
	DirAccess.remove_absolute(path)

# Godot EventSheets - the behaviour library: packs waiting in a folder Godot cannot see, copied into
# a project one folder at a time.
#
# Pinned by VALUE against a small library and a small project written under user:// for the run, so
# the rules are the rules the editor runs (every EventSheetPackLibrary function takes its folders as
# parameters) and a pin never moves when a real pack does:
#
#   * what a pack drags along is read from `@ace_requires` - a class name is the folder declaring it,
#     `pack:x` is folder x, an engine class brings nothing - transitively, each folder once;
#   * and from the pack's own `.tres` and `.tscn` files: a file naming a script of another pack brings
#     that pack; a loose helper script a pack names or loads is copied with it;
#   * a folder the project already holds is never overwritten, and Godot's own import files are not
#     copied;
#   * "used by" counts the lines that name a pack's class, the node its rows reach or its folder;
#   * the Welcome's kits are the tags at least four packs share, one kit per distinct set of packs;
#   * the picker's library search reads each member's `@ace_name` and never offers a pack the
#     project holds.
#
# And against the real tree: the library carries its `.gdignore`, and it is the shipped packs byte
# for byte (tools/build_library.gd's own gate, asked here so the suite fails on a stale library).
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const LIBRARY_BUILD := preload("res://tools/build_library.gd")
const SHIPPED := preload("res://addons/eventforge/shipped_pack_folders.gd")
const P := "behaviour_library_test"
static var root: String = SUPPORT.own_path("behaviour_library_test")
static var lib: String = root + "/library"
static var own_project: String = root + "/project"


static func run() -> bool:
	_clear(root)
	EventSheetPackLibrary.forget()
	_write(lib.path_join(".gdignore"), "")
	_write(lib.path_join("painter/painter.gd"), "## @ace_requires(Surface, Node2D)\n## @ace_tags(drawing, visual)\n## @ace_name(\"Painter\")\nclass_name Painter\nextends Node\n## Paints onto a surface. More words.\n\n## @ace_action\n## @ace_name(\"Splash Paint\")\n## @ace_codegen_template(\"$Painter.splash()\")\nfunc splash() -> void:\n\tpass\n")
	_write(lib.path_join("painter/painter.gd.uid"), "uid://painter1\n")
	_write(lib.path_join("painter/icon.svg.import"), "[remap]\n")
	_write(lib.path_join("surface/surface.gd"), "## @ace_requires(pack:brushes)\n## @ace_tags(drawing, visual)\nclass_name Surface\nextends Node2D\n")
	_write(lib.path_join("brushes/brushes.gd"), "## @ace_tags(drawing, visual)\nclass_name BrushSet\nextends Node\n")
	_write(lib.path_join("palette/palette.gd"), "## @ace_tags(drawing, visual)\nclass_name Palette\nextends Resource\n")
	_write(lib.path_join("stamp/stamp.gd"), "## @ace_tags(drawing, visual, stamp)\nclass_name Stamp\nextends Node\n")
	_write(lib.path_join("runner/runner.gd"), "## @ace_tags(movement)\nclass_name Runner\nextends Node\n\n## @ace_condition\n## @ace_name(\"Is Dashing\")\nfunc is_dashing() -> bool:\n\treturn false\n")
	_write(own_project.path_join("eventsheet_addons/brushes/brushes.gd"), "# the project's own copy\n")
	_write(own_project.path_join("player.gd"), "extends Node\nvar p: Painter = null\nfunc _ready() -> void:\n\t$Painter.splash()\n\tprint(\"no\")\n\t%Painter.splash()\n")
	_write(own_project.path_join("level.tscn"), "[ext_resource path=\"res://eventsheet_addons/painter/painter.gd\"]\n")
	var packs_dir: String = own_project.path_join("eventsheet_addons")

	var ok: bool = SUPPORT.pins(P, [
		["a library is a folder holding .gdignore", EventSheetPackLibrary.exists(lib), true],
		["a folder without .gdignore is no library", EventSheetPackLibrary.exists(own_project), false],
		["the library's folders, sorted", EventSheetPackLibrary.folders(lib),
			PackedStringArray(["brushes", "painter", "palette", "runner", "stamp", "surface"])],
		["@ace_requires entries across a folder, in file order", EventSheetPackLibrary.requirement_entries(lib.path_join("painter")),
			PackedStringArray(["Surface", "Node2D"])],
		["what a pack needs: the class's folder, then what that folder names, never an engine class",
			EventSheetPackLibrary.needs("painter", lib), PackedStringArray(["surface", "brushes"])],
		["a pack needing nothing drags nothing", EventSheetPackLibrary.needs("runner", lib), PackedStringArray()],
		["adding leaves out a folder the project already holds",
			EventSheetPackLibrary.folders_to_add("painter", lib, packs_dir), PackedStringArray(["painter", "surface"])],
	])

	var copied: Dictionary = EventSheetPackLibrary.copy_into_project(PackedStringArray(["painter", "brushes"]), lib, packs_dir)
	ok = SUPPORT.pins(P, [
		["the copy says what it copied and what it kept", [copied["ok"], copied["copied"], copied["kept"]],
			[true, PackedStringArray(["painter"]), PackedStringArray(["brushes"])]],
		["a folder already there is never overwritten",
			FileAccess.get_file_as_string(packs_dir.path_join("brushes/brushes.gd")), "# the project's own copy\n"],
		["the copy carries the script, its sidecar and the icon's import (the one import a pack ships)",
			[FileAccess.file_exists(packs_dir.path_join("painter/painter.gd")),
				FileAccess.get_file_as_string(packs_dir.path_join("painter/painter.gd.uid")),
				FileAccess.file_exists(packs_dir.path_join("painter/icon.svg.import"))],
			[true, "uid://painter1\n", true]],
		["a folder the library lacks is refused by name",
			EventSheetPackLibrary.copy_into_project(PackedStringArray(["nowhere"]), lib, packs_dir)["ok"], false],
		["the trash never takes a path that leaves the packs folder",
			EventSheetPackLibrary.send_to_trash("../player.gd", packs_dir), ERR_INVALID_PARAMETER],
		["the trash says when there is no such folder", EventSheetPackLibrary.send_to_trash("ghost", packs_dir), ERR_DOES_NOT_EXIST],
	]) and ok

	# A project pack nobody uses that reads the project's own Brushes: both are unused, together.
	_write(packs_dir.path_join("brush_user/brush_user.gd"), "class_name BrushUser\nextends Node\nvar brushes: BrushSet = null\n")
	_write(packs_dir.path_join("brushes/brushes.gd"), "class_name BrushSet\nextends Resource\n")
	var corpus: Array[Dictionary] = EventSheetPackLibrary.usage_corpus(own_project)
	var tidy_lines: PackedStringArray = PackedStringArray()
	for row: Dictionary in EventSheetPackLibrary.tidy_rows([{"dir": "brush_user", "name": "Brush User"},
			{"dir": "brushes", "name": "Brushes"}, {"dir": "painter", "name": "Painter"}], corpus, lib, packs_dir):
		tidy_lines.append("%s: %s%s" % [row["name"], EventSheetPackLibrary.used_by_text(row["users"]),
			"" if bool(row["in_library"]) else " (own)"])
	ok = SUPPORT.check(P, "Tidy: a pack read only by a pack nothing uses is unused too, and a used one names its files",
		tidy_lines, PackedStringArray(["Brush User: unused (own)", "Brushes: unused", "Painter: used by level.tscn, player.gd"])) and ok
	var painter_users: Array[Dictionary] = EventSheetPackLibrary.users("painter", corpus, packs_dir)
	var shown: Array = []
	for entry: Dictionary in painter_users:
		shown.append("%s:%d" % [str(entry["path"]).get_file(), int(entry["rows"])])
	ok = SUPPORT.pins(P, [
		["a sheet's rows naming the class or its node, and a scene naming the folder", shown, ["level.tscn:1", "player.gd:3"]],
		["nobody uses a pack nothing names", EventSheetPackLibrary.users("brush_user", corpus, packs_dir).size(), 0],
		["the Tidy line for an unused pack", EventSheetPackLibrary.used_by_text([]), "unused"],
		["the Tidy line for a used one names the files", EventSheetPackLibrary.used_by_text(painter_users), "used by level.tscn, player.gd"],
	]) and ok

	var library_packs: Array[Dictionary] = EventSheetPackLibrary.packs(lib, packs_dir)
	var states: Dictionary = {}
	for pack: Dictionary in library_packs:
		states[str(pack["dir"])] = str(pack["state"])
	var kit_lines: PackedStringArray = PackedStringArray()
	for kit: Dictionary in EventSheetPackLibrary.kits(library_packs):
		kit_lines.append("%s: %s" % [kit["tag"], ", ".join(kit["names"])])
	var found: PackedStringArray = PackedStringArray()
	for hit: Dictionary in EventSheetPackLibrary.search("dash", lib, packs_dir):
		found.append("%s · %s" % [hit["name"], hit["said"]])
	ok = SUPPORT.pins(P, [
		["a library pack the project holds is marked so", [states.get("painter"), states.get("runner")], ["project", "library"]],
		["kits: a tag four packs share, once for the same four (drawing and visual are one kit), never a data pack", kit_lines,
			PackedStringArray(["drawing: Brushes, Painter, Stamp, Surface"])],
		["the library search reads an action's name", found, PackedStringArray(["Runner · Is Dashing"])],
		["the library search never offers what the project holds", EventSheetPackLibrary.search("splash", lib, packs_dir).size(), 0],
		["the folders every kit copies, once each, minus what is there",
			EventSheetPackLibrary.kit_folders(EventSheetPackLibrary.kits(library_packs), lib, packs_dir),
			PackedStringArray(["surface", "stamp"])],
	]) and ok

	# The editor reads the search list on a worker thread; what it answers is what a direct read answers.
	EventSheetPackLibrary.forget()
	var ready_before: bool = EventSheetPackLibrary.search_ready(lib)
	EventSheetPackLibrary.warm_search(lib)
	var waited: int = 0
	while not EventSheetPackLibrary.search_ready(lib) and waited < 2000:
		OS.delay_msec(5)
		waited += 1
	var warmed: PackedStringArray = PackedStringArray()
	for hit: Dictionary in EventSheetPackLibrary.search("dash", lib, packs_dir):
		warmed.append("%s · %s" % [hit["name"], hit["said"]])
	ok = SUPPORT.pins(P, [
		["nothing is read until somebody asks", ready_before, false],
		["the worker's list answers as a direct read does", warmed, found],
	]) and ok

	# The editor's two-step copy: everything but the scripts first, then the scripts.
	_write(lib.path_join("runner/icon.svg"), "<svg/>")
	_write(lib.path_join("runner/runner.gd.uid"), "uid://runner1\n")
	EventSheetPackLibrary.copy_into_project(PackedStringArray(["runner"]), lib, packs_dir, true)
	var first_step: Array = [FileAccess.file_exists(packs_dir.path_join("runner/icon.svg")),
		FileAccess.file_exists(packs_dir.path_join("runner/runner.gd")), FileAccess.file_exists(packs_dir.path_join("runner/runner.gd.uid"))]
	EventSheetPackLibrary.copy_scripts(PackedStringArray(["runner"]), lib, packs_dir)
	ok = SUPPORT.pins(P, [
		["the first step copies the pictures and holds the scripts back", first_step, [true, false, false]],
		["the second step brings the scripts and their uid", [FileAccess.file_exists(packs_dir.path_join("runner/runner.gd")),
			FileAccess.get_file_as_string(packs_dir.path_join("runner/runner.gd.uid"))], [true, "uid://runner1\n"]],
	]) and ok

	ok = _pin_what_files_bring() and ok
	ok = _pin_newer_engine_sidecar() and ok

	# The real library, beside the plugin.
	ok = SUPPORT.pins(P, [
		["the plugin carries its library, invisible to Godot", EventSheetPackLibrary.exists(), true],
		["the library is the shipped packs, byte for byte, an icon sidecar by what it says (run tools/build_library.gd)",
			LIBRARY_BUILD.drift(LIBRARY_BUILD.SOURCE_ROOT, EventSheetPackLibrary.LIBRARY_ROOT, PackedStringArray(SHIPPED.FOLDERS), false),
			PackedStringArray()],
		["the mirror gate names a stale file", LIBRARY_BUILD.drift(lib, own_project, PackedStringArray(["painter"]), false).has("painter/painter.gd"), true],
	]) and ok
	ok = _pin_failed_copy(packs_dir) and ok
	_clear(root)
	EventSheetPackLibrary.forget()
	return ok


## Moods ships a file made from Mood File's script, Mood File's script names a class of Moods, and Moods
## loads a loose helper by its path. Either one brings the other, once, and the helper with the helper it
## names. Two packs that only have each other are both unused.
static func _pin_what_files_bring() -> bool:
	var pair_lib: String = root.path_join("pair/library")
	var packs_dir: String = root.path_join("pair/project/eventsheet_addons")
	_write(pair_lib.path_join(".gdignore"), "")
	_write(pair_lib.path_join("moods/mood.gd"), "class_name PairMood\nextends Node\nvar mixer: Script = load(\"res://eventsheet_addons/pair_mixer.gd\")\n")
	_write(pair_lib.path_join("moods/files/calm.tres"), "[ext_resource type=\"Script\" path=\"res://eventsheet_addons/mood_file/mood_file.gd\" id=\"1\"]\n[ext_resource type=\"Script\" path=\"res://eventsheet_addons/moods/mood.gd\" id=\"2\"]\n")
	_write(pair_lib.path_join("mood_file/mood_file.gd"), "## @ace_requires(PairMood)\nclass_name PairMoodFile\nextends Resource\nvar moods: Array[PairMood] = []\n")
	_write(pair_lib.path_join("stage/stage.gd"), "class_name PairStage\nextends Node\n")
	_write(pair_lib.path_join("stage/stage.tscn"), "[ext_resource type=\"Resource\" path=\"res://eventsheet_addons/moods/files/calm.tres\" id=\"1\"]\n")
	_write(pair_lib.path_join("_runtime/pair_mixer.gd"), "class_name PairMixer\nextends RefCounted\nvar tap: PairTap = null\n")
	_write(pair_lib.path_join("_runtime/pair_mixer.gd.uid"), "uid://pairmixer1\n")
	_write(pair_lib.path_join("_runtime/pair_tap.gd"), "class_name PairTap\nextends RefCounted\n")
	_write(pair_lib.path_join("_runtime/pair_other.gd"), "class_name PairOther\nextends RefCounted\n")
	var copied: Dictionary = EventSheetPackLibrary.copy_into_project(EventSheetPackLibrary.folders_to_add("moods", pair_lib, packs_dir), pair_lib, packs_dir)
	var ok: bool = SUPPORT.pins(P, [
		["a .tres made from another pack's script brings that pack", EventSheetPackLibrary.needs("moods", pair_lib), PackedStringArray(["mood_file"])],
		["and two packs that need each other bring one another once", EventSheetPackLibrary.needs("mood_file", pair_lib), PackedStringArray(["moods"])],
		["a .tscn does too, with what that pack's files bring", EventSheetPackLibrary.needs("stage", pair_lib), PackedStringArray(["moods", "mood_file"])],
		["adding the one copies both", copied["copied"], PackedStringArray(["moods", "mood_file"])],
		["and the loose helper it loads, its uid, and the helper that one names, no other", DirAccess.get_files_at(packs_dir),
			PackedStringArray(["pair_mixer.gd", "pair_mixer.gd.uid", "pair_tap.gd"])],
	])
	EventSheetPackLibrary.copy_into_project(PackedStringArray(["moods", "mood_file"]), pair_lib, packs_dir)
	var tidy: Array = EventSheetPackLibrary.tidy_rows([{"dir": "moods"}, {"dir": "mood_file"}],
		EventSheetPackLibrary.usage_corpus(root.path_join("pair/project")), pair_lib, packs_dir)
	ok = SUPPORT.check(P, "Tidy: two packs that only have each other are both unused",
		tidy.map(func(row: Dictionary) -> int: return (row["users"] as Array).size()), [0, 0]) and ok
	_write(root.path_join("pair/project/hero.gd"), "extends Node\nvar mood: PairMood = null\n")
	tidy = EventSheetPackLibrary.tidy_rows([{"dir": "moods"}, {"dir": "mood_file"}],
		EventSheetPackLibrary.usage_corpus(root.path_join("pair/project")), pair_lib, packs_dir)
	ok = SUPPORT.check(P, "Tidy: and both are used once a script of the game uses one",
		tidy.map(func(row: Dictionary) -> String: return EventSheetPackLibrary.used_by_text(row["users"])),
		["used by mood_file.gd, hero.gd", "used by calm.tres"]) and ok
	# The editor's two steps: the helper is a script, so it comes with the scripts.
	_clear(packs_dir)
	EventSheetPackLibrary.copy_into_project(PackedStringArray(["moods"]), pair_lib, packs_dir, true)
	var first_step: PackedStringArray = DirAccess.get_files_at(packs_dir)
	_write(packs_dir.path_join("pair_tap.gd"), "# the project's own\n")
	EventSheetPackLibrary.copy_scripts(PackedStringArray(["moods"]), pair_lib, packs_dir)
	return SUPPORT.pins(P, [
		["the first step brings no helper", first_step, PackedStringArray()],
		["the second brings it", FileAccess.file_exists(packs_dir.path_join("pair_mixer.gd")), true],
		["a helper the project holds is left as it is", FileAccess.get_file_as_string(packs_dir.path_join("pair_tap.gd")), "# the project's own\n"],
	]) and ok


## Godot 4.8 adds three default lines to the sidecar beside a pack's icon when it imports the pack. That is
## the engine's doing, not a change to the pack; any other value on those lines is one.
static func _pin_newer_engine_sidecar() -> bool:
	var packs_dir: String = root.path_join("newer_engine/packs")
	var lib_dir: String = root.path_join("newer_engine/library")
	var older: String = "[params]\n\ncompress/high_quality=false\nmipmaps/limit=-1\n"
	var newer: String = "[params]\n\ncompress/high_quality=false\ncompress/high_quality_mode=0\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\n"
	_write(packs_dir.path_join("stamp/icon.svg.import"), newer)
	_write(lib_dir.path_join("stamp/icon.svg.import"), older)
	_write(lib_dir.path_join(".gdignore"), "")
	var same: PackedStringArray = LIBRARY_BUILD.drift(packs_dir, lib_dir, PackedStringArray(["stamp"]), false)
	_write(packs_dir.path_join("stamp/icon.svg.import"), newer.replace("threshold=0.5", "threshold=0.2"))
	var changed: PackedStringArray = LIBRARY_BUILD.drift(packs_dir, lib_dir, PackedStringArray(["stamp"]), false)
	_write(packs_dir.path_join("fresh/icon.svg.import"), newer)
	LIBRARY_BUILD.drift(packs_dir, lib_dir, PackedStringArray(["stamp", "fresh"]), true)
	return SUPPORT.pins(P, [
		["a newer engine's default import lines are not drift", same, PackedStringArray()],
		["another value on one of them is", changed, PackedStringArray(["stamp/icon.svg.import"])],
		["the library is written as Godot 4.7 writes it",
			FileAccess.get_file_as_string(lib_dir.path_join("fresh/icon.svg.import")), older],
	])


## A copy that fails part way leaves nothing of itself in the project: the folders it had already
## copied and the one it was copying are taken back, so the next try is not "already there" and
## kept broken for good. A file standing where a folder had to go is the failure, and stays untouched.
static func _pin_failed_copy(packs_dir: String) -> bool:
	_write(packs_dir.path_join("stamp"), "a file, not a folder")
	var failed: Dictionary = EventSheetPackLibrary.copy_into_project(PackedStringArray(["surface", "palette", "stamp"]),
		lib, packs_dir)
	var ok: bool = SUPPORT.pins(P, [
		["a copy that fails part way says so and copied nothing", [failed["ok"], failed["copied"]],
			[false, PackedStringArray()]],
		["the folders it had copied before the failure are taken back",
			[DirAccess.dir_exists_absolute(packs_dir.path_join("surface")), DirAccess.dir_exists_absolute(packs_dir.path_join("palette"))],
			[false, false]],
		["the file in the way is never touched", FileAccess.get_file_as_string(packs_dir.path_join("stamp")), "a file, not a folder"],
	])
	# The second step failing takes back every folder the first step made. A folder standing where
	# the script has to go is what refuses its copy.
	DirAccess.remove_absolute(packs_dir.path_join("stamp"))
	var first: Dictionary = EventSheetPackLibrary.copy_into_project(PackedStringArray(["surface"]), lib, packs_dir, true)
	DirAccess.make_dir_recursive_absolute(packs_dir.path_join("surface/surface.gd"))
	var second: Error = EventSheetPackLibrary.copy_scripts(first["copied"], lib, packs_dir)
	ok = SUPPORT.pins(P, [
		["a failed script step reports its error", second != OK, true],
		["and leaves no half-copied folder behind", DirAccess.dir_exists_absolute(packs_dir.path_join("surface")), false],
	]) and ok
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

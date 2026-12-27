# Godot EventSheets - updating a behaviour the project already holds, without losing anything in its folder.
#
# Pinned against a small library and a small project written under user:// for the run, with a folder of its
# own standing in for the system trash:
#
#   * which copies differ: by what the shipped files say, never by line endings or by what Godot writes, and
#     never a folder that only shares its name with a behaviour;
#   * what an update does, said before it happens: every file it replaces, and why it cannot be done;
#   * what stays: every file the library does not ship, and the project's own `.uid` and `.import` files;
#   * whatever step fails, every folder is the old one again, byte for byte;
#   * what cannot be put back is kept and named, and the next start puts it back;
#   * what a link leads to is never touched, and a network path, which has no trash, is refused;
#   * a folder an editor that was closed left with nothing but the library's pictures is no behaviour yet.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const UPDATE := preload("res://addons/eventsheet/ace/pack_update.gd")
const P := "pack_update_test"
## A list of classes with nothing of this test in it. An empty one would ask Godot for its own.
const NO_CLASSES: Array = [{"class": "SomebodyElse", "path": "res://nowhere.gd"}]
const PAINTER := "## @ace_requires(UpSurface)\nclass_name UpPainter\nextends Node\nvar pool: UpPool = null\nvar speed: float = %s\n"
static var root: String = SUPPORT.own_path(P)
static var lib: String = root + "/library"
static var packs: String = root + "/project/eventsheet_addons"
static var bin: String = root + "/bin"


static func run() -> bool:
	EventSheetPackLibrary.forget()
	var ok: bool = _pin_what_differs()
	ok = _pin_the_plan() and ok
	ok = _pin_what_stays() and ok
	ok = _pin_failures() and ok
	ok = _pin_recover() and ok
	ok = _pin_what_is_kept() and ok
	ok = _pin_links() and ok
	ok = _pin_network_path() and ok
	ok = _pin_unfinished() and ok
	UPDATE._remove_stage(root)
	EventSheetPackLibrary.forget()
	return ok


## A library of three behaviours and a helper, and a project holding the older Painter and helper, a Surface
## that is the same but for its line endings, and a folder of the project's own called Runner.
static func _set_up() -> void:
	if DirAccess.dir_exists_absolute(root):
		UPDATE._remove_stage(root)
	_write(lib.path_join(".gdignore"), "")
	_write(lib.path_join("painter/painter.gd"), PAINTER % "2.0")
	_write(lib.path_join("painter/painter.gd.uid"), "uid://libpainter\n")
	_write(lib.path_join("painter/kinds/brush.gd"), "class_name UpBrush\nextends Resource\n")
	_write(lib.path_join("painter/kinds/brush.gd.uid"), "uid://libbrush\n")
	_write(lib.path_join("painter/icon.svg"), "<svg new/>")
	_write(lib.path_join("painter/icon.svg.import"), "[remap]\nlibrary\n")
	_write(lib.path_join("painter/same.txt"), "one\ntwo\n")
	_write(lib.path_join("surface/surface.gd"), "class_name UpSurface\nextends Node\n")
	_write(lib.path_join("runner/runner.gd"), "class_name UpRunner\nextends Node\n")
	_write(lib.path_join("_runtime/up_pool.gd"), "class_name UpPool\nextends RefCounted\n# new\n")
	_write(lib.path_join("_runtime/up_pool.gd.uid"), "uid://libpool\n")
	_write(packs.path_join("painter/painter.gd"), PAINTER % "1.0")
	_write(packs.path_join("painter/painter.gd.uid"), "uid://projectpainter\n")
	_write(packs.path_join("painter/icon.svg"), "<svg old/>")
	_write(packs.path_join("painter/icon.svg.import"), "[remap]\nproject\n")
	_write(packs.path_join("painter/same.txt"), "one\r\ntwo\r\n")
	_write(packs.path_join("painter/mine/notes.txt"), "mine")
	_write(packs.path_join("painter/.kept"), "hidden")
	# A name with a dot is hidden by itself on Linux and macOS, on Windows the file says so.
	FileAccess.set_hidden_attribute(packs.path_join("painter/.kept"), true)
	_write(packs.path_join("painter/old_shape.gd"), "class_name UpOldShape\nextends Resource\n")
	_write(packs.path_join("surface/surface.gd"), "class_name UpSurface\r\nextends Node\r\n")
	_write(packs.path_join("runner/runner.gd"), "class_name MyOwnRunner\nextends Node\n")
	_write(packs.path_join("up_pool.gd"), "class_name UpPool\nextends RefCounted\n# old\n")
	_write(packs.path_join("up_pool.gd.uid"), "uid://projectpool\n")
	EventSheetPackLibrary.forget()


static func _pin_what_differs() -> bool:
	_set_up()
	return SUPPORT.pins(P, [
		["the copies that differ, with a helper; not one that differs by line endings, nor the project's own folder",
			UPDATE.differing(lib, packs), {
				"painter": {"changed": PackedStringArray(["icon.svg", "painter.gd"]), "missing": PackedStringArray(["kinds/brush.gd"])},
				"_runtime": {"changed": PackedStringArray(["up_pool.gd"]), "missing": PackedStringArray()}}],
		["a list of updates is each one's own plan", UPDATE.offers(lib, packs, NO_CLASSES), {
			"painter": UPDATE.plan(PackedStringArray(["painter"]), lib, packs, NO_CLASSES),
			"_runtime": UPDATE.plan(PackedStringArray(["_runtime"]), lib, packs, NO_CLASSES)}],
		["a folder that only has the name is not the library's", UPDATE.is_librarys("runner", lib, packs), false],
	])


static func _pin_the_plan() -> bool:
	_set_up()
	var before: String = _tree(packs)
	var planned: Dictionary = UPDATE.plan(PackedStringArray(["painter"]), lib, packs, NO_CLASSES)
	var ok: bool = SUPPORT.pins(P, [
		["a behaviour comes after the helper it uses, and what is the same is left out", planned["items"], PackedStringArray(["up_pool.gd", "painter"])],
		["every file that is replaced is named", planned["replaced"], PackedStringArray(["up_pool.gd", "painter/icon.svg", "painter/painter.gd"])],
		["nothing is new, and nothing is in the way", [planned["added"], planned["message"]], [PackedStringArray(), ""]],
	])
	EventSheetPackLibrary._remove_tree(packs.path_join("surface"))
	ok = SUPPORT.pins(P, [
		["a behaviour it needs and the project lacks is added first", [UPDATE.plan(PackedStringArray(["painter"]), lib, packs, NO_CLASSES)["added"],
			UPDATE.plan(PackedStringArray(["painter"]), lib, packs, NO_CLASSES)["items"]],
			[PackedStringArray(["surface"]), PackedStringArray(["up_pool.gd", "surface", "painter"])]],
		["the helpers folder asks for the helpers that differ", UPDATE.plan(PackedStringArray(["_runtime"]), lib, packs, NO_CLASSES)["items"], PackedStringArray(["up_pool.gd"])],
		["the project's own folder is refused by its path", _refusal(["runner"]).contains(packs.path_join("runner")), true],
	]) and ok
	# A class the newer version brings that a script of the game already has.
	_write(root.path_join("project/hero.gd"), "class_name UpBrush\nextends Node\n")
	ok = SUPPORT.check(P, "a class name the project uses is refused, naming the file and the class",
		[_refusal(["painter"], [{"class": "UpBrush", "path": root.path_join("project/hero.gd")}]).contains("project/hero.gd"),
		_refusal(["painter"], [{"class": "UpBrush", "path": root.path_join("project/gone.gd")}])], [true, ""]) and ok
	# An older version kept the class in another file of the same folder.
	_write(packs.path_join("painter/brush_v1.gd"), "class_name UpBrush\nextends Resource\n")
	var refused: Dictionary = UPDATE.update(PackedStringArray(["painter"]), lib, packs, _bin, NO_CLASSES)
	DirAccess.remove_absolute(packs.path_join("painter/brush_v1.gd"))
	_write(packs.path_join("surface/surface.gd"), "class_name UpSurface\r\nextends Node\r\n")
	return SUPPORT.pins(P, [
		["an old script holding a class the newer version has in another file is refused, never doubled",
			[refused["ok"], str(refused["message"]).contains("painter/brush_v1.gd")], [false, true]],
		["and all of this touched nothing", _tree(packs) == before, true],
	]) and ok


static func _pin_what_stays() -> bool:
	_set_up()
	EventSheetPackLibrary._remove_tree(packs.path_join("surface"))
	var old_painter: String = _tree(packs.path_join("painter"))
	var done: Dictionary = UPDATE.update(PackedStringArray(["painter"]), lib, packs, _bin, NO_CLASSES)
	return SUPPORT.pins(P, [
		["an update says it is done", [done["ok"], done["message"]], [true, ""]],
		["afterwards nothing differs", UPDATE.differing(lib, packs), {}],
		["the shipped files are the library's", [_read("painter/painter.gd"), _read("painter/icon.svg"), _read("up_pool.gd")],
			[PAINTER % "2.0", "<svg new/>", "class_name UpPool\nextends RefCounted\n# new\n"]],
		["a new script comes with its uid, and what it needs is there", [_read("painter/kinds/brush.gd.uid"), _read("surface/surface.gd")],
			["uid://libbrush\n", "class_name UpSurface\nextends Node\n"]],
		["a script keeps the uid the project's scenes name it by", [_read("painter/painter.gd.uid"), _read("up_pool.gd.uid")],
			["uid://projectpainter\n", "uid://projectpool\n"]],
		["and a picture the import settings chosen here", _read("painter/icon.svg.import"), "[remap]\nproject\n"],
		["files the library does not ship stay, hidden ones and an older script too",
			[_read("painter/mine/notes.txt"), _read("painter/.kept"), _read("painter/old_shape.gd")],
			["mine", "hidden", "class_name UpOldShape\nextends Resource\n"]],
		["a file that says the same is left alone, line endings and all", _read("painter/same.txt"), "one\r\ntwo\r\n"],
		["the old folder is in the trash, whole", _tree(bin.path_join("painter")) == old_painter, true],
		["with the old helper, and nothing for what was only added", DirAccess.get_files_at(bin) + DirAccess.get_directories_at(bin),
			PackedStringArray(["up_pool.gd", "painter"])],
		["no hidden folder is left behind", DirAccess.dir_exists_absolute(packs.path_join(UPDATE.STAGE)), false],
	])


## Every step that can fail, each on a fresh project that must read the same afterwards.
static func _pin_failures() -> bool:
	var rows: Array = []
	for case: Array in [
			["the trash refuses the first one", func(_path: String) -> Error: return FAILED],
			["the trash refuses a later one", func(path: String) -> Error: return _bin(path) if path.ends_with("up_pool.gd") else FAILED],
			["the trash takes half a folder and fails", func(path: String) -> Error:
				DirAccess.remove_absolute(path.path_join("painter.gd"))
				return FAILED],
			["the trash says it is done and left the folder", func(_path: String) -> Error: return OK],
			["the trash takes the folder and says it failed", func(path: String) -> Error:
				_bin(path)
				return FAILED]]:
		_set_up()
		EventSheetPackLibrary._remove_tree(packs.path_join("surface"))
		var before: String = _tree(packs)
		var failed: Dictionary = UPDATE.update(PackedStringArray(["painter"]), lib, packs, case[1], NO_CLASSES)
		rows.append(["%s: everything is as it was, and it is said" % case[0],
			[failed["ok"], str(failed["message"]).is_empty(), _tree(packs) == before], [false, false, true]])
	# A file that cannot be written: a folder stands where one has to go.
	_set_up()
	_write(packs.path_join("painter/kinds/brush.gd/mine.txt"), "in the way")
	var held: String = _tree(packs)
	var trashed: Array = []
	var stopped: Dictionary = UPDATE.update(PackedStringArray(["painter"]), lib, packs, func(path: String) -> Error:
		trashed.append(path)
		return _bin(path), NO_CLASSES)
	rows.append(["a file that cannot be written stops it before anything is touched", [stopped["ok"], trashed, _tree(packs) == held], [false, [], true]])
	# The pictures that come first are taken out again when the rest does not follow.
	_set_up()
	EventSheetPackLibrary._remove_tree(packs.path_join("surface"))
	_write(lib.path_join("painter/fresh/dot.svg"), "<svg/>")
	_write(lib.path_join("surface/icon.svg"), "<svg/>")
	held = _tree(packs)
	var planned: Dictionary = UPDATE.plan(PackedStringArray(["painter"]), lib, packs, NO_CLASSES)
	var pictures: PackedStringArray = UPDATE.bring_pictures(planned, lib, packs)
	_write(pictures[0] + ".import", "[remap]\n")
	rows.append(["only pictures come first", pictures, PackedStringArray([packs.path_join("surface/icon.svg"), packs.path_join("painter/fresh/dot.svg")])])
	UPDATE.take_out(pictures, planned, packs)
	rows.append(["and they go again", _tree(packs) == held, true])
	pictures = UPDATE.bring_pictures(planned, lib, packs)
	UPDATE.prepare(planned, lib, packs)
	UPDATE.swap(planned, packs, _bin)
	rows.append(["a folder that only held its pictures is not sent to the trash", [_read("surface/icon.svg"), DirAccess.dir_exists_absolute(bin.path_join("surface"))], ["<svg/>", false]])
	return SUPPORT.pins(P, rows)


## The editor is closed after the old folder went and before the new one came.
static func _pin_recover() -> bool:
	_set_up()
	var before: String = _tree(packs)
	UPDATE.prepare(UPDATE.plan(PackedStringArray(["painter"]), lib, packs, NO_CLASSES), lib, packs)
	_close_after_the_trash()
	_write(packs.path_join("up_pool.gd"), "class_name UpPool\nextends RefCounted\n# old\n")
	var back: PackedStringArray = UPDATE.recover(packs)
	var rows: Array = [["the missing folder is put back, whole, and nothing else is touched", [back, _tree(packs) == before], [PackedStringArray(["painter"]), true]]]
	UPDATE.prepare(UPDATE.plan(PackedStringArray(["painter"]), lib, packs, NO_CLASSES), lib, packs)
	_write(packs.path_join("painter/painter.gd"), "# changed since\n")
	rows.append(["a folder that is there is never written over", [UPDATE.recover(packs), _read("painter/painter.gd")], [PackedStringArray(), "# changed since\n"]])
	rows.append(["nothing to do when no update was cut short", UPDATE.recover(packs), PackedStringArray()])
	return SUPPORT.pins(P, rows)


## A folder that cannot go back into the project stays in the hidden folder until it can.
static func _pin_what_is_kept() -> bool:
	_set_up()
	var stage: String = packs.path_join(UPDATE.STAGE)
	var before: String = _tree(packs)
	# The packs folder takes nothing new from the moment the old Painter is in the trash.
	var stopped: Dictionary = UPDATE.update(PackedStringArray(["painter"]), lib, packs, func(path: String) -> Error:
		var taken: Error = _bin(path)
		if path.ends_with("painter"):
			_take_nothing_new(packs, true)
		return taken, NO_CLASSES)
	var kept: String = _tree(stage.path_join("old/painter"))
	var tried_again: Dictionary = UPDATE.update(PackedStringArray(["painter"]), lib, packs, _bin, NO_CLASSES)
	_take_nothing_new(packs, false)
	var rows: Array = [
		["a folder that cannot be put back is kept whole", [stopped["ok"], kept], [false, _tree(bin.path_join("painter"))]],
		["and it is said which one and where it is", [str(stopped["message"]).contains("painter"),
			str(stopped["message"]).contains(ProjectSettings.globalize_path(stage)), tried_again["message"]], [true, true, stopped["message"]]],
		["the next start puts it back, and then the hidden folder goes", [UPDATE.recover(packs), _tree(packs) == before], [PackedStringArray(["painter"]), true]]]
	# The project got another copy before the kept one could go back: neither is thrown away.
	_write(stage.path_join("old/painter/painter.gd"), "# mine\n")
	rows.append(["a kept folder that differs from the project's stays, and holds back the next update", [UPDATE.recover(packs), _read(".eventsheet_update/old/painter/painter.gd"),
		_refusal(["painter"]).contains(ProjectSettings.globalize_path(stage)), _read("painter/painter.gd")], [PackedStringArray(), "# mine\n", true, PAINTER % "1.0"]])
	UPDATE._remove_stage(stage)
	# Closed while a folder was moved away to see whether it can be.
	DirAccess.make_dir_recursive_absolute(stage.path_join("moved"))
	DirAccess.rename_absolute(packs.path_join("painter"), stage.path_join("moved/painter"))
	rows.append(["a folder that was only moved away comes back", [UPDATE.recover(packs), _tree(packs) == before], [PackedStringArray(["painter"]), true]])
	# Closed half way, and at the next start another program has one of the kept files open.
	UPDATE.prepare(UPDATE.plan(PackedStringArray(["painter"]), lib, packs, NO_CLASSES), lib, packs)
	_close_after_the_trash()
	var open: FileAccess = FileAccess.open(stage.path_join("old/painter/painter.gd"), FileAccess.READ)
	var back: PackedStringArray = UPDATE.recover(packs)
	rows.append(["a kept file that is open does not keep the folder out", [back, _tree(packs.path_join("painter")) == _tree(bin.path_join("painter"))], [PackedStringArray(["painter"]), true]])
	_write(packs.path_join("painter/painter.gd"), "# changed since\n")
	if open != null:
		open.close()
	rows.append(["and what was left goes at the next start, whatever was changed since",
		[UPDATE.recover(packs), _read("painter/painter.gd"), DirAccess.dir_exists_absolute(stage)], [PackedStringArray(), "# changed since\n", false]])
	return SUPPORT.pins(P, rows)


## A link in a behaviour's folder leads to files of the user's somewhere else.
static func _pin_links() -> bool:
	_set_up()
	var art: String = root.path_join("my_art")
	var stage: String = packs.path_join(UPDATE.STAGE)
	_write(art.path_join("deep/precious.txt"), "precious")
	_link(packs.path_join("painter/art"), art)
	var rows: Array = [["the test has a link", UPDATE._is_link(packs.path_join("painter/art")), true]]
	var refused: Dictionary = UPDATE.update(PackedStringArray(["painter"]), lib, packs, func(path: String) -> Error:
		return _bin(path) if path.ends_with("up_pool.gd") else FAILED, NO_CLASSES)
	rows.append(["a folder with a link in it is refused, naming the link", [refused["ok"], str(refused["message"]).contains("painter/art")], [false, true]])
	rows.append(["and what it leads to is all there", FileAccess.get_file_as_string(art.path_join("deep/precious.txt")), "precious"])
	# Whatever brings a link into a folder that is removed, only the link goes.
	for each: Array in [[stage, func() -> void: UPDATE._remove_stage(stage)],
			[packs.path_join("fresh"), func() -> void: EventSheetPackLibrary.take_back(PackedStringArray(["fresh"]), packs)]]:
		DirAccess.make_dir_recursive_absolute(each[0])
		_link(str(each[0]).path_join("art"), art)
		(each[1] as Callable).call()
		rows.append(["removing %s leaves what its link leads to" % str(each[0]).get_file(),
			[DirAccess.dir_exists_absolute(each[0]), FileAccess.file_exists(art.path_join("deep/precious.txt"))], [false, true]])
	DirAccess.remove_absolute(packs.path_join("painter/art"))
	return SUPPORT.pins(P, rows)


## The same project by a network path. Skipped on a Windows that does not share its own disk with itself.
static func _pin_network_path() -> bool:
	_set_up()
	var here: String = ProjectSettings.globalize_path(packs)
	var there: String = "//localhost/" + here.replace(":", "$") if OS.get_name() == "Windows" else "/" + here
	if not DirAccess.dir_exists_absolute(there):
		return true
	var before: String = _tree(packs)
	var asked: Array = []
	var refused: Dictionary = UPDATE.update(PackedStringArray(["painter"]), lib, there, func(path: String) -> Error:
		asked.append(path)
		return _bin(path), NO_CLASSES)
	return SUPPORT.check(P, "a project on a network drive keeps its old files: nothing is sent to a trash that is not there",
		[refused["ok"], str(refused["message"]).contains("network"), asked, _tree(packs) == before], [false, true, [], true])


## The editor was closed after the pictures came and before the scripts did.
static func _pin_unfinished() -> bool:
	_set_up()
	EventSheetPackLibrary._remove_tree(packs.path_join("surface"))
	_write(lib.path_join("surface/icon.svg"), "<svg/>")
	var planned: Dictionary = UPDATE.plan(PackedStringArray(["painter"]), lib, packs, NO_CLASSES)
	_write(UPDATE.bring_pictures(planned, lib, packs)[0] + ".import", "[remap]\n")
	UPDATE.recover(packs)
	var again: Dictionary = UPDATE.plan(PackedStringArray(["painter"]), lib, packs, NO_CLASSES)
	var rows: Array = [
		["a folder with only the library's pictures is not held yet, so it can be added", [EventSheetPackLibrary.in_project("surface", packs, lib),
			EventSheetPackLibrary.folders_to_add("surface", lib, packs)], [false, PackedStringArray(["surface"])]],
		["and the update that was cut short can be done", [again["message"], again["added"]], ["", PackedStringArray(["surface"])]]]
	_write(packs.path_join("surface/mine.txt"), "mine")
	rows.append(["a file of the user's in it makes it the project's own", [EventSheetPackLibrary.in_project("surface", packs, lib),
		_refusal(["painter"]).contains("surface")], [true, true]])
	DirAccess.remove_absolute(packs.path_join("surface/mine.txt"))
	_write(packs.path_join("surface/icon.svg"), "<svg mine/>")
	rows.append(["so does a picture that says something else", EventSheetPackLibrary.in_project("surface", packs, lib), true])
	_write(packs.path_join("surface/icon.svg"), "<svg/>")
	var done: Dictionary = UPDATE.update(PackedStringArray(["painter"]), lib, packs, _bin, NO_CLASSES)
	rows.append(["and then it is whole", [done["ok"], _read("surface/surface.gd"), UPDATE.differing(lib, packs)], [true, "class_name UpSurface\nextends Node\n", {}]])
	return SUPPORT.pins(P, rows)


## What `swap` leaves when the editor is closed after the old Painter went to the trash.
static func _close_after_the_trash() -> void:
	DirAccess.rename_absolute(packs.path_join(UPDATE.STAGE).path_join("copies"), packs.path_join(UPDATE.STAGE).path_join("old"))
	UPDATE._remove_stage(bin.path_join("painter"))
	_bin(packs.path_join("painter"))


## A folder in which nothing new can be made, or one that is as it was.
static func _take_nothing_new(folder: String, on: bool) -> void:
	if OS.get_name() == "Windows":
		var path: String = ProjectSettings.globalize_path(folder).replace("/", "\\")
		OS.execute("icacls", [path, "/deny", "*S-1-1-0:(AD)"] if on else [path, "/remove:d", "*S-1-1-0"])
	else:
		FileAccess.set_unix_permissions(folder, 0x16D if on else 0x1ED)


## A link to a folder. On Windows a junction, which needs no special rights.
static func _link(path: String, target: String) -> void:
	if OS.get_name() == "Windows":
		OS.execute("cmd", ["/c", "mklink", "/J", ProjectSettings.globalize_path(path).replace("/", "\\"), ProjectSettings.globalize_path(target).replace("/", "\\")])
	else:
		DirAccess.open(root).create_link(ProjectSettings.globalize_path(target), ProjectSettings.globalize_path(path))


static func _refusal(wanted: Array, classes: Array = NO_CLASSES) -> String:
	return str(UPDATE.plan(PackedStringArray(wanted), lib, packs, classes)["message"])


## Stands in for the system trash.
static func _bin(path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(bin)
	return DirAccess.rename_absolute(path, bin.path_join(path.get_file()))


static func _read(inside: String) -> String:
	return FileAccess.get_file_as_string(packs.path_join(inside)) if FileAccess.file_exists(packs.path_join(inside)) else "<missing>"


## A folder as one text: every file's path and bytes.
static func _tree(folder: String) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for path: String in UPDATE._files_in(folder):
		lines.append("%s %s" % [path, FileAccess.get_md5(folder.path_join(path))])
	lines.sort()
	return "\n".join(lines)


static func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

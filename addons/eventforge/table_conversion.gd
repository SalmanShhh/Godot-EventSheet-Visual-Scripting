# Godot EventSheets - old tables becoming typed tables.
#
# A loot or random table saved before its rows had a class holds them in `entries`, a list of Dictionaries. A table
# of today holds them in a typed list (`drops`, `outcomes`) of small Resources, and keeps `entries` only as storage so
# an old file still loads and rolls. This file moves the rows across, following the moment-file conversion beside it.
#
# THE CONVERSION IS IN PLACE: the loaded resource keeps its object, its path and its uid and only has its rows moved,
# so every scene and script pointing at the file keeps working. An untouched file is never rewritten; the move happens
# on the first edit (one undo step with the edit), from the Doctor's door (every file, one undo step) or from the
# FileSystem menu. A running game never converts anything: its readers take both lists.
#
# The tables it knows are in TABLES, one row each, so a pack that gets the same form adds a row and its entry class.
# A key an old row did not hold has a meaning of its own (what the reader did with it), written down in `meaning`,
# so a turned-over row rolls exactly as the old one did. A file the move could not keep whole (a row that is not a
# Dictionary, a key the entry has no field for) is left as it is and named, never rewritten with less in it.
#
# Loaded BY PATH from the doors that use it and given no class_name.
@tool
extends RefCounted

const TYPED_ROWS_PATH: String = "res://addons/eventforge/typed_rows.gd"
const UNDO_STEPS_PATH: String = "res://addons/eventforge/editor/undo_steps.gd"
const MOMENTS_PATH: String = "res://addons/eventforge/moment_conversion.gd"

## The tables: the script class, the typed list and the older one, the entry class and what a missing key meant.
const TABLES: Dictionary = {
	"LootTableResource": {"typed": "drops", "older": "entries", "entry": "LootTableEntry",
		"meaning": {"item": "", "weight": 1.0, "tags": ""}},
	"RandomTableResource": {"typed": "outcomes", "older": "entries", "entry": "RandomTableEntry",
		"meaning": {"value": "", "weight": 0.0}},
}


static func _rows() -> GDScript:
	return load(TYPED_ROWS_PATH) as GDScript


## The table row of TABLES an object is, or {}.
static func spec_of(object: Variant) -> Dictionary:
	if not (object is Resource):
		return {}
	var script: Script = (object as Resource).get_script() as Script
	if script == null:
		return {}
	var label: String = str(script.get_global_name())
	return (TABLES[label] as Dictionary) if TABLES.has(label) else {}


## Whether a resource is a table still holding its rows the old way: the older list has rows, the typed list has none.
static func is_old_table(object: Variant) -> bool:
	var spec: Dictionary = spec_of(object)
	if spec.is_empty():
		return false
	var older: Variant = (object as Resource).get(str(spec["older"]))
	var typed: Variant = (object as Resource).get(str(spec["typed"]))
	return older is Array and not (older as Array).is_empty() and (not (typed is Array) or (typed as Array).is_empty())


## The older rows as rows of plain values in the typed list's columns, each key the old row lacked filled with what it
## meant. {"ok", "rows", "reason"}: not ok (with the reason in words) when a row cannot be kept whole.
static func rows_for(object: Resource) -> Dictionary:
	var spec: Dictionary = spec_of(object)
	var columns: Array = _rows().columns_of(str(spec.get("entry", "")))
	var named: PackedStringArray = PackedStringArray()
	for column: Variant in columns:
		named.append(str((column as Dictionary).get("name", "")))
	if spec.is_empty() or columns.is_empty():
		return {"ok": false, "rows": [], "reason": "The entry script is not in this project."}
	var out: Array = []
	var older: Variant = object.get(str(spec["older"]))
	for index: int in (older as Array).size() if older is Array else 0:
		var row: Variant = (older as Array)[index]
		if not (row is Dictionary):
			return {"ok": false, "rows": [], "reason": "Row %d is not a table row." % (index + 1)}
		var made: Dictionary = {}
		for key: Variant in (row as Dictionary).keys():
			if not named.has(str(key)):
				return {"ok": false, "rows": [], "reason": "Row %d has a \"%s\" key the entry has no field for." % [index + 1, str(key)]}
		for field: String in named:
			made[field] = (row as Dictionary)[field] if (row as Dictionary).has(field) else (spec["meaning"] as Dictionary).get(field, "")
		out.append(made)
	return {"ok": true, "rows": out, "reason": ""}


## One move of a table between the two shapes, done and undone. The same object throughout.
class Swap extends RefCounted:
	var file: Resource = null
	var typed_name: String = ""
	var older_name: String = ""
	var old_typed: Array = []
	var old_older: Array = []
	var new_typed: Array = []

	func apply() -> void:
		file.set(typed_name, new_typed)
		file.set(older_name, [])
		file.emit_changed()

	func revert() -> void:
		file.set(typed_name, old_typed)
		file.set(older_name, old_older.duplicate(true))
		file.emit_changed()


## The move for `file` whose typed list ends holding `rows` (its own older rows when none are given), or null when the
## file is not an old table or cannot be kept whole.
static func swap_for(file: Resource, rows: Variant = null) -> Swap:
	if not is_old_table(file):
		return null
	var spec: Dictionary = spec_of(file)
	var columns: Array = _rows().columns_of(str(spec["entry"]))
	var wanted: Array = []
	if rows is Array:
		wanted = rows as Array
	else:
		var found: Dictionary = rows_for(file)
		if not bool(found["ok"]):
			return null
		wanted = found["rows"] as Array
	var swap: Swap = Swap.new()
	swap.file = file
	swap.typed_name = str(spec["typed"])
	swap.older_name = str(spec["older"])
	swap.old_typed = (file.get(swap.typed_name) as Array).duplicate() if file.get(swap.typed_name) is Array else []
	swap.old_older = (file.get(swap.older_name) as Array).duplicate(true)
	swap.new_typed = _rows().entries_from(wanted, str(spec["entry"]), columns)
	return swap


## Moves one loaded table in memory, no undo. True when it moved.
static func convert_in_place(file: Resource) -> bool:
	var swap: Swap = swap_for(file)
	if swap == null:
		return false
	swap.apply()
	return true


## The first edit of an old table: the edited rows land in the typed list in ONE undo step, so Ctrl+Z gives the old
## table back with its old rows. `undo` is a plain UndoRedo a test hands in; in the editor Godot's own is used.
static func edit_step(file: Resource, rows: Array, label: String, undo: Object = null) -> bool:
	var swap: Swap = swap_for(file, rows)
	if swap == null:
		return false
	_step(swap.apply, swap.revert, swap, label, undo)
	return true


static func _step(do_call: Callable, undo_call: Callable, keep: Object, label: String, undo: Object) -> void:
	load(MOMENTS_PATH).call("_step", do_call, undo_call, keep, label, undo)


# ── Files on disk: the Doctor's "all at once" and the FileSystem entry ──────────────────────────────────


## The script class a .tres names in its first line, or "".
static func class_of_file(path: String) -> String:
	if path.get_extension().to_lower() != "tres" or not FileAccess.file_exists(path):
		return ""
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var line: String = file.get_line()
	var at: int = line.find("script_class=\"")
	if at < 0:
		return ""
	return line.substr(at + 14, line.find("\"", at + 14) - at - 14)


## The tables among these paths (a folder meaning the files under it) that still hold rows the old way. Sorted.
static func old_files_among(paths: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for path: String in paths:
		for candidate: String in load(MOMENTS_PATH).call("_files_under", path):
			if found.has(candidate) or not TABLES.has(class_of_file(candidate)):
				continue
			var file: Resource = ResourceLoader.load(candidate, "", ResourceLoader.CACHE_MODE_REUSE)
			if file != null and is_old_table(file):
				found.append(candidate)
	found.sort()
	return found


## {path: reason} for the tables among `paths` that hold old rows but could not be moved whole.
static func kept_back_among(paths: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	for path: String in old_files_among(paths):
		var file: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE)
		var found: Dictionary = rows_for(file)
		if not bool(found["ok"]):
			out[path] = str(found["reason"])
	return out


## Many tables at once, made so one undo step can hold the lot.
class Bulk extends RefCounted:
	var paths: PackedStringArray = PackedStringArray()
	var originals: Dictionary = {}
	var done: int = 0

	func apply() -> void:
		done = 0
		var conversion: GDScript = load("res://addons/eventforge/table_conversion.gd")
		for path: String in paths:
			var file: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE)
			if file == null:
				continue
			var swap: RefCounted = conversion.swap_for(file)
			if swap == null:
				continue
			if not originals.has(path):
				originals[path] = FileAccess.get_file_as_bytes(path)
			swap.apply()
			if load("res://addons/eventforge/moment_conversion.gd").save_keeping_uid(file, path) == OK:
				done += 1
		_tell_editor()

	func revert() -> void:
		for path: String in originals:
			var handle: FileAccess = FileAccess.open(path, FileAccess.WRITE)
			if handle != null:
				handle.store_buffer(originals[path] as PackedByteArray)
				handle.close()
			ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
		_tell_editor()

	func _tell_editor() -> void:
		if not (Engine.is_editor_hint() and Engine.has_singleton("EditorInterface")):
			return
		var filesystem: Object = (Engine.get_singleton("EditorInterface") as Object).call("get_resource_filesystem")
		if filesystem == null:
			return
		for path: String in paths:
			filesystem.call("update_file", path)


## Moves every old table among `paths` as ONE undo step. Returns how many were moved.
static func convert_files(paths: PackedStringArray, label: String, undo: Object = null) -> int:
	var bulk: Bulk = Bulk.new()
	bulk.paths = old_files_among(paths)
	if bulk.paths.is_empty():
		return 0
	_step(bulk.apply, bulk.revert, bulk, label, undo)
	return bulk.done

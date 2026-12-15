# Godot EventSheets - old tables becoming typed tables.
#
# A table saved before its rows had a class (loot, random, prices, stats, abilities, skins, quests, skill trees,
# encounters, and the shapes of a drawing prefab) holds them in a list of Dictionaries (`entries`, `bases`, `skills` ...). A table of today holds them in a
# typed list (`drops`, `outcomes`, `items` ...) of small Resources, and keeps the older list only as storage so an old
# file still loads and rolls. This file moves the rows across, following the moment-file conversion beside it.
#
# THE CONVERSION IS IN PLACE: the loaded resource keeps its object, its path and its uid and only has its rows moved,
# so every scene and script pointing at the file keeps working. An untouched file is never rewritten; the move happens
# on the first edit (one undo step with the edit), from the Doctor's door (every file, one undo step) or from the
# FileSystem menu. A running game never converts anything: its readers take both lists.
#
# The tables it knows are in TABLES, one row each, with one entry for every list the table holds (a stat sheet has
# two, a skin catalog has two): the typed list, the older one, the entry class and what a missing key meant. A pack
# that gets the same form adds a row and its entry class. A key an old row did not hold has a meaning of its own
# (what the reader did with it), written down in `meaning`, so a turned-over row reads exactly as the old one did. A
# file whose rows the move could not keep whole (a row that is not a Dictionary, a key the entry has no field for) is
# left as it is and named, never rewritten with less in it. A table with two lists turns both over in one step.
#
# Loaded BY PATH from the doors that use it and given no class_name.
@tool
extends RefCounted

const TYPED_ROWS_PATH: String = "res://addons/eventforge/typed_rows.gd"
const UNDO_STEPS_PATH: String = "res://addons/eventforge/editor/undo_steps.gd"
const MOMENTS_PATH: String = "res://addons/eventforge/moment_conversion.gd"
const NESTED_PATH: String = "res://addons/eventforge/nested_conversion.gd"
const SHAPES_PATH: String = "res://addons/eventforge/shapes_conversion.gd"
const JUICE_CARDS_PATH: String = "res://addons/eventforge/juice_cards_conversion.gd"

## The tables: for each script class its lists, each the typed list, the older one, the entry class and what a
## missing key meant to the reader.
const TABLES: Dictionary = {
	"LootTableResource": {"lists": [{"typed": "drops", "older": "entries", "entry": "LootTableEntry",
		"meaning": {"item": "", "weight": 1.0, "tags": ""}}]},
	"RandomTableResource": {"lists": [{"typed": "outcomes", "older": "entries", "entry": "RandomTableEntry",
		"meaning": {"value": "", "weight": 0.0}}]},
	"PriceTableResource": {"lists": [{"typed": "items", "older": "entries", "entry": "PriceTableItem",
		"meaning": {"id": "", "label": "", "price": 0.0, "currency": "", "stock": -1, "locked": false, "requires": ""}}]},
	"StatSheetResource": {"lists": [
		{"typed": "starting_stats", "older": "bases", "entry": "StatSheetBase", "meaning": {"stat": "", "value": 0.0}},
		{"typed": "stat_buffs", "older": "buffs", "entry": "StatSheetBuff",
			"meaning": {"buff_id": "", "stat": "", "value": 0.0, "mode": "add", "tags": "", "source": "", "duration": 0.0}}]},
	"AbilitySetResource": {"lists": [{"typed": "loadout", "older": "abilities", "entry": "AbilitySetAbility",
		"meaning": {"id": "", "cooldown": 0.0, "max_stacks": 1, "temporary": 0.0, "tags": ""}}]},
	"SkinCatalogResource": {"lists": [
		{"typed": "rarity_tiers", "older": "rarities", "entry": "SkinCatalogRarity", "meaning": {"name": "", "weight": 1.0, "tier": 0}},
		{"typed": "skin_list", "older": "skins", "entry": "SkinCatalogSkin",
			"meaning": {"id": "", "name": "", "rarity": "", "cost": 0.0, "tags": ""}}]},
	"QuestResource": {"lists": [{"typed": "goals", "older": "objectives", "entry": "QuestObjective",
		"meaning": {"name": "", "needed": 1}}]},
	"SkillTreeResource": {"lists": [{"typed": "nodes", "older": "skills", "entry": "SkillTreeSkill",
		"meaning": {"id": "", "name": "", "cost": 0, "requires": "", "max_level": 1, "grants": "", "column": -1, "row": -1}}]},
	"EncounterResource": {"lists": [{"typed": "waves", "older": "entries", "entry": "EncounterWave",
		"meaning": {"at_seconds": 0.0, "scene_path": "", "count": 1, "group_name": "", "note": ""}}]},
	# A storybook and a plan hold their parts inside each other, so they have no flat lists: nested_conversion.gd moves them.
	"StoryletResource": {"lists": [], "nested": true},
	"UHTNPlanResource": {"lists": [], "nested": true},
	# A Drawing Prefab holds one small Resource for each shape; shapes_conversion.gd moves its steps.
	"DrawingPrefabResource": {"lists": [], "shapes": true},
	# A Juice list holds one small Resource for each card; juice_cards_conversion.gd moves its steps.
	"JuiceList": {"lists": [], "juice_cards": true},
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


## Whether a table holds its parts inside each other (a storybook, a plan) rather than in flat lists.
static func is_nested(object: Variant) -> bool:
	return bool(spec_of(object).get("nested", false))


## Whether a table is a drawing of shapes (a Drawing Prefab) rather than a flat list or a book.
static func is_shapes(object: Variant) -> bool:
	return bool(spec_of(object).get("shapes", false))


## Whether a file is a list of juice cards (a Juice list) rather than a flat table or a drawing.
static func is_juice_cards(object: Variant) -> bool:
	return bool(spec_of(object).get("juice_cards", false))


## The lists a table holds, each {typed, older, entry, meaning}; empty for anything that is not a table.
static func lists_of(object: Variant) -> Array:
	return spec_of(object).get("lists", []) as Array


## The list of a table whose typed field is `typed_name` (the first when none is named), or {}.
static func list_named(object: Variant, typed_name: String = "") -> Dictionary:
	for list: Variant in lists_of(object):
		if typed_name.is_empty() or str((list as Dictionary)["typed"]) == typed_name:
			return list as Dictionary
	return {}


## Whether one list of a table still holds its rows the old way: the older list has rows, the typed list has none.
static func list_is_old(object: Resource, list: Dictionary) -> bool:
	var older: Variant = object.get(str(list["older"]))
	var typed: Variant = object.get(str(list["typed"]))
	return older is Array and not (older as Array).is_empty() and (not (typed is Array) or (typed as Array).is_empty())


## Whether a resource is a table with a list still holding its rows the old way.
static func is_old_table(object: Variant) -> bool:
	if is_nested(object):
		return load(NESTED_PATH).is_old(object)
	if is_shapes(object):
		return load(SHAPES_PATH).is_old(object)
	if is_juice_cards(object):
		return load(JUICE_CARDS_PATH).is_old(object)
	for list: Variant in lists_of(object):
		if list_is_old(object as Resource, list as Dictionary):
			return true
	return false


## The older rows of one list as rows of plain values in the typed list's columns (the first list when none is
## named), each key the old row lacked filled with what it meant. {"ok", "rows", "reason"}: not ok (with the reason
## in words) when a row cannot be kept whole.
static func rows_for(object: Resource, typed_name: String = "") -> Dictionary:
	var list: Dictionary = list_named(object, typed_name)
	var columns: Array = _rows().columns_of(str(list.get("entry", "")))
	var named: PackedStringArray = PackedStringArray()
	for column: Variant in columns:
		named.append(str((column as Dictionary).get("name", "")))
	if list.is_empty() or columns.is_empty():
		return {"ok": false, "rows": [], "reason": "The entry script is not in this project."}
	var out: Array = []
	var older: Variant = object.get(str(list["older"]))
	for index: int in (older as Array).size() if older is Array else 0:
		var row: Variant = (older as Array)[index]
		if not (row is Dictionary):
			return {"ok": false, "rows": [], "reason": "Row %d is not a table row." % (index + 1)}
		var made: Dictionary = {}
		for key: Variant in (row as Dictionary).keys():
			if not named.has(str(key)):
				return {"ok": false, "rows": [], "reason": "Row %d of %s has a \"%s\" key the entry has no field for." % [index + 1, str(list["older"]), str(key)]}
		for field: String in named:
			made[field] = (row as Dictionary)[field] if (row as Dictionary).has(field) else (list["meaning"] as Dictionary).get(field, "")
		out.append(made)
	return {"ok": true, "rows": out, "reason": ""}


## "" when every list of a table that still holds older rows can be moved whole, else the first reason it cannot.
static func unkept_reason(object: Resource) -> String:
	if is_nested(object):
		return ""
	if is_shapes(object):
		return load(SHAPES_PATH).unkept_reason(object)
	if is_juice_cards(object):
		return load(JUICE_CARDS_PATH).unkept_reason(object)
	for list: Variant in lists_of(object):
		if list_is_old(object, list as Dictionary):
			var found: Dictionary = rows_for(object, str((list as Dictionary)["typed"]))
			if not bool(found["ok"]):
				return str(found["reason"])
	return ""


## One move of a table between the two shapes, done and undone, for every list it covers. The same object throughout.
class Swap extends RefCounted:
	var file: Resource = null
	## One entry for each list moved: {typed, older, old_typed, old_older, new_typed}.
	var parts: Array = []

	func apply() -> void:
		for part: Dictionary in parts:
			file.set(str(part["typed"]), part["new_typed"])
			file.set(str(part["older"]), [])
		file.emit_changed()

	func revert() -> void:
		for part: Dictionary in parts:
			file.set(str(part["typed"]), part["old_typed"])
			file.set(str(part["older"]), (part["old_older"] as Array).duplicate(true))
		file.emit_changed()


## The move for `file`, or null when the file is not an old table or cannot be kept whole. Every list still holding
## older rows moves; `rows` (when given) are the rows the list named `edited_typed` ends holding (the first old list
## when none is named), so an edit and the move are one step.
static func swap_for(file: Resource, rows: Variant = null, edited_typed: String = "") -> RefCounted:
	if not is_old_table(file):
		return null
	if is_nested(file):
		return load(NESTED_PATH).swap_for(file, rows)
	if is_shapes(file):
		return load(SHAPES_PATH).swap_for(file, rows)
	if is_juice_cards(file):
		return load(JUICE_CARDS_PATH).swap_for(file, rows)
	if not unkept_reason(file).is_empty():
		return null
	var edited_list: String = edited_typed
	if edited_list.is_empty():
		for list: Variant in lists_of(file):
			if list_is_old(file, list as Dictionary):
				edited_list = str((list as Dictionary)["typed"])
				break
	var swap: Swap = Swap.new()
	swap.file = file
	for list: Variant in lists_of(file):
		var spec: Dictionary = list as Dictionary
		if not list_is_old(file, spec):
			continue
		var wanted: Array = []
		if rows is Array and str(spec["typed"]) == edited_list:
			wanted = rows as Array
		else:
			var found: Dictionary = rows_for(file, str(spec["typed"]))
			if not bool(found["ok"]):
				return null
			wanted = found["rows"] as Array
		swap.parts.append({"typed": str(spec["typed"]), "older": str(spec["older"]),
			"old_typed": (file.get(str(spec["typed"])) as Array).duplicate() if file.get(str(spec["typed"])) is Array else [],
			"old_older": (file.get(str(spec["older"])) as Array).duplicate(true),
			"new_typed": _rows().entries_from(wanted, str(spec["entry"]), _rows().columns_of(str(spec["entry"])))})
	return swap if not swap.parts.is_empty() else null


## Moves one loaded table in memory, no undo. True when it moved.
static func convert_in_place(file: Resource) -> bool:
	var swap: RefCounted = swap_for(file)
	if swap == null:
		return false
	swap.call("apply")
	return true


## The first edit of an old table: the edited rows land in the typed list (and any other list of the table moves with
## it) in ONE undo step, so Ctrl+Z gives the old table back with its old rows. `undo` is a plain UndoRedo a test
## hands in; in the editor Godot's own is used.
static func edit_step(file: Resource, rows: Array, label: String, undo: Object = null, edited_typed: String = "") -> bool:
	var swap: RefCounted = swap_for(file, rows, edited_typed)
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
		var reason: String = unkept_reason(file)
		if not reason.is_empty():
			out[path] = reason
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

# Godot EventSheets - the other behaviour tables as typed lists of Resources.
#
# Price tables, stat sheets, ability sets, skin catalogs, quests, skill trees and encounters keep their rows in typed
# lists now (`items`, `starting_stats` and `stat_buffs`, `loadout`, `rarity_tiers` and `skin_list`, `goals`, `nodes`,
# `waves`) and the older Dictionary lists only as storage. For each of them: the same rows read by the pack that
# loads them give the same state whether they sit in the older list or were turned over; a key an old row did not
# hold moves with the meaning it had; a table with two lists turns both over in one undo step; a row the move cannot
# keep whole leaves the file alone.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "typed_tables_more_test"
const CONVERSION := preload("res://addons/eventforge/table_conversion.gd")
const ROWS := preload("res://addons/eventforge/typed_rows.gd")

const FOLDER := "res://eventsheet_addons/"

## [class, script path, old lists {old field: rows}, the pack that reads it (path), what the reader is asked].
const CASES: Array = [
	["PriceTableResource", "price_table_resource/price_table_resource.gd", "priced_table/priced_table_behavior.gd",
		{"entries": [{"id": "sword", "label": "Sword", "price": 12.5, "currency": "gem", "stock": 3, "locked": true, "requires": "level 2"},
			{"id": "key", "label": "Key", "price": 5.0}]}],
	["StatSheetResource", "stat_sheet_resource/stat_sheet_resource.gd", "stat_forge/stat_forge_behavior.gd",
		{"bases": [{"stat": "speed", "value": 100.0}, {"stat": "hp"}],
			"buffs": [{"buff_id": "b1", "stat": "speed", "value": 1.5, "mode": "multiply", "tags": "a,b", "source": "s", "duration": 2.0},
				{"buff_id": "b2", "stat": "hp", "value": 10.0}]}],
	["AbilitySetResource", "ability_set_resource/ability_set_resource.gd", "abilities/abilities_behavior.gd",
		{"abilities": [{"id": "dash", "cooldown": 2.0, "max_stacks": 2, "temporary": 5.0, "tags": "move, fast"}, {"id": "blink"}]}],
	["SkinCatalogResource", "skin_catalog_resource/skin_catalog_resource.gd", "skin_vault/skin_vault_addon.gd",
		{"rarities": [{"name": "common", "weight": 100.0, "tier": 0}, {"name": "epic"}],
			"skins": [{"id": "cap", "name": "Cap", "rarity": "common", "cost": 50.0, "tags": "hat"}, {"id": "crown", "rarity": "epic"}]}],
	["QuestResource", "quest_resource/quest_resource.gd", "quest/quest_addon.gd",
		{"objectives": [{"name": "gem", "needed": 5}, {"name": "talk"}]}],
	["SkillTreeResource", "skill_tree_resource/skill_tree_resource.gd", "upgrades/upgrades_addon.gd",
		{"skills": [{"id": "a", "name": "A", "cost": 1, "requires": "", "max_level": 2, "grants": "speed x1.1 per level", "column": 0, "row": 0},
			{"id": "b", "requires": "a", "cost": 2}]}],
	["EncounterResource", "encounter_resource/encounter_resource.gd", "encounter_timeline/encounter_timeline_behavior.gd",
		{"entries": [{"at_seconds": 2.0, "scene_path": "res://a.tscn", "count": 3, "group_name": "g", "note": "n"},
			{"scene_path": "res://b.tscn"}]}],
]


static func run() -> bool:
	var ok: bool = true
	for case: Array in CASES:
		ok = _one_table(case) and ok
	ok = _two_lists() and ok
	ok = _readers_take_both() and ok
	ok = _files_on_disk() and ok
	return ok


## The same rows give the same state in the reader before and after the turn over; a missing key keeps its meaning; a
## row that cannot be kept whole leaves the table as it is.
static func _one_table(case: Array) -> bool:
	var label: String = str(case[0])
	var table_script: GDScript = load(FOLDER + str(case[1]))
	var old_lists: Dictionary = case[3] as Dictionary
	var older: Resource = _filled(table_script, old_lists)
	var turned: Resource = _filled(table_script, old_lists)
	var moved: bool = CONVERSION.convert_in_place(turned)
	var before: Variant = _snapshot(label, older, str(case[2]))
	var after: Variant = _snapshot(label, turned, str(case[2]))
	var passed: bool = SUPPORT.pins(P, [
		[label + " is known to the conversion", CONVERSION.lists_of(older).size() >= 1, true],
		[label + " is old before the move", CONVERSION.is_old_table(older), true],
		[label + " moves", moved, true],
		[label + " is not old after it", CONVERSION.is_old_table(turned), false],
		[label + " reads the same after the move as before it", after, before],
		[label + " reads something", str(before).length() > 20, true],
	])
	for list: Dictionary in CONVERSION.lists_of(turned):
		var held: Array = turned.get(str(list["typed"])) as Array
		var kept_rows: int = (old_lists[str(list["older"])] as Array).size()
		passed = SUPPORT.pins(P, [
			[label + " " + str(list["typed"]) + " holds one entry for each row", held.size(), kept_rows],
			[label + " " + str(list["older"]) + " is emptied", (turned.get(str(list["older"])) as Array).size(), 0],
		]) and passed
		# A key the older row lacked moves as what it meant.
		var rows: Dictionary = CONVERSION.rows_for(_filled(table_script, old_lists), str(list["typed"]))
		var last: Dictionary = (rows["rows"] as Array)[kept_rows - 1] as Dictionary
		for field: Variant in (list["meaning"] as Dictionary).keys():
			if not ((old_lists[str(list["older"])] as Array)[kept_rows - 1] as Dictionary).has(field):
				passed = SUPPORT.check(P, "%s: a missing %s moves as what it meant" % [label, str(field)], last[field], (list["meaning"] as Dictionary)[field]) and passed
		# A key the entry has no field for keeps the file as it is, and nothing is lost.
		var odd_lists: Dictionary = old_lists.duplicate(true)
		(odd_lists[str(list["older"])] as Array).append({"not_a_field": 1})
		var odd: Resource = _filled(table_script, odd_lists)
		passed = SUPPORT.pins(P, [
			[label + " " + str(list["older"]) + ": a key the entry has no field for is not moved", CONVERSION.convert_in_place(odd), false],
			[label + " " + str(list["older"]) + ": ...and every older row is still there", (odd.get(str(list["older"])) as Array).size(), kept_rows + 1],
			[label + " " + str(list["older"]) + ": ...and the file is named with its reason", CONVERSION.unkept_reason(odd).contains("not_a_field"), true],
		]) and passed
		var stray: Resource = _filled(table_script, _with_row(old_lists, str(list["older"]), 5))
		passed = SUPPORT.check(P, label + " " + str(list["older"]) + ": a row that is not a Dictionary is not moved",
			[CONVERSION.convert_in_place(stray), (stray.get(str(list["older"])) as Array).size()], [false, kept_rows + 1]) and passed
	return passed


## Two lists in one file turn over together in one step, an edit to one of them included, and one undo gives both back.
static func _two_lists() -> bool:
	var passed: bool = true
	for case: Array in [CASES[1], CASES[3]]:
		var table_script: GDScript = load(FOLDER + str(case[1]))
		var old_lists: Dictionary = case[3] as Dictionary
		var table: Resource = _filled(table_script, old_lists)
		var lists: Array = CONVERSION.lists_of(table)
		var first: Dictionary = lists[0] as Dictionary
		var second: Dictionary = lists[1] as Dictionary
		var edited: Array = CONVERSION.rows_for(table, str(first["typed"]))["rows"] as Array
		(edited[0] as Dictionary)[(first["meaning"] as Dictionary).keys()[1]] = 7.0
		var undo: UndoRedo = UndoRedo.new()
		var done: bool = CONVERSION.edit_step(table, edited, "Edit", undo, str(first["typed"]))
		passed = SUPPORT.pins(P, [
			[str(case[0]) + ": one edit moves both lists", [done, (table.get(str(first["typed"])) as Array).size(), (table.get(str(second["typed"])) as Array).size()],
				[true, (old_lists[str(first["older"])] as Array).size(), (old_lists[str(second["older"])] as Array).size()]],
			[str(case[0]) + ": the edit is in the first list", float((table.get(str(first["typed"]))[0] as Resource).get((first["meaning"] as Dictionary).keys()[1])), 7.0],
			[str(case[0]) + ": both older lists are empty", (table.get(str(first["older"])) as Array).size() + (table.get(str(second["older"])) as Array).size(), 0],
		]) and passed
		undo.undo()
		passed = SUPPORT.pins(P, [
			[str(case[0]) + ": one undo gives both older lists back", [(table.get(str(first["older"])) as Array).size(), (table.get(str(second["older"])) as Array).size()],
				[(old_lists[str(first["older"])] as Array).size(), (old_lists[str(second["older"])] as Array).size()]],
			[str(case[0]) + ": ...and empties both typed lists", (table.get(str(first["typed"])) as Array).size() + (table.get(str(second["typed"])) as Array).size(), 0],
			[str(case[0]) + ": ...and the older rows are the ones saved", (table.get(str(first["older"])) as Array)[0], (old_lists[str(first["older"])] as Array)[0]],
		]) and passed
	return passed


## A table holding both lists reads the typed rows and then the older ones, and a plain Dictionary row still works.
static func _readers_take_both() -> bool:
	var table_script: GDScript = load(FOLDER + "price_table_resource/price_table_resource.gd")
	var item_script: GDScript = load(FOLDER + "price_table_resource/price_table_item.gd")
	var table: Resource = table_script.new()
	var made: Resource = item_script.new()
	made.set("id", "typed")
	made.set("price", 3.0)
	var typed: Array = Array([], TYPE_OBJECT, &"Resource", item_script)
	typed.append(made)
	table.set("items", typed)
	table.set("entries", [{"id": "older", "price": 4.0}, 5])
	var shop: Node = load(FOLDER + "priced_table/priced_table_behavior.gd").new()
	shop.load_price_table(table)
	var ids: Array = []
	for entry: Variant in shop.get("_entries"):
		ids.append(str((entry as Object).get("id")))
	shop.free()
	return SUPPORT.pins(P, [
		["a table holding both lists reads the typed rows, then the older, and drops a stray element", ids, ["typed", "older"]],
		["a typed entry's missing price default is its own", float(made.get("price")), 3.0],
	])


## On disk: an untouched old file stays byte for byte, the Doctor's door turns every table over in place with its uid
## and one undo writes the old bytes back, and a turned-over file keeps no older rows.
static func _files_on_disk() -> bool:
	var passed: bool = true
	var dir: String = SUPPORT.own_path("typed_tables_more")
	DirAccess.make_dir_recursive_absolute(dir)
	var paths: PackedStringArray = PackedStringArray()
	var original: Dictionary = {}
	for case: Array in CASES:
		var table: Resource = _filled(load(FOLDER + str(case[1])), case[3] as Dictionary)
		var path: String = dir.path_join(str(case[0]).to_snake_case() + ".tres")
		ResourceSaver.save(table, path)
		paths.append(path)
		original[path] = FileAccess.get_file_as_bytes(path)
	var found: PackedStringArray = CONVERSION.old_files_among(PackedStringArray([dir]))
	passed = SUPPORT.pins(P, [
		["every old table is found on disk", found.size(), CASES.size()],
		["each file names its class", CONVERSION.class_of_file(paths[0]), "PriceTableResource"],
	]) and passed
	var undo: UndoRedo = UndoRedo.new()
	var count: int = CONVERSION.convert_files(PackedStringArray([dir]), "Turn tables over", undo)
	var stat_text: String = FileAccess.get_file_as_string(dir.path_join("stat_sheet_resource.tres"))
	passed = SUPPORT.pins(P, [
		["all of them are turned over in one step", count, CASES.size()],
		["a file with two lists has both typed lists", [stat_text.contains("starting_stats = "), stat_text.contains("stat_buffs = ")], [true, true]],
		["...and neither older list", [stat_text.contains("\nbases = "), stat_text.contains("\nbuffs = ")], [false, false]],
		["none is old afterwards", CONVERSION.old_files_among(PackedStringArray([dir])).size(), 0],
	]) and passed
	undo.undo()
	var same: bool = true
	for path: String in paths:
		same = same and FileAccess.get_file_as_bytes(path) == (original[path] as PackedByteArray)
	passed = SUPPORT.check(P, "one undo writes every old file back byte for byte", same, true) and passed
	for path: String in paths:
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)
	return passed


static func _with_row(lists: Dictionary, older: String, row: Variant) -> Dictionary:
	var copy: Dictionary = lists.duplicate(true)
	(copy[older] as Array).append(row)
	return copy


static func _filled(table_script: GDScript, lists: Dictionary) -> Resource:
	var table: Resource = table_script.new()
	for field: Variant in lists.keys():
		table.set(str(field), (lists[field] as Array).duplicate(true))
	return table


## What the pack that loads this table holds once it has loaded it, as plain values.
static func _snapshot(label: String, table: Resource, reader_path: String) -> Variant:
	var reader: Object = load(FOLDER + reader_path).new()
	var out: Variant = null
	match label:
		"PriceTableResource":
			reader.call("load_price_table", table)
			out = _deep(reader.get("_entries"))
		"StatSheetResource":
			reader.call("load_stat_sheet", table)
			out = [_deep(reader.get("_bases")), _deep(reader.get("_buffs")), reader.call("stat_total", "speed"), reader.call("stat_total", "hp")]
		"AbilitySetResource":
			reader.call("load_ability_set", table)
			out = _deep(reader.get("abilities"))
		"SkinCatalogResource":
			reader.call("load_catalog", table)
			out = [_deep(reader.get("_rarities")), _deep(reader.get("_skins"))]
		"QuestResource":
			table.set("quest_id", "q")
			reader.call("_remember", table)
			out = _deep(reader.get("_library"))
		"SkillTreeResource":
			reader.call("load_skill_tree", table)
			var ids: Array = []
			for index: int in int(reader.call("skill_count")):
				var id: String = str(reader.call("skill_id_at", index))
				ids.append([id, reader.call("skill_name_of", id), reader.call("skill_cost_of", id), reader.call("skill_requires_text", id),
					reader.call("skill_max_level_of", id), reader.call("skill_grants_text", id), reader.call("skill_column_of", id), reader.call("skill_row_of", id)])
			out = ids
		"EncounterResource":
			reader.call("load_encounter", table)
			out = _deep(reader.get("_entries"))
	if reader is Node:
		(reader as Node).free()
	return out


## Plain values from anything: a Dictionary or Array walked, an Object read as its script variables.
static func _deep(value: Variant) -> Variant:
	if value is Dictionary:
		var out: Dictionary = {}
		for key: Variant in (value as Dictionary).keys():
			out[key] = _deep((value as Dictionary)[key])
		return out
	if value is Array:
		var list: Array = []
		for element: Variant in (value as Array):
			list.append(_deep(element))
		return list
	if value is Object:
		var fields: Dictionary = {}
		for info: Dictionary in (value as Object).get_property_list():
			if (int(info["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
				fields[info["name"]] = _deep((value as Object).get(str(info["name"])))
		return fields
	return value

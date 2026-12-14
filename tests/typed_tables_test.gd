# Godot EventSheets - loot and random tables as typed lists of Resources.
#
# The same table and the same seed must give the same drops whether the rows sit in the older `entries` list
# (Dictionaries) or the typed list (`drops`, `outcomes`); a file holding both reads the typed rows then the older;
# an old table moves its rows to the typed list in place and Ctrl+Z gives it back; a row the move cannot keep whole
# keeps the file as it is; a missing key moves with the meaning it had.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "typed_tables_test"
const LOOTBOX := "res://eventsheet_addons/loot_table/loot_table_addon.gd"
const LOOT := "res://eventsheet_addons/loot_table_resource/loot_table_resource.gd"
const RANDOM_TABLE := "res://eventsheet_addons/random_table_resource/random_table_resource.gd"
const ADVANCED_RANDOM := "res://eventsheet_addons/advanced_random/advanced_random_addon.gd"
const CONVERSION := preload("res://addons/eventforge/table_conversion.gd")
const ROWS := preload("res://addons/eventforge/typed_rows.gd")

const DROPS: Array = [{"item": "gold", "weight": 70.0, "tags": ""}, {"item": "gem", "weight": 25.0, "tags": "shiny"},
	{"item": "crown", "weight": 5.0, "tags": "rare, shiny"}]


static func run() -> bool:
	var ok: bool = true
	var entry_script: GDScript = load("res://eventsheet_addons/loot_table_resource/loot_table_entry.gd")
	var old_table: Resource = load(LOOT).new()
	old_table.set("table_name", "chest")
	old_table.set("entries", DROPS.duplicate(true))
	var new_table: Resource = load(LOOT).new()
	new_table.set("table_name", "chest")
	var typed: Array = Array([], TYPE_OBJECT, &"Resource", entry_script)
	for row: Dictionary in DROPS:
		var made: Resource = entry_script.new()
		made.set("item", row["item"])
		made.set("weight", row["weight"])
		made.set("tags", row["tags"])
		typed.append(made)
	new_table.set("drops", typed)
	var both_table: Resource = load(LOOT).new()
	both_table.set("table_name", "chest")
	var first_only: Array = Array([], TYPE_OBJECT, &"Resource", entry_script)
	first_only.append(typed[0])
	both_table.set("drops", first_only)
	both_table.set("entries", [DROPS[1], DROPS[2]])
	var old_rolls: Array = _loot_rolls(old_table)
	ok = SUPPORT.pins(P, [
		["the same seed gives the same drops from an old table and a typed one", _loot_rolls(new_table), old_rolls],
		["a file holding both reads the typed rows, then the older", _loot_rolls(both_table), old_rolls],
		["the rolls are not all one item", old_rolls.has("gem") or old_rolls.has("crown"), true],
	]) and ok

	# The random table.
	var random_old: Resource = load(RANDOM_TABLE).new()
	random_old.set("entries", [{"value": "a", "weight": 3.0}, {"value": "b", "weight": 1.0}, {"value": "c"}])
	var random_new: Resource = load(RANDOM_TABLE).new()
	var random_entry: GDScript = load("res://eventsheet_addons/random_table_resource/random_table_entry.gd")
	var outcomes: Array = Array([], TYPE_OBJECT, &"Resource", random_entry)
	for pair: Array in [["a", 3.0], ["b", 1.0], ["c", 0.0]]:
		var outcome: Resource = random_entry.new()
		outcome.set("value", pair[0])
		outcome.set("weight", pair[1])
		outcomes.append(outcome)
	random_new.set("outcomes", outcomes)
	ok = SUPPORT.pins(P, [
		["a random table gives the same picks from old rows and typed ones", _picks(random_new), _picks(random_old)],
		["a plain Dictionary of its own with an entries list still works",
			_picks_from(_own_table()).has("a"), true],
	]) and ok

	# Turning over: in place, the same rolls, the meaning of a missing key kept, and Ctrl+Z.
	var loot_spec: Dictionary = CONVERSION.list_named(old_table)
	var before_rolls: Array = _loot_rolls(old_table)
	var undo: UndoRedo = UndoRedo.new()
	var moved: bool = CONVERSION.edit_step(old_table, ROWS.rows_of(old_table.get("entries"), ROWS.columns_of("LootTableEntry")), "Turn table over", undo)
	ok = SUPPORT.pins(P, [
		["the loot table is known to the conversion", str(loot_spec.get("typed", "")), "drops"],
		["an old table is old before the edit", CONVERSION.is_old_table(_fresh_old()), true],
		["the first edit turns it over", moved, true],
		["the rows are in the typed list", (old_table.get("drops") as Array).size(), 3],
		["the older list is empty", (old_table.get("entries") as Array).size(), 0],
		["the typed rows are entries of the entry class", str(((old_table.get("drops") as Array)[1] as Resource).get("item")), "gem"],
		["the table rolls the same after", _loot_rolls(old_table), before_rolls],
		["it is no longer an old table", CONVERSION.is_old_table(old_table), false],
	]) and ok
	undo.undo()
	ok = SUPPORT.pins(P, [
		["one undo gives the old rows back", (old_table.get("entries") as Array).size(), 3],
		["...and empties the typed list", (old_table.get("drops") as Array).size(), 0],
		["...and the old rows are the ones saved", (old_table.get("entries") as Array)[2], DROPS[2]],
	]) and ok

	var random_missing: Resource = random_old
	var found: Dictionary = CONVERSION.rows_for(random_missing)
	ok = SUPPORT.pins(P, [
		["a missing weight moves as what it meant to the reader (never drawn)", (found["rows"] as Array)[2]["weight"], 0.0],
		["a missing loot weight moves as what it meant (1.0)", (CONVERSION.rows_for(_with_rows([{"item": "x"}]))["rows"] as Array)[0]["weight"], 1.0],
		["a row that is not a Dictionary keeps the file as it is", bool(CONVERSION.rows_for(_with_rows([{"item": "x"}, 5]))["ok"]), false],
		["a key the entry has no field for keeps the file as it is", bool(CONVERSION.rows_for(_with_rows([{"item": "x", "icon": "y"}]))["ok"]), false],
		["...and nothing is moved for it", CONVERSION.convert_in_place(_with_rows([{"item": "x", "icon": "y"}])), false],
	]) and ok

	# Rows made back into entries: an unchanged row keeps its object, a new row is never shared.
	var columns: Array = ROWS.columns_of("LootTableEntry")
	var names: PackedStringArray = PackedStringArray()
	for column: Dictionary in columns:
		names.append(str(column["name"]))
	var kept: Array = ROWS.entries_from(ROWS.rows_of(typed, columns), "LootTableEntry", columns, typed)
	var grown_rows: Array = ROWS.rows_of(typed, columns)
	grown_rows.append({"item": "pearl"})
	grown_rows.append({"item": "pearl"})
	var grown: Array = ROWS.entries_from(grown_rows, "LootTableEntry", columns, typed)
	ok = SUPPORT.pins(P, [
		["the columns are the entry's fields in the order it declares them", ",".join(names), "item,weight,tags"],
		["the weight column is told its note", str(columns[1].get("about", "")).begins_with("How common"), true],
		["unchanged rows keep their own entry objects", kept[0] == typed[0] and kept[2] == typed[2], true],
		["a row added is a new entry", grown[3] != grown[4] and grown[3] != typed[0], true],
		["a new entry has the entry's own default weight", float((grown[3] as Resource).get("weight")), 1.0],
	]) and ok

	# The look rides a comment line over Godot's own line: reopened, it is the table look again, byte for byte.
	var source: String = FileAccess.get_file_as_string(LOOT)
	var reopened: EventSheetResource = SUPPORT.reopen(source, true, LOOT)
	var by_name: Dictionary = {}
	for row: Variant in reopened.events:
		if row is LocalVariable:
			by_name[(row as LocalVariable).name] = row
	var drops_attributes: Dictionary = (by_name["drops"] as LocalVariable).attributes if by_name.has("drops") else {}
	ok = SUPPORT.pins(P, [
		["the look comment above the typed list reads as the table look", str(drops_attributes.get("drawer", "")), "table"],
		["...with the weight column it names", str(drops_attributes.get("table_weight_column", "")), "weight"],
		["the older list reads as storage, not as a grid", bool((by_name["entries"] as LocalVariable).attributes.get("storage", false)) if by_name.has("entries") else false, true],
		["the file reopens and saves back byte for byte", SUPPORT.reemit(source, "user://typed_tables_loot_resource.gd"), source],
		["the entry's fields are in the Inspector in the order the entry declares them",
			",".join(PackedStringArray(ROWS.columns_of("LootTableEntry").map(func(c: Dictionary) -> String: return str(c["name"])))), "item,weight,tags"],
	]) and ok

	# On disk: saved, found, turned over in place with the uid kept, and one undo restores the bytes.
	var dir: String = SUPPORT.own_path("typed_tables")
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = dir.path_join("chest.tres")
	var saved: Resource = load(LOOT).new()
	saved.set("table_name", "chest")
	saved.set("entries", DROPS.duplicate(true))
	ResourceSaver.save(saved, path)
	var original_bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var untouched: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var disk_undo: UndoRedo = UndoRedo.new()
	var count: int = CONVERSION.convert_files(PackedStringArray([dir]), "Turn tables over", disk_undo)
	var text: String = FileAccess.get_file_as_string(path)
	ok = SUPPORT.pins(P, [
		["the file is found as an old table", CONVERSION.class_of_file(path), "LootTableResource"],
		["one file was turned over", count, 1],
		["the file now lists its rows as drops", text.contains("drops = Array[ExtResource"), true],
		["the file keeps no older rows", text.contains("entries ="), false],
		["an untouched file is byte for byte what was saved", untouched, original_bytes],
	]) and ok
	disk_undo.undo()
	ok = SUPPORT.pins(P, [
		["one undo writes the old bytes back", FileAccess.get_file_as_bytes(path), original_bytes],
	]) and ok
	# The Doctor's page and the menu's question.
	var one: Array[Dictionary] = EventSheetTableFilesDoctor.report(PackedStringArray(["res://loot/chest.tres"]), {})
	var held_back: Array[Dictionary] = EventSheetTableFilesDoctor.report(PackedStringArray(), {"res://loot/odd.tres": "Row 2 is not a table row."})
	ok = SUPPORT.pins(P, [
		["old tables give one note with a door", one.size() == 1 and one[0].has("fix"), true],
		["...that names the file", str(one[0]["message"]).contains("chest.tres"), true],
		["...and says what taking the plugin out does", str(one[0]["message"]).contains("not shown in the Inspector"), true],
		["nothing old, nothing said", EventSheetTableFilesDoctor.report(PackedStringArray(), {}).size(), 0],
		["a table that cannot move whole is named with its reason and has no door",
			held_back.size() == 1 and not held_back[0].has("fix") and str(held_back[0]["message"]).contains("Row 2 is not a table row."), true],
		["a loop over the older list is spelled for the new one",
			EventSheetTableFilesDoctor.new_spelling("\tfor row in chest.entries:", "drops"), "\tfor row in chest.drops:"],
		["...only when the line is exactly that loop", EventSheetTableFilesDoctor.new_spelling("\tvar n: int = chest.entries.size()", "drops"), ""],
		["the readers of a moved table are named by line",
			EventSheetTableFilesDoctor.readers_of_older_list({"res://a.gd": "var a = 1\nfor r in chest.entries:\n\tpass\n"}, PackedStringArray(["chest"])), {"res://a.gd": [2]}],
	]) and ok
	# A table held inside a scene is named, with the scene, and only while it keeps its rows the older way.
	var scene_old: String = "[gd_scene load_steps=3 format=3]\n\n[ext_resource type=\"Script\" uid=\"uid://abc\" path=\"res://loot/loot_table_resource.gd\" id=\"1_x\"]\n\n[sub_resource type=\"Resource\" id=\"Resource_a\"]\nscript = ExtResource(\"1_x\")\nentries = [{\"item\": \"gold\", \"weight\": 1.0}]\n\n[node name=\"Chest\" type=\"Node\"]\n"
	var scene_new: String = scene_old.replace("entries = [{\"item\": \"gold\", \"weight\": 1.0}]", "drops = Array[ExtResource(\"2_y\")]([SubResource(\"Resource_b\")])\nentries = []")
	var scene_empty: String = scene_old.replace("entries = [{\"item\": \"gold\", \"weight\": 1.0}]", "entries = []")
	var scripts: Dictionary = {"LootTableResource": "res://loot/loot_table_resource.gd"}
	var held: Dictionary = EventSheetTableFilesDoctor.scene_tables({"res://a.tscn": scene_old, "res://b.tscn": scene_new, "res://c.tscn": scene_empty}, scripts)
	var scene_notes: Array[Dictionary] = EventSheetTableFilesDoctor.report_scene_tables(held)
	ok = SUPPORT.pins(P, [
		["a table inside a scene that keeps its rows the older way is found", held, {"res://a.tscn": ["LootTableResource"]}],
		["it is named with its scene and told it moves on its first change", scene_notes.size() == 1 and str(scene_notes[0]["message"]).begins_with("a.tscn holds a table inside it (LootTableResource)"), true],
		["...and offers no door, because the scene is not loaded", scene_notes[0].has("fix"), false],
	]) and ok
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)
	return ok


## A resource of the user's own, a script with an `entries` list and nothing else.
static func _own_table() -> Resource:
	var script: GDScript = GDScript.new()
	script.source_code = "extends Resource\nvar entries: Array = [{\"value\": \"a\", \"weight\": 3.0}, {\"value\": \"b\", \"weight\": 1.0}]\n"
	script.reload()
	var table: Resource = Resource.new()
	table.set_script(script)
	return table


static func _fresh_old() -> Resource:
	return _with_rows(DROPS.duplicate(true))


static func _with_rows(rows: Array) -> Resource:
	var table: Resource = load(LOOT).new()
	table.set("entries", rows)
	return table


static func _loot_rolls(table: Resource) -> Array:
	var box: Node = load(LOOTBOX).new()
	box.load_from_resource(table)
	box._rng.seed = 777
	var out: Array = []
	var last: Array = [""]
	box.on_roll_result.connect(func() -> void: last[0] = box.roll_item())
	for _i: int in 40:
		box.roll("chest")
		out.append(last[0])
	box.free()
	return out


static func _picks(table: Variant) -> Array:
	return _picks_from(table)


static func _picks_from(table: Variant) -> Array:
	var random: Node = load(ADVANCED_RANDOM).new()
	random.set_random_seed(4242)
	var out: Array = []
	for _i: int in 40:
		out.append(random.pick_from_table(table))
	random.free()
	return out

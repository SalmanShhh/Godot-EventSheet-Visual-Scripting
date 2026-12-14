# Pack builder - loot_table_resource (a data-driven Custom Resource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## LootTableResource: a Custom Resource that holds a loot table's data as a .tres asset you fill in the
## Inspector - the data-driven way to author drops. Instead of building a table with a string of Add
## Entry actions, you edit a grid of item / weight / tags (one LootTableEntry per row) in the Inspector, save it as a .tres, and load
## it in one step (the LootBox "Load From Resource" action, or the Loot Table Loader behavior). It is a
## plain Resource (extends Resource) with exported fields, so it works with Godot's own Inspector and
## file system with no plugin at runtime.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "LootTableResource"
	sheet.class_description = "A loot table's drops as a data asset. Fill the drops grid in the Inspector, save as a .tres, and load it with the LootBox Load From Resource action or the Loot Table Loader behavior."
	sheet.variables = {
		"drops": {"type": "Array[LootTableEntry]", "default": [], "exported": true,
			"attributes": {"tooltip": "The drops this table can give, one entry each: the item, its weight (higher = commoner), and comma-separated tags.", "drawer": "table", "look_line": true, "table_weight_column": "weight"}},
		"entries": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Rows saved before drops had their own entries. They are kept so an old table still loads and rolls; the first change made in the Inspector moves them to drops."}},
		"pity_tag": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "Optional: a tag to guarantee after a streak of misses (leave blank for no pity).", "look": "table_tag", "look_args": ["drops", "tags"]}},
		"pity_threshold": {"type": "int", "default": 0, "exported": true,
			"attributes": {"tooltip": "How many misses before the pity tag is guaranteed (0 = off).", "range": {"min": "0", "max": "500", "step": "1"}}},
		"table_name": {"type": "String", "default": "loot", "exported": true,
			"attributes": {"tooltip": "The name this table registers under in the LootBox when loaded."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/loot_table_resource/loot_table_resource") and build_entry()


## LootTableEntry: one possible drop, a plain Resource with three named fields. A table's drops list holds
## these, so a row has a name for what it is, a slider and a description on hover in Godot's own Inspector, and
## a sheet reads `drop.item` instead of `row["item"]`. No @tool: it is plain data a project can read anywhere.
static func build_entry() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "LootTableEntry"
	sheet.class_description = "One possible drop of a loot table."
	sheet.variables = {
		"item": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The item this drop gives."}},
		"weight": {"type": "float", "default": 1.0, "exported": true,
			"attributes": {"tooltip": "How common it is next to the others. Higher is commoner.", "range": {"min": "0.0", "max": "100.0", "step": "0.1", "or_greater": true}}},
		"tags": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "Words a guarantee or a pity rule looks for, with commas between them."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/loot_table_resource/loot_table_entry")

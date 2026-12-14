# Pack builder - price_table_resource (a data-driven Custom Resource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## PriceTableResource: a priced-interaction table - a shop's stock, an upgrade kiosk's tiers, a toll
## gate's fares, a skill tree's nodes - as ONE .tres data asset you fill in the Inspector. This is the
## data-driven half of the Priced Tables pack: instead of a wall of Add Entry actions, a designer edits
## one grid of id / label / price / currency / stock / unlocked / requires, saves the .tres, and the
## Priced Table behavior loads it in one step with Load Price Table. Variants (a second vendor, a hard
## mode price list) are other .tres files. A plain Resource (extends Resource), so it works with Godot's
## own Inspector and file system with no plugin at runtime.
##
## Because Inspector table cells hold scalars (a cell cannot nest an array), everything an entry needs
## lives in ONE row - the same table-drawer shape LootTableResource and QuestResource use.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "PriceTableResource"
	sheet.addon_version = "1.0.0"
	sheet.class_description = "A priced-interaction table as a data asset: what is for sale, what it costs, in which currency, how many are left, and whether it is unlocked yet. Load it into a Priced Table behavior with Load Price Table - the data-driven alternative to building a shop out of actions."
	sheet.addon_category = "Priced Tables"
	sheet.addon_tags = PackedStringArray(["shop", "economy", "resource"])
	sheet.variables = {
		"items": {"type": "Array[PriceTableItem]", "default": [], "exported": true,
			"attributes": {"group": "Entries",
				"tooltip": "One row per thing for sale: its id, label, price and currency, how many are left, whether it starts locked, and what it requires.", "drawer": "table", "look_line": true}},
		"entries": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across."}},
		"default_currency": {"type": "String", "default": "gold", "exported": true,
			"attributes": {"group": "Identity",
				"tooltip": "The currency id used by any entry that leaves its own currency cell blank - so a single-currency shop only fills it in once."}},
		"table_name": {"type": "String", "default": "shop", "exported": true,
			"attributes": {"group": "Identity",
				"tooltip": "A readable name for this table (\"Blacksmith\", \"Tier 2 upgrades\"), read back with the Table Name expression for a shop window's title."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/price_table_resource/price_table_resource") and build_entry()


## PriceTableItem: one thing for sale: an id, a label, a price, a currency, how many are left, whether it starts locked and a requirement note. A plain Resource with named fields, no @tool, so it is plain data a project can read anywhere.
static func build_entry() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "PriceTableItem"
	sheet.class_description = "One thing for sale in a price table."
	sheet.variables = {
		"id": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The id a sheet buys it by, such as sword. Loading a second table replaces entries that share an id."}},
		"label": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The name the shop window shows."}},
		"price": {"type": "float", "default": 0.0, "exported": true,
			"attributes": {"tooltip": "What it costs, in its currency. Never below zero.", "range": {"min": "0.0", "max": "1000.0", "step": "0.01", "or_greater": true}}},
		"currency": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The currency this entry is paid in. Blank uses the default currency of the table."}},
		"stock": {"type": "int", "default": -1, "exported": true,
			"attributes": {"tooltip": "How many can be bought before it sells out. -1 is unlimited.", "range": {"min": "-1", "max": "999", "step": "1", "or_greater": true}}},
		"locked": {"type": "bool", "default": false, "exported": true,
			"attributes": {"tooltip": "Ticked: the entry starts locked and cannot be bought until something unlocks it."}},
		"requires": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "A note on what unlocks it, for your own screen to show. The table itself never reads it."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/price_table_resource/price_table_item")

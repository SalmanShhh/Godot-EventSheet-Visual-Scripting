# Pack builder - skin_catalog_resource (a data-driven Custom Resource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## SkinCatalogResource: a Custom Resource that holds a whole cosmetics catalog as a .tres asset you fill
## in the Inspector - the data-driven way to author SkinVault's rarities and skins. Instead of a string
## of Register Rarity / Register Skin actions, you edit two grids in the Inspector, save it as a .tres,
## and load it in one step (the SkinVault "Load Catalog" action, or the Skin Catalog Loader behavior).
## It is a plain Resource with exported fields, so it works with Godot's own Inspector and file system.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "SkinCatalogResource"
	sheet.class_description = "A cosmetics catalog as a data asset for the SkinVault pack. Fill the rarities and skins grids in the Inspector, save as a .tres, and load it with the SkinVault Load Catalog action or the Skin Catalog Loader behavior."
	sheet.variables = {
		"rarity_tiers": {"type": "Array[SkinCatalogRarity]", "default": [], "exported": true,
			"attributes": {"tooltip": "One row per rarity: its name, a roll weight (higher = commoner), and a tier rank (higher = rarer; pity guarantees a tier at or above the pity rarity).", "drawer": "table", "look_line": true, "table_weight_column": "weight"}},
		"rarities": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across."}},
		"skin_list": {"type": "Array[SkinCatalogSkin]", "default": [], "exported": true,
			"attributes": {"tooltip": "One row per skin: a unique id, a display name, its rarity (must match a rarity above), a cost (0 = not purchasable), and comma-separated tags.", "drawer": "table", "look_line": true}},
		"skins": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/skin_catalog_resource/skin_catalog_resource") and build_rarity() and build_skin()


## SkinCatalogRarity: one rarity: a name, a roll weight and a tier rank. A plain Resource with named fields, no @tool, so it is plain data a project can read anywhere.
static func build_rarity() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "SkinCatalogRarity"
	sheet.class_description = "One rarity in a skin catalog."
	sheet.variables = {
		"name": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The name of the rarity, such as common or epic. Skins point at it by this name."}},
		"weight": {"type": "float", "default": 1.0, "exported": true,
			"attributes": {"tooltip": "How common it is next to the others. Higher is commoner.", "range": {"min": "0.0", "max": "100.0", "step": "0.1", "or_greater": true}}},
		"tier": {"type": "int", "default": 0, "exported": true,
			"attributes": {"tooltip": "A rank: higher is rarer. A pity guarantee gives a skin of this tier or above.", "range": {"min": "0", "max": "20", "step": "1", "or_greater": true}}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/skin_catalog_resource/skin_catalog_rarity")


## SkinCatalogSkin: one skin: an id, a name, a rarity, a cost and its tags. A plain Resource with named fields, no @tool, so it is plain data a project can read anywhere.
static func build_skin() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "SkinCatalogSkin"
	sheet.class_description = "One skin in a skin catalog."
	sheet.variables = {
		"id": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "A unique id the skin is unlocked and equipped by."}},
		"name": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The name the player reads."}},
		"rarity": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The name of one of the rarities of this catalog."}},
		"cost": {"type": "float", "default": 0.0, "exported": true,
			"attributes": {"tooltip": "What it costs to buy. 0 means it cannot be bought.", "range": {"min": "0.0", "max": "10000.0", "step": "1", "or_greater": true}}},
		"tags": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "Words a roll can be limited to, with commas between them."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/skin_catalog_resource/skin_catalog_skin")

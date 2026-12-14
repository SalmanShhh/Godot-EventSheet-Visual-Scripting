# @ace_version(1.0.0)
@icon("res://eventsheet_addons/skin_catalog_resource/icon.svg")
class_name SkinCatalogResource
extends Resource
## A cosmetics catalog as a data asset for the SkinVault pack. Fill the rarities and skins grids in the Inspector, save as a .tres, and load it with the SkinVault Load Catalog action or the Skin Catalog Loader behavior.

# @inspector_look table:weight=weight
## One row per rarity: its name, a roll weight (higher = commoner), and a tier rank (higher = rarer; pity guarantees a tier at or above the pity rarity).
@export var rarity_tiers: Array[SkinCatalogRarity] = []
## Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across.
@export_storage var rarities: Array = []
# @inspector_look table
## One row per skin: a unique id, a display name, its rarity (must match a rarity above), a cost (0 = not purchasable), and comma-separated tags.
@export var skin_list: Array[SkinCatalogSkin] = []
## Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across.
@export_storage var skins: Array = []

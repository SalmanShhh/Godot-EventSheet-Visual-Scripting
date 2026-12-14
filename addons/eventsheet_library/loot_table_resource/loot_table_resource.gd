# @ace_version(1.0.0)
@icon("res://eventsheet_addons/loot_table_resource/icon.svg")
class_name LootTableResource
extends Resource
## A loot table's drops as a data asset. Fill the drops grid in the Inspector, save as a .tres, and load it with the LootBox Load From Resource action or the Loot Table Loader behavior.

# @inspector_look table:weight=weight
## The drops this table can give, one entry each: the item, its weight (higher = commoner), and comma-separated tags.
@export var drops: Array[LootTableEntry] = []
## Rows saved before drops had their own entries. They are kept so an old table still loads and rolls; the first change made in the Inspector moves them to drops.
@export_storage var entries: Array = []
## Optional: a tag to guarantee after a streak of misses (leave blank for no pity).
@export_custom(PROPERTY_HINT_NONE, "eventsheet:table_tag:drops:tags") var pity_tag: String = ""
## How many misses before the pity tag is guaranteed (0 = off).
@export_range(0, 500, 1) var pity_threshold: int = 0
## The name this table registers under in the LootBox when loaded.
@export var table_name: String = "loot"

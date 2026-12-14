# @ace_version(1.0.0)
@icon("res://eventsheet_addons/loot_table_resource/icon.svg")
class_name LootTableEntry
extends Resource
## One possible drop of a loot table.

## The item this drop gives.
@export var item: String = ""
## How common it is next to the others. Higher is commoner.
@export_range(0.0, 100.0, 0.1, "or_greater") var weight: float = 1.0
## Words a guarantee or a pity rule looks for, with commas between them.
@export var tags: String = ""

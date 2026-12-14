# @ace_version(1.0.0)
@icon("res://eventsheet_addons/random_table_resource/icon.svg")
class_name RandomTableEntry
extends Resource
## One possible outcome of a random table.

## What this outcome gives: an item id, a name, a scene path - any string.
@export var value: String = ""
## How common it is next to the others. Higher is commoner.
@export_range(0.0, 100.0, 0.1, "or_greater") var weight: float = 1.0

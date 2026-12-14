# @ace_version(1.0.0)
@icon("res://eventsheet_addons/random_table_resource/icon.svg")
class_name RandomTableResource
extends Resource
## A weighted random table as a data asset. Fill the outcomes grid (value + weight) in the Inspector, save as a .tres, and draw from it with Advanced Random's Pick From Table.

# @inspector_look table:weight=weight
## One entry per outcome: its value (any string - an item id, a name, a scene path) and weight (higher = commoner).
@export var outcomes: Array[RandomTableEntry] = []
## Rows saved before outcomes existed. Kept so an old table still loads and draws; the first change made in the Inspector moves them to outcomes.
@export_storage var entries: Array = []

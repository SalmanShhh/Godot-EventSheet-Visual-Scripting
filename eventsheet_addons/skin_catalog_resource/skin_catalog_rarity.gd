# @ace_version(1.0.0)
@icon("res://eventsheet_addons/skin_catalog_resource/icon.svg")
class_name SkinCatalogRarity
extends Resource
## One rarity in a skin catalog.

## The name of the rarity, such as common or epic. Skins point at it by this name.
@export var name: String = ""
## How common it is next to the others. Higher is commoner.
@export_range(0.0, 100.0, 0.1, "or_greater") var weight: float = 1.0
## A rank: higher is rarer. A pity guarantee gives a skin of this tier or above.
@export_range(0, 20, 1, "or_greater") var tier: int = 0

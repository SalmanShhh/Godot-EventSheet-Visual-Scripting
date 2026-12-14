# @ace_version(1.0.0)
@icon("res://eventsheet_addons/skin_catalog_resource/icon.svg")
class_name SkinCatalogSkin
extends Resource
## One skin in a skin catalog.

## A unique id the skin is unlocked and equipped by.
@export var id: String = ""
## The name the player reads.
@export var name: String = ""
## The name of one of the rarities of this catalog.
@export var rarity: String = ""
## What it costs to buy. 0 means it cannot be bought.
@export_range(0.0, 10000.0, 1, "or_greater") var cost: float = 0.0
## Words a roll can be limited to, with commas between them.
@export var tags: String = ""

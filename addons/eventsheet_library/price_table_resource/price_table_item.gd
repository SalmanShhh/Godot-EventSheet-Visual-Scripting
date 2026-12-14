# @ace_version(1.0.0)
@icon("res://eventsheet_addons/price_table_resource/icon.svg")
class_name PriceTableItem
extends Resource
## One thing for sale in a price table.

## The id a sheet buys it by, such as sword. Loading a second table replaces entries that share an id.
@export var id: String = ""
## The name the shop window shows.
@export var label: String = ""
## What it costs, in its currency. Never below zero.
@export_range(0.0, 1000.0, 0.01, "or_greater") var price: float = 0.0
## The currency this entry is paid in. Blank uses the default currency of the table.
@export var currency: String = ""
## How many can be bought before it sells out. -1 is unlimited.
@export_range(-1, 999, 1, "or_greater") var stock: int = -1
## Ticked: the entry starts locked and cannot be bought until something unlocks it.
@export var locked: bool = false
## A note on what unlocks it, for your own screen to show. The table itself never reads it.
@export var requires: String = ""

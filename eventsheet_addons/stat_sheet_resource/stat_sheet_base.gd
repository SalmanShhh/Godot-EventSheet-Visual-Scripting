# @ace_version(1.0.0)
@icon("res://eventsheet_addons/stat_sheet_resource/icon.svg")
class_name StatSheetBase
extends Resource
## The starting value of one stat in a stat sheet.

## The stat this sets, such as speed or hp.
@export var stat: String = ""
## The value of the stat before any buff.
@export var value: float = 0.0

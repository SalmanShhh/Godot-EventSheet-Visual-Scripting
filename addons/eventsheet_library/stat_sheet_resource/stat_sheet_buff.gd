# @ace_version(1.0.0)
@icon("res://eventsheet_addons/stat_sheet_resource/icon.svg")
class_name StatSheetBuff
extends Resource
## One buff in a stat sheet.

## The id the buff is added under. Adding the same id again replaces that buff.
@export var buff_id: String = ""
## The stat the buff changes.
@export var stat: String = ""
## The amount: added, multiplied by or set to, depending on the mode.
@export var value: float = 0.0
## How the value combines with the stat: add, multiply or override. The highest override wins.
@export var mode: String = "add"
## Words the buff answers to, with commas between them, for removing a group of buffs together.
@export var tags: String = ""
## Who applied the buff, so everything from one source can be removed together.
@export var source: String = ""
## How many seconds the buff lasts. 0 is permanent.
@export_range(0.0, 600.0, 0.1, "or_greater") var duration: float = 0.0

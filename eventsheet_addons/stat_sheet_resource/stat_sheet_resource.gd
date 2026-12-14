# @ace_version(1.0.0)
@icon("res://eventsheet_addons/stat_sheet_resource/icon.svg")
class_name StatSheetResource
extends Resource
## A stat loadout as a data asset: base values plus buff rows, edited as Inspector grids and applied with StatForge's Load Stat Sheet action. Author classes, enemy tiers, and difficulty presets as .tres files.

# @inspector_look table
## The starting value of each stat before any buffs (speed 100, hp 50...).
@export var starting_stats: Array[StatSheetBase] = []
## Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across.
@export_storage var bases: Array = []
# @inspector_look table
## One row per buff: mode, tags, source and duration in seconds; 0 is permanent.
@export var stat_buffs: Array[StatSheetBuff] = []
## Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across.
@export_storage var buffs: Array = []
# @inspector_header Stat Sheet #7bc96f
# @inspector_info Applied by StatForge > Load Stat Sheet: bases set the starting numbers, then the buff rows are added top to bottom.
## A label for your own reference (StatForge does not read it).
@export var sheet_name: String = "loadout"

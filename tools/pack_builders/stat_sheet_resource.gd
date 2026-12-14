# Pack builder - stat_sheet_resource (a data-driven Custom Resource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## StatSheetResource: a whole stat loadout as a .tres asset - base values and buff rows
## edited as Inspector grids, applied in one StatForge "Load Stat Sheet" action. Author a
## class (Knight.tres), an enemy tier (EliteGoblin.tres), or a difficulty preset
## (Nightmare.tres) once and hand it to designers: the grids, headers, and hints below are
## the Inspector Designer controls that keep the asset self-explanatory.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "StatSheetResource"
	sheet.class_description = "A stat loadout as a data asset: base values plus buff rows, edited as Inspector grids and applied with StatForge's Load Stat Sheet action. Author classes, enemy tiers, and difficulty presets as .tres files."
	sheet.variables = {
		"starting_stats": {"type": "Array[StatSheetBase]", "default": [], "exported": true,
			"attributes": {"tooltip": "The starting value of each stat before any buffs (speed 100, hp 50...).", "drawer": "table", "look_line": true}},
		"bases": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across."}},
		"stat_buffs": {"type": "Array[StatSheetBuff]", "default": [], "exported": true,
			"attributes": {"tooltip": "One row per buff: mode, tags, source and duration in seconds; 0 is permanent.", "drawer": "table", "look_line": true}},
		"buffs": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across."}},
		"sheet_name": {"type": "String", "default": "loadout", "exported": true,
			"attributes": {"tooltip": "A label for your own reference (StatForge does not read it).",
				"header": "Stat Sheet", "header_color": "#7bc96f",
				"info": "Applied by StatForge > Load Stat Sheet: bases set the starting numbers, then the buff rows are added top to bottom."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/stat_sheet_resource/stat_sheet_resource") and build_base() and build_buff()


## StatSheetBase: the starting value of one stat. A plain Resource with named fields, no @tool, so it is plain data a project can read anywhere.
static func build_base() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "StatSheetBase"
	sheet.class_description = "The starting value of one stat in a stat sheet."
	sheet.variables = {
		"stat": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The stat this sets, such as speed or hp."}},
		"value": {"type": "float", "default": 0.0, "exported": true,
			"attributes": {"tooltip": "The value of the stat before any buff."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/stat_sheet_resource/stat_sheet_base")


## StatSheetBuff: one buff: a stat, a value, a mode, tags, a source and a duration. A plain Resource with named fields, no @tool, so it is plain data a project can read anywhere.
static func build_buff() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "StatSheetBuff"
	sheet.class_description = "One buff in a stat sheet."
	sheet.variables = {
		"buff_id": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The id the buff is added under. Adding the same id again replaces that buff."}},
		"stat": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The stat the buff changes."}},
		"value": {"type": "float", "default": 0.0, "exported": true,
			"attributes": {"tooltip": "The amount: added, multiplied by or set to, depending on the mode."}},
		"mode": {"type": "String", "default": "add", "exported": true,
			"attributes": {"tooltip": "How the value combines with the stat: add, multiply or override. The highest override wins."}},
		"tags": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "Words the buff answers to, with commas between them, for removing a group of buffs together."}},
		"source": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "Who applied the buff, so everything from one source can be removed together."}},
		"duration": {"type": "float", "default": 0.0, "exported": true,
			"attributes": {"tooltip": "How many seconds the buff lasts. 0 is permanent.", "range": {"min": "0.0", "max": "600.0", "step": "0.1", "or_greater": true}}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/stat_sheet_resource/stat_sheet_buff")

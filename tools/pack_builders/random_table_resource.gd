# Pack builder - random_table_resource (a data-driven Custom Resource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## RandomTableResource: a weighted random table as a .tres asset you edit in the Inspector - the
## data-driven way to author odds. Fill a grid of value / weight rows, save it, and draw from it with
## Advanced Random's Pick From Table (which reads the resource and picks in proportion to weight). It is a
## plain Resource with exported fields, so a designer tunes drop rates by editing numbers in a grid, not
## events, and the same table can be reused anywhere.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "RandomTableResource"
	sheet.class_description = "A weighted random table as a data asset. Fill the outcomes grid (value + weight) in the Inspector, save as a .tres, and draw from it with Advanced Random's Pick From Table."
	sheet.variables = {
		"outcomes": {"type": "Array[RandomTableEntry]", "default": [], "exported": true,
			"attributes": {"tooltip": "One entry per outcome: its value (any string - an item id, a name, a scene path) and weight (higher = commoner).", "drawer": "table", "look_line": true, "table_weight_column": "weight"}},
		"entries": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/random_table_resource/random_table_resource") and build_entry()


## RandomTableEntry: one possible outcome of a random table, a plain Resource with two named fields. No @tool.
static func build_entry() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "RandomTableEntry"
	sheet.class_description = "One possible outcome of a random table."
	sheet.variables = {
		"value": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "What this outcome gives: an item id, a name, a scene path - any string."}},
		"weight": {"type": "float", "default": 1.0, "exported": true,
			"attributes": {"tooltip": "How common it is next to the others. Higher is commoner.", "range": {"min": "0.0", "max": "100.0", "step": "0.1", "or_greater": true}}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/random_table_resource/random_table_entry")

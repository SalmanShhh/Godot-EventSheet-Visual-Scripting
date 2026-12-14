# Pack builder - ability_set_resource (a data-driven Custom Resource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## AbilitySetResource: a Custom Resource that holds a character's whole loadout as a .tres asset you fill in
## the Inspector - the data-driven way to define abilities. Instead of a string of Create Ability actions,
## you edit a grid of id / cooldown / max stacks / temporary / tags in the Inspector, save it as a .tres,
## and drop it on a Simple Abilities behavior (its Ability Set slot) or call Load Ability Set to swap
## loadouts at runtime. It is a plain Resource with exported fields, so it works with Godot's own Inspector
## and file system with no plugin at runtime.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "AbilitySetResource"
	sheet.class_description = "A character's ability loadout as a data asset. Fill the abilities grid in the Inspector, save as a .tres, and drop it on a Simple Abilities behavior's Ability Set slot (or call Load Ability Set) to create the whole set on ready."
	sheet.variables = {
		"loadout": {"type": "Array[AbilitySetAbility]", "default": [], "exported": true,
			"attributes": {"tooltip": "One row per ability: its id, cooldown in seconds, max stacks (charges), temporary duration (0 = permanent), and comma-separated tags.", "drawer": "table", "look_line": true}},
		"abilities": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/ability_set_resource/ability_set_resource") and build_entry()


## AbilitySetAbility: one ability: an id, a cooldown, how many charges, how long it lasts and its tags. A plain Resource with named fields, no @tool, so it is plain data a project can read anywhere.
static func build_entry() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "AbilitySetAbility"
	sheet.class_description = "One ability in an ability set."
	sheet.variables = {
		"id": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The id the ability is granted and used by, such as dash."}},
		"cooldown": {"type": "float", "default": 0.0, "exported": true,
			"attributes": {"tooltip": "Seconds before it can be used again. 0 means no wait.", "range": {"min": "0.0", "max": "60.0", "step": "0.1", "or_greater": true}}},
		"max_stacks": {"type": "int", "default": 1, "exported": true,
			"attributes": {"tooltip": "How many charges it holds. Each use spends one and charges come back on their own.", "range": {"min": "1", "max": "99", "step": "1", "or_greater": true}}},
		"temporary": {"type": "float", "default": 0.0, "exported": true,
			"attributes": {"tooltip": "Seconds before the ability goes away on its own. 0 keeps it for good.", "range": {"min": "0.0", "max": "600.0", "step": "0.1", "or_greater": true}}},
		"tags": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "Words the ability answers to, with commas between them, for acting on a group of abilities together."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/ability_set_resource/ability_set_ability")

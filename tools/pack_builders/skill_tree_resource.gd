# Pack builder - skill_tree_resource (a data-driven Custom Resource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## SkillTreeResource: a whole skill tree - nodes, prerequisites, costs, levels and what each node
## grants - as ONE .tres data asset you fill in the Inspector. This is the data half of the Upgrades
## pack's tree words: instead of a hand-written dictionary of unlocked ids and a loop over a requires
## list, a designer edits one grid and the Upgrades autoload answers Is Unlocked / Can Unlock /
## Unlock / Respec from it. Variants (a mage tree beside a warrior tree, a hard-mode price list) are
## other .tres files. A plain Resource (extends Resource), so it works with Godot's own Inspector and
## file system with no plugin at runtime, and opens as a TABLE SHEET in the editor.
##
## Because Inspector table cells hold scalars (a cell cannot nest an array), everything a skill needs
## lives in ONE row - the same table-drawer shape PriceTableResource and LootTableResource use. The
## two list-shaped columns are comma-separated text: `requires` names the ids that must be unlocked
## first, and `grants` names the stat modifiers unlocking applies.
##
## The `grants` grammar is the StatForge modifier written as words: `<stat> <op><amount>` with an
## optional ` per level`, several separated by `;`. `x` (or `*`) multiplies, `+` and `-` add, `=`
## overrides. So `speed x1.1 per level; jump +5` is a 10%-per-level speed buff and a flat jump bonus.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "SkillTreeResource"
	sheet.addon_version = "1.0.0"
	sheet.class_description = "A skill tree as a data asset: every node's id, name, cost in skill points, the nodes it requires first, how many levels it can take, and the stat modifiers it grants. Load it into the Upgrades autoload with Load Skill Tree - the data-driven alternative to a hand-written unlocked table and a requires loop."
	sheet.addon_category = "Upgrades"
	sheet.addon_tags = PackedStringArray(["skill", "progression", "resource"])
	sheet.variables = {
		"starting_points": {"type": "int", "default": 0, "exported": true,
			"attributes": {"group": "Identity",
				"tooltip": "Skill points a fresh save begins with.",
				"range": {"min": "0", "max": "999", "step": "1"}}},
		"tree_name": {"type": "String", "default": "skills", "exported": true,
			"attributes": {"group": "Identity",
				"tooltip": "A readable name for this tree (\"Warrior\", \"Ship upgrades\"), read back with the Tree Name expression for a screen's title."}},
		"nodes": {"type": "Array[SkillTreeSkill]", "default": [], "exported": true,
			"attributes": {"group": "Skills",
				"tooltip": "One row per skill: id, name, cost, requirements, max level and what it grants.", "drawer": "table", "look_line": true}},
		"skills": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/skill_tree_resource/skill_tree_resource") and build_entry()


## SkillTreeSkill: one skill: an id, a name, a cost, what it requires, how many levels, what it grants and where it sits. A plain Resource with named fields, no @tool, so it is plain data a project can read anywhere.
static func build_entry() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "SkillTreeSkill"
	sheet.class_description = "One skill of a skill tree."
	sheet.variables = {
		"id": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The id every action, condition and expression names the skill by."}},
		"name": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The name the player reads."}},
		"cost": {"type": "int", "default": 0, "exported": true,
			"attributes": {"tooltip": "Skill points one level costs.", "range": {"min": "0", "max": "999", "step": "1", "or_greater": true}}},
		"requires": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "Ids that must be unlocked first, with commas between them."}},
		"max_level": {"type": "int", "default": 1, "exported": true,
			"attributes": {"tooltip": "How many levels it can take. 1 is a one-off perk.", "range": {"min": "1", "max": "99", "step": "1", "or_greater": true}}},
		"grants": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "What unlocking it does, as stat changes: speed x1.1 per level; jump +5. x multiplies, + and - add, = sets."}},
		"column": {"type": "int", "default": -1, "exported": true,
			"attributes": {"tooltip": "Its column on a tree screen. -1 leaves the layout to the screen.", "range": {"min": "-1", "max": "99", "step": "1", "or_greater": true}}},
		"row": {"type": "int", "default": -1, "exported": true,
			"attributes": {"tooltip": "Its row on a tree screen. -1 leaves the layout to the screen.", "range": {"min": "-1", "max": "99", "step": "1", "or_greater": true}}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/skill_tree_resource/skill_tree_skill")

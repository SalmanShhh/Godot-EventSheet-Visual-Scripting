# Pack builder - storylet_resource (a data-driven Custom Resource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## StoryletResource: a whole storybook - many storylets, each holding its own rules, changes and choices -
## as ONE .tres data asset you fill in the Inspector. This is the data-driven half of the Storylet Weaver
## pack: instead of a wall of Define Storylet / Add Requirement / Add Effect actions on a sheet, a writer
## opens a storylet in the grid and sees everything about it, saves the .tres, and the Storylets autoload
## loads it in one step with Load From Resource. A plain Resource (extends Resource), so it works with
## Godot's own Inspector and file system with no plugin at runtime.
##
## A book is a typed list of StoryletEntry; a storylet holds its own rules, changes and choices, and a
## choice holds its own rules and changes, so nothing is joined by an id typed in a second list. The seven
## older lists stay as hidden stored fields: a book saved before this form loads and plays exactly as it
## did, and rows that cannot move into a storylet (a name that matches nothing, a row adding to a storylet
## another book defines) stay in them and are named by the Project Doctor.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "StoryletResource"
	sheet.addon_version = "1.0.0"
	sheet.class_description = "A whole storybook as a data asset: a list of storylets, each holding its own rules, changes and choices. Load it into the Storylets autoload with Load From Resource - the data-driven alternative to a wall of Define Storylet actions."
	sheet.addon_category = "Storylets"
	sheet.addon_tags = PackedStringArray(["narrative", "storylet", "resource"])
	var older: String = "Kept so an old book still loads and plays; the Doctor names any row that could not move."
	sheet.variables = {
		"book_name": {"type": "String", "default": "storylets", "exported": true,
			"attributes": {"group": "Identity", "tooltip": "A readable name for this book (for your own reference; the engine does not use it)."}},
		"book": {"type": "Array[StoryletEntry]", "default": [], "exported": true,
			"attributes": {"group": "Storylets", "tooltip": "The storylets in this book. Open one to see its rules, changes and choices.", "drawer": "table", "look_line": true, "table_weight_column": "weight"}},
		"choice_requirements": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Choice rules saved the older way. " + older}},
		"choices": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Choices saved the older way. " + older}},
		"choice_effects": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Choice changes saved the older way. " + older}},
		"effects": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Storylet changes saved the older way. " + older}},
		"meta": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Storylet meta saved the older way. " + older}},
		"requirements": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Storylet rules saved the older way. " + older}},
		"storylets": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Storylets saved the older way. " + older}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/storylet_resource/storylet_resource") \
		and build_entry() and build_choice() and build_rule() and build_change()


## StoryletEntry: one storylet - its words, when it can appear, what happens when it does, and its choices.
## No @tool: plain data a project can read anywhere.
static func build_entry() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "StoryletEntry"
	sheet.class_description = "One storylet: its words, when it can appear, and its choices."
	sheet.variables = {
		"id": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The name this storylet is known by. Choose, Force and every other action use it."}},
		"title": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "A heading to show above the body. Leave it empty for none."}},
		"body": {"type": "String", "default": "", "exported": true,
			"attributes": {"multiline": true, "tooltip": "The text the player reads when this storylet appears."}},
		"weight": {"type": "float", "default": 1.0, "exported": true,
			"attributes": {"tooltip": "How likely it is next to the others that can appear now. Higher is likelier.", "range": {"min": "0.0", "max": "100.0", "step": "0.1", "or_greater": true}}},
		"cooldown": {"type": "float", "default": 0.0, "exported": true,
			"attributes": {"tooltip": "Seconds after it appears before it can appear again. 0 means no wait."}},
		"max_plays": {"type": "int", "default": -1, "exported": true,
			"attributes": {"tooltip": "How many times it can appear in all. -1 means no limit."}},
		"rules": {"type": "Array[StoryletRule]", "default": [], "exported": true,
			"attributes": {"tooltip": "What must be true for this storylet to be able to appear. All of them must pass. None means it can always appear."}},
		"changes": {"type": "Array[StoryletChange]", "default": [], "exported": true,
			"attributes": {"tooltip": "What changes in the game's numbers and flags when this storylet appears."}},
		"choices": {"type": "Array[StoryletChoice]", "default": [], "exported": true,
			"attributes": {"tooltip": "The answers the player can pick while this storylet is showing."}},
		"meta": {"type": "Dictionary[String, String]", "default": {}, "exported": true,
			"attributes": {"tooltip": "Extra words kept with this storylet, such as a speaker or a portrait name. Read them back with Active Meta or Storylet Meta. The engine never uses them itself."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/storylet_resource/storylet_entry")


## StoryletChoice: one answer the player can pick, with the rules that show it and the changes it makes.
static func build_choice() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "StoryletChoice"
	sheet.class_description = "One answer the player can pick."
	sheet.variables = {
		"id": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The name this choice is picked by in the Choose action."}},
		"text": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The words on the button the player presses."}},
		"rules": {"type": "Array[StoryletRule]", "default": [], "exported": true,
			"attributes": {"tooltip": "What must be true for the player to be offered this choice. None means it is always offered."}},
		"changes": {"type": "Array[StoryletChange]", "default": [], "exported": true,
			"attributes": {"tooltip": "What changes in the game's numbers and flags when the player picks this choice."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/storylet_resource/storylet_choice")


## StoryletRule: one thing that must be true. The StoryletRuleKind enum is a real enum so the Inspector offers a
## dropdown; the numbers it stores are in a fixed order.
static func build_rule() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "StoryletRule"
	sheet.class_description = "One rule that must pass."
	var kinds: EnumRow = EnumRow.new()
	kinds.enum_name = "StoryletRuleKind"
	kinds.members = PackedStringArray(["AT_LEAST", "MORE_THAN", "AT_MOST", "LESS_THAN", "EQUAL_TO", "NOT_EQUAL_TO", "CHANCE", "DRAWN_RECENTLY", "NOT_DRAWN_RECENTLY"])
	kinds.description = "The kinds of rule. The first six compare a number or flag against a value; the last three work on chance and on what was drawn lately."
	kinds.member_notes = {
		"AT_LEAST": "The key is the value or more.",
		"MORE_THAN": "The key is more than the value.",
		"AT_MOST": "The key is the value or less.",
		"LESS_THAN": "The key is less than the value.",
		"EQUAL_TO": "The key equals the value.",
		"NOT_EQUAL_TO": "The key is anything but the value.",
		"CHANCE": "Passes by chance: the value is a percent from 0 to 100.",
		"DRAWN_RECENTLY": "This storylet was drawn within the last N draws, N being the value.",
		"NOT_DRAWN_RECENTLY": "This storylet was not drawn within the last N draws, N being the value."}
	sheet.events.append(kinds)
	sheet.variables = {
		"kind": {"type": "StoryletRuleKind", "default": "StoryletRuleKind.AT_LEAST", "expression": true, "exported": true,
			"attributes": {"tooltip": "What sort of rule this is."}},
		"key": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The number or flag the rule looks at, by name. Chance and the draw rules need none."}},
		"value": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "What the key is compared with, or the percent or count for the chance and draw rules."}},
		"value_is_key": {"type": "bool", "default": false, "exported": true,
			"attributes": {"tooltip": "On when the value is the name of another number or flag to compare with, not a number or words."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/storylet_resource/storylet_rule")


## StoryletChange: one change to a number or flag.
static func build_change() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "StoryletChange"
	sheet.class_description = "One change to a number or flag."
	var kinds: EnumRow = EnumRow.new()
	kinds.enum_name = "StoryletChangeKind"
	kinds.members = PackedStringArray(["SET_TO", "INCREASE_BY", "DECREASE_BY", "TOGGLE", "DELETE"])
	kinds.description = "The kinds of change."
	kinds.member_notes = {
		"SET_TO": "The key becomes the value.",
		"INCREASE_BY": "The value is added to the key.",
		"DECREASE_BY": "The value is taken away from the key.",
		"TOGGLE": "The key flips between 0 and 1.",
		"DELETE": "The key is removed."}
	sheet.events.append(kinds)
	sheet.variables = {
		"kind": {"type": "StoryletChangeKind", "default": "StoryletChangeKind.SET_TO", "expression": true, "exported": true,
			"attributes": {"tooltip": "What sort of change this is."}},
		"key": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The number or flag this changes, by name."}},
		"value": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The number or words to use. Toggle and Delete need none."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/storylet_resource/storylet_change")

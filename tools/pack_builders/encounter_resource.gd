# Pack builder - encounter_resource (a data-driven Custom Resource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## EncounterResource: a spawn/beat timeline - a combat wave, a boss's phases, a tutorial's pacing, the
## ambient traffic of a street - as ONE .tres data asset you fill in the Inspector. This is the
## data-driven half of the Encounter Timeline pack: instead of a nest of timers, a designer edits one
## grid of at_seconds / scene_path / count / group_name / note, saves the .tres, and the Encounter
## Timeline behavior plays it back with Load Encounter + Start Encounter. Difficulty variants are other
## .tres files. A plain Resource (extends Resource), so it works with Godot's own Inspector and file
## system with no plugin at runtime.
##
## Rows may be typed in any order - the timeline sorts them by at_seconds when it loads them.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "EncounterResource"
	sheet.addon_version = "1.0.0"
	sheet.class_description = "A spawn timeline as a data asset: what appears, how many, in which group, and how many seconds into the encounter. Play it back with the Encounter Timeline behavior's Load Encounter and Start Encounter - the data-driven alternative to a nest of timers."
	sheet.addon_category = "Encounter Timeline"
	sheet.addon_tags = PackedStringArray(["spawning", "waves", "resource"])
	sheet.variables = {
		"waves": {"type": "Array[EncounterWave]", "default": [], "exported": true,
			"attributes": {"group": "Beats",
				"tooltip": "One row per beat: seconds in, scene to spawn and how many.", "drawer": "table", "look_line": true}},
		"entries": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Rows saved before this table had typed entries. Kept so an old file still loads and works; the first change made in the Inspector moves them across."}},
		"encounter_name": {"type": "String", "default": "encounter", "exported": true,
			"attributes": {"group": "Identity",
				"tooltip": "Readable name of this encounter, such as Wave 3, shown in the encounter report."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/encounter_resource/encounter_resource") and build_entry()


## EncounterWave: one beat: when it happens, what to spawn, how many, which group and a note. A plain Resource with named fields, no @tool, so it is plain data a project can read anywhere.
static func build_entry() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "EncounterWave"
	sheet.class_description = "One beat of an encounter."
	sheet.variables = {
		"at_seconds": {"type": "float", "default": 0.0, "exported": true,
			"attributes": {"tooltip": "How many seconds into the encounter it happens.", "range": {"min": "0.0", "max": "3600.0", "step": "0.1", "or_greater": true}}},
		"scene_path": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The scene to spawn, as a res:// path."}},
		"count": {"type": "int", "default": 1, "exported": true,
			"attributes": {"tooltip": "How many copies to spawn.", "range": {"min": "0", "max": "999", "step": "1", "or_greater": true}}},
		"group_name": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The group the spawned nodes are put in, so other rows can find them."}},
		"note": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "A reminder for you. The timeline never reads it."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/encounter_resource/encounter_wave")

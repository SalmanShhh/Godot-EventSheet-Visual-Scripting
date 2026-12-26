# Godot EventSheets - Add To and Subtract From of a choice.
#
# A variable that holds one of a list of choices is an int in the code, and it used to get the rows of a number:
# Add To Process Callback, Subtract From Process Callback. Those two are no longer offered or listed. A sheet
# that has one keeps it: the row is found, read, compiled and saved as before, and nothing asks to migrate it.
# Flags and plain numbers keep both rows.
@tool
class_name SumsOfAChoiceTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME: String = "sums_of_a_choice_test"
const PLAN := preload("res://addons/eventsheet/editor/interaction/migration_plan.gd")
const MCP_LIST := preload("res://addons/eventsheet/mcp/mcp_ace_list.gd")
const TARGETING: String = "TargetingBehavior"
const CHOICE_ROWS: Array[String] = ["add:process_callback", "subtract:process_callback"]
const OWN_SCRIPT: String = "extends Node\n\n\nenum Mood { CALM, ANGRY }\n\n@export var mood: Mood = Mood.CALM\n" \
	+ "@export_enum(\"Low\", \"High\") var level: int = 0\n@export var engine_choice: Node.ProcessMode = Node.PROCESS_MODE_INHERIT\n" \
	+ "@export_flags(\"Fire\", \"Ice\") var kinds: int = 0\n@export var count: int = 3\n" \
	+ "@export_range(0, 10) var speed: float = 1.5\n"


static func run() -> bool:
	var ok: bool = _own_script()
	var dock: EventSheetDock = EventSheetDock.new()
	dock._ready()
	dock.setup(EventSheetResource.new())
	ok = _packs(dock) and ok
	ok = _an_old_sheet(dock) and ok
	dock.free()
	return ok


## Which sums of a script of yours are offered, and what each of them still writes.
static func _own_script() -> bool:
	var path: String = SUPPORT.own_path("choices_of_mine.gd")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(OWN_SCRIPT)
	file.close()
	var offered: Dictionary = {}
	var written: Dictionary = {}
	for definition: ACEDefinition in EventSheetACEGenerator.new().generate_from_script(load(path) as Script, true):
		if definition.id.begins_with("add:") or definition.id.begins_with("subtract:"):
			offered[definition.id] = EventSheetPickerGates.hidden_reason(definition, {}).is_empty()
			written[definition.id] = str(definition.metadata.get("codegen_template", ""))
	var listed: Array = (EventSheetProviderPreview.scan(path)["entries"] as Array).map(
		func(entry: Dictionary) -> String: return entry["ace_id"])
	return SUPPORT.pins(NAME, [
		["a named choice", [offered.get("add:mood"), offered.get("subtract:mood")], [false, false]],
		["a list of words", [offered.get("add:level"), offered.get("subtract:level")], [false, false]],
		["a choice of the engine", [offered.get("add:engine_choice"), offered.get("subtract:engine_choice")], [false, false]],
		["flags keep both", [offered.get("add:kinds"), offered.get("subtract:kinds")], [true, true]],
		["a whole number keeps both", [offered.get("add:count"), offered.get("subtract:count")], [true, true]],
		["a number keeps both", [offered.get("add:speed"), offered.get("subtract:speed")], [true, true]],
		["what the rows of a choice write is what it was", [written.get("add:mood"), written.get("subtract:mood")],
			["{target}.mood += {amount}", "{target}.mood -= {amount}"]],
		["the list of what the script would add to the picker", [listed.has("set:mood"), listed.has("add:mood"),
			listed.has("subtract:level"), listed.has("add:count")], [true, false, false, true]],
	])


## Every pack: a property with the hint of a choice has no sum in the picker, and no list of rows names one.
static func _packs(dock: EventSheetDock) -> bool:
	var choices: Dictionary = {}
	for info: Dictionary in ProjectSettings.get_global_class_list():
		if not str(info["path"]).begins_with("res://eventsheet_addons/"):
			continue
		for property: Dictionary in (load(info["path"]) as Script).get_script_property_list():
			if int(property["type"]) == TYPE_INT and int(property["hint"]) == PROPERTY_HINT_ENUM:
				choices["%s %s" % [info["class"], property["name"]]] = true
	var offered: PackedStringArray = PackedStringArray()
	var definitions: Array[ACEDefinition] = dock._ace_registry.get_all_definitions()
	for definition: ACEDefinition in definitions:
		if (definition.id.begins_with("add:") or definition.id.begins_with("subtract:")) \
				and choices.has("%s %s" % [definition.provider_id, definition.id.get_slice(":", 1)]) \
				and EventSheetPickerGates.hidden_reason(definition, {}).is_empty():
			offered.append("%s %s" % [definition.provider_id, definition.id])
	var said: String = "\n".join(EventSheetAsk.vocabulary(definitions.filter(
		func(definition: ACEDefinition) -> bool: return definition.provider_id == TARGETING)))
	var told: Dictionary = MCP_LIST.answer(definitions, {"query": "process_callback", "limit": 100})
	var told_ids: Array = (told["aces"] as Array).map(func(entry: Dictionary) -> String: return str(entry.get("ace_id", entry.get("id", ""))))
	var manual: Array = EventSheets.provider_verbs(TARGETING).map(func(definition: ACEDefinition) -> String: return definition.id)
	return SUPPORT.pins(NAME, [
		["the packs have choices to look at", [choices.size() > 20, choices.has("TargetingBehavior process_callback")], [true, true]],
		["no pack offers a sum of a choice", offered, PackedStringArray()],
		["the words given to an assistant", [said.contains("set:process_callback"), said.contains("add:process_callback"),
			said.contains("subtract:process_callback"), said.contains("add:lock_range")], [true, false, false, true]],
		["what the MCP server lists", [told_ids.has("set:process_callback"), told_ids.has("add:process_callback"),
			told_ids.has("subtract:process_callback")], [true, false, false]],
		["the reference in the Manual", [manual.has("set:process_callback"), manual.has("add:process_callback"),
			manual.has("subtract:process_callback"), manual.has("add:lock_range")], [true, false, false, true]],
	])


## A sheet saved with the two rows, as a sheet file and as a script.
static func _an_old_sheet(dock: EventSheetDock) -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	for id: String in CHOICE_ROWS:
		var definition: ACEDefinition = dock._ace_registry.find_definition(TARGETING, id)
		event.actions.append(dock._ace_apply._create_action_from_definition(definition, {"target": "$TargetingBehavior", "amount": "1"}))
	sheet.events.append(event)
	var path: String = SUPPORT.own_path("old_choice_sheet.tres")
	ResourceSaver.save(sheet, path)
	var opened: EventSheetResource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as EventSheetResource
	var bytes: String = FileAccess.get_file_as_string(path)
	ResourceSaver.save(opened, path)
	var compiled: Dictionary = EventSheetCompiler.echo(opened)
	var output: String = str(compiled.get("output", ""))
	dock.setup(opened)
	var words: Array = CHOICE_ROWS.map(func(id: String) -> String:
		var definition: ACEDefinition = dock._ace_registry.find_definition(TARGETING, id)
		return "%s | %s" % [definition.display_name, definition.format_display({"target": "$TargetingBehavior", "amount": "1"})])
	var head: RefCounted = load("res://addons/eventsheet/editor/interaction/head_migration_facts.gd")
	return SUPPORT.pins(NAME, [
		["the sheet file is saved as it was", FileAccess.get_file_as_string(path), bytes],
		["it compiles to the two lines", [output.contains("\t$TargetingBehavior.process_callback += 1\n"),
			output.contains("\t$TargetingBehavior.process_callback -= 1")], [true, true]],
		["with nothing to say", [compiled.get("errors", []), compiled.get("warnings", [])], [[], []]],
		["the rows keep their words", words, ["Add To Process Callback | Add To Process Callback 1",
			"Subtract From Process Callback | Subtract From Process Callback 1"]],
		["nothing asks to migrate them", [PLAN.plan(opened).size(), head._count_retired(dock._viewport._row_builder, opened.events)], [0, 0]],
		["the script opens and is written back byte for byte", SUPPORT.reemit(output, SUPPORT.own_path("old_choice_sheet.gd")), output],
	])

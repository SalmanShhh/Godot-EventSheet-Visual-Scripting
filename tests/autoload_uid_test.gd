# EventForge - a global stored by id is the same global as one stored by path
#
# Godot's own Project Settings saves an autoload as "*uid://...", not "*res://...". Every reader that
# compares a global's file has to answer the same for both, for a script and for a scene, and a uid the
# project no longer knows must read as no file rather than break anything.
@tool
class_name AutoloadUidTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "autoload_uid_test"
const SCRIPT_FILE := "res://demo/showcase/carousel/showcase_carousel.gd"
const SCENE_FILE := "res://demo/showcase/combo_fighter/combo_fighter.tscn"
const SCENE_SCRIPT := "res://demo/showcase/combo_fighter/combo_fighter.gd"
const SHEET_PANEL := preload("res://addons/eventsheet/editor/dock/new_addon_panel.gd")
const SHEET_MAP := preload("res://addons/eventsheet/editor/dock/sheet_map.gd")
const SCRIPT_GLOBAL := "AuditByIdScript"
const SCENE_GLOBAL := "AuditByIdScene"
const LOST := "*uid://cannotbeknown0"
const SHEET_GLOBAL := "AuditByIdSheet"

static var _ids: Dictionary = {}


static func run() -> bool:
	var by_path: Dictionary = _answers("*" + SCRIPT_FILE, "*" + SCENE_FILE)
	var by_uid: Dictionary = _answers("*" + _uid_of(SCRIPT_FILE), "*" + _uid_of(SCENE_FILE))
	var rows: Array = [["the fixture is really stored by id", _uid_of(SCRIPT_FILE).begins_with("uid://"), true]]
	for label: String in by_path:
		rows.append(["by id reads as by path: " + label, by_uid[label], by_path[label]])
	var passed: bool = SUPPORT.pins(NAME, rows)
	return _lost_and_renamed() and passed


## What every reader of an autoload's value says with the two globals registered as given.
static func _answers(script_value: String, scene_value: String) -> Dictionary:
	ProjectSettings.set_setting("autoload/" + SCRIPT_GLOBAL, script_value)
	ProjectSettings.set_setting("autoload/" + SCENE_GLOBAL, scene_value)
	var listed: Array = []
	for entry: Dictionary in EventSheetProjectScanner.list_autoloads():
		if str(entry.get("autoload", "")).begins_with("AuditById"):
			listed.append(entry.get("path"))
	var held: Dictionary = EventSheetRuntimeHelperDoctor.held_autoloads()
	var guard: GDScript = load("res://addons/eventsheet/editor/dock/autoload_guard.gd")
	var answers: Dictionary = {
		"the name a script is loaded under": EventSheetACEGenerator.autoload_name_for_path(SCRIPT_FILE),
		"the name a scene's script is loaded under": EventSheetACEGenerator.autoload_name_for_path(SCENE_SCRIPT),
		"the script a class name stands for": EventSheetClassDBSource._script_path_for_class(SCRIPT_GLOBAL),
		"the project scanner's globals": listed,
		"the runtime scripts section": [held.get(SCRIPT_GLOBAL), held.get(SCENE_GLOBAL)],
		"the vocabulary cache": EventSheetPackVocabularyCache._autoload_names().get(SCRIPT_FILE, ""),
		"autocomplete": EventSheetExpressionWalk._autoload_script(SCRIPT_GLOBAL),
		"the picker's script card": ACEPickerDialog.global_script_for(SCRIPT_GLOBAL),
		"the picker's scene card": ACEPickerDialog.global_script_for(SCENE_GLOBAL),
		"the sheet map": [SHEET_MAP._autoload_path(SCRIPT_GLOBAL), SHEET_MAP._autoload_path(SCENE_GLOBAL)],
		"a global's settings form": SHEET_PANEL.answers_of("extends Node\n", SCENE_SCRIPT).get("scene"),
		"the same target is not held elsewhere": guard.held_elsewhere(SCRIPT_GLOBAL, script_value),
		"a scanned use of a pack folder": EventSheetPackLibrary.users("res://demo/showcase/carousel/", [] as Array[Dictionary]).size(),
		"the doctor's autoload check": _registration_findings(),
		"mode facts": EventSheetModeFacts.autoload_scripts().has(SCRIPT_FILE),
	}
	ProjectSettings.set_setting("autoload/" + SCRIPT_GLOBAL, null)
	ProjectSettings.set_setting("autoload/" + SCENE_GLOBAL, null)
	return answers


## The Doctor's autoload findings for a sheet registered the way the fixture's script global is: by path
## or by id, the registration points at the sheet's own output, so there is nothing to say.
static func _registration_findings() -> int:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.autoload_mode = true
	sheet.autoload_name = SHEET_GLOBAL
	var sheet_path: String = SUPPORT.own_path("by_id_global.tres")
	ResourceSaver.save(sheet, sheet_path)
	var output: String = EventSheetProjectDoctor.output_path_for(sheet_path)
	var stored: String = output
	if str(ProjectSettings.get_setting("autoload/" + SCRIPT_GLOBAL)).begins_with("*uid://"):
		stored = _register_uid(output)
	ProjectSettings.set_setting("autoload/" + SHEET_GLOBAL, "*" + stored)
	var findings: Array[Dictionary] = []
	EventSheetProjectDoctor.check_autoload_registration(PackedStringArray([sheet_path]), findings)
	ProjectSettings.set_setting("autoload/" + SHEET_GLOBAL, null)
	return findings.size()


## A uid the project no longer knows names no script, and a removed or renamed global is gone at once.
static func _lost_and_renamed() -> bool:
	ProjectSettings.set_setting("autoload/" + SCRIPT_GLOBAL, LOST)
	var lost_listed: bool = EventSheetProjectScanner.list_autoloads().any(
		func(entry: Dictionary) -> bool: return str(entry.get("autoload", "")) == SCRIPT_GLOBAL)
	var lost_script: String = EventSheetExpressionWalk._autoload_script(SCRIPT_GLOBAL)
	ProjectSettings.set_setting("autoload/" + SCRIPT_GLOBAL, "*" + _uid_of(SCRIPT_FILE))
	var added: String = EventSheetACEGenerator.autoload_name_for_path(SCRIPT_FILE)
	ProjectSettings.set_setting("autoload/" + SCRIPT_GLOBAL, null)
	ProjectSettings.set_setting("autoload/" + SCENE_GLOBAL, "*" + _uid_of(SCRIPT_FILE))
	var renamed: String = EventSheetACEGenerator.autoload_name_for_path(SCRIPT_FILE)
	ProjectSettings.set_setting("autoload/" + SCENE_GLOBAL, null)
	return SUPPORT.pins(NAME, [
		["a lost id is not listed", lost_listed, false],
		["a lost id names no script", lost_script, ""],
		["a global just added is found", added, SCRIPT_GLOBAL],
		["a renamed one is found by its new name", renamed, SCENE_GLOBAL],
		["a removed one is gone", EventSheetACEGenerator.autoload_name_for_path(SCRIPT_FILE), ""],
	])


static func _uid_of(path: String) -> String:
	var known: String = ResourceUID.path_to_uid(path)
	return known if known.begins_with("uid://") else _register_uid(path)


## An id for a file that carries none, kept for the run so a second ask answers the same.
static func _register_uid(path: String) -> String:
	if not _ids.has(path):
		_ids[path] = ResourceUID.create_id()
		ResourceUID.add_id(_ids[path], path)
	return ResourceUID.id_to_text(_ids[path])

# Godot EventSheets - the Saving Your Game window (What Gets Saved, Save File, Save Slots), the
# Manual page that holds what its Player settings cards did, and the pack's Open Save Folder pair.
#
# Pins: the format choice carries the file ending with it; the settings are read off and written
# onto the scene the SaveSystem global names (and a bare-script global is said, not edited); a slot
# file names its slot and its saved time; a copy whose ending names another format is converted
# through the pack's own backends; a save reads in plain words; the two new rows are what the pack
# publishes; "For your players" hides an AUTHORED row through the reader's own hide list; every row
# the Manual page's player settings uses name is a row that exists; and opening the window changes
# nothing, while a choice made in it is one undo step.
@tool
class_name SaveStudioTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "save_studio_test"
const GUIDE := "res://docs/GUIDE-USING-THE-SAVE-STUDIO.md"
static var dir: String = SUPPORT.own_path("save_studio_test/")
const GAME_SETTINGS_PACK := "res://eventsheet_addons/game_settings/game_settings_addon.gd"
const BINDINGS_MODULE := "res://addons/eventforge/registration/modules/controls_aces.gd"


static func run() -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var all_passed: bool = _formats_and_slots()
	all_passed = _settings_scene() and all_passed
	all_passed = _copy_and_plain_words() and all_passed
	all_passed = _open_save_folder_pair() and all_passed
	all_passed = _player_settings_page() and all_passed
	all_passed = _window_changes_nothing_by_itself() and all_passed
	all_passed = _not_in_a_file_opens_from_the_keyboard() and all_passed
	all_passed = _descriptions_and_slot_card() and all_passed
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + file)
	DirAccess.remove_absolute(dir)
	return all_passed


static func _formats_and_slots() -> bool:
	var studio: GDScript = EventSheetSaveStudio
	# A fixed noon in the reader's own clock, so a run that crosses midnight cannot move "a minute ago" onto yesterday.
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var now: int = 1718452800 - bias
	return SUPPORT.pins(NAME, [
		["the file name follows the format", studio.pattern_for_format("save_{slot}.cfg", "json"), "save_{slot}.json"],
		["a renamed pattern keeps its stem", studio.pattern_for_format("slot-{slot}.dat", "binary"), "slot-{slot}.sav"],
		["every format names its own dropdown line", studio.format_label("config"), "Godot settings file (.cfg)"],
		["and a plain one by its name", studio.format_label("xml"), "XML (.xml)"],
		["a scene global is where the settings live", studio.settings_scene("*res://save_system.tscn"), "res://save_system.tscn"],
		["a bare-script global is not", studio.settings_scene("*res://eventsheet_addons/save_system/save_system_addon.gd"), ""],
		["a slot file names its slot", studio.slot_number("save_12.json", "save_{slot}.cfg"), "12"],
		["under a renamed pattern too", studio.slot_number("slot-3.dat", "slot-{slot}.dat"), "3"],
		["a slot saved a minute ago reads as today", studio.slot_when(now - 60, now).begins_with("Today at "), true],
		["a slot saved yesterday says so", studio.slot_when(now - 86400, now).begins_with("Yesterday at "), true],
		["a slot saved a minute before midnight is yesterday (the edge the old clock-based reading fell over at)", studio.slot_when(1718409600 - bias - 60, 1718409600 - bias + 30).begins_with("Yesterday at "), true],
		["an older one reads its date", studio.slot_when(now - 86400 * 7, now).begins_with("2024-06-08 "), true],
		["a copy's ending names its format", studio.format_for_extension("C:/backups/slot.json"), "json"],
		["the binary ending is binary", studio.format_for_extension("user://save_0.sav"), "binary"],
	])


static func _settings_scene() -> bool:
	var scene_path: String = dir + "save_system.tscn"
	var before: Variant = ProjectSettings.get_setting("autoload/SaveSystem", null)
	var problem: String = EventSheetSaveStudio.make_settings_scene(scene_path)
	var global_after: String = str(ProjectSettings.get_setting("autoload/SaveSystem", ""))
	ProjectSettings.set_setting("autoload/SaveSystem", before)
	var defaults: Dictionary = EventSheetSaveStudio.read_settings(scene_path)
	var wrote: Error = EventSheetSaveStudio.write_setting(scene_path, "format", "json")
	var written: Dictionary = EventSheetSaveStudio.read_settings(scene_path)
	return SUPPORT.pins(NAME, [
		["keeping the settings in a scene works", problem, ""],
		["and points the SaveSystem global at it", global_after, "*" + scene_path],
		["a fresh scene reads the pack's defaults", [defaults["format"], defaults["file_pattern"], defaults["save_directory"]],
			["config", "save_{slot}.cfg", "user://"]],
		["a setting is written onto the scene", wrote, OK],
		["and reads back from it", written["format"], "json"],
		["leaving the others as they were", written["file_pattern"], "save_{slot}.cfg"],
		["a spin box's 600.0 is the scene's 600, so leaving it writes nothing, while 601 and a missing value are changes",
			[EventSheetSaveStudio.differs(600.0, 600), EventSheetSaveStudio.differs(601.0, 600), EventSheetSaveStudio.differs(600.0, "")],
			[false, true, true]],
		["text compares as text", [EventSheetSaveStudio.differs("json", "json"), EventSheetSaveStudio.differs("json", "config")], [false, true]],
	])


static func _copy_and_plain_words() -> bool:
	var writer: Node = (load(EventSheetSaveStudio.SAVE_SYSTEM_SCRIPT) as GDScript).new()
	writer.set("save_directory", dir)
	writer.call("save_value", "coins", 42)
	writer.call("save_value", "position", Vector2(120, 64))
	writer.free()
	var settings: Dictionary = {"save_directory": dir, "section": "save", "format": "config"}
	var problem: String = EventSheetSaveStudio.copy_slot(dir + "save_0.cfg", dir + "copy.json", settings)
	var reader: Node = (load(EventSheetSaveStudio.SAVE_SYSTEM_SCRIPT) as GDScript).new()
	var copied: Dictionary = reader.call("read_file", dir + "copy.json", "json")
	var detected: String = reader.call("save_file_format", dir + "copy.json")
	reader.free()
	var snapshot: Dictionary = {".": {"health": 3}, "Timer": {"left": 1.5}, "pos": Vector2(120, 64), "flag": true, "bag": [1, 2]}
	return SUPPORT.pins(NAME, [
		["a copy ending in .json is converted", problem, ""],
		["into a real JSON save", detected, "json"],
		["holding the same values", copied, {"coins": 42, "position": Vector2(120, 64)}],
		["a save reads in plain words", EventSheetSaveStudio.plain_rows(snapshot), [
			PackedStringArray(["health", "3"]), PackedStringArray(["Timer/left", "1.5"]),
			PackedStringArray(["pos", "Vector2(120, 64)"]), PackedStringArray(["flag", "yes"]), PackedStringArray(["bag", "a list of 2"])]],
		["a Save choice's snapshot reads as the variable names, in the form the sheet shows them", EventSheetSaveStudio.plain_rows({"__persist": {"/root/Game": {".": {"coins": 2, "player_spot": Vector2(342, 188)}}}}), [
			PackedStringArray(["coins", "2"]), PackedStringArray(["player_spot", "Vector2(342, 188)"])]],
		["with the node's name in front when more than one node is saved", EventSheetSaveStudio.plain_rows({"__persist": {"/root/A": {".": {"x": 1}}, "/root/B": {".": {"x": 2}}}}), [
			PackedStringArray(["A/x", "1"]), PackedStringArray(["B/x", "2"])]],
		["a binary file shows its head in hex", EventSheetSaveStudio.file_text(PackedByteArray([71, 0, 1])),
			"Binary file, 3 bytes (not text). First bytes:\n470001"],
	])


static func _open_save_folder_pair() -> bool:
	var found: Dictionary = {}
	for definition: ACEDefinition in EventSheetPackReadingCheck.definitions_for_script(EventSheetSaveStudio.SAVE_SYSTEM_SCRIPT):
		var template: String = str(definition.metadata.get("codegen_template", ""))
		if template.contains("save_folder"):
			found[str(definition.id)] = [str(definition.provider_id), str(definition.display_name), template]
	var pack: Node = (load(EventSheetSaveStudio.SAVE_SYSTEM_SCRIPT) as GDScript).new()
	var desktop: bool = pack.call("can_open_save_folder")
	pack.free()
	# The reader's hide list, on a catalog of the test's own: an AUTHORED row is hidden by it too.
	EventSheetVocabularyCatalog.reset_for_tests(dir + "vocabulary.tres")
	var key: String = EventSheetVocabularyCatalog.key_for(EventSheetSaveStudio.OPEN_FOLDER_PROVIDER, EventSheetSaveStudio.OPEN_FOLDER_ACE)
	EventSheetVocabularyCatalog.set_override(EventSheetSaveStudio.OPEN_FOLDER_PROVIDER, EventSheetSaveStudio.OPEN_FOLDER_ACE, {"hidden": true})
	var hidden: bool = EventSheetVocabularyCatalog.hidden_keys().has(key)
	EventSheetVocabularyCatalog.set_override(EventSheetSaveStudio.OPEN_FOLDER_PROVIDER, EventSheetSaveStudio.OPEN_FOLDER_ACE, {"hidden": null})
	var shown_again: bool = not EventSheetVocabularyCatalog.hidden_keys().has(key)
	EventSheetVocabularyCatalog.reset_for_tests()
	return SUPPORT.pins(NAME, [
		["the pack publishes Open Save Folder where the studio hides it", found.get(EventSheetSaveStudio.OPEN_FOLDER_ACE, []),
			[EventSheetSaveStudio.OPEN_FOLDER_PROVIDER, "Open Save Folder", "SaveSystem.open_save_folder()"]],
		["and its condition", found.get("method:can_open_save_folder", []),
			[EventSheetSaveStudio.OPEN_FOLDER_PROVIDER, "Can Open Save Folder", "SaveSystem.can_open_save_folder()"]],
		["a desktop has a save folder to show", desktop, not (OS.has_feature("web") or OS.has_feature("mobile"))],
		["switching players off hides the authored row", hidden, true],
		["and switching them on shows it again", shown_again, true],
	])


## Every row the Manual page's player settings uses call is a row that ships, and the page names the
## files those rows really write - the page cannot drift from the vocabulary it teaches.
static func _player_settings_page() -> bool:
	var page: String = FileAccess.get_file_as_string(GUIDE).replace("\r\n", "\n")
	var game_settings: String = FileAccess.get_file_as_string(GAME_SETTINGS_PACK)
	var call: RegEx = RegEx.create_from_string("(?<![\\w/.])Settings\\.(\\w+)\\(")
	var missing: Array = []
	var called: Array = []
	for found: RegExMatch in call.search_all(page):
		called.append(found.get_string(1))
		if not game_settings.contains("func %s(" % found.get_string(1)):
			missing.append(found.get_string(1))
	var bindings: String = FileAccess.get_file_as_string(BINDINGS_MODULE)
	return SUPPORT.pins(NAME, [
		["every Settings call the page shows ships", missing, []],
		["and it shows the settings rows", ["declare_setting", "load_all_settings", "set_setting", "save_all_settings", "apply_quality", "keep_a_way_back"].filter(
			func(method: String) -> bool: return not called.has(method)), []],
		["the three files are named", ["user://save_0.cfg", "user://settings.cfg", "user://bindings.cfg"].filter(
			func(path: String) -> bool: return not page.contains("`%s`" % path)), []],
		["settings.cfg is the Game Settings pack's file", game_settings.contains("SETTINGS_FILE: String = \"user://settings.cfg\""), true],
		["bindings.cfg is the bindings rows' file", bindings.contains("const BINDINGS_FILE := \"\\\"user://bindings.cfg\\\"\""), true],
		["the documentation button names a page the Manual holds", EventSheetDocLibrary.has_page(str(
			EventSheetDocExplain.resolve(EventSheetSaveStudio.MANUAL_PAGE).get("page_id", ""))), true],
		["the section the documentation button opens is on the page", page.contains("\n## 6. Where each step is kept\n"), true],
	])


static func _descriptions_and_slot_card() -> bool:
	var source: String = "extends Node\n\n## Coins picked up in this run.\nvar coins: int = 0\nvar plain: int = 1\n## Where the player stands.\nvar spot: Vector2 = Vector2.ZERO\n"
	var sheet: EventSheetResource = SUPPORT.reopen(source, true, "res://tests/fixtures/save_studio_doc_lines.gd")
	var described: Dictionary = {}
	for variable: Dictionary in EventSheetSaveStudio.savable_variables(sheet):
		described[variable["name"]] = variable["description"]
	var rows: Array = EventSheetSaveStudio.plain_rows({"__persist": {"/root/Game": {".": {"coins": 2}}}, "__card": {"playtime": 3.87, "chapter": "Two"}})
	var split: Dictionary = EventSheetSaveStudio.split_slot_card(rows)
	return SUPPORT.pins(NAME, [
		["a ## line above a variable is its description in the What gets saved list", described.get("coins", "missing"), "Coins picked up in this run."],
		["and so is the one above the next", described.get("spot", "missing"), "Where the player stands."],
		["a variable with no line above has none", described.get("plain", "missing"), ""],
		["the game's own values stay in the main table", split["game"], [PackedStringArray(["coins", "2"])]],
		["the slot card's fields are set apart, named without the key", split["card"], [
			PackedStringArray(["playtime", "3.87"]), PackedStringArray(["chapter", "Two"])]],
	])


## The window over a sheet: what it lists, that opening it changes nothing, that a choice is one undo
## step, and that a variable saved the older way offers Update to Auto only then.
static func _window_changes_nothing_by_itself() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.custom_class_name = "ZzSavingPlayer"
	sheet.variables = {"coins": {"type": "int", "default": 0, "attributes": {"tooltip": "Coins picked up"}}}
	dock.setup(sheet)
	var studio: EventSheetSaveStudio = EventSheetSaveStudio.new()
	studio.init(dock)
	studio._build_window()
	var before: String = str(EventSheetCompiler.echo(dock._current_sheet).get("output", ""))
	studio._load_settings()
	studio._refresh_what()
	studio._refresh_slots()
	studio._refresh_what()
	var opened: String = str(EventSheetCompiler.echo(dock._current_sheet).get("output", ""))
	var row: TreeItem = studio._variables.get_root().get_first_child()
	var listed: Array = [row.get_text(0), row.get_text(1), row.get_text(2), studio._update.visible, studio._nothing.visible]
	studio._choose_save("coins", "auto")
	var chosen: String = studio._variables.get_root().get_first_child().get_text(2)
	dock._on_undo_requested()
	studio._refresh_what()
	var undone: String = studio._variables.get_root().get_first_child().get_text(2)
	dock.setup(EventSheetResource.new())
	studio._refresh_what()
	var empty: Array = [studio._variables.visible, studio._nothing.visible, studio._nothing.text.begins_with("Nothing is saved: ")]
	var tabs: Array = [studio._tabs.get_tab_count(), studio._tabs.get_tab_title(0), studio._tabs.get_tab_title(1), studio._tabs.get_tab_title(2)]
	studio._window.free()
	dock.free()
	return SUPPORT.pins(NAME, [
		["three tabs", tabs, [3, "What Gets Saved", "Save File", "Save Slots"]],
		["opening changes nothing", opened == before, true],
		["one row per variable, with its choice", listed, ["coins", "Coins picked up", "Never", false, false]],
		["a choice shows in the row", chosen, "Auto"],
		["and one undo takes it back", undone, "Never"],
		["a sheet that saves nothing says so", empty, [false, true, true]],
	])


## The group of what is not in a file is a row the keyboard can stand on: Enter opens it and closes it,
## and it offers nothing to copy or delete.
static func _not_in_a_file_opens_from_the_keyboard() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.setup(EventSheetResource.new())
	var studio: EventSheetSaveStudio = EventSheetSaveStudio.new()
	studio.init(dock)
	studio._build_window()
	studio._packs = PackedStringArray([EventSheetSaveStudio.SAVE_SYSTEM_SCRIPT])
	studio._settings = {"save_directory": dir + "no_such_folder"}
	studio._refresh_slots()
	var group: TreeItem = studio._slots.get_root().get_first_child()
	var at_first: Array = [group.get_text(0), group.is_selectable(0), group.collapsed]
	group.select(0)
	var shown: Array = [studio._heading.text, studio._copy.disabled, studio._delete.disabled, studio._as_text.disabled]
	studio._slots.item_activated.emit()
	var opened: bool = group.collapsed
	studio._refresh_slots()
	group = studio._slots.get_root().get_first_child()
	var again: Array = [studio._slots.get_selected() == group, group.collapsed]
	studio._slots.item_activated.emit()
	var closed: bool = group.collapsed
	var slots: String = dir + "with_a_slot"
	DirAccess.make_dir_recursive_absolute(slots)
	var file: ConfigFile = ConfigFile.new()
	file.set_value("save", "coins", 3)
	file.save(slots.path_join("save_0.cfg"))
	studio._settings = {"save_directory": slots, "file_pattern": "save_{slot}.cfg"}
	studio._refresh_slots()
	var stayed: String = studio._slots.get_selected().get_text(0)
	studio._slots.deselect_all()
	studio._refresh_slots()
	var slot_first: String = studio._slots.get_selected().get_text(0)
	DirAccess.remove_absolute(slots.path_join("save_0.cfg"))
	DirAccess.remove_absolute(slots)
	studio._window.free()
	dock.free()
	return SUPPORT.pins(NAME, [
		["with no slots the group is a folded row that can be selected", at_first, ["Not in a file", true, true]],
		["selecting it offers nothing to copy or delete", shown, ["Not in a file", true, true, true]],
		["Enter opens it", opened, false],
		["it stays selected and open when the list is made again", again, [true, false]],
		["and Enter closes it", closed, true],
		["a slot that appears does not move the choice off the group", stayed, "Not in a file"],
		["with nothing chosen the first slot is, before the group", slot_first, "Slot 0"],
	])

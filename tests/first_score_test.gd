@tool
class_name FirstScoreTest
extends RefCounted

# Godot EventSheets - the first global a person makes can be used at once.
#
# A score that lives on an autoload no sheet reads yet is offered to the search and the windows, the
# beginner bar's "+ Variable" adds to this sheet, asking Godot about half-typed text says nothing into
# Output, and what another editor wrote into project.godot is kept.

const SUPPORT := preload("res://tests/support.gd")
const PHRASES := preload("res://tests/search_phrases_test.gd")
const GlobalsWindow := preload("res://addons/eventsheet/editor/dock/global_variable_window.gd")
const Guard := preload("res://addons/eventsheet/editor/dock/autoload_guard.gd")
const NAME := "first_score_test"
const GLOBAL := "FirstScoreProbe"

const SOURCE := "extends CharacterBody2D\n\n\nfunc _ready() -> void:\n\tpass\n"


## Hears everything Godot reports while it is added.
class Ear extends Logger:
	var heard: PackedStringArray = PackedStringArray()

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_notify: bool, _type: int, _traces: Array) -> void:
		heard.append(rationale if code.is_empty() else code)


static func run() -> bool:
	var globals_path: String = SUPPORT.own_path("first_score/globals.gd")
	var file: FileAccess = FileAccess.open(globals_path, FileAccess.WRITE)
	file.store_string("extends Node\n\nconst LIMIT := 3\nvar vigor: int = 0\nvar title := \"none\"\nvar _private: int = 0\n\n\nfunc _ready() -> void:\n\tvar inner: int = 1\n")
	file.close()
	ProjectSettings.set_setting("autoload/%s" % GLOBAL, "*" + globals_path)
	var ok: bool = _every_global_is_offered(globals_path)
	ok = _the_search_finds_it() and ok
	ProjectSettings.set_setting("autoload/%s" % GLOBAL, null)
	ok = _half_typed_text_says_nothing() and ok
	ok = _another_editors_global_is_kept() and ok
	ok = _an_empty_variable_field_offers_to_make_one() and ok
	return _the_beginner_button_adds_to_this_sheet() and ok


static func _every_global_is_offered(globals_path: String) -> bool:
	var sheet := EventSheetResource.new()
	var rows: Array = []
	for entry: Dictionary in GlobalsWindow.offered_globals(sheet):
		if str(entry["owner"]) == GLOBAL:
			rows.append("%s %s" % [entry["insert_text"], entry["type_name"]])
	sheet.external_source_path = globals_path
	var own: Array = GlobalsWindow.offered_globals(sheet).filter(func(entry: Dictionary) -> bool: return str(entry["owner"]) == GLOBAL)
	return SUPPORT.pins(NAME, [
		["a global no row uses yet is offered, a constant and a private one are not", rows,
			["%s.vigor int" % GLOBAL, "%s.title String" % GLOBAL]],
		["a global sheet is not offered its own variables twice", own, []],
	])


static func _the_search_finds_it() -> bool:
	EventSheetPackLibrary.warm_search()
	EventSheetPackLibrary.finish_warm()
	var path: String = SUPPORT.own_path("first_score/player.gd")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(SOURCE)
	file.close()
	var root: Node = PHRASES._level(load(path) as Script)
	var sheet: EventSheetResource = SUPPORT.reopen(SOURCE, true, path)
	sheet.external_source_path = path
	var made: Dictionary = PHRASES._picker(sheet, root)
	var picker: ACEPickerDialog = made["picker"]
	picker.set_variable_catalog_provider(func() -> Array[Dictionary]: return GlobalsWindow.offered_entries(sheet))
	picker.open("append_action", false, null)
	var adding: String = PHRASES._highlighted(picker, "add 1 to vigor")
	(made["host"] as Node).free()
	root.free()
	return SUPPORT.pins(NAME, [
		["\"add 1 to vigor\" leads with Add to on the global", adding, "Core::AddVar var_name=%s.vigor" % GLOBAL],
	])


static func _half_typed_text_says_nothing() -> bool:
	var sheet := EventSheetResource.new()
	sheet.host_class = "Node"
	var ear := Ear.new()
	OS.add_logger(ear)
	var half: Array = []
	for typed: String in ["\"Score: \" +", "str(", "Glob", "1 +", "position."]:
		half.append(bool(EventSheetGDScriptLint.lint_expression(typed, sheet).get("ok", true)))
	var whole: bool = bool(EventSheetGDScriptLint.lint_expression("1 + 2", sheet).get("ok", false))
	OS.remove_logger(ear)
	return SUPPORT.pins(NAME, [
		["half-typed text is still refused", half, [false, false, false, false, false]],
		["finished text still passes", whole, true],
		["and nothing is printed", ear.heard, PackedStringArray()],
		["the engine's printing is put back", Engine.print_error_messages, true],
	])


static func _another_editors_global_is_kept() -> bool:
	var project: String = SUPPORT.own_path("first_score/project.cfg")
	var on_disk := ConfigFile.new()
	on_disk.set_value("autoload", "FirstScoreTheirs", "*res://theirs.gd")
	on_disk.save(project)
	Guard.adopt_from_disk(project)
	var kept: String = str(ProjectSettings.get_setting("autoload/FirstScoreTheirs", ""))
	var taken: String = Guard.held_elsewhere("FirstScoreTheirs", "res://globals.gd")
	ProjectSettings.set_setting("autoload/FirstScoreTheirs", null)
	return SUPPORT.pins(NAME, [
		["a global only the file holds is read in", kept, "*res://theirs.gd"],
		["and its name is taken", taken, "res://theirs.gd"],
	])


static func _the_beginner_button_adds_to_this_sheet() -> bool:
	var tooltip: String = EventSheetBeginnerToolbar.tooltip_for("add_variable")
	return SUPPORT.pins(NAME, [
		["the button names the key of the window it opens",
			tooltip.ends_with("(%s)" % EventSheetShortcuts.binding_for("add_variable_chord")), true],
	])


static func _an_empty_variable_field_offers_to_make_one() -> bool:
	var form := ACEParamsDialog.new()
	var asked: Array = []
	form.set_variable_adder(func(name: String, type_name: String) -> void: asked.append([name, type_name]))
	form._definition = ACEDefinition.new()
	form._definition.id = "AddVar"
	var row: Control = form._create_variable_reference_field("var_name", "")
	var button: Button = row.find_child("NewVariableButton", true, false) as Button
	var found: bool = button != null
	if found:
		button.pressed.emit()
	var written: String = str(form._extract_value(form._fields["var_name"]))
	row.free()
	return SUPPORT.pins(NAME, [
		["with no variable to offer there is a button to make one", found, true],
		["it opens the variable window on a number", asked, [["", "int"]]],
		["and no sentence is written into the code", written, ""],
	])

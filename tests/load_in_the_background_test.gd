# Godot EventSheets - a file loaded in the background before it is used: a scene, and just as well a Juice list.
#
# The row is one line of plain Godot. What is asked here is that it says so for every kind of file, that Godot keeps what
# it loaded with nobody holding it, with the kinds of the cards in the list, and that asking twice does no harm. How long
# a first play takes with and without it needs a running game and is measured by hand.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "load_in_the_background_test"
const KINDS := "res://eventsheet_addons/juice/card_kinds/"


static func run() -> bool:
	var passed: bool = _the_rows()
	passed = _godot_keeps_the_list() and passed
	passed = _any_file_can_be_picked() and passed
	passed = _any_missing_file_is_said() and passed
	return passed


static func _the_rows() -> bool:
	var source: String = "extends Node\n\n\nfunc _ready() -> void:\n\tResourceLoader.load_threaded_request(\"res://moments/big_hit.tres\")\n"
	var id: String = "no row"
	for event: Variant in SUPPORT.reopen(source).events:
		if event is EventRow:
			id = str((event as EventRow).actions[0].get("ace_id"))
	var asks: ACEDescriptor = _row("LoadLayoutInBackground")
	var answers: ACEDescriptor = _row("LayoutFinishedLoading")
	return SUPPORT.pins(P, [
		["the action names no kind of file", asks.display_name, "Load File In The Background"],
		["nor does its sentence", asks.display_text, "Load {path} in the background"],
		["it writes the line it always wrote", asks.codegen_template, "ResourceLoader.load_threaded_request({path})"],
		["the question names no kind either", answers.display_name, "File Has Finished Loading"],
		["and writes the line it always wrote", answers.codegen_template, "ResourceLoader.load_threaded_get_status({path}) == ResourceLoader.THREAD_LOAD_LOADED"],
		["a Juice list written by hand opens as the row", id, "LoadLayoutInBackground"],
		["and is written back as it was", SUPPORT.reemit(source, SUPPORT.own_path("load_in_the_background_reemit.gd")), source],
	])


static func _row(id: String) -> ACEDescriptor:
	for descriptor: ACEDescriptor in EventForgeBuiltinACEs.get_descriptors():
		if descriptor.ace_id == id:
			return descriptor
	return null


static func _godot_keeps_the_list() -> bool:
	var path: String = SUPPORT.own_path("load_in_the_background.tres")
	var list: Resource = (load("res://eventsheet_addons/moment_resource/juice_list.gd") as GDScript).new()
	var cards: Array[JuiceCard] = [(load(KINDS + "juice_shake_card.gd") as GDScript).new(), (load(KINDS + "juice_sound_card.gd") as GDScript).new()]
	list.set("cards", cards)
	ResourceSaver.save(list, path)
	list = null
	cards.clear()
	var rows: Array = [["nothing holds the list yet", ResourceLoader.has_cached(path), false]]
	rows.append(["the row starts it", ResourceLoader.load_threaded_request(path), OK])
	rows.append(["asked again it says the same", ResourceLoader.load_threaded_request(path), OK])
	rows.append(["it finishes", _status_when_done(path), ResourceLoader.THREAD_LOAD_LOADED])
	rows.append(["Godot keeps it with nobody holding it", ResourceLoader.has_cached(path), true])
	var played: Resource = load(path)
	rows.append(["an ordinary load is given that one", ResourceLoader.get_cached_ref(path) == played, true])
	rows.append(["with its cards", (played.get("cards") as Array).size(), 2])
	rows.append(["and it is still finished after that", ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_LOADED])
	played = null
	ResourceLoader.load_threaded_get(path)
	ResourceLoader.load_threaded_get(path)
	return SUPPORT.pins(P, rows)


static func _status_when_done(path: String) -> int:
	for wait: int in 500:
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			break
		OS.delay_msec(10)
	return ResourceLoader.load_threaded_get_status(path)


## The folder button beside the box, which was only there for a scene. These rows take a path, so a picked file is its
## quoted path whatever the box held: load() there does not compile. A row that takes a loaded scene keeps load().
static func _any_file_can_be_picked() -> bool:
	var picked: Array = []
	for id: String in ["LoadLayoutInBackground", "LayoutFinishedLoading", "LoadingProgress", "GoToLoadedLayout", "ChangeScene",
			"SpawnScene", "SaveNodeAsScene"]:
		for before: String in ["", "level_path", "load(\"res://main.tscn\")", "preload(\"res://main.tscn\")", "\"res://main.tscn\""]:
			picked.append(["%s, a file picked over '%s'" % [id, before], _picked_over(id, "path", before), "\"res://moments/big_hit.tres\""])
	picked.append(["Add Scene To Panel, over an empty box", _picked_over("AddSceneToPanel", "scene", ""), "\"res://moments/big_hit.tres\""])
	picked.append(["a new copy's scene, over an empty box", _picked_over("SpawnNewCopy", "scene", ""), "load(\"res://moments/big_hit.tres\")"])
	picked.append(["and over a preload", _picked_over("SpawnNewCopy", "scene", "preload(\"res://main.tscn\")"), "preload(\"res://moments/big_hit.tres\")"])
	return SUPPORT.pins(P, picked) and SUPPORT.pins(P, [
		["the row, the question and the progress take any file", ACEParamsDialog.ANY_FILE_ACES,
			PackedStringArray(["LoadLayoutInBackground", "LayoutFinishedLoading", "LoadingProgress"])],
		["a picked file is written as the box says it", ACEParamsDialog.scene_written_as("\"res://main.tscn\"", "res://moments/big_hit.tres"),
			"\"res://moments/big_hit.tres\""],
	])


## A path that is not there is said beside the box, whatever kind of file the row takes. A row that changes scene has
## something to say about scenes only.
static func _any_missing_file_is_said() -> bool:
	var there: String = "\"res://project.godot\""
	var rows: Array = []
	for id: String in ["LoadLayoutInBackground", "LayoutFinishedLoading", "LoadingProgress"]:
		for gone: String in ["res://moments/no_such_hit.tres", "res://no_such_level.tscn", "res://no_such_sound.ogg", "res://no_such_file"]:
			rows.append(["%s, %s" % [id, gone], _said_beside(id, "\"%s\"" % gone), "There is no file %s yet." % gone])
		for fine: String in ["\"res://main_menu/\" + level + \".tres\"", "level_path", "\"uid://b1234\"", there, "\"%s\"" % (KINDS + "juice_shake_card.gd")]:
			rows.append(["%s, %s" % [id, fine], _said_beside(id, fine), ""])
	rows.append(["Change Scene, a scene that is not there", _said_beside("ChangeScene", "\"res://no_such_level.tscn\""), "There is no file res://no_such_level.tscn yet."])
	rows.append(["Change Scene, a file that is no scene", _said_beside("ChangeScene", "\"res://no_such_hit.tres\""), ""])
	return SUPPORT.pins(P, rows)


## What the window says beside the file box of a row when this is in it.
static func _said_beside(id: String, value: String) -> String:
	var host := Node.new()
	var dialog := _opened(host, id)
	var sheet := EventSheetResource.new()
	sheet.variables = {"level": {"type": "String", "default": ""}, "level_path": {"type": "String", "default": ""}}
	dialog.set_lint_context_provider(func() -> EventSheetResource: return sheet)
	var box: CodeEdit = dialog._fields["path"]
	box.text = value
	dialog._validate_plain_expression(box)
	var said: String = str((dialog._field_notes.get("path", {}) as Dictionary).get("body", ""))
	host.free()
	return said


static func _opened(host: Node, id: String) -> ACEParamsDialog:
	var registry := EventSheetACERegistry.new()
	registry.refresh_from_sources([], true)
	var dialog := ACEParamsDialog.new()
	dialog.init_dialog(host, registry)
	dialog._definition = registry.find_definition("Core", id)
	dialog._build_form(dialog._definition, {})
	return dialog


## What the row's box says after a file was picked while it said `before`.
static func _picked_over(id: String, key: String, before: String) -> String:
	var host := Node.new()
	var dialog := _opened(host, id)
	var box: CodeEdit = dialog._fields[key]
	box.text = before
	dialog._write_picked_file(key, "res://moments/big_hit.tres")
	var said: String = box.text
	host.free()
	return said

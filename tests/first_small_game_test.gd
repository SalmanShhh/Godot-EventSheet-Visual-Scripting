@tool
class_name FirstSmallGameTest
extends RefCounted

# Godot EventSheets - the first collision, the first score on screen and the second level.
#
# What a trigger hands over is not asked for; "player touches coin" on the player's sheet scores for the
# player alone, and on the coin's sheet asks for the player's group; the words for a second level lead to
# Change Scene, whose window says when the file is not there; and text joined to a number is said as that.

const SUPPORT := preload("res://tests/support.gd")
const PHRASES := preload("res://tests/search_phrases_test.gd")
const RowSearch := preload("res://addons/eventsheet/editor/row_search.gd")
const TriggerValues := preload("res://addons/eventsheet/editor/trigger_values.gd")
const NAME := "first_small_game_test"
const PLAYER := "extends CharacterBody2D\n\nvar score: int = 0\n"
const COIN := "extends Area2D\n\nvar score: int = 0\n"

## Typed in either add window: each asks to be taken to another scene.
const ANOTHER_SCENE: PackedStringArray = ["next level", "go to next level", "load level2", "go to level 2",
	"previous level", "next scene", "go to the next stage"]


static func run() -> bool:
	EventSheetPackLibrary.warm_search()
	EventSheetPackLibrary.finish_warm()
	var player_path: String = SUPPORT.own_path("first_small_game/player.gd")
	FileAccess.open(player_path, FileAccess.WRITE).store_string(PLAYER)
	var root: Node = PHRASES._level(load(player_path) as Script)
	var made: Dictionary = PHRASES._picker(_sheet(player_path), root)
	var picker: ACEPickerDialog = made["picker"]
	var ok: bool = _what_is_handed_over_has_no_box(picker._registry)
	ok = _a_trigger_with_nothing_to_ask_opens_no_window(picker._registry, root, player_path) and ok
	ok = _the_player_alone_touches_the_coin(picker, root, player_path) and ok
	ok = _the_coin_asks_for_the_player_group() and ok
	ok = _another_scene_is_change_scene(picker) and ok
	ok = _a_missing_scene_is_said(picker._registry) and ok
	ok = _text_and_a_number_is_said_as_that(picker._registry, player_path) and ok
	(made["host"] as Node).free()
	root.free()
	return ok


static func _sheet(path: String) -> EventSheetResource:
	var sheet: EventSheetResource = SUPPORT.reopen(FileAccess.get_file_as_string(path), true, path)
	sheet.external_source_path = path
	return sheet


static func _window(registry: EventSheetACERegistry, sheet: EventSheetResource) -> ACEParamsDialog:
	var dialog := ACEParamsDialog.new()
	dialog.init_dialog(Node.new(), registry)
	dialog.set_lint_context_provider(func() -> EventSheetResource: return sheet)
	return dialog


static func _what_is_handed_over_has_no_box(registry: EventSheetACERegistry) -> bool:
	var dialog: ACEParamsDialog = _window(registry, null)
	var handed: PackedStringArray = PackedStringArray()
	var boxed: PackedStringArray = PackedStringArray()
	for definition: ACEDefinition in registry.get_all_definitions():
		if definition.provider_id != "Core" or definition.ace_type != ACEDefinition.ACEType.TRIGGER:
			continue
		for parameter: Dictionary in definition.parameters:
			if not TriggerValues.is_handed_over(definition, parameter):
				continue
			var key: String = str(parameter["id"])
			handed.append("%s.%s" % [definition.id, key])
			dialog._build_form(definition, {})
			if (dialog._fields[key] as Control).visible:
				boxed.append(handed[-1])
	var pins: Array = [["handed over values with a box", boxed, PackedStringArray()]]
	for name: String in ["OnBodyEntered.body", "OnAreaEntered.area", "OnBodyExited.body", "OnAreaExited.area",
			"OnChildEnteredTree.node", "OnChildExitingTree.node", "OnFirstOverlap.body", "OnLastOverlapEnded.body",
			"OnCollisionWithGroup.body", "OnOverlapWithGroup.body", "OnOverlapEndedWithGroup.body"]:
		pins.append(["handed over: %s" % name, handed.has(name), true])
	for name: String in ["OnCollisionWithGroup.group", "OnAnimationEvent.event_name", "OnMenuItemChosen.item"]:
		pins.append(["still asked: %s" % name, handed.has(name), false])
	dialog._build_form(registry.find_definition("Core", "OnBodyEntered"), {"body": "$Coin"})
	pins.append(["a value saved by an older window is kept and said to be unused",
		[(dialog._fields["body"] as LineEdit).text, (dialog._form.get_node("HandedOver") as Label).text],
		["$Coin", "body: the thing that arrived, use it in the rows below. $Coin is not used."]])
	return SUPPORT.pins(NAME, pins)


static func _a_trigger_with_nothing_to_ask_opens_no_window(registry: EventSheetACERegistry, root: Node, path: String) -> bool:
	var definition: ACEDefinition = registry.find_definition("Core", "OnBodyEntered")
	var box: Dictionary = PHRASES._box(registry, root, path, false)
	var dock: EventSheetDock = box["dock"]
	dock._ace_apply._on_ace_picker_selected(definition, {"mode": "new_event"})
	var written: String = str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", ""))
	var as_before: Dictionary = PHRASES._box(registry, root, path, false)
	(as_before["dock"] as EventSheetDock)._ace_apply._apply_ace_definition(definition, {"body": ""}, {"mode": "new_event"})
	var ok: bool = SUPPORT.pins(NAME, [
		["picking On Body Entered adds it at once", written.contains("func _on_body_entered("), true],
		["it writes what the window's Done wrote", written,
			str(EventSheetCompiler.echo((as_before["dock"] as EventSheetDock).get_current_sheet()).get("output", ""))],
	])
	dock.free()
	(as_before["dock"] as EventSheetDock).free()
	return ok


static func _the_player_alone_touches_the_coin(picker: ACEPickerDialog, root: Node, path: String) -> bool:
	var box: Dictionary = PHRASES._box(picker._registry, root, path, false)
	var dock: EventSheetDock = box["dock"]
	dock._quick_add("player touches coin")
	var event: EventRow = dock.get_current_sheet().events[-1]
	var add: ACEAction = dock._ace_apply._create_action_from_definition(
		picker._registry.find_definition("Core", "AddVar"), {"var_name": "score", "value": "1"})
	event.actions.append(add)
	var written: String = str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", ""))
	var script := GDScript.new()
	script.source_code = written
	var loads: bool = script.reload() == OK
	var scored: Array = []
	if loads:
		var player: Node = script.new()
		var enemy := CharacterBody2D.new()
		player.call("_on_coin_body_entered", enemy)
		scored.append(player.get("score"))
		player.call("_on_coin_body_entered", player)
		scored.append(player.get("score"))
		enemy.free()
		player.free()
	var ok: bool = SUPPORT.pins(NAME, [
		["the event asks whether the body is this one", written.contains("if body == self:"), true],
		["an enemy does not score and the player does", scored, [0, 1]],
	])
	dock.free()
	return ok


static func _the_coin_asks_for_the_player_group() -> bool:
	var path: String = SUPPORT.own_path("first_small_game/coin.gd")
	FileAccess.open(path, FileAccess.WRITE).store_string(COIN)
	var root := Node2D.new()
	root.name = "World"
	var player := CharacterBody2D.new()
	player.name = "Player"
	var coin := Area2D.new()
	coin.name = "Coin"
	coin.set_script(load(path))
	for node: Node in [player, coin]:
		root.add_child(node)
		node.owner = root
	var made: Dictionary = PHRASES._picker(_sheet(path), root)
	var picker: ACEPickerDialog = made["picker"]
	var pins: Array = []
	for typed: String in ["player touches coin", "touches player", "player hits coin"]:
		picker.open("new_event", false, null)
		pins.append(["on the coin: %s" % typed, PHRASES._highlighted(picker, typed),
			"Core::OnOverlapWithGroup group=\"player\""])
	pins.append(["on the coin: with another row of the project saying player", _leads_beside_a_row_saying_player(
		picker._registry, _sheet(path), root), "OnOverlapWithGroup"])
	(made["host"] as Node).free()
	root.free()
	return SUPPORT.pins(NAME, pins)


## A project has rows of its own, and one of them may say "player": the group asked for still says it.
static func _leads_beside_a_row_saying_player(registry: EventSheetACERegistry, sheet: EventSheetResource, root: Node) -> String:
	var every: Array[ACEDefinition] = registry.get_all_definitions().duplicate()
	var own: ACEDefinition = registry.find_definition("Core", "IsPaused").copy()
	own.id = "PlayerIsReady"
	own.display_name = "Player Is Ready"
	every.append(own)
	var shipped: Dictionary = {}
	for definition: ACEDefinition in every:
		shipped[definition.get_instance_id()] = true
	var entries: Array = []
	for name: String in ["Player", "Coin"]:
		var node: Node = root.get_node(name)
		entries.append({"name": name, "path": name, "class": node.get_class(), "engine_class": node.get_class(),
			"is_host": name == "Coin", "reference": "self" if name == "Coin" else "$\"../%s\"" % name,
			"source": "" if name == "Coin" else "../%s" % name, "script_path": "", "icon_path": "", "unique": false,
			"by_name": false, "folded": false, "depth": 1})
	var found: Dictionary = RowSearch.find("player touches coin", [own] as Array[ACEDefinition],
		ACEPickerDialog.search_context(registry, sheet, "player touches coin",
			{"mode": "new_event", "entries": entries, "variables": [], "cache": {"every": every, "shipped": shipped}}))
	return (found["lead"] as ACEDefinition).id if found["lead"] != null else ""


static func _another_scene_is_change_scene(picker: ACEPickerDialog) -> bool:
	var pins: Array = []
	for mode: String in ["new_event", "append_action"]:
		for typed: String in ANOTHER_SCENE:
			picker.open(mode, false, null)
			pins.append(["%s: %s" % [mode, typed], PHRASES._highlighted(picker, typed), "Core::ChangeScene"])
	var directions: GDScript = RowSearch.directions()
	pins.append(["a variable named level may be what is meant",
		directions.scene_asked("next level", {"variables": [{"name": "level"}]}), "next level"])
	for typed: String in ["level up", "next", "add 1 to level", "load level data"]:
		pins.append(["left as typed: %s" % typed, directions.scene_asked(typed, {}), typed])
	return SUPPORT.pins(NAME, pins)


static func _a_missing_scene_is_said(registry: EventSheetACERegistry) -> bool:
	var pins: Array = []
	var there: String = SUPPORT.own_path("first_small_game/there.tscn")
	var node := Node.new()
	var packed := PackedScene.new()
	packed.pack(node)
	ResourceSaver.save(packed, there)
	node.free()
	for id: String in ["ChangeScene", "SpawnScene", "LoadLayoutInBackground"]:
		var value: String = str((registry.find_definition("Core", id).parameters[0] as Dictionary)["default_value"])
		pins.append(["%s's box takes a scene file" % id, ACEParamsDialog.names_a_scene_file("path", value), true])
	pins.append(["a missing scene is named", ACEParamsDialog.missing_scene_file("\"res://no_such_level.tscn\""),
		"res://no_such_level.tscn"])
	pins.append(["a scene that is there is not", ACEParamsDialog.missing_scene_file("\"%s\"" % there), ""])
	pins.append(["nor is an expression", ACEParamsDialog.missing_scene_file("\"res://levels/\" + name + \".tscn\""), ""])
	pins.append(["a text is no scene", ACEParamsDialog.names_a_scene_file("path", "\"user://save.json\""), false])
	return SUPPORT.pins(NAME, pins)


static func _text_and_a_number_is_said_as_that(registry: EventSheetACERegistry, path: String) -> bool:
	var sheet: EventSheetResource = _sheet(path)
	var dialog: ACEParamsDialog = _window(registry, sheet)
	dialog._build_form(registry.find_definition("Core", "SetVar"), {"var_name": "score", "value": "\"Score: \" + 5"})
	var box: Control = dialog._fields["value"]
	dialog._validate_expression_field(box)
	var note: Dictionary = dialog._field_notes.get("value", {})
	var had: bool = ProjectSettings.has_setting("autoload/Globals")
	if not had:
		ProjectSettings.set_setting("autoload/Globals", "*res://globals.gd")
	var missing: String = ACEParamsDialog.undeclared_identifier_in_expression("\"Score: \" + Globals.Score", sheet)
	if not had:
		ProjectSettings.set_setting("autoload/Globals", null)
	return SUPPORT.pins(NAME, [
		["the line says the real reason", note.get("body", ""), "Only text can be joined to text with +."],
		["and offers str()", note.get("fixes", []), [{"kind": "str", "name": "\"Score: \" + str(5)"}]],
		["an autoload is no missing variable", missing, ""],
		["str() is not doubled", ACEParamsDialog.joined_with_str("\"a\" + str(score)"), ""],
		["a plus inside a call is left", ACEParamsDialog.joined_with_str("\"a\" + max(score + 1, 2)"),
			"\"a\" + str(max(score + 1, 2))"],
		["two numbers are not text", ACEParamsDialog.joined_with_str("score + 1"), ""],
	])

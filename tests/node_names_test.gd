# Godot EventSheets - a path the scene can answer reads as the node's name, and every other as it must.
#
# The names a sheet's rows use for the nodes its code reaches, read from the scene files: a node's own name,
# as much of its path as tells two of one name apart, the text as written where the scene has no such node,
# and nothing at all where the scene cannot say.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "node_names_test"
const NAMES := preload("res://addons/eventsheet/editor/interaction/node_names.gd")
const SCRIPT_PATH := "res://tests/fixtures/node_names/player.gd"


static func run() -> bool:
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external(SCRIPT_PATH)
	var read: Dictionary = NAMES.read(sheet)
	var rows: Array = [
		["the names of the nodes the file mentions", read["known"], {"../Coin": "Coin", "UI/Panel/Score": "Score",
			"Left/Gun": "Left/Gun", "Right/Gun": "Right/Gun", "%Bar": "Bar", "..": "Level"}],
		["a node the scene does not have is kept as written", read["missing"], {"../Door": "$\"../Door\"", "Spare": "$Spare"}],
		["each name has its node's class", [read["classes"].get("Coin"), read["classes"].get("Score"),
			read["classes"].get("Right/Gun")], ["Area2D", "Label", "Sprite2D"]],
		["and the whole path of a node the name does not spell", read["written"], {"Score": "UI/Panel/Score", "Coin": "../Coin"}],
	]
	EventSheetSentence.set_node_names(read)
	rows.append(["a sentence's object reads by these", [
		EventSheetSentence.object_of_reference("$\"../Coin\""), EventSheetSentence.object_of_reference("$Right/Gun"),
		EventSheetSentence.object_of_reference("$\"../Door\""), EventSheetSentence.object_of_reference("$Enemy/Eye"),
		EventSheetSentence.statement("$\"../Coin\".queue_free()", {}).get("object")],
		["Coin", "Right/Gun", "$\"../Door\"", "Eye", "Coin"]])
	EventSheetSentence.set_node_names({})
	rows.append(["with no names the last part of a path is the name, as before", [
		EventSheetSentence.object_of_reference("$\"../Door\""), EventSheetSentence.object_of_reference("$Right/Gun")], ["Door", "Gun"]])
	for case: Array in [
		["start.direction_to(goal).angle() + delta", "(the angle from start to goal) + delta"],
		["$Player.direction_to(goal) * speed", "direction from Player to goal * speed"],
		["global_position.direction_to($\"../Coin\".global_position) * speed",
			"direction from global_position to Coin.global_position * speed"],
		["start.direction_to(goal) * speed", "direction from start to goal * speed"],
	]:
		rows.append(["reads %s" % case[0], EventSheetSentence.expression_text(case[0], {}), case[1]])
	var loose: EventSheetResource = EventSheetResource.new()
	rows.append(["a sheet on no node has no names", NAMES.read(loose)["known"], {}])
	return SUPPORT.pins(TEST_NAME, rows)

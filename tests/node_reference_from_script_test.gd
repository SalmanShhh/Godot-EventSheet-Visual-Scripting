# Godot EventSheets - a node reference is written from the node that runs the script.
#
# `$Coin` in a script on a child node looks for Coin below that child, so a sheet that counted from the scene's root
# wrote a line the running game could not follow. Pins every writer for a script on a child node, and that a
# script on the root keeps the spelling it always had.
@tool
class_name NodeReferenceFromScriptTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const APPLY := preload("res://addons/eventsheet/editor/dock/ace_apply.gd")


static func run() -> bool:
	var all_passed: bool = true
	var player_path: String = SUPPORT.own_path("node_reference_player.gd")
	var file: FileAccess = FileAccess.open(player_path, FileAccess.WRITE)
	file.store_string("extends Node\n")
	file.close()
	var level: Node = _level(load(player_path))
	var player: Node = level.get_node("Player")
	var coin: Node = level.get_node("Coin")
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.external_source_path = player_path

	all_passed = _pins("child script", [
		["a sibling", EventSheetNodeReference.reference_from_script(level, sheet, coin), "$\"../Coin\""],
		["itself", EventSheetNodeReference.reference_from_script(level, sheet, player), "self"],
		["its own child", EventSheetNodeReference.reference_from_script(level, sheet, player.get_node("Shape")), "$Shape"],
		["the root", EventSheetNodeReference.reference_from_script(level, sheet, level), "$\"..\""],
		["picker", ACEParamsDialog._best_node_reference(level, "Coin", sheet), "$\"../Coin\""],
		["picker, deeper", ACEParamsDialog._best_node_reference(level, "Coin/Shape", sheet), "$\"../Coin/Shape\""],
		["picker row for the root", ACEParamsNodePicker._reference_for(".", sheet), "self"],
		["combo", str(ACEParamsDialog.scene_node_choices(level, sheet)),
			str(["self", "$\"..\"", "$Shape", "$\"../Coin\"", "$\"../Coin/Shape\""])],
		["property drop", str(EventSheetViewport.property_drop_parts(
			{"type": "obj_property", "object": coin, "property": "name"}, level, sheet).get("access")), "$\"../Coin\".name"],
		["path from disk", EventSheetNodeReference.path_between("UI/Bar", "Coin"), "../../Coin"],
		["path to a child", EventSheetNodeReference.path_between("Player", "Player/Shape"), "Shape"],
	]) and all_passed

	EventSheetCompletions.scene_root_override = level
	var offered: PackedStringArray = PackedStringArray()
	for entry: Dictionary in EventSheetCompletions._node_entries(sheet):
		offered.append(str(entry.get("text", "")))
	EventSheetCompletions.scene_root_override = null
	EventSheetCompletions.clear_cache()
	all_passed = SUPPORT.check("node_reference_from_script_test", "autocomplete", str(offered),
		str(PackedStringArray(["$\"..\"", "$Shape", "$\"../Coin\"", "$\"../Coin/Shape\""]))) and all_passed

	coin.unique_name_in_owner = true
	all_passed = _pins("unique name", [
		["picker", ACEParamsDialog._best_node_reference(level, "Coin", sheet), "%Coin"],
		["helper", EventSheetNodeReference.reference_from_script(level, sheet, coin), "%Coin"],
	]) and all_passed
	level.free()

	var rooted: Node = _level(null)
	rooted.set_script(load(player_path))
	all_passed = _pins("root script keeps its spelling", [
		["helper stands aside", EventSheetNodeReference.reference_from_script(rooted, sheet, rooted.get_node("Coin")), ""],
		["picker", ACEParamsDialog._best_node_reference(rooted, "Coin", sheet), "$Coin"],
		["picker, deeper", ACEParamsDialog._best_node_reference(rooted, "Coin/Shape", sheet), "$\"Coin/Shape\""],
		["combo", str(ACEParamsDialog.scene_node_choices(rooted, sheet)), str(ACEParamsDialog.scene_node_choices(rooted))],
	]) and all_passed
	rooted.free()

	all_passed = _handler_name() and all_passed
	return all_passed


## A signal of a node reached upward is named after the node, and the file opens and saves as it was.
static func _handler_name() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	var row: EventRow = EventRow.new()
	row.trigger_provider_id = "Core"
	row.trigger_id = "signal:ready"
	row.trigger_source_path = "../Coin"
	row.connect_short = true
	row.readable_handler_name = true
	sheet.events.append(row)
	var path: String = SUPPORT.own_path("node_reference_signal.gd")
	var source: String = SUPPORT.compile_output(sheet, path)
	return _pins("signal of a sibling", [
		["connected by its path", source.contains("get_node(\"../Coin\").ready.connect(_on_coin_ready)"), true],
		["opens and saves the same", SUPPORT.reemit(source, path), source],
	])


static func _pins(group: String, rows: Array) -> bool:
	var held: bool = true
	for row: Array in rows:
		held = SUPPORT.check("node_reference_from_script_test", "%s: %s" % [group, row[0]], row[1], row[2]) and held
	return held


static func _level(player_script: Script) -> Node:
	var level: Node = Node.new()
	level.name = "Level"
	var player: Node = _child(level, level, "Player")
	if player_script != null:
		player.set_script(player_script)
	_child(player, level, "Shape")
	var coin: Node = _child(level, level, "Coin")
	_child(coin, level, "Shape")
	return level


static func _child(parent: Node, scene_root: Node, child_name: String) -> Node:
	var node: Node = Node.new()
	node.name = child_name
	parent.add_child(node)
	node.owner = scene_root
	return node

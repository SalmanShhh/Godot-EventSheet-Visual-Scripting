# Godot EventSheets - a node reference is written from the node that runs the script.
#
# `$Coin` in a script on a child node looks for Coin below that child, so a sheet that counted from the scene's root
# wrote a line the running game could not follow. Pins every writer for a script on a child node, and that a
# script on the root keeps the spelling it always had.
@tool
class_name NodeReferenceFromScriptTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const OFFERS := preload("res://addons/eventsheet/editor/dock/scene_node_offers.gd")
const APPLY := preload("res://addons/eventsheet/editor/dock/ace_apply.gd")
const STARTERS := preload("res://addons/eventsheet/editor/dock/starter_events.gd")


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
		["offer, a direct child keeps its label", EventSheetNodeReference.offered_node(rooted, sheet, rooted.get_node("Coin")), {}],
		["offer, a nested node gets its path", EventSheetNodeReference.offered_node(rooted, sheet,
			rooted.get_node("Coin/Shape")), {"reference": "$Coin/Shape", "source": "Coin/Shape"}],
	]) and all_passed
	rooted.free()

	all_passed = _handler_name() and all_passed
	all_passed = _read_back(load(player_path)) and all_passed
	all_passed = _who_runs_the_sheet(player_path) and all_passed
	all_passed = _one_search(player_path) and all_passed
	all_passed = _offered_triggers() and all_passed
	all_passed = _reopened_on_a_child() and all_passed
	return all_passed


## A written reference is resolved from the script's own node, and a name is quoted where it must be.
static func _read_back(player_script: Script) -> bool:
	var level: Node = _level(player_script)
	var player: Node = level.get_node("Player")
	var coin: Node = level.get_node("Coin")
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.external_source_path = player_script.resource_path
	var mine: Node = _child(player, level, "Coin")
	var spaced: Node = _child(level, level, "My Coin")
	spaced.unique_name_in_owner = true
	var reads: Array = []
	for written: String in ["$\"../Coin\"", "$Coin", "get_node(\"../Coin\")", "self", "%\"My Coin\"", "coin"]:
		reads.append(EventSheetNodeReference.node_of(level, sheet, written))
	var held: bool = _pins("read back", [
		["a sibling, its own child, get_node, self, a quoted name, a variable",
			str(reads), str([coin, mine, coin, player, spaced, null])],
		["a name with a space", EventSheetNodeReference.reference_from_script(level, sheet, spaced), "%\"My Coin\""],
		["what was written resolves", EventSheetRefactor.reference_suggestions([], level, sheet).has("%\"My Coin\""), true],
		["the replace dialog reads it", EventSheetReplaceObject.resolve_reference("$\"../Coin\"", level, sheet), coin],
		["no warning for its own %Name", ACEParamsDialog.unresolved_node_reference("%\"My Coin\"", player), ""],
		["one quoted receiver", EventSheetExpressionWalk.receiver_before_dot("x = $\"../Coin\"."), "$\"../Coin\""],
		["a quoted name is one receiver", EventSheetExpressionWalk.receiver_before_dot("%\"My Coin\"."), "%\"My Coin\""],
		["down from the root", EventSheetNodeReference.root_path_between("UI/Player", "../../Coin"), "Coin"],
		["above the root", EventSheetNodeReference.root_path_between("Player", "../../Coin"), ""],
	])
	# A name the script's own node also holds reaches that one, so the other is written as a path.
	var shadowed: Node = _child(level, level, "Bar")
	var own_bar: Node = _child(player, level, "Bar")
	own_bar.owner = player
	own_bar.unique_name_in_owner = true
	shadowed.unique_name_in_owner = true
	held = _pins("a name two owners hold", [
		["the level's is written as a path", EventSheetNodeReference.reference_from_script(level, sheet, shadowed), "$\"../Bar\""],
	]) and held
	var hud: Node = _child(level, level, "HUD")
	_child(hud, level, "Icon")
	var icon: Node = _child(player, level, "Icon")
	var dialog: EventSheetVariableDialog = EventSheetVariableDialog.new()
	held = _pins("a row's node", [
		["the script's own Icon, not the first one", OFFERS.find_node(level, "Icon", "$Icon", sheet), icon],
		["a path out and down", OFFERS.find_node(level, "Coin", "$\"../Coin\"", sheet), coin],
	]) and held
	dialog.set_sheet_provider(func() -> EventSheetResource: return sheet)
	dialog.scene_root_override = level
	held = _pins("picked for a variable", [
		["a sibling", dialog.node_value_words(NodePath("Coin")), "$\"../Coin\""],
	]) and held
	level.free()
	return held


## A sheet saved as a resource, and a script only worn through one that extends it.
static func _who_runs_the_sheet(player_path: String) -> bool:
	var saved: EventSheetResource = EventSheetResource.new()
	saved.resource_path = SUPPORT.own_path("node_reference_saved.tres")
	var output: String = EventSheetNodeReference.script_path_of(saved)
	_write(output, "extends Node\n")
	var derived_path: String = SUPPORT.own_path("node_reference_derived.gd")
	_write(derived_path, "extends \"%s\"\n" % player_path)
	var base_sheet: EventSheetResource = EventSheetResource.new()
	base_sheet.external_source_path = player_path
	var compiled: Node = _level(load(output))
	var derived: Node = _level(load(derived_path))
	var held: bool = _pins("who runs the sheet", [
		["a resource sheet", EventSheetNodeReference.reference_from_script(compiled, saved, compiled.get_node("Coin")), "$\"../Coin\""],
		["an extending script", EventSheetNodeReference.reference_from_script(derived, base_sheet, derived.get_node("Coin")), "$\"../Coin\""],
	])
	saved.resource_path = ""
	compiled.free()
	derived.free()
	return held


## The list of every node's reference, read on each key typed in a value box, searches a large scene once,
## whether the scene wears the sheet's script, does not, or the sheet is a resource.
static func _one_search(player_path: String) -> bool:
	var level: Node = Node.new()
	level.name = "Level"
	for index: int in 200:
		var group: Node = _child(level, level, "G%d" % index)
		for leaf: int in 9:
			_child(group, level, "N%d_%d" % [index, leaf])
	var last: Node = _child(level, level, "Player")
	var written: EventSheetResource = EventSheetResource.new()
	written.external_source_path = player_path
	var saved: EventSheetResource = EventSheetResource.new()
	saved.resource_path = SUPPORT.own_path("node_reference_unworn.tres")
	var held: bool = true
	for case: Array in [["unworn", written, null], ["worn", written, load(player_path)], ["a resource sheet", saved, null]]:
		last.set_script(case[2])
		var dialog: ACEParamsDialog = ACEParamsDialog.new()
		dialog.node_validation_scene_override = level
		var sheet: EventSheetResource = case[1]
		dialog.set_lint_context_provider(func() -> EventSheetResource: return sheet)
		var before: int = EventSheetNodeReference.host_searches
		var listed: int = dialog._scene_object_paths().size()
		held = _pins(str(case[0]), [
			["every node listed", listed, 2001],
			["searches of the scene", EventSheetNodeReference.host_searches - before, 1],
		]) and held
	saved.resource_path = ""
	level.free()
	return held


## The events a dropped node offers connect the sheet's own node when the drop is that node.
static func _offered_triggers() -> bool:
	return _pins("offered events", [
		["the sheet's own node", STARTERS.secret_counter_event("Secret", "Area2D", "").trigger_source_path, ""],
		["nothing known", STARTERS.secret_counter_event("Secret", "Area2D").trigger_source_path, "Secret"],
		["a sibling", STARTERS.water_volume_events("Pool", "Area2D", "../Pool")[1].trigger_source_path, "../Pool"],
		["the door itself", STARTERS.locked_door_event("Door", "Area2D", "", "self").trigger_source_path, ""],
		["a nested door's handler", str(load("res://addons/eventforge/compiler/trigger_resolver.gd").resolve_trigger(
			STARTERS.locked_door_event("Door", "Area2D", "HUD/Exit/Door", "$HUD/Exit/Door")).get("function_name")),
			"_on_hud_exit_door_body_entered"],
	])


## A light row on a sibling opens as a light row again, and the spawn row finds its spawner.
static func _reopened_on_a_child() -> bool:
	EventSheetSceneLights.clear_cache()
	var path: String = "res://tests/fixtures/node_reference_child.gd"
	var source: String = FileAccess.get_file_as_string(path)
	var sheet: EventSheetResource = SUPPORT.reopen(source, true, path)
	var ids: PackedStringArray = PackedStringArray()
	for event: Variant in sheet.events:
		if event is EventRow:
			for action: Variant in (event as EventRow).actions:
				ids.append(str((action as Resource).get("ace_id")))
	var shelf: PackedStringArray = PackedStringArray()
	for light: Dictionary in EventSheetSceneLights.for_script(path):
		shelf.append(str(light["reference"]))
	sheet.external_source_path = path
	return _pins("reopened on a child", [
		["the light shelf", shelf, PackedStringArray(["$\"../Torch\"", "$\"../My Torch\"", "%Lamp"])],
		["the rows", ids, PackedStringArray(["LightSetBrightness", "LightSetBrightness", "LightSetColour"])],
		["the same bytes", str(EventSheetCompiler.echo(sheet, false, true).get("output", "")), source],
		["the spawner", str(EventSheetSceneVerbs.spawner_named(sheet, "$\"../ItemSpawner\"").get("name", "")), "ItemSpawner"],
	])


static func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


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

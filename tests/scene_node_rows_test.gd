@tool
class_name SceneNodeRowsTest
extends RefCounted

# Godot EventSheets - the open scene's own nodes in the add window.
#
# The first page lists the sheet's node, System and the scene's nodes as the Scene dock does. Picking a
# node lists only its rows, each already written on it, and the event and action they make compile to
# the node's own signal and methods and reopen to the same bytes.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "scene_node_rows_test"
const SceneObjects := preload("res://addons/eventsheet/editor/dock/scene_objects.gd")
const SOURCE := "extends CharacterBody2D\n\nvar speed: float = 100.0\n"


## The dock's part the picker asks: which sheet is open.
class Host:
	extends Node
	var sheet: EventSheetResource = null

	func get_current_sheet() -> EventSheetResource:
		return sheet


static func run() -> bool:
	var script_path: String = SUPPORT.own_path("scene_rows/player.gd")
	var file: FileAccess = FileAccess.open(script_path, FileAccess.WRITE)
	file.store_string(SOURCE)
	file.close()
	var root: Node = _level(load(script_path) as Script)
	var sheet: EventSheetResource = SUPPORT.reopen(SOURCE, true, script_path)
	sheet.external_source_path = script_path
	var ok: bool = _the_scene_is_listed(sheet, root)
	ok = _a_sheet_on_no_node_says_so() and ok
	ok = _picking_a_node_makes_rows_on_it(sheet, root) and ok
	ok = _a_large_scene_fills_a_branch_when_opened(sheet, root) and ok
	root.free()
	return ok


static func _level(player_script: Script) -> Node:
	var root := Node2D.new()
	root.name = "Level"
	var player := CharacterBody2D.new()
	player.name = "Player"
	player.set_script(player_script)
	var coin := Area2D.new()
	coin.name = "Coin"
	var shape := CollisionShape2D.new()
	shape.name = "Shape"
	var score := Label.new()
	score.name = "Score Label"
	for pair: Array in [[player, root], [coin, root], [shape, coin], [score, root]]:
		(pair[1] as Node).add_child(pair[0])
		(pair[0] as Node).owner = root
	return root


static func _the_scene_is_listed(sheet: EventSheetResource, root: Node) -> bool:
	var found: Dictionary = SceneObjects.outline(sheet, root)
	var listed: Array = []
	for entry: Dictionary in found["entries"]:
		SceneObjects.reached(entry, str(found["host_path"]))
		listed.append("%d %s %s %s" % [entry["depth"], entry["name"], entry["class"], entry["reference"]])
	return SUPPORT.pins(NAME, [
		["the scene runs the script", found["state"], SceneObjects.STATE_OK],
		["its nodes are listed in the Scene dock's order, each reached from the sheet's node", listed, [
			"0 Level Node2D $\"..\"", "1 Player CharacterBody2D self", "1 Coin Area2D $\"../Coin\"",
			"2 Shape CollisionShape2D $\"../Coin/Shape\"", "1 Score Label Label $\"../Score Label\""]],
	])


static func _a_sheet_on_no_node_says_so() -> bool:
	var sheet := EventSheetResource.new()
	sheet.host_class = "Node2D"
	var resource_sheet := EventSheetResource.new()
	resource_sheet.host_class = "Resource"
	return SUPPORT.pins(NAME, [
		["a node script no scene wears", SceneObjects.outline(sheet, null)["state"], SceneObjects.STATE_NOT_ON_A_NODE],
		["a resource sheet has no scene to list", SceneObjects.outline(resource_sheet, null)["state"],
			SceneObjects.STATE_NOT_A_NODE_SHEET],
	])


static func _picker(sheet: EventSheetResource, root: Node) -> Dictionary:
	var host := Host.new()
	host.sheet = sheet
	var registry := EventSheetACERegistry.new()
	registry.refresh_from_sources([])
	var picker := ACEPickerDialog.new()
	picker.init_dialog(host, registry)
	picker._scene_page.scene_root_override = root
	var chosen: Array = []
	picker.ace_selected.connect(func(definition: ACEDefinition, context: Dictionary) -> void:
		chosen.append([definition, context]))
	return {"host": host, "picker": picker, "chosen": chosen}


static func _open(picker: ACEPickerDialog, mode: String, selected: Resource = null) -> void:
	picker.open(mode, false, selected, {"object_first": true})
	picker._fill_after_popup(picker._fill_token)


## Every entry of a tree, one string each, indented by its depth.
static func _texts(tree: Tree) -> PackedStringArray:
	var out := PackedStringArray()
	var item: TreeItem = tree.get_root().get_next_in_tree()
	while item != null:
		var depth: int = 0
		var above: TreeItem = item.get_parent()
		while above != tree.get_root():
			depth += 1
			above = above.get_parent()
		out.append("  ".repeat(depth) + item.get_text(0))
		item = item.get_next_in_tree()
	return out


static func _find(tree: Tree, text: String) -> TreeItem:
	var item: TreeItem = tree.get_root()
	while item != null:
		if item.get_text(0) == text:
			return item
		item = item.get_next_in_tree()
	return null


## Opens Coin's page and picks the row reading `words`; answers what the window handed over.
static func _pick(parts: Dictionary, mode: String, selected: Resource, node: String, words: String) -> Array:
	var picker: ACEPickerDialog = parts["picker"]
	_open(picker, mode, selected)
	_find(picker._objects_tree, node).select(0)
	picker._on_object_tree_selected()
	_find(picker._tree, words).select(0)
	picker._on_item_activated()
	return (parts["chosen"] as Array).pop_back()


static func _picking_a_node_makes_rows_on_it(sheet: EventSheetResource, root: Node) -> bool:
	var parts: Dictionary = _picker(sheet, root)
	var picker: ACEPickerDialog = parts["picker"]
	_open(picker, "new_event")
	var page: PackedStringArray = _texts(picker._objects_tree)
	var first: PackedStringArray = page.slice(0, 8)
	_find(picker._objects_tree, "Coin").select(0)
	var still_first_page: bool = picker._objects_page.visible
	picker._on_object_tree_selected()
	var title: String = picker._window.title
	var back: String = picker._objects_back.text
	var rows: PackedStringArray = _texts(picker._tree)
	var groups: PackedStringArray = PackedStringArray()
	for line: String in rows:
		if not line.begins_with(" "):
			groups.append(line)
	picker.close()
	var heard: Array = _pick(parts, "new_event", null, "Coin", "On Body Entered")
	var dock := EventSheetDock.new()
	dock.setup(sheet)
	dock._ace_apply._apply_ace_definition(heard[0], {}, heard[1])
	var event: EventRow = dock._current_sheet.events.back() as EventRow
	var hide: Array = _pick(parts, "append_action", event, "Coin", "Hide")
	var hide_context: Dictionary = hide[1]
	dock._ace_apply._apply_ace_definition(hide[0], hide_context.get("existing_params", {}), hide_context)
	var output: String = SUPPORT.compile_output(dock._current_sheet, SUPPORT.own_path("scene_rows/out.gd"))
	var again: String = SUPPORT.reemit(output, SUPPORT.own_path("scene_rows/again.gd"))
	# The sheet's own node: its rows name no node.
	_open(picker, "append_action", event)
	_find(picker._objects_tree, "player").select(0)
	picker._on_object_tree_selected()
	_find(picker._tree, "Queue Free").select(0)
	picker._on_item_activated()
	var own: Array = (parts["chosen"] as Array).pop_back()
	# A search names a node without adding anything.
	_open(picker, "new_event")
	picker._search.text = "coin"
	picker._search.text_changed.emit("coin")
	picker._activate_first_match()
	var searched: Array = [picker._window.title, (parts["chosen"] as Array).size()]
	picker.close()
	var ok: bool = SUPPORT.pins(NAME, [
		["the first page leads with the sheet's node, System and the scene", first, PackedStringArray([
			"player", "System", "In Level", "  Level", "    Coin", "      Shape", "    Score Label",
			"Browse every row"])],
		["highlighting an entry only says what it is", still_first_page, true],
		["opening it says which node", [title, back], ["Add Event · Coin", "◂ All objects · Coin"]],
		["its triggers lead", [groups[0], rows.has("  On Body Entered")], ["What can happen to it", true]],
		["the trigger is heard on the node", heard[0].metadata.get(ACEPickerDialog.SIGNAL_SOURCE_META, ""), "../Coin"],
		["the event connects the node's signal", output.contains("get_node(\"../Coin\").body_entered.connect(_on_coin_body_entered)"), true],
		["the action is written on the node", output.contains("$\"../Coin\".hide()"), true],
		["and the file reopens to the same bytes", again, output],
		["the own node's Queue Free names no node", own[0].metadata.has(ACEPickerDialog.SCENE_TARGET_META), false],
		["Enter on a node's name opens it and adds nothing", searched, ["Add Event · Coin", 0]],
	])
	dock.free()
	(parts["host"] as Node).free()
	return ok


## Past a couple of hundred nodes a deeper branch gets its items only when it is opened; a search still
## finds every node.
static func _a_large_scene_fills_a_branch_when_opened(sheet: EventSheetResource, root: Node) -> bool:
	var holder := Node2D.new()
	holder.name = "Holder"
	root.add_child(holder)
	holder.owner = root
	for index: int in 250:
		var leaf := Node2D.new()
		leaf.name = "Leaf%d" % index
		holder.add_child(leaf)
		leaf.owner = root
	var parts: Dictionary = _picker(sheet, root)
	var picker: ACEPickerDialog = parts["picker"]
	_open(picker, "new_event")
	var branch: TreeItem = _find(picker._objects_tree, "Holder")
	var before: Array = [branch.collapsed, branch.get_child_count()]
	branch.collapsed = false
	picker._scene_page._unfold(branch)
	var after: int = branch.get_child_count()
	picker._search.text = "leaf249"
	picker._search.text_changed.emit("leaf249")
	picker._activate_first_match()
	var found: String = picker._window.title
	picker.close()
	(parts["host"] as Node).free()
	holder.free()
	return SUPPORT.pins(NAME, [
		["a folded branch holds no items yet", before, [true, 1]],
		["opening it makes them", after, 250],
		["a search reaches a node that has none", found, "Add Event · Leaf249"],
	])

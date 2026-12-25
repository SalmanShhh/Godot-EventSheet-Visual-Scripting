# EventForge - what Run Scene and the Scene dock work out before they offer to attach anything: which
# nodes can take a script, which node's sheet hears another's signal, and the trigger that writes.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "attach_and_run_test"
const ATTACH := preload("res://addons/eventsheet/editor/attach_and_run.gd")


static func run() -> bool:
	var root: Node2D = Node2D.new()
	root.name = "Level"
	var sprite: Sprite2D = _child(root, root, Sprite2D.new(), "Art")
	var plain: Node2D = _child(root, root, Node2D.new(), "Spot")
	var coin: Area2D = _child(root, root, Area2D.new(), "Coin")
	# A node of an instanced scene belongs to that scene, not to this one.
	_child(plain, plain, Node2D.new(), "Inside")
	var everything: Array[Node] = ATTACH.attachable(root, "Node2D")
	var exact: Array[Node] = ATTACH.fitting(everything, "Node2D")
	var subclasses_only: Array[Node] = ATTACH.attachable(coin, "CollisionObject2D")
	var passed: bool = SUPPORT.pins(TEST_NAME, [
		["the exact class first, then the others as the dock lists them",
			_names(everything), ["Level", "Spot", "Art", "Coin"]],
		["the exact class fits", _names(exact), ["Level", "Spot"]],
		["with no exact one, every node that can take it fits",
			_names(ATTACH.fitting(subclasses_only, "CollisionObject2D")), ["Coin"]],
		["a node that can't take the class is not offered", _names(ATTACH.attachable(root, "CharacterBody2D")), []],
		["nothing carries a script that is on no node", ATTACH.carries(root, "res://nowhere.gd"), false],
	])

	var host_script: GDScript = GDScript.new()
	host_script.source_code = "extends Node2D\n"
	var path: String = SUPPORT.own_path("attach_host.gd")
	ResourceSaver.save(host_script, path)
	root.set_script(load(path))
	passed = SUPPORT.pins(TEST_NAME, [
		["a node with a script is not offered", _names(ATTACH.attachable(root, "Node2D")), ["Spot", "Art", "Coin"]],
		["the open scene's own attachment is seen", ATTACH.carries(root, path), true],
		["the node above with a script hears the signal", ATTACH.host_above(coin) == root, true],
		["the root has nobody above it", ATTACH.host_above(root) == null, true],
		["Attach to Selected Node refuses, and says why", [
			ATTACH.why_not_attached(null, path, "Node2D"),
			ATTACH.why_not_attached(root, path, "Node2D"),
			ATTACH.why_not_attached(root, "res://other.gd", "Node2D"),
			ATTACH.why_not_attached(coin, "res://player.gd", "CharacterBody2D")], [
			"Select a node in the Scene dock first.",
			"attach_host.gd is already on Level.",
			"Level already has a script, so nothing was attached.",
			"player.gd goes on a CharacterBody2D, and Coin is an Area2D."]],
		["and takes a node of the class, or of one below it", [
			ATTACH.why_not_attached(plain, path, "Node2D"), ATTACH.why_not_attached(coin, path, "Node2D")], ["", ""]],
	]) and passed
	passed = _window_outlives_its_answer() and passed

	var dialog: GDScript = load("res://addons/eventsheet/editor/connect_signal_dialog.gd")
	var heard: EventRow = dialog.trigger_for("body_entered", "body: Node", "Coin")
	var own: EventRow = dialog.trigger_for("body_entered", "body: Node", "")
	var ready: EventRow = dialog.trigger_for("ready", "", "Coin")
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	sheet.events.append(heard)
	sheet.events.append(ready)
	var output: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	passed = SUPPORT.pins(TEST_NAME, [
		["a signal of the sheet's own node is left as it was", own.trigger_source_path, ""],
		["another node's signal names that node", heard.trigger_source_path, "Coin"],
		["and is connected there", output.contains("$Coin.body_entered.connect(_on_coin_body_entered)"), true],
		["a signal named like a lifecycle stays a connection", output.contains("$Coin.ready.connect("), true],
	]) and passed
	root.free()
	return passed and SUPPORT.check(TEST_NAME, "the sprite went with the scene", is_instance_valid(sprite), false)


## A step can save a scene, which draws frames: the window whose button is being answered is let go after
## the step, and a window the step opens takes its name.
static func _window_outlives_its_answer() -> bool:
	var host: Control = Control.new()
	var seen: Array = []
	var asked: ConfirmationDialog = ATTACH._ask(host, "Run Scene", "", [["Attach", func() -> void:
		var window: Node = host.get_node(ATTACH.WINDOW_NAME)
		seen.append([(window as Window).visible, window.is_queued_for_deletion()])
		seen.append(ATTACH._ask(host, "Another", "", [["Go", func() -> void: pass]]).name)]])
	asked.confirmed.emit()
	seen.append(asked.is_queued_for_deletion())
	host.free()
	var message: PanelContainer = load("res://addons/eventsheet/editor/said_here.gd").new()
	var message_seen: Array = []
	message.call("_pick", func() -> void: message_seen.append(message.is_queued_for_deletion()))
	message_seen.append(message.is_queued_for_deletion())
	return SUPPORT.pins(TEST_NAME, [
		["the step runs from the press, before its window is freed", seen,
			[[false, false], StringName(ATTACH.WINDOW_NAME), true]],
		["a message's step runs before the message is freed", message_seen, [false, true]],
	])


static func _child(parent: Node, scene_owner: Node, node: Node, node_name: String) -> Node:
	node.name = node_name
	parent.add_child(node)
	node.owner = scene_owner
	return node


static func _names(nodes: Array[Node]) -> Array:
	return nodes.map(func(node: Node) -> String: return str(node.name))

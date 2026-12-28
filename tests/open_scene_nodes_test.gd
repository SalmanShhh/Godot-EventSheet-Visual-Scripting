@tool
extends RefCounted

# Godot EventSheets - the node checks read the scene that is open, saved or not.
#
# The fixture level is instanced as the editor holds an open scene, and nodes are renamed, added and removed
# without saving: the missing-node warning follows the nodes as they stand, and the file again once it is closed.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "open_scene_nodes_test"
const LEVEL_SCENE := "res://tests/fixtures/mistake_level.tscn"
const LEVEL := "res://tests/fixtures/mistake_level.gd"
const OpenScenes := preload("res://addons/eventsheet/editor/interaction/open_scene_nodes.gd")


static func run() -> bool:
	EventSheetMistakeFindings.clear_cache()
	var pins: Array = []
	var saved_enemy: PackedStringArray = _missing("$Enemy")
	var saved_new: PackedStringArray = _missing("$Flash")
	pins.append(["from the file: the saved node is quiet", saved_enemy, PackedStringArray()])
	pins.append(["from the file: an unsaved node is said", saved_new, PackedStringArray(["$Flash"])])
	var root: Node = (load(LEVEL_SCENE) as PackedScene).instantiate()
	OpenScenes.roots_override = [root]
	pins.append(["open and unchanged reads as the file does", [_missing("$Enemy"), _missing("$Hud/Health"),
		_missing("%Health"), _missing("$Flash")],
		[PackedStringArray(), PackedStringArray(), PackedStringArray(), PackedStringArray(["$Flash"])]])
	pins.append(["nothing has moved", OpenScenes.moved(), false])
	var flash := Node2D.new()
	flash.name = "Flash"
	root.add_child(flash)
	flash.owner = root
	pins.append(["a node added is noticed", [OpenScenes.moved(), OpenScenes.moved()], [true, false]])
	pins.append(["and is quiet without a save", _missing("$Flash"), PackedStringArray()])
	root.get_node("Enemy").name = "Foe"
	pins.append(["a node renamed is noticed", OpenScenes.moved(), true])
	pins.append(["the old name is said", _missing("$Enemy"), PackedStringArray(["$Enemy"])])
	pins.append(["the new name is quiet", _missing("$Foe"), PackedStringArray()])
	var health: Node = root.get_node("Hud/Health")
	health.get_parent().remove_child(health)
	health.free()
	pins.append(["a node removed is noticed", OpenScenes.moved(), true])
	pins.append(["its unique name is said", _missing("%Health"), PackedStringArray(["%Health"])])
	OpenScenes.roots_override = []
	pins.append(["closed without saving is noticed", OpenScenes.moved(), true])
	pins.append(["and the file answers again", [_missing("$Enemy"), _missing("$Flash")],
		[PackedStringArray(), PackedStringArray(["$Flash"])]])
	root.free()
	EventSheetMistakeFindings.clear_cache()
	return SUPPORT.pins(NAME, pins)


## The node references a one-line sheet on the level script is warned about.
static func _missing(reference: String) -> PackedStringArray:
	var sheet: EventSheetResource = SUPPORT.reopen("extends Node2D\n\nfunc go() -> void:\n\t%s.visible = false\n" % reference, true, LEVEL)
	var said: PackedStringArray = PackedStringArray()
	for finding: Dictionary in EventSheetMistakeFindings.findings(sheet, LEVEL):
		if str(finding["kind"]) == EventSheetMistakeFindings.KIND_MISSING_NODE:
			said.append(str(finding["subject"]))
	return said

# EventForge test - the two places that act differently by engine version: which row holds an
# Inspector note (from Godot 4.8 a favourited field is copied from the first editor added for it), and
# whether the workspace is a main screen or a dock of its own.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const WIDGETS := preload("res://addons/eventsheet/editor/drawer_widgets.gd")
const DOOR := preload("res://addons/eventforge/editor/workspace_door.gd")


static func run() -> bool:
	var passed: bool = true
	# The older row is an EditorProperty, which only an editor can construct, so the choice is pinned.
	passed = _check("before Godot 4.8 a favourite has no second copy to feed", WIDGETS.favourites_are_copied(0x040700), false) and passed
	passed = _check("from Godot 4.8 it has", WIDGETS.favourites_are_copied(0x040800), true) and passed
	var newer: Control = WIDGETS.note_row(Label.new(), "Chances", false, 0x040800)
	passed = _check("from Godot 4.8 a note is not an EditorProperty, so no copy is built from it",
		newer is EditorProperty, false) and passed
	passed = _check("the newer row keeps its label", (newer.get_child(0) as Label).text, "Chances") and passed
	var hidden: Label = Label.new()
	hidden.visible = false
	var follows: Control = WIDGETS.note_row(hidden, "", false, 0x040800)
	passed = _check("the newer row is hidden while its words are", follows.visible, false) and passed
	newer.free()
	follows.free()
	passed = _check("main screens are docks exactly where the engine has the main screen dock slot",
		DOOR.main_screens_are_docks(), int(Engine.get_version_info()["hex"]) >= 0x040800) and passed
	return passed


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("godot_version_branches_test", label, actual, expected)

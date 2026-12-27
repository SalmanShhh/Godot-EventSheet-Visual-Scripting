# EventForge - Godot's one progress window leaves the window it was shown in as soon as it is hidden.
#
# Godot shows its progress inside whatever window is open, and leaves it in there. The Welcome window was
# freed with it when it was opened a second time, and Godot crashed on the next scan. The checks use a plain
# Control in the place of Godot's own progress window, which only the running editor has.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "progress_dialog_home_test"
const HOME_PATH := "res://addons/eventsheet/editor/progress_dialog_home.gd"


static func run() -> bool:
	if not ResourceLoader.exists(HOME_PATH):
		return SUPPORT.check(TEST_NAME, "the plugin looks after Godot's progress window", false, true)
	var home: GDScript = load(HOME_PATH)
	var main: Window = Window.new()
	var opened: Window = Window.new()
	var progress: Control = Control.new()
	main.add_child(opened)
	opened.add_child(progress)
	home.bring_back(progress, main)
	var while_shown: Node = progress.get_parent()
	progress.visible = false
	home.bring_back(progress, main)
	var once_hidden: Node = progress.get_parent()
	opened.free()
	var survives: bool = is_instance_valid(progress)
	var watched: Array[int] = []
	if survives:
		home.watch(progress, main)
		home.watch(progress, main)
		watched.append(progress.visibility_changed.get_connections().size())
		home.stop(progress, main)
		watched.append(progress.visibility_changed.get_connections().size())
	var nothing_there: Node = home.find(main)
	home.watch(nothing_there, main)
	home.stop(nothing_there, main)
	var plugin: String = FileAccess.get_file_as_string("res://addons/eventforge/plugin.gd")
	var result: bool = SUPPORT.pins(TEST_NAME, [
		["it stays where Godot shows it while there is progress to show", while_shown == opened, true],
		["hidden, it goes back to the main window", once_hidden == main, true],
		["so the window it was shown in can be freed", survives, true],
		["it is listened to once, and no longer once the plugin stops", watched, [1, 0]],
		["a Godot without one is left alone", nothing_there, null],
		["the plugin starts and stops it", [plugin.count(HOME_PATH), plugin.count("progress_home.watch("), plugin.count("progress_home.stop(")], [2, 1, 1]],
	])
	main.free()
	return result

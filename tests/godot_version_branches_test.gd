# EventForge test - the two places that act differently by engine version: which row holds an
# Inspector note (from Godot 4.8 a favourited field is copied from the first editor added for it), and
# whether the workspace is a main screen or a dock of its own, with the layouts that dock allows.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const WIDGETS := preload("res://addons/eventsheet/editor/drawer_widgets.gd")
const DOOR := preload("res://addons/eventforge/editor/workspace_door.gd")

## One window as the editor's, holding a docked workspace, and a tiny second one holding a floating one.
const WINDOWS_PROBE := """extends SceneTree


func _initialize() -> void:
	await process_frame
	var door: Script = load("res://addons/eventforge/editor/workspace_door.gd")
	root.size = Vector2i(1920, 1080)
	var base: Control = Control.new()
	root.add_child(base)
	var docked: Control = Control.new()
	base.add_child(docked)
	var own_window: Window = Window.new()
	own_window.size = Vector2i(120, 8)
	root.add_child(own_window)
	var floating: Control = Control.new()
	own_window.add_child(floating)
	var names: Dictionary = {base: "over the editor", floating: "over the workspace"}
	print("PROBE floating: ", names[door.question_host(floating, base)])
	print("PROBE docked: ", names[door.question_host(docked, base)])
	print("PROBE no dock: ", names[door.question_host(null, base)])
	door.give_floating_window_room(floating)
	door.give_floating_window_room(docked)
	floating.hide()
	print("PROBE not shown: ", names[door.question_host(floating, base)])
	print("PROBE tiny window: ", own_window.size)
	print("PROBE editor window: ", root.size)
	quit()
"""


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
	# The tab may sit on the main screen or float in a window of its own, as Godot's own screens may.
	# The dock is only made where main screens are docks, so only there are its layouts asked.
	if DOOR.main_screens_are_docks():
		passed = _check("the workspace dock may sit on the main screen and float", DOOR.workspace_layouts(), 12) and passed
	passed = _check("the plugin gives its dock those layouts", FileAccess.get_file_as_string("res://addons/eventforge/plugin.gd")
		.contains('set("available_layouts", load(WORKSPACE_DOOR_PATH).workspace_layouts())'), true) and passed
	# Floated before it was ever shown, the empty dock gives Godot nothing to size the window by.
	passed = _check("a window too small to use is given two thirds of the editor's",
		DOOR.floating_size(Vector2i(120, 8), Vector2i(1920, 1080)), Vector2i(1280, 720)) and passed
	passed = _check("a window that can be used keeps the size it has",
		DOOR.floating_size(Vector2i(900, 600), Vector2i(1920, 1080)), Vector2i(900, 600)) and passed
	passed = _check("the plugin asks for it once the workspace is built", FileAccess.get_file_as_string("res://addons/eventforge/plugin.gd")
		.contains("load(WORKSPACE_DOOR_PATH).give_floating_window_room(_workspace_dock)"), true) and passed
	# The tab can be floated after another door built the workspace, so being built does not end the asking.
	var plugin_source: String = FileAccess.get_file_as_string("res://addons/eventforge/plugin.gd")
	passed = _check("a tab floated after the workspace was built elsewhere is given room too",
		_body(plugin_source, "_on_workspace_dock_visibility_changed").contains("_event_sheet_editor"), false) and passed
	passed = _in_windows() and passed
	passed = _check("the question about unsaved sheets is asked over the workspace's own window",
		_body(plugin_source, "_offer_recovered_sheets").contains("question_host(_workspace_dock, "), true) and passed
	return passed


## The same questions asked of real windows. A test runs before there is a tree, so a process of its own asks.
static func _in_windows() -> bool:
	var path: String = SUPPORT.own_path("workspace_window_probe.gd")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(WINDOWS_PROBE)
	file.close()
	var output: Array = []
	OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", ProjectSettings.globalize_path(path)], output, true)
	var said: PackedStringArray = []
	for line: String in str(output[0]).split("\n"):
		if line.begins_with("PROBE "):
			said.append(line.strip_edges().trim_prefix("PROBE "))
	return SUPPORT.pins("godot_version_branches_test", [["a question goes over the workspace's own window, and a tiny one gets room", said, PackedStringArray([
		"floating: over the workspace",
		"docked: over the editor",
		"no dock: over the editor",
		"not shown: over the editor",
		"tiny window: (1280, 720)",
		"editor window: (1920, 1080)",
	])]])


## The text of one function of `source`.
static func _body(source: String, function_name: String) -> String:
	return source.get_slice("func %s(" % function_name, 1).get_slice("\nfunc ", 0).get_slice("\n##", 0)


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("godot_version_branches_test", label, actual, expected)

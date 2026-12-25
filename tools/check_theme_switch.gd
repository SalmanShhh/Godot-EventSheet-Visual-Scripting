# EventForge - does a running editor survive a switch of its colour preset with a sheet open?
#
# A switch of the editor theme once froze or closed Godot with the workspace built, and unsaved
# sheets went with it. Only a real editor can answer: the suite runs headless, where no theme
# changes. This opens a small sheet, switches the preset to Light (to Default when it already is
# Light), waits, switches back, waits, and says so. A freeze or a crash never prints that line.
#
# Run NON-headless AND in editor mode, with the plugin enabled in the project:
#   godot --editor --path . --script tools/check_theme_switch.gd
#
# Prints `theme switch: survived` or `theme switch: not run - <why>` (exit 1). The printed line is
# the answer: Godot 4.7 can crash while closing an editor run this way, after it. It changes the
# Editor Settings preset and puts it back; after a crash, set it back by hand.
@tool
extends SceneTree

const PRESET_SETTING: String = "interface/theme/color_preset"
const PLUGIN_SCRIPT: String = "res://addons/eventforge/plugin.gd"
const SHEET_PATH: String = "user://theme_switch_check.gd"
const START_SECONDS: float = 15.0
const SETTLE_SECONDS: float = 10.0


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	if DisplayServer.get_name() == "headless" or not Engine.is_editor_hint():
		_not_run("run it with --editor and without --headless")
		return
	await create_timer(START_SECONDS).timeout
	var plugin: Node = null
	for node: Node in root.find_children("*", "EditorPlugin", true, false):
		var script: Script = node.get_script()
		if script != null and script.resource_path == PLUGIN_SCRIPT:
			plugin = node
	if plugin == null:
		_not_run("the plugin is not enabled in this project")
		return
	var file: FileAccess = FileAccess.open(SHEET_PATH, FileAccess.WRITE)
	file.store_string("extends Node\n\n\nfunc _ready() -> void:\n\tprint(\"ready\")\n")
	file.close()
	plugin.call("_open_sheet_in_workspace", SHEET_PATH)
	await create_timer(SETTLE_SECONDS).timeout
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	var before: String = str(settings.get_setting(PRESET_SETTING))
	for preset: String in ["Default" if before == "Light" else "Light", before]:
		print("theme switch: to %s" % preset)
		settings.set_setting(PRESET_SETTING, preset)
		await create_timer(SETTLE_SECONDS).timeout
	DirAccess.remove_absolute(SHEET_PATH)
	print("theme switch: survived")
	quit(0)


func _not_run(why: String) -> void:
	print("theme switch: not run - " + why)
	quit(1)

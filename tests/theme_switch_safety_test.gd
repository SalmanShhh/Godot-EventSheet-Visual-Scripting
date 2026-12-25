# EventForge - a switch of the editor's colour preset redoes no import and compiles nothing.
#
# Changing the preset with the plugin on froze or closed Godot, and unsaved sheets went with it:
# the imported icons were redone during the running session, and a theme's light colours were first
# compiled by the switch itself. Only a real editor shows either (tools/check_theme_switch.gd drives
# that); this pins the rule for the icons and the load made when the workspace is built.
@tool
class_name ThemeSwitchSafetyTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME: String = "theme_switch_safety_test"
const PLUGIN_PATH: String = "res://addons/eventforge/plugin.gd"
const DARK_INK := Color("#e0e0e0")
const LIGHT_INK := Color("#5a5a5a")


static func run() -> bool:
	var source: String = FileAccess.get_file_as_string(PLUGIN_PATH)
	var from: int = source.find("\nfunc _ensure_editor(")
	var building: String = source.substr(from, source.find("\n\n\n", from + 1) - from)
	return SUPPORT.pins(NAME, [
		["icons are redone at the start of a light editor", EventForgePlugin.icon_import_due(false, LIGHT_INK, LIGHT_INK), true],
		["not after a switch of the running editor", EventForgePlugin.icon_import_due(false, DARK_INK, LIGHT_INK), false],
		["not a second time", EventForgePlugin.icon_import_due(true, DARK_INK, DARK_INK), false],
		["building the workspace loads the light colours",
			building.contains("_light_colors_script = load(LIGHT_COLORS_PATH)"), true],
		["the file it loads is there", ResourceLoader.exists(EventForgePlugin.LIGHT_COLORS_PATH), true],
	])

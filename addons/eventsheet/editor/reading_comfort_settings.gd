# Godot EventSheets - Reading Comfort in Editor Settings > Eventsheets > Interface, beside the language:
# dyslexia-friendly text and the reading font. Both follow the person, never the project's files.
#
# Earlier versions kept them in the project's editor metadata; a value set there is carried into the
# Editor Setting once. A change in Editor Settings shows in every open sheet at once.
#
# DELIBERATELY NO `class_name`: the plugin loads it by path when it starts, and nothing here names a class
# the first open of the workspace would have to compile for it.
@tool
extends RefCounted


const PREFIX := "eventsheets/interface/"
const ACCESSIBILITY_PATH := "res://addons/eventsheet/editor/accessibility.gd"
const VIEWPORT_PATH := "res://addons/eventsheet/editor/event_sheet_viewport.gd"
## Key (also the metadata key it used to be kept under) -> [default, type, hint, hint string].
const SETTINGS := {
	"dyslexia_friendly_text": [false, TYPE_BOOL, PROPERTY_HINT_NONE, ""],
	"reading_font_path": ["", TYPE_STRING, PROPERTY_HINT_FILE, "*.ttf,*.otf"],
}

## What the open sheets were last drawn with, so a change to any other editor setting costs nothing.
static var _drawn: Array = []


## Adds the two settings and watches them. Called once when the plugin starts.
static func register() -> void:
	var settings: Object = EditorInterface.get_editor_settings()
	register_on(settings)
	_drawn = _values(settings)
	var changed: Callable = _on_settings_changed
	if not settings.is_connected("settings_changed", changed):
		settings.connect("settings_changed", changed)


## Adds the settings to `settings`, carrying over what this project's metadata holds. A setting already
## moved off its default is left as it is, and each project's metadata is carried over only once; the
## metadata itself stays, so an earlier version of the plugin still finds it.
static func register_on(settings: Object) -> void:
	for key: String in SETTINGS:
		var entry: Array = SETTINGS[key]
		var setting: String = PREFIX + key
		if not bool(settings.call("has_setting", setting)):
			settings.call("set_setting", setting, entry[0])
		settings.call("set_initial_value", setting, entry[0], false)
		settings.call("add_property_info", {"name": setting, "type": entry[1], "hint": entry[2], "hint_string": entry[3]})
		if bool(settings.call("get_project_metadata", "eventsheets", key + "_moved", false)):
			continue
		# The default stands for "nothing kept": a null one makes the editor print an error.
		var kept: Variant = settings.call("get_project_metadata", "eventsheets", key, entry[0])
		if typeof(kept) == int(entry[1]) and kept == entry[0]:
			continue
		if typeof(kept) == int(entry[1]) and settings.call("get_setting", setting) == entry[0]:
			settings.call("set_setting", setting, kept)
		settings.call("set_project_metadata", "eventsheets", key + "_moved", true)


static func _values(settings: Object) -> Array:
	return SETTINGS.keys().map(func(key: String) -> Variant: return settings.call("get_setting", PREFIX + key))


static func _on_settings_changed() -> void:
	var now: Array = _values(EditorInterface.get_editor_settings())
	if now == _drawn:
		return
	_drawn = now
	(load(ACCESSIBILITY_PATH) as GDScript).call("invalidate")
	for node: Node in EditorInterface.get_base_control().find_children("*", "Control", true, false):
		var script: Script = node.get_script()
		if script != null and script.resource_path == VIEWPORT_PATH and node.get("_sheet") != null:
			node.call("set_sheet", node.get("_sheet"))

# Godot EventSheets - the way to the EventSheet screen and to Godot's Script screen (editor-only, loaded by path).
#
# Up to Godot 4.7 a main screen is a button the editor makes for a plugin, and set_main_screen_editor shows
# it. From Godot 4.8 a main screen is a dock: the plugin adds one of its own, and a dock can be closed from
# its tab or floated into a window, neither of which set_main_screen_editor can reach. Both cases are
# answered here, so every door (the plugin's menus, the Juice Player's list, Open in Godot) asks one place.
#
# Everything new in 4.8 is asked for by name, so this file parses and runs on the older versions too.
#
# No class_name on purpose: Create Node lists every named class, and an editor-only helper has no business there.
@tool
extends RefCounted

## Set by the plugin while it is enabled: builds the workspace if nothing has yet, then shows it.
static var show_workspace: Callable = Callable()


## True on a Godot whose main screens are docks (4.8 and later). Asked of the class list, because the
## constant cannot be written where an older parser would read it.
static func main_screens_are_docks() -> bool:
	return ClassDB.class_has_integer_constant("EditorDock", "DOCK_SLOT_MAIN_SCREEN")


## Brings the EventSheet screen forward through the plugin, which builds it the first time. Without the
## plugin there is nothing to build, so nothing is asked of the editor.
static func bring_workspace_forward() -> void:
	if show_workspace.is_valid():
		show_workspace.call()


## Shows one of the editor's main screens by the name on its tab. A dock closed from its tab is put back
## first, and one floating in a window of its own has that window raised instead.
static func show_screen(screen_name: String) -> void:
	if not Engine.has_singleton("EditorInterface"):
		return
	var editor: Object = Engine.get_singleton("EditorInterface")
	if editor.has_method("get_dock_by_name"):
		var dock: Node = editor.call("get_dock_by_name", screen_name) as Node
		if dock != null:
			# A Script editor the feature profile turned off stays off.
			if screen_name != "Script" or not script_editor_is_off(editor):
				dock.call("open")
			var window: Window = dock.get_window()
			if window != null and window != (editor.call("get_base_control") as Control).get_window():
				window.grab_focus()
				return
	editor.call("set_main_screen_editor", screen_name)


## True when the editor's feature profile has the Script editor turned off.
static func script_editor_is_off(editor: Object) -> bool:
	var profile_name: String = str(editor.call("get_current_feature_profile"))
	if profile_name.is_empty():
		return false
	var paths: Object = editor.call("get_editor_paths")
	var profile: EditorFeatureProfile = EditorFeatureProfile.new()
	var file: String = "%s/feature_profiles/%s.profile" % [str(paths.call("get_config_dir")), profile_name]
	if profile.load_from_file(file) != OK:
		return false
	return profile.is_feature_disabled(EditorFeatureProfile.FEATURE_SCRIPT)

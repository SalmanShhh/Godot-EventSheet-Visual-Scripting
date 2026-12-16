@tool
extends RefCounted

# The folder a panel or an add-on starter makes: where the person's sheet is saved, what is written
# beside it (an already written plugin.gd, and for a panel its scene), and that Enable plugin is on
# the person's sheet as well as on plugin.gd.

const SUPPORT := preload("res://tests/support.gd")
const P := "tool_folder_test"


static func _marked(host: String, kind: String) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = host
	sheet.tool_mode = true
	sheet.set_meta(EventSheetToolFolder.META_KEY, kind)
	return sheet


static func run() -> bool:
	var panel_folder: String = SUPPORT.own_path("tool_folder_panel")
	var addon_folder: String = SUPPORT.own_path("tool_folder_addon")
	DirAccess.make_dir_recursive_absolute(panel_folder)
	DirAccess.make_dir_recursive_absolute(addon_folder)
	var panel_script: String = panel_folder.path_join("panel.gd")
	var panel_file: FileAccess = FileAccess.open(panel_script, FileAccess.WRITE)
	panel_file.store_string("@tool\nextends VBoxContainer\n\nfunc _on_count_pressed() -> void:\n\tpass\n")
	panel_file.close()
	var addon_script: String = addon_folder.path_join("snap_buttons.gd")
	var problem_panel: String = EventSheetToolFolder.write_companions(EventSheetToolFolder.KIND_DOCK, panel_script)
	var problem_addon: String = EventSheetToolFolder.write_companions(EventSheetToolFolder.KIND_INSPECTOR, addon_script)
	var panel_plugin: String = FileAccess.get_file_as_string(panel_folder.path_join("plugin.gd"))
	var addon_plugin: String = FileAccess.get_file_as_string(addon_folder.path_join("plugin.gd"))
	var scene: PackedScene = ResourceLoader.load(panel_folder.path_join("panel.tscn"), "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var state: SceneState = scene.get_state() if scene != null else null
	var node_names: PackedStringArray = PackedStringArray()
	if state != null:
		for index: int in range(state.get_node_count()):
			node_names.append(str(state.get_node_name(index)))
	var reopened: EventSheetResource = SUPPORT.reopen(panel_plugin, true, panel_folder.path_join("plugin.gd"))
	var code_rows: int = 0
	for entry: Variant in reopened.events:
		if entry is RawCodeRow and not str((entry as RawCodeRow).code).strip_edges().begins_with("@tool"):
			code_rows += 1
		if entry is EventRow:
			for action: Variant in (entry as EventRow).actions:
				if not (action is ACEAction):
					code_rows += 1
	return SUPPORT.pins(P, [
		["a panel's sheet is saved as panel.gd in a folder named for it", EventSheetFirstPressWindow.path_for(EventSheetFirstPressWindow.KIND_PANEL, "Node Counter"), "res://addons/node_counter/panel.gd"],
		["an add-on's sheet is saved under its own name", EventSheetFirstPressWindow.path_for(EventSheetFirstPressWindow.KIND_ADDON, "Snap Buttons"), "res://addons/snap_buttons/snap_buttons.gd"],
		["a folder that exists is refused in words", EventSheetFirstPressWindow.problem_with(EventSheetFirstPressWindow.KIND_PANEL, "eventsheet", false) != "", true],
		["the panel's plugin.gd hangs the scene as a dock and takes it away", panel_plugin.contains("add_dock(dock)") and panel_plugin.contains("remove_dock(dock)\n\tdock.queue_free()"), true],
		["and it names the folder's scene", panel_plugin.contains("preload(\"%s/panel.tscn\").instantiate()" % panel_folder), true],
		["the add-on's plugin.gd makes the add-on from the person's script and registers it", addon_plugin.contains("var snap_buttons: EditorInspectorPlugin = preload(\"%s\").new()" % addon_script) and addon_plugin.contains("add_inspector_plugin(snap_buttons)"), true],
		["nothing went wrong writing either", problem_panel + problem_addon, ""],
		["the panel's scene has a label and a button the sheet can reach", ",".join(node_names), "ToolFolderPanel,CountLabel,CountButton"],
		["the button is already connected to the sheet's function", state.get_connection_count() if state != null else -1, 1],
		["plugin.gd opens as events, none of them code", code_rows, 0],
		["a marked panel sheet gets Enable plugin before it is saved", _has_enable(EventSheetEditorToolBar.buttons_for(_marked("VBoxContainer", EventSheetToolFolder.KIND_DOCK), "")), true],
		["a marked add-on sheet does too", _has_enable(EventSheetEditorToolBar.buttons_for(_marked("EditorInspectorPlugin", EventSheetToolFolder.KIND_INSPECTOR), "")), true],
		["a container sheet that makes no folder gets no bar", EventSheetEditorToolBar.buttons_for(_marked("VBoxContainer", ""), "").size(), 0],
		["a script with no plugin.gd beside it has no switch", EventSheetToolFolder.has_switch("res://addons/eventsheet/plugin.gd"), false],
	])


static func _has_enable(buttons: Array[Dictionary]) -> bool:
	for button: Dictionary in buttons:
		if str(button.get("kind", "")) == EventSheetEditorToolBar.KIND_ENABLE:
			return true
	return false

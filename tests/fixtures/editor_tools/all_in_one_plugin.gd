@tool
extends EditorPlugin

const InspectorPlugin = preload("res://addons/kit/random_int_inspector.gd")

var inspector_plugin: EditorInspectorPlugin
var import_plugin: EditorImportPlugin
var export_plugin: EditorExportPlugin
var gizmo_plugin: EditorNode3DGizmoPlugin
var debugger_plugin: EditorDebuggerPlugin
var scene_menu: EditorContextMenuPlugin
var preview_generator: EditorResourcePreviewGenerator


func _enter_tree() -> void:
	inspector_plugin = InspectorPlugin.new()
	add_inspector_plugin(inspector_plugin)
	import_plugin = preload("csv_import.gd").new()
	add_import_plugin(import_plugin)
	export_plugin = preload("strip_export.gd").new()
	add_export_plugin(export_plugin)
	gizmo_plugin = preload("range_gizmo.gd").new()
	add_node_3d_gizmo_plugin(gizmo_plugin)
	debugger_plugin = preload("debugger.gd").new()
	add_debugger_plugin(debugger_plugin)
	scene_menu = preload("scene_menu.gd").new()
	add_context_menu_plugin(EditorContextMenuPlugin.CONTEXT_SLOT_SCENE_TREE, scene_menu)
	preview_generator = preload("preview.gd").new()
	EditorInterface.get_resource_previewer().add_preview_generator(preview_generator)
	add_autoload_singleton("GameState", "res://addons/kit/game_state.gd")
	add_custom_type("Waypoint", "Node2D", preload("waypoint.gd"), preload("waypoint.svg"))
	add_tool_menu_item("Build data", _build_data)
	EditorInterface.get_command_palette().add_command("Build data", "kit/build_data", _build_data, "Ctrl+Alt+B")
	resource_saved.connect(_on_resource_saved)
	scene_changed.connect(_on_scene_changed)
	main_screen_changed.connect(func(screen: String) -> void: print(screen))


func _exit_tree() -> void:
	remove_inspector_plugin(inspector_plugin)
	inspector_plugin = null
	remove_import_plugin(import_plugin)
	remove_export_plugin(export_plugin)
	remove_node_3d_gizmo_plugin(gizmo_plugin)
	remove_debugger_plugin(debugger_plugin)
	remove_context_menu_plugin(scene_menu)
	EditorInterface.get_resource_previewer().remove_preview_generator(preview_generator)
	remove_autoload_singleton("GameState")
	remove_custom_type("Waypoint")
	remove_tool_menu_item("Build data")
	EditorInterface.get_command_palette().remove_command("kit/build_data")


func _handles(object: Object) -> bool:
	return object is Node2D and object.has_meta("kit")


func _edit(object: Object) -> void:
	set_process(object != null)


func _make_visible(visible: bool) -> void:
	update_overlays()


func _get_plugin_name() -> String:
	return "Kit"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("Node", "EditorIcons")


func _has_main_screen() -> bool:
	return true


func _get_state() -> Dictionary:
	return {"zoom": 2.0}


func _set_state(state: Dictionary) -> void:
	print(state.get("zoom", 1.0))


func _save_external_data() -> void:
	ProjectSettings.save()


func _build_data() -> void:
	var dir: DirAccess = DirAccess.open("res://data")
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".csv"):
			print("Found ", file_name)
		file_name = dir.get_next()
	dir.list_dir_end()
	EditorInterface.get_resource_filesystem().scan()


func _on_resource_saved(resource: Resource) -> void:
	print("Saved ", resource.resource_path)


func _on_scene_changed(scene_root: Node) -> void:
	if scene_root:
		print(scene_root.name)

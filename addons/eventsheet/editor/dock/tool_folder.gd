# Godot EventSheets - the folder a panel or an add-on starter makes.
#
# A panel, an Inspector add-on, a right-click menu, a thumbnail maker or a debugger tab are each TWO
# things: the thing itself (a scene and the sheet on it, or the add-on's own class) and the small plugin
# that switches it on and off. They are separate files in one folder under res://addons/, joined with
# `preload`, which is how Godot's own plugin guide lays them out:
#
#   panel.gd      the person's sheet, on the root of the scene (a dock or bottom panel)
#   panel.tscn    a scene with a label and a button already in it
#   <name>.gd     the person's sheet, for an add-on (its own class)
#   plugin.gd     already written: it makes the panel or the add-on and hangs it, and takes it away again
#
# The first press of Enable plugin on the person's sheet saves it, writes the rest, and switches the
# plugin on. Every static function here is value-driven so a test asks the same questions the dock does.
@tool
class_name EventSheetToolFolder
extends RefCounted

const KIND_DOCK: String = "dock"
const KIND_BOTTOM: String = "bottom"
const KIND_INSPECTOR: String = "inspector"
const KIND_CONTEXT: String = "context"
const KIND_THUMBNAIL: String = "thumbnail"
const KIND_DEBUGGER: String = "debugger"

## The starter ids (EventSheetStarterTemplates.EDITOR_TOOL_SHAPES) that make a folder, and what kind.
const KIND_BY_STARTER: Dictionary = {
	15: KIND_DOCK, 16: KIND_BOTTOM, 18: KIND_INSPECTOR, 19: KIND_CONTEXT, 21: KIND_THUMBNAIL, 22: KIND_DEBUGGER,
}

## What a kind registers: the Godot class of the object, and the two rows that switch it on and off.
const ADD_ON_ROWS: Dictionary = {
	KIND_INSPECTOR: {"type": "EditorInspectorPlugin", "add": "AddEditorInspectorPlugin", "remove": "RemoveEditorInspectorPlugin"},
	KIND_CONTEXT: {"type": "EditorContextMenuPlugin", "add": "AddContextMenuAddOn", "remove": "RemoveContextMenuAddOn"},
	KIND_THUMBNAIL: {"type": "EditorResourcePreviewGenerator", "add": "AddThumbnailMakerAddOn", "remove": "RemoveThumbnailMakerAddOn"},
	KIND_DEBUGGER: {"type": "EditorDebuggerPlugin", "add": "AddDebuggerAddOn", "remove": "RemoveDebuggerAddOn"},
}

const PANEL_FILE: String = "panel.gd"
const PANEL_SCENE_FILE: String = "panel.tscn"
const PLUGIN_FILE: String = "plugin.gd"
const META_KEY: String = "tool_folder_kind"
const ADDONS_FOLDER: String = "res://addons"


## Marks a sheet made from a starter that makes a folder, so the first press knows what to write.
static func mark(sheet: EventSheetResource, starter_id: int) -> void:
	if sheet != null and KIND_BY_STARTER.has(starter_id):
		sheet.set_meta(META_KEY, str(KIND_BY_STARTER[starter_id]))


## The kind of folder a sheet makes, or "" when it makes none. A sheet carries its kind from the starter
## it was made from; a sheet opened from a file carries none, and its folder already has its plugin.gd.
static func kind_of(sheet: EventSheetResource) -> String:
	if sheet == null or not sheet.tool_mode:
		return ""
	if sheet.has_meta(META_KEY):
		return str(sheet.get_meta(META_KEY))
	return ""


static func is_panel(kind: String) -> bool:
	return kind == KIND_DOCK or kind == KIND_BOTTOM


## The file the person's own sheet is saved as: panel.gd for a panel, the name's own file for an add-on.
static func user_file(kind: String, stem: String) -> String:
	return PANEL_FILE if is_panel(kind) else "%s.gd" % stem


## True when `script_path` is a sheet that has a plugin.gd beside it in a plugin folder of its own - the
## sheets the panel and add-on starters make, and any other script that sits next to a plugin.
static func has_switch(script_path: String) -> bool:
	if script_path.is_empty() or script_path.get_file() == PLUGIN_FILE:
		return false
	var folder: String = script_path.get_base_dir()
	if not folder.begins_with(ADDONS_FOLDER + "/"):
		return false
	return FileAccess.file_exists(folder.path_join(PLUGIN_FILE))


## The words a folder's name reads as in an editor tab: "node_counter" -> "Node Counter".
static func title_of(folder_name: String) -> String:
	return folder_name.replace("_", " ").capitalize()


## The sheet plugin.gd is made from: one variable (the panel, or the add-on made from the person's
## script), an On plugin enabled event that makes it and hangs it, and an On plugin disabled event that
## takes it away. Built of the same rows the picker offers, so opening plugin.gd shows events.
static func switch_sheet(kind: String, folder: String, user_script: String) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "EditorPlugin"
	sheet.tool_mode = true
	var about: CommentRow = CommentRow.new()
	about.text = "The switch for %s. It is already written: it hangs what your sheet makes when the plugin is switched on, and takes it away when it is switched off. Enable plugin works from here or from your sheet." % user_script.get_file()
	sheet.events.append(about)
	var enabled: EventRow = EventRow.new()
	enabled.trigger_provider_id = "Core"
	enabled.trigger_id = "OnPluginEnabled"
	var disabled: EventRow = EventRow.new()
	disabled.trigger_provider_id = "Core"
	disabled.trigger_id = "OnPluginDisabled"
	var member: LocalVariable = LocalVariable.new()
	if is_panel(kind):
		var slot: String = "EditorDock.DOCK_SLOT_BOTTOM" if kind == KIND_BOTTOM else "EditorDock.DOCK_SLOT_LEFT_BL"
		member.name = "dock"
		member.type_name = "EditorDock"
		member.default_value = "null"
		member.expression_default = true
		enabled.actions.append(_row("MakeEditorPanel", {"dock": "dock", "title": "\"%s\"" % title_of(folder.get_file()), "slot": slot}))
		enabled.actions.append(_row("AddSceneToPanel", {"dock": "dock", "scene": "\"%s\"" % folder.path_join(PANEL_SCENE_FILE)}))
		enabled.actions.append(_row("AddEditorPanel", {"dock": "dock"}))
		disabled.actions.append(_row("RemoveEditorPanel", {"dock": "dock"}))
	else:
		var rows: Dictionary = ADD_ON_ROWS.get(kind, {})
		member.name = user_script.get_file().get_basename()
		member.type_name = str(rows.get("type", "Object"))
		member.default_value = "preload(\"%s\").new()" % user_script
		member.expression_default = true
		enabled.actions.append(_row(str(rows.get("add", "")), {"plugin": member.name}))
		disabled.actions.append(_row(str(rows.get("remove", "")), {"plugin": member.name}))
	sheet.events.append(member)
	sheet.events.append(enabled)
	sheet.events.append(disabled)
	return sheet


static func _row(ace_id: String, params: Dictionary) -> ACEAction:
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = ace_id
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor("Core", ace_id)
	action.codegen_template = descriptor.codegen_template if descriptor != null else ""
	action.params = params
	return action


## The scene a panel shows until the person redraws it: a column with a label and a button, named so the
## sheet's own events can reach them, and the person's script on its root. `words` can rename the pieces
## ({handler, label, button, button_text, first_text}) for a panel that is not the starter's counter.
static func panel_scene(folder: String, user_script: String, words: Dictionary = {}) -> PackedScene:
	var root: VBoxContainer = VBoxContainer.new()
	root.name = title_of(folder.get_file()).replace(" ", "")
	var script: Script = load(user_script) as Script
	if script != null:
		root.set_script(script)
	var label: Label = Label.new()
	label.name = str(words.get("label", "CountLabel"))
	label.text = str(words.get("first_text", "Press the button."))
	root.add_child(label)
	label.owner = root
	var button: Button = Button.new()
	button.name = str(words.get("button", "CountButton"))
	button.text = str(words.get("button_text", "Count nodes"))
	root.add_child(button)
	button.owner = root
	# The press is wired in the scene, to the function the person's sheet starts with.
	if script != null:
		button.connect("pressed", Callable(root, str(words.get("handler", "_on_count_pressed"))), Object.CONNECT_PERSIST)
	var packed: PackedScene = PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


## Writes what sits beside the person's sheet: plugin.gd for every kind, and panel.tscn for a panel. The
## person's own file has been saved already. Returns "" when all went well, else what went wrong in words.
static func write_companions(kind: String, user_script: String) -> String:
	var folder: String = user_script.get_base_dir()
	var written: Dictionary = EventSheetCompiler.compile(switch_sheet(kind, folder, user_script), folder.path_join(PLUGIN_FILE), true, true, true)
	if not bool(written.get("success", false)):
		return EventSheetL10n.translate("Couldn't write plugin.gd in %s.") % folder
	if is_panel(kind):
		var saved: int = ResourceSaver.save(panel_scene(folder, user_script), folder.path_join(PANEL_SCENE_FILE))
		if saved != OK:
			return EventSheetL10n.translate("Couldn't write panel.tscn in %s.") % folder
	return ""

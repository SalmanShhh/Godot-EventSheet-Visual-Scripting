@tool
extends RefCounted

# The rows that build a panel the way Godot 4.6 builds one (an EditorDock holding a scene) and the rows
# that switch an add-on on and off: they write the plain lines, a plugin written with them opens as the
# same rows and saves back byte for byte, and the older dock rows stay in old sheets but leave the picker.

const SUPPORT := preload("res://tests/support.gd")
const P := "editor_panel_rows_test"


static func _action(ace_id: String, params: Dictionary) -> ACEAction:
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor("Core", ace_id)
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = ace_id
	action.codegen_template = descriptor.codegen_template
	action.params = params
	return action


static func _plugin_sheet() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "EditorPlugin"
	sheet.tool_mode = true
	var member: RawCodeRow = RawCodeRow.new()
	member.code = "var _panel: EditorDock = null"
	sheet.events.append(member)
	var enabled: EventRow = EventRow.new()
	enabled.trigger_provider_id = "Core"
	enabled.trigger_id = "OnPluginEnabled"
	enabled.actions.append(_action("MakeEditorPanel", {"dock": "_panel", "title": "\"Node Counter\"", "slot": "EditorDock.DOCK_SLOT_BOTTOM"}))
	enabled.actions.append(_action("AddSceneToPanel", {"dock": "_panel", "scene": "\"res://addons/node_counter/panel.tscn\""}))
	enabled.actions.append(_action("AddEditorPanel", {"dock": "_panel"}))
	enabled.actions.append(_action("AddLabelControl", {"name": "label", "parent": "_panel", "text": "\"Hi\""}))
	enabled.actions.append(_action("AddButtonControl", {"name": "build", "parent": "_panel", "text": "\"Build\""}))
	enabled.actions.append(_action("AddTextBoxControl", {"name": "level_name", "parent": "_panel", "text": "\"Level name\""}))
	enabled.actions.append(_action("AddTickControl", {"name": "mirrored", "parent": "_panel", "text": "\"Mirrored\""}))
	enabled.actions.append(_action("AddSliderControl", {"name": "size", "parent": "_panel", "low": "1", "high": "64"}))
	enabled.actions.append(_action("AddContextMenuAddOn", {"plugin": "_menu"}))
	enabled.actions.append(_action("AddDebuggerAddOn", {"plugin": "_debugger"}))
	enabled.actions.append(_action("AddImporterAddOn", {"plugin": "_importer"}))
	enabled.actions.append(_action("AddExportHookAddOn", {"plugin": "_hook"}))
	enabled.actions.append(_action("AddThumbnailMakerAddOn", {"plugin": "_thumbs"}))
	sheet.events.append(enabled)
	var disabled: EventRow = EventRow.new()
	disabled.trigger_provider_id = "Core"
	disabled.trigger_id = "OnPluginDisabled"
	disabled.actions.append(_action("RemoveEditorPanel", {"dock": "_panel"}))
	disabled.actions.append(_action("RemoveContextMenuAddOn", {"plugin": "_menu"}))
	disabled.actions.append(_action("RemoveDebuggerAddOn", {"plugin": "_debugger"}))
	disabled.actions.append(_action("RemoveImporterAddOn", {"plugin": "_importer"}))
	disabled.actions.append(_action("RemoveExportHookAddOn", {"plugin": "_hook"}))
	disabled.actions.append(_action("RemoveThumbnailMakerAddOn", {"plugin": "_thumbs"}))
	sheet.events.append(disabled)
	return sheet


static func run() -> bool:
	var source: String = SUPPORT.compile_output(_plugin_sheet())
	var again: String = SUPPORT.reemit(source, SUPPORT.own_path("editor_panel_rows.gd"))
	var back: EventSheetResource = SUPPORT.reopen(source, true, SUPPORT.own_path("editor_panel_rows.gd"))
	var lifted: PackedStringArray = PackedStringArray()
	var code_rows: int = 0
	for entry: Variant in back.events:
		if entry is RawCodeRow and not str((entry as RawCodeRow).code).strip_edges().begins_with("@tool") \
				and not str((entry as RawCodeRow).code).strip_edges().begins_with("var _panel"):
			code_rows += 1
		if entry is EventRow:
			for action: Variant in (entry as EventRow).actions:
				if action is ACEAction:
					lifted.append(str((action as ACEAction).ace_id))
				else:
					code_rows += 1
	var dock_old: ACEDescriptor = ACERegistry.find_descriptor("Core", "AddEditorDock")
	var bottom_old: ACEDescriptor = ACERegistry.find_descriptor("Core", "AddBottomPanel")
	return SUPPORT.pins(P, [
		["a plugin written with the panel and add-on rows saves back byte for byte", again, source],
		["the panel is an EditorDock with a title and a slot", source.contains("\t_panel = EditorDock.new()\n\t_panel.title = \"Node Counter\"\n\t_panel.default_slot = EditorDock.DOCK_SLOT_BOTTOM\n"), true],
		["the scene is hung with preload and instantiate", source.contains("_panel.add_child(preload(\"res://addons/node_counter/panel.tscn\").instantiate())"), true],
		["Add Panel and Remove Panel are Godot's add_dock and remove_dock", source.contains("\tadd_dock(_panel)\n") and source.contains("\tremove_dock(_panel)\n\t_panel.queue_free()\n"), true],
		["every row reads back as the row that wrote it", ",".join(lifted),
			"MakeEditorPanel,AddSceneToPanel,AddEditorPanel,AddLabelControl,AddButtonControl,AddTextBoxControl,AddTickControl,AddSliderControl,AddContextMenuAddOn,AddDebuggerAddOn,AddImporterAddOn,AddExportHookAddOn,AddThumbnailMakerAddOn,RemoveEditorPanel,RemoveContextMenuAddOn,RemoveDebuggerAddOn,RemoveImporterAddOn,RemoveExportHookAddOn,RemoveThumbnailMakerAddOn"],
		["and nothing is left as a code row", code_rows, 0],
		["the old dock row keeps its template", dock_old.codegen_template, "add_control_to_dock({slot}, {control})"],
		["the old dock row leaves the picker", dock_old.is_deprecated, true],
		["and points at the new one", dock_old.replacement_ace_id, "Core::AddEditorPanel"],
		["the old bottom panel row leaves the picker too", bottom_old.is_deprecated, true],
		["the new panel rows are in the picker", ACERegistry.find_descriptor("Core", "AddEditorPanel").is_deprecated, false],
	])

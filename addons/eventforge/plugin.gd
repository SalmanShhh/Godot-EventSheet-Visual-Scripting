# EventForge - Plugin entry point
# Registers the EventForge editor plugin and runtime bridge autoload.
@tool
class_name EventForgePlugin
extends EditorPlugin

## The autoload older versions wrote into project.godot. Nothing adds it any more; a project that
## still has it loses it once (see _remove_old_bridge_autoload).
const BRIDGE_NAME: String = "EventForgeBridge"
const BRIDGE_PATH: String = "res://addons/eventforge/runtime/eventforge_bridge.gd"
const EVENT_SHEET_EDITOR_PATH: String = "res://addons/eventforge/editor/event_sheet_editor.gd"
const MAIN_SCREEN_ROOT_NAME: String = "EventSheetWorkspace"
const PLUGIN_ICON_PATH: String = "res://addons/eventsheet/icons/eventsheet.svg"
const KNOWN_SHEETS_PATH: String = "res://addons/eventforge/known_sheets.gd"
## Keeps the pack icons and the picker's section icons in the editor's icon colours (loaded by path).
const INSPECTOR_THEME_PATH: String = "res://addons/eventsheet/editor/inspector/theme_follow.gd"
const PACK_ICON_IMPORTS_PATH: String = "res://addons/eventforge/editor/pack_icon_imports.gd"
## A theme's light colours, loaded when the workspace is built (see _ensure_editor).
const LIGHT_COLORS_PATH: String = "res://addons/eventsheet/theme/light_colors.gd"
## The way to the EventSheet and Script screens, which differs from Godot 4.8 (loaded by path).
const WORKSPACE_DOOR_PATH: String = "res://addons/eventforge/editor/workspace_door.gd"
## The one ink the plugin icon is drawn in: the light grey Godot draws its own plain icons in on the
## dark theme. At load it is swapped for the editor's own icon colour, so the icon turns dark grey on
## a light theme the way its neighbours do.
const PLUGIN_ICON_INK: String = "#E0E0E0"
## A plain one-ink editor icon, read for the colour the editor draws such icons in right now.
const EDITOR_INK_SAMPLE_ICON: String = "Node"
## How long after a theme notification the plugin icon is checked (see _schedule_plugin_icon_refresh).
const PLUGIN_ICON_REFRESH_DELAY_SEC: float = 0.5
const SETTINGS_HOVER_PATH: String = "res://addons/eventforge/editor/settings_hover_plugin.gd"
## The first read of the project's scene indexes, made on a worker thread once the editor is quiet (loaded by
## path), and how long after the editor's last filesystem change that is started.
const SCENE_INDEX_PREP_PATH: String = "res://addons/eventforge/importer/scene_index_prep.gd"
const SCENE_INDEX_IDLE_DELAY_SEC: float = 2.0

# Cold-path helpers load BY PATH, not by class name: naming a global class in any function body
# (or a var type) makes its whole dependency subtree - the importer, the compiler, the registry -
# compile the moment THIS script loads, i.e. at every editor boot. load() at the call site defers
# each subtree to its first actual use and caches it from then on, so enabling the plugin (and
# opening any project that has it installed) stays near-instant.
const WORKFLOW_PATH: String = "res://addons/eventforge/editor/workflow_entry_points.gd"
const SCRIPT_ROWS_FLOW_PATH: String = "res://addons/eventsheet/editor/dock/script_rows_flow.gd"
const PROJECT_DOCTOR_PATH: String = "res://addons/eventforge/project_doctor.gd"
const STARTER_TEMPLATES_PATH: String = "res://addons/eventsheet/editor/dock/starter_templates.gd"
const NEW_SHEET_DIALOG_PATH: String = "res://addons/eventsheet/editor/new_sheet_dialog.gd"
const NEW_TOOL_DIALOG_PATH: String = "res://addons/eventsheet/editor/new_tool_dialog.gd"
const CONNECT_SIGNAL_DIALOG_PATH: String = "res://addons/eventsheet/editor/connect_signal_dialog.gd"
const ATTACH_AND_RUN_PATH: String = "res://addons/eventsheet/editor/attach_and_run.gd"
const ACE_PARAM_INSPECTOR_PATH: String = "res://addons/eventsheet/editor/inspector/ace_param_inspector_plugin.gd"
const FUNCTION_FIELDS_INSPECTOR_PATH: String = "res://addons/eventsheet/editor/inspector/function_inspector_plugin.gd"
const SHAPE_LINK_INSPECTOR_PATH: String = "res://addons/eventsheet/editor/inspector/shape_link_inspector_plugin.gd"
const DRAWING_PREFAB_INSPECTOR_PATH: String = "res://addons/eventsheet/editor/inspector/drawing_prefab_inspector_plugin.gd"
const DRAWING_PREFAB_PREVIEW_GEN_PATH: String = "res://addons/eventsheet/editor/inspector/drawing_prefab_preview_generator.gd"
const INSPECTOR_HANDLES_PATH: String = "res://addons/eventsheet/editor/inspector/handle_plugin.gd"
const FEEDBACK_PLAYER_INSPECTOR_PATH: String = "res://addons/eventsheet/editor/inspector/feedback_player_inspector_plugin.gd"
const FEEDBACK_CARD_SCHEMA_PATH: String = "res://addons/eventsheet/editor/inspector/feedback_card_schema.gd"
## The helper behind the Juice Player's play buttons, asked before a save only if it was ever loaded.
const JUICE_PREVIEW_PATH: String = "res://addons/eventsheet/editor/inspector/juice_preview.gd"
## The name the Juice Player's export marker asks its card vocabulary for. Spelled here as a
## literal rather than read off the schema file: naming that class would compile it, and the ACE
## reflection behind it, into every editor boot to register one callable.
const FEEDBACK_CARD_SCHEMA_NAME: String = "feedback_steps"
## The parameter HINT the Juice Player's step parameters carry, the field that answers it, and
## the paragraph the params dialog's help strip says about that field. The paragraph is spelled here
## rather than on the field so registering it costs no load at boot - the field is only fetched the
## first time a row with a step in it is opened.
const FEEDBACK_STEP_HINT: String = "feedback_step"
## The three extension registries, reached BY PATH. The public `EventSheets` API writes to the same
## dictionaries, but naming that class here would compile the compiler, the importer, the Doctor and
## the viewport into every editor start - which is what it did, turning a ~330 ms boot closure into
## ~19,000 ms. The store names nothing, so registering through it costs a parse of a few lines.
const EXTENSION_REGISTRIES_PATH: String = "res://addons/eventsheet/api/extension_registries.gd"
const FEEDBACK_STEP_FIELD_PATH: String = "res://addons/eventsheet/editor/inspector/feedback_step_field.gd"
const FEEDBACK_STEP_HELP: String = "The juice card itself. Press Card to fill it in as the card the Juice Player's list unfolds in the Inspector - the same kinds, the same fields, the same keys. The box holds what the row will emit, so an expression can be typed straight into it instead."
const DRAWING_CANVAS_GIZMO_PATH: String = "res://addons/eventsheet/editor/drawing_canvas_gizmo.gd"
const DRAWING_PREFAB_GIZMO_PATH: String = "res://addons/eventsheet/editor/drawing_prefab_gizmo.gd"
const DRAWING_PREFAB_3D_GIZMO_PATH: String = "res://addons/eventsheet/editor/drawing_prefab_3d_gizmo.gd"
const BEHAVIOR_GIZMOS_PATH: String = "res://addons/eventsheet/editor/behavior_gizmos.gd"
const SCENE_EVENTS_OVERLAY_PATH: String = "res://addons/eventsheet/editor/scene_events_overlay.gd"
const EXPORT_TOOLS_PLUGIN_PATH: String = "res://addons/eventforge/editor/export_tools_plugin.gd"
const IMPORT_TOOLS_PLUGIN_PATH: String = "res://addons/eventforge/editor/import_tools_plugin.gd"
const DOC_DOCK_PATH: String = "res://addons/eventsheet/editor/docs/doc_dock.gd"
## What answers Godot's two questions about sheets with edits not saved yet. Loaded by path only when
## Godot asks, so an editor start that never asks never compiles it.
const UNSAVED_SHEETS_PATH: String = "res://addons/eventsheet/editor/dock/unsaved_sheets.gd"
## Keeps unsaved sheets when the workspace goes away and offers them at the next start. Loaded by path.
const RECOVERY_PATH: String = "res://addons/eventsheet/editor/dock/recovery.gd"

var _event_sheet_editor: Control = null
## Godot 4.8 and later only: the main-screen dock the workspace lives in. Added empty at boot, so the tab
## is there while the workspace itself is still built on first use. Null on the older versions.
var _workspace_dock: EditorDock = null
## A plugin icon check is waiting on its timer (see _schedule_plugin_icon_refresh).
var _plugin_icon_refresh_pending: bool = false
## A start of the idle read of the scene indexes is waiting on its timer (see _schedule_scene_index_read).
var _scene_index_read_pending: bool = false
## The editor's icon ink when the plugin entered the tree, and whether the imported icons were held up
## against it yet. Imports are only redone for the ink this editor start began with (see icon_import_due).
var _icon_ink_at_start: Color = Color(0.0, 0.0, 0.0, 0.0)
var _icon_import_checked: bool = false
## Held from the moment the workspace is built, so no theme switch has to compile it.
var _light_colors_script: Script = null
var _export_integrity_plugin: EditorExportPlugin = null
# The On Project Export bake step. Loaded by path (it has no class_name on purpose, so registering it
# never widens the boot compile) and typed as the engine base class.
var _export_tools_plugin: EditorExportPlugin = null
# The On File Imported hook. Same reasoning as the bake step above: loaded by path, no class_name, so
# registering it never widens the boot compile. Typed as Object because it is a plain RefCounted that
# only listens to the editor's reimport signal.
var _import_tools_plugin: Object = null
var _live_values_debugger: EventSheetLiveValuesDebugger = null
# Typed loosely on purpose (see the path consts above): their concrete class names must not
# appear in this file, or their subtrees join the boot compile.
var _ace_param_inspector_plugin: EditorInspectorPlugin = null
var _function_fields_plugin: EditorInspectorPlugin = null
# The "Shape <Class>…" link at the top of the Inspector, registered once the workspace is built.
var _shape_link_plugin: EditorInspectorPlugin = null
var _attribute_drawers_plugin: EventSheetAttributeDrawers = null
# Loosely typed on purpose (boot-lazy): loaded by path in _enter_tree so their subtrees stay off the boot compile.
var _drawing_prefab_inspector: EditorInspectorPlugin = null
var _drawing_prefab_preview_gen: EditorResourcePreviewGenerator = null
var _feedback_player_inspector: EditorInspectorPlugin = null
# Viewport handles for any script whose decor declares them (loaded by path). It draws and drags in
# the 2D viewport through this plugin's canvas forwarding, and in 3D through a gizmo plugin of its own.
var _inspector_handles: RefCounted = null
# Selection-driven 2D gizmo: previews a selected DrawingCanvas's preview_prefab at the host (loaded by path).
var _drawing_canvas_gizmo: RefCounted = null
# Selection-driven prefab gizmos: preview a referenced DrawingPrefabResource in the 2D / 3D viewport (loaded by path).
var _drawing_prefab_gizmo: RefCounted = null
var _drawing_prefab_3d_gizmo: RefCounted = null
# Selection-driven behavior gizmos: a selected node's behaviors draw their editor_gizmo_draw overlays (loaded by path).
var _behavior_gizmos: RefCounted = null
## The events overlay (Scene dock + 2D editor badges). Inert until the setting turns it on.
var _scene_events_overlay: RefCounted = null
var _sheet_edit_button_plugin: EventSheetEditButtonPlugin = null
# The Project Settings hover for the plugin's own settings (loaded by path, no class_name).
var _settings_hover_plugin: EditorInspectorPlugin = null
# The plugin icon in the editor's own ink, and that ink: made again when the editor's ink changes (a
# switch between a dark and a light editor theme, which Godot makes without a restart).
var _plugin_icon: Texture2D = null
var _plugin_icon_ink: Color = Color(0.0, 0.0, 0.0, 0.0)
var _context_menus: Array[EventSheetContextMenu] = []
var _new_sheet_dialog: RefCounted = null
var _new_tool_dialog: RefCounted = null
var _new_tool_directory: String = "res://"
var _connect_signal_dialog: RefCounted = null
# The docked documentation surface. add_dock takes an INSTANCE, so this node is constructed at every
# boot - which is why it is loaded BY PATH (its class name must not appear here) and why it builds
# nothing but itself until the reader first opens it.
var _doc_dock: EditorDock = null


## Returns the display name of the plugin.
func _get_plugin_name() -> String:
	return "EventSheet"


## EventSheet is exposed as a dedicated main editor workspace. From Godot 4.8 the editor makes a tab for
## this only when the screen is added while the plugin enters the tree, which a workspace built on first
## use never is, so there the plugin adds a dock of its own instead (see _add_workspace_dock).
func _has_main_screen() -> bool:
	return not load(WORKSPACE_DOOR_PATH).main_screens_are_docks()


## Returns the icon shown in the top editor workspace strip: one event (a frame cut in two, a
## trigger arrow on the condition side, two action bars on the other) drawn in one ink like the 2D,
## 3D and Script buttons beside it. The svg is read as text and its ink swapped for the editor's own
## icon colour before it is rasterised, because Godot recolours its own icons for a light theme but
## not a plugin's. Falls back to the imported texture, then to the Node icon.
##
## The very first time a project opens with the plugin in it, the editor asks for this icon before its
## first import has reached the svg, and a load() then printed "Failed loading resource" into the
## Output panel. Asking whether the imported texture exists first makes that one boot use the fallback.
##
## The editor asks again for every main-screen icon when its theme changes, so the icon is inked again
## whenever the editor's ink is not the one it was made in.
func _get_plugin_icon() -> Texture2D:
	var ink: Color = editor_icon_ink(get_editor_interface().get_editor_theme())
	if icon_needs_inking(_plugin_icon, _plugin_icon_ink, ink):
		_plugin_icon_ink = ink
		_plugin_icon = inked_svg_texture(FileAccess.get_file_as_string(PLUGIN_ICON_PATH),
				ink, get_editor_interface().get_editor_scale())
	if _plugin_icon != null:
		return _plugin_icon
	if ResourceLoader.exists(PLUGIN_ICON_PATH):
		var icon: Resource = load(PLUGIN_ICON_PATH)
		if icon is Texture2D:
			return icon
	return get_editor_interface().get_editor_theme().get_icon("Node", "EditorIcons")


## True when the icon has to be made (again): there is none yet, or it was inked in another colour
## than the editor draws its icons in now.
static func icon_needs_inking(icon: Texture2D, made_in: Color, ink: Color) -> bool:
	return icon == null or not made_in.is_equal_approx(ink)


## The svg text with the plugin icon's ink swapped for `ink` (either spelling of the hex).
static func inked_svg(svg_text: String, ink: Color) -> String:
	var hex: String = "#" + ink.to_html(false).to_upper()
	return svg_text.replace(PLUGIN_ICON_INK, hex).replace(PLUGIN_ICON_INK.to_lower(), hex)


## The plugin svg rasterised in `ink` at `scale`, or null when the text is not a drawable svg.
static func inked_svg_texture(svg_text: String, ink: Color, scale: float) -> Texture2D:
	if svg_text.is_empty():
		return null
	var image: Image = Image.new()
	if image.load_svg_from_string(inked_svg(svg_text, ink), maxf(scale, 0.25)) != OK:
		return null
	return ImageTexture.create_from_image(image)


## Reimports the plugin svg when its imported texture is not in the editor's icon ink (the editor
## theme was changed between dark and light since it was imported). Waits for the first scan to finish,
## because a reimport asked for during a scan is dropped. One 16 px read per editor start otherwise.
##
## Only at an editor start. A reimport asked for after a theme switch of the running editor froze or
## closed Godot 4.7 and 4.8, so the sheet, pack and section icons keep their old colour until the next
## start; the icon of the EventSheet tab is redrawn at once (see _refresh_workspace_dock_icon).
func _refresh_plugin_icon_import() -> void:
	var file_system: EditorFileSystem = get_editor_interface().get_resource_filesystem()
	if file_system == null or not ResourceLoader.exists(PLUGIN_ICON_PATH):
		return
	var ink: Color = editor_icon_ink(get_editor_interface().get_editor_theme())
	# Once the running editor has drawn in another ink, nothing is redone until the next start, even
	# after a switch back.
	if not ink.is_equal_approx(_icon_ink_at_start):
		_icon_import_checked = true
	if file_system.is_scanning():
		if not file_system.filesystem_changed.is_connected(_refresh_plugin_icon_import):
			file_system.filesystem_changed.connect(_refresh_plugin_icon_import, CONNECT_ONE_SHOT)
		return
	var pack_icons: GDScript = load(PACK_ICON_IMPORTS_PATH)
	# A pack whose import has the flag off gets it on and is imported again; a worker reads the disk, not this frame.
	pack_icons.follow_in_background(file_system)
	var to_import: PackedStringArray = PackedStringArray()
	# Once, found in the ink or not (a reimport an importer told not to follow the editor's colours
	# did not land in it is not asked again either), so a save does not read the icon's pixels back.
	if icon_import_due(_icon_import_checked, _icon_ink_at_start, ink):
		var imported: Texture2D = load(PLUGIN_ICON_PATH) as Texture2D
		_icon_import_checked = imported != null
		if imported != null and not is_in_ink(imported, ink):
			# The theme was changed since the colours were baked: the pack and section icons are baked
			# the same way, so they come with the plugin's own.
			to_import = pack_icons.all_icon_paths()
			to_import.append(PLUGIN_ICON_PATH)
	if not to_import.is_empty():
		file_system.reimport_files(to_import)


## True while the imported icons may still be redone: they have not been looked at yet and the editor
## still draws in the ink it started with.
static func icon_import_due(checked: bool, ink_at_start: Color, ink: Color) -> bool:
	return not checked and ink.is_equal_approx(ink_at_start)


func _on_editor_theme_changed() -> void:
	_schedule_plugin_icon_refresh()


## The dock keeps the icon it was given, where the older editors asked for it again after a theme change.
## The texture it holds is redrawn where it is: handing the dock another one while the editor is still
## repainting itself in the new theme closed Godot 4.8 outright.
func _refresh_workspace_dock_icon() -> void:
	if _workspace_dock == null:
		return
	var held: ImageTexture = _workspace_dock.dock_icon as ImageTexture
	var current: Texture2D = _get_plugin_icon()
	if held != null and current != null and held != current:
		held.set_image(current.get_image())


## A change to the project's files: what the idle read holds (or is reading) may be from before it, so it is
## dropped, and read again once the files settle.
func _on_files_changed_for_scene_index() -> void:
	if ResourceLoader.has_cached(SCENE_INDEX_PREP_PATH):
		load(SCENE_INDEX_PREP_PATH).invalidate()
	_schedule_scene_index_read()


## One start a little after the editor's files settle, folded from a burst of changes into the one timer.
func _schedule_scene_index_read() -> void:
	if _scene_index_read_pending or not is_inside_tree():
		return
	_scene_index_read_pending = true
	get_tree().create_timer(SCENE_INDEX_IDLE_DELAY_SEC).timeout.connect(_on_scene_index_read_due)


## Reads the project's scenes on a worker thread - unless the editor is still scanning, or an earlier read is
## still going (it is looked at again later). What a read holds is dropped by any change, so the next quiet
## moment reads again.
func _on_scene_index_read_due() -> void:
	_scene_index_read_pending = false
	if not is_inside_tree():
		return
	var file_system: EditorFileSystem = get_editor_interface().get_resource_filesystem()
	if file_system == null:
		return
	var prep: GDScript = load(SCENE_INDEX_PREP_PATH)
	if file_system.is_scanning() or prep.running():
		_schedule_scene_index_read()
		return
	prep.start()


## One check a little after the editor's theme settles, never a deferred call. A switch of the theme
## sends the base control a burst of theme notifications, and a reimport opens a progress dialog, which
## the editor refuses while it flushes deferred calls: each call of the burst raised that error, and
## the editor could close outright partway through repainting itself in the new theme. A timer fires
## from the frame, after the burst, and the flag folds the burst into one check.
func _schedule_plugin_icon_refresh() -> void:
	if _plugin_icon_refresh_pending or not is_inside_tree():
		return
	_plugin_icon_refresh_pending = true
	get_tree().create_timer(PLUGIN_ICON_REFRESH_DELAY_SEC).timeout.connect(_on_plugin_icon_refresh_due)


## The flag stays up through the check: a reimport runs frames of its own, and a timer that fired in one
## of them started a second reimport inside the first, which the editor refuses. And it waits for the next
## frame to begin: Godot goes through its list of timers while it calls this, the frames of the reimport
## go through the same list and drop the timer, and the editor closed on the memory it had given back.
func _on_plugin_icon_refresh_due() -> void:
	if is_inside_tree():
		await get_tree().process_frame
	if is_inside_tree():
		_refresh_plugin_icon_import()
		_refresh_workspace_dock_icon()
		load(INSPECTOR_THEME_PATH).call("follow", get_editor_interface().get_inspector(), get_editor_interface().get_editor_theme())
	_plugin_icon_refresh_pending = false


## True when the most opaque pixel of `texture` is `ink`, give or take rounding (2/255 per channel).
static func is_in_ink(texture: Texture2D, ink: Color) -> bool:
	var drawn: Color = most_opaque_colour(texture.get_image() if texture != null else null)
	return absf(drawn.r - ink.r) <= 2.0 / 255.0 and absf(drawn.g - ink.g) <= 2.0 / 255.0 \
			and absf(drawn.b - ink.b) <= 2.0 / 255.0


## The colour of the most opaque pixel of `image` (opaque black when there is none).
static func most_opaque_colour(image: Image) -> Color:
	var colour: Color = Color.BLACK
	if image == null:
		return colour
	if image.is_compressed():
		image.decompress()
	var best_alpha: float = 0.0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a > best_alpha:
				best_alpha = pixel.a
				colour = Color(pixel.r, pixel.g, pixel.b)
	return colour


## The colour the editor draws its plain one-ink icons in under `theme`: the most opaque pixel of a
## sample icon that Godot draws in #E0E0E0 and recolours for a light theme. #E0E0E0 when there is
## no theme to ask.
static func editor_icon_ink(theme: Theme) -> Color:
	var ink: Color = Color(PLUGIN_ICON_INK)
	if theme == null or not theme.has_icon(EDITOR_INK_SAMPLE_ICON, "EditorIcons"):
		return ink
	var image: Image = theme.get_icon(EDITOR_INK_SAMPLE_ICON, "EditorIcons").get_image()
	return ink if image == null else most_opaque_colour(image)


## Godot 4.8 and later: the EventSheet tab. One bare dock, holding nothing until it is first shown; the
## slot and layout numbers and the two properties are asked for by name, which older parsers allow.
func _add_workspace_dock() -> void:
	_workspace_dock = EditorDock.new()
	_workspace_dock.title = _get_plugin_name()
	_workspace_dock.layout_key = _get_plugin_name()
	_workspace_dock.dock_icon = _get_plugin_icon()
	_workspace_dock.set("default_slot", ClassDB.class_get_integer_constant("EditorDock", "DOCK_SLOT_MAIN_SCREEN"))
	_workspace_dock.set("available_layouts", load(WORKSPACE_DOOR_PATH).workspace_layouts())
	_workspace_dock.visibility_changed.connect(_on_workspace_dock_visibility_changed)
	call("add_dock", _workspace_dock)


## The tab was chosen (or a saved layout chose it at start). The build waits for the frame to end, since
## the layout is still loading at that point; the guard is asked again when it runs. Another door may have
## built the workspace without showing the tab, and a window made from it then still needs its room.
func _on_workspace_dock_visibility_changed() -> void:
	if _workspace_dock.is_visible_in_tree():
		_build_workspace_if_shown.call_deferred()


func _build_workspace_if_shown() -> void:
	if _workspace_dock != null and _workspace_dock.is_visible_in_tree():
		_ensure_editor()
		load(WORKSPACE_DOOR_PATH).give_floating_window_room(_workspace_dock)


## Builds the workspace if nothing has yet, then brings its screen forward.
func _show_workspace() -> void:
	_ensure_editor()
	load(WORKSPACE_DOOR_PATH).show_screen(_get_plugin_name())
	# Bringing a dock forward leaves the keys on the strip of main screen tabs, where an arrow key would
	# move along the tabs instead of the sheet's rows.
	if _workspace_dock != null:
		_give_the_sheet_the_keys.call_deferred()


func _give_the_sheet_the_keys() -> void:
	if _event_sheet_editor == null:
		return
	var view: Control = _event_sheet_editor.get("_viewport") as Control
	if view != null and view.is_visible_in_tree():
		view.grab_focus()


## Controls visibility for the workspace surface when selected in top tabs. Selecting the tab is
## the primary lazy trigger: build the editor on first show, then reveal it. With a dock the tab owns
## the workspace's visibility: Godot 4.8 calls this for the object being edited, not for the tab, and
## hiding here would blank the open tab as soon as another resource was inspected.
func _make_visible(visible: bool) -> void:
	if _workspace_dock != null:
		return
	if visible:
		_ensure_editor()
	if _event_sheet_editor != null:
		_event_sheet_editor.visible = visible


## Godot asks this when the editor quits, when the project is reloaded or closed, and the sentence it
## returns is printed in Godot's own "save changes?" dialog. It names each event sheet with edits that
## are not saved yet. Godot passes the path of the scene when ONE scene tab is closed, and an empty
## string when the editor quits or the project closes: a scene is answered with the sheets that belong
## to it, an empty one with all of them. The editor workspace is built only when somebody opens it, so
## before that there is nothing to name.
func _get_unsaved_status(for_scene: String) -> String:
	if _event_sheet_editor == null:
		return ""
	return str(load(UNSAVED_SHEETS_PATH).status_text(_event_sheet_editor, for_scene))


## Godot calls this on Save All, before running the project (when it saves first) and on Save & Quit.
## Every sheet with unsaved edits is saved the way its own Save button saves it; one that cannot be
## written is named in the Output panel and on the sheet's status line instead of being skipped.
func _save_external_data() -> void:
	_put_previews_back()
	if _event_sheet_editor == null:
		return
	load(UNSAVED_SHEETS_PATH).save_dirty_tabs(_event_sheet_editor)


## Godot calls this before it saves or runs a scene. A Juice Player's preview in the Inspector may be
## in the middle of moving the object it plays on, so everything it moved is put back first and the
## saved scene never holds half a preview. It is also the last moment before Godot writes the resources it
## holds as edited, so a .tres sheet it must not write over is taken out of that.
func _apply_changes() -> void:
	_put_previews_back()
	if _event_sheet_editor != null:
		_event_sheet_editor._external_watcher.before_godot_saves()


## Stops every live Juice Player preview and restores what it moved. Only if the preview helper was ever
## loaded: a session that never played a list pays nothing for it.
func _put_previews_back() -> void:
	if ResourceLoader.has_cached(JUICE_PREVIEW_PATH):
		load(JUICE_PREVIEW_PATH).call("restore_all")


## Connects (or disconnects) the FileSystem dock's tree and file list clicks. Only a left click does
## anything, so walking the list with the arrow keys never pulls the editor away from its screen.
func _watch_file_system_clicks(on: bool) -> void:
	var file_system_dock: FileSystemDock = get_editor_interface().get_file_system_dock()
	if file_system_dock == null:
		return
	# A script the plugin knows is a sheet stays known through a rename, a move or a delete in the FileSystem dock.
	for pair: Array in [[file_system_dock.files_moved, _on_sheet_file_moved], [file_system_dock.folder_moved, _on_sheet_folder_moved],
			[file_system_dock.file_removed, _on_sheet_file_removed], [file_system_dock.folder_removed, _on_sheet_folder_removed]]:
		var moved: Signal = pair[0]
		if on and not moved.is_connected(pair[1]):
			moved.connect(pair[1])
		elif not on and moved.is_connected(pair[1]):
			moved.disconnect(pair[1])
	for tree: Node in file_system_dock.find_children("*", "Tree", true, false):
		var clicked: Signal = (tree as Tree).item_mouse_selected
		if on and not clicked.is_connected(_on_file_system_tree_clicked):
			clicked.connect(_on_file_system_tree_clicked)
		elif not on and clicked.is_connected(_on_file_system_tree_clicked):
			clicked.disconnect(_on_file_system_tree_clicked)
	for list: Node in file_system_dock.find_children("*", "ItemList", true, false):
		var clicked: Signal = (list as ItemList).item_clicked
		if on and not clicked.is_connected(_on_file_system_list_clicked):
			clicked.connect(_on_file_system_list_clicked)
		elif not on and clicked.is_connected(_on_file_system_list_clicked):
			clicked.disconnect(_on_file_system_list_clicked)


func _on_sheet_file_moved(old_file: String, new_file: String) -> void:
	load(KNOWN_SHEETS_PATH).note_moved(old_file, new_file)


func _on_sheet_folder_moved(old_folder: String, new_folder: String) -> void:
	load(KNOWN_SHEETS_PATH).note_folder_moved(old_folder, new_folder)


func _on_sheet_file_removed(file: String) -> void:
	load(KNOWN_SHEETS_PATH).note_removed(file)


func _on_sheet_folder_removed(folder: String) -> void:
	load(KNOWN_SHEETS_PATH).note_folder_removed(folder)


func _on_file_system_tree_clicked(_at: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_LEFT:
		# After the FileSystem has finished handling its own click, so the selection is the clicked file.
		_open_clicked_script.call_deferred()


func _on_file_system_list_clicked(_index: int, _at: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_LEFT:
		_open_clicked_script.call_deferred()


## A click in the FileSystem that leaves one script selected opens it as a sheet while "Open Scripts as
## Event Sheets" is ticked; a second click on it brings its tab forward again.
func _open_clicked_script() -> void:
	if not _open_scripts_as_sheets_enabled():
		return
	var paths: PackedStringArray = get_editor_interface().get_selected_paths()
	if paths.size() == 1 and opens_on_click(paths[0], true):
		_open_sheet_in_workspace(paths[0])


## True when a click on `path` in the FileSystem opens it as a sheet: the setting is ticked and the
## file is a script the sheet reads (not an editor script, and one that saves back byte for byte).
## Any other file keeps doing what Godot does with it, a script going to the Script editor.
static func opens_on_click(path: String, enabled: bool) -> bool:
	if not enabled or path.get_extension().to_lower() != "gd":
		return false
	var workflow: Script = load(WORKFLOW_PATH)
	return workflow.is_openable_as_sheet(path) and workflow.click_opens_as_sheet(path)


## Checks whether the selected object can be edited by this plugin.
func _handles(object: Object) -> bool:
	if is_event_sheet_resource(object):
		return true
	# Open scripts as event sheets (off by default): when on, clicking a script the sheet can read routes
	# here, so it opens as an editable sheet instead of in the Script editor. From Godot 4.8 every plugin
	# that handles an object is given it, so the Script editor lists the file too and the sheet is raised
	# in front of it. A script the sheet cannot read is not claimed, so Godot alone opens it.
	return object is Script and opens_on_click((object as Script).resource_path, _open_scripts_as_sheets_enabled())


## Loads the selected EventSheet (or, with the setting on, a .gd) into the workspace editor.
func _edit(object: Object) -> void:
	if object == null:
		return
	# Godot 4.8 also calls this when a sheet held by another resource is unfolded in the Inspector, and no
	# longer brings the screen forward itself.
	if _workspace_dock != null and is_event_sheet_resource(object) \
			and get_editor_interface().get_inspector().get_edited_object() != object:
		return
	# Selecting a sheet resource can precede the user ever opening the workspace tab - build on demand.
	_ensure_editor()
	if _event_sheet_editor == null:
		return
	if is_event_sheet_resource(object):
		_event_sheet_editor.call("setup", object as EventSheetResource)
		if _event_sheet_editor.has_method("get_exposed_node"):
			var exposed_node: Variant = _event_sheet_editor.call("get_exposed_node")
			if exposed_node is Object:
				get_editor_interface().inspect_object(exposed_node)
		if _workspace_dock != null:
			_show_workspace()
	elif object is Script:
		# Open-scripts path: open the clicked script's file as a sheet. With a dock the Script editor is
		# given the file as well, in either order, so the sheet is opened once both have had it.
		if _workspace_dock != null:
			_open_sheet_in_workspace.call_deferred((object as Script).resource_path)
		else:
			_open_sheet_in_workspace((object as Script).resource_path)


## True when the "open scripts as event sheets" project setting is ticked.
static func _open_scripts_as_sheets_enabled() -> bool:
	return bool(ProjectSettings.get_setting(EventSheetSettings.OPEN_SCRIPTS_SETTING, false))


## Shared object guard used by plugin handlers and tests.
static func is_event_sheet_resource(object: Object) -> bool:
	return object is EventSheetResource


## Switches to the EventSheet workspace and loads a sheet (.tres or GDScript-backed
## .gd) - the landing point for every native entry (context menus, Inspector button).
func _open_sheet_in_workspace(path: String) -> void:
	# Context menus / Inspector button / Attach can fire before the workspace was ever opened;
	# force-build the editor first (showing a screen only flips visibility, it never builds).
	_ensure_editor()
	if _event_sheet_editor == null or not _event_sheet_editor.has_method("_load_sheet_from_path"):
		return
	_show_workspace()
	# A file already open in a tab is brought forward rather than read again into a second tab: every
	# door here (the FileSystem's Open as Event Sheet, the Inspector button, a double-click) is asked
	# again and again for the same few scripts, and each ask used to add another tab of the same file.
	if _event_sheet_editor.has_method("open_or_focus_sheet"):
		_event_sheet_editor.call("open_or_focus_sheet", path)
		return
	_event_sheet_editor.call("_load_sheet_from_path", path)


## The FileSystem's "Open its sheets": a scene opens as one named tab group holding the
## scene-as-sheet and every script in it, in tree order.
func _open_scene_workspace(scene_path: String) -> void:
	_ensure_editor()
	if _event_sheet_editor == null or not _event_sheet_editor.has_method("open_scene_workspace"):
		return
	_show_workspace()
	_event_sheet_editor.call("open_scene_workspace", scene_path)


## The script editor's "Go to Sheet Row": carries the caret line into the sheet's
## reverse provenance - errors and stack traces land on rows, not generated code.
func _goto_sheet_row_from_script(script_path: String) -> void:
	var sheet_path: String = load(PROJECT_DOCTOR_PATH).sheet_for_script(script_path)
	if sheet_path.is_empty():
		return
	var line: int = 0
	var current_editor: ScriptEditorBase = get_editor_interface().get_script_editor().get_current_editor()
	if current_editor != null and current_editor.get_base_editor() is CodeEdit:
		line = (current_editor.get_base_editor() as CodeEdit).get_caret_line() + 1
	_open_sheet_in_workspace(sheet_path)
	if _event_sheet_editor != null and _event_sheet_editor.has_method("goto_generated_line"):
		_event_sheet_editor.call("goto_generated_line", line)


## The Scene dock's "Attach Event Sheet": create beside the scene, compile, attach, then drop the user
## straight into the sheet. A node that already has a script is offered that script as events instead.
func _attach_sheet_to_node(node: Node) -> void:
	if node == null:
		return
	if node.get_script() != null:
		load(ATTACH_AND_RUN_PATH).offer_open(get_editor_interface().get_base_control(), node, _open_sheet_in_workspace)
		return
	var scene_root: Node = get_editor_interface().get_edited_scene_root()
	var directory: String = "res://"
	if scene_root != null and not scene_root.scene_file_path.is_empty():
		directory = scene_root.scene_file_path.get_base_dir()
	var result: Dictionary = load(WORKFLOW_PATH).create_sheet_for_node(node, directory)
	if bool(result.get("ok", false)):
		get_editor_interface().mark_scene_as_unsaved()
		_index_new_file(str(result.get("sheet_path")))
		_open_sheet_in_workspace(str(result.get("sheet_path")))
	else:
		get_editor_interface().get_editor_toaster().push_toast(str(result.get("message")), EditorToaster.SEVERITY_WARNING)


## Right-clicked node -> Connect Signal to Event Sheet: resolve the node's sheet and open the signal
## picker. A node with no script asks which sheet answers.
func _connect_signal_from_node(node: Node) -> void:
	if node == null:
		return
	var node_script: Script = node.get_script() as Script
	var sheet_path: String = "" if node_script == null else str(load(PROJECT_DOCTOR_PATH).sheet_for_script(node_script.resource_path))
	# A hand-written script is a sheet too: it opens as events and takes the new one.
	if sheet_path.is_empty() and node_script != null and node_script.resource_path.get_extension().to_lower() == "gd":
		sheet_path = node_script.resource_path
	if sheet_path.is_empty():
		load(ATTACH_AND_RUN_PATH).offer_signal_sheet(get_editor_interface().get_base_control(), node,
			_open_connect_signal.bind(node), _connect_signal_on_new_sheet)
		return
	_open_connect_signal(sheet_path, "", node)


## The signal picker for `node`, answered in the sheet at `sheet_path`; `source` is the path from that
## sheet's node to this one, "" when they are the same node.
func _open_connect_signal(sheet_path: String, source: String, node: Node) -> void:
	# The event lands in the workspace, which may never have been opened.
	_ensure_editor()
	if _connect_signal_dialog == null:
		_connect_signal_dialog = load(CONNECT_SIGNAL_DIALOG_PATH).new()
	_connect_signal_dialog.call("open", node, sheet_path, get_editor_interface().get_base_control(), source)


func _connect_signal_on_new_sheet(node: Node) -> void:
	_attach_sheet_to_node(node)
	if is_instance_valid(node) and node.get_script() != null:
		_open_connect_signal((node.get_script() as Script).resource_path, "", node)


## Right-clicked node -> Show events: open the node's script AS A SHEET and filter its events to
## that object, so the answer to "what is this node's logic?" is one gesture from the Scene dock.
## A node with no script is offered a sheet rather than opening an empty workspace.
func _show_events_for_node(node: Node) -> void:
	if node == null:
		return
	var node_script: Script = node.get_script() as Script
	if node_script == null or node_script.resource_path.is_empty():
		load(ATTACH_AND_RUN_PATH).offer_attach(get_editor_interface().get_base_control(), node, _attach_sheet_to_node)
		return
	var sheet_path: String = str(load(PROJECT_DOCTOR_PATH).sheet_for_script(node_script.resource_path))
	_open_sheet_in_workspace(sheet_path if not sheet_path.is_empty() else node_script.resource_path)
	if _event_sheet_editor != null and _event_sheet_editor.has_method("filter_events_to_object"):
		_event_sheet_editor.call("filter_events_to_object", node.name)


## The FileSystem "Use in event sheets" entry: the script gives every sheet rows at once, or - when it
## already does - opens its window in the workspace.
func _use_script_in_sheets(script_path: String) -> void:
	_ensure_editor()
	if _event_sheet_editor == null:
		return
	_show_workspace()
	load(SCRIPT_ROWS_FLOW_PATH).use(script_path, _event_sheet_editor)


## The FileSystem's "Edit in Theme Editor": the Theme Editor opens on that theme file. It opens over whatever
## the editor is showing and does not switch the main screen, so looking at a theme never leaves the scene.
func _edit_theme_file(theme_path: String) -> void:
	_ensure_editor()
	if _event_sheet_editor == null or not _event_sheet_editor.has_method("open_theme_file"):
		return
	_event_sheet_editor.call("open_theme_file", theme_path)


## The FileSystem "Create New > Event Sheet..." entry: pop the name + starter dialog for the
## clicked folder. The dialog is parented to the editor's base control (always present), so it
## works even before the workspace editor has ever been built.
func _create_sheet_in_directory(directory: String, kind_of: String = "") -> void:
	# Built once and reused (the standard reusable-dialog pattern) - the plugin holds the strong
	# reference so the window is never freed out from under its connections. It carries the target
	# folder in its create_requested signal, so one connection serves every folder.
	if _new_sheet_dialog == null:
		_new_sheet_dialog = load(NEW_SHEET_DIALOG_PATH).new()
		_new_sheet_dialog.init_dialog(get_editor_interface().get_base_control())
		_new_sheet_dialog.create_requested.connect(_finish_create_sheet)
	_new_sheet_dialog.open(directory, kind_of)


## The FileSystem "Create New > Editor Tool..." entry: the window that asks what you want to make, then a
## sheet of that kind in the clicked folder, named for the kind (a taken name gets a suffix).
func _create_tool_in_directory(directory: String) -> void:
	if _new_tool_dialog == null:
		_new_tool_dialog = load(NEW_TOOL_DIALOG_PATH).new()
		_new_tool_dialog.init_dialog(get_editor_interface().get_base_control())
		_new_tool_dialog.chosen.connect(func(starter_id: int) -> void:
			var label: String = str(load(NEW_TOOL_DIALOG_PATH).shape_label(starter_id))
			_finish_create_sheet(_new_tool_directory, label.to_snake_case(), starter_id, false))
	_new_tool_directory = directory if not directory.strip_edges().is_empty() else "res://"
	_new_tool_dialog.open()


## Writes the chosen starter to a fresh .gd in the target folder, indexes it, and opens it EDITABLE
## in the workspace (not the read-only preview a casual .gd Open gives - the user just authored it).
func _finish_create_sheet(directory: String, sheet_name: String, starter_id: int, with_kind: bool = true) -> void:
	var sheet: EventSheetResource = load(STARTER_TEMPLATES_PATH).build_starter(starter_id)
	# A kind of another class extends it; the starter's events stay. Only a kind of one of the
	# project's OWN classes names itself after the file - extending a Godot class names nothing.
	var kind_of: String = str(_new_sheet_dialog.call("kind_of")) if with_kind and _new_sheet_dialog != null else ""
	if not kind_of.is_empty():
		sheet.host_class = kind_of
		if bool(load(NEW_SHEET_DIALOG_PATH).names_new_class(kind_of)):
			sheet.custom_class_name = load("res://addons/eventsheet/editor/dock/class_kinds.gd").class_name_from(sheet_name)
	var result: Dictionary = load(WORKFLOW_PATH).write_sheet_file(sheet, directory, sheet_name)
	if not bool(result.get("ok", false)):
		push_warning("[Godot EventSheets] %s" % str(result.get("message")))
		return
	if bool(result.get("renamed", false)):
		# The typed name was taken: say which file was written instead of leaving the user to find it.
		print("[Godot EventSheets] %s" % str(result.get("message")))
	var sheet_path: String = str(result.get("sheet_path"))
	# Index the just-written file so it appears in the FileSystem dock, then build + reveal the
	# workspace and open the new sheet editable.
	_index_new_file(sheet_path)
	_ensure_editor()
	if _event_sheet_editor == null or not _event_sheet_editor.has_method("open_new_sheet"):
		return
	_show_workspace()
	_event_sheet_editor.call("open_new_sheet", sheet_path)


## Lists a file the plugin has just written in the FileSystem dock. Only that file, never a rescan of the
## project: in a project's first session, building the workspace while a rescan's scripts were still
## being read closed the editor. A scan already running would drop the entry when it finishes, so the
## file is listed after it; the caller does not wait.
func _index_new_file(path: String) -> void:
	var file_system: EditorFileSystem = get_editor_interface().get_resource_filesystem()
	while is_inside_tree() and file_system.is_scanning():
		await get_tree().process_frame
	if is_inside_tree():
		file_system.update_file(path)


## The newest showcase scene under demo/showcase (review catch: hardcoding the
## versioned filename meant every showcase refresh had to edit the plugin). Each showcase
## lives in its own subfolder now, so the scan walks one level deep for showcase_*.tscn.
static func _find_showcase_scene() -> String:
	var root: DirAccess = DirAccess.open("res://demo/showcase")
	if root == null:
		return ""
	var newest: String = ""
	for folder: String in root.get_directories():
		var dir: DirAccess = DirAccess.open("res://demo/showcase/%s" % folder)
		if dir == null:
			continue
		for entry: String in dir.get_files():
			var candidate: String = "res://demo/showcase/%s/%s" % [folder, entry]
			if entry.begins_with("showcase_") and entry.ends_with(".tscn") and candidate.get_file() > newest.get_file():
				newest = candidate
	return newest


## Older versions wrote an `EventForgeBridge` autoload into project.godot and shipped it with the
## game. The provider registry is a plain static class now, so nothing adds the line, and a project
## that has it loses it, once, with a line in the Output saying so.
func _enable_plugin() -> void:
	_remove_old_bridge_autoload()


## True when `value` (an `autoload/<name>` setting: "*res://path.gd" or "*uid://...") is the script
## the plugin's old bridge autoload pointed at - never the autoload a project made for itself under
## the same name.
static func is_old_bridge_autoload(value: String) -> bool:
	var target: String = value.trim_prefix("*")
	if target.begins_with("uid://"):
		var id: int = ResourceUID.text_to_id(target)
		if not ResourceUID.has_id(id):
			return false
		target = ResourceUID.get_id_path(id)
	return target == BRIDGE_PATH


## Takes the old bridge autoload out of project.godot when it is there and still points at the
## plugin's script. Returns whether it did.
func _remove_old_bridge_autoload() -> bool:
	var setting: String = "autoload/%s" % BRIDGE_NAME
	if not ProjectSettings.has_setting(setting) or not is_old_bridge_autoload(str(ProjectSettings.get_setting(setting))):
		return false
	remove_autoload_singleton(BRIDGE_NAME)
	print("[Godot EventSheets] Removed the old EventForgeBridge autoload from project.godot - the provider registry no longer needs one.")
	return true


## Registers plugin services when the plugin is enabled.
func _enter_tree() -> void:
	# A project that enabled the plugin before the bridge stopped being an autoload loses the line once.
	_remove_old_bridge_autoload()
	# Whether Godot reads every script in this session shows only now, before it has used up its help cache.
	var project_reading: GDScript = load("res://addons/eventsheet/editor/project_reading.gd")
	project_reading.begin()
	# Godot's progress window must not be freed with one of the plugin's windows it was shown in.
	var progress_home: GDScript = load("res://addons/eventsheet/editor/progress_dialog_home.gd")
	progress_home.watch(progress_home.find(get_tree().root), get_tree().root)
	# The editor was closed in the middle of updating a behaviour: an old folder that is missing goes back.
	if DirAccess.dir_exists_absolute("res://eventsheet_addons/.eventsheet_update"):
		load("res://addons/eventsheet/ace/pack_update.gd").recover()
		get_tree().create_timer(SCENE_INDEX_IDLE_DELAY_SEC).timeout.connect(project_reading.scan_when_over)
	# Every eventsheets/* setting becomes visible + documented in Project Settings
	# (value-neutral: defaults match the in-code fallbacks).
	# A project that ticked a setting under its old key gets the choice saved under the new key once.
	var settings_changed: bool = EventSheetSettings.register_all()
	# A key an earlier version saved into project.godot moves to the editor's settings (per user,
	# never committed). Loaded by path: the boot path names no class the first open does not need.
	var ask_script: GDScript = load("res://addons/eventforge/ask_key_storage.gd")
	ask_script.register_editor_keys()
	(load("res://addons/eventsheet/editor/l10n.gd") as GDScript).register_override_setting()
	# Reading Comfort sits beside the language, in Editor Settings > Eventsheets > Interface.
	(load("res://addons/eventsheet/editor/reading_comfort_settings.gd") as GDScript).register()
	# The authoring shortcuts live in Editor Settings > Shortcuts, rebound there like Godot's own.
	(load("res://addons/eventforge/shortcuts.gd") as GDScript).register_with_editor()
	var moved_keys: PackedStringArray = ask_script.move_project_keys_to_editor()
	if not moved_keys.is_empty():
		settings_changed = true
		print("[Godot EventSheets] Moved %s out of project.godot into Editor Settings, so the key is not committed with the project." % ", ".join(moved_keys))
	if settings_changed:
		ProjectSettings.save()
	# The hover Project Settings shows for the settings that are documented.
	_settings_hover_plugin = load(SETTINGS_HOVER_PATH).new()
	add_inspector_plugin(_settings_hover_plugin)
	# A single click on a script in the FileSystem only shows it in the Inspector, so _handles() is never
	# asked; with "Open Scripts as Event Sheets" ticked, the click itself opens the sheet. The dock's
	# tree and its file list say "an item was clicked" even when it was already selected, which is what
	# lets a second click bring the sheet forward again.
	_watch_file_system_clicks(true)
	# The @icon a sheet resource wears in the FileSystem is the imported svg, which the importer draws in
	# the editor's colours of the day it ran. After a switch between a dark and a light editor theme it
	# is redrawn once, at this start, so it does not stay pale on the light theme.
	_icon_ink_at_start = editor_icon_ink(get_editor_interface().get_editor_theme())
	_schedule_plugin_icon_refresh()
	# A pack added to the project while the editor runs is checked the same way once its files land.
	var scanned: EditorFileSystem = get_editor_interface().get_resource_filesystem()
	if scanned != null and not scanned.filesystem_changed.is_connected(_schedule_plugin_icon_refresh):
		scanned.filesystem_changed.connect(_schedule_plugin_icon_refresh)
	# The first sheet opened in a session asks both scene indexes about every scene in the project; read once on a
	# worker thread in the editor's first quiet moment, that is an answer waiting rather than a second of work.
	_schedule_scene_index_read()
	if scanned != null and not scanned.filesystem_changed.is_connected(_on_files_changed_for_scene_index):
		scanned.filesystem_changed.connect(_on_files_changed_for_scene_index)
	# A switch of the editor theme while the editor runs redraws the tab's icon.
	var base: Control = get_editor_interface().get_base_control()
	if base != null and not base.theme_changed.is_connected(_on_editor_theme_changed):
		base.theme_changed.connect(_on_editor_theme_changed)
	# Native entry points: right-click a node → Attach Event Sheet; right-click a
	# sheet .tres / any .gd in the FileSystem or script editor → Open as Event Sheet;
	# FileSystem "Create New >" submenu → Event Sheet... (a fresh sheet in that folder).
	for slot: int in [EditorContextMenuPlugin.CONTEXT_SLOT_SCENE_TREE,
			EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM,
			EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM_CREATE,
			EditorContextMenuPlugin.CONTEXT_SLOT_SCRIPT_EDITOR]:
		var menu: EventSheetContextMenu = EventSheetContextMenu.new()
		menu.slot = slot
		menu.open_sheet = _open_sheet_in_workspace
		menu.attach_sheet = _attach_sheet_to_node
		menu.goto_row = _goto_sheet_row_from_script
		menu.create_sheet = _create_sheet_in_directory
		menu.create_tool = _create_tool_in_directory
		menu.connect_signal = _connect_signal_from_node
		menu.open_workspace = _open_scene_workspace
		menu.show_events = _show_events_for_node
		menu.use_in_sheets = _use_script_in_sheets
		menu.edit_theme = _edit_theme_file
		add_context_menu_plugin(slot, menu)
		_context_menus.append(menu)
	# Inspector: nodes whose script is sheet-generated get an "Edit Event Sheet" button.
	_sheet_edit_button_plugin = EventSheetEditButtonPlugin.new()
	_sheet_edit_button_plugin.open_sheet = _open_sheet_in_workspace
	add_inspector_plugin(_sheet_edit_button_plugin)
	# Export integrity: recompile every sheet when an export starts so stale generated
	# scripts can never ship (see export_integrity_plugin.gd).
	_export_integrity_plugin = EventSheetExportIntegrityPlugin.new()
	add_export_plugin(_export_integrity_plugin)
	# The export bake step: Editor Tool sheets that declared the On Project Export trigger get their
	# handler called as the export begins, so a build stamp or a baked data file is part of the export
	# instead of a chore somebody has to remember. Loaded by path - it carries no class_name, so this
	# registration adds nothing to the boot compile.
	_export_tools_plugin = load(EXPORT_TOOLS_PLUGIN_PATH).new()
	add_export_plugin(_export_tools_plugin)
	# The import reaction: Editor Tool sheets that declared the On File Imported trigger get their
	# handler called with the paths Godot just (re)imported, so "fix up what a designer dropped in"
	# is a sheet event instead of a chore. Loaded by path for the same boot-compile reason.
	_import_tools_plugin = load(IMPORT_TOOLS_PLUGIN_PATH).new()
	_import_tools_plugin.call("attach", EditorInterface.get_resource_filesystem())
	# Live Values (debugging rung 2): capture the values frames debug-compiled sheets
	# stream, and feed them to the workspace editor's Live Values window.
	_live_values_debugger = EventSheetLiveValuesDebugger.new()
	add_debugger_plugin(_live_values_debugger)
	# The Juice Player (FeedbackPlayer before 0.21.0): the strip under its list (how long the beat is, the buttons that play it in the
	# editor, the debug timeline, and the two doors to a moment file). The list itself is drawn by the
	# shared card-list drawer through the ordinary marker on its export, so nothing is claimed here.
	_feedback_player_inspector = load(FEEDBACK_PLAYER_INSPECTOR_PATH).new()
	add_inspector_plugin(_feedback_player_inspector)
	# And the vocabulary that list is drawn WITH, registered as a callable rather than as a table: the
	# kinds are derived from the Juice pack's own verbs, which are known when an Inspector opens and
	# not when the plugin boots. The lambda loads the schema file on first ask, so registering it
	# costs nothing at boot.
	var extension_registries: Script = load(EXTENSION_REGISTRIES_PATH)
	extension_registries.call("register_card_schema", FEEDBACK_CARD_SCHEMA_NAME,
		func() -> Dictionary: return load(FEEDBACK_CARD_SCHEMA_PATH).call("schema"))
	# And the SAME card, opened from a row: Add Juice Card, Insert Juice Card Before and Replace Juice Card
	# each take a step, and a step typed into a plain parameter box is a dictionary with no kinds, no
	# fields and no help. The registered field opens the card instead, so a feedback authored by a row
	# and one authored in the list are the same dictionary spelled the same way. Loaded by path on
	# first ask, for the same reason the schema is.
	extension_registries.call("register_param_editor", FEEDBACK_STEP_HINT,
		func(_param: Dictionary, initial_text: String) -> LineEdit:
			return load(FEEDBACK_STEP_FIELD_PATH).new(initial_text))
	extension_registries.call("register_param_help", FEEDBACK_STEP_HINT, FEEDBACK_STEP_HELP)
	# Tier 3 attribute drawers (progress bars…): purely cosmetic - generated scripts
	# degrade to plain fields without this plugin.
	_attribute_drawers_plugin = EventSheetAttributeDrawers.new()
	_attribute_drawers_plugin.open_table = _open_sheet_in_workspace
	add_inspector_plugin(_attribute_drawers_plugin)
	# DrawingPrefabResource: a shape-aware `steps` editor + a live preview panel + a FileSystem/resource-picker
	# thumbnail, all rendered by the tree-free rasterizer. Registered AFTER the generic attribute drawers:
	# Godot asks the plugin added LAST first and the first to claim a property draws it, and the drawers
	# claim `steps` too (its export carries a table marker), so added earlier this plugin was never asked
	# and the steps opened as a plain table. Cosmetic - a prefab still edits as a table and draws
	# identically without this plugin.
	_drawing_prefab_inspector = load(DRAWING_PREFAB_INSPECTOR_PATH).new()
	add_inspector_plugin(_drawing_prefab_inspector)
	_drawing_prefab_preview_gen = load(DRAWING_PREFAB_PREVIEW_GEN_PATH).new()
	var prefab_previewer: EditorResourcePreview = get_editor_interface().get_resource_previewer()
	if prefab_previewer != null:
		prefab_previewer.add_preview_generator(_drawing_prefab_preview_gen)
	# Viewport handles: a selected node whose script declares `# @inspector_handle` lines shows a
	# draggable mark per handle, and each drag is one undo step. It rides the FORCE canvas forwarding
	# below rather than _handles(), because a main-screen plugin that claims scene nodes makes Godot
	# switch workspaces the moment one is selected - the same reason the gizmos ride selection.
	_inspector_handles = load(INSPECTOR_HANDLES_PATH).new()
	_inspector_handles.call("init", self)
	# DrawingCanvas 2D preview gizmo: selecting a DrawingCanvas draws its preview_prefab at the host.
	# Selection-driven (never _handles), so it can't hijack the workspace. Cosmetic design aid.
	_drawing_canvas_gizmo = load(DRAWING_CANVAS_GIZMO_PATH).new()
	_drawing_canvas_gizmo.call("init", get_editor_interface())
	# DrawingPrefabResource preview gizmos: selecting any Node2D/Node3D that references a prefab draws it
	# in the 2D viewport at the node's origin, or as a camera-facing billboard in the 3D viewport. Both
	# are selection-driven (never _handles) and spawn transient owner-less children, so they can't hijack
	# the workspace and never touch the scene file. Cosmetic design aids.
	_drawing_prefab_gizmo = load(DRAWING_PREFAB_GIZMO_PATH).new()
	_drawing_prefab_gizmo.call("init", get_editor_interface())
	_drawing_prefab_3d_gizmo = load(DRAWING_PREFAB_3D_GIZMO_PATH).new()
	_drawing_prefab_3d_gizmo.call("init", get_editor_interface())
	# Behavior gizmos: any behavior shipping an editor_gizmo_draw static (or registered via
	# EventSheets.register_editor_gizmo) draws its setup overlay while its node is selected.
	# Selection-driven (never _handles), transient owner-less canvas - can't hijack the workspace.
	_behavior_gizmos = load(BEHAVIOR_GIZMOS_PATH).new()
	_behavior_gizmos.call("init", get_editor_interface())
	# The events overlay - a node whose script is a sheet wears a ⌗ and its event count in the
	# Scene dock and beside it in the 2D editor, with its triggers on hover. Off until the setting
	# says otherwise, so the scene editor stays exactly as the person editing the scene left it.
	_scene_events_overlay = load(SCENE_EVENTS_OVERLAY_PATH).new()
	_scene_events_overlay.call("init", get_editor_interface())
	# Documentation, docked: the guides and the "what does this do?" reference beside the sheet, in a
	# dock that persists in the editor layout and can be floated onto a second monitor. Registered
	# here because add_dock takes an instance, and deliberately EMPTY until the reader first opens it -
	# the reading surface, the parser, the guide bundle and the viewport behind it all build on that
	# first reveal, so a session that never opens the dock pays for one bare node.
	_doc_dock = load(DOC_DOCK_PATH).new()
	add_dock(_doc_dock)
	var workspace_door: Script = load(WORKSPACE_DOOR_PATH)
	workspace_door.hold_show_workspace(_show_workspace)
	if workspace_door.main_screens_are_docks():
		_add_workspace_dock()
	# The workspace editor (the ~3400-line dock, its ~45 delegates, every dialog, and the addon-folder
	# vocabulary scans) is built LAZILY on first use - see _ensure_editor. Enabling the plugin, or
	# opening a project that never touches event sheets, pays none of it. The top-strip tab still
	# appears immediately: from _has_main_screen / _get_plugin_name up to Godot 4.7, and from the empty
	# dock added above from 4.8, neither of which needs the editor.
	# Sheets that had unsaved changes last time are offered. Nothing is loaded when there is no such folder.
	if DirAccess.dir_exists_absolute("user://eventsheet_recovery"):
		_offer_recovered_sheets.call_deferred()
	print("[Godot EventSheets] plugin loaded")


## Asks once the editor has finished reading the project and put its docks where the last session had them,
## which it does in the frames after the first scan: until then a floating workspace is not in its window.
func _offer_recovered_sheets() -> void:
	var files: EditorFileSystem = get_editor_interface().get_resource_filesystem()
	var quiet_frames: int = 0
	while is_inside_tree() and quiet_frames < 10:
		await get_tree().process_frame
		quiet_frames = 0 if files.is_scanning() else quiet_frames + 1
	if is_inside_tree():
		var host: Control = load(WORKSPACE_DOOR_PATH).question_host(_workspace_dock, get_editor_interface().get_base_control())
		load(RECOVERY_PATH).offer(host, _open_workspace_for_recovery)


## Shows the sheet editor and waits until last session's tabs are back, so a kept sheet lands among them.
func _open_workspace_for_recovery() -> Control:
	_show_workspace()
	if _event_sheet_editor == null:
		return null
	for frame: int in range(600):
		await get_tree().process_frame
		if frame > 2 and _event_sheet_editor.get("_sheet_io").get("_open_job") == null:
			break
	return _event_sheet_editor


## The 2D editor's input, forwarded here for every event (set_input_event_forwarding_always_enabled):
## the handle seam claims a drag on one of its own marks and nothing else, so every gesture it does
## not claim stays the 2D editor's.
func _forward_canvas_gui_input(event: InputEvent) -> bool:
	return _inspector_handles != null and bool(_inspector_handles.call("canvas_gui_input", event))


## The 2D editor's overlay, forwarded here whenever the viewport redraws
## (set_force_draw_over_forwarding_enabled): the handle marks for the selected node, and nothing at
## all for a selection that declares none.
func _forward_canvas_force_draw_over_viewport(overlay: Control) -> void:
	if _inspector_handles != null:
		_inspector_handles.call("draw_over_viewport", overlay)


## Builds the workspace editor on demand (idempotent). Everything heavy is deferred here so plugin
## enable stays cheap; called from _make_visible(true) and every native entry point before it needs
## the editor. _event_sheet_editor is assigned ONLY after a fully successful build, so a failure
## leaves it null for a clean retry (never a half-registered inspector plugin or double-connected
## signal). The first-run welcome now pops on first workspace open rather than at editor boot.
func _ensure_editor() -> void:
	if _event_sheet_editor != null:
		return
	var editor_script: Script = load(EVENT_SHEET_EDITOR_PATH)
	if editor_script == null:
		push_warning("[EventForge] Failed to load EventSheetEditor script at %s. Verify the file exists and contains valid GDScript." % EVENT_SHEET_EDITOR_PATH)
		return
	if not editor_script.can_instantiate():
		push_warning("[EventForge] EventSheetEditor script is not instantiable: %s" % EVENT_SHEET_EDITOR_PATH)
		return
	var editor_candidate: Variant = editor_script.new()
	if editor_candidate == null:
		push_warning("[EventForge] EventSheetEditor script could not be instantiated: %s" % EVENT_SHEET_EDITOR_PATH)
		return
	if not (editor_candidate is Control):
		push_warning("[EventForge] EventSheetEditor script must extend Control: %s" % EVENT_SHEET_EDITOR_PATH)
		if editor_candidate is Node:
			(editor_candidate as Node).queue_free()
		# Non-Node objects here are RefCounted and released automatically.
		return
	var editor: Control = editor_candidate as Control
	# The row menu's entry that shows the cards of the Juice Player a row plays.
	load("res://addons/eventsheet/editor/dock/juice_row_menu_door.gd").call("register")
	# The Live Values debugger itself is registered eagerly in _enter_tree (transport stays live even
	# before the workspace opens); only these editor-facing sinks defer until the editor exists.
	if _live_values_debugger != null and editor.has_method("update_live_values"):
		_live_values_debugger.values_received.connect(editor.update_live_values)
	if _live_values_debugger != null and editor.has_method("update_fired_events"):
		_live_values_debugger.fired_events_received.connect(editor.update_fired_events)
	if _live_values_debugger != null and editor.has_method("update_event_times"):
		_live_values_debugger.event_times_received.connect(editor.update_event_times)
	if _live_values_debugger != null and editor.has_method("reveal_paused_row"):
		_live_values_debugger.paused_row_received.connect(editor.reveal_paused_row)
	if _live_values_debugger != null and editor.has_method("report_runtime_error"):
		# A script error announced by the running game lands on the runtime-error strip, re-said
		# as the row said it, with Jump to event / Explain / Godot's words live.
		_live_values_debugger.runtime_error_received.connect(editor.report_runtime_error)
	if _live_values_debugger != null and editor.has_method("set_live_values_debugger"):
		editor.set_live_values_debugger(_live_values_debugger)
	if editor.has_signal("new_kind_requested"):
		editor.connect("new_kind_requested", _create_sheet_in_directory)
	editor.name = MAIN_SCREEN_ROOT_NAME
	if _workspace_dock != null:
		_workspace_dock.add_child(editor)
	else:
		get_editor_interface().get_editor_main_screen().add_child(editor)
	# A main-screen Control defaults to visible and Godot never auto-hides unselected ones, so it
	# must start hidden - otherwise the _edit-first path (selecting a sheet .tres before ever opening
	# the tab) would overlay it on the active screen. The reveal happens via _make_visible(true) when
	# the workspace tab is actually selected (directly, or through set_main_screen_editor). Inside a dock
	# the tab hides and shows the whole dock, so the workspace stays visible in it.
	editor.visible = _workspace_dock != null
	# Contract: EventSheetEditor can expose setup(sheet := null) for safe initial state.
	if editor.has_method("setup"):
		editor.call("setup")
	if editor.has_method("set_undo_redo_manager"):
		editor.call("set_undo_redo_manager", get_undo_redo())
	if editor.has_method("get_editor_param_store"):
		var store: Variant = editor.call("get_editor_param_store")
		if store != null:
			_ace_param_inspector_plugin = load(ACE_PARAM_INSPECTOR_PATH).new()
			_ace_param_inspector_plugin.call("set_param_store", store)
			add_inspector_plugin(_ace_param_inspector_plugin)
	# The selected function's fields: registered on the first function selection, through this door.
	if "function_fields_door" in editor:
		editor.set("function_fields_door", _register_function_fields)
	# Loaded now, not by the first theme switch: that switch asks for it from inside the editor's own
	# theme notification, and a script compiled there froze or closed Godot.
	_light_colors_script = load(LIGHT_COLORS_PATH)
	# Commit only after the whole build succeeds - see the docstring's clean-retry contract.
	_event_sheet_editor = editor
	# Deferred, so the workspace's first open does not wait for it.
	_register_shape_link.call_deferred()
	_maybe_show_welcome()


## Adds the Inspector's "Shape <Class>…" link, once: it opens the sheet and its Inspector Designer.
## Loaded by path.
func _register_shape_link() -> void:
	if _shape_link_plugin != null or _event_sheet_editor == null:
		return
	_shape_link_plugin = load(SHAPE_LINK_INSPECTOR_PATH).new()
	_shape_link_plugin.set("open_designer", func(sheet_path: String) -> void:
		_ensure_editor()
		if _event_sheet_editor == null or not _event_sheet_editor.has_method("open_designer_for"):
			return
		_show_workspace()
		_event_sheet_editor.call("open_designer_for", sheet_path))
	add_inspector_plugin(_shape_link_plugin)


## Adds the Inspector plugin that draws a selected function's fields, once. Loaded by path.
func _register_function_fields() -> void:
	if _function_fields_plugin == null:
		_function_fields_plugin = load(FUNCTION_FIELDS_INSPECTOR_PATH).new()
		add_inspector_plugin(_function_fields_plugin)


# ── First-run welcome: the 60-second hook. The window lives on the dock (it owns
# every other window, fixes the unmargined first cut, and Tools → Welcome… can
# reopen it any time); the plugin only triggers the first-run check.
func _maybe_show_welcome() -> void:
	if _event_sheet_editor != null and _event_sheet_editor.has_method("show_welcome_if_first_run"):
		_event_sheet_editor.call("show_welcome_if_first_run")


## Unregisters plugin services when the plugin is disabled.
func _exit_tree() -> void:
	for menu: EventSheetContextMenu in _context_menus:
		remove_context_menu_plugin(menu)
	_context_menus.clear()
	if _inspector_handles != null:
		_inspector_handles.call("teardown")
		_inspector_handles = null
	if _drawing_canvas_gizmo != null:
		_drawing_canvas_gizmo.call("teardown")
		_drawing_canvas_gizmo = null
	if _behavior_gizmos != null:
		_behavior_gizmos.call("teardown")
		_behavior_gizmos = null
	if _scene_events_overlay != null:
		_scene_events_overlay.call("teardown")
		_scene_events_overlay = null
	if _drawing_prefab_gizmo != null:
		_drawing_prefab_gizmo.call("teardown")
		_drawing_prefab_gizmo = null
	if _drawing_prefab_3d_gizmo != null:
		_drawing_prefab_3d_gizmo.call("teardown")
		_drawing_prefab_3d_gizmo = null
	if _sheet_edit_button_plugin != null:
		remove_inspector_plugin(_sheet_edit_button_plugin)
		_sheet_edit_button_plugin = null
	if _settings_hover_plugin != null:
		remove_inspector_plugin(_settings_hover_plugin)
		_settings_hover_plugin = null
	_watch_file_system_clicks(false)
	load("res://addons/eventsheet/editor/dock/juice_row_menu_door.gd").call("unregister")
	var progress_home: GDScript = load("res://addons/eventsheet/editor/progress_dialog_home.gd")
	progress_home.stop(progress_home.find(get_tree().root), get_tree().root)
	var base: Control = get_editor_interface().get_base_control()
	if base != null and base.theme_changed.is_connected(_on_editor_theme_changed):
		base.theme_changed.disconnect(_on_editor_theme_changed)
	var scanned_on_exit: EditorFileSystem = get_editor_interface().get_resource_filesystem()
	if scanned_on_exit != null and scanned_on_exit.filesystem_changed.is_connected(_schedule_plugin_icon_refresh):
		scanned_on_exit.filesystem_changed.disconnect(_schedule_plugin_icon_refresh)
	if scanned_on_exit != null and scanned_on_exit.filesystem_changed.is_connected(_on_files_changed_for_scene_index):
		scanned_on_exit.filesystem_changed.disconnect(_on_files_changed_for_scene_index)
	# A read still under way when the editor unloads is joined, never left running.
	if ResourceLoader.has_cached(SCENE_INDEX_PREP_PATH):
		load(SCENE_INDEX_PREP_PATH).stop()
	if _export_integrity_plugin != null:
		remove_export_plugin(_export_integrity_plugin)
		_export_integrity_plugin = null
	if _export_tools_plugin != null:
		remove_export_plugin(_export_tools_plugin)
		_export_tools_plugin = null
	if _import_tools_plugin != null:
		_import_tools_plugin.call("detach")
		_import_tools_plugin = null
	if _live_values_debugger != null:
		_live_values_debugger.release_error_feed()
		remove_debugger_plugin(_live_values_debugger)
		_live_values_debugger = null
	if _feedback_player_inspector != null:
		remove_inspector_plugin(_feedback_player_inspector)
		_feedback_player_inspector = null
		# All THREE registrations this pair of files made, taken off together: the schema, the
		# parameter field and the sentence the help strip says about it. Each is a callable or a
		# string held in a shared static, so one left behind outlives the disabled plugin.
		var registries: Script = load(EXTENSION_REGISTRIES_PATH)
		registries.call("unregister_card_schema", FEEDBACK_CARD_SCHEMA_NAME)
		registries.call("unregister_param_editor", FEEDBACK_STEP_HINT)
		registries.call("unregister_param_help", FEEDBACK_STEP_HINT)
	if _attribute_drawers_plugin != null:
		remove_inspector_plugin(_attribute_drawers_plugin)
		_attribute_drawers_plugin = null
		if _drawing_prefab_inspector != null:
			remove_inspector_plugin(_drawing_prefab_inspector)
			_drawing_prefab_inspector = null
		if _drawing_prefab_preview_gen != null:
			var prefab_previewer: EditorResourcePreview = get_editor_interface().get_resource_previewer()
			if prefab_previewer != null:
				prefab_previewer.remove_preview_generator(_drawing_prefab_preview_gen)
			_drawing_prefab_preview_gen = null
	if _ace_param_inspector_plugin != null:
		remove_inspector_plugin(_ace_param_inspector_plugin)
		_ace_param_inspector_plugin = null
	if _function_fields_plugin != null:
		remove_inspector_plugin(_function_fields_plugin)
		_function_fields_plugin = null
	if _shape_link_plugin != null:
		remove_inspector_plugin(_shape_link_plugin)
		_shape_link_plugin = null
	if _new_sheet_dialog != null:
		_new_sheet_dialog.free_dialog()
		_new_sheet_dialog = null
	if _new_tool_dialog != null:
		_new_tool_dialog.free_dialog()
		_new_tool_dialog = null
	if _doc_dock != null:
		remove_dock(_doc_dock)
		_doc_dock.queue_free()
		_doc_dock = null
	if _event_sheet_editor != null:
		# Quit or switched off: whatever is not saved is copied before the workspace is freed.
		var kept: int = load(RECOVERY_PATH).keep(_event_sheet_editor)
		if kept > 0:
			print("[Godot EventSheets] %d sheet(s) with unsaved changes were kept in user://eventsheet_recovery and will be offered at the next start." % kept)
		if _event_sheet_editor.get_parent() != null:
			_event_sheet_editor.get_parent().remove_child(_event_sheet_editor)
		# Queued, not freed on the spot: a disable can arrive from a call that is still inside the
		# workspace, and the frame's end is the first moment nothing of it is on the stack.
		_event_sheet_editor.queue_free()
		_event_sheet_editor = null
	load(WORKSPACE_DOOR_PATH).hold_show_workspace(Callable())
	if _workspace_dock != null:
		_workspace_dock.visibility_changed.disconnect(_on_workspace_dock_visibility_changed)
		call("remove_dock", _workspace_dock)
		_workspace_dock.queue_free()
		_workspace_dock = null
	print("[Godot EventSheets] unloaded")

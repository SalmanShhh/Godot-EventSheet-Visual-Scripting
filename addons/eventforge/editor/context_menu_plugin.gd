# Godot EventSheets - editor context-menu entries (Scene dock / FileSystem / script
# editor), one thin EditorContextMenuPlugin instantiated per slot by plugin.gd.
# Cores live in EventSheetWorkflow; callbacks are injected Callables so this class
# never reaches into the dock directly. NOTE: like EditorDebuggerPlugin, this editor
# class is glue - never instantiate it in headless tests.
@tool
class_name EventSheetContextMenu
extends EditorContextMenuPlugin

# Loaded BY PATH at call time, never named as classes: this plugin registers at editor boot, and
# a class-name reference would compile the whole workflow/doctor subtree (importer + compiler)
# right there. Right-click latency absorbs the one-time load instead; load() caches afterwards.
const WORKFLOW_PATH: String = "res://addons/eventforge/editor/workflow_entry_points.gd"
const PROJECT_DOCTOR_PATH: String = "res://addons/eventforge/project_doctor.gd"
const SCANNER_PATH: String = "res://addons/eventsheet/ace/project_scanner.gd"
const SHIPPED_SCRIPTS_PATH: String = "res://addons/eventsheet/ace/shipped_scripts.gd"
const L10N_PATH: String = "res://addons/eventsheet/editor/l10n.gd"
const THEME_FILES_PATH: String = "res://addons/eventsheet/theme/theme_files.gd"
const PREVIEW_BEHAVIOURS_PATH: String = "res://addons/eventforge/editor/preview_behaviours.gd"
const TABLE_CONVERSION_PATH: String = "res://addons/eventforge/table_conversion.gd"
const MOMENT_CONVERSION_PATH: String = "res://addons/eventforge/moment_conversion.gd"

var slot: int = -1
var open_sheet: Callable = Callable()    # Callable(path: String)
var attach_sheet: Callable = Callable()  # Callable(node: Node)
var goto_row: Callable = Callable()      # Callable(script_path: String)
var create_sheet: Callable = Callable()  # Callable(directory: String)
var create_tool: Callable = Callable()   # Callable(directory: String)
var connect_signal: Callable = Callable()  # Callable(node: Node)
var open_workspace: Callable = Callable()  # Callable(scene_path: String)
var show_events: Callable = Callable()   # Callable(node: Node)
var use_in_sheets: Callable = Callable()  # Callable(script_path: String)
var edit_theme: Callable = Callable()    # Callable(theme_path: String)


func _popup_menu(paths: PackedStringArray) -> void:
	match slot:
		EditorContextMenuPlugin.CONTEXT_SLOT_SCENE_TREE:
			if paths.size() == 1:
				add_context_menu_item("Attach Event Sheet", _on_attach_requested)
				# Wiring a signal into events, right where signals are wired: offered when
				# the selected node's script pairs with (or is) a sheet.
				add_context_menu_item("Connect Signal to Event Sheet...", _on_connect_signal_requested)
				# The Scene dock's half of the two-way link: right-click a node and read the
				# events that are about it, with the sheet already filtered to that object.
				add_context_menu_item("Show events", _on_show_events_requested)
				# Behaviours with a Preview button, played together: the same button each one carries
				# in its own Inspector, so this works for any pack that has it and does nothing else.
				var previewing: Array[Node] = _previewing_behaviours_of_selection()
				if not previewing.is_empty():
					var words: GDScript = load(L10N_PATH)
					add_context_menu_item(words.translate("Preview its behaviours"), _on_preview_behaviours_requested, _editor_icon("Play"))
					add_context_menu_item(words.translate("Stop previews"), _on_stop_previews_requested, _editor_icon("Stop"))
		EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM:
			# Right-clicking ANY .gd (or a sheet .tres) in the FileSystem offers "Open as Event Sheet" -
			# a GDScript-backed sheet opens an arbitrary script losslessly. The Script glyph makes the item
			# easy to spot among Godot's native file actions.
			if should_offer_open_as_sheet(slot, paths):
				add_context_menu_item("Open as Event Sheet", _on_open_requested, _open_as_sheet_icon())
			# A scene is a unit of work, not one file: "Open its sheets" opens the whole
			# layout and every script in it as one named tab group.
			if should_offer_open_workspace(slot, paths):
				add_context_menu_item("Open its sheets", _on_open_workspace_requested, _open_as_sheet_icon())
			# A script of yours gives sheets rows with one click; once it does, the entry opens its page.
			if should_offer_use_in_sheets(slot, paths):
				add_context_menu_item(use_in_sheets_text(paths[0]), _on_use_in_sheets_requested, _open_as_sheet_icon())
			# A theme file opens in the Theme Editor from here. Double-clicking one is left to Godot, so the
			# Inspector keeps editing it and a theme shown there never pulls the workspace forward.
			if should_offer_edit_theme(slot, paths):
				add_context_menu_item(load(L10N_PATH).translate("Edit in Theme Editor"), _on_edit_theme_requested, _open_as_sheet_icon())
			# An old moment file becomes a Juice list from here, in place, as one undo step.
			var old_moments: PackedStringArray = old_moment_files(slot, paths)
			if not old_moments.is_empty():
				add_context_menu_item(load(L10N_PATH).translate("Make a Juice list"), _on_make_juice_list_requested, _open_as_sheet_icon())
			# An old loot or random table moves its rows to the typed list from here, in place, as one undo step.
			if not old_table_files(slot, paths).is_empty():
				add_context_menu_item(load(L10N_PATH).translate("Turn table over"), _on_turn_table_over_requested, _open_as_sheet_icon())
			# A script that names a class can be made a kind of: the new sheet extends it.
			var kind_parent: String = class_declared_in(paths)
			if not kind_parent.is_empty():
				add_context_menu_item(kind_menu_text(kind_parent), _on_new_kind_requested, _open_as_sheet_icon())
		EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM_CREATE:
			# The FileSystem "Create New >" submenu: sit "Event Sheet..." beside the native
			# Folder/Scene/Script/Resource/TextFile entries. The ellipsis matches the siblings
			# (it opens a name + starter dialog). Always offered - creating a file needs no selection.
			if should_offer_create_sheet(slot):
				add_context_menu_item("Event Sheet...", _on_create_sheet_requested, _open_as_sheet_icon())
				add_context_menu_item(load(L10N_PATH).translate("Editor Tool..."), _on_create_tool_requested, _open_as_sheet_icon())
		EditorContextMenuPlugin.CONTEXT_SLOT_SCRIPT_EDITOR:
			# The Shader Editor's list asks this slot too from Godot 4.8, and a shader is no sheet.
			if should_offer_open_as_sheet(slot, paths):
				add_context_menu_item("Open as Event Sheet", _on_open_requested, _open_as_sheet_icon())
			for path: String in paths:
				if not load(PROJECT_DOCTOR_PATH).sheet_for_script(path).is_empty():
					add_context_menu_item("Go to Sheet Row", _on_goto_row_requested)
					break


## True when this slot + paths should offer "Use in event sheets": the FileSystem, one script of the
## project that is not the plugin's own and not a shipped behaviour. Pure + static, so the decision is
## unit-testable without the editor-only plugin.
static func should_offer_use_in_sheets(menu_slot: int, paths: PackedStringArray) -> bool:
	if menu_slot != EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM or paths.size() != 1:
		return false
	var path: String = paths[0]
	if not path.begins_with("res://") or path.get_extension().to_lower() != "gd":
		return false
	return not load(SHIPPED_SCRIPTS_PATH).is_shipped(path)


## True when this slot + paths should offer "Edit in Theme Editor": the FileSystem, exactly one file, and
## that file is an event sheet theme (read from its first line, never loaded). Pure + static, so the
## decision is unit-testable without the editor-only plugin.
static func should_offer_edit_theme(menu_slot: int, paths: PackedStringArray) -> bool:
	if menu_slot != EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM or paths.size() != 1:
		return false
	return load(THEME_FILES_PATH).is_theme_file(paths[0])


## The selected files that are old moment files, or none: only .tres files are looked at (their first line), and
## never a folder, because a right-click must not walk a large project. The Doctor does the whole project.
static func old_moment_files(menu_slot: int, paths: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if menu_slot != EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM or paths.size() > 50:
		return found
	var conversion: GDScript = load(MOMENT_CONVERSION_PATH)
	if not conversion.can_convert():
		return found
	for path: String in paths:
		if path.get_extension().to_lower() == "tres" and conversion.is_old_moment_file(path):
			found.append(path)
	return found


## The selected files that are data tables (loot, random, price, stat, ability, skin, quest, skill tree, encounter) still
## holding their rows the old way, or none. Only .tres
## files whose first line names a table class are loaded, and never a folder.
static func old_table_files(menu_slot: int, paths: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if menu_slot != EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM or paths.size() > 50:
		return found
	var conversion: GDScript = load(TABLE_CONVERSION_PATH)
	var named: PackedStringArray = PackedStringArray()
	for path: String in paths:
		if (conversion.TABLES as Dictionary).has(conversion.class_of_file(path)):
			named.append(path)
	return conversion.old_files_among(named)


func _on_turn_table_over_requested(targets: Variant) -> void:
	if targets is PackedStringArray:
		var conversion: GDScript = load(TABLE_CONVERSION_PATH)
		conversion.convert_files(conversion.old_files_among(targets as PackedStringArray), load(L10N_PATH).translate("Turn old tables over"))


func _on_make_juice_list_requested(targets: Variant) -> void:
	if targets is PackedStringArray:
		var conversion: GDScript = load(MOMENT_CONVERSION_PATH)
		conversion.convert_files(conversion.old_files_among(targets as PackedStringArray), load(L10N_PATH).translate("Turn old moment files into Juice lists"))


func _on_edit_theme_requested(targets: Variant) -> void:
	if not edit_theme.is_valid() or not (targets is PackedStringArray):
		return
	var paths: PackedStringArray = targets as PackedStringArray
	if not paths.is_empty():
		edit_theme.call(paths[0])


## The entry's words: it acts at once for a script not yet in use, and reads with an ellipsis (it opens
## the page) for one that already lists itself or has been used.
static func use_in_sheets_text(path: String) -> String:
	var l10n: GDScript = load(L10N_PATH)
	if load(SCANNER_PATH).script_is_in_use(path):
		return l10n.translate("Use in event sheets…")
	return l10n.translate("Use in event sheets")


## The class a single selected script names (`class_name Enemy` gives "Enemy"), or "" when the
## selection is not exactly one script that publishes a class. Static so a test asks it without the
## editor-only plugin.
static func class_declared_in(paths: PackedStringArray) -> String:
	if paths.size() != 1 or paths[0].get_extension().to_lower() != "gd":
		return ""
	for info: Dictionary in ProjectSettings.get_global_class_list():
		if str(info.get("path", "")) == paths[0]:
			return str(info.get("class", ""))
	return ""


## The menu item's words, in the vocabulary the sheet reads in.
static func kind_menu_text(parent_text: String) -> String:
	var familiar: bool = false
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		familiar = bool(EditorInterface.get_editor_settings().get_project_metadata("eventsheets", "familiar_words", false))
	return ("New kind of %s…" if familiar else "New script extending %s…") % parent_text


## True when this slot + paths should offer "Open as Event Sheet". Pure + static so the decision is
## unit-testable WITHOUT instantiating this editor-only plugin: the script editor offers it for a script
## (from Godot 4.8 the Shader Editor's list asks the same slot, and is offered nothing), and the FileSystem offers it whenever any selected path is a .gd or an
## EventSheet .tres (per EventSheetWorkflow.is_openable_as_sheet).
static func should_offer_open_as_sheet(menu_slot: int, paths: PackedStringArray) -> bool:
	if menu_slot == EditorContextMenuPlugin.CONTEXT_SLOT_SCRIPT_EDITOR:
		for path: String in paths:
			if path.get_extension().to_lower() == "gd":
				return true
		return false
	if menu_slot == EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM:
		for path: String in paths:
			if load(WORKFLOW_PATH).is_openable_as_sheet(path):
				return true
	return false


## True when this slot should offer "Create New > Event Sheet". Pure + static so the decision is
## unit-testable without instantiating this editor-only plugin. Unlike "Open as Event Sheet", the
## create action needs no selection (it mints a new file), so it is offered in the FileSystem
## create slot and nowhere else.
static func should_offer_create_sheet(menu_slot: int) -> bool:
	return menu_slot == EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM_CREATE


## Resolves the right-clicked FileSystem target to a directory (the folder itself, or the folder
## holding a right-clicked file) and asks the plugin to create a new sheet there. Static + pure so
## the resolution is unit-testable; falls back to res:// when nothing usable comes through.
static func directory_from_targets(targets: Variant) -> String:
	var candidate: String = ""
	if targets is PackedStringArray and not (targets as PackedStringArray).is_empty():
		candidate = (targets as PackedStringArray)[0]
	elif targets is Array and not (targets as Array).is_empty():
		candidate = str((targets as Array)[0])
	candidate = candidate.strip_edges()
	if candidate.is_empty():
		return "res://"
	# A right-clicked FOLDER comes through as the directory itself (no file extension); a
	# right-clicked FILE resolves to its containing folder.
	if candidate.get_extension().is_empty() or DirAccess.dir_exists_absolute(candidate):
		return candidate
	var parent: String = candidate.get_base_dir()
	return parent if not parent.is_empty() else "res://"


## One of the editor's own icons by name (Play and Stop are the ones Godot's own scene menu entries wear); null headless / pre-theme.
static func _editor_icon(icon_name: String) -> Texture2D:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var editor_theme: Theme = EditorInterface.get_editor_theme()
		if editor_theme != null and editor_theme.has_icon(icon_name, "EditorIcons"):
			return editor_theme.get_icon(icon_name, "EditorIcons")
	return null


## The editor "Script" glyph for the menu item (a .gd opened as a sheet); null headless / pre-theme.
static func _open_as_sheet_icon() -> Texture2D:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var editor_theme: Theme = EditorInterface.get_editor_theme()
		if editor_theme != null and editor_theme.has_icon("Script", "EditorIcons"):
			return editor_theme.get_icon("Script", "EditorIcons")
	return null


func _on_goto_row_requested(targets: Variant) -> void:
	var entries: Array = entries_of(targets)
	if goto_row.is_valid() and not entries.is_empty():
		var entry: Variant = entries[0]
		goto_row.call((entry as Script).resource_path if entry is Script else str(entry))


## What a menu's callback was handed, as a list. The FileSystem hands paths and the Scene dock nodes, in
## an array; the script editor's list hands the script itself.
static func entries_of(targets: Variant) -> Array:
	if targets is PackedStringArray:
		return Array(targets as PackedStringArray)
	if targets is Array:
		return targets as Array
	return [targets] if targets is Resource else []


func _on_attach_requested(targets: Variant) -> void:
	if attach_sheet.is_valid() and targets is Array and not (targets as Array).is_empty() and (targets as Array)[0] is Node:
		attach_sheet.call((targets as Array)[0])


func _on_connect_signal_requested(targets: Variant) -> void:
	if connect_signal.is_valid() and targets is Array and not (targets as Array).is_empty() and (targets as Array)[0] is Node:
		connect_signal.call((targets as Array)[0])


## The behaviours under the one node selected in the Scene dock that carry a Preview button.
func _previewing_behaviours_of_selection() -> Array[Node]:
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return []
	var selected: Array[Node] = EditorInterface.get_selection().get_selected_nodes()
	if selected.size() != 1:
		return []
	return previewing_behaviours_under(selected[0])


## The behaviours below `node`, at any depth, that carry a Preview button (a pack's own `_preview_start` and
## `_preview_stop`) and act on `node` or on a node under it. Bounded, and leaves out the inside of instanced
## scenes that are not opened up. Static so a test asks it of plain nodes, without the editor-only plugin.
static func previewing_behaviours_under(node: Node) -> Array[Node]:
	var edited_root: Node = null
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		edited_root = EditorInterface.get_edited_scene_root()
	return load(PREVIEW_BEHAVIOURS_PATH).find(node, edited_root)


## "Preview its behaviours": presses Preview on each one, so a platform that bobs and spins shows both.
func _on_preview_behaviours_requested(targets: Variant) -> void:
	if not (targets is Array) or (targets as Array).is_empty() or not ((targets as Array)[0] is Node):
		return
	for behaviour: Node in previewing_behaviours_under((targets as Array)[0] as Node):
		behaviour.call("_preview_start")


## "Stop previews": presses Stop preview on each one, which puts the node back as it was.
func _on_stop_previews_requested(targets: Variant) -> void:
	if not (targets is Array) or (targets as Array).is_empty() or not ((targets as Array)[0] is Node):
		return
	for behaviour: Node in previewing_behaviours_under((targets as Array)[0] as Node):
		behaviour.call("_preview_stop")


func _on_show_events_requested(targets: Variant) -> void:
	if show_events.is_valid() and targets is Array and not (targets as Array).is_empty() and (targets as Array)[0] is Node:
		show_events.call((targets as Array)[0])


## "New kind of <Class>..." on a script: the New Event Sheet window opens in that script's folder
## with the class already in its "A kind of" field.
func _on_use_in_sheets_requested(targets: Variant) -> void:
	if not use_in_sheets.is_valid() or not (targets is PackedStringArray):
		return
	var paths: PackedStringArray = targets as PackedStringArray
	if not paths.is_empty():
		use_in_sheets.call(paths[0])


func _on_new_kind_requested(targets: Variant) -> void:
	if not create_sheet.is_valid() or not (targets is PackedStringArray):
		return
	var paths: PackedStringArray = targets as PackedStringArray
	var parent_text: String = class_declared_in(paths)
	if not parent_text.is_empty():
		create_sheet.call(paths[0].get_base_dir(), parent_text)


func _on_create_tool_requested(targets: Variant) -> void:
	if create_tool.is_valid():
		create_tool.call(directory_from_targets(targets))


func _on_create_sheet_requested(targets: Variant) -> void:
	if create_sheet.is_valid():
		create_sheet.call(directory_from_targets(targets))


## "Open its sheets" on a scene. Only ever one scene at a time: a workspace is named after
## the scene it opens, so two scenes are two gestures.
func _on_open_workspace_requested(targets: Variant) -> void:
	if not open_workspace.is_valid() or not (targets is PackedStringArray):
		return
	for path: String in (targets as PackedStringArray):
		if path.get_extension().to_lower() == "tscn":
			open_workspace.call(path)
			return


## True when this slot + paths should offer "Open its sheets": the FileSystem, and a scene among
## the selection. Pure + static so the decision is unit-testable without instantiating this
## editor-only plugin.
static func should_offer_open_workspace(menu_slot: int, paths: PackedStringArray) -> bool:
	if menu_slot != EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM:
		return false
	for path: String in paths:
		if path.get_extension().to_lower() == "tscn":
			return true
	return false


## Slot payloads differ (FileSystem sends paths, the script editor sends Script
## objects) - resolve both to a path.
func _on_open_requested(targets: Variant) -> void:
	if not open_sheet.is_valid():
		return
	for entry: Variant in entries_of(targets):
		var path: String = (entry as Script).resource_path if entry is Script else str(entry)
		if load(WORKFLOW_PATH).is_openable_as_sheet(path):
			open_sheet.call(path)
			return

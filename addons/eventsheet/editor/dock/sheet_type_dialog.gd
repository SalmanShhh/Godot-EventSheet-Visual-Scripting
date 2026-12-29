@tool
class_name EventSheetSheetTypeDialog
extends RefCounted
# The "Sheet Type" dialog: a discoverable alternative to the Inspector fields for choosing what a sheet
# compiles into (plain event sheet / custom node / behavior / editor tool / autoload / custom resource)
# and its identity, plus the composition wiring (tags / includes / uses / requires).
#
# ANTI-FATIGUE CONTRACT: the dialog shows only the fields the CHOSEN type actually consumes, mirroring
# apply_sheet_type_settings exactly (a plain sheet CLEARS class name/icon/description/family/tags; an
# Autoload/Editor Tool FORCES its host, so those fields hide). Hiding is visual only - every control is
# filled from the sheet at open() and its value passes through on Apply, so opening + Apply never
# mutates hidden state. The composition fields (tags / includes / uses / requires) live behind an
# Advanced switch that opens by itself when one of them is set; the @tool toggle sits with the identity
# fields. The Code box previews the compiled `class_name X extends Y` and validates the host class and
# class name as you type; the problem is one line under its field, and Apply stays off while it shows,
# so a sheet never ships the broken name it warned about.

## The least width of the window at 1x.
const WINDOW_WIDTH := 440.0
## The wrap width of the one-line problem under a field.
const PROBLEM_WIDTH := 360.0
## Lines of description shown before its box stops growing and scrolls its own text.
const DESCRIPTION_LINES := 4

var _dock: Control = null
var _sheet_type_dialog: ConfirmationDialog = null
var _sheet_type_option: OptionButton = null
var _sheet_type_name_edit: LineEdit = null
var _sheet_type_icon_edit: LineEdit = null
var _sheet_type_description_edit: TextEdit = null
var _sheet_type_host_edit: LineEdit = null
var _sheet_type_tool_check: CheckBox = null
var _sheet_type_family_check: CheckBox = null
var _sheet_type_tags_edit: LineEdit = null
var _sheet_type_includes_edit: LineEdit = null
var _sheet_type_uses_edit: LineEdit = null
var _sheet_type_requires_edit: LineEdit = null
var _sheet_type_autoload_edit: LineEdit = null
var _plugin_capabilities_box: VBoxContainer = null
var _plugin_capability_checks: Dictionary = {}
## The class line the sheet ships as, redrawn as the fields change.
var _code_edit: LineEdit = null
## The first problem the identity has, one line under the field it is about (the Works on box for an
## unknown class, the Name for everything else); Apply waits while either shows.
var _host_problem: EventSheetPopupUI.StateNote = null
var _name_problem: EventSheetPopupUI.StateNote = null
## What a new Name would rename elsewhere, said before Apply writes other files - the same sentence the
## head's Rename class dialog shows. Counted once per open, the first time the Name differs.
var _rename_reach: EventSheetPopupUI.StateNote = null
var _rename_reach_text: String = ""
var _advanced_switch: CheckButton = null
## The rows of the one grid by key: each is [label cell, field cell], shown and hidden together.
var _rows: Dictionary = {}

## One plain-English line per type, shown under the dropdown - what the choice MEANS, not its jargon.
const TYPE_HINTS: Array[String] = [
	"Plain events on whatever node this sheet is attached to.",
	"A new node type: appears in Godot's Add Node dialog with your icon.",
	"Attach under any node as a child - its events act on that parent.",
	"Runs inside the editor (File > Run), not in the game. Experimental.",
	"One always-on instance the whole game can call by name.",
	"A data asset type: each saved file of it is edited in the Inspector.",
	"Claims about your game that a runner checks and reports pass/fail on.",
	# The three tool types that are not "a chore you press Run on". They share the Editor Tools
	# vocabulary with index 3 and differ only in WHEN they run, which is what each line says first.
	"A plugin the editor switches on: it adds a dock, a Tools menu item, an object type.",
	"Runs when files are imported - fix up or check what just landed in the project.",
	"Runs when the project is exported - stamp a build, bake a file, strip debug content.",
	# The two remaining shapes. The add-on line names the six classes rather than the concept,
	# because "add-on" alone tells a reader nothing about which one they are choosing.
	"A piece a plugin hands the editor: an Inspector add-on, importer, thumbnail maker, debugger panel, context menu or view handle.",
	"A script the Godot binary runs headless from the command line, with arguments and an exit code.",
]

## What each type is CALLED, indexed by the same frozen type index TYPE_HINTS is. The list used to be
## twelve add_item() calls in the dialog builder; keeping the words here means the dropdown, the
## status lines and a test all read the same table.
const TYPE_LABELS: PackedStringArray = [
	"Event Sheet",                                    # plain: compiles onto the host node
	"Custom Node",                                    # class_name + @icon -> Create Node dialog
	"Behavior (acts on parent)",                      # Node component with `host`
	"Editor Tool",                                    # EXPERIMENTAL: events -> editor tooling
	"Autoload (always-on singleton)",                 # extends Node; registered project-wide
	"Custom Resource (data asset)",                   # extends Resource; each .tres is designer-editable
	"Test (asserts + verdict)",                       # extends Node + signal test_started
	"Editor Plugin (dock, menu item, object type)",   # extends EditorPlugin
	"Import Tool (runs on import)",                   # EditorScript + On File Imported
	"Export Hook (runs on export)",                   # EditorScript + On Project Export
	"Editor Add-on (Inspector, importer, thumbnails…)",
	"Command Tool (runs headless from the command line)",  # extends SceneTree
]

## The order the KIND dropdown reads in: the six kinds most sheets are, then a divider, then the
## kinds that make editor tooling. `-1` is the divider. The type INDEX is what a saved sheet
## round-trips through, so the list is reordered by carrying each index as the item's id rather than
## by renumbering anything.
const TYPE_ORDER: PackedInt32Array = [0, 1, 2, 4, 5, 6, -1, 3, 7, 8, 9, 10, 11]


## The tool types whose host the sheet does not get to choose, and what each is forced to. Index 3
## (Editor Tool) is here too: one table, so the dialog's preview line and the apply path cannot drift.
## An Import tool and an Export hook are both EditorScripts - a plain named handler the editor calls -
## while an Editor plugin is the engine's own EditorPlugin node.
## Appends index 11 (Command tool). Index 10 (Editor add-on) is deliberately absent: it is the
## one tool type whose host the sheet DOES choose.
const TOOL_TYPE_HOSTS: Dictionary = {
	3: "EditorScript",
	7: "EditorPlugin",
	8: "EditorScript",
	9: "EditorScript",
	11: "SceneTree",
}

## The type indices that are tool sheets - every one of them forces `@tool` on, whether or not
## it also forces a host. Index 10 is here and not in TOOL_TYPE_HOSTS for exactly that reason.
const TOOL_TYPE_INDICES: PackedInt32Array = [3, 7, 8, 9, 10, 11]

## What ticking each Editor-plugin capability seeds into the sheet: the trigger the editor calls, the
## action that adds the thing, and the action that takes it away again. Keyed by the checkbox order
## the four shapes an editor add-on can take (dock, Tools menu item, custom object type,
## Inspector button).
const PLUGIN_CAPABILITIES: Array[Dictionary] = [
	{"key": "dock", "label": "a dock", "add": "AddEditorDock", "remove": "RemoveEditorDock"},
	{"key": "menu_item", "label": "a Tools menu item", "add": "AddToolsMenuItem", "remove": "RemoveToolsMenuItem"},
	{"key": "object_type", "label": "a custom object type", "add": "AddEditorObjectType", "remove": "RemoveEditorObjectType"},
	{"key": "inspector", "label": "an Inspector button", "add": "AddEditorInspectorPlugin", "remove": "RemoveEditorInspectorPlugin"},
]

## The curated "what does this sheet control?" shortlist for the host Choose menu - friendly words
## first, the Godot class in parentheses, so a newcomer picks by meaning instead of memorized names.
const COMMON_HOSTS: Array[Dictionary] = [
	{"label": "2D Character - moves and collides (CharacterBody2D)", "host": "CharacterBody2D"},
	{"label": "2D Object - a sprite, prop, or point (Node2D)", "host": "Node2D"},
	{"label": "2D Physics Object - pushed by forces (RigidBody2D)", "host": "RigidBody2D"},
	{"label": "2D Area / Trigger - detects overlaps (Area2D)", "host": "Area2D"},
	{"label": "UI Control - buttons, labels, menus (Control)", "host": "Control"},
	{"label": "3D Character (CharacterBody3D)", "host": "CharacterBody3D"},
	{"label": "3D Object (Node3D)", "host": "Node3D"},
	{"label": "Invisible Manager - logic only (Node)", "host": "Node"},
]


func init(dock: Control) -> void:
	_dock = dock


func open() -> void:
	if _dock != null and _dock._current_sheet != null:
		_dock._head_actions.forget_class_scripts()
	if not _dock._ensure_sheet_for_editing():
		return
	_ensure_sheet_type_dialog()
	match EventSheetScriptIntent.of_sheet(_dock._current_sheet):
		EventSheetScriptIntent.Intent.EDITOR_TOOL:
			_select_type(editor_script_type_index(_dock._current_sheet))
		EventSheetScriptIntent.Intent.EDITOR_PLUGIN:
			_select_type(7)
		EventSheetScriptIntent.Intent.EDITOR_ADDON:
			_select_type(10)
		EventSheetScriptIntent.Intent.COMMAND_TOOL:
			_select_type(11)
		EventSheetScriptIntent.Intent.BEHAVIOUR:
			_select_type(2)
		EventSheetScriptIntent.Intent.AUTOLOAD:
			_select_type(4)
		EventSheetScriptIntent.Intent.TEST:
			_select_type(6)
		EventSheetScriptIntent.Intent.CUSTOM_RESOURCE:
			_select_type(5)
		EventSheetScriptIntent.Intent.CUSTOM_NODE:
			_select_type(1)
		_:
			_select_type(0)
	_sheet_type_name_edit.text = _dock._current_sheet.custom_class_name
	_sheet_type_icon_edit.text = _dock._current_sheet.custom_class_icon
	var facts: Dictionary = _dock._head_actions.head_facts()
	_sheet_type_description_edit.text = str(facts["description"])
	_sheet_type_host_edit.text = _dock._current_sheet.host_class if _dock._current_sheet.behavior_mode else str(facts["extends"])
	_sheet_type_tool_check.button_pressed = _dock._current_sheet.tool_mode
	_sheet_type_family_check.button_pressed = _dock._current_sheet.is_family
	_sheet_type_tags_edit.text = ", ".join(_dock._current_sheet.addon_tags)
	_sheet_type_includes_edit.text = ", ".join(PackedStringArray(_dock._current_sheet.includes))
	_sheet_type_uses_edit.text = ", ".join(PackedStringArray(_dock._current_sheet.uses_addons))
	_sheet_type_requires_edit.text = ", ".join(PackedStringArray(_dock._current_sheet.requires_behaviors))
	_sheet_type_autoload_edit.text = _dock._current_sheet.autoload_name
	_rename_reach_text = ""
	for key: String in _plugin_capability_checks:
		(_plugin_capability_checks[key] as CheckBox).button_pressed = sheet_has_capability(_dock._current_sheet, key)
	# The short form on every open, unless one of the rarely needed fields is already set.
	_set_more_expanded(has_advanced_settings(_dock._current_sheet))
	_refresh_type_ui()
	if _sheet_type_dialog.is_inside_tree():  # headless tests: the fields are filled, nothing to pop
		EventSheetPopupUI.popup_fitted(_sheet_type_dialog)


## True when the sheet sets anything that sits behind Advanced, which then opens by itself.
static func has_advanced_settings(sheet: EventSheetResource) -> bool:
	return sheet != null and (sheet.is_family or not sheet.addon_tags.is_empty() or not sheet.includes.is_empty()
		or not sheet.uses_addons.is_empty() or not sheet.requires_behaviors.is_empty())


## Which field rows the CHOSEN type shows - mirrors apply_sheet_type_settings field by field: a plain
## sheet clears the named-type identity so those fields hide; Editor Tool / Autoload force their host
## so the host row hides; Family only means something for node instances (custom node / behavior).
## Static and value-driven so tests pin it without building the dialog.
static func field_visibility(type_index: int) -> Dictionary:
	# A Test sheet is not a type anyone instantiates by name - it is a script a runner starts - so it
	# hides the class-name/icon pair a Create Node entry needs while keeping the description (what
	# this test covers) and forcing its own host, like Editor Tool and Autoload do.
	# The four tool types (3 / 7 / 8 / 9) force their own host, so the host row hides for them the
	# way it does for Autoload and Test; the Editor-plugin capability ticks are the one row only index
	# 7 shows, because they are the only choice an EditorPlugin sheet makes that a script cannot.
	return {
		"name": type_index != 0 and type_index != 6,
		"icon": type_index != 0 and type_index != 6,
		"description": type_index != 0,
		# Index 10 (Editor add-on) joins the host-showing list: which of Godot's add-on classes it
		# extends IS the choice that type makes, so hiding the field would hide the whole decision.
		"host": type_index in [0, 1, 2, 5, 10],
		"family": type_index in [1, 2],
		"autoload": type_index == 4,
		"plugin_capabilities": type_index == 7,
	}


## The live identity line: the compiled `class_name X extends Y` preview when everything is valid,
## or the FIRST problem as a plain "x ..." message. own_class_name is the sheet's already-saved name,
## excepted from the collision check (a saved sheet registers its own global class).
static func identity_preview(type_index: int, class_name_text: String, host_text: String, autoload_name: String, own_class_name: String = "") -> String:
	var shown: Dictionary = field_visibility(type_index)
	var class_name_value: String = class_name_text.strip_edges()
	var host_value: String = host_text.strip_edges()
	# A script is extended by its path in quotes, a class inside another one after a dot.
	if bool(shown.get("host", false)) and not host_value.is_empty() and not host_value.begins_with("\"") \
			and not _class_is_known(host_value.get_slice(".", 0)):
		var suggestion: String = _nearest_class(host_value)
		return "x Unknown class \"%s\"%s" % [host_value, (" - did you mean %s?" % suggestion) if not suggestion.is_empty() else ""]
	if bool(shown.get("name", false)) and not class_name_value.is_empty():
		if not EventSheetIdentifierRules.is_valid(class_name_value):
			return "x \"%s\" can't be a class name (letters/digits/underscores, no keywords)." % class_name_value
		if class_name_value != own_class_name and _class_is_known(class_name_value):
			return "x \"%s\" is already a class name - pick another." % class_name_value
	var effective_host: String = host_value
	if TOOL_TYPE_HOSTS.has(type_index):
		effective_host = str(TOOL_TYPE_HOSTS[type_index])
	elif type_index == 6:
		effective_host = "Node"
	elif type_index == 4:
		effective_host = "Node"
	elif type_index == 10 and effective_host.is_empty():
		# An add-on with nothing typed yet is most often an Inspector add-on, and a preview
		# reading "extends Node" would be a lie about what the sheet will compile to.
		effective_host = "EditorInspectorPlugin"
	elif type_index == 5 and not EventSheetScriptIntent.is_resource_host(effective_host):
		effective_host = "Resource"
	elif effective_host.is_empty():
		effective_host = "Node"
	var preview: String = "extends %s" % effective_host
	if not class_name_value.is_empty() and type_index != 0:
		preview = "class_name %s %s" % [class_name_value, preview]
	if type_index == 4 and not autoload_name.strip_edges().is_empty():
		preview += "  -  autoload \"%s\"" % autoload_name.strip_edges()
	return "Ships as:  %s" % preview


## Which of the three EditorScript type indices a sheet already IS. All three compile to the
## same `@tool extends EditorScript`; what tells them apart is the moment the editor calls them, so
## the trigger the sheet carries is the honest answer. A tool with neither is the plain Editor Tool
## (index 3) - the one you press Run on. Static + value-driven so a test pins it without a dialog.
static func editor_script_type_index(sheet: EventSheetResource) -> int:
	if sheet == null:
		return 3
	for entry: Variant in sheet.events:
		var event: EventRow = entry as EventRow
		if event == null:
			continue
		match event.trigger_id:
			"OnFileImported":
				return 8
			"OnProjectExport":
				return 9
	return 3


## True when the sheet already carries the ADD action for an Editor-plugin capability, so reopening
## the Sheet Type dialog shows the ticks the sheet actually has and OK never seeds a second copy.
static func sheet_has_capability(sheet: EventSheetResource, capability_key: String) -> bool:
	if sheet == null:
		return false
	var add_id: String = ""
	for capability: Dictionary in PLUGIN_CAPABILITIES:
		if str(capability["key"]) == capability_key:
			add_id = str(capability["add"])
	if add_id.is_empty():
		return false
	for entry: Variant in sheet.events:
		var event: EventRow = entry as EventRow
		if event == null:
			continue
		for action: Variant in event.actions:
			if action is ACEAction and (action as ACEAction).ace_id == add_id:
				return true
	return false


## True when the name is an engine class OR a project class_name (user scripts register globally).
static func _class_is_known(type_name: String) -> bool:
	if ClassDB.class_exists(type_name):
		return true
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if str(entry.get("class", "")) == type_name:
			return true
	return false


## Case-insensitive nearest engine-class match for typo help ("CharcterBody2D" -> CharacterBody2D),
## via the built-in bigram String.similarity(). Below the threshold no suggestion is offered - a
## wrong guess is worse than none. An exact case-insensitive hit scores 1.0 and always wins.
static func _nearest_class(typed: String) -> String:
	var lower: String = typed.to_lower()
	var best: String = ""
	var best_score: float = 0.74
	for engine_class: String in ClassDB.get_class_list():
		var score: float = lower.similarity(engine_class.to_lower())
		if score > best_score:
			best_score = score
			best = engine_class
	return best


## As-you-type host suggestions. Empty text offers the curated shortlist (steer first, type later).
## Typed text ranks case-insensitive PREFIX matches before substring matches, drawn from the classes
## that make sense as a host - Node or Resource family, instantiable (filters out servers and
## abstract engine machinery a beginner should never land on) - plus the project's own class_name
## scripts (injectable for tests; defaults to the live global class list). Free text always wins:
## suggestions steer, they never block.
static func host_candidates(typed: String, project_classes: Array = [], limit: int = 8) -> PackedStringArray:
	var results: PackedStringArray = PackedStringArray()
	var trimmed: String = typed.strip_edges()
	if trimmed.is_empty():
		for entry: Dictionary in COMMON_HOSTS:
			results.append(str(entry["host"]))
			if results.size() >= limit:
				break
		return results
	var lower: String = trimmed.to_lower()
	var user_classes: Array = project_classes
	if user_classes.is_empty():
		for entry: Dictionary in ProjectSettings.get_global_class_list():
			user_classes.append(str(entry.get("class", "")))
	var prefix_hits: PackedStringArray = PackedStringArray()
	var substring_hits: PackedStringArray = PackedStringArray()
	for candidate: Variant in user_classes:
		_bucket_candidate(str(candidate), lower, prefix_hits, substring_hits)
	for engine_class: String in ClassDB.get_class_list():
		if not ClassDB.can_instantiate(engine_class):
			continue
		if not (ClassDB.is_parent_class(engine_class, "Node") or ClassDB.is_parent_class(engine_class, "Resource")):
			continue
		_bucket_candidate(engine_class, lower, prefix_hits, substring_hits)
	prefix_hits.sort()
	substring_hits.sort()
	for hit: String in prefix_hits:
		if results.size() < limit:
			results.append(hit)
	for hit: String in substring_hits:
		if results.size() < limit and not results.has(hit):
			results.append(hit)
	return results


static func _bucket_candidate(candidate: String, lower_typed: String, prefix_hits: PackedStringArray, substring_hits: PackedStringArray) -> void:
	if candidate.is_empty():
		return
	var candidate_lower: String = candidate.to_lower()
	if candidate_lower == lower_typed:
		return  # already typed exactly - suggesting it back is noise
	if candidate_lower.begins_with(lower_typed):
		prefix_hits.append(candidate)
	elif candidate_lower.contains(lower_typed):
		substring_hits.append(candidate)


## The chosen KIND, as the frozen type index. The dropdown is ordered for reading (the common six,
## a divider, then the editor kinds) and carries each type index as its item id, so what a sheet
## round-trips through is never the position in a list.
func _selected_type() -> int:
	var chosen: int = _sheet_type_option.get_selected_id()
	return chosen if chosen >= 0 else 0


## Selects a KIND by its frozen type index.
func _select_type(type_index: int) -> void:
	for item: int in range(_sheet_type_option.item_count):
		if _sheet_type_option.get_item_id(item) == type_index:
			_sheet_type_option.select(item)
			return


func _ensure_sheet_type_dialog() -> void:
	if _sheet_type_dialog != null:
		return
	_sheet_type_dialog = ConfirmationDialog.new()
	_sheet_type_dialog.title = EventSheetL10n.translate("Sheet Type")
	_sheet_type_dialog.ok_button_text = EventSheetL10n.translate("Apply")
	_sheet_type_dialog.dialog_hide_on_ok = false
	_sheet_type_dialog.visible = false
	_sheet_type_dialog.confirmed.connect(_on_sheet_type_confirmed)
	_dock.add_child(_sheet_type_dialog)
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size.x = EventSheetPalette.scaled_f(WINDOW_WIDTH)
	_sheet_type_dialog.add_child(box)
	# Drop a Scene-dock node ANYWHERE on the dialog and Works on takes its class - the
	# fastest honest answer to "what do I type here?" is the node you meant.
	box.set_drag_forwarding(Callable(), _can_drop_node, _drop_node)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	_sheet_type_option = OptionButton.new()
	for type_index: int in TYPE_ORDER:
		if type_index < 0:
			_sheet_type_option.add_separator()
			continue
		_sheet_type_option.add_item(EventSheetL10n.translate(TYPE_LABELS[type_index]), type_index)
		_sheet_type_option.set_item_tooltip(_sheet_type_option.item_count - 1,
			EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(TYPE_HINTS[type_index])))
	_sheet_type_option.item_selected.connect(func(_index: int) -> void: _refresh_type_ui())
	_add_row(grid, "kind", "Kind", _sheet_type_option)
	_sheet_type_name_edit = _line("PatrolBehavior")
	_add_row(grid, "name", "Name", _sheet_type_name_edit,
		"How this script is known to the project and the Add Node dialog. Letters, digits and underscores; it must not be a class Godot already has.")
	_name_problem = _add_problem(grid)
	_rename_reach = _add_problem(grid)
	_add_row(grid, "host", "Works on", _build_host_field(),
		"The class this sheet builds on: everything that class can do, this sheet can do. Type to get suggestions, or drop a node from the Scene dock onto this dialog.")
	_host_problem = _add_problem(grid)
	_sheet_type_icon_edit = _line("res://icons/patrol.svg")
	var icon_line: HBoxContainer = _with_button(_sheet_type_icon_edit, "Folder", "Choose a file…",
		func() -> void: EventSheetPopupUI.browse_file(_dock, ["*.svg, *.png, *.webp"],
			func(path: String) -> void: _sheet_type_icon_edit.text = path))
	_add_row(grid, "icon", "Icon", icon_line,
		"The image Godot shows for this class in the Scene dock and the Add Node dialog. Any res:// image.")
	_sheet_type_description_edit = TextEdit.new()
	_sheet_type_description_edit.placeholder_text = EventSheetL10n.translate("Shown in Create New Node")
	_sheet_type_description_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_sheet_type_description_edit.text_changed.connect(_fit_description)
	_sheet_type_description_edit.gui_input.connect(_tab_moves_on)
	_add_row(grid, "description", "Description", _sheet_type_description_edit,
		"One or two sentences saying what this sheet is. Godot shows them in the Create Node dialog, and the sheet's head shows them on its own band.")
	_sheet_type_autoload_edit = _line("GameState")
	_add_row(grid, "autoload", "Autoload name", _sheet_type_autoload_edit,
		"The name every other sheet writes to reach this one. It lives in project.godot, not in this file.")
	# What an Editor plugin ADDS to the editor. Ticking a box is the whole authoring gesture: on
	# Apply the sheet arrives with the pair of events that capability needs (add it when the plugin is
	# enabled, take it away again when it is disabled). Seeding is additive and idempotent - a box
	# whose actions are already on the sheet writes nothing, so reopening the dialog is safe.
	_plugin_capabilities_box = VBoxContainer.new()
	for capability: Dictionary in PLUGIN_CAPABILITIES:
		var check: CheckBox = CheckBox.new()
		check.text = EventSheetL10n.translate(str(capability["label"]))
		check.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(
			"Each tick arrives as a pair of events: added when the plugin is enabled, removed when it is disabled."))
		_plugin_capabilities_box.add_child(check)
		_plugin_capability_checks[str(capability["key"])] = check
	_add_row(grid, "plugin_capabilities", "Adds", _plugin_capabilities_box)
	_sheet_type_tool_check = CheckBox.new()
	_sheet_type_tool_check.text = EventSheetL10n.translate("Runs in the editor too")
	_add_row(grid, "tool", "Editor", _sheet_type_tool_check,
		"@tool: the script runs inside the editor as well as in the game, so its events fire while you are building the scene.")
	_code_edit = LineEdit.new()
	_code_edit.editable = false
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if theme != null and theme.has_font("source", "EditorFonts"):
		_code_edit.add_theme_font_override("font", theme.get_font("source", "EditorFonts"))
	_add_row(grid, "code", "Code", _code_edit)
	_advanced_switch = CheckButton.new()
	_advanced_switch.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_advanced_switch.toggled.connect(func(pressed: bool) -> void: _set_more_expanded(pressed))
	_add_row(grid, "advanced", "Advanced", _advanced_switch, "", false)
	# Family flag (horizontal abstraction): a named sheet's instances are collected into
	# group family_<class>, so other sheets can write ONE rule over all of them ("for each Enemy: …").
	_sheet_type_family_check = CheckBox.new()
	_sheet_type_family_check.text = EventSheetL10n.translate("One rule can target every instance")
	_add_row(grid, "family", "Family", _sheet_type_family_check,
		"Every instance joins one group named after the class, so another sheet can write one rule over all of them.")
	_sheet_type_tags_edit = _line("movement, retro, jam")
	_add_row(grid, "tags", "Tags", _sheet_type_tags_edit, "Words to find this add-on by, separated by commas.")
	_sheet_type_includes_edit = _line("res://shared/enemy.tres")
	_add_row(grid, "includes", "Includes", _sheet_type_includes_edit,
		"Add-on sheets compiled into this one, as paths separated by commas.")
	_sheet_type_uses_edit = _line("ScreenShake, MathHelpers")
	_add_row(grid, "uses", "Uses", _sheet_type_uses_edit,
		"Add-on classes this sheet owns a helper instance of, separated by commas.")
	_sheet_type_requires_edit = _line("ScreenShake")
	_add_row(grid, "requires", "Requires", _sheet_type_requires_edit,
		"Sibling behaviours this one needs. A warning badge shows when one is missing.")
	for edit: LineEdit in [_sheet_type_name_edit, _sheet_type_host_edit, _sheet_type_autoload_edit]:
		edit.text_changed.connect(func(_text: String) -> void: _refresh_identity_preview())
	for edit: LineEdit in [_sheet_type_name_edit, _sheet_type_host_edit, _sheet_type_autoload_edit,
			_sheet_type_icon_edit, _sheet_type_tags_edit, _sheet_type_includes_edit,
			_sheet_type_uses_edit, _sheet_type_requires_edit]:
		_sheet_type_dialog.register_text_enter(edit)
		edit.keep_editing_on_text_submit = true


static func _line(placeholder: String) -> LineEdit:
	var edit: LineEdit = LineEdit.new()
	edit.placeholder_text = placeholder
	return edit


## One row of the grid: the name with a colon, the field, and the help as the tooltip of both.
func _add_row(grid: GridContainer, key: String, words: String, field: Control, help: String = "",
		colon: bool = true) -> void:
	var label: Label = Label.new()
	label.text = EventSheetL10n.translate(words) + (":" if colon else "")
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if field is VBoxContainer else Control.SIZE_FILL
	if not help.is_empty():
		var said: String = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate(help))
		label.tooltip_text = said
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		field.tooltip_text = said
		if field is HBoxContainer:
			(field.get_child(0) as Control).tooltip_text = said
	grid.add_child(label)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not (field is CheckButton) else Control.SIZE_SHRINK_BEGIN
	grid.add_child(field)
	_rows[key] = [label, field]


## The one line under a field, lined up with the field rather than its name. Hidden until it says something.
func _add_problem(grid: GridContainer) -> EventSheetPopupUI.StateNote:
	var under: Control = Control.new()
	under.visible = false
	grid.add_child(under)
	var note: EventSheetPopupUI.StateNote = EventSheetPopupUI.StateNote.new(EventSheetPalette.scaled_f(PROBLEM_WIDTH))
	note.plain = true
	grid.add_child(note)
	note.visibility_changed.connect(func() -> void: under.visible = note.visible)
	return note


func _show_row(key: String, shown: bool) -> void:
	for cell: Control in _rows[key]:
		cell.visible = shown


## A field with one icon button after it (words stand in where the editor's icons are not there).
func _with_button(field: LineEdit, icon_name: String, help: String, on_pressed: Callable) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(field)
	var button: Button = Button.new()
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if theme != null and theme.has_icon(icon_name, "EditorIcons"):
		button.icon = theme.get_icon(icon_name, "EditorIcons")
	else:
		button.text = "…"
	button.tooltip_text = EventSheetL10n.translate(help)
	button.pressed.connect(on_pressed)
	line.add_child(button)
	return line


func _build_host_field() -> HBoxContainer:
	_sheet_type_host_edit = _line("CharacterBody2D")
	# As-you-type class suggestions, through the ONE completion popup every field in this editor
	# uses: the caret stays in the LineEdit, Tab or Enter accepts, Escape keeps what was typed. The
	# list is this field's own curated one - the classes that make sense to extend - carrying each
	# class's editor icon, and for the common ones what each is, in words.
	EventSheetCompletionPopup.attach_entries(_sheet_type_host_edit, func(typed: String) -> Array[Dictionary]:
		var offered: Array[Dictionary] = []
		for candidate: String in host_candidates(typed):
			offered.append({"text": candidate, "detail": _common_words(candidate),
				"kind": EventSheetCompletions.KIND_CLASS, "icon": _class_icon(candidate)})
		return offered)
	return _with_button(_sheet_type_host_edit, "ClassList", "Choose a class…", _pick_host_class)


## "2D Character - moves and collides" for a class of the curated shortlist, "" for any other.
static func _common_words(class_id: String) -> String:
	for entry: Dictionary in COMMON_HOSTS:
		if str(entry["host"]) == class_id:
			return EventSheetL10n.translate(str(entry["label"])).get_slice(" (", 0)
	return ""


## Godot's own Create New Node window, started on what the box holds. A script it hands back goes in
## as its class_name, because the head of the sheet writes a type and not a path.
func _pick_host_class() -> void:
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return
	var base: StringName = &"Node"
	if _selected_type() == 5:
		base = &"Resource"
	elif _selected_type() == 10:
		base = &"Object"
	var window: Window = _sheet_type_dialog
	# Two exclusive windows cannot share one parent, so this dialog steps aside while the other is open.
	window.exclusive = false
	Engine.get_singleton("EditorInterface").popup_create_dialog(func(chosen: Variant) -> void:
		var picked: String = str(chosen)
		if picked.begins_with("res://"):
			var script: Script = load(picked) as Script
			picked = str(script.get_global_name()) if script != null else ""
		if not picked.is_empty():
			_sheet_type_host_edit.text = picked
			_refresh_identity_preview(),
		base, _sheet_type_host_edit.text.strip_edges(), EventSheetL10n.translate("Choose a class…"), [])
	for create_window: Node in window.get_tree().root.find_children("*", "CreateDialog", true, false):
		var create: Window = create_window as Window
		if create != null and create.visible:
			create.visibility_changed.connect(func() -> void:
				if not create.visible and is_instance_valid(window):
					window.set_deferred("exclusive", true), CONNECT_ONE_SHOT)


## Tab leaves the description for the next field, as it does from every other box.
func _tab_moves_on(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or (key.keycode != KEY_TAB and key.keycode != KEY_BACKTAB):
		return
	_sheet_type_description_edit.accept_event()
	var back: bool = key.shift_pressed or key.keycode == KEY_BACKTAB
	var next: Control = _sheet_type_description_edit.find_prev_valid_focus() if back \
		else _sheet_type_description_edit.find_next_valid_focus()
	if next != null:
		next.grab_focus()


## The description box is as tall as what it holds, up to a few lines; past that it scrolls its text.
func _fit_description() -> void:
	var edit: TextEdit = _sheet_type_description_edit
	var lines: int = edit.get_line_count()
	for line: int in edit.get_line_count():
		lines += edit.get_line_wrap_count(line)
	var long: bool = lines > DESCRIPTION_LINES
	edit.scroll_fit_content_height = not long
	var box: StyleBox = edit.get_theme_stylebox("normal")
	var around: float = box.get_minimum_size().y if box != null else 0.0
	edit.custom_minimum_size.y = edit.get_line_height() * DESCRIPTION_LINES + around if long else 0.0
	_refit()


## The window closes up again when a line or a row goes away.
func _refit() -> void:
	if _sheet_type_dialog != null and _sheet_type_dialog.visible:
		_refit_on_screen.call_deferred()


## As tall as the rows it now shows, and moved up when that would put its buttons off the screen.
func _refit_on_screen() -> void:
	if _sheet_type_dialog == null:
		return
	_sheet_type_dialog.reset_size()
	EventSheetWindowPlacement.keep_on_screen(_sheet_type_dialog)


## Applies the chosen type's field set. Values are never touched - hiding is purely visual, so Apply
## without edits round-trips the sheet unchanged.
func _refresh_type_ui() -> void:
	var type_index: int = _selected_type()
	var shown: Dictionary = field_visibility(type_index)
	for key: String in ["name", "icon", "description", "host", "autoload", "plugin_capabilities"]:
		_show_row(key, bool(shown[key]))
	_show_row("family", bool(shown["family"]) and _advanced_switch.button_pressed)
	_sheet_type_option.tooltip_text = EventSheetPopupUI.wrapped_tooltip(
		EventSheetL10n.translate(TYPE_HINTS[type_index]))
	_fit_description()
	_refresh_identity_preview()
	_refit()


## The editor's own icon for a class, or its Script glyph for one the editor has no picture of -
## the same visual language as Godot's Create Node dialog, so a class is recognisable at a glance.
## Null outside the editor, where a suggestion is simply drawn as text.
func _class_icon(class_id: String) -> Texture2D:
	if _dock == null:
		return null
	var icon_name: String = class_id if _dock.has_theme_icon(class_id, "EditorIcons") else "Script"
	return _dock.get_theme_icon(icon_name, "EditorIcons") if _dock.has_theme_icon(icon_name, "EditorIcons") else null


## Scene-dock node drag payloads carry {type: "nodes", nodes: [NodePath...]}.
func _can_drop_node(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and str((data as Dictionary).get("type", "")) == "nodes" \
		and not ((data as Dictionary).get("nodes", []) as Array).is_empty()


func _drop_node(_at_position: Vector2, data: Variant) -> void:
	var node_paths: Array = (data as Dictionary).get("nodes", [])
	var dropped: Node = _dock.get_node_or_null(node_paths[0]) if not node_paths.is_empty() else null
	if dropped == null:
		return
	# The host class the node ACTUALLY is: its script's class_name when it has one (that is the
	# class a sheet would be controlling), else the engine class.
	var host_class: String = ""
	var node_script: Script = dropped.get_script() as Script
	if node_script != null:
		host_class = str(node_script.get_global_name())
	if host_class.is_empty():
		host_class = dropped.get_class()
	var shown: Dictionary = field_visibility(_selected_type())
	if not bool(shown.get("host", false)):
		_dock._set_status("%s doesn't take a host class - the dropped node's %s was not applied." % [
			TYPE_LABELS[_selected_type()], host_class], true)
		return
	_sheet_type_host_edit.text = host_class
	_refresh_identity_preview()
	_dock._set_status("Host set from the dropped node: %s (%s)." % [dropped.name, host_class])


func _refresh_identity_preview() -> void:
	var own_class_name: String = _dock._current_sheet.custom_class_name if _dock._current_sheet != null else ""
	var preview: String = identity_preview(_selected_type(), _sheet_type_name_edit.text,
		_sheet_type_host_edit.text, _sheet_type_autoload_edit.text, own_class_name)
	var blocked: bool = preview_blocks_apply(preview)
	# An unknown class is the only problem Works on owns; every other one is the Name's.
	var host_bad: bool = blocked and preview.begins_with("x Unknown class")
	_code_edit.text = code_line(preview, _sheet_type_name_edit.text, _sheet_type_host_edit.text)
	_code_edit.tooltip_text = _code_edit.text
	_host_problem.say(preview.trim_prefix("x ") if host_bad else "")
	_name_problem.say(preview.trim_prefix("x ") if blocked and not host_bad else "")
	EventSheetPopupUI.mark_field(_sheet_type_host_edit, host_bad)
	EventSheetPopupUI.mark_field(_sheet_type_name_edit, blocked and not host_bad)
	# A new name a function already uses for something of its own is not written.
	var clash: String = ""
	if not blocked and bool(field_visibility(_selected_type()).get("name", false)):
		clash = _dock._head_actions.class_clash_line(own_class_name.strip_edges(), _sheet_type_name_edit.text.strip_edges())
		if not clash.is_empty():
			_name_problem.say(clash)
			EventSheetPopupUI.mark_field(_sheet_type_name_edit, true)
	_sheet_type_dialog.get_ok_button().disabled = blocked or not clash.is_empty()
	_refresh_rename_reach(own_class_name, blocked or not clash.is_empty())
	_refit()


## The class line the Code box shows: the preview's own line, or - while there is a problem - the line
## with a "?" where the field that is wrong goes.
static func code_line(preview: String, typed_name: String, typed_host: String) -> String:
	if not preview_blocks_apply(preview):
		return preview.trim_prefix("Ships as:  ")
	if not preview.begins_with("x Unknown class"):
		return "class_name ? extends %s" % (typed_host.strip_edges() if not typed_host.strip_edges().is_empty() else "Node")
	return "class_name %s extends ?" % typed_name.strip_edges() if not typed_name.strip_edges().is_empty() else "extends ?"


## A new Name on a named class renames every use of it, other files included, so the dialog says how
## far that reaches before Apply - not only on the status line once the files are written.
func _refresh_rename_reach(own_class_name: String, blocked: bool) -> void:
	var typed: String = _sheet_type_name_edit.text.strip_edges()
	var renaming: bool = bool(field_visibility(_selected_type()).get("name", false)) \
		and not own_class_name.strip_edges().is_empty() and not typed.is_empty() \
		and typed != own_class_name.strip_edges() and not blocked
	if renaming and _rename_reach_text.is_empty():
		_rename_reach_text = _dock._head_actions.class_rename_reach_text()
	_rename_reach.say(_rename_reach_text if renaming else "", EventSheetPopupUI.TONE_WARNING)


## True when the identity line is reporting a problem rather than a preview - the dialog's OK
## stays disabled for exactly as long as this holds.
static func preview_blocks_apply(preview_text: String) -> bool:
	return preview_text.begins_with("x ")


func _set_more_expanded(expanded: bool) -> void:
	if _advanced_switch == null:
		return
	_advanced_switch.set_pressed_no_signal(expanded)
	for key: String in ["tags", "includes", "uses", "requires"]:
		_show_row(key, expanded)
	_show_row("family", expanded and bool(field_visibility(_selected_type())["family"]))
	_refit()


func _on_sheet_type_confirmed() -> void:
	if preview_blocks_apply(identity_preview(_selected_type(), _sheet_type_name_edit.text,
			_sheet_type_host_edit.text, _sheet_type_autoload_edit.text,
			_dock._current_sheet.custom_class_name if _dock._current_sheet != null else "")):
		return
	_sheet_type_dialog.hide()
	_dock._sheet_type_glue.apply_sheet_type_settings(
		_selected_type(),
		_sheet_type_name_edit.text,
		_sheet_type_icon_edit.text,
		_sheet_type_host_edit.text,
		_sheet_type_tool_check.button_pressed,
		EventSheetVariableDialog.parse_options(_sheet_type_tags_edit.text)
	,
		EventSheetVariableDialog.parse_options(_sheet_type_includes_edit.text),
		EventSheetVariableDialog.parse_options(_sheet_type_uses_edit.text),
		EventSheetVariableDialog.parse_options(_sheet_type_requires_edit.text),
		_sheet_type_autoload_edit.text,
		_sheet_type_description_edit.text,
		_sheet_type_family_check.button_pressed
	)
	if _selected_type() == 7:
		_seed_plugin_capabilities()


## Appends the events each newly-ticked Editor-plugin capability needs. Runs AFTER the type has been
## applied, and re-reads _current_sheet rather than holding a reference across that edit: the undo
## funnel commits by replacing resources with snapshot duplicates, so the sheet object from before is
## already stale. Only capabilities the sheet does not have are written, so OK is safe to press twice.
func _seed_plugin_capabilities() -> void:
	var wanted: Array[Dictionary] = []
	for capability: Dictionary in PLUGIN_CAPABILITIES:
		var check: CheckBox = _plugin_capability_checks.get(str(capability["key"])) as CheckBox
		if check != null and check.button_pressed and not sheet_has_capability(_dock._current_sheet, str(capability["key"])):
			wanted.append(capability)
	if wanted.is_empty():
		return
	var labels: PackedStringArray = PackedStringArray()
	for capability: Dictionary in wanted:
		labels.append(str(capability["label"]))
	var added: bool = _dock._perform_undoable_sheet_edit("Add Plugin Capabilities", func() -> bool:
		var enabled: EventRow = _ensure_plugin_lifecycle_event("OnPluginEnabled")
		var disabled: EventRow = _ensure_plugin_lifecycle_event("OnPluginDisabled")
		for capability: Dictionary in wanted:
			var add_action: ACEAction = _build_capability_action(str(capability["add"]))
			if add_action != null:
				enabled.actions.append(add_action)
			var remove_action: ACEAction = _build_capability_action(str(capability["remove"]))
			if remove_action != null:
				disabled.actions.append(remove_action)
		return true
	)
	if added:
		_dock._refresh_after_edit()
		_dock._mark_dirty("Plugin now adds %s." % ", ".join(labels))


## The sheet's On Plugin Enabled / On Plugin Disabled event, reused when it is already there so a
## second capability joins the same event instead of opening a second one saying the same thing.
func _ensure_plugin_lifecycle_event(trigger_id: String) -> EventRow:
	for entry: Variant in _dock._current_sheet.events:
		var event: EventRow = entry as EventRow
		if event != null and event.trigger_id == trigger_id:
			return event
	var created: EventRow = EventRow.new()
	created.trigger_provider_id = "Core"
	created.trigger_id = trigger_id
	_dock._current_sheet.events.append(created)
	return created


## One capability action, built through the SAME factory the picker uses, so a seeded row and a
## hand-dropped one are the same row - parameter defaults, baked template and `{uid}` included.
func _build_capability_action(ace_id: String) -> ACEAction:
	var definition: ACEDefinition = _dock._find_definition("Core", ace_id)
	if definition == null:
		return null
	return _dock._ace_apply._create_action_from_definition(definition, {})

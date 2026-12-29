@tool
class_name EventSheetTypeGlue
extends RefCounted
# The Sheet Type dialog's dock-side glue, extracted from event_sheet_dock.gd:
# opening the dialog and apply_sheet_type_settings -
# the one function that turns the dialog's answers (intent, class name, icon,
# host, tags, includes, uses/requires, autoload, family) into sheet fields. A
# changed class name is not just a field: it is handed to the head's class
# rename first, so every use of the old name is renamed with it.

## The files this helper reaches BY PATH, at the moment something asks: naming one of these
## classes here would compile it, and everything it names, into the first open of a sheet.
const SHEET_TYPE_DIALOG_PATH := "res://addons/eventsheet/editor/dock/sheet_type_dialog.gd"

var _dock: Control = null


func init(dock: Control) -> void:
	_dock = dock


# ── Sheet Type dialog (what the sheet compiles into) → dock/sheet_type_dialog.gd ──
# The dialog lives in the helper; _apply_sheet_type_settings (driven directly by the addon-composition,
# tags, tool and singleton tests) stays here.
func open_sheet_type_dialog() -> void:  # Sheet menu / identity-banner edit / Tools menu
	_dock._sheet_type.open()


## One labelled line added to `form`: the pick filter window builds its plain fields with it.
func add_sheet_type_field(form: VBoxContainer, label_text: String, placeholder: String) -> LineEdit:
	var edit: LineEdit = LineEdit.new()
	edit.placeholder_text = placeholder
	form.add_child(EventSheetPopupUI.form_row(label_text, edit, 130.0))
	return edit


## Applies the chosen sheet type (0 = plain, 1 = custom node, 2 = behavior) undoably and
## refreshes every identity surface (banner, tab badge, header, lint context). `family_enabled` marks
## a named sheet as a Family (instances collected into group family_<class>); it's cleared for a plain
## sheet, which has no class name to derive a family group from.
func apply_sheet_type_settings(type_index: int, class_name_text: String, icon_path: String, host_class_text: String, tool_enabled: bool = false, addon_tags: PackedStringArray = PackedStringArray(), include_paths: PackedStringArray = PackedStringArray(), uses_classes: PackedStringArray = PackedStringArray(), requires_classes: PackedStringArray = PackedStringArray(), autoload_name_text: String = "", class_description_text: String = "", family_enabled: bool = false) -> void:
	if _dock._current_sheet == null:
		return
	# A new Name on a class that already has one is a RENAME: it goes through the same path the head's
	# Rename class takes, so the rows that use the old name follow it instead of going stale.
	var old_class_name: String = _dock._current_sheet.custom_class_name.strip_edges()
	var new_class_name: String = class_name_text.strip_edges()
	var apply_type: Callable = func() -> bool:
		_dock._current_sheet.behavior_mode = type_index == 2
		# The class description rides with the named-type identity (cleared for a plain sheet,
		# which has no class_name to attach a doc to). A script has the lines the form shows written where they stand.
		if not _dock._current_sheet.external_source_path.is_empty():
			_dock._head_actions.write_whole_lines(_shown_lines(type_index, class_name_text, icon_path, host_class_text, tool_enabled, class_description_text))
		else:
			_dock._current_sheet.class_description = class_description_text.strip_edges() if type_index != 0 else ""
		# Autoload (Singleton) sheets: extends Node, addressed project-wide by name.
		_dock._current_sheet.autoload_mode = type_index == 4
		_dock._current_sheet.autoload_name = autoload_name_text.strip_edges() if type_index == 4 else ""
		if type_index == 4:
			_dock._current_sheet.host_class = "Node"
		# Test preset: a plain Node script whose job is asserting. It forces its host like Autoload
		# does, and the compiler adds the test_started signal On Test Start hangs off.
		_dock._current_sheet.test_mode = type_index == 6
		# Editor Tool preset: an EditorScript with @tool - pair with On Editor Run. The editor-tool wave added three more
		# tool types (Editor plugin / Import tool / Export hook); every one of them is a @tool script,
		# and the ONE table below says which host each is forced to, so the dialog's preview line and
		# this apply can never disagree about what a type ships as.
		# Added two more (Editor add-on / Command tool), and the add-on is the one tool type that
		# does NOT force a host - so the @tool answer reads the type-index list, not the host table.
		_dock._current_sheet.tool_mode = tool_enabled or load(SHEET_TYPE_DIALOG_PATH).TOOL_TYPE_INDICES.has(type_index)
		# Godot refuses a script whose class_name is also the name of the autoload it is registered as, so an
		# autoload sheet never takes a class name equal to its autoload name.
		var named_class: String = class_name_text.strip_edges() if type_index != 0 else ""
		if type_index == 4 and named_class == autoload_name_text.strip_edges():
			named_class = ""
		_dock._current_sheet.custom_class_name = named_class
		_dock._current_sheet.custom_class_icon = icon_path.strip_edges() if type_index != 0 else ""
		# Family rides with the named-type identity: a plain sheet has no class to form a group from, so
		# clear it there (mirrors custom_class_name) to avoid a stale flag that would emit nothing.
		_dock._current_sheet.is_family = family_enabled and type_index != 0
		# Plain sheets aren't addons: clear tags like the class name/icon (otherwise a
		# type switch would leave stale tags that never emit - silent confusion).
		_dock._current_sheet.addon_tags = addon_tags if type_index != 0 else PackedStringArray()
		# Lane A composition (meta-packs): includes apply like tags; plain sheets keep
		# their includes too (library sheets predate addon composition).
		var applied_includes: Array[String] = []
		for include_path: String in include_paths:
			if not include_path.strip_edges().is_empty():
				applied_includes.append(include_path.strip_edges())
		_dock._current_sheet.includes = applied_includes
		var applied_uses: Array[String] = []
		for uses_class: String in uses_classes:
			if not uses_class.strip_edges().is_empty():
				applied_uses.append(uses_class.strip_edges())
		_dock._current_sheet.uses_addons = applied_uses
		var applied_requires: Array[String] = []
		for requires_class: String in requires_classes:
			if not requires_class.strip_edges().is_empty():
				applied_requires.append(requires_class.strip_edges())
		_dock._current_sheet.requires_behaviors = applied_requires
		if type_index == 4:
			pass  # Autoload already forced host_class = "Node" above; the dialog's stale host text must not undo it
		elif type_index == 6:
			# A test runs as a node in a tree; the host row is hidden, so the field's stale text
			# must not slip through here the way it must not for Autoload above.
			_dock._current_sheet.host_class = "Node"
		elif load(SHEET_TYPE_DIALOG_PATH).TOOL_TYPE_HOSTS.has(type_index):
			_dock._current_sheet.host_class = str(load(SHEET_TYPE_DIALOG_PATH).TOOL_TYPE_HOSTS[type_index])
		elif type_index == 5:
			# Custom Resource: the host must BE a data-asset class. Keep the user's Resource
			# subclass (AudioStream, a project class typed by hand); anything node-ish falls
			# back to plain Resource so the choice always produces a valid asset script.
			var resource_host: String = host_class_text.strip_edges()
			_dock._current_sheet.host_class = resource_host if EventSheetScriptIntent.is_resource_host(resource_host) else "Resource"
		elif type_index == 10:
			# Editor add-on: the user's own class wins, and an empty field lands on the add-on
			# most people mean first - the same fallback the dialog's Ships-as line previews.
			var addon_host: String = host_class_text.strip_edges()
			_dock._current_sheet.host_class = addon_host if not addon_host.is_empty() else "EditorInspectorPlugin"
		elif not host_class_text.strip_edges().is_empty():
			_dock._current_sheet.host_class = host_class_text.strip_edges()
		return true
	# The rename and the type settings are ONE undo step: the rename runs the settings inside its
	# own edit, so a single Ctrl+Z after OK takes back both, and its status line - the one naming
	# the other files it wrote - is the last word rather than being overwritten by this one.
	if type_index != 0 and not old_class_name.is_empty() and not new_class_name.is_empty() \
			and new_class_name != old_class_name:
		if _dock._head_actions.apply_class_rename_to(new_class_name, "Set Sheet Type", apply_type):
			_dock._refresh_tab_bar()
		return
	var changed: bool = _dock._perform_undoable_sheet_edit("Set Sheet Type", apply_type)
	if changed:
		_dock._refresh_after_edit()
		_dock._refresh_title_strip()
		_dock._refresh_tab_bar()
		_dock._mark_dirty("Sheet type updated.")


## The first lines of a script the form changed, {band: value}. A field the chosen type hides says nothing about the
## script, and a behaviour's Works on is the type of its host variable, not its base.
func _shown_lines(type_index: int, class_name_text: String, icon_path: String, host_class_text: String, tool_enabled: bool, description: String) -> Dictionary:
	var sheet: EventSheetResource = _dock._current_sheet
	var facts: Dictionary = _dock._head_actions.head_facts()
	var shown: Dictionary = load(SHEET_TYPE_DIALOG_PATH).field_visibility(type_index)
	var changed: Dictionary = {}
	for field: Array in [
		[EventSheetHeadBands.BAND_NAME, shown["name"], class_name_text, sheet.custom_class_name],
		[EventSheetHeadBands.BAND_ICON, shown["icon"], icon_path, sheet.custom_class_icon],
		[EventSheetHeadBands.BAND_EXTENDS, shown["host"] and type_index != 2 and not host_class_text.strip_edges().is_empty(), host_class_text, facts["extends"]],
		[EventSheetHeadBands.BAND_TOOL, true, str(tool_enabled), str(sheet.tool_mode)],
		[EventSheetHeadBands.BAND_DESCRIPTION, shown["description"], description, facts["description"]],
	]:
		if field[1] and str(field[2]).strip_edges() != str(field[3]).strip_edges():
			changed[field[0]] = field[2]
	return changed

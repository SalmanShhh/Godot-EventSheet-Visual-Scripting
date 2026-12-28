@tool
class_name EventSheetVariablesManager
extends RefCounted
# All sheet-VARIABLE authoring: the add/edit/convert/toggle-const flows for global, local (event-scoped),
# and tree-placed variables; the variable dialog confirm handler that commits them (with name guardrails
# + reference renaming); the variable context menu's edit/convert/const actions; the create-variable
# quick-fix; the "is this variable used?" usage scan that gates rename-vs-clear; and the (currently
# headless) variable-panel refresh that materializes the global/local entry lists. Extracted from
# event_sheet_dock.gd to keep that file maintainable; the shared sheet/edit/status services and the
# variable dialog + context-menu components stay on the dock, reached through the `_dock` back-reference,
# the same pattern as the other dock/ helpers.

const VARIABLE_USAGE_MAX_DEPTH := 8

## The type Godot infers for a `var hp := 100`, read the way the row reads it.
const NativeVariableMarks := preload("res://addons/eventsheet/editor/interaction/native_variable_marks.gd")

var _dock: Control = null

# The variable the variable context menu / viewport edit is acting on. Written by the dock's context-menu
# dispatcher (and reset on every empty-space / row context open) and read back here - public on this helper
# precisely because the dock populates it before delegating in.
var _context_variable: Dictionary = {}
var _context_variable_row: EventRowData = null


func init(dock: Control) -> void:
	_dock = dock


## "Sort A-Z" on a variable row's menu. The list reads in author order now, so alphabetical is a
## thing you ASK for - and asking WRITES it: the sheet's own dictionary is rebuilt in name order and
## the declarations placed in the event list are re-laid in name order at the very slots they already
## occupy, so nothing else in the file moves. One undo step, through the funnel.
func sort_variables_alphabetically() -> bool:
	var sorted: bool = _dock._perform_undoable_sheet_edit("Sort Variables A-Z", func() -> bool:
		var sheet: EventSheetResource = _dock._current_sheet
		if sheet == null:
			return false
		var changed: bool = false
		var names: Array = sheet.variables.keys()
		var ordered: Array = names.duplicate()
		ordered.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a).naturalnocasecmp_to(str(b)) < 0)
		if ordered != names:
			var rebuilt: Dictionary = {}
			for var_name: Variant in ordered:
				rebuilt[var_name] = sheet.variables[var_name]
			sheet.variables = rebuilt
			changed = true
		# The declarations that live in the event list keep their SLOTS - a variable sitting between
		# two events stays between them; only which variable sits in which slot changes.
		var slots: Array[int] = []
		var declared: Array[LocalVariable] = []
		for index: int in sheet.events.size():
			if sheet.events[index] is LocalVariable:
				slots.append(index)
				declared.append(sheet.events[index] as LocalVariable)
		var relaid: Array[LocalVariable] = declared.duplicate()
		relaid.sort_custom(func(a: LocalVariable, b: LocalVariable) -> bool:
			return a.name.naturalnocasecmp_to(b.name) < 0)
		if relaid != declared:
			for slot_index: int in slots.size():
				sheet.events[slots[slot_index]] = relaid[slot_index]
			changed = true
		return changed
	)
	if sorted:
		_dock._mark_dirty(EventSheetL10n.translate("Sorted the variables A-Z."))
	else:
		_dock._set_status(EventSheetL10n.translate("The variables are already in name order."))
	return sorted


func _on_add_global_variable_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	_dock._variable_dlg.open("global")


## "Instance variable…" on the Add submenu: the dialog with the sheet's own scope pre-set, which
## is the scope an author means nine times out of ten and had to pick by hand every time.
func _on_add_instance_variable_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	_dock._variable_dlg.open(EventSheetVariableSentence.SCOPE_INSTANCE)


## The Parameters dialog's "Add hpp…" fix: the Add variable dialog opens on the name that was
## typed into the parameter, so the answer to "that is not a variable" is one click and one form,
## not a cancel and a hunt through the Add menu. The Parameters dialog re-reads its variables the
## moment focus comes back to it, so the new name is in the list without anyone asking.
func open_add_variable_named(variable_name: String, type_name: String = "int") -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	# An object that only code makes, such as a physics query, starts as a new one: Godot refuses it in the Inspector,
	# and empty it is null. The results of the kept queries are not known to a Godot older than 4.8.
	var made_in_code: bool = type_name.begins_with("PhysicsIntersect") or (ClassDB.can_instantiate(type_name)
		and not ClassDB.is_parent_class(type_name, "Resource") and not ClassDB.is_parent_class(type_name, "Node"))
	_dock._variable_dlg.open_for_edit(EventSheetVariableSentence.SCOPE_INSTANCE, {}, variable_name.strip_edges(),
		type_name, "%s.new()" % type_name if made_in_code else "", false, "Create Variable", false, not made_in_code)


func _on_add_local_variable_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	var target_event: EventRow = _dock._queries.find_first_event_row_resource()
	var context: Dictionary = {"create_event_if_missing": true}
	if target_event != null:
		_dock._queries.select_first_event_row()
		context["selected_resource"] = target_event
	_dock._variable_dlg.open_for_edit("local", context, "", "int", "", false, "Create Variable")


## A Local dragged to the top of the sheet stops belonging to one event and becomes a variable of
## the object. The Add variable dialog opens on Instance with everything the local already said filled
## in, so what the reader confirms is the NEW SENTENCE - and the local is dropped only when they do,
## in the same undo step that writes the variable it became (see the promote_from_event context key).
func promote_local_to_instance(owner_event: EventRow, local_var: LocalVariable) -> void:
	if owner_event == null or local_var == null or not _dock._ensure_sheet_for_editing():
		return
	if _dock._current_sheet.variables.has(local_var.name):
		_dock._set_status("A variable named %s already belongs to this object." % local_var.name, true)
		return
	# "global" is where a variable of the object is STORED (the sheet's own variables); the dialog
	# reads that storage back as the Instance scope, which is the word the reader will see.
	_dock._variable_dlg.open_for_edit(
		"global",
		{"promote_from_event": owner_event, "promote_index": owner_event.local_variables.find(local_var)},
		local_var.name,
		local_var.type_name,
		local_var.default_value,
		false,
		"Create Variable",
		local_var.is_constant
	)


## Opens the variable dialog to add a tree-placed variable directly below the right-clicked
## row (so variables can sit between/above/under events like comments do).
func _add_tree_variable_below_context_row() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	if _dock._context_row == null or _dock._context_row.source_resource == null:
		_dock._set_status("Select a row to add a variable below.", true)
		return
	_dock._variable_dlg.open_for_edit(
		"tree", {"insert_below": _dock._context_row.source_resource}, "", "int", "0", false, "Add Variable", false, false
	)


## Returns the sheet's variable names for variable-reference parameter dropdowns.
func _collect_sheet_variable_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if _dock._current_sheet == null:
		return names
	# A sheet opened from a .gd keeps its variables as rows, an older one in its table: the row-kept ones are
	# what a Variable dropdown offers on every written sheet.
	for variable_name: String in EventSheetGDScriptLint._sheet_variable_names(_dock._current_sheet):
		if not names.has(variable_name):
			names.append(variable_name)
	names.sort()
	# The globals follow the sheet's own, each by the name a row writes.
	for entry: Dictionary in load("res://addons/eventsheet/editor/dock/global_variable_window.gd").offered_globals(_dock._current_sheet):
		names.append(str(entry["insert_text"]))
	return names


func _on_viewport_variable_edit_requested(row_data: EventRowData, metadata: Dictionary) -> void:
	# The state row is a machine, not a variable: what it edits is its states, in their own window.
	if bool(metadata.get("state_machine", false)):
		_dock.open_states_dialog(str(metadata.get("variable_name", "state")), str(metadata.get("state_token", "")))
		return
	# A "globals used here" row stands for a declaration in ANOTHER file. Editing it opens that
	# file as a sheet, where the declaration can actually change; there is nothing here to edit.
	var declared_in: String = str(metadata.get("include_path", "")).strip_edges()
	if not declared_in.is_empty():
		_dock.open_object_file_as_sheet(declared_in)
		return
	_context_variable_row = row_data
	_context_variable = _context_variable_entry_from_metadata(row_data, metadata)
	if _context_variable.is_empty():
		_dock._set_status("Select a valid variable before editing.", true)
		return
	_edit_context_variable()


func _on_variable_context_menu_id_pressed(id: int) -> void:
	if _context_variable.is_empty():
		return
	match id:
		_dock.VARIABLE_MENU_EDIT:
			_edit_context_variable()
		_dock.VARIABLE_MENU_RENAME:
			_dock.open_rename_receipt(str(_context_variable.get("name", "")))
		_dock.VARIABLE_MENU_CHANGE_TYPE:
			_dock._variable_retype_dialog.open(_context_variable)
		_dock.VARIABLE_MENU_CONVERT_SCOPE:
			_convert_context_variable_scope()
		_dock.VARIABLE_MENU_TOGGLE_CONST:
			_toggle_context_variable_constant()
		_dock.VARIABLE_MENU_SAVE_CHOICE:
			_dock._save_studio.open()
		_dock.VARIABLE_MENU_SORT_AZ:
			sort_variables_alphabetically()
		_dock.VARIABLE_MENU_GRID_EXPORT:
			_dock._grid_csv_dialog.open("export", _context_variable)
		_dock.VARIABLE_MENU_GRID_IMPORT:
			_dock._grid_csv_dialog.open("import", _context_variable)
		_dock.VARIABLE_MENU_TEXT_EXPORT:
			_dock._grid_csv_dialog.open("translate_export", _context_variable)
		_dock.VARIABLE_MENU_TEXT_IMPORT:
			_dock._grid_csv_dialog.open("translate_import", _context_variable)
		_dock.VARIABLE_MENU_ADD_SETTER:
			_add_context_variable_accessor("setter")
		_dock.VARIABLE_MENU_ADD_GETTER:
			_add_context_variable_accessor("getter")
		_dock.VARIABLE_MENU_COPY_EXPRESSION:
			_copy_context_variable_expression()
		_dock.VARIABLE_MENU_SHOW_IN_INSPECTOR:
			_toggle_context_variable_inspector()


## The scene's word about the variable the menu is open on: `{}` unless a synchronizer already
## keeps it in step. A local never can - it lives inside an event, and a synchronizer replicates a
## property of the object.
func context_variable_sync_entry() -> Dictionary:
	if _context_variable.is_empty() or str(_context_variable.get("scope", "")) == "local":
		return {}
	return EventSheetSceneReplication.entry_for(
		_scene_replication().get("synced", []), str(_context_variable.get("name", "")))


## The synchronizer this sheet's scene already has and could be asked to carry the variable, ""
## when the scene has none (or when there is no scene at all).
func context_variable_synchronizer() -> String:
	if _context_variable.is_empty() or str(_context_variable.get("scope", "")) == "local":
		return ""
	var synchronizers: Array = _scene_replication().get("synchronizers", [])
	return str((synchronizers[0] as Dictionary).get("name", "")) if not synchronizers.is_empty() else ""


## The node a scene runs this sheet on: what "Add a synchronizer to X…" names, and where the
## node would go. "" when no scene runs it, which is what gates the whole menu off - replication is
## a fact of a scene, and a script nothing instantiates has no object to keep in step.
func context_variable_scene_node() -> String:
	return str((_scene_replication().get("host", {}) as Dictionary).get("node_name", "")).strip_edges()


## "Keep in step ▸": puts the clicked variable in one of the three modes, takes it out of all
## of them, or adds the synchronizer a scene has yet to be given. Every one of them is a change to
## the SCENE, so the scene's own undo owns it and the status line says what happened either way.
func _on_variable_sync_menu_id_pressed(id: int) -> void:
	if _context_variable.is_empty():
		return
	if id == _dock.VARIABLE_SYNC_ADD:
		var host: Dictionary = _scene_replication().get("host", {})
		var added: Dictionary = EventSheetSceneReplication.add_synchronizer(
			str(host.get("scene_path", "")), str(host.get("node_path", ".")))
		if not bool(added.get("ok", false)):
			_dock._set_status(str(added.get("reason", "")), true)
			return
		_dock._set_status(EventSheetL10n.translate("%s added - pick a mode to keep a value in step.")
			% str(added.get("name", "")))
		_dock._refresh_after_edit()
		return
	var mode: String = _dock.VARIABLE_SYNC_MODES.get(id, "")
	if mode.is_empty():
		return
	var written: Dictionary = keep_in_step(str(_context_variable.get("name", "")), mode)
	if str(written.get("message", "")).is_empty():
		return
	_dock._set_status(str(written.get("message", "")), not bool(written.get("ok", false)))
	if bool(written.get("ok", false)):
		_dock._refresh_after_edit()


## Puts one variable into one of the three replication modes, or takes it out of all of them.
## The ONE writer behind every gesture that says "keep this in step": the row's submenu above, the
## Add/Edit variable dialog's dropdown, and the one-click fix. Returns {ok, message}.
##
## A scene with no synchronizer at all gets one first, because "keep this in step" is one decision
## and asking for it twice is a worse answer than making the node. Taking a value back OUT never
## adds anything - there would be nothing to take it out of.
func keep_in_step(variable_name: String, mode: String) -> Dictionary:
	var var_name: String = variable_name.strip_edges()
	if var_name.is_empty() or mode.is_empty():
		return {"ok": false, "message": ""}
	var holder: Dictionary = _synchronizer_holding(var_name)
	if holder.is_empty() and mode != EventSheetSceneReplication.MODE_OFF:
		var host: Dictionary = _scene_replication().get("host", {})
		var added: Dictionary = EventSheetSceneReplication.add_synchronizer(
			str(host.get("scene_path", "")), str(host.get("node_path", ".")))
		if not bool(added.get("ok", false)):
			return {"ok": false, "message": str(added.get("reason", ""))}
		holder = _synchronizer_holding(var_name)
	if holder.is_empty():
		return {"ok": false, "message": ""}
	var entry: Dictionary = EventSheetSceneReplication.entry_for(
		_scene_replication().get("synced", []), var_name)
	var written: Dictionary = EventSheetSceneReplication.write_mode(
		str(holder.get("scene_path", "")),
		str(holder.get("synchronizer_path", holder.get("node_path", ""))),
		str(entry.get("property_path", ".:%s" % var_name)),
		mode)
	if not bool(written.get("ok", false)):
		return {"ok": false, "message": str(written.get("reason", ""))}
	var said: String = EventSheetL10n.translate("%s is kept in step - %s.") % [
		var_name, EventSheetSceneReplication.mode_word(mode)]
	if mode == EventSheetSceneReplication.MODE_OFF:
		said = EventSheetL10n.translate("%s is not kept in step any more.") % var_name
	return {"ok": true, "message": said}


## The synchronizer a mode would be written on: the one already carrying this variable, else the
## scene's first. `{}` when the scene has none.
func _synchronizer_holding(var_name: String) -> Dictionary:
	var replication: Dictionary = _scene_replication()
	var entry: Dictionary = EventSheetSceneReplication.entry_for(
		replication.get("synced", []), var_name)
	if not entry.is_empty():
		return entry
	var synchronizers: Array = replication.get("synchronizers", [])
	return synchronizers[0] as Dictionary if not synchronizers.is_empty() else {}


## Everything the scene says about the sheet in the tab, asked through the one reader (which
## caches, so a menu that asks three questions costs one read).
func _scene_replication() -> Dictionary:
	var sheet: EventSheetResource = _dock._current_sheet
	return EventSheetSceneReplication.for_script(str(sheet.external_source_path) if sheet != null else "")


## "Copy as expression" - the name a parameter field or a hand-written line would need, on the
## clipboard. A global copies as `Game.Score`, because the bare name does not run anywhere else; an
## instance variable and a local copy bare, because that is what runs where they live.
func _copy_context_variable_expression() -> void:
	var name_text: String = str(_context_variable.get("name", ""))
	if name_text.is_empty():
		return
	var entry: Dictionary = EventSheetVariableOwners.find(
		EventSheetVariableOwners.catalog(_dock._current_sheet), name_text)
	var expression: String = str(entry.get("insert_text", name_text)) if not entry.is_empty() else name_text
	DisplayServer.clipboard_set(expression)
	_dock._set_status(EventSheetL10n.translate("Copied %s.") % expression)


## "Show in Inspector" - the one gesture that adds `@export` to a variable, and the one that
## takes it away. Only a tree-placed variable carries the flag; a dict variable is exported through
## its descriptor, which the instance-variable table already writes.
func _toggle_context_variable_inspector() -> void:
	if _context_variable.is_empty():
		return
	var var_name: String = str(_context_variable.get("name", ""))
	if var_name.is_empty():
		return
	var wanted: bool = not context_variable_exported()
	# The funnel calls its operation with NO arguments and reads the bool back as "did anything
	# change", so the sheet is fetched inside rather than taken as a parameter. Never held across
	# the edit either: the commit replaces every resource, so the write re-finds the variable by
	# name inside the callback.
	var changed: bool = _dock._perform_undoable_sheet_edit(
		EventSheetL10n.translate("Show %s in the Inspector") % var_name if wanted
			else EventSheetL10n.translate("Hide %s from the Inspector") % var_name,
		func() -> bool:
			var sheet: EventSheetResource = _dock._current_sheet
			if sheet == null:
				return false
			for entry: Variant in sheet.events:
				if entry is LocalVariable and (entry as LocalVariable).name == var_name:
					(entry as LocalVariable).exported = wanted
					return true
			if sheet.variables is Dictionary and (sheet.variables as Dictionary).has(var_name):
				var descriptor: Dictionary = (sheet.variables as Dictionary)[var_name]
				descriptor["exported"] = wanted
				(sheet.variables as Dictionary)[var_name] = descriptor
				return true
			return false
	)
	if changed:
		_dock._mark_dirty(EventSheetL10n.translate("%s is in the Inspector now.") % var_name if wanted
			else EventSheetL10n.translate("%s is out of the Inspector.") % var_name)
		_context_variable["exported"] = wanted


## Whether the right-clicked variable is in the Inspector today - the tick the menu shows. A tree
## variable carries the flag itself; a dict variable is exported unless its descriptor says
## otherwise, which is the compiler's own default.
func context_variable_exported() -> bool:
	if _context_variable.has("exported"):
		return bool(_context_variable.get("exported", false))
	if str(_context_variable.get("scope", "")) == "local":
		return false
	var descriptor: Dictionary = _dock._current_sheet.variables.get(
		str(_context_variable.get("name", "")), {}) if _dock._current_sheet != null else {}
	return bool(descriptor.get("exported", descriptor.get("exposed", true)))


## "Add setter" / "Add getter" on a sheet variable's menu. Writes exactly the GDScript the reading
## takes back apart: `set(value):` with `<name> = value` (which reads as the `On <name> set` trigger and
## one `Set <name> to value` action), or `get:` with `return <name>` (which reads as the expression block
## and its `Set return value to <name>`). The starting body is the do-nothing one on purpose - it is the
## shape, and the rows under it are where the actual work gets added.
func _add_context_variable_accessor(accessor: String) -> void:
	if _context_variable.is_empty():
		return
	if str(_context_variable.get("scope", "")) != "tree":
		_dock._set_status("Only a sheet variable can carry a setter or a getter.", true)
		return
	var var_name: String = str(_context_variable.get("name", ""))
	var changed: bool = _dock._perform_undoable_sheet_edit(
		"Add Setter" if accessor == "setter" else "Add Getter",
		func() -> bool:
			# Re-fetched from the LIVE sheet: the undo funnel replaces resources with snapshot
			# duplicates, so the resource the menu was opened on is not the one to write to.
			var live: LocalVariable = _resolve_tree_variable(var_name)
			if live == null or live.is_constant:
				return false
			if accessor == "setter":
				if not live.setter_body.strip_edges().is_empty():
					return false
				live.setter_param = "value"
				live.setter_body = "%s = value" % var_name
				return true
			if not live.getter_body.strip_edges().is_empty():
				return false
			live.getter_body = "return %s" % var_name
			return true
	)
	if changed:
		_dock._mark_dirty("Added a %s to %s." % [accessor, var_name])


## The sheet-level variable a name belongs to, fetched from the live sheet.
func _resolve_tree_variable(var_name: String) -> LocalVariable:
	if _dock._current_sheet == null:
		return null
	for entry: Variant in _dock._current_sheet.events:
		if entry is LocalVariable and (entry as LocalVariable).name == var_name:
			return entry as LocalVariable
	return null


## Group ▸ New group… routes the multi-selection (or just the clicked row)
## into the same folder gesture the drag performs, so grouping stays discoverable
## for users who never find the drag-onto-variable gesture.
func _group_context_selection() -> void:
	var rows: Array = []
	if _dock._viewport != null:
		for row_data: EventRowData in _dock._viewport.get_selected_rows():
			if not EventSheetVariableGrouping.row_identity(row_data).is_empty():
				rows.append(row_data)
	if rows.is_empty() and _context_variable_row != null:
		rows.append(_context_variable_row)
	_dock._variable_grouping.on_group_rows_requested(rows)


## The create-variable quick-fix behind the params dialog's "+ var" button: declares
## the identifier as a float (the "number" default - retype via Edit Variable) so
## the expression lints clean without leaving the dialog.
func _create_variable_quickfix(variable_name: String) -> bool:
	if _dock._current_sheet == null or not variable_name.is_valid_identifier() or _dock._current_sheet.variables.has(variable_name):
		return false
	return _dock._perform_undoable_sheet_edit("Create variable %s" % variable_name, func() -> bool:
		_dock._current_sheet.variables[variable_name] = {"type": "float", "default": 0.0, "exported": true}
		return true)


## Copies the setter/getter accessor bodies from the dialog's `attributes` payload onto the variable's
## first-class property fields (they ride the attributes dict from the dialog but are NOT kept in
## `attributes` - _tree_group_attributes drops them). A blank body clears the accessor.
static func _apply_property_accessors(variable: LocalVariable, source: Dictionary) -> void:
	variable.setter_body = str(source.get("setter_body", "")).strip_edges()
	variable.getter_body = str(source.get("getter_body", "")).strip_edges()
	var param: String = str(source.get("setter_param", "value")).strip_edges()
	variable.setter_param = param if not param.is_empty() else "value"


## The attributes a tree-placed variable keeps from the dialog: all of them - every look, section and
## change option compiles from a row the way it does from the sheet's dictionary - except the property
## accessors, which live on the variable's own fields (_apply_property_accessors).
## The member a Field button writes: `_<function>_button`, the name Godot's own examples give a button.
static func field_button_variable_name(function_name: String) -> String:
	return "_%s_button" % function_name


## What the button's annotation says: `"<label>"`, kept the way Add > Inspector button keeps it, and
## typed, so the line reads `var _<function>_button: Callable = <function>`.
static func field_button_attribute(button: Dictionary) -> Dictionary:
	var label: String = str(button.get("label", "")).strip_edges()
	return {"args": "\"%s\"" % label.c_escape(), "label": label, "typed": true}


## Writes a new Field button as a Callable variable right below `variable`, in the same undo step
## as the variable itself, and switches the sheet's Tool on when the window offered that and it was
## ticked. A button this sheet already has for the same function is left as it is.
func _place_field_button(variable: LocalVariable, button: Dictionary, switch_tool_on: bool) -> void:
	if button.is_empty() or variable == null:
		return
	var member_name: String = field_button_variable_name(str(button.get("function", "")))
	for entry: Variant in _dock._current_sheet.events:
		if entry is LocalVariable and (entry as LocalVariable).name == member_name:
			return
	var made: LocalVariable = LocalVariable.new()
	made.name = member_name
	made.type_name = "Callable"
	made.default_value = str(button.get("function", ""))
	made.expression_default = true
	made.exported = true
	made.attributes = {"tool_button": field_button_attribute(button)}
	var location: Dictionary = _dock._ace_apply._find_resource_location(variable)
	var container: Array = location.get("container", _dock._current_sheet.events)
	container.insert(int(location.get("index", container.size() - 1)) + 1, made)
	if switch_tool_on:
		_dock._current_sheet.tool_mode = true


static func _tree_group_attributes(source: Dictionary) -> Dictionary:
	var result: Dictionary = source.duplicate(true)
	for accessor_key: String in ["setter_body", "getter_body", "setter_param"]:
		result.erase(accessor_key)
	return result


func _on_variable_dialog_confirmed(
	var_name: String,
	type_name: String,
	default_value: Variant,
	scope: String,
	context: Dictionary = {},
	is_constant: bool = false,
	exported: bool = true,
	combo_options: PackedStringArray = PackedStringArray(),
	attributes: Dictionary = {},
	onready: bool = false,
	is_static: bool = false
) -> void:
	# Guardrail (event-sheet-style): auto-correct what's fixable, block what isn't - BEFORE commit.
	var sanitized_name: String = EventSheetIdentifierRules.sanitize(var_name)
	if sanitized_name.is_empty() or not EventSheetIdentifierRules.is_valid(sanitized_name):
		_dock._set_status("\"%s\" can't be a variable name (letters/digits/underscores, not a GDScript keyword)." % var_name, true)
		return
	if sanitized_name != var_name:
		_dock._set_status("Variable name auto-corrected to \"%s\"." % sanitized_name)
	var_name = sanitized_name
	# A name shadowing a host member would make the generated script unparseable
	# AND blind expression lint (field-test catch) - refuse at the source; the
	# doctor catches pre-existing ones.
	if scope == "global" and _dock._current_sheet != null:
		var shadow_owner: String = EventSheetVariableOwners.shadowed_member_class(_dock._current_sheet, var_name)
		if not shadow_owner.is_empty():
			_dock._set_status(EventSheetL10n.agree_article("\"%s\" is already a %s member - pick another name (e.g. %s_value)." % [var_name, shadow_owner, var_name], shadow_owner), true)
			return
	# A new Field button is Godot's own Inspector button: a Callable variable written beside this one.
	# It is a request carried by the attributes, not an attribute of the variable, so it leaves them
	# here. A scope with no class-level members to write it into keeps the older decor spelling.
	var field_button: Dictionary = attributes.get("field_button", {}) as Dictionary
	var field_button_tool: bool = bool(attributes.get("field_button_tool", false))
	if attributes.has("field_button") or attributes.has("field_button_tool"):
		attributes = attributes.duplicate(true)
		attributes.erase("field_button")
		attributes.erase("field_button_tool")
		if not field_button.is_empty() and not scope in ["tree", "global"]:
			attributes["action"] = str(field_button.get("function", ""))
			attributes["action_label"] = str(field_button.get("label", ""))
			field_button = {}
	var selected: Resource = context.get("selected_resource", _dock._active_view().get_selected_context().get("source_resource", null))
	var original_name: String = str(context.get("original_name", ""))
	var editing: bool = bool(context.get("editing", false))
	var action_verb: String = "Updated" if editing else "Added"
	var message := {"text": ""}
	var supports_const: bool = EventSheetVariableDialog.constant_allowed(type_name, context.get("variable_resource"))
	var resolved_constant: bool = is_constant and supports_const
	# The window's Description. Outside the Inspector there is no tooltip to hold it, so it is kept as the
	# variable's own description, which is written as its `##` line either way. Words the window only read
	# from a description are left exactly as they were.
	var said: String = str(attributes.get("tooltip", "")).strip_edges()
	var kept: bool = not said.is_empty() and said == str(context.get("opened_description", ""))
	if kept or not exported:
		attributes = attributes.duplicate(true)
		attributes.erase("tooltip")
	var added: bool = _dock._perform_undoable_sheet_edit("Create Variable", func() -> bool:
		if scope == "tree":
			var editing_resource: Variant = context.get("variable_resource", null)
			if editing and editing_resource is LocalVariable:
				var existing: LocalVariable = editing_resource as LocalVariable
				if not kept:
					existing.description = "" if exported else said
				existing.options = combo_options
				var previous_tree_name: String = existing.name
				existing.name = var_name
				if previous_tree_name != var_name:
					message["renamed"] = _dock._rename_variable_references(previous_tree_name, var_name)
				# The window offers no "Write the type in code" tick for an @onready, so one the file
				# wrote with no type (`@onready var label = $Label`) keeps that spelling while its type
				# is still the one it opened with; picking a type writes it.
				var untyped_onready_kept: bool = onready and existing.onready and existing.untyped \
					and type_name == existing.type_name
				existing.type_name = type_name
				# An inferred declaration (`var hp := 100`) holds its initial value as the words the file
				# wrote, so the field's words are kept as they are (`5.0` stays `5.0`). "Write the type in
				# code" turns `:=` into `: int =` in the same undo step, the words unchanged.
				if existing.inferred_type:
					var typed: String = str(context.get("default_text", existing.default_value))
					if typed != str(existing.default_value).strip_edges():
						existing.default_value = typed
					if bool(context.get("write_type", false)):
						existing.inferred_type = false
						existing.type_name = str(context.get("inferred_type", type_name))
						existing.expression_default = true
				else:
					existing.default_value = default_value
					# Editing a variable writes it the safe way: an exported packed list no longer keeps its bare `[]`.
					existing.kept_list_spelling = false
					existing.expression_default = bool(context.get("value_is_code", existing.expression_default))
					# "Write the type in code" puts the `: int` in, or (unticked) leaves it out.
					existing.untyped = untyped_onready_kept or bool(context.get("untyped", existing.untyped)) \
						and not bool(context.get("write_type", false))
				existing.export_hint = str(context.get("export_hint", existing.export_hint))
				existing.is_constant = resolved_constant
				existing.exported = exported
				existing.attributes = _tree_group_attributes(attributes)
				existing.onready = onready
				existing.is_static = is_static and not resolved_constant
				_apply_property_accessors(existing, attributes)
				_place_field_button(existing, field_button, field_button_tool)
				message["text"] = "Updated variable %s." % var_name
				return true
			var tree_var: LocalVariable = LocalVariable.new()
			tree_var.options = combo_options
			tree_var.name = var_name
			tree_var.description = "" if exported else said
			tree_var.type_name = type_name
			tree_var.default_value = default_value
			tree_var.expression_default = bool(context.get("value_is_code", false))
			tree_var.untyped = bool(context.get("untyped", false))
			tree_var.is_constant = resolved_constant
			tree_var.exported = exported
			tree_var.attributes = _tree_group_attributes(attributes)
			tree_var.onready = onready
			tree_var.is_static = is_static and not resolved_constant
			_apply_property_accessors(tree_var, attributes)
			var anchor: Variant = context.get("insert_below", null)
			if anchor is Resource:
				var location: Dictionary = _dock._ace_apply._find_resource_location(anchor as Resource)
				var container: Array = location.get("container", _dock._current_sheet.events)
				var anchor_index: int = int(location.get("index", container.size() - 1))
				container.insert(anchor_index + 1, tree_var)
			else:
				EventForgeRowPlace.add(_dock._current_sheet, tree_var)
			_place_field_button(tree_var, field_button, field_button_tool)
			message["text"] = "Added variable %s." % var_name
			return true
		if scope == "global":
			var before: Dictionary = _dock._current_sheet.variables.get(original_name if not original_name.is_empty() else var_name, {})
			var description: String = str(before.get("description", "")) if kept else ("" if exported else said)
			if editing and not original_name.is_empty() and original_name != var_name:
				_dock._current_sheet.variables.erase(original_name)
				message["renamed"] = _dock._rename_variable_references(original_name, var_name)
			_dock._current_sheet.variables[var_name] = {
				"type": type_name,
				"default": default_value,
				"const": resolved_constant,
				"exported": exported,
				"exposed": exported,
				"options": Array(combo_options),
				"attributes": attributes
			}
			if not description.is_empty():
				_dock._current_sheet.variables[var_name]["description"] = description
			# A value written as code (`Kind.ROUND`, `&"jump"`, `_bake`) is written as it stands.
			if bool(context.get("value_is_code", false)):
				_dock._current_sheet.variables[var_name]["expression"] = true
			if not field_button.is_empty():
				var button_name: String = field_button_variable_name(str(field_button.get("function", "")))
				_dock._current_sheet.variables[button_name] = {
					"type": "Callable", "default": str(field_button.get("function", "")), "const": false,
					"exported": true, "exposed": true, "options": [], "expression": true,
					"attributes": {"tool_button": field_button_attribute(field_button)},
				}
				if field_button_tool:
					_dock._current_sheet.tool_mode = true
			# A promoted Local: the declaration it was dragged out of goes in the same undo step
			# that wrote the variable it became, so the value is never declared in two places at once.
			var promoted_from: EventRow = context.get("promote_from_event") as EventRow
			var promoted_index: int = int(context.get("promote_index", -1))
			if promoted_from != null and promoted_index >= 0 and promoted_index < promoted_from.local_variables.size():
				promoted_from.local_variables.remove_at(promoted_index)
				message["text"] = "Promoted %s to a variable of this object." % var_name
				return true
			message["text"] = "%s %s variable %s." % [action_verb, "global" if exported else "private", var_name]
			return true
		# A Local the dialog was opened FOR a group belongs to that group: the compiler emits it
		# as a class member under the group's own "group locals" header, so it keeps its value for as
		# long as the group is on screen rather than for one pass of one event.
		var owner_group: EventGroup = context.get("group") as EventGroup
		if owner_group != null:
			var group_index: int = int(context.get("variable_index", -1))
			var group_local: LocalVariable = null
			if editing and group_index >= 0 and group_index < owner_group.local_variables.size():
				group_local = owner_group.local_variables[group_index]
			else:
				group_local = LocalVariable.new()
				owner_group.local_variables.append(group_local)
			group_local.name = var_name
			if not kept:
				group_local.description = said
			group_local.type_name = type_name
			group_local.type = _dock._queries.type_from_name(type_name)
			group_local.default_value = default_value
			group_local.is_constant = resolved_constant
			group_local.is_static = is_static and not resolved_constant
			message["text"] = "%s local variable %s in group %s." % [action_verb, var_name, owner_group.group_name]
			return true
		var target_event: EventRow = null
		if selected is EventRow:
			target_event = selected as EventRow
		else:
			target_event = _dock._queries.find_first_event_row_resource()
		if target_event == null and not editing and bool(context.get("create_event_if_missing", true)):
			target_event = EventRow.new()
			_dock._current_sheet.events.append(target_event)
		if target_event == null:
			return false
		var variable_index: int = int(context.get("variable_index", -1))
		var local_var: LocalVariable = null
		if editing and variable_index >= 0 and variable_index < target_event.local_variables.size():
			local_var = target_event.local_variables[variable_index]
		else:
			local_var = LocalVariable.new()
			target_event.local_variables.append(local_var)
		local_var.name = var_name
		if not kept:
			local_var.description = said
		local_var.type_name = type_name
		local_var.type = _dock._queries.type_from_name(type_name)
		local_var.default_value = default_value
		local_var.expression_default = bool(context.get("value_is_code", false))
		local_var.is_constant = resolved_constant
		local_var.is_static = is_static and not resolved_constant
		# The row stays a local; the flag only says the compiler must hoist its declaration to a
		# private member so the value survives from one run of the event to the next.
		local_var.static_local = bool(context.get("static_local", false))
		message["text"] = "%s local variable %s." % [action_verb, var_name]
		return true
	)
	if not added and scope != "global":
		_dock._set_status("Add or select an event row before editing local variables.", true)
		return
	if added:
		var status_text: String = str(message.get("text", "Saved variable."))
		var renamed_references: int = int(message.get("renamed", 0))
		if renamed_references > 0:
			status_text += " %d reference(s) updated across the sheet." % renamed_references
		_dock._mark_dirty(status_text)
		if scope == "local" and not (selected is EventRow):
			_dock._queries.select_first_event_row()


func _context_variable_entry_from_metadata(row_data: EventRowData, metadata: Dictionary) -> Dictionary:
	if row_data == null or metadata.is_empty() or _dock._current_sheet == null:
		return {}
	var var_name: String = str(metadata.get("variable_name", ""))
	var scope: String = str(metadata.get("variable_scope", "global"))
	if var_name.is_empty():
		return {}
	if scope == "tree":
		var tree_var: LocalVariable = row_data.source_resource as LocalVariable
		if tree_var == null:
			return {}
		return {
			"name": tree_var.name,
			"scope": "tree",
			"type": tree_var.type_name,
			"default": tree_var.default_value,
			"is_constant": tree_var.is_constant,
			"is_static": tree_var.is_static,
			"exported": tree_var.exported,
			# The Inspector attributes ride along so the menu can tell a GRID variable (the table
			# drawer) from a plain one - the CSV round trip is offered only where there are columns.
			"attributes": (tree_var.attributes as Dictionary).duplicate(true) if tree_var.attributes is Dictionary else {},
			"resource": tree_var
		}
	var type_name: String = "Variant"
	var default_value: Variant = null
	var is_constant: bool = false
	var static_local: bool = false
	var attributes: Dictionary = {}
	var exported: bool = true
	var options: Array = []
	var index: int = int(metadata.get("variable_index", -1))
	var owner_event: EventRow = null
	# A Local declared by a GROUP is addressed through the group, not through an event: the row
	# it draws on is the group's, so the edit path has to answer that shape too.
	if scope == "local" and row_data.source_resource is EventGroup:
		var owner_group: EventGroup = row_data.source_resource as EventGroup
		var group_local: LocalVariable = null
		if index >= 0 and index < owner_group.local_variables.size():
			group_local = owner_group.local_variables[index] as LocalVariable
		if group_local == null or group_local.name != var_name:
			group_local = null
			for entry: Variant in owner_group.local_variables:
				if entry is LocalVariable and (entry as LocalVariable).name == var_name:
					group_local = entry as LocalVariable
		if group_local == null:
			return {}
		return {
			"scope": "local",
			"name": var_name,
			"type": group_local.type_name,
			"default": group_local.default_value,
			"is_constant": group_local.is_constant,
			"supports_const": _variable_type_supports_const(group_local.type_name),
			"attributes": {},
			"group": owner_group,
			"index": owner_group.local_variables.find(group_local)
		}
	if scope == "local":
		if row_data.source_resource is EventRow:
			owner_event = row_data.source_resource as EventRow
		if owner_event == null and _dock._viewport != null:
			var selected_resource: Resource = _dock._active_view().get_selected_context().get("source_resource", null)
			if selected_resource is EventRow:
				owner_event = selected_resource as EventRow
		if owner_event == null:
			return {}
		var local_var: LocalVariable = _resolve_local_variable(owner_event, var_name, index)
		if local_var == null:
			return {}
		type_name = local_var.type_name
		default_value = local_var.default_value
		is_constant = local_var.is_constant
		static_local = local_var.static_local
		index = owner_event.local_variables.find(local_var)
	else:
		var descriptor: Dictionary = _dock._current_sheet.variables.get(var_name, {})
		if descriptor.is_empty():
			return {}
		type_name = str(descriptor.get("type", "Variant"))
		default_value = descriptor.get("default", null)
		is_constant = bool(descriptor.get("const", descriptor.get("is_constant", false)))
		if descriptor.get("attributes") is Dictionary:
			attributes = (descriptor.get("attributes") as Dictionary).duplicate(true)
		exported = bool(descriptor.get("exported", true))
		options = descriptor.get("options") if descriptor.get("options") is Array else []
	return {
		"exported": exported,
		"options": options,
		"scope": scope,
		"name": var_name,
		"type": type_name,
		"default": default_value,
		"is_constant": is_constant,
		"static_local": static_local,
		"supports_const": _variable_type_supports_const(type_name),
		"attributes": attributes,
		"event_row": owner_event,
		"index": index
	}


func _resolve_local_variable(event_row: EventRow, var_name: String, index: int = -1) -> LocalVariable:
	if event_row == null:
		return null
	if index >= 0 and index < event_row.local_variables.size():
		var indexed: LocalVariable = event_row.local_variables[index]
		if indexed != null and indexed.name == var_name:
			return indexed
	for local_var in event_row.local_variables:
		if local_var is LocalVariable and (local_var as LocalVariable).name == var_name:
			return local_var as LocalVariable
	return null


func _edit_context_variable() -> void:
	if _context_variable.is_empty():
		return
	var scope: String = str(_context_variable.get("scope", "global"))
	if scope == "tree":
		var tree_var: LocalVariable = _context_variable.get("resource", null)
		if tree_var == null:
			_dock._set_status("Could not resolve the variable to edit.", true)
			return
		# Surface the property accessors (first-class fields, not attributes) to the dialog's populate path
		# by merging them into the attributes payload it reads; the confirm path copies them back out.
		var edit_attributes: Dictionary = (tree_var.attributes as Dictionary).duplicate(true) if tree_var.attributes is Dictionary else {}
		if tree_var.has_property_accessors():
			edit_attributes["setter_body"] = tree_var.setter_body
			edit_attributes["getter_body"] = tree_var.getter_body
			edit_attributes["setter_param"] = tree_var.setter_param
		# A `var hp := 100` is offered the one tick that writes the type Godot infers for it.
		# So is an untyped `@export var damage = 3`, which already knows the type its value implies,
		# and an untyped `var tint = Color.WHITE`, whose tick writes `: Variant` - unticked, as the
		# file has it. Only an inferred line Godot cannot name a type for has no tick to offer.
		var inferred_type: String = NativeVariableMarks.gdscript_type_word(tree_var.type_name,
			tree_var.default_value, true) if tree_var.inferred_type else (tree_var.type_name if tree_var.untyped else "")
		_dock._variable_dlg.open_for_edit(
			"tree",
			{"editing": true, "variable_resource": tree_var, "attributes": edit_attributes,
				"inferred_type": inferred_type if inferred_type != "Variant" or tree_var.untyped else "",
				"export_hint": tree_var.export_hint, "options": tree_var.options},
			tree_var.name,
			tree_var.type_name,
			tree_var.default_value,
			false,
			"Edit Variable",
			tree_var.is_constant,
			tree_var.exported,
			tree_var.onready,
			tree_var.is_static
		)
		return
	if scope == "local":
		# A group's own local edits through its group, the same dialog, one branch earlier.
		var owner_group: EventGroup = _context_variable.get("group", null)
		if owner_group != null:
			_dock._variable_dlg.open_for_edit(
				"local",
				{
					"editing": true,
					"original_name": str(_context_variable.get("name", "")),
					"variable_index": int(_context_variable.get("index", -1)),
					"group": owner_group
				},
				str(_context_variable.get("name", "")),
				str(_context_variable.get("type", "Variant")),
				_context_variable.get("default", null),
				false,
				"Edit Variable",
				bool(_context_variable.get("is_constant", false))
			)
			return
		var owner_event: EventRow = _context_variable.get("event_row", null)
		if owner_event == null:
			_dock._set_status("Select the owning event before editing this local variable.", true)
			return
		_dock._variable_dlg.open_for_edit(
			"local",
			{
				"editing": true,
				"original_name": str(_context_variable.get("name", "")),
				"variable_index": int(_context_variable.get("index", -1)),
				"selected_resource": owner_event,
				"static_local": bool(_context_variable.get("static_local", false))
			},
			str(_context_variable.get("name", "")),
			str(_context_variable.get("type", "Variant")),
			_context_variable.get("default", null),
			_is_local_variable_in_use(str(_context_variable.get("name", "")), owner_event),
			"Edit Variable",
			bool(_context_variable.get("is_constant", false))
		)
		return
	var global_name: String = str(_context_variable.get("name", ""))
	_dock._variable_dlg.open_for_edit(
		"global",
		{"editing": true, "original_name": global_name, "attributes": _context_variable.get("attributes", {}),
			"options": _context_variable.get("options", [])},
		global_name,
		str(_context_variable.get("type", "Variant")),
		_context_variable.get("default", null),
		_is_global_variable_in_use(global_name),
		"Edit Variable",
		bool(_context_variable.get("is_constant", false)),
		bool(_context_variable.get("exported", _context_variable.get("exposed", true)))
	)


func _convert_context_variable_scope() -> void:
	if _context_variable.is_empty():
		return
	var scope: String = str(_context_variable.get("scope", "global"))
	if scope == "global":
		_prompt_convert_global_variable_to_local(_context_variable)
		return
	var converted: bool = _convert_variable_scope(_context_variable, "global")
	if not converted:
		_dock._set_status("Could not convert variable to global scope.", true)


func _toggle_context_variable_constant() -> void:
	if _context_variable.is_empty():
		return
	if not bool(_context_variable.get("supports_const", false)):
		_dock._set_status("Const is unavailable for this variable type.", true)
		return
	var scope: String = str(_context_variable.get("scope", "global"))
	var var_name: String = str(_context_variable.get("name", ""))
	var new_constant: bool = not bool(_context_variable.get("is_constant", false))
	var changed: bool = _dock._perform_undoable_sheet_edit("Toggle Variable Constant", func() -> bool:
		if scope == "global":
			var descriptor: Dictionary = _dock._current_sheet.variables.get(var_name, {})
			if descriptor.is_empty():
				return false
			descriptor["const"] = new_constant
			_dock._current_sheet.variables[var_name] = descriptor
			return true
		var owner_event: EventRow = _context_variable.get("event_row", null)
		var local_var: LocalVariable = _resolve_local_variable(owner_event, var_name, int(_context_variable.get("index", -1)))
		if local_var == null:
			return false
		local_var.is_constant = new_constant
		return true
	)
	if changed:
		_dock._mark_dirty("%s variable %s as constant." % ["Marked" if new_constant else "Unmarked", var_name])
		_context_variable["is_constant"] = new_constant


## "Change Type Everywhere...": retypes the declaration AND every value field that sets or compares
## it, as ONE undo step (dock/variable_retype_dialog.gd previews it first). The scan runs INSIDE the
## funnel against the live sheet - the commit replaces resources with snapshot duplicates, so a plan
## captured before the edit could not be applied to it. Reports what it could not convert, because a
## row left holding the old shape is the one thing a retype must never hide.
##
## `ordinal` is WHICH declaration of that name was clicked (EventSheetVariableRetype.ordinal_of):
## two events may each declare their own `i`, and retyping by name alone would silently change the
## first one in the sheet instead of the row under the cursor. It is a structural position, not a
## resource, so it still points at the right declaration after the funnel duplicates everything.
func retype_variable(variable_name: String, new_type: String, ordinal: int = -1) -> bool:
	if _dock._current_sheet == null or variable_name.is_empty() or new_type.is_empty():
		return false
	var preview: Dictionary = EventSheetVariableRetype.plan(_dock._current_sheet, variable_name, new_type, ordinal)
	if not bool(preview.get("found", false)):
		_dock._set_status("\"%s\" is not declared in this sheet." % variable_name, true)
		return false
	if int(preview.get("edits", 0)) == 0 and (preview.get("reviews", []) as Array).is_empty():
		_dock._set_status("%s is already %s." % [variable_name, new_type])
		return false
	# Dictionary so the undoable lambda can report back (GDScript lambdas capture by VALUE - a
	# reassignment inside would be lost; writing KEYS on the captured Dictionary is how the count
	# gets out, the same idiom the paste path uses).
	var report: Dictionary = {"changes": [], "reviews": [], "edits": 0}
	var changed: bool = _dock._perform_undoable_sheet_edit("Change Type of %s" % variable_name, func() -> bool:
		var applied: Dictionary = EventSheetVariableRetype.apply(_dock._current_sheet, variable_name, new_type, ordinal)
		report["changes"] = applied.get("changes", [])
		report["reviews"] = applied.get("reviews", [])
		report["edits"] = applied.get("edits", 0)
		return int(applied.get("edits", 0)) > 0
	)
	if not changed:
		_dock._set_status("Nothing to change - %s is already %s." % [variable_name, new_type])
		return false
	var reviews: int = (report.get("reviews", []) as Array).size()
	var review_note: String = "" if reviews == 0 else " %d row(s) kept their own wording - check them." % reviews
	_dock._mark_dirty("%s is now %s: %d row(s) rewritten.%s" % [variable_name, new_type, (report.get("changes", []) as Array).size(), review_note])
	return true


func _prompt_convert_global_variable_to_local(entry: Dictionary) -> void:
	if _dock._current_sheet == null:
		return
	var options: Array[Dictionary] = _dock._queries.collect_event_row_options()
	if options.is_empty():
		_dock._set_status("Add an event row first, then convert this variable to local.", true)
		return
	var picker: OptionButton = OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for option: Dictionary in options:
		picker.add_item(str(option.get("label", "")))
		picker.set_item_metadata(picker.item_count - 1, str(option.get("uid", "")))
	var convert: Callable = func() -> void:
		if not _convert_variable_scope(entry, "local", str(picker.get_item_metadata(picker.selected))):
			_dock._set_status("Could not convert variable to local scope.", true)
	load(_dock.SMALL_PROMPT_PATH).open(_dock, {
		"title": EventSheetL10n.translate("Make %s local to one event?") % str(entry.get("name", "")),
		"say": EventSheetL10n.translate("Only the event you pick, and the events under it, will see it."),
		"body": picker,
		"note": EventSheetL10n.translate("Ctrl+Z undoes it."),
		"main": EventSheetL10n.translate("Make it local"),
		"on_main": convert,
	})


func _convert_variable_scope(entry: Dictionary, target_scope: String, target_event_uid: String = "") -> bool:
	if _dock._current_sheet == null or entry.is_empty():
		return false
	var source_scope: String = str(entry.get("scope", "global"))
	var var_name: String = str(entry.get("name", ""))
	var type_name: String = str(entry.get("type", "Variant"))
	var default_value: Variant = entry.get("default", null)
	var is_constant: bool = bool(entry.get("is_constant", false))
	if source_scope == target_scope:
		return false
	var converted: bool = _dock._perform_undoable_sheet_edit("Convert Variable Scope", func() -> bool:
		if source_scope == "global" and target_scope == "local":
			var descriptor: Dictionary = _dock._current_sheet.variables.get(var_name, {})
			if descriptor.is_empty():
				_dock._set_status("Global variable %s no longer exists." % var_name, true)
				return false
			var target_event: EventRow = _dock._queries.find_event_row_by_uid(target_event_uid)
			if target_event == null:
				_dock._set_status("Select a target event for local conversion.", true)
				return false
			if _resolve_local_variable(target_event, var_name) != null:
				_dock._set_status("Target event already has a local variable named %s." % var_name, true)
				return false
			var local_var: LocalVariable = LocalVariable.new()
			local_var.name = var_name
			local_var.type_name = type_name
			local_var.type = _dock._queries.type_from_name(type_name)
			local_var.default_value = default_value
			local_var.is_constant = is_constant
			target_event.local_variables.append(local_var)
			_dock._current_sheet.variables.erase(var_name)
			return true
		if source_scope == "local" and target_scope == "global":
			var owner_event: EventRow = entry.get("event_row", null)
			var local_var: LocalVariable = _resolve_local_variable(owner_event, var_name, int(entry.get("index", -1)))
			if local_var == null:
				_dock._set_status("Local variable %s no longer exists." % var_name, true)
				return false
			if _dock._current_sheet.variables.has(var_name):
				_dock._set_status("A global variable named %s already exists." % var_name, true)
				return false
			_dock._current_sheet.variables[var_name] = {
				"type": local_var.type_name,
				"default": local_var.default_value,
				"const": local_var.is_constant,
				"exposed": true
			}
			owner_event.local_variables.remove_at(owner_event.local_variables.find(local_var))
			return true
		return false
	)
	if converted:
		_dock._mark_dirty("Converted variable %s to %s scope." % [var_name, target_scope])
	return converted


func _variable_type_supports_const(type_name: String) -> bool:
	return type_name != "Variant"


func _is_global_variable_in_use(var_name: String) -> bool:
	if _dock._current_sheet == null or var_name.is_empty():
		return false
	return _resource_array_uses_variable(_dock._current_sheet.events, var_name)


func _is_local_variable_in_use(var_name: String, selected_resource: Resource) -> bool:
	if var_name.is_empty() or not (selected_resource is EventRow):
		return false
	return _event_row_uses_variable(selected_resource as EventRow, var_name)


func _resource_array_uses_variable(resources: Array, var_name: String) -> bool:
	for resource_entry in resources:
		if _resource_uses_variable(resource_entry, var_name):
			return true
	return false


func _resource_uses_variable(resource_entry: Resource, var_name: String) -> bool:
	if resource_entry == null:
		return false
	if resource_entry is EventRow:
		return _event_row_uses_variable(resource_entry as EventRow, var_name)
	if resource_entry is EventGroup:
		return _resource_array_uses_variable(_dock._ace_apply._group_children_array(resource_entry as EventGroup), var_name)
	return false


func _event_row_uses_variable(event_row: EventRow, var_name: String) -> bool:
	if event_row == null:
		return false
	if _ace_entry_uses_variable(event_row.trigger, var_name):
		return true
	for condition in event_row.conditions:
		if _ace_entry_uses_variable(condition, var_name):
			return true
	for action_entry in event_row.actions:
		if _ace_entry_uses_variable(action_entry, var_name):
			return true
	return _resource_array_uses_variable(event_row.sub_events, var_name)


func _ace_entry_uses_variable(entry: Resource, var_name: String) -> bool:
	if entry == null:
		return false
	if entry is ACECondition:
		var condition_entry: ACECondition = entry as ACECondition
		var condition_params: Dictionary = condition_entry.params
		if condition_params.is_empty():
			condition_params = condition_entry.parameters
		return _dictionary_uses_variable(condition_params, var_name, 0)
	if entry is ACEAction:
		var action_entry: ACEAction = entry as ACEAction
		var action_params: Dictionary = action_entry.params
		if action_params.is_empty():
			action_params = action_entry.parameters
		return _dictionary_uses_variable(action_params, var_name, 0)
	return false


func _dictionary_uses_variable(values: Dictionary, var_name: String, depth: int) -> bool:
	if depth >= VARIABLE_USAGE_MAX_DEPTH or var_name.is_empty() or values.is_empty():
		return false
	for value in values.values():
		if value is Dictionary and _dictionary_uses_variable(value as Dictionary, var_name, depth + 1):
			return true
		if value is Array:
			for nested_value in value:
				if nested_value is Dictionary and _dictionary_uses_variable(nested_value as Dictionary, var_name, depth + 1):
					return true
				if nested_value == var_name:
					return true
		elif str(value) == var_name:
			return true
	return false

# Godot EventSheets - the New / Edit Function window.
#
# One plain form: Name, Kind (and what an Expression returns), Parameters with "Add Parameter",
# Description, Share and Code, with the Inspector button behind an Advanced switch. Help is each
# field's tooltip, what is wrong is a line under its field, and the Code line is the `func` line
# built from the compiler's own formatters, so it can never disagree with the code that ships.
#
# The picker metadata (description / display name / category) is not asked here: the window CARRIES
# it (_carried_*), and an edit confirmed with nothing changed is not sent at all, so an untouched
# open-and-save stays byte-identical.
@tool
class_name EventSheetFunctionDialog
extends RefCounted

signal function_confirmed(data: Dictionary)

# "What kind is it?" -> the EventFunction return type the three-way expose derives its directive from
# (void = action, bool = condition, any other value = expression). Index-stable: build_function_data()
# and the tests read the dropdown by index.
const USABLE_AS: Array[Dictionary] = [
	{"kind": "action", "kind_label": "Action"},
	{"kind": "condition", "kind_label": "Condition"},
	{"kind": "expression", "kind_label": "Expression"},
]
# Value types offered when the function is an Expression, as the code writes them. Order is
# index-stable (build_function_data + the unit tests read VALUE_TYPES[selected]).
const VALUE_TYPES: Array[Dictionary] = [
	{"label": "float", "type": TYPE_FLOAT},
	{"label": "int", "type": TYPE_INT},
	{"label": "String", "type": TYPE_STRING},
	{"label": "bool", "type": TYPE_BOOL},
	{"label": "Vector2", "type": TYPE_VECTOR2},
	{"label": "Vector3", "type": TYPE_VECTOR3},
	{"label": "Variant", "type": TYPE_MAX},
]
const PARAM_TYPES: PackedStringArray = ["float", "int", "bool", "String", "Vector2", "Vector3", "Variant"]

const PLAIN_PATH := "res://addons/eventsheet/editor/plain_form.gd"

var _dialog: ConfirmationDialog = null
# Non-empty while editing an existing function (its CURRENT name): switches the window to edit mode -
# the taken-names check allows the function's own name, and the confirmed payload carries the original
# name so the apply updates that function instead of appending a new one.
var _original_name: String = ""
## What an edit opened with: confirmed unchanged, nothing is sent.
var _opened_data: Dictionary = {}
var _name_edit: LineEdit = null
var _doc_comment_edit: TextEdit = null
## The description this function's own rows compose, offered by a button. Held only while the window
## is open: a draft is never stored anywhere, so there is nowhere for a stale one to hide.
var _drafted_description: String = ""
var _draft_button: Button = null
var _tool_button_edit: LineEdit = null
## Under the Inspector button: the button would not run, because this sheet does not run in the editor.
var _button_note: EventSheetPopupUI.StateNote = null
## Whether this sheet runs in the editor (a tool sheet, or a behaviour that previews there).
var _runs_in_editor: bool = false
var _tool_mode: bool = false
var _usable_option: OptionButton = null
var _value_type_row: Control = null
var _value_type_option: OptionButton = null
var _params_tree: Tree = null
var _add_param_button: Button = null
var _param_dialog: EventSheetParamDialog = null
## Values carried through an edit untouched (see the header).
var _carried_params: Array[Dictionary] = []
var _carried_description: String = ""
var _carried_display_name: String = ""
var _carried_category: String = ""
var _expose_check: CheckBox = null
var _problem_label: Label = null
var _taken_names_provider: Callable = Callable()
## The open sheet, asked for the names its script already uses and for its enums.
var _sheet_provider: Callable = Callable()
## What `taken_names.gd` answered for this opening, null until asked.
var _taken: Variant = null
const NAMES_PATH := "res://addons/eventsheet/editor/taken_names.gd"
## The `func` line.
var _preview_signature: LineEdit = null
var _advanced: CheckButton = null
var _button_row: Control = null
var _plain: Script = null


## The sentence a kind choice shows as the pointer rests on it, with its examples.
static func kind_description(kind: String) -> String:
	match kind:
		"condition":
			return EventSheetL10n.translate("A condition asks a yes or no question: the event only runs when it answers yes. It sits in the left-hand lane. For example: Is Dead, Is Full Health.")
		"expression":
			return EventSheetL10n.translate("An expression answers with a value you can use inside any parameter box, like a number or some text. For example: Health %, Remaining Shields.")
	return EventSheetL10n.translate("An action does something when the event runs: change a value, move, play a sound. It sits in the right-hand lane. For example: Take Damage, Heal, Knock Back.")


## The words a kind choice shows in the dropdown.
static func kind_choice_text(entry: Dictionary) -> String:
	return EventSheetL10n.translate(str(entry.get("kind_label")))


func init_dialog(parent_node: Node) -> void:
	if _dialog != null:
		return
	_plain = load(PLAIN_PATH)
	# OK closes the window itself, and only when the function is accepted - a refused name keeps the
	# form open with the reason under it rather than closing and popping back up.
	var parts: Dictionary = EventSheetPopupUI.panel_window(EventSheetL10n.translate("Create Function"), Vector2i.ZERO,
		parent_node, EventSheetL10n.translate("Create"), _on_confirmed)
	_dialog = parts["window"]
	_dialog.cancel_button_text = EventSheetL10n.translate("Cancel")
	var form: VBoxContainer = parts["box"]
	form.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(_plain.WIDTH), 0.0)
	var grid: GridContainer = _plain.grid(form)

	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = EventSheetL10n.translate("Take Damage")
	_name_edit.text_changed.connect(func(_t: String) -> void: _refresh_studio())
	_dialog.register_text_enter(_name_edit)
	var name_cell: VBoxContainer = _plain.row(grid, "Name", _name_edit,
		EventSheetL10n.translate("Write it in plain words - \"Take Damage\" becomes take_damage in the generated GDScript. Other rows call it by this name."))
	_problem_label = Label.new()
	_problem_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Width-bound so the autowrap label can't report a runaway min height and balloon the window.
	_problem_label.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(300.0), 0.0)
	_problem_label.visible = false
	_problem_label.add_theme_color_override("font_color", EventSheetPopupUI.readable_on_panel(
		EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_ERROR)))
	name_cell.add_child(_problem_label)

	_usable_option = EventSheetPopupUI.described_option(_plain.dropdown())
	for entry: Dictionary in USABLE_AS:
		EventSheetPopupUI.add_described_item(_usable_option, kind_choice_text(entry),
			EventSheetPopupUI.wrapped_tooltip(kind_description(str(entry.get("kind")))))
	_usable_option.item_selected.connect(func(index: int) -> void: _select_usable(index))
	_plain.row(grid, "Kind", _usable_option)

	_value_type_option = EventSheetPopupUI.described_option(_plain.dropdown())
	for entry: Dictionary in VALUE_TYPES:
		EventSheetPopupUI.add_described_item(_value_type_option, str(entry.get("label")),
			value_type_description(int(entry.get("type"))))
	_value_type_option.item_selected.connect(func(_index: int) -> void: _refresh_studio())
	_value_type_row = _plain.row(grid, "Returns", _value_type_option)

	_params_tree = Tree.new()
	_params_tree.columns = 2
	_params_tree.hide_root = true
	_params_tree.custom_minimum_size.y = EventSheetPalette.scaled_f(72.0)
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if theme != null and theme.has_stylebox("panel", "TreeSecondary"):
		_params_tree.theme_type_variation = &"TreeSecondary"
	_params_tree.item_activated.connect(_edit_selected_param)
	_params_tree.gui_input.connect(_on_params_key)
	var params_cell: VBoxContainer = _plain.row(grid, "Parameters", _params_tree,
		EventSheetL10n.translate("The inputs the function takes. Double-click one to change or remove it."))
	_add_param_button = Button.new()
	_add_param_button.text = EventSheetL10n.translate("Add Parameter")
	_add_param_button.icon = EventSheetEditorIcons.icon("Add")
	_add_param_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_add_param_button.pressed.connect(_add_param)
	params_cell.add_child(_add_param_button)

	# Godot documentation comment (the `##` block above the function). One line at rest; a comment the
	# file wrote on several lines shows them.
	_doc_comment_edit = TextEdit.new()
	_doc_comment_edit.placeholder_text = EventSheetL10n.translate("Shown in Add Action")
	_doc_comment_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_doc_comment_edit.text_changed.connect(_fit_description)
	_doc_comment_edit.gui_input.connect(_on_description_key)
	var about_cell: VBoxContainer = _plain.row(grid, "Description", _doc_comment_edit,
		EventSheetL10n.translate("Godot's own documentation for this function, written above it as ## lines. BBCode is allowed; Shift+Enter starts a new line."))
	EventSheetBBCodeSelectionBar.attach(_doc_comment_edit)
	# The offer beside the field: what this function's OWN rows would say about it. Nothing is written
	# until the button is pressed - a draft never overwrites words a person typed.
	_draft_button = Button.new()
	_draft_button.text = EventSheetL10n.translate("Use this draft")
	_draft_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_draft_button.pressed.connect(func() -> void:
		_doc_comment_edit.text = _drafted_description
		_fit_description())
	_draft_button.visible = false
	about_cell.add_child(_draft_button)

	_expose_check = CheckBox.new()
	_expose_check.text = EventSheetL10n.translate("Other sheets can use it")
	_expose_check.toggled.connect(func(_on: bool) -> void: _refresh_studio())
	_plain.row(grid, "Share", _expose_check,
		EventSheetL10n.translate("Ticked: this function shows up in the Add Action / Condition picker for every sheet in the project. Unticked: only events in this sheet can call it."))

	# Inspector button: name a label and this function gets a one-click button in the Inspector
	# (@export_tool_button). Empty = no button (the default; most functions).
	_tool_button_edit = LineEdit.new()
	_tool_button_edit.placeholder_text = EventSheetL10n.translate("e.g. Re-bake  (empty = no button)")
	_tool_button_edit.text_changed.connect(func(_t: String) -> void: _refresh_studio())
	_dialog.register_text_enter(_tool_button_edit)
	_button_row = _plain.row(grid, "Inspector button", _tool_button_edit,
		EventSheetL10n.translate("Puts a clickable button on this node's Inspector panel, labelled with whatever you type here. Pressing it runs this function right there in the editor. Leave it empty (the usual case) and no button appears."))
	_button_note = _plain.note(_button_row)
	# A line that comes or goes takes its height with it, so no gap stays where it was.
	for line: Control in [_button_note, _problem_label]:
		line.visibility_changed.connect(func() -> void: _plain.refit.call_deferred(_dialog))

	_preview_signature = _plain.code_line()
	_plain.row(grid, "Code", _preview_signature)
	_advanced = _plain.advanced_switch(form, func(on: bool) -> void:
		_button_row.visible = on
		_plain.refit(_dialog))
	_button_row.visible = false
	_select_usable(0)


func _fit_description() -> void:
	var lines: int = clampi(_doc_comment_edit.get_line_count(), 1, 3)
	_doc_comment_edit.custom_minimum_size.y = EventSheetPalette.scaled_f(31.0 + 20.0 * (lines - 1))


## Tab moves on and Enter accepts, as in every other field; Shift+Enter starts a new line.
func _on_description_key(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.ctrl_pressed:
		return
	if key.keycode == KEY_TAB:
		var next: Control = _doc_comment_edit.find_prev_valid_focus() if key.shift_pressed else _doc_comment_edit.find_next_valid_focus()
		if next != null:
			next.grab_focus()
		_doc_comment_edit.accept_event()
	elif key.keycode in [KEY_ENTER, KEY_KP_ENTER] and not key.shift_pressed:
		_doc_comment_edit.accept_event()
		if not _dialog.get_ok_button().disabled:
			_on_confirmed()


## The parameters as rows: name and type.
func _fill_params() -> void:
	_params_tree.clear()
	var root: TreeItem = _params_tree.create_item()
	for param: Dictionary in _carried_params:
		var item: TreeItem = _params_tree.create_item(root)
		var type_name: String = str(param.get("type_name", "Variant"))
		item.set_text(0, str(param.get("id")))
		item.set_auto_translate_mode(0, Node.AUTO_TRANSLATE_MODE_DISABLED)
		var type_icon: Texture2D = EventSheetEditorIcons.icon(type_name)
		if type_icon != null:
			item.set_icon(0, type_icon)
		var fallback: String = str(param.get("default", ""))
		item.set_text(1, type_name if fallback.is_empty() else "%s = %s" % [type_name, fallback])
		item.set_auto_translate_mode(1, Node.AUTO_TRANSLATE_MODE_DISABLED)
		item.set_custom_color(1, EventSheetPopupUI.muted_text_color())


func _on_params_key(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.keycode != KEY_DELETE or _params_tree.get_selected() == null:
		return
	_carried_params.remove_at(_params_tree.get_selected().get_index())
	_params_tree.accept_event()
	_fill_params()
	_refresh_studio()


func _add_param() -> void:
	_ensure_param_dialog()
	_param_dialog.open_for_new_param(_draft_function())


func _edit_selected_param() -> void:
	if _params_tree.get_selected() == null:
		return
	_ensure_param_dialog()
	_param_dialog.open_for_param(_draft_function(), _params_tree.get_selected().get_index())


## The small parameter window, over this one; what it answers changes only the list here until the
## function itself is confirmed.
func _ensure_param_dialog() -> void:
	if _param_dialog != null:
		return
	_param_dialog = EventSheetParamDialog.new()
	_param_dialog.init_dialog(_dialog)
	_param_dialog.set_enum_provider(func() -> PackedStringArray: return enum_names_of(_sheet()))
	_param_dialog.hide_full_editor_door()
	_param_dialog.param_confirmed.connect(_take_param)


## The names of a sheet's enums, for a parameter's type list.
static func enum_names_of(sheet: EventSheetResource) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if sheet != null:
		for row: Variant in sheet.events:
			if row is EnumRow and (row as EnumRow).enabled:
				names.append((row as EnumRow).enum_name)
	return names


## The function as the window holds it, for the parameter window to read names and defaults from.
func _draft_function() -> EventFunction:
	var draft: EventFunction = EventFunction.new()
	draft.function_name = _name_edit.text.strip_edges().to_snake_case()
	for entry: Dictionary in _carried_params:
		var param: ACEParam = ACEParam.new()
		param.id = str(entry.get("id"))
		param.type_name = str(entry.get("type_name", "Variant"))
		param.gdscript_default = str(entry.get("default", ""))
		param.description = str(entry.get("description", ""))
		draft.params.append(param)
	return draft


func _take_param(data: Dictionary) -> void:
	var index: int = int(data.get("index", -1))
	if bool(data.get("removed", false)):
		if index >= 0 and index < _carried_params.size():
			_carried_params.remove_at(index)
	else:
		var entry: Dictionary = {"id": str(data.get("id")), "type_name": str(data.get("type_name", "Variant")),
			"default": str(data.get("default", "")), "description": str(data.get("description", ""))}
		if index >= 0 and index < _carried_params.size():
			if _carried_params[index].has("was"):
				entry["was"] = _carried_params[index]["was"]
			_carried_params[index] = entry
		else:
			_carried_params.append(entry)
	_fill_params()
	_refresh_studio()


## Names already taken on the sheet (functions + variables) - duplicates are refused.
func set_taken_names_provider(provider: Callable) -> void:
	_taken_names_provider = provider


## The dock gives the open sheet, so a name its script already uses is refused.
func set_sheet_provider(provider: Callable) -> void:
	_sheet_provider = provider


func _sheet() -> EventSheetResource:
	return _sheet_provider.call() if _sheet_provider.is_valid() else null


## Why the script cannot take `function_name` for a function, "" when it can.
func _name_problem(function_name: String) -> String:
	var sheet: EventSheetResource = _sheet()
	if sheet == null:
		return ""
	var names: GDScript = load(NAMES_PATH)
	if _taken == null:
		_taken = names.of(sheet)
	# A name with a leading underscore may be one of Godot's own callbacks, written over on purpose.
	var host: String = "" if function_name.begins_with("_") else EventSheetVariableOwners.variable_scope_class(sheet)
	if not EventSheetIdentifierRules.is_valid(function_name) and not EventSheetIdentifierRules.RESERVED.has(function_name):
		return ""
	return names.problem(function_name, _taken, host)


## The dock tells this per open: whether the sheet is an editor tool.
func set_tool_mode_context(enabled: bool) -> void:
	_tool_mode = enabled
	_runs_in_editor = enabled


## A behaviour that previews in the editor runs there too, so its Inspector button works.
func set_preview_context(previews: bool) -> void:
	_runs_in_editor = _runs_in_editor or previews


## Whether a new function of `sheet` starts with "Other sheets can use this" ticked: a sheet with a class
## name can be reached by another sheet, so its functions start shared; an unnamed one has nothing for
## another sheet to name, so they start private. Only the starting state of the tick - the resource
## default, a function loaded from disk and every emitted byte are untouched.
static func starts_published(sheet: EventSheetResource) -> bool:
	return sheet != null and not sheet.custom_class_name.strip_edges().is_empty()


## Opens the window for a NEW function. `kind` pre-selects a kind ("action" / "condition" /
## "expression", empty = Action); `publish` pre-ticks the publish checkbox.
func open(kind: String = "", publish: bool = false) -> void:
	_taken = null
	_original_name = ""
	_opened_data = {}
	_dialog.title = EventSheetL10n.translate("Create Function")
	_dialog.ok_button_text = EventSheetL10n.translate("Create")
	_carried_params = []
	_carried_description = ""
	_carried_display_name = ""
	_carried_category = ""
	_name_edit.text = ""
	_doc_comment_edit.text = ""
	_fit_description()
	_tool_button_edit.text = ""
	_draft_button.visible = false
	_expose_check.button_pressed = publish
	_problem_label.visible = false
	_reset_value_type_items()
	_value_type_option.select(0)
	_advanced.set_pressed_no_signal(false)
	_button_row.visible = false
	_fill_params()
	_select_usable(_usable_index_for_kind(kind))
	_preview_signature.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("This sheet is an editor tool: this function runs INSIDE the editor (File > Run or an Inspector button), never in the game.")) \
		if _tool_mode else ""
	if _dialog.is_inside_tree():
		_dialog.reset_size()
		EventSheetPopupUI.popup_fitted(_dialog)
		_name_edit.grab_focus()


## The kind index for a kind string; defaults to Action (0) for an empty/unknown kind.
func _usable_index_for_kind(kind: String) -> int:
	for index: int in range(USABLE_AS.size()):
		if str(USABLE_AS[index].get("kind")) == kind:
			return index
	return 0


## Opens the window pre-filled from an existing function (edit mode). The kind is derived from the
## return type exactly the way the canvas classifies it (void = Action, bool = Condition, typed =
## Expression). The picker metadata is carried through untouched rather than shown as fields.
func open_for_edit(event_function: EventFunction) -> void:
	open()
	_original_name = event_function.function_name
	_dialog.ok_button_text = EventSheetL10n.translate("Save")
	_name_edit.text = event_function.function_name
	_doc_comment_edit.text = event_function.doc_comment
	_tool_button_edit.text = event_function.tool_button_label
	_carried_description = event_function.description
	_carried_display_name = event_function.ace_display_name
	_carried_category = event_function.ace_category
	# Represent whatever type this function returns, using the compiler's own emitted type name as the
	# truth: a type with no fixed entry (a class, Color, Array ...) rides in an extra Value entry that
	# shows that exact `-> Type`, so opening + saving with no change is a byte-safe no-op.
	if not event_function.return_type_name.strip_edges().is_empty():
		_add_custom_value_type(event_function.return_type_name.strip_edges())
		_select_usable(2)
	elif event_function.return_type == TYPE_NIL:
		_select_usable(0)
	elif event_function.return_type == TYPE_BOOL:
		_select_usable(1)
	else:
		var builtin_index: int = _builtin_value_type_index(event_function.return_type)
		if builtin_index >= 0:
			_value_type_option.select(builtin_index)
		else:
			_add_custom_value_type(EventSheetCompiler._function_return_type_name(event_function))
		_select_usable(2)
	for param: ACEParam in event_function.params:
		_carried_params.append({
			"was": param.id,
			"id": param.id,
			"type_name": param.type_name,
			"default": param.gdscript_default,
			"description": param.description,
		})
	_expose_check.button_pressed = event_function.expose_as_ace
	_fit_description()
	_fill_params()
	_show_draft_offer(event_function)
	_advanced.set_pressed_no_signal(not event_function.tool_button_label.strip_edges().is_empty())
	_button_row.visible = _advanced.button_pressed
	_refresh_studio()
	_opened_data = build_function_data()
	_plain.refit(_dialog)


## Shows what this function's rows would say about it, and offers to put those words in the field.
## Only when the function has no description yet.
func _show_draft_offer(event_function: EventFunction) -> void:
	_drafted_description = EventSheetDescriptionDrafts.for_function(event_function)
	var already_described: bool = not EventSheetDescriptions.for_function(event_function).is_empty()
	# The shared offer budget decides, so a person who ignored this suggestion is not shown it again
	# on every open of the same function.
	_draft_button.visible = EventSheetDescriptionDrafts.may_offer("function",
		event_function.function_name, already_described, _drafted_description)
	if _draft_button.visible:
		_draft_button.tooltip_text = EventSheetPopupUI.wrapped_tooltip(
			EventSheetL10n.translate("No description yet. Its own rows say: \"%s\"") % _drafted_description)


func _select_usable(index: int) -> void:
	_usable_option.select(index)
	EventSheetPopupUI.follow_description(_usable_option)
	_sync_value_type_visibility()
	_refresh_studio()


## Rebuilds the Code line, the title and what is wrong from the current state - called on every
## keystroke and choice. Uses raw (unvalidated) fields, and a `new_function` placeholder while the
## name is incomplete, so the line never renders broken GDScript.
func _refresh_studio() -> void:
	if _preview_signature == null:
		return
	var kind: String = _usable_kind()
	var raw_name: String = _name_edit.text.strip_edges()
	var signature_name: String = raw_name.to_snake_case()
	var named: bool = not signature_name.is_empty() and signature_name.is_valid_identifier()
	if not named:
		signature_name = "new_function"
	_preview_signature.text = format_signature(signature_name, _return_type_for_kind(kind), collect_params(), _selected_return_type_name())
	_dialog.title = EventSheetL10n.translate("Edit Function") if not _original_name.is_empty() \
		else EventSheetL10n.translate("Create Function")
	_button_note.say(EventSheetL10n.translate("This sheet is not a tool, so the button will not run in the editor.")
		if not _runs_in_editor and not _tool_button_edit.text.strip_edges().is_empty() else "", EventSheetPopupUI.TONE_WARNING)
	# The problem is said as it is typed. An empty name is not one yet - the window has just opened -
	# so it stays quiet, with the main button off.
	var problem: String = str(build_function_data().get("problem", ""))
	_show_problem("" if raw_name.is_empty() else problem)
	_dialog.get_ok_button().disabled = not problem.is_empty()


func _return_type_for_kind(kind: String) -> int:
	match kind:
		"condition":
			return TYPE_BOOL
		"expression":
			if _value_type_option.selected >= VALUE_TYPES.size():
				# A custom / not-listed return carried by return_type_name: store TYPE_MAX (Variant),
				# matching how the importer lifts one, so return_type never disagrees.
				return TYPE_MAX
			return int(VALUE_TYPES[maxi(_value_type_option.selected, 0)].get("type"))
		_:
			return TYPE_NIL


## The exact `-> Type` name currently chosen when it can't be a builtin entry, or "" otherwise.
func _selected_return_type_name() -> String:
	if _usable_kind() != "expression":
		return ""
	if _value_type_option.selected >= VALUE_TYPES.size():
		return _value_type_option.get_item_text(_value_type_option.selected).strip_edges()
	return ""


## Index of the VALUE_TYPES entry for a Variant.Type, or -1 when that type has none (Color, Array, ...).
func _builtin_value_type_index(return_type: int) -> int:
	for index: int in range(VALUE_TYPES.size()):
		if int(VALUE_TYPES[index].get("type")) == return_type:
			return index
	return -1


## The sentence the open value-type list shows for a VALUE_TYPES entry.
static func value_type_description(value_type: int) -> String:
	match value_type:
		TYPE_FLOAT:
			return EventSheetL10n.translate("A number with a fraction: speeds, distances, seconds.")
		TYPE_INT:
			return EventSheetL10n.translate("A whole number: counts, health, coins.")
		TYPE_STRING:
			return EventSheetL10n.translate("Text, like a name or a line of dialogue.")
		TYPE_BOOL:
			return EventSheetL10n.translate("True or false: answers a yes/no question.")
		TYPE_VECTOR2:
			return EventSheetL10n.translate("A 2D point or direction (x, y).")
		TYPE_VECTOR3:
			return EventSheetL10n.translate("A 3D point or direction (x, y, z).")
		TYPE_MAX:
			return EventSheetL10n.translate("Any type at all. The editor cannot check it for you.")
	return ""


## Appends an extra Value entry naming a type no fixed entry offers and selects it, so the dropdown
## shows the function's exact `-> Type`.
func _add_custom_value_type(type_name: String) -> void:
	EventSheetPopupUI.add_described_item(_value_type_option, type_name,
		EventSheetL10n.translate("A type of your own project, kept as it is written."))
	_value_type_option.select(_value_type_option.item_count - 1)


## Drops any extra entry a prior edit appended, so each open starts with only VALUE_TYPES.
func _reset_value_type_items() -> void:
	while _value_type_option.item_count > VALUE_TYPES.size():
		_value_type_option.remove_item(_value_type_option.item_count - 1)


## The exact generated `func` signature - built from a transient EventFunction run through the
## COMPILER's own static formatters, so the IN CODE line can never disagree with the code that ships.
static func format_signature(function_name: String, return_type: int, params: Array, return_type_name: String = "") -> String:
	var event_function: EventFunction = EventFunction.new()
	event_function.function_name = function_name
	event_function.return_type = return_type
	event_function.return_type_name = return_type_name
	for param_entry: Variant in params:
		var param: ACEParam = ACEParam.new()
		param.id = str((param_entry as Dictionary).get("id"))
		param.type_name = str((param_entry as Dictionary).get("type_name", "Variant"))
		param.gdscript_default = str((param_entry as Dictionary).get("default", ""))
		event_function.params.append(param)
	return "func %s(%s) -> %s" % [
		function_name,
		EventSheetCompiler._emit_function_params(event_function),
		EventSheetCompiler._function_return_type_name(event_function),
	]


## The Value row only matters for an Expression (Action = void, Condition = bool).
func _sync_value_type_visibility() -> void:
	if _value_type_row != null:
		_value_type_row.visible = _usable_kind() == "expression"


func _usable_kind() -> String:
	return str(USABLE_AS[maxi(_usable_option.selected, 0)].get("kind"))


## The carried parameters as [{id, type_name, default, description}].
func collect_params() -> Array[Dictionary]:
	var params: Array[Dictionary] = _carried_params.duplicate(true)
	for param: Dictionary in params:
		param.erase("was")
	return params


## {old name: new name} of every parameter renamed since the window opened.
func renamed_params() -> Dictionary:
	var renamed: Dictionary = {}
	for param: Dictionary in _carried_params:
		if param.has("was") and str(param["was"]) != str(param["id"]):
			renamed[str(param["was"])] = str(param["id"])
	return renamed


func _on_confirmed() -> void:
	var data: Dictionary = build_function_data()
	if not str(data.get("problem", "")).is_empty():
		_show_problem(str(data.get("problem")))
		return
	_dialog.hide()
	if not _original_name.is_empty() and data == _opened_data:
		return
	if not renamed_params().is_empty():
		data["renamed_params"] = renamed_params()
	function_confirmed.emit(data)


## The amber reason under the form: shown while there is one, hidden when there is none.
func _show_problem(problem: String) -> void:
	_problem_label.text = "✗ %s" % problem if not problem.is_empty() else ""
	_problem_label.visible = not problem.is_empty()


## Why a new name of the function or of a parameter would change what a line of it means, "" when not.
func _clash_line(function_name: String) -> String:
	var sheet: EventSheetResource = _sheet()
	if sheet == null or _original_name.is_empty():
		return ""
	var clash: GDScript = load("res://addons/eventsheet/editor/rename_clash.gd")
	var renamed: Dictionary = renamed_params()
	for old_id: Variant in renamed:
		var said: String = clash.parameter_line(sheet, _original_name, str(old_id), str(renamed[old_id]))
		if not said.is_empty():
			return said
	return clash.member_line(sheet, _original_name, function_name)


## Validated window state -> {name, return_type, params, guards, description, expose,
## ace_display_name, ace_category} or {problem}. Names are snake_cased; the return type is derived
## from the chosen kind.
func build_function_data() -> Dictionary:
	var function_name: String = _name_edit.text.strip_edges().to_snake_case()
	if function_name.is_empty() or not function_name.is_valid_identifier():
		return {"problem": EventSheetL10n.translate("Function names must be valid identifiers (e.g. take_damage).")}
	# In edit mode the function's own current name is not a collision - only OTHER taken names are.
	if function_name != _original_name and _taken_names_provider.is_valid() \
			and (_taken_names_provider.call() as PackedStringArray).has(function_name):
		return {"problem": EventSheetL10n.translate("\"%s\" already exists on this sheet (function or variable).") % function_name}
	if function_name != _original_name:
		var clash: String = _name_problem(function_name)
		if not clash.is_empty():
			return {"problem": clash}
	var params: Array[Dictionary] = collect_params()
	var taken_line: String = _clash_line(function_name)
	if not taken_line.is_empty():
		return {"problem": taken_line}
	# GDScript requires defaulted parameters to be trailing - refuse a gap so the generated
	# function never fails to parse.
	var seen_default: bool = false
	for param: Dictionary in params:
		if not str(param.get("default", "")).is_empty():
			seen_default = true
		elif seen_default:
			return {"problem": EventSheetL10n.translate("Parameters with a default value must come after those without (\"%s\" has no default).") % str(param.get("id"))}
	return {
		"problem": "",
		"editing": _original_name,  # "" = create a new function; non-empty = update the one so named
		"name": function_name,
		"return_type": _return_type_for_kind(_usable_kind()),
		"return_type_name": _selected_return_type_name(),
		"params": params,
		"doc_comment": _doc_comment_edit.text.strip_edges(),
		"tool_button_label": _tool_button_edit.text.strip_edges(),
		# The picker metadata is CARRIED, not authored here (see the header).
		"description": _carried_description,
		"expose": _expose_check.button_pressed,
		"ace_display_name": _carried_display_name,
		"ace_category": _carried_category,
	}

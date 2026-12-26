# EventForge - the focused "Edit Parameter" window.
#
# Clicking a parameter cell on a published verb used to open the WHOLE verb dialog with the cursor
# parked in one field. That is the right window for "redesign this verb" and the wrong one for "this
# input should be called speed, not s".
#
# So this window holds exactly what a parameter IS: its name, its type, an optional default, and the
# line describing it - the four fields the verb dialog's parameter row carries, written through the
# same undo funnel. A plain form: the four rows, the `func` line it writes, a line under a field that
# is wrong, and Delete and "Edit the whole function…" among the window's buttons.
@tool
class_name EventSheetParamDialog
extends RefCounted

## Emitted on Apply (or Delete) with {function: String, index: int, id, type_name, default,
## description, removed: bool}. index < 0 means "append a new parameter".
signal param_confirmed(data: Dictionary)
## Emitted when the user asks for the full verb dialog instead, carrying the verb's name.
signal full_editor_requested(function_name: String)

## The custom action the Delete button sends.
const DELETE_ACTION: StringName = &"param_delete"

const PLAIN_PATH := "res://addons/eventsheet/editor/plain_form.gd"
## The custom action of the button that opens the function's own window.
const WHOLE_ACTION: StringName = &"param_whole_function"

var _plain: GDScript = null
var _dialog: ConfirmationDialog = null
var _name_edit: LineEdit = null
var _type_option: OptionButton = null
var _type_search: LineEdit = null
var _default_edit: LineEdit = null
var _description_edit: LineEdit = null
var _code_line: LineEdit = null
var _delete_button: Button = null
var _full_editor_button: Button = null
## Says why the name will not do, under Name.
var _problem_label: EventSheetPopupUI.StateNote = null
## Says why the default will not do, under Default.
var _default_note: EventSheetPopupUI.StateNote = null
## The sheet's enum names, offered in the type list beside the built-in types.
var _enum_provider: Callable = Callable()
## The names the verb's OTHER parameters already use - a second input of the same name would not parse.
var _taken_param_names: PackedStringArray = PackedStringArray()
## The verb's parameters as they stand, [{id, type_name, default}], for the band and the `func` line.
var _params: Array[Dictionary] = []
## The verb being edited and which of its parameters (-1 while adding a fresh one).
var _function_name: String = ""
var _param_index: int = -1
## Why the parameter's new name would change what a line of the function means, or "":
## (function_name, old_name, new_name) -> String. Set by the dock.
var clash_provider: Callable = Callable()


func init_dialog(parent_node: Node) -> void:
	_plain = load(PLAIN_PATH)
	_dialog = ConfirmationDialog.new()
	_dialog.title = EventSheetL10n.translate("Edit Parameter")
	_dialog.visible = false
	_dialog.min_size = Vector2i.ZERO
	# The window closes itself, and only once the parameter is accepted.
	_dialog.dialog_hide_on_ok = false
	_dialog.confirmed.connect(_on_confirmed)
	parent_node.add_child(_dialog)
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size.x = EventSheetPalette.scaled_f(_plain.WIDTH)
	_dialog.add_child(box)
	var grid: GridContainer = _plain.grid(box)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "amount"
	_name_edit.text_changed.connect(func(_text: String) -> void: _refresh())
	_problem_label = _plain.note(_plain.row(grid, "Name", _name_edit,
		EventSheetL10n.translate("The parameter's name in the GDScript, and the label on the function's row.")))
	var type_box: HBoxContainer = HBoxContainer.new()
	_type_option = EventSheetPopupUI.described_option(_plain.dropdown())
	_type_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_type_option.item_selected.connect(func(_index: int) -> void: _refresh())
	type_box.add_child(_type_option)
	_type_search = LineEdit.new()
	_type_search.placeholder_text = EventSheetL10n.translate("Search types…")
	_type_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_type_search.visible = false
	EventSheetCompletionPopup.attach_entries(_type_search, func(typed: String) -> Array:
		return EventSheetVariableDialog.search_types(typed, _enum_names(), pick_type))
	type_box.add_child(_type_search)
	var search_button: Button = Button.new()
	search_button.icon = EventSheetEditorIcons.icon("Search")
	search_button.text = "" if search_button.icon != null else "?"
	_plain.explain(search_button, EventSheetL10n.translate("Search types…"))
	search_button.pressed.connect(func() -> void: _search_types(not _type_search.visible))
	type_box.add_child(search_button)
	_plain.row(grid, "Type", type_box)
	_default_edit = LineEdit.new()
	_default_edit.placeholder_text = EventSheetL10n.translate("leave empty to make it required")
	_default_edit.text_changed.connect(func(_text: String) -> void: _refresh())
	_default_note = _plain.note(_plain.row(grid, "Default", _default_edit,
		EventSheetL10n.translate("An optional starting value, so whoever uses the function can skip this input. Written as GDScript (10, 1.5, \"idle\", true). Inputs with a default have to come after those without.")))
	_description_edit = LineEdit.new()
	_description_edit.placeholder_text = EventSheetL10n.translate("what this input is for")
	_plain.row(grid, "Description", _description_edit,
		EventSheetL10n.translate("One line explaining this input. It shows in the picker beside the field, which is where somebody decides what to type into it."))
	_code_line = _plain.code_line()
	_plain.row(grid, "Code", _code_line)
	for edit: LineEdit in [_name_edit, _default_edit, _description_edit]:
		_dialog.register_text_enter(edit)
	# The way back to the full verb dialog, and Delete: their own buttons, never OK or Cancel.
	_full_editor_button = _dialog.add_button(EventSheetL10n.translate("Edit the whole function…"), false, WHOLE_ACTION)
	_plain.explain(_full_editor_button, EventSheetL10n.translate("Opens the function's own window: its name, its doc comment, what kind it is and who can use it."))
	_delete_button = _dialog.add_button(EventSheetL10n.translate("Delete"), false, DELETE_ACTION)
	_plain.explain(_delete_button, EventSheetL10n.translate("Removes the input from the function entirely. Anything already calling the function loses the value it was passing here."))
	_delete_button.get_parent().move_child(_delete_button, 0)
	_dialog.custom_action.connect(func(action: StringName) -> void:
		if action == DELETE_ACTION:
			delete_param()
		elif action == WHOLE_ACTION:
			_dialog.hide()
			full_editor_requested.emit(_function_name))
	_fill_types("Variant")


## Opened over the function's own window, "Edit the whole function…" has nowhere to go.
func hide_full_editor_door() -> void:
	_full_editor_button.visible = false


## The names of the sheet's enums, asked each time the window opens.
func set_enum_provider(provider: Callable) -> void:
	_enum_provider = provider


func _enum_names() -> PackedStringArray:
	return _enum_provider.call() if _enum_provider.is_valid() else PackedStringArray()


## The list Add Variable offers, "Variant" (anything) ahead of it and the sheet's enums after.
func _fill_types(current: String) -> void:
	_type_option.clear()
	EventSheetPopupUI.add_described_item(_type_option, EventSheetL10n.translate("Variant · Anything"),
		EventSheetL10n.translate("Accepts any kind of value."), "Variant")
	EventSheetVariableDialog.add_type_items(_type_option)
	for enum_name: String in _enum_names():
		EventSheetPopupUI.add_described_item(_type_option,
			EventSheetL10n.translate("%s · One of a named list") % enum_name, "", enum_name)
	_type_search.text = ""
	_search_types(false)
	pick_type(current)


## Puts the parameter on `type_name`; a type the list does not name is listed as written, not lost.
func pick_type(type_name: String) -> void:
	var found: int = -1
	for index: int in range(_type_option.item_count):
		if not _type_option.is_item_separator(index) and str(_type_option.get_item_metadata(index)) == type_name:
			found = index
			break
	if found < 0:
		# A parameter written without a type: it takes the one of its default (`:=`), or any.
		var untyped: String = EventSheetL10n.translate("The default's type (:=)") if "".join(_signs()).contains(":") \
			else EventSheetL10n.translate("Any type (untyped)")
		found = EventSheetPopupUI.add_described_item(_type_option, type_name if not type_name.is_empty() else untyped, "", type_name)
	_type_option.select(found)
	_type_search.text = ""
	_search_types(false)
	_refresh()


## The type search takes the dropdown's place while it is being typed in.
func _search_types(on: bool) -> void:
	_type_search.visible = on
	_type_option.visible = not on
	if on and _type_search.is_inside_tree():
		_type_search.grab_focus()


## Opens on one existing parameter of `event_function` (index into its params).
func open_for_param(event_function: EventFunction, param_index: int) -> void:
	if event_function == null or param_index < 0 or param_index >= event_function.params.size():
		return
	var param: ACEParam = event_function.params[param_index]
	_read_function(event_function, param_index)
	_dialog.title = EventSheetL10n.translate("Edit parameter {name}").replace("{name}", param.id)
	_name_edit.text = param.id
	_dialog.ok_button_text = EventSheetL10n.translate("Apply")
	_fill_types(param.type_name)
	_default_edit.text = param.gdscript_default
	_description_edit.text = param.description
	_delete_button.visible = true
	_popup()


## Opens blank, to append a fresh parameter to `event_function`.
func open_for_new_param(event_function: EventFunction) -> void:
	if event_function == null:
		return
	_read_function(event_function, -1)
	_dialog.title = EventSheetL10n.translate("Add Parameter")
	_name_edit.text = ""
	# Variant is the honest default for a parameter nobody has typed yet - it accepts anything, so the
	# verb compiles and runs while the author is still deciding.
	_dialog.ok_button_text = EventSheetL10n.translate("Add")
	_fill_types("Variant")
	_default_edit.text = ""
	_description_edit.text = ""
	# Nothing to delete yet.
	_delete_button.visible = false
	_popup()


func _read_function(event_function: EventFunction, param_index: int) -> void:
	_function_name = event_function.function_name
	_param_index = param_index
	_taken_param_names = other_param_names(event_function, param_index)
	_params.clear()
	for param: ACEParam in event_function.params:
		_params.append(load(EventSheetCompiler.PARAM_SPELLING).fields(param))


func _popup() -> void:
	_refresh()
	if _dialog.is_inside_tree():
		EventSheetPopupUI.popup_fitted(_dialog, Vector2i.ZERO)
		_name_edit.call_deferred("grab_focus")
		_name_edit.call_deferred("select_all")


## The verb's parameters with THIS one as the fields describe it - appended when it is new.
func _params_now() -> Array[Dictionary]:
	var now: Array[Dictionary] = []
	for param: Dictionary in _params:
		now.append(param.duplicate())
	var edited: Dictionary = {"id": _name_edit.text.strip_edges(), "type_name": _type_text(),
		"default": _default_edit.text.strip_edges(), "signs": _signs()}
	if _param_index >= 0 and _param_index < now.size():
		now[_param_index] = edited
	else:
		now.append(edited)
	return now


## How the parameter the window opened on is written (`:=`, no space after a comma); nothing for a new one.
func _signs() -> PackedStringArray:
	return _params[_param_index]["signs"] if _param_index >= 0 and _param_index < _params.size() else PackedStringArray()


func _type_text() -> String:
	return str(_type_option.get_item_metadata(maxi(_type_option.selected, 0)))


## The `func` line the verb compiles to with these parameters.
static func func_line(function_name: String, params: Array[Dictionary]) -> String:
	var spelling: GDScript = load(EventSheetCompiler.PARAM_SPELLING)
	var made: Array[ACEParam] = []
	for param: Dictionary in params:
		made.append(spelling.made_of(param))
	return "func %s(%s)" % [function_name, spelling.text_of(made)]


## Why Apply waits, or "": the name (as written - it becomes the parameter in the generated `func`
## line) and the rule that inputs with a default come after those without.
func problem() -> String:
	var name_problem: String = param_name_problem(_name_edit.text.strip_edges(), _taken_param_names)
	if not name_problem.is_empty():
		return name_problem
	var clash: String = _name_clash()
	if not clash.is_empty():
		return clash
	var seen_default: bool = false
	for param: Dictionary in _params_now():
		if not str(param.get("default", "")).is_empty():
			seen_default = true
		elif seen_default:
			return EventSheetL10n.translate("Parameters with a default value must come after those without - move this one down, or give the ones after it defaults too.")
	return ""


func _refresh() -> void:
	if _type_option.selected < 0:
		return
	var params: Array[Dictionary] = _params_now()
	var typed: String = _name_edit.text.strip_edges()
	var bad_name: String = param_name_problem(typed, _taken_param_names)
	# Nothing is wrong with a name not typed yet; the button waits for it all the same.
	var clash: String = _name_clash() if bad_name.is_empty() else ""
	_problem_label.say("" if typed.is_empty() else (bad_name + clash), EventSheetPopupUI.TONE_ERROR)
	var said: String = problem()
	_default_note.say(said if bad_name.is_empty() and clash.is_empty() else "", EventSheetPopupUI.TONE_ERROR)
	_code_line.text = func_line(_function_name, params) if bad_name.is_empty() else ""
	_dialog.get_ok_button().disabled = not said.is_empty()


## The clash line for a typed name of an existing parameter, "" for a new one.
func _name_clash() -> String:
	if not clash_provider.is_valid() or _param_index < 0 or _param_index >= _params.size():
		return ""
	return str(clash_provider.call(_function_name, str(_params[_param_index]["id"]), _name_edit.text.strip_edges()))


## Every parameter name of `event_function` except the one at `skip_index` (-1 skips none).
static func other_param_names(event_function: EventFunction, skip_index: int) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for position: int in range(event_function.params.size()):
		if position != skip_index:
			names.append((event_function.params[position] as ACEParam).id)
	return names


## Why `param_name` cannot name a parameter beside `taken`, or "" when it can. The name is taken as
## written - it becomes the parameter in the generated `func` line - so a space or a keyword is
## refused rather than silently rewritten into something the reader did not type.
static func param_name_problem(param_name: String, taken: PackedStringArray) -> String:
	if param_name.is_empty():
		return EventSheetL10n.translate("A parameter needs a name.")
	if not EventSheetIdentifierRules.is_valid(param_name):
		return EventSheetL10n.translate("\"{name}\" can't be a parameter name - use letters, digits and underscores (move_speed, not move speed), and not a GDScript keyword.").replace("{name}", param_name)
	if taken.has(param_name):
		return EventSheetL10n.translate("This function already has a parameter called \"{name}\".").replace("{name}", param_name)
	return ""


## The Delete button: removes this input from the function, one undo step.
func delete_param() -> void:
	if _param_index < 0:
		return
	_dialog.hide()
	param_confirmed.emit({"function": _function_name, "index": _param_index, "id": "", "type_name": "",
		"default": "", "description": "", "removed": true})


func _on_confirmed() -> void:
	if not problem().is_empty():
		_refresh()
		return
	_dialog.hide()
	param_confirmed.emit({
		"function": _function_name,
		"index": _param_index,
		"id": _name_edit.text.strip_edges(),
		"type_name": _type_text(),
		"default": _default_edit.text.strip_edges(),
		"description": _description_edit.text.strip_edges(),
		"signs": _signs(),
		"removed": false,
	})

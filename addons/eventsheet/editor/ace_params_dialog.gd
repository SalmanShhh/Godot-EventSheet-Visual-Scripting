# EventSheet - the parameters window. Builds a form from ACEDefinition.parameters and emits
# params_confirmed when Done is pressed. Laid out the way event-sheet users already know it:
#  - titled "Parameters for <object>: <action>", with the object, the action and its description on top,
#  - one row per parameter, name left and box right; every box takes an expression, every choice is a
#    described dropdown, and a node parameter carries a "click to choose" door into the node search,
#  - a lone position splits into X and Y rows, one expression box each,
#  - the focused parameter explained in the one help strip under the rows, with the GDScript line,
#  - a problem said under its own row, and the strongest one beside Done,
#  - the Expressions panel beside the form: double-click inserts into the focused box,
#  - Back (to the picker), Done and Cancel.
@tool
class_name ACEParamsDialog
extends RefCounted

## The registries on their own and the public API by path: naming `EventSheets` from this file compiled
## about 78 more scripts, the Doctor among them, into the first click on Add. Learn more is the one
## thing here that wants the API, and it pays for it when clicked.
const EXTENSION_REGISTRIES := preload("res://addons/eventsheet/api/extension_registries.gd")
const GUIDE_HEADINGS := preload("res://addons/eventsheet/editor/interaction/guide_headings.gd")
const PUBLIC_API_PATH: String = "res://addons/eventsheet/api/eventsheets.gd"

## Emitted when the user confirms the parameter form.
## values is a Dictionary of { param_id -> typed_value }.
signal params_confirmed(definition: ACEDefinition, values: Dictionary, context: Dictionary)
## Emitted when the user presses Back to return to the picker.
signal back_requested(definition: ACEDefinition, context: Dictionary)
## Emitted when the reader keeps the line they typed as a line of GDScript: no row writes it, so it
## stays the block a pasted line becomes, in the event this window was opened on.
signal gdscript_line_kept(line: String, context: Dictionary)

const VARIABLE_REFERENCE_HINT := EventSheetVariableOwners.VARIABLE_REFERENCE_HINT
const EXPRESSION_HINT := "expression"
const NO_VARIABLES_PLACEHOLDER := "No variables available"
const BACK_ACTION := "back"
const TriggerValues := preload("res://addons/eventsheet/editor/trigger_values.gd")
## The one shape every quick question takes, loaded the first time a value asks one.
const SMALL_PROMPT_PATH := "res://addons/eventsheet/editor/small_prompt.gd"
const SCENE_SLOTS_PATH := "res://addons/eventsheet/editor/autocomplete/scene_slots.gd"
const SCRIPT_READER_PATH := "res://addons/eventsheet/ace/script_reader.gd"

## The row that puts a layout over the running game, and the field of it that decides which layout
## goes there. The one lesson that row's author has to know is about the PAUSE that usually comes
## with it, and it is said on the strip while that field is open rather than written into the scene
## for them - see _layout_on_top_note below.
const LAYOUT_ON_TOP_ACE_ID := "AddLayoutOnTop"
const LAYOUT_ON_TOP_PARAM := "path"

## The two group-arrival triggers, for the Any group choice their Group field offers and the two
## facts their help strip states. Preloaded BY PATH so this dialog does not wait on the editor class
## cache having been regenerated for a newly added module.
const GROUP_ARRIVAL_ACES := preload("res://addons/eventforge/registration/modules/group_arrival_aces.gd")

## Session memory of the last-applied values per ace id, so re-adding the same ACE
## prefills what you used last time instead of the bare descriptor default (Tier-1
## tedium cut: the values you type repeatedly stop being re-typed). Static = shared
## across dialog instances; cleared only on editor restart.
static var _remembered_values: Dictionary = {}

var _dialog: ConfirmationDialog = null
var _form: VBoxContainer = null
## The ONE help strip at the foot. It describes whatever parameter is focused, validates it as
## it is typed, and shows the line of code the row becomes. It replaced the per-field description
## labels and their tooltips: four parameters read as four rows now, not four paragraphs.
var _help_strip: EventSheetPopupUI.HelpStrip = null
## The head of the window: the one sentence for what the row does.
var _header_about: Label = null
## The door to the engine's own class reference, for an action that is a native node's.
var _header_docs: Button = null
## Why a value would be refused (Done's tooltip says it), and the one line shown under the code:
## that values are not being compile-checked for this sheet.
var _ok_reason: Label = null
var _scroll: ScrollContainer = null
## The guide section that teaches the row being written, and the words its menu entry says.
var _learn_more: Callable = Callable()
var _learn_more_words: String = ""
## Where the strip's fixes wait while no parameter is focused.
var _fixes_home: Node = null
var _fields: Dictionary = {}
## Each parameter's row parts: {"panels": [PanelContainer], "labels": [Label], "note": StateNote}.
## A position split into X and Y is one parameter with two panels and one note under the last.
var _rows: Dictionary = {}
## The shipped descriptor dictionary per parameter id - what the strip describes and validates
## against. Kept beside _fields because a built widget knows its value, never its parameter.
var _param_dicts: Dictionary = {}
## What every parameter of the form opened on, filled before the first field is built. A parameter
## whose FIELD depends on a sibling's answer reads it here (see _opening_value).
var _form_values: Dictionary = {}
## The muted lines beside the choice fields, as the callables that re-read them. A value written by
## a fix (or by anything that is not a click on the list) reaches them through here: OptionButton's
## select() deliberately does not emit item_selected, so a caption wired only to that signal goes
## stale the moment the dialog writes into its own field.
var _choice_captions: Array[Callable] = []
## Which parameter the strip is currently speaking about ("" before anything is focused).
var _focused_key: String = ""
## The variable catalog the row can see, read ONCE per open. own_entries is the cheap half of the
## catalog on purpose - the whole catalog walks every row and every autoload, which is not something
## to do per keystroke.
var _variable_entries: Array[Dictionary] = []
## Who owns the variables in scope - the object this row belongs to, as the title leads with.
var _row_owner: String = ""
var _definition: ACEDefinition = null

## The four group-filtered touch triggers, read through the one file every reader of them shares.
## By path, so the dialog never waits on the editor's class cache.
const CollisionFilters := preload("res://addons/eventforge/registration/collision_filters.gd")
var _context: Dictionary = {}
var _registry: EventSheetACERegistry = null
var _variable_names_provider: Callable = Callable()
var _variable_names: PackedStringArray = PackedStringArray()
var _apply_blocked: bool = false
## Per blocked box that holds a name of its own: the class it has no variable of ("" when any would do). A box
## showing its placeholder says this itself and is not listed.
var _missing_classes: PackedStringArray = PackedStringArray()
var _back_button: Button = null

# Sheet-context source for live expression validation (set by the dock; returns the active sheet).
var _lint_context_provider: Callable = Callable()
## The locals and parameters the sheet's lines can use, read once per window (see _scope_names_for).
var _scope_names_sheet: EventSheetResource = null
var _scope_names: PackedStringArray = PackedStringArray()

# The node search behind "click to choose" and the Expressions panel beside the form are
# self-contained subsystems in their own files (each owns its widgets + state) to keep this file
# maintainable. They reach back here through a _host reference for the shared bits that stay on
# this dialog: _fields, _validate_expression_field, _first_metadata_row, _best_node_reference,
# the ACE registry and the host-class reflection. This dialog keeps a thin delegate for every
# entry point so callers/tests and the by-class-name static calls are unchanged.
# Instantiated at declaration (not in init_dialog) so the pure delegates (e.g. _expression_template)
# work for tests that exercise this dialog's logic without calling init_dialog / a display server.
# init_dialog wires each one's _host back-reference via init(self).
var _node_picker: ACEParamsNodePicker = ACEParamsNodePicker.new()
var _expression_picker: ACEParamsExpressionPicker = ACEParamsExpressionPicker.new()


## Lets go of the back-references its two sub-helpers hold to this dialog. Each helper keeps a strong
## reference to the dialog that owns it, and the dialog keeps the helper, so the pair stays alive
## after the workspace that built it is freed. Called by the dock as it is freed.
func release() -> void:
	_node_picker._host = null
	_expression_picker._host = null


## Initialise and attach the dialog to parent_node. Must be called before open().
## registry powers the Insert Expression picker; variable_names_provider returns the
## current sheet variable names (Callable -> PackedStringArray/Array).
func init_dialog(parent_node: Node, registry: EventSheetACERegistry = null, variable_names_provider: Callable = Callable()) -> void:
	_registry = registry
	_variable_names_provider = variable_names_provider
	if _dialog != null:
		return
	_node_picker.init(self)
	_expression_picker.init(self)
	_dialog = ConfirmationDialog.new()
	_dialog.title = EventSheetL10n.translate("Parameters")
	_dialog.ok_button_text = EventSheetL10n.translate("Done")
	_dialog.cancel_button_text = EventSheetL10n.translate("Cancel")
	_dialog.visible = false
	_dialog.confirmed.connect(_on_confirmed)
	_dialog.close_requested.connect(_close)
	_dialog.visibility_changed.connect(func() -> void:
		if not _dialog.visible:
			_stop_audio_preview()
	)
	_dialog.canceled.connect(_close)
	# Back is added so it lands leftmost: Back, then Done and Cancel at the right.
	_back_button = _dialog.add_button(EventSheetL10n.translate("Back"), false, BACK_ACTION)
	_dialog.custom_action.connect(_on_custom_action)
	# The "Add hpp…" fix opens the Add variable dialog over this one. Coming back, the variable
	# may exist, so the catalog is re-read and every field re-checked the moment focus returns.
	_dialog.focus_entered.connect(_refresh_variable_context)
	parent_node.add_child(_dialog)

	# The form side, top to bottom: what the row does, the fields, the line of code they write.
	var form_side: VBoxContainer = VBoxContainer.new()
	form_side.add_theme_constant_override("separation", int(EventSheetPalette.scaled_f(4.0)))
	form_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_side.add_child(_build_header())
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(FORM_WIDTH), 0.0)
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Fields fit the dialog width instead of growing a horizontal scrollbar (long
	# enum defaults like DisplayServer.WINDOW_MODE_FULLSCREEN used to overflow).
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	form_side.add_child(_scroll)
	_form = VBoxContainer.new()
	_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_form.add_theme_constant_override("separation", 0)
	_form.minimum_size_changed.connect(_fit_form)
	_scroll.add_child(_form)
	# The strip holds what is said about the row and draws only the line of code: a problem is said
	# under its own field, and a field's help is its tooltip.
	_help_strip = EventSheetPopupUI.help_strip()
	_help_strip.quiet = true
	# The code line is a box the reader can type in: a typed line fills the boxes, and a box rewrites the line.
	_help_strip.code_line = load("res://addons/eventsheet/editor/help_strip_code_line.gd").new()
	_help_strip.code_line.attach(_help_strip)
	_help_strip.code_line.typed.connect(_on_code_typed)
	(_help_strip.in_code_row.get_child(0) as Label).text = EventSheetL10n.translate("Code:")
	(_help_strip.in_code_row.get_child(0) as Label).remove_theme_color_override("font_color")
	form_side.add_child(_help_strip)
	# The one thing said about the whole window: that values are not being compile-checked.
	_ok_reason = _muted_label()
	_ok_reason.visible = false
	form_side.add_child(_ok_reason)

	# The form, and the Expressions panel beside it.
	var content: HBoxContainer = HBoxContainer.new()
	content.add_theme_constant_override("separation", int(EventSheetPalette.scaled_f(16.0)))
	content.add_child(form_side)
	content.add_child(_expression_picker._ensure_expression_window())
	_dialog.add_child(content)


## The head of the window: one sentence for what the row does, and the door to its documentation.
func _build_header() -> Control:
	var header: HBoxContainer = HBoxContainer.new()
	_header_about = Label.new()
	_header_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_header_about.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(FORM_WIDTH - 60.0), 0.0)
	_header_about.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_header_about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_about.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_child(_header_about)
	_header_docs = Button.new()
	_header_docs.flat = true
	_header_docs.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var help_icon: Texture2D = editor_icon_named("Help")
	if help_icon != null:
		_header_docs.icon = help_icon
	else:
		_header_docs.text = "?"
	_header_docs.pressed.connect(_open_documentation_door)
	header.add_child(_header_docs)
	return header


## The most letters the sentence at the top keeps before it is cut at its first colon or aside: two
## lines of the window.
const SENTENCE_LIMIT: int = 110


## The one plain line at the top of the window: the description's first sentence, without its code
## marks and slot braces. A long one stops at its first colon, semicolon or aside, and loses its
## brackets; the whole description stays in the tooltip.
static func summary_sentence(text: String) -> String:
	var said: String = plain_words(text)
	for stop: RegExMatch in RegEx.create_from_string("[.!?](?=\\s)").search_all(said):
		var before: String = said.substr(0, stop.get_start()).to_lower()
		if before.ends_with("e.g") or before.ends_with("i.e") or before.ends_with("vs") or before.ends_with("etc"):
			continue
		said = said.substr(0, stop.get_end())
		break
	var aside: int = said.find(" - ")
	if aside > 0:
		said = said.substr(0, aside)
	if said.length() > SENTENCE_LIMIT:
		said = RegEx.create_from_string("\\s*\\([^()]*(\\([^()]*\\))?[^()]*\\)").sub(said, "", true)
	if said.length() > SENTENCE_LIMIT:
		for mark: String in [": ", "; "]:
			var at: int = said.find(mark)
			if at > 20:
				said = said.substr(0, at)
	said = said.strip_edges()
	if not said.is_empty() and not (said.ends_with(".") or said.ends_with("!") or said.ends_with("?") or said.ends_with("\u3002")):
		said += "."
	return said


## A description without its backquotes and with each {slot} said as its bare name.
static func plain_words(text: String) -> String:
	var said: String = text.strip_edges().replace("`", "")
	return RegEx.create_from_string("\\{([A-Za-z_]\\w*)\\}").sub(said, "$1", true)


## What the documentation button opens: the class reference of a native node's row, the guide
## section that teaches the row, or a two-line menu where there are both.
func _open_documentation_door() -> void:
	var docs_class: String = str(_header_docs.get_meta("docs_class", ""))
	var has_class: bool = not docs_class.is_empty() and ClassDB.class_exists(docs_class)
	if not has_class:
		if _learn_more.is_valid():
			_learn_more.call()
		return
	if not _learn_more.is_valid():
		open_class_docs(docs_class)
		return
	var menu: PopupMenu = PopupMenu.new()
	menu.add_item(EventSheetL10n.translate("View %s in Godot Docs") % docs_class, 0)
	menu.add_item(_learn_more_words, 1)
	menu.id_pressed.connect(func(id: int) -> void:
		if id == 0:
			open_class_docs(docs_class)
		else:
			_learn_more.call())
	menu.popup_hide.connect(menu.queue_free, CONNECT_DEFERRED)
	_dialog.add_child(menu)
	EventSheetWindowPlacement.popup_below(menu, Rect2i(Vector2i(_header_docs.get_screen_position()), Vector2i(_header_docs.size)))


## The words the window says the action in: the sentence a script of yours wrote (its slots as gaps) when
## it wrote one and no name, otherwise the row's own name, translated.
static func action_words(definition: ACEDefinition) -> String:
	var written_words: String = load(SCRIPT_READER_PATH).row_words(definition)
	return written_words if written_words != definition.display_name else EventSheetL10n.translate(definition.display_name)


## "Player: Move toward" - the object, then the action. An action no object owns is its name alone.
## Static and pure, so a test pins it without a window.
static func window_title(definition: ACEDefinition, object_name: String = "") -> String:
	if definition == null:
		return ""
	var action: String = action_words(definition)
	if object_name.strip_edges().is_empty():
		return action
	return "%s: %s" % [object_name.strip_edges(), action]


## The object this window's action belongs to: the sheet's own object, or the node class a native
## action acts on when there is no sheet to ask.
func _object_name() -> String:
	# A row picked from a node of the scene belongs to that node.
	var picked: String = str(_context.get("scene_object", ""))
	if not picked.is_empty() and picked != "." and _definition != null \
			and (_definition.metadata.has(ACEPickerDialog.SCENE_TARGET_META) or _definition.metadata.has(ACEPickerDialog.SIGNAL_SOURCE_META)):
		return picked.get_file()
	# A row of one of your classes belongs to that class, whatever object the open sheet is.
	var reflected_class: String = str(_definition.metadata.get("reflect_class", "")).strip_edges() if _definition != null else ""
	if not reflected_class.is_empty():
		return reflected_class
	if not _row_owner.strip_edges().is_empty():
		return _row_owner.strip_edges()
	return str(_definition.metadata.get("node_type", "")).strip_edges() if _definition != null else ""


## Fills the head for the action being opened: the window title, the one sentence (the whole
## description as its tooltip) and the documentation button.
func _fill_header() -> void:
	_dialog.title = window_title(_definition, _object_name())
	if _header_about == null:
		return
	var described: String = EventSheetL10n.translate(_definition.description.strip_edges())
	var doing: String = _build_hint_text().strip_edges()
	# A batch edit, or a row that cannot be applied yet, is a warning about what OK will do: it is
	# said where it is read. Otherwise the sentence is what the row does.
	var warns: bool = (_apply_blocked and not doing.is_empty()) or str(_context.get("mode", "")) == "batch_edit_params"
	_header_about.text = doing if warns else summary_sentence(described)
	_header_about.max_lines_visible = -1 if warns else 2
	_header_about.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if warns else TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	_header_about.tooltip_text = EventSheetPopupUI.wrapped_tooltip(plain_words(described)) \
		if warns or described != _header_about.text else ""
	_header_about.visible = not _header_about.text.is_empty()
	var docs_class: String = str(_definition.metadata.get("node_type", "")).strip_edges()
	_header_docs.visible = (not docs_class.is_empty() and ClassDB.class_exists(docs_class)) or _learn_more.is_valid()
	_header_docs.set_meta("docs_class", docs_class)
	_header_docs.tooltip_text = EventSheetL10n.translate("Open the built-in class reference for %s.") % docs_class \
		if not docs_class.is_empty() else _learn_more_words


## A one-line muted caption - the reason beside Done, a unit beside a box. No autowrap: both sit in a
## row that measures them, and a wrapped caption there collapses to a column of single letters on the
## first zero-width layout pass.
func _muted_label() -> Label:
	var label: Label = Label.new()
	label.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
	label.add_theme_font_size_override("font_size", EventSheetPalette.scaled(11))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func set_registry(registry: EventSheetACERegistry) -> void:
	_registry = registry


## Open the parameter form for the given ACEDefinition.
func open(definition: ACEDefinition, context: Dictionary) -> void:
	open_with_values(definition, context, {})


func open_with_values(definition: ACEDefinition, context: Dictionary, initial_values: Dictionary) -> void:
	if _dialog == null:
		push_error("ACEParamsDialog.open() called before init_dialog().")
		return
	_definition = definition
	_context = context.duplicate(true)
	_scope_names_sheet = null
	_variable_names = _resolve_variable_names()
	_read_variable_context()
	# Read before the form is built: the fields check themselves as they are made, and a probe that
	# cannot run must not paint every one of them red.
	_lint_paused_reason = _lint_unhealthy_reason()
	# A fresh add (not a re-edit) prefills from the values last used for this ACE.
	var form_values: Dictionary = initial_values
	if initial_values.is_empty() and not _is_reedit_flow() and _remembered_values.has(definition.id):
		form_values = (_remembered_values[definition.id] as Dictionary).duplicate(true)
	_opening_values = form_values
	_build_form(definition, form_values)
	load(TYPED_SLOT).forget_stale(self, definition, form_values, initial_values)
	_attach_recent_value_combos()
	_fill_header()
	# A line typed in the last window and what it said do not carry over into this one.
	_help_strip.code_line.hold = false
	_help_strip.code_line.say("")
	_dialog.get_ok_button().disabled = _apply_blocked
	_refresh_live_reading()
	# Back returns to the picker - from the add flow OR a row edit (which opens in a replace_* mode),
	# so editing any ACE (action/expression too, not just conditions) can go back and swap.
	_set_back_visible(_can_return_to_picker())
	_fit_form()
	EventSheetPopupUI.popup_fitted(_dialog)
	# The wrapped lines have their real height a moment after the window is up.
	if _dialog.is_inside_tree():
		_dialog.get_tree().create_timer(EventSheetPopupUI.WindowBackdrop.SETTLE_SECONDS).timeout.connect(_fit_form)
	_dialog.call_deferred("grab_focus")
	call_deferred("_focus_first_field")
	# The Expressions panel is filled after the window is up: it reads the sheet, the host class and
	# every expression verb, which the first frame of the window has no need to wait for.
	_expression_picker.call_deferred("refresh_for_open")


## The height the fields may take before they scroll, at 1x: the window stays inside 720.
const FORM_MAX_HEIGHT := 520.0
## The width of the form side, at 1x.
const FORM_WIDTH := 480.0
## The title bar, the row of buttons and the margins around the window's content, at 1x.
const WINDOW_CHROME := 110.0


## Keeps the form as tall as what it holds, so the window is no taller than its content.
func _fit_form() -> void:
	if _scroll == null or _form == null:
		return
	var most: float = EventSheetPalette.scaled_f(FORM_MAX_HEIGHT)
	if _dialog != null and _dialog.is_inside_tree() and DisplayServer.get_name() != "headless":
		# What the window holds besides the fields stays put, so the fields get what is left of the
		# editor window and scroll inside it: the window itself never does.
		var room: Rect2i = EventSheetWindowPlacement.room_for(_dialog)["bounds"]
		var others: float = EventSheetPalette.scaled_f(WINDOW_CHROME)
		for part: Node in _scroll.get_parent().get_children():
			if part != _scroll and part is Control and (part as Control).visible:
				others += (part as Control).get_combined_minimum_size().y + EventSheetPalette.scaled_f(4.0)
		if room.size.y > 0:
			most = clampf(float(room.size.y) - others, EventSheetPalette.scaled_f(96.0), most)
	_scroll.custom_minimum_size.y = minf(_form.get_combined_minimum_size().y, most)


## Rebuilds the parameter rows. Separated from open() so it can be exercised without
## popping the window (which requires a display server).
var _single_param_form: bool = false


var _batch_apply_checks: Dictionary = {}


## Recent values, attached in ONE post-pass over the finished form rather than inside each of
## the per-hint builders (plain string, expression, audio_path, scene_path... a per-builder
## sprinkle misses whichever field type is added next). Any text-bearing field (LineEdit or
## CodeEdit) sitting in a row container gains a ▾ listing the last values COMMITTED to that
## exact parameter across the project; picking REPLACES the field (a recent value is a complete
## answer). The button only appears once history exists - a dead dropdown on every fresh field
## would be noise - and never doubles up on rows that already carry a suggestions combo (the
## popup rebuilds on open there, with recents already leading its pool).
func _attach_recent_value_combos() -> void:
	if _definition == null:
		return
	var provider_id: String = _definition.provider_id
	var ace_id: String = _definition.id
	for key: Variant in _fields.keys():
		var field: Variant = _fields[key]
		if not (field is LineEdit or field is TextEdit):
			continue
		var row: Node = (field as Control).get_parent()
		if not (row is HBoxContainer):
			continue
		var has_combo: bool = false
		for sibling in row.get_children():
			if sibling is MenuButton:
				has_combo = true
		if has_combo:
			continue
		var param_key: String = str(key)
		if EventSheetRecentParamValues.recent_for(provider_id, ace_id, param_key).is_empty():
			continue
		var recents_button: MenuButton = MenuButton.new()
		recents_button.text = "▾"
		recents_button.tooltip_text = "Recent values for this parameter (you can still type any value)"
		var recents_popup: PopupMenu = recents_button.get_popup()
		var shown: Dictionary = {"pool": PackedStringArray()}
		recents_popup.about_to_popup.connect(func() -> void:
			shown["pool"] = EventSheetRecentParamValues.recent_for(provider_id, ace_id, param_key)
			EventSheetPopupUI.fill_suggestion_popup(recents_popup, shown["pool"], ""))
		recents_popup.id_pressed.connect(func(picked_id: int) -> void:
			var pool: PackedStringArray = shown["pool"]
			if picked_id < 0 or picked_id >= pool.size():
				return
			if field is LineEdit:
				(field as LineEdit).text = pool[picked_id]
				(field as LineEdit).caret_column = pool[picked_id].length()
			else:
				(field as TextEdit).text = pool[picked_id]
			_validate_expression_field(field)
			(field as Control).grab_focus())
		row.add_child(recents_button)


func _build_form(definition: ACEDefinition, initial_values: Dictionary) -> void:
	_fields.clear()
	_form_values = initial_values.duplicate()
	for parameter_entry: Variant in definition.parameters:
		if parameter_entry is Dictionary:
			var declared: Dictionary = parameter_entry
			var declared_key: String = str(declared.get("id", ""))
			if not _form_values.has(declared_key):
				_form_values[declared_key] = declared.get("default_value", "")
	_param_dicts.clear()
	_field_notes.clear()
	_choice_captions.clear()
	_rows.clear()
	_focused_key = ""
	_learn_more = Callable()
	_learn_more_words = ""
	_batch_apply_checks.clear()
	_apply_blocked = false
	_missing_classes.clear()
	_single_param_form = definition.parameters.size() == 1
	_place_fixes(null)
	for child in _form.get_children():
		_form.remove_child(child)
		child.queue_free()
	for parameter: Variant in definition.parameters:
		if not (parameter is Dictionary):
			continue
		if TriggerValues.is_handed_over(definition, parameter as Dictionary):
			_add_handed_over_row(parameter as Dictionary, initial_values)
		else:
			_add_param_row(parameter as Dictionary, initial_values)
	_couple_pattern_values()
	_align_names()
	_say_field_tooltips()

	_describe_dialog_itself()


## A value the trigger hands over: one line saying so, and no box. What the row held is kept as it was.
func _add_handed_over_row(param_dict: Dictionary, initial_values: Dictionary) -> void:
	var key: String = str(param_dict.get("id", ""))
	var saved: String = str(initial_values.get(key, ""))
	var held: LineEdit = LineEdit.new()
	held.text = saved
	held.visible = false
	_fields[key] = held
	_form.add_child(held)
	var said: Label = _muted_label()
	said.name = "HandedOver"
	said.text = TriggerValues.said_of(param_dict, saved)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(FORM_WIDTH - 40.0), 0.0)
	_form.add_child(said)


## A row whose template fills a pattern from a dictionary - `{pattern}.format({values})` - keeps the
## dictionary in step with the pattern: typing "{player} scored {score}!" writes
## `{"player": player, "score": ...}` into the values field, so the keys are never typed twice. Read
## off the template rather than a list of rows, so every row that writes `.format()` this way gets it.
func _couple_pattern_values() -> void:
	var shape: RegExMatch = RegEx.create_from_string("\\{(\\w+)\\}\\.format\\(\\{(\\w+)\\}\\)").search(_definition_template())
	if shape == null:
		return
	var pattern_edit: CodeEdit = _fields.get(shape.get_string(1)) as CodeEdit
	var values_edit: CodeEdit = _fields.get(shape.get_string(2)) as CodeEdit
	if pattern_edit == null or values_edit == null:
		return
	pattern_edit.text_changed.connect(func() -> void:
		var filled: String = values_for_pattern(pattern_edit.text, values_edit.text)
		if filled.is_empty():
			return
		values_edit.text = filled
		_validate_expression_field(values_edit))


## The {names} a pattern's slots ask for, in the order they first appear, or nothing when the pattern
## is not one quoted text (a variable holding the pattern says nothing about its slots here).
static func pattern_slot_names(pattern: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	var text: String = pattern.strip_edges()
	if text.length() < 2 or not ((text.begins_with("\"") and text.ends_with("\""))
			or (text.begins_with("'") and text.ends_with("'"))):
		return names
	for hit: RegExMatch in RegEx.create_from_string("\\{([A-Za-z_][A-Za-z0-9_]*)\\}").search_all(text):
		if not names.has(hit.get_string(1)):
			names.append(hit.get_string(1))
	return names


## The values dictionary a pattern asks for, keeping what the field already says for every name it
## still uses and naming the variable of the same name for a new slot: `{"player": player}`. Answers
## "" - leave the field alone - when the pattern names no slot, when the field already says exactly
## this, or when the field holds something other than a plain `{"name": value, ...}` written by hand
## (a variable, a call), which is the reader's own answer and not this helper's to overwrite.
static func values_for_pattern(pattern: String, values: String) -> String:
	var names: PackedStringArray = pattern_slot_names(pattern)
	if names.is_empty():
		return ""
	var known: Dictionary = _plain_dictionary_entries(values)
	if known.has("__not_plain__"):
		return ""
	var entries: PackedStringArray = PackedStringArray()
	for name: String in names:
		entries.append("\"%s\": %s" % [name, str(known.get(name, name))])
	var filled: String = "{%s}" % ", ".join(entries)
	return "" if filled == values.strip_edges() else filled


## {key: value text} for a dictionary written as `{"key": value, ...}`, {} for an empty field, and
## {"__not_plain__": true} for anything else. Commas inside brackets, calls and quotes stay with
## their value.
static func _plain_dictionary_entries(values: String) -> Dictionary:
	var text: String = values.strip_edges()
	if text.is_empty() or text == "{}":
		return {}
	if not (text.begins_with("{") and text.ends_with("}")):
		return {"__not_plain__": true}
	var parts: PackedStringArray = PackedStringArray()
	var body: String = text.substr(1, text.length() - 2)
	var depth: int = 0
	var quote: String = ""
	var start: int = 0
	var index: int = 0
	while index < body.length():
		var character: String = body[index]
		if not quote.is_empty():
			if character == "\\":
				index += 2
				continue
			if character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
		elif character in ["(", "[", "{"]:
			depth += 1
		elif character in [")", "]", "}"]:
			depth -= 1
		elif character == "," and depth == 0:
			parts.append(body.substr(start, index - start))
			start = index + 1
		index += 1
	parts.append(body.substr(start))
	var entries: Dictionary = {}
	var entry_shape: RegEx = RegEx.create_from_string("^\\s*\"([A-Za-z_][A-Za-z0-9_]*)\"\\s*:\\s*(.+?)\\s*$")
	for part: String in parts:
		if part.strip_edges().is_empty():
			continue
		var hit: RegExMatch = entry_shape.search(part)
		if hit == null:
			return {"__not_plain__": true}
		entries[hit.get_string(1)] = hit.get_string(2)
	return entries


## The declared parameter behind a field key, or {} when nothing is known about it. One reader, so
## every question about a parameter is asked of the same store in the same way.
func _param_dict(key: String) -> Dictionary:
	return _param_dicts.get(key, {})


## What the form OPENED on, per parameter. A field is usually built from its own value alone, but a
## few are answered by a SIBLING: a dial's value cannot know whether it is a slider or a colour
## without knowing which dial and which node the row names. Read from here rather than from the
## widgets, because the widget for a later parameter does not exist yet while an earlier one builds.
func _opening_value(key: String, fallback: String = "") -> String:
	return str(_form_values.get(key, fallback)).strip_edges()


func _add_param_row(param_dict: Dictionary, initial_values: Dictionary) -> void:
	var key: String = str(param_dict.get("id", ""))
	var hint: String = str(param_dict.get("hint", ""))
	_param_dicts[key] = param_dict
	if hint == "group_reference" and EventSheetGroupFacts.reads_sheet_groups(_definition_template(), key):
		_param_dicts[key] = param_dict.merged({"reads_sheet_groups": true})
	# Extension seam (EventSheets.register_param_editor): a factory registered for this param's
	# hint (or type_name) supplies the field. Contract: it returns a LineEdit (subclass freely -
	# buttons, popups, validation) so the dialog's value read (.text) needs no special case.
	var field: Control = null
	var editor_factory: Callable = EXTENSION_REGISTRIES.param_editor_for(hint if not hint.is_empty() else str(param_dict.get("type_name", "")))
	if editor_factory.is_valid():
		var custom_field: Variant = editor_factory.call(param_dict, str(initial_values.get(key, param_dict.get("default", ""))))
		if custom_field is LineEdit:
			field = custom_field
			_fields[key] = custom_field
		else:
			push_warning("[EventSheets] param editor for '%s' must return a LineEdit - falling back." % key)
	if field == null:
		field = _create_field(param_dict, initial_values, key, hint)
	var label_text: String = _param_label(key)
	if field.has_meta("vector_axis_edits"):
		_add_axis_rows(key, label_text, field)
		return
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row: HBoxContainer = _param_row(key, label_text, field)
	var label: Label = row.get_child(0) as Label
	# A unit the parameter's kind always means sits muted at the right of its box.
	var unit: String = str(UNIT_BY_HINT.get(hint, ""))
	if not unit.is_empty():
		var unit_label: Label = _muted_label()
		unit_label.text = EventSheetL10n.translate(unit)
		row.add_child(unit_label)
	var any_file: bool = _takes_any_file()
	if _fields.get(key) is CodeEdit and (any_file or names_a_scene_file(key, str((_fields[key] as CodeEdit).text))):
		row.add_child(_scene_file_chooser(key, any_file))
	if _is_object_param(param_dict):
		row.add_child(_object_chooser(key))
		# An empty target is the sheet's own node, and the box says so.
		if key == "target" and _fields.get(key) is Control:
			(_fields[key] as Control).set("placeholder_text", EventSheetL10n.translate("This node (%s)") % _object_name()
				if not _object_name().is_empty() else EventSheetL10n.translate("This node"))
	if key == INSTANCE_SET_PARAM and _definition != null and INSTANCE_SET_ACES.has(_definition.id):
		row.add_child(_instance_set_chooser(key))
	# Batch edit: each param gets its own "apply to all" checkbox, so one field can retune
	# across the selection while the others keep each instance's own value.
	if str(_context.get("mode", "")) == "batch_edit_params":
		var apply_check: CheckBox = CheckBox.new()
		apply_check.text = "all"
		apply_check.button_pressed = true
		apply_check.tooltip_text = "Checked: this value overwrites every matching instance.\nUnchecked: each instance keeps its own value for this parameter."
		row.add_child(apply_check)
		_batch_apply_checks[key] = apply_check
		apply_check.toggled.connect(func(_on: bool) -> void: _refresh_live_reading())
	# Drag the param's NAME to scrub its number (the Inspector gesture). Only arms while the field
	# holds a plain number, so an expression can never be flattened into a literal by a stray drag.
	EventSheetNumberScrub.attach(label, field)
	# Dropdowns clip long entries instead of forcing the dialog wider. The field may BE the dropdown
	# or be the dropdown wrapped with its muted code note, so the value-bearing widget is asked
	# for rather than assumed - a wrapped dropdown must clip exactly like a bare one.
	var dropdown: OptionButton = _fields.get(key) as OptionButton
	if dropdown != null:
		dropdown.clip_text = true
		dropdown.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(220.0), 0.0)
		_describe_dropdown(key, param_dict, dropdown)
	if hint == "input_action" or (hint == "group_reference" and not EventSheetGroupFacts.reads_sheet_groups(_definition_template(), key)):
		_attach_typed_choice_note(key, row, hint)
	if hint == "file_path":
		_attach_place_lead(key, row)
	_watch_field(key, label)


## Whether a batch edit leaves this parameter alone: its "all" tick is off, so nothing in its box is judged.
func _unwritten(key: String) -> bool:
	var tick: CheckBox = _batch_apply_checks.get(key)
	return tick != null and is_instance_valid(tick) and not tick.button_pressed


## The pick rows that choose among instances, and the parameter that names the set they choose from.
const INSTANCE_SET_ACES: PackedStringArray = [
	"PickNearest", "PickRandomInstance", "PickWhere", "PickFirstWhere", "PickLastWhere", "PickTop", "PickBottom",
]
const INSTANCE_SET_PARAM: String = "list"

## The rows whose file may be of any kind, so the folder button lists every file and not only scenes.
const ANY_FILE_ACES: PackedStringArray = ["LoadLayoutInBackground", "LayoutFinishedLoading", "LoadingProgress"]


## What the "From" box of a pick row can be filled with, in the order Godot recommends: the project's
## GROUPS first (a group is the unordered set of nodes, and drops a destroyed one by itself), then the
## sheet's own list variables, then the lists of nodes below the sheet's node. [[label, expression], ...]
func instance_set_choices() -> Array:
	var choices: Array = []
	var scene_root: Node = animation_scene_root_override
	if scene_root == null and Engine.is_editor_hint():
		scene_root = EditorInterface.get_edited_scene_root()
	for group_value: Variant in group_choices(scene_root):
		var quoted: String = str(group_value)
		if quoted.is_empty():
			continue
		choices.append([EventSheetL10n.translate("group %s") % quoted, "get_tree().get_nodes_in_group(%s)" % quoted])
	for variable_name: Variant in _variable_names:
		if _variable_matches_type(str(variable_name), "Array"):
			choices.append([EventSheetL10n.translate("list %s") % str(variable_name), str(variable_name)])
	for other: Dictionary in EventSheetScriptMembers.other_arrays(_lint_sheet()):
		choices.append([EventSheetL10n.translate("list %s") % str(other.get("expression", "")), str(other.get("expression", ""))])
	return choices


## The dropdown beside a pick row's From box. Choosing writes the expression into the box; the box
## stays free text, so anything else still works.
func _instance_set_chooser(key: String) -> OptionButton:
	var chooser: OptionButton = OptionButton.new()
	chooser.name = "InstanceSetChooser"
	chooser.fit_to_longest_item = false
	chooser.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(150.0), 0.0)
	chooser.add_item(EventSheetL10n.translate("Choose a group or list"))
	var choices: Array = instance_set_choices()
	for choice: Variant in choices:
		chooser.add_item(str((choice as Array)[0]))
	chooser.item_selected.connect(func(index: int) -> void:
		if index <= 0 or index > choices.size():
			return
		var box: Control = _fields.get(key) as Control
		if box != null:
			box.set("text", str((choices[index - 1] as Array)[1]))
			if box.has_signal("text_changed"):
				box.emit_signal("text_changed", str((choices[index - 1] as Array)[1]) if box is LineEdit else null)
		chooser.select(0))
	return chooser


## The unit a parameter's KIND always means, shown muted beside its box. Only kinds whose unit is a
## fact of the kind itself: an angle is degrees whatever the row is about.
const UNIT_BY_HINT: Dictionary = {"angle": "°"}


## One parameter row: the name on the left, the box filling the rest, and under the box the one
## sentence that says what is wrong with the value (hidden while nothing is). Returns the line the
## name and the box sit on, so the caller can add what sits beside the box.
func _param_row(key: String, label_text: String, field: Control) -> HBoxContainer:
	var style: StyleBoxEmpty = StyleBoxEmpty.new()
	style.content_margin_bottom = EventSheetPalette.scaled_f(4.0)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	panel.add_child(column)
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", int(EventSheetPalette.scaled_f(8.0)))
	column.add_child(line)
	var label: Label = Label.new()
	label.text = "%s:" % label_text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(label)
	line.add_child(field)
	var row: Dictionary = _rows.get(key, {"panels": [], "labels": [], "note": null})
	if row["note"] != null:
		(row["holder"] as Control).reparent(column)
	else:
		# Everything said about the value sits under the box, not under the name.
		var holder: MarginContainer = MarginContainer.new()
		var under: VBoxContainer = VBoxContainer.new()
		holder.add_child(under)
		var note: EventSheetPopupUI.StateNote = EventSheetPopupUI.StateNote.new(EventSheetPalette.scaled_f(FORM_WIDTH - 140.0))
		note.plain = true
		under.add_child(note)
		column.add_child(holder)
		row["note"] = note
		row["holder"] = holder
		row["under"] = under
		# The few values that cannot be guessed keep one line under the box while it has focus.
		var hint: String = str(_param_dict(key).get("hint", ""))
		if hint in UNGUESSABLE_HINTS:
			var said: Label = _muted_label()
			said.text = EventSheetParamFieldFactory.hint_paragraph(hint, _row_owner)
			said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			said.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(FORM_WIDTH - 140.0), 0.0)
			said.visible = false
			under.add_child(said)
			row["said"] = said
	(row["panels"] as Array).append(panel)
	(row["labels"] as Array).append(label)
	_rows[key] = row
	_form.add_child(panel)
	return line


## The kinds of value nothing in the box suggests.
const UNGUESSABLE_HINTS: PackedStringArray = ["key_capture", "parameter_list", "minutes_seconds"]


## One column of names: every name, the code line's among them, is as wide as the widest, and what
## is said under a box starts where the box does.
func _align_names() -> void:
	var names: Array[Label] = []
	for row: Dictionary in _rows.values():
		for label: Label in row["labels"]:
			names.append(label)
	if _help_strip != null:
		names.append(_help_strip.in_code_row.get_child(0) as Label)
	var widest: float = EventSheetPalette.scaled_f(60.0)
	for label: Label in names:
		label.custom_minimum_size.x = 0.0
		widest = maxf(widest, label.get_minimum_size().x)
	for label: Label in names:
		label.custom_minimum_size.x = widest
	for row: Dictionary in _rows.values():
		(row["holder"] as MarginContainer).add_theme_constant_override("margin_left",
			int(widest + EventSheetPalette.scaled_f(8.0)))
	if _help_strip != null:
		_help_strip.in_code_row.add_theme_constant_override("separation", int(EventSheetPalette.scaled_f(8.0)))


## What a parameter's name and box say on hover: what it is for and what its kind of value takes,
## with whatever else this row's node, group or scene has to say about it.
func _field_tooltip(key: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	# An expression box takes anything, so the general line about it says nothing true of this field:
	# only what the parameter itself says is worth a hover there.
	var param: Dictionary = _param_dict(key)
	if str(param.get("hint", "")) in ["", EXPRESSION_HINT]:
		parts.append(str(param.get("description", "")).strip_edges())
	else:
		parts.append(EventSheetParamFieldFactory.strip_body(param, _row_owner))
	for note: String in [_touch_filter_note(key), _layout_on_top_note(key), _group_arrival_note(key)]:
		parts.append(note)
	var scene_note: Dictionary = _scene_verb_note(key, _param_dict(key))
	if str(scene_note.get("level", "")) == EventSheetPopupUI.HelpStrip.TONE_NORMAL:
		parts.append(str(scene_note.get("body", "")))
	var said: PackedStringArray = PackedStringArray()
	for part: String in parts:
		if not part.strip_edges().is_empty() and not said.has(part.strip_edges()):
			said.append(part.strip_edges())
	return "\n".join(said)


func _say_field_tooltips() -> void:
	for key: Variant in _rows.keys():
		var told: String = EventSheetPopupUI.wrapped_tooltip(_field_tooltip(str(key)))
		for label: Label in (_rows[key] as Dictionary)["labels"]:
			label.tooltip_text = told
		var field: Variant = _fields.get(key)
		# A dropdown's own tooltip is the line of the choice it shows.
		if field is LineEdit or field is TextEdit:
			(field as Control).tooltip_text = told


## Moves the one-click fixes under a parameter's box, or back into the strip they belong to (null),
## which is where they wait while no row is focused and while the form is rebuilt.
func _place_fixes(under: Control) -> void:
	if _help_strip == null:
		return
	if _fixes_home == null:
		_fixes_home = _help_strip.fixes_row.get_parent()
	var wanted: Node = under if under != null else _fixes_home
	if _help_strip.fixes_row.get_parent() != wanted:
		_help_strip.fixes_row.get_parent().remove_child(_help_strip.fixes_row)
		wanted.add_child(_help_strip.fixes_row)


## A lone position as one row per axis - "X", "Y" (and "Z") - each an expression box of its own, the
## way actions list them. The holder that composes them back into one Vector stays in the form,
## hidden, because it is what the value is read from.
func _add_axis_rows(key: String, label_text: String, holder: Control) -> void:
	var axes: PackedStringArray = PackedStringArray(["X", "Y", "Z"])
	var edits: Array = holder.get_meta("vector_axis_edits")
	for axis: int in edits.size():
		var edit: LineEdit = edits[axis]
		holder.remove_child(edit)
		var line: HBoxContainer = _param_row(key, axes[axis] if _single_param_form else "%s %s" % [label_text, axes[axis]], edit)
		EventSheetNumberScrub.attach(line.get_child(0) as Control, edit)
		edit.tooltip_text = EventSheetPopupUI.wrapped_tooltip(_field_tooltip(key))
		edit.focus_entered.connect(func() -> void:
			_describe_field(key)
			_expression_picker.aim(key, edit))
		edit.text_changed.connect(func(_text: String) -> void: _refresh_live_reading())
	holder.visible = false
	_form.add_child(holder)


## True for a parameter that names a node: a node picked out of the scene, a row's "On node" target, or
## one typed as a node class. Those rows carry the "click to choose" door into the node search.
static func _is_object_param(param_dict: Dictionary) -> bool:
	var type_name: String = str(param_dict.get("type_name", ""))
	return str(param_dict.get("hint", "")) == "scene_node" or str(param_dict.get("id", "")) == "target" \
		or (ClassDB.class_exists(type_name) and ClassDB.is_parent_class(type_name, "Node"))


## Whether the row being edited takes a file of any kind.
func _takes_any_file() -> bool:
	return _definition != null and ANY_FILE_ACES.has(_definition.id)


## True for an expression that is or loads a scene file, or the box of a row's scene.
static func names_a_scene_file(key: String, value: String) -> bool:
	var written: String = value.strip_edges()
	if _written_file(written).get_extension() in ["tscn", "scn"] \
			or written.contains("load(\"res://") and (written.contains(".tscn\"") or written.contains(".scn\"")):
		return true
	return key in ["scene", "scene_path"]


## The file a value is, written as a quoted path alone or loaded from one, or "".
static func _written_file(value: String) -> String:
	var written: String = value.strip_edges()
	for loader: String in ["preload(", "load("]:
		if written.begins_with(loader) and written.ends_with(")"):
			written = written.trim_prefix(loader).trim_suffix(")")
	if written.length() < 2 or not written.begins_with("\"res://") or written.find("\"", 1) != written.length() - 1:
		return ""
	return written.substr(1, written.length() - 2)


## The file a value names that the project does not have, or "". Only a scene is looked for, or a file of any kind.
static func missing_file(value: String, any_file: bool = false) -> String:
	var path: String = _written_file(value)
	if path.is_empty() or not any_file and not path.get_extension() in ["tscn", "scn"]:
		return ""
	return "" if ResourceLoader.exists(path) or FileAccess.file_exists(path) else path


## The folder button beside a scene written in an expression box, or beside a file of any kind.
func _scene_file_chooser(key: String, any_file: bool = false) -> Button:
	var browse: Button = Button.new()
	_dress_browse(browse)
	browse.pressed.connect(func() -> void:
		var box: Control = _fields.get(key)
		var kinds: Array = [] if any_file else ["*.tscn, *.scn ; %s" % EventSheetL10n.translate("Scenes")]
		EventSheetPopupUI.browse_file(_dialog, PackedStringArray(kinds),
			func(path: String) -> void:
				if is_instance_valid(box) and box == _fields.get(key):
					_write_picked_file(key, path)))
	return browse


## Puts a picked file in the box. A row whose own default is a quoted path takes a path, whatever the box
## says now: a loaded file there does not compile. Any other box keeps the way it writes its scene.
func _write_picked_file(key: String, path: String) -> void:
	var box: CodeEdit = _fields.get(key) as CodeEdit
	var takes_a_path: bool = str(_param_dict(key).get("default_value", "")).strip_edges().begins_with("\"res://")
	box.text = format_quoted_literal(path) if takes_a_path else scene_written_as(box.text, path)
	_validate_expression_field(box)


## `path` written the way `current` writes its scene.
static func scene_written_as(current: String, path: String) -> String:
	var written: String = current.strip_edges()
	var quoted: String = format_quoted_literal(path)
	if written.begins_with("\""):
		return quoted
	return ("preload(%s)" if written.begins_with("preload(") else "load(%s)") % quoted


## The door into the node search for an object row: a button with the node icon at the right of the
## box. The pick REPLACES what the box says, because choosing an object answers the whole parameter.
func _object_chooser(key: String) -> Button:
	var chooser: Button = Button.new()
	chooser.icon = editor_icon_named("Node")
	if chooser.icon == null:
		chooser.text = EventSheetL10n.translate("Choose…")
	chooser.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("Choose a node from the open scene. The pick replaces what is in the box."))
	chooser.pressed.connect(_open_node_picker.bind(key))
	return chooser

## Build a typed input widget for one parameter entry. The value-extraction node is
## registered in _fields[key]; the returned Control is what gets added to the row.
var _hint_factories: Dictionary = {}


func _ensure_hint_factories() -> void:
	if _hint_factories.is_empty():
		_hint_factories = {
			"key_capture": _create_key_capture_field,
			"input_action": _create_input_action_field,
			"group_reference": _create_group_reference_field,
			"mode_reference": _create_mode_reference_field,
			"state_reference": _create_state_reference_field,
			"scene_node": _create_scene_node_field,
			# The field of a juice card: the keys the card named by the row's other box really holds.
			"juice_card_field": _create_juice_card_field,
			# The label of a juice card: the labels the player the row acts on holds.
			"juice_card_label": _create_juice_card_label_field,
			# The value of a juice card's field: the box that kind of value needs.
			"juice_card_value": _create_juice_card_value_field,
			"bbcode_text": _create_bbcode_field,
			"audio_path": _create_audio_path_field,
			"scene_path": _create_scene_path_field,
			"resource_path": _create_resource_path_field,
			# A PICTURE rather than a resource in general: the same field a shader's texture dial
			# is picked in, filtered to the formats Godot imports as textures, so a `.png` or an
			# `.exr` panorama can be picked at all - which the resource browse, filtered to
			# `*.tres` and `*.res`, cannot offer.
			"texture_path": _create_texture_path_field,
			# The type a row makes a node of. Godot already has the window for choosing one - the
			# Create New Node window, with every node type, every script class and its icon - so this
			# field opens that rather than listing types of its own.
			"node_type": _create_node_type_field,
			"animation_reference": _create_animation_field,
			"marker_reference": _create_marker_field,
			# The three fields a blend tree names for itself. A state and a blend node are strings in
			# a magic path, so the list has to come off the tree resource or the reader is typing
			# blind - which is exactly how `travel(&"Swng")` reaches a game.
			"animation_state": _create_animation_state_field,
			# A blend SPACE takes a blend position; a blend LAYER (Blend2, Add2) takes one amount. Bare
			# names, not quoted: the row writes the name straight into the tree's parameter path.
			"blend_space": _create_blend_node_field.bind(true),
			"blend_layer": _create_blend_node_field.bind(false),
			"animation_frame": _create_animation_frame_field,
			"method_reference": _create_method_reference_field,
			"property_reference": _create_property_reference_field,
			"physics_layer_2d": _create_named_layer_field.bind("2d_physics"),
			"physics_layer_3d": _create_named_layer_field.bind("3d_physics"),
			# Visibility layers are read from the same place by the same picker: Godot names its 2D
			# render layers in Project Settings exactly as it names its physics ones.
			"render_layer_2d": _create_named_layer_field.bind("2d_render"),
			# The three above take a SET of layers as one mask; these two take ONE layer as its
			# number, which is what the engine's own per-layer calls read and what a sentence
			# naming a single layer means.
			"physics_layer_name_2d": _create_single_layer_field.bind(EventForgePhysicsLayers.DIMENSION_2D),
			"physics_layer_name_3d": _create_single_layer_field.bind(EventForgePhysicsLayers.DIMENSION_3D),
			"quality_preset": _create_quality_preset_field,
			"feature_tag": _create_feature_tag_field,
			# Three fields that take any GDScript exactly as an expression param does, and are
			# spelled apart from it only so the help strip has something to describe them BY: what a
			# port is, which addresses reach which machines, what a player costs the host.
			# A path takes any GDScript exactly as an expression param does - `"user://save.dat"`
			# today, `"user://slot_%d.dat" % slot` tomorrow - so it IS the expression field. It is
			# spelled apart only so the muted lead below and the help strip have something to
			# describe it by: which of a game's two places the path is in.
			"file_path": _create_expression_field,
			"net_address": _create_expression_field,
			"net_port": _create_expression_field,
			"max_players": _create_expression_field,
			# The scenes the sheet's own spawners may make, read LIVE off the scene for the same
			# reason the feature tags are: a list baked into the descriptor would be a snapshot of
			# whatever the project looked like the day it shipped. Any path may still be typed - one
			# the spawner does not list yet is added to its list when OK is pressed.
			"spawn_scene": _create_spawn_scene_field,
			"editor_icon": _create_editor_icon_field,
			"editor_preference": _create_editor_preference_field,
			"project_setting": _create_project_setting_field,
			"minutes_seconds": _create_minutes_seconds_field,
			"palette": _create_palette_field,
			"input_prompt_show": _create_input_prompt_show_field,
			"input_prompt_clear": _create_input_prompt_clear_field,
			# The dial's value, in whichever editor the shader's own declaration asks for. The one
			# field here whose WIDGET is decided by a file in the project rather than by the hint
			# alone - which is the point: the shader already says how its dial wants to be edited.
			EventForgeEffectDialACEs.VALUE_HINT: _create_shader_dial_value_field,
		}


## The glyph expression an input prompt is written with - the readable name of whatever the control
## is bound to right now, or nothing when it is bound to nothing. The same spelling the Show Prompt
## row writes, so a prompt an input window puts up and a prompt put up by hand are one line, not two
## dialects. Takes the control expression TWICE (it is asked about, then asked for).
const INPUT_PROMPT_GLYPH := "InputMap.action_get_events(%s)[0].as_text() if not InputMap.action_get_events(%s).is_empty() else \"\""


## The extra line an Open Input Window row writes when a prompt was chosen: the control's key goes on
## the label as the window opens. Leading newline, because the value is a TAIL appended to a template
## - an empty answer therefore leaves the row writing exactly the lines it wrote before prompts
## existed. "" whenever either half is missing, which is the no-prompt answer.
static func input_prompt_show_tail(label: String, action: String) -> String:
	var target: String = str(label).strip_edges()
	var control: String = str(action).strip_edges()
	if target.is_empty() or control.is_empty():
		return ""
	return "\n%s.text = %s" % [target, INPUT_PROMPT_GLYPH % [control, control]]


## The extra line a Close Input Window row writes: the prompt comes off the label as the window
## shuts, so it can never outlive the moment it was asking about. "" when no label was chosen.
static func input_prompt_clear_tail(label: String) -> String:
	var target: String = str(label).strip_edges()
	return "" if target.is_empty() else "\n%s.text = \"\"" % target


## Reads a show-tail back as {label, action}, or {} when the text is not one. The answer is proved by
## RECOMPOSING it - if the two halves do not rebuild the very bytes handed in, this was somebody
## else's line and the fields stay empty rather than being filled with a guess.
static func input_prompt_show_facts(tail: String) -> Dictionary:
	var marker: String = ".text = InputMap.action_get_events("
	var at: int = tail.find(marker)
	if at <= 0:
		return {}
	var label: String = tail.substr(0, at).strip_edges().trim_prefix("\n").strip_edges()
	var rest: String = tail.substr(at + marker.length())
	var close: int = rest.find(")[0].as_text()")
	if close <= 0:
		return {}
	var action: String = rest.substr(0, close)
	if input_prompt_show_tail(label, action) != tail:
		return {}
	return {"label": label, "action": action}


## Reads a clear-tail back as its label, or "" when the text is not one. Proved by recomposition, the
## same way the show-tail is.
static func input_prompt_clear_label(tail: String) -> String:
	var label: String = tail.strip_edges().trim_suffix("\n").strip_edges()
	var at: int = label.find(".text = \"\"")
	if at <= 0:
		return ""
	label = label.substr(0, at).strip_edges()
	return label if input_prompt_clear_tail(label) == tail else ""


## The Prompt field on Open Input Window (hint "input_prompt_show"): a tick, a label and a control -
## never a line of code. The value it carries IS the emitted line, composed here, so the row shows
## the player which key to press for exactly as long as the window is open.
func _create_input_prompt_show_field(key: String, default_value: Variant) -> Control:
	var facts: Dictionary = input_prompt_show_facts(str(default_value))
	var choices: Array = input_action_choices()
	var first_choice: String = str(choices[0]) if not choices.is_empty() else "\"ui_accept\""
	var action_row: Control = _create_autocomplete_field("%s__action" % key,
		choices, str(facts.get("action", first_choice)))
	var action_edit: LineEdit = _fields.get("%s__action" % key) as LineEdit
	_fields.erase("%s__action" % key)
	var container: VBoxContainer = _new_input_prompt_container(key,
		EventSheetL10n.translate("Show the control's key on a label while the window is open"),
		str(facts.get("label", "$PromptLabel")), not facts.is_empty())
	container.set_meta("input_prompt_kind", "show")
	container.set_meta("input_prompt_action", action_edit)
	container.add_child(action_row)
	_refresh_input_prompt_enabled(container)
	return container


## The Prompt field on Close Input Window (hint "input_prompt_clear"): the same tick and the same
## label, with no control to name - shutting a window takes the prompt off whatever it was showing.
func _create_input_prompt_clear_field(key: String, default_value: Variant) -> Control:
	var label: String = input_prompt_clear_label(str(default_value))
	var container: VBoxContainer = _new_input_prompt_container(key,
		EventSheetL10n.translate("Clear the prompt off its label as the window shuts"),
		label if not label.is_empty() else "$PromptLabel", not label.is_empty())
	container.set_meta("input_prompt_kind", "clear")
	_refresh_input_prompt_enabled(container)
	return container


## The half both prompt fields share: the tick that turns the prompt on and the label it goes on.
## Registered into _fields[key] as the value-bearing control, which is what makes the composed line
## the parameter's value.
func _new_input_prompt_container(key: String, tick_text: String, label_text: String, on: bool) -> VBoxContainer:
	var container: VBoxContainer = VBoxContainer.new()
	container.add_theme_constant_override("separation", 4)
	var toggle: CheckBox = CheckBox.new()
	toggle.text = tick_text
	toggle.button_pressed = on
	container.add_child(toggle)
	var label_edit: LineEdit = LineEdit.new()
	label_edit.text = label_text
	label_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_edit.tooltip_text = EventSheetL10n.translate(
		"The label that shows the prompt, as a node path - $PromptLabel.")
	if _dialog is AcceptDialog:
		(_dialog as AcceptDialog).register_text_enter(label_edit)
	container.add_child(label_edit)
	container.set_meta("input_prompt_toggle", toggle)
	container.set_meta("input_prompt_label", label_edit)
	toggle.toggled.connect(func(_pressed: bool) -> void: _refresh_input_prompt_enabled(container))
	_fields[key] = container
	return container


## The label and control fields only take answers while the tick is on - an untouched prompt field
## reads as no prompt at all, however much text was left sitting in it.
func _refresh_input_prompt_enabled(container: Control) -> void:
	var on: bool = (container.get_meta("input_prompt_toggle") as CheckBox).button_pressed
	(container.get_meta("input_prompt_label") as LineEdit).editable = on
	if container.has_meta("input_prompt_action"):
		(container.get_meta("input_prompt_action") as LineEdit).editable = on


## The line a prompt field stands for, or "" when its tick is off.
func _read_input_prompt_tail(container: Control) -> String:
	if not (container.get_meta("input_prompt_toggle") as CheckBox).button_pressed:
		return ""
	var label: String = (container.get_meta("input_prompt_label") as LineEdit).text
	if str(container.get_meta("input_prompt_kind", "")) != "show":
		return input_prompt_clear_tail(label)
	# No control field to read means no control was named, and a prompt with no control to ask for
	# is nothing at all - better an untouched row than a half-written line.
	if not container.has_meta("input_prompt_action"):
		return ""
	return input_prompt_show_tail(label,
		(container.get_meta("input_prompt_action") as LineEdit).text)


## A length of time typed the way a player READS it - 3:00 - and stored as the seconds the
## emitted line needs. The visible field takes m:ss (or plain seconds, or any expression); a hidden
## mirror holds what actually ships, so the commit path reads seconds without knowing this field
## exists. A value that is not a time at all passes straight through, because the seconds slot is
## still an ordinary expression and a variable belongs in it as much as a number does.
func _create_minutes_seconds_field(key: String, default_value: Variant) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var seconds: LineEdit = LineEdit.new()
	seconds.text = str(default_value)
	seconds.visible = false
	var typed: LineEdit = LineEdit.new()
	typed.text = seconds_as_minutes_seconds(str(default_value))
	typed.tooltip_text = "Type it as minutes:seconds - 3:00 - or as plain seconds."
	typed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var shown: Label = Label.new()
	shown.add_theme_color_override("font_color", EventSheetPopupUI.secondary_text_color())
	shown.text = "= %s s" % seconds.text
	var sync: Callable = func(_ignored: Variant = null) -> void:
		seconds.text = minutes_seconds_as_seconds(typed.text)
		shown.text = "= %s s" % seconds.text
	typed.text_changed.connect(sync)
	if _dialog is AcceptDialog:
		(_dialog as AcceptDialog).register_text_enter(typed)
	row.add_child(typed)
	row.add_child(shown)
	row.add_child(seconds)
	_fields[key] = seconds
	return row


## "180.0" -> "3:00", so a stored length opens in the field a reader can check at a glance. A
## value that is not a plain number comes back as itself: an expression is not a time to reformat.
static func seconds_as_minutes_seconds(value: String) -> String:
	var text: String = value.strip_edges()
	if not text.is_valid_float():
		return text
	var total: int = int(text.to_float())
	if total < 0:
		return text
	return "%d:%02d" % [total / 60, total % 60]


## "3:00" -> "180.0", the seconds the emitted line carries. Anything that is not m:ss comes
## back untouched, so a plain number and a variable name both ship exactly as typed.
static func minutes_seconds_as_seconds(value: String) -> String:
	var text: String = value.strip_edges()
	var colon_at: int = text.find(":")
	if colon_at <= 0:
		return text
	var minutes: String = text.substr(0, colon_at).strip_edges()
	var seconds: String = text.substr(colon_at + 1).strip_edges()
	if not minutes.is_valid_int() or not seconds.is_valid_float():
		return text
	return String.num(minutes.to_int() * 60.0 + seconds.to_float(), 1)


## Feature-tag combo, LIVE (the input_action lesson: never bake project state into the
## descriptor): suggestions are read at dialog-open from the engine set + every export
## preset's custom_features, so a tag added in Project > Export appears immediately.
func _create_feature_tag_field(key: String, default_value: Variant) -> Control:
	# The row's OWN suggestions lead - a networking row means host / client / dedicated_server long
	# before it means "astc" - and the live pool follows, deduped. A descriptor that names none is
	# offered exactly the pool it always was.
	return _create_autocomplete_field(key, _declared_then(key, EventSheetFeatureTags.suggestions()), default_value)


## A parameter's own declared suggestions first, then `pool`, with nothing said twice. The one place
## a live picker widens a descriptor's list instead of replacing it.
func _declared_then(key: String, pool: Array) -> Array:
	var merged: Array = []
	for declared: Variant in (_param_dict(key).get("autocomplete", []) as Array):
		if not merged.has(declared):
			merged.append(declared)
	for entry: Variant in pool:
		if not merged.has(entry):
			merged.append(entry)
	return merged


const TYPED_SLOT := "res://addons/eventsheet/editor/ace_dialog/typed_slot.gd"


func _create_field(param_dict: Dictionary, initial_values: Dictionary, key: String, hint: String) -> Control:
	var field_type: int = int(param_dict.get("type", TYPE_NIL))
	var default_value: Variant = initial_values.get(key, param_dict.get("default_value", ""))
	var options: Array = param_dict.get("options", [])
	var autocomplete: Array = param_dict.get("autocomplete", [])

	# A position (a lone vector param, or one declared as a Vector2/Vector3) written as a literal
	# splits into X and Y rows - each axis still a full GDScript expression. A vector written any
	# other way (a variable, a call) stays the one box it was typed in. Only in this window's own form:
	# the rows are the form's to lay out, and the Properties bar borrows the builders without one.
	if _form != null and hint in ["", EXPRESSION_HINT] and (_single_param_form
			or str(param_dict.get("type_name", "")) in ["Vector2", "Vector3"]):
		var vector_parts: PackedStringArray = vector_literal_parts(str(default_value))
		if not vector_parts.is_empty():
			return _create_vector_field(key, vector_parts)
	if hint == VARIABLE_REFERENCE_HINT or hint.begins_with(VARIABLE_REFERENCE_HINT + ":"):
		return _create_variable_reference_field(key, default_value, hint)
	if hint == "signal_reference" or hint.begins_with("signal_reference:"):
		return _create_signal_reference_field(key, default_value, hint.ends_with(":quoted"))
	if hint.begins_with("enum:"):
		return _create_enum_reference_field(key, default_value, hint.get_slice(":", 1))
	# Exact-match field hints dispatch through the registry - adding the next hint is
	# one registration line, not another branch (prefix hints stay above: they carry
	# arguments after ':').
	_ensure_hint_factories()
	if _hint_factories.has(hint):
		return (_hint_factories[hint] as Callable).call(key, default_value)
	if hint == "color" or field_type == TYPE_COLOR:
		return _create_color_field(key, default_value)
	if hint == EXPRESSION_HINT:
		return _create_expression_field(key, default_value)
	# Editable autocomplete combo (event-sheet-style): type any value, or filter/pick from
	# the behavior-declared suggestions. Takes priority over a fixed dropdown.
	if autocomplete is Array and not autocomplete.is_empty():
		return _create_autocomplete_field(key, autocomplete, default_value)
	if options is Array and not options.is_empty() and not load(TYPED_SLOT).choices_cannot_show(field_type, options, default_value):
		# A dropdown whose words differ from the token it inserts shows that token muted beside
		# it: "≤  at most" reads as the row will read, `<=` says what the line will say. A list whose
		# labels ARE its values is returned untouched.
		return EventSheetPopupUI.code_noted_option(_create_options_field(key, options, default_value))
	var typed: Control = load(TYPED_SLOT).field_for(self, key, default_value, field_type, options)
	if typed != null:
		return typed
	# Plain string params get the globe: toggled on, the value ships wrapped in
	# tr("...") so Godot's own POT extraction and TranslationServer pick it up at
	# runtime - localisation the Godot way, with zero plugin runtime. An incoming
	# value already wrapped in tr(...) unwraps into the field with the globe lit.
	var edit: LineEdit = LineEdit.new()
	var unwrapped: Dictionary = translatable_parts(str(default_value))
	edit.text = str(unwrapped.get("text", str(default_value)))
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Keyboard flow: Enter in any plain field presses OK (type, Enter, done).
	if _dialog is AcceptDialog:
		(_dialog as AcceptDialog).register_text_enter(edit)
	# A plain field still completes when the parameter says what it takes. A Call row's
	# `function_name` is the one that matters most: it names a function of this sheet and always
	# did, with no hint ever saying so, so it was the one field in the dialog you had to remember.
	_attach_completions(edit, EventSheetCompletions.kind_for_param(hint, key))
	_fields[key] = edit
	if field_type != TYPE_STRING and not (default_value is String):
		return edit
	# Only words a player reads are worth translating: the name of a variable or a signal is code.
	if not bool(unwrapped.get("translatable", false)) and not holds_player_words(key):
		return edit
	var globe: Button = Button.new()
	globe.toggle_mode = true
	globe.flat = true
	globe.text = "🌐"
	globe.tooltip_text = "Translatable: ships as tr(\"…\") so Godot's localisation\n(POT generation + TranslationServer) translates it at runtime."
	globe.button_pressed = bool(unwrapped.get("translatable", false))
	# Quiet until lit: most params are not player-facing text, so the affordance
	# whispers (dim, flat) and only reads solid once the value is translatable.
	globe.modulate = Color(1.0, 1.0, 1.0, 1.0 if globe.button_pressed else 0.4)
	globe.toggled.connect(func(on: bool) -> void:
		globe.modulate = Color(1.0, 1.0, 1.0, 1.0 if on else 0.4))
	edit.set_meta("translatable_toggle", globe)
	var string_row: HBoxContainer = HBoxContainer.new()
	string_row.add_child(edit)
	string_row.add_child(globe)
	return string_row


## Parameters whose value is words a player reads.
const PLAYER_WORD_PARAMS: PackedStringArray = [
	"text", "message", "title", "caption", "subtitle", "label", "line", "lines", "prompt", "words",
	"description", "speaker", "body", "heading", "tooltip",
]


## True when a parameter named `key` holds words a player reads, by its id or the last part of it.
static func holds_player_words(key: String) -> bool:
	var lowered: String = key.to_lower()
	return PLAYER_WORD_PARAMS.has(lowered) or PLAYER_WORD_PARAMS.has(lowered.get_slice("_", lowered.get_slice_count("_") - 1))


## Splits a stored param value into {text, translatable}: `tr("Hi")` -> {"Hi", true};
## anything else passes through untouched. Static and exact (only the canonical
## one-argument literal form unwraps; expressions with context stay verbatim).
static func translatable_parts(value: String) -> Dictionary:
	var trimmed: String = value.strip_edges()
	if trimmed.begins_with("tr(\"") and trimmed.ends_with("\")"):
		var inner: String = trimmed.substr(4, trimmed.length() - 6)
		# Reject values whose inner quotes would make this a multi-arg call
		# (e.g. tr("a", "ctx")) - only the plain literal form round-trips here.
		var unescaped: String = inner.replace("\\\"", "")
		if not unescaped.contains("\""):
			return {"text": inner.replace("\\\"", "\"").replace("\\\\", "\\"), "translatable": true}
	return {"text": value, "translatable": false}


func _create_options_field(key: String, options: Array, default_value: Variant) -> OptionButton:
	var dropdown: OptionButton = OptionButton.new()
	for option_entry in options:
		var option_key: String = ""
		var option_label: String = ""
		if option_entry is Dictionary:
			option_key = str((option_entry as Dictionary).get("key", ""))
			option_label = str((option_entry as Dictionary).get("label", option_key))
		else:
			option_key = str(option_entry)
			option_label = option_key
			# A bare "" in a plain list is a stray separator rather than a choice anyone wrote.
			if option_key.is_empty():
				continue
		# A BLANK IS AN ANSWER. Some verbs are built around one - "leave the family empty to scale
		# every card", "leave it where it is" - and a strict dropdown that quietly omitted the blank
		# made the thing the verb's own description tells you to do impossible to pick. A blank the
		# author gave no words of its own draws under a placeholder, because an item with no text at
		# all reads as a rendering fault; the value stored and emitted is still exactly "".
		if option_label.is_empty():
			option_label = EventSheetL10n.translate("(none)")
		dropdown.add_item(option_label)
		var index: int = dropdown.item_count - 1
		dropdown.set_item_metadata(index, option_key)
		if option_key == str(default_value):
			dropdown.select(index)
	if load(TYPED_SLOT).row_holds(self, key):
		load(TYPED_SLOT).hold_word(dropdown, default_value)
	_fields[key] = dropdown
	return dropdown


## Editable autocomplete combo (event-sheet-style "Combo" with free text): a LineEdit the
## user types into, plus a ▾ button whose popup lists the behavior-declared suggestions
## filtered by what's already typed. Picking inserts a suggestion verbatim; typing any
## other value is still allowed. The LineEdit IS the value-bearing field (read like text).
func _create_autocomplete_field(key: String, suggestions: Array, default_value: Variant,
		note_provider: Callable = Callable(), suggestions_provider: Callable = Callable(), word_first: bool = false, whole_list: bool = false) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var edit: LineEdit = LineEdit.new()
	edit.text = str(default_value)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.placeholder_text = "type or pick…"
	# Enter still presses OK (keyboard flow stays identical to a plain field).
	if _dialog is AcceptDialog:
		(_dialog as AcceptDialog).register_text_enter(edit)
	row.add_child(edit)

	var suggestion_texts: PackedStringArray = PackedStringArray()
	for suggestion: Variant in suggestions:
		var suggestion_text: String = str(suggestion).strip_edges()
		if not suggestion_text.is_empty() and not suggestion_texts.has(suggestion_text):
			suggestion_texts.append(suggestion_text)

	# One shared combo implementation for the whole plugin (popup_ui.gd): rebuild-on-open,
	# pick-inserts, focus-return, Down-arrow opener with the dead-popup guard. Recent values
	# for THIS parameter lead the declared suggestions (most recent first, no duplicates) -
	# the combo rebuilds per open, so history committed this session shows immediately.
	var recents_provider_id: String = _definition.provider_id if _definition != null else ""
	var recents_ace_id: String = _definition.id if _definition != null else ""
	row.add_child(EventSheetPopupUI.autocomplete_combo(edit, func() -> PackedStringArray:
		var pool: PackedStringArray = EventSheetRecentParamValues.recent_for(recents_provider_id, recents_ace_id, key)
		# A field whose words depend on another field of the same form asks for them each time it opens.
		var offered_now: PackedStringArray = PackedStringArray(suggestions_provider.call()) if suggestions_provider.is_valid() else suggestion_texts
		for suggestion_text: String in offered_now:
			if not pool.has(suggestion_text):
				pool.append(suggestion_text)
		return pool, note_provider, word_first, whole_list))
	# And the same list WHILE TYPING, through the one completion popup: the ▾ is for browsing, this
	# is for the reader who already knows most of the name. Same keys here as in every other
	# completing field - Tab or Enter accepts, Escape keeps what was typed.
	EventSheetCompletionPopup.attach_entries(edit, func(typed: String) -> Array[Dictionary]:
		var offered: Array[Dictionary] = []
		var typed_from: PackedStringArray = PackedStringArray(suggestions_provider.call()) if suggestions_provider.is_valid() else suggestion_texts
		for suggestion_text: String in typed_from:
			var word: String = str(note_provider.call(suggestion_text)).strip_edges() if note_provider.is_valid() else ""
			var entry: Dictionary = {"text": suggestion_text, "detail": word, "kind": EventSheetCompletions.KIND_VARIABLE}
			# A list read by its words shows the word as the row's name and the key it inserts at the right.
			if word_first and not word.is_empty():
				entry["label"] = word
				entry["type"] = suggestion_text
			offered.append(entry)
		return EventSheetCompletions.rank(offered, typed))
	_fields[key] = edit
	return row


## Rich-text param editor (hint "bbcode_text"): Discord-style formatting for BBCode-taking
## params - select part of the text and hit B / I / U / S (buttons or Ctrl+B/I/U,
## Ctrl+Shift+S) and the selection wraps in the matching tag, toggling back off when it is
## already wrapped. A live preview underneath renders the current BBCode. The wrap logic
## never touches the quotes of a string literal - a selection containing one is refused.
func _create_bbcode_field(key: String, default_value: Variant) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	var toolbar: HBoxContainer = HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 2)
	var edit: LineEdit = LineEdit.new()
	edit.text = str(default_value)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _dialog is AcceptDialog:
		(_dialog as AcceptDialog).register_text_enter(edit)
	var preview: RichTextLabel = RichTextLabel.new()
	preview.bbcode_enabled = true
	preview.fit_content = true
	preview.scroll_active = false
	preview.custom_minimum_size = Vector2(0.0, 24.0)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var refresh_preview: Callable = func() -> void:
		var inner: String = edit.text.strip_edges()
		if inner.length() >= 2 and inner.begins_with("\"") and inner.ends_with("\""):
			inner = inner.substr(1, inner.length() - 2)
		preview.text = inner
	var wrap_with: Callable = func(tag: String) -> void:
		var wrapped: Dictionary = bbcode_wrap_selection(edit.text,
			edit.get_selection_from_column() if edit.has_selection() else edit.caret_column,
			edit.get_selection_to_column() if edit.has_selection() else edit.caret_column, tag)
		edit.text = str(wrapped.get("text", edit.text))
		edit.grab_focus()
		edit.select(int(wrapped.get("from", 0)), int(wrapped.get("to", 0)))
		edit.caret_column = int(wrapped.get("to", 0))
		refresh_preview.call()
	for entry: Array in [["B", "b", "Bold (Ctrl+B)"], ["I", "i", "Italic (Ctrl+I)"], ["U", "u", "Underline (Ctrl+U)"], ["S", "s", "Strikethrough (Ctrl+Shift+S)"]]:
		var button: Button = Button.new()
		button.text = str(entry[0])
		button.tooltip_text = str(entry[2])
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(wrap_with.bind(str(entry[1])))
		toolbar.add_child(button)
	var color_button: Button = Button.new()
	color_button.text = "Color"
	color_button.tooltip_text = "Wrap the selection in [color=...] (edit the hex after)"
	color_button.focus_mode = Control.FOCUS_NONE
	color_button.pressed.connect(wrap_with.bind("color=yellow"))
	toolbar.add_child(color_button)
	edit.gui_input.connect(func(input_event: InputEvent) -> void:
		if not (input_event is InputEventKey) or not (input_event as InputEventKey).pressed:
			return
		var key_event: InputEventKey = input_event as InputEventKey
		if not key_event.is_command_or_control_pressed():
			return
		var handled: bool = true
		match key_event.keycode:
			KEY_B: wrap_with.call("b")
			KEY_I: wrap_with.call("i")
			KEY_U: wrap_with.call("u")
			KEY_S:
				if key_event.shift_pressed:
					wrap_with.call("s")
				else:
					handled = false
			_: handled = false
		if handled:
			edit.accept_event())
	edit.text_changed.connect(func(_new_text: String) -> void: refresh_preview.call())
	refresh_preview.call()
	column.add_child(toolbar)
	column.add_child(edit)
	column.add_child(preview)
	_fields[key] = edit
	return column


## The selection-wrap kernel, pure so tests pin it: wraps [from, to) of `text` in
## [tag]...[/tag] (the tag may carry an arg, "color=yellow"; the closer uses the bare
## name). Toggles OFF when the selection is already exactly wrapped or exactly surrounded.
## No selection inserts an empty pair with the caret inside. A selection containing a
## double quote is refused unchanged - wrapping across a string-literal boundary would
## break the GDScript the param compiles into.
static func bbcode_wrap_selection(text: String, from: int, to: int, tag: String) -> Dictionary:
	var bare_tag: String = tag.split("=")[0]
	var open_tag: String = "[%s]" % tag
	var close_tag: String = "[/%s]" % bare_tag
	var low: int = clampi(mini(from, to), 0, text.length())
	var high: int = clampi(maxi(from, to), 0, text.length())
	var selected: String = text.substr(low, high - low)
	if selected.contains("\""):
		return {"text": text, "from": low, "to": high}
	# Toggle off - the selection IS the wrapped run.
	if selected.begins_with(open_tag) and selected.ends_with(close_tag) and selected.length() >= open_tag.length() + close_tag.length():
		var inner: String = selected.substr(open_tag.length(), selected.length() - open_tag.length() - close_tag.length())
		return {"text": text.substr(0, low) + inner + text.substr(high), "from": low, "to": low + inner.length()}
	# Toggle off - the tags sit just outside the selection.
	if low >= open_tag.length() and text.substr(low - open_tag.length(), open_tag.length()) == open_tag and text.substr(high, close_tag.length()) == close_tag:
		return {"text": text.substr(0, low - open_tag.length()) + selected + text.substr(high + close_tag.length()), "from": low - open_tag.length(), "to": low - open_tag.length() + selected.length()}
	var wrapped_text: String = text.substr(0, low) + open_tag + selected + close_tag + text.substr(high)
	return {"text": wrapped_text, "from": low + open_tag.length(), "to": low + open_tag.length() + selected.length()}


## Live node-group picker (hint "group_reference"): an editable suggest-combo listing the
## groups that actually exist - the project's global groups (Project Settings > Groups) plus
## every group used in the edited scene - as the quoted literals templates expect. Enumerated
## when the dialog builds, so a group added a minute ago appears without a restart; free text
## stays allowed (expressions, variables, brand-new names).
func _create_group_reference_field(key: String, default_value: Variant) -> Control:
	# The same hint answers two questions. Set/Is Group Active name one of the SHEET's own
	# groups (its template builds the very `"__group_<name>_active"` member the compiler emits for a
	# runtime-toggleable group), so it gets the sheet's group list and the offer to make a group
	# switchable; every other group param means a NODE group and keeps the scene's list.
	if EventSheetGroupFacts.reads_sheet_groups(_definition_template(), key):
		return _create_sheet_group_field(key, default_value)
	var scene_root: Node = animation_scene_root_override
	if scene_root == null and Engine.is_editor_hint():
		scene_root = EditorInterface.get_edited_scene_root()
	# The two arrival triggers, and only those, offer the FIREHOSE as a stated choice: an empty group
	# name means the event answers every node entering or leaving the world. Offered here rather than
	# on the parameter, because a group field on any other row - Add To Group, Call Group - would read
	# that choice as nonsense, and a list is only useful while everything in it is a real answer.
	var choices: Array = group_choices(scene_root)
	if _definition != null and GROUP_ARRIVAL_ACES.is_arrival_trigger(_definition.id):
		choices.push_front(GROUP_ARRIVAL_ACES.ANY_GROUP)
	return _create_autocomplete_field(key, choices, default_value,
		func(group_value: String) -> String:
			if GROUP_ARRIVAL_ACES.is_any_group(group_value) and _definition != null \
					and GROUP_ARRIVAL_ACES.is_arrival_trigger(_definition.id):
				return EventSheetL10n.translate(GROUP_ARRIVAL_ACES.ANY_GROUP_NOTE)
			return EventSheetParamFieldFactory.node_group_note(group_value, scene_root))


## The game's declared modes (hint "mode_reference"): an editable suggest-combo of the modes some
## sheet of this project declares, offered as the ENUM MEMBER the row stores. Free text stays
## allowed, because a mode may be about to be declared - and a row naming one nobody has is exactly
## what the Doctor says out loud rather than what the field forbids.
func _create_mode_reference_field(key: String, default_value: Variant) -> Control:
	var suggestions: Array = []
	for member: String in EventSheetModeFacts.project_members(_lint_sheet()):
		suggestions.append(EventSheetModeFacts.member_for(EventSheetModeFacts.word_for(member)))
	return _create_autocomplete_field(key, suggestions, default_value,
		func(member_value: String) -> String:
			var word: String = EventSheetModeFacts.word_for(member_value)
			return "" if word.is_empty() else EventSheetL10n.translate("the %s mode") % word)


## THIS OBJECT's declared states (hint "state_reference"): the same field one level down, filled from
## the sheet's own State enum rather than from the project's. A state this object does not declare is
## still typeable - a state may be about to be declared, and a row naming one nobody has is exactly
## what the Doctor says out loud rather than what the field forbids.
func _create_state_reference_field(key: String, default_value: Variant) -> Control:
	var suggestions: Array = []
	for member: String in EventSheetStateFacts.bare_members(_lint_sheet()):
		suggestions.append(member)
	return _create_autocomplete_field(key, suggestions, default_value,
		func(member_value: String) -> String:
			var word: String = EventSheetStateFacts.word_for(member_value)
			return "" if word.is_empty() else EventSheetL10n.translate("the %s state") % word)


## For a parameter the row runs `.instantiate()` on, the list's front: the scene variables and constants this
## sheet declares, so the Scene field offers them before anything else. An invalid Callable for every other field.
func _scene_slot_front(key: String) -> Callable:
	var slots: GDScript = load(SCENE_SLOTS_PATH) as GDScript
	if not slots.is_scene_slot(_definition_template(), key):
		return Callable()
	return Callable(slots, "in_front")


## The codegen template of the ACE being edited, or "" when the dialog has no definition.
func _definition_template() -> String:
	return str(_definition.metadata.get("codegen_template", "")) if _definition != null else ""


## The sheet-group picker: a described dropdown of the groups this sheet's script will have, BY THE
## NAME THEY WERE GIVEN, switchable ones first, each saying what picking it does. The value stored is
## still the quoted guard token the template concatenates, so a row reads and compiles as it always
## did. A group that is not switchable yet is offered too - applying the row turns its switch on in
## the same undo step. A value naming no group (an older row, an expression) is kept as its own
## choice, so opening the dialog and pressing OK never rewrites a row nobody asked to change.
func _create_sheet_group_field(key: String, default_value: Variant) -> Control:
	var dropdown: OptionButton = OptionButton.new()
	var current: String = str(default_value).strip_edges()
	var picked: int = -1
	for entry: Dictionary in EventSheetGroupFacts.choices(_lint_sheet()):
		var index: int = EventSheetPopupUI.add_described_item(dropdown, str(entry.get("name", "")),
			str(entry.get("description", "")), str(entry.get("value", "")))
		if str(entry.get("value", "")) == current:
			picked = index
	var editing: bool = load(TYPED_SLOT).row_holds(self, key)
	if picked < 0 and current.is_empty() and editing:
		load(TYPED_SLOT).hold_word(dropdown, default_value)
		picked = dropdown.selected
	if picked < 0 and not current.is_empty() and (editing or dropdown.item_count == 0):
		picked = EventSheetPopupUI.add_described_item(dropdown, current,
			EventSheetL10n.translate("No group of this sheet is called this, so the row switches nothing yet. Kept as it is written."), current)
	dropdown.select(maxi(picked, 0))
	_fields[key] = dropdown
	return EventSheetPopupUI.described_field(dropdown)


## Every known node group, quoted: project-wide global groups first (they are the deliberate
## vocabulary), then groups found on nodes in the given scene, sorted and deduped. Pure and
## static (scene passed in), so tests pin it headless.
static func group_choices(scene_root: Node) -> Array:
	var names: Dictionary = {}
	for property_info: Dictionary in ProjectSettings.get_property_list():
		var property_name: String = str(property_info.get("name", ""))
		if property_name.begins_with("global_group/"):
			names[property_name.trim_prefix("global_group/")] = true
	if scene_root != null:
		var pending: Array = [scene_root]
		while not pending.is_empty():
			var node: Node = pending.pop_back()
			for group_name: StringName in node.get_groups():
				# Skip engine-internal groups (leading underscore, e.g. _vp_canvas_items).
				if not str(group_name).begins_with("_"):
					names[str(group_name)] = true
			for child: Node in node.get_children():
				pending.append(child)
	var sorted_names: Array = names.keys()
	sorted_names.sort()
	var choices: Array = []
	for group_name: Variant in sorted_names:
		choices.append("\"%s\"" % group_name)
	return choices


## Live Input Map picker (hint "input_action"): an editable suggest-combo whose choices are
## enumerated from the PROJECT'S Input Map when the dialog builds - NOT the snapshot baked into
## the definition at registry-refresh time, so actions added in Project Settings a minute ago
## appear without an editor restart. Free text stays allowed (expressions, variables).
## And a "New action…" button beside it, because the moment a control is missing is the moment
## you are typing its name into this very field. It writes the action into project.godot through the
## Input Map's own facts (deadzone + an empty binding list - binding it is the Input Map's job) and
## refreshes the picker, so the name the row is about exists before the row does.
func _create_input_action_field(key: String, default_value: Variant) -> Control:
	var row: Control = _create_autocomplete_field(key, input_action_choices(), default_value,
		EventSheetParamFieldFactory.input_action_note)
	var edit: LineEdit = _fields.get(key) as LineEdit
	if edit == null:
		return row
	var new_action: Button = Button.new()
	new_action.text = EventSheetL10n.translate("New action…")
	new_action.tooltip_text = EventSheetL10n.translate(
		"Add this name to the project's Input Map, then bind it in Project ▸ Input Map.")
	new_action.pressed.connect(func() -> void: _add_input_action(edit))
	row.add_child(new_action)
	return row


## The editor-icon field: type or pick a name out of the editor's own icon set, and see the
## icon itself beside the field while you choose. Drawing it is the point - a tool author is picking
## a PICTURE, and "Node2D" versus "Sprite2D" is a name only until you look at them.
func _create_editor_icon_field(key: String, default_value: Variant) -> Control:
	var row: Control = _create_autocomplete_field(key, editor_icon_choices(), default_value)
	var edit: LineEdit = _fields.get(key) as LineEdit
	if edit == null:
		return row
	var preview: TextureRect = TextureRect.new()
	preview.custom_minimum_size = Vector2(EventSheetPalette.scaled(20), EventSheetPalette.scaled(20))
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.tooltip_text = EventSheetL10n.translate("The editor icon this name draws.")
	row.add_child(preview)
	var refresh: Callable = func() -> void:
		preview.texture = editor_icon_named(edit.text)
	edit.text_changed.connect(func(_new_text: String) -> void: refresh.call())
	refresh.call()
	return row


## Every icon name the editor's own theme carries, as the quoted literals the templates expect.
## Empty whenever there is no editor around (a headless run, an embedder), so the field simply
## degrades to a plain text box instead of erroring.
static func editor_icon_choices() -> Array:
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if theme == null:
		return []
	var choices: Array = []
	for icon_name: StringName in theme.get_icon_list("EditorIcons"):
		choices.append("\"%s\"" % String(icon_name))
	choices.sort()
	return choices


## The texture one quoted (or bare) icon name stands for, or null when there is no editor theme or
## no icon by that name - the preview simply stays blank rather than drawing a fallback that lies.
static func editor_icon_named(raw_name: String) -> Texture2D:
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if theme == null:
		return null
	var wanted: String = raw_name.strip_edges().trim_prefix("\"").trim_suffix("\"").strip_edges()
	if wanted.is_empty() or not theme.has_icon(wanted, "EditorIcons"):
		return null
	return theme.get_icon(wanted, "EditorIcons")


## The Editor Settings path field: every path the user's own preferences actually carry, so a
## tool author picks a real one instead of guessing at Godot's docs.
func _create_editor_preference_field(key: String, default_value: Variant) -> Control:
	return _create_autocomplete_field(key, editor_preference_choices(), default_value)


static func editor_preference_choices() -> Array:
	var settings: Object = EventSheetEditorSettings.current()
	if settings == null:
		return []
	var choices: Array = []
	for property_info: Dictionary in settings.get_property_list():
		var property_name: String = str(property_info.get("name", ""))
		if property_name.contains("/") and not property_name.begins_with("_"):
			choices.append("\"%s\"" % property_name)
	choices.sort()
	return choices


## The Project Settings path field. The input/* rows are left out: an action belongs in an
## input_action field, which already offers them with the quotes and the New action… door.
func _create_project_setting_field(key: String, default_value: Variant) -> Control:
	return _create_autocomplete_field(key, project_setting_choices(), default_value)


static func project_setting_choices() -> Array:
	var choices: Array = []
	for property_info: Dictionary in ProjectSettings.get_property_list():
		var property_name: String = str(property_info.get("name", ""))
		if not property_name.contains("/") or property_name.begins_with("input/"):
			continue
		choices.append("\"%s\"" % property_name)
	choices.sort()
	return choices


## Says something back through the help strip - the one place this form reports what it thinks, so a
## New action… result does not need a surface of its own.
func _say(message: String) -> void:
	_say_under(EventSheetL10n.translate("Input Map"), message)


## The same strip under another heading, for the doors that write somewhere other than the Input Map.
func _say_under(title: String, message: String) -> void:
	if _help_strip != null:
		_help_strip.show_note(title, message)
	# Said under the box that asked (the first one while none has focus).
	var key: String = _focused_key if _rows.has(_focused_key) else (str(_rows.keys()[0]) if not _rows.is_empty() else "")
	if not key.is_empty():
		((_rows[key] as Dictionary)["note"] as EventSheetPopupUI.StateNote).say(message, EventSheetPopupUI.HelpStrip.TONE_NORMAL)


## Creates the action the field currently names. Refuses an empty or already-registered name rather
## than reporting a success that changed nothing; on success the field is normalised to the quoted
## literal the codegen templates expect, so the row is correct the instant it is added.
func _add_input_action(edit: LineEdit) -> void:
	var wanted: String = edit.text.strip_edges().trim_prefix("\"").trim_suffix("\"").strip_edges()
	if wanted.is_empty():
		_say(EventSheetL10n.translate("Type the name of the control first, then New action…"))
		return
	if EventSheetInputMapFacts.has_action(wanted):
		_say(EventSheetL10n.translate("\"%s\" is already in the Input Map.") % wanted)
		return
	if not EventSheetInputMapFacts.add_action(wanted):
		_say(EventSheetL10n.translate("\"%s\" could not be added to the Input Map.") % wanted)
		return
	EventSheetInputMapFacts.clear_cache()
	edit.text = "\"%s\"" % wanted
	_say(EventSheetL10n.translate("Added \"%s\" - bind it in Project ▸ Input Map.") % wanted)


## The project's input actions as the quoted string literals codegen templates expect
## ("\"jump\""): the project's OWN actions first (they are what the user cares about), then the
## handful of everyday ui_* built-ins. The other ~40 editor-facing ui_* actions ProjectSettings
## also carries (ui_cut, ui_focus_mode…) are deliberately left out - they would drown the
## project's actions; type one if you genuinely need it. Pure and static, so tests pin it.
static func input_action_choices() -> Array:
	var choices: Array = []
	for property_info: Dictionary in ProjectSettings.get_property_list():
		var property_name: String = str(property_info.get("name", ""))
		if property_name.begins_with("input/") and not property_name.contains(".") and not property_name.trim_prefix("input/").begins_with("ui_"):
			choices.append("\"%s\"" % property_name.trim_prefix("input/"))
	for builtin: String in ["ui_accept", "ui_cancel", "ui_select", "ui_left", "ui_right", "ui_up", "ui_down", "ui_focus_next", "ui_focus_prev"]:
		var quoted: String = "\"%s\"" % builtin
		if not choices.has(quoted):
			choices.append(quoted)
	return choices


## The quality words, which are a FOLDER: every .tres in res://eventsheet_settings/quality/ is one choice,
## lightest first, and the field shows the word with the file it came from beside it. "New preset…"
## is the other half of the same idea - a preset is a file, so making one makes a file: it copies
## whatever is picked (or writes the starter Low/Medium/High into an empty folder) and opens it in
## the Inspector, where every field is described and nothing needs code.
func _create_quality_preset_field(key: String, default_value: Variant) -> Control:
	var row: Control = _create_autocomplete_field(key, quality_preset_choices(), default_value)
	var edit: LineEdit = _fields.get(key) as LineEdit
	if edit == null:
		return row
	var make: Button = Button.new()
	make.text = EventSheetL10n.translate("New preset…")
	make.tooltip_text = EventSheetL10n.translate(
		"Copies the picked preset into a new file and opens it. An empty folder gets Low, Medium and High.")
	make.pressed.connect(func() -> void: _new_quality_preset(edit))
	row.add_child(make)
	return row


## Every preset in the folder as the value a row carries - the quoted path, because that is what the
## emitted line loads. Sorted lightest first by each file's own Rank, so a dropdown reads in the
## order a player expects and "one step lower" walks the same order.
static func quality_preset_choices() -> Array:
	var choices: Array = []
	for path: String in EventSheetQualityPresets.preset_paths():
		choices.append(format_quoted_literal(path))
	return choices


## Makes the new file and puts its path in the field. An empty folder is the interesting case: there
## is nothing to copy, so the three starter words are written and the field takes the middle one -
## which is what a person pressing this on a fresh project meant.
func _new_quality_preset(edit: LineEdit) -> void:
	var existing: PackedStringArray = EventSheetQualityPresets.preset_paths()
	var problem: String = ""
	var made: String = ""
	if existing.is_empty():
		problem = EventSheetQualityPresets.write_starter_presets()
		var written: PackedStringArray = EventSheetQualityPresets.preset_paths()
		made = written[written.size() / 2] if not written.is_empty() else ""
	else:
		var source: String = _quoted_text(edit.text)
		if not existing.has(source):
			source = existing[0]
		made = EventSheetQualityPresets.next_free_path(source, existing)
		problem = EventSheetQualityPresets.write_preset(made, made.get_file().get_basename(),
			EventSheetQualityPresets.rank_of(source), EventSheetQualityPresets.values_of(source))
	if not problem.is_empty():
		push_warning("Quality presets: %s" % problem)
		return
	edit.text = format_quoted_literal(made)
	edit.text_changed.emit(edit.text)
	if Engine.is_editor_hint() and ResourceLoader.exists(made):
		EditorInterface.edit_resource(load(made))


## The path inside a field's quoted literal, or the text itself when it carries no quotes.
static func _quoted_text(raw_value: String) -> String:
	var text: String = raw_value.strip_edges()
	if text.length() >= 2 and text.begins_with("\"") and text.ends_with("\""):
		return text.substr(1, text.length() - 2)
	return text


## The named-mask picker: a checkable list of the project's layers of one kind - NAMED layers
## show their Project Settings names, so a beginner ticks "Walls" instead of computing the
## bitmask integer. The button label reads the selection back ("Walls, Enemies"); the value
## submitted is the plain mask int the ACE expects. Layers past 8 only list once the project
## names them - 32 anonymous checkboxes would bury the ones that matter.
func _create_named_layer_field(key: String, default_value: Variant, dimension: String) -> Control:
	var button: MenuButton = MenuButton.new()
	button.flat = false
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var default_text: String = str(default_value).strip_edges()
	# A mask written as a name or a call has no layers to tick: it stays the text it is.
	if not default_text.is_empty() and not default_text.is_valid_int():
		return load(TYPED_SLOT).field_for(self, key, default_value, TYPE_INT, [])
	var mask: int = default_text.to_int() if default_text.is_valid_int() else 1
	button.set_meta("physics_mask", mask)
	var popup: PopupMenu = button.get_popup()
	popup.hide_on_checkable_item_selection = false
	for layer_index: int in 32:
		var layer_name: String = EventForgePhysicsLayers.name_of(layer_index + 1, dimension)
		if layer_index >= 8 and layer_name.is_empty() and not ((mask >> layer_index) & 1):
			continue
		var label: String = ("Layer %d" % (layer_index + 1)) if layer_name.is_empty() else ("%d  %s" % [layer_index + 1, layer_name])
		popup.add_check_item(label, layer_index)
		popup.set_item_checked(popup.item_count - 1, bool((mask >> layer_index) & 1))
	popup.index_pressed.connect(func(index: int) -> void:
		popup.set_item_checked(index, not popup.is_item_checked(index))
		var value: int = 0
		for item_index: int in popup.item_count:
			if popup.is_item_checked(item_index):
				value |= 1 << popup.get_item_id(item_index)
		button.set_meta("physics_mask", value)
		button.text = _named_layer_summary(value, dimension))
	button.text = _named_layer_summary(mask, dimension)
	_fields[key] = button
	return button


## Human-readable readback of a mask: named layers by name, anonymous ones by number.
func _named_layer_summary(mask: int, dimension: String) -> String:
	if mask == 0:
		return "No layers"
	var parts: PackedStringArray = PackedStringArray()
	for layer_index: int in 32:
		if (mask >> layer_index) & 1:
			parts.append(EventForgePhysicsLayers.words_for(layer_index + 1, dimension))
	var summary: String = ", ".join(parts)
	return summary if summary.length() <= 42 else summary.left(39) + "..."


## The NAMED-LAYER picker: one layer, by the name the project gave it. The mask picker beside it
## answers "which layers", this one answers "which layer", and the difference is the whole reason
## both exist - a row that says "Collide with Enemies" takes one layer, and a tick list of thirty-two
## would make a reader choose one of them anyway.
##
## The value submitted is the plain layer NUMBER, because that is what the engine's own
## `set_collision_mask_value` takes and what the emitted line must carry. The button reads that
## number back as the name, so the field and the row say the same word.
##
## AND THE DOOR: a layer the project never named shows as its number with a name field beside it, so
## the moment you notice the layer has no name is the moment you can give it one - written to
## Project Settings through the editor's own undo, with the before and after said back on the strip.
## The door disappears the instant the picked layer has a name, because then there is nothing to do.
##
## AND THE VALUE THE ROW ALREADY HAS IS NEVER THROWN AWAY. A layer can be an EXPRESSION - a constant,
## a variable, a call that works one out - and both halves of the reading preserve it: the lift keeps
## `set_collision_mask_value(wall_layer, true)` as `wall_layer`, and the row's sentence says
## `wall_layer` back. So the field holds it too, shows it as itself, and hands it back untouched;
## opening a row and pressing OK must not silently rewrite somebody's code to layer 1. Picking a
## layer from the list is what replaces it, because that is somebody choosing.
func _create_single_layer_field(key: String, default_value: Variant, dimension: String) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var default_text: String = str(default_value).strip_edges()
	var written_as_expression: bool = not default_text.is_empty() and not default_text.is_valid_int()
	var picked: int = default_text.to_int() if default_text.is_valid_int() else 1
	var button: MenuButton = MenuButton.new()
	button.flat = false
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta("physics_layer_number", picked)
	button.set_meta("physics_layer_expression", default_text if written_as_expression else "")
	button.set_meta("physics_layer_dimension", dimension)
	var name_edit: LineEdit = LineEdit.new()
	name_edit.custom_minimum_size = Vector2(EventSheetPalette.scaled(140), 0.0)
	var name_button: Button = Button.new()
	name_button.text = EventSheetL10n.translate("Name it…")
	name_button.tooltip_text = EventSheetL10n.translate(
		"Give this layer a name in Project Settings ▸ Layer Names, so every row about it can say it.")
	var refresh_door: Callable = func() -> void:
		var number: int = int(button.get_meta("physics_layer_number"))
		# An expression names no one layer, so there is no layer to name: the door is only offered
		# once the row points at a number the write could land on.
		var unnamed: bool = str(button.get_meta("physics_layer_expression", "")).is_empty() \
			and EventForgePhysicsLayers.name_of(number, dimension).is_empty()
		name_edit.placeholder_text = EventSheetL10n.translate("Name for layer %d") % number
		name_edit.visible = unnamed
		name_button.visible = unnamed
	_fill_layer_menu(button, dimension, picked)
	button.get_popup().index_pressed.connect(func(index: int) -> void:
		var number: int = button.get_popup().get_item_id(index)
		button.set_meta("physics_layer_number", number)
		button.set_meta("physics_layer_expression", "")
		_fill_layer_menu(button, dimension, number)
		button.text = EventForgePhysicsLayers.words_for(number, dimension)
		refresh_door.call())
	name_button.pressed.connect(func() -> void:
		_name_physics_layer(button, name_edit, dimension)
		_fill_layer_menu(button, dimension, int(button.get_meta("physics_layer_number")))
		button.text = EventForgePhysicsLayers.words_for(
			int(button.get_meta("physics_layer_number")), dimension)
		refresh_door.call())
	button.text = default_text if written_as_expression \
		else EventForgePhysicsLayers.words_for(picked, dimension)
	refresh_door.call()
	row.add_child(button)
	row.add_child(name_edit)
	row.add_child(name_button)
	_fields[key] = button
	return row


## The picker's own list, rebuilt from the project every time it could have changed. Radio checks
## rather than tick boxes: this field holds one layer, and the widget should say so before it is
## opened. A named layer reads by its name with its number beside it, an unnamed one reads as the
## number alone, and the layer the row already points at is always listed even past the eighth.
func _fill_layer_menu(button: MenuButton, dimension: String, picked: int) -> void:
	var popup: PopupMenu = button.get_popup()
	popup.clear()
	for layer: Dictionary in EventForgePhysicsLayers.listed_layers(dimension, picked):
		var number: int = int(layer["number"])
		var label: String = "%d  %s" % [number, str(layer["name"])] if bool(layer["named"]) \
			else "%s %d" % [EventSheetL10n.translate("Layer"), number]
		popup.add_radio_check_item(label, number)
		popup.set_item_checked(popup.item_count - 1, number == picked)


## Names the picked layer, and says what changed. Refuses an empty name and refuses to rename a layer
## that already has one - renaming moves every row pointing at it, which is a decision for Project
## Settings and not a side effect of authoring one row.
##
## The write goes through the editor's own undo when there is an editor around, so the single Ctrl+Z
## that takes back the row also takes back the name it wrote. Outside the editor (a test, a headless
## run) it is the plain write, which is the same file with no history to put it in.
func _name_physics_layer(button: MenuButton, name_edit: LineEdit, dimension: String) -> void:
	var number: int = int(button.get_meta("physics_layer_number"))
	var wanted: String = name_edit.text.strip_edges()
	var heading: String = EventSheetL10n.translate("Layer Names")
	if wanted.is_empty():
		_say_under(heading, EventSheetL10n.translate("Type the layer's name first, then Name it…"))
		return
	var taken: int = EventForgePhysicsLayers.number_of(wanted, dimension)
	if taken > 0:
		_say_under(heading, EventSheetL10n.translate("\"%s\" is already layer %d.") % [wanted, taken])
		return
	if not _write_layer_name(number, dimension, wanted):
		_say_under(heading, EventSheetL10n.translate("Layer %d could not be named.") % number)
		return
	name_edit.text = ""
	# The receipt every door in this family says its write in: the line as it was, the line as it now
	# is, and the setting that was really written named in both halves.
	_say_under(heading, EventSheetL10n.translate("%s. Undo puts the number back.")
		% EventForgePhysicsLayers.receipt(number, dimension, wanted))


## The write itself, undoable where there is an editor to undo it in.
func _write_layer_name(number: int, dimension: String, wanted: String) -> bool:
	var undo: Object = _undo_manager()
	if undo == null:
		return EventForgePhysicsLayers.name_layer(number, dimension, wanted)
	load("res://addons/eventforge/editor/undo_steps.gd").open_written_step(undo, EventSheetL10n.translate("Name physics layer"))
	undo.call("add_do_method", EventForgePhysicsLayers, "name_layer", number, dimension, wanted)
	undo.call("add_undo_method", EventForgePhysicsLayers, "unname_layer", number, dimension)
	undo.call("commit_action")
	return not EventForgePhysicsLayers.name_of(number, dimension).is_empty()


## The editor's undo history, or null when there is no editor to join.
func _undo_manager() -> Object:
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return null
	return EditorInterface.get_editor_undo_redo()


## hint may carry a required base type ("variable_reference:Array") - the dropdown then
## offers only variables of that container type (Variant/untyped always qualify).
## Reflection pickers for the Helper ACEs' method/property params: an editable suggest-combo
## of the sheet host class's members (reflected from ClassDB), so Call Method / Set Property
## become pick-don't-type. Editable, so an expert can still type a member reflection misses.
## The method list is the TARGET's, not this sheet's: the row says which object it is aimed at, and
## the answer to "what can I call on it" is that object's own script - every method it declares, with
## the arguments as written and the `##` comment above the declaration as its description. A target
## nothing in the project answers to (an expression worked out at run time) falls back to the sheet's
## own class, and the field stays editable either way, so a name reflection cannot see is still
## typeable. That is what keeps the frozen typed-string row usable for genuinely dynamic names.
func _create_method_reference_field(key: String, default_value: Variant) -> Control:
	var members: Array[Dictionary] = EventSheetScriptMembers.methods_for(_lint_sheet(),
		_opening_value("target", "self"))
	if members.is_empty():
		return _create_autocomplete_field(key, reflected_members(_host_class_for_context(), "method"), default_value)
	var names: PackedStringArray = PackedStringArray()
	var described: Dictionary = {}
	for member: Dictionary in members:
		names.append(str(member["name"]))
		described[str(member["name"])] = EventSheetScriptMembers.detail_of(member)
	var row: Control = _create_autocomplete_field(key, Array(names), default_value,
		func(name: String) -> String: return str(described.get(name, "")))
	var edit: LineEdit = _fields.get(key) as LineEdit
	if edit != null:
		var heading: String = EventSheetL10n.translate("no such method")
		var body: String = EventSheetL10n.translate("This object has no method called %s. It may be renamed, or reached some other way - pick the one you meant.")
		edit.text_changed.connect(func(_typed: String) -> void: _validate_named_field(edit, names, heading, body))
		_validate_named_field(edit, names, heading, body)
	return row


## Amber when the row names something the project no longer has - a method after a rename, an
## animation after a retitle. Which it IS, the caller says in its own words; the RULE is the same
## everywhere, which is why there is one of these. A WARNING and not an error on purpose: the name
## may be reached some other way, and refusing to save somebody's row over a guess would be worse
## than saying so. The nearest name is offered as the fix, which is nearly always the rename.
func _validate_named_field(edit: LineEdit, known: PackedStringArray, heading: String,
		body_format: String) -> bool:
	var typed: String = edit.text.strip_edges()
	# An expression rather than a plain name (a variable holding one, a call, a name joined at run
	# time) is not this check's business - it cannot be looked up, and a warning about it would be
	# noise on every row using one.
	if typed.is_empty() or known.has(typed) or not _is_plain_identifier(typed):
		edit.remove_theme_color_override("font_color")
		_record_expression_note(edit, "", "", "", "", "")
		return false
	edit.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_WARNING))
	_record_expression_note(edit, EventSheetParamFieldFactory.LEVEL_WARNING, heading,
		body_format % typed, "", closest_of(typed, known))
	return true


## A name this dialog can look up: a bare identifier, or one written as the string literal every
## animation row takes (`"walk"`, `&"walk"`). Anything else is an expression.
static func _is_plain_identifier(text: String) -> bool:
	return RegEx.create_from_string("^(&?\"[A-Za-z_][A-Za-z0-9_]*\")|([A-Za-z_][A-Za-z0-9_]*)$").search(text) != null


## The nearest name in a list, within two edits - the same rule the unknown-identifier fix follows,
## over whatever list the caller has rather than over the sheet's own vocabulary.
static func closest_of(name: String, candidates: PackedStringArray) -> String:
	if name.length() < 2:
		return ""
	var best: String = ""
	var best_distance: int = 3
	for candidate: String in candidates:
		if candidate.is_empty() or candidate == name:
			continue
		var distance: int = EventSheetNameRescue.edit_distance(name.to_lower(), candidate.to_lower())
		if distance < best_distance:
			best_distance = distance
			best = candidate
	return best


func _create_property_reference_field(key: String, default_value: Variant) -> Control:
	return _create_autocomplete_field(key, reflected_members(_host_class_for_context(), "property"), default_value)


## The sheet's host class (or Node) - the default Call Method / Set Property target (`self`).
func _host_class_for_context() -> String:
	var sheet: EventSheetResource = _lint_sheet()
	return sheet.host_class if sheet != null and not sheet.host_class.strip_edges().is_empty() else "Node"


## Public method / property names declared on a class (reflected from ClassDB, sorted, no
## private `_`-prefixed members). Static + pure, so it is unit-testable without a dialog.
static func reflected_members(host_class: String, kind: String) -> Array:
	var names: Array = []
	if host_class.is_empty() or not ClassDB.class_exists(host_class):
		return names
	if kind == "property":
		for info: Dictionary in ClassDB.class_get_property_list(host_class):
			var member: String = str(info.get("name", ""))
			if not member.is_empty() and not member.begins_with("_") and not member.contains("/") and not names.has(member):
				names.append(member)
	else:
		for info: Dictionary in ClassDB.class_get_method_list(host_class):
			var member: String = str(info.get("name", ""))
			if not member.is_empty() and not member.begins_with("_") and not names.has(member):
				names.append(member)
	names.sort()
	return names


func _create_variable_reference_field(key: String, default_value: Variant, hint: String = VARIABLE_REFERENCE_HINT) -> Control:
	var required_type: String = hint.get_slice(":", 1) if hint.contains(":") else ""
	var offered_names: Array = []
	for candidate_name in _variable_names:
		if required_type.is_empty() or _variable_matches_type(str(candidate_name), required_type):
			offered_names.append(candidate_name)
	# An array field offers ANOTHER object's arrays after the sheet's own: `$Enemy.draw_pile`,
	# `%Deck.cards`, an Autoload's list. A stack or a queue is often one object's list handed to
	# another, and a row that could only name its own sheet's variables could not say so.
	if required_type.begins_with("Array"):
		for other: Dictionary in EventSheetScriptMembers.other_arrays(_lint_sheet()):
			var other_expression: String = str(other.get("expression", ""))
			if not other_expression.is_empty() and not offered_names.has(other_expression):
				offered_names.append(other_expression)
	# A row keeps the name it already writes: a parameter, a local, a member of something else
	# (`$"../HUD".position.x`). Editing it must neither swap its target for the first name in the
	# dropdown nor refuse to apply.
	var current: String = str(default_value).strip_edges()
	if not current.is_empty() and not offered_names.has(current) and (current.contains(".")
			or current.begins_with("$") or current.begins_with("%") or _row_holds_variable(key, current)):
		offered_names.append(current)
	if offered_names.is_empty():
		# No (matching) variables exist: surface a disabled placeholder and block apply.
		_apply_blocked = true
		if not current.is_empty() and not _missing_classes.has(required_type.replace("|", " / ")):
			_missing_classes.append(required_type.replace("|", " / "))
		var placeholder: LineEdit = LineEdit.new()
		# A hint, never the box's text: the line under the form would write the sentence as code.
		placeholder.placeholder_text = NO_VARIABLES_PLACEHOLDER if required_type.is_empty() \
			else "No %s variables - add one first" % required_type.replace("|", " or ")
		placeholder.editable = false
		# A row that already names something keeps the name.
		placeholder.text = current
		_fields[key] = placeholder
		if not _variable_adder.is_valid():
			return placeholder
		placeholder.set_meta("awaits_variable", true)
		placeholder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row: HBoxContainer = HBoxContainer.new()
		row.add_child(placeholder)
		var add_button: Button = Button.new()
		add_button.name = "NewVariableButton"
		add_button.text = EventSheetL10n.translate("New variable...")
		add_button.pressed.connect(func() -> void:
			var kinds: Dictionary = {"number": "int", "boolean": "bool"}
			var takes: String = str(EventSheetVariableOwners.VARIABLE_VERB_TAKES.get(_definition.id, ""))
			_variable_adder.call(current if current.is_valid_identifier() else "", required_type.get_slice("|", 0) if not required_type.is_empty() else str(kinds.get(takes, "int"))))
		row.add_child(add_button)
		return row
	var dropdown: OptionButton = OptionButton.new()
	for variable_name in offered_names:
		dropdown.add_item(variable_name)
		var index: int = dropdown.item_count - 1
		dropdown.set_item_metadata(index, variable_name)
		if variable_name == str(default_value):
			dropdown.select(index)
	if dropdown.selected < 0 and dropdown.item_count > 0:
		dropdown.select(0)
	if current.is_empty() and load(TYPED_SLOT).row_holds(self, key):
		load(TYPED_SLOT).hold_word(dropdown, default_value)
	_fields[key] = dropdown
	return dropdown


## Whether `current` is what the row being edited names in this field, rather than the default of a row
## being added. The Properties bar borrows this field without a form, and only for a row that is there.
func _row_holds_variable(key: String, current: String) -> bool:
	if _form == null:
		return true
	if not _opening_values.has(key) or not (_is_reedit_flow() or str(_context.get("mode", "")) == "batch_edit_params"):
		return false
	# Another row chosen in the place of this one takes a sheet variable only when it can work on it.
	var edited: ACEDefinition = _context.get("definition") as ACEDefinition
	return edited == null or edited.id == _definition.id or not _variable_names.has(current)


## True when the sheet variable's declared type starts with `required` (so "Array" also
## matches "Array[int]"); untyped/Variant variables always qualify.
func _variable_matches_type(variable_name: String, required: String) -> bool:
	var sheet: EventSheetResource = _lint_sheet()
	if sheet == null:
		return true
	var type_name: String = ""
	var written: String = ""
	if sheet.variables.has(variable_name):
		type_name = str((sheet.variables[variable_name] as Dictionary).get("type", ""))
		written = str((sheet.variables[variable_name] as Dictionary).get("default", ""))
	for entry in sheet.events:
		if entry is LocalVariable and (entry as LocalVariable).name == variable_name:
			type_name = (entry as LocalVariable).type_name
			written = str((entry as LocalVariable).default_value)
	# A global is not declared here: its kind is what its own script says.
	for global_entry: Dictionary in _variable_entries:
		if str(global_entry.get("insert_text", "")) == variable_name and variable_name.contains("."):
			type_name = str(global_entry.get("type_name", ""))
	# A physics query or result is one class and nothing else: an untyped number must not be offered for it.
	if required.begins_with("Physics"):
		return load(TYPED_SLOT).holds_class(type_name, written, required)
	if type_name.is_empty() or type_name == "Variant":
		return true
	return type_name.begins_with(required)


## Event-sheet-style object-signal picker: a dropdown of the host class's signals plus signals
## declared in the sheet's GDScript blocks (raw names - OnSignal connects them directly).
## The current value is always offered (custom names persist).
## quoted=true stores values as "name" string literals (Emit Signal's template wraps
## them in &{...}); false stores raw names (On Signal connects them directly).
func _create_signal_reference_field(key: String, default_value: Variant, quoted: bool = false) -> Control:
	var options: Array[String] = _signal_options()
	var written: String = str(default_value).strip_edges()
	# A variable or a &"name" in a quoted slot is shown as written: it is not a name to quote again.
	var current: String = written
	if quoted and written == format_quoted_literal(written.trim_prefix("\"").trim_suffix("\"")):
		current = written.trim_prefix("\"").trim_suffix("\"")
	if not current.is_empty() and not options.has(current):
		options.insert(0, current)
	if options.is_empty():
		var fallback: LineEdit = LineEdit.new()
		fallback.text = current
		fallback.placeholder_text = "signal name"
		_fields[key] = fallback
		return fallback
	var dropdown: OptionButton = OptionButton.new()
	for signal_name in options:
		dropdown.add_item(signal_name)
		var index: int = dropdown.item_count - 1
		dropdown.set_item_metadata(index, format_quoted_literal(signal_name) if quoted else signal_name)
		if signal_name == current:
			dropdown.set_item_metadata(index, str(default_value))
			dropdown.select(index)
	if current.is_empty() and load(TYPED_SLOT).row_holds(self, key):
		load(TYPED_SLOT).hold_word(dropdown, str(default_value))
	_fields[key] = dropdown
	return dropdown


## Host-class signals (ClassDB) + `signal x` declarations in the sheet's class-level
## GDScript blocks, sorted and deduplicated.
##
## A row that names a SOURCE asks that object instead: Connect Signal aimed at `$Hurtbox` wants the
## signals `$Hurtbox` has, not the ones this sheet has, and offering the wrong list is how a typed
## string ends up naming a signal nothing emits.
func _signal_options() -> Array[String]:
	var names: Array[String] = []
	var sheet: EventSheetResource = _lint_sheet()
	if sheet == null:
		return names
	var source: String = _opening_value("source", _opening_value("target"))
	if not source.is_empty() and source != "self":
		for member: Dictionary in EventSheetScriptMembers.signals_for(sheet, source):
			var offered: String = str(member["name"])
			if not names.has(offered):
				names.append(offered)
		if not names.is_empty():
			names.sort()
			return names
	for entry in sheet.events:
		if entry is SignalRow and (entry as SignalRow).enabled:
			var row_signal: String = (entry as SignalRow).signal_name
			if not row_signal.is_empty() and not names.has(row_signal):
				names.append(row_signal)
		if entry is RawCodeRow:
			for line in (entry as RawCodeRow).code.split("\n"):
				if line.begins_with("signal "):
					var declared: String = line.trim_prefix("signal ").strip_edges()
					declared = declared.get_slice("(", 0).strip_edges()
					if not declared.is_empty() and not names.has(declared):
						names.append(declared)
	if ClassDB.class_exists(sheet.host_class):
		for signal_info in ClassDB.class_get_signal_list(sheet.host_class):
			var signal_name: String = str(signal_info.get("name", ""))
			if not signal_name.is_empty() and not names.has(signal_name):
				names.append(signal_name)
	names.sort()
	return names


## Sheet-enum-driven dropdown (hint "enum:State"): options are the enum's members as
## State.MEMBER values - the Combo backed by a real enum.
func _create_enum_reference_field(key: String, default_value: Variant, enum_name: String) -> Control:
	var sheet: EventSheetResource = _lint_sheet()
	var member_options: Array = []
	if sheet != null:
		for entry in sheet.events:
			if entry is EnumRow and (entry as EnumRow).enum_name == enum_name and (entry as EnumRow).enabled:
				for member: String in (entry as EnumRow).members:
					var member_name: String = member.get_slice("=", 0).strip_edges()
					member_options.append({"key": "%s.%s" % [enum_name, member_name], "label": member_name})
	if member_options.is_empty():
		var fallback: LineEdit = LineEdit.new()
		fallback.text = str(default_value)
		fallback.placeholder_text = "%s.MEMBER (enum not found in this sheet)" % enum_name
		_fields[key] = fallback
		return fallback
	return EventSheetPopupUI.code_noted_option(_create_options_field(key, member_options, default_value))


## Color param (hint "color" or a Color-typed param): Godot's own colour button BESIDE a text field, both
## editing one value. The button is the Inspector's Color editor; the field keeps what was typed - a hex, a
## name, a Color call, or any expression that gives a Color - so OK writes the field byte for byte, and only
## a pick through the button re-writes it (in the form the field already holds, EventSheetColourValue). A value
## only the running game knows (a variable, a node's colour) hatches the button: no colour until it runs. Text
## that is not a colour at all is said so under the field, in amber, with the forms it takes.
##
## The picker opens on the SAVED SHELF - the colours this project has already used, kept by the same
## store the canvas's inline swatch picker keeps them in. A team colour picked on a row is on the
## shelf of every colour field afterwards, which is the whole point of a shelf.
func _create_color_field(key: String, default_value: Variant) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	var picker: ColorPickerButton = ColorPickerButton.new()
	picker.custom_minimum_size = Vector2(56.0, 0.0)
	picker.edit_alpha = true
	row.add_child(picker)
	var edit: LineEdit = LineEdit.new()
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.text = str(default_value)
	edit.set_meta("colour_slot", true)
	row.add_child(edit)
	var note: Label = Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(320.0, 0.0)
	note.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_WARNING))
	note.visible = false
	column.add_child(note)
	picker.draw.connect(func() -> void:
		if picker.has_meta("hatched"):
			var rect: Rect2 = Rect2(Vector2(3.0, 3.0), picker.size - Vector2(6.0, 6.0))
			var step: float = 6.0
			var offset: float = 0.0
			while offset < rect.size.x + rect.size.y:
				var from := Vector2(rect.position.x + minf(offset, rect.size.x), rect.position.y + maxf(offset - rect.size.x, 0.0))
				var to := Vector2(rect.position.x + maxf(offset - rect.size.y, 0.0), rect.position.y + minf(offset, rect.size.y))
				picker.draw_line(from, to, Color(0.55, 0.55, 0.55, 0.9), 1.0)
				offset += step)
	var sync: Callable = func(_ignored: Variant = null) -> void:
		var text: String = edit.text.strip_edges()
		var kind: String = EventSheetColourValue.classify(text)
		var info: Dictionary = EventSheetColourValue.parse(text)
		if kind == EventSheetColourValue.KIND_COLOUR:
			picker.color = info["color"]
			picker.remove_meta("hatched")
		else:
			picker.set_meta("hatched", true)
			picker.color = Color(0.0, 0.0, 0.0, 0.0)
		picker.queue_redraw()
		var wrong: bool = kind == EventSheetColourValue.KIND_WRONG
		note.visible = wrong
		note.text = EventSheetColourValue.accepted_forms_note() if wrong else ""
		if wrong:
			edit.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_WARNING))
		else:
			edit.remove_theme_color_override("font_color")
		if kind == EventSheetColourValue.KIND_RUNTIME:
			picker.tooltip_text = EventSheetL10n.translate("Worked out while the game runs. Picking a colour replaces this expression with a constant.")
		elif kind == EventSheetColourValue.KIND_COLOUR and bool(info.get("folded", false)):
			picker.tooltip_text = EventSheetL10n.translate("Worked out from constants: %s. Picking replaces the expression with Color(\"#...\").") % EventSheetColourValue.hex_text(info["color"], false)
		else:
			picker.tooltip_text = ""
	sync.call()
	edit.text_changed.connect(sync)
	picker.color_changed.connect(func(color: Color) -> void:
		var written: Dictionary = EventSheetColourValue.write_back(edit.text, color, true)
		edit.text = str(written["text"])
		edit.text_changed.emit(edit.text))
	var shelf: ColorPicker = picker.get_picker()
	if shelf != null:
		for saved: Color in EventSheetColorPresets.all():
			shelf.add_preset(saved)
		shelf.preset_added.connect(func(color: Color) -> void: EventSheetColorPresets.add(color))
		shelf.preset_removed.connect(func(color: Color) -> void: EventSheetColorPresets.remove(color))
	_fields[key] = edit
	return column


## THE dial's value field: whichever editor the shader's own declaration asks for. The Inspector
## obeys those hints, and a dial that edits as a slider there edits as a slider here - so a reader
## meets one shader in two places rather than two different-looking things.
##
## The declaration is found through the row's own siblings: the "On node" says which node, the node's
## material says which shader, and the shader says what this dial is. Any link of that missing, or a
## value the derived editor could not hold without changing it (an expression in a slider's slot),
## leaves the ordinary value field - which is the field this parameter always had.
func _create_shader_dial_value_field(key: String, default_value: Variant) -> Control:
	var sheet: EventSheetResource = _lint_sheet()
	var uniform: Dictionary = {} if sheet == null else EventSheetSceneEffects.dial_declaration(
		str(sheet.external_source_path),
		_opening_value("target"),
		_opening_value(EventForgeEffectDialACEs.DIAL_PARAM))
	# An unanswered field opens on what the SHADER starts the dial at, the way the Inspector opens on
	# a uniform's own default rather than on zero.
	var value: String = str(default_value).strip_edges()
	if value.is_empty():
		value = EventForgeShaderUniforms.gdscript_default(uniform)
	match EventForgeShaderUniforms.editor_kind(uniform):
		EventForgeShaderUniforms.EDITOR_COLOR:
			if value.is_empty() or EventForgeLiftGrammar.value_of(value) is Color:
				return _create_color_field(key, value)
		EventForgeShaderUniforms.EDITOR_TEXTURE:
			if value.is_empty() or not texture_literal_path(value).is_empty():
				return _create_dial_texture_field(key, value)
		EventForgeShaderUniforms.EDITOR_TOGGLE:
			if value in ["", "true", "false"]:
				var toggle: CheckBox = CheckBox.new()
				toggle.button_pressed = value == "true"
				_fields[key] = toggle
				return toggle
		EventForgeShaderUniforms.EDITOR_VECTOR:
			var parts: PackedStringArray = vector_literal_parts(value)
			if not parts.is_empty():
				return _create_vector_field(key, parts)
		EventForgeShaderUniforms.EDITOR_SLIDER:
			if value.is_empty() or value.is_valid_float():
				return _create_dial_slider_field(key, value, uniform)
		EventForgeShaderUniforms.EDITOR_STEPPER, EventForgeShaderUniforms.EDITOR_NUMBER:
			if value.is_empty() or value.is_valid_float():
				return _create_dial_number_field(key, value, uniform)
	return _create_expression_field(key, value)


## A dial with ends: the slider the shader asked for, and the number beside it for a reader who knows
## the value they want. Both drive the same SpinBox, which is what the row ships, so dragging and
## typing are one answer rather than two fields that can disagree.
func _create_dial_slider_field(key: String, value: String, uniform: Dictionary) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var spin: SpinBox = _dial_spin_box(value, uniform)
	var slider: HSlider = HSlider.new()
	spin.share(slider)
	load(TYPED_SLOT).step_when_moved(spin, slider)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(140.0, 0.0)
	row.add_child(slider)
	row.add_child(spin)
	_keep_held(spin, _form_values.get(key, ""))
	_fields[key] = spin
	return row


## A dial with no slider to it: a whole-number stepper, or a plain number box. The same widget the
## Inspector gives an `int` and a `float` uniform, and the same one this dialog has always given a
## number-typed parameter - reached here from the shader's declaration instead of from the parameter's
## own declared type, because the parameter is a String and the shader is what knows better.
func _create_dial_number_field(key: String, value: String, uniform: Dictionary) -> Control:
	var spin: SpinBox = _dial_spin_box(value, uniform)
	_keep_held(spin, _form_values.get(key, ""))
	_fields[key] = spin
	return spin


## A box that stays a tick or a number gives the row's own value back until it is moved.
func _keep_held(box: Control, held: Variant) -> void:
	if not str(held).strip_edges().is_empty():
		load(TYPED_SLOT).keep(box, held)


## The number box behind both, with the ends and the step the shader wrote. A dial with no ends can
## still be typed past them - `allow_greater`/`allow_lesser` - because a uniform without `hint_range`
## has no ends to enforce and Godot itself does not clamp one.
func _dial_spin_box(value: String, uniform: Dictionary) -> SpinBox:
	var ends: Dictionary = uniform.get("range", {})
	var whole: bool = str(uniform.get("type", "")) == EventForgeShaderUniforms.TYPE_INT
	var spin: SpinBox = SpinBox.new()
	spin.allow_greater = ends.is_empty()
	spin.allow_lesser = ends.is_empty()
	if not ends.is_empty():
		spin.min_value = float(ends["from"])
		spin.max_value = float(ends["to"])
	else:
		spin.min_value = -999999.0
		spin.max_value = 999999.0
	# A value outside the ends, or between two steps, is shown as the row holds it rather than rounded to fit.
	if value.is_valid_float() and not ends.is_empty():
		spin.allow_greater = value.to_float() > spin.max_value
		spin.allow_lesser = value.to_float() < spin.min_value
	# An unanswered dial with ends opens at the bottom of them; one without ends opens at zero, never
	# at the bottom of a range that only exists to stop the box refusing what somebody types.
	var opens_on: float = value.to_float() if value.is_valid_float() else clampf(0.0, spin.min_value, spin.max_value)
	if whole:
		spin.value = opens_on
	else:
		load(TYPED_SLOT).number_box(spin, maxf(float(ends.get("step", 0.0)), 0.001), opens_on)
	spin.custom_minimum_size = Vector2(96.0, 0.0)
	return spin


## A PICTURE parameter - the sky's panorama, a surface's texture, a colour-grade table. The same
## widget the shader dials use, with `blank_literal` the one difference: a shader dial with no
## picture ships nothing (the dial is simply not set), while a row writing `x = {value}` needs a
## value to write, and for a picture that value is `null`.
## The type a row makes a node of: the class name in a box that completes while it is typed, and a
## Choose button that opens Godot's own Create New Node window. The box is the value, so a name can
## always be typed; the window is there for the reader who would rather look at the list. Outside the
## editor there is no such window, and the field is the box alone.
func _create_node_type_field(key: String, default_value: Variant) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var type_edit: LineEdit = LineEdit.new()
	type_edit.text = str(default_value)
	type_edit.placeholder_text = EventSheetL10n.translate("A node type, or a script class")
	type_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _dialog is AcceptDialog:
		(_dialog as AcceptDialog).register_text_enter(type_edit)
	_attach_completions(type_edit, EventSheetCompletions.FIELD_CLASS)
	_fields[key] = type_edit
	row.add_child(type_edit)
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var choose: Button = Button.new()
		choose.text = EventSheetL10n.translate("Choose…")
		choose.icon = editor_icon_named("Node")
		choose.pressed.connect(_open_create_node_window.bind(type_edit))
		row.add_child(choose)
	return row


## Godot's Create New Node window, started on what the box holds. What it hands back is a built-in
## type's name, or the path of a script; a script goes into the box as its class_name, because the row
## writes the type into code (`Type.new()`) and a path is not a type.
func _open_create_node_window(type_edit: LineEdit) -> void:
	var editor: Object = Engine.get_singleton("EditorInterface")
	# Two exclusive windows cannot share one parent, and this dialog is exclusive: Godot refuses the
	# second and the Create New Node window comes up unable to take a click. So this dialog steps
	# aside for as long as the other is open and takes its exclusivity back when that closes.
	var window: Window = _dialog as Window
	var was_exclusive: bool = window != null and window.exclusive
	if was_exclusive:
		window.exclusive = false
	editor.popup_create_dialog(func(chosen: Variant) -> void: _on_node_type_chosen(type_edit, str(chosen)),
		&"Node", type_edit.text.strip_edges(), EventSheetL10n.translate("Choose a node type"), [])
	if not was_exclusive or not window.is_inside_tree():
		return
	for create_window: Node in window.get_tree().root.find_children("*", "CreateDialog", true, false):
		var create: Window = create_window as Window
		if create != null and create.visible:
			create.visibility_changed.connect(func() -> void:
				if not create.visible and is_instance_valid(window):
					window.set_deferred("exclusive", true), CONNECT_ONE_SHOT)


func _on_node_type_chosen(type_edit: LineEdit, chosen: String) -> void:
	var picked: String = node_type_from_pick(chosen)
	if is_instance_valid(type_edit) and not picked.is_empty():
		type_edit.text = picked


## The type name a Create New Node pick stands for: a built-in type is itself, a script is its
## class_name. A script with no class_name has no name to write, so the box keeps what it held.
static func node_type_from_pick(chosen: String) -> String:
	if not chosen.begins_with("res://"):
		return chosen
	var script: Script = load(chosen) as Script
	return str(script.get_global_name()) if script != null else ""


func _create_texture_path_field(key: String, default_value: Variant) -> Control:
	return _create_dial_texture_field(key, str(default_value), "null")


## A dial the shader declares as a texture: the file, picked the way every other file field in this
## dialog is picked, and shipped as the `preload` the emitted line needs.
func _create_dial_texture_field(key: String, value: String, blank_literal: String = "") -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var shipped: LineEdit = LineEdit.new()
	shipped.text = value
	shipped.visible = false
	var typed: LineEdit = LineEdit.new()
	typed.text = texture_literal_path(value)
	typed.placeholder_text = "res://…"
	typed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	typed.text_changed.connect(func(written: String) -> void:
		shipped.text = texture_literal(written, blank_literal))
	# Dropped from the FileSystem dock, a file arrives as the quoted literal every other field here
	# wants; this field shows the bare path, and `texture_literal` takes the quotes off either way.
	typed.set_drag_forwarding(Callable(), _can_drop_on_expression,
		func(_position: Vector2, data: Variant) -> void:
			var dropped: String = drop_data_to_expression(data, _lint_sheet())
			if not dropped.is_empty():
				typed.text = dropped.strip_edges().trim_prefix("\"").trim_suffix("\"")
				typed.text_changed.emit(typed.text))
	if _dialog is AcceptDialog:
		(_dialog as AcceptDialog).register_text_enter(typed)
	var browse: Button = Button.new()
	_dress_browse(browse)
	# Filtered to the image formats Godot imports as textures, so the list is the files that could
	# answer this field rather than every file there is.
	browse.pressed.connect(func() -> void: _browse_for_file(typed,
		PackedStringArray(["*.png", "*.jpg", "*.jpeg", "*.webp", "*.svg", "*.bmp", "*.tres"]),
		EventSheetL10n.translate("Textures"), Callable()))
	row.add_child(typed)
	row.add_child(browse)
	row.add_child(shipped)
	_fields[key] = shipped
	return row


## The GDScript one picture field ships - the file loaded where the row is written, which is what
## `set_shader_parameter` needs, what a `= {value}` row needs, and what a reader would have typed.
## An empty path ships `blank`, which a shader dial leaves as "" (the dial is simply not set) and a
## row that writes a property gives `null` (there is a slot, and nothing is in it).
static func texture_literal(path: String, blank: String = "") -> String:
	var trimmed: String = path.strip_edges().trim_prefix("\"").trim_suffix("\"").strip_edges()
	return blank if trimmed.is_empty() else "preload(\"%s\")" % trimmed


## That read back: the path inside a texture literal, or "" when the value is not one. `load` counts
## as well as `preload` - somebody who wrote the line by hand may well have used it, and the field
## should open on their file rather than refuse to recognise it.
static func texture_literal_path(literal: String) -> String:
	var trimmed: String = literal.strip_edges()
	for call_name: String in ["preload", "load"]:
		var opening: String = "%s(\"" % call_name
		if trimmed.begins_with(opening) and trimmed.ends_with("\")"):
			return trimmed.substr(opening.length(), trimmed.length() - opening.length() - 2)
	return ""


func _can_drop_on_expression(_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var kind: String = str((data as Dictionary).get("type", ""))
	return kind == "files" or kind == "nodes"


func _drop_on_expression(_position: Vector2, data: Variant, edit: CodeEdit) -> void:
	var snippet: String = drop_data_to_expression(data, _lint_sheet())
	if not snippet.is_empty():
		edit.insert_text_at_caret(snippet)


## Converts an editor drag payload to GDScript: FileSystem files become quoted res://
## paths; Scene-dock nodes become $Path references (relative to the edited scene root).
static func drop_data_to_expression(data: Variant, sheet: EventSheetResource = null) -> String:
	if not (data is Dictionary):
		return ""
	var payload: Dictionary = data as Dictionary
	match str(payload.get("type", "")):
		"files":
			var files: Array = payload.get("files", [])
			return format_quoted_literal(str(files[0])) if not files.is_empty() else ""
		"nodes":
			var nodes: Array = payload.get("nodes", [])
			if nodes.is_empty():
				return ""
			var node_path: String = str(nodes[0])
			var relative: String = node_path.get_file()
			var scene_root: Node = null
			if Engine.is_editor_hint():
				scene_root = EditorInterface.get_edited_scene_root()
				if scene_root != null:
					var root_prefix: String = str(scene_root.get_path())
					if node_path.begins_with(root_prefix + "/"):
						relative = node_path.trim_prefix(root_prefix + "/")
					var away: String = EventSheetNodeReference.reference_from_script(scene_root, sheet,
						scene_root.get_node_or_null(NodePath(node_path)))
					if not away.is_empty():
						return away
			# Prefer a scene-unique %Name (collapses a deep $A/B/C/D path to %D, reparent-proof) when the
			# dragged node carries one - the same flat handle the node picker hands back; else the $path.
			return _best_node_reference(scene_root, relative)
	return ""


## $Name for identifier-safe paths, $"Path/To Node" otherwise.
static func _node_reference(relative_path: String) -> String:
	var identifier_regex: RegEx = RegEx.new()
	if identifier_regex.compile("^[A-Za-z_][A-Za-z0-9_]*$") == OK and identifier_regex.search(relative_path) != null:
		return "$%s" % relative_path
	return "$\"%s\"" % relative_path


## The shortest robust reference for a picked node - Godot's answer to deep, node-heavy objects. When the
## node carries a scene-unique name (owner-scoped to this scene), returns "%Name": a flat handle that
## collapses a deep $A/B/C/D path to %D AND survives the node being moved in the tree. Otherwise falls back
## to the relative $path. Experienced Godot users mark key deep nodes unique for exactly this - so picking
## one should hand back the % shortcut, not the brittle path.
## `relative_path` is counted from the scene root; the reference handed back is counted from the node that
## runs `sheet`'s script.
static func _best_node_reference(scene_root: Node, relative_path: String, sheet: EventSheetResource = null) -> String:
	var away: String = EventSheetNodeReference.reference_to_path(scene_root, sheet, relative_path)
	if not away.is_empty():
		return away
	if scene_root != null and not relative_path.is_empty() and relative_path != ".":
		var node: Node = scene_root.get_node_or_null(NodePath(relative_path))
		if node != null and node.unique_name_in_owner and (node.owner == scene_root or node == scene_root):
			return EventSheetNodeReference.percent(str(node.name))
	return _node_reference(relative_path)


## Audio params: a path field plus a ▶ button that previews the sound in the editor
## (loads the stream into a throwaway player under the dialog; ■ stops it).
## Shared scaffold for path-style fields (audio/scene/…): container + expanding
## LineEdit with FileSystem drag-drop, Enter-applies, and _fields registration.
## Returns {"container": HBoxContainer, "edit": LineEdit}; callers add their button.
func _build_path_field_base(key: String, default_value: Variant) -> Dictionary:
	var container: HBoxContainer = HBoxContainer.new()
	var path_edit: LineEdit = LineEdit.new()
	path_edit.text = str(default_value)
	path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.add_child(path_edit)
	path_edit.set_drag_forwarding(Callable(), _can_drop_on_expression, _drop_on_line_edit.bind(path_edit))
	if _dialog is AcceptDialog:
		(_dialog as AcceptDialog).register_text_enter(path_edit)
	# Browse is for finding a file; this is for the reader who knows roughly where it lives. The
	# hint says which resource type the field takes, so a scene field offers scenes and a sound
	# field offers sounds rather than every path in the project.
	_attach_completions(path_edit, _hint_of(key))
	_fields[key] = path_edit
	return {"container": container, "edit": path_edit}


## Rides the one completion popup on a field of this dialog, for whatever kind the parameter is.
## An empty kind attaches nothing, which is what leaves a parameter nobody can describe an ordinary
## typed field rather than one offering somebody else's list.
func _attach_completions(field: LineEdit, field_kind: String) -> void:
	if field == null or field_kind.strip_edges().is_empty():
		return
	EventSheetCompletionPopup.attach(field, field_kind, _lint_context_provider)


func _create_audio_path_field(key: String, default_value: Variant) -> Control:
	var base: Dictionary = _build_path_field_base(key, default_value)
	var container: HBoxContainer = base["container"]
	var path_edit: LineEdit = base["edit"]
	var preview: Button = Button.new()
	preview.text = "▶"
	preview.tooltip_text = "Preview this sound"
	preview.pressed.connect(func() -> void:
		if _preview_player != null and is_instance_valid(_preview_player):
			_preview_player.queue_free()
			_preview_player = null
			preview.text = "▶"
			return
		var resource_path: String = path_edit.text.strip_edges().trim_prefix("\"").trim_suffix("\"")
		var stream: Resource = load(resource_path) if ResourceLoader.exists(resource_path) else null
		if not (stream is AudioStream):
			preview.tooltip_text = "Not an audio file: %s" % resource_path
			return
		_preview_player = AudioStreamPlayer.new()
		_preview_player.stream = stream
		container.add_child(_preview_player)
		_preview_player.finished.connect(func() -> void:
			if _preview_player != null and is_instance_valid(_preview_player):
				_preview_player.queue_free()
				_preview_player = null
			preview.text = "▶"
		)
		_preview_player.play()
		preview.text = "■"
	)
	container.add_child(preview)
	return container

var _preview_player: AudioStreamPlayer = null


## A browse button as Godot draws one beside a path: the folder icon.
static func _dress_browse(browse: Button) -> void:
	browse.icon = editor_icon_named("Folder")
	if browse.icon == null:
		browse.text = EventSheetL10n.translate("Browse…")
	browse.tooltip_text = EventSheetL10n.translate("Browse…")


## Scene params: a path field plus a Browse… button (editor file dialog filtered to
## scenes); the chosen path inserts quoted, ready for load()/Instantiate Scene At.
func _create_scene_path_field(key: String, default_value: Variant) -> Control:
	var base: Dictionary = _build_path_field_base(key, default_value)
	var container: HBoxContainer = base["container"]
	var path_edit: LineEdit = base["edit"]
	var browse: Button = Button.new()
	_dress_browse(browse)
	browse.pressed.connect(func() -> void: _browse_for_file(path_edit, PackedStringArray(["*.tscn", "*.scn"]),
		EventSheetL10n.translate("Scenes"), Callable(ACEParamsDialog, "format_quoted_literal")))
	container.add_child(browse)
	return container


## The palette parameter: a path to a colour-palette data asset, with every colour SET that
## asset carries drawn SIDE BY SIDE underneath the field. Choosing a palette is a looking task -
## "Deuteranopia" is a word until the three colours it swaps in are on the screen next to the three
## it replaces - so the field shows the sets instead of describing them. Typing stays free (an
## expression or a variable belongs in this slot as much as a path does), and a value that names
## nothing readable on disk simply leaves the strip out, so the field degrades to a plain path box.
func _create_palette_field(key: String, default_value: Variant) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	var row: Control = _create_autocomplete_field(key, palette_asset_choices(), default_value)
	column.add_child(row)
	var edit: LineEdit = _fields.get(key) as LineEdit
	if edit == null:
		return column
	var browse: Button = Button.new()
	_dress_browse(browse)
	browse.pressed.connect(func() -> void: _browse_for_file(edit, PackedStringArray(["*.tres"]),
		EventSheetL10n.translate("Palette assets"), Callable(ACEParamsDialog, "format_quoted_literal")))
	row.add_child(browse)
	var swatches: HBoxContainer = HBoxContainer.new()
	swatches.add_theme_constant_override("separation", 12)
	swatches.tooltip_text = EventSheetL10n.translate(
		"Every colour set this palette asset carries, side by side.")
	column.add_child(swatches)
	edit.text_changed.connect(func(_new_text: String) -> void:
		fill_palette_swatches(swatches, edit.text))
	fill_palette_swatches(swatches, edit.text)
	return column


## Rebuilds the swatch strip for one typed value: one column per colour set, the set's name over it,
## and the role names down the left when the asset names them. Clears first, so retyping redraws
## rather than stacking. Static and container-in, so a headless test can hand it a plain HBox.
static func fill_palette_swatches(into: HBoxContainer, raw_value: String) -> void:
	for child: Node in into.get_children():
		into.remove_child(child)
		child.queue_free()
	var path: String = palette_path_of(raw_value)
	var sets: Array = palette_sets_at(path)
	into.visible = not sets.is_empty()
	if sets.is_empty():
		return
	var swatch_side: float = float(EventSheetPalette.scaled(18))
	var roles: PackedStringArray = palette_role_names_at(path)
	if not roles.is_empty():
		var role_column: VBoxContainer = VBoxContainer.new()
		role_column.add_theme_constant_override("separation", 2)
		var spacer: Control = Control.new()
		spacer.custom_minimum_size = Vector2(0.0, swatch_side)
		role_column.add_child(spacer)
		for role_name: String in roles:
			var role_label: Label = Label.new()
			role_label.text = role_name
			role_label.custom_minimum_size = Vector2(0.0, swatch_side)
			role_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			role_label.add_theme_font_size_override("font_size", EventSheetPalette.scaled(11))
			role_label.add_theme_color_override("font_color", EventSheetPopupUI.secondary_text_color())
			role_column.add_child(role_label)
		into.add_child(role_column)
	for entry: Variant in sets:
		var colour_set: Dictionary = entry
		var set_column: VBoxContainer = VBoxContainer.new()
		set_column.add_theme_constant_override("separation", 2)
		var set_label: Label = Label.new()
		set_label.text = str(colour_set.get("name", ""))
		set_label.custom_minimum_size = Vector2(0.0, swatch_side)
		set_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		set_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		set_label.add_theme_font_size_override("font_size", EventSheetPalette.scaled(11))
		set_column.add_child(set_label)
		var swatch_index: int = 0
		for colour: Color in (colour_set.get("colors", PackedColorArray()) as PackedColorArray):
			var swatch: ColorRect = ColorRect.new()
			swatch.color = colour
			swatch.custom_minimum_size = Vector2(swatch_side * 2.0, swatch_side)
			swatch.tooltip_text = ("#%s" % colour.to_html(false)) if swatch_index >= roles.size() \
				else "%s - #%s" % [roles[swatch_index], colour.to_html(false)]
			set_column.add_child(swatch)
			swatch_index += 1
		into.add_child(set_column)


## The asset path a typed palette value points at, or "" when the value is not a plain path at all
## (an expression, a variable, an empty field). Quotes come off, because the slot ships quoted; the
## test is the extension rather than a res:// prefix, so a palette kept beside a save file reads too.
static func palette_path_of(raw_value: String) -> String:
	var text: String = raw_value.strip_edges().trim_prefix("\"").trim_suffix("\"").strip_edges()
	return text if EventSheetDataTable.ASSET_EXTENSIONS.has(text.get_extension().to_lower()) else ""


## The colour SETS in one palette data asset, as [{name, colors}] in the asset's own order.
##
## The canonical shape is a ColorPaletteResource: `set_names` names the sets and `set_colors` holds
## one colour array per set. Any other asset whose exported fields are plainly colour arrays reads
## as a palette too, one set per field named after the field - a hand-rolled palette class from
## before this one existed still draws rather than showing nothing.
static func palette_sets_at(path: String) -> Array:
	var sets: Array = []
	if path.is_empty() or not ResourceLoader.exists(path):
		return sets
	var asset: Dictionary = EventSheetDataTable.asset_row(path)
	var values: Dictionary = asset.get("values", {}) if asset.get("values") is Dictionary else {}
	if values.is_empty():
		return sets
	var names: PackedStringArray = _palette_names_of(values.get("set_names"))
	var grouped: Variant = values.get("set_colors")
	if grouped is Array:
		var set_index: int = 0
		for entry: Variant in (grouped as Array):
			var colours: PackedColorArray = _palette_colors_of(entry)
			if not colours.is_empty():
				var set_name: String = names[set_index] if set_index < names.size() else str(set_index + 1)
				sets.append({"name": set_name, "colors": colours})
			set_index += 1
	if not sets.is_empty():
		return sets
	for column_entry: Variant in EventSheetDataTable.columns_at(path):
		var column: Dictionary = column_entry
		var field: String = str(column.get("name", ""))
		var field_colours: PackedColorArray = _palette_colors_of(values.get(field))
		if not field_colours.is_empty():
			sets.append({"name": str(column.get("words", field)), "colors": field_colours})
	return sets


## What each position in a set means, when the asset says so ("Danger", "Safe"). Empty is fine: the
## strip then draws the colours with no labels beside them rather than inventing names for them.
static func palette_role_names_at(path: String) -> PackedStringArray:
	if path.is_empty() or not ResourceLoader.exists(path):
		return PackedStringArray()
	var asset: Dictionary = EventSheetDataTable.asset_row(path)
	var values: Dictionary = asset.get("values", {}) if asset.get("values") is Dictionary else {}
	return _palette_names_of(values.get("role_names"))


static func _palette_names_of(value: Variant) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if value is PackedStringArray:
		return value as PackedStringArray
	if value is Array:
		for entry: Variant in (value as Array):
			names.append(str(entry))
	return names


static func _palette_colors_of(value: Variant) -> PackedColorArray:
	if value is PackedColorArray:
		return value as PackedColorArray
	var colours: PackedColorArray = PackedColorArray()
	if value is Array:
		for entry: Variant in (value as Array):
			if entry is Color:
				colours.append(entry as Color)
	return colours


## Every palette asset in the project, quoted the way the slot ships it. Read at dialog-open rather
## than baked into the descriptor, so an asset saved a minute ago is in the list. The plugin's own
## folders are skipped: a palette is the user's content, and walking addons/ would only cost time.
static func palette_asset_choices() -> Array:
	var choices: Array = []
	var pending: PackedStringArray = PackedStringArray(["res://"])
	while not pending.is_empty():
		var directory_path: String = pending[pending.size() - 1]
		pending.remove_at(pending.size() - 1)
		var directory: DirAccess = DirAccess.open(directory_path)
		if directory == null:
			continue
		for sub_directory: String in directory.get_directories():
			if not sub_directory.begins_with(".") and sub_directory != "addons":
				pending.append(directory_path.path_join(sub_directory))
		for file_name: String in directory.get_files():
			var bare: String = file_name.trim_suffix(".remap")
			if bare.get_extension().to_lower() != "tres":
				continue
			var full_path: String = directory_path.path_join(bare)
			if not palette_sets_at(full_path).is_empty():
				choices.append(format_quoted_literal(full_path))
	choices.sort()
	return choices

# ONE cached file browser for every Browse button in this dialog, parented to the persistent dialog:
# no per-press accumulation, and a form rebuild cannot kill it mid-interaction. Which files it offers and how the pick is written are per-press, so a palette
# field and a texture field share the window and not each other's answer.
var _file_browse_dialog: EditorFileDialog = null
var _file_browse_target: LineEdit = null
var _file_browse_format: Callable = Callable()


## Opens that browser over one field. `as_written` turns the picked path into whatever the field
## holds - a quoted literal for a palette, a bare path for a texture - so the one window serves both
## without either knowing about the other.
func _browse_for_file(path_edit: LineEdit, filters: PackedStringArray, filter_label: String,
		as_written: Callable) -> void:
	if not Engine.is_editor_hint():
		return
	if _file_browse_dialog == null:
		_file_browse_dialog = EditorFileDialog.new()
		_file_browse_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
		_file_browse_dialog.file_selected.connect(func(selected_path: String) -> void:
			if _file_browse_target == null or not is_instance_valid(_file_browse_target):
				return
			_file_browse_target.text = str(_file_browse_format.call(selected_path)) \
				if _file_browse_format.is_valid() else selected_path
			# Setting `text` in code raises no signal, so whatever watches the field is told by
			# hand - otherwise a browsed file lands in it with the old reading still under it.
			_file_browse_target.text_changed.emit(_file_browse_target.text)
		)
		_dialog.add_child(_file_browse_dialog)
	_file_browse_dialog.clear_filters()
	for filter_text: String in filters:
		_file_browse_dialog.add_filter(filter_text, filter_label)
	_file_browse_target = path_edit
	_file_browse_format = as_written
	_file_browse_dialog.popup_file_dialog()
	EventSheetWindowPlacement.keep_on_screen(_file_browse_dialog)


## A RESOURCE parameter, picked as a file. The row takes an actual Resource - a look, a moment, a
## table - so the value in the slot is not a path but the GDScript that LOADS one, and a bare path
## typed there is a String handed to a Resource parameter that fails at run time. Browse writes the
## loading call itself, which is what makes a look three keystrokes rather than a spelling nobody was
## told. Typing stays free: a variable holding a resource belongs in this slot as much as a file.
func _create_resource_path_field(key: String, default_value: Variant) -> Control:
	var base: Dictionary = _build_path_field_base(key, default_value)
	var container: HBoxContainer = base["container"]
	var path_edit: LineEdit = base["edit"]
	var browse: Button = Button.new()
	_dress_browse(browse)
	browse.pressed.connect(func() -> void: _browse_for_file(path_edit, PackedStringArray(["*.tres", "*.res"]),
		EventSheetL10n.translate("Resource files"), Callable(ACEParamsDialog, "format_loading_call")))
	container.add_child(browse)
	return container


## THE GDSCRIPT THAT LOADS ONE FILE. A project file is preloaded, because that is resolved when the
## script is compiled and costs nothing at run time; anything outside the project is loaded, because
## preload cannot take a path that only exists on one player's machine - which is exactly what a
## user:// path is, and what a look saved from a running game is written to.
static func format_loading_call(value: String) -> String:
	if value.begins_with("res://"):
		return "preload(\"%s\")" % value
	return "load(\"%s\")" % value


## Drops onto plain LineEdit fields: files become quoted paths, nodes $Refs (reuses
## the expression-field converter so the two can never disagree).
func _drop_on_line_edit(_position: Vector2, data: Variant, edit: LineEdit) -> void:
	var snippet: String = drop_data_to_expression(data, _lint_sheet())
	if not snippet.is_empty() and is_instance_valid(edit):
		edit.text = snippet


## The single source of truth for "value as a GDScript string literal".
static func format_quoted_literal(value: String) -> String:
	return "\"%s\"" % value

## Animation params (the animation picker): a dropdown of every animation on every
## AnimationPlayer in the edited scene, plus a free-text fallback for names that only
## exist at runtime. Selections insert quoted.
var animation_scene_root_override: Node = null  # tests inject a tree here


## The animation name, PICKED off the scene rather than typed. The scene lists what really exists -
## an AnimationPlayer's clips, an AnimatedSprite's flipbooks - so the list is grouped by the node
## that declares each one and every entry says how long it runs, or that it loops. The field stays
## a free text box: a name built at run time is still typeable, which is what keeps the shipped
## free-string rows usable. A name the scene has never heard of goes amber with the nearest one
## offered, because a misspelled animation plays nothing and says nothing.
func _create_animation_field(key: String, default_value: Variant) -> Control:
	var described: Dictionary = {}
	var known: PackedStringArray = PackedStringArray()
	for source: Dictionary in EventSheetSceneAnimations.for_script(_sheet_source_path()):
		for entry: Variant in (source.get("animations", []) as Array):
			var animation: Dictionary = entry
			var quoted: String = format_quoted_literal(str(animation.get("name", "")))
			known.append(quoted)
			described[quoted] = "%s · %s" % [EventSheetSceneAnimations.reading(animation),
				str(source.get("name", ""))]
	if known.is_empty():
		known = _live_scene_animations()
	var row: Control = _create_autocomplete_field(key, Array(known), default_value,
		func(name: String) -> String: return str(described.get(name, "")))
	var edit: LineEdit = _fields.get(key) as LineEdit
	if edit != null and not known.is_empty():
		edit.text_changed.connect(func(_typed: String) -> void: _judge_animation(edit, known))
		_judge_animation(edit, known)
	return row


## What can be wrong with an animation name, in the order a reader needs to hear it. The name being
## one the scene does not have comes first - nothing else matters until it is right. After that comes
## the one thing the scene can say about a name that IS right: a clip queued behind a LOOPING one is
## never reached, because `queue` waits for the current animation to finish and a looping animation
## never finishes. Caught here, at authoring, rather than as a mystery when the game runs.
func _judge_animation(edit: LineEdit, known: PackedStringArray) -> void:
	if _validate_named_field(edit, known, EventSheetL10n.translate("no such animation"),
			EventSheetL10n.translate("This scene has no animation called %s. A misspelled name plays nothing and reports nothing - pick the one you meant.")):
		return
	# Asked of the DEFINITION rather than of the fields built so far: the chain's second field comes
	# after this one, so a form still being built has not met it yet and the note would only appear
	# the second time somebody typed.
	if _key_of_field(edit) != EventSheetHeadBands.CHAIN_LEAD_PARAM or not _has_param("next"):
		return
	var found: Dictionary = EventSheetSceneAnimations.find(
		EventSheetSceneAnimations.for_script(_sheet_source_path()), edit.text)
	if found.is_empty() or not bool((found["animation"] as Dictionary).get("loop", false)):
		return
	_record_expression_note(edit, EventSheetParamFieldFactory.LEVEL_WARNING,
		EventSheetL10n.translate("the queue never comes"),
		EventSheetSceneAnimations.queue_never_comes(
			str((found["animation"] as Dictionary).get("name", ""))), "", "")


## The frame number, with the animation's own frames beside it to pick from. The strip is only ever
## built for a flipbook that really has frames: a keyframed clip has none, and the field is then the
## plain number box it always was. Whatever the reader clicks, the row stores the number.
func _create_animation_frame_field(key: String, default_value: Variant) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	var edit: LineEdit = LineEdit.new()
	edit.text = str(default_value)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _dialog is AcceptDialog:
		(_dialog as AcceptDialog).register_text_enter(edit)
	column.add_child(edit)
	_fields[key] = edit
	var found: Dictionary = EventSheetSceneAnimations.find(
		EventSheetSceneAnimations.for_script(_sheet_source_path()), _opening_value("animation"))
	if not found.is_empty():
		var strip: Control = EventSheetFrameStrip.build(found["animation"],
			EventSheetSceneAnimations.frames_of(found["source"]), edit)
		if strip != null:
			column.add_child(strip)
	return column


## The named moments of the animation the row is about - what a keyframed clip has instead of
## frames. The animation comes from the row's own sibling field, so the list is never a mix of two
## clips'; retiming the marker in the Animation panel moves the moment and the row does not change.
func _create_marker_field(key: String, default_value: Variant) -> Control:
	var described: Dictionary = {}
	var known: PackedStringArray = PackedStringArray()
	var found: Dictionary = EventSheetSceneAnimations.find(
		EventSheetSceneAnimations.for_script(_sheet_source_path()), _opening_value("animation"))
	if not found.is_empty():
		for marker: Variant in ((found["animation"] as Dictionary).get("markers", []) as Array):
			var quoted: String = format_quoted_literal(str((marker as Dictionary).get("name", "")))
			known.append(quoted)
			described[quoted] = EventSheetL10n.translate("%s s in") % String.num(
				float((marker as Dictionary).get("time", 0.0)), 2)
	return _create_autocomplete_field(key, Array(known), default_value,
		func(name: String) -> String: return str(described.get(name, "")))


## The STATES the attached scene's AnimationTree really declares. Offered quoted, the way the shipped
## travel row has always written them, because a name the tree has never heard of walks nowhere and
## reports nothing. A `&"Name"` typed by hand is accepted just the same - `travel()` takes either -
## and so is a name built while the game runs, exactly as an animation name is.
func _create_animation_state_field(key: String, default_value: Variant) -> Control:
	var trees: Array[Dictionary] = EventSheetSceneAnimationTree.for_script(_sheet_source_path())
	var known: PackedStringArray = PackedStringArray()
	for state_name: String in EventSheetSceneAnimationTree.state_names(trees):
		known.append(format_quoted_literal(state_name))
	var row: Control = _create_autocomplete_field(key, Array(known), default_value)
	# The LIST offers one spelling; the JUDGEMENT accepts both, because `travel()` really does take
	# either and a reader who typed the StringName form has done nothing wrong.
	var accepted: PackedStringArray = known.duplicate()
	for quoted: String in known:
		accepted.append("&%s" % quoted)
	var edit: LineEdit = _fields.get(key) as LineEdit
	if edit != null and not known.is_empty():
		edit.text_changed.connect(func(_typed: String) -> void: _judge_state(edit, accepted))
		_judge_state(edit, accepted)
	return row


## The one thing the scene can say about a state name before the game runs: no state machine in this
## tree is called that, so the travel walks nowhere and nothing reports it.
func _judge_state(edit: LineEdit, known: PackedStringArray) -> void:
	_validate_named_field(edit, known, EventSheetL10n.translate("no such state"),
		EventSheetL10n.translate("This scene's animation tree has no state called %s. A misspelled state travels nowhere and reports nothing - pick the one you meant."))


## A blend space or blend layer field: the tree's own child names, described by what each one
## is, so a reader picking "Locomotion" can see it is a two-dimensional space before they write a
## number into it.
func _create_blend_node_field(key: String, default_value: Variant, want_space: bool) -> Control:
	var trees: Array[Dictionary] = EventSheetSceneAnimationTree.for_script(_sheet_source_path())
	var described: Dictionary = {}
	var known: PackedStringArray = EventSheetSceneAnimationTree.space_names(trees) if want_space \
		else EventSheetSceneAnimationTree.layer_names(trees)
	for space_name: String in known:
		var dimensions: int = EventSheetSceneAnimationTree.dimensions_of(trees, space_name)
		described[space_name] = EventSheetL10n.translate("%d-dimensional") % dimensions if dimensions > 0 \
			else EventSheetL10n.translate("one amount")
	return _create_autocomplete_field(key, Array(known), default_value,
		func(name: String) -> String: return str(described.get(name, "")))


## The animations of the tree a test (or a live editor) hands over, when the sheet is not attached
## to a scene the reader above can find. The names come back quoted, exactly as the picked ones do.
func _live_scene_animations() -> PackedStringArray:
	var scene_root: Node = animation_scene_root_override
	if scene_root == null and Engine.is_editor_hint():
		scene_root = EditorInterface.get_edited_scene_root()
	var quoted: PackedStringArray = PackedStringArray()
	for animation_name: String in animation_options_from(scene_root):
		quoted.append(format_quoted_literal(animation_name))
	return quoted


## True when the row being edited has a parameter by this name at all - asked of the descriptor, so
## the answer does not depend on how far through building the form we are.
func _has_param(param_id: String) -> bool:
	if _definition == null:
		return false
	for parameter: Variant in _definition.parameters:
		if parameter is Dictionary and str((parameter as Dictionary).get("id", "")) == param_id:
			return true
	return false


## The script the sheet being edited is, which is what every scene reading is asked about.
func _sheet_source_path() -> String:
	var sheet: EventSheetResource = _lint_sheet()
	return str(sheet.external_source_path) if sheet != null else ""


## Every animation name on every AnimationPlayer under root (sorted, deduped) -
## static + UI-free so the headless suite can pin it.
static func animation_options_from(root: Node) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if root == null:
		return names
	var seen: Dictionary = {}
	var pending: Array = [root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is AnimationPlayer:
			for animation_name: StringName in (node as AnimationPlayer).get_animation_list():
				seen[str(animation_name)] = true
		for child: Node in node.get_children():
			pending.append(child)
	for unique_name: Variant in seen.keys():
		names.append(str(unique_name))
	names.sort()
	return names


## The press-a-key workflow: a button that captures the next key press (storing the
## KEY_* constant), plus a fallback dropdown for keys that can't be detected.
func _create_key_capture_field(key: String, default_value: Variant) -> Control:
	var container: HBoxContainer = HBoxContainer.new()
	var capture: Button = Button.new()
	capture.text = str(default_value) if not str(default_value).is_empty() else "<click, then press a key>"
	capture.set_meta("key_constant", str(default_value))
	capture.toggle_mode = true
	capture.tooltip_text = "Click, then press the key you want."
	capture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	capture.gui_input.connect(func(input_event: InputEvent) -> void:
		if capture.button_pressed and input_event is InputEventKey and (input_event as InputEventKey).pressed:
			var constant: String = key_constant_for((input_event as InputEventKey).physical_keycode)
			capture.set_meta("key_constant", constant)
			capture.text = constant
			capture.button_pressed = false
			capture.accept_event()
	)
	container.add_child(capture)
	var fallback: OptionButton = EventSheetPopupUI.described_option()
	fallback.add_item(EventSheetL10n.translate("(or choose)"))
	for key_name: String in ["KEY_SPACE", "KEY_ENTER", "KEY_ESCAPE", "KEY_SHIFT", "KEY_CTRL", "KEY_ALT", "KEY_TAB", "KEY_UP", "KEY_DOWN", "KEY_LEFT", "KEY_RIGHT"]:
		EventSheetPopupUI.add_described_item(fallback, key_name,
			EventSheetL10n.translate("The %s key") % key_name.trim_prefix("KEY_").capitalize())
	fallback.item_selected.connect(func(index: int) -> void:
		if index > 0:
			capture.set_meta("key_constant", fallback.get_item_text(index))
			capture.text = fallback.get_item_text(index)
	)
	container.add_child(fallback)
	_fields[key] = capture
	return container


## Physical keycode -> KEY_* constant name (KEY_F8, KEY_PAGEUP, KEY_SPACE…).
static func key_constant_for(keycode: int) -> String:
	var key_name: String = OS.get_keycode_string(keycode)
	# Keypad constants keep their underscore (KEY_KP_ADD); everything else drops spaces
	# (KEY_PAGEUP, KEY_BRACKETLEFT…).
	if key_name.begins_with("Kp "):
		return "KEY_KP_%s" % key_name.substr(3).to_upper().replace(" ", "")
	return "KEY_%s" % key_name.to_upper().replace(" ", "")


static func color_to_literal(value: Color) -> String:
	return "Color(%s, %s, %s, %s)" % [String.num(value.r, 3), String.num(value.g, 3), String.num(value.b, 3), String.num(value.a, 3)]


func _create_expression_field(key: String, default_value: Variant) -> Control:
	# The signature hint sits above the box, in the same column.
	var container: VBoxContainer = VBoxContainer.new()
	container.add_theme_constant_override("separation", 2)
	# A single-line CodeEdit instead of a LineEdit: same look, but with completion popups
	# for sheet variables/functions and host members (Ctrl+Space or just typing).
	var edit: CodeEdit = CodeEdit.new()
	edit.text = str(default_value)
	# A value the file wrote over several lines shows as written, line breaks and indents included, and
	# keeps whatever layout it is given: Enter then breaks the line instead of pressing OK.
	var written_layouts: Variant = _context.get("written_layouts", {})
	var written_layout: Variant = (written_layouts as Dictionary).get(key, null) if written_layouts is Dictionary else null
	if written_layout is Dictionary and str((written_layout as Dictionary).get("one_line", "")) == str(default_value):
		edit.text = str((written_layout as Dictionary).get("written", default_value))
		edit.set_meta("keeps_layout", true)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.scroll_fit_content_height = true
	_dress_code_box(edit)
	# Wrap a long expression across the box width (with scroll_fit_content_height the box grows taller to
	# fit) so the whole thing is readable without a horizontal scroll - event-sheet style. Still one
	# LOGICAL line (wrap is visual only; the newline-strip below keeps Enter confirming the dialog).
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.gutters_draw_line_numbers = false
	# The engine's own completion popup stays off: the list, its types and its one-line
	# descriptions come from the one popup every completing field shares (EventSheetExpressionAssist).
	edit.code_completion_enabled = false
	EventSheetPopupUI.configure_code_editor(edit)  # auto-close brackets/quotes - prevent syntax errors at the source
	# Alt+Enter toggles a TALL editing box (an event-sheet reflex): the same one logical expression, just
	# room to read it - wrap already fills the height. Shift+Enter is Done held with Shift: in the
	# append modes it applies and goes back for another.
	edit.gui_input.connect(func(event: InputEvent) -> void:
		var key_event: InputEventKey = event as InputEventKey
		if key_event == null or not key_event.pressed:
			return
		var helper: EventSheetExpressionAssist = edit.get_meta("expression_assist", null) as EventSheetExpressionAssist
		# While the completion list is open, Tab and Enter are the list's.
		if helper != null and helper.popup != null and not helper.popup.entries.is_empty():
			return
		# A value written over several lines keeps Tab and Enter as typing.
		if not edit.has_meta("keeps_layout"):
			if key_event.keycode == KEY_TAB or key_event.keycode == KEY_BACKTAB:
				edit.accept_event()
				_step_focus(edit, key_event.shift_pressed or key_event.keycode == KEY_BACKTAB)
				return
		if key_event.keycode != KEY_ENTER and key_event.keycode != KEY_KP_ENTER:
			return
		if not key_event.shift_pressed and not key_event.alt_pressed and not key_event.ctrl_pressed \
				and not edit.has_meta("keeps_layout"):
			edit.accept_event()
			_press_done()
			return
		if key_event.shift_pressed and not key_event.alt_pressed and _appends():
			edit.accept_event()
			_press_done()
			return
		if not key_event.alt_pressed:
			return
		var expanded: bool = edit.custom_minimum_size.y > 0.0
		edit.custom_minimum_size = Vector2(0.0, 0.0 if expanded else EventSheetPalette.scaled_f(128.0))
		edit.accept_event())
	# Godot-native drag & drop: dropping a FileSystem file inserts its quoted res:// path,
	# dropping a Scene-dock node inserts a $Path reference.
	edit.set_drag_forwarding(Callable(), _can_drop_on_expression, _drop_on_expression.bind(edit))
	edit.text_changed.connect(func() -> void:
		# Keep it single-line (Enter confirms the dialog instead of inserting a newline).
		if edit.text.contains("\n") and not edit.has_meta("keeps_layout"):
			var caret: int = edit.get_caret_column()
			edit.text = edit.text.replace("
", " ")
			edit.set_caret_column(mini(caret, edit.text.length()))
		_validate_expression_field(edit, true)
	)
	# The completion list and the signature hint, asked with the text before the caret and the event
	# this field belongs to. The expressions dictionary's words are offered beside the sheet's names.
	var assist: EventSheetExpressionAssist = EventSheetExpressionAssist.attach(edit, _lint_context_provider,
		func() -> Resource: return _scope_event(), _expression_dictionary_entries, _scene_slot_front(key))
	edit.set_meta("expression_assist", assist)
	# Registered BEFORE the first check, so what the check finds is filed under this parameter and the
	# window opens already saying what is wrong with a value it was handed.
	_fields[key] = edit
	_validate_expression_field(edit)
	# No button per box: the Expressions panel beside the form inserts into whichever box is focused,
	# and an object row carries its own "click to choose" door into the node search.
	container.add_child(assist.hint_box)
	container.add_child(edit)
	if str(_param_dict(key).get("list_of", "")) == "input_action":
		container.add_child(_create_action_list_chips(edit))
	return container


## Presses Done as Enter does, when Done is on.
func _press_done() -> void:
	if _dialog == null:
		return
	var done: Button = _dialog.get_ok_button()
	if not done.disabled:
		done.pressed.emit()


## Moves to the next (or the one before) thing that takes the keyboard, as Tab does in Godot's forms.
func _step_focus(from: Control, back: bool) -> void:
	var next: Control = from.find_prev_valid_focus() if back else from.find_next_valid_focus()
	if next != null:
		next.grab_focus()


## An expression box on the same ground, and at the same height, as the plain boxes around it. A
## hint in an empty box is words, so it is set in the window's font and not the code one.
func _dress_code_box(edit: CodeEdit) -> void:
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if theme == null or not theme.has_stylebox("normal", "LineEdit"):
		return
	for state: String in ["normal", "focus", "read_only"]:
		edit.add_theme_stylebox_override(state, theme.get_stylebox(state, "LineEdit"))
	edit.add_theme_color_override("background_color", Color(0.0, 0.0, 0.0, 0.0))
	var words: Font = theme.get_font("font", "LineEdit")
	var face: Callable = func() -> void:
		if edit.text.is_empty():
			edit.add_theme_font_override("font", words)
		else:
			edit.remove_theme_font_override("font")
	edit.text_changed.connect(face)
	edit.text_set.connect(face)
	face.call_deferred()


## The items of a list of Input Map names written as an array literal (`["ui_down", &"ui_right"]`), or null
## when the text is anything else - a variable holding a list, a call, a list with a computed item. Null is
## "leave it to the expression box": the chips only ever show what the text plainly says.
static func action_list_items(text: String) -> Variant:
	var written: String = text.strip_edges()
	if not written.begins_with("[") or not written.ends_with("]"):
		return null
	var inner: String = written.substr(1, written.length() - 2).strip_edges()
	var found: PackedStringArray = PackedStringArray()
	if inner.is_empty():
		return found
	for piece: String in EventSheetBlockRegistry.split_params_top_level(inner):
		var item: String = piece.strip_edges()
		if item.begins_with("&"):
			item = item.substr(1)
		if item.length() < 2 or not item.begins_with("\"") or not item.ends_with("\"") or item.substr(1, item.length() - 2).contains("\""):
			return null
		found.append(item.substr(1, item.length() - 2))
	return found


## The array literal for a list of names, written the way the row's own default is: `["a", "b"]`.
static func action_list_text(items: PackedStringArray) -> String:
	var quoted: PackedStringArray = PackedStringArray()
	for item: String in items:
		quoted.append("\"%s\"" % item)
	return "[%s]" % ", ".join(quoted)


## One list of Input Map names as chips under its expression box: click a chip to take that control out,
## and the Add control button offers every action of the project's Input Map. They write the box's text, so
## the box stays the one place the value lives; a value that is not a plain list shows no chips.
func _create_action_list_chips(edit: CodeEdit) -> Control:
	var holder: VBoxContainer = VBoxContainer.new()
	holder.add_theme_constant_override("separation", 4)
	var chips: HFlowContainer = HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 4)
	holder.add_child(chips)
	var add_menu: MenuButton = MenuButton.new()
	add_menu.text = EventSheetL10n.translate("Add control") + " \u25be"
	add_menu.flat = false
	add_menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	holder.add_child(add_menu)
	var refresh: Callable = func() -> void:
		for old_chip: Node in chips.get_children():
			chips.remove_child(old_chip)
			old_chip.queue_free()
		var items: Variant = action_list_items(edit.text)
		holder.visible = items != null
		if items == null:
			return
		for index: int in (items as PackedStringArray).size():
			var chip: Button = Button.new()
			chip.text = "%s  \u00d7" % (items as PackedStringArray)[index]
			chip.tooltip_text = EventSheetL10n.translate("Take this control out of the list.")
			chip.focus_mode = Control.FOCUS_NONE
			var at: int = index
			chip.pressed.connect(func() -> void:
				var current: Variant = action_list_items(edit.text)
				if current == null or at >= (current as PackedStringArray).size():
					return
				var left: PackedStringArray = (current as PackedStringArray).duplicate()
				left.remove_at(at)
				edit.text = action_list_text(left)
				edit.text_changed.emit())
			chips.add_child(chip)
	var popup: PopupMenu = add_menu.get_popup()
	add_menu.about_to_popup.connect(func() -> void:
		popup.clear()
		for choice: Variant in input_action_choices():
			popup.add_item(str(choice).trim_prefix("\"").trim_suffix("\""))
		if popup.item_count == 0:
			popup.add_item(EventSheetL10n.translate("No controls in the Input Map yet"))
			popup.set_item_disabled(0, true))
	popup.id_pressed.connect(func(id: int) -> void:
		var current: Variant = action_list_items(edit.text)
		if current == null:
			return
		var name_picked: String = popup.get_item_text(popup.get_item_index(id))
		var grown: PackedStringArray = (current as PackedStringArray).duplicate()
		grown.append(name_picked)
		edit.text = action_list_text(grown)
		edit.text_changed.emit())
	edit.text_changed.connect(refresh)
	refresh.call()
	return holder

# ── Scene node picker (large-project search) ──────────────────────────────────────────
# The node search behind "click to choose" (search modes, filter chips, recents, used-in-sheet
# audit) lives in its own file - see ACEParamsNodePicker (ace_params_node_picker.gd); tests and
# tools reach it as `_node_picker` and its statics by its own class name.


func _open_node_picker(key: String) -> void:
	_node_picker._open_node_picker(key)


## Stops any in-flight audio preview (called when the dialog hides - a preview must
## never outlive the dialog that started it).
func _stop_audio_preview() -> void:
	if _preview_player != null and is_instance_valid(_preview_player):
		_preview_player.queue_free()
	_preview_player = null


## Depth-first: the first tree item carrying metadata - a real result row, skipping non-selectable
## group folders and empty-state placeholders. Lets Enter in the sub-picker search boxes commit the
## top match the way the main ACE picker's type-and-Enter does.
func _first_metadata_row(item: TreeItem) -> TreeItem:
	if item == null:
		return null
	var child: TreeItem = item.get_first_child()
	while child != null:
		if child.get_metadata(0) != null:
			return child
		var nested: TreeItem = _first_metadata_row(child)
		if nested != null:
			return nested
		child = child.get_next()
	return null


## Literal node-path references in an expression that can be checked against a scene: bare `$Name`,
## `$"Quoted/Path"`, and `get_node("Path")`. Unique-name (`%Name`) refs are handled separately by
## unique_names_in_expression(); dynamic get_node(expr) is not statically resolvable and is skipped.
static func node_references_in_expression(expression: String) -> PackedStringArray:
	var references: PackedStringArray = PackedStringArray()
	var dollar_re: RegEx = RegEx.new()
	dollar_re.compile("\\$(?:\"([^\"]+)\"|([A-Za-z_][A-Za-z0-9_/]*))")
	for hit: RegExMatch in dollar_re.search_all(expression):
		var quoted: String = hit.get_string(1)
		references.append(quoted if not quoted.is_empty() else hit.get_string(2))
	var get_node_re: RegEx = RegEx.new()
	get_node_re.compile("get_node\\(\"([^\"]+)\"\\)")
	for hit: RegExMatch in get_node_re.search_all(expression):
		references.append(hit.get_string(1))
	return references


## Unique-name references (Godot 4's `%Name` - the stable, refactor-proof way to reach a node, like an
## event-sheet object name): bare `%Name` and `%"Quoted Name"`. A `%` that sits INSIDE a string literal is
## a printf-style format specifier (`"%d"`, `"%.2f"`) and is NOT a node reference, so it is skipped.
static func unique_names_in_expression(expression: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for token: String in EventSheetRefactor.node_reference_tokens(expression, false):
		if token.begins_with("%"):
			names.append(token.substr(1).trim_prefix("\"").trim_suffix("\""))
	return names


## The first node reference in `expression` that does NOT resolve in `scene_root`, or "" when every
## reference resolves (or there are none / no scene to check). Checks both `$path`/get_node refs (via
## has_node) and `%Name` unique refs (via the scene's unique-name set); a `%`-ref is returned with its
## `%` so the warning reads back as `%Foo`. Absolute paths are skipped - they address the running tree,
## not the edited scene. Used to surface a typo'd reference as an author-time warning.
static func unresolved_node_reference(expression: String, scene_root: Node) -> String:
	if scene_root == null:
		return ""
	for reference: String in node_references_in_expression(expression):
		if reference.is_empty() or reference.begins_with("/"):
			continue
		if not scene_root.has_node(NodePath(reference)):
			return reference
	# Godot looks a unique name up on the node itself and then on its owner, so the node is asked.
	for name: String in unique_names_in_expression(expression):
		if not name.is_empty() and scene_root.get_node_or_null(NodePath("%" + name)) == null:
			return "%" + name
	return ""


## The two lists `$` and `%` autocomplete from, which live with the scene's other unique-name facts.
static func scene_node_paths(scene_root: Node, limit: int = 200) -> PackedStringArray:
	return EventSheetSceneUniqueNames.scene_node_paths(scene_root, limit)


static func scene_unique_names(scene_root: Node, limit: int = 200) -> PackedStringArray:
	return EventSheetSceneUniqueNames.scene_unique_names(scene_root, limit)


## The scene to validate node paths against: a test-injected tree, else the edited scene (editor only).
var node_validation_scene_override: Node = null  # tests inject a tree here


func _validation_scene_root() -> Node:
	if node_validation_scene_override != null:
		return node_validation_scene_override
	return EditorInterface.get_edited_scene_root() if Engine.is_editor_hint() else null


## The node this sheet's `$Path` lines are read from: the node of the open scene that runs its script, or null
## when the open scene does not run it, so a node of the same name in another scene never judges this sheet.
func _sheet_host_node() -> Node:
	if node_validation_scene_override != null:
		return node_validation_scene_override
	return EventSheetTypeCheck.host_in_scene(_validation_scene_root(), _lint_sheet())


## The node parameter, picked out of the layout that is open RIGHT NOW (hint "scene_node"): an
## editable suggest-combo whose choices are the tree the editor is showing, in the spellings a row
## writes. Enumerated when the dialog builds - never baked into the descriptor - so a node added a
## minute ago is in the list without an editor restart. Free text stays allowed (expressions,
## variables, nodes that only exist at runtime), and with no scene open (or headless) there are no
## choices at all, which leaves the ordinary text field the param had before.
func _create_scene_node_field(key: String, default_value: Variant) -> Control:
	return _create_autocomplete_field(key, scene_node_choices(_validation_scene_root(), _lint_sheet()), default_value)


## The field of a Juice Player row that names a value on a card. It offers the keys of the card the row's
## label box names, read from the saved scene the sheet runs in, with the word the Inspector shows for each
## beside it; when the player or the card cannot be found it offers the eight names every card may hold,
## and any other key can still be typed.
func _create_juice_card_field(key: String, default_value: Variant) -> Control:
	var finder: Script = load("res://addons/eventsheet/editor/dock/juice_card_field_names.gd")
	var words: Dictionary = {}
	var read_now: Callable = func() -> PackedStringArray:
		var label_field: Variant = _fields.get("label")
		var label: String = str(_extract_value(label_field)).strip_edges().trim_prefix("\"").trim_suffix("\"") if label_field != null and is_instance_valid(label_field) else _opening_value("label")
		var target_field: Variant = _fields.get("target")
		var target: String = str(_extract_value(target_field)).strip_edges() if target_field != null and is_instance_valid(target_field) else _opening_value("target")
		var found: Array = finder.call("for_sheet", _sheet_source_path(), target, label)
		words.clear()
		var keys: PackedStringArray = PackedStringArray()
		for entry: Variant in found:
			keys.append(str((entry as Dictionary).get("key")))
			words[str((entry as Dictionary).get("key"))] = str((entry as Dictionary).get("word"))
		return keys
	read_now.call()
	return _create_autocomplete_field(key, Array(read_now.call()), default_value,
		func(name: String) -> String: return str(words.get(name, "")), read_now, true)


## The label of a Juice Player row's card, offered from the saved scene the sheet runs in: the labels the
## player the row acts on holds, each as its position and kind says. A label typed that is not in the list
## still works, because a list built while the game runs is not in the scene.
func _create_juice_card_label_field(key: String, default_value: Variant) -> Control:
	var finder: Script = load("res://addons/eventsheet/editor/dock/juice_card_field_names.gd")
	var read_now: Callable = func() -> PackedStringArray:
		var target_field: Variant = _fields.get("target")
		var target: String = str(_extract_value(target_field)).strip_edges() if target_field != null and is_instance_valid(target_field) else _opening_value("target")
		return PackedStringArray(finder.call("labels_for_sheet", _sheet_source_path(), target))
	return _create_autocomplete_field(key, Array(read_now.call()), default_value, Callable(), read_now)


## The value box of Set Juice Card Field: the box the chosen field's own kind of value needs, as the card in the
## Inspector draws it - a number box for a number, a colour box for a colour, a file box for a file, a list of
## nodes for a node, the card's own words for a choice, a tick for a tick. When the card or the field cannot be
## found, or the value the row holds now is an expression the typed box could not show (a variable, a sum), the
## box stays the plain one it has always been, so a row saved before reopens exactly as it was.
func _create_juice_card_value_field(key: String, default_value: Variant) -> Control:
	var finder: Script = load("res://addons/eventsheet/editor/dock/juice_card_field_names.gd")
	var holder: VBoxContainer = VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var shown: Array = ["", default_value]
	var rebuild: Callable = func() -> void:
		var picked: Dictionary = _juice_card_value_kind(finder)
		var word: String = str(picked.get("kind", ""))
		var carried: Variant = shown[1]
		var typed: Control = _juice_card_typed_box(word, picked, key, carried)
		if typed == null:
			word = ""
			typed = _create_field(_param_dict(key), {key: carried}, key, "")
		for old: Node in holder.get_children():
			holder.remove_child(old)
			old.queue_free()
		holder.add_child(typed)
		shown[0] = word
	rebuild.call()
	var field_box: Variant = _fields.get("field")
	if field_box is LineEdit:
		(field_box as LineEdit).text_changed.connect(func(_text: String) -> void:
			var now: Variant = _fields.get(key)
			if now != null and is_instance_valid(now):
				shown[1] = _extract_value(now)
			rebuild.call_deferred())
	return holder


## The kind of value the card the row names holds under the field the row names (`{"kind": ""}` when unknown).
func _juice_card_value_kind(finder: Script) -> Dictionary:
	var texts: Dictionary = {}
	for word: String in ["label", "target", "field"]:
		var box: Variant = _fields.get(word)
		var said: String = str(_extract_value(box)).strip_edges() if box != null and is_instance_valid(box) else _opening_value(word)
		texts[word] = said.trim_prefix("\"").trim_suffix("\"")
	if str(texts["field"]).is_empty():
		return {"kind": ""}
	var found: Dictionary = (finder.call("value_kind", _sheet_source_path(), str(texts["target"]), str(texts["label"]), str(texts["field"])) as Dictionary).duplicate()
	found["target"] = str(texts["target"])
	return found


## One typed value box, or null when the value the row holds cannot be shown in it.
func _juice_card_typed_box(word: String, picked: Dictionary, key: String, carried: Variant) -> Control:
	var text: String = str(carried).strip_edges()
	match word:
		"number":
			if not text.is_empty() and not text.is_valid_float():
				return null
			var spin: SpinBox = SpinBox.new()
			spin.allow_greater = true
			spin.allow_lesser = true
			load(TYPED_SLOT).number_box(spin, 0.001, text.to_float())
			_keep_held(spin, carried)
			spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_fields[key] = spin
			return spin
		"bool":
			if not text.is_empty() and text != "true" and text != "false":
				return null
			var check: CheckBox = CheckBox.new()
			check.button_pressed = text == "true"
			_fields[key] = check
			return check
		"colour":
			if not text.is_empty() and not (text.begins_with("Color(") or text.begins_with("Color.")):
				return null
			return _create_color_field(key, text if not text.is_empty() else "Color(1, 1, 1, 1)")
		"file":
			if not text.is_empty() and not (text.begins_with("\"") and text.ends_with("\"")):
				return null
			var base: Dictionary = _build_path_field_base(key, text)
			var container: HBoxContainer = base["container"]
			var browse: Button = Button.new()
			_dress_browse(browse)
			var path_edit: LineEdit = base["edit"]
			browse.pressed.connect(func() -> void: _browse_for_file(path_edit, PackedStringArray(["*.*"]),
				EventSheetL10n.translate("Files"), Callable(ACEParamsDialog, "format_quoted_literal")))
			container.add_child(browse)
			return container
		"node":
			if not text.is_empty() and not text.begins_with("NodePath(") and not text.begins_with("^"):
				return null
			var names: Array = []
			for stored: String in load("res://addons/eventsheet/editor/dock/juice_card_field_names.gd").call("paths_for_player", _validation_scene_root(), _sheet_host_node(), str(picked.get("target", ""))):
				names.append("NodePath(\"%s\")" % stored)
			return _create_autocomplete_field(key, names, text)
		"choice":
			if not text.is_empty() and not (text.begins_with("\"") and text.ends_with("\"")):
				return null
			var quoted: Array = []
			for choice: Variant in picked.get("choices", []):
				quoted.append("\"%s\"" % str(choice))
			return _create_autocomplete_field(key, quoted, text)
	return null


## The scenes this sheet's own spawners may make, as the quoted paths the row holds. An editable
## combo rather than a dropdown: a project is allowed to spawn a scene the spawner does not list yet,
## and answering that with a refusal would be a wall where a code author has none - so the field
## takes any path, the help strip says the list does not hold this one, and OK adds it.
func _create_spawn_scene_field(key: String, default_value: Variant) -> Control:
	return _create_autocomplete_field(key, EventSheetSceneVerbs.spawn_scene_choices(_lint_sheet()), default_value)


## The sheet this dialog is editing a row of, or null when it was opened without one.
func _lint_sheet() -> EventSheetResource:
	return (_lint_context_provider.call() as EventSheetResource) if _lint_context_provider.is_valid() else null


## Every node reference the open layout offers: `self` first (the sheet's own node is the commonest
## answer of all), then `%Name` for the scene-unique nodes - the refactor-proof reference, so it
## leads the paths - then `$Path` for the rest. A name a bare `$` cannot spell (a space in it) is
## quoted, because `$My Node` is not GDScript and `$"My Node"` is. Empty for a null scene: a picker
## with nothing in it IS a plain field, which is the no-scene-open fallback. Pure and static (the
## scene is passed in), so tests pin it headless.
static func scene_node_choices(scene_root: Node, sheet: EventSheetResource = null) -> Array:
	if scene_root == null:
		return []
	var choices: Array = ["self"]
	var host: Node = EventSheetNodeReference.script_node(scene_root, sheet)
	if host != null and host != scene_root:
		for reference: String in EventSheetNodeReference.references_from_script(scene_root, sheet):
			choices.append(reference)
		return choices
	for unique_name: String in scene_unique_names(scene_root):
		choices.append(EventSheetNodeReference.percent(unique_name))
	for node_path: String in scene_node_paths(scene_root):
		choices.append("$" + node_path if is_bare_node_path(node_path) else "$\"%s\"" % node_path)
	return choices


## The characters a node path may hold and still follow a bare `$`.
const BARE_NODE_PATH_CHARACTERS: String = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_/"


## True when a node path can follow a bare `$` (letters, digits, underscores and the `/` between
## names). Anything else has to be written as `$"…"`.
static func is_bare_node_path(node_path: String) -> bool:
	if node_path.is_empty():
		return false
	for character: String in node_path:
		if not BARE_NODE_PATH_CHARACTERS.contains(character):
			return false
	return true


## Live expression validation: compile-checks the field against the sheet context
## (variables, host members) and tints the text red when it would not compile. The lint
## context provider is optional - without it the field stays unvalidated.
func _validate_expression_field(edit: Control, debounce: bool = false) -> void:
	_validate_plain_expression(edit)
	_queue_type_check(edit, debounce)


func _validate_plain_expression(edit: Control) -> void:
	if not _lint_context_provider.is_valid():
		return
	var sheet: EventSheetResource = _lint_context_provider.call() as EventSheetResource
	var lint_result: Dictionary = EventSheetGDScriptLint.lint_expression(str(edit.get("text")), sheet,
		_scope_names_for(sheet))
	if not bool(lint_result.get("ok", true)) and _compiles_in_its_slot(_key_of_field(edit), str(edit.get("text")), sheet):
		lint_result = {"ok": true, "error": ""}
	# A probe that cannot run says nothing about the text: every expression "fails" it. The paused note
	# beside OK says so once; the field is not painted red for the probe's fault.
	# The type check only speaks about text that compiles on its own: a value Godot cannot read has a
	# plainer problem than its kind, and the notes below already say it.
	edit.set_meta("plain_ok", bool(lint_result.get("ok", true)) and _lint_paused_reason.is_empty())
	if not _lint_paused_reason.is_empty():
		lint_result = {"ok": true, "error": ""}
	var key: String = _key_of_field(edit)
	var param: Dictionary = _param_dict(key)
	if edit.has_meta(FOREIGN_READING_META):
		edit.remove_meta(FOREIGN_READING_META)
	if not bool(lint_result.get("ok", true)) or EventSheetForeignACEMap.has_interpolation(str(edit.get("text"))) \
			or EventSheetForeignACEMap._join_text(str(edit.get("text")), false) != str(edit.get("text")):
		# Another event-sheet editor's spelling - `Player.X & " px"`, `random(10)` - or a C# one -
		# `Mathf.Clamp(hp, 0, 100)`, `$"HP: {hp}"` - is read rather than refused: the field says the
		# GDScript it will write, and OK writes that. An interpolated string is asked about even when
		# it lints, because GDScript reads `$"..."` as a node path and would accept it as one.
		var foreign: String = _foreign_reading(edit, sheet)
		if not foreign.is_empty():
			edit.set_meta(FOREIGN_READING_META, {"typed": str(edit.get("text")), "gdscript": foreign})
			edit.remove_theme_color_override("font_color")
			_record_expression_note(edit, EventSheetParamFieldFactory.LEVEL_NOTE,
				EventSheetParamFieldFactory.strip_heading(param, EventSheetL10n.translate("reads as")),
				foreign, "", "")
			if _dialog != null:
				_refresh_live_reading()
			return
	if bool(lint_result.get("ok", true)):
		# Valid GDScript - but a literal $node / get_node("…") path that does NOT exist in the edited
		# scene is almost always a typo. Flag it amber (a warning, not a red error: the node may be
		# spawned at runtime) so "$Enmy" is caught at author time instead of failing silently in game.
		var unresolved: String = unresolved_node_reference(str(edit.get("text")), _sheet_host_node())
		var absent: String = missing_file(str(edit.get("text")), _takes_any_file())
		if not absent.is_empty():
			edit.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_WARNING))
			_record_expression_note(edit, EventSheetParamFieldFactory.LEVEL_WARNING,
				EventSheetParamFieldFactory.strip_heading(param, EventSheetL10n.translate("no such file")),
				EventSheetL10n.translate("There is no file %s yet.") % absent, "", "")
		elif unresolved.is_empty():
			edit.remove_theme_color_override("font_color")
			_record_expression_note(edit, "", "", "", "", "")
		else:
			edit.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_WARNING))
			# Teach the unique-name idiom: % resolves only once a node is marked unique in the scene.
			var missing_node: String = EventSheetL10n.translate(
				"There is no node named %s in this scene - right-click it in the scene tree and choose Access as Unique Name, or it may be spawned at runtime.") % unresolved \
				if unresolved.begins_with("%") else EventSheetL10n.translate(
				"There is no node %s in this scene yet - fine if it is spawned at runtime, otherwise check the path.") % unresolved
			_record_expression_note(edit, EventSheetParamFieldFactory.LEVEL_WARNING,
				EventSheetParamFieldFactory.strip_heading(param, EventSheetL10n.translate("no such node")),
				missing_node, "", "")
	else:
		_close_list_over_error.call_deferred(edit)
		edit.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_ERROR))
		var undeclared: String = undeclared_identifier_in_expression(str(edit.get("text")), sheet)
		# Typo path first: if the unknown identifier is one edit away from something the sheet
		# DOES know, offer a one-click "Use it" before the create-new-variable fallback - far
		# friendlier than a red squiggle for a non-coder who fat-fingered a name.
		var suggestion: String = closest_known_identifier(undeclared, sheet)
		var body: String = EventSheetL10n.translate("This is not an expression this sheet can compile.")
		# Every name is known and the text still fails: a number joined to text with + is the usual reason.
		var as_text: String = "" if not undeclared.is_empty() else joined_with_str(str(edit.get("text")))
		if not as_text.is_empty() and not bool(EventSheetGDScriptLint.lint_expression(as_text, sheet,
				_scope_names_for(sheet)).get("ok", false)):
			as_text = ""
		if not as_text.is_empty():
			body = EventSheetL10n.translate("Only text can be joined to text with +.")
		if not undeclared.is_empty():
			body = EventSheetL10n.translate("%s is not a variable of %s.") % [undeclared,
				_row_owner if not _row_owner.strip_edges().is_empty() else EventSheetL10n.translate("this object")]
			if not suggestion.is_empty():
				body += " " + EventSheetL10n.translate("Did you mean %s?") % suggestion
		_record_expression_note(edit, EventSheetParamFieldFactory.LEVEL_ERROR,
			EventSheetParamFieldFactory.strip_heading(param, EventSheetL10n.translate("not found")
				if not undeclared.is_empty() else EventSheetL10n.translate("will not compile")),
			body, undeclared, suggestion)
		if not as_text.is_empty() and _field_notes.has(key):
			(_field_notes[key]["fixes"] as Array).append({"kind": "str", "name": as_text})
	if _dialog != null:
		_refresh_live_reading()


## Puts the completion list away when the box's value is refused and no name is being typed, so the
## line saying why is not under it.
func _close_list_over_error(edit: Control) -> void:
	if not is_instance_valid(edit) or not (edit is TextEdit) or not edit.has_meta("expression_assist"):
		return
	var box: TextEdit = edit as TextEdit
	var before: String = box.get_line(box.get_caret_line()).left(box.get_caret_column())
	var typing: bool = not before.is_empty() and (before.right(1) == "." or before.right(1).is_valid_ascii_identifier()
		or before.right(1).is_valid_int())
	if typing:
		return
	(edit.get_meta("expression_assist") as EventSheetExpressionAssist).popup.close()


## Asks for the type check of one expression field: now, or - while it is being typed into - after the
## typing has paused for TYPE_CHECK_DELAY. Anything the field said about its kind before is dropped the
## moment its text changes, so an underline never points at characters that moved.
func _queue_type_check(edit: Control, debounce: bool) -> void:
	var key: String = _key_of_field(edit)
	if key.is_empty() or not _is_type_checked(key, edit):
		return
	var generation: int = int(edit.get_meta("type_check_generation", 0)) + 1
	edit.set_meta("type_check_generation", generation)
	if not _type_findings.has(key) or str((_type_findings[key] as Dictionary).get("signature", "")) != _type_signature(key, edit):
		_type_findings.erase(key)
		_underline_field(edit, {})
	var tree: SceneTree = edit.get_tree() if edit.is_inside_tree() else null
	if not debounce or tree == null:
		edit.set_meta("type_check_waits", false)
		_run_type_check(edit)
		_refresh_live_reading()
		return
	edit.set_meta("type_check_waits", true)
	tree.create_timer(TYPE_CHECK_DELAY).timeout.connect(func() -> void:
		if is_instance_valid(edit) and int(edit.get_meta("type_check_generation", 0)) == generation:
			edit.set_meta("type_check_waits", false)
			_run_type_check(edit)
			_refresh_live_reading())


## Whether a field's value gets the kind-of-value check: an expression box, or the plain text field that
## holds the arguments of a call (`{function_name}({args})`), which is code the same way.
func _is_type_checked(key: String, field: Control) -> bool:
	if _definition == null:
		return false
	return field is CodeEdit or field.has_meta("typed_slot") or (field is LineEdit and slot_is_call_arguments(
		str(_definition.metadata.get("codegen_template", "")), key))


## True when `template` writes `{param_id}` as the whole argument list of a call.
static func slot_is_call_arguments(template: String, param_id: String) -> bool:
	return template.contains("({%s})" % param_id)


## What a type finding for `key` was worked out from: the field's text and the values of the fields around
## it that the line it becomes is built from.
func _type_signature(key: String, edit: Control) -> String:
	return "%s|%s" % [str(edit.get("text")), JSON.stringify(_slot_values())]


## Every field of the row by id, the opening values and the verb's defaults standing in for a field that is
## not built yet (a field checks itself as it is built, before the ones below it exist).
func _slot_values() -> Dictionary:
	var values: Dictionary = {}
	if _definition != null:
		for parameter: Variant in _definition.parameters:
			if parameter is Dictionary:
				values[str((parameter as Dictionary).get("id", ""))] = str((parameter as Dictionary).get("default_value", ""))
	values.merge(_opening_values, true)
	values.merge(_current_values(), true)
	return values


## The finding for one field's current text, from the cache when nothing it was worked out from changed.
## {} when nothing is wrong or the check does not apply. The commit gate calls this too, so pressing OK
## inside the pause answers exactly what the field would have said a moment later.
func _type_finding_for(key: String) -> Dictionary:
	var edit: Variant = _fields.get(key, null)
	if not (edit is Control) or not is_instance_valid(edit) or not _is_type_checked(key, edit as Control):
		return {}
	var sheet: EventSheetResource = _lint_sheet()
	var signature: String = _type_signature(key, edit as Control)
	var cached: Variant = _type_findings.get(key, null)
	if cached is Dictionary and str((cached as Dictionary).get("signature", "")) == signature:
		return (cached as Dictionary).get("finding", {})
	var finding: Dictionary = {}
	if sheet != null and _lint_paused_reason.is_empty() and not _holds_foreign_reading(edit as Control) \
			and bool((edit as Control).get_meta("plain_ok", edit is LineEdit)):
		finding = EventSheetTypeCheck.check_field(str(_definition.metadata.get("codegen_template", "")),
			key, str((edit as Control).get("text")), _slot_values(), sheet, _scope_names_for(sheet), _sheet_host_node(),
			str(_definition.metadata.get("member_template", "")))
		if _is_another_fields_argument(key, finding):
			finding = {}
		if str(finding.get("level", "")) == EventSheetTypeCheck.LEVEL_ERROR:
			finding = _joined_text_finding(key, edit as Control, sheet, finding)
	_type_findings[key] = {"signature": signature, "finding": finding}
	return finding


## Text joined to a number is said as that, with str() offered, when str() is all it needs. Any other finding
## is answered as it is.
func _joined_text_finding(key: String, edit: Control, sheet: EventSheetResource, finding: Dictionary) -> Dictionary:
	var as_text: String = joined_with_str(str(edit.get("text")))
	if as_text.is_empty() or str(EventSheetTypeCheck.check_field(str(_definition.metadata.get("codegen_template", "")),
			key, as_text, _slot_values(), sheet, _scope_names_for(sheet), _sheet_host_node(),
			str(_definition.metadata.get("member_template", ""))).get("level", "")) == EventSheetTypeCheck.LEVEL_ERROR:
		return finding
	return finding.merged({"joined": as_text}, true)


## True when a finding about a call's arguments names one that another field wrote: every field of a
## one-line call hears the whole line's messages, and each is that field's alone.
func _is_another_fields_argument(key: String, finding: Dictionary) -> bool:
	var recognised: Dictionary = EventSheetTypeWords.recognise(str(finding.get("original", "")))
	if str(recognised.get("id", "")) != "argument":
		return false
	var fields: Dictionary = recognised["fields"]
	var values: Dictionary = _slot_values()
	var assembled: Dictionary = EventSheetTypeCheck.assemble(str(_definition.metadata.get("codegen_template", "")),
		key, str(values.get(key, "")).strip_edges(), values)
	if assembled.is_empty():
		return false
	var code: String = str(assembled["code"])
	var at: int = code.find(str(fields.get("fn", "")) + "(")
	if at < 0:
		return false
	var inside: String = code.substr(at + str(fields.get("fn", "")).length() + 1)
	var arguments: PackedStringArray = EventSheetTypeWords.split_top_level(inside)
	var position: int = int(fields.get("n", "1")) - 1
	if position < 0 or position >= arguments.size():
		return false
	var named: String = arguments[position].strip_edges().trim_suffix(")")
	var own: String = str(values.get(key, "")).strip_edges()
	if not own.is_empty() and (named.contains(own) or own.contains(named)):
		return false
	for other: Variant in values:
		if str(other) != key and str(values[other]).strip_edges().trim_suffix(")") == named:
			return true
	return false


## A wrong kind of value said about the field itself, with one that would do, or "" when the finding is
## about something the field calls inside its own value.
func _field_sentence(key: String, finding: Dictionary) -> String:
	var recognised: Dictionary = EventSheetTypeWords.recognise(str(finding.get("original", "")))
	var fields: Dictionary = recognised.get("fields", {})
	var wanted: String = ""
	match str(recognised.get("id", "")):
		"argument":
			if str(_extract_value(_fields[key] as Control)).contains(str(fields.get("fn", "")) + "("):
				return ""
			wanted = str(fields.get("want", ""))
		"assign":
			wanted = str(fields.get("to", ""))
	if not KIND_EXAMPLES.has(wanted):
		return ""
	return EventSheetL10n.translate("%s needs %s, for example %s.") % [_param_label(key),
		EventSheetTypeWords.kind_words(wanted), str(KIND_EXAMPLES[wanted])]


## A value of each kind that can be typed as it is.
const KIND_EXAMPLES: Dictionary = {
	"int": "3", "float": "1.5", "bool": "true", "String": "\"text\"", "Vector2": "Vector2(0, 1)",
	"Vector2i": "Vector2i(0, 1)", "Vector3": "Vector3(0, 1, 0)", "Color": "Color(1, 0.5, 0)",
}


## The one sentence for a 3D row on a 2D object (or the other way round), or "": every value it refuses
## follows from that, so it is said once.
func _dimension_clash() -> String:
	if _definition == null:
		return ""
	var template: String = str(_definition.metadata.get("codegen_template", ""))
	var host: String = EventSheetSelfExpressions.resolve_engine_class(_host_class_for_context())
	var three: bool = template.contains("3D") and not template.contains("2D")
	var two: bool = template.contains("2D") and not template.contains("3D")
	var named: String = _row_owner if not _row_owner.is_empty() else EventSheetL10n.translate("this object")
	if three and ClassDB.is_parent_class(host, "Node2D"):
		return EventSheetL10n.translate("This is for 3D, and %s is a 2D node.") % named
	if two and ClassDB.is_parent_class(host, "Node3D"):
		return EventSheetL10n.translate("This is for 2D, and %s is a 3D node.") % named
	return ""


## Why the kinds of value are not being checked, or "": the first field whose stand-in script could not be
## written for a reason that is not its value's.
func _type_paused_reason() -> String:
	for entry: Variant in _type_findings.values():
		var finding: Dictionary = (entry as Dictionary).get("finding", {})
		if str(finding.get("level", "")) == EventSheetTypeCheck.LEVEL_PAUSED:
			return str(finding.get("reason", ""))
	return ""


func _run_type_check(edit: Control) -> void:
	var key: String = _key_of_field(edit)
	if not key.is_empty():
		_underline_field(edit, _type_finding_for(key))


## Draws (or removes) the underline a finding asks for under its characters, in the colour of its level.
func _underline_field(edit: Control, finding: Dictionary) -> void:
	if not (edit is TextEdit):
		return
	var overlay: EventSheetSpanUnderline = EventSheetSpanUnderline.of(edit as TextEdit)
	var span: Variant = finding.get("span", Vector2i(-1, -1))
	if str(finding.get("level", "")) != EventSheetTypeCheck.LEVEL_ERROR or not (span is Vector2i) or (span as Vector2i).x < 0:
		overlay.clear()
		return
	var offset: int = int(finding.get("offset", 0))
	var spans: Array[Vector2i] = [Vector2i((span as Vector2i).x + offset, (span as Vector2i).y + offset)]
	overlay.underline(spans, EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_ERROR))


## A type finding as the note the strip, the row under the field and the reason beside OK all read - the
## same shape the other checks answer in, plus `original` (Godot's own words) and `underline` (the
## characters are marked in the field itself, so the field's whole text is not tinted as well).
func _type_note(finding: Dictionary, key: String = "") -> Dictionary:
	var is_error: bool = str(finding.get("level", "")) == EventSheetTypeCheck.LEVEL_ERROR
	var note: Dictionary = {
		"level": EventSheetParamFieldFactory.LEVEL_ERROR if is_error else EventSheetParamFieldFactory.LEVEL_NOTE,
		"heading": str(finding.get("head", "")),
		"body": str(finding.get("body", "")),
		"row_body": "%s %s" % [str(finding.get("head", "")), str(finding.get("body", ""))],
		"original": str(finding.get("original", "")),
		"reason": EventSheetL10n.translate("not written: %s") % str(finding.get("reason", "")) if is_error else "",
		"fixes": finding.get("fixes", []),
		"underline": is_error,
	}
	if finding.has("joined"):
		note.merge({"heading": EventSheetL10n.translate("will not compile"), "fixes": [{"kind": "str", "name": finding["joined"]}],
			"body": EventSheetL10n.translate("Only text can be joined to text with +."),
			"row_body": EventSheetL10n.translate("Only text can be joined to text with +."),
			"reason": EventSheetL10n.translate("fix %s first") % _param_label(key)}, true)
		return note
	var plain: String = _field_sentence(key, finding) if is_error and _fields.has(key) else ""
	if not plain.is_empty():
		note["row_body"] = plain
		note["body"] = plain
		note["heading"] = _param_label(key)
	return note


## The kinds of value in `key`'s field are re-checked when a neighbouring field changed what they were
## worked out from.
func _requeue_type_checks() -> void:
	for key: Variant in _fields.keys():
		var field: Variant = _fields[key]
		if field is Control and is_instance_valid(field) and _is_type_checked(str(key), field as Control):
			var cached: Variant = _type_findings.get(key, null)
			if cached is Dictionary and str((cached as Dictionary).get("signature", "")) == _type_signature(str(key), field as Control):
				continue
			_queue_type_check(field as Control, true)


## The meta an expression field carries while it holds another editor's spelling that reads as
## valid GDScript: {typed, gdscript}. Checked against the field's current text everywhere it is
## read, so a keystroke after the note never commits a stale translation.
const FOREIGN_READING_META := "foreign_reading"


## The GDScript another editor's expression becomes, or "" when it is not one or would not compile.
func _foreign_reading(edit: Control, sheet: EventSheetResource) -> String:
	var key: String = _key_of_field(edit)
	var text_field: bool = int(_param_dict(key).get("type", TYPE_NIL)) == TYPE_STRING
	var written: String = EventSheetForeignACEMap.field_expression(str(edit.get("text")),
		_scene_object_paths(), text_field)
	if written.is_empty():
		return ""
	return written if bool(EventSheetGDScriptLint.lint_expression(written, sheet).get("ok", false)) else ""


## {node name: "$path"} for every node in the open scene, so `Player.X` names a node that is really
## there. Empty with no scene open, which leaves only `Self.X` and the functions to read.
func _scene_object_paths() -> Dictionary:
	var paths: Dictionary = {}
	var root: Node = _validation_scene_root()
	if root == null:
		return paths
	var host: Node = EventSheetNodeReference.script_node(root, _lint_sheet())
	for node: Node in root.find_children("*", "", true, false):
		if not paths.has(str(node.name)):
			var away: String = EventSheetNodeReference.reference_from_host(root, host, node)
			paths[str(node.name)] = away if not away.is_empty() else EventSheetNodeReference.dollar(str(root.get_path_to(node)))
	return paths


## True while an expression field holds a translation of exactly its current text.
static func _holds_foreign_reading(field: Control) -> bool:
	return field != null and field.has_meta(FOREIGN_READING_META) \
		and str((field.get_meta(FOREIGN_READING_META) as Dictionary).get("typed", "")) == str(field.get("text"))


## Wires the sheet-context source for expression validation (returns EventSheetResource).
func set_lint_context_provider(provider: Callable) -> void:
	_lint_context_provider = provider


## Opens the editor's built-in class reference for a native class. Returns the help
## topic (testable headless, where there's no editor to open it in).
static func open_class_docs(docs_class: String) -> String:
	var topic: String = "class_name:%s" % docs_class
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var script_editor: Variant = (Engine.get_singleton("EditorInterface") as Object).call("get_script_editor")
		if script_editor is Object:
			(script_editor as Object).call("goto_help", topic)
	return topic

# ── Create-variable quick-fix: an undeclared identifier in an expression field grows
# a one-click "+ var" button (cancel → Add Variable → retype, collapsed to one click).
# The dialog stays dock-agnostic: the dock injects a creator Callable(name) -> bool.
var _variable_creator: Callable = Callable()
## What the "Add hpp…" fix calls: the dock opens the Add variable dialog with the name already
## filled in. Left invalid outside the dock, where the fix declares the variable outright instead.
var _variable_adder: Callable = Callable()
## True in Simple Mode, which leaves the expression panel's wording about node lookups out. Set by the dock.
var simple_mode_provider: Callable = Callable()
## What the last check said about each field, as {param id -> note}. An expression field fills
## its entry as it is typed (the lint runs there anyway); everything else is checked on demand. The
## strip and the reason beside OK both read from here, so one keystroke costs one check.
var _field_notes: Dictionary = {}
## What the type check found in each expression field, as {param id -> {signature, finding}}. The
## signature is the text and the values around it that the answer was worked out from, so a finding
## that the next keystroke (or a change to a neighbouring field) made stale is never read.
var _type_findings: Dictionary = {}
## How long after the last key the type check runs. The plain compile check is quick enough to answer
## every key; the typed one builds a bigger stand-in and waits for the typing to stop.
const TYPE_CHECK_DELAY: float = 0.3
## Why the compile check cannot run for the sheet this window opened on ("" when it can), read once per
## open. Said beside OK and under an expression field, so an unchecked field never looks checked.
var _lint_paused_reason: String = ""
## The event an expression field belongs to (see _scope_event), and the sheet it was found in.
var _within_event: Resource = null
var _within_event_sheet: EventSheetResource = null
## The expressions dictionary's words for the completion list, built once per registry.
var _expression_words: Array[Dictionary] = []
var _expression_words_registry: Object = null
## The values this window opened with, for a field that checks itself before its neighbours are built.
var _opening_values: Dictionary = {}


## The closest name the sheet already knows (variable / tree var / sheet function / host
## member) to an unknown identifier, within a small edit distance - powers the "Did you
## mean …?" typo quick-fix. "" when nothing is close enough (avoid nonsense suggestions).
static func closest_known_identifier(identifier: String, sheet: EventSheetResource) -> String:
	var candidates: Array[String] = []
	if sheet != null:
		for var_name: Variant in sheet.variables.keys():
			candidates.append(str(var_name))
		for row: Variant in sheet.events:
			if row is LocalVariable:
				candidates.append((row as LocalVariable).name)
		for function_entry: Variant in sheet.functions:
			if function_entry is EventFunction:
				candidates.append((function_entry as EventFunction).function_name)
	var host_class: String = sheet.host_class if sheet != null and ClassDB.class_exists(sheet.host_class) else "Node"
	for property: Dictionary in ClassDB.class_get_property_list(host_class):
		candidates.append(str(property.get("name")))
	return closest_of(identifier, PackedStringArray(candidates))


func set_variable_creator(creator: Callable) -> void:
	_variable_creator = creator


## Injects the "Add hpp…" opener (see _variable_adder). With one, the fix opens the Add variable
## dialog on the name that was typed; without one it declares the variable directly.
func set_variable_adder(adder: Callable) -> void:
	_variable_adder = adder


## The expression with every part joined to a quoted text by + written inside str(), or "" when it joins
## no quoted text or has nothing to wrap. A part that compares or chooses is left to the reader.
static func joined_with_str(expression: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var depth: int = 0
	var quote: String = ""
	var start: int = 0
	var index: int = 0
	while index < expression.length():
		var character: String = expression[index]
		if not quote.is_empty():
			if character == "\\":
				index += 1
			elif character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
		elif character in ["(", "[", "{"]:
			depth += 1
		elif character in [")", "]", "}"]:
			depth -= 1
		elif character == "+" and depth == 0:
			parts.append(expression.substr(start, index - start).strip_edges())
			start = index + 1
		index += 1
	parts.append(expression.substr(start).strip_edges())
	var texts: int = 0
	var wrapped: int = 0
	for at: int in parts.size():
		var part: String = parts[at]
		if part.begins_with("\"") or part.begins_with("'"):
			texts += 1
		elif part.is_empty() or part.contains(" if ") or part.contains("==") or part.contains("<") or part.contains(">"):
			return ""
		elif not part.begins_with("str("):
			parts[at] = "str(%s)" % part
			wrapped += 1
	return " + ".join(parts) if texts > 0 and wrapped > 0 else ""


## The probable culprit when an expression fails lint: the first plain identifier the
## sheet context can't account for. The engine never exposes its parse-error text to
## scripts (the lint result is generic), so this derives the answer from the
## expression itself - skipping string literals, member accesses (`x.y`), node refs
## (`$`/`%`/`&`), calls, keywords, sheet variables/functions/tree vars, host members,
## global classes and singletons. "" when the failure isn't identifier-shaped.
static func undeclared_identifier_in_expression(expression: String, sheet: EventSheetResource) -> String:
	var stripped: String = RegEx.create_from_string("\"[^\"]*\"|'[^']*'").sub(expression, " ", true)
	var skip_words: PackedStringArray = PackedStringArray([
		"true", "false", "null", "and", "or", "not", "in", "is", "as", "if", "else",
		"self", "host", "delta", "PI", "TAU", "INF", "NAN",
	])
	var host_class: String = sheet.host_class if sheet != null and ClassDB.class_exists(sheet.host_class) else "Node"
	var host_members: Dictionary = {}
	for property: Dictionary in ClassDB.class_get_property_list(host_class):
		host_members[str(property.get("name"))] = true
	var tree_variables: Dictionary = {}
	if sheet != null:
		for row: Variant in sheet.events:
			if row is LocalVariable:
				tree_variables[(row as LocalVariable).name] = true
	for ident_match: RegExMatch in RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*").search_all(stripped):
		var ident: String = ident_match.get_string()
		var before: String = stripped.substr(0, ident_match.get_start()).strip_edges(false, true)
		if before.ends_with(".") or before.ends_with("$") or before.ends_with("&") or before.ends_with("%"):
			continue
		if stripped.substr(ident_match.get_end()).strip_edges(true, false).begins_with("("):
			continue
		if skip_words.has(ident) or ClassDB.class_exists(ident) or Engine.has_singleton(ident) \
				or ProjectSettings.has_setting("autoload/" + ident):
			continue
		if sheet != null and (sheet.variables.has(ident) or tree_variables.has(ident)):
			continue
		var is_sheet_function: bool = false
		if sheet != null:
			for function_entry: Variant in sheet.functions:
				if function_entry is EventFunction and (function_entry as EventFunction).function_name == ident:
					is_sheet_function = true
					break
		if is_sheet_function or ClassDB.class_has_method(host_class, ident) or host_members.has(ident):
			continue
		return ident
	return ""


## What a failing expression field is complaining about, as the strip's note. The two buttons
## that used to grow beside the field ("+ var hp", "Use hp") are the note's FIXES now: one place a
## reader looks for a problem, one wording for it, and the same shape the parameter checks answer in.
func _record_expression_note(edit: Control, level: String, heading: String, body: String,
		unknown: String, suggestion: String) -> void:
	var key: String = _key_of_field(edit)
	if key.is_empty():
		return
	if level.is_empty():
		_field_notes.erase(key)
		return
	var fixes: Array = []
	if not suggestion.is_empty():
		fixes.append({"kind": "use", "name": suggestion})
	if not unknown.is_empty() and (_variable_creator.is_valid() or _variable_adder.is_valid()):
		fixes.append({"kind": "add", "name": unknown})
	_field_notes[key] = {
		"level": level,
		"heading": heading,
		"body": body,
		"reason": EventSheetL10n.translate("fix %s first") % _param_label(key) if level == EventSheetParamFieldFactory.LEVEL_ERROR
			else ("" if level == EventSheetParamFieldFactory.LEVEL_NOTE
				else EventSheetL10n.translate("check %s") % _param_label(key)),
		"fixes": fixes,
	}


## The parameter id a built widget answers for, or "" for a widget this dialog did not build (the
## Properties bar borrows the builders through the factory, with no form behind them).
func _key_of_field(field: Control) -> String:
	for key: Variant in _fields.keys():
		if _fields[key] == field:
			return str(key)
	return ""


## The hint one parameter carries, read off the shipped descriptor this dialog built it from.
func _hint_of(key: String) -> String:
	return str(_param_dict(key).get("hint", ""))


## A parameter as a sentence names it - its display name, or its id when it has none.
func _param_label(key: String) -> String:
	var param: Dictionary = _param_dict(key)
	return EventSheetL10n.translate(str(param.get("display_name", key))) if not param.is_empty() else key


## The event the field being edited belongs to, found once per window: its locals (and those of the events it
## sits under) are names it can say, and no other event's are. Null for a field with no event around it
## (a sheet-level row, a dialog opened on nothing).
func _scope_event() -> Resource:
	var sheet: EventSheetResource = _lint_sheet()
	if sheet != _within_event_sheet:
		_within_event_sheet = sheet
		_within_event = EventSheetCompletions.event_holding(sheet, _context.get("selected_resource", null) as Resource)
	return _within_event


## The expressions dictionary, while typing (an event-sheet reflex): every EXPRESSION verb the picker
## window lists also completes right in the field - the display name shown, the code FRAGMENT inserted.
## These stay beside the seam rather than inside it because what they insert is a filled template built
## by the dictionary, not a name. Built once per window. The plain-name list only: the completion popup
## leaves them out after a dot and inside quotes, where only that position's names apply.
func _expression_dictionary_entries() -> Array[Dictionary]:
	if _registry == null:
		return [] as Array[Dictionary]
	if _expression_words_registry != _registry:
		_expression_words_registry = _registry
		_expression_words = []
		var named: Dictionary = {}
		for expression_definition: ACEDefinition in _registry.get_all_definitions():
			if expression_definition.ace_type == ACEDefinition.ACEType.EXPRESSION \
					and not named.has(expression_definition.display_name):
				named[expression_definition.display_name] = true
				_expression_words.append({"text": _expression_picker._expression_template(expression_definition),
					"label": expression_definition.display_name, "lower": expression_definition.display_name.to_lower(),
					"detail": first_sentence(expression_definition.description), "kind": EventSheetCompletions.KIND_FUNCTION,
					"type": "", "desc": first_sentence(expression_definition.description)})
	return _expression_words


## The first sentence of a description, capped, for the one line a popup row has room for.
static func first_sentence(description: String) -> String:
	var line: String = description.strip_edges().split("\n")[0]
	var stop: int = line.find(". ")
	if stop > 0:
		line = line.substr(0, stop)
	line = line.trim_suffix(".")
	return line if line.length() <= 60 else line.substr(0, 57).strip_edges() + "..."



## Extract the typed value from a registered field node.
## "Vector2(0, 0)" → ["0", "0"]; "Vector3(1, 2, 3)" → ["1", "2", "3"]; [] otherwise.
## Splits on TOP-LEVEL commas only, so nested calls inside an axis survive.
static func vector_literal_parts(value: String) -> PackedStringArray:
	var trimmed: String = value.strip_edges()
	var dims: int = 0
	if trimmed.begins_with("Vector2(") and trimmed.ends_with(")"):
		dims = 2
	elif trimmed.begins_with("Vector3(") and trimmed.ends_with(")"):
		dims = 3
	if dims == 0:
		return PackedStringArray()
	var inner: String = trimmed.substr(8, trimmed.length() - 9)
	var parts: PackedStringArray = PackedStringArray()
	var depth: int = 0
	var current: String = ""
	for character in inner:
		if character == "(":
			depth += 1
		elif character == ")":
			depth -= 1
		if character == "," and depth == 0:
			parts.append(current.strip_edges())
			current = ""
		else:
			current += character
	parts.append(current.strip_edges())
	return parts if parts.size() == dims else PackedStringArray()


## One expression box per axis, held by a container that composes them back to "VectorN(x, y[, z])"
## on extract. The form gives each box a row of its own (_add_axis_rows).
func _create_vector_field(key: String, parts: PackedStringArray) -> Control:
	var container: Control = Control.new()
	var axis_edits: Array = []
	for axis: int in parts.size():
		var axis_edit: LineEdit = LineEdit.new()
		axis_edit.text = parts[axis]
		axis_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _dialog != null:
			_dialog.register_text_enter(axis_edit)
		axis_edit.text_changed.connect(func(_text: String) -> void: _tint_axis_box(axis_edit))
		container.add_child(axis_edit)
		axis_edits.append(axis_edit)
	container.set_meta("vector_axis_edits", axis_edits)
	_fields[key] = container
	return container


## An axis box wears the same red an expression field does while its text would not compile, so a bad
## axis is seen where the eye is, not first at OK. Structural errors and a blank axis always tint; the
## symbol-aware check tints when the lint context can answer.
func _tint_axis_box(axis_edit: LineEdit) -> void:
	if axis_edit == null or not is_instance_valid(axis_edit):
		return
	var box: Dictionary = {"field": axis_edit, "text": axis_edit.text}
	var bad: bool = not _structural_problem_of(box).is_empty()
	if not bad and _lint_context_provider.is_valid():
		var sheet: EventSheetResource = _lint_context_provider.call() as EventSheetResource
		bad = not bool(EventSheetGDScriptLint.lint_expression(axis_edit.text, sheet,
			_scope_names_for(sheet)).get("ok", true))
	if bad:
		axis_edit.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_ERROR))
	else:
		axis_edit.remove_theme_color_override("font_color")


func _extract_value(field: Control) -> Variant:
	if field.has_meta("typed_slot") or field.has_meta("held_value"):
		var held: Variant = load(TYPED_SLOT).read(self, field)
		if held != null:
			return held
	if field is CheckBox:
		return (field as CheckBox).button_pressed
	if field is MenuButton and field.has_meta("physics_mask"):
		return int(field.get_meta("physics_mask"))
	# The named-layer picker holds ONE layer, and what the row carries is its number - the argument
	# the engine's own per-layer calls take. The name is only ever the reading of that number.
	#
	# Unless the row was written with an EXPRESSION in that slot, which it may be: a constant, a
	# variable, a call. It comes back exactly as it went in until somebody picks a layer from the
	# list, because a form that quietly answers 1 for an expression it could not read would rewrite
	# working code on the way out of a dialog that was only opened.
	if field is MenuButton and field.has_meta("physics_layer_number"):
		var written: String = str(field.get_meta("physics_layer_expression", "")).strip_edges()
		return written if not written.is_empty() else int(field.get_meta("physics_layer_number"))
	# An input-window prompt field: a tick, a label and (on the open row) a control, read back as the
	# one line they stand for - so nothing above this has to know the prompt is code at all.
	if field.has_meta("input_prompt_kind"):
		return _read_input_prompt_tail(field)
	if field.has_meta("vector_axis_edits"):
		var axis_values: PackedStringArray = PackedStringArray()
		for axis_edit: Variant in (field.get_meta("vector_axis_edits") as Array):
			axis_values.append((axis_edit as LineEdit).text.strip_edges())
		return "Vector%d(%s)" % [axis_values.size(), ", ".join(axis_values)]
	if field is OptionButton:
		var option_button: OptionButton = field as OptionButton
		var selected_index: int = option_button.selected
		if selected_index < 0:
			return ""
		var metadata: Variant = option_button.get_item_metadata(selected_index)
		if metadata != null:
			return metadata
		return option_button.get_item_text(selected_index)
	if field is SpinBox:
		var spin: SpinBox = field as SpinBox
		if is_equal_approx(spin.step, 1.0):
			return int(spin.value)
		return load(TYPED_SLOT).number(spin)
	if field is ColorPickerButton:
		return color_to_literal((field as ColorPickerButton).color)
	if field is Button and field.has_meta("key_constant"):
		return str(field.get_meta("key_constant"))
	if field is LineEdit:
		# A pressed globe wraps the literal in tr(...) INSIDE THE VALUE - the whole
		# translatable feature is this convention: emission substitutes it verbatim
		# (so Godot's POT scan finds it), the lifter captures it back untouched, and
		# the toggle merely reads/writes the wrapper. No schema, no compiler change.
		if field.has_meta("translatable_toggle"):
			var globe: Button = field.get_meta("translatable_toggle")
			if globe != null and globe.button_pressed:
				return "tr(\"%s\")" % (field as LineEdit).text.replace("\\", "\\\\").replace("\"", "\\\"")
		# A bare #ff8000 or orange typed in a Color slot is written as Color("..."), a valid line.
		if field.has_meta("colour_slot"):
			return EventSheetColourValue.normalise_slot_text((field as LineEdit).text)
		return (field as LineEdit).text
	if field is CodeEdit:
		# Another editor's spelling commits as the GDScript it reads as - one truth on disk.
		if _holds_foreign_reading(field):
			return str((field.get_meta(FOREIGN_READING_META) as Dictionary).get("gdscript", ""))
		# Expression fields are single-line CodeEdits (for completion); strip any newline
		# completion may sneak in.
		return (field as CodeEdit).text.replace("
", " ").strip_edges()
	return ""


## The locals and parameters a line of `sheet` can use besides its members, read once per sheet per
## window: every open reads them again. The event the window writes into narrows them to the body
## it sits in, so a local of another function does not pass a typo here.
func _scope_names_for(sheet: EventSheetResource) -> PackedStringArray:
	if sheet != _scope_names_sheet:
		_scope_names_sheet = sheet
		var selected: Variant = _context.get("selected_resource", null)
		var within: EventRow = selected as EventRow if selected is EventRow else null
		_scope_names = EventSheetGDScriptLint.scope_names_of(sheet, within)
	return _scope_names


## Every box the commit gate reads: one entry per expression field (a code box) and one per vector axis,
## as {field, text}. An axis box is a full GDScript expression like any other, so it is checked like one
## rather than waved through for being a LineEdit.
func _expression_boxes() -> Array[Dictionary]:
	var boxes: Array[Dictionary] = []
	for key: Variant in _fields.keys():
		var field: Control = _fields[key]
		if field == null or not is_instance_valid(field) or _unwritten(str(key)):
			continue
		if field is CodeEdit or field.has_meta("typed_slot"):
			if not _holds_foreign_reading(field):
				boxes.append({"field": field, "text": str(field.get("text")), "key": str(key)})
		elif field.has_meta("vector_axis_edits"):
			for axis_edit: Variant in (field.get_meta("vector_axis_edits") as Array):
				boxes.append({"field": axis_edit as Control, "text": str((axis_edit as LineEdit).text)})
	return boxes


## First expression field (or vector axis box) whose text fails the compile-check (null = all valid).
## The commit guardrail: invalid GDScript never reaches the sheet.
func _first_invalid_expression() -> Control:
	if not _lint_context_provider.is_valid():
		return null
	var sheet: EventSheetResource = _lint_context_provider.call() as EventSheetResource
	for box: Dictionary in _expression_boxes():
		if not bool(EventSheetGDScriptLint.lint_expression(str(box["text"]), sheet,
				_scope_names_for(sheet)).get("ok", true)) \
				and not _compiles_in_its_slot(str(box.get("key", "")), str(box["text"]), sheet):
			return box["field"] as Control
	return null


## Whether a value that does not compile as an expression of its own compiles where its verb writes it:
## a test on the element a sibling field names (`func({element}): return {predicate}`), the statement a
## body runs, a list between brackets, the name a lambda binds. `template` is the verb's template, `value`
## goes in `param_id`'s slot and `values` holds the other fields: a slot that declares a name takes the
## field's own word, because the value may use it, and every other slot takes a stand-in, so what is asked
## about is this one value. Only ever a second chance: a value that compiles by itself never gets here.
static func compiles_in_its_slot(template: String, param_id: String, value: String, values: Dictionary,
		sheet: EventSheetResource, scope: PackedStringArray = []) -> bool:
	var settled: String = EventSheetTypeCheck.settled_template(template, param_id, value, values)
	if settled.is_empty() or not settled.contains("{%s}" % param_id):
		return false
	var host: String = "host." if sheet != null and sheet.behavior_mode else ""
	var code: String = settled.replace("{target.}", "").replace("{host.}", host).replace("{%s}" % param_id, value)
	var binder: RegEx = RegEx.create_from_string("func\\(([^)]*)\\)|for\\s+\\{(\\w+)\\}|var\\s+\\{(\\w+)\\}")
	var slot: RegEx = RegEx.create_from_string("\\{(\\w+)\\}")
	for declared: RegExMatch in binder.search_all(code):
		for found: RegExMatch in slot.search_all(declared.get_string()):
			var word: String = str(values.get(found.get_string(1), "")).strip_edges()
			if not word.is_empty():
				code = code.replace(found.get_string(), word)
	code = slot.sub(code, "__slot__", true)
	var lines: PackedStringArray = PackedStringArray(["var __slot__ = null"])
	for scope_name: String in scope:
		if scope_name.is_valid_identifier():
			lines.append("var %s = null" % scope_name)
	lines.append(code)
	if bool(EventSheetGDScriptLint.lint("\n".join(lines), true, sheet, true).get("ok", false)):
		return true
	# A verb whose template is a value (a lambda cannot stand alone as a statement).
	lines[lines.size() - 1] = "var __slot_value__ = %s" % code
	return bool(EventSheetGDScriptLint.lint("\n".join(lines), true, sheet, true).get("ok", false))


## Whether a field's text, failing as an expression of its own, compiles where this window's verb writes it.
func _compiles_in_its_slot(key: String, text: String, sheet: EventSheetResource) -> bool:
	if _definition == null or key.is_empty():
		return false
	# The fields check themselves as they are built, so a field below this one may not exist yet: the
	# window's opening values and the verb's defaults stand in for it (Filter's test reads the element name
	# from the field under it).
	var values: Dictionary = {}
	for parameter: Variant in _definition.parameters:
		if parameter is Dictionary:
			values[str((parameter as Dictionary).get("id", ""))] = str((parameter as Dictionary).get("default_value", ""))
	values.merge(_opening_values, true)
	values.merge(_current_values(), true)
	return compiles_in_its_slot(str(_definition.metadata.get("codegen_template", "")),
		key, text, values, sheet, _scope_names_for(sheet))


## The first expression field (or vector axis box) with a STRUCTURAL syntax error (unbalanced brackets /
## unterminated string) or an empty axis, or null. Context-free, so it catches malformed code even when
## the symbol-aware lint can't run (an unhealthy lint context) - the always-on backstop that closes
## _first_invalid_expression's skip path.
func _first_structural_error_field() -> Control:
	for box: Dictionary in _expression_boxes():
		if not _structural_problem_of(box).is_empty():
			return box["field"] as Control
	return null


## What is structurally wrong with one box, as a sentence, or "". A vector axis may not be blank: an
## empty axis writes `Vector2(, 3)`, which no reading of it compiles.
func _structural_problem_of(box: Dictionary) -> String:
	var field: Control = box["field"] as Control
	var text: String = str(box["text"])
	if field is LineEdit and not box.has("key") and text.strip_edges().is_empty():
		return EventSheetL10n.translate("An axis cannot be left blank.")
	return EventSheetGDScriptLint.structural_syntax_error(text)


## The field that should block Apply, with its message, or {} when clear. Three gates, strongest
## first: a structural error (always wrong, no context needed), the symbol-aware compile check (when the
## lint context is healthy), and the shared per-parameter check - a required field left blank, a name
## that is not a variable - which is the SAME answer the reason beside OK is already showing.
func _blocking_expression_field(while_typing: bool = false) -> Dictionary:
	for key: Variant in _fields.keys():
		var refused: Dictionary = load(TYPED_SLOT).refusal(self, str(key))
		if not refused.is_empty():
			return {"field": _focus_target_of(_fields[key] as Control), "message": "✗ %s" % str(refused["body"]),
				"reason": str(refused["reason"])}
	var structural_field: Control = _first_structural_error_field()
	if structural_field != null:
		var structural_message: String = ""
		for box: Dictionary in _expression_boxes():
			if box["field"] == structural_field:
				structural_message = _structural_problem_of(box)
		return {"field": structural_field, "message": "✗ %s" % structural_message}
	var invalid_field: Control = _first_invalid_expression() if _lint_context_healthy() else null
	if invalid_field != null:
		return {"field": invalid_field, "message": "✗ An expression doesn't compile - fix it before applying."}
	var wrong_kind: Dictionary = _blocking_type_finding(while_typing)
	if not wrong_kind.is_empty():
		return wrong_kind
	var swap_note: Dictionary = _swap_type_note()
	if not swap_note.is_empty() and not _unwritten(SWAP_SECOND_FIELD):
		# Said once, under the field: the strip and the reason beside OK stay quiet about it.
		return {"field": _focus_target_of(_fields[SWAP_SECOND_FIELD] as Control), "message": "✗ %s" % str(swap_note["body"]),
			"reason": "", "quiet": true}
	var no_node: Dictionary = _node_missing_note()
	if not no_node.is_empty() and not _unwritten("target"):
		return {"field": _focus_target_of(_fields["target"] as Control), "message": "✗ %s" % str(no_node["body"]),
			"reason": "", "quiet": true}
	return _blocking_param_note()


## The first expression field whose value is the wrong KIND for where it is written (the type check's
## errors only - a warning, or "cannot be known yet", never blocks), as {field, message, reason}, or {}.
func _blocking_type_finding(while_typing: bool = false) -> Dictionary:
	for key: Variant in _fields.keys():
		var field: Variant = _fields[key]
		if not (field is Control) or not is_instance_valid(field) or _unwritten(str(key)) or not _is_type_checked(str(key), field as Control):
			continue
		# A field still being typed into is judged when the typing pauses, not on each key.
		if while_typing and bool((field as Control).get_meta("type_check_waits", false)):
			continue
		var finding: Dictionary = _type_finding_for(str(key))
		if str(finding.get("level", "")) == EventSheetTypeCheck.LEVEL_ERROR:
			return {"field": field, "message": "✗ %s %s" % [str(finding.get("head", "")), str(finding.get("body", ""))],
				"reason": EventSheetL10n.translate("not written: %s") % str(finding.get("reason", ""))}
	return {}


## The first field the shared per-parameter check calls an ERROR (a required value left blank, a name
## that is not a variable), as {field, message, reason}, or {}. Warnings never block - they compile and
## only surprise. An expression field's own lint answer is not read here: that is the gate above, and it
## must stay skippable when the probe is unhealthy.
func _blocking_param_note() -> Dictionary:
	if _definition == null:
		return {}
	for key: Variant in _fields.keys():
		var field: Control = _fields[key]
		var param: Dictionary = _param_dict(str(key))
		if param.is_empty() or field == null or not is_instance_valid(field) or _unwritten(str(key)):
			continue
		var takes: String = str(EventSheetVariableOwners.VARIABLE_VERB_TAKES.get(_definition.id, ""))
		var note: Dictionary = EventSheetParamFieldFactory.validate(load(TYPED_SLOT).asked(self, str(key), param), str(_extract_value(field)),
			_variable_entries, _row_owner, takes, _lint_sheet(), _scope_names_for(_lint_sheet()))
		if str(note.get("level", "")) == EventSheetParamFieldFactory.LEVEL_ERROR:
			return {"field": _focus_target_of(field), "message": "✗ %s" % str(note.get("body", "")),
				"reason": str(note.get("reason", ""))}
	return {}


## The widget that should take focus for a field the gate refused: a vector's first axis box, the
## field itself for everything else.
func _focus_target_of(field: Control) -> Control:
	if field.has_meta("vector_axis_edits"):
		var axes: Array = field.get_meta("vector_axis_edits")
		if not axes.is_empty():
			return axes[0] as Control
	return field


## THE commit check for one value outside the dialog's own form - the sheet's inline value editor and
## the Properties bar ask this before writing, so a value the dialog would refuse is refused there too.
## `is_expression` is true when the parameter takes GDScript. Returns {} when the value may be written,
## else {message, reason} - the sentence for the status line and the short reason for beside a field.
## Warnings never block.
func blocking_problem_for(param: Dictionary, value: String, is_expression: bool, takes: String = "",
		template: String = "", values: Dictionary = {}) -> Dictionary:
	var sheet: EventSheetResource = _lint_sheet()
	if _variable_entries.is_empty() or _definition == null:
		_read_variable_context()
	if _definition == null:
		_scope_names_sheet = null
	var note: Dictionary = EventSheetParamFieldFactory.validate(param, value, _variable_entries, _row_owner,
		takes, sheet, _scope_names_for(sheet))
	if str(note.get("level", "")) == EventSheetParamFieldFactory.LEVEL_ERROR:
		return {"message": str(note.get("body", "")), "reason": str(note.get("reason", ""))}
	var refused: Dictionary = load(TYPED_SLOT).problem(self, param, template, value, values) \
		if is_expression or not template.is_empty() else {}
	if not refused.is_empty():
		return {"message": refused["body"], "reason": refused["reason"]}
	var arguments_slot: bool = slot_is_call_arguments(template, str(param.get("id", "")))
	if not is_expression and not arguments_slot:
		return {}
	if arguments_slot and not is_expression:
		return _type_problem_for(param, value, template, values, sheet)
	var structural: String = EventSheetGDScriptLint.structural_syntax_error(value)
	if not structural.is_empty():
		return {"message": structural, "reason": EventSheetL10n.translate("this will not compile")}
	if sheet == null or not _lint_context_healthy():
		return {}
	if not bool(EventSheetGDScriptLint.lint_expression(value, sheet, _scope_names_for(sheet)).get("ok", true)) \
			and not compiles_in_its_slot(template, str(param.get("id", "")), value, values,
				sheet, _scope_names_for(sheet)):
		return {"message": EventSheetL10n.translate("This is not an expression this sheet can compile."),
			"reason": EventSheetL10n.translate("this will not compile")}
	return _type_problem_for(param, value, template, values, sheet)


## What the kind-of-value check refuses in `value`, as the gate's {message, reason, ...}, or {}. The same
## check the dialog's field runs, so the sheet and the dialog never disagree about a wrong kind.
func _type_problem_for(param: Dictionary, value: String, template: String, values: Dictionary,
		sheet: EventSheetResource) -> Dictionary:
	if sheet == null:
		return {}
	var finding: Dictionary = EventSheetTypeCheck.check_field(template, str(param.get("id", "")), value, values,
		sheet, _scope_names_for(sheet), _sheet_host_node(),
		str(_definition.metadata.get("member_template", "")) if _definition != null else "")
	if str(finding.get("level", "")) == EventSheetTypeCheck.LEVEL_ERROR:
		return {"message": "%s %s" % [str(finding.get("head", "")), str(finding.get("body", ""))],
			"reason": EventSheetL10n.translate("not written: %s") % str(finding.get("reason", "")),
			"head": str(finding.get("head", "")), "original": str(finding.get("original", "")),
			"fixes": finding.get("fixes", [])}
	return {}


## True unless the lint probe script ITSELF is broken (a sheet variable shadowing a host
## member makes the probe unparseable, so every expression "fails" and the OK
## guardrail would lock the user out - verified by linting a bare literal).
func _lint_context_healthy() -> bool:
	if not _lint_context_provider.is_valid():
		return true
	var baseline_sheet: EventSheetResource = _lint_context_provider.call() as EventSheetResource
	return bool(EventSheetGDScriptLint.lint_expression("0", baseline_sheet).get("ok", true))


## Why the compile check cannot run for this sheet, as a sentence, or "" when it can. The usual cause is
## a sheet variable named like a member of the host class (`position`, `name`): the probe declares it
## beside the host's own and cannot parse. Named so the reader can fix the one thing, rather than every
## expression silently going unchecked.
func _lint_unhealthy_reason() -> String:
	if _lint_context_healthy():
		return ""
	var sheet: EventSheetResource = _lint_sheet()
	var host_class: String = sheet.host_class if sheet != null and ClassDB.class_exists(sheet.host_class) else "Node"
	if sheet != null:
		for variable_name: Variant in sheet.variables.keys():
			var member: String = str(variable_name)
			if ClassDB.class_has_method(host_class, member) or _host_has_property(host_class, member):
				return EventSheetL10n.translate(
					"Expressions are not being compile-checked: the sheet variable %s has the same name as a member of %s. Rename it to turn the check back on.") \
					% [member, host_class]
	return EventSheetL10n.translate(
		"Expressions are not being compile-checked: this sheet's own code does not compile. Fix the sheet first to turn the check back on.")


static func _host_has_property(host_class: String, member: String) -> bool:
	for property: Dictionary in ClassDB.class_get_property_list(host_class):
		if str(property.get("name")) == member:
			return true
	return false


## One committed value with its UNIT settled, for an angle field - and untouched for every other
## field there is. A plain number is degrees and these templates write the `deg_to_rad` themselves,
## so a plain number is stored exactly as it was typed; a reader who wrote PI or said "rad" gets the
## one conversion that makes their own expression true, rather than having their radians silently
## read as degrees. Nothing is stored twice and nothing is guessed: the value IS the code.
func _angled(key: String, value: Variant) -> Variant:
	if not (value is String) or str((_param_dicts.get(key, {}) as Dictionary).get("hint", "")) \
			!= EventForgeAngleUnits.LENS_HINT:
		return value
	return EventForgeAngleUnits.stored(str(value), EventForgeAngleUnits.DEGREES)


func _on_confirmed() -> void:
	if _definition == null or _apply_blocked:
		return
	# Guardrail (event-sheet-style): block the commit while any expression is malformed. A structural
	# syntax error (unbalanced brackets / unterminated string) blocks ALWAYS; a symbol-aware lint error
	# blocks when the lint context is healthy.
	var blocker: Dictionary = _blocking_expression_field()
	if not blocker.is_empty():
		if _help_strip != null and not bool(blocker.get("quiet", false)):
			_help_strip.show_note(EventSheetL10n.translate("Cannot be written"),
				str(blocker.get("message", "")), EventSheetParamFieldFactory.LEVEL_ERROR)
		if _ok_reason != null and not bool(blocker.get("quiet", false)):
			_ok_reason.text = str(blocker.get("reason", EventSheetL10n.translate("this will not compile")))
			_ok_reason.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_ERROR))
		_say_at_field(blocker)
		(blocker.get("field") as Control).grab_focus()
		if _dialog != null and is_instance_valid(_dialog) and _dialog.is_inside_tree():
			_dialog.call_deferred("popup_centered")
		return
	# Shift with Done (or Enter) applies and goes back for another, in the append modes.
	_commit(Input.is_key_pressed(KEY_SHIFT) and _appends())


## Whether this window adds a new row to an event, so it can be asked for another.
func _appends() -> bool:
	return str(_context.get("mode", "")) in ["append_condition", "append_action"]


## A refused value is said under its own box, when nothing there says it yet.
func _say_at_field(blocker: Dictionary) -> void:
	for key: Variant in _rows.keys():
		var field: Variant = _fields.get(key)
		if field != blocker.get("field"):
			continue
		var note: EventSheetPopupUI.StateNote = (_rows[key] as Dictionary)["note"]
		if not note.visible:
			note.say(str(blocker.get("message", "")).trim_prefix("✗ "), EventSheetParamFieldFactory.LEVEL_ERROR)


## Shared apply path for OK and Shift+OK. When chaining, the context
## carries chain_add so the dock reopens the picker in the same append mode; the
## values are remembered either way.
func _commit(chain: bool) -> void:
	var values: Dictionary = {}
	for key: Variant in _fields.keys():
		values[str(key)] = _lens_rewritten(str(key), _angled(str(key), _extract_value(_fields[key])))
	var written: Dictionary = values.duplicate(true)
	for key: Variant in _batch_apply_checks.keys().filter(_unwritten):
		written.erase(key)
	_remembered_values[_definition.id] = written
	values = with_chain_defaults(_definition, values)
	# Recent values: every committed STRING value joins its parameter's project-wide ring, so the
	# suggestion combo can offer it next time (bools/checkboxes have nothing worth ringing).
	for key: Variant in values.keys():
		if values[key] is String and not _unwritten(str(key)):
			EventSheetRecentParamValues.record(_definition.provider_id, _definition.id, str(key), str(values[key]))
	var context: Dictionary = _context.duplicate(true)
	if chain:
		context["chain_add"] = true
	# Batch edit: only the checked params overwrite the other instances - the apply step
	# leaves every unchecked key at each instance's own value.
	if not _batch_apply_checks.is_empty():
		var apply_keys: Array = []
		for check_key: Variant in _batch_apply_checks.keys():
			var check: CheckBox = _batch_apply_checks[check_key]
			if is_instance_valid(check) and check.button_pressed:
				apply_keys.append(str(check_key))
		context["batch_apply_params"] = apply_keys
	var emit_definition: ACEDefinition = _definition
	_definition = null
	_context.clear()
	# Commit-time validators (the generic per-hint seam - EventSheets.register_param_commit_
	# validator): the first field whose validator asks for confirmation defers the emit
	# into ONE shared prompt machinery. The feature-tag nudge registers through this seam.
	var prompt: Dictionary = _first_commit_validation_prompt(values)
	if not prompt.is_empty() and _dialog != null and _dialog.is_inside_tree():
		_prompt_commit_validation(prompt, emit_definition, values, context)
		return
	params_confirmed.emit(emit_definition, values, context)


var _commit_validation_prompt: ConfirmationDialog = null


## A field whose reading lens has a commit validator may put the typed text right before it is stored
## (a percentage typed as 50% stored as 0.5). The validator answers {"value": text}; any other answer
## leaves the text as typed. A value that is not text (a number from a spin box, a tick) has no text to
## rewrite and comes back as it was.
func _lens_rewritten(key: String, value: Variant) -> Variant:
	if not (value is String):
		return value
	var text: String = value
	var lens: String = EventForgeValueLens.lens_of(_param_dict(key))
	if lens.is_empty():
		return text
	var validator: Callable = EXTENSION_REGISTRIES.param_commit_validator_for("lens:" + lens)
	if not validator.is_valid():
		return text
	var answer: Variant = validator.call(text)
	if answer is Dictionary and (answer as Dictionary).has("value"):
		return str((answer as Dictionary)["value"])
	return text


## The first committed field whose hint-registered validator returns a prompt spec
## ({} when every field passes). Validators see the raw committed String value.
func _first_commit_validation_prompt(values: Dictionary) -> Dictionary:
	for key: Variant in values.keys():
		var validator: Callable = EXTENSION_REGISTRIES.param_commit_validator_for(_hint_of(str(key)))
		if not validator.is_valid():
			continue
		var prompt: Variant = validator.call(str(values[key]))
		if prompt is Dictionary and not (prompt as Dictionary).is_empty():
			return prompt
	return {}


## The ONE deferred-commit prompt, in the shape every quick question takes: whichever way it closes -
## the main button, Keep As Is, Esc or the close box - the deferred params_confirmed lands exactly
## once; on_confirm runs only on the main button. Dropping any exit path would silently lose the
## user's already-committed edit. The spec's keys are the commit-validator seam's: title, message,
## confirm_text, cancel_text, on_confirm, and an optional note.
func _prompt_commit_validation(prompt: Dictionary, definition: ACEDefinition, values: Dictionary, context: Dictionary) -> void:
	if _commit_validation_prompt != null and is_instance_valid(_commit_validation_prompt):
		_commit_validation_prompt.queue_free()
	var on_confirm: Callable = prompt.get("on_confirm", Callable())
	var finished: Dictionary = {"done": false}
	var finish_commit: Callable = func(confirmed_choice: bool) -> void:
		if finished["done"]:
			return
		finished["done"] = true
		if confirmed_choice and on_confirm.is_valid():
			on_confirm.call()
		params_confirmed.emit(definition, values, context)
	_commit_validation_prompt = load(SMALL_PROMPT_PATH).open(_dialog.get_parent(), {
		"title": str(prompt.get("title", EventSheetL10n.translate("Check this value"))),
		"say": str(prompt.get("message", "")),
		"note": str(prompt.get("note", "")),
		"main": str(prompt.get("confirm_text", EventSheetL10n.translate("OK"))),
		"cancel": str(prompt.get("cancel_text", EventSheetL10n.translate("Keep As Is"))),
		"on_main": finish_commit.bind(true),
		"on_cancel": finish_commit.bind(false),
	})
	_commit_validation_prompt.tree_exiting.connect(finish_commit.bind(false))


func _on_custom_action(action: StringName) -> void:
	if str(action) == BACK_ACTION:
		var definition: ACEDefinition = _definition
		var context: Dictionary = _context.duplicate(true)
		_close()
		back_requested.emit(definition, context)
		return


func _set_back_visible(visible: bool) -> void:
	if _back_button != null:
		_back_button.visible = visible

# ── The Expressions panel ───────────────────────────────────────────────────
# The visual expression builder beside the form lives in its own file - see ACEParamsExpressionPicker
# (ace_params_expression_picker.gd); tests reach it as `_expression_picker` and its statics by its
# own class name.


# ── Helpers ─────────────────────────────────────────────────────────────────


func _resolve_variable_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if not _variable_names_provider.is_valid():
		return names
	var result: Variant = _variable_names_provider.call()
	if result is PackedStringArray:
		return result
	if result is Array:
		for entry in result:
			names.append(str(entry))
	return names


func _came_from_picker() -> bool:
	# The dock sets from_picker when this dialog is opened from a picker selection.
	return bool(_context.get("from_picker", false))


## Whether Back can return to a picker: the add flow (from_picker) OR a row edit, which opens in a
## replace_* mode the picker understands - so editing an action/expression can also go back to swap
## the ACE, exactly like editing a condition already does (it routes through the replace-picker).
func _can_return_to_picker() -> bool:
	if _came_from_picker():
		return true
	return str(_context.get("mode", "")) in ["replace_condition", "replace_action", "replace_trigger"]


func _close() -> void:
	if _dialog != null:
		_dialog.hide()


func _is_reedit_flow() -> bool:
	var mode: String = str(_context.get("mode", ""))
	return mode.begins_with("replace")


# ── The strip that explains the focused parameter ────────────────────────────────────────────
#
# The strip under the rows says what the FOCUSED parameter takes, what is wrong with it, and the line
# of code the row becomes; the window's title and head say which object and which action.


## What stands in for a row's own token in the IN CODE echo. The real one is minted when the row is
## applied (a fresh token per row, so two Blend Toward rows never share a tween variable), which is
## after this window closes - so the echo names the slot in words rather than leaking the template's
## `{uid}` mark, which is not GDScript and is never what the file holds.
const PREVIEW_UID: String = "row"


## The row's values with the blank optional arguments that stand before a given one filled from their
## declared defaults, so a later optional argument never leaves a gap in the middle of the call.
static func with_chain_defaults(definition: ACEDefinition, values: Dictionary) -> Dictionary:
	var template: String = str(definition.metadata.get("codegen_template", ""))
	if not template.contains("{,"):
		return values
	var defaults: Dictionary = {}
	for parameter: Variant in definition.parameters:
		if parameter is Dictionary:
			defaults[str((parameter as Dictionary).get("id", ""))] = str((parameter as Dictionary).get("default_value", ""))
	return EventSheetActionCodegen.settle_optional_commas(template, values, defaults)


## The line the compiler will write for this row, with the values as typed - produced BY the
## emitter, from a throwaway row, so the dialog cannot promise a spelling the compiler would not
## use. "" for a definition whose kind has no line of its own.
static func row_code_line(definition: ACEDefinition, values: Dictionary, starting: Dictionary = {}) -> String:
	if definition == null:
		return ""
	values = with_chain_defaults(definition, values)
	# A Reset row's value is the declaration's, so its line is the one the compiler will write from
	# the open sheet's declarations rather than the template with its slot still in it.
	var reset_template: String = str(definition.metadata.get("codegen_template", ""))
	if definition.ace_type == ACEDefinition.ACEType.ACTION and (
			reset_template.contains("{%s}" % EventSheetActionCodegen.STARTING_VALUE_SLOT)
			or reset_template.contains("{%s}" % EventSheetActionCodegen.EVERY_STARTING_VALUE_SLOT)):
		var reset: ACEAction = ACEAction.new()
		reset.provider_id = definition.provider_id
		reset.ace_id = definition.id
		reset.params = values.duplicate()
		reset.codegen_template = reset_template
		return EventSheetActionCodegen.starting_value_line(reset, starting)
	match definition.ace_type:
		ACEDefinition.ACEType.CONDITION:
			var condition: ACECondition = ACECondition.new()
			condition.provider_id = definition.provider_id
			condition.ace_id = definition.id
			condition.params = values.duplicate()
			condition.folds_literals = true
			var expression: String = EventSheetConditionCodegen.generate_condition(condition).replace("{uid}", PREVIEW_UID)
			return "" if expression.strip_edges().is_empty() else "if %s:" % expression
		ACEDefinition.ACEType.ACTION:
			var action: ACEAction = ACEAction.new()
			action.provider_id = definition.provider_id
			action.ace_id = definition.id
			action.params = values.duplicate()
			action.folds_literals = true
			return EventSheetActionCodegen.generate_action(action).strip_edges().replace("{uid}", PREVIEW_UID)
	# An expression (and a trigger's parameters) has no statement of its own - the template with
	# the values in it IS what the row contributes to whatever line encloses it.
	var template: String = str(definition.metadata.get("codegen_template", ""))
	if template.strip_edges().is_empty():
		return ""
	# A STATED CHOICE picks a SHAPE, not a value, so the choice is collapsed before the values are
	# dropped in - exactly as the compiler does it. Without this the echo showed the template's own
	# `{?key=word}` marks, which is the one thing an echo must never do: it would be reading out a
	# line the file will not hold.
	template = EventSheetActionCodegen.collapse_optional_segments(template, values)
	for key: Variant in values.keys():
		template = template.replace("{%s}" % str(key), str(values[key]))
	return template


## What a Set value row says about itself when its line is the one Reset Variable writes - the
## variable set to exactly the value its declaration starts it on. A Reset row leaves a plain
## assignment in the file, so the file reopens as Set value; this is where the reader is told which row
## wrote it, at the moment they open it. "" for every other row and every other value. The variable is
## named exactly as the code writes it.
static func reset_reading(definition: ACEDefinition, values: Dictionary, starting: Dictionary) -> String:
	if definition == null or definition.provider_id != "Core" or definition.id != "SetVar":
		return ""
	var variable_name: String = str(values.get("var_name", "")).strip_edges()
	if not starting.has(variable_name):
		return ""
	if str(values.get("value", "")).strip_edges() != str((starting[variable_name] as Dictionary).get("value", "")).strip_edges():
		return ""
	return EventSheetL10n.translate("%s back to its starting value - the line Reset Variable writes") % variable_name


## Every field's value as the row would carry it - the same read the commit path does, so what the
## title shows and what OK writes are one answer.
func _current_values() -> Dictionary:
	var values: Dictionary = {}
	for key: Variant in _fields.keys():
		if is_instance_valid(_fields[key]):
			values[str(key)] = str(_extract_value(_fields[key]))
	return values


## The catalog of variables this row can see, read once per open. own_entries is the cheap half of
## EventSheetVariableOwners on purpose: the whole catalog walks every row and reads every autoload's
## script, which is not something to do while somebody is typing.
func _read_variable_context() -> void:
	var sheet: EventSheetResource = _lint_sheet()
	_variable_entries = EventSheetVariableOwners.own_entries(sheet) if sheet != null else ([] as Array[Dictionary])
	if sheet != null:
		_variable_entries.append_array(load("res://addons/eventsheet/editor/dock/global_variable_window.gd").offered_globals(sheet))
	_row_owner = EventSheetVariableOwners.owner_of_sheet(sheet) if sheet != null else ""


## Re-reads the catalog and re-checks every field. Runs when focus returns to this dialog, because
## the variable a fix went off to add exists by then.
func _refresh_variable_context() -> void:
	if _definition == null:
		return
	_read_variable_context()
	# Adding the variable put a copy of the sheet in its place: the row goes to the event that is in it now.
	if _context.get("selected_resource") is Resource:
		var live: Resource = load("res://addons/eventsheet/editor/dock/live_rows.gd").find(_lint_sheet(), _context["selected_resource"])
		if live != null:
			_context["selected_resource"] = live
	# A form that had no variable to offer is built again once there is one, with what the other fields hold.
	for key: Variant in _fields:
		var field: Variant = _fields[key]
		if field is LineEdit and is_instance_valid(field) and (field as LineEdit).has_meta("awaits_variable"):
			_variable_names = _resolve_variable_names()
			if not _variable_names.is_empty():
				var held: Dictionary = _current_values()
				held.erase(str(key))
				open_with_values.call_deferred(_definition, _context, held)
				return
	_refresh_live_reading()


## The IN CODE line, the notes under the rows and the reason beside Done - everything that reads the
## values rather than describing a field. Called on every change of every field.
func _refresh_live_reading() -> void:
	if _definition == null or _dialog == null:
		return
	var values: Dictionary = _current_values()
	if _help_strip != null:
		var starting: Dictionary = EventSheetCompiler.declared_starting_values(_lint_sheet())
		_help_strip.set_reading(reset_reading(_definition, values, starting),
			row_code_line(_definition, values, starting))
	for caption: Callable in _choice_captions:
		caption.call()
	_requeue_type_checks()
	_refresh_notes()


## The strip for whichever parameter is focused, the sentence under each row that has a problem, and
## the reason beside Done: the strongest problem any field has, so a red field is never hidden behind
## an amber one.
func _refresh_notes() -> void:
	if _help_strip != null and not _focused_key.is_empty():
		_describe_field(_focused_key)
	var strongest: Dictionary = {}
	var clash: String = _dimension_clash()
	var clash_said: bool = false
	for key: Variant in _fields.keys():
		var note: Dictionary = _note_for(str(key))
		var level: String = str(note.get("level", ""))
		var problem: bool = level in [EventSheetParamFieldFactory.LEVEL_ERROR, EventSheetParamFieldFactory.LEVEL_WARNING]
		# A kind-of-value finding marks its own characters in the field, so the whole text is not tinted too.
		_tint_field(_fields[key] as Control, level if problem and not (bool(note.get("underline", false)) and _fields[key] is TextEdit) else "")
		var row_note: EventSheetPopupUI.StateNote = (_rows.get(str(key), {}) as Dictionary).get("note")
		if row_note != null:
			var said: String = str(note.get("row_body", note.get("body", ""))) if problem else ""
			if level == EventSheetParamFieldFactory.LEVEL_ERROR and not clash.is_empty():
				said = "" if clash_said else clash
				clash_said = true
			row_note.say(said, level)
			_say_row_fixes(str(key), note if problem and clash.is_empty() else {})
			# A warning the scene has about this value stands at its field whether or not it has focus.
			if not problem:
				var scene_note: Dictionary = _scene_verb_note(str(key), _param_dict(str(key)))
				if str(scene_note.get("level", "")) == EventSheetPopupUI.HelpStrip.TONE_WARNING:
					row_note.say(str(scene_note.get("body", "")), str(scene_note.get("level", "")))
		if note.is_empty():
			continue
		if strongest.is_empty() or level == EventSheetParamFieldFactory.LEVEL_ERROR:
			strongest = note
	if _ok_reason != null:
		_ok_reason.text = str(strongest.get("reason", ""))
		_ok_reason.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(str(strongest.get("level", ""))))
		_ok_reason.tooltip_text = ""
		_ok_reason.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# The compile check could not run for this sheet: say so quietly beside OK rather than letting
		# every expression look checked. Any real problem above it keeps the slot.
		if strongest.is_empty() and not _lint_paused_reason.is_empty():
			_ok_reason.text = EventSheetL10n.translate("compile check paused")
			_ok_reason.tooltip_text = _lint_paused_reason
			_ok_reason.mouse_filter = Control.MOUSE_FILTER_STOP
		elif strongest.is_empty() and not _type_paused_reason().is_empty():
			# The sheet's types could not be written into the stand-in script, so kinds of value are not
			# being checked: said quietly, with Godot's reason on hover, never as a red field.
			_ok_reason.text = EventSheetL10n.translate("compile check paused")
			_ok_reason.tooltip_text = EventSheetL10n.translate("The sheet's variables and functions could not be written with their types, so the kind of each value is not being checked. Godot says: %s") % _type_paused_reason()
			_ok_reason.mouse_filter = Control.MOUSE_FILTER_STOP
	_say_window_state(strongest)


## The one-click answers to what is wrong with a field, under that field for as long as it is wrong.
func _say_row_fixes(key: String, note: Dictionary) -> void:
	var row: Dictionary = _rows.get(key, {})
	if not row.has("under"):
		return
	var bar: HBoxContainer = row.get("fixbar")
	var offers: Array = _fix_offers(key, note)
	if bar == null:
		if offers.is_empty():
			return
		bar = HBoxContainer.new()
		(row["under"] as Control).add_child(bar)
		row["fixbar"] = bar
	for old: Node in bar.get_children():
		bar.remove_child(old)
		old.queue_free()
	for offer: Dictionary in offers:
		var button: Button = Button.new()
		button.text = str(offer["text"])
		button.pressed.connect(offer["pressed"] as Callable)
		bar.add_child(button)
	bar.visible = not offers.is_empty()


## Done is off while a value would be refused, and only the paused check is said in words: a
## problem is already said under its field.
func _say_window_state(strongest: Dictionary) -> void:
	var refused: bool = str(strongest.get("level", "")) == EventSheetParamFieldFactory.LEVEL_ERROR \
		and not _blocking_expression_field(true).is_empty()
	var done: Button = _dialog.get_ok_button()
	done.disabled = _apply_blocked or refused
	done.tooltip_text = str(strongest.get("reason", "")) if refused else (
		EventSheetL10n.translate("Shift+click or Shift+Enter to apply and add another.")
		if _appends() else "")
	if _ok_reason != null:
		_ok_reason.visible = strongest.is_empty() and not _ok_reason.text.is_empty()
	# What the row's own values change about a field's hover (a spawn limit, where a launch keeps speed).
	_say_field_tooltips()


## The field itself wears its note's colour, so the trouble is visible from the field the eye is
## already on rather than only at the foot. A field with nothing wrong keeps the theme's own ink -
## removed rather than set back to a guess at what the theme uses.
func _tint_field(field: Control, level: String) -> void:
	if field == null or not is_instance_valid(field):
		return
	if level.is_empty():
		field.remove_theme_color_override("font_color")
	else:
		field.add_theme_color_override("font_color", EventSheetPopupUI.tone_color(level))


## What is wrong with one parameter's value, or {}. An expression field's own lint answer comes
## first (it was computed as the field was typed and knows things a table cannot), then the shared
## per-parameter checks.
func _note_for(key: String) -> Dictionary:
	if _unwritten(key):
		return {}
	var refused: Dictionary = load(TYPED_SLOT).refusal(self, key)
	if not refused.is_empty():
		return {"level": EventSheetParamFieldFactory.LEVEL_ERROR, "body": refused["body"], "reason": refused["reason"],
			"heading": EventSheetParamFieldFactory.strip_heading(_param_dict(key), EventSheetL10n.translate("needed")),
			"fixes": []}
	# What the type check last found for this text, if it has run: an error outranks every other note, a
	# "cannot be known yet" note only speaks when nothing else has anything to say.
	var type_finding: Dictionary = {}
	var cached: Variant = _type_findings.get(key, null)
	var field: Variant = _fields.get(key, null)
	if cached is Dictionary and field is Control and is_instance_valid(field) \
			and str((cached as Dictionary).get("signature", "")) == _type_signature(key, field as Control):
		type_finding = (cached as Dictionary).get("finding", {})
	if str(type_finding.get("level", "")) == EventSheetTypeCheck.LEVEL_ERROR:
		return _type_note(type_finding, key)
	var lint_note: Dictionary = _field_notes.get(key, {})
	if not lint_note.is_empty():
		return lint_note
	var param: Dictionary = _param_dict(key)
	if param.is_empty() or not is_instance_valid(_fields.get(key, null)):
		return {}
	if key == "target":
		var no_node: Dictionary = _node_missing_note()
		if not no_node.is_empty():
			return no_node
	# Swap's two lists must hold the same kind of item: said on the second field, in one line.
	if key == SWAP_SECOND_FIELD:
		var swap_note: Dictionary = _swap_type_note()
		if not swap_note.is_empty():
			return swap_note
	var takes: String = str(EventSheetVariableOwners.VARIABLE_VERB_TAKES.get(_definition.id, "")) if _definition != null else ""
	var checked: Dictionary = EventSheetParamFieldFactory.validate(load(TYPED_SLOT).asked(self, key, param), str(_extract_value(_fields[key])),
		_variable_entries, _row_owner, takes, _lint_sheet(), _scope_names_for(_lint_sheet()))
	if checked.is_empty() and str(type_finding.get("level", "")) == EventSheetTypeCheck.LEVEL_NOTE:
		return _type_note(type_finding)
	return checked


## The second list of a Swap row. The first is `var_name`, the same name every other Array row gives its list.
const SWAP_SECOND_FIELD: String = "other"
const SWAP_ACE_ID: String = "ArraySwap"


## The note a Swap row wears while its two lists are typed arrays of different element types: one line
## naming both types. {} for every other row, and for a swap Godot would accept (an untyped array on
## either side is the plain Array every row takes). An error, so it also blocks OK.
func _swap_type_note() -> Dictionary:
	if _definition == null or _definition.id != SWAP_ACE_ID:
		return {}
	var first: Variant = _fields.get("var_name", null)
	var second: Variant = _fields.get(SWAP_SECOND_FIELD, null)
	if not (first is Control) or not (second is Control) or not is_instance_valid(first) or not is_instance_valid(second):
		return {}
	var sentence: String = EventSheetArrayTypes.swap_problem(_lint_sheet(),
		str(_extract_value(first as Control)), str(_extract_value(second as Control)))
	if sentence.is_empty():
		return {}
	return {
		"level": EventSheetParamFieldFactory.LEVEL_ERROR,
		"heading": EventSheetL10n.translate("different types"),
		"body": sentence,
		"reason": "",
		"fixes": [],
		"row_only": true,
	}


## What an empty "On node" says when the row is for a class this sheet's node is not one of: which class to
## choose. Only while a row is being added, so one that is already in the sheet can always be edited.
func _node_missing_note() -> Dictionary:
	var field: Variant = _fields.get("target", null)
	var sheet: EventSheetResource = _lint_sheet()
	if _definition == null or sheet == null or _is_reedit_flow() or not (field is Control) or not is_instance_valid(field) \
			or not str(_extract_value(field as Control)).strip_edges().is_empty() \
			or not load("res://addons/eventsheet/editor/row_search.gd").is_for_another_class(_definition, str(sheet.host_class)):
		return {}
	var node_type: String = str(_definition.metadata["node_type"])
	return {
		"level": EventSheetParamFieldFactory.LEVEL_ERROR,
		"heading": EventSheetL10n.translate("no node"),
		"body": EventSheetL10n.agree_article(EventSheetL10n.agree_article(EventSheetL10n.translate("This sheet's node is a %s. Choose a %s.")
			% [sheet.host_class, node_type], node_type), str(sheet.host_class)),
		"reason": "",
		"fixes": [],
		"row_only": true,
	}


## Points the strip at one parameter: its description and what its kind of field takes, or - when
## something is wrong with the value - the complaint, in the tone it deserves, with the fixes.
func _describe_field(key: String) -> void:
	_describe_field_note(key)
	_say_godots_words(key)


## The line under the strip that holds Godot's own message for a finding that came from Godot: the
## sentence above it is the plain form, this is exactly what the script editor would have said. Made on
## first use, empty (hidden) when the focused field has nothing from Godot to quote.
func _say_godots_words(key: String) -> void:
	if _help_strip == null:
		return
	var original: String = str(_note_for(key).get("original", ""))
	if _godot_says == null:
		if original.is_empty():
			return
		_godot_says = _help_strip.add_line(EventSheetL10n.translate("Godot says"))
		var mono: Font = EventSheetPopupUI.editor_font("doc_source")
		if mono != null:
			_godot_says.add_theme_font_override("font", mono)
	_help_strip.set_line(_godot_says, original)
	var row: Dictionary = _rows.get(key, {})
	if row.has("note") and not original.is_empty():
		(row["note"] as Control).tooltip_text = "%s %s" % [EventSheetL10n.translate("Godot says:"), original]


var _godot_says: Label = null


## Puts what belongs under the focused box there: its line, when its value cannot be guessed, and
## the one-click fixes.
func _show_row_extras(key: String) -> void:
	for row_key: Variant in _rows.keys():
		var said: Label = (_rows[row_key] as Dictionary).get("said")
		if said != null:
			said.visible = str(row_key) == key
	_place_fixes((_rows.get(key, {}) as Dictionary).get("under"))


func _describe_field_note(key: String) -> void:
	if _help_strip == null:
		return
	_focused_key = key
	_show_row_extras(key)
	var param: Dictionary = _param_dict(key)
	var note: Dictionary = _note_for(key)
	# A refusal that is said under its field (the swap's two types) does not say it again here: the
	# strip keeps describing the field.
	if bool(note.get("row_only", false)):
		note = {}
	if note.is_empty():
		# A Spawn row is the one row that edits the SCENE as well as itself, so the two things
		# the scene has to say about it are said while the field that decides them still has focus.
		# A filtered touch trigger teaches the one thing its author has to know while the With
		# field is open: whether this node stops what arrives or only notices it. The two answers
		# are the two sides the same signal is filed under, so the row itself says which it is.
		var touch_note: String = _touch_filter_note(key)
		if not touch_note.is_empty():
			_help_strip.show_note(EventSheetParamFieldFactory.strip_heading(param),
				"%s  %s" % [EventSheetParamFieldFactory.strip_body(param, _row_owner), touch_note])
			return
		var layout_note: String = _layout_on_top_note(key)
		if not layout_note.is_empty():
			_help_strip.show_note(EventSheetParamFieldFactory.strip_heading(param),
				"%s  %s" % [EventSheetParamFieldFactory.strip_body(param, _row_owner), layout_note])
			return
		var arrival_note: String = _group_arrival_note(key)
		if not arrival_note.is_empty():
			_help_strip.show_note(EventSheetParamFieldFactory.strip_heading(param),
				"%s  %s" % [EventSheetParamFieldFactory.strip_body(param, _row_owner), arrival_note])
			return
		var scene_note: Dictionary = _scene_verb_note(key, param)
		if not scene_note.is_empty():
			_help_strip.show_note(EventSheetParamFieldFactory.strip_heading(param),
				str(scene_note.get("body", "")), str(scene_note.get("level", "")))
			return
		# Nothing is wrong, but there may still be a plainer way to read what was typed - and, for a
		# node reached by path, a shorter way to say WHICH node.
		var paused: String = ""
		if not _lint_paused_reason.is_empty() and _fields.get(key) is CodeEdit:
			paused = "  " + _lint_paused_reason
		_help_strip.show_note(EventSheetParamFieldFactory.strip_heading(param),
			EventSheetParamFieldFactory.strip_body(param, _row_owner) + paused,
			EventSheetPopupUI.HelpStrip.TONE_NORMAL,
			reading_offers() + _unique_name_offers(key) + _canvas_group_offers(key))
		return
	_help_strip.show_note(str(note.get("heading", "")), str(note.get("body", "")),
		str(note.get("level", "")), _fix_offers(key, note))
	# The field draws its own fixes under itself (see _say_row_fixes).
	_help_strip.fixes_row.visible = false


## The blocking-or-noticing lesson for a filtered touch trigger's With field, or "" for every
## other field of every other row. Read off the row's own node class, which is what the picker
## filed it under, so the sentence is about the node in front of the author rather than about
## collisions in general.
func _touch_filter_note(key: String) -> String:
	if _definition == null or key != CollisionFilters.GROUP_PARAM:
		return ""
	if not CollisionFilters.is_filtered(_definition.id):
		return ""
	return _node_kind_note()


## The lesson Add Layout On Top's Layout field teaches, or "" for every other field of every other
## row. A menu put over the running game is almost always put there by the same event that pauses
## it, and a paused tree stops the menu too unless the menu's OWN root node says otherwise - so the
## author meets that fact while the field deciding which layout goes on top still has focus, and
## learns the row it pairs with in the same breath.
##
## SAID, NOT DONE. Nothing here writes a Process Mode into anybody's scene. The row emits the three
## lines it names and no more, because a dialog that silently edited a `.tscn` on OK would be a
## magic the author cannot see, undo, or reason about later.
func _layout_on_top_note(key: String) -> String:
	if _definition == null or _definition.id != LAYOUT_ON_TOP_ACE_ID or key != LAYOUT_ON_TOP_PARAM:
		return ""
	return EventSheetL10n.translate("A scene added over a paused game is paused with it: set its own root node's Process Mode to Always (or When Paused) for it to work while paused. Pause The Game is the row this one pairs with.")


## The two facts On Node Joins Group and On Node Leaves Group owe their author, said while the Group
## field they are about still has focus, or "" for every other field of every other row.
##
## THE COST: the guard runs for EVERY node entering or leaving the world, not only for members of the
## group named. At the scale a game moves nodes around at that is nothing; inside a particle storm it
## is the wrong tool, and the author should learn that here rather than from a profiler later.
##
## THE TIMING: a group written into a scene file is already set when the node enters the tree, so the
## guard sees it. A group a script adds AFTER add_child is not there yet when the join is announced,
## and that node is simply not matched - which is the one surprise this trigger has, so it is stated
## rather than left to be discovered.
##
## SAID, NOT DONE. Nothing here changes anybody's groups or edits a scene: the trigger connects the
## signal it names and no more.
func _group_arrival_note(key: String) -> String:
	if _definition == null or key != GROUP_ARRIVAL_ACES.GROUP_PARAM:
		return ""
	if not GROUP_ARRIVAL_ACES.is_arrival_trigger(_definition.id):
		return ""
	return EventSheetL10n.translate("The check runs for every node entering or leaving the world - nothing at the scale a game spawns things at, and the wrong tool inside a particle storm. A group set in the scene file is already there when the node arrives; a group a script adds after add_child is announced by the next node to join, not by that one.")


## The one line this row's own node class teaches: an area DETECTS, a character body is DRIVEN, a
## rigid body is THROWN, a static body STANDS. Read off the class the picker filed the row under, so
## the sentence is about the node in front of the author rather than about collisions in general.
func _node_kind_note() -> String:
	if _definition == null:
		return ""
	return EventSheetL10n.translate(
		CollisionFilters.kind_note(str(_definition.metadata.get("node_type", ""))))


## What the SCENE has to say about the field being filled in, as `{"body", "level"}`, or {} for
## every other field of every other row. Two answers, and only ever one at a time: the *Scene* field
## warns that the spawner does not list this scene yet and that pressing OK will add it, and the
## *Spawner* field says how many copies that spawner is allowed to be watching. Both are read from
## the `.tscn` through EventSheetSceneVerbs, so the dialog states a fact rather than deciding one.
func _scene_verb_note(key: String, param: Dictionary) -> Dictionary:
	var sheet: EventSheetResource = _lint_sheet()
	# Where a launched copy keeps its speed is a fact about the SCENE, not about the row: the field
	# offers all three answers and this says which one the named scene turns out to be. Asked first
	# because it is about a field of its own rows and nothing else reaches it.
	if _definition != null and EventSheetSceneVerbs.LAUNCH_ACE_IDS.has(_definition.id) \
			and key == EventSheetSceneVerbs.LAUNCH_PARAM:
		var launch: String = EventSheetSceneVerbs.launch_note(
			str(_current_values().get(EventSheetSceneVerbs.LAUNCH_SCENE_PARAM, "")))
		return {} if launch.is_empty() else {
			"body": "%s  %s" % [EventSheetParamFieldFactory.strip_body(param, _row_owner), launch],
			"level": EventSheetPopupUI.HelpStrip.TONE_NORMAL
		}
	if str(param.get("hint", "")) == EventSheetSceneVerbs.SCENE_HINT:
		var unlisted: String = EventSheetSceneVerbs.unlisted_scene_note(
			EventSheetSceneVerbs.unlisted_spawn_scene(sheet, _current_values()))
		return {} if unlisted.is_empty() else {
			"body": unlisted, "level": EventSheetPopupUI.HelpStrip.TONE_WARNING
		}
	if _definition == null or _definition.id != EventSheetSceneVerbs.SPAWN_ACE_ID \
			or key != EventSheetSceneVerbs.TARGET_PARAM:
		return {}
	var limit: String = EventSheetSceneVerbs.spawn_limit_note(sheet, _current_values())
	return {} if limit.is_empty() else {
		"body": "%s  %s" % [EventSheetParamFieldFactory.strip_body(param, _row_owner), limit],
		"level": EventSheetPopupUI.HelpStrip.TONE_NORMAL
	}


## The strip's own description before any field is focused: what the ACE is, and what this opening
## of the dialog is doing (adding a condition, editing a cell, batch-editing a selection).
func _describe_dialog_itself() -> void:
	if _help_strip == null or _definition == null:
		return
	var about: String = _definition.description.strip_edges()
	var doing: String = _build_hint_text().strip_edges()
	# Every touch row opens with its node class's own line. Which of the four families a row is filed
	# under decides what the author may expect of it - whether the thing that arrives is stopped, and
	# whether the arrival is reported at all - and that is the fact a beginner is missing while they
	# fill this form in, not while they read a guide later.
	if CollisionFilters.is_touch_trigger(_definition.id):
		var kind: String = _node_kind_note()
		if not kind.is_empty():
			about = kind if about.is_empty() else "%s  %s" % [about, kind]
	_help_strip.show_note(_definition.display_name,
		doing if about.is_empty() else "%s  %s" % [about, doing])
	_offer_learn_more()


## The way from this form to the guide section that teaches the row it is writing. The section is
## found by the ranking the Manual's search box uses, over a small baked table of the same titles and
## headings, so opening this form does not read the Manual - and a guide that renames a heading renames this link with it, and a verb the
## written corpus does not cover simply gets no link.
func _offer_learn_more() -> void:
	if _help_strip == null or _definition == null:
		return
	var section: Dictionary = GUIDE_HEADINGS.section_for(_definition.display_name)
	_learn_more = Callable()
	_learn_more_words = ""
	if section.is_empty():
		_help_strip.offer_learn_more("")
		return
	var doc_id: String = str(section.get("doc_id", ""))
	var anchor: String = str(section.get("anchor", ""))
	_learn_more_words = "%s  ·  %s" % [EventSheetL10n.translate("Learn more"), GUIDE_HEADINGS.section_line(section)]
	_learn_more = func() -> void: load(PUBLIC_API_PATH).open_docs(doc_id, anchor)
	_help_strip.offer_learn_more(_learn_more_words, _learn_more)


## ── The line you can type ────────────────────────────────────────────────────────────────────────
##
## The IN CODE line is a box. The boxes above it write it, and what is typed in it is read back by
## the same reading that opens a .gd file as rows (EventSheetCodeLine):
##   - the line is THIS row: the boxes are filled from it, the line stays exactly as typed, and a
##     sentence under it names the idea with a link to Godot's page;
##   - the line is ANOTHER row: the sentence says which, with a button to switch to it and one to
##     keep this row (the line goes back to what the boxes write);
##   - the line is code NO row writes: an action may keep it as a line of GDScript, the block a pasted
##     line becomes; a condition just says so.
## A value the boxes cannot show is said, because Done writes the boxes.
func _on_code_typed(text: String) -> void:
	if _definition == null or _help_strip == null:
		return
	var as_condition: bool = _definition.ace_type == ACEDefinition.ACEType.CONDITION
	var answer: Dictionary = EventSheetCodeLine.read(text, _registry, as_condition)
	match str(answer.get("kind", "")):
		EventSheetCodeLine.KIND_ROW:
			if EventSheetCodeLine.is_same_row(answer, _definition):
				_fill_boxes_from_code(answer["params"] as Dictionary, answer)
			else:
				_offer_other_row(answer)
		EventSheetCodeLine.KIND_NONE:
			_offer_keep_line(str(answer.get("line", text)), as_condition)
		_:
			_help_strip.code_line.say("")


## Writes a typed line's values into this window's boxes, leaving the typed line as it is.
func _fill_boxes_from_code(params: Dictionary, answer: Dictionary) -> void:
	_help_strip.code_line.hold = true
	for key: Variant in params.keys():
		_set_box_quietly(str(key), str(params[key]))
	_refresh_live_reading()
	_help_strip.code_line.hold = false
	var unheld: PackedStringArray = PackedStringArray()
	var now: Dictionary = _current_values()
	for key: Variant in params.keys():
		if now.has(key) and str(now[key]).strip_edges() != str(params[key]).strip_edges():
			unheld.append(_param_label(str(key)))
	var idea: String = EventSheetIdeaNames.idea_for_definition(_definition)
	var said: String = EventSheetIdeaNames.one_line(idea, "", EventSheetIdeaNames.search_for_verb(_definition, idea))
	var doors: Array = []
	if not idea.is_empty():
		doors.append({"text": EventSheetIdeaNames.lines(idea)[2] + "  " + char(0x2197), "flat": true,
			"pressed": func() -> void: OS.shell_open(EventSheetIdeaNames.url(idea))})
	if not unheld.is_empty():
		said = "%s\n%s" % [said, EventSheetL10n.translate("The boxes cannot show %s as typed, so Done writes what the boxes show.") % ", ".join(unheld)]
	_help_strip.code_line.say(said, doors)


## The line is a different row of the vocabulary: say which, and offer the switch.
func _offer_other_row(answer: Dictionary) -> void:
	var other: ACEDefinition = answer["definition"] as ACEDefinition
	var other_name: String = EventSheetL10n.translate(other.display_name)
	var this_name: String = EventSheetL10n.translate(_definition.display_name)
	var params: Dictionary = answer["params"] as Dictionary
	_help_strip.code_line.say(
		EventSheetL10n.translate("That line is a different row: %s. This window can only write %s.") % [other_name, this_name],
		[
			{"text": EventSheetL10n.translate("Switch to %s") % other_name, "pressed": func() -> void: _confirm_as(other, params)},
			{"text": EventSheetL10n.translate("Keep %s") % this_name, "pressed": _restore_typed_line},
		])


## The line is code no row writes. An action can stay a line of GDScript; a condition only says so.
func _offer_keep_line(line: String, as_condition: bool) -> void:
	var doors: Array = []
	var mode: String = str(_context.get("mode", ""))
	if not as_condition and mode in ["append_action", "replace_action"]:
		doors.append({"text": EventSheetL10n.translate("Keep as GDScript"), "pressed": func() -> void: _keep_typed_line(line)})
	doors.append({"text": EventSheetL10n.translate("Keep %s") % EventSheetL10n.translate(_definition.display_name), "pressed": _restore_typed_line})
	_help_strip.code_line.say(EventSheetL10n.translate("No row writes that line, so it can only stay code."), doors)


## Back to the line the boxes write, and the note cleared.
func _restore_typed_line() -> void:
	if _definition == null or _help_strip == null:
		return
	_help_strip.code_line.say("")
	_help_strip.code_line.put(row_code_line(_definition, _current_values(), EventSheetCompiler.declared_starting_values(_lint_sheet())))


## Keeps the typed line as a line of GDScript in the event this window was opened on, and closes.
func _keep_typed_line(line: String) -> void:
	var context: Dictionary = _context.duplicate(true)
	_definition = null
	_context.clear()
	_close()
	gdscript_line_kept.emit(line, context)


## Puts a value in a built box the way typing would, with nothing else happening: no re-read, no
## focus. Only the widgets a typed line can land in; anything else is left as it is and the caller
## notices the box did not take it.
func _set_box_quietly(key: String, value: String) -> void:
	var field: Variant = _fields.get(key, null)
	if not is_instance_valid(field):
		return
	if field is OptionButton:
		var dropdown: OptionButton = field
		for index: int in range(dropdown.item_count):
			if str(dropdown.get_item_metadata(index)) == value or dropdown.get_item_text(index) == value:
				dropdown.select(index)
				return
	elif field is CodeEdit or field is TextEdit:
		(field as TextEdit).text = value
	elif field is LineEdit:
		(field as LineEdit).text = value
	elif field is SpinBox:
		(field as SpinBox).value = float(value)
	elif field is CheckBox:
		(field as CheckBox).button_pressed = value == "true"


## The plainer reading of what is already typed, as a button on the strip: a Set value whose
## expression only adds to (or subtracts from) the variable it sets IS an Add to / Subtract from, and
## the row says so in fewer words for the same emitted line. [] whenever the expression is anything
## else, and [] when this editor's registry cannot name the verb it would write.
##
## Public so the reading can be pinned without a display server - the button is one press of it.
func reading_offers() -> Array:
	if _definition == null or _registry == null:
		return []
	var reading: Dictionary = EventSheetVariableOwners.compound_reading(str(_definition.id), _current_values())
	if reading.is_empty():
		return []
	var target: ACEDefinition = _registry.find_definition(_definition.provider_id, str(reading["ace_id"]))
	if target == null:
		return []
	var values: Dictionary = reading["params"]
	return [{
		"text": EventSheetL10n.translate("read as %s") % EventSheetL10n.translate(target.display_name),
		"pressed": func() -> void: _confirm_as(target, values)
	}]


## Applies `definition` with `values` as if OK had been pressed on it, and closes. The row is
## replaced through the very path this dialog's own OK takes (the context still names the slot being
## edited), so re-reading a row is one undo step and one writer.
func _confirm_as(definition: ACEDefinition, values: Dictionary) -> void:
	var context: Dictionary = _context.duplicate(true)
	_definition = null
	_context.clear()
	_close()
	params_confirmed.emit(definition, values, context)


## The courtesy a node reached BY PATH is offered: "Make %HealthBar unique". A node dragged out of the
## Scene dock, or picked without the mark, lands in the field as `$UI/Bars/HealthBar` - a reference
## that breaks the moment somebody moves it. One click gives the node Godot's own scene-unique mark
## and rewrites the field as `%HealthBar`, which survives the move.
##
## It is a SCENE edit, applied through the editor's own undo (EventSheetUniqueNameDoor), never through
## the sheet's - so Ctrl+Z in the scene puts the checkbox back. [] whenever there is nothing to offer:
## a value that is not a path reference, a node already marked, the scene root, a node this scene does
## not own, or no open scene at all.
func _unique_name_offers(key: String) -> Array:
	if not Engine.is_editor_hint():
		return []
	var field: Variant = _fields.get(key, null)
	if not is_instance_valid(field):
		return []
	var text: String = str((field as TextEdit).text) if field is TextEdit \
		else (str((field as LineEdit).text) if field is LineEdit else "")
	var path: String = _from_scene_root(EventSheetUniqueNameDoor.path_in_reference(text))
	if path.is_empty():
		return []
	var scene_root: Node = EditorInterface.get_edited_scene_root()
	if not EventSheetUniqueNameDoor.can_mark(scene_root, path):
		return []
	return [{
		"text": EventSheetUniqueNameDoor.offer_text(EventSheetUniqueNameDoor.node_name_of_path(path)),
		"pressed": func() -> void: _mark_field_node_unique(key, path),
	}]


## The courtesy a row about drawing a node's children TOGETHER is offered: "Draw Character's children
## as one". The row itself does it at run time, which is right for something that happens during a
## game - but a reader looking at a node that should ALWAYS be drawn that way wants the scene to say
## so, not a row. One click puts a CanvasGroup under the node and moves its drawing children into it.
##
## Like the unique-name door beside it, this is a SCENE edit applied through the editor's own undo
## (EventSheetCanvasGroupDoor), never through the sheet's - so Ctrl+Z in the scene puts the children
## back. [] whenever there is nothing to offer: a field that is not this row's node field, a node the
## open scene does not own, one that is already a CanvasGroup or already has the group, one with
## fewer than two drawing children, or no open scene at all.
func _canvas_group_offers(key: String) -> Array:
	if not Engine.is_editor_hint() \
			or str(_param_dict(key).get("hint", "")) != EventSheetCanvasGroupDoor.HINT:
		return []
	var scene_root: Node = EditorInterface.get_edited_scene_root()
	var path: String = _scene_path_in_field(key)
	if not EventSheetCanvasGroupDoor.can_group(scene_root, path):
		return []
	var node: Node = scene_root if path.is_empty() else scene_root.get_node_or_null(NodePath(path))
	return [{
		"text": EventSheetCanvasGroupDoor.offer_text(str(node.name)),
		"pressed": func() -> void: EventSheetCanvasGroupDoor.group_children(scene_root, path),
	}]


## A `$Path` of this sheet's script, counted from the scene root instead, which is what the scene doors take.
## "" stays "", the script's own node on the root stays "", and a path that reaches nothing is "".
func _from_scene_root(path: String) -> String:
	var scene_root: Node = _validation_scene_root()
	var host: Node = EventSheetNodeReference.script_node(scene_root, _lint_sheet())
	if path.is_empty() or host == null or host == scene_root:
		return "" if path == "." else path
	var node: Node = host.get_node_or_null(NodePath(path))
	if node == null or node == scene_root:
		return ""
	return str(scene_root.get_path_to(node))


## The node one field names, as a path inside the open scene: "" for `self` and for a blank field
## (both of which mean the node the sheet is on, which is the scene root here), the path for a `$Path`
## reference, and "::" for anything this cannot follow - a variable, a call, an expression - so the
## door refuses it rather than guessing which node it meant.
func _scene_path_in_field(key: String) -> String:
	var field: Variant = _fields.get(key, null)
	if not is_instance_valid(field):
		return "::"
	var text: String = str((field as TextEdit).text) if field is TextEdit \
		else (str((field as LineEdit).text) if field is LineEdit else "")
	text = text.strip_edges()
	if text.is_empty() or text == "self":
		return _from_scene_root(".") if Engine.is_editor_hint() else ""
	var path: String = _from_scene_root(EventSheetUniqueNameDoor.path_in_reference(text))
	if not path.is_empty():
		return path
	# A `%name` is already a node path Godot resolves, sigil and all, so it is handed over whole.
	if text.begins_with(EventSheetSceneUniqueNames.SIGIL) and text.length() > 1:
		return text
	return "::"


## The door pressed: the scene edit happens, and only then does the field become the `%name`. A mark
## that did not land writes nothing, so the field never claims a handle the scene does not have.
func _mark_field_node_unique(key: String, relative_path: String) -> void:
	var reference: String = EventSheetUniqueNameDoor.mark(
		EditorInterface.get_edited_scene_root(), relative_path)
	if reference.is_empty():
		return
	_write_field(key, reference)
	_describe_field(key)


## The one-click answers a note offers, wired to this dialog's own fields.
func _fix_offers(key: String, note: Dictionary) -> Array:
	var offers: Array = []
	for fix: Variant in note.get("fixes", []):
		if not (fix is Dictionary):
			continue
		var entry: Dictionary = fix
		var name_text: String = str(entry.get("name", ""))
		if name_text.is_empty():
			continue
		match str(entry.get("kind", "")):
			"use":
				offers.append({
					"text": EventSheetL10n.translate("Use %s") % name_text,
					"pressed": func() -> void: _write_field(key, name_text),
				})
			"str":
				offers.append({
					"text": EventSheetL10n.translate("Wrap in str()"),
					"pressed": func() -> void: _write_field(key, name_text),
				})
			"add":
				# A box with no variable to offer has New variable... beside it, which knows the class.
				var box: Variant = _fields.get(key)
				if box is Control and is_instance_valid(box) and (box as Control).has_meta("awaits_variable"):
					continue
				offers.append({
					"text": EventSheetL10n.translate("Add %s…") % name_text,
					"pressed": func() -> void: _add_variable_named(key, name_text),
				})
	return offers


## Writes a value into a built field the way the user would have typed it, then re-reads the row.
## Every widget kind the fixes can land on is named here; anything else is left alone rather than
## being written to through a guess.
func _write_field(key: String, value: String) -> void:
	var field: Variant = _fields.get(key, null)
	if not is_instance_valid(field):
		return
	if field is OptionButton:
		var dropdown: OptionButton = field
		for index: int in range(dropdown.item_count):
			if str(dropdown.get_item_metadata(index)) == value:
				dropdown.select(index)
				break
	elif field is LineEdit:
		(field as LineEdit).text = value
		(field as LineEdit).caret_column = value.length()
	elif field is TextEdit:
		(field as TextEdit).text = value
		_validate_expression_field(field as Control)
	_refresh_live_reading()
	if (field as Control).is_inside_tree():
		(field as Control).grab_focus()


## The "Add hpp…" fix: the dock opens the Add variable dialog with the name already in it when it
## has offered one, and declares it outright when it has not. Either way the catalog is re-read and
## the field re-checked, so the red note answers itself.
func _add_variable_named(key: String, variable_name: String) -> void:
	if _variable_adder.is_valid():
		# The declaration dialog opens PRE-FILLED: the name that was typed, and the type read
		# from how the failing expression already uses it (compared to 0.5 = a float, joined to
		# text = a String) - never a silent creation, never a blind default.
		var field: Variant = _fields.get(key)
		var field_text: String = str((field as TextEdit).text) if field is TextEdit \
			else (str((field as LineEdit).text) if field is LineEdit else "")
		_variable_adder.call(variable_name, EventSheetNameRescue.guess_type_name(field_text, variable_name))
		return
	if _variable_creator.is_valid() and bool(_variable_creator.call(variable_name)):
		_variable_names = _resolve_variable_names()
		_read_variable_context()
		_rebuild_variable_options(key, variable_name)
		_refresh_live_reading()


## Puts a newly declared variable into the dropdown that asked for it and selects it, so the fix
## finishes the job instead of leaving the reader to reopen the list. A typed field is left exactly
## as it is - the name the fix declared is the one already in the box.
func _rebuild_variable_options(key: String, variable_name: String) -> void:
	var dropdown: OptionButton = _fields.get(key) as OptionButton
	if dropdown == null:
		return
	var found: int = -1
	for index: int in range(dropdown.item_count):
		if str(dropdown.get_item_metadata(index)) == variable_name:
			found = index
	if found < 0:
		dropdown.add_item(variable_name)
		found = dropdown.item_count - 1
		dropdown.set_item_metadata(found, variable_name)
	dropdown.select(found)


## Wires one built field to the strip and the title: focusing or hovering it describes it, and every
## change re-reads the row. The change SIGNAL is per widget kind on purpose - the factory's
## `change_signal_of` names the signal that means "committed", and this wants "being typed".
func _watch_field(key: String, label: Control) -> void:
	var field: Control = _fields.get(key) as Control
	if field == null:
		return
	var describe: Callable = func() -> void: _describe_field(key)
	# Focus, not hover, decides which box the Expressions panel inserts into.
	field.focus_entered.connect(func() -> void:
		_describe_field(key)
		_expression_picker.aim(key, field))
	field.mouse_entered.connect(describe)
	if label != null:
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		label.mouse_entered.connect(describe)
	var changed: Callable = func(_ignored: Variant = null) -> void: _refresh_live_reading()
	# An expression field re-lints on its own text_changed and finishes by re-reading the row, so it
	# is deliberately absent here - a second connection would run the whole pass twice per keystroke.
	if field is LineEdit:
		# Enter on a value Done refuses leaves the box ready to type in.
		(field as LineEdit).keep_editing_on_text_submit = true
		(field as LineEdit).text_changed.connect(changed)
	elif field is OptionButton:
		(field as OptionButton).item_selected.connect(changed)
	elif field is CheckBox:
		(field as CheckBox).toggled.connect(changed)
	elif field is SpinBox:
		(field as SpinBox).value_changed.connect(changed)
	elif field is ColorPickerButton:
		(field as ColorPickerButton).color_changed.connect(changed)


## Every dropdown of the form is a described one. Each choice carries the line that explains it, from
## wherever the choices came from (the descriptor's notes, a variable's type and value), as Godot's
## own item tooltip - or, with no line written, the code it stands for when its words differ from it.
## The closed dropdown's tooltip is the chosen one's line, else the parameter's own description, and
## arrowing the open list describes each choice in the strip BEFORE it is picked.
func _describe_dropdown(key: String, param_dict: Dictionary, dropdown: OptionButton) -> void:
	var notes: Dictionary = _option_notes_for(param_dict)
	dropdown.tooltip_text = EventSheetL10n.translate(str(param_dict.get("description", "")).strip_edges())
	EventSheetPopupUI.described_option(dropdown)
	for index: int in dropdown.item_count:
		var code: String = str(dropdown.get_item_metadata(index)) if dropdown.get_item_metadata(index) != null else ""
		var note: String = str(notes.get(code, ""))
		# A field that described its own choices as it built them keeps those sentences.
		if note.is_empty():
			note = dropdown.get_item_tooltip(index)
		dropdown.set_item_tooltip(index, note if not note.is_empty()
			else (code if code != dropdown.get_item_text(index) else ""))
	EventSheetPopupUI.follow_description(dropdown)
	# A fix writes into the dropdown with select(), which emits nothing - re-read with the rest.
	_choice_captions.append(func() -> void: EventSheetPopupUI.follow_description(dropdown))
	if _help_strip == null or notes.is_empty():
		return
	_help_strip.follow_option(dropdown, func(index: int) -> Dictionary:
		if index < 0 or index >= dropdown.item_count:
			return {}
		var note: String = str(notes.get(str(dropdown.get_item_metadata(index)), ""))
		if note.is_empty():
			return {}
		return {
			"heading": EventSheetParamFieldFactory.strip_heading(param_dict),
			"body": "%s - %s" % [dropdown.get_item_text(index), note],
		})


## The line beside a field whose choices are typed rather than picked: an Input Map action's
## keys, how many nodes of the open scene are in a node group. Live, because both answers change
## with what is in the box.
func _attach_typed_choice_note(key: String, row: HBoxContainer, hint: String) -> void:
	var field: LineEdit = _fields.get(key) as LineEdit
	if field == null:
		return
	var caption: Label = _muted_label()
	row.add_child(caption)
	var scene_root: Node = _validation_scene_root()
	var refresh: Callable = func(_text: String = "") -> void:
		caption.text = EventSheetParamFieldFactory.input_action_note(field.text) if hint == "input_action" \
			else EventSheetParamFieldFactory.node_group_note(field.text, scene_root)
	field.text_changed.connect(refresh)
	_choice_captions.append(refresh)
	refresh.call()


## The muted lead beside a PATH field: which of a game's two places this path is in, and what that
## place allows. Live, because the answer changes with the first few characters typed - and blank for
## a path whose place cannot be read, which is every path a game builds while it runs.
##
## Its own function rather than a third branch of the typed-choice note above, because a path field
## is a CODE BOX (it takes an expression), and a CodeEdit reports its changes through a signal that
## carries nothing while a LineEdit's carries the text.
func _attach_place_lead(key: String, row: HBoxContainer) -> void:
	var field: Control = _fields.get(key) as Control
	if field == null:
		return
	var caption: Label = _muted_label()
	# UNDER the box, not beside it. A place lead is a whole sentence, and a sentence sharing one row
	# with the field squeezes the field down to a sliver - the box a reader is meant to be typing a
	# path into. Every other note in this dialog is short enough to sit alongside; this one is not.
	var holder: Control = _row_child_holding(row, field)
	if holder == null:
		row.add_child(caption)
	else:
		var stack: VBoxContainer = VBoxContainer.new()
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var at: int = holder.get_index()
		row.remove_child(holder)
		row.add_child(stack)
		row.move_child(stack, at)
		stack.add_child(holder)
		stack.add_child(caption)
	var refresh: Callable = func() -> void:
		caption.text = EventSheetParamFieldFactory.file_place_note(str(field.get("text")))
	if field is TextEdit:
		(field as TextEdit).text_changed.connect(refresh)
	elif field is LineEdit:
		(field as LineEdit).text_changed.connect(func(_text: String) -> void: refresh.call())
	_choice_captions.append(func(_ignored: Variant = null) -> void: refresh.call())
	refresh.call()


## The direct child of a parameter row that holds this field - the field itself when it was added
## bare, or the container it was wrapped in. Null when the field is not under this row at all, which
## is the caller's cue to leave the layout alone rather than to guess at it.
func _row_child_holding(row: HBoxContainer, field: Control) -> Control:
	var walker: Node = field
	while walker != null and walker.get_parent() != row:
		walker = walker.get_parent()
	return walker as Control


## The second lines a parameter's choices carry, from whichever source the hint names. A
## variable_reference reads them off the catalog (each variable's type and value); every other
## options list reads them off the descriptor.
func _option_notes_for(param_dict: Dictionary) -> Dictionary:
	if str(param_dict.get("hint", "")).begins_with(VARIABLE_REFERENCE_HINT):
		var notes: Dictionary = {}
		for entry: Dictionary in _variable_entries:
			var line: String = EventSheetParamFieldFactory.variable_option_note(entry)
			if not line.is_empty():
				notes[str(entry.get("name", ""))] = line
		return notes
	return EventSheetParamFieldFactory.option_notes(param_dict)


func _build_hint_text() -> String:
	if _apply_blocked:
		var classes: PackedStringArray = _missing_classes.duplicate()
		while classes.has(""):
			classes.remove_at(classes.find(""))
		if not classes.is_empty():
			return EventSheetL10n.translate("This row still needs a variable of class %s.") % ", ".join(classes)
		return "" if _missing_classes.is_empty() else EventSheetL10n.translate("This sheet has no variable for this row yet.")
	var mode: String = str(_context.get("mode", ""))
	var base: String = "Fill in parameters, then press OK to apply."
	match mode:
		"append_condition":
			base = "Adding a condition to the selected event."
		"append_action":
			base = "Adding an action to the selected event."
		"new_sub_condition_event":
			base = "Creating a nested sub-condition event."
		"replace_condition", "replace_trigger", "replace_action":
			base = "Editing this existing cell."
		"batch_edit_params":
			# The whole point of the batch flow, stated up front: one OK, many cells.
			base = "Batch edit: OK applies these values to all %d matching %s across the selection." % [
				int(_context.get("batch_count", 0)),
				"conditions" if str(_context.get("batch_kind", "")) == "condition" else "actions"
			]
		"new_event", "new_condition_event":
			base = "Creating a new event from this pick."
	return "%s %s" % [
		base,
		"Existing values were loaded for quick re-editing." if _is_reedit_flow() else ""
	]


func _focus_first_field() -> void:
	for key in _fields.keys():
		# Skip entries whose widget was already freed (the dialog can close before this
		# deferred focus runs) - casting a freed object would error instead of returning null.
		if not is_instance_valid(_fields[key]):
			continue
		var field: Control = _fields[key] as Control
		if field != null and field.visible and not (field is LineEdit and not (field as LineEdit).editable):
			field.grab_focus()
			return


static func _parse_bool(value: Variant) -> bool:
	return str(value).to_lower() in ["true", "1", "yes"]

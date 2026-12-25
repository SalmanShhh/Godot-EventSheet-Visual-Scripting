# Godot EventSheets - the right side of the Inspector Designer: a live preview of the picked field,
# one dropdown for each of the six kinds of choice (Look, Layout, Show when, Check, Help, Button) with
# the chosen option's details under it, and the code the field is in the file.
#
# The panel only DRAWS and asks. A pick is handed up as `chose(field, category, option_id, answers)`;
# the Designer routes it through the dock's undo funnel and rebuilds, and this panel is told the field
# again with what the file now says. An option that can stand on its details' defaults is written the
# moment it is picked; one whose detail is the point (a function name, a note, a dropdown's choices)
# shows its fields first and is written when they are filled. The chosen option keeps its fields, so
# editing one is one more undo step.
#
# DELIBERATELY NO `class_name`: the Designer loads it by path when it first opens.
@tool
extends VBoxContainer

signal chose(field_name: String, category: String, option_id: String, answers: Dictionary)

const SHAPE_PATH := "res://addons/eventsheet/editor/inspector_shape.gd"
const PLAIN_PATH := "res://addons/eventsheet/editor/plain_form.gd"
## The name each kind of choice has beside its dropdown, before translation.
const ROW_NAMES: Dictionary = {"look": "Look", "layout": "Layout", "show": "Show when", "check": "Check",
	"help": "Help", "button": "Button"}
## How many lines of code the box holds before it scrolls, when there is more than one.
const CODE_LINES := 2

var _shape: GDScript = null
var _plain: GDScript = null
var _sheet: EventSheetResource = null
var _field: Dictionary = {}
var _fields: Array = []
# The kind of choice used last, or asked for by a door.
var _category: String = "look"
var _reading: Dictionary = {}
# The option whose details are being filled in before it is written, and its kind.
var _pending: String = ""
var _pending_category: String = ""
# Per kind: its dropdown, the holder of its detail fields, those fields by key, their values as built,
# and the line under them.
var _dropdowns: Dictionary = {}
var _details: Dictionary = {}
var _ask_fields: Dictionary = {}
var _built: Dictionary = {}
var _notes: Dictionary = {}
var _tool_line: Label = null
var _preview: HBoxContainer = null
var _code: TextEdit = null
var _ask_note_text: String = ""
var _rebuilding: bool = false


func _init() -> void:
	_shape = load(SHAPE_PATH)
	_plain = load(PLAIN_PATH)
	var grid: GridContainer = _plain.grid(self)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", int(EventSheetPalette.scaled_f(12.0)))
	_preview = HBoxContainer.new()
	_preview.custom_minimum_size.y = EventSheetPalette.scaled_f(31.0)
	_plain.row(grid, "Preview", _preview)
	for category_id: String in _shape.CATEGORIES:
		var dropdown: OptionButton = _plain.dropdown()
		var cell: VBoxContainer = _plain.row(grid, ROW_NAMES[category_id], dropdown)
		var name_label: Label = grid.get_child(cell.get_index() - 1) as Label
		_plain.explain(name_label, _shape.category_tip(category_id))
		dropdown.accessibility_name = _shape.category_name(category_id)
		dropdown.item_selected.connect(_on_item_selected.bind(category_id))
		dropdown.get_popup().id_focused.connect(_on_item_focused.bind(category_id))
		dropdown.get_popup().popup_hide.connect(_show_code)
		_dropdowns[category_id] = dropdown
		var details: VBoxContainer = VBoxContainer.new()
		cell.add_child(details)
		_details[category_id] = details
		_ask_fields[category_id] = {}
		_notes[category_id] = _plain.note(cell)
		if category_id == "show":
			_tool_line = Label.new()
			_tool_line.text = EventSheetL10n.translate("Makes this a @tool script.")
			_tool_line.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
			cell.add_child(_tool_line)
	_code = TextEdit.new()
	_code.editable = false
	_code.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_code.focus_mode = Control.FOCUS_CLICK
	_code.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_code.accessibility_name = EventSheetL10n.translate("Code")
	var mono: Font = EventSheetPopupUI.editor_font("source")
	if mono != null:
		_code.add_theme_font_override("font", mono)
	_code.add_theme_font_size_override("font_size", EventSheetPalette.scaled(12))
	var code_cell: VBoxContainer = _plain.row(grid, "Code", _code)
	code_cell.size_flags_vertical = Control.SIZE_EXPAND_FILL


## Shows `field` (a Designer entry) of `sheet`. `fields` is every exported entry, for the tick boxes a
## Show when can follow. `category`, when named, is the kind of choice the keyboard starts on.
func show_field(sheet: EventSheetResource, field: Dictionary, fields: Array, category: String = "") -> void:
	var focused: Array = _focused_ask()
	var same_field: bool = str(field.get("name", "")) == field_name()
	_rebuilding = true
	_sheet = sheet
	_field = field
	_fields = fields
	if _shape.CATEGORIES.has(category):
		_category = category
	_reading = _shape.reading(sheet)
	_pending = ""
	_pending_category = ""
	_ask_note_text = ""
	for category_id: String in _shape.CATEGORIES:
		_fill_dropdown(category_id)
		_rebuild_asks(category_id)
		_say_at_rest(category_id)
	_show_preview()
	_show_code()
	_rebuilding = false
	if same_field and not focused.is_empty():
		var again: Control = (_ask_fields[focused[0]] as Dictionary).get(focused[1]) as Control
		if again != null and again.is_inside_tree():
			again.grab_focus()


## Puts the keyboard on the dropdown of the kind of choice a door named.
func focus_category() -> void:
	var dropdown: OptionButton = _dropdowns.get(_category) as OptionButton
	if dropdown != null and dropdown.is_inside_tree() and not dropdown.disabled:
		dropdown.grab_focus()


func field_name() -> String:
	return str(_field.get("name", ""))


## The kind of choice used last and the option chosen on it - test seams.
func category() -> String:
	return _category


func chosen_option() -> String:
	return _chosen(_category)


## The ids and reasons of the current kind's options, in order - test seam.
func listed() -> Array:
	return _options(_category).map(func(option: Dictionary) -> Array: return [str(option.get("id")), str(option.get("reason"))])


## Every kind's name and the choice on its dropdown, in order - test seam.
func tab_texts() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for category_id: String in _shape.CATEGORIES:
		texts.append("%s\n%s" % [_shape.category_name(category_id), (_dropdowns[category_id] as OptionButton).text])
	return texts


## The dropdown of one kind - test seam.
func dropdown(category_id: String) -> OptionButton:
	return _dropdowns.get(category_id) as OptionButton


## The detail field `key` of one kind, or null - test seam.
func ask_field(category_id: String, key: String) -> Control:
	return (_ask_fields.get(category_id, {}) as Dictionary).get(key) as Control


## The code in the Code box - test seam.
func shown_code() -> String:
	return _code.text


## Picks `option_id` of the current kind, as choosing it on the dropdown does.
func pick(option_id: String) -> void:
	var option: Dictionary = _option(_category, option_id)
	if option.is_empty():
		return
	var reason: String = _blocked(_category, option)
	if not reason.is_empty():
		_say(_category, reason, EventSheetPopupUI.TONE_WARNING)
		return
	_pending = ""
	_pending_category = ""
	# An option whose detail is the point shows its fields first; the code follows the typing.
	if not bool(option.get("ready", true)) and option_id != _chosen(_category):
		_pending = option_id
		_pending_category = _category
		_select(_category, option_id)
		_rebuild_asks(_category)
		_say(_category, "")
		_show_code()
		return
	if option_id != _chosen(_category):
		chose.emit(field_name(), _category, option_id, {})
	else:
		_select(_category, option_id)
		_rebuild_asks(_category)
		_show_code()


## Types the answers into the current kind's detail fields and writes them - test seam for Enter.
func answer(values: Dictionary) -> void:
	for key: Variant in values:
		var control: Control = ask_field(_category, str(key))
		if control is LineEdit:
			(control as LineEdit).text = str(values[key])
		elif control is CheckBox:
			(control as CheckBox).set_pressed_no_signal(bool(values[key]))
		elif control is OptionButton:
			EventSheetPopupUI.select_option(control as OptionButton, str(values[key]))
	_commit(field_name(), _category, _shown(_category), _answers(_category))


## The sentence under the fields - test seam.
func ask_note() -> String:
	return _ask_note_text


## Whether the panel only reads this field (its shape is the reader's own code) - test seam.
func read_only() -> bool:
	return (_reading.get(field_name(), {}) as Dictionary).has("own")


func _options(category_id: String) -> Array[Dictionary]:
	return _shape.options(category_id, _field, _fields)


func _chosen(category_id: String) -> String:
	return _shape.chosen(category_id, _field, _reading.get(field_name(), {}))


## The option a kind's dropdown shows: the one being filled in, else the chosen one.
func _shown(category_id: String) -> String:
	return _pending if _pending_category == category_id else _chosen(category_id)


func _option(category_id: String, option_id: String) -> Dictionary:
	for option: Dictionary in _options(category_id):
		if str(option.get("id")) == option_id:
			return option
	return {}


## Why `option` cannot be chosen for this field now, or "": its own reason, else the field's code.
func _blocked(category_id: String, option: Dictionary) -> String:
	if not str(option.get("reason", "")).is_empty():
		return str(option.get("reason"))
	return _locked(category_id)


## Why a whole kind of choice is edited in the script, or "".
func _locked(category_id: String) -> String:
	var own: Dictionary = _reading.get(field_name(), {})
	if own.has("own"):
		return EventSheetL10n.translate("shaped by your own code: edit it in the script")
	if category_id == "show" and own.has("show"):
		return EventSheetL10n.translate("Read from your own _validate_property: change it there.")
	if category_id == "show" and _reading.has("__owns_validate"):
		return EventSheetL10n.translate("This script writes its own _validate_property, so Show when is edited there.")
	return ""


## An option's sentence, and what the field is without the plugin.
func _sentence(category_id: String, option: Dictionary) -> String:
	var reason: String = _blocked(category_id, option)
	var said: String = reason if not reason.is_empty() else str(option.get("tip", ""))
	var plain: String = str(option.get("plain", ""))
	if not plain.is_empty():
		said += "\n%s: %s" % [EventSheetL10n.translate("Without the plugin"), plain]
	return EventSheetPopupUI.wrapped_tooltip(said)


## Fills one kind's dropdown. The items are only replaced when the list itself changed, so an open
## menu is not emptied under the pointer.
func _fill_dropdown(category_id: String) -> void:
	var list: OptionButton = _dropdowns[category_id]
	var options: Array[Dictionary] = _options(category_id)
	var same: bool = list.item_count == options.size()
	for index: int in options.size():
		same = same and str(list.get_item_metadata(index)) == str(options[index].get("id")) \
			and list.get_item_text(index) == str(options[index].get("label"))
	if not same:
		list.clear()
		for option: Dictionary in options:
			list.add_item(str(option.get("label")))
			list.set_item_metadata(list.item_count - 1, str(option.get("id")))
	for index: int in options.size():
		list.set_item_disabled(index, not _blocked(category_id, options[index]).is_empty())
		list.get_popup().set_item_tooltip(index, _sentence(category_id, options[index]))
	list.disabled = not _locked(category_id).is_empty()
	_select(category_id, _shown(category_id))


func _select(category_id: String, option_id: String) -> void:
	var list: OptionButton = _dropdowns[category_id]
	var option: Dictionary = _option(category_id, option_id)
	var found: int = -1
	for index: int in list.item_count:
		if str(list.get_item_metadata(index)) == option_id:
			found = index
	list.select(found)
	if found < 0:
		list.text = option_id
	var file: String = _sheet.external_source_path.get_file() if _sheet != null and not _sheet.external_source_path.is_empty() else EventSheetL10n.translate("the script")
	list.tooltip_text = _sentence(category_id, option) if not option.is_empty() else ""
	_code.tooltip_text = EventSheetPopupUI.wrapped_tooltip("%s\n%s" % [
		EventSheetL10n.translate("(what the Designer writes into %s)") % file,
		EventSheetL10n.translate("Opening a script that already has this code shows the same choice here, and saving untouched writes the same bytes.")])
	if category_id == "show":
		_tool_line.visible = true


func _on_item_selected(index: int, category_id: String) -> void:
	_category = category_id
	# Deferred: writing a choice refills this very dropdown, which is still handing out its signal.
	pick.call_deferred(str((_dropdowns[category_id] as OptionButton).get_item_metadata(index)))


## An item under the pointer or the arrow keys shows the code it would write.
func _on_item_focused(id: int, category_id: String) -> void:
	var list: OptionButton = _dropdowns[category_id]
	var index: int = list.get_popup().get_item_index(id)
	if index < 0 or _sheet == null or list.is_item_disabled(index):
		return
	_set_code(_shape.code(_sheet, field_name(), category_id, str(list.get_item_metadata(index))))


## One kind's detail fields: the pending or chosen option's. Numbers share a line, other fields go two
## to a line, and ticks join the line of the field before them.
func _rebuild_asks(category_id: String) -> void:
	var holder: VBoxContainer = _details[category_id]
	var was_rebuilding: bool = _rebuilding
	_rebuilding = true
	for old: Node in holder.get_children():
		holder.remove_child(old)
		old.queue_free()
	_rebuilding = was_rebuilding
	_ask_fields[category_id] = {}
	_built[category_id] = {}
	var option_id: String = _shown(category_id)
	var option: Dictionary = _option(category_id, option_id)
	if option.is_empty() or option.get("asks", []).is_empty() or not _blocked(category_id, option).is_empty():
		return
	var pending: bool = _pending_category == category_id
	var held: Dictionary = {} if pending else _shape.current_answers(category_id, option_id, _field.get("attributes", {}))
	var line: HBoxContainer = null
	var numbers: int = 0
	var texts: int = 0
	for ask: Array in option.get("asks", []):
		var key: String = str(ask[0])
		var kind: String = str(ask[2])
		var number: bool = kind == "number"
		var full: bool = line == null or (number and (numbers == 0 or numbers == 3)) \
			or (not number and kind != "tick" and (numbers > 0 or texts == 2))
		if full:
			line = HBoxContainer.new()
			holder.add_child(line)
			numbers = 0
			texts = 0
		var control: Control = _ask_control(category_id, ask, held.get(key, ask[3]))
		if kind != "tick":
			var label: Label = Label.new()
			label.text = str(ask[1])
			line.add_child(label)
			control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			control.accessibility_name = str(ask[1])
			if number:
				numbers += 1
			else:
				texts += 1
		line.add_child(control)
		(_ask_fields[category_id] as Dictionary)[key] = control
	_built[category_id] = _answers(category_id)


func _ask_control(category_id: String, ask: Array, value: Variant) -> Control:
	match str(ask[2]):
		"tick":
			var tick: CheckBox = CheckBox.new()
			tick.text = str(ask[1])
			tick.tooltip_text = str(ask[4])
			tick.button_pressed = bool(value)
			tick.toggled.connect(func(_on: bool) -> void: _on_switched(category_id))
			return tick
		"pick":
			var list: OptionButton = _plain.dropdown()
			for choice: Variant in ask[4]:
				list.add_item(EventSheetL10n.translate(str(choice)))
				list.set_item_metadata(list.item_count - 1, str(choice))
				if str(choice) == str(value):
					list.select(list.item_count - 1)
			list.item_selected.connect(func(_index: int) -> void: _on_switched(category_id))
			return list
	var edit: LineEdit = LineEdit.new()
	edit.text = str(value)
	edit.placeholder_text = str(ask[4]) if ask.size() > 4 else ""
	edit.text_changed.connect(func(_typed: String) -> void: _show_code())
	edit.text_submitted.connect(func(_typed: String) -> void: _on_submitted(category_id))
	edit.focus_exited.connect(_on_left.bind(category_id))
	return edit


## A tick or a list among the details: the chosen option is written again at once; a pending one only
## shows what it would write.
func _on_switched(category_id: String) -> void:
	_category = category_id
	if _pending_category == category_id:
		_show_code()
		return
	_commit.call_deferred(field_name(), category_id, _shown(category_id), _answers(category_id))


## Enter in a detail field: a pending option is written, and the chosen one when something changed.
func _on_submitted(category_id: String) -> void:
	_category = category_id
	if _pending_category != category_id and _answers(category_id) == _built.get(category_id, {}):
		return
	_commit.call_deferred(field_name(), category_id, _shown(category_id), _answers(category_id))


## The keyboard left a detail field. Once it has left this kind's fields altogether, what was typed
## is written; a field nobody changed writes nothing.
func _on_left(category_id: String) -> void:
	if _rebuilding or not is_inside_tree():
		return
	var answers: Dictionary = _answers(category_id)
	if answers == _built.get(category_id, {}):
		return
	_commit_if_left.call_deferred(field_name(), category_id, _shown(category_id), answers)


func _commit_if_left(for_field: String, category_id: String, option_id: String, answers: Dictionary) -> void:
	var owner: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if owner != null and (_details[category_id] as Node).is_ancestor_of(owner):
		return
	_commit(for_field, category_id, option_id, answers)


func _commit(for_field: String, category_id: String, option_id: String, answers: Dictionary) -> void:
	var refused: String = _shape.refusal(category_id, option_id, answers)
	if not refused.is_empty():
		if for_field == field_name():
			_say(category_id, refused)
		return
	chose.emit(for_field, category_id, option_id, answers)


func _focused_ask() -> Array:
	var owner: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	for category_id: Variant in _ask_fields:
		for key: Variant in _ask_fields[category_id]:
			if _ask_fields[category_id][key] == owner:
				return [category_id, key]
	return []


func _answers(category_id: String) -> Dictionary:
	var answers: Dictionary = {}
	for key: Variant in _ask_fields[category_id]:
		var control: Control = _ask_fields[category_id][key] as Control
		if control is LineEdit:
			answers[key] = (control as LineEdit).text
		elif control is CheckBox:
			answers[key] = (control as CheckBox).button_pressed
		elif control is OptionButton and (control as OptionButton).selected >= 0:
			answers[key] = str((control as OptionButton).get_item_metadata((control as OptionButton).selected))
	return answers


## The line under a kind when nothing was just tried: that it is edited in the script, or that the
## chosen function is not there yet. Both are said under the one field they are about.
func _say_at_rest(category_id: String) -> void:
	var own: Dictionary = _reading.get(field_name(), {})
	var locked: String = _locked(category_id)
	var about: String = "show" if str(own.get("own", "_validate_property")) == "_validate_property" else "look"
	if not locked.is_empty():
		var sentence: String = locked if not own.has("own") else "%s  (%s)" % [locked, own["own"]]
		(_notes[category_id] as EventSheetPopupUI.StateNote).say(sentence if category_id == about else "", EventSheetPopupUI.TONE_WARNING)
		return
	(_notes[category_id] as EventSheetPopupUI.StateNote).say(_missing_function(category_id), EventSheetPopupUI.TONE_WARNING)


func _say(category_id: String, sentence: String, level: String = EventSheetPopupUI.TONE_ERROR) -> void:
	_ask_note_text = sentence
	(_notes[category_id] as EventSheetPopupUI.StateNote).say(sentence, level)


## The code in the box: the pending option's as it would be written, else the field's as it stands.
func _show_code() -> void:
	if _sheet == null:
		_set_code("")
		return
	if not _pending.is_empty():
		_set_code(_shape.code(_sheet, field_name(), _pending_category, _pending, _answers(_pending_category)))
		return
	var shown_when: String = _chosen("show")
	var kind: String = "show" if shown_when != "always" else "layout"
	_set_code(_shape.code(_sheet, field_name(), kind, _chosen(kind)))


func _set_code(text: String) -> void:
	_code.text = text
	var lines: int = mini(text.count("\n") + 1, CODE_LINES)
	_code.custom_minimum_size.y = _code.get_line_height() * lines + EventSheetPalette.scaled_f(12.0)


## The field's control as the Inspector draws it, without its name or headings. A field shown side by side has
## the field that shares its line beside it, greyed.
func _show_preview() -> void:
	for old: Node in _preview.get_children():
		_preview.remove_child(old)
		old.queue_free()
	_preview.add_child(_preview_card(_field))
	if _chosen("layout") != "side_by_side":
		return
	for index: int in _fields.size() - 1:
		if str((_fields[index] as Dictionary).get("name", "")) == field_name():
			var partner: Control = _preview_card(_fields[index + 1])
			partner.modulate = Color(1.0, 1.0, 1.0, 0.5)
			_preview.add_child(partner)


func _preview_card(entry: Dictionary) -> Control:
	var attributes: Dictionary = (entry.get("attributes", {}) as Dictionary).duplicate(true)
	# The control alone: headings are the tree's, and the note, the badges and the button are the words
	# the dropdowns below already say.
	for extra: String in ["category", "group", "subgroup", "header", "info", "required", "validate", "action", "action_label"]:
		attributes.erase(extra)
	var slider: Control = _slider_preview(entry, attributes)
	var card: EventSheetInspectorPreviewCard = EventSheetInspectorPreviewCard.new()
	card.hide_caption()
	card.update_preview(str(entry.get("name")), str(entry.get("type_name")), str(entry.get("default_text")),
		attributes, true, bool(entry.get("constant", false)))
	for node: Node in (card.get("_rows") as Node).find_children("*", "Label", true, false):
		var label: Label = node as Label
		if label.text != str(entry.get("name")):
			continue
		label.visible = false
		if slider != null:
			var held: Control = label.get_parent().get_child(label.get_index() + 1) as Control
			held.add_sibling(slider)
			held.visible = false
		break
	# The mock alone, at the width it has: the card's frame, its sentences and its sideways scroll stay
	# behind.
	var mock: Control = (card.get("_rows") as Control).get_parent() as Control
	mock.get_parent().remove_child(mock)
	mock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.free()
	return mock


## In the editor a slider is drawn by Godot's own number slider, which shows the value too.
func _slider_preview(entry: Dictionary, attributes: Dictionary) -> Control:
	var type_name: String = str(entry.get("type_name", ""))
	if not Engine.is_editor_hint() or not (type_name == "int" or type_name == "float") \
			or str(EventSheetInspectorLooks.unfold(attributes)[0]) != "slider":
		return null
	var bounds: Dictionary = attributes.get("range")
	var slider: EditorSpinSlider = EditorSpinSlider.new()
	slider.min_value = str(bounds.get("min", "0")).to_float()
	slider.max_value = str(bounds.get("max", "100")).to_float()
	slider.step = maxf(str(bounds.get("step", "1")).to_float(), 0.001)
	slider.suffix = str(bounds.get("suffix", ""))
	slider.value = str(entry.get("default_text", "")).to_float()
	slider.read_only = true
	slider.focus_mode = Control.FOCUS_NONE
	slider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return slider


## A note when the chosen option names a function the script does not have yet: the field would ask
## nothing of it.
func _missing_function(category_id: String) -> String:
	var key: String = {"check": "validate", "button": "action", "look": "choices_function"}.get(category_id, "")
	var named: String = str((_field.get("attributes", {}) as Dictionary).get(key, "")) if not key.is_empty() else ""
	if named.is_empty() or _sheet == null or _has_function(named):
		return ""
	return EventSheetL10n.translate("%s is not a function of this script yet: add it on the sheet, or the field has nothing to ask.") % named


func _has_function(function_name: String) -> bool:
	for entry: Variant in _sheet.functions:
		if entry is EventFunction and (entry as EventFunction).function_name == function_name:
			return true
	for entry: Variant in _sheet.events:
		if entry is RawCodeRow and (entry as RawCodeRow).code.contains("func %s(" % function_name):
			return true
	return false

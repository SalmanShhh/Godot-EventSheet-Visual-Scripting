@tool
extends RefCounted

# A parameter that is a number, or on or off, is a box of text in the parameters window: it may hold a variable, a call
# or a number written to three places, and none of those survives a tick box or a number box. This file builds the box
# and reads it back. A box left as it opened gives back the very value it was given; a literal typed over it keeps the
# type it names (true, 5, 0.08), and anything else is the text.

## On a text box of the window: {held, shown, type}.
const SLOT := "typed_slot"
## On a tick or number box that stays one (a shader dial, a block's own field): {held, shown, moved, typed}.
const KEPT := "held_value"


## True when the choices are the two words true and false, however they are labelled.
static func is_true_or_false(options: Array) -> bool:
	var words: PackedStringArray = _words(options)
	words.sort()
	return words == PackedStringArray(["false", "true"])


## True when a dropdown of a number or of true and false would have to drop what the row holds.
static func choices_cannot_show(type: int, options: Array, held: Variant) -> bool:
	var written: String = str(held)
	if written.is_empty() or _words(options).has(written):
		return false
	return type in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT] or is_true_or_false(options)


static func _words(options: Array) -> PackedStringArray:
	var words: PackedStringArray = PackedStringArray()
	for option: Variant in options:
		words.append(str((option as Dictionary).get("key", "")) if option is Dictionary else str(option))
	return words


## The box for a number or an on/off value, or null when the parameter is neither. A number is the expression box; on or
## off is a box that offers true and false and takes anything else.
static func field_for(dialog: Object, key: String, held: Variant, type: int, options: Array) -> Control:
	var on_or_off: bool = type == TYPE_BOOL or is_true_or_false(options)
	if not on_or_off and type != TYPE_INT and type != TYPE_FLOAT:
		return null
	var built: Control = dialog.call("_create_autocomplete_field", key, ["true", "false"], held, Callable(), Callable(), false, true) \
		if on_or_off else dialog.call("_create_expression_field", key, held)
	var box: Control = (dialog.get("_fields") as Dictionary)[key]
	box.set_meta(SLOT, {"held": held, "shown": box.get("text"), "type": type})
	if box is LineEdit:
		_check_as_typed(dialog, box as LineEdit, built)
	return built


## The on/off box is marked the way an expression box is. A pick from its list sets the text without saying so, so the
## pick says it.
static func _check_as_typed(dialog: Object, box: LineEdit, row: Control) -> void:
	box.text_changed.connect(func(_text: String) -> void: dialog.call("_validate_expression_field", box, true))
	for child: Node in row.get_children():
		if child is MenuButton:
			(child as MenuButton).get_popup().id_pressed.connect(func(_id: int) -> void: box.text_changed.emit(box.text))
	dialog.call("_validate_expression_field", box)


## Keeps what a tick or number box was opened on, and marks the box once somebody uses it: a value typed or picked
## counts even when it is the one the box already showed (an empty value shows 0, and may be set to 0).
static func keep(box: Control, held: Variant) -> void:
	var kept: Dictionary = {"held": held, "shown": _position(box), "moved": false, "typed": false}
	box.set_meta(KEPT, kept)
	if box is CheckBox:
		(box as CheckBox).toggled.connect(func(_on: bool) -> void: kept["moved"] = true)
		return
	# Compared as written: a box that reads its own text back may differ in the last digit, which nobody chose.
	(box as Range).value_changed.connect(func(value: float) -> void:
		kept["typed"] = false
		if str(value) != str(kept["shown"]):
			kept["moved"] = true)
	if box is SpinBox:
		(box as SpinBox).get_line_edit().text_changed.connect(func(text: String) -> void:
			kept["typed"] = text.strip_edges().is_valid_float())


## A number box that moves by `step` and still shows, and takes, a number that lies between two steps. A step rounds
## what the box holds, so such a number turns it off; the arrows, the wheel and a drag turn it on again.
static func number_box(spin: SpinBox, step: float, value: float) -> void:
	spin.custom_arrow_step = step
	spin.step = step
	_make_room_for(spin, value)
	spin.value = value
	spin.get_line_edit().text_changed.connect(func(text: String) -> void:
		if text.strip_edges().is_valid_float():
			_make_room_for(spin, text.to_float()))
	step_when_moved(spin, spin)


## `mover` is the box itself, or the slider beside it. A click into the box's text moves nothing.
static func step_when_moved(spin: SpinBox, mover: Control) -> void:
	mover.gui_input.connect(func(event: InputEvent) -> void:
		var press: InputEventMouseButton = event as InputEventMouseButton
		var moves: bool = press != null and press.pressed
		if mover != spin:
			moves = moves or event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true)
		elif moves and spin.get_line_edit().get_rect().has_point(press.position):
			moves = press.button_index != MOUSE_BUTTON_LEFT and spin.get_line_edit().is_editing()
		if moves:
			spin.step = spin.custom_arrow_step)


static func _make_room_for(spin: SpinBox, value: float) -> void:
	var step: float = spin.step
	if step <= 0.0 or (String.num(value, step_decimals(step)).to_float() == value
			and absf(snappedf(value - spin.min_value, step) + spin.min_value - value) < 1e-9):
		return
	# The box writes its text again when its number reads differently without the step, over what is being typed.
	var shown: float = number(spin)
	spin.step = 0.0
	spin.set_value_no_signal(shown)


## The number a box shows, without the last digits that adding steps leaves behind.
static func number(spin: SpinBox) -> float:
	if spin.step <= 0.0:
		return spin.value
	return String.num(spin.value, maxi(step_decimals(spin.step), step_decimals(spin.min_value))).to_float()


static func _position(box: Control) -> Variant:
	return (box as CheckBox).button_pressed if box is CheckBox else (box as Range).value


## The number being typed into a box, as the box takes it on Enter. The window reads it while somebody types, so the
## box itself is left alone: applying it there turns "0." into "0.0" under the cursor.
static func _typed_number(spin: SpinBox) -> Variant:
	var typed: float = spin.get_line_edit().text.to_float()
	if not spin.allow_greater:
		typed = minf(typed, spin.max_value)
	if not spin.allow_lesser:
		typed = maxf(typed, spin.min_value)
	return roundi(typed) if is_equal_approx(spin.step, 1.0) else typed


## What a box gives the row. null only for a tick or number box that was used: the window then reads the box itself.
static func read(dialog: Object, box: Control) -> Variant:
	if box.has_meta(KEPT):
		var kept: Dictionary = box.get_meta(KEPT)
		if kept["typed"]:
			return _typed_number(box)
		# The position is compared too: a number box outside the tree says nothing when its value is set.
		var used: bool = kept["moved"] or str(_position(box)) != str(kept["shown"])
		return null if used else kept["held"]
	var slot: Dictionary = box.get_meta(SLOT)
	var typed: String = str(box.get("text"))
	if typed == str(slot["shown"]):
		return slot["held"]
	var written: String = typed.replace("\n", " ").strip_edges()
	if dialog != null and bool(dialog.call("_holds_foreign_reading", box)):
		written = str((box.get_meta(dialog.get("FOREIGN_READING_META")) as Dictionary).get("gdscript", ""))
	match int(slot["type"]):
		TYPE_BOOL:
			if written == "true" or written == "false":
				return written == "true"
		TYPE_INT:
			if written.is_valid_int() and str(written.to_int()) == written:
				return written.to_int()
		TYPE_FLOAT:
			if written.is_valid_float() and str(written.to_float()) == written:
				return written.to_float()
	return written


## The parameter as the window checks it: a number or an on/off value whose box is blank is a required one left empty.
## Only a row of the sheet that already held nothing may be closed as it was.
static func asked(dialog: Object, key: String, param: Dictionary) -> Dictionary:
	var box: Control = (dialog.get("_fields") as Dictionary)[key]
	if not box.has_meta(SLOT) or not str(box.get("text")).strip_edges().is_empty():
		return param
	if _in_the_sheet(dialog) and str((box.get_meta(SLOT) as Dictionary)["shown"]).strip_edges().is_empty():
		return param
	var required: Dictionary = param.duplicate()
	required["required"] = true
	return required


## A value remembered from the last row may name what this sheet does not have. Such a box opens on its default.
static func forget_stale(dialog: Object, definition: ACEDefinition, shown: Dictionary, given: Dictionary) -> void:
	if is_same(shown, given):
		return
	var notes: Dictionary = dialog.get("_field_notes")
	var stale: Array = shown.keys().filter(func(key: Variant) -> bool:
		return (str((notes.get(str(key), {}) as Dictionary).get("level", "")) == EventSheetParamFieldFactory.LEVEL_ERROR
			or str((dialog.call("_type_finding_for", str(key)) as Dictionary).get("level", "")) == EventSheetTypeCheck.LEVEL_ERROR))
	for key: Variant in stale:
		shown.erase(key)
	if not stale.is_empty():
		dialog.call("_build_form", definition, shown)


## What a box of the window would write that no line can hold: {body, reason}, or {}. Nothing where the row needs
## something, or a comma that writes two values where one is asked for. A row of the sheet closed as it opened is
## never refused. A number or on/off box says it is blank through asked().
static func refusal(dialog: Object, key: String) -> Dictionary:
	var definition: ACEDefinition = dialog.get("_definition") as ACEDefinition
	var box: Variant = (dialog.get("_fields") as Dictionary).get(key)
	if definition == null or not (box is Control) or not is_instance_valid(box) or bool(dialog.call("_unwritten", key)):
		return {}
	var param: Dictionary = dialog.call("_param_dict", key)
	var texts: PackedStringArray = PackedStringArray()
	if (box as Control).has_meta("vector_axis_edits"):
		for axis: Variant in (box as Control).get_meta("vector_axis_edits"):
			texts.append((axis as LineEdit).text)
	elif (box is LineEdit or box is TextEdit) and not bool(dialog.call("_holds_foreign_reading", box)):
		texts.append(str(box.get("text")))
	if param.is_empty() or texts.is_empty() or str(param.get("hint", "")).begins_with("variable_reference"):
		return {}
	var held: String = str(dialog.call("_extract_value", box))
	var opening: Variant = (dialog.get("_opening_values") as Dictionary).get(key)
	if _in_the_sheet(dialog) and opening != null and str(opening) == held:
		return {}
	var blank: bool = false
	for text: String in texts:
		blank = blank or text.strip_edges().is_empty()
	# A box of words that is switched to translate writes tr("") when empty, which is a line.
	if blank and ((box as Control).has_meta(SLOT) or held.begins_with("tr(")):
		return {}
	var values: Dictionary = (dialog.call("_slot_values") as Dictionary).duplicate()
	values["__host"] = str(definition.metadata.get("node_type", ""))
	values["__verb"] = "%s/%s" % [definition.provider_id, definition.id]
	var was: String = str(opening) if _in_the_sheet(dialog) and opening != null else ""
	# An axis left out is the window's own check, which names the axis.
	if blank and (box as Control).has_meta("vector_axis_edits"):
		return {}
	var template: String = str(definition.metadata.get("codegen_template", ""))
	if not blank and writes_two_values(was):
		return {}
	return problem(dialog, param, template, "" if blank else _first_listing(texts), values)


static func _first_listing(texts: PackedStringArray) -> String:
	for text: String in texts:
		if writes_two_values(text):
			return text
	return texts[0]


## The same answer for one value, wherever it is typed: {body, reason}, or {}. `values` holds the row's other values,
## under "__host" the class the verb runs on, and under "__verb" its provider and id.
static func problem(dialog: Object, param: Dictionary, template: String, value: String, values: Dictionary) -> Dictionary:
	var id: String = str(param.get("id", ""))
	var name_text: String = str(param.get("display_name", id))
	if value.strip_edges().is_empty():
		var typed: bool = int(param.get("type", TYPE_NIL)) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT] \
				or is_true_or_false(param.get("options", []))
		if not typed and (str(param.get("default_value", "")).strip_edges().is_empty()
				or blank_is_code(dialog, template, id, values)):
			return {}
		return _blank(param)
	if not writes_two_values(value) or takes_a_list(template, id, str(param.get("hint", "")), param,
			str(values.get("__verb", ""))):
		return {}
	var parts: PackedStringArray = value.strip_edges().split(",")
	var decimal: bool = parts.size() == 2 and parts[0].strip_edges().is_valid_int() and parts[1].strip_edges().is_valid_int()
	return {"body": EventSheetL10n.translate("Write %s with a point. A comma here writes two values.")
			% ("%s.%s" % [parts[0].strip_edges(), parts[1].strip_edges()]) if decimal
			else EventSheetL10n.translate("%s takes one value. The comma here writes two.") % name_text,
		"reason": EventSheetL10n.translate("fix %s first") % name_text}


static func _blank(param: Dictionary) -> Dictionary:
	var name_text: String = str(param.get("display_name", param.get("id", "")))
	return {"body": EventSheetL10n.translate("%s cannot be left blank - the row has nothing to write.") % name_text,
		"reason": EventSheetL10n.translate("%s is empty") % name_text}


## True when `text` has a comma outside every bracket and quote.
static func writes_two_values(text: String) -> bool:
	var depth: int = 0
	var quote: String = ""
	var index: int = 0
	while index < text.length():
		var glyph: String = text[index]
		if not quote.is_empty():
			if glyph == "\\":
				index += 1
			elif glyph == quote:
				quote = ""
		elif glyph == "\"" or glyph == "'":
			quote = glyph
		elif glyph == "#":
			return false
		elif "([{".contains(glyph):
			depth += 1
		elif ")]}".contains(glyph):
			depth -= 1
		elif glyph == "," and depth == 0:
			return true
		index += 1
	return false


static func _in_quotes(template: String, id: String) -> bool:
	var at: int = template.find("{%s}" % id)
	if at < 0:
		return false
	var before: String = template.substr(0, at)
	return before.get_slice("\n", before.count("\n")).count("\"") % 2 == 1


## True when the slot really takes a list, or holds words between quotes, so a comma belongs in it. `param` and `verb`
## ("provider/id") say what the author of a verb made of it.
static func takes_a_list(template: String, id: String, hint: String, param: Dictionary = {}, verb: String = "") -> bool:
	var slot: String = "{%s}" % id
	if hint == "parameter_list" or template.contains("{, %s}" % id) or _in_quotes(template, id):
		return true
	# The whole of an array, or of a value made of several numbers.
	var whole: RegEx = RegEx.create_from_string(("((^|[^\\w)\\]\"'])\\[\\s*%s\\s*\\]"
		+ "|\\b(Vector[234]i?|Color|Rect2i?|Plane|Quaternion|AABB|Basis|Transform[23]D|Projection)\\(\\s*%s\\s*\\))")
		% [_as_pattern(slot), _as_pattern(slot)])
	if whole.search(template) != null or _made_for_several(template, id, hint, param, verb):
		return true
	if id in ["args", "params", "values"]:
		return template.contains("(%s)" % slot) or template.contains("[%s]" % slot) or template.contains(", %s)" % slot)
	var printed: RegEx = RegEx.create_from_string(
		"(print|print_rich|printerr|push_error|push_warning|\\{level\\})\\(\\{%s\\}\\)" % id)
	return printed.search(template) != null


static func _as_pattern(slot: String) -> String:
	return slot.replace("{", "\\{").replace("}", "\\}")


## True when the author of a verb gave the slot several values to start with, or, in a verb that is not the plugin's
## own, a place that may take several: all the arguments of a call, or a place in an array. There one value is asked
## for when the parameter has a type or starts as a number, or when the verb is that very function, with its own
## parameters.
static func _made_for_several(template: String, id: String, hint: String, param: Dictionary, verb: String) -> bool:
	var starts_as: String = str(param.get("default_value", "")).strip_edges()
	if writes_two_values(starts_as):
		return true
	var verb_id: String = verb.get_slice("/", 1)
	if verb.is_empty() or verb.begins_with("Core/") or not hint in ["", "expression"] or starts_as.is_valid_float() \
			or not int(param.get("type", TYPE_NIL)) in [TYPE_NIL, TYPE_STRING] or starts_as in ["true", "false"] \
			or (verb_id.begins_with("method:") and template.contains("%s({%s})" % [verb_id.trim_prefix("method:"), id])):
		return false
	var several: RegEx = RegEx.create_from_string("(\\(\\s*%s\\s*\\)|(^|[^\\w)\\]\"'])\\[[^\\[\\]]*%s)"
		% [_as_pattern("{%s}" % id), _as_pattern("{%s}" % id)])
	return several.search(template) != null


## True when the line the verb writes is still GDScript with this slot empty: an optional part, or an argument the
## method has its own default for. The row as this sheet would write it decides where it can: a variable's type says
## whether the method needs the argument. Where that line does not load with the verb's own default either, the verb
## is asked about on its own class.
static func blank_is_code(dialog: Object, template: String, id: String, values: Dictionary) -> bool:
	# Between quotes an empty slot is an empty word, which is a line.
	if template.contains("{, %s}" % id) or template.contains("{%s.}" % id) or _in_quotes(template, id):
		return true
	var without: Dictionary = values.merged({id: ""}, true)
	if not EventSheetActionCodegen.collapse_optional_segments(template, without).contains("{%s}" % id):
		return true
	var sheet: EventSheetResource = dialog.call("_lint_sheet") as EventSheetResource
	var definition: ACEDefinition = dialog.get("_definition") as ACEDefinition
	# A list or dictionary variable is written as an empty one: declared by name alone it would take any call.
	for entry: Variant in definition.parameters if definition != null else []:
		var kind: String = str((entry as Dictionary).get("hint", "")).trim_prefix("variable_reference:")
		if kind in ["Array", "Dictionary"] and str((entry as Dictionary).get("id", "")) != id:
			template = template.replace("{%s}" % str((entry as Dictionary).get("id", "")), "[]" if kind == "Array" else "{}")
	if sheet != null:
		if _line_loads(dialog, template, without, sheet):
			return true
		for entry: Variant in definition.parameters if definition != null else []:
			if str((entry as Dictionary).get("id", "")) == id and _line_loads(dialog, template,
					values.merged({id: str((entry as Dictionary).get("default_value", ""))}, true), sheet):
				return false
	var probe: EventSheetResource = EventSheetResource.new()
	var host: String = str(values.get("__host", ""))
	probe.host_class = host if ClassDB.class_exists(host) else (sheet.host_class if sheet != null else "Node")
	return bool(dialog.call("compiles_in_its_slot", _with_literals(dialog, template, id), id, "", values, probe,
			PackedStringArray(["delta", "event"])))


## The template with what the other slots are known to be written in: a choice from a list, a class or function name,
## a quoted word or a vector. A stand-in of no type would let any call through.
static func _with_literals(dialog: Object, template: String, id: String) -> String:
	var definition: ACEDefinition = dialog.get("_definition") as ACEDefinition
	var written: String = template
	var literal: RegEx = RegEx.create_from_string("^(\".*\"|Vector[234]i?[(.].*|Color[(.].*)$")
	for entry: Variant in definition.parameters if definition != null else []:
		var other: Dictionary = entry
		var slot: String = "{%s}" % str(other.get("id", ""))
		if str(other.get("id", "")) == id or written.contains("\"" + slot) or written.contains("var " + slot):
			continue
		var held: String = str(other.get("default_value", ""))
		var called: bool = written.contains(slot + "(") or written.contains(slot + ".new(")
		if held.is_empty() or not (called or literal.search(held) != null
				or not (other.get("options", []) as Array).is_empty()):
			continue
		written = written.replace(slot, held)
	return written


static func _line_loads(dialog: Object, template: String, values: Dictionary, sheet: EventSheetResource) -> bool:
	var host: String = "host." if sheet.behavior_mode else ""
	var line: String = EventSheetActionCodegen._apply_template(template.replace("{host.}", host),
		values.merged({"uid": "0"}, true))
	var lines: PackedStringArray = PackedStringArray()
	for scope_name: String in dialog.call("_scope_names_for", sheet) as PackedStringArray:
		if scope_name.is_valid_identifier():
			lines.append("var %s = null" % scope_name)
	lines.append(line)
	if bool(EventSheetGDScriptLint.lint("\n".join(lines), true, sheet, true).get("ok", false)):
		return true
	lines[lines.size() - 1] = "var __slot_value__ = %s" % line
	return bool(EventSheetGDScriptLint.lint("\n".join(lines), true, sheet, true).get("ok", false))


static func _in_the_sheet(dialog: Object) -> bool:
	var mode: String = str((dialog.get("_context") as Dictionary).get("mode", ""))
	return mode.begins_with("replace") or mode == "batch_edit_params"


## Selects the word a row holds in its dropdown, adding it to the list when the list does not have it, so the row
## gets it back untouched.
static func hold_word(dropdown: OptionButton, held: Variant, label: String = "") -> void:
	for index: int in dropdown.item_count:
		if not dropdown.is_item_separator(index) and str(dropdown.get_item_metadata(index)) == str(held):
			dropdown.set_item_metadata(index, held)
			dropdown.select(index)
			return
	var shown: String = label if not label.is_empty() else str(held)
	dropdown.add_item(shown if not shown.is_empty() else EventSheetL10n.translate("(none)"))
	dropdown.set_item_metadata(dropdown.item_count - 1, held)
	dropdown.select(dropdown.item_count - 1)


## True when the box stands for what a row already says, not for a row being added. The Properties bar borrows the
## window's boxes without a form, and only for a row that is there.
static func row_holds(dialog: Object, key: String) -> bool:
	var formless: bool = dialog.get("_form") == null
	if formless and str((dialog.get("_context") as Dictionary).get("mode", "")).is_empty():
		return true
	var edited: ACEDefinition = (dialog.get("_context") as Dictionary).get("definition") as ACEDefinition
	var definition: ACEDefinition = dialog.get("_definition") as ACEDefinition
	return _in_the_sheet(dialog) and (formless or (dialog.get("_opening_values") as Dictionary).has(key)) \
		and (edited == null or definition == null or edited.id == definition.id)


## True when a variable is of one of the classes in `wanted` ("A|B"), by its declared type or, where the type says no
## class of its own, by the `Name.new()`, `Name.create(...)` or `... as Name` it starts as.
static func holds_class(type_name: String, written: String, wanted: String) -> bool:
	var kind: String = type_name
	if kind in ["", "Variant", "Resource", "RefCounted", "Object"]:
		var made: RegExMatch = RegEx.create_from_string(
			"(?s)^\\s*(\\w+)\\.(?:new|create)(\\((?:[^()]|(?2))*\\))\\s*$|\\bas\\s+(\\w+)\\s*$").search(written)
		kind = made.get_string(1) + made.get_string(3) if made != null else ""
	return wanted.split("|").has(kind)


## False when a block's own field holds something a tick or number box cannot show, such as a name or a call.
static func is_plain(type: int, held: Variant) -> bool:
	if held == null or str(held).is_empty():
		return true
	if type == TYPE_BOOL:
		return str(held) in ["true", "false"]
	var number: float = str(held).to_float()
	return str(held).is_valid_float() and (type == TYPE_FLOAT or number == roundf(number))

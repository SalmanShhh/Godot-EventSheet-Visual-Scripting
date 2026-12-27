@tool
extends RefCounted

# A parameter that is a number, or on or off, is a box of text in the parameters window: it may hold a variable, a call
# or a number written to three places, and none of those survives a tick box or a number box. This file builds the box
# and reads it back. A box left as it opened gives back the very value it was given; a literal typed over it keeps the
# type it names (true, 5, 0.08), and anything else is the text.

## On a text box of the window: {held, shown, type}.
const SLOT := "typed_slot"
## On a tick or number box that stays one (a shader dial, a block's own field): {held, shown}.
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


## Keeps what a tick or number box was opened on.
static func keep(box: Control, held: Variant) -> void:
	box.set_meta(KEPT, {"held": held, "shown": _position(box)})


static func _position(box: Control) -> Variant:
	return (box as CheckBox).button_pressed if box is CheckBox else (box as Range).value


## What a box gives the row. null only for a tick or number box that was moved: the window then reads the box itself.
static func read(dialog: Object, box: Control) -> Variant:
	if box.has_meta(KEPT):
		var kept: Dictionary = box.get_meta(KEPT)
		return kept["held"] if _position(box) == kept["shown"] else null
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
	var mode: String = str((dialog.get("_context") as Dictionary).get("mode", ""))
	var in_the_sheet: bool = mode.begins_with("replace") or mode == "batch_edit_params"
	if in_the_sheet and str((box.get_meta(SLOT) as Dictionary)["shown"]).strip_edges().is_empty():
		return param
	var required: Dictionary = param.duplicate()
	required["required"] = true
	return required


## False when a block's own field holds something a tick or number box cannot show, such as a name or a call.
static func is_plain(type: int, held: Variant) -> bool:
	if held == null or str(held).is_empty():
		return true
	return str(held) in ["true", "false"] if type == TYPE_BOOL else str(held).is_valid_float()

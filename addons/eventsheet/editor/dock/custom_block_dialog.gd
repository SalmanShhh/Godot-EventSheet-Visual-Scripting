@tool
class_name EventSheetCustomBlockDialog
extends RefCounted

# The Custom Block API's generic editor: ONE dialog auto-built from the kind's fields() schema
# (a LineEdit per String field, a CheckBox per bool, a SpinBox per int/float), so a registered
# kind gets add + edit UX with zero UI code. Opens in two modes: add (builds a CustomBlockRow
# from the schema defaults and inserts it below the selection) and edit (rewrites the block's
# fields). Both apply through the dock's undoable-edit funnel. Extracted-component pattern:
# reaches back through _dock for the sheet, insertion, and dirty/status feedback.

var _dock: Control = null


func init(dock: Control) -> void:
	_dock = dock

var _dialog: ConfirmationDialog = null
var _fields_box: VBoxContainer = null
var _field_controls: Dictionary = {}   # field id -> Control (rebuilt per open; kinds differ)
var _target_block: CustomBlockRow = null   # non-null = edit mode
var _target_kind: EventSheetBlockKind = null
var _text_checks: Dictionary = {}   # number or on/off field id held as text -> the note under its box


## Add mode: prompt for a new block of this kind, inserted below the selection on OK.
func open_add(kind_id: String) -> void:
	var kind: EventSheetBlockKind = EventSheetBlockRegistry.get_kind(kind_id)
	if kind == null:
		_dock._set_status("Unknown block kind: %s" % kind_id, true)
		return
	if not _dock._ensure_sheet_for_editing():
		return
	_open(kind, null)


## Edit mode: rewrite an existing block's fields (double-click on the row).
func open_edit(block_resource: Resource) -> void:
	var block: CustomBlockRow = block_resource as CustomBlockRow
	if block == null:
		return
	var kind: EventSheetBlockKind = EventSheetBlockRegistry.get_kind(block.kind_id)
	if kind == null:
		_dock._set_status("This block's kind ('%s') is not registered - its code still compiles, but it needs its pack installed to edit as a form." % block.kind_id, true)
		return
	_open(kind, block)


func _open(kind: EventSheetBlockKind, block: CustomBlockRow) -> void:
	_target_kind = kind
	_target_block = block
	if _dialog == null:
		var parts: Dictionary = EventSheetPopupUI.panel_window("", Vector2i(420, 0), _dock, "Add", _apply, true)
		_dialog = parts["window"]
		_fields_box = parts["box"]
	_dialog.title = ("Edit %s" if block != null else "Add %s") % kind.title
	_dialog.ok_button_text = "Apply" if block != null else "Add"
	# Rebuild the form for THIS kind's schema (the dialog is shared across kinds).
	for stale: Node in _fields_box.get_children():
		stale.queue_free()
	_field_controls.clear()
	_text_checks.clear()
	for field: Dictionary in kind.fields():
		var field_id: String = str(field.get("id", ""))
		var current: Variant = block.fields.get(field_id, _field_default(field)) if block != null else _field_default(field)
		var control: Control = _make_field_control(field, current)
		_field_controls[field_id] = control
		# A resource_path field registers its LineEdit (so reads/tests see a normal text field)
		# but the row shows the edit + its Browse button together.
		var row_control: Control = control.get_parent() as Control if control.get_parent() is Control and control.has_meta("browse_wrapped") else control
		_fields_box.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate(str(field.get("label", field_id))), row_control))
		if control is LineEdit and int(field.get("type", TYPE_STRING)) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT]:
			var note: EventSheetPopupUI.StateNote = EventSheetPopupUI.StateNote.new()
			_fields_box.add_child(note)
			_text_checks[field_id] = {"field": field, "note": note}
			(control as LineEdit).text_changed.connect(func(_t: String) -> void: _check_text_boxes())
	_check_text_boxes()
	EventSheetPopupUI.popup_fitted(_dialog)
	# Focus the first field so add flows are type-and-Enter.
	if not kind.fields().is_empty():
		var first: Control = _field_controls.get(str(kind.fields()[0].get("id", "")), null)
		if first != null:
			first.grab_focus()


const TYPED_SLOT := "res://addons/eventsheet/editor/ace_dialog/typed_slot.gd"


## A number or on/off field held as text is refused empty, or with a comma that writes two values: said under the
## box, with the main button off. True when the form may be applied.
func _check_text_boxes() -> bool:
	var fine: bool = true
	for field_id: String in _text_checks:
		var field: Dictionary = _text_checks[field_id]["field"]
		var note: EventSheetPopupUI.StateNote = _text_checks[field_id]["note"]
		var param: Dictionary = {"id": field_id, "type": field.get("type"),
			"display_name": EventSheetL10n.translate(str(field.get("label", field_id)))}
		var text: String = (_field_controls[field_id] as LineEdit).text
		var untouched: bool = _target_block != null and text == str(_target_block.fields.get(field_id))
		var refused: Dictionary = {} if untouched else load(TYPED_SLOT).problem(null, param, "", text, {})
		note.visible = not refused.is_empty()
		if not refused.is_empty():
			note.say(str(refused["body"]), EventSheetParamFieldFactory.LEVEL_ERROR)
			fine = false
	_dialog.get_ok_button().disabled = not fine
	return fine


## A block being edited gets its own value back from a tick or number box that was not moved.
func _keep_held(box: Control, held: Variant) -> void:
	if _target_block != null and held != null:
		load(TYPED_SLOT).keep(box, held)


## A field's starting value. Two keys mean the same thing: a hand-written schema says `default`,
## while EventSheets.param_spec normalizes to `default_value` - so reading only one of them left a
## `hint: "comparison"` field on its auto-selected first item, silently storing the wrong operator.
func _field_default(field: Dictionary) -> Variant:
	return field.get("default", field.get("default_value", ""))


func _make_field_control(field: Dictionary, current: Variant) -> Control:
	var field_type: int = int(field.get("type", TYPE_STRING))
	# Schema extension: a String field with "options" becomes a dropdown (typed values stay
	# possible via a plain field; options are for closed sets like the preload kind's mode).
	var options: Array = field.get("options", []) if field.get("options") is Array else []
	if field_type == TYPE_STRING and not options.is_empty():
		# Two dialects reach here. A hand-written kind lists plain strings; a kind built through
		# EventSheets.simple_block_kind has been normalized by param_spec into {key, label} pairs.
		# Rendering str(option) on a pair put the literal text `{ "key": "fast", "label": "Fast" }`
		# into the field value, and from there straight into the user's emitted GDScript. The key
		# rides as item metadata, exactly as the ACE params dialog does it, so the dropdown READS
		# its label and STORES its key - and a plain string is its own key, so nothing shipped moves.
		var chooser: OptionButton = OptionButton.new()
		for option: Variant in options:
			var option_key: String = str((option as Dictionary).get("key", "")) if option is Dictionary else str(option)
			var option_label: String = str((option as Dictionary).get("label", option_key)) if option is Dictionary else option_key
			chooser.add_item(option_label)
			chooser.set_item_metadata(chooser.item_count - 1, option_key)
			if option_key == str(current):
				chooser.selected = chooser.item_count - 1
		if _target_block != null and _target_block.fields.has(str(field.get("id", ""))):
			load(TYPED_SLOT).hold_word(chooser, current)
		return chooser
	# Schema extension: hint "resource_path" pairs the text field with a Browse button that
	# opens the editor's resource file dialog - the variable-dialog affordance, on any kind.
	if field_type == TYPE_STRING and str(field.get("hint", "")) == "resource_path":
		var path_row: HBoxContainer = HBoxContainer.new()
		var path_edit: LineEdit = LineEdit.new()
		path_edit.text = str(current) if current != null else ""
		path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		path_edit.set_meta("browse_wrapped", true)
		path_edit.text_submitted.connect(func(_t: String) -> void:
			_apply()
			_dialog.hide()
		)
		var browse: Button = Button.new()
		browse.text = "Browse…"
		browse.pressed.connect(func() -> void: _open_resource_browser(path_edit))
		path_row.add_child(path_edit)
		path_row.add_child(browse)
		return path_edit
	# A name or a call in a number or on/off field is typed text: a tick or a number box would drop it.
	if field_type in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT] and not load(TYPED_SLOT).is_plain(field_type, current):
		field_type = TYPE_STRING
	match field_type:
		TYPE_BOOL:
			var check: CheckBox = CheckBox.new()
			check.button_pressed = str(current) == "true"
			_keep_held(check, current)
			return check
		TYPE_INT, TYPE_FLOAT:
			var spin: SpinBox = SpinBox.new()
			# No step on a decimal: a step rounds what the box shows. The arrows still move by 0.01.
			spin.step = 1.0 if field_type == TYPE_INT else 0.0
			spin.custom_arrow_step = 0.01 if field_type == TYPE_FLOAT else 0.0
			spin.allow_greater = true
			spin.allow_lesser = true
			spin.value = float(current) if current != null else 0.0
			_keep_held(spin, current)
			return spin
		TYPE_COLOR:
			# Colors store as "#rrggbb" STRINGS in the fields dict (JSON-friendly,
			# emit-friendly); an unchecked "Tint" box means no color at all ("").
			var color_row: HBoxContainer = HBoxContainer.new()
			var use_check: CheckBox = CheckBox.new()
			use_check.text = "Tint"
			var picker: ColorPickerButton = ColorPickerButton.new()
			picker.custom_minimum_size = Vector2(64.0, 0.0)
			var current_text: String = str(current).strip_edges() if current != null else ""
			use_check.button_pressed = Color.html_is_valid(current_text)
			picker.color = Color.html(current_text) if Color.html_is_valid(current_text) else Color(0.54, 0.48, 0.85)
			picker.disabled = not use_check.button_pressed
			use_check.toggled.connect(func(on: bool) -> void: picker.disabled = not on)
			color_row.add_child(use_check)
			color_row.add_child(picker)
			color_row.set_meta("use_check", use_check)
			color_row.set_meta("picker", picker)
			return color_row
		_:
			var edit: LineEdit = LineEdit.new()
			edit.text = str(current) if current != null else ""
			edit.text_submitted.connect(func(_t: String) -> void:
				if _check_text_boxes():
					_apply()
					_dialog.hide()
			)
			return edit


## Reads the form back into a fields Dictionary per the kind's schema.
func _collect_fields(kind: EventSheetBlockKind) -> Dictionary:
	var collected: Dictionary = {}
	for field: Dictionary in kind.fields():
		var field_id: String = str(field.get("id", ""))
		var control: Control = _field_controls.get(field_id, null)
		var held: Variant = load(TYPED_SLOT).read(null, control) if control != null and control.has_meta("held_value") else null
		if held != null:
			collected[field_id] = held
		elif control is OptionButton:
			# The KEY, off the item metadata - the item TEXT is the human label and must never be
			# what gets substituted into the emit template.
			var chooser: OptionButton = control as OptionButton
			if chooser.selected >= 0:
				var chosen: Variant = chooser.get_item_metadata(chooser.selected)
				collected[field_id] = chosen if chosen != null else chooser.get_item_text(chooser.selected)
			else:
				collected[field_id] = str(_field_default(field))
		elif control is CheckBox:
			collected[field_id] = (control as CheckBox).button_pressed
		elif control is SpinBox:
			var numeric: float = (control as SpinBox).value
			collected[field_id] = int(numeric) if int(field.get("type", TYPE_STRING)) == TYPE_INT else numeric
		elif control is LineEdit:
			collected[field_id] = (control as LineEdit).text
		elif control is HBoxContainer and (control as HBoxContainer).has_meta("picker"):
			var use_check: CheckBox = (control as HBoxContainer).get_meta("use_check")
			var picker: ColorPickerButton = (control as HBoxContainer).get_meta("picker")
			collected[field_id] = ("#" + picker.color.to_html(picker.color.a < 1.0)) if use_check.button_pressed else ""
	return collected


## The editor's resource file picker, feeding the chosen res:// path back into the field.
## Editor-only by construction (EditorFileDialog); headless/test runs just type the path.
func _open_resource_browser(path_edit: LineEdit) -> void:
	EventSheetPopupUI.browse_file(_dialog, [], func(path: String) -> void: path_edit.text = path)


## One-shot apply (guarded on the kind so confirmed + text_submitted can't double-fire).
func _apply() -> void:
	if _target_kind == null or not _check_text_boxes():
		return
	var kind: EventSheetBlockKind = _target_kind
	var block: CustomBlockRow = _target_block
	_target_kind = null
	_target_block = null
	var new_fields: Dictionary = _collect_fields(kind)
	if block != null:
		var edited: bool = _dock._perform_undoable_sheet_edit("Edit %s" % kind.title, func() -> bool:
			block.fields = new_fields
			return true
		)
		if edited:
			_dock._mark_dirty("Updated %s." % kind.title)
		return
	var added_block: CustomBlockRow = CustomBlockRow.new()
	added_block.kind_id = kind.kind_id
	added_block.fields = new_fields
	var added: bool = _dock._perform_undoable_sheet_edit("Add %s" % kind.title, func() -> bool:
		_dock._ace_apply._insert_row_below_selection(added_block)
		return true
	)
	if added:
		_dock._mark_dirty("Added %s." % kind.title)

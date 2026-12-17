# Godot EventSheets - the small form Run now opens for a chore that has variables shown in the Inspector.
#
# A chore's exported variables are its questions: a prefix to rename with, a start number, a tick. Run now
# asks them in one window - one box per variable, filled with what was used last time, or the variable's own
# value the first time - and runs the tool with the answers. A chore with no such variable runs straight away,
# as before. The answers are set on the tool before it runs; nothing is added to the file the sheet compiles
# to, so Godot's File > Run, which never sees this window, runs the tool with the values written in it.
#
# What is remembered is kept per tool, in the project's own user folder. All the questions the window asks are
# static, so a test asks the same ones.
@tool
class_name EventSheetAskValuesWindow
extends RefCounted

## The types the form can ask: the ones a plain box answers without any reading of code.
const ASKED_TYPES: PackedStringArray = ["String", "int", "float", "bool"]
## Where the answers are kept. A variable so a test can point it at a folder of its own.
static var store_path: String = "user://eventforge_tool_values.cfg"

var _dialog: ConfirmationDialog = null
var _fields: Dictionary = {}
var _on_run: Callable = Callable()


## The questions a sheet asks: [{name, type, default}] for each exported variable of a type a box can answer,
## in the order the sheet declares them. Variables inside groups are asked too.
static func questions_for(sheet: EventSheetResource) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if sheet == null:
		return found
	_collect(sheet.events, found)
	var declared: Dictionary = sheet.variables
	for variable_name: Variant in declared:
		var spec: Dictionary = declared[variable_name] if declared[variable_name] is Dictionary else {}
		if bool(spec.get("exported", false)) and ASKED_TYPES.has(str(spec.get("type", ""))):
			found.append({"name": str(variable_name), "type": str(spec.get("type", "")), "default": spec.get("default", null)})
	return found


static func _collect(rows: Array, found: Array[Dictionary]) -> void:
	for entry: Variant in rows:
		if entry is LocalVariable:
			var variable: LocalVariable = entry as LocalVariable
			if variable.exported and not variable.expression_default and ASKED_TYPES.has(variable.type_name) \
					and not _has_name(found, variable.name):
				found.append({"name": variable.name, "type": variable.type_name, "default": variable.default_value})
		elif entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_collect(group.events if not group.events.is_empty() else group.rows, found)


static func _has_name(found: Array[Dictionary], variable_name: String) -> bool:
	for entry: Dictionary in found:
		if str(entry["name"]) == variable_name:
			return true
	return false


## The words a variable's box is labelled with: "start_number" reads "Start number".
static func label_for(variable_name: String) -> String:
	var words: String = variable_name.replace("_", " ").strip_edges()
	return words.substr(0, 1).to_upper() + words.substr(1) if not words.is_empty() else words


## What a box's text means for a type, or `fallback` when it does not read as one.
static func value_from_text(type_name: String, text: String, fallback: Variant) -> Variant:
	match type_name:
		"int":
			return int(text) if text.strip_edges().is_valid_int() else fallback
		"float":
			return float(text) if text.strip_edges().is_valid_float() else fallback
		"bool":
			return text.strip_edges().to_lower() == "true"
	return text


## What was answered last time for a tool, as {variable name: value}; empty when it was never asked.
static func recall(script_path: String) -> Dictionary:
	var store: ConfigFile = ConfigFile.new()
	var remembered: Dictionary = {}
	if store.load(store_path) != OK or not store.has_section(script_path):
		return remembered
	for key: String in store.get_section_keys(script_path):
		remembered[key] = store.get_value(script_path, key)
	return remembered


static func remember(script_path: String, values: Dictionary) -> void:
	var store: ConfigFile = ConfigFile.new()
	store.load(store_path)
	for key: Variant in values:
		store.set_value(script_path, str(key), values[key])
	store.save(store_path)


## The value a box starts with: what was used last time when it is still a value of the right type, else the
## variable's own.
static func starting_value(question: Dictionary, remembered: Dictionary) -> Variant:
	var variable_name: String = str(question["name"])
	if remembered.has(variable_name) and _fits(str(question["type"]), remembered[variable_name]):
		return remembered[variable_name]
	return question.get("default", null)


static func _fits(type_name: String, value: Variant) -> bool:
	match type_name:
		"int":
			return value is int
		"float":
			return value is float or value is int
		"bool":
			return value is bool
	return value is String


## Opens the form for `questions`; `on_run(values)` is called with {name: value} when Run is pressed.
func open(tool_title: String, questions: Array[Dictionary], remembered: Dictionary, parent_node: Node, on_run: Callable) -> void:
	_on_run = on_run
	if _dialog != null and is_instance_valid(_dialog):
		_dialog.queue_free()
	var parts: Dictionary = EventSheetPopupUI.panel_window(tool_title, Vector2i.ZERO, parent_node, EventSheetL10n.translate("Run"), _on_confirmed, false)
	_dialog = parts["window"]
	var form: VBoxContainer = parts["box"]
	_fields.clear()
	var boxes: VBoxContainer = EventSheetPopupUI.form_box()
	for question: Dictionary in questions:
		var field: Control = _field_for(question, starting_value(question, remembered))
		_fields[str(question["name"])] = {"control": field, "type": str(question["type"]), "default": question.get("default", null)}
		boxes.add_child(EventSheetPopupUI.form_row(label_for(str(question["name"])), field))
	form.add_child(boxes)
	form.add_child(EventSheetPopupUI.hint_label(EventSheetL10n.translate("Filled in with what you used last time.")))
	form.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(380.0), 0.0)
	EventSheetPopupUI.popup_fitted(_dialog, Vector2i(EventSheetPalette.scaled(420), 0))


static func _field_for(question: Dictionary, value: Variant) -> Control:
	match str(question["type"]):
		"bool":
			var tick: CheckBox = CheckBox.new()
			tick.button_pressed = bool(value)
			return tick
		"int", "float":
			var spin: SpinBox = SpinBox.new()
			spin.allow_greater = true
			spin.allow_lesser = true
			spin.step = 1.0 if str(question["type"]) == "int" else 0.01
			spin.value = float(value) if value != null else 0.0
			return spin
	var edit: LineEdit = LineEdit.new()
	edit.text = str(value) if value != null else ""
	return edit


## The answers as they stand in the boxes.
func answers() -> Dictionary:
	var values: Dictionary = {}
	for variable_name: String in _fields:
		var entry: Dictionary = _fields[variable_name]
		var control: Control = entry["control"]
		var type_name: String = str(entry["type"])
		if control is CheckBox:
			values[variable_name] = (control as CheckBox).button_pressed
		elif control is SpinBox:
			var number: float = (control as SpinBox).value
			values[variable_name] = int(number) if type_name == "int" else number
		else:
			values[variable_name] = (control as LineEdit).text
	return values


func _on_confirmed() -> void:
	# Out of the way first, so what the tool does (and anything it opens) is not behind a window.
	if _dialog != null:
		_dialog.hide()
	if _on_run.is_valid():
		_on_run.call(answers())


## The form's window, for a test or a picture that drives it.
func window() -> ConfirmationDialog:
	return _dialog


func free_window() -> void:
	if _dialog != null and is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = null

# Godot EventSheets - the Add Variable window and the operator words, pinned where they are decided.
#
# The window asks for the variable in one plain form, with the rarer answers behind Advanced. So the
# order of the rows is the test, along with what each place a variable belongs to does to the rest -
# a Local can never be an Inspector property, a Constant is neither Static nor a property, a Global
# asks the one extra question of which autoload it lands on - and that the Code line is the
# compiler's own.
@tool
class_name VariableDialogV5Test
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var ok: bool = true
	var host: Node = Node.new()
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.custom_class_name = "Player"
	sheet.host_class = "CharacterBody2D"
	sheet.variables = {"taken": {"type": "int", "default": 0}}
	var dialog: EventSheetVariableDialog = EventSheetVariableDialog.new()
	dialog.init_dialog(host)
	dialog.set_sheet_provider(func() -> EventSheetResource: return sheet)
	dialog.open_for_edit("global", {}, "hp", "int", "100", false, "Add variable")

	# ── The title says the gesture ──
	ok = _check("the dialog is titled Add Variable", dialog._dialog.title, "Add Variable") and ok
	ok = _check("editing says so instead", _edit_title(dialog, sheet), "Edit Variable") and ok

	# ── The rows the window pins, in order ──
	dialog.open_for_edit("global", {}, "hp", "int", "100", false, "Add variable")
	ok = _check("the rows read in order", Array(dialog.field_order()), [
		"Name", "Type", "Class", "Value", "Description", "Inspector", "Look", "Range", "Group", "Belongs to", "Write into",
		"Keyword", "Multiplayer", "On change", "Code"
	]) and ok
	ok = _check("a plain variable shows the plain rows, with Advanced closed",
		[Array(dialog.field_order(true)), dialog._advanced.button_pressed],
		[["Name", "Type", "Value", "Description", "Inspector", "Code"], false]) and ok
	dialog._advanced.button_pressed = true
	ok = _check("Advanced shows the rest, without the question only a Global asks",
		Array(dialog.field_order(true)),
		["Name", "Type", "Value", "Description", "Inspector", "Look", "Group", "Belongs to", "Keyword", "Multiplayer",
			"On change", "Code"]) and ok
	ok = _check("a member variable is offered Constant and Static",
		_visible_flags(dialog), ["Constant", "Static"]) and ok
	ok = _check("Belongs to offers the three places", _scope_keys(dialog), ["instance", "local", "global"]) and ok
	ok = _check("each says what it means, naming the object",
		dialog._scope_option.get_item_tooltip(0).replace("\n", " ").begins_with("One per Player."), true) and ok

	# ── The type list: the three everybody needs, a divider, then the rest - stored types as
	# METADATA, so the words can read plainly while the .gd round-trip is unchanged ──
	ok = _check("the type list leads with the basic types, each named as GDScript writes it", _type_labels(dialog, 3),
		["bool · True or false", "int · Whole number", "float · Number with decimals"]) and ok
	ok = _check("int stores a real Godot type", dialog._selected_stored_type(), "int") and ok
	ok = _check("Text says what it holds",
		EventSheetVariableDialog.type_description("String"), "Text: names, messages, file paths. File and folder pickers, big text boxes and dropdowns are its looks.") and ok
	ok = _check("the chosen type shows its own name",
		dialog._type_option.get_item_text(dialog._type_option.selected), "int · Whole number") and ok

	# ── What each scope does to the rest of the form ──
	dialog._apply_scope_key(EventSheetVariableSentence.SCOPE_LOCAL)
	ok = _check("a Local reads as a Local row", dialog.row_preview_text(), "Local whole number  hp = 100") and ok
	ok = _check("a Local can never be an Inspector property", dialog._exported_check.disabled, true) and ok
	dialog._apply_scope_key(EventSheetVariableSentence.SCOPE_CONSTANT)
	ok = _check("a Constant greys Static", dialog._static_check.disabled, true) and ok
	ok = _check("…and the Inspector with it", dialog._exported_check.disabled, true) and ok
	ok = _check("a Constant emits const", dialog.code_line_text(), "const hp: int = 100") and ok
	dialog._apply_scope_key(EventSheetVariableSentence.SCOPE_STATIC)
	ok = _check("Static in the dropdown ticks the Static flag", dialog._static_check.button_pressed, true) and ok
	ok = _check("a Static emits static var", dialog.code_line_text(), "static var hp: int = 100") and ok
	dialog._apply_scope_key(EventSheetVariableSentence.SCOPE_GLOBAL)
	ok = _check("Global reveals the write-into picker", dialog._global_target_row.visible, true) and ok
	ok = _check("…and the picker always offers to make one",
		dialog._global_target_option.get_item_text(dialog._global_target_option.item_count - 1), "New autoload sheet…") and ok
	ok = _check("a Global reads as a Global row", dialog.row_preview_text(), "Global whole number  hp = 100") and ok

	# ── A clash is shown INLINE while you type, not on OK ──
	dialog._apply_scope_key(EventSheetVariableSentence.SCOPE_INSTANCE)
	dialog._name_edit.text = "taken"
	dialog._refresh_name_warning()
	dialog._refresh_reading()
	ok = _check("a name already taken here is flagged under the field", dialog._name_warning.visible, true) and ok
	ok = _check("…and says so plainly", dialog._name_warning.text,
		"\"taken\" is already a variable here - pick another name.") and ok
	ok = _check("…as a refusal, Add off while it holds", [dialog._name_warning.tone, dialog._dialog.get_ok_button().disabled],
		[EventSheetPopupUI.TONE_ERROR, true]) and ok
	dialog._name_edit.text = "hp"
	dialog._refresh_name_warning()
	ok = _check("a free name is not flagged", dialog._name_warning.visible, false) and ok
	ok = _check("the variable being edited never clashes with itself",
		_clash_while_editing(dialog, sheet), false) and ok
	ok = _check("…nor does a member variable, which opens with its resource rather than a name",
		_member_clash_while_editing(dialog, sheet), [false, true]) and ok

	# ── The Code line is the line the compiler writes ──
	dialog.open_for_edit("global", {}, "hp", "int", "100", false, "Add variable")
	ok = _check("Code is the line the compiler will write", dialog._code_edit.text, "@export var hp: int = 100") and ok
	ok = _check("a group heading in the type list is not a type", dialog._type_option.is_item_separator(0), true) and ok

	# ── The main button is off until it can work ──
	var add: Button = dialog._dialog.get_ok_button()
	ok = _check("a named variable can be added", add.disabled, false) and ok
	dialog._name_edit.text = ""
	dialog._refresh_reading()
	ok = _check("an unnamed one cannot", add.disabled, true) and ok

	# ── Editing something that uses Advanced opens it ──
	dialog.open_for_edit("global", {"editing": true, "attributes": {"group": "Combat"}}, "hp", "int", "1", false, "Edit", false, true)
	ok = _check("a grouped variable opens Advanced", dialog._advanced.button_pressed, true) and ok
	dialog.open_for_edit("global", {"editing": true}, "hp", "int", "1", false, "Edit", true)
	ok = _check("so does a constant", dialog._advanced.button_pressed, true) and ok
	dialog.open_for_edit("global", {"editing": true}, "hp", "int", "1", false, "Edit", false, true)
	ok = _check("a plain one leaves it closed", dialog._advanced.button_pressed, false) and ok

	# ── A new variable starts on the object; an edit never moves ──
	dialog._apply_scope_key(EventSheetVariableSentence.SCOPE_LOCAL)
	dialog.open("global")
	ok = _check("a fresh variable starts on the object, whatever the last one was",
		dialog.current_scope_word(), EventSheetVariableSentence.SCOPE_INSTANCE) and ok
	dialog.open_for_edit("global", {"editing": true, "original_name": "taken"}, "taken", "int", "0", false, "Edit Variable")
	ok = _check("editing opens on the variable's own scope",
		dialog.current_scope_word(), EventSheetVariableSentence.SCOPE_INSTANCE) and ok

	# ── the operator list reads as the row reads, and keeps the token it inserts ──────
	ok = _check("the operator labels lead with the symbol", _comparison_labels(), [
		"=  equal to", "≠  not equal to", "<  less than", "≤  at most", ">  greater than", "≥  at least"
	]) and ok
	ok = _check("the inserted tokens are untouched", _comparison_keys(),
		Array(EventForgeACEFactory.COMPARISON_OPERATORS)) and ok
	ok = _check("a params dialog shows the GDScript form muted", _params_operator_note(), "<=") and ok

	# The dropdown speaks the sheet's READING words, but the dialog files its answer by STORAGE: a
	# caller opening it on "instance" - the Add submenu's Instance variable…, the parameters dialog's
	# Add-this-name fix - means the object's own variables, and had its answer filed as an event local.
	ok = _check("opening on Instance files a variable of the object",
		_confirmed_scope(host, EventSheetVariableSentence.SCOPE_INSTANCE), "global") and ok
	ok = _check("opening on Local still files a local", _confirmed_scope(host, "local"), "local") and ok

	ok = _test_problems_are_said_under_their_field(dialog) and ok
	ok = _check("a variable placed among the events keeps its Inspector tick through OK",
		_confirmed_export(host, "tree"), true) and ok
	ok = _check("so does a sheet-level one", _confirmed_export(host, "global"), true) and ok
	host.free()
	return ok


## Whether a confirm files the variable as an Inspector property when the dialog is EDITING one that
## already is (opened with `scope`, exported ticked) and OK is pressed with nothing changed.
static func _confirmed_export(host: Node, scope: String) -> bool:
	var dialog: EventSheetVariableDialog = EventSheetVariableDialog.new()
	dialog.init_dialog(host)
	dialog.set_sheet_provider(func() -> Variant: return null)
	var seen: Dictionary = {}
	dialog.variable_confirmed.connect(func(_n: String, _t: String, _d: Variant, _s: String, _c: Dictionary, _ic: bool, exported: bool, _o: PackedStringArray, _a: Dictionary, _r: bool, _st: bool) -> void:
		seen["exported"] = exported)
	dialog.open_for_edit(scope, {"editing": true}, "move_speed", "float", 200.0, false, "Edit Variable", false, true)
	dialog._on_confirmed()
	return bool(seen.get("exported", false))


## The storage a confirm files its answer under when the dialog is opened on `opened_scope`. A fresh
## dialog each time, because a used one deliberately reopens on the scope the last variable had.
static func _confirmed_scope(host: Node, opened_scope: String) -> String:
	var dialog: EventSheetVariableDialog = EventSheetVariableDialog.new()
	dialog.init_dialog(host)
	dialog.set_sheet_provider(func() -> Variant: return null)
	var seen: Dictionary = {}
	dialog.variable_confirmed.connect(func(_n: String, _t: String, _d: Variant, scope: String, _c: Dictionary, _ic: bool, _ex: bool, _o: PackedStringArray, _a: Dictionary, _r: bool, _st: bool) -> void:
		seen["scope"] = scope)
	dialog.open(opened_scope)
	dialog._name_edit.text = "armour"
	dialog._on_confirmed()
	return str(seen.get("scope", ""))


## A problem is one line under its own field, and the main button waits until it is answered.
static func _test_problems_are_said_under_their_field(dialog: EventSheetVariableDialog) -> bool:
	dialog.open_for_edit("global", {}, "loot", "Array", "[1, 2, 3]", false, "Add variable")
	var ok: bool = _check("a literal that parses says nothing", dialog._value_problem_note.visible, false)
	dialog._default_edit.text = "[1, 2"
	dialog._default_edit.text_changed.emit("[1, 2")
	ok = _check("one that does not says why under Value, and Add waits",
		[dialog._value_problem_note.visible, dialog._dialog.get_ok_button().disabled], [true, true]) and ok
	dialog._default_edit.text = "[1, 2]"
	dialog._default_edit.text_changed.emit("[1, 2]")
	ok = _check("fixing it takes the line away",
		[dialog._value_problem_note.visible, dialog._dialog.get_ok_button().disabled], [false, false]) and ok
	dialog.open_for_edit("global", {}, "anything", "Variant", "", false, "Add variable")
	ok = _check("a type that cannot be frozen greys the Constant tick", dialog._const_check.disabled, true) and ok
	dialog.open_for_edit("global", {}, "taken", "int", "0", true, "Edit variable")
	ok = _check("a locked type says why under Type",
		[dialog._type_note.visible, dialog._type_note.text, dialog._type_note.tone],
		[true, "Type is locked because this variable is already in use.", EventSheetPopupUI.TONE_WARNING]) and ok
	return ok


## The scope keys the dropdown offers, in order.
## The flags actually on screen right now, in the order they read.
static func _visible_flags(dialog: EventSheetVariableDialog) -> Array:
	var shown: Array = []
	for child: Node in dialog._static_check.get_parent().get_children():
		if child is CheckBox and (child as CheckBox).visible:
			shown.append((child as CheckBox).text)
	return shown


static func _scope_keys(dialog: EventSheetVariableDialog) -> Array:
	var keys: Array = []
	for index: int in range(dialog._scope_option.item_count):
		keys.append(str(dialog._scope_option.get_item_metadata(index)))
	return keys


## The first `count` type labels.
static func _type_labels(dialog: EventSheetVariableDialog, count: int) -> Array:
	var labels: Array = []
	for index: int in range(dialog._type_option.item_count):
		if not dialog._type_option.is_item_separator(index) and labels.size() < count:
			labels.append(dialog._type_option.get_item_text(index))
	return labels


## The window title after opening on an existing variable.
static func _edit_title(dialog: EventSheetVariableDialog, _sheet: EventSheetResource) -> String:
	dialog.open_for_edit("global", {"editing": true, "original_name": "hp"}, "hp", "int", "100", false, "Edit Variable")
	return dialog._dialog.title


## Whether the variable a dialog opened ON is reported as clashing with itself.
static func _clash_while_editing(dialog: EventSheetVariableDialog, _sheet: EventSheetResource) -> bool:
	dialog.open_for_edit("global", {"editing": true, "original_name": "taken"}, "taken", "int", "0", false, "Edit Variable")
	return dialog.name_clashes("taken")


## A member variable (`var health = 10` in the file) opens with its resource: keeping its name is not a
## clash, while another member's name still is. [own name, other member's name].
static func _member_clash_while_editing(dialog: EventSheetVariableDialog, sheet: EventSheetResource) -> Array:
	var health: LocalVariable = LocalVariable.new()
	health.name = "health"
	var speed: LocalVariable = LocalVariable.new()
	speed.name = "walk_speed"
	sheet.events = [health, speed]
	dialog.open_for_edit("tree", {"editing": true, "variable_resource": health}, "health", "int", "10", false,
		"Edit Variable")
	var answer: Array = [dialog.name_clashes("health"), dialog.name_clashes("walk_speed")]
	sheet.events = []
	return answer


static func _comparison_labels() -> Array:
	var labels: Array = []
	for option: Dictionary in EventForgeACEFactory.COMPARISON_OPTIONS:
		labels.append(str(option["label"]))
	return labels


static func _comparison_keys() -> Array:
	var keys: Array = []
	for option: Dictionary in EventForgeACEFactory.COMPARISON_OPTIONS:
		keys.append(str(option["key"]))
	return keys


## The muted code note beside an operator dropdown built by the ACE params dialog - the promise
## that a dialog showing the friendly words still shows the token it will insert.
static func _params_operator_note() -> String:
	var params: ACEParamsDialog = ACEParamsDialog.new()
	var field: Control = params._create_field(
		{"type": TYPE_STRING, "default_value": "<=", "options": EventForgeACEFactory.COMPARISON_OPTIONS},
		{}, "op", "")
	var dropdown: OptionButton = params._fields["op"] as OptionButton
	var note: String = (dropdown.get_meta("code_note") as Label).text if dropdown.has_meta("code_note") else ""
	field.free()
	return note


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("variable_dialog_fields_test", label, actual, expected)

# Godot EventSheets - the "New editor tool" window: "What do you want to make?"
#
# The fifteen kinds of editor tool, shown in three groups that answer the question a person actually
# has, so nobody has to know what an EditorInspectorPlugin is to find "buttons in the Inspector". Each
# choice carries one plain sentence; the one that is selected also names the Godot class it is and says
# where its file goes. The same window opens from Menu > Sheet, the Start page, the New-Sheet menu and the
# FileSystem's Create New list, and each hands the choice on in `chosen`.
#
# Built with EventSheetPopupUI helpers (house rule). It is parented to whatever node the caller passes
# to init_dialog(), so it never reaches into the workspace dock, which may not exist yet when the
# FileSystem entry fires.
@tool
class_name EventSheetNewToolDialog
extends RefCounted

signal chosen(starter_id: int)

## The choice a fresh window opens on: the one-click chore, the smallest tool and the one most people want.
const DEFAULT_CHOICE: int = 10

var _dialog: ConfirmationDialog = null
var _choices: Dictionary = {}
var _selected: int = DEFAULT_CHOICE
var _name_label: Label = null
var _about_label: Label = null


## One choice in the window: its name, and under it the plain sentence. A click selects it, a double
## click makes it.
class Choice extends PanelContainer:
	signal picked(starter_id: int)
	signal made(starter_id: int)

	var starter_id: int = 0
	var _chosen: bool = false

	func setup(id: int, title: String, sentence: String) -> void:
		starter_id = id
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = sentence
		var rows: VBoxContainer = VBoxContainer.new()
		rows.add_theme_constant_override("separation", 1)
		rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var name_label: Label = Label.new()
		name_label.text = title
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows.add_child(name_label)
		var sentence_label: Label = Label.new()
		sentence_label.text = sentence
		sentence_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sentence_label.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(150.0), 0.0)
		sentence_label.add_theme_font_size_override("font_size", EventSheetPalette.scaled(11))
		sentence_label.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
		sentence_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows.add_child(sentence_label)
		add_child(rows)
		set_chosen(false)

	func set_chosen(on: bool) -> void:
		_chosen = on
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.set_corner_radius_all(3)
		box.content_margin_left = 9.0
		box.content_margin_right = 9.0
		box.content_margin_top = 5.0
		box.content_margin_bottom = 5.0
		if on:
			var accent: Color = EventSheetPopupUI.accent_color()
			box.bg_color = Color(accent.r, accent.g, accent.b, 0.28)
		else:
			box.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		add_theme_stylebox_override("panel", box)

	func is_chosen() -> bool:
		return _chosen

	func _gui_input(event: InputEvent) -> void:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
			return
		picked.emit(starter_id)
		if click.double_click:
			made.emit(starter_id)


func init_dialog(parent_node: Node) -> void:
	if _dialog != null:
		return
	var parts: Dictionary = EventSheetPopupUI.panel_window(EventSheetL10n.translate("New editor tool"), Vector2i.ZERO,
		parent_node, EventSheetL10n.translate("Make it"), _on_confirmed, true)
	_dialog = parts["window"]
	var form: VBoxContainer = parts["box"]
	var title: Label = Label.new()
	title.text = EventSheetL10n.translate("What do you want to make?")
	form.add_child(title)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", EventSheetPalette.scaled(16))
	for group: Dictionary in EventSheetStarterTemplates.EDITOR_TOOL_GROUPS:
		columns.add_child(_build_column(group))
	form.add_child(EventSheetPopupUI.panel_section(columns))
	_name_label = Label.new()
	_about_label = Label.new()
	_about_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about_label.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(520.0), 0.0)
	_about_label.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
	var about_box: VBoxContainer = VBoxContainer.new()
	about_box.add_child(_name_label)
	about_box.add_child(_about_label)
	form.add_child(about_box)
	_select(DEFAULT_CHOICE)


## One column of choices under its question.
func _build_column(group: Dictionary) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.add_child(EventSheetPopupUI.section_header(EventSheetL10n.translate(str(group["title"]))))
	# The group that holds ten shapes reads in two columns of five, so the window stays about as tall as the others.
	var ids: Array = group["ids"]
	var holder: Control = column
	if ids.size() > 6:
		var grid: GridContainer = GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 2)
		grid.add_theme_constant_override("v_separation", 2)
		column.add_child(grid)
		holder = grid
	for id_value: Variant in ids:
		var id: int = int(id_value)
		var choice: Choice = Choice.new()
		choice.setup(id, EventSheetL10n.translate(shape_label(id)), EventSheetL10n.translate(str(EventSheetStarterTemplates.EDITOR_TOOL_PLAIN.get(id, ""))))
		choice.picked.connect(_select)
		choice.made.connect(func(made_id: int) -> void:
			_select(made_id)
			_dialog.hide()
			chosen.emit(made_id))
		holder.add_child(choice)
		_choices[id] = choice
	return column


## The shape's own name, as the New-Sheet list and the Manual spell it.
static func shape_label(starter_id: int) -> String:
	for shape: Dictionary in EventSheetStarterTemplates.EDITOR_TOOL_SHAPES:
		if int(shape["id"]) == starter_id:
			return str(shape["label"])
	return ""


## The sentence under the choice that is selected: the Godot class it is, and where its file goes.
static func about_text(starter_id: int) -> String:
	var host: String = EventSheetStarterTemplates.host_class_of(starter_id)
	var where: String = EventSheetL10n.translate(str(EventSheetStarterTemplates.EDITOR_TOOL_WHERE.get(starter_id, "")))
	if host.is_empty():
		return where
	return "%s %s" % [EventSheetL10n.translate("Godot's %s.") % host, where]


func _select(starter_id: int) -> void:
	_selected = starter_id
	for id: Variant in _choices:
		(_choices[id] as Choice).set_chosen(int(id) == starter_id)
	if _name_label != null:
		_name_label.text = EventSheetL10n.translate(shape_label(starter_id))
		_about_label.text = about_text(starter_id)


## The choice that is selected now.
func selected_id() -> int:
	return _selected


## Opens the window with the one-click chore selected.
func open() -> void:
	if _dialog == null:
		return
	_select(DEFAULT_CHOICE)
	EventSheetPopupUI.popup_fitted(_dialog, Vector2i(EventSheetPalette.scaled(760), 0))


func _on_confirmed() -> void:
	chosen.emit(_selected)


## Frees the window. The owner holds this dialog for its lifetime and calls this on teardown.
func free_dialog() -> void:
	if _dialog != null and is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = null

# Godot EventSheets - the pieces of a plain window: one column of names with colons, a field beside
# each, what is wrong with a field on a line under it, a read-only line of code, and the Advanced
# switch. Used by the windows that make things; loaded by path, so nothing compiles until a window
# is opened.
@tool
extends RefCounted

## The width a plain window's rows are laid out at, at 1x.
const WIDTH := 490.0
## The space between two rows, at 1x.
const ROW_GAP := 4.0


## The two-column grid the rows of a window go in.
static func grid(into: Container) -> GridContainer:
	var made: GridContainer = GridContainer.new()
	made.columns = 2
	made.add_theme_constant_override("v_separation", int(EventSheetPalette.scaled_f(ROW_GAP)))
	into.add_child(made)
	return made


## One row: `name` with a colon on the left and `field` on the right. Returns the cell that holds the
## field, which more can go under; hiding the cell hides the name with it.
static func row(into: GridContainer, name: String, field: Control, tip: String = "") -> VBoxContainer:
	var label: Label = Label.new()
	label.text = "%s:" % EventSheetL10n.translate(name)
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_meta("row_name", EventSheetL10n.translate(name))
	var cell: VBoxContainer = VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(field)
	into.add_child(label)
	into.add_child(cell)
	# The name sits level with the first line of its field, however tall the theme makes it.
	field.resized.connect(func() -> void: label.custom_minimum_size.y = minf(field.size.y, EventSheetPalette.scaled_f(34.0)))
	cell.visibility_changed.connect(func() -> void: label.visible = cell.visible)
	if not tip.is_empty():
		explain(label, tip)
		if field.tooltip_text.is_empty():
			explain(field, tip)
	return cell


## Puts a wrapped tooltip on a control, one that ignores the pointer by default included.
static func explain(control: Control, tip: String) -> void:
	control.tooltip_text = EventSheetPopupUI.wrapped_tooltip(tip)
	if control is Label:
		control.mouse_filter = Control.MOUSE_FILTER_STOP


## The one line under a field that says what is wrong with it, hidden until there is something.
static func note(under: Control) -> EventSheetPopupUI.StateNote:
	var made: EventSheetPopupUI.StateNote = EventSheetPopupUI.StateNote.new(EventSheetPalette.scaled_f(300.0))
	made.plain = true
	under.add_child(made)
	return made


## The line the window will write, read-only, in the code font.
static func code_line() -> LineEdit:
	var line: LineEdit = LineEdit.new()
	line.editable = false
	line.focus_mode = Control.FOCUS_CLICK
	var mono: Font = EventSheetPopupUI.editor_font("source")
	if mono != null:
		line.add_theme_font_override("font", mono)
	return line


## A read-only code box keeps the Tab key for itself, so nothing after it could be reached by keyboard.
## This takes it out of the Tab order, and lets Tab leave it once a click has put the focus there.
static func let_tab_pass(box: TextEdit) -> void:
	box.focus_mode = Control.FOCUS_CLICK
	box.gui_input.connect(func(event: InputEvent) -> void:
		var next: Control = null
		if event.is_action_pressed("ui_focus_next", true, true):
			next = box.find_next_valid_focus()
		elif event.is_action_pressed("ui_focus_prev", true, true):
			next = box.find_prev_valid_focus()
		if next != null:
			box.accept_event()
			next.grab_focus())


## The first column of a list whose rows are ticked holds the tick and nothing else, so a click on the
## words of a row picks it and only a click on the tick changes it. A line with no tick starts in the
## same column and runs on into the next (`wide_line`). Sized from the theme: the arrow's indent, the
## row's own, and the box.
static func tick_column(tree: Tree) -> void:
	tree.set_column_expand(0, false)
	tree.set_column_clip_content(0, true)
	var measure: Callable = func() -> void:
		var box: Texture2D = tree.get_theme_icon("checked", "Tree")
		tree.set_column_custom_minimum_width(0, tree.get_theme_constant("item_margin", "Tree") * 2
			+ (16 if box == null else box.get_width()) + tree.get_theme_constant("h_separation", "Tree") * 2)
	measure.call()
	tree.theme_changed.connect(measure)


## Puts a tick in a row's tick column. A screen reader reads it with the row's words.
static func tick(item: TreeItem, ticked: bool, editable: bool, words: String) -> void:
	item.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
	item.set_editable(0, editable)
	item.set_checked(0, ticked)
	item.set_description(0, words)


## A line with no tick, a group's name for one: its words may use the room of the columns it leaves empty.
static func wide_line(item: TreeItem, words: String) -> void:
	item.set_text(0, words)
	item.set_expand_right(0, true)


## A dropdown that does not widen its window for its longest choice.
static func dropdown() -> OptionButton:
	var made: OptionButton = OptionButton.new()
	made.fit_to_longest_item = false
	made.clip_text = true
	return made


## The "Advanced" switch at the foot of a window, the control Godot uses for the same thing.
static func advanced_switch(into: Container, toggled: Callable) -> CheckButton:
	var line: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = EventSheetL10n.translate("Advanced")
	line.add_child(label)
	var made: CheckButton = CheckButton.new()
	made.toggled.connect(toggled)
	line.add_child(made)
	into.add_child(line)
	return made


## A second small window over a window, for what a row's "More…" holds. Returns its column.
static func side_window(over: Window, title: String) -> Array:
	var window: AcceptDialog = AcceptDialog.new()
	window.title = title
	window.ok_button_text = EventSheetL10n.translate("Done")
	window.visible = false
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size.x = EventSheetPalette.scaled_f(WIDTH)
	window.add_child(column)
	over.add_child(window)
	return [window, column]


## Re-fits an open window to what it now shows, about the same centre.
static func refit(window: Window) -> void:
	if window == null or not window.visible or not window.is_inside_tree():
		return
	var centre: Vector2i = window.position + window.size / 2
	window.size = EventSheetPopupUI.fitted_size(window)
	window.position = centre - window.size / 2

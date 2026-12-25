# Godot EventSheets - the list of the Theme Editor: every colour and size of the open theme, in one tree
# of names with a Dark and a Light value, filtered by name.
#
# The tree is generated from the style resources' own exported properties, so a new token appears here
# with no change to this file. A colour is a swatch that opens a colour picker (a click, or Enter on the
# cell); "auto" in the Light column means the theme holds no light colour for it. A right click (or the
# Menu key, or Shift+F10) on a colour says how its two sides are tied. A number and a tick are edited in
# the Dark column. What a row does, its field name and the line it writes are the row's tooltip.
#
# DELIBERATELY NO `class_name`: the window builds it by path when a theme is opened.
@tool
extends RefCounted


const NAME_COLUMN := 0
const DARK_COLUMN := 1
const LIGHT_COLUMN := 2
const MENU_SAME := 1
const MENU_OWN := 2
const MENU_WORK_OUT := 3
## The size of a swatch, before the display scale.
const SWATCH := Vector2i(44, 16)

var filter: LineEdit = null
var tree: Tree = null
var picker: ColorPicker = null
var picker_popup: PopupPanel = null
var menu: PopupMenu = null

var _window: EventSheetThemeEditor = null
## "<block instance id>/<token>" -> TreeItem.
var _items: Dictionary = {}
## Which groups are folded, by title, so a rebuild and a filter leave them as the reader had them.
var _folded: Dictionary = {}
## The cell the colour picker or the menu is open on.
var _at_item: TreeItem = null
var _at_column: int = DARK_COLUMN


func _init(window: EventSheetThemeEditor) -> void:
	_window = window


## The groups of the list: title, what the group holds (its tooltip), the block, whether it starts open.
func _groups() -> Array:
	var style: EventSheetEditorStyle = _window._working_style
	return [
		["Editor", "Editor (hover, selection, lanes)", style, false],
		["Rows", "Sheet & rows (event style)", style.event_style, true],
		["Conditions", "Condition cells", style.condition_style, false],
		["Actions", "Action cells", style.action_style, false],
		["Marks and badges", "Reading marks - chips, badges, guides, stripes", style.reading_style, false],
		["Bars around the sheet", "Bars around the sheet - Object bar, status strip, tab title", style.chrome_style, false],
		["Manual", "Manual pages", style.manual_style, false],
	]


## Adds the filter and the tree to `into`. `beside` stands at the right of the filter.
func build(into: VBoxContainer, beside: Control, host: Window) -> void:
	var top: HBoxContainer = HBoxContainer.new()
	filter = LineEdit.new()
	filter.placeholder_text = EventSheetL10n.translate("Filter Colours and Sizes")
	filter.accessibility_name = filter.placeholder_text
	filter.clear_button_enabled = true
	filter.right_icon = EventSheetEditorIcons.icon("Search")
	filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter.text_changed.connect(func(_text: String) -> void: apply_filter())
	top.add_child(filter)
	top.add_child(beside)
	into.add_child(top)
	tree = EventSheetPopupUI.table(PackedStringArray(["Name", "Dark", "Light"]), 300.0, {DARK_COLUMN: 108.0, LIGHT_COLUMN: 108.0})
	tree.select_mode = Tree.SELECT_SINGLE
	tree.allow_rmb_select = true
	tree.set_column_clip_content(NAME_COLUMN, true)
	for column: int in [DARK_COLUMN, LIGHT_COLUMN]:
		tree.set_column_clip_content(column, true)
	tree.item_edited.connect(func() -> void: write_cell(tree.get_edited()))
	tree.item_activated.connect(_on_item_activated)
	tree.item_mouse_selected.connect(_on_item_clicked)
	tree.button_clicked.connect(func(item: TreeItem, column: int, _id: int, button: int) -> void:
		if button == MOUSE_BUTTON_LEFT:
			open_picker(item, column))
	tree.gui_input.connect(_on_tree_input)
	tree.item_collapsed.connect(func(item: TreeItem) -> void:
		if filter.text.is_empty() and item.has_meta("group"):
			_folded[item.get_meta("group")] = item.collapsed)
	into.add_child(tree)
	picker_popup = PopupPanel.new()
	picker = ColorPicker.new()
	picker.color_changed.connect(pick)
	picker_popup.add_child(picker)
	picker_popup.popup_hide.connect(func() -> void:
		_window._pick_session = 0
		if tree.is_inside_tree():
			tree.grab_focus())
	host.add_child(picker_popup)
	menu = PopupMenu.new()
	menu.id_pressed.connect(choose)
	host.add_child(menu)


## Makes the rows again over the open theme.
func rebuild() -> void:
	_items.clear()
	_at_item = null
	tree.clear()
	var root: TreeItem = tree.create_item()
	for group: Array in _groups():
		var block: Resource = group[2]
		var tokens: Array[Dictionary] = EventSheetThemeEditor.editable_tokens(block)
		if tokens.is_empty():
			continue
		var head: TreeItem = tree.create_item(root)
		head.set_text(NAME_COLUMN, EventSheetL10n.translate(group[0]))
		head.set_tooltip_text(NAME_COLUMN, EventSheetL10n.translate(group[1]))
		var bold: Font = EventSheetPopupUI.editor_font("bold")
		if bold != null:
			head.set_custom_font(NAME_COLUMN, bold)
		head.set_meta("group", group[0])
		head.collapsed = bool(_folded.get(group[0], not bool(group[3])))
		for column: int in [DARK_COLUMN, LIGHT_COLUMN]:
			head.set_selectable(column, false)
		for token: Dictionary in tokens:
			_add_row(head, block, token)
	refresh()
	apply_filter()


func _add_row(head: TreeItem, block: Resource, token: Dictionary) -> void:
	var token_name: String = str(token["name"])
	var item: TreeItem = tree.create_item(head)
	item.set_text(NAME_COLUMN, EventSheetThemeEditor.token_label(token_name))
	item.set_meta("block", block)
	item.set_meta("token", token_name)
	item.set_meta("type", int(token["type"]))
	_items[_key(block, token_name)] = item
	match int(token["type"]):
		TYPE_BOOL:
			item.set_cell_mode(DARK_COLUMN, TreeItem.CELL_MODE_CHECK)
			item.set_editable(DARK_COLUMN, true)
		TYPE_INT, TYPE_FLOAT:
			var bounds: Dictionary = EventSheetThemeEditor.spin_range(token)
			item.set_cell_mode(DARK_COLUMN, TreeItem.CELL_MODE_RANGE)
			item.set_range_config(DARK_COLUMN, float(bounds["min"]), float(bounds["max"]), float(bounds["step"]))
			item.set_editable(DARK_COLUMN, true)
	item.set_selectable(LIGHT_COLUMN, has_light(item))


static func _key(block: Resource, token_name: String) -> String:
	return "%d/%s" % [block.get_instance_id(), token_name]


func item_of(block: Resource, token_name: String) -> TreeItem:
	return _items.get(_key(block, token_name))


## Whether a row has a light side: a colour of a block that holds light colours.
func has_light(item: TreeItem) -> bool:
	return int(item.get_meta("type")) == TYPE_COLOR and _window._light_side.supports(item.get_meta("block"))


## Brings every value, warning and tooltip in line with the theme.
func refresh() -> void:
	for item: TreeItem in _items.values():
		_show(item)


func _show(item: TreeItem) -> void:
	var block: Resource = item.get_meta("block")
	var token_name: String = str(item.get_meta("token"))
	var value: Variant = block.get(token_name)
	var help: String = help_text(block, token_name)
	item.set_tooltip_text(NAME_COLUMN, help)
	for column: int in [DARK_COLUMN, LIGHT_COLUMN]:
		for index: int in range(item.get_button_count(column) - 1, -1, -1):
			item.erase_button(column, index)
		item.set_tooltip_text(column, help)
		item.set_description(column, "%s, %s" % [item.get_text(NAME_COLUMN),
			EventSheetL10n.translate("Dark" if column == DARK_COLUMN else "Light")])
	match int(item.get_meta("type")):
		TYPE_BOOL:
			item.set_checked(DARK_COLUMN, bool(value))
		TYPE_INT, TYPE_FLOAT:
			item.set_range(DARK_COLUMN, float(value))
			# The cell rounds to its step, so what it holds may not be the theme's own number.
			item.set_meta("shown", item.get_range(DARK_COLUMN))
		TYPE_COLOR:
			item.set_icon(DARK_COLUMN, swatch(value))
			if not has_light(item):
				return
			var light: RefCounted = _window._light_side
			var side: Dictionary = light.light_side(block, token_name)
			if bool(side["own"]):
				item.set_icon(LIGHT_COLUMN, swatch(side["value"]))
				item.set_text(LIGHT_COLUMN, "")
			else:
				item.set_icon(LIGHT_COLUMN, null)
				item.set_text(LIGHT_COLUMN, EventSheetL10n.translate("auto"))
				item.set_custom_color(LIGHT_COLUMN, EventSheetPopupUI.muted_text_color())
				item.set_tooltip_text(LIGHT_COLUMN, EventSheetL10n.translate("Same as Dark" if bool(side["linked"]) \
					else "Worked Out From the Editor") + "\n\n" + help)
			for column: int in [DARK_COLUMN, LIGHT_COLUMN]:
				var weak: Dictionary = light.finding(block, token_name, column == LIGHT_COLUMN)
				if weak.is_empty():
					continue
				var sentence: String = light.sentence_of(weak)
				item.add_button(column, warning_icon(), 0, false, sentence)
				item.set_button_description(column, 0, sentence)
				item.set_tooltip_text(column, sentence)


## What a row says on hover: the field and what it does, the line or lines it writes into the file, and
## how it reads where it is words on a ground.
func help_text(block: Resource, token_name: String) -> String:
	var said: String = EventSheetPopupUI.wrapped_tooltip("%s: %s" % [token_name, EventSheetThemeEditor.fit_section_word(
		EventSheetL10n.translate(EventSheetThemeEditor._token_description(token_name)))])
	said += "\n\n" + EventSheetThemeEditor.file_line(block, token_name)
	if _window._light_side.supports(block) and typeof(block.get(token_name)) == TYPE_COLOR:
		said += "\n" + _window._light_side.light_file_line(block, token_name)
		var contrast: String = _window._light_side.contrast_sentence(block, token_name)
		if not contrast.is_empty():
			said += "\n\n" + EventSheetPopupUI.wrapped_tooltip(contrast)
	return said


## A colour as a small block with a hairline round it, so a dark one still shows on a dark panel. A see-through
## colour is drawn over a checker.
static func swatch(colour: Color) -> Texture2D:
	var size: Vector2i = Vector2i(EventSheetPalette.scaled(SWATCH.x), EventSheetPalette.scaled(SWATCH.y))
	var image: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var edge: Color = EventSheetPopupUI.muted_text_color()
	edge.a = 1.0
	image.fill(edge)
	var square: int = maxi(size.y / 2, 1)
	for x: int in range(1, size.x - 1):
		for y: int in range(1, size.y - 1):
			var ground: Color = Color(0.6, 0.6, 0.6) if (x / square + y / square) % 2 == 0 else Color(0.4, 0.4, 0.4)
			image.set_pixel(x, y, ground.blend(colour))
	return ImageTexture.create_from_image(image)


## Godot's own warning icon; a plain amber block where there is no editor to ask.
static func warning_icon() -> Texture2D:
	var icon: Texture2D = EventSheetEditorIcons.icon("NodeWarning")
	if icon != null:
		return icon
	var image: Image = Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
	image.fill(EventSheetPopupUI.tone_color(EventSheetPopupUI.TONE_WARNING))
	return ImageTexture.create_from_image(image)


## Hides the rows whose name (the shown one, or the field's) does not hold what is typed, and opens the
## groups that have a match.
func apply_filter() -> void:
	var wanted: String = filter.text.strip_edges().to_lower()
	for head: TreeItem in tree.get_root().get_children():
		var any: bool = false
		for item: TreeItem in head.get_children():
			item.visible = wanted.is_empty() or item.get_text(NAME_COLUMN).to_lower().contains(wanted) \
				or str(item.get_meta("token")).contains(wanted.replace(" ", "_"))
			any = any or item.visible
		head.visible = any
		var group: String = str(head.get_meta("group"))
		head.collapsed = false if not wanted.is_empty() else bool(_folded.get(group, group != "Rows"))


## Writes what an edited number or tick now holds into the theme.
func write_cell(item: TreeItem) -> void:
	if item == null or not item.has_meta("token"):
		return
	var block: Resource = item.get_meta("block")
	var token_name: String = str(item.get_meta("token"))
	# A number that was opened and left as it was is not an edit: the theme keeps its unrounded value.
	if item.has_meta("shown") and absf(item.get_range(DARK_COLUMN) - float(item.get_meta("shown"))) \
			< float(item.get_range_config(DARK_COLUMN)["step"]) * 0.5:
		return
	match int(item.get_meta("type")):
		TYPE_BOOL:
			_window._on_token_edited(block, token_name, item.is_checked(DARK_COLUMN))
		TYPE_FLOAT:
			_window._on_token_edited(block, token_name, item.get_range(DARK_COLUMN))
		TYPE_INT:
			_window._on_token_edited(block, token_name, int(item.get_range(DARK_COLUMN)))


## Folds or unfolds `item` when it is the head of a group, and says whether it was.
func _fold(item: TreeItem) -> bool:
	if item == null or not item.has_meta("group"):
		return false
	item.collapsed = not item.collapsed
	return true


func _on_item_activated() -> void:
	var item: TreeItem = tree.get_selected()
	if _fold(item):
		return
	if item == null or not item.has_meta("token"):
		return
	var column: int = maxi(tree.get_selected_column(), DARK_COLUMN)
	if int(item.get_meta("type")) == TYPE_COLOR:
		open_picker(item, column)
	elif column == DARK_COLUMN and tree.is_inside_tree():
		# A number opens for typing and a tick flips, from the keyboard as from the mouse.
		tree.edit_selected(true)


func _on_item_clicked(_at: Vector2, button: int) -> void:
	var item: TreeItem = tree.get_selected()
	var column: int = tree.get_selected_column()
	if item == null or column == NAME_COLUMN:
		return
	if button == MOUSE_BUTTON_LEFT:
		open_picker(item, column)
	elif button == MOUSE_BUTTON_RIGHT:
		open_menu(item, column)


func _on_tree_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_select") and _fold(tree.get_selected()):
		tree.accept_event()
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode != KEY_MENU and not (key.keycode == KEY_F10 and key.shift_pressed):
		return
	var item: TreeItem = tree.get_selected()
	if item != null:
		open_menu(item, maxi(tree.get_selected_column(), DARK_COLUMN))
		tree.accept_event()


## Where a popup for a cell opens, on the screen.
func _cell_position(item: TreeItem, column: int) -> Vector2i:
	var area: Rect2 = tree.get_item_area_rect(item, column)
	return Vector2i(tree.get_screen_position() + Vector2(area.position.x, area.end.y))


## Opens the colour picker on a colour cell. Every colour picked while it stays open is one undo step.
func open_picker(item: TreeItem, column: int) -> void:
	if not item.has_meta("token") or int(item.get_meta("type")) != TYPE_COLOR or (column == LIGHT_COLUMN and not has_light(item)):
		return
	_at_item = item
	_at_column = column
	var block: Resource = item.get_meta("block")
	var token_name: String = str(item.get_meta("token"))
	_window._pick_session = 0
	picker.color = block.get(token_name) if column == DARK_COLUMN else _window._light_side.light_side(block, token_name)["value"]
	_window._pick_sessions += 1
	_window._pick_session = _window._pick_sessions
	if tree.is_inside_tree():
		EventSheetWindowPlacement.popup_at(picker_popup, _cell_position(item, column))


## A colour picked for the cell the picker is open on.
func pick(colour: Color) -> void:
	if _at_item == null:
		return
	var block: Resource = _at_item.get_meta("block")
	var token_name: String = str(_at_item.get_meta("token"))
	if _at_column == LIGHT_COLUMN:
		_window._light_side.edit_light(block, token_name, colour)
	else:
		_window._on_token_edited(block, token_name, colour)


## The three ways a colour's two sides are tied, for the cell under the pointer.
func open_menu(item: TreeItem, column: int) -> void:
	if not item.has_meta("token") or not has_light(item):
		return
	_at_item = item
	_at_column = column
	var side: Dictionary = _window._light_side.light_side(item.get_meta("block"), str(item.get_meta("token")))
	menu.clear()
	menu.add_item(EventSheetL10n.translate("Same in Both"), MENU_SAME)
	menu.add_item(EventSheetL10n.translate("Give Light Its Own"), MENU_OWN)
	menu.add_item(EventSheetL10n.translate("Work It Out From the Editor"), MENU_WORK_OUT)
	menu.set_item_disabled(0, bool(side["linked"]))
	menu.set_item_disabled(1, bool(side["own"]))
	menu.set_item_disabled(2, not bool(side["own"]))
	menu.reset_size()
	if tree.is_inside_tree():
		EventSheetWindowPlacement.popup_at(menu, _cell_position(item, column))


func choose(id: int) -> void:
	if _at_item == null:
		return
	var block: Resource = _at_item.get_meta("block")
	var token_name: String = str(_at_item.get_meta("token"))
	match id:
		MENU_SAME:
			_window._light_side.same_in_both(block, token_name)
		MENU_OWN:
			_window._light_side.give_light_its_own(block, token_name)
		MENU_WORK_OUT:
			_window._light_side.work_out(block, token_name)

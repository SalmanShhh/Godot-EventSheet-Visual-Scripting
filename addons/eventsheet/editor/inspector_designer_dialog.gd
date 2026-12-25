# Godot EventSheets - the Inspector Designer: every exported variable of the sheet as a tree, and the
# picked field's preview, six kinds of choice and code beside it (inspector_shape_panel.gd, loaded by
# path with the Designer itself).
#
# The window itself only READS; every edit routes back through the dock (the edit button opens the
# same Variable dialog, the move buttons reorder through the undo funnel, a choice is handed to the
# shape handler as (name, kind, option, answers) - one undo step), and the dock calls refresh()
# afterwards, so the Designer can never mutate a sheet behind the funnel's back. Without wired
# handlers (tests, render harnesses) it stays a pure view.
@tool
class_name EventSheetInspectorDesignerDialog
extends AcceptDialog

const SHAPE_PANEL_PATH := "res://addons/eventsheet/editor/inspector_shape_panel.gd"
const NativeVariableMarks := preload("res://addons/eventsheet/editor/interaction/native_variable_marks.gd")
const SHAPE_PATH := "res://addons/eventsheet/editor/inspector_shape.gd"
const PLAIN_PATH := "res://addons/eventsheet/editor/plain_form.gd"

var _tree: Tree = null
var _filter: LineEdit = null
var _edit_button: Button = null
var _up_button: Button = null
var _down_button: Button = null
var _tab_bar: TabBar = null
var _empty_note: Label = null
var _groups_option: OptionButton = null
# Editing seams, wired by the dock: edit routes the entry to the shared Variable dialog, move up puts
# a tree variable above the exported one before it (move_up_among_exported), and live_sheet re-fetches
# the CURRENT sheet on refresh (the funnel replaces resources - a cached sheet reference goes stale).
var _edit_handler: Callable = Callable()
var _move_up_handler: Callable = Callable()
var _live_sheet: Callable = Callable()
var _shape_handler: Callable = Callable()
# The picked field, kept by name across refreshes (the funnel replaces the resources), and the kind
# of choice a door asked for.
var _picked: String = ""
var _picked_category: String = ""
var _entries: Array[Dictionary] = []
var _sheet: EventSheetResource = null
var _shape_panel: VBoxContainer = null
# Groups shown as tabs: the group whose tab is open.
var _open_group: String = ""
# Every field the tree lists (before the filter), and each listed field's tree item, by name.
var _listed: PackedStringArray = PackedStringArray()
var _items: Dictionary = {}
var _filling: bool = false


## Wires the editing seams (dock-side); called once right after construction.
func wire_editing(edit_handler: Callable, move_up_handler: Callable, live_sheet: Callable) -> void:
	_edit_handler = edit_handler
	_move_up_handler = move_up_handler
	_live_sheet = live_sheet


## The window at the height of what it shows now, all of it on screen.
func _refit() -> void:
	load(PLAIN_PATH).refit(self)
	if visible and is_inside_tree():
		EventSheetWindowPlacement.keep_on_screen(self)


## Wires the shaping seam (dock-side): `handler` is called with (var_name, category, option_id,
## answers) for every choice the "Shape this field" panel makes.
func wire_shaping(handler: Callable) -> void:
	_shape_handler = handler


## Rebuilds from the LIVE sheet - the dock calls this after a Designer-initiated edit lands.
func refresh() -> void:
	if _live_sheet.is_valid():
		rebuild_for_sheet(_live_sheet.call())
		# A choice with many details makes the window taller; the next one may need less again.
		_refit.call_deferred()


func _init() -> void:
	title = EventSheetL10n.translate("Inspector Designer")
	ok_button_text = EventSheetL10n.translate("Close")
	min_size = Vector2i(int(EventSheetPalette.scaled_f(892.0)), 0)
	var split: HBoxContainer = HBoxContainer.new()
	split.add_theme_constant_override("separation", int(EventSheetPalette.scaled_f(16.0)))
	add_child(split)
	var left: VBoxContainer = VBoxContainer.new()
	left.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(330.0), EventSheetPalette.scaled_f(470.0))
	split.add_child(left)
	var bar: HBoxContainer = HBoxContainer.new()
	left.add_child(bar)
	_filter = LineEdit.new()
	_filter.placeholder_text = EventSheetL10n.translate("Filter Fields")
	_filter.accessibility_name = _filter.placeholder_text
	_filter.clear_button_enabled = true
	_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter.text_changed.connect(func(_typed: String) -> void: _fill_tree())
	bar.add_child(_filter)
	_edit_button = _icon_button(bar, "Edit")
	_edit_button.pressed.connect(_edit_picked)
	_up_button = _icon_button(bar, "MoveUp")
	# Deferred: the move redraws the tree and these buttons' states from inside their own press.
	_up_button.pressed.connect(move_picked.bind(-1), CONNECT_DEFERRED)
	_down_button = _icon_button(bar, "MoveDown")
	_down_button.pressed.connect(move_picked.bind(1), CONNECT_DEFERRED)
	_tab_bar = TabBar.new()
	_tab_bar.clip_tabs = true
	_tab_bar.visible = false
	_tab_bar.tab_changed.connect(_on_tab_changed)
	left.add_child(_tab_bar)
	_tree = Tree.new()
	_tree.columns = 2
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_ROW
	_tree.set_column_expand(1, false)
	_tree.set_column_custom_minimum_width(1, int(EventSheetPalette.scaled_f(100.0)))
	_tree.set_column_clip_content(0, true)
	_tree.set_column_clip_content(1, true)
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.accessibility_name = title
	_tree.item_selected.connect(_on_tree_selected)
	_tree.item_activated.connect(_edit_picked)
	left.add_child(_tree)
	_empty_note = EventSheetPopupUI.hint_label(EventSheetL10n.translate("No Inspector-visible variables yet - tick \"Editable in the Inspector\" on a variable and it appears here."), EventSheetPalette.scaled_f(320.0))
	_empty_note.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_empty_note)
	left.add_child(_build_groups_row())
	_shape_panel = load(SHAPE_PANEL_PATH).new()
	_shape_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shape_panel.custom_minimum_size.x = EventSheetPalette.scaled_f(530.0)
	_shape_panel.visible = false
	_shape_panel.chose.connect(_on_shape_chosen)
	split.add_child(_shape_panel)


func _ready() -> void:
	for pair: Array in [[_edit_button, "Edit"], [_up_button, "MoveUp"], [_down_button, "MoveDown"]]:
		(pair[0] as Button).icon = _icon(str(pair[1]))
	_filter.right_icon = _icon("Search")


func _icon_button(into: Container, icon_name: String) -> Button:
	var button: Button = Button.new()
	button.flat = true
	button.icon = _icon(icon_name)
	into.add_child(button)
	return button


static func _icon(icon_name: String, fallback: String = "") -> Texture2D:
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if theme == null:
		return null
	if theme.has_icon(icon_name, "EditorIcons"):
		return theme.get_icon(icon_name, "EditorIcons")
	return theme.get_icon(fallback, "EditorIcons") if not fallback.is_empty() else null


## Every Inspector-visible variable of the sheet, in Inspector order: sheet-level (dict) variables
## first, in the order the compiler emits them, then tree variables in sheet order. The order comes
## from the compiler itself rather than being re-derived here - a preview that lists the properties
## in an order Godot will not show them in answers the wrong question. Each entry carries the SAME
## keys the preview card reads. Static + UI-free so the suite pins the collection without popping a
## dialog.
static func collect_entries(sheet: EventSheetResource) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if sheet == null:
		return entries
	for var_name: Variant in EventSheetCompiler.variable_emit_order(sheet.variables):
		var descriptor: Variant = sheet.variables.get(var_name)
		if not (descriptor is Dictionary) or not bool((descriptor as Dictionary).get("exported", true)):
			continue
		var descriptor_dict: Dictionary = descriptor as Dictionary
		var attributes: Dictionary = (descriptor_dict.get("attributes") as Dictionary).duplicate(true) if descriptor_dict.get("attributes") is Dictionary else {}
		var combo_options: Array = descriptor_dict.get("options") if descriptor_dict.get("options") is Array else []
		if not combo_options.is_empty():
			attributes["options"] = combo_options
		entries.append({
			"name": str(var_name),
			"scope": "global",
			"type_name": str(descriptor_dict.get("type", "Variant")),
			"default_text": EventSheetVariableOwners.default_text(descriptor_dict.get("default")),
			"attributes": attributes,
			"constant": false,
			"code": EventSheetCodeEcho.line_for_descriptor(str(var_name), descriptor_dict)
		})
	for entry: Variant in sheet.events:
		if entry is LocalVariable and (entry as LocalVariable).exported:
			var tree_var: LocalVariable = entry as LocalVariable
			entries.append({
				"name": tree_var.name,
				"scope": "tree",
				# `var coyote_time := 0.1` is a float to Godot, so it is a float here: the type the value
				# gives away, the same word the variable's own row prints, never "Variant".
				"type_name": NativeVariableMarks.gdscript_type_word(tree_var.type_name,
					tree_var.default_value, true) if tree_var.inferred_type else tree_var.type_name,
				"default_text": EventSheetVariableOwners.default_text(tree_var.default_value),
				"attributes": _with_options((tree_var.attributes as Dictionary).duplicate(true) if tree_var.attributes is Dictionary else {}, tree_var.options),
				"constant": tree_var.is_constant,
				"code": EventSheetCodeEcho.line_for(tree_var)
			})
	return entries


## A String dropdown's choices ride the entry's attributes under "options", as a sheet variable's do.
static func _with_options(attributes: Dictionary, options: PackedStringArray) -> Dictionary:
	if not options.is_empty():
		attributes["options"] = Array(options)
	return attributes


## Rebuilds from `sheet` (popup-free so tests can count rows).
func rebuild_for_sheet(sheet: EventSheetResource) -> void:
	_sheet = sheet
	_entries = collect_entries(sheet)
	_follow_group_style()
	_empty_note.visible = _entries.is_empty()
	_tree.visible = not _entries.is_empty()
	var names: Array = _entries.map(func(entry: Dictionary) -> String: return str(entry.get("name")))
	if not names.has(_picked):
		_picked = str(names[0]) if not names.is_empty() else ""
	_follow_tabs()
	_fill_tree()
	if _entries.is_empty():
		_shape_panel.visible = false
		_follow_buttons()
		return
	pick_field(_picked, _picked_category)


## The fields' groups, by field name: a group runs from the field that opens it to the next one that
## does, as Godot reads @export_group. Fields before the first group are in none ("").
static func groups_of(entries: Array[Dictionary]) -> Dictionary:
	var groups: Dictionary = {}
	var current: String = ""
	for entry: Dictionary in entries:
		var named: String = str((entry.get("attributes") as Dictionary).get("group", "")).strip_edges()
		if not named.is_empty():
			current = named
		groups[str(entry.get("name"))] = current
	return groups


## Each field's attributes as the Inspector will SHOW them, by field name: a group runs from the field
## that opens it to the next one that does, and a subgroup to the next subgroup or group, so the fields
## after the one carrying `@export_group("Feel")` are under Feel too, as Godot draws them. A field that
## only continues a group is marked `group_continues`, so its card indents under the heading and says
## which group it is in without drawing the heading a second time. Copies: the entries' own
## attributes are what the file says, and a field is never written as if it had its own annotation.
static func attributes_as_shown(entries: Array[Dictionary]) -> Dictionary:
	var shown: Dictionary = {}
	var group: String = ""
	var subgroup: String = ""
	for entry: Dictionary in entries:
		var attributes: Dictionary = (entry.get("attributes") as Dictionary).duplicate(true) \
			if entry.get("attributes") is Dictionary else {}
		var own_group: String = str(attributes.get("group", "")).strip_edges()
		var own_subgroup: String = str(attributes.get("subgroup", "")).strip_edges()
		if not own_group.is_empty():
			group = own_group
			subgroup = ""
		if not own_subgroup.is_empty():
			subgroup = own_subgroup
		if own_group.is_empty() and not group.is_empty():
			attributes["group"] = group
			attributes["group_continues"] = true
		if own_subgroup.is_empty() and not subgroup.is_empty():
			attributes["subgroup"] = subgroup
			attributes["subgroup_continues"] = true
		shown[str(entry.get("name"))] = attributes
	return shown


## Groups shown as tabs: a tab per group above the tree, and only the open group's fields in it - the
## Inspector as Godot will draw it. The open tab follows the picked field. Fields in no group stay.
func _follow_tabs() -> void:
	var titles: PackedStringArray = PackedStringArray()
	var groups: Dictionary = groups_of(_entries)
	if _sheet != null and load(SHAPE_PATH).group_style(_sheet) == "tabs":
		for named: Variant in groups.values():
			if not str(named).is_empty() and not titles.has(str(named)):
				titles.append(str(named))
	_tab_bar.visible = not titles.is_empty()
	if titles.is_empty():
		_tab_bar.clear_tabs()
		return
	if not str(groups.get(_picked, "")).is_empty():
		_open_group = str(groups[_picked])
	if not titles.has(_open_group):
		_open_group = titles[0]
	_filling = true
	_tab_bar.clear_tabs()
	for tab: String in titles:
		_tab_bar.add_tab(tab)
	_tab_bar.current_tab = titles.find(_open_group)
	_filling = false


func _on_tab_changed(index: int) -> void:
	if _filling or index < 0:
		return
	_open_group = _tab_bar.get_tab_title(index)
	var groups: Dictionary = groups_of(_entries)
	for field: Variant in groups:
		if str(groups[field]) == _open_group:
			_picked = str(field)
			break
	# Deferred: opening a tab redraws this very bar.
	refresh.call_deferred()


## The tree: the fields under their groups, those in no group first, each with its type beside it.
## What the script lets a designer drag in the viewport is a group of its own, when there is any.
func _fill_tree() -> void:
	_filling = true
	_tree.clear()
	_items = {}
	_listed = PackedStringArray()
	var root: TreeItem = _tree.create_item()
	var groups: Dictionary = groups_of(_entries)
	var shown: Dictionary = attributes_as_shown(_entries)
	var heads: Dictionary = {}
	var wanted: String = _filter.text.strip_edges()
	for entry: Dictionary in _entries:
		var field: String = str(entry.get("name"))
		var group: String = str(groups.get(field, ""))
		if _tab_bar.visible and not group.is_empty() and group != _open_group:
			continue
		_listed.append(field)
		if not wanted.is_empty() and not field.containsn(wanted) and not group.containsn(wanted):
			continue
		var parent: TreeItem = root
		if not group.is_empty():
			if not heads.has(group):
				heads[group] = _head(root, group)
			parent = heads[group]
		var item: TreeItem = _tree.create_item(parent)
		var type_name: String = str(entry.get("type_name"))
		item.set_text(0, field)
		item.set_auto_translate_mode(0, Node.AUTO_TRANSLATE_MODE_DISABLED)
		item.set_icon(0, _icon(type_name, "Object"))
		item.set_text(1, type_name)
		item.set_auto_translate_mode(1, Node.AUTO_TRANSLATE_MODE_DISABLED)
		item.set_custom_color(1, EventSheetPopupUI.muted_text_color())
		item.set_metadata(0, field)
		var why: String = start_reason(entry, _entries)
		if not why.is_empty():
			item.set_custom_color(0, EventSheetPopupUI.muted_text_color())
			item.set_icon_modulate(0, Color(1.0, 1.0, 1.0, 0.5))
		var said: PackedStringArray = PackedStringArray()
		for sentence: String in [why, str((entry.get("attributes") as Dictionary).get("tooltip", "")),
				EventSheetInspectorPreviewCard.describe(type_name, shown.get(field, {}), true, bool(entry.get("constant", false)))]:
			if not sentence.strip_edges().is_empty():
				said.append(sentence.strip_edges())
		var tip: String = EventSheetPopupUI.wrapped_tooltip("\n".join(said))
		item.set_tooltip_text(0, tip)
		item.set_tooltip_text(1, tip)
		_items[field] = item
	var chips: PackedStringArray = declared_handle_chips(_sheet)
	if not chips.is_empty():
		var head: TreeItem = _head(root, EventSheetL10n.translate("Dragged in the viewport"))
		for chip: String in chips:
			var item: TreeItem = _tree.create_item(head)
			item.set_text(0, chip)
			item.set_auto_translate_mode(0, Node.AUTO_TRANSLATE_MODE_DISABLED)
			item.set_tooltip_text(0, chip)
			item.set_selectable(0, false)
			item.set_selectable(1, false)
	if _items.has(_picked):
		(_items[_picked] as TreeItem).select(0)
	_filling = false


func _head(root: TreeItem, text: String) -> TreeItem:
	var head: TreeItem = _tree.create_item(root)
	head.set_text(0, text)
	head.set_auto_translate_mode(0, Node.AUTO_TRANSLATE_MODE_DISABLED)
	head.set_selectable(0, false)
	head.set_selectable(1, false)
	head.set_expand_right(0, true)
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if theme != null and theme.has_font("bold", "EditorFonts"):
		head.set_custom_font(0, theme.get_font("bold", "EditorFonts"))
	return head


func _on_tree_selected() -> void:
	var item: TreeItem = _tree.get_selected()
	if not _filling and item != null and item.get_metadata(0) != null:
		pick_field(str(item.get_metadata(0)))


## The fields the tree lists now (before the filter), in order - test seam.
func shown_fields() -> PackedStringArray:
	return _listed


## The group tabs' titles and the open one, or [] when groups show as sections - test seam.
func group_tabs() -> Array:
	if not _tab_bar.visible:
		return []
	var titles: Array = []
	for index: int in range(_tab_bar.tab_count):
		titles.append(_tab_bar.get_tab_title(index))
	return [titles, _tab_bar.get_tab_title(_tab_bar.current_tab)]


## The field tree - test seam.
func field_tree() -> Tree:
	return _tree


## The edit, move up and move down buttons - test seam.
func field_buttons() -> Array[Button]:
	return [_edit_button, _up_button, _down_button]


## The viewport handles this sheet's own script declares, as chips. They come from the FILE rather
## than from the rows: a `# @inspector_handle` line is a plain comment a pack author writes, it emits
## nothing and it belongs to no single variable, so there is no row to read it off. A sheet that is
## not backed by a .gd, or one whose script declares none, answers with nothing. Static + UI-free so
## the suite pins the reading.
static func declared_handle_chips(sheet: EventSheetResource) -> PackedStringArray:
	if sheet == null or sheet.external_source_path.is_empty():
		return PackedStringArray()
	if not FileAccess.file_exists(sheet.external_source_path):
		return PackedStringArray()
	var decor: Dictionary = EventSheetInspectorObjectDecor.parse(FileAccess.get_file_as_string(sheet.external_source_path))
	return EventSheetInspectorObjectDecor.chips(decor.get("handles", []))


## The chips row: what a designer will be able to drag in the viewport, read before opening a scene.
func _build_handle_chips(chips: PackedStringArray) -> Control:
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	var lead: Label = Label.new()
	lead.text = EventSheetL10n.translate("Dragged in the viewport:")
	lead.add_theme_font_size_override("font_size", EventSheetPalette.scaled(11))
	lead.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
	row.add_child(lead)
	for chip: String in chips:
		var label: Label = Label.new()
		label.text = chip
		label.add_theme_font_size_override("font_size", EventSheetPalette.scaled(11))
		label.add_theme_color_override("font_color", EventSheetPopupUI.text_color())
		row.add_child(label)
	return row


## Moves the exported sheet variable `var_name` up past the exported one above it - the next one up
## in the Inspector - by taking it out and putting it back right before that one, so every variable
## the Inspector does not show keeps its place. False when it is already first (or not found).
static func move_up_among_exported(events: Array, var_name: String) -> bool:
	var previous_index: int = -1
	for index: int in range(events.size()):
		var entry: Variant = events[index]
		if not (entry is LocalVariable) or not (entry as LocalVariable).exported:
			continue
		if (entry as LocalVariable).name == var_name:
			if previous_index < 0:
				return false
			events.remove_at(index)
			events.insert(previous_index, entry)
			return true
		previous_index = index
	return false


## Opens on `sheet`, with `field` picked and the keyboard on the kind of choice `category` when they
## are named (the sheet's help strip and the Inspector's doors open it so).
func open_for_sheet(sheet: EventSheetResource, field: String = "", category: String = "") -> void:
	if not field.is_empty():
		_picked = field
	_picked_category = category
	_filter.text = ""
	rebuild_for_sheet(sheet)
	if is_inside_tree():
		EventSheetPopupUI.popup_fitted(self)
		if not category.is_empty():
			_shape_panel.focus_category()


## Picks a field: its row is selected and the panel shows it.
func pick_field(var_name: String, category: String = "") -> void:
	var entry: Dictionary = _entry(var_name)
	if entry.is_empty():
		return
	_picked = var_name
	if not category.is_empty():
		_picked_category = category
	if _items.has(var_name) and _tree.get_selected() != _items[var_name]:
		_filling = true
		(_items[var_name] as TreeItem).select(0)
		_filling = false
	_shape_panel.visible = true
	_shape_panel.show_field(_sheet, entry, _entries, _picked_category)
	_picked_category = ""
	_follow_buttons()


func _entry(var_name: String) -> Dictionary:
	for candidate: Dictionary in _entries:
		if str(candidate.get("name")) == var_name:
			return candidate
	return {}


## The sheet variable before or after `var_name` among the ones that can move, "" when there is none.
func _neighbour(var_name: String, step: int) -> String:
	var tree_names: PackedStringArray = PackedStringArray()
	for entry: Dictionary in _entries:
		if str(entry.get("scope", "")) == "tree":
			tree_names.append(str(entry.get("name")))
	var at: int = tree_names.find(var_name)
	return tree_names[at + step] if at >= 0 and at + step >= 0 and at + step < tree_names.size() else ""


## Edit opens the picked field; move up and down reorder the sheet variables, which are the only ones
## whose order can change. Down is the next field moved up, so both write the same lines.
func _follow_buttons() -> void:
	var entry: Dictionary = _entry(_picked)
	var wired: bool = _edit_handler.is_valid()
	_edit_button.visible = wired
	_edit_button.disabled = entry.is_empty()
	_edit_button.tooltip_text = EventSheetL10n.translate("Edit %s in the Variable dialog") % _picked
	var fixed: bool = str(entry.get("scope", "")) == "global"
	for pair: Array in [[_up_button, -1, EventSheetL10n.translate("Move this variable up in the Inspector (one undo step)")],
			[_down_button, 1, EventSheetL10n.translate("Move this variable down in the Inspector (one undo step)")]]:
		var button: Button = pair[0]
		button.visible = _move_up_handler.is_valid()
		button.disabled = _neighbour(_picked, int(pair[1])).is_empty()
		button.tooltip_text = EventSheetL10n.translate("Sheet variables keep the file's order") if fixed else str(pair[2])
	for button: Button in field_buttons():
		button.accessibility_name = button.tooltip_text


func _edit_picked() -> void:
	var entry: Dictionary = _entry(_picked)
	if _edit_handler.is_valid() and not entry.is_empty():
		_edit_handler.call(entry.duplicate(true))


## Moves the picked field one place up (-1) or down (1), as one undo step.
func move_picked(step: int) -> void:
	var neighbour: String = _neighbour(_picked, step)
	if neighbour.is_empty() or not _move_up_handler.is_valid():
		return
	_move_up_handler.call(_picked if step < 0 else neighbour)
	refresh()


## The field picked now - test seam.
func picked_field() -> String:
	return _picked


## The "Shape this field" panel - test seam.
func shape_panel() -> VBoxContainer:
	return _shape_panel


## The "Groups show as" dropdown - test seam.
func groups_dropdown() -> OptionButton:
	return _groups_option


func _on_shape_chosen(var_name: String, category: String, option_id: String, answers: Dictionary) -> void:
	if _shape_handler.is_valid():
		_shape_handler.call(var_name, category, option_id, answers)
	refresh()


## "Show groups as": Sections or Tabs, each described; a way not built yet is greyed with the reason.
func _build_groups_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	var lead: Label = Label.new()
	lead.text = EventSheetL10n.translate("Show groups as:")
	row.add_child(lead)
	_groups_option = load(PLAIN_PATH).dropdown()
	_groups_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_groups_option.accessibility_name = lead.text
	for style: Dictionary in load(SHAPE_PATH).group_styles():
		var reason: String = str(style.get("reason", ""))
		_groups_option.add_item(str(style.get("label")))
		var index: int = _groups_option.item_count - 1
		_groups_option.set_item_metadata(index, str(style.get("id")))
		_groups_option.get_popup().set_item_tooltip(index, EventSheetPopupUI.wrapped_tooltip(
			str(style.get("tip")) if reason.is_empty() else "%s\n%s" % [style.get("tip"), reason]))
		_groups_option.set_item_disabled(index, not reason.is_empty())
	_groups_option.item_selected.connect(func(index: int) -> void:
		var style_id: String = str(_groups_option.get_item_metadata(index))
		if _shape_handler.is_valid() and style_id != load(SHAPE_PATH).group_style(_sheet):
			_shape_handler.call("", "groups", style_id, {})
		refresh())
	row.add_child(_groups_option)
	return row


func _follow_group_style() -> void:
	var style_id: String = load(SHAPE_PATH).group_style(_sheet) if _sheet != null else "sections"
	for index: int in range(_groups_option.item_count):
		if str(_groups_option.get_item_metadata(index)) == style_id:
			_groups_option.select(index)
			_groups_option.tooltip_text = _groups_option.get_popup().get_item_tooltip(index)


## Why a field a Show when ties to a tick box that starts off is hidden or read-only then, or "".
static func start_reason(entry: Dictionary, entries: Array[Dictionary]) -> String:
	var attributes: Dictionary = entry.get("attributes", {})
	var hides: String = str(attributes.get("show_if", "")).strip_edges()
	var locks: String = str(attributes.get("lock_unless", "")).strip_edges()
	var switch: String = hides if not hides.is_empty() else locks
	if switch.is_empty():
		return ""
	for other: Dictionary in entries:
		if str(other.get("name")) == switch and str(other.get("default_text")) == "false":
			return EventSheetL10n.translate("Hidden while %s is off.") % switch if not hides.is_empty() \
				else EventSheetL10n.translate("Read-only while %s is off.") % switch
	return ""


## The number of exported variables listed - test seam.
func row_count() -> int:
	return _entries.size()

@tool
extends RefCounted
# What Simple Mode does to the main Menu. Each of the five groups shows its everyday entries and ends
# in "Show everything"; the full menus are left exactly as they are built and come back the moment
# Simple Mode is off. A short menu is a copy made as it opens, and picking from it presses the same
# item on the full menu, so ids, handlers, ticks and words are only ever in one place. Keys are
# routed by the sheet itself, so an entry that is not shown still answers its key.

## The id of "Show everything", a number none of the five menus uses.
const SHOW_EVERYTHING_ID: int = 9870
const META := &"simple_menus"

## The full menu's name -> the item ids its short menu keeps. An id missing here is not shown.
const KEPT: Dictionary = {
	"EventSheetSheetMenu": [0, 1, 2, 3, 4, 26, 17],
	"EventSheetAddMenu": [12, 13, 14, 15, 16, 0, 1, 2, 8, 11, 3, 5, 6, 7],
	"EventSheetEditMenu": [0, 1, 2, 3, 5],
	"EventSheetViewMenu": [11, EventSheetMenuBar.SHEET_THEME_VIEW_ID, EventSheetMenuBar.MANUAL_BESIDE_VIEW_ID,
		EventSheetMenuBar.COLLAPSE_VIEW_ID, EventSheetMenuBar.ZOOM_VIEW_ID],
	"EventSheetToolsMenu": [11, 14, 6, 13, 17, 20],
}


## Puts the short menus under the Menu button, or the full ones back.
static func apply(dock: Control) -> void:
	if dock._view_popup == null:
		return
	var root: PopupMenu = dock._view_popup.get_parent() as PopupMenu
	var simple: bool = dock.is_simple_mode()
	# The View menu carries the mark that the short menus are on, for the dock to ask about.
	if simple:
		dock._view_popup.set_meta(META, true)
	else:
		dock._view_popup.remove_meta(META)
	for full_name: String in KEPT:
		var full: PopupMenu = root.find_child(full_name, false, false) as PopupMenu
		if full == null:
			continue
		var short_name: String = full_name + "Simple"
		var short: PopupMenu = root.find_child(short_name, false, false) as PopupMenu
		if simple and short == null:
			short = PopupMenu.new()
			short.name = short_name
			root.add_child(short)
			short.id_pressed.connect(_press.bind(dock, full))
			short.about_to_popup.connect(_fill.bind(short, full))
		var wanted: PopupMenu = short if simple else full
		for index: int in range(root.item_count):
			var shown: PopupMenu = root.get_item_submenu_node(index)
			if shown != null and (shown == full or shown == short) and shown != wanted:
				root.set_item_submenu_node(index, wanted)
		if simple:
			_fill(short, full)


## Copies the kept entries of `full` into `short`, in the full menu's order, one rule between the
## groups that still have something in them.
static func _fill(short: PopupMenu, full: PopupMenu) -> void:
	# The full menu brings its own ticks and lists up to date first, exactly as it does when opened.
	full.about_to_popup.emit()
	var kept: Array = KEPT[str(full.name)]
	short.clear(false)
	var rule_owed: bool = false
	for index: int in range(full.item_count):
		if full.is_item_separator(index):
			rule_owed = short.item_count > 0
		elif kept.has(full.get_item_id(index)):
			if rule_owed:
				short.add_separator()
				rule_owed = false
			_copy_item(full, index, short)
	short.add_separator()
	short.add_item(EventSheetL10n.translate("Show everything"), SHOW_EVERYTHING_ID)
	short.set_item_tooltip(short.item_count - 1,
		EventSheetL10n.translate("Turns Simple Mode off, so every menu shows all of its entries."))


static func _press(id: int, dock: Control, full: PopupMenu) -> void:
	if id == SHOW_EVERYTHING_ID:
		dock.set_simple_mode(false)
	else:
		full.id_pressed.emit(id)


## One entry of `from` at `index`, added to the end of `to` as it stands now. A submenu is copied too,
## because a popup can sit under one menu only.
static func _copy_item(from: PopupMenu, index: int, to: PopupMenu) -> void:
	if from.is_item_separator(index):
		to.add_separator(from.get_item_text(index))
		return
	to.add_item(from.get_item_text(index), from.get_item_id(index))
	var at: int = to.item_count - 1
	to.set_item_auto_translate_mode(at, from.get_item_auto_translate_mode(index))
	to.set_item_tooltip(at, from.get_item_tooltip(index))
	to.set_item_disabled(at, from.is_item_disabled(index))
	to.set_item_as_checkable(at, from.is_item_checkable(index))
	to.set_item_checked(at, from.is_item_checked(index))
	to.set_item_icon(at, from.get_item_icon(index))
	if from.get_item_shortcut(index) != null:
		to.set_item_shortcut(at, from.get_item_shortcut(index))
		to.set_item_shortcut_disabled(at, from.is_item_shortcut_disabled(index))
	var source: PopupMenu = from.get_item_submenu_node(index)
	if source == null:
		return
	var copy_name: String = str(source.name) + "Simple"
	var copy: PopupMenu = to.find_child(copy_name, false, false) as PopupMenu
	if copy == null:
		copy = PopupMenu.new()
		copy.name = copy_name
		to.add_child(copy)
		# The copy holds every entry at the same place, so a pick by id or by position is the same pick.
		copy.id_pressed.connect(source.id_pressed.emit)
		copy.index_pressed.connect(source.index_pressed.emit)
		copy.about_to_popup.connect(_fill_whole.bind(copy, source))
	_fill_whole(copy, source)
	to.set_item_submenu_node(at, copy)


static func _fill_whole(copy: PopupMenu, source: PopupMenu) -> void:
	copy.clear(false)
	for index: int in range(source.item_count):
		_copy_item(source, index, copy)

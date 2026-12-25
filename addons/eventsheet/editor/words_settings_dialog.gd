@tool
class_name EventSheetWordsSettingsDialog
extends AcceptDialog

# The Words window: one list of the words the sheet lets you choose, in the words in use now.
#
# "Use" at the top picks a named vocabulary, which decides which of the two sets the list shows and
# edits (Familiar Words on, or off). A cell opens a menu of the offered words, each saying what it is,
# and Custom... turns the cell into a text field. A changed row has Godot's revert arrow (the Delete
# key does the same), and Reset All clears every change in both sets after asking.
#
# The window only WRITES the choices; every reader goes through EventSheetWords.word(key), which is
# why nothing here knows what a family or a layout is. The sheet behind it changes at once.

## Emitted whenever a word changes, so the dock can rebuild the open views (words are baked into
## row text at build time - a redraw is not enough).
signal words_changed

const MEANING_COLUMN := 0
const WORD_COLUMN := 1

## The words the window offers: the ones some row, menu or window of the editor actually says, in the
## order the list shows them. The rest of the table (the other game nouns and the editor-building
## glossary) keeps its keys, so a choice saved under one still reads back, but a row for a word nothing
## prints would change nothing on screen.
const READ_KEYS: Array[String] = [
	"every_tick", "every_physics_tick", "scene_ready", "scene_exit", "node_enter", "node_exit",
	"body_entered", "body_exited", "overlaps", "destroy", "angle", "inheritance_set",
	"section_block", "shared_sheet", "system_card",
]
## The three named vocabularies Use offers. The fourth reading, a mixture, is not a thing to pick.
const USE_PRESETS: Array[String] = [EventSheetWords.PRESET_GODOT, EventSheetWords.PRESET_FAMILIAR, EventSheetWords.PRESET_SHEET]

var _use: OptionButton = null
var _filter: LineEdit = null
var _list: Tree = null
var _menu: PopupMenu = null
var _typed: LineEdit = null
var _reset: Button = null
var _ask: ConfirmationDialog = null
## Which key the menu or the text field is open on.
var _choosing: String = ""


func _init() -> void:
	title = EventSheetL10n.translate("Words")
	ok_button_text = EventSheetL10n.translate("Close")
	EventSheetPopupUI.main_button(get_ok_button())
	_reset = add_button(EventSheetL10n.translate("Reset All"), false)
	_reset.pressed.connect(_ask_reset)
	add_child(EventSheetPopupUI.margined(_build_body()))
	refresh()


## The keys the window shows, in its own order.
static func page_keys() -> Array[String]:
	var out: Array[String] = []
	out.assign(READ_KEYS)
	return out


## What a row is called: the Godot name where there is one, else a few plain words.
static func meaning_of(key: String) -> String:
	match key:
		"every_tick":
			return EventSheetL10n.translate("Every frame (_process)")
		"every_physics_tick":
			return EventSheetL10n.translate("Every physics frame (_physics_process)")
		"scene_ready":
			return EventSheetL10n.translate("When the scene starts (_ready)")
		"scene_exit":
			return EventSheetL10n.translate("When the scene ends (_exit_tree)")
		"node_enter":
			return EventSheetL10n.translate("When a node enters (_enter_tree)")
		"node_exit":
			return EventSheetL10n.translate("When a node leaves (_exit_tree)")
		"inheritance_set":
			return EventSheetL10n.translate("Inheritance")
		"section_block":
			return EventSheetL10n.translate("A block of rows")
		"shared_sheet":
			return EventSheetL10n.translate("A sheet other sheets include")
		"system_card":
			return EventSheetL10n.translate("The built-in rows")
	return EventSheetWords.names_what(key)


func _build_body() -> Control:
	var page: VBoxContainer = EventSheetPopupUI.form_box()
	page.custom_minimum_size.x = EventSheetPalette.scaled_f(560.0)
	var use_row: HBoxContainer = HBoxContainer.new()
	var use_label: Label = Label.new()
	use_label.text = EventSheetL10n.translate("Use:")
	use_row.add_child(use_label)
	_use = OptionButton.new()
	_use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_use.accessibility_name = EventSheetL10n.translate("Use:")
	for index: int in USE_PRESETS.size():
		_use.add_item(EventSheetWords.preset_label(USE_PRESETS[index]), index)
		_use.get_popup().set_item_tooltip(index, EventSheetPopupUI.wrapped_tooltip(_preset_description(USE_PRESETS[index])))
	_use.tooltip_text = EventSheetPopupUI.wrapped_tooltip(EventSheetL10n.translate("The words follow you, not the project. Familiar words and Event-sheet-editor words share the words you change here."))
	use_label.tooltip_text = _use.tooltip_text
	use_label.mouse_filter = Control.MOUSE_FILTER_STOP
	# View > Familiar Words can leave the verb words on by themselves, which Use shows as Godot words. A
	# pick of the entry already shown must then still write both switches.
	_use.allow_reselect = true
	_use.item_selected.connect(_on_use_selected)
	use_row.add_child(_use)
	page.add_child(use_row)
	_filter = LineEdit.new()
	_filter.placeholder_text = EventSheetL10n.translate("Filter Words")
	_filter.accessibility_name = _filter.placeholder_text
	_filter.clear_button_enabled = true
	_filter.right_icon = EventSheetEditorIcons.icon("Search")
	_filter.text_changed.connect(func(_text: String) -> void: _apply_filter())
	page.add_child(_filter)
	_list = EventSheetPopupUI.table(PackedStringArray([EventSheetL10n.translate("Meaning"),
		EventSheetL10n.translate("The sheet says")]), 384.0)
	_list.select_mode = Tree.SELECT_ROW
	_list.set_column_expand_ratio(MEANING_COLUMN, 3)
	_list.set_column_expand_ratio(WORD_COLUMN, 2)
	for column: int in [MEANING_COLUMN, WORD_COLUMN]:
		_list.set_column_clip_content(column, true)
	# A click on the word, or Enter on the row, opens the offered words.
	_list.custom_popup_edited.connect(func(_arrow: bool) -> void: open_choices(_list.get_edited()))
	_list.item_mouse_selected.connect(func(at: Vector2, _button: int) -> void:
		if _list.get_column_at_position(at) == WORD_COLUMN:
			open_choices.call_deferred(_list.get_selected()))
	_list.item_activated.connect(func() -> void: open_choices(_list.get_selected()))
	_list.button_clicked.connect(func(item: TreeItem, _column: int, _id: int, button: int) -> void:
		if button == MOUSE_BUTTON_LEFT:
			revert(str(item.get_metadata(MEANING_COLUMN))))
	_list.gui_input.connect(_on_list_input)
	page.add_child(_list)
	_menu = PopupMenu.new()
	_menu.id_pressed.connect(choose)
	add_child(_menu)
	_typed = LineEdit.new()
	_typed.visible = false
	_typed.placeholder_text = EventSheetL10n.translate("Your word")
	_typed.accessibility_name = _typed.placeholder_text
	_typed.text_submitted.connect(func(_text: String) -> void: close_typed(true))
	_typed.focus_exited.connect(func() -> void: close_typed(true))
	_typed.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			_typed.accept_event()
			close_typed(false))
	_list.add_child(_typed)
	return page


## Makes Use and the list again from the store. Called on open and after any change, so the window
## never drifts from what the sheet will actually read.
func refresh() -> void:
	close_typed(false)
	var familiar: bool = EventSheetWords.familiar_words_enabled()
	_use.select(USE_PRESETS.find(use_shown(familiar, EventSheetWords.verb_words_enabled())))
	var chosen: TreeItem = _list.get_selected()
	var before: String = str(chosen.get_metadata(MEANING_COLUMN)) if chosen != null else ""
	var overrides: Dictionary = EventSheetWords.overrides()
	_list.clear()
	var root: TreeItem = _list.create_item()
	for key: String in page_keys():
		var item: TreeItem = _list.create_item(root)
		var meaning: String = meaning_of(key)
		var word: String = EventSheetWords.word_for(key, familiar, overrides)
		item.set_text(MEANING_COLUMN, meaning)
		item.set_metadata(MEANING_COLUMN, key)
		var about: String = EventSheetL10n.translate(EventSheetWords.names_what(key))
		if key == "section_block":
			about += "\n" + EventSheetL10n.translate("A new block takes this word as its name in the file.")
		item.set_tooltip_text(MEANING_COLUMN, "%s\n%s" % [meaning, EventSheetPopupUI.wrapped_tooltip(about)])
		item.set_cell_mode(WORD_COLUMN, TreeItem.CELL_MODE_CUSTOM)
		item.set_editable(WORD_COLUMN, true)
		item.set_text(WORD_COLUMN, word)
		item.set_tooltip_text(WORD_COLUMN, EventSheetPopupUI.wrapped_tooltip(_choice_description(key, word)))
		item.set_description(WORD_COLUMN, "%s: %s" % [meaning, word])
		if word != EventSheetWords.default_word(key, familiar):
			var revert_words: String = EventSheetL10n.translate("Revert")
			item.add_button(MEANING_COLUMN, _revert_icon(), 0, false, revert_words)
			item.set_button_description(MEANING_COLUMN, 0, revert_words)
		if key == before:
			item.select(WORD_COLUMN)
	_apply_filter()


## Which vocabulary Use shows: it follows the two switches and ignores changed words. Verb words
## without Familiar Words shows as Godot's own.
static func use_shown(familiar: bool, verbs: bool) -> String:
	if not familiar:
		return EventSheetWords.PRESET_GODOT
	return EventSheetWords.PRESET_SHEET if verbs else EventSheetWords.PRESET_FAMILIAR


## Opens the offered words under `item`'s own cell.
func open_choices(item: TreeItem) -> void:
	if item == null or _menu.visible or _typed.visible:
		return
	_choosing = str(item.get_metadata(MEANING_COLUMN))
	item.select(WORD_COLUMN)
	fill_menu(_choosing)
	_menu.reset_size()
	if _list.is_inside_tree():
		var cell: Rect2 = _list.get_item_area_rect(item, WORD_COLUMN)
		EventSheetWindowPlacement.popup_at(_menu, Vector2i(_list.get_screen_position() + Vector2(cell.position.x, cell.end.y)))
		# The keyboard starts on the word in use.
		for index: int in _menu.item_count:
			if _menu.is_item_checked(index):
				_menu.set_focused_item(index)


## The menu for `key`: each offered word, then Custom..., every one saying what it is.
func fill_menu(key: String) -> void:
	_menu.clear()
	var offered: PackedStringArray = EventSheetWords.choices(key)
	var current: String = EventSheetWords.word_for(key, EventSheetWords.familiar_words_enabled(), EventSheetWords.overrides())
	for index: int in offered.size():
		_menu.add_radio_check_item(offered[index], index)
		_menu.set_item_auto_translate_mode(index, Node.AUTO_TRANSLATE_MODE_DISABLED)
		_menu.set_item_tooltip(index, EventSheetPopupUI.wrapped_tooltip(_choice_description(key, offered[index])))
		_menu.set_item_checked(index, offered[index] == current)
	_menu.add_separator()
	_menu.add_radio_check_item(EventSheetL10n.translate("Custom…"), offered.size())
	var last: int = _menu.item_count - 1
	_menu.set_item_tooltip(last, EventSheetL10n.translate("Type your own word."))
	_menu.set_item_checked(last, not offered.has(current))


## A pick from the menu: an offered word is written, Custom... opens the text field.
func choose(id: int) -> void:
	var offered: PackedStringArray = EventSheetWords.choices(_choosing)
	if id >= 0 and id < offered.size():
		_write(_choosing, offered[id])
		return
	var item: TreeItem = _item_of(_choosing)
	if item == null:
		return
	_typed.text = item.get_text(WORD_COLUMN)
	_typed.visible = true
	if _list.is_inside_tree():
		_list.scroll_to_item(item)
		var cell: Rect2 = _list.get_item_area_rect(item, WORD_COLUMN)
		_typed.position = cell.position
		_typed.size = Vector2(cell.size.x, maxf(cell.size.y, _typed.get_combined_minimum_size().y))
		_typed.grab_focus()
		_typed.select_all()


## Puts the text field away, writing what was typed when `keep`. An empty word goes back to the
## default.
func close_typed(keep: bool) -> void:
	if _typed == null or not _typed.visible:
		return
	var had_focus: bool = _typed.has_focus()
	_typed.visible = false
	if keep:
		_write(_choosing, _typed.text)
	if had_focus:
		_list.grab_focus()


func revert(key: String) -> void:
	_write(key, "")


func _write(key: String, word: String) -> void:
	var familiar: bool = EventSheetWords.familiar_words_enabled()
	var before: String = EventSheetWords.word_for(key, familiar, EventSheetWords.overrides())
	EventSheetWords.set_word(key, familiar, word)
	if EventSheetWords.word_for(key, familiar, EventSheetWords.overrides()) == before:
		return
	refresh()
	words_changed.emit()


func _on_use_selected(index: int) -> void:
	EventSheetWords.apply_preset(USE_PRESETS[index])
	refresh()
	words_changed.emit()


func _ask_reset() -> void:
	if _ask == null:
		_ask = ConfirmationDialog.new()
		_ask.title = EventSheetL10n.translate("Reset All")
		_ask.ok_button_text = EventSheetL10n.translate("Reset All")
		_ask.dialog_text = EventSheetL10n.translate("Clear every word you changed, in both sets?")
		_ask.confirmed.connect(reset_all)
		add_child(_ask)
	EventSheetWindowPlacement.popup_centered(_ask)


func reset_all() -> void:
	EventSheetWords.reset()
	refresh()
	words_changed.emit()


func _on_list_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		# A wheel turn moves the cell from under the field.
		close_typed(true)
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or _list.get_selected() == null:
		return
	if key.keycode == KEY_DELETE:
		_list.accept_event()
		revert(str(_list.get_selected().get_metadata(MEANING_COLUMN)))
	elif key.keycode == KEY_MENU or (key.keycode == KEY_F10 and key.shift_pressed):
		_list.accept_event()
		open_choices(_list.get_selected())


func _apply_filter() -> void:
	var wanted: String = _filter.text.strip_edges().to_lower()
	if _list.get_root() == null:
		return
	for item: TreeItem in _list.get_root().get_children():
		item.visible = wanted.is_empty() or item.get_text(MEANING_COLUMN).to_lower().contains(wanted) \
			or item.get_text(WORD_COLUMN).to_lower().contains(wanted)


func _item_of(key: String) -> TreeItem:
	for item: TreeItem in _list.get_root().get_children():
		if str(item.get_metadata(MEANING_COLUMN)) == key:
			return item
	return null


## Godot's own revert arrow; a plain block where there is no editor to ask.
static func _revert_icon() -> Texture2D:
	var icon: Texture2D = EventSheetEditorIcons.icon("ReloadSmall")
	if icon != null:
		return icon
	var image: Image = Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
	image.fill(EventSheetPopupUI.muted_text_color())
	return ImageTexture.create_from_image(image)


## What an offered word is, on hover.
static func _choice_description(key: String, word: String) -> String:
	var godot: bool = word == EventSheetWords.plain_default(key)
	var familiar: bool = word == EventSheetWords.familiar_default(key)
	if godot and familiar:
		return EventSheetL10n.translate("Godot's word, and the word other event-sheet editors use.")
	if godot:
		return EventSheetL10n.translate("Godot's word.")
	if familiar:
		return EventSheetL10n.translate("The word other event-sheet editors use.")
	return EventSheetL10n.translate("Another word for the same thing.") if EventSheetWords.choices(key).has(word) \
		else EventSheetL10n.translate("A word you typed.")


func _preset_description(preset: String) -> String:
	match preset:
		EventSheetWords.PRESET_GODOT:
			return EventSheetL10n.translate("The default: Godot's own words throughout - the callbacks, nouns and verbs the engine uses.")
		EventSheetWords.PRESET_FAMILIAR:
			return EventSheetL10n.translate("The words other event-sheet editors use for the nouns and the callbacks (Family, Layout, On start of layout, Every tick, Destroy, Angle); the other verbs stay Godot's.")
	return EventSheetL10n.translate("The nouns AND the verbs in the sheet's words - a row reads Create object where Godot says Instantiate. The Godot spelling stays beside it in the picker, and the code panel and the tooltips never change.")

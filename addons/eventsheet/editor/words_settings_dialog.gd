@tool
class_name EventSheetWordsSettingsDialog
extends AcceptDialog

# The plugin's settings window: a General page (how the editor behaves, plus the rows extensions
# register) and a Words page with every word the sheet lets you choose and a live preview.
#
# On the Words page:
#
# One row per choosable word: what it names on the left ("an inheritance set"), then the word it
# reads as with Familiar Words ON and the word it reads as with Familiar Words OFF - a dropdown
# each, offering the two defaults, any extra offered word, and "custom…" for a word you type.
# Under the table, one event rendered in the words currently chosen, so the page never asks
# anyone to imagine the result.
#
# The page only WRITES the choices; every reader goes through EventSheetWords.word(key), which
# is why nothing here knows what a family or a layout is.

const CUSTOM_LABEL := "custom…"
const _CUSTOM_ID := 9000
## The words table's visible height; the rest of it scrolls.
const TABLE_HEIGHT := 220.0

var _rows: Dictionary = {}
var _preview_condition: Label = null
var _preview_action: Label = null
var _preset_option: OptionButton = null
var _preview_verbs: Label = null
var _strip: EventSheetPopupUI.HelpStrip = null
var _tabs: TabContainer = null
var _general: VBoxContainer = null
var _reset: Button = null
## The dock, whose Simple Mode the General page switches; null leaves that row out.
var dock: Object = null

const GENERAL_TAB := 0
const WORDS_TAB := 1
const GENERAL_PATH := "res://addons/eventsheet/editor/dock/general_settings_tab.gd"


func _init() -> void:
	title = EventSheetL10n.translate("EventSheets Settings")
	ok_button_text = EventSheetL10n.translate("Close")
	EventSheetPopupUI.main_button(get_ok_button())
	var reset: Button = add_button("Reset to defaults", false)
	_reset = reset
	reset.tooltip_text = EventSheetL10n.translate("Drops every word you chose and goes back to the two defaults. The Familiar Words toggle itself is left alone.")
	reset.pressed.connect(_on_reset_pressed)
	_tabs = TabContainer.new()
	_general = VBoxContainer.new()
	_general.name = "General"
	_tabs.add_child(_general)
	var words: Control = _build_body()
	words.name = "Words"
	_tabs.add_child(words)
	_tabs.set_tab_title(GENERAL_TAB, EventSheetL10n.translate("General"))
	_tabs.set_tab_title(WORDS_TAB, EventSheetL10n.translate("Words"))
	_tabs.current_tab = WORDS_TAB
	_tabs.tab_changed.connect(func(tab: int) -> void: _reset.visible = tab == WORDS_TAB)
	add_child(EventSheetPopupUI.margined(_tabs))


## Turns to a page. The General page is rebuilt each time, so it reads the stored choices as they
## are now and shows the rows registered since it was last open.
func show_tab(tab: int) -> void:
	for child: Node in _general.get_children():
		_general.remove_child(child)
		child.queue_free()
	_general.add_child(load(GENERAL_PATH).build(dock))
	_tabs.current_tab = tab
	_reset.visible = tab == WORDS_TAB


func _build_body() -> Control:
	var page: VBoxContainer = EventSheetPopupUI.form_box()
	_strip = EventSheetPopupUI.help_strip("", "", "", "", 620.0)
	page.add_child(EventSheetPopupUI.hint_label(
		EventSheetL10n.translate("A few things have two honest names: the Godot one and the one every other event-sheet editor uses. Choose either, or type your own - the sheet reads the same word everywhere at once."), 620.0))
	page.add_child(EventSheetPopupUI.titled_card(EventSheetL10n.translate("The whole vocabulary at once"), _build_presets()))
	# The table holds a row per choosable word - dozens of them - so it scrolls inside a bounded
	# height; unscrolled, its minimum size grew the window past the bottom of the screen.
	var table_scroll: ScrollContainer = ScrollContainer.new()
	table_scroll.name = "WordsTableScroll"
	table_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table_scroll.custom_minimum_size = Vector2(0.0, TABLE_HEIGHT)
	table_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table_scroll.add_child(_build_table())
	var table_card: PanelContainer = EventSheetPopupUI.titled_card(EventSheetL10n.translate("How the sheet talks"), table_scroll)
	table_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(table_card)
	page.add_child(EventSheetPopupUI.titled_card(EventSheetL10n.translate("Live preview"), _build_preview()))
	# The choices are the reader's alone, which is worth saying wherever the pointer is.
	var stored: Label = _strip.add_line(EventSheetL10n.translate("Stored"))
	_strip.set_line(stored, EventSheetL10n.translate("with your editor settings, not the project - two people can read one sheet in different words"))
	page.add_child(_strip)
	return page


## The preset row: three named vocabularies and the reading the page falls back on when the
## switches say none of them. Godot words is the plain editor; Familiar words is the nouns table
## below (the View menu's own toggle); the third adds the VERB aliases, so a row reads the sentence
## a reader arriving from another event-sheet editor already types. Every one of them is reversible
## and none of them moves a byte of a sheet.
func _build_presets() -> Control:
	_preset_option = EventSheetPopupUI.described_option()
	_preset_option.custom_minimum_size = Vector2(230.0, 0.0)
	for preset: String in EventSheetWords.PRESETS:
		EventSheetPopupUI.add_described_item(_preset_option, EventSheetWords.preset_label(preset), _preset_description(preset))
	_preset_option.item_selected.connect(_on_preset_selected)
	_strip.follow(_preset_option, EventSheetL10n.translate("Words"),
		EventSheetL10n.translate("Sets both halves at once: whether the nouns read in the sheet's words, and whether the verbs do."))
	return EventSheetPopupUI.form_row("Words", EventSheetPopupUI.described_field(_preset_option, 400.0), 150.0)


## The words the page offers: the ones some row, menu or window of the editor actually says. The rest
## of the table (the other game nouns and the editor-building glossary) keeps its keys, so a choice
## saved under one still reads back, but a row for a word nothing prints would change nothing on screen.
const READ_KEYS: Array[String] = [
	"inheritance_set", "every_tick", "destroy", "angle", "overlaps", "body_entered", "body_exited",
	"scene_ready", "scene_exit", "node_enter", "node_exit", "every_physics_tick",
	"section_block", "shared_sheet", "system_card",
]


## The table's keys, in page order, that the page shows.
static func page_keys() -> Array[String]:
	var out: Array[String] = []
	for key: String in EventSheetWords.keys():
		if READ_KEYS.has(key):
			out.append(key)
	return out


func _build_table() -> Control:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	grid.add_child(EventSheetPopupUI.small_caps_label(EventSheetL10n.translate("What it names")))
	grid.add_child(EventSheetPopupUI.small_caps_label(EventSheetL10n.translate("With Familiar Words on")))
	grid.add_child(EventSheetPopupUI.small_caps_label(EventSheetL10n.translate("Off")))
	for key: String in page_keys():
		var label: Label = Label.new()
		label.text = EventSheetL10n.translate(EventSheetWords.names_what(key))
		label.custom_minimum_size = Vector2(170.0, 0.0)
		grid.add_child(label)
		var familiar_field: Control = _build_field(key, true)
		var plain_field: Control = _build_field(key, false)
		grid.add_child(familiar_field)
		grid.add_child(plain_field)
	return grid


## One state's picker for one key: a dropdown of the offered words plus "custom…", with a line
## edit that appears only when a typed word is in play.
func _build_field(key: String, familiar: bool) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var option: OptionButton = OptionButton.new()
	option.custom_minimum_size = Vector2(150.0, 0.0)
	var offered: PackedStringArray = EventSheetWords.choices(key)
	for index: int in offered.size():
		option.add_item(offered[index], index)
	option.add_separator()
	option.add_item(CUSTOM_LABEL, _CUSTOM_ID)
	var edit: LineEdit = LineEdit.new()
	edit.placeholder_text = "your word"
	edit.visible = false
	option.item_selected.connect(func(_index: int) -> void: _on_choice(key, familiar))
	edit.text_submitted.connect(func(_text: String) -> void: _on_choice(key, familiar))
	edit.focus_exited.connect(func() -> void: _on_choice(key, familiar))
	var told: String = EventSheetL10n.translate("with Familiar Words on: the word every row says. custom… lets you type your own.") if familiar 		else EventSheetL10n.translate("with Familiar Words off: the word every row says. custom… lets you type your own.")
	var heading: String = EventSheetL10n.translate(EventSheetWords.names_what(key))
	_strip.follow(option, heading, told)
	_strip.follow(edit, heading, told)
	box.add_child(option)
	box.add_child(edit)
	_rows["%s|%s" % [key, EventSheetWords.state_key(familiar)]] = {"option": option, "edit": edit}
	return box


func _build_preview() -> Control:
	var box: VBoxContainer = EventSheetPopupUI.form_box()
	var band: HBoxContainer = HBoxContainer.new()
	band.add_theme_constant_override("separation", 12)
	_preview_condition = Label.new()
	_preview_condition.custom_minimum_size = Vector2(300.0, 0.0)
	_preview_action = Label.new()
	_preview_action.custom_minimum_size = Vector2(200.0, 0.0)
	band.add_child(EventSheetPopupUI.panel_section(_preview_condition))
	band.add_child(EventSheetPopupUI.panel_section(_preview_action))
	box.add_child(band)
	# The VERBS, on their own line: the nouns above change with the toggle, and these two change
	# with the preset - a trigger read by its name and an action read by its row.
	_preview_verbs = Label.new()
	box.add_child(EventSheetPopupUI.panel_section(_preview_verbs))
	box.add_child(EventSheetPopupUI.hint_label(
		EventSheetL10n.translate("One event, in the words you have chosen for the state the toggle is in right now."), 620.0))
	return box


## Rebuilds every field from the store and re-renders the preview. Called on open and after any
## change, so the page never drifts from what the sheet will actually read.
func refresh() -> void:
	var familiar_now: bool = EventSheetWords.familiar_words_enabled()
	for key: String in page_keys():
		for familiar: bool in [true, false]:
			var entry: Variant = _rows.get("%s|%s" % [key, EventSheetWords.state_key(familiar)], null)
			if not (entry is Dictionary):
				continue
			var option: OptionButton = (entry as Dictionary)["option"]
			var edit: LineEdit = (entry as Dictionary)["edit"]
			var current: String = EventSheetWords.word_for(key, familiar, EventSheetWords.overrides())
			var offered: PackedStringArray = EventSheetWords.choices(key)
			var found: int = -1
			for index: int in offered.size():
				if offered[index] == current:
					found = index
					break
			if found >= 0:
				option.select(option.get_item_index(found))
				edit.visible = false
			else:
				option.select(option.get_item_index(_CUSTOM_ID))
				edit.visible = true
				edit.text = current
	_refresh_preset()
	_refresh_preview(familiar_now)


## The preset row follows the switches rather than remembering a choice of its own, so a Familiar
## Words flip made from the View menu shows up here as the vocabulary it actually produced.
func _refresh_preset() -> void:
	if _preset_option == null:
		return
	var current: String = EventSheetWords.preset()
	var index: int = EventSheetWords.PRESETS.find(current)
	if index >= 0:
		_preset_option.select(index)
		EventSheetPopupUI.follow_description(_preset_option)


func _preset_description(preset: String) -> String:
	match preset:
		EventSheetWords.PRESET_GODOT:
			return EventSheetL10n.translate("The default: Godot's own words throughout - the callbacks, nouns and verbs the engine uses.")
		EventSheetWords.PRESET_FAMILIAR:
			return EventSheetL10n.translate("The words other event-sheet editors use for the nouns and the callbacks (Family, Layout, On start of layout, Every tick, Destroy, Angle); the other verbs stay Godot's.")
		EventSheetWords.PRESET_SHEET:
			return EventSheetL10n.translate("The nouns AND the verbs in the sheet's words - a row reads Create object where Godot says Instantiate. The Godot spelling stays beside it in the picker, and the code panel and the tooltips never change.")
	return EventSheetL10n.translate("Your own mixture - a word you typed, or one half of a preset. Pick one above to go back to a named vocabulary.")


func _on_preset_selected(index: int) -> void:
	if index < 0 or index >= EventSheetWords.PRESETS.size():
		return
	var chosen: String = EventSheetWords.PRESETS[index]
	# "custom" is what the switches ADD UP TO, never a thing to apply: picking it changes nothing
	# and the row snaps back to whatever the vocabulary actually is.
	if chosen != EventSheetWords.PRESET_CUSTOM:
		EventSheetWords.apply_preset(chosen)
	refresh()
	words_changed.emit()


func _refresh_preview(familiar: bool) -> void:
	if _preview_condition == null or _preview_action == null:
		return
	var override_map: Dictionary = EventSheetWords.overrides()
	var set_word: String = EventSheetWords.word_for("inheritance_set", familiar, override_map)
	var destroy_word: String = EventSheetWords.word_for("destroy", familiar, override_map)
	_preview_condition.text = "⟳  System ▸ For each  Enemy  %s" % set_word.to_lower()
	_preview_action.text = "Enemy ▸ %s" % destroy_word
	if _preview_verbs != null:
		# The trigger reads in the `_process` word the table above sets, so the preview says what the
		# page says: "On process" by default and "Every tick" in the Familiar words.
		_preview_verbs.text = "System ▸ %s      Player ▸ %s Bullet" % [
			EventSheetWords.word_for("every_tick", familiar, override_map),
			EventSheetWords.verb_row_words_for("Core::SpawnNewCopy", "Instantiate", EventSheetWords.verb_words_enabled()),
		]


func _on_choice(key: String, familiar: bool) -> void:
	var entry: Variant = _rows.get("%s|%s" % [key, EventSheetWords.state_key(familiar)], null)
	if not (entry is Dictionary):
		return
	var option: OptionButton = (entry as Dictionary)["option"]
	var edit: LineEdit = (entry as Dictionary)["edit"]
	var chosen_id: int = option.get_selected_id()
	if chosen_id == _CUSTOM_ID:
		edit.visible = true
		EventSheetWords.set_word(key, familiar, edit.text)
	else:
		var offered: PackedStringArray = EventSheetWords.choices(key)
		if chosen_id >= 0 and chosen_id < offered.size():
			edit.visible = false
			EventSheetWords.set_word(key, familiar, offered[chosen_id])
	_refresh_preview(EventSheetWords.familiar_words_enabled())
	words_changed.emit()


func _on_reset_pressed() -> void:
	EventSheetWords.reset()
	refresh()
	words_changed.emit()


## Emitted whenever a word changes, so the dock can rebuild the open views (words are baked into
## row text at build time - a redraw is not enough).
signal words_changed

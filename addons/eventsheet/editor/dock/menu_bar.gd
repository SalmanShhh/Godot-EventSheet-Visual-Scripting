@tool
class_name EventSheetMenuBar
extends RefCounted
# The dock's top toolbar + menu bar: the HFlowContainer that flow-wraps the grouped
# Sheet/Add/Edit/View/Tools menus, the high-frequency one-click buttons, and the quick-add
# LineEdit. Assembly only - every menu/button action targets
# a dock method that STAYS on the dock, reached through the `_dock` back-reference (the same
# pattern as the other dock/ helpers). The widgets the dock reads later (_toolbar, _view_popup,
# _quick_add_edit) stay DECLARED on the dock; build() constructs them and assigns
# them back so nothing else changes. Extracted from event_sheet_dock.gd to keep that file
# maintainable; the menus keep their .name + item order so the dock's tests find them unchanged.

## The files this helper reaches BY PATH, at the moment something asks: naming one of these
## classes here would compile it, and everything it names, into the first open of a sheet.
const DOCK_REGISTRY := preload("res://addons/eventsheet/api/dock_registry.gd")
const COMPARE_DIALOG_PATH := "res://addons/eventsheet/editor/dock/compare_dialog.gd"
const LOOSE_ENDS_PANEL_PATH := "res://addons/eventsheet/editor/dock/loose_ends_panel.gd"
const MCP_SERVER_PATH := "res://addons/eventsheet/mcp/mcp_server.gd"
const PATTERN_MANUAL_PATH := "res://addons/eventsheet/editor/docs/doc_patterns.gd"
const REPEATED_ROWS_PATH := "res://addons/eventsheet/editor/dock/repeated_rows.gd"
const SAVED_VIEWS_PATH := "res://addons/eventsheet/editor/dock/saved_views.gd"
const DOC_REFERENCE_PATH := "res://addons/eventsheet/editor/docs/doc_reference.gd"
const DOC_WHATS_NEW_PATH := "res://addons/eventsheet/editor/docs/doc_whats_new.gd"
const EVENTSHEETS_API_PATH := "res://addons/eventsheet/api/eventsheets.gd"
const WORKSPACES_PATH := "res://addons/eventsheet/editor/dock/workspaces.gd"
## The events-in-the-scene switch and the facts behind it, reached by path when the item is clicked.
const SCENE_EVENTS_PATH := "res://addons/eventsheet/editor/scene_events_facts.gd"
const SCENE_EVENTS_SETTING := "eventsheets/editor/show_scene_events"

var _dock: Control = null
## [popup, item id, which word] for every menu item whose text follows the Words page, so a change
## of words relabels them in place instead of waiting for a restart.
var _word_menu_items: Array = []
## The titles of the palette commands the Add menu's block items registered, so a kind that goes takes its command with it.
var _block_palette_titles: PackedStringArray = PackedStringArray()


## The page each of the Menu's two Manual doors asks for: What's new for What's new…, and "" for
## Manual…, which lets the selection answer (or the home page, when nothing is selected).
static func menu_doc_id(id: int) -> String:
	return str(load(DOC_REFERENCE_PATH).whats_new_id()) if id == MENU_WHATS_NEW_ID else ""


## This file's own path, so a control it builds can say where it was built. Written out rather
## than derived, because a RefCounted helper has no script path to ask for at the point it matters.
const THIS_FILE_PATH: String = "res://addons/eventsheet/editor/dock/menu_bar.gd"
## The Find field's width in the Text labels layout, the design's 180 px at 100% editor scale.
const FIND_FIELD_WIDTH: int = 180

## Where the "show every button" choice is remembered, in the same editor-settings project
## metadata section every other per-project editor choice uses. The default is REST, for every
## project including one that already exists - nothing is migrated, because there was no
## resting/expanded choice to migrate.
const FULL_TOOLBAR_META_KEY: String = "eventsheets_full_toolbar"

## The View menu's mirror of the chevron. A number the View menu has never used.
const FULL_TOOLBAR_VIEW_ID: int = 9814

## View ▸ Sheet theme, the home of the per-sheet theme picker that used to be an OptionButton on
## the strip. The next number the View menu has never used.
const SHEET_THEME_VIEW_ID: int = 9815

## View ▸ Panels, the rail's own column said in words. The next number the View menu has never used.
const PANELS_VIEW_ID: int = 9816

## View ▸ Reset Lane Split - the conditions/actions boundary back at the theme's own share. The
## next number the View menu has never used.
const RESET_LANE_SPLIT_VIEW_ID: int = 9817

## View ▸ Trigger Icons - the mark beside each event's number that says how the event is started. The
## first of the run the View toggles beside Object Icons take (9818 onwards).
const TRIGGER_ICONS_VIEW_ID: int = 9818

## View ▸ Add Links On Hover - "Add condition" and "Add action" as link words under the lanes of the
## hovered or selected event and under an empty lane. The number the run left free beside Trigger Icons.
const HOVER_ADD_LINKS_VIEW_ID: int = 9819

## View ▸ Value Glyphs and View ▸ Variable Badges - a variable row's value as the Inspector draws it,
## and the icon tiles at its right. Further along the same run, after Trigger Icons (9818) and Add
## Links On Hover (9819).
const VALUE_GLYPHS_VIEW_ID: int = 9820
const VARIABLE_BADGES_VIEW_ID: int = 9821

## View ▸ Included Variables - the included sheet's own variables, listed read-only under each
## Include bar. Two along from the badges, so the toggle a neighbouring pass adds never shares it.
const INCLUDED_VARIABLES_VIEW_ID: int = 9823

## View ▸ Text labels - the strip laid out as words. Clear of the run the View toggles beside Object
## Icons take (9818 onwards), so two passes adding View items at once never share a number.
const TEXT_LABELS_VIEW_ID: int = 9830

## View > Side Rail - the whole left rail out or tucked away. Clear of the runs above, so a
## neighbouring pass adding View items never shares it.
const SIDE_RAIL_VIEW_ID: int = 9840

## View > Manual beside the sheet - the Manual shown as an editor dock next to the sheet, following
## the selection. Clear of every run above.
const MANUAL_BESIDE_VIEW_ID: int = 9850

## View's three groups, each a submenu so the menu fits a 1080p window: Sheet display (how the rows
## are drawn), Collapse and expand (the sweeps) and Zoom. Every item inside keeps the id it had when
## it sat on View itself, and answers through View's own handler. Clear of every run above.
const SHEET_DISPLAY_VIEW_ID: int = 9860
const COLLAPSE_VIEW_ID: int = 9861
const ZOOM_VIEW_ID: int = 9862
const SPLIT_VIEWS_VIEW_ID: int = 9863

## The Menu's foot: Manual… and What's new…, the two doors a reader looks for by name.
const MENU_MANUAL_ID: int = 4
const MENU_WHATS_NEW_ID: int = 5

## The design's canvas padding at the sheet's left and right, in pixels at 1x, while the workspace
## bands are folded away.
const FOLDED_CANVAS_SIDE_PADDING: int = 10

## Where the reader's own "Text labels" choice is remembered, beside the full-toolbar choice: "text"
## or "icons". Anything else - a project that never chose - lets the sheet's theme decide, which is
## how the Editor Native starter arrives as words while every other theme keeps the icon-led strip.
const TOOLBAR_LAYOUT_META_KEY: String = "eventsheets_toolbar_layout"

## The Sentences menu's own ids: the variable-row modes are their index in the code echo's labels,
## and Words… sits well clear of them.
const SENTENCES_WORDS_ID: int = 100

## Where "this project has already been told the strip rests" is remembered, in the same editor
## settings project metadata section every other per-project editor choice uses. Read with a NON-null
## sentinel default, because a missing key with a null default prints an editor ERROR.
const RESTING_NOTE_META_KEY: String = "eventsheets_resting_note_seen"

## The one-time note itself, said in the status bar the first time a project with sheets already in
## it opens on the resting strip. Held as a constant so the suite pins the words rather than a
## paraphrase of them.
const RESTING_NOTE: String = "The toolbar is resting: every button is under Menu or the chevron, keys unchanged. View > Full toolbar brings it all back."

## The controls the strip shows AT REST, in reading order: the one cascading Menu, the save/undo/redo
## icons, the play button's slot, the Quick add field, and the chevron that expands the rest. Held as
## node references rather than indices, because the strip's order is edited by every pass that
## touches it and an index list goes stale silently.
var _resting_controls: Array = []

## Whether this session has already said the one-time resting note. The durable answer is the
## project metadata beside it; this is what keeps a session that has no EditorSettings to write to
## (a headless run, a test) from repeating the note on every sheet it opens.
var _resting_note_said: bool = false

## The chevron itself, and the strip it expands.
var _expander: Button = null
var _toolbar_ref: HFlowContainer = null
var _full_toolbar: bool = false
## Whether every button would leave the sheet no height here, so the strip rests until there is room.
var _folded: bool = false
## A resting button something points at, which stays shown on a folded strip.
var _revealed: Control = null

## The reader's OWN choice, which is not always what the strip is showing. Something can expand the
## strip for a moment without that being a decision - a Manual link pointing at a button that rests
## hidden, say - and a moment must never overwrite a preference. Only set_full_toolbar moves this,
## and only this is written to the project's metadata.
var _remembered_full_toolbar: bool = false

## The strip's contextual Moment segment, kept so the dock's one selection handler can hand it every
## selection and the suite can reach it without walking the strip.
var _moment_segment: EventSheetMomentSegment = null

## The two history icons, kept so their disabled state can follow the undo history the way Godot's
## own toolbars do.
var _undo_button: Button = null
var _redo_button: Button = null

## The View menu, kept so the chevron and the menu item stay one choice shown twice.
var _view_popup_ref: PopupMenu = null

## Whether the strip is laid out as words (the Text labels layout) rather than icon-led. Read back
## from the reader's stored choice, or from the active theme when nobody chose.
var _text_labels: bool = false

## The layout the reader picked this session ("text" or "icons"), or empty when nobody has. The
## durable answer is the project metadata; this is what keeps the choice winning over the theme in a
## session with no EditorSettings to write to (a headless run, a test).
var _chosen_layout: String = ""

## The controls the Text labels layout re-faces or shows, kept by reference for the same reason the
## resting list is: an index into a strip every pass edits goes stale silently.
var _menu_button: MenuButton = null
var _save_button: Button = null
var _add_separator: Control = null
var _add_event_button: Button = null
var _add_condition_button: Button = null
var _add_action_button: Button = null
var _find_spacer: Control = null
## The rule between Sheet and Save, which only the Text labels layout shows.
var _sheet_separator: Control = null
## The magnifier at the Find field's left edge in the Text labels layout - a mark drawn inside the
## field (a LineEdit only offers an icon at its right), so the strip gains no child for it.
var _find_mark: TextureRect = null
var _sentences_button: MenuButton = null
## The play slot and the Find field, which the Text labels layout re-dresses: the design's word-led
## strip has no play button at rest (it stays in the full strip, and Godot's own play bar keeps
## F5 and F6), and its field reads "Find" behind a magnifier, 180 px wide.
var _play_slot: Control = null
var _find_field: LineEdit = null
## The Find field's face as it was built (placeholder, icon, width), put back when the layout leaves.
var _find_built: Dictionary = {}

## Each re-faced button's own words and flatness as it was built, so leaving the Text labels layout puts
## back what the icon-led strip wore. Its icon is asked for by name.
var _built_faces: Dictionary = {}

## The split play button that fills the strip's play slot: one face for the run this project chose,
## one narrow dropdown for all six. Kept so the dock and the suite can reach the face and its menu.
var _play_button: EventSheetPlayButton = EventSheetPlayButton.new()


func init(dock: Control) -> void:
	_dock = dock


## Sets every word-following menu item to the word the Words page says today.
func relabel_words() -> void:
	for entry: Variant in _word_menu_items:
		var row: Array = entry as Array
		var popup: PopupMenu = row[0] as PopupMenu
		if popup == null or not is_instance_valid(popup):
			continue
		var index: int = popup.get_item_index(int(row[1]))
		if index < 0:
			continue
		match str(row[2]):
			"section":
				popup.set_item_text(index, EventSheetWords.word("section_block"))
			"shared":
				popup.set_item_text(index, EventSheetWords.shared_sheet_menu_label())
			"manage":
				popup.set_item_text(index, EventSheetWords.manage_shared_label())
			"extract":
				popup.set_item_text(index, EventSheetWords.extract_shared_label())


## Builds the toolbar + menu bar and adds it as the FIRST child of `root` (the workspace
## VBox), exactly where the dock used to inline this. Assigns _toolbar/_view_popup/
## _quick_add_edit back onto the dock during the build, before any reader runs.
func build(root: Node) -> void:
	var _toolbar: HFlowContainer = HFlowContainer.new()
	_toolbar.name = "EventSheetToolbar"
	_toolbar.add_theme_constant_override("h_separation", 4)
	_dock._toolbar = _toolbar
	_toolbar_ref = _toolbar
	# The strip hears every theme it is given (entering the editor, a live switch) and keeps its words
	# readable after the change has reached its buttons.
	_toolbar.theme_changed.connect(_queue_strip_ink)
	root.add_child(_toolbar)

	# ── THE STRIP AT REST ──────────────────────────────────────────────────────────────────────
	# One cascading Menu, three icons, the play button, Quick add, and a chevron. Every command the
	# strip used to front is still here - it moved into the Menu, and the chevron brings the whole
	# strip back. Nothing was removed: every retired control keeps its key and its in-sheet door.
	#
	# ☰ Menu ▾ - Sheet, Add, Edit, View and Tools as cascading submenus of ONE button. Each carries
	# the name, the items in their order, the ids and the handlers the MenuButton it replaces
	# carried, so every item id, handler, dynamic submenu and printed key answers untouched - held
	# item by item by the suite rather than claimed here.
	var menu_button: MenuButton = MenuButton.new()
	menu_button.name = "EventSheetMenu"
	menu_button.text = "☰ Menu"
	# The hover names the groups the button actually opens. It said "four groups" and left Add out,
	# because Add joined the cascade after this line was written - so a reader hovering the one
	# button on the strip was told about a menu that is not the one underneath it. The suite derives
	# the list from this popup's own submenus, so the next group to join fails that check by name.
	menu_button.tooltip_text = "Every command in the editor, in five groups: Sheet, Add, Edit, View and Tools."
	menu_button.flat = false
	# The words it was built with, kept on the label meta like every other strip button, so a pulse
	# that names "Menu" still finds it while the Text labels layout has it reading "Sheet".
	menu_button.set_meta(LABEL_META_KEY, menu_button.text)
	_menu_button = menu_button
	# TAB REACHES IT. A MenuButton defaults to FOCUS_ACCESSIBILITY, which means the focus ring skips
	# it entirely - so the one button holding the whole command tree could only be reached with a
	# mouse or through the Ctrl+P palette. Enter opens the cascade from the keyboard once it can be
	# focused, because that is what a focused MenuButton already does with ui_accept.
	menu_button.focus_mode = Control.FOCUS_ALL
	var menu_popup: PopupMenu = menu_button.get_popup()
	_toolbar.add_child(menu_button)
	_add_toolbar_separator(_toolbar)
	_sheet_separator = _toolbar.get_child(_toolbar.get_child_count() - 1) as Control
	_sheet_separator.name = "EventSheetSheetSeparator"

	# Sheet ▸ - file lifecycle + identity (low frequency, one menu).
	var sheet_popup: PopupMenu = PopupMenu.new()
	sheet_popup.name = "EventSheetSheetMenu"
	menu_popup.add_child(sheet_popup)
	menu_popup.add_submenu_node_item("Sheet", sheet_popup, 0)
	sheet_popup.add_item("New…", 0)
	sheet_popup.add_item("Open…", 1)
	sheet_popup.add_item("Save", 2)
	sheet_popup.add_item("Save As…", 3)
	sheet_popup.add_separator()
	sheet_popup.add_item("Export GDScript…", 7)
	sheet_popup.set_item_tooltip(
		sheet_popup.get_item_index(7),
		"Write this sheet's plain, standalone GDScript to a file you own. No plugin dependency - proof you can leave the addon anytime."
	)
	sheet_popup.add_item("Import event sheet…", 18)
	sheet_popup.set_item_tooltip(
		sheet_popup.get_item_index(18),
		"Bring a sheet over from another event-sheet editor. Pick the project it saved or one exported sheet, say which node each object became, and see exactly what came across - every row the vocabulary knows becomes the row that says the same thing, and every row it does not arrives switched off with its own words beside it. Nothing is written until you choose Save as…"
	)
	sheet_popup.add_item("Save as Text…", 16)
	sheet_popup.set_item_tooltip(
		sheet_popup.get_item_index(16),
		"Write the whole sheet as a plain listing in its own words - \"+ \" for a condition, \"-> \" for an action, indented by sub-event, event numbers on - ready to paste into an issue, a design doc or a chat."
	)
	# The two doors the head bar's name card offers, here as well for a reader who looks in the menu.
	sheet_popup.add_item(EventSheetL10n.translate("Open in Script Editor"), 24)
	sheet_popup.set_item_tooltip(sheet_popup.get_item_index(24), EventSheetL10n.translate(
		"The same file in Godot's own script editor. Changes made there show here when you come back."))
	sheet_popup.add_item(EventSheetL10n.translate("Show in FileSystem"), 25)
	sheet_popup.set_item_tooltip(sheet_popup.get_item_index(25), EventSheetL10n.translate(
		"Selects this sheet's file in Godot's FileSystem dock."))
	sheet_popup.add_separator()
	sheet_popup.add_item("Sheet Type…", 4)
	# A shared sheet is a script whose whole job is to be included. The wiring question
	# ("as a base class" / "as a helper") is asked ONCE, when the shared sheet is made, and never
	# again per includer.
	sheet_popup.add_item("New shared sheet…", 19)
	sheet_popup.set_item_tooltip(
		sheet_popup.get_item_index(19),
		"Write events once and include them in many scripts. You choose here how it is wired: as a base class (the including script extends it) or as a helper (the including script keeps one of it and forwards its triggers to it)."
	)
	sheet_popup.add_item("Manage Includes…", 8)
	_word_menu_items.append([sheet_popup, 8, "manage"])
	sheet_popup.add_item("Custom Actions…", 5)
	# Making your own behaviour: a form, then the list of what it offers.
	sheet_popup.add_item(EventSheetL10n.translate("New behaviour…"), 9)
	sheet_popup.set_item_tooltip(sheet_popup.get_item_index(9), EventSheetL10n.translate(
		"Make a behaviour of your own: a child node that adds properties, actions, conditions and triggers to the object it is added to."))
	sheet_popup.add_item(EventSheetL10n.translate("Behaviour library…"), 26)
	sheet_popup.set_item_tooltip(sheet_popup.get_item_index(26), EventSheetL10n.translate(
		"The behaviours this plugin carries that the project does not hold yet. Add one to the project, then add it to a node with Add Child Node."))
	sheet_popup.add_item("New Editor Tool…", 12)
	sheet_popup.set_item_tooltip(
		sheet_popup.get_item_index(12),
		"Start an editor-side tool sheet: its events run INSIDE the editor (script editor > File > Run), never in the game - batch renames, scene checks, one-click chores."
	)
	sheet_popup.add_item(EventSheetL10n.translate("New inspector look…"), 27)
	sheet_popup.set_item_tooltip(sheet_popup.get_item_index(27), EventSheetL10n.translate(
		"Make a look of your own: a small script that draws one property in Godot's Inspector. It starts as a plain field that shows the value, and opens as a sheet."))
	sheet_popup.add_item("New Data Table…", 13)
	sheet_popup.set_item_tooltip(
		sheet_popup.get_item_index(13),
		"A list of entries you fill in like a spreadsheet - loot, waves, dialogue lines, shop items - saved as a Custom Resource script and a .tres any sheet can read."
	)
	sheet_popup.add_item("This sheet in other sheets…", 10)
	sheet_popup.set_item_tooltip(
		sheet_popup.get_item_index(10),
		"Let every sheet use the functions of this sheet that are ticked \"Other sheets can use this\": they join every picker, aimed at the node named $%s." % "<ClassName>"
	)
	sheet_popup.add_item("Inspector Designer…", 11)
	sheet_popup.set_item_tooltip(
		sheet_popup.get_item_index(11),
		"See the WHOLE sheet's Inspector as one live view - every exported variable with its decor, grouping, and widget, exactly as Godot will show it."
	)
	sheet_popup.add_item("Export Addon…", 6)
	sheet_popup.add_item("Publish New Version…", 14)
	sheet_popup.set_item_tooltip(sheet_popup.get_item_index(14), "Bump this pack's @ace_version (patch/minor/major) with a one-line change note recorded in its class docs - backed up first, republished on the spot.")
	sheet_popup.add_separator()
	sheet_popup.add_item("Name Raw Calls…", 15)
	sheet_popup.set_item_tooltip(sheet_popup.get_item_index(15), "Sweep this sheet for raw one-call code rows and name each one that matches an action you already have - engine classes, your own scripts, installed packs. Each conversion is kept only when it compiles to the exact same line; anything ambiguous is left alone.")
	sheet_popup.add_item(EventSheetL10n.translate("Tidy This Script…"), 28)
	sheet_popup.set_item_tooltip(sheet_popup.get_item_index(28), EventSheetL10n.translate(
		"Write this script the way the editor writes it today: a guard around a plain number as the number, the annotation words as one-hash comments. Every line that would change is listed first, and nothing is written until you press Apply."))
	sheet_popup.add_separator()
	# The Start page. It opens by itself when the workspace has nothing in it; this is how a
	# reader gets back to it afterwards.
	sheet_popup.add_item("Start page", 17)
	sheet_popup.set_item_tooltip(sheet_popup.get_item_index(17),
		"Templates by genre, what you had open last, and the tutorials - on one page.")
	sheet_popup.id_pressed.connect(func(id: int) -> void:
		match id:
			17: _dock._open_start_page()
			24: _dock._head_actions.handle("open_script_editor")
			25: _dock._head_actions.handle("show_in_filesystem")
			0: _dock._open_template_menu()
			1: _dock._on_open_requested()
			2: _dock._sheet_io._on_save_requested()
			3: _dock._sheet_io._on_save_as_requested()
			4: _dock._open_sheet_type_dialog()
			5: _dock._providers_glue.on_manage_ace_providers_requested()
			6: _dock._export_pack._export_addon_pack()
			14: _dock._providers_glue.open_publish_version_dialog()
			15: _dock._raw_call_namer.run()
			28: _dock.open_tidy_dialog()
			7: _dock._sheet_io._export_gdscript_requested()
			8: _dock._open_include_manager()
			9: _dock._new_addon_panel.open()
			26: _dock.open_behaviour_library()
			10: _dock._providers_glue.share_verbs_with_project()
			11: _dock._open_inspector_designer()
			12: _dock._starter.open_tool_window()
			13: _dock._new_resource_wizard.open()
			27: _dock.open_new_inspector_look()
			18: _dock._import_sheet_wizard.open()
			16: _dock._sheet_io._save_sheet_as_text_requested()
			19: _dock._shared_sheets.open_new_shared_sheet()
	)
	# THE MENU TEACHES ITS KEYS. Every entry in this group that has a binding in the ONE shortcut
	# table prints it, through the same hint_key seam the right-click menus and the Add menu use - a
	# hint only, never a second listener, because the keys are already routed in the viewport. An
	# entry with no binding (New…, Export GDScript…, the wizards) simply says what it does.
	for keyed: Variant in [[1, "open"], [2, "save"], [3, "save_as"]]:
		var sheet_keyed: Array = keyed
		EventSheetContextMenus.hint_key(sheet_popup, int(sheet_keyed[0]),
			EventSheetShortcuts.binding_for(str(sheet_keyed[1])))
	# ── THE ICON STRIP ─────────────────────────────────────────────────────────────────────────
	# Save, Undo, Redo, as icon-only buttons wearing the editor's own icons. Every tooltip prints its
	# key from the ONE shortcut table, so a rebound key shows its new binding here without an edit.
	# Undo and Redo are new controls, not new powers: both gestures already existed on their keys and
	# on the Edit menu, and both call the dock's undo funnel, exactly as those do.
	#
	# Godot 4.7 ships Save and Redo but NO Undo, so the strip read "[save icon] Undo [redo icon]"
	# until the icon seam started deriving the missing arrow from its twin. Undo and Redo also name
	# the glyph they wear where there is no editor theme to ask at all; Save does not, because its
	# icon is one the editor has always carried and its word is the one every reader knows.
	var save_button: Button = _add_toolbar_button(_toolbar, "Save", _dock._sheet_io._on_save_requested,
		_with_key("Save the sheet - compile-on-save keeps its generated script fresh.", "save"),
		"Save", true)
	save_button.name = "EventSheetSaveButton"
	_save_button = save_button
	_undo_button = _add_toolbar_button(_toolbar, "Undo", _dock._on_undo_requested,
		_with_key("Undo the last edit to this sheet.", "undo"), "Undo", true, "↶")
	_undo_button.name = "EventSheetUndoButton"
	_redo_button = _add_toolbar_button(_toolbar, "Redo", _dock._on_redo_requested,
		_with_key("Redo the edit you just undid.", "redo"), "Redo", true, "↷")
	_redo_button.name = "EventSheetRedoButton"
	# ── THE PLAY BUTTON ────────────────────────────────────────────────────────────────────────
	# Godot has no split button, so the resting play control is a face Button beside a narrow
	# MenuButton inside one PanelContainer - two adjacent controls reading as one. The slot is a
	# plain box in the strip's resting order, filled by the play button itself, so the strip's order
	# never has to be rearranged to make room for it.
	var play_slot: HBoxContainer = HBoxContainer.new()
	play_slot.name = "EventSheetPlaySlot"
	play_slot.add_theme_constant_override("separation", 0)
	_toolbar.add_child(play_slot)
	_play_slot = play_slot
	_play_button.build(play_slot, _dock)
	# And the same four ways to play, as the plain buttons they have always been, for the expanded
	# strip. They are one table with the play button's dropdown - the same words, the same order and
	# the same handlers - and every one of them is adopted by the run controls, so a running game
	# relabels each of them wherever it is shown.
	for run_entry: Variant in EventSheetRunControls.BUTTONS:
		var run: Array = run_entry
		var run_id: String = str(run[0])
		_dock._run_controls.adopt(run_id, _add_toolbar_button(_toolbar,
			str(run[1]), func() -> void: _dock._run_controls.activate(run_id),
			EventSheetRunControls.tooltip_for(run_id), str(run[3])))
	_dock._run_controls.refresh()
	# And the watch that keeps those labels honest. A game can start and stop without this dock
	# hearing about it - closed from its own window, or played and stopped from Godot's own play bar
	# - and the face is the strip's one primary control, so it must never be the last to know. The
	# timer lives on the DOCK, never on the toolbar: the strip's children are a pinned list, and a
	# Timer among them is not a control anybody meant to put there.
	_dock._run_controls.watch(_dock)
	_add_toolbar_separator(_toolbar)
	_add_separator = _toolbar.get_child(_toolbar.get_child_count() - 1) as Control
	_add_separator.name = "EventSheetAddSeparator"
	# The core reflexes stay one click (E / C / A on the keyboard).
	_add_event_button = _add_toolbar_button(_toolbar, "Add Event", _dock._ui_builder.later("_add_rows", "on_add_event_requested"), "Add an event (E).", "Add")
	_add_condition_button = _add_toolbar_button(_toolbar, "Add Condition", _dock._ui_builder.later("_add_rows", "on_add_condition_requested"), "Add a condition to the selected event (C).", "MemberConstant")
	_add_action_button = _add_toolbar_button(_toolbar, "Add Action", _dock._ui_builder.later("_add_rows", "on_add_action_requested"), "Add an action to the selected event (A).", "MemberMethod")
	# Kept as a reference: Simple Mode hides this deliberate drop-to-code surface entirely.
	_dock._add_code_button = _add_toolbar_button(_toolbar, "Add Code", _dock._on_add_gdscript_action_requested, "Add a script block to the selected event - the deliberate 'drop to code' escape hatch. Opens the code editor immediately.", "Script")
	# Add ▸ - the whole authoring vocabulary, as a cascading submenu of the one Menu rather than as a
	# MenuButton of its own. The four Add buttons above are still here, one chevron away, and the
	# canvas carries its own "Add event" / "+ Add…" corner links; the strip stopped competing with
	# them. Every item id is exactly the one it always had - ADD a number, never renumber - because
	# the command palette, the shortcut dispatch and the suite all address these items by id.
	#
	# THE MENU TEACHES THE KEYS. The five reflexes lead it, each with its key printed from the ONE
	# shortcut table (never typed out here, so a rebind shows through), and so do the three items
	# further down that have one.
	var add_popup: PopupMenu = PopupMenu.new()
	add_popup.name = "EventSheetAddMenu"
	menu_popup.add_child(add_popup)
	menu_popup.add_submenu_node_item("Add", add_popup, 6)
	add_popup.add_item("Event", 12)
	add_popup.add_item("Condition", 13)
	add_popup.add_item("Action", 14)
	add_popup.add_item("Group", 15)
	_word_menu_items.append([add_popup, 15, "section"])
	add_popup.add_item("Comment", 16)
	add_popup.add_separator()
	add_popup.add_item("Signal Event…", 0)
	# The sheet's own members are the plain variables of the object the file is; a GLOBAL is
	# one value the whole project shares, and lives on an autoload. Two different things, so two
	# items, each named the thing it makes.
	add_popup.add_item("Variable…", 1)
	add_popup.add_item("Local Variable…", 2)
	add_popup.add_item("Global Variable…", 8)
	# A tool's verbs (Bake, Clear) are buttons in the Inspector: label, editor icon, the function it
	# runs and the group it sits in, asked in one small question.
	add_popup.add_item("Inspector Button…", 17)
	# Declare ▸ - every way to give something a NAME, gathered in one place: what the sheet
	# remembers (Variable, Constant, Collection), reaches (Node reference), uses (Resource),
	# announces (Signal), and the named values a thing can take (Enum). Each entry opens the
	# same dialog its scattered sibling opens - one place to find them, not a second flow.
	# Wired the explicit way (a named child PopupMenu plus add_submenu_item with its own id) -
	# never an id-less add_submenu_item.
	var declare_menu: PopupMenu = PopupMenu.new()
	declare_menu.name = "EventSheetDeclareMenu"
	declare_menu.add_item("Variable…", 0)
	declare_menu.set_item_tooltip(declare_menu.get_item_index(0), "A value the object remembers - the Add variable dialog, scope pickable inside.")
	declare_menu.add_item("Constant…", 1)
	declare_menu.set_item_tooltip(declare_menu.get_item_index(1), "A named value that never changes - reads \"Always NAME = value\" and compiles to a const.")
	declare_menu.add_item("Node reference…", 2)
	declare_menu.set_item_tooltip(declare_menu.get_item_index(2), "A handle on a node of the scene - compiles to an @onready var holding the node.")
	declare_menu.add_item("Resource…", 3)
	declare_menu.set_item_tooltip(declare_menu.get_item_index(3), "A file this sheet uses - a scene, sound, texture - preloaded under a constant name.")
	declare_menu.add_item("Enum…", 4)
	declare_menu.set_item_tooltip(declare_menu.get_item_index(4), "The named values a thing can take - compiles before variables, usable as a type.")
	declare_menu.add_item("Signal…", 5)
	declare_menu.set_item_tooltip(declare_menu.get_item_index(5), "An announcement other objects can hear - appears in the On/Emit Signal pickers.")
	declare_menu.add_item("Collection…", 6)
	declare_menu.set_item_tooltip(declare_menu.get_item_index(6), "A list or table of values - the Add variable dialog opened on the List type, items editable as a grid.")
	declare_menu.id_pressed.connect(func(id: int) -> void:
		match id:
			0: _dock._on_add_global_variable_requested()
			1: _dock._add_rows.on_declare_constant_requested()
			2: _dock._add_rows.on_declare_node_reference_requested()
			3: _dock._open_custom_block_add("preload")
			4: _dock._add_rows.on_declare_enum_requested()
			5: _dock._add_rows.on_declare_signal_requested()
			6: _dock._add_rows.on_declare_collection_requested()
	)
	add_popup.add_child(declare_menu)
	add_popup.add_submenu_item("Declare", "EventSheetDeclareMenu", 11)
	add_popup.add_item("Function…", 3)
	# The other half of the shared-sheet gesture. How it is wired was decided by the shared
	# sheet itself, so this asks nothing: pick the sheet, and the rows that wire it are written.
	add_popup.add_item("Include sheet…", 10)
	_word_menu_items.append([add_popup, 10, "shared"])
	add_popup.add_separator()
	# The three event-shape commands, on the Add menu as well as the right-click menu: the sheet
	# reads Or blocks, blank sub-events and Else, so all three must be typeable in the same words.
	add_popup.add_item("Add blank sub-event", 5)
	add_popup.add_item("Make 'Or' block", 6)
	add_popup.add_item("Add 'Else'", 7)
	add_popup.add_separator()
	# The shapes a game is made of, as events. The patterns the sheet can READ it can also
	# WRITE, from the same fixtures: the list is the Manual's Common Game Patterns page, which draws
	# each one as a real picture of its rows with an Insert that lands them in this sheet - most
	# common first, so the ten a beginner wants are the ten they see.
	add_popup.add_item("Pattern…", 9)
	add_popup.set_item_tooltip(add_popup.get_item_index(9), "Insert a whole pattern - a cooldown, a wait sequence, a state machine - as events, picked from a page that draws each one.")
	add_popup.add_separator()
	add_popup.add_item("Code (GDScript) on Selected Event", 4)
	# Custom Block API kinds (preloads, region markers, registered pack kinds): one item per
	# registered kind, ids offset by 100 so the fixed ids above never collide. Each item remembers the
	# kind it was made for and the menu brings the list up to date every time it opens, so a kind
	# registered later neither moves another kind's item nor waits for a restart.
	add_popup.add_separator()
	fill_block_kind_items(add_popup)
	add_popup.about_to_popup.connect(func() -> void: fill_block_kind_items(add_popup))
	add_popup.id_pressed.connect(func(id: int) -> void:
		if id >= 100:
			var picked: String = str(add_popup.get_item_metadata(add_popup.get_item_index(id)))
			if not picked.is_empty():
				_dock._open_custom_block_add(picked)
			return
		match id:
			0: _dock._add_rows.on_add_signal_event_requested()
			1: _dock._on_add_global_variable_requested()
			2: _dock._variables._on_add_local_variable_requested()
			3: _dock._open_function_dialog()
			4: _dock._on_add_gdscript_action_requested()
			5: _dock._on_add_blank_subevent_key()
			6: _dock._make_or_block_from_selection()
			7: _dock._make_else_from_selection()
			8: _dock._on_add_project_global_requested()
			9: load(PATTERN_MANUAL_PATH).open_page("")
			10: _dock._shared_sheets.open_include_sheet()
			12: _dock._add_rows.on_add_event_requested()
			13: _dock._add_rows.on_add_condition_requested()
			14: _dock._add_rows.on_add_action_requested()
			15: _dock._add_rows.on_add_group_requested()
			16: _dock._add_rows.on_add_comment_requested()
			17: _dock._variable_gestures.prompt_inspector_button()
	)
	# Every key on this menu, printed from EventSheetShortcuts through the ONE seam that puts a key
	# on a menu item. A hint only: the keys are already routed in the viewport's own key handling,
	# and a second listener on a hidden popup would run the gesture twice.
	for keyed: Variant in [[12, "add_event"], [13, "add_condition"], [14, "add_action"],
			[15, "add_group"], [16, "add_comment"], [8, "add_variable"], [3, "add_function"],
			[5, "add_blank_subevent"]]:
		var keyed_entry: Array = keyed
		EventSheetContextMenus.hint_key(add_popup, int(keyed_entry[0]),
			EventSheetShortcuts.binding_for(str(keyed_entry[1])))
	# Kept as a reference so Simple Mode can gate the code item (id 4) live.
	_dock._add_menu_popup = add_popup
	# Edit ▸ - clipboard + history (all on shortcuts too).
	var edit_popup: PopupMenu = PopupMenu.new()
	edit_popup.name = "EventSheetEditMenu"
	menu_popup.add_child(edit_popup)
	menu_popup.add_submenu_node_item("Edit", edit_popup, 1)
	edit_popup.add_item("Copy", 0)
	edit_popup.add_item("Paste", 1)
	edit_popup.add_separator()
	edit_popup.add_item("Undo", 2)
	edit_popup.add_item("Redo", 3)
	edit_popup.add_separator()
	edit_popup.add_item("Extract Selection to Include…", 4)
	_word_menu_items.append([edit_popup, 4, "extract"])
	edit_popup.add_item("Find References…", 5)
	edit_popup.add_separator()
	edit_popup.add_item("Generate from Description (AI)…", 6)
	edit_popup.id_pressed.connect(func(id: int) -> void:
		match id:
			0: _dock._on_copy_requested()
			1: _dock._on_paste_requested()
			2: _dock._on_undo_requested()
			3: _dock._on_redo_requested()
			4: _dock._extract_to_include_requested()
			5: _dock._find_refs.open()
			6: _dock._open_ai_generate()
	)
	# The four gestures on this menu that have keys print them from the same table.
	for keyed: Variant in [[0, "copy"], [1, "paste"], [2, "undo"], [3, "redo"]]:
		var edit_keyed: Array = keyed
		EventSheetContextMenus.hint_key(edit_popup, int(edit_keyed[0]),
			EventSheetShortcuts.binding_for(str(edit_keyed[1])))
	# View ▸ - panels, multi-view, zoom and theming.
	var view_popup: PopupMenu = PopupMenu.new()
	view_popup.name = "EventSheetViewMenu"
	menu_popup.add_child(view_popup)
	menu_popup.add_submenu_node_item("View", view_popup, 2)
	_dock._view_popup = view_popup
	_view_popup_ref = view_popup
	view_popup.add_check_item("Simple Mode (beginner-friendly)", 11)
	view_popup.set_item_checked(view_popup.get_item_index(11), _dock._simple_mode)
	view_popup.add_separator()
	view_popup.add_item("GDScript Panel (toggle)", 0)
	view_popup.add_check_item("Add toolbar", _dock.ADD_TOOLBAR_VIEW_ID)
	view_popup.set_item_tooltip(view_popup.get_item_index(_dock.ADD_TOOLBAR_VIEW_ID),
		"The eight ways to add something, as buttons above the canvas, each naming its key on hover. On in Simple mode.")
	view_popup.id_pressed.connect(func(id: int) -> void:
		if id == _dock.ADD_TOOLBAR_VIEW_ID:
			_dock._toggle_add_toolbar())
	# Panels: the side panel's tabs, said in words. The tab the open panel shows is ticked; choosing
	# another opens the panel on it, and choosing the ticked one closes the panel - the two gestures
	# the tab strip and the button on the rail already offer. Refilled each time View opens, because
	# which tabs are on offer follows the open sheet. Explicit child-popup wiring with its own id,
	# never an id-less add_submenu_item.
	var panels_menu: PopupMenu = PopupMenu.new()
	panels_menu.name = "EventSheetPanelsMenu"
	view_popup.add_child(panels_menu)
	view_popup.add_submenu_item(EventSheetL10n.translate("Panels"), "EventSheetPanelsMenu", PANELS_VIEW_ID)
	view_popup.set_item_tooltip(view_popup.get_item_index(PANELS_VIEW_ID), EventSheetL10n.translate(
		"The side panel's tabs. Choosing one opens the side panel on it; choosing the ticked one closes the side panel."))
	panels_menu.id_pressed.connect(func(panel_index: int) -> void:
		var ids: PackedStringArray = EventSheetRailPanels.panel_ids()
		if panel_index < 0 or panel_index >= ids.size() or _dock._rail_panels == null:
			return
		_dock._rail_panels.set_panel_tucked(ids[panel_index],
			not _dock._rail_panels.is_panel_tucked(ids[panel_index])))
	view_popup.about_to_popup.connect(func() -> void:
		_fill_panels_menu(panels_menu)
		_refresh_side_rail_tick(view_popup))
	# The whole side panel, open or closed to its rail: the rail button's gesture said in words.
	view_popup.add_check_item(EventSheetL10n.translate("Side Rail"), SIDE_RAIL_VIEW_ID)
	view_popup.set_item_tooltip(view_popup.get_item_index(SIDE_RAIL_VIEW_ID), EventSheetL10n.translate(
		"The side panel beside the sheet, with its Objects and Functions tabs. Unticked, it rests as a thin rail and the sheet takes the width."))
	view_popup.id_pressed.connect(func(id: int) -> void:
		if id == SIDE_RAIL_VIEW_ID and _dock._rail_panels != null:
			_dock._rail_panels.set_rail_tucked(_dock._rail_panels.is_rail_shown()))
	# The Manual as a dock beside the sheet, following the selection. The dock is registered at
	# boot but closed until a reader asks for it; this is where they ask.
	view_popup.add_check_item(EventSheetL10n.translate("Manual beside the sheet"), MANUAL_BESIDE_VIEW_ID)
	view_popup.set_item_tooltip(view_popup.get_item_index(MANUAL_BESIDE_VIEW_ID), EventSheetL10n.translate(
		"Shows the Manual as a dock next to the sheet. Its page follows what you select, and every way into the Manual opens the page there instead of in a window."))
	view_popup.about_to_popup.connect(func() -> void:
		view_popup.set_item_checked(view_popup.get_item_index(MANUAL_BESIDE_VIEW_ID),
			bool(load(_dock.DOC_DOCK_PATH).is_shown_beside())))
	view_popup.id_pressed.connect(func(id: int) -> void:
		if id == MANUAL_BESIDE_VIEW_ID:
			_dock.toggle_manual_beside())
	# Sheet display ▸ - how the rows are drawn: the marks, the margin, the density and the reading
	# lenses. One submenu, because twenty ticks on View itself ran the menu off a 1080p window. Each
	# item keeps its id and answers through View's handler below.
	var display_menu: PopupMenu = PopupMenu.new()
	display_menu.name = "EventSheetSheetDisplayMenu"
	view_popup.add_child(display_menu)
	view_popup.add_submenu_item(EventSheetL10n.translate("Sheet display"), "EventSheetSheetDisplayMenu", SHEET_DISPLAY_VIEW_ID)
	view_popup.set_item_tooltip(view_popup.get_item_index(SHEET_DISPLAY_VIEW_ID), EventSheetL10n.translate(
		"How the rows are drawn: add-event rows, icons, event numbers, hit counts and costs, glyphs and badges, density, names and patterns, the minimap."))
	display_menu.add_check_item("Add-Event Rows", 9)
	display_menu.set_item_checked(display_menu.get_item_index(9), true)
	display_menu.add_check_item("Object Icons", 15)
	display_menu.set_item_checked(display_menu.get_item_index(15), true)
	display_menu.add_check_item(EventSheetL10n.translate("Trigger Icons"), TRIGGER_ICONS_VIEW_ID)
	display_menu.set_item_checked(display_menu.get_item_index(TRIGGER_ICONS_VIEW_ID), _dock._trigger_icons_enabled())
	display_menu.set_item_tooltip(display_menu.get_item_index(TRIGGER_ICONS_VIEW_ID), EventSheetL10n.translate(
		"A small mark beside each event's number that says how it is started: once when ready, every tick, every physics tick, on input or on a signal. Hover one to read it. Off keeps the margin quiet."))
	display_menu.add_check_item(EventSheetL10n.translate("Add Links On Hover"), HOVER_ADD_LINKS_VIEW_ID)
	display_menu.set_item_checked(display_menu.get_item_index(HOVER_ADD_LINKS_VIEW_ID), _dock._hover_add_links_enabled())
	display_menu.set_item_tooltip(display_menu.get_item_index(HOVER_ADD_LINKS_VIEW_ID), EventSheetL10n.translate(
		"Add condition and Add action appear as links under the lanes of the event under the pointer, of the selected event and under an empty lane. Click one to pick what to add. Off draws them as pills in the same places."))
	display_menu.add_check_item(EventSheetL10n.translate("Value Glyphs"), VALUE_GLYPHS_VIEW_ID)
	display_menu.set_item_checked(display_menu.get_item_index(VALUE_GLYPHS_VIEW_ID), _dock._value_glyphs_enabled())
	display_menu.set_item_tooltip(display_menu.get_item_index(VALUE_GLYPHS_VIEW_ID), EventSheetL10n.translate(
		"Variable rows draw their value the way the Inspector does: a tick box for true or false, X and Y fields for a vector, a chip for a scene or resource. The type wears its colour and the ## note leans into italics. The words stay the same."))
	display_menu.add_check_item(EventSheetL10n.translate("Variable Badges"), VARIABLE_BADGES_VIEW_ID)
	display_menu.set_item_checked(display_menu.get_item_index(VARIABLE_BADGES_VIEW_ID), _dock._variable_badges_enabled())
	display_menu.set_item_tooltip(display_menu.get_item_index(VARIABLE_BADGES_VIEW_ID), EventSheetL10n.translate(
		"Small icon tiles at a variable row's right: shown in the Inspector, kept in a range, has a tooltip, kept by the Save System. Hover one to read it. Off keeps the one Inspector mark beside the name."))
	display_menu.add_check_item(EventSheetL10n.translate("Included Variables"), INCLUDED_VARIABLES_VIEW_ID)
	display_menu.set_item_checked(display_menu.get_item_index(INCLUDED_VARIABLES_VIEW_ID), _dock._included_variables_enabled())
	display_menu.set_item_tooltip(display_menu.get_item_index(INCLUDED_VARIABLES_VIEW_ID), EventSheetL10n.translate(
		"Under each Shared sheet line, the variables the included sheet brings with it, read-only and named by where they come from. Click one to open that sheet. Off keeps the lines alone."))
	display_menu.add_check_item("Event Numbers", 16)
	display_menu.set_item_checked(display_menu.get_item_index(16), true)
	display_menu.add_check_item("Aligned Object Columns", 18)
	display_menu.set_item_checked(display_menu.get_item_index(18), _dock._object_columns_aligned())
	display_menu.add_item(EventSheetL10n.translate("Reset Lane Split"), RESET_LANE_SPLIT_VIEW_ID)
	display_menu.set_item_tooltip(display_menu.get_item_index(RESET_LANE_SPLIT_VIEW_ID), EventSheetL10n.translate(
		"Put the conditions/actions boundary back where the theme has it. The boundary is dragged from the grabber in the Conditions | Actions band above the sheet."))
	display_menu.add_check_item("Compact Rows", 19)
	display_menu.set_item_checked(display_menu.get_item_index(19), _dock._compact_rows_enabled())
	display_menu.set_item_tooltip(display_menu.get_item_index(19), "Tighter rows - more events on screen with the same text size. Off = the comfortable default.")
	display_menu.add_check_item("Humanized Names", 20)
	display_menu.set_item_checked(display_menu.get_item_index(20), _dock._humanized_names_enabled())
	display_menu.set_item_tooltip(display_menu.get_item_index(20), "Read variable names as words: \"_coyote_timer\" becomes \"coyote timer\", and an exported knob reads with its Inspector name (\"Coyote Time\"). The raw name is always on hover. On by default while reading a sheet, off while authoring one.")
	display_menu.add_check_item("Familiar Words", 21)
	display_menu.set_item_checked(display_menu.get_item_index(21), _dock._familiar_words_enabled())
	display_menu.set_item_tooltip(display_menu.get_item_index(21), "Read the few Godot nouns other event-sheet editors name differently in the familiar word: a scene is a layout, pausing is time scale 0, a CanvasLayer is a layer, process is every tick. The Godot word stays on hover. Off by default: the sheet reads in Godot's words.")
	display_menu.add_check_item("Patterns", 27)
	display_menu.set_item_checked(display_menu.get_item_index(27), _dock._patterns_lens_enabled())
	display_menu.set_item_tooltip(display_menu.get_item_index(27), "Name the shape an event is when a reading recognised one - a cooldown, an object pool, a wait sequence - with a marker chip whose hover shows the lines that were the evidence. On by default; off shows every event as its own plain sentences.")
	# Id 46, NOT 27: 27 is the Patterns lens four lines up. Sharing it left this item dead (a match
	# takes its first arm) and wrote this tick and this tooltip onto Patterns instead.
	display_menu.add_check_item("Minimap", 46)
	display_menu.set_item_checked(display_menu.get_item_index(46), _dock._minimap_enabled())
	display_menu.set_item_tooltip(display_menu.get_item_index(46), "A picture of the whole sheet down the right edge: one bar per event tinted by what it is, the part you are looking at as a box you can drag, and your bookmarks in the margin. On by default once a sheet passes 200 events.")
	view_popup.add_item("Outline…", 17)
	view_popup.set_item_tooltip(view_popup.get_item_index(17), "Jump tree of the sheet's groups, regions, and published functions.")
	view_popup.add_item("Sheet Map…", 28)
	view_popup.set_item_tooltip(view_popup.get_item_index(28), "Which sheets, scenes and globals call, signal and include which - the shape of the project's logic on one page.")
	view_popup.set_item_tooltip(view_popup.get_item_index(29), "Every edit you have made to this sheet, in the sheet's own words. Click one to undo or redo back to it.")
	view_popup.add_item("Ask…", 42)
	view_popup.set_item_tooltip(view_popup.get_item_index(42), "Say what you want to happen and read back proposed events. Off until you turn it on in Project Settings; nothing is sent until you press Ask, and nothing is added until you say so.")
	view_popup.add_separator()
	view_popup.add_check_item("Reduced Motion", 43)
	view_popup.set_item_checked(view_popup.get_item_index(43), EventSheetAccessibility.reduced_motion())
	view_popup.set_item_tooltip(view_popup.get_item_index(43), "No pulses and no fades anywhere in the editor. Everything still says what it said - it just says it at once.")
	view_popup.add_item("Speak This Row", 44)
	view_popup.set_item_tooltip(view_popup.get_item_index(44), "Read the selected row's sentence aloud - the same words the row is drawn with.")
	view_popup.add_separator()
	# Collapsing IS how a long sheet is browsed, so the sweeps live in the menu beside the
	# Outline, not only on their shortcuts.
	var fold_menu: PopupMenu = PopupMenu.new()
	fold_menu.name = "EventSheetCollapseMenu"
	view_popup.add_child(fold_menu)
	view_popup.add_submenu_item(EventSheetL10n.translate("Collapse and expand"), "EventSheetCollapseMenu", COLLAPSE_VIEW_ID)
	fold_menu.add_item("Collapse All", 22)
	fold_menu.set_item_tooltip(fold_menu.get_item_index(22), "Collapse every event and function block down to its own line (Ctrl+Shift+[). A collapsed block keeps a muted one-line summary of what it holds.")
	fold_menu.add_item("Expand All", 23)
	fold_menu.set_item_tooltip(fold_menu.get_item_index(23), "Expand every block again (Ctrl+Shift+]).")
	fold_menu.add_item("Expand To Level 1", 24)
	fold_menu.add_item("Expand To Level 2", 25)
	fold_menu.add_item("Expand To Level 3", 26)
	for level_id: int in [24, 25, 26]:
		fold_menu.set_item_tooltip(fold_menu.get_item_index(level_id),
			"Read the sheet down to this depth: everything shallower stays expanded, everything at this depth or deeper is collapsed. How deep you left a file is remembered for that file.")
	var split_menu: PopupMenu = PopupMenu.new()
	split_menu.name = "EventSheetSplitViewsMenu"
	view_popup.add_child(split_menu)
	view_popup.add_submenu_item(EventSheetL10n.translate("Split views"), "EventSheetSplitViewsMenu", SPLIT_VIEWS_VIEW_ID)
	split_menu.add_item("Split View (toggle)", 1)
	split_menu.add_item("Detached View (toggle)", 2)
	split_menu.add_item("Link Views (toggle)", 3)
	var zoom_menu: PopupMenu = PopupMenu.new()
	zoom_menu.name = "EventSheetZoomMenu"
	view_popup.add_child(zoom_menu)
	view_popup.add_submenu_item(EventSheetL10n.translate("Zoom"), "EventSheetZoomMenu", ZOOM_VIEW_ID)
	zoom_menu.add_item("Zoom In", 4)
	zoom_menu.add_item("Zoom Out", 5)
	zoom_menu.add_item("Reset Zoom", 40)
	zoom_menu.set_item_tooltip(zoom_menu.get_item_index(40), "Back to 100% (Ctrl + 0). The zoom is remembered for every sheet you open, not for one file.")
	view_popup.add_separator()
	# Sheet theme ▸ - the per-sheet theme picker, which used to be an OptionButton on the strip. Same
	# preset list, same per-sheet semantics, ticked on the one this sheet wears. The submenu is
	# refilled every time View opens (the Language idiom), so a theme dropped into the themes folder
	# mid-session is pickable without a restart and the tick follows a theme changed elsewhere.
	# Explicit child-popup wiring with its own id, never an id-less add_submenu_item.
	var sheet_theme_menu: PopupMenu = PopupMenu.new()
	sheet_theme_menu.name = "EventSheetSheetThemeMenu"
	view_popup.add_child(sheet_theme_menu)
	view_popup.add_submenu_item(EventSheetL10n.translate("Sheet theme"), "EventSheetSheetThemeMenu",
		SHEET_THEME_VIEW_ID)
	view_popup.set_item_tooltip(view_popup.get_item_index(SHEET_THEME_VIEW_ID),
		EventSheetL10n.translate("The theme this sheet is drawn with - the bundled presets, plus Match Editor, which derives the sheet's colours from your own editor theme. A sheet saved as a resource carries it; a script sheet keeps the choice in this project, never in the script."))
	_dock._bind_sheet_theme_menu(sheet_theme_menu)
	view_popup.about_to_popup.connect(func() -> void: _dock._populate_sheet_theme_menu())
	view_popup.add_item("Load Theme…", 6)
	view_popup.add_item("Reload Theme", 7)
	view_popup.add_item("Theme Editor…", 8)
	# There is no Language entry: the plugin follows Godot's own Editor Language (Editor Settings >
	# Interface > Editor). The override, for the rare reader who wants another, is the Editor Setting
	# eventsheets/interface/language_override.
	# Preview In Language is the GAME's languages, not the editor's - the editor's own language
	# is Godot's. Kept strictly apart: a French editor must never start rewriting the
	# user's rows. Picking one renders every globe-marked value in that locale AND points Godot's own
	# locale test setting at it, so the next Play speaks it with no debug key to bind.
	var preview_menu: PopupMenu = PopupMenu.new()
	preview_menu.name = "EventSheetPreviewLanguageMenu"
	_dock._preview_language_menu = preview_menu
	view_popup.add_child(preview_menu)
	# Id 30, NOT 20: 20 is Humanized Names, and sharing it put this tooltip on that item.
	view_popup.add_submenu_item("Preview In Language", "EventSheetPreviewLanguageMenu", 30)
	view_popup.set_item_tooltip(view_popup.get_item_index(30), "Read the sheet in one of your GAME's languages while you author it - the rows show the translation instead of tr(\"…\"). Your sheet is not touched, but Godot's Locale > Test setting is set (that is what makes the next Play run in it); pick \"As authored\" to clear it again.")
	view_popup.about_to_popup.connect(func() -> void: _dock._rebuild_preview_language_menu())
	preview_menu.id_pressed.connect(func(preview_id: int) -> void:
		var languages: PackedStringArray = _dock._preview_languages()
		_dock._preview_in_language("" if preview_id <= 0 or preview_id > languages.size() else languages[preview_id - 1]))
	view_popup.add_separator()
	view_popup.add_check_item("MCP Server (AI tools)", 12)
	# The tick is read when the menu opens rather than here: building the toolbar is part of the
	# first open of a sheet, and asking the server file then would compile it for a tick nobody has
	# looked at yet. Read on open, it also follows a marker file changed outside the editor.
	view_popup.about_to_popup.connect(func() -> void:
		view_popup.set_item_checked(view_popup.get_item_index(12), load(MCP_SERVER_PATH).is_enabled()))
	var on_view_id: Callable = func(id: int) -> void:
		match id:
			0: _dock._code_panel_glue.toggle_code_panel()
			1: _dock._multi_view._toggle_split_view()
			2: _dock._toggle_detached_view()
			3: _dock._toggle_linked_views()
			4: _dock._on_zoom_in_requested()
			5: _dock._on_zoom_out_requested()
			40: _dock._on_zoom_reset_requested()
			6: _dock._on_load_theme_requested()
			7: _dock._on_reload_theme_requested()
			8: _dock._open_theme_editor()
			9: _dock._toggle_add_event_rows(display_menu)
			15: _dock._toggle_object_icons(display_menu)
			TRIGGER_ICONS_VIEW_ID: _dock._toggle_trigger_icons(display_menu)
			HOVER_ADD_LINKS_VIEW_ID: _dock._toggle_hover_add_links(display_menu)
			VALUE_GLYPHS_VIEW_ID: _dock._toggle_value_glyphs(display_menu)
			VARIABLE_BADGES_VIEW_ID: _dock._toggle_variable_badges(display_menu)
			INCLUDED_VARIABLES_VIEW_ID: _dock._toggle_included_variables(display_menu)
			16: _dock._toggle_event_numbers(display_menu)
			18: _dock._toggle_object_column_alignment(display_menu)
			RESET_LANE_SPLIT_VIEW_ID: _dock._reset_lane_split()
			19: _dock._toggle_compact_rows(display_menu)
			20: _dock._toggle_humanized_names(display_menu)
			21: _dock._toggle_familiar_words(display_menu)
			27: _dock._toggle_patterns_lens(display_menu)
			17: _dock._open_outline_panel()
			46: _dock._toggle_minimap(display_menu)
			28: _dock._open_sheet_map_panel()
			42: _dock._ask.open()
			43: _dock._toggle_reduced_motion(view_popup)
			44: _dock._speak_selected_row()
			11: _dock.set_simple_mode(not _dock._simple_mode)
			12: _dock._toggle_mcp_server(view_popup)
			22: _collapse_sweep(0)
			23: _collapse_sweep(-1)
			24: _collapse_sweep(1)
			25: _collapse_sweep(2)
			26: _collapse_sweep(3)
	for answering: PopupMenu in [view_popup, display_menu, fold_menu, split_menu, zoom_menu]:
		answering.id_pressed.connect(on_view_id)
	# Toggles say what they toggle on hover (user call: hovering a toggle should
	# explain it).
	view_popup.set_item_tooltip(view_popup.get_item_index(0), "Show/hide the generated-GDScript panel beside the sheet.")
	display_menu.set_item_tooltip(display_menu.get_item_index(9), "Show/hide the trailing \"+ Add event…\" rows. Turn off for a cleaner, calmer sheet.")
	display_menu.set_item_tooltip(display_menu.get_item_index(18), "On: every row's condition/action text starts at the same edge, so the sheet scans as a table. Off: the text follows each object's name, starting at a different point on every row. Drag the gap after an object name to set the width by hand.")
	view_popup.set_item_tooltip(view_popup.get_item_index(11), EventSheetL10n.translate("Shorter menus: the everyday entries, here and in the right-click menus and the picker. Every key still works."))
	view_popup.set_item_tooltip(view_popup.get_item_index(12), "Turn the MCP server (AI-assistant tools) on/off. When off, connected AI clients see no tools and can't read or change your sheets. Takes effect live - no reconnect needed.")
	split_menu.set_item_tooltip(split_menu.get_item_index(1), "Show/hide a second synchronized view of this sheet, side by side.")
	split_menu.set_item_tooltip(split_menu.get_item_index(2), "Pop the sheet view out into its own window / bring it back.")
	split_menu.set_item_tooltip(split_menu.get_item_index(3), "Link/unlink scrolling between the split views.")
	# Tools ▸ - debug + project workflow tools (the UX-audit consolidation).
	var tools_popup: PopupMenu = PopupMenu.new()
	tools_popup.name = "EventSheetToolsMenu"
	menu_popup.add_child(tools_popup)
	menu_popup.add_submenu_node_item("Tools", tools_popup, 3)
	tools_popup.add_item("Debug Breakpoints (toggle)", 0)
	tools_popup.add_item("Live Values (toggle)", 1)
	tools_popup.add_item("Event Trace (live highlight)", 15)
	tools_popup.add_item("Bookmarks…", 2)
	tools_popup.add_separator()
	tools_popup.add_item("Publish Preview…", 4)
	tools_popup.add_item("Test Bench", 5)
	tools_popup.add_separator()
	tools_popup.add_item("Find in Project…", 6)
	tools_popup.add_item("Project View…", 24)
	tools_popup.add_item("Project Doctor…", 7)
	tools_popup.add_item("Check Sheet for Errors", 14)
	tools_popup.add_item("Vocabulary Doc", 8)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(8), EventSheetL10n.translate("Writes EVENTSHEETS-VOCABULARY.md in the project folder, replacing the one there. Ctrl+Z does not take it back."))
	tools_popup.add_item("Docs Housekeeping…", 25)
	tools_popup.add_item("Write a CI Workflow…", 65)
	tools_popup.add_separator()
	tools_popup.add_item("Sheet Backups…", 9)
	tools_popup.add_item("Save as Template", 10)
	tools_popup.add_item("Attach to Selected Node", 11)
	tools_popup.add_item("Save Studio…", 19)
	# Translation Studio sits beside Save Studio because it is the same shape applied to text:
	# everything about one handoff in one window.
	tools_popup.add_item("Translation Studio…", 21)
	tools_popup.add_item("Lift Report…", 12)
	tools_popup.add_item("Lift Workbench…", 26)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(26), "Paste hand-written GDScript and see, line by line, what claims it, the rows it opens as, and whether it saves back byte-identically.")
	tools_popup.add_separator()
	tools_popup.add_item("Welcome…", 13)
	tools_popup.add_item("Start the Tour…", 17)
	# Words is the reader's own vocabulary choice: "how the editor answers to me", beside Welcome.
	tools_popup.add_item("Settings…", 64)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(64), "Simple mode, the code beside each sheet, and the settings extensions add.")
	tools_popup.add_item("Words…", 63)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(63), "Every word the sheet lets you choose, in one list.")
	tools_popup.add_item("Report an Issue…", 20)
	tools_popup.id_pressed.connect(func(id: int) -> void:
		match id:
			0: _dock._toggle_breakpoint_emission()
			1: _dock._toggle_live_values()
			15: _dock._toggle_event_trace()
			2: _dock._open_bookmarks_panel()
			4: _dock._open_publish_preview()
			5: _dock._open_test_bench()
			6: _dock._open_project_find()
			24: _dock._open_project_view()
			7: _dock._open_project_doctor()
			8: _dock._generate_vocabulary_doc()
			25: _dock.open_docs_housekeeping()
			65: load(_dock.DOCS_HOUSEKEEPING_DIALOG_PATH).ask_workflow(_dock)
			9: _dock._open_sheet_backups()
			10: _dock._save_as_project_template()
			11: _dock._attach_behavior_to_selection()
			19: _dock._save_studio.open()
			12: _dock._preview_glue._open_lift_report()
			26: _dock.open_lift_workbench()
			13: _dock.show_welcome()
			17: _dock.start_tour()
			20: _dock._report_issue()
			21: _dock._translation_studio.open()
			14: _dock._run_diagnostics_action()
			63: _dock.open_words_settings()
			64: _dock.open_settings()
	)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(24), "Every open sheet on one page - how big each is, how much of it is described, what the Doctor said about it - plus a search that reaches all of them and the page each sheet writes about itself.")
	tools_popup.set_item_tooltip(tools_popup.get_item_index(25), "The documentation chores in one window: rewrite the page each sheet writes about itself, check the guides, export the Manual as a website, list a translator's missing keys. Nothing is published - drafts stay drafts.")
	tools_popup.set_item_tooltip(tools_popup.get_item_index(21), "The whole handoff to a translator in one window: sweep the project for the text your game shows, read the note each key travels with, merge a returned file. Godot turns a finished language on, under Project Settings > Localization.")
	tools_popup.set_item_tooltip(tools_popup.get_item_index(14), "Lint every ƒx expression + script block; flag the offending rows and jump to the first.")
	tools_popup.set_item_tooltip(tools_popup.get_item_index(0), "Toggle breakpoint emission: debug-compiled sheets pause at rows with breakpoints.")
	tools_popup.set_item_tooltip(tools_popup.get_item_index(1), "Toggle Live Values: a running sheet streams its variables - they show beside the variable rows, and in the Debugger's Watch and Trail. Godot's own Debugger > Remote lists every object's variables.")
	# The one gesture on this menu with a key of its own, printed from the table like every other.
	EventSheetContextMenus.hint_key(tools_popup, 6, EventSheetShortcuts.binding_for("project_search"))
	# The Menu's foot: the two doors a reader looks for by name rather than by group. The Manual
	# has this one door only; Tools no longer carries a second copy of it.
	menu_popup.add_separator()
	menu_popup.add_item("Manual…", MENU_MANUAL_ID)
	menu_popup.set_item_tooltip(menu_popup.get_item_index(MENU_MANUAL_ID), "The Manual: the tutorials, the guides, and a reference page for every object and behavior. F1 opens help for whatever is selected; Ctrl+F1 reopens the page you were reading.")
	menu_popup.add_item("What's new…", MENU_WHATS_NEW_ID)
	# THE DOT: the Manual wears a mark when the reader has not opened What's new since the plugin's
	# version changed, and it comes off the moment they read it. Re-asked every time the Menu opens.
	menu_popup.about_to_popup.connect(func() -> void: mark_unread(menu_popup, 4, "Manual…"))
	menu_popup.id_pressed.connect(func(id: int) -> void:
		if id == MENU_MANUAL_ID:
			_dock.open_manual_where_left()
		elif id == MENU_WHATS_NEW_ID:
			_dock.open_documentation(menu_doc_id(id))
	)
	_add_toolbar_separator(_toolbar)
	# Simple Mode is no longer a pill on the strip: the strip is already calm, so the audience flag
	# reads and flips from View ▸ Simple Mode (id 11) and from Tools > Settings, where a reader
	# meets it first. Every one of its other powers is untouched.
	# GDScript stays a one-click toggle on the EXPANDED strip (the pairing thesis: honest output,
	# always one click away), beside its twin in View ▸ GDScript Panel - the same toggle, the same
	# handler, shown where the other panel toggles are named.
	var code_panel_button: Button = _add_toolbar_button(_toolbar, "GDScript", _dock._code_panel_glue.toggle_code_panel, "Toggle the generated-GDScript panel - the sheet's honest compiled output, side by side.", "Script")
	code_panel_button.name = "EventSheetCodePanelButton"
	# The per-sheet theme picker is no longer an OptionButton on the strip: it is View ▸ Sheet theme,
	# a submenu built from the very same preset list with the sheet's own theme ticked. The
	# semantics are untouched - one theme per sheet, chosen out of the undo history, persisted on
	# the sheet resource - only the surface moved.
	var _quick_add_edit: LineEdit = LineEdit.new()
	_quick_add_edit.name = "EventSheetQuickAdd"
	_quick_add_edit.placeholder_text = "Quick add or find…  (e.g. heal 5, or Chase)"
	_quick_add_edit.tooltip_text = "Type a row and press Enter to add it, exactly as before - or read the answers underneath: the states, rows, variables, functions, signals, modes and Doctor findings that match what you typed. Down arrow to reach them, Enter to go there."
	# Wider now that it answers as well as adds: the answers say what kind they are and where they
	# live, and a label cut in half is a label nobody reads.
	_quick_add_edit.custom_minimum_size = Vector2(240.0, 0.0)
	_dock._quick_add_edit = _quick_add_edit
	_find_field = _quick_add_edit
	_quick_add_edit.text_submitted.connect(func(text: String) -> void:
		if _dock._quick_add(text):
			_quick_add_edit.clear()
	)
	# And the answers, riding the same field on the shipped completion popup - the same list, the
	# same highlight, the same Tab/Enter/Escape. The add line is the first entry in that list and runs
	# this very same call, so Enter on an untouched list still adds the row - the popup swallows the
	# key, and the add happens on the other side of it. The ask helper is reached on the first
	# keystroke rather than here, which kept it and what it names out of the first open.
	EventSheetCompletionPopup.attach_entries(_quick_add_edit,
		func(typed: String) -> Array[Dictionary]: return _dock._ask_field.entries(typed))
	# The Text labels layout keeps the Find field at the right edge, the way a word-led strip reads:
	# this spacer takes the room left on the line while that layout is on, and is a zero-width
	# nothing on the icon-led strip.
	_find_spacer = Control.new()
	_find_spacer.name = "EventSheetFindSpacer"
	_find_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toolbar.add_child(_find_spacer)
	_toolbar.add_child(_quick_add_edit)
	# ── THE CONTEXTUAL SEGMENTS ────────────────────────────────────────────────────────────────
	# A segment appears for what is SELECTED and goes away when the selection moves. The Moment
	# segment is the first: Play, Stop, Skip and a strength for a row about a beat, because
	# a sheet row is two lanes and never a button. It rests with the seven so the sweep leaves it
	# alone - the segment itself decides what is visible inside it.
	_moment_segment = EventSheetMomentSegment.new()
	_moment_segment.init(_dock)
	var moment_segment: Control = _moment_segment.build(_toolbar)
	_dock._moment_segment = _moment_segment
	# ── SENTENCES ▾ ─────────────────────────────────────────────────────────────────────────────
	# How the sheet reads, in one menu: the variable-row dial (the sentence, the declaration, or
	# both - the very dial View ▸ Variable rows turns) and the Words page. A second door onto two
	# choices that already exist, never a second copy of either.
	_sentences_button = _build_sentences_menu(_toolbar)
	# ── THE CHEVRON ────────────────────────────────────────────────────────────────────────────
	# The whole strip, one click away, and back again. It wears the editor's own arrow, and the glyph
	# where the running theme has none to lend.
	_expander = _add_toolbar_button(_toolbar, "»", _toggle_full_toolbar_from_chevron, "", "")
	_expander.name = "EventSheetToolbarExpander"
	# The resting seven, in reading order, plus the contextual segment. The play slot is empty until
	# the run-controls pass fills it, and an empty container simply draws nothing.
	_resting_controls = [menu_button, save_button, _undo_button, _redo_button, play_slot,
		_quick_add_edit, moment_segment, _expander]
	_full_toolbar = _stored_full_toolbar()
	_remembered_full_toolbar = _full_toolbar
	_apply_toolbar_expansion()
	refresh_history_buttons()
	# Every menu on the strip remembers this file too, so "where is this menu made" is the same
	# gesture as "where is this button made". One sweep rather than a mark beside each `MenuButton`,
	# because a mark that has to be remembered at eleven call sites is a mark that goes stale.
	for child: Node in _toolbar.get_children():
		if child is MenuButton:
			EventSheetBuiltHere.mark(child as Control, THIS_FILE_PATH, (child as MenuButton).text)
	# ── Compare / Loose Ends / Find Repeated Rows (appended block - keep together) ──────────────
	# Three "scan, list, jump, fix" tools, which is why they sit beside Project Doctor and Check
	# Sheet for Errors. Each owns its own window, so they live in a lazily-filled dictionary here
	# rather than on the dock: nothing is constructed until the first time one is opened, and a
	# session that never opens them pays nothing. Ids start at 60 so the block above can grow
	# without colliding. A second id_pressed handler is deliberate - the match below simply
	# ignores every id it does not own, exactly as the first handler ignores these.
	var dev_tools: Dictionary = {}
	var open_dev_tool: Callable = func(key: String, factory: Callable) -> void:
		if not dev_tools.has(key):
			var made: Variant = factory.call()
			made.init(_dock)
			dev_tools[key] = made
		dev_tools[key].open()
	tools_popup.add_separator()
	tools_popup.add_item("Compare With…", 60)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(60), "Compare this sheet against its last save, a backup, or another sheet - in rows, not in generated code. A row that only exists on the other side can be brought over in one undo step.")
	tools_popup.add_item("Loose Ends…", 61)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(61), "Everything you left unfinished, indexed: TODO/FIXME notes, disabled rows, events with no actions, breakpoints left on, functions nothing calls. Nothing is drawn on the sheet - click an entry to jump to the row.")
	tools_popup.add_item("Find Repeated Rows…", 62)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(62), "Find action sequences written more than once, then turn one into a reusable function: extracted where it first appears, called everywhere else, in one undo step.")
	tools_popup.id_pressed.connect(func(id: int) -> void:
		match id:
			60: open_dev_tool.call("compare", func() -> Variant: return load(COMPARE_DIALOG_PATH).new())
			61: open_dev_tool.call("loose_ends", func() -> Variant: return load(LOOSE_ENDS_PANEL_PATH).new())
			62: open_dev_tool.call("repeated", func() -> Variant: return load(REPEATED_ROWS_PATH).new())
	)
	# A Simple Mode kept from another session is read, and shown on all of this, once the dock is built.
	_dock._apply_simple_mode_gates()
	# ── Row Hit Counts + Reset Hit Counts (appended block - keep together) ─────────────────────
	# The Event Trace lens, made switchable. Row Hit Counts sits beside Event Numbers because it is
	# the same question about the same margin ("what is this row's number" / "how often did it
	# run"), and it is added UNCHECKED on purpose: a count on every row is noise 95% of the time,
	# so the counts are kept always and drawn only when asked for. Reset Hit Counts joins the Event
	# Trace entry it belongs to. Ids 9601/9602 are clear of every block above; a third id_pressed
	# handler is deliberate - each ignores the ids it does not own.
	display_menu.add_check_item("Row Hit Counts", _dock.HIT_COUNTS_VIEW_ID)
	display_menu.set_item_checked(display_menu.get_item_index(_dock.HIT_COUNTS_VIEW_ID), false)
	display_menu.set_item_tooltip(display_menu.get_item_index(_dock.HIT_COUNTS_VIEW_ID),
		"Show how many times each event has fired since Run, as a small chip in the left margin - warm for the busiest rows, x0 and a dim rail for rows that never fired. Off by default; your rows are never touched. Needs Tools > Event Trace and a running game. You can also just hover an event number.")
	display_menu.id_pressed.connect(func(id: int) -> void:
		if id == _dock.HIT_COUNTS_VIEW_ID:
			_dock._toggle_row_hit_counts(display_menu))
	tools_popup.add_item("Reset Hit Counts", 9602)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(9602),
		"Start the Event Trace's per-row tally over without restarting the game - reset, do the thing you are testing, and see exactly which rows moved.")
	tools_popup.id_pressed.connect(func(id: int) -> void:
		if id == 9602:
			_dock._reset_row_hit_counts())
	# ── The costs half of the same gutter (appended block - keep together) ─────────────────────
	# Counts say how OFTEN a row ran; costs say what one run of it took. One chip shows one of them,
	# the tooltip both, and the toggle sits beside its sibling because it is the same margin and the
	# same question asked the other way. Ids 9605/9606/9607 are clear of every block above.
	display_menu.add_check_item("Costs In The Sheet", _dock.COSTS_VIEW_ID)
	display_menu.set_item_checked(display_menu.get_item_index(_dock.COSTS_VIEW_ID), false)
	display_menu.set_item_tooltip(display_menu.get_item_index(_dock.COSTS_VIEW_ID),
		"Show what one fire of each event costs, in milliseconds, in the left margin - amber over 1 ms, red over 4. The numbers come from the last profiled run (this session's or the one before it); nothing is ever measured in the editor.")
	display_menu.id_pressed.connect(func(id: int) -> void:
		if id == _dock.COSTS_VIEW_ID:
			_dock._toggle_row_costs(display_menu))
	tools_popup.add_item("Run With Profiler", 9606)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(9606),
		"Arm the Event Trace and play this scene. Play for a while, stop, and every row wears what it cost - kept until you clear it, and still there next time you open the editor.")
	tools_popup.add_item("Optimise This Sheet…", 9608)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(9608),
		"Every classic way this sheet spends a frame it did not have to, with the fix beside it. The safe ones apply together as one undo step; the rest open one at a time, showing what would change before anything does.")
	tools_popup.add_item("Clear Measured Costs", 9607)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(9607),
		"Forget every measured number - this session's and the stored run's - and put the gutter back to event numbers.")
	tools_popup.id_pressed.connect(func(id: int) -> void:
		if id == 9606:
			_dock._run_with_profiler()
		elif id == 9607:
			_dock._clear_measured_costs()
		elif id == 9608:
			_dock.open_optimiser())
	# ── Run Tests… (appended block - keep together) ────────────────────────────────────────────
	# Test sheets, run and reported. It belongs beside Test Bench: that item plays a behavior and
	# tells you nothing, this one runs every Test sheet in the project and says what each claim
	# said. The window is the whole output - no row is marked, ever. Id 9701 is clear of every
	# block above; a separate id_pressed handler keeps this block trivially mergeable.
	# ── Live edit + the replay recorder (appended block - keep together) ───────────────────────
	# The toggle sits with the other view choices because it is one: whether an edit made while the
	# game runs lands on its own or waits for the ⟳ on the status strip. The window sits beside Run
	# Tests… because what it writes IS a Test sheet. Ids 9801/9802 are clear of every block above.
	view_popup.add_check_item("Auto-apply while debugging", 9801)
	view_popup.set_item_checked(view_popup.get_item_index(9801), EventSheetLiveEdit.auto_apply_enabled())
	view_popup.set_item_tooltip(view_popup.get_item_index(9801),
		"While a game is running, every edit is applied to it the moment you make it, instead of waiting for ⟳ Apply to running game (Ctrl+Alt+S). A change a live reload cannot carry still stops and says so.")
	view_popup.id_pressed.connect(func(id: int) -> void:
		if id != 9801:
			return
		EventSheetLiveEdit.set_auto_apply_enabled(not EventSheetLiveEdit.auto_apply_enabled())
		view_popup.set_item_checked(view_popup.get_item_index(9801), EventSheetLiveEdit.auto_apply_enabled()))
	tools_popup.add_item("Replay Recorder…", 9802)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(9802),
		"Record a play and keep it as a test: every control the running game sees is captured with its frame, and Stop writes it as an ordinary Test sheet you can read, edit and replay - here or headlessly.")
	tools_popup.id_pressed.connect(func(id: int) -> void:
		if id == 9802:
			_open_replay_recorder())
	tools_popup.add_item("Run Tests…", 9701)
	tools_popup.set_item_tooltip(tools_popup.get_item_index(9701),
		"Run every Test sheet in the project and show what each claim said - pass, fail, and why. The same run happens headlessly with: godot --headless --script addons/eventsheet/editor/test_sheet_command.gd. Nothing is drawn on your sheets.")
	tools_popup.id_pressed.connect(func(id: int) -> void:
		if id == 9701:
			_open_run_tests())
	# ── Arrange by… + Saved Views (appended block - keep together) ─────────────────────────────
	# Two submenus on View, wired the explicit way (a named child PopupMenu plus add_submenu_item
	# with its OWN id) - never an id-less add_submenu_item. Both rebuild on open, so the
	# arrangement radio always shows the live one and a view saved a second ago is already listed.
	# Ids 9807/9802: "clear of every block above" was true of 9801/9802 when this block was written
	# and false by the time three blocks had each claimed them, which is what menu_id_collision_test
	# now catches. Every appended block picks the next number the View menu has never used.
	var arrange_menu: PopupMenu = PopupMenu.new()
	arrange_menu.name = "EventSheetArrangeMenu"
	view_popup.add_child(arrange_menu)
	view_popup.add_submenu_item("Arrange by", "EventSheetArrangeMenu", 9807)
	view_popup.set_item_tooltip(view_popup.get_item_index(9807),
		"Read the same events re-grouped under headers - by the object they talk about, by the trigger they hang off, or by the group they sit in. Display only: the file is never reordered and every event keeps its number.")
	arrange_menu.about_to_popup.connect(func() -> void:
		arrange_menu.clear()
		var active_mode: int = _dock.arrangement_mode()
		for mode: int in EventSheetArrangement.MODE_IDS.size():
			arrange_menu.add_radio_check_item(EventSheetL10n.translate(EventSheetArrangement.mode_label(mode)), mode)
			arrange_menu.set_item_checked(mode, mode == active_mode))
	arrange_menu.id_pressed.connect(func(mode: int) -> void: _dock.set_arrangement_mode(mode))
	# ── View ▸ Variable rows (appended block - keep together) ──────────────────────────────────
	# How much of a variable row is drawn: the sentence a beginner reads, the sentence with the
	# declaration echoed beside it (the shipped default), or the declaration as the whole row. A
	# toolbar setting, never a row on the sheet. Id 9813 is the next number the View menu has never
	# used; the submenu's radio ids are its own private range, rebuilt on every open.
	var variable_view_menu: PopupMenu = PopupMenu.new()
	variable_view_menu.name = "EventSheetVariableViewMenu"
	view_popup.add_child(variable_view_menu)
	view_popup.add_submenu_item(EventSheetL10n.translate("Variable rows"), "EventSheetVariableViewMenu", 9813)
	view_popup.set_item_tooltip(view_popup.get_item_index(9813),
		"How much of a variable row to draw: the sentence on its own, the sentence with the GDScript declaration echoed at the right edge, or that declaration as the whole row. Display only - the file is never touched. Simple Mode keeps it on sentence.")
	variable_view_menu.about_to_popup.connect(func() -> void:
		variable_view_menu.clear()
		var active_view_mode: int = _dock.variable_row_view()
		for mode: int in EventSheetCodeEcho.VIEW_LABELS.size():
			variable_view_menu.add_radio_check_item(view_mode_label(mode), mode)
			variable_view_menu.set_item_checked(mode, mode == active_view_mode))
	variable_view_menu.id_pressed.connect(func(mode: int) -> void: _dock.set_variable_row_view(mode))
	var views_menu: PopupMenu = PopupMenu.new()
	views_menu.name = "EventSheetSavedViewsMenu"
	view_popup.add_child(views_menu)
	view_popup.add_submenu_item("Saved Views", "EventSheetSavedViewsMenu", 9802)
	view_popup.set_item_tooltip(view_popup.get_item_index(9802),
		"A named way of reading this sheet - its arrangement, its filter and its reading lenses saved together, and put back in one click.")
	views_menu.about_to_popup.connect(func() -> void:
		views_menu.clear()
		views_menu.add_item(EventSheetL10n.translate("Save Current View…"), 0)
		var names: PackedStringArray = load(SAVED_VIEWS_PATH).view_names()
		if names.is_empty():
			return
		views_menu.add_separator()
		for name_index: int in names.size():
			views_menu.add_item(names[name_index], 100 + name_index)
		views_menu.add_separator()
		for name_index: int in names.size():
			views_menu.add_item(EventSheetL10n.translate("Forget %s") % names[name_index], 500 + name_index))
	views_menu.id_pressed.connect(func(id: int) -> void:
		var names: PackedStringArray = load(SAVED_VIEWS_PATH).view_names()
		if id == 0:
			_dock.save_current_view_requested()
		elif id >= 500 and id - 500 < names.size():
			_dock.delete_saved_view(names[id - 500])
		elif id >= 100 and id - 100 < names.size():
			_dock.apply_saved_view(names[id - 100]))
	# ── Sheet ▸ Health… (appended block - keep together) ───────────────────────────────────────
	# How this sheet is doing, at a glance, with every line clicking through to the panel behind it.
	# Id 9812 is clear of the Sheet menu's own run.
	sheet_popup.add_item("Health…", 9812)
	sheet_popup.set_item_tooltip(sheet_popup.get_item_index(9812),
		"How this sheet is doing in one card: how much of it reads as events, its patterns and which of them a shipped behavior could take over, what the Doctor says, its Test Sheets and how they last went, and how much of it nothing uses. Click a line to open the panel it comes from.")
	sheet_popup.id_pressed.connect(func(id: int) -> void:
		if id == 9812:
			_dock.open_sheet_health())
	# ── Sheet ▸ Export (appended block - keep together) ────────────────────────────────────────
	# The sheet as a picture, for a forum post, a design doc or a lesson: the canvas exactly as it is
	# being read. Id 9811 is clear of the Sheet menu's own run; the submenu's ids are its own.
	var export_menu: PopupMenu = PopupMenu.new()
	export_menu.name = "EventSheetExportMenu"
	sheet_popup.add_child(export_menu)
	sheet_popup.add_submenu_item("Export", "EventSheetExportMenu", 9811)
	sheet_popup.set_item_tooltip(sheet_popup.get_item_index(9811),
		"The whole sheet as a picture - the current theme, density, arrangement and lenses, with the event numbers on. PDF is that picture split into pages; Markdown is the plain listing with a figure per group.")
	export_menu.add_item(EventSheetL10n.translate("Image (PNG)…"), 0)
	export_menu.add_item(EventSheetL10n.translate("PDF…"), 1)
	export_menu.add_item(EventSheetL10n.translate("Markdown with figures…"), 2)
	export_menu.id_pressed.connect(func(id: int) -> void:
		if id == 0:
			_dock.export_sheet_picture_requested("png")
		elif id == 1:
			_dock.export_sheet_picture_requested("pdf")
		elif id == 2:
			_dock.export_sheet_picture_requested("md"))
	# ── Sheet ▸ Workspaces (appended block - keep together) ────────────────────────────────────
	# A scene's sheets, opened together and remembered under the scene's name. Rebuilt on open so a
	# workspace made a second ago is already listed. Id 9810 is clear of the Sheet menu's own run.
	var workspaces_menu: PopupMenu = PopupMenu.new()
	workspaces_menu.name = "EventSheetWorkspacesMenu"
	sheet_popup.add_child(workspaces_menu)
	sheet_popup.add_submenu_item("Workspaces", "EventSheetWorkspacesMenu", 9810)
	sheet_popup.set_item_tooltip(sheet_popup.get_item_index(9810),
		"A scene's sheets, open together: the whole scene plus every script in it, in tree order, as one named tab group. Right-click a scene in the FileSystem ▸ Open its sheets makes one; picking it here opens it again.")
	workspaces_menu.about_to_popup.connect(func() -> void:
		workspaces_menu.clear()
		var names: PackedStringArray = load(WORKSPACES_PATH).workspace_names()
		if names.is_empty():
			workspaces_menu.add_item(EventSheetL10n.translate("No workspaces yet"), -1)
			workspaces_menu.set_item_disabled(0, true)
			return
		for name_index: int in names.size():
			workspaces_menu.add_item(names[name_index], 100 + name_index)
		workspaces_menu.add_separator()
		for name_index: int in names.size():
			workspaces_menu.add_item(EventSheetL10n.translate("Forget %s") % names[name_index], 500 + name_index))
	workspaces_menu.id_pressed.connect(func(id: int) -> void:
		var names: PackedStringArray = load(WORKSPACES_PATH).workspace_names()
		if id >= 500 and id - 500 < names.size():
			_dock.forget_workspace(names[id - 500])
		elif id >= 100 and id - 100 < names.size():
			_dock.open_workspace(names[id - 100]))
	# ── Show Events in the Scene (appended block - keep together) ──────────────────────────────
	# The events overlay's switch. It marks the SCENE, not the sheet, which is why it is one item
	# rather than a lens - and it starts off. Id 9803 is clear of every block above.
	view_popup.add_check_item("Show Events in the Scene", 9803)
	view_popup.set_item_checked(view_popup.get_item_index(9803), _scene_events_enabled())
	view_popup.set_item_tooltip(view_popup.get_item_index(9803),
		"Mark every node whose script is a sheet with a small ⌗ and its event count - in the Scene dock, and beside the node in the 2D editor. Hover names its triggers. Nodes with no events are unmarked, and this is off by default.")
	view_popup.id_pressed.connect(func(id: int) -> void:
		if id != 9803:
			return
		var wanted: bool = not _scene_events_enabled()
		load(SCENE_EVENTS_PATH).set_enabled(wanted)
		view_popup.set_item_checked(view_popup.get_item_index(9803), wanted)
		_dock._set_status(EventSheetL10n.translate("Events in the scene: on") if wanted
			else EventSheetL10n.translate("Events in the scene: off")))
	# ── Follow Scene Selection (appended block - keep together) ────────────────────────────────
	# The Scene dock and the sheet on one selection. Ticked by default, because that is what the
	# reader who came from an editor where the layout and the sheet were one surface expects; the
	# item exists because somebody working on one row while clicking around a scene reasonably
	# wants it off. Backed by the project setting, so the choice survives the session. Id 9805 is
	# the next number the View menu has never used - 9801 is Auto-apply while debugging, and while
	# this item shared it a click on either toggled BOTH settings.
	view_popup.add_check_item("Follow Scene Selection", 9805)
	view_popup.set_item_checked(view_popup.get_item_index(9805),
		EventSheetSceneSelectionLink.follow_enabled())
	view_popup.set_item_tooltip(view_popup.get_item_index(9805),
		"Keep the Scene dock and the sheet on one selection: picking a node highlights it on the Object bar and offers to filter the sheet's events to it, and picking a row selects the node that row is about. Right-click a node in the Scene dock for Show events.")
	view_popup.id_pressed.connect(func(id: int) -> void:
		if id == 9805:
			_dock._toggle_follow_scene_selection(view_popup))
	# ── Debugger (appended block - keep together) ──────────────────────────────────────────────
	# One window over two seams that already shipped: Watch (the same watch list this dock already
	# keeps) and Trail (the state machine's past). It sits on View rather than on Tools because it
	# SHOWS rather than switches - the three Tools toggles that arm the streams stay exactly where they were. Id 9806
	# is the next number the View menu has never used; 9802 is the Saved Views submenu, and sharing
	# it wrote this tooltip onto Saved Views.
	view_popup.add_item("Debugger…", 9806)
	view_popup.set_item_tooltip(view_popup.get_item_index(9806),
		"Watch expressions over the sheet's variables, and the Trail of what its state machine has done. Needs a debug run - Tools ▸ Live Values and Tools ▸ Event Trace arm the streams it reads. A running object's variables are in Godot's own Debugger > Remote.")
	view_popup.id_pressed.connect(func(id: int) -> void:
		if id == 9806:
			_dock.open_debugger())
	# ── View ▸ Full toolbar (appended block - keep together) ───────────────────────────────────
	# The chevron's twin. The strip's resting/expanded state is ONE choice, so it is shown in two
	# places and written in one - a reader who never notices the chevron still finds it by name, and
	# a reader who uses the chevron sees this tick follow. Id 9814 is the next number the View menu
	# has never used.
	view_popup.add_check_item("Full toolbar", FULL_TOOLBAR_VIEW_ID)
	view_popup.set_item_checked(view_popup.get_item_index(FULL_TOOLBAR_VIEW_ID), _full_toolbar)
	view_popup.set_item_tooltip(view_popup.get_item_index(FULL_TOOLBAR_VIEW_ID),
		"Show every button the strip has. Off - the default - the strip rests as the Menu, Save, Undo, Redo, the play button, Quick add and the chevron, and everything else is one click away inside the Menu. Remembered for this project.")
	view_popup.id_pressed.connect(func(id: int) -> void:
		if id == FULL_TOOLBAR_VIEW_ID:
			set_full_toolbar(not _full_toolbar))
	# ── View ▸ Text labels (appended block - keep together) ────────────────────────────────────
	# The strip as words: Sheet, Save, Undo, Redo, Add Event (filled), Add Condition, Add Action, the
	# Find field on the right and the Sentences menu. Remembered for this project once the reader
	# picks it; until then the sheet's theme says (the Editor Native starter says yes).
	view_popup.add_check_item(EventSheetL10n.translate("Text labels"), TEXT_LABELS_VIEW_ID)
	view_popup.set_item_tooltip(view_popup.get_item_index(TEXT_LABELS_VIEW_ID), EventSheetL10n.translate(
		"Lay the toolbar out as words - Sheet, Save, Add Event, Add Condition, Add Action, Find and Sentences - instead of icons. Remembered for this project; until you choose, the sheet's theme decides."))
	view_popup.id_pressed.connect(func(id: int) -> void:
		if id == TEXT_LABELS_VIEW_ID:
			set_text_labels(not _text_labels))
	apply_theme_chrome()


## Puts (or takes off) the unread mark on a Manual entry: a reader who has not opened What's new
## since the plugin's version changed gets a ● beside the words, and it comes off the moment they
## read it. Asked on every open rather than kept, so reading the page while the menu is closed
## clears it too. One function because two menus carry this same door.
static func mark_unread(popup: PopupMenu, item_id: int, label: String) -> void:
	var index: int = popup.get_item_index(item_id)
	if index < 0:
		return
	var unread: bool = load(DOC_WHATS_NEW_PATH).has_unread(load(EVENTSHEETS_API_PATH).docs_version(),
		load(DOC_WHATS_NEW_PATH).seen_version())
	popup.set_item_text(index, "%s ●" % label if unread else label)


## View > Side Rail's tick, read back from the side panel each time the menu opens, because the
## buttons on the panel and on its rail open and close it too.
func _refresh_side_rail_tick(view_popup: PopupMenu) -> void:
	var item_index: int = view_popup.get_item_index(SIDE_RAIL_VIEW_ID)
	if item_index < 0:
		return
	view_popup.set_item_checked(item_index, _dock._rail_panels == null or _dock._rail_panels.is_rail_shown())


## The Panels submenu, refilled each time View opens: one entry per tab the open sheet has anything
## to put in, the one the open side panel shows ticked. A tab the census does not offer at all
## (Anatomy outside a behaviour pack, the Picker preview with the picker closed) is not listed -
## there is nothing behind it.
func _fill_panels_menu(panels_menu: PopupMenu) -> void:
	panels_menu.clear()
	if _dock._rail_panels == null:
		return
	var ids: PackedStringArray = EventSheetRailPanels.panel_ids()
	var offered: PackedStringArray = EventSheetRailPanels.shown_panel_ids({
		"behaviour_pack": _dock._current_sheet != null and _dock._current_sheet.behavior_mode,
		"picker_open": _dock._ace_picker_built and _dock._ace_picker.is_open(),
	})
	for panel_index: int in ids.size():
		if not offered.has(ids[panel_index]):
			continue
		panels_menu.add_check_item(EventSheetRailPanels.panel_title(ids[panel_index]), panel_index)
		panels_menu.set_item_checked(panels_menu.get_item_index(panel_index),
			not _dock._rail_panels.is_panel_tucked(ids[panel_index]))


## The View menu's collapse sweeps, aimed at whichever view is active (split/detached panes
## each keep their own collapse state). `level` 0 collapses everything, -1 expands
## everything, and anything above 0 reads the sheet down to that depth.
func _collapse_sweep(level: int) -> void:
	var view: EventSheetViewport = _dock._active_view()
	if view == null:
		return
	if level < 0:
		view.expand_all()
	elif level == 0:
		view.collapse_all()
	else:
		view.expand_to_level(level)


## A tooltip with its key printed after it, read from the ONE shortcut table. An action with no key
## simply says what it does. Same shape the beginner toolbar's tooltips use, for the same reason: a
## hand-typed key name is a key name that goes stale the first time somebody rebinds it.
static func _with_key(text: String, action: String) -> String:
	var what: String = EventSheetL10n.translate(text)
	var binding: String = EventSheetShortcuts.binding_for(action)
	return what if binding.is_empty() else "%s  (%s)" % [what, binding]


## The strip's play button, so a caller that wants the face (a preview harness, a tutorial step, a
## test) reaches it without knowing how the slot is put together.
func play_button() -> EventSheetPlayButton:
	return _play_button


## Whether the strip is showing every button it has.
func full_toolbar() -> bool:
	return _full_toolbar


## Show (or rest) the whole strip, remember the choice for this project, and put the chevron and the
## View menu's tick on the same answer.
func set_full_toolbar(shown: bool) -> void:
	_full_toolbar = shown
	_remembered_full_toolbar = shown
	_revealed = null
	var settings: Object = EventSheetEditorSettings.current()
	if settings != null:
		settings.call("set_project_metadata", "eventsheets", FULL_TOOLBAR_META_KEY, shown)
	_apply_toolbar_expansion()
	if _dock != null:
		load(EventSheetDockUIBuilder.NARROW_FIT_PATH).call("fit_now", _dock)
		_dock._set_status(EventSheetL10n.translate("No room for every button here. They show when the sheet has more height.") if shown and _folded
			else EventSheetL10n.translate("Full toolbar on - every button is on the strip.") if shown
			else EventSheetL10n.translate("Toolbar rested. The chevron, or View ▸ Full toolbar, brings the rest back."))


## THE ONE-TIME NOTE. A project that already has sheets in it had a strip with twenty-one controls
## on it yesterday; the first sheet it opens on the resting strip says once, in the status bar,
## where everything went and that no key changed. Said ONCE per project, remembered in the same
## per-project metadata the rest of the strip's state uses.
##
## `opened_existing_sheet` is what makes a brand-new project never see it: a project whose first
## sheet is the blank one the workspace seeds has nothing to be told, because it never saw the old
## strip. Answers whether the note was said, so the caller (and the suite) can tell.
func announce_resting_strip(opened_existing_sheet: bool) -> bool:
	if _dock == null or _full_toolbar or not opened_existing_sheet or _resting_note_said:
		return false
	var settings: Object = EventSheetEditorSettings.current()
	var stored: Variant = ("" if settings == null
		else settings.call("get_project_metadata", "eventsheets", RESTING_NOTE_META_KEY, ""))
	# Said once per SESSION as well as once per project: every tab activation passes through here,
	# and the metadata write is the editor's to keep - a headless run (no EditorSettings at all)
	# still has to say it exactly once rather than on every sheet it opens.
	_resting_note_said = true
	if stored is bool and bool(stored):
		return false
	# An editor a script started (a harness, a test's child editor) says it and keeps no record, so
	# the person who opens the project next still hears it once.
	if settings != null and not EventSheetEditorSettings.is_scripted_run():
		settings.call("set_project_metadata", "eventsheets", RESTING_NOTE_META_KEY, true)
	_dock._set_status(EventSheetL10n.translate(RESTING_NOTE))
	return true


func _toggle_full_toolbar_from_chevron() -> void:
	set_full_toolbar(_folded or not _full_toolbar)


## The strip in whichever state it is in: at rest only the seven resting controls are visible, and
## expanded everything is. Nothing is ever removed from the strip - a hidden button keeps its place,
## its handler and its key, which is why the resting state costs no lookup anywhere else.
func _apply_toolbar_expansion() -> void:
	if _toolbar_ref == null:
		return
	var fit: GDScript = load(EventSheetDockUIBuilder.NARROW_FIT_PATH)
	for child: Node in _toolbar_ref.get_children():
		# The find bar is opened by its shortcut and closed by its own button, never by the layout.
		if child is Control and child != _dock._find_bar:
			(child as Control).visible = fit.call("shows", self, child, _folded)
	if _find_spacer != null:
		_find_spacer.size_flags_horizontal = (Control.SIZE_EXPAND_FILL if _text_labels
			else Control.SIZE_FILL)
	_apply_text_label_faces()
	if _expander != null:
		load(EventSheetCodePanelGlue.ICON_FACES_PATH).call("wear_chevron", _expander, _full_toolbar and not _folded, _full_toolbar and _folded)
	_dock._code_panel_glue.face_view_switch()
	if _view_popup_ref != null:
		var index: int = _view_popup_ref.get_item_index(FULL_TOOLBAR_VIEW_ID)
		if index >= 0:
			_view_popup_ref.set_item_checked(index, _full_toolbar)
		var labels_index: int = _view_popup_ref.get_item_index(TEXT_LABELS_VIEW_ID)
		if labels_index >= 0:
			_view_popup_ref.set_item_checked(labels_index, _text_labels)


## Whether the strip is laid out as words.
func text_labels() -> bool:
	return _text_labels


## Lay the strip out as words (or back as icons), remember the choice for this project - from now on
## it wins over whatever the sheet's theme says - and put the View menu's tick on the same answer.
func set_text_labels(shown: bool) -> void:
	_text_labels = shown
	_chosen_layout = "text" if shown else "icons"
	var settings: Object = EventSheetEditorSettings.current()
	if settings != null:
		settings.call("set_project_metadata", "eventsheets", TOOLBAR_LAYOUT_META_KEY,
			"text" if shown else "icons")
	_apply_toolbar_expansion()
	if _dock != null:
		_dock._set_status(EventSheetL10n.translate("Toolbar: text labels.") if shown
			else EventSheetL10n.translate("Toolbar: icons."))


## What the strip and the tabs take from the sheet's theme: the Text labels layout when the reader
## never chose one, the line along the top of the open tab, where the tabs sit, and which bands rest
## between the strip and the sheet. Called once the strip is built, once the tab bar is, once the
## workspace is, and every time the dock publishes a new active style.
func apply_theme_chrome() -> void:
	if _toolbar_ref == null:
		return
	_text_labels = _effective_text_labels()
	_apply_toolbar_expansion()
	_apply_tab_edge()
	_apply_tab_position()
	_apply_workspace_bands()
	keep_strip_readable()


## The bands between the strip and the sheet: the title strip and the identity band are never shown.
## The sheet opens on its one head bar, the tab names the sheet, and what the two bands said - the
## file's path, its kind, what it publishes - is the head bar's name card.
func _apply_workspace_bands() -> void:
	if _dock == null:
		return
	var folded: bool = EventSheetActiveTheme.active().fold_workspace_bands
	if _dock._title_strip != null:
		_dock._title_strip.visible = false
	if _dock._identity_banner != null:
		_dock._identity_banner.set_folded(true)
	_apply_canvas_padding(folded)


## The design's air either side of the sheet, once nothing else stands between the dock's edge and
## the class head: the scroll's own panel box widened at its left and right, so the rows, their hit
## tests and the scrollbar all move together. The canvas's top air is the viewport's own (its
## content_top_offset). A theme that keeps the bands keeps the scroll exactly as the editor draws it.
func _apply_canvas_padding(folded: bool) -> void:
	var scroll: ScrollContainer = _dock._scroll if _dock != null else null
	if scroll == null:
		return
	scroll.remove_theme_stylebox_override("panel")
	if not folded:
		return
	var base: StyleBox = scroll.get_theme_stylebox("panel")
	var padded: StyleBox = base.duplicate() as StyleBox if base != null else StyleBoxEmpty.new()
	var side: float = float(EventSheetPalette.scaled(FOLDED_CANVAS_SIDE_PADDING))
	for edge: int in [SIDE_LEFT, SIDE_RIGHT]:
		padded.set_content_margin(edge, maxf(base.get_content_margin(edge) if base != null else 0.0, 0.0) + side)
	scroll.add_theme_stylebox_override("panel", padded)


## The reader's stored layout when there is one, the active theme's word on it when there is not.
func _effective_text_labels() -> bool:
	var settings: Object = EventSheetEditorSettings.current()
	var stored: Variant = _chosen_layout
	if _chosen_layout.is_empty() and settings != null:
		stored = settings.call("get_project_metadata", "eventsheets", TOOLBAR_LAYOUT_META_KEY, "")
	if str(stored) == "text":
		return true
	if str(stored) == "icons":
		return false
	return EventSheetActiveTheme.active().toolbar_text_labels


## The faces the Text labels layout puts on the strip, or the ones the strip was built with. Words
## where the icon-led strip wears pictures (the Menu reads "Sheet", Save says its name, the three
## Add buttons drop their icons), Undo and Redo keep their arrows, and every button but Add Event is
## flat - Add Event keeps the editor's filled button, because it is the one the strip leads with.
func _apply_text_label_faces() -> void:
	var refaced: Array = [_menu_button, _save_button, _undo_button, _redo_button,
		_add_event_button, _add_condition_button, _add_action_button]
	for button: Variant in refaced:
		if button == null:
			continue
		var face_button: Button = button as Button
		if not _built_faces.has(face_button):
			_built_faces[face_button] = {"text": face_button.text, "flat": face_button.flat}
		var built: Dictionary = _built_faces[face_button]
		face_button.text = str(built["text"])
		# Asked for by name each time: a picture kept from the build is the old theme's after a live switch.
		face_button.icon = EventSheetEditorIcons.icon(str(face_button.get_meta(ICON_META_KEY, "")))
		face_button.flat = bool(built["flat"])
		if not _text_labels:
			continue
		face_button.flat = face_button != _add_event_button
		if face_button == _menu_button:
			face_button.text = "%s ▾" % EventSheetL10n.translate("Sheet")
		elif face_button == _save_button:
			face_button.text = EventSheetL10n.translate("Save")
			face_button.icon = null
		elif face_button in [_add_event_button, _add_condition_button, _add_action_button]:
			face_button.icon = null
	_apply_find_face()


## The Find field's face: "Find" behind the editor's magnifier, at the design's 180 px, while the
## strip is laid out as words; the face it was built with otherwise. Same field, same handlers - it
## still adds a row on Enter and answers underneath.
func _apply_find_face() -> void:
	if _find_field == null:
		return
	if _find_built.is_empty():
		_find_built = {"placeholder": _find_field.placeholder_text, "icon": _find_field.right_icon,
			"width": _find_field.custom_minimum_size.x}
	_find_field.placeholder_text = str(_find_built["placeholder"])
	_find_field.right_icon = _find_built["icon"]
	_find_field.custom_minimum_size.x = find_field_width()
	for box_name: String in ["normal", "focus", "read_only"]:
		_find_field.remove_theme_stylebox_override(box_name)
	if _find_mark != null:
		_find_mark.visible = false
	if not _text_labels:
		return
	_find_field.placeholder_text = EventSheetL10n.translate("Find")
	# The magnifier leads the word, the way a search field reads: a mark inside the field's left
	# edge, with the field's own boxes widened on that side so the typed text starts after it.
	var icon: Texture2D = EventSheetACEIcons.editor_icon("Search")
	if icon == null:
		_find_field.right_icon = icon
		return
	_find_field.right_icon = null
	var mark_size: float = float(EventSheetPalette.scaled(12))
	var inset: float = float(EventSheetPalette.scaled(6))
	if _find_mark == null:
		_find_mark = TextureRect.new()
		_find_mark.name = "EventSheetFindMark"
		_find_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_find_mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_find_mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_find_field.add_child(_find_mark, false, Node.INTERNAL_MODE_FRONT)
	_find_mark.texture = icon
	_find_mark.modulate = Color(1.0, 1.0, 1.0, 0.6)
	_find_mark.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_find_mark.offset_left = inset
	_find_mark.offset_right = inset + mark_size
	_find_mark.offset_top = -mark_size * 0.5
	_find_mark.offset_bottom = mark_size * 0.5
	_find_mark.visible = true
	for box_name: String in ["normal", "focus", "read_only"]:
		var base: StyleBox = _find_field.get_theme_stylebox(box_name)
		if base == null:
			continue
		var widened: StyleBox = base.duplicate() as StyleBox
		widened.content_margin_left = maxf(base.get_margin(SIDE_LEFT), 0.0) + inset + mark_size
		_find_field.add_theme_stylebox_override(box_name, widened)


## How wide the Find field is drawn when there is room.
func find_field_width() -> float:
	return float(EventSheetPalette.scaled(FIND_FIELD_WIDTH)) if _text_labels else float(_find_built["width"])


## Where the open-sheet tabs sit: over the strip when the active theme stacks them that way
## (tabs_above_toolbar), under it otherwise - the order the dock was built in. A move of the one
## TabBar inside the dock's own column, so every signal and reference stays as it was.
func _apply_tab_position() -> void:
	var tab_bar: TabBar = _dock._tab_bar if _dock != null else null
	if tab_bar == null or _toolbar_ref == null or tab_bar.get_parent() != _toolbar_ref.get_parent():
		return
	var column: Node = _toolbar_ref.get_parent()
	var above: bool = tab_bar.get_index() < _toolbar_ref.get_index()
	# Either way the target is the strip's own index: taken out from below, the tabs land over it;
	# taken out from above, the strip moves up one and the tabs land straight under it.
	if EventSheetActiveTheme.active().tabs_above_toolbar != above:
		column.move_child(tab_bar, _toolbar_ref.get_index())


## The open tab's top edge in the theme's accent, drawn by the tab bar's own selected-tab style with
## a two-pixel top border - a stylebox, never a control. A clear token takes the override off, so
## every theme that does not state the edge keeps the tab exactly as the editor draws it.
func _apply_tab_edge() -> void:
	var tab_bar: TabBar = _dock._tab_bar if _dock != null else null
	if tab_bar == null:
		return
	tab_bar.remove_theme_stylebox_override("tab_selected")
	var edge: Color = EventSheetActiveTheme.chrome().active_tab_edge_color
	if edge.a <= 0.0:
		return
	var base: StyleBox = tab_bar.get_theme_stylebox("tab_selected")
	# A bare TabBar in the editor carries no selected-tab box of its own, so Godot's built-in one (a
	# 60% black plate) comes back - near-black behind dark text on a light editor. The editor's tab
	# container does state one, in the editor's own greys; a light editor borrows it.
	if EventSheetEditorThemeDeriver.is_light_base(EventSheetEditorThemeDeriver.running_editor_base()):
		# A control outside the tree asks the engine's defaults, not the editor's theme: wait for it.
		if not tab_bar.is_inside_tree():
			if not tab_bar.tree_entered.is_connected(_apply_tab_edge):
				tab_bar.tree_entered.connect(_apply_tab_edge, CONNECT_ONE_SHOT)
			return
		if tab_bar.has_theme_stylebox("tab_selected", "TabContainer"):
			base = tab_bar.get_theme_stylebox("tab_selected", "TabContainer")
	var edged: StyleBoxFlat = null
	if base is StyleBoxFlat:
		edged = (base as StyleBoxFlat).duplicate() as StyleBoxFlat
	else:
		edged = StyleBoxFlat.new()
		edged.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		if base != null:
			for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				edged.set_content_margin(side, base.get_content_margin(side))
	edged.border_width_left = 0
	edged.border_width_right = 0
	edged.border_width_bottom = 0
	edged.border_width_top = EventSheetPalette.scaled(2)
	edged.border_color = edge
	tab_bar.add_theme_stylebox_override("tab_selected", edged)


## Every word of the strip and of the open-sheet tabs stays readable on the box it sits on. The strip
## wears the editor's own button and tab styles, and an editor whose fonts are set to the light colour
## on a light base hands out white words on white boxes: the strip's Menu, Code and Both buttons went
## blank. A word the editor already draws readably is left exactly as it is, so a dark editor and an
## ordinary light one see no change. Asked again on every theme change, after its own inks are taken off.
func keep_strip_readable() -> void:
	_strip_ink_queued = false
	if _toolbar_ref == null or not _toolbar_ref.is_inside_tree():
		return
	var backdrop: Color = EventSheetEditorThemeDeriver.running_editor_base()
	if backdrop.a <= 0.0:
		backdrop = _toolbar_ref.get_theme_color("base_color", "Editor")
	for found: Node in _toolbar_ref.find_children("*", "Button", true, false):
		keep_readable(found as Control, BUTTON_INK_SLOTS, backdrop)
	for found: Node in _toolbar_ref.find_children("*", "LineEdit", true, false):
		keep_readable(found as Control, LINE_EDIT_INK_SLOTS, backdrop)
	var tab_bar: TabBar = _dock._tab_bar if _dock != null else null
	if tab_bar != null:
		keep_readable(tab_bar, TAB_INK_SLOTS, backdrop)


var _strip_ink_queued: bool = false


## A theme change reaches the strip before its buttons, so the check waits for the end of the frame,
## once however many notifications the change sends.
func _queue_strip_ink() -> void:
	if _strip_ink_queued:
		return
	_strip_ink_queued = true
	keep_strip_readable.call_deferred()


## The font slots a strip button draws its word in, each beside the box it is drawn on.
const BUTTON_INK_SLOTS: Array = [
	["font_color", "normal"], ["font_hover_color", "hover"], ["font_pressed_color", "pressed"],
	["font_hover_pressed_color", "hover_pressed"], ["font_focus_color", "normal"],
]
## The same for the strip's fields (Quick add, Find): the typed words and the hint.
const LINE_EDIT_INK_SLOTS: Array = [["font_color", "normal"], ["font_placeholder_color", "normal"]]
## The same for a tab bar's tabs.
const TAB_INK_SLOTS: Array = [
	["font_selected_color", "tab_selected"], ["font_unselected_color", "tab_unselected"],
	["font_hovered_color", "tab_hovered"],
]
## Below this contrast ratio a word is redrawn in a readable ink: the usual floor for large text.
const STRIP_INK_MIN_CONTRAST: float = 3.0
## The slots of a control whose colour this file set, so the next theme change can take them off first.
const STRIP_INK_META: StringName = &"eventsheet_strip_inks"


## Takes off the inks set here before, then sets a readable one on every `[slot, box]` of `control`
## whose word stands out from its box by less than STRIP_INK_MIN_CONTRAST. A slot with a colour of its
## own (the view switch's accent) is the owner's to choose and is left alone. A flat button, or a box
## that draws nothing, puts the word on `backdrop`.
static func keep_readable(control: Control, slots: Array, backdrop: Color) -> void:
	if control == null:
		return
	var ours: PackedStringArray = control.get_meta(STRIP_INK_META, PackedStringArray())
	for slot: String in ours:
		control.remove_theme_color_override(slot)
	var set_now: PackedStringArray = PackedStringArray()
	for pair: Array in slots:
		var slot: String = pair[0]
		if control.has_theme_color_override(slot):
			continue
		var fill: Color = _fill_behind(control, str(pair[1]), backdrop)
		var ink: Color = control.get_theme_color(slot)
		var readable: Color = readable_strip_ink(ink, fill)
		if readable != ink:
			control.add_theme_color_override(slot, readable)
			set_now.append(slot)
	if set_now.is_empty():
		control.remove_meta(STRIP_INK_META)
	else:
		control.set_meta(STRIP_INK_META, set_now)


## The colour a word of `control` is drawn on in the state whose box is `box_name`.
static func _fill_behind(control: Control, box_name: String, backdrop: Color) -> Color:
	if control is Button and (control as Button).flat:
		return backdrop
	if not control.has_theme_stylebox(box_name):
		return backdrop
	var box: StyleBox = control.get_theme_stylebox(box_name)
	if not box is StyleBoxFlat or not (box as StyleBoxFlat).draw_center:
		return backdrop
	var bg: Color = (box as StyleBoxFlat).bg_color
	return backdrop.lerp(Color(bg.r, bg.g, bg.b, 1.0), bg.a)


## `ink` itself when a word drawn in it stands out from `fill`, else black or white, whichever stands
## out more, at the editor's usual strength for a word.
static func readable_strip_ink(ink: Color, fill: Color) -> Color:
	var opaque_fill: Color = Color(fill.r, fill.g, fill.b, 1.0)
	var shown: Color = opaque_fill.lerp(Color(ink.r, ink.g, ink.b, 1.0), ink.a)
	if EventSheetEditorThemeDeriver.contrast_ratio(shown, opaque_fill) >= STRIP_INK_MIN_CONTRAST:
		return ink
	var dark: Color = Color(0.0, 0.0, 0.0, 0.85)
	var light: Color = Color(1.0, 1.0, 1.0, 0.85)
	var on_dark: float = EventSheetEditorThemeDeriver.contrast_ratio(opaque_fill.lerp(Color.BLACK, dark.a), opaque_fill)
	var on_light: float = EventSheetEditorThemeDeriver.contrast_ratio(opaque_fill.lerp(Color.WHITE, light.a), opaque_fill)
	return dark if on_dark >= on_light else light


## The Sentences menu: the three variable-row modes as a radio (ticked on the one every pane reads
## at), then Words…. Refilled on every open, so the tick always shows the live dial.
func _build_sentences_menu(toolbar: HFlowContainer) -> MenuButton:
	var sentences: MenuButton = MenuButton.new()
	sentences.name = "EventSheetSentencesMenu"
	sentences.text = "%s ▾" % EventSheetL10n.translate("Sentences")
	sentences.tooltip_text = EventSheetL10n.translate(
		"How the sheet reads: variable rows as sentences, as their GDScript declaration, or both - and every word the sheet lets you choose.")
	sentences.set_meta(LABEL_META_KEY, "Sentences")
	sentences.flat = true
	# Tab reaches it, like the Menu: a MenuButton otherwise defaults to accessibility-only focus.
	sentences.focus_mode = Control.FOCUS_ALL
	var popup: PopupMenu = sentences.get_popup()
	popup.about_to_popup.connect(func() -> void: _fill_sentences_menu(popup))
	popup.id_pressed.connect(func(id: int) -> void:
		if id == SENTENCES_WORDS_ID:
			_dock.open_words_settings()
		elif id >= 0 and id < EventSheetCodeEcho.VIEW_LABELS.size():
			_dock.set_variable_row_view(id))
	toolbar.add_child(sentences)
	return sentences


## The Sentences menu's items, rebuilt on every open: a heading, the variable-row modes as a radio
## ticked on the one the active pane reads at, then Words….
func _fill_sentences_menu(popup: PopupMenu) -> void:
	popup.clear()
	popup.add_separator(EventSheetL10n.translate("Variable rows"))
	var active_view_mode: int = (_dock.variable_row_view() if _dock != null
		else EventSheetCodeEcho.VIEW_BOTH)
	for mode: int in EventSheetCodeEcho.VIEW_LABELS.size():
		popup.add_radio_check_item(view_mode_label(mode), mode)
		popup.set_item_checked(popup.get_item_index(mode), mode == active_view_mode)
	popup.add_separator()
	popup.add_item(EventSheetL10n.translate("Words…"), SENTENCES_WORDS_ID)


## The word a menu shows for one variable-row view mode, translated. Spelled as literal calls rather
## than a lookup into the mode names, so the translation harvester sees every word a menu can show.
static func view_mode_label(mode: int) -> String:
	match mode:
		EventSheetCodeEcho.VIEW_SENTENCE:
			return EventSheetL10n.translate("sentence")
		EventSheetCodeEcho.VIEW_CODE:
			return EventSheetL10n.translate("code")
	return EventSheetL10n.translate("both")


## Undo and Redo grey out when there is nothing to undo or redo, the way Godot's own toolbars do.
## Called from the dock's undo funnel - the one place every edit, undo, redo and history clear
## passes through - so the two icons never claim a history the sheet does not have.
func refresh_history_buttons() -> void:
	if _dock == null:
		return
	if _undo_button != null:
		_undo_button.disabled = not _dock._undo_redo_adapter.has_undo()
	if _redo_button != null:
		_redo_button.disabled = not _dock._undo_redo_adapter.has_redo()


## Makes sure a control on the strip can actually be seen before something points at it: a tutorial
## step that pulses "Add Action" while the strip rests would pulse a hidden button. Answers whether
## the control belongs to this strip at all.
##
## THIS IS NOT A CHOICE, so it does not overwrite one. It used to call set_full_toolbar(true), which
## wrote eventsheets_full_toolbar into the project's metadata and never put it back - so following a
## Manual link that points at a hidden button permanently expanded a strip the reader had chosen to
## rest, with nothing to undo it. The strip is expanded for as long as it takes to look at the thing
## being pointed at; the remembered choice is untouched, the chevron rests it again, and reopening
## the project rests it on its own.
func reveal_control(control: Control) -> bool:
	if _toolbar_ref == null or control == null or control.get_parent() != _toolbar_ref:
		return false
	if control.visible:
		return true
	_full_toolbar = true
	_revealed = control
	_apply_toolbar_expansion()
	if _dock != null:
		_dock._set_status(EventSheetL10n.translate("Showing every button so this one can be pointed at - your resting toolbar is still remembered. The chevron rests it again."))
	return true


## The reader's own resting/expanded choice, which is what gets remembered for the project. Not
## always what the strip is SHOWING: something that points at a hidden button expands the strip
## without deciding anything.
func remembered_full_toolbar() -> bool:
	return _remembered_full_toolbar


## The narrowest the RESTING strip can be drawn without wrapping: every resting control's own
## minimum width plus the separations between them. HFlowContainer answers its combined minimum size
## as the widest single child (it is allowed to wrap), so the resting row's width has to be added up
## rather than asked for.
func resting_minimum_width() -> float:
	if _toolbar_ref == null:
		return 0.0
	var separation: int = _toolbar_ref.get_theme_constant("h_separation")
	var total: float = 0.0
	var counted: int = 0
	for child: Node in _toolbar_ref.get_children():
		var control: Control = child as Control
		if control == null or not _resting_controls.has(control):
			continue
		total += control.get_combined_minimum_size().x
		counted += 1
	return total + float(separation) * float(maxi(counted - 1, 0))


## The stored choice, read the way every other per-project editor choice here is read: a NON-null
## sentinel default, because a missing key with a null default prints an editor ERROR on a fresh
## project. Anything that is not a stored bool means "nobody chose", and nobody choosing means rest.
func _stored_full_toolbar() -> bool:
	var settings: Object = EventSheetEditorSettings.current()
	if settings == null:
		return false
	var stored: Variant = settings.call("get_project_metadata", "eventsheets", FULL_TOOLBAR_META_KEY, "")
	return stored if stored is bool else false


## The Run Tests… window, built the first time it is asked for and kept afterwards. Loaded by path
## so the editor's boot path never carries it (the boot-lazy gate) and nothing here names the class.
var _test_report_panel: RefCounted = null


## The Replay Recorder window, built the first time it is asked for and kept afterwards. Loaded by
## path so the editor's boot path never carries it.
var _replay_recorder_panel: RefCounted = null


func _open_replay_recorder() -> void:
	if _replay_recorder_panel == null:
		_replay_recorder_panel = load("res://addons/eventsheet/editor/dock/replay_recorder_panel.gd").new()
		_replay_recorder_panel.init(_dock)
	_replay_recorder_panel.open()


func _open_run_tests() -> void:
	if _test_report_panel == null:
		_test_report_panel = load("res://addons/eventsheet/editor/dock/test_report_panel.gd").new()
		_test_report_panel.init(_dock)
	_test_report_panel.open()


## The words an icon-only button stands for, kept in its own meta so anything that addresses a
## toolbar control by its label (a tutorial's pulse) still finds it once the words come off the face.
const LABEL_META_KEY: String = "eventsheets_toolbar_label"
## The name of the editor icon a strip button was built with.
const ICON_META_KEY: StringName = &"eventsheets_toolbar_icon"


## Adds a one-click toolbar button wired to `callable`, with an optional editor icon.
## Returns the button so callers that need to gate/restyle it can keep a reference.
## (Moved verbatim from the dock; targets the toolbar passed in rather than a member.)
##
## `icon_only` drops the words from the face and leaves the icon to carry it - and only when the icon
## actually arrived. `glyph` is what an icon-only face falls back to when no icon did: a headless run
## has no editor theme at all, and a one-character glyph keeps a row of icons reading as a row of
## icons instead of as two pictures and a word. A face with neither an icon nor a glyph keeps its
## words, so a button never becomes a blank rectangle nobody can name.
func _add_toolbar_button(toolbar: HFlowContainer, text: String, callable: Callable, tooltip: String = "", editor_icon: String = "", icon_only: bool = false, glyph: String = "") -> Button:
	var button: Button = Button.new()
	button.text = text
	button.tooltip_text = tooltip
	# The words stay on the button's own meta whatever the face ends up wearing, so anything that
	# addresses a toolbar control by its label (a tutorial's pulse) still finds it.
	button.set_meta(LABEL_META_KEY, text)
	button.set_meta(ICON_META_KEY, editor_icon)
	# Editor icons make the toolbar read as part of Godot. The seam answers null headlessly and for
	# a name the running theme does not carry, and derives the one arrow Godot ships without a twin.
	var icon: Texture2D = EventSheetEditorIcons.icon(editor_icon)
	if icon != null:
		button.icon = icon
		if icon_only:
			button.text = ""
	elif icon_only and not glyph.is_empty():
		button.text = glyph
	button.pressed.connect(callable)
	# The button remembers which of the editor's files made it, so Ctrl+Shift+Alt on it opens
	# that file as a sheet at the row that names these words. Nothing is written outside the editor's
	# own repo, so a game project's toolbar carries no extra bytes.
	EventSheetBuiltHere.mark(button, THIS_FILE_PATH, text)
	toolbar.add_child(button)
	return button


func _add_toolbar_separator(toolbar: HFlowContainer) -> void:
	var sep: VSeparator = VSeparator.new()
	toolbar.add_child(sep)


## Whether the View menu's Show Events in the Scene is on: read off the setting, so the menu does not compile the facts.
static func _scene_events_enabled() -> bool:
	return bool(ProjectSettings.get_setting(SCENE_EVENTS_SETTING, false))


## The Add menu's block items, one per kind the registry offers right now. The items numbered 100 and
## up are taken out and made again, each carrying its kind's id, and the palette's "Add ..." command
## of a kind that has gone is taken back.
func fill_block_kind_items(add_popup: PopupMenu) -> void:
	for index: int in range(add_popup.item_count - 1, -1, -1):
		if add_popup.get_item_id(index) >= 100:
			add_popup.remove_item(index)
	var kinds: Array[EventSheetBlockKind] = EventSheetBlockRegistry.addable_kinds()
	var titles: PackedStringArray = PackedStringArray()
	for kind_index: int in range(kinds.size()):
		var kind: EventSheetBlockKind = kinds[kind_index]
		# Kind TITLES localise (a pack can ship a CSV for its block names); kind_ids never do.
		add_popup.add_item("%s…" % EventSheetL10n.translate(kind.title), 100 + kind_index)
		add_popup.set_item_metadata(add_popup.item_count - 1, kind.kind_id)
		# And one command on Godot's own Command Palette, so a block kind is reachable from there too.
		var palette_kind_id: String = kind.kind_id
		var palette_title: String = "Add %s…" % kind.title
		titles.append(palette_title)
		DOCK_REGISTRY.register_palette_command(palette_title, func() -> void: _dock._open_custom_block_add(palette_kind_id))
	for old_title: String in _block_palette_titles:
		if not titles.has(old_title):
			DOCK_REGISTRY.unregister_palette_command(old_title)
	_block_palette_titles = titles

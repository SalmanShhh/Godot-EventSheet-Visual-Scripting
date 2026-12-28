# EventSheet - ACE Picker dialog component
# Owns the picker window, search field, grouped/filtered tree, and mode-aware filtering.
# Use open() to show it and connect to ace_selected to receive the chosen ACEDefinition.
#
# Event-sheet-style presentation:
#  - Entries are grouped by Godot node type (ACEDefinition.metadata.node_type) when set,
#    otherwise by category. With no query every section starts COLLAPSED (a scannable table
#    of contents - pick the object, then browse its verbs); searching rebuilds expanded.
#  - Each row carries a small dot in its ACE type's role colour (trigger purple, condition
#    teal, action amber, expression magenta - the sheet's own lane colours), and its tooltip
#    is prefixed with the type, e.g. "[Condition]  Is on floor". Featured rows are bold with
#    a leading star.
#  - In event-creation modes the node-type sections are pre-declared (always present) and,
#    while searching, empty sections are hidden so only matching groups remain.
@tool
class_name ACEPickerDialog
extends RefCounted

## The pack map on its own, not through the public API: naming `EventSheets` from this file compiled
## about 78 more scripts, the Doctor among them, into the first click on Add.
const SceneObjects := preload("res://addons/eventsheet/editor/dock/scene_objects.gd")
const RowSearch := preload("res://addons/eventsheet/editor/row_search.gd")
const PACK_DIRECTORIES := preload("res://addons/eventsheet/api/pack_directories.gd")
const ReadingDoors := preload("res://addons/eventsheet/editor/interaction/reading_doors.gd")

## Emitted when the user double-clicks or activates a definition in the picker.
## context is the same dictionary passed to open().
signal ace_selected(definition: ACEDefinition, context: Dictionary)
## The reader asked to read more about the highlighted verb (the "Open <Pack>'s guide" link
## affordance). Emitted, never acted on here: where that reading happens is the docs surface's
## call, not the picker's.
signal guide_requested(definition: ACEDefinition)

## Emitted when the reader presses the "?" on an entry. The Manual is where that is answered; this
## dialog only says which verb was asked about.
signal help_requested(definition: ACEDefinition)
## Emitted when the reader presses the "?" on a section heading, with the Manual page for that whole
## group of words. The picker stays open; the host opens the page.
signal section_help_requested(doc_id: String)

## Emitted when the reader takes the Add event dialog's first entry, "(none - runs every frame)".
## A blank event is a real event with no condition of its own, so there is no definition to hand over -
## only the context the dialog was opened with, which says where the new event goes.
signal blank_event_selected(context: Dictionary)
## Emitted when the reader keeps a typed line of GDScript as a line of code: no row writes it, so it
## stays the block a pasted line becomes.
signal gdscript_line_kept(line: String, context: Dictionary)

## Emitted instead of ace_selected when the picked entry is behind a fixable precondition (a
## missing node, Tool switched off - see EventSheetPickerGates): the dock performs the fix and
## then carries on to the row the reader wanted.
signal gate_fix_requested(gate: Dictionary, definition: ACEDefinition, context: Dictionary)

## Emitted when the reader picks a RECIPE off the empty-result shelf: a whole worked example from
## the guides, inserted into the open sheet as real rows (see EventSheetPickerRecipes).
signal recipe_insert_requested(recipe: Dictionary)

## Emitted from a global's right-click, Global settings…: the script that global runs. The form that
## changes it is the dock's; the picker has closed by then, because the form opens that file.
signal global_settings_requested(script_path: String)
## A library pack picked from the empty-search shelf: the dock opens the Behaviour library window on it.
## Nothing is added from the picker itself.
signal library_pack_requested(pack_dir: String)

## Recents (familiar ACEs surface first): last-used ACE ids, newest first. Persisted PER-USER and
## PER-PROJECT in a user:// file - NOT project.godot: recents change on every ACE use and would churn
## the version-controlled file constantly (Favorites live in ProjectSettings because they change rarely).
static var _recent_ace_ids: PackedStringArray = PackedStringArray()
static var _recents_loaded: bool = false
const RECENT_ACES_CAP := 8
const RECENTS_FILE := "user://eventforge_picker_recents.cfg"

## ⭐ Favorites persist in ProjectSettings - per-project and PR-shareable, like the
## composition policy. Right-click a picker entry to pin/unpin.
const FAVORITES_SETTING := "eventsheets/picker/favorites"
## Marks an object-card entry as "hidden class, select to restore" rather than a scope target.
const UNHIDE_PREFIX := "unhide:"

## The page the 3D verbs are filed on. A category starting with this names a page and a section
## ("3D: Move & Turn"), and is filed as one even though the row is also scoped to a node type.
const SPATIAL_PAGE_PREFIX := "3D: "

## The page Godot's own draw_* calls are filed on ("Drawing: Godot calls"), kept as a Drawing page for the
## same reason: the rows are scoped to a CanvasItem so only a node that can draw is offered them, and a
## reader looking for drawing looks under Drawing, not under every verb a CanvasItem has.
const DRAWING_PAGE_PREFIX := "Drawing: "

## Marks an object-page entry as "one of the open script's own functions - insert a call to it"
## rather than a scope target. The rest of the string is the GDScript function name.
const FUNCTION_PREFIX := "function:"

## Marks the last entry of the object page: the door to the full list, the page the Add Event button
## opened before the object page, with Favourites and Recent beside it. The entry is the door itself, so
## picking it leaves the page rather than scoping to an object.
const BROWSE_ALL_META := "browse_every_row"

## Marks an object-page entry as one of the SCENE'S OWN scene-unique nodes - the `%HealthBar` Godot
## itself hands out. The rest of the string is `<name>|<class>`, which is everything the scope needs:
## the spelling the row will address the node by, and the class whose vocabulary it may take.
const UNIQUE_PREFIX := "unique:"
## A value an event already asked the type of ("body is an Enemy"): picking it offers that class's own members.
const NARROW_PREFIX := "narrow:"
## Where a Functions entry stashes the function it targets, so the single commit path can pre-fill
## the Call Function parameters instead of needing a second dispatch table.
const FUNCTION_META_KEY := "eventsheet_function_name"

## The three things a row built FOR one node of the open scene carries: the node it is
## aimed at (pre-filled into the params dialog, exactly as a Functions entry pre-fills its function),
## the shelf it is offered on, and the group that shelf sits in. Metadata rather than fields, because
## the copy is a picker entry and the row it makes is the ordinary node-scoped row with its target
## answered.
const SCENE_TARGET_META := "eventsheet_light_target"
const SCENE_SHELF_META := "eventsheet_light_shelf"
const SCENE_GROUP_META := "eventsheet_light_group"

## And the values a shelf entry answers BESIDES its node - a Dictionary of param id to value, merged
## into the params dialog exactly as the target is. An effect entry is built for one dial as well as
## for one node, so both are answered before the dialog opens and the reader edits the value.
const SCENE_PREFILL_META := "eventsheet_scene_prefill"

## Where the LIGHTING NODES of the open scene are offered: one folder per kind of thing,
## one sub-folder per node. The sixteen Core lighting actions and the per-class groups are untouched
## beside them - these are the shelves for "which of MY lights", which is the question a reader
## actually arrives with, and its two neighbours for the darkness and the atmosphere.
const LIGHTS_GROUP := "Lights in this scene"
const DARKNESS_GROUP := "Darkness in this scene"
const ATMOSPHERE_GROUP := "Atmosphere in this scene"

## The shelves themselves: the group each is titled with, and the class of node it offers.
## An empty `root` means "any light", which is asked of ClassDB rather than of a list, so a light
## class the engine adds - or one a project subclasses - is on the shelf without an edit here.
const SCENE_SHELVES: Array[Dictionary] = [
	{"group": LIGHTS_GROUP, "root": ""},
	{"group": DARKNESS_GROUP, "root": "CanvasModulate"},
	{"group": ATMOSPHERE_GROUP, "root": "WorldEnvironment"},
]

## Where the EFFECTS of the open scene are offered: one folder per node wearing a shader material,
## named with the shader it runs, holding one entry per dial that shader declares. The frozen
## free-string Effects rows sit beside them on their own shelf, because they are still exactly right
## for a material that only exists at run time - a name nothing can check is a name nobody should be
## made to pretend was checked.
const EFFECTS_GROUP := "Effects in this scene"

## The picker category the effect rows are filed under.
const EFFECTS_CATEGORY := "Effects"

## The separator between a shelf entry's facts - the middle dot every other two-fact reading in the
## editor uses.
const SHELF_BULLET := "·"

## Simple Mode (the newcomer view) hides the advanced "drop to code" + debug ACEs from the picker,
## so beginners aren't shown Run GDScript / Evaluate / Breakpoint / Assert / Print Rich. Keyed by
## "provider_id::ace_id" (definition.id == the descriptor's ace_id - see ace_adapter.gd).
const _SIMPLE_MODE_DENYLIST := {
	"Core::RunGDScript": true,
	"Core::EvaluateGDScript": true,
	"Core::EvaluateExpression": true,
	"Core::Breakpoint": true,
	"Core::Assert": true,
	"Core::PrintRich": true,
}


static func favorite_ids() -> PackedStringArray:
	if ProjectSettings.has_setting(FAVORITES_SETTING):
		return PackedStringArray(ProjectSettings.get_setting(FAVORITES_SETTING))
	return PackedStringArray()


static func toggle_favorite(provider_id: String, ace_id: String) -> bool:
	var favorites: PackedStringArray = favorite_ids()
	var favorite_key: String = "%s/%s" % [provider_id, ace_id]
	var existing: int = favorites.find(favorite_key)
	if existing >= 0:
		favorites.remove_at(existing)
	else:
		favorites.append(favorite_key)
	ProjectSettings.set_setting(FAVORITES_SETTING, favorites if not favorites.is_empty() else null)
	if Engine.is_editor_hint():
		ProjectSettings.save()
	return existing < 0


## True when `query`'s characters appear in order inside `text` (case/space-insensitive)
## - the power user's "stt" reflex from event-sheet/GDevelop pickers.
static func fuzzy_match(query: String, text: String) -> bool:
	var needle: String = query.to_lower().replace(" ", "")
	var haystack: String = text.to_lower().replace(" ", "")
	if needle.is_empty():
		return false
	var position: int = 0
	for character in needle:
		position = haystack.find(character, position)
		if position < 0:
			return false
		position += 1
	return true


## Records a use (newest first, deduped, capped) - drives the ★ Recent picker section, and survives
## an editor restart (persisted to the per-user recents file).
static func note_recent(provider_id: String, ace_id: String) -> void:
	load_recents()
	var recent_key: String = "%s/%s" % [provider_id, ace_id]
	var existing_recent: int = _recent_ace_ids.find(recent_key)
	if existing_recent >= 0:
		_recent_ace_ids.remove_at(existing_recent)
	_recent_ace_ids.insert(0, recent_key)
	if _recent_ace_ids.size() > RECENT_ACES_CAP:
		_recent_ace_ids.resize(RECENT_ACES_CAP)
	_save_recents()


## One recents entry per project, keyed by a hash of the project path, so a single editor's recents
## file never leaks ACEs between projects.
static func _recents_project_key() -> String:
	return ProjectSettings.globalize_path("res://").sha1_text()


## Hydrates this project's recents from the user:// file once per session (a no-op afterwards, and
## outside the editor where persistence is meaningless - keeps the headless suite side-effect-free).
static func load_recents() -> void:
	if _recents_loaded:
		return
	_recents_loaded = true
	if not Engine.is_editor_hint():
		return
	var config: ConfigFile = ConfigFile.new()
	if config.load(RECENTS_FILE) != OK:
		return
	var stored: Variant = config.get_value("recents", _recents_project_key(), PackedStringArray())
	if stored is PackedStringArray:
		_recent_ace_ids = stored


static func _save_recents() -> void:
	if not Engine.is_editor_hint():
		return
	var config: ConfigFile = ConfigFile.new()
	config.load(RECENTS_FILE)  # preserve other projects' recents already in the file
	config.set_value("recents", _recents_project_key(), _recent_ace_ids)
	if config.save(RECENTS_FILE) != OK:
		push_warning("EventSheets: couldn't save picker recents to %s - they last only this session." % RECENTS_FILE)

## Node-type sections pre-declared at the top of the "Add Event" picker, in order.
const EVENT_PICKER_GROUPS: Array[String] = [
	"CharacterBody2D", "Area2D", "Node2D", "RigidBody2D", "Timer", "AnimationPlayer"
]

## Categories nest one level on this separator ("Variables: Array" is an Array folder inside the
## Variables section). The spelling lives with the icons, which split categories the same way.
const SUBCATEGORY_SEPARATOR: String = EventSheetACEIcons.SUBCATEGORY_SEPARATOR

## Categories deliberately left without a section icon, because nothing in the editor theme fits
## yet. The one list both the icon check tool and the suite read, so a category is only ever
## unmapped on purpose.
const UNMAPPED_ICON_CATEGORIES: Array[String] = []

## The hand-picked category icons. One table, kept beside the icon lookups that read it - the sheet's
## rows draw the same section icons the picker does.
const CATEGORY_EDITOR_ICONS: Dictionary = EventSheetACEIcons.CATEGORY_EDITOR_ICONS

# Group-header colours (by group kind).
const GROUP_COLOR_NODE_TYPE := Color("#e0b070")  # amber - Godot class sections
const PROJECT_HEADER_META := "__your_project__"
## The head of the project's own classes, which lead every object list as a tree of kinds.
const CLASSES_HEADER_META := "__your_classes__"
const CLASS_KINDS_PATH := "res://addons/eventsheet/editor/dock/class_kinds.gd"
const SENTENCE_BOX_PATH := "res://addons/eventsheet/editor/dock/sentence_box.gd"
const SCENE_PAGE_PATH := "res://addons/eventsheet/editor/dock/picker_scene_page.gd"
const SCRIPT_READER_PATH := "res://addons/eventsheet/ace/script_reader.gd"
const GROUP_COLOR_CUSTOM := Color("#c79bf0")      # purple - custom / runtime providers
const GROUP_COLOR_NEUTRAL := Color("#9aa1ad")     # neutral muted - other categories
# Used by the ƒx expression autocomplete (ace_params_dialog) to tint expression fragments. The ACE
# picker itself no longer tints rows by type (Create-New-Node style - the per-row icon carries that).
const ITEM_COLOR_EXPRESSION := Color("#c79bf0") # soft purple

var _window: ConfirmationDialog = null
var _search: LineEdit = null
# Object-first front page state: the object tree, its holder page, the breadcrumb back
# button, the classic body's holder (to swap visibility), and the provider scope ("" = all).
var _objects_page: Control = null
var _objects_tree: Tree = null
var _objects_back: Button = null
var _body_holder: Control = null
## The least height of the panes and the list, less the "Read as" line while that is shown.
const BODY_HEIGHT := 340.0
var _object_filter_provider: String = ""
## The scene-unique node the object step picked, as {"name", "class"}, or {} when the scope is an
## ordinary object card. It is kept beside the provider scope rather than folded into it because it
## answers a second question the provider cannot: WHICH node of that class every scoped row is aimed
## at, which is what the picked entry's `%Name` becomes on the row.
var _unique_scope: Dictionary = {}
var _tree: Tree = null
## The open scene's nodes: the first page's section, one picked node's rows, and what a search finds.
var _scene_page: RefCounted = null
## Favorites and Recent beside the list, stood down while one node's rows are listed.
var _side: Control = null
## The one explanatory foot: what the highlighted entry is (or, with nothing highlighted, what this
## window is for), the line it ships as, and the other engine's name a search found it by.
var _help_strip: EventSheetPopupUI.HelpStrip = null
var _also_called: Label = null
## The event the pick lands on, above the search ("Is on floor - the action you pick lands here").
var _band: EventSheetPopupUI.RowBand = null
## Returns the label for the highlighted verb's "read more" link ("Open Quest's guide"), or "" for
## none. Left unset, the strip never offers one.
var _guide_label_provider: Callable = Callable()
var _favorites_list: Tree = null
var _recent_list: Tree = null
var _favorite_button: Button = null
var _add_button: Button = null
var _selected_definition: ACEDefinition = null
## The search's answer for what is typed: the row Enter adds (null for none), and the quiet line naming the
## words that were read as something of yours or as another word.
var _lead_item: TreeItem = null
var _lead_ruled: bool = false
var _read_as: Label = null
## Where a behaviour library row is checked against: a pack the project holds is never offered. A test's seam.
var library_project_root: String = EventSheetPackLibrary.PROJECT_ROOT
## What one open of the window worked out once for its searches.
var _search_cache: Dictionary = {}
## What the quick add box's search has read, kept while the box is open (see quick_reset).
var _quick_cache: Dictionary = {}
var _quick_variables: Array[Dictionary] = []
var _quick_variables_derived: bool = false
## The effect dials of the open scene's materials, from the last gathering: they decide how rows are filed.
var _gathered_dials: Array[ACEDefinition] = []
## True while the highlighted entry is the Add event dialog's "(none - runs every frame)" row,
## which carries no definition of its own. Add / Enter commit a blank event while it is set.
var _blank_event_highlighted: bool = false
## The row a typed line of GDScript read as, held between the search that read it and the pick that
## uses it: the tree item that offers it, and what the line said ({definition, params, line}). Empty
## when what is typed is words.
var _from_code_item: TreeItem = null
var _from_code_answer: Dictionary = {}
## The line a "Keep as a GDScript line" entry holds while that entry is the highlighted one.
var _selected_keep_line: String = ""

## What this refresh knows about the open sheet and its scene, computed once per tree rebuild and
## read per entry (see EventSheetPickerGates.context_for). Empty until the first refresh.
var _gate_context: Dictionary = {}

## The Add button's everyday label, so a gated entry can borrow the button for its fix and hand
## it back.
var _add_default_label: String = "Add"

## The recipe highlighted on the empty-result shelf, if any - committed by the same Add button.
var _selected_recipe: Dictionary = {}
## The library pack highlighted on the empty-search shelf, as {"dir", "name", "said"}, or empty.
var _selected_library_pack: Dictionary = {}
## True while a search is waiting for a worker thread to finish reading.
var _waiting_for_reads: bool = false
## True while the list on screen is an empty-result shelf that a read still under way will add rows to.
var _shelf_awaits_reads: bool = false
var _tree_context_menu: PopupMenu = null
var _tree_context_definition: ACEDefinition = null
var _context: Dictionary = {}
var _registry: EventSheetACERegistry = null


## Initialise and attach the picker window to parent_node.
## Must be called before open().
func init_dialog(parent_node: Node, registry: EventSheetACERegistry) -> void:
	_registry = registry
	# The node the picker hangs on IS the dock, and the dock owns the open sheet - so the Functions
	# page reads `get_current_sheet()` off it directly and follows the active tab with no extra
	# wiring to keep in sync.
	_host_node = parent_node
	load_recents()  # hydrate this project's persisted recents before the ★ Recent pane first draws
	if _window != null:
		return
	# A ConfirmationDialog (not a bare Window) so the picker gets the same editor-themed panel,
	# title bar, and OK/Cancel buttons as every other plugin dialog (function / variable / params).
	# The built-in OK button is the "Add" button; Cancel is the dialog's own cancel button.
	_window = ConfirmationDialog.new()
	_window.title = EventSheetL10n.translate("Add Action / Condition")
	_window.visible = false
	_window.min_size = Vector2i(640, 420)
	_window.ok_button_text = EventSheetL10n.translate("Add")
	# Pressing Next on the object page keeps the window: every door that adds a row closes it itself.
	_window.dialog_hide_on_ok = false
	_scene_page = load(SCENE_PAGE_PATH).new(self)
	_window.close_requested.connect(close)
	_window.canceled.connect(close)
	_window.confirmed.connect(_on_add_button_pressed)
	parent_node.add_child(_window)
	# The dialog's own OK button drives "Add" - disabled until something is selected.
	_add_button = _window.get_ok_button()
	_add_button.disabled = true
	# The Manual's page for the highlighted verb, the same question the row's "?" and F1 ask.
	var help_button: Button = _window.add_button(EventSheetL10n.translate("Help (F1)"), false, "help")
	help_button.icon = editor_icon_named("Help")
	_window.custom_action.connect(func(action: StringName) -> void:
		if action == &"help":
			_request_help())

	# A sensible default content width; the body height is bounded by the split below so the
	# dialog opens at a comfortable size and the tree scrolls internally (it does NOT grow to
	# fit every row - a ConfirmationDialog otherwise hugs its content's full minimum height).
	var content: VBoxContainer = EventSheetPopupUI.form_box()
	content.custom_minimum_size = Vector2(700.0, 0.0)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_window.add_child(EventSheetPopupUI.margined(content))
	_band = EventSheetPopupUI.RowBand.new()
	content.add_child(_band)

	# Search row: the field + a toggle that pins/unpins the highlighted ACE.
	var search_row: HBoxContainer = HBoxContainer.new()
	search_row.add_theme_constant_override("separation", 6)
	content.add_child(search_row)
	_search = LineEdit.new()
	_search.name = "ACEPickerSearch"
	_search.placeholder_text = EventSheetL10n.translate("Search actions, conditions, triggers...")
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void:
		# Typing on the object-cards page drops straight into classic full search - the
		# fast path stays fast, cards are for browsing.
		if _objects_page != null and _objects_page.visible and not _text.strip_edges().is_empty():
			_object_filter_provider = ""
			_unique_scope = {}
			_show_classic(false)
		_refresh_tree()
		_select_first_match())
	_search.text_submitted.connect(func(_text: String) -> void: _activate_first_match())
	_search.gui_input.connect(_on_search_gui_input)
	search_row.add_child(_search)
	_read_as = Label.new()
	_read_as.name = "ACEPickerReadAs"
	_read_as.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
	_read_as.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_read_as.visible = false
	content.add_child(_read_as)
	_favorite_button = Button.new()
	_favorite_button.toggle_mode = true
	# The editor's own Favorites star, as the FileSystem dock shows it; where there is no editor theme
	# to ask, the button says what it does in a word instead.
	_favorite_button.icon = EventSheetPopupUI._editor_icon("Favorites")
	_favorite_button.text = "" if _favorite_button.icon != null else EventSheetL10n.translate("Pin")
	_favorite_button.tooltip_text = EventSheetL10n.translate("Pin the highlighted entry to Favorites (or right-click any entry).")
	_favorite_button.focus_mode = Control.FOCUS_NONE
	_favorite_button.pressed.connect(_on_favorite_button_pressed)
	search_row.add_child(_favorite_button)

	# Body: Favorites + Recent panes on the left (Create-Node style), category tree right.
	# A plain Control holder bounds the dialog height: a Tree reports its FULL content height as
	# its minimum size, and a ConfirmationDialog grows to fit that - so a populated picker would
	# open thousands of px tall. A bare Control ignores its children's minimums and reports only
	# its own, so the split fills it (anchored) and the trees scroll internally at a fixed height.
	var body_holder: Control = Control.new()
	# Object-first front page (the event-sheet add-event gesture): big object cards - System,
	# the host's behaviors, packs, autoloads - shown before the category tree when the picker
	# opens from a double-click on empty canvas. Picking a card scopes the tree to that
	# object's vocabulary; typing anything drops straight into classic full search.
	# The object list is a Tree styled exactly like the classic category tree - section
	# headers, SMALL native-size icons beside the text, row selection - so the object-first
	# step looks and handles like the rest of this picker (single-click an object to browse
	# its verbs; icons stay 16px, never scaled up).
	_objects_page = Control.new()
	_objects_page.custom_minimum_size = Vector2(0.0, 340.0)
	_objects_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_objects_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_objects_page.visible = false
	_objects_tree = Tree.new()
	_objects_tree.hide_root = true
	_objects_tree.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Arrowing over an entry only says what it is; a click, Enter or Next opens it.
	_objects_tree.item_selected.connect(_describe_object)
	_objects_tree.item_activated.connect(_on_object_tree_selected)
	_objects_tree.item_mouse_selected.connect(func(_position: Vector2, button: int) -> void:
		if button == MOUSE_BUTTON_LEFT:
			_on_object_tree_selected.call_deferred())
	_objects_tree.gui_input.connect(_on_objects_tree_gui_input)
	_objects_page.add_child(_objects_tree)
	content.add_child(_objects_page)
	_objects_back = Button.new()
	_objects_back.text = "◂ " + EventSheetL10n.translate("All objects")
	_objects_back.visible = false
	_objects_back.focus_mode = Control.FOCUS_NONE
	_objects_back.pressed.connect(func() -> void:
		_back_to_objects())
	content.add_child(_objects_back)
	body_holder.custom_minimum_size = Vector2(0.0, BODY_HEIGHT)
	body_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body_holder)
	_body_holder = body_holder
	var split: HSplitContainer = HSplitContainer.new()
	split.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	split.split_offset = 200
	body_holder.add_child(split)
	var side: VBoxContainer = VBoxContainer.new()
	side.custom_minimum_size = Vector2(190.0, 0.0)
	side.add_theme_constant_override("separation", 8)
	split.add_child(side)
	_side = side
	var favorites_label: Label = Label.new()
	favorites_label.text = EventSheetL10n.translate("Favorites")
	favorites_label.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
	_favorites_list = _make_side_tree()
	var favorites_card: PanelContainer = EventSheetPopupUI.panel_section(_titled_pane(favorites_label, _favorites_list))
	favorites_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(favorites_card)
	var recent_label: Label = Label.new()
	recent_label.text = EventSheetL10n.translate("Recent")
	recent_label.add_theme_color_override("font_color", EventSheetPopupUI.muted_text_color())
	_recent_list = _make_side_tree()
	var recent_card: PanelContainer = EventSheetPopupUI.panel_section(_titled_pane(recent_label, _recent_list))
	recent_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(recent_card)
	_tree = Tree.new()
	_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.hide_root = true
	# Single muted column (Godot Create-New-Node style): type is conveyed by the per-row icon + the
	# tooltip + the description panel, so the old "Type" column and per-row type tint were redundant noise.
	_tree.columns = 1
	_tree.set_column_titles_visible(false)
	_tree.item_activated.connect(_on_item_activated)
	_tree.item_selected.connect(_on_item_selected_for_info)
	_tree.gui_input.connect(_on_tree_gui_input)
	_tree.button_clicked.connect(_on_tree_button_clicked)
	split.add_child(_tree)
	# The help strip (the kit's one explanatory foot): the highlighted entry's name, kind and
	# category, what it does, the line it ships as - and, when a search found it by another engine's
	# word, that word on a line of its own. With nothing highlighted it says what this window is for.
	# Lines are capped so arrowing down the list never resizes the window under the pointer.
	_help_strip = EventSheetPopupUI.help_strip()
	_help_strip.body_label.max_lines_visible = 4
	_help_strip.in_code_value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_also_called = _help_strip.add_line(EventSheetL10n.translate("Also called"))
	content.add_child(_help_strip)
	# Add / Cancel are the dialog's own themed buttons (wired in the window setup above);
	# double-click and Enter-to-add still work alongside them.

## Provider returning true when Simple Mode is on (wired by the dock) - gates the denylist below.
var _simple_mode_provider: Callable = Callable()
## The entries the reader hid ("Provider::ace_id"), read once per refresh rather than per entry.
var _readers_hidden: Dictionary = {}
## Returns the class name whose reflected "All of <Class>" section the picker
## should offer (the current sheet's host class); invalid = no reflection.
var _reflect_class_provider: Callable = Callable()
## Returns whether the current sheet is a behaviour (its `host` var exists); gates the host-only ACEs.
var _behavior_mode_provider: Callable = Callable()
## Returns whether the current sheet runs in the editor (`tool_mode`); gates the Editor object.
var _tool_mode_provider: Callable = Callable()
## The node the dialog was attached to (the dock). Only read for the open sheet, never held onto.
var _host_node: Node = null
## Returns the open sheet's variables as EventSheetVariableOwners entries. Unset = the Variables
## group reads exactly as it always did, so an embedder that never wires it loses nothing.
var _variable_catalog_provider: Callable = Callable()
## Derived once per open (the provider reads the autoloads' scripts), cleared by open().
var _variable_catalog: Array[Dictionary] = []
## Whether the catalog above has been derived for this open. Kept apart from the catalog's own
## emptiness on purpose: a sheet with no variables in scope derives an EMPTY catalog, and reading
## "empty" as "not yet derived" asked the provider again for every row of the picker - 1,878
## reads of the autoloads' scripts off disk, which is what froze the Add picker for seconds on a
## fresh sheet.
var _variable_catalog_derived: bool = false
## How often the OPEN SHEET already uses each verb, for the "Used 3x in this sheet" line every
## row's tooltip carries. One walk of the sheet per open, never one per row: the tooltip is built
## for all 1,878 rows of the tree and again on every keystroke, and asking the sheet per row turned
## a list-sized question into a project-sized one on any sheet with events in it.
var _usage_counts: Dictionary = {}
## Derived per open, exactly like the catalog above and for exactly the same reason - a sheet that
## uses no verb at all counts nothing, and reading that as "not counted yet" is the bug this whole
## sweep is about.
var _usage_counts_derived: bool = false
## Which open a deferred fill belongs to. Bumped by every open() and by close(), so a fill posted
## for a dialog that has since been closed or reopened recognises itself as stale and returns.
var _fill_token: int = 0


func set_simple_mode_provider(provider: Callable) -> void:
	_simple_mode_provider = provider


## The sheet's variables, so the Variables group can name the ones each verb can take and the
## description panel can read their sentence. A `-> Array[Dictionary]` of catalog entries.
func set_variable_catalog_provider(provider: Callable) -> void:
	_variable_catalog_provider = provider


## The open sheet's own usage counts, derived at most once per open.
func _usage_in_sheet() -> Dictionary:
	if not _usage_counts_derived:
		_usage_counts_derived = true
		_usage_counts = ReadingDoors.doc_usage().counts_for(_open_sheet())
	return _usage_counts


## The catalog behind the open dialog, derived at most once per open.
func _variables_in_scope() -> Array[Dictionary]:
	if not _variable_catalog_derived and _variable_catalog_provider.is_valid():
		_variable_catalog_derived = true
		var provided: Variant = _variable_catalog_provider.call()
		if provided is Array:
			for entry: Variant in (provided as Array):
				if entry is Dictionary:
					_variable_catalog.append(entry as Dictionary)
	return _variable_catalog


## The names a Variables verb can take, written beside it: "hp, speed", "nothing of that kind
## yet" when the sheet has none, and "" for every verb that is not one of the seven.
static func variable_verb_note(entries: Array[Dictionary], definition: ACEDefinition) -> String:
	if definition == null or definition.category != VARIABLES_CATEGORY:
		return ""
	if not EventSheetVariableOwners.VARIABLE_VERB_ORDER.has(str(definition.id)):
		return ""
	var names: String = EventSheetVariableOwners.verb_variable_note(entries, str(definition.id))
	return names if not names.is_empty() else EventSheetL10n.translate("nothing of that kind yet")


func set_reflect_class_provider(provider: Callable) -> void:
	_reflect_class_provider = provider


## The behaviour-only host vocabulary (Host / Host Is Valid) reads the literal `host` var, which only
## exists in a behaviour sheet's synthesized prelude. The dock feeds this a `-> bool` that is true when
## the current sheet is a behaviour; off a plain / resource / node sheet those ACEs are greyed with
## the reason and a fix rather than hidden.
func set_behavior_mode_provider(provider: Callable) -> void:
	_behavior_mode_provider = provider


## The same shape for the Editor object: a `-> bool` that is true when the open sheet runs in the
## editor at all (a Tool sheet, or any sheet with Tool ticked). Without a provider the gate is off, so
## an embedder that never wires it keeps the vocabulary it always had.
func set_tool_mode_provider(provider: Callable) -> void:
	_tool_mode_provider = provider


## True when a definition is a behaviour-only host ACE that a non-behaviour sheet cannot run (it
## would emit an undefined `host`). The picker no longer hides these - they are greyed with the
## reason and a fix (see EventSheetPickerGates) - but the question itself is still asked here.
## Pure + static so the gate is unit-testable without a live picker.
static func host_ace_hidden(provider_id: String, ace_id: String, is_behavior_sheet: bool) -> bool:
	return not is_behavior_sheet and EventSheetPickerGates.is_behavior_host_ace(provider_id, ace_id)


## The Editor object's whole category. Every one of those rows calls EditorInterface or an
## EditorPlugin method, which exist only in the editor process - offered on a Player sheet they are
## rows that cannot run, so the picker scopes the object to @tool sheets the way it scopes Functions
## to the open script. Pure + static so the gate is unit-testable without a live picker.
static func editor_ace_hidden(category: String, is_tool_sheet: bool) -> bool:
	return not is_tool_sheet and is_editor_tools_category(category)


## The Editor object grew PAGES - "Editor Tools: Panels & menus", "Editor Tools: Project &
## preferences" and the rest - which the picker nests one level in on the ": " separator. A page is
## still the Editor object, so every gate that used to compare the whole category asks here instead;
## comparing on equality would have quietly un-scoped every paged row onto game sheets.
static func is_editor_tools_category(category: String) -> bool:
	return EventSheetPickerGates.is_editor_tools_category(category)


## The one category the gate above reads. Named here rather than spelled at the call site because it
## is also what the vocabulary files put on every Editor descriptor.
const EDITOR_TOOLS_CATEGORY := "Editor Tools"

## The picker category the variable verbs are filed under. Frozen with their descriptors.
const VARIABLES_CATEGORY := "Variables"

## Where the picker files every comparison the Compare dialog owns EXCEPT the lead one: a single
## sub-folder under Variables, so "how do I compare something" is one entry rather than twelve rows
## scattered across General Conditions, Text and Numbers. The DESCRIPTORS keep their own categories
## (their ids, templates and their place in the vocabulary doc are untouched) - this is only where
## the picker puts them, and searching still finds each by its own name.
const COMPARISONS_GROUP := VARIABLES_CATEGORY + SUBCATEGORY_SEPARATOR + "All comparisons"


## The picker group a comparison belongs in, or "" for anything that is not one. The lead
## comparison (Compare variable) stays in the owner's own group beside Set value and Is boolean set,
## because comparing a variable is the question people come to that group for; every other
## comparison files under the one sub-folder. Pure + static, so the filing is pinned without a tree.
static func comparison_group_key(definition: ACEDefinition) -> String:
	if definition == null or definition.provider_id != EventSheetCompareConditionDialog.PROVIDER:
		return ""
	if definition.id == EventSheetCompareConditionDialog.ACE_COMPARE_VAR:
		return ""
	return COMPARISONS_GROUP if EventSheetCompareConditionDialog.COMPARE_ACE_IDS.has(definition.id) else ""


## Which shelf of the Multiplayer object a TRIGGER is offered on, or "" for anything else -
## every action, condition and expression there stays in the one flat section, and so does every
## row of every other object. Derived from the trigger itself rather than listed: a trigger that
## names a node in the scene is about that node (Scenes), one that hands you a player id is about a
## player (Players), and one that says only what happened to this peer's own connection is about the
## connection. A trigger added to the vocabulary later is filed by the same three questions, with no
## table to remember to edit. Pure + static, so the filing is pinned without a tree.
static func multiplayer_group_key(definition: ACEDefinition) -> String:
	if definition == null or definition.ace_type != ACEDefinition.ACEType.TRIGGER:
		return ""
	if definition.category.strip_edges() != EventForgeMultiplayerACEs.CATEGORY:
		return ""
	if not str(definition.metadata.get("node_type", "")).strip_edges().is_empty():
		return EventForgeMultiplayerACEs.SECTION_SCENES
	if definition.parameters.is_empty():
		return EventForgeMultiplayerACEs.SECTION_CONNECTION
	return EventForgeMultiplayerACEs.SECTION_PLAYERS


## The shelf a scene-lighting row is offered on, or "" for everything else - including the
## same verb browsed under its own class, which stays where it was. Outranks the node-type filing for
## the same reason the comparisons and the Multiplayer shelves do: what a row IS beats where it was
## filed. Pure + static, so the filing is pinned without a tree.
static func scene_lighting_group_key(definition: ACEDefinition) -> String:
	if definition == null:
		return ""
	var shelf: String = str(definition.metadata.get(SCENE_SHELF_META, "")).strip_edges()
	if shelf.is_empty():
		return ""
	var group: String = str(definition.metadata.get(SCENE_GROUP_META, LIGHTS_GROUP)).strip_edges()
	return group + SUBCATEGORY_SEPARATOR + shelf


## Every row the OPEN SCENE's own lighting nodes can take, as picker entries: one copy per
## node per verb its class answers to, with the node already chosen. Which verbs a node can take is
## derived - a row hosted on a class that node inherits - so a SpotLight3D is offered the Light3D
## words and its own cone angle, and a WorldEnvironment the atmosphere words, without either being
## listed anywhere.
##
## Pure + static (a sheet and a registry in, definitions out), so the shelves are pinned headless.
static func scene_lighting_definitions(sheet: EventSheetResource, registry: EventSheetACERegistry) -> Array[ACEDefinition]:
	var out: Array[ACEDefinition] = []
	if sheet == null or registry == null:
		return out
	for shelf_kind: Dictionary in SCENE_SHELVES:
		var root: String = str(shelf_kind["root"])
		var nodes: Array[Dictionary] = _scene_lighting_nodes(str(sheet.external_source_path), root)
		if nodes.is_empty():
			continue
		# The registry is walked ONCE per shelf, not once per node: this runs on every keystroke of
		# the search box, and a room with thirty torches was thirty full walks of the vocabulary per
		# character typed. Which verbs a shelf offers depends only on its class, so the answer is the
		# same for every node on it.
		var vocabulary: Array[ACEDefinition] = _shelf_vocabulary(registry, root)
		for node: Dictionary in nodes:
			var shelf: String = scene_node_shelf_label(node)
			for definition: ACEDefinition in vocabulary:
				if not ClassDB.is_parent_class(str(node["class"]),
						str(definition.metadata.get("node_type", ""))):
					continue
				# copy(), never duplicate(): an ACEDefinition's fields are plain vars, so
				# duplicate() would hand back a blank definition that still looks valid.
				var offered: ACEDefinition = definition.copy()
				offered.metadata[SCENE_TARGET_META] = str(node["reference"])
				offered.metadata[SCENE_SHELF_META] = shelf
				offered.metadata[SCENE_GROUP_META] = str(shelf_kind["group"])
				out.append(offered)
	return out


## The verbs one shelf can offer at all - the registry's node-scoped rows whose host class belongs on
## a shelf of this class. Which of them a particular NODE takes is the narrower question above.
static func _shelf_vocabulary(registry: EventSheetACERegistry, root: String) -> Array[ACEDefinition]:
	var offered: Array[ACEDefinition] = []
	for definition: ACEDefinition in registry.get_all_definitions():
		if _shelf_offers(str(definition.metadata.get("node_type", "")), root):
			offered.append(definition)
	return offered


## The nodes one shelf is about: every light of the scene when the shelf names no class, and the
## nodes of that class when it does.
static func _scene_lighting_nodes(source_path: String, root: String) -> Array[Dictionary]:
	if root.is_empty():
		return EventSheetSceneLights.for_script(source_path)
	return EventSheetSceneLights.nodes_of_class(source_path, root)


## True when a verb hosted on `node_type` belongs on a shelf whose own class is `root` - any light
## for the lights shelf, that class or a subclass of it for the other two.
static func _shelf_offers(node_type: String, root: String) -> bool:
	if node_type.strip_edges().is_empty():
		return false
	if root.is_empty():
		return EventForgeLightWords.is_light_class(node_type)
	return ClassDB.class_exists(node_type) and ClassDB.is_parent_class(node_type, root)


## The shelf an EFFECT row is offered on, or "" for everything else. A row built for one dial of one
## node goes under that node; the frozen free-string rows go on the general shelf beside them, and
## only while the sheet has dial shelves at all - a project with no shaders keeps its picker exactly
## as it was. Pure + static, so the filing is pinned without a tree.
static func effect_group_key(definition: ACEDefinition, has_dial_shelves: bool) -> String:
	if definition == null:
		return ""
	var shelf: String = str(definition.metadata.get(SCENE_SHELF_META, "")).strip_edges()
	if str(definition.metadata.get(SCENE_GROUP_META, "")) == EFFECTS_GROUP and not shelf.is_empty():
		return EFFECTS_GROUP + SUBCATEGORY_SEPARATOR + shelf
	if not has_dial_shelves or definition.category.strip_edges() != EFFECTS_CATEGORY:
		return ""
	return EFFECTS_GROUP + SUBCATEGORY_SEPARATOR \
		+ EventSheetL10n.translate("any material, name typed")


## Every row the OPEN SCENE's own shader materials can take, as picker entries: one copy per node per
## dial per verb, with the node AND the dial already chosen, so the params dialog opens on the value.
## Which dials a node has is the shader's answer, walked once by EventSheetSceneEffects - nothing here
## knows a dial name, which is the whole point of the vocabulary.
##
## Pure + static (a sheet and a registry in, definitions out), so the shelves are pinned headless.
static func effect_dial_definitions(sheet: EventSheetResource, registry: EventSheetACERegistry) -> Array[ACEDefinition]:
	var out: Array[ACEDefinition] = []
	if sheet == null or registry == null:
		return out
	# The registry is walked ONCE, not once per node or per dial: this runs on every keystroke of the
	# search box, and a scene with thirty dials was thirty full walks of the vocabulary per character.
	var vocabulary: Array[ACEDefinition] = []
	for definition: ACEDefinition in registry.get_all_definitions():
		if bool(definition.metadata.get("project_scoped", false)) \
				and definition.category.strip_edges() == EFFECTS_CATEGORY:
			vocabulary.append(definition)
	for node: Dictionary in EventSheetSceneEffects.for_script(str(sheet.external_source_path)):
		var shelf: String = scene_effect_shelf_label(node)
		for entry: Variant in node.get("dials", []):
			var dial: Dictionary = entry
			for definition: ACEDefinition in vocabulary:
				out.append(_dial_entry(definition, node, dial, shelf))
	return out


## One dial's line on the shelf: the node it belongs to and the shader file it runs, which together
## are what a reader arrived asking about ("which of MY effects", and which shader is behind it).
static func scene_effect_shelf_label(node: Dictionary) -> String:
	return "%s   %s" % [str(node.get("name", "")), str(node.get("shader_path", "")).get_file()]


## One picker entry: the shipped row with the node and the dial answered, named with the dial FIRST
## because that is what a reader scans for, and described with what the shader itself says about it.
static func _dial_entry(definition: ACEDefinition, node: Dictionary, dial: Dictionary,
		shelf: String) -> ACEDefinition:
	# copy(), never duplicate(): an ACEDefinition's fields are plain vars, so duplicate() would hand
	# back a blank definition that still looks valid.
	var offered: ACEDefinition = definition.copy()
	var dial_name: String = str(dial.get("name", ""))
	offered.display_name = "%s  %s  %s" % [EventForgeValueLens.effect_dial(dial_name), SHELF_BULLET,
		EventSheetL10n.translate(definition.display_name)]
	offered.description = effect_dial_description(dial, definition.description)
	offered.metadata[SCENE_TARGET_META] = str(node.get("reference", ""))
	offered.metadata[SCENE_SHELF_META] = shelf
	offered.metadata[SCENE_GROUP_META] = EFFECTS_GROUP
	offered.metadata[SCENE_PREFILL_META] = {EventForgeEffectDialACEs.DIAL_PARAM: dial_name}
	return offered


## What one dial's entry says about itself: the shader author's own `//` comment when they wrote one,
## then the declaration read back (the type, the ends of its range, what it starts at), then the
## row's own description. The first two come out of the shader file, so a reader is told what this
## particular dial is rather than what dials are.
static func effect_dial_description(dial: Dictionary, row_description: String) -> String:
	var said: PackedStringArray = PackedStringArray()
	var about: String = str(dial.get("about", "")).strip_edges()
	if not about.is_empty():
		said.append(about)
	said.append(EventForgeShaderUniforms.reading(dial))
	said.append(row_description)
	return " ".join(said)


## Where the SIGNALS of the project's own scripts are offered: one folder per node of the open scene
## that wears a script, and one per Autoload, holding that script's declared signals.
const SIGNALS_GROUP := "Signals in this project"

## The object a signal entry listens to, in the spelling a trigger row stores - a node path, or
## `autoload:<Name>` for a singleton. Read at apply time so the wiring in `_ready` names the node the
## reader picked, exactly as a lifted trigger's does.
const SIGNAL_SOURCE_META := "eventsheet_signal_source"


## Every signal the project's own scripts declare, as picker entries: one copy of the On Signal
## trigger per source per signal, with the signal name, its argument signature and the object it
## comes off already answered. Picking one wires it in `_ready` like every lifted trigger.
##
## DECLARED signals only. What a Button or a Timer emits is already browsable under its own class,
## and a copy of each per node would be a picker nobody could read; what no picker had was the
## `leveled_up(new_level)` somebody wrote in 2022, which is exactly what this offers.
##
## Pure + static (a sheet and a registry in, definitions out), so the shelves are pinned headless.
static func scene_signal_definitions(sheet: EventSheetResource, registry: EventSheetACERegistry) -> Array[ACEDefinition]:
	var out: Array[ACEDefinition] = []
	if sheet == null or registry == null:
		return out
	var on_signal: ACEDefinition = registry.find_definition("Core", "OnSignal")
	if on_signal == null:
		return out
	for source: Dictionary in EventSheetScriptMembers.signal_sources(sheet):
		var script_path: String = str(source["script_path"])
		for declared: Dictionary in (EventSheetScriptMembers.of_script(script_path)["signals"] as Array[Dictionary]):
			out.append(_signal_entry(on_signal, source, declared, script_path))
	return out


## One picker entry: the On Signal row with the object, the signal and its arguments answered, named
## the way every other trigger is and described with the script's own `##` line above the signal.
static func _signal_entry(definition: ACEDefinition, source: Dictionary, declared: Dictionary,
		script_path: String) -> ACEDefinition:
	# copy(), never duplicate(): an ACEDefinition's fields are plain vars, so duplicate() would hand
	# back a blank definition that still looks valid.
	var offered: ACEDefinition = definition.copy()
	var signal_name: String = str(declared["name"])
	offered.display_name = "%s %s" % [EventSheetL10n.translate("On"), signal_name.replace("_", " ")]
	offered.description = EventSheetScriptMembers.detail_of(declared)
	offered.metadata[SIGNAL_SOURCE_META] = str(source["source"])
	offered.metadata[SCENE_SHELF_META] = "%s   %s" % [str(source["label"]), script_path.get_file()]
	offered.metadata[SCENE_GROUP_META] = SIGNALS_GROUP
	offered.metadata[SCENE_PREFILL_META] = {"signal_name": signal_name,
		"args": str(declared.get("args", ""))}
	return offered


## Where the METHODS of the project's own scripts are offered: one folder per node of the open scene
## that wears a script, and one per Autoload, holding that script's own declared methods.
const METHODS_GROUP := "Methods in this project"


## Every method the project's own scripts declare, as picker entries: one Call Method row per source
## per method, with the target and the method name already answered and the arguments prefilled from
## the declaration itself. The Call Method machinery, generalized - what used to be a typed string
## somebody had to go and read the script to fill in is a first-class entry with the author's own
## `##` line as its description.
##
## DECLARED methods only, and the same reason the signals shelf gives: what a Button or a Timer can
## be told is already browsable under its own class, and one copy of each per node would be a picker
## nobody could read. What no picker had was the `grant_xp(amount)` somebody wrote in 2022.
##
## These are DERIVED entries - read off the API rather than written by anybody - so they say so: the
## shelf line carries the file they came out of, and the row a pick produces reads in the derived
## style on the canvas. Pure + static (a sheet and a registry in, definitions out), so the shelves
## are pinned headless.
static func scene_method_definitions(sheet: EventSheetResource, registry: EventSheetACERegistry) -> Array[ACEDefinition]:
	var out: Array[ACEDefinition] = []
	if sheet == null or registry == null:
		return out
	var call_method: ACEDefinition = registry.find_definition("Core", "CallMethod")
	if call_method == null:
		return out
	for source: Dictionary in EventSheetScriptMembers.call_sources(sheet):
		var script_path: String = str(source["script_path"])
		for declared: Dictionary in (EventSheetScriptMembers.of_script(script_path)["methods"] as Array[Dictionary]):
			out.append(_method_entry(call_method, source, declared, script_path))
	return out


## One picker entry: the Call Method row with the target, the method and its arguments answered,
## named the way the reading names the same call on the canvas and described with the script's own
## `##` line above the declaration.
static func _method_entry(definition: ACEDefinition, source: Dictionary, declared: Dictionary,
		script_path: String) -> ACEDefinition:
	# copy(), never duplicate(): an ACEDefinition's fields are plain vars, so duplicate() would hand
	# back a blank definition that still looks valid.
	var offered: ACEDefinition = definition.copy()
	var method_name: String = str(declared["name"])
	offered.display_name = EventSheetSentence.verb_words(method_name)
	offered.description = EventSheetScriptMembers.detail_of(declared)
	offered.metadata[SCENE_SHELF_META] = "%s   %s" % [str(source["label"]), script_path.get_file()]
	offered.metadata[SCENE_GROUP_META] = METHODS_GROUP
	offered.metadata[SCENE_PREFILL_META] = {
		"target": str(source["expression"]),
		"method": method_name,
		"args": EventSheetScriptMembers.call_arguments(str(declared.get("args", ""))),
	}
	return offered


## One node's line on the shelf: its name, the class it is, and - for a light - whether it
## casts shadows. The facts that decide which row a reader wants and whether it will do anything.
static func scene_node_shelf_label(node: Dictionary) -> String:
	var label: String = "%s   %s" % [str(node.get("name", "")), str(node.get("class", ""))]
	if bool(node.get("shadows", false)):
		label += " %s %s" % [SHELF_BULLET, EventSheetL10n.translate("casts shadows")]
	return label


## Update the registry used for searching (e.g. after a hot-reload).
func set_registry(registry: EventSheetACERegistry) -> void:
	_registry = registry


## Open the picker for the given mode.
## Selects + reveals the entry for an ace id - the double-click-to-replace flow
## opens the picker focused on what's being replaced. Ancestors expand first:
## selecting inside a collapsed group is invisible, which reads as "not selected".
func preselect(ace_id: String) -> void:
	if _tree == null or ace_id.is_empty():
		return
	var stack: Array = [_tree.get_root()]
	while not stack.is_empty():
		var item: TreeItem = stack.pop_back()
		if item == null:
			continue
		var item_meta: Variant = item.get_metadata(0)
		if item_meta is ACEDefinition and (item_meta as ACEDefinition).id == ace_id:
			var ancestor: TreeItem = item.get_parent()
			while ancestor != null:
				ancestor.collapsed = false
				ancestor = ancestor.get_parent()
			item.select(0)
			_tree.scroll_to_item(item)
			return
		stack.push_back(item.get_next())
		stack.push_back(item.get_first_child())


## mode: "new_event" | "new_condition_event" | "new_sub_condition_event" | "append_condition"
##       | "append_action" | "replace_condition" | "replace_action" | "replace_trigger"
## signals_only: restrict results to signal triggers
## selected_resource: the currently selected EventRow (for context passing)
func open(mode: String, signals_only: bool, selected_resource: Resource, extra_context: Dictionary = {}) -> void:
	if _window == null:
		push_error("ACEPickerDialog.open() called before init_dialog().")
		return
	_context = {
		"mode": mode,
		"signals_only": signals_only,
		"selected_resource": selected_resource
	}
	for key in extra_context.keys():
		_context[key] = extra_context[key]
	# The variables in scope, re-derived per open (a variable may have been added since) and
	# never per keystroke: the answer reads the autoloads' scripts off disk.
	_variable_catalog.clear()
	_variable_catalog_derived = false
	_usage_counts.clear()
	_usage_counts_derived = false
	_object_filter_provider = ""
	_unique_scope = {}
	_scene_page.reset()
	_search_cache = {}
	_say_read_as(PackedStringArray())
	_stand_side_panes(true)
	_search.placeholder_text = EventSheetL10n.translate("Search actions, conditions, triggers...")
	# "Add condition on Player" opens the picker ALREADY on Player: the object step of the
	# two-step pick is answered, so the dialog opens at the verbs for that object rather than at the
	# object cards the caller has just chosen from.
	var scoped_object: String = str(_context.get("object_scope", "")).strip_edges()
	if not scoped_object.is_empty():
		_object_filter_provider = scoped_object
		if _objects_back != null:
			_objects_back.text = "◂ %s · %s" % [
				EventSheetL10n.translate("All objects"), str(_context.get("object_label", scoped_object))
			]
		_show_classic(true)
	elif bool(_context.get("object_first", false)) and not signals_only and not mode.begins_with("replace") \
			and str(_context.get("search_seed", "")).is_empty() and not _context.has("preselect_ace_id") \
			and not _context.has("wrap_actions") and not _context.has("scene_object"):
		_reveal_objects_page()
	elif mode == "append_action" and not signals_only and (event_narrows_a_class(selected_resource as Resource)
			or not EventSheetPickScope.offered_objects(_open_sheet(), selected_resource).is_empty()):
		# An event that has asked "body is a Mob" opens an action's picker on the objects, where
		# `body` is the first of them: the next row is most often about what it just proved.
		_reveal_objects_page()
	else:
		_show_classic(false)
	_window.title = title_naming_object(mode, _title_for_mode(mode, signals_only),
		EventSheetViewportReadingRows.script_object_name(_open_sheet()))
	_say_landing(mode, selected_resource as Resource)
	# A caller may open the picker ALREADY SEARCHING - the words of a verb the vocabulary no longer
	# has, so the list lands on the nearest things to it rather than on the whole vocabulary. It is
	# only a search: the field is editable, clearing it shows everything, and nothing is preselected.
	_search.text = str(_context.get("search_seed", "")).strip_edges()
	_selected_definition = null
	if _add_button != null:
		_add_button.disabled = true
	if _favorite_button != null:
		_favorite_button.set_pressed_no_signal(false)
	# ─────────────────────────────────────────────────────────────────────────────────────────────
	# THE WINDOW COMES UP FIRST, THE LIST ARRIVES A FRAME LATER.
	#
	# Filling the tree is the expensive half of an open, and doing it before the popup meant the
	# click that asked for the picker painted nothing at all until the whole vocabulary had been
	# built into tree items. Now the shell is shown with the search field already focused and one
	# line saying what is happening, and the fill runs on the next idle frame - so the reader sees
	# the dialog within a frame however cold the session is, and can start typing into it straight
	# away (a keystroke that lands first builds the tree itself, and the deferred fill then agrees
	# with it rather than fighting it).
	#
	# The token is what makes closing the dialog in between safe: a fill whose token has moved on -
	# a second open, or a close - is a fill for a dialog that is no longer there, and it returns.
	_help_strip.show_note(_window.title, EventSheetL10n.translate("Loading the vocabulary..."))
	_help_strip.set_reading("")
	_help_strip.set_line(_also_called, "")
	_help_strip.offer_learn_more("")
	# EMPTIED, not left holding the last open's rows. A stale tree would be the wrong list for one
	# frame, and Enter on the wrong list adds the wrong verb.
	_tree.clear()
	if _objects_tree != null:
		_objects_tree.clear()
	# The two side panes too: their rows are filtered by the MODE of the open that built them, and a
	# double-click on a stale Recents row in the loading frame would commit an action under a
	# condition open.
	if _favorites_list != null:
		_favorites_list.clear()
	if _recent_list != null:
		_recent_list.clear()
	# Guarded on the window being in a tree: showing it and moving focus are questions for a live
	# editor, and a picker built in a test hangs off a bare Node, where each of them is an engine
	# error rather than a no-op. Nothing else about the open changes.
	if _window.is_inside_tree():
		EventSheetWindowPlacement.popup_centered(_window, Vector2i(720, 520))
		_window.grab_focus()
		_search.grab_focus()
	_fill_token += 1
	_schedule_fill(_fill_token)


## Puts the fill on the NEXT FRAME, so this one can be DRAWN first - which is the whole point.
##
## Not `call_deferred`. A deferred call is flushed at the end of the frame that posted it and that
## flush happens BEFORE the frame is drawn, so a deferred fill is not deferred past anything a
## reader can see: the click would still wait on the whole tree before a single pixel appeared.
## The frame signal is the one that lands after the draw, which is why the idle warm uses it too.
##
## With no SceneTree there are no frames to wait for - a picker in a test, a headless run - and the
## fill falls back to a deferred call, which is exactly as deferred as that context can be.
func _schedule_fill(token: int) -> void:
	var tree: SceneTree = _window.get_tree()
	if tree != null:
		tree.process_frame.connect(_fill_after_popup.bind(token), CONNECT_ONE_SHOT)
		return
	call_deferred("_fill_after_popup", token)


## The rows' words are read a few milliseconds a frame once the window is up, ahead of the first key.
func _read_rows_for_search(token: int, from: int) -> void:
	if token != _fill_token or _window == null or _registry == null or not _window.is_inside_tree():
		return
	if not _search_cache.has("every"):
		var every: Array[ACEDefinition] = _registry.get_all_definitions()
		_search_cache["every"] = every
		_search_cache["shipped"] = {}
		for definition: ACEDefinition in every:
			(_search_cache["shipped"] as Dictionary)[definition.get_instance_id()] = true
	if from >= 0:
		var next: int = RowSearch.warm(_search_cache["every"], from, 8)
		_window.get_tree().process_frame.connect(_read_rows_for_search.bind(token, next), CONNECT_ONE_SHOT)
		return
	# Then the rows aimed at each node of the scene, one node a frame, and the library's list.
	var outline: Dictionary = _scene_page.outline()
	var entries: Array = outline.get("entries", [])
	RowSearch.tell_apart(entries)
	var at: int = -from - 1
	if at < entries.size():
		var node: Dictionary = SceneObjects.reached(entries[at], str(outline.get("host_path", ".")))
		if str(node.get("path", "")) != str(outline.get("host_path", ".")):
			RowSearch.node_rows(node, _registry, _search_cache)
		_window.get_tree().process_frame.connect(_read_rows_for_search.bind(token, from - 1), CONNECT_ONE_SHOT)
		return
	if not _search_cache.has("library") and EventSheetPackLibrary.search_ready():
		_search_cache["library"] = EventSheetPackLibrary.search_members(
			EventSheetPackLibrary.LIBRARY_ROOT, library_project_root)
	_warm_shelves(token, 0)


## And last, the rows built from the open scene, one kind a frame, then the text every row is matched by.
func _warm_shelves(token: int, step: int) -> void:
	if token != _fill_token or _window == null or _registry == null or not _window.is_inside_tree():
		return
	var shelves: Array = [["dials", effect_dial_definitions], ["lights", scene_lighting_definitions],
		["signals", scene_signal_definitions], ["methods", scene_method_definitions]]
	if step >= shelves.size():
		# No row's text holds this, so nothing is collected.
		_registry.search("\u0001")
		return
	_shelf(str(shelves[step][0]), true, shelves[step][1])
	_window.get_tree().process_frame.connect(_warm_shelves.bind(token, step + 1), CONNECT_ONE_SHOT)


## The expensive half of an open, one frame after the window came up. `token` is the open this
## fill belongs to: anything else means the dialog was closed or reopened in between and there is
## nothing left to fill.
func _fill_after_popup(token: int) -> void:
	# The token alone is the guard. Every way the dialog closes - the X, Escape, the Add button -
	# reaches close(), which bumps it, and so does a second open; and window VISIBILITY is a
	# display-server question that a headless run cannot answer at all.
	if token != _fill_token or _window == null:
		return
	_update_info_panel(null)
	if _objects_page != null and _objects_page.visible:
		_populate_object_cards()
	# Back from a row's parameters: the list opens on the node that row was picked from.
	elif _context.has("scene_object") and _enter_scene_node(str(_context["scene_object"])):
		_refresh_side_panes()
		if _context.has("preselect_ace_id"):
			preselect(str(_context.get("preselect_ace_id")))
		return
	_refresh_tree()
	_refresh_side_panes()
	_select_first_match()
	_read_rows_for_search(token, 0)
	# The object cards are in front: the strip speaks for them, not for the list behind them.
	if _objects_page != null and _objects_page.visible:
		_blank_event_highlighted = false
		_selected_definition = null
		if _add_button != null:
			_add_button.disabled = true
		_update_info_panel(null)
		if _add_button != null:
			_add_button.text = EventSheetL10n.translate("Next")
	# Lands AFTER the fill, which is the whole reason it was deferred in the first place - callers
	# preselect via context instead of racing the open sequence.
	if _context.has("preselect_ace_id"):
		preselect(str(_context.get("preselect_ace_id")))


func _title_for_mode(mode: String, signals_only: bool) -> String:
	if signals_only:
		return EventSheetL10n.translate("Add Event")
	match mode:
		"new_event", "new_condition_event":
			return EventSheetL10n.translate("Add Event")
		"new_sub_condition_event":
			return EventSheetL10n.translate("Add Sub-Event")
		"append_condition":
			return EventSheetL10n.translate("Add Condition")
		"append_action":
			return EventSheetL10n.translate("Add Action")
		"replace_condition":
			return EventSheetL10n.translate("Replace Condition")
		"replace_trigger":
			return EventSheetL10n.translate("Replace Trigger")
		"replace_action":
			return EventSheetL10n.translate("Replace Action")
		_:
			return EventSheetL10n.translate("Add Event")


func _build_hint_text(mode: String, signals_only: bool) -> String:
	if signals_only:
		return EventSheetL10n.translate("Select a signal trigger to create a signal event.")
	match mode:
		"new_condition_event":
			return EventSheetL10n.translate("Select a condition or trigger to create a new event.")
		"new_sub_condition_event":
			return EventSheetL10n.translate("Select a condition or trigger to create a nested sub-condition event.")
		"append_condition":
			return EventSheetL10n.translate("Select a condition or trigger to append to the selected event.")
		"append_action":
			return EventSheetL10n.translate("Select an action to append to the selected event.")
		"replace_condition":
			return EventSheetL10n.translate("Select a condition to replace the current condition.")
		"replace_trigger":
			return EventSheetL10n.translate("Select a trigger to replace the current trigger.")
		"replace_action":
			return EventSheetL10n.translate("Select an action to replace the current action.")
		_:
			return EventSheetL10n.translate("Select a condition, action, or trigger to create a new event.")


## The title, naming the object the pick is added to where the mode adds to an event: "Add an action
## to Player". The object is the one the sheet's own rows read under; with none, the plain title.
static func title_naming_object(mode: String, plain: String, object_name: String) -> String:
	if object_name.strip_edges().is_empty():
		return plain
	match mode:
		"append_action":
			return EventSheetL10n.translate("Add an action to %s") % object_name
		"append_condition":
			return EventSheetL10n.translate("Add a condition to %s") % object_name
	return plain


## The band above the search: the event this pick lands on, read the way its row reads, with what
## the pick does to it. Hidden for the modes that make a new event, and for a row with no condition.
func _say_landing(mode: String, resource: Resource) -> void:
	var note: String = ""
	match mode:
		"append_action":
			note = EventSheetL10n.translate("the action you pick lands here")
		"replace_action":
			note = EventSheetL10n.translate("the action you pick replaces one here")
		"append_condition":
			note = EventSheetL10n.translate("the condition you pick joins these")
		"replace_condition", "replace_trigger":
			note = EventSheetL10n.translate("the condition you pick replaces one here")
	var row_data: EventRowData = _landing_row(resource) if not note.is_empty() else null
	var reading: String = landing_reading(row_data)
	# The line leads as it does on the sheet: its object's icon, its object's name, then its words.
	var lead: Dictionary = landing_lead(row_data)
	var object_name: String = str(lead.get("object", ""))
	if not object_name.is_empty() and reading.begins_with(object_name + " "):
		_band.show_row(object_name, reading.substr(object_name.length() + 1), note)
	else:
		_band.show_row("", reading, note)
	_band.show_icon(str(lead.get("glyph", "")), lead.get("icon", null) as Texture2D)


## The first condition line of the landing row: its object's name, the icon the sheet drew beside it
## and the glyph it painted in place of that icon (System's gear, an input device), when it has one.
static func landing_lead(row_data: EventRowData) -> Dictionary:
	if row_data == null:
		return {}
	for span: EventSheetSemanticSpan in row_data.spans:
		if not (span.metadata is Dictionary) or span.type != EventSheetSemanticSpan.SpanType.CONDITION:
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if span.text.strip_edges().is_empty() or bool(metadata.get("badge", false)) \
				or str(metadata.get("lane", "")) != "condition" or str(metadata.get("kind", "")).begins_with("add_"):
			continue
		var marks: Script = load("res://addons/eventsheet/editor/interaction/native_row_marks.gd")
		return {"object": str(metadata.get("object_label", "")).strip_edges(),
			"glyph": str(marks.call("line_glyph_for", metadata)),
			"icon": metadata.get("object_icon", null) as Texture2D}
	return {}


## The row the dock drew for `resource`: the selected one when it is that row, else the first row
## built from it. Null without a dock (a picker in a test) or before the row exists.
func _landing_row(resource: Resource) -> EventRowData:
	if resource == null or _host_node == null or not _host_node.has_method("get_viewport_control"):
		return null
	var view: Object = _host_node.get_viewport_control()
	if view == null:
		return null
	var selected: EventRowData = view.get_selected_row_data() as EventRowData
	if selected != null and selected.source_resource == resource:
		return selected
	var rows: Array = (view.rows_for_resources([resource]) as Dictionary).get("rows", [])
	if not rows.is_empty() and view.has_method("ensure_words_in"):
		view.ensure_words_in([rows[0]])
	return rows[0] as EventRowData if not rows.is_empty() else null


## An event's conditions as its row reads them, each led by the object it is on ("Player Is on
## floor - Every tick"). "" for no row, or a row with no condition. Static + pure over the row.
static func landing_reading(row_data: EventRowData) -> String:
	if row_data == null:
		return ""
	var conditions: PackedStringArray = PackedStringArray()
	var last_object: String = ""
	for span: EventSheetSemanticSpan in row_data.spans:
		if not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		var text: String = span.text.strip_edges()
		# The condition cells themselves: never a badge, a keyword or the "+ Add condition" target.
		if text.is_empty() or span.type != EventSheetSemanticSpan.SpanType.CONDITION or bool(metadata.get("badge", false)) \
				or str(metadata.get("lane", "")) != "condition" or str(metadata.get("kind", "")).begins_with("add_"):
			continue
		var object_word: String = str(metadata.get("object_label", "")).strip_edges()
		conditions.append(text if object_word.is_empty() or object_word == last_object else "%s %s" % [object_word, text])
		last_object = object_word
	return " - ".join(conditions)


## Event-sheet phrase → Godot search-term bridge, so event-sheet users typing their old vocabulary
## still find the right ACE (e.g. "on start of layout" finds _ready-based triggers).
## The five variable verbs and the two questions, by the names everyone who has used an event
## sheet already says. Two of them are not descriptors of their own: "Set boolean" IS Set value with
## the value already filled in, and "Boolean is true / is false" IS Compare variable with `== true`.
## Minting a descriptor for each would put two templates in the lifter that match the same line -
## a previous attempt at exactly that stole every `muted = true` line from Set value - so they are
## ALIAS ROWS instead: the same frozen ace_id, the same emitted code, a different name in the picker
## and a form that opens already answering the boolean half of the question.
const VARIABLE_ALIASES: Array[Dictionary] = [
	{
		"display": "Set boolean",
		"provider": "Core",
		"ace_id": "SetVar",
		"prefill": {"value": "true"},
		"search": "set boolean toggle true false flag"
	},
	{
		"display": "Boolean is true / is false",
		"provider": "Core",
		"ace_id": "CompareVar",
		"prefill": {"op": "==", "value": "true"},
		"search": "boolean is true is false flag alive muted"
	}
]

## The prefill the alias row that was activated wants merged into the params dialog. Held for the
## single hop between the click and _commit_definition, and cleared there - an alias must never
## leave a value stuck on the ordinary row that shares its descriptor.
var _pending_alias_prefill: Dictionary = {}

const SEARCH_SYNONYMS := RowSearch.Words.SEARCH_SYNONYMS


## Extension synonyms (EventSheets.register_quick_add_synonyms): packs teach their own phrases
## on top of the built-in table. Session-scoped - re-register on plugin load.
static var _extra_synonyms: Dictionary = {}


static func register_synonyms(synonyms: Dictionary) -> void:
	for phrase: Variant in synonyms:
		_extra_synonyms[str(phrase).to_lower()] = str(synonyms[phrase])


static func unregister_synonyms(keys: PackedStringArray) -> void:
	for phrase: String in keys:
		_extra_synonyms.erase(phrase.to_lower())


static func _c3_synonym_queries(query: String) -> Array[String]:
	var lowered: String = query.to_lower().strip_edges()
	var extra: Array[String] = []
	# Two letters is not a search, it is somebody still typing - but THREE is a whole word here: hit,
	# win and boom are what a person types when they want the row that makes a hit feel like one.
	if lowered.length() < 3:
		return extra
	for table: Dictionary in [SEARCH_SYNONYMS, _extra_synonyms]:
		for phrase: String in table:
			if _query_holds_phrase(lowered, phrase) or _phrase_holds_the_words(phrase, lowered):
				var mapped: String = str(table[phrase])
				if not extra.has(mapped):
					extra.append(mapped)
	return extra


## The row a WHOLE typed phrase names, "<provider>::<ace id>", for the phrases a reader brings from
## another event-sheet editor or types as Godot's own name. A whole-phrase hit outranks every row that
## only shares a word with the query: without it "go to layout" listed Change scene behind every row
## that merely held "to". Data, so the pin in the vocabulary test and the ranking read one table.
const PHRASE_FIRST := RowSearch.Words.PHRASE_FIRST


## The "<provider>::<ace id>" keys a whole typed phrase names, best first: the table above, then any
## verb whose alias word is exactly the phrase. Empty for anything that is not a whole phrase.
static func phrase_first_keys(query: String) -> Array[String]:
	var found: Array[String] = []
	var typed: String = query.to_lower().strip_edges()
	if typed.length() < 3:
		return found
	if PHRASE_FIRST.has(typed):
		found.append(str(PHRASE_FIRST[typed]))
	for alias_key: String in EventSheetWords.verb_alias_keys():
		if alias_key.split("::").size() == 2 and EventSheetWords.verb_alias_word(alias_key).to_lower() == typed 				and not found.has(alias_key):
			found.append(alias_key)
	return found


## `definitions` with the rows the other editor's name for the typed phrase moved to the front (the
## rest keep their order), so the row Enter adds for "WaitForSeconds" is the first one drawn.
func _foreign_named_first(definitions: Array[ACEDefinition], query: String) -> Array[ACEDefinition]:
	if _foreign_phrase_by_id.is_empty():
		return definitions
	var typed: String = query.to_lower()
	var named: Array[ACEDefinition] = []
	var rest: Array[ACEDefinition] = []
	for definition: ACEDefinition in definitions:
		if str(_foreign_phrase_by_id.get(str(definition.id), "")).to_lower() == typed:
			named.append(definition)
		else:
			rest.append(definition)
	named.append_array(rest)
	return named


## `definitions` with the rows a whole typed phrase names moved to the front, in that order. The
## rest keep their order.
static func with_phrase_hits_first(definitions: Array[ACEDefinition], query: String) -> Array[ACEDefinition]:
	var keys: Array[String] = phrase_first_keys(query)
	if keys.is_empty():
		return definitions
	var first: Array[ACEDefinition] = []
	for key: String in keys:
		for definition: ACEDefinition in definitions:
			if "%s::%s" % [definition.provider_id, definition.id] == key and not first.has(definition):
				first.append(definition)
	if first.is_empty():
		return definitions
	var ordered: Array[ACEDefinition] = first.duplicate()
	for definition: ACEDefinition in definitions:
		if not first.has(definition):
			ordered.append(definition)
	return ordered


## The verbs a typed query names by the OTHER editor's name for them, as {ace id: the phrase that
## named it, as written}. Read from the project importer's own row table and its search-only names,
## so the search and the importer can never disagree about what "go to layout" is. Same three-letter
## floor and the same whole-words rule as the hand-written phrases above.
static func foreign_query_matches(query: String) -> Dictionary:
	var found: Dictionary = {}
	var lowered: String = query.to_lower().strip_edges()
	if lowered.length() < 3:
		return found
	var phrases: Dictionary = EventSheetForeignACEMap.search_phrases()
	for phrase: String in phrases:
		if not (_query_holds_phrase(lowered, phrase) or _phrase_holds_the_words(phrase, lowered)):
			continue
		var written: String = EventSheetForeignACEMap.phrase_as_written(phrase)
		for ace_id: Variant in phrases[phrase]:
			# The longest phrase that named a verb is the one said back: "get random child" was
			# typed, so the note quotes that rather than the "random child" inside it.
			if not found.has(str(ace_id)) or str(found[str(ace_id)]).length() < written.length():
				found[str(ace_id)] = written
	return found


## The verbs a typed query names by their ALIAS - the second name the words seam holds for a handful
## of verbs, sorted, as "<provider>::<ace_id>" keys the registry can resolve.
##
## Always consulted, whichever vocabulary is switched on: the alias is a name this editor knows for
## that row, and a search that only answered to the name currently on screen would make the reader
## guess the setting before they could guess the word. Three letters, exactly like the phrase table
## above - two is somebody still typing. A reading key (a sentence the grammar composes rather than a
## verb the picker offers) has no row to find, so it is skipped.
static func alias_query_keys(query: String) -> Array[String]:
	var found: Array[String] = []
	var typed: String = query.to_lower().strip_edges()
	if typed.length() < 3:
		return found
	for alias_key: String in EventSheetWords.verb_alias_keys():
		if alias_key.split("::").size() != 2:
			continue
		var alias_word: String = EventSheetWords.verb_alias_word(alias_key).to_lower()
		if not alias_word.is_empty() and alias_word.contains(typed):
			found.append(alias_key)
	return found


## The endings a word may carry and still be that word. Not "er": "player" is not "play".
const WORD_ENDINGS: PackedStringArray = ["", "s", "es", "ed", "ing"]


## True when the typed text holds a known phrase as WHOLE words: "play" is in "play it" and not in "player",
## which is why "player touches coin" must never answer with Play Sound. "flashes" and "flashing" still count.
static func _query_holds_phrase(typed: String, phrase: String) -> bool:
	var at: int = typed.find(phrase)
	while at >= 0:
		if at == 0 or not _is_word_character(typed[at - 1]):
			for ending: String in WORD_ENDINGS:
				var after: int = at + phrase.length() + ending.length()
				if typed.substr(at + phrase.length(), ending.length()) == ending \
						and (after >= typed.length() or not _is_word_character(typed[after])):
					return true
		at = typed.find(phrase, at + 1)
	return false


static func _is_word_character(character: String) -> bool:
	return character.to_upper() != character.to_lower() or character.is_valid_int()


## True when a longer phrase holds the typed words WHOLE - "volume" inside "set master volume", but
## not "process" inside "post processing".
##
## The other direction (the typed text holding the whole phrase) needs no such care: a person who
## typed the phrase meant it. This one is the reverse, where a short common word is being looked for
## inside a longer entry, and matching it mid-word is how an unrelated entry gets dragged in - which
## is a real search getting worse the moment somebody adds a longer phrase to the table.
static func _phrase_holds_the_words(phrase: String, typed: String) -> bool:
	if phrase == typed:
		return true
	return phrase.begins_with(typed + " ") or phrase.ends_with(" " + typed) or phrase.contains(" %s " % typed)


## Shows the object-cards front page (and hides the tree) - the event-sheet "pick the object
## first" step. Cards enumerate live from the registry so new packs appear untouched.
func _show_objects_page() -> void:
	if _objects_page == null:
		return
	_populate_object_cards()
	_reveal_objects_page()


## The object cards' page WITHOUT building the cards - which page is in front, and nothing else.
## open() shows the shell this way and fills it a frame later, so the window paints immediately
## rather than after the cards are built.
func _reveal_objects_page() -> void:
	if _objects_page == null:
		return
	_objects_page.visible = true
	_objects_back.visible = false
	if _body_holder != null:
		_body_holder.visible = false
	if _add_button != null:
		_add_button.text = EventSheetL10n.translate("Next")


## Shows the classic search + tree; with a provider scope active the breadcrumb offers
## the way back to the cards.
func _show_classic(show_breadcrumb: bool) -> void:
	if _objects_page != null:
		_objects_page.visible = false
	if _objects_back != null:
		_objects_back.visible = show_breadcrumb
	if _body_holder != null:
		_body_holder.visible = true
	if _add_button != null:
		_add_button.text = EventSheetL10n.translate(_add_default_label)


## Back to the first page: no object, no node, and the window says what it is adding again.
func _back_to_objects() -> void:
	_object_filter_provider = ""
	_unique_scope = {}
	if not _scene_page.scope.is_empty():
		_scene_page.scope = {}
		_window.title = title_naming_object(str(_context.get("mode", "new_event")),
			_title_for_mode(str(_context.get("mode", "new_event")), bool(_context.get("signals_only", false))),
			EventSheetViewportReadingRows.script_object_name(_open_sheet()))
		_search.placeholder_text = EventSheetL10n.translate("Search actions, conditions, triggers...")
		_search.text = ""
		_stand_side_panes(true)
	_show_objects_page()
	if _add_button != null:
		_add_button.disabled = true
	if _search.is_inside_tree():
		_search.grab_focus()


func _stand_side_panes(shown: bool) -> void:
	if _side != null:
		_side.visible = shown


## Opens the page of the scene's node at `path`: only its rows, each already aimed at it.
func _enter_scene_node(path: String) -> bool:
	if not _scene_page.enter(path):
		return false
	var node_name: String = str(_scene_page.scope.get("name", ""))
	_object_filter_provider = ""
	_unique_scope = {}
	_objects_back.text = "◂ %s · %s" % [EventSheetL10n.translate("All objects"), node_name]
	_show_classic(true)
	_stand_side_panes(false)
	var mode: String = str(_context.get("mode", "new_event"))
	_window.title = "%s · %s" % [_title_for_mode(mode, false), node_name]
	_search.text = ""
	_search.placeholder_text = EventSheetL10n.translate("Search %s's rows") % node_name
	_refresh_tree()
	_select_first_match()
	if _tree.get_selected() == null:
		_selected_definition = null
		_add_button.disabled = true
		_say("%s · %s" % [node_name, str(_scene_page.scope.get("class", ""))], EventSheetL10n.translate(
			"Pick what to add. Each row is written on %s, so there is no path to type.") % node_name)
	if _search.is_inside_tree():
		_search.grab_focus()
	return true


## What the highlighted entry of the first page is. Highlighting never opens it.
func _describe_object() -> void:
	var selected: TreeItem = _objects_tree.get_selected()
	if selected == null or not (selected.get_metadata(0) is String):
		return
	var said: Array = _scene_page.describe(str(selected.get_metadata(0)))
	if said.is_empty() and not selected.get_tooltip_text(0).is_empty():
		said = [selected.get_text(0), selected.get_tooltip_text(0)]
	if not said.is_empty():
		_say(said[0], said[1])
	if _add_button != null:
		_add_button.disabled = false


## The distinct "objects" the front page offers, from an assembled definitions list:
## one card per provider, Core folded into a leading "System" card (the event-sheet convention), and
## every global (a provider Godot autoloads under its own name) straight after it, the way System sits
## at the top: a global is one object every sheet shares. Pure and static so tests pin the enumeration.
static func object_cards_for(definitions: Array[ACEDefinition]) -> Array[Dictionary]:
	var seen: Dictionary = {}
	var cards: Array[Dictionary] = []
	for definition: ACEDefinition in definitions:
		var provider: String = str(definition.provider_id)
		if provider.is_empty() or seen.has(provider):
			continue
		seen[provider] = true
		cards.append({"provider": provider, "label": EventSheetSystemWord.shown() if provider == "Core" else provider,
			"global": ProjectSettings.has_setting("autoload/" + provider)})
	# A pack's card reads by the word its rows read under ("Bullet", "Platformer"), never by the class
	# it is spelled with ("BulletBehavior"). Two packs that share a word keep their class names, so no
	# two cards ever read the same.
	var words: Dictionary = {}
	for card: Dictionary in cards:
		var word: String = pack_card_word(str(card.get("provider")))
		if not word.is_empty():
			words[word] = int(words.get(word, 0)) + 1
	for card: Dictionary in cards:
		var word: String = pack_card_word(str(card.get("provider")))
		if not word.is_empty() and int(words.get(word, 0)) == 1:
			card["label"] = word
	cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		# System leads, the objects and behaviours alphabetize, and the project's own globals close the
		# list - the stable order hands learn, and the order the page draws its sections in.
		var rank_a: int = 0 if str(a.get("provider")) == "Core" else (2 if bool(a.get("global")) else 1)
		var rank_b: int = 0 if str(b.get("provider")) == "Core" else (2 if bool(b.get("global")) else 1)
		if rank_a != rank_b:
			return rank_a < rank_b
		return str(a.get("label")) < str(b.get("label")))
	return cards


## The word a pack's rows read under, from its own category ("Advanced Random: Setup" is the
## Advanced Random pack), or "" for a provider that is not a pack or is a global.
static func pack_card_word(provider: String) -> String:
	if provider == "Core" or ProjectSettings.has_setting("autoload/" + provider):
		return ""
	var category: String = str(EventSheetViewportReadingRows.behaviour_pack_index().get(provider, ""))
	return category.get_slice(":", 0).strip_edges()


## The open sheet, when there is a dock to read it off. Null everywhere else (a bare picker in a
## test, a headless run), which is exactly what the Functions page and the Lights shelf both treat
## as "no script open".
func _open_sheet() -> EventSheetResource:
	if _host_node == null or not _host_node.has_method("get_current_sheet"):
		return null
	return _host_node.get_current_sheet() as EventSheetResource


## The picker's Functions page for a sheet opened FROM a .gd: every function that file declares,
## the published verbs first and the plain helpers folded under their own header. Helpers are
## listed rather than hidden - they are functions of the same script and calling one is a normal
## thing to do - but each entry says it was never published as an ACE.
##
## Pure + static (no Tree, no icons, no editor theme), so a test reads exactly what the page says
## and a headless run builds it without a display. Returns {} when there is nothing to show: no
## sheet, no .gd behind it, or a file that declares no functions.
##
## Shape: {"title", "note", "helpers_header", "published": [{"function_name", "label"}], "helpers": [...]}
static func functions_page_content(sheet: EventSheetResource) -> Dictionary:
	if sheet == null or sheet.external_source_path.strip_edges().is_empty():
		return {}
	var published: Array[Dictionary] = []
	var helpers: Array[Dictionary] = []
	for entry: Variant in sheet.functions:
		if not (entry is EventFunction):
			continue
		var event_function: EventFunction = entry as EventFunction
		if event_function.function_name.strip_edges().is_empty():
			continue
		var record: Dictionary = {
			"function_name": event_function.function_name.strip_edges(),
			"label": function_entry_label(event_function)
		}
		if event_function.expose_as_ace:
			published.append(record)
		else:
			helpers.append(record)
	if published.is_empty() and helpers.is_empty():
		return {}
	return {
		"title": EventSheetL10n.translate("Functions"),
		"note": EventSheetL10n.translate("this script - %d") % (published.size() + helpers.size()),
		"published": published,
		"helpers": helpers,
		"helpers_header": "+ %s (%d)" % [EventSheetL10n.translate("Helpers"), helpers.size()]
	}


## One function's entry line: its name exactly as the file writes it (or the name its author gave
## it in Add Action). The function icon beside it says what it is, so no kind word follows the name,
## and its parameters and description are the help strip's to show.
static func function_entry_label(event_function: EventFunction) -> String:
	var authored: String = EventSheetBBCodeLite.strip(str(event_function.ace_display_name)).strip_edges()
	return authored if not authored.is_empty() else event_function.function_name.strip_edges()


## The script's own functions as pickable definitions: COPIES of the Core "Call Function" ACE with
## the target named up front, so choosing one inserts the ordinary call row - frozen ace id, frozen
## template - instead of anything new. The target rides in metadata; _commit_definition reads it
## back and pre-fills the parameters. Published verbs lead, helpers follow, matching the page.
static func function_call_definitions(sheet: EventSheetResource, registry: EventSheetACERegistry) -> Array[ACEDefinition]:
	var out: Array[ACEDefinition] = []
	if registry == null:
		return out
	# One rule for "is there a Functions page at all", shared with the page itself.
	if functions_page_content(sheet).is_empty():
		return out
	var base: ACEDefinition = registry.find_definition("Core", "CallFunction")
	if base == null:
		return out
	# Published first, then helpers, matching the page. Walked in ONE pass over the sheet per group
	# rather than by name lookup per entry, so a file with hundreds of functions stays linear while
	# the picker rebuilds this on every keystroke.
	for want_published: bool in [true, false]:
		for entry: Variant in sheet.functions:
			if not (entry is EventFunction):
				continue
			var event_function: EventFunction = entry as EventFunction
			var function_name: String = event_function.function_name.strip_edges()
			if function_name.is_empty() or event_function.expose_as_ace != want_published:
				continue
			# copy(), never duplicate(): an ACEDefinition's fields are plain vars, so duplicate()
			# would hand back a blank definition that still looks valid.
			var definition: ACEDefinition = base.copy()
			definition.display_name = "%s %s" % [
				EventSheetL10n.translate("Call"),
				EventSheetBBCodeLite.strip(EventSheetVerbProperties.display_name_of(event_function))
			]
			if not event_function.description.strip_edges().is_empty():
				definition.description = event_function.description.strip_edges()
			definition.metadata[FUNCTION_META_KEY] = function_name
			out.append(definition)
	return out


## Whether a search query should turn up one of the SCENE SHELF entries - a dial of a material one
## of the scene's nodes wears, or a verb aimed at one of its lights. Either half of the entry
## answers: the verb ("dissolve", "brightness") and the node it is aimed at ("Boss", "Torch"),
## because both are things a reader types looking for the row.
##
## EVERY WORD has to appear, which is the same per-token test the registry's own search runs. A
## whole-query substring test dropped every shelf the moment a second word was typed: "boss
## dissolve" is object then verb, the shape this vocabulary is FOR, and no one entry's text contains
## that string. Static + pure so a shelf's searchable-ness is pinned without a picker window.
static func shelf_matches_query(definition: ACEDefinition, query: String) -> bool:
	if definition == null:
		return false
	var haystack: String = ("%s %s" % [definition.display_name,
		str(definition.metadata.get(SCENE_TARGET_META, ""))]).to_lower()
	for word: String in query.to_lower().split(" ", false):
		if not haystack.contains(word):
			return false
	return true


## Whether a search query should turn up one of the script's functions: part of the entry's own
## words ("Call Award Points"), part of the GDScript name a coder would type ("award_points"), or
## the same in-order subsequence the rest of the picker's search accepts. Static + pure so the
## searchable-ness of a function is pinned without a live picker window.
static func function_matches_query(definition: ACEDefinition, query: String) -> bool:
	if definition == null:
		return false
	var lowered: String = query.strip_edges().to_lower()
	if lowered.is_empty():
		return false
	if definition.display_name.to_lower().contains(lowered):
		return true
	if str(definition.metadata.get(FUNCTION_META_KEY, "")).to_lower().contains(lowered):
		return true
	return fuzzy_match(query, definition.display_name)


## The Functions section, built as the FIRST thing on the object page: what the open file itself
## can do comes before what the engine and the packs can do.
func _populate_function_cards(root: TreeItem) -> void:
	var content: Dictionary = functions_page_content(_open_sheet())
	if content.is_empty():
		return
	var header: TreeItem = _objects_tree.create_item(root)
	header.set_text(0, "%s   %s" % [str(content.get("title", "")), str(content.get("note", ""))])
	header.set_custom_color(0, EventSheetPopupUI.readable_on_panel(GROUP_COLOR_CUSTOM))
	header.set_selectable(0, false)
	for entry: Variant in content.get("published", []):
		_add_function_item(header, entry as Dictionary, false)
	var helpers: Array = content.get("helpers", [])
	if helpers.is_empty():
		return
	# A hand-written script publishes nothing: every function it has is one of these, so they are the
	# section itself, listed under its head rather than folded away behind a second one.
	if (content.get("published", []) as Array).is_empty():
		for entry: Variant in helpers:
			_add_function_item(header, entry as Dictionary, false)
		return
	# Folded, not hidden: the everyday reading is the published verbs, and the helpers are one
	# click away for the moment you do want to call one.
	var helpers_header: TreeItem = _objects_tree.create_item(header)
	helpers_header.set_text(0, str(content.get("helpers_header", "")))
	helpers_header.set_custom_color(0, EventSheetPopupUI.readable_on_panel(GROUP_COLOR_NEUTRAL))
	helpers_header.set_selectable(0, false)
	helpers_header.collapsed = true
	for entry: Variant in helpers:
		_add_function_item(helpers_header, entry as Dictionary, true)


func _add_function_item(parent_item: TreeItem, entry: Dictionary, muted: bool) -> void:
	var function_name: String = str(entry.get("function_name", ""))
	var item: TreeItem = _objects_tree.create_item(parent_item)
	item.set_text(0, str(entry.get("label", "")))
	item.set_tooltip_text(0, EventSheetL10n.translate("Insert a call to %s in this script.") % function_name)
	item.set_metadata(0, "%s%s" % [FUNCTION_PREFIX, function_name])
	if muted:
		item.set_custom_color(0, EventSheetPopupUI.readable_on_panel(GROUP_COLOR_NEUTRAL))
	# The function mark a function head leads with on the sheet, drawn rather than borrowed, so the
	# entry and the row it calls wear one icon.
	var function_icon: Texture2D = function_glyph_icon(EventSheetPalette.scaled(16))
	if function_icon != null:
		item.set_icon(0, function_icon)
		item.set_icon_max_width(0, 16)


## The `%names` page section: every scene-unique node of the scene this sheet runs in, as objects to
## pick. Godot's own mark is what makes them nameable - `%HealthBar` addresses that node wherever
## somebody moves it to - and until now the sheet could only reach one by typing the sigil into a
## field. Listed FIRST, because a node somebody deliberately marked is the object they meant.
##
## The scene text also says what CLASS each one is, which is what lets a picked `%HealthBar` offer a
## ProgressBar's vocabulary rather than a bare Node's. A node the scene cannot type (an instanced
## child whose class the text does not spell) is simply not listed rather than offered as a Node.
##
## Pure + static (a sheet in, plain Dictionaries out), so the section is pinned headless.
## Shape: {"title", "note", "entries": [{"name", "class", "reference", "label", "metadata"}]}
static func unique_names_page_content(sheet: EventSheetResource) -> Dictionary:
	if sheet == null:
		return {}
	var entries: Array[Dictionary] = []
	for node: Dictionary in EventSheetSceneUniqueNames.for_script(str(sheet.external_source_path).strip_edges()):
		var node_class: String = str(node["class"]).strip_edges()
		if node_class.is_empty():
			continue
		entries.append({
			"name": str(node["name"]),
			"class": node_class,
			"reference": str(node["reference"]),
			"label": "%s   %s" % [str(node["reference"]), node_class],
			"metadata": "%s%s|%s" % [UNIQUE_PREFIX, str(node["name"]), node_class],
		})
	if entries.is_empty():
		return {}
	return {
		"title": EventSheetL10n.translate("%names in this scene"),
		"note": EventSheetL10n.translate("the nodes this scene marked scene-unique"),
		"entries": entries,
	}


## The section drawn, one selectable row per marked node. The Godot class icon comes off the class
## the scene said, so the row looks like the node does in the scene tree.
## Whether `event` asked the type of a value and the answer is a class of the project - an event whose
## action picker should lead with that value.
static func event_narrows_a_class(event: Resource) -> bool:
	if not event is EventRow:
		return false
	var kinds: GDScript = load(CLASS_KINDS_PATH)
	var narrowed: Array[Dictionary] = kinds.narrowings(event as EventRow)
	if narrowed.is_empty():
		return false
	var classes: Dictionary = kinds.project_classes()
	for narrowing: Dictionary in narrowed:
		if classes.has(str(narrowing["kind"])):
			return true
	return false


## A value the event this row joins already asked the type of ("body is an Enemy") is offered as an
## object of its own, under that class: picking it offers the class's own members, then everything it is
## a kind of, written on that value by name. Only a class of the project is offered.
func _populate_narrowed_cards(root: TreeItem) -> void:
	var selected: Resource = _context.get("selected_resource") as Resource
	if not selected is EventRow:
		return
	var kinds: GDScript = load(CLASS_KINDS_PATH)
	var classes: Dictionary = kinds.project_classes()
	var seen: Dictionary = {}
	for narrowing: Dictionary in kinds.narrowings(selected as EventRow):
		var value_text: String = str(narrowing["value"])
		var kind_text: String = str(narrowing["kind"])
		if not classes.has(kind_text) or seen.has(value_text):
			continue
		seen[value_text] = true
		var item: TreeItem = _objects_tree.create_item(root)
		item.set_text(0, "%s · %s" % [value_text, kind_text])
		item.set_tooltip_text(0, EventSheetL10n.translate(
			"Browse what %s can do. Rows you add here are written on it by name.") % value_text)
		item.set_metadata(0, "%s%s|%s" % [NARROW_PREFIX, value_text, kind_text])
		var kind_icon: Texture2D = editor_icon(str((classes[kind_text] as Dictionary).get("base", "")))
		if kind_icon != null:
			item.set_icon(0, kind_icon)
			item.set_icon_max_width(0, 16)


## What the event this row joins picked, offered as objects of their own: the Unit a For each walks, the one a
## pop or a pick took out of a list. The card reads as the picked type (the name as written when two picks share a
## type); picking it offers that class's rows, then those of what it is a kind of, each written on the picked name.
## Outside the event that picks (and its sub-events) nothing is offered.
func _populate_picked_cards(root: TreeItem) -> void:
	var selected: Resource = _context.get("selected_resource") as Resource
	for entry: Dictionary in EventSheetPickScope.offered_objects(_open_sheet(), selected):
		var item: TreeItem = _objects_tree.create_item(root)
		item.set_text(0, str(entry["word"]))
		item.set_tooltip_text(0, EventSheetL10n.translate(
			"The %s this event picked, written as %s. Rows you add here act on it.") % [str(entry["type"]), str(entry["name"])])
		item.set_metadata(0, "%s%s|%s" % [NARROW_PREFIX, str(entry["name"]), str(entry["type"])])
		var picked_icon: Texture2D = null
		for kind: String in class_ancestry(str(entry["type"])):
			picked_icon = editor_icon(kind)
			if picked_icon != null:
				break
		if picked_icon != null:
			item.set_icon(0, picked_icon)
			item.set_icon_max_width(0, 16)


func _populate_unique_name_cards(root: TreeItem) -> void:
	var content: Dictionary = unique_names_page_content(_open_sheet())
	if content.is_empty():
		return
	var header: TreeItem = _objects_tree.create_item(root)
	header.set_text(0, "%s   %s" % [str(content.get("title", "")), str(content.get("note", ""))])
	header.set_custom_color(0, EventSheetPopupUI.readable_on_panel(GROUP_COLOR_CUSTOM))
	header.set_selectable(0, false)
	for value: Variant in content.get("entries", []):
		var entry: Dictionary = value
		var item: TreeItem = _objects_tree.create_item(header)
		item.set_text(0, str(entry.get("label", "")))
		item.set_tooltip_text(0, EventSheetL10n.translate(
			"Browse what %s can do. Rows you add here are written on it by name.") % str(entry.get("reference", "")))
		item.set_metadata(0, str(entry.get("metadata", "")))
		var node_icon: Texture2D = editor_icon(str(entry.get("class", "")))
		if node_icon != null:
			item.set_icon(0, node_icon)
			item.set_icon_max_width(0, 16)


## The vocabulary one picked `%name` offers: its class's own members, reflected exactly as a project
## class card reflects them, with the node it is aimed at already answered. Each entry is a COPY -
## reflected definitions are cached and shared for the session, and one row's node must never be
## stamped onto the definition every other row reads.
##
## The "On node" parameter is the shipped node-scoped one, so the row a pick produces is the ordinary
## `{target.}member()` row with its target filled in, and emits `%HealthBar.member()` back.
static func unique_node_definitions(node_name: String, node_class: String, plain_reference: bool = false) -> Array[ACEDefinition]:
	var offered: Array[ACEDefinition] = []
	if node_name.strip_edges().is_empty() or node_class.strip_edges().is_empty():
		return offered
	# A `%name` is a node of the scene, reached by its unique name; a plain reference is a value the
	# event already narrowed (`body` after `body is an Enemy`), written by its own name.
	var reference: String = node_name.strip_edges() if plain_reference \
		else EventSheetNodeReference.percent(node_name.strip_edges())
	for definition: ACEDefinition in EventSheetClassDBSource.definitions_for_class(node_class):
		var entry: ACEDefinition = definition.copy()
		var template: String = str(entry.metadata.get("codegen_template", ""))
		# A verb kept only so a placed row resolves (an old id, a hidden function) is not offered.
		if bool(entry.metadata.get("deprecated", false)):
			continue
		# A script of the project already carries its own "On node" slot: it opens on the name picked.
		var own_target: bool = false
		entry.parameters = entry.parameters.duplicate(true)
		for parameter: Variant in entry.parameters:
			if parameter is Dictionary and str((parameter as Dictionary).get("id", "")) == "target" and template.contains("{target}"):
				(parameter as Dictionary)["default_value"] = reference
				own_target = true
		if own_target:
			entry.metadata[SCENE_TARGET_META] = reference
			offered.append(entry)
			continue
		# Only a retargetable row can be aimed at a node. Anything else is left exactly as the class
		# offers it rather than being given a target it would ignore.
		if not template.contains("{target.}"):
			continue
		entry.parameters.append({
			"id": "target",
			"display_name": EventSheetL10n.translate("On node"),
			"description": EventSheetL10n.translate(
				"The node this row acts on. It opens on the %name you picked; clear it to act on this node instead."),
			"type": TYPE_STRING,
			"default_value": reference,
			"hint": "expression",
			"options": [],
			"autocomplete": [],
		})
		entry.metadata[SCENE_TARGET_META] = reference
		offered.append(entry)
	return offered


## The class `class_name_text` is, and every class it is a kind of, nearest first: a class of the project walks up
## through the classes it extends and on into the engine's own.
static func class_ancestry(class_name_text: String) -> PackedStringArray:
	var chain: PackedStringArray = PackedStringArray()
	var kinds: GDScript = load(CLASS_KINDS_PATH)
	var classes: Dictionary = kinds.project_classes()
	var here: String = class_name_text.strip_edges()
	while not here.is_empty() and not chain.has(here):
		chain.append(here)
		if classes.has(here):
			here = str(kinds.parent_of(here, classes))
			if here.is_empty():
				here = str((classes[chain[chain.size() - 1]] as Dictionary).get("base", ""))
		else:
			here = ClassDB.get_parent_class(here) if ClassDB.class_exists(here) else ""
	return chain


## The builtin rows written for the class a picked name is, or for anything that class is a kind of (Node2D: Set
## position, Set modulate, Hide), each a COPY with its "On node" answered by the picked name as written. The rows
## are the vocabulary's own - the same ids and templates - only aimed.
func _picked_base_definitions() -> Array[ACEDefinition]:
	var offered: Array[ACEDefinition] = []
	if _unique_scope.is_empty() or not bool(_unique_scope.get("plain", false)) or _registry == null:
		return offered
	var ancestry: PackedStringArray = class_ancestry(str(_unique_scope.get("class", "")))
	var picked_name: String = str(_unique_scope.get("name", "")).strip_edges()
	for definition: ACEDefinition in _registry.get_all_definitions():
		if not ancestry.has(str(definition.metadata.get("node_type", "")).strip_edges()):
			continue
		var has_target: bool = false
		for entry: Variant in definition.parameters:
			if entry is Dictionary and str((entry as Dictionary).get("id", "")) == "target":
				has_target = true
		if not has_target:
			continue
		var aimed: ACEDefinition = definition.copy()
		aimed.parameters = aimed.parameters.duplicate(true)
		for entry: Variant in aimed.parameters:
			if entry is Dictionary and str((entry as Dictionary).get("id", "")) == "target":
				(entry as Dictionary)["default_value"] = picked_name
		offered.append(aimed)
	return offered


## The reflected vocabulary for the picked `%name`, or [] when no `%name` is scoped.
func _unique_scope_definitions() -> Array[ACEDefinition]:
	if _unique_scope.is_empty():
		return []
	return unique_node_definitions(str(_unique_scope.get("name", "")), str(_unique_scope.get("class", "")),
		bool(_unique_scope.get("plain", false)))


func _populate_object_cards() -> void:
	if _objects_tree == null or _registry == null:
		return
	_objects_tree.clear()
	_objects_tree.columns = 1
	var root: TreeItem = _objects_tree.create_item()
	# What this event picked is what the next row is about, so it leads; then the sheet's own node, System,
	# the scene's nodes, this script's functions, and the way to the whole list with no typing.
	_populate_picked_cards(root)
	_populate_narrowed_cards(root)
	if _scene_page != null:
		_scene_page.add_sheet_card(_objects_tree, root)
	var definitions: Array[ACEDefinition] = _registry.get_all_definitions()
	# One pass for every card's icon rather than a scan of the whole vocabulary per card: the cards
	# are the project's providers and the vocabulary is thousands of rows, so the nested form was
	# the card count times the row count for an answer each row could give on the way past.
	var provider_icons: Dictionary = {}
	for definition: ACEDefinition in definitions:
		var icon_provider: String = str(definition.provider_id)
		if provider_icons.has(icon_provider) or not definition.icon.strip_edges().begins_with("res://"):
			continue
		var resolved: Texture2D = resolve_definition_icon(definition)
		if resolved != null:
			provider_icons[icon_provider] = resolved
	var cards: Array[Dictionary] = object_cards_for(definitions)
	for card: Dictionary in cards:
		if str(card.get("provider")) == "Core":
			_add_object_card(root, card, provider_icons)
	if _scene_page == null or not _scene_page.add_scene_section(_objects_tree, root):
		_populate_unique_name_cards(root)
	_populate_function_cards(root)
	var door: TreeItem = _objects_tree.create_item(root)
	door.set_text(0, EventSheetL10n.translate("Browse every row"))
	door.set_metadata(0, BROWSE_ALL_META)
	_populate_project_cards(root)
	# Every other object sits under one section header, the project's globals under Your Project.
	var objects_header: TreeItem = null
	for card: Dictionary in cards:
		if str(card.get("provider")) == "Core":
			continue
		var parent_item: TreeItem = null
		if bool(card.get("global")):
			parent_item = _project_header(root)
		else:
			if objects_header == null:
				objects_header = _objects_tree.create_item(root)
				objects_header.set_text(0, "Objects & Behaviors")
				objects_header.set_custom_color(0, EventSheetPopupUI.readable_on_panel(GROUP_COLOR_CUSTOM))
				objects_header.set_selectable(0, false)
			parent_item = objects_header
		_add_object_card(parent_item, card, provider_icons)
	# A global the vocabulary does not publish (an autoload outside the packs folder, with no annotations)
	# is still the project's own object, reflected the way Your Project reflects a class.
	for entry: Dictionary in EventSheetProjectScanner.list_autoloads():
		var global_name: String = str(entry.get("autoload", ""))
		if _objects_tree_has(root, global_name):
			continue
		var global_item: TreeItem = _objects_tree.create_item(_project_header(root))
		global_item.set_text(0, EventSheetL10n.translate("%s (autoload)") % global_name)
		global_item.set_tooltip_text(0, EventSheetL10n.translate("Browse what the global %s offers - every sheet reaches it by this name.") % global_name)
		global_item.set_metadata(0, str(entry.get("name", "")))
		global_item.set_icon(0, editor_icon("Node"))
		global_item.set_icon_max_width(0, 16)


## One object's card under `parent_item`: System, a behaviour, a pack or a global.
func _add_object_card(parent_item: TreeItem, card: Dictionary, provider_icons: Dictionary) -> void:
	var provider: String = str(card.get("provider"))
	var label: String = str(card.get("label"))
	# A global is the project's own object, said to be one.
	if bool(card.get("global")):
		label = EventSheetL10n.translate("%s (autoload)") % label
	var item: TreeItem = _objects_tree.create_item(parent_item)
	if provider == "Core":
		item.set_custom_color(0, EventSheetPopupUI.readable_on_panel(GROUP_COLOR_NODE_TYPE))
	item.set_text(0, label)
	var tooltip: String = "Browse %s's conditions, actions, and triggers." % str(card.get("label"))
	# A pack can ship editor tooling as well as gameplay verbs, and until you installed it
	# nothing said so. The census reads the pack's own emitted scripts, so the card cannot claim a
	# dock the pack stopped hanging.
	var adds: String = EventSheetEditorToolCensus.summary(
		EventSheetEditorToolCensus.from_pack(PACK_DIRECTORIES.addon_pack_directory(provider)))
	if not adds.is_empty():
		item.set_text(0, "%s  ·  %s" % [label, adds])
		tooltip += "\n%s" % adds
	item.set_tooltip_text(0, tooltip)
	item.set_metadata(0, provider)
	# Same icon discipline as the classic tree: the provider's own icon at 16px, never
	# scaled up; System gets the Node glyph from the editor theme.
	var item_icon: Texture2D = provider_icons.get(provider, null) as Texture2D
	if provider == "Core":
		# System is the gear on every sheet row, so it is the gear here too - not the Node ring,
		# which says "a node" about the one object that is not one.
		item_icon = system_gear_icon(EventSheetPalette.scaled(16), EventSheetPopupUI.secondary_text_color())
	if item_icon == null:
		item_icon = editor_icon("Script")
	if item_icon != null:
		item.set_icon(0, item_icon)
		item.set_icon_max_width(0, 16)


## The Your Project section's head, made the first time a card needs it: the project's own globals
## and classes, after the packs.
func _project_header(root: TreeItem) -> TreeItem:
	for child: TreeItem in root.get_children():
		if str(child.get_metadata(0)) == PROJECT_HEADER_META:
			return child
	var header: TreeItem = _objects_tree.create_item(root)
	header.set_text(0, "Your Project")
	header.set_metadata(0, PROJECT_HEADER_META)
	header.set_custom_color(0, EventSheetPopupUI.readable_on_panel(GROUP_COLOR_CUSTOM))
	header.set_selectable(0, false)
	return header


## Whether a card already offers `provider`, at the top or under a section head.
func _objects_tree_has(root: TreeItem, provider: String) -> bool:
	for child: TreeItem in root.get_children():
		if str(child.get_metadata(0)) == provider:
			return true
		for grandchild: TreeItem in child.get_children():
			if str(grandchild.get_metadata(0)) == provider:
				return true
	return false


## Your Project: the game's OWN classes and autoloads as object cards, so code you wrote
## yourself is one pick away with no annotations, no wizard, and no moving files. Picking a
## card scopes the tree exactly like a pack's card does - the members are reflected on
## demand (script-level, never instanced) by _project_definitions_for.
##
## Kept as its own section, never merged into the vocabulary categories: unannotated project
## members are a large, uncurated surface, and dumping them among the curated verbs is the
## "silent vocabulary pollution" the autoload provider path already refuses.
func _populate_project_cards(root: TreeItem) -> void:
	# A global sits at the top beside System, so this section is the project's classes only.
	var entries: Array = EventSheetProjectScanner.list_project_classes().filter(func(entry: Dictionary) -> bool:
		return str(entry.get("autoload", "")).is_empty())
	if entries.is_empty():
		return
	var header: TreeItem = _classes_header(root)
	# Hidden classes are listed too, greyed and marked - hiding must not be a one-way door
	# with no path back, and a card the user cannot see is a card they cannot restore.
	var hidden_names: PackedStringArray = PackedStringArray()
	var by_name: Dictionary = {}
	for entry: Dictionary in entries:
		by_name[str(entry.get("name", ""))] = entry
	# The classes as a tree of kinds: a kind sits under what it is a kind of, each with its own icon
	# and its description on hover. A class the kinds model does not know (an opted-in folder's) is
	# a root of its own.
	var kinds: GDScript = load(CLASS_KINDS_PATH)
	var familiar: bool = EventSheetWords.familiar_words_enabled()
	var placed: Dictionary = {}
	var items: Dictionary = {}
	for node: Dictionary in kinds.kinds_tree():
		var node_name: String = str(node["name"])
		if not by_name.has(node_name):
			continue
		var parent_item: TreeItem = items.get(str(node["base"]), header) as TreeItem
		items[node_name] = _class_card(parent_item, by_name[node_name], str(node["base"]), kinds, familiar,
			hidden_names)
		placed[node_name] = true
	for entry: Dictionary in entries:
		if not placed.has(str(entry.get("name", ""))):
			_class_card(header, entry, "", kinds, familiar, hidden_names)
	for hidden_name: String in hidden_names:
		var hidden_item: TreeItem = _objects_tree.create_item(header)
		hidden_item.set_text(0, "%s (hidden)" % hidden_name)
		hidden_item.set_custom_color(0, EventSheetPopupUI.readable_on_panel(GROUP_COLOR_NEUTRAL))
		hidden_item.set_tooltip_text(0, "You hid %s. Select it to show it again." % hidden_name)
		# The metadata carries the restore intent; selecting it un-hides rather than scoping.
		hidden_item.set_metadata(0, "%s%s" % [UNHIDE_PREFIX, hidden_name])


## The head of the project's classes, made at the very top the first time a class needs it.
func _classes_header(root: TreeItem) -> TreeItem:
	for child: TreeItem in root.get_children():
		if str(child.get_metadata(0)) == CLASSES_HEADER_META:
			return child
	var header: TreeItem = _objects_tree.create_item(root)
	header.set_text(0, EventSheetL10n.translate("Your classes"))
	header.set_metadata(0, CLASSES_HEADER_META)
	header.set_custom_color(0, EventSheetPopupUI.readable_on_panel(GROUP_COLOR_CUSTOM))
	header.set_selectable(0, false)
	return header


## One class of the project as a card under `parent_item`: its name, what it is a kind of, its own
## icon (the `@icon` it declares, else the editor's icon for what it is built on) and its description
## on hover. Returns the item so its kinds nest under it. A class the reader hid is only noted.
func _class_card(parent_item: TreeItem, entry: Dictionary, base_text: String, kinds: GDScript, familiar: bool,
		hidden_names: PackedStringArray) -> TreeItem:
	var entry_name: String = str(entry.get("name", ""))
	if EventSheetVocabularyCatalog.is_class_excluded(entry_name):
		hidden_names.append(entry_name)
		return parent_item
	var item: TreeItem = _objects_tree.create_item(parent_item)
	var engine_base: String = ""
	var declared_base: String = base_text
	for info: Dictionary in ProjectSettings.get_global_class_list():
		if str(info.get("class", "")) == entry_name:
			engine_base = str(info.get("base", ""))
			declared_base = kinds.declared_base(FileAccess.get_file_as_string(str(entry.get("path", ""))))
			item.set_text(0, entry_name)
			var picture: String = str(info.get("icon", ""))
			if picture.begins_with("res://") and ResourceLoader.exists(picture):
				var texture: Texture2D = load(picture) as Texture2D
				if texture != null:
					item.set_icon(0, texture)
	if declared_base.is_empty():
		declared_base = engine_base
	item.set_text(0, entry_name)
	var summary: String = "%s %s" % [kinds.word("kind_of", familiar), declared_base]
	var described: String = kinds.description_of(FileAccess.get_file_as_string(str(entry.get("path", ""))))
	var tip: String = "%s - %s" % [entry_name, summary] if described.is_empty() else "%s - %s\n%s" % [entry_name, summary, described]
	item.set_tooltip_text(0, tip + "\n" + EventSheetL10n.translate("Browse what %s offers - its own, then everything it is a kind of.") % entry_name)
	# The metadata is the provider id the scoped tree filters on, which for a reflected class IS the
	# class name (see EventSheetClassDBSource).
	item.set_metadata(0, entry_name)
	if item.get_icon(0) == null:
		var project_icon: Texture2D = editor_icon(engine_base) if not engine_base.is_empty() else null
		if project_icon == null:
			project_icon = editor_icon("Script")
		if project_icon != null:
			item.set_icon(0, project_icon)
	item.set_icon_max_width(0, 16)
	return item


## Identity-safe membership: two reflected contributions of the SAME verb can be different
## objects, because the catalog hands back a COPY for any verb it refined. Comparing by
## reference let a renamed verb appear beside its un-renamed twin (same provider::id, two
## rows), so membership is decided by identifier.
static func _contains_definition(definitions: Array, candidate: ACEDefinition) -> bool:
	if candidate == null:
		return true
	var identifier: String = candidate.get_identifier()
	for existing: ACEDefinition in definitions:
		if existing != null and existing.get_identifier() == identifier:
			return true
	return false


## The reflected verbs for a scoped project class, or [] when the scope is not one of the
## project's own classes. Autoloads emit `Singleton.member()`; everything else keeps the
## retargetable `{target.}member()` shape.
func _project_definitions_for(provider: String) -> Array[ACEDefinition]:
	if provider.strip_edges().is_empty():
		return []
	for entry: Dictionary in EventSheetProjectScanner.list_project_classes():
		if str(entry.get("name", "")) == provider:
			# The catalog refines presentation only (renames, categories, hidden entries);
			# ids and emitted calls come through untouched, which is what lets a project
			# delete the catalog without changing a single compiled sheet.
			return EventSheetVocabularyCatalog.apply(
				EventSheetClassDBSource.definitions_for_class(provider, str(entry.get("autoload", ""))))
	return []


## Single-click an object (the event-sheet first step): scope the classic tree to its verbs.
## The pointer resting on an object row describes it in the strip - the row's own tooltip, said
## where the reader is already looking.
func _on_objects_tree_gui_input(input_event: InputEvent) -> void:
	var click: InputEventMouseButton = input_event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		var clicked: TreeItem = _objects_tree.get_item_at_position(click.position)
		open_global_menu(global_script_for(str(clicked.get_metadata(0)) if clicked != null else ""))
		return
	var key: InputEventKey = input_event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode in [KEY_ESCAPE, KEY_F1]:
		if key.keycode == KEY_ESCAPE:
			close()
		else:
			_request_help()
		_objects_tree.accept_event()
		return
	if not (input_event is InputEventMouseMotion):
		return
	var hovered: TreeItem = _objects_tree.get_item_at_position((input_event as InputEventMouseMotion).position)
	if hovered != null and not hovered.get_tooltip_text(0).is_empty():
		_say(hovered.get_text(0), hovered.get_tooltip_text(0))


## The script the global an object card stands for runs - its Autoload row's script, or the script on
## the root of its scene - or "" when the card is not a global.
static func global_script_for(card: String) -> String:
	var target: String = EventSheetAutoloads.file_of(card) if not card.is_empty() else ""
	if target.is_empty():
		# The cards of globals the vocabulary does not publish are named by their class_name.
		for entry: Dictionary in EventSheetProjectScanner.list_autoloads() if not card.is_empty() else []:
			if str(entry.get("name", "")) == card:
				target = str(entry.get("path", ""))
	return EventSheetACEGenerator.scene_root_script(target) if target.get_extension() == "tscn" else target


## A global's right-click: Global settings…, the form it was made with, reopened on its script.
func open_global_menu(script_path: String) -> void:
	if script_path.is_empty():
		return
	var menu: PopupMenu = PopupMenu.new()
	menu.add_item(EventSheetL10n.translate("Global settings…"), 0)
	menu.id_pressed.connect(func(_id: int) -> void:
		close()
		global_settings_requested.emit(script_path))
	menu.popup_hide.connect(menu.queue_free, CONNECT_DEFERRED)
	_window.add_child(menu)
	EventSheetWindowPlacement.popup_at(menu, EventSheetWindowPlacement.pointer_for(menu))


## Opens the highlighted entry of the first page.
func _on_object_tree_selected() -> void:
	var selected: TreeItem = _objects_tree.get_selected()
	if _objects_page == null or not _objects_page.visible or selected == null or not (selected.get_metadata(0) is String):
		return
	# The way back from "Hide everything from X": selecting the greyed card restores it.
	var chosen: String = str(selected.get_metadata(0))
	if chosen.begins_with(_scene_page.NODE_PREFIX):
		_enter_scene_node(chosen.trim_prefix(_scene_page.NODE_PREFIX))
		return
	if chosen.begins_with(_scene_page.SCENE_PREFIX):
		load("res://addons/eventsheet/editor/dock/scene_objects.gd").choose(
			str(_scene_page.outline().get("script_path", "")), chosen.trim_prefix(_scene_page.SCENE_PREFIX))
		_scene_page.reset()
		_populate_object_cards()
		return
	if chosen == BROWSE_ALL_META:
		_object_filter_provider = ""
		_unique_scope = {}
		_show_classic(false)
		_refresh_tree()
		_select_first_match()
		if _search.is_inside_tree():
			_search.grab_focus()
		return
	if chosen.begins_with(UNHIDE_PREFIX):
		var restored: String = chosen.trim_prefix(UNHIDE_PREFIX)
		EventSheetVocabularyCatalog.set_class_excluded(restored, false)
		_populate_object_cards()
		_help_strip.show_note(restored, EventSheetL10n.translate("%s is visible again.") % restored)
		return
	# A Functions entry is not an object to browse - it IS the row, so picking it adds the call.
	if chosen.begins_with(FUNCTION_PREFIX):
		_commit_function_call(chosen.trim_prefix(FUNCTION_PREFIX))
		return
	# A `%name` entry scopes to the CLASS the scene said the node is, and remembers the node itself so
	# every row picked under it is written on that node by name.
	if chosen.begins_with(UNIQUE_PREFIX) or chosen.begins_with(NARROW_PREFIX):
		var plain: bool = chosen.begins_with(NARROW_PREFIX)
		var parts: PackedStringArray = chosen.trim_prefix(NARROW_PREFIX if plain else UNIQUE_PREFIX).split("|")
		if parts.size() == 2:
			_unique_scope = {"name": parts[0], "class": parts[1], "plain": plain}
			_object_filter_provider = parts[1]
			_objects_back.text = "◂ %s · %s" % [EventSheetL10n.translate("All objects"), selected.get_text(0)]
			_show_classic(true)
			_refresh_tree()
			_select_first_match()
			_search.grab_focus()
		return
	_unique_scope = {}
	_object_filter_provider = str(selected.get_metadata(0))
	_objects_back.text = "◂ %s · %s" % [EventSheetL10n.translate("All objects"), selected.get_text(0)]
	_show_classic(true)
	_refresh_tree()
	_select_first_match()
	_search.grab_focus()


## The rows a query is asked of in this window, before the search puts them in order: the window and the
## quick add box take them from here, so both ask the same rows.
func _gather(query: String, mode: String, signals_only: bool) -> Array[ACEDefinition]:
	var filtering: bool = not query.is_empty()
	var definitions: Array[ACEDefinition] = _registry.search(query)
	# Event-sheet vocabulary bridge: familiar event-sheet phrases also find their Godot equivalents.
	for synonym_query: String in _c3_synonym_queries(query):
		for extra_definition: ACEDefinition in _registry.search(synonym_query):
			if not definitions.has(extra_definition):
				definitions.append(extra_definition)
	# The verb aliases as SEARCH: a reader should never have to know which words the editor is
	# currently in to find the row they mean, so either name answers whichever vocabulary is on.
	for alias_key: String in alias_query_keys(query):
		var alias_parts: PackedStringArray = alias_key.split("::")
		var aliased: ACEDefinition = _registry.find_definition(alias_parts[0], alias_parts[1])
		if aliased != null and not definitions.has(aliased):
			definitions.append(aliased)
	# The other editor's names, straight from the importer's table: "go to layout" finds Change
	# Scene by its id rather than by a guessed search word, and the row then says the phrase back.
	_foreign_phrase_by_id = foreign_query_matches(query)
	if not _foreign_phrase_by_id.is_empty():
		for candidate: ACEDefinition in _registry.get_all_definitions():
			if _foreign_phrase_by_id.has(str(candidate.id)) and not definitions.has(candidate):
				definitions.append(candidate)
	# The other direction: a Godot user types the CALL they know. Every row whose template
	# writes that call answers, and so does the row the reading's idiom tables name for it, so
	# `queue_free` lands on Destroy and `is_on_floor` on Is on floor. The GDScript is written beside
	# the name below, which is what makes the two names visibly the same thing.
	_code_query = query if EventSheetCodeSearch.is_code_query(query) else ""
	if not _code_query.is_empty():
		for candidate: ACEDefinition in EventSheetCodeSearch.matching_definitions(
				_registry.get_all_definitions(), _code_query):
			if not definitions.has(candidate):
				definitions.append(candidate)
		var idiom_query: String = EventSheetCodeSearch.idiom_words(_code_query)
		if not idiom_query.is_empty():
			for idiom_definition: ACEDefinition in _registry.search(idiom_query):
				if not definitions.has(idiom_definition):
					definitions.append(idiom_definition)
	# "All of <host class>": the sheet's own class reflected on demand from ClassDB,
	# so ANY engine class is browsable vocabulary even without curated coverage
	# (and future Godot classes work the day they ship). Search filters by display
	# name like everything else; Simple Mode skips the deep end.
	if _reflect_class_provider.is_valid() and not signals_only:
		var simple: bool = _simple_mode_provider.is_valid() and bool(_simple_mode_provider.call())
		if not simple:
			var query_lower: String = query.to_lower()
			# The catalog applies HERE too. Without it every Rename / Hide offered on this
			# section was a silent no-op that still reported success, and this is the section
			# a user meets most (it is the sheet's own host class).
			for reflected: ACEDefinition in EventSheetVocabularyCatalog.apply(
					EventSheetClassDBSource.definitions_for_class(str(_reflect_class_provider.call()))):
				if filtering and not reflected.display_name.to_lower().contains(query_lower):
					continue
				if not _contains_definition(definitions, reflected):
					definitions.append(reflected)
	# Fuzzy fallback ("stt" -> Set Time Scale): subsequence matches on the display name
	# join AFTER exact + synonym hits, capped so noise never buries real matches.
	# Near spellings are for reading down a list: a row found only that way is never the one Enter adds.
	if filtering and query.length() >= 2 and not bool(_context.get("no_near_spellings", false)):
		var fuzzy_added: int = 0
		var already: Dictionary = {}
		for definition: ACEDefinition in definitions:
			already[definition] = true
		for candidate: ACEDefinition in _registry.get_all_definitions():
			if fuzzy_added >= 12:
				break
			if already.has(candidate):
				continue
			if fuzzy_match(query, candidate.display_name):
				definitions.append(candidate)
				fuzzy_added += 1
	# The open file's OWN functions are vocabulary too: typing part of a function's name finds it
	# here, as the ordinary Call Function row aimed at that function. Search only - browsing them
	# is the object page's Functions section, and an unfiltered tree should not grow a second copy.
	if filtering:
		for function_definition: ACEDefinition in function_call_definitions(_open_sheet(), _registry):
			if function_matches_query(function_definition, query):
				definitions.append(function_definition)
	# And so are the LIGHTING NODES of the open scene: the same verbs, one copy per node,
	# with the node already chosen. Browsed as well as searched, because "which of my lights" is the
	# question a reader arrives with and a shelf they have to type to find is a shelf nobody meets.
	# And so are the DIALS of the shader materials that scene's nodes wear, on the same footing and
	# for the same reason: "which of my effects" is the question, and the dial names are the shader's
	# to give. A sheet whose scene wears no shader material grows no shelves and no general shelf.
	_gathered_dials = [] as Array[ACEDefinition]
	if not signals_only:
		_gathered_dials = _shelf("dials", filtering, effect_dial_definitions)
		for dial_definition: ACEDefinition in _gathered_dials:
			if not filtering or shelf_matches_query(dial_definition, query):
				definitions.append(dial_definition)
		for light_definition: ACEDefinition in _shelf("lights", filtering, scene_lighting_definitions):
			if not filtering or shelf_matches_query(light_definition, query):
				definitions.append(light_definition)
	# And the SIGNALS the project's own scripts declare, off the node or the Autoload that emits
	# them. Offered whether or not the picker is signals-only, because "react to something my code
	# already announces" is the whole question here and it is asked from both doors.
	for signal_definition: ACEDefinition in _shelf("signals", filtering, scene_signal_definitions):
		if not filtering or shelf_matches_query(signal_definition, query):
			definitions.append(signal_definition)
	# And the METHODS those same scripts declare, on the same shelves and for the same reason: "tell
	# my own object to do the thing I wrote" is the other half of the question, and it was the half
	# that had no entry at all - only a Call Method row with a typed string in it. Never in the
	# signals-only door, where a method is not an answer to anything being asked.
	if not signals_only:
		for method_definition: ACEDefinition in _shelf("methods", filtering, scene_method_definitions):
			if not filtering or shelf_matches_query(method_definition, query):
				definitions.append(method_definition)
	# Fixable preconditions never HIDE an entry any more: the behaviour-only host verbs off a plain
	# sheet and the Editor object off a game sheet stay LISTED, greyed, with the one-line reason as
	# the fix (see EventSheetPickerGates). The context is computed once here - the single chokepoint
	# `definitions` passes through - and read per entry where the tree items are built.
	var is_behavior_sheet: bool = _behavior_mode_provider.is_valid() and bool(_behavior_mode_provider.call())
	var tool_gate_wired: bool = _tool_mode_provider.is_valid()
	var is_tool_sheet: bool = tool_gate_wired and bool(_tool_mode_provider.call())
	_gate_context = EventSheetPickerGates.context_for(
		_open_sheet(), is_behavior_sheet, tool_gate_wired, is_tool_sheet)
	# Object-first scope: a picked object card narrows the tree to that provider's verbs
	# (search still filters WITHIN the object, exactly the event-sheet second step).
	if not _object_filter_provider.is_empty():
		# A "Your Project" card scopes to a class the registry has no definitions for - its
		# verbs are reflected on demand here, so they exist to be scoped to. Reflection is
		# cached per class, so re-entering the same object costs a dictionary lookup.
		for project_definition: ACEDefinition in _project_definitions_for(_object_filter_provider):
			if not _contains_definition(definitions, project_definition):
				definitions.append(project_definition)
		# A scoped `%name` offers its class's members with the node already answered. They come from
		# the same reflection a project card uses, so an engine class the registry has no curated
		# vocabulary for still has verbs to scope to.
		for unique_definition: ACEDefinition in _unique_scope_definitions():
			if not _contains_definition(definitions, unique_definition):
				definitions.append(unique_definition)
		var provider_scoped: Array[ACEDefinition] = []
		for scoped_candidate: ACEDefinition in definitions:
			if str(scoped_candidate.provider_id) == _object_filter_provider:
				provider_scoped.append(scoped_candidate)
		definitions = provider_scoped
		# A picked name also offers the rows of what its class is a kind of, aimed at it.
		for base_definition: ACEDefinition in _picked_base_definitions():
			if not _contains_definition(definitions, base_definition):
				definitions.append(base_definition)
	# Reactivity steering: surface a polling condition's reactive twin beside it (off the shared
	# ACEDescriptor.REACTS_TO map), so "react instead?" is one keystroke away; _best_match_item then
	# pre-selects it, and the mode filter below drops the trigger where it is not a valid choice.
	if filtering:
		var reactive_twins: Array[ACEDefinition] = []
		# Asked of thousands of rows, so the list is looked up as a table and never walked per row.
		var listed: Dictionary = {}
		for matched: ACEDefinition in definitions:
			listed[matched] = true
		for matched: ACEDefinition in definitions:
			var twin_id: String = _reactive_twin_id(matched)
			if twin_id.is_empty():
				continue
			var twin_def: ACEDefinition = _registry.find_definition(matched.provider_id, twin_id)
			if twin_def != null and not listed.has(twin_def):
				listed[twin_def] = true
				reactive_twins.append(twin_def)
		definitions.append_array(reactive_twins)
	return definitions


func _refresh_tree() -> void:
	if _tree == null or _registry == null:
		return
	_tree.clear()
	_shelf_awaits_reads = false
	_lead_item = null
	_lead_ruled = false
	_say_read_as(PackedStringArray())
	_readers_hidden = EventSheetVocabularyCatalog.hidden_keys()
	var root: TreeItem = _tree.create_item()
	# The whole sentence a reader typed - object, verb and value - filtered by its WORDS. A value
	# ("0.4", "\"boss\"") is not a word any row's name contains, so leaving it in the filter is what
	# made "boss fla 0.4" find nothing; it is what the row will be SET to, and it is picked up again
	# at commit. A query that is nothing but a value still searches for it literally, because then
	# it is the only thing the reader gave us to go on.
	var typed: String = _search.text.strip_edges()
	var query: String = EventSheetQuickAdd.words_query(typed)
	if query.is_empty():
		query = typed
	var mode: String = str(_context.get("mode", "new_event"))
	var signals_only: bool = bool(_context.get("signals_only", false))
	var is_event_mode: bool = mode in ["new_event", "new_condition_event", "new_sub_condition_event"]
	var filtering: bool = not query.is_empty()

	_blank_event_highlighted = false
	# One node of the scene is picked: the list is its rows and nothing else.
	if _scene_page != null and not _scene_page.scope.is_empty():
		_gate_context = {}
		_scene_page.fill_scope(_tree, root, query, mode)
		return
	# ─────────────────────────────────────────────────────────────────────────────────────────────
	# A blank event is an event: it runs every tick. So the Add event dialog offers it FIRST, already
	# highlighted, and Enter makes it - the reader who just wants "do this every frame" never has to
	# hunt for a condition to satisfy the dialog. It only appears where a whole new TOP-LEVEL event is
	# being made (a sub-event's blank form is Add blank sub-event, and appending to an existing event
	# needs a real condition), and it survives a search that plainly means it.
	var blank_item: TreeItem = null
	if _blank_event_offered(mode, signals_only, query):
		blank_item = _tree.create_item(root)
		blank_item.set_text(0, EventSheetL10n.translate("(none - runs every frame)"))
		blank_item.set_metadata(0, {"blank_event": true})
		blank_item.set_tooltip_text(0, EventSheetL10n.translate(
			"An event with no condition of its own runs every frame."))

	# A line of GDScript typed instead of words: the row it reads as leads the list, said to come from
	# the reader's own code, and a line with no row offers to stay a line of code.
	_add_from_code_rows(root, typed, mode)

	var group_nodes: Dictionary = {}
	# Pre-declare node-type sections for event creation so they appear in a stable order.
	# While filtering, empty pre-declared sections are hidden (created on demand below).
	if is_event_mode and not signals_only and not filtering:
		for node_type: String in EVENT_PICKER_GROUPS:
			group_nodes[node_type] = _make_group_item(root, node_type, true)

	# ⭐ Favorites + ★ Recent now live in dedicated left panes (see _refresh_side_panes), not as
	# in-tree groups - so they stay visible while you browse categories, Create-Node style.

	var definitions: Array[ACEDefinition] = _gather(query, mode, signals_only)
	# A typed search is read and put in order by the one search; an untyped list keeps its browsing order.
	var found: Dictionary = {}
	if filtering:
		found = RowSearch.find(typed, definitions, _search_context(query, mode, signals_only))
		definitions = found["rows"]
		_lead_ruled = true
		_say_read_as(found["read_as"])
	# Featured ACEs (the everyday verbs) float to the top of their group + render bold below - the "highlight".
	elif not definitions.is_empty():
		var __featured: Array[ACEDefinition] = []
		var __rest: Array[ACEDefinition] = []
		for __d: ACEDefinition in definitions:
			if _is_featured(__d):
				__featured.append(__d)
			else:
				__rest.append(__d)
		definitions = __featured
		definitions.append_array(__rest)
	if not filtering:
		definitions = ordered_variable_verbs(definitions)
	var lead: ACEDefinition = found.get("lead")
	# Add event asks what happens: its conditions and triggers are listed first, and the actions after them.
	var later: Array[ACEDefinition] = [] as Array[ACEDefinition]
	var held_back: Dictionary = {}
	if filtering and mode == "new_event" and not signals_only:
		var sooner: Array[ACEDefinition] = [] as Array[ACEDefinition]
		for definition: ACEDefinition in definitions:
			if definition.ace_type == ACEDefinition.ACEType.ACTION and definition != lead:
				later.append(definition)
				held_back[definition] = true
			else:
				sooner.append(definition)
		definitions = sooner
		definitions.append_array(later)
	for definition: ACEDefinition in definitions:
		if not _is_allowed_for_mode(definition, mode, signals_only):
			continue
		var node_type: String = str(definition.metadata.get("node_type", "")).strip_edges()
		# ────────────────────────────────────────────────────────────────────────────────────────
		# The 3D page. Scoping a row to a node type is what decides which objects may drop it, and
		# until now it also decided where it was FILED - so every 3D verb sat in one flat "Node3D"
		# list while the 2D ones were sorted into named sections. A row filed on the 3D page keeps
		# that page, which is the only way a node-scoped row can be sorted the way an unscoped one
		# is. Held to these two pages on purpose (3D, and Drawing: Godot calls): they are the only
		# categories a shipped row spells this way, so no existing row's group can move under them.
		var paged: bool = _category_of(definition).begins_with(SPATIAL_PAGE_PREFIX) \
			or _category_of(definition).begins_with(DRAWING_PAGE_PREFIX)
		var is_node_type_group: bool = not node_type.is_empty() and not paged
		var group_key: String = node_type if is_node_type_group else _category_of(definition)
		# Every comparison but the lead one files under Variables ▸ All comparisons, wherever
		# its descriptor's own category puts it. Outranks the node-type filing for the same reason
		# the page prefix does: what a row IS beats where it happens to have been filed.
		var comparison_key: String = comparison_group_key(definition)
		if not comparison_key.is_empty():
			group_key = comparison_key
			is_node_type_group = false
		# The Multiplayer triggers sort onto three named shelves inside their own section, for
		# the same reason the comparisons do: "what can happen in a networked game" is a list nobody
		# reads flat. Outranks the node-type filing so a spawner's own event is still found under
		# Multiplayer, where the reader went looking for it.
		var multiplayer_key: String = multiplayer_group_key(definition)
		if not multiplayer_key.is_empty():
			group_key = multiplayer_key
			is_node_type_group = false
		# A row the picker built for one node of the open scene is filed under that node,
		# not under the class it is: the reader picked "Torch", not "PointLight2D".
		var light_key: String = scene_lighting_group_key(definition)
		if not light_key.is_empty():
			group_key = light_key
			is_node_type_group = false
		# The same filing for the effect dials, and for the free-string rows beside them: a reader who
		# picked "Boss" and "dissolve" picked a node and a dial, not the class CanvasItem.
		var effect_key: String = effect_group_key(definition, not _gathered_dials.is_empty())
		if not effect_key.is_empty():
			group_key = effect_key
			is_node_type_group = false
		# A row about a node the sentence named stands under that node; the actions of Add event under one head.
		var named_group: String = str(definition.metadata.get(RowSearch.GROUP_META, ""))
		if not named_group.is_empty():
			group_key = named_group
			is_node_type_group = false
		if held_back.has(definition):
			group_key = EventSheetL10n.translate("Actions")
			is_node_type_group = false
		var group_item: TreeItem = _resolve_group_item(root, group_nodes, group_key, is_node_type_group)
		var item: TreeItem = _tree.create_item(group_item)
		if definition == lead:
			_lead_item = item
		var featured: bool = _is_featured(definition)
		# Featured rows lead with a star so the highlight is legible even where bold barely
		# differs from regular (small font sizes / some system fonts).
		var words: PackedStringArray = _row_words(definition)
		item.set_text(0, ("★ " + words[0]) if featured else words[0])
		var item_icon: Texture2D = resolve_definition_icon(definition)
		if item_icon != null:
			item.set_icon(0, item_icon)
			item.set_icon_max_width(0, 16)
		# A pack class the editor theme can't resolve (custom classes aren't EditorIcons) still
		# gets a section icon: promote the first row's own @ace_icon texture onto its header.
		# Guarded to explicit res:// icons so a builtin row's kind dot never claims a header.
		if group_item.get_icon(0) == null and definition.icon.strip_edges().begins_with("res://") and item_icon != null:
			group_item.set_icon(0, item_icon)
			group_item.set_icon_max_width(0, 16)
		item.set_tooltip_text(0, words[1])
		item.set_metadata(0, definition)
		# A gated entry is greyed, never gone: the tooltip leads with the reason, and selecting it
		# turns the Add button into the fix (see _on_definition_selected).
		var entry_gate: Dictionary = EventSheetPickerGates.gate_for(definition, _gate_context)
		if not entry_gate.is_empty():
			item.set_custom_color(0, EventSheetPopupUI.readable_on_panel(GROUP_COLOR_NEUTRAL))
			item.set_tooltip_text(0, "%s\n%s" % [
				EventSheetPickerGates.reason_text(entry_gate), item.get_tooltip_text(0)])
		_add_help_button(item, definition)
		if featured:
			var __bold: Font = _bold_font()
			if __bold != null:
				item.set_custom_font(0, __bold)

	_add_stack_queue_rows(root, group_nodes, mode, signals_only, query)
	_add_alias_rows(root, group_nodes, mode, signals_only, query)
	var matched_here: bool = root.get_child_count() > 0
	if filtering and not signals_only and not mode.begins_with("replace") and _object_filter_provider.is_empty():
		_add_library_rows(root, query, found, mode, matched_here)

	# The picker never renders an EMPTY list: a query that matched nothing gets the NEAREST entries
	# (the same ranker, relaxed - a word that missed no longer disqualifies) and then RECIPES, whole
	# worked examples out of the guides' own self-drawing figures, inserted as real rows. The plain
	# advice line survives only for the query nothing at all is near.
	if filtering and not matched_here:
		var candidates: Array[ACEDefinition] = []
		for near_candidate: ACEDefinition in _registry.get_all_definitions():
			if _is_allowed_for_mode(near_candidate, mode, signals_only):
				candidates.append(near_candidate)
		var nearest: Array[ACEDefinition] = EventSheetPickerRecipes.nearest_definitions(query, candidates)
		if not nearest.is_empty():
			var nearest_header: TreeItem = _make_group_item(root, EventSheetL10n.translate("Nearest matches"), false)
			nearest_header.collapsed = false
			for near_definition: ACEDefinition in nearest:
				var near_item: TreeItem = _tree.create_item(nearest_header)
				near_item.set_text(0, _item_label(near_definition))
				var near_icon: Texture2D = resolve_definition_icon(near_definition)
				if near_icon != null:
					near_item.set_icon(0, near_icon)
					near_item.set_icon_max_width(0, 16)
				near_item.set_tooltip_text(0, _item_tooltip(near_definition))
				near_item.set_metadata(0, near_definition)
		# Recipes make whole events, so they are offered where whole events go.
		if not signals_only and mode in ["new_event", "new_condition_event"] and not EventSheetPickerRecipes.ready():
			EventSheetPickerRecipes.warm()
			_shelf_awaits_reads = true
			_draw_again_when_read()
		elif not signals_only and mode in ["new_event", "new_condition_event"]:
			var recipes: Array[Dictionary] = EventSheetPickerRecipes.search(query)
			if not recipes.is_empty():
				var recipes_header: TreeItem = _make_group_item(root, EventSheetL10n.translate("Recipes"), false)
				recipes_header.collapsed = false
				for recipe: Dictionary in recipes:
					var recipe_item: TreeItem = _tree.create_item(recipes_header)
					recipe_item.set_text(0, str(recipe.get("title", "")))
					recipe_item.set_tooltip_text(0, EventSheetL10n.translate("Inserts the worked example from %s as real rows, ready to retune.")
						% str(recipe.get("page_title", "")))
					recipe_item.set_metadata(0, {"recipe": recipe})
	if filtering and root.get_child_count() == 0:
		var empty_item: TreeItem = _tree.create_item(root)
		empty_item.set_text(0, "No matches for \"%s\" - try a plainer word like \"move\", \"spawn\", or \"hide\"." % query)
		empty_item.set_selectable(0, false)
		empty_item.set_custom_color(0, EventSheetPopupUI.readable_on_panel(GROUP_COLOR_NEUTRAL))

	# A node of the scene that the words name, above the rows.
	if _scene_page != null:
		_scene_page.named_item = null
		if filtering and not signals_only and not mode.begins_with("replace") and _object_filter_provider.is_empty():
			_scene_page.add_search_matches(_tree, root, query)

	# First-open calm: with no query the tree reads as a table of contents - every section starts
	# collapsed (the event-sheet reflex: pick the object first, then browse its verbs) instead of
	# 250+ rows under dozens of expanded headers. Searching rebuilds the tree expanded so matches
	# are immediately visible, and preselect() re-expands the ancestors of a targeted entry.
	if not filtering:
		var section: TreeItem = root.get_first_child()
		while section != null:
			section.collapsed = true
			section = section.get_next()

	# With nothing typed, the blank event is what Enter makes: it is the first entry and it
	# starts selected, so "an event that runs every tick" costs one key.
	if blank_item != null and not filtering:
		blank_item.select(0)
		_on_blank_event_highlighted()


## A listed row's [label, tooltip]. While the window is open a row says the same on every key, so both are
## written once; a search for a line of code puts that line's words in the labels, so those are never kept.
func _row_words(definition: ACEDefinition) -> PackedStringArray:
	var said_in: String = "%s %s %s" % [TranslationServer.get_tool_locale(), EventSheetWords.verb_words_enabled(),
		_code_query]
	if str(_search_cache.get("row_words_in", "")) != said_in:
		_search_cache["row_words_in"] = said_in
		_search_cache["row_words"] = {}
	var kept: Dictionary = _search_cache["row_words"]
	var key: int = definition.get_instance_id()
	var known: Variant = kept.get(key)
	if known != null:
		return known
	var words: PackedStringArray = PackedStringArray([_item_label(definition), _item_tooltip(definition)])
	if _code_query.is_empty():
		kept[key] = words
	return words


## The behaviour library's rows beside the project's own, at most three: "<pack> · <the row that says it>".
## One is highlighted only when it names what was typed better than any row of the project.
func _add_library_rows(root: TreeItem, query: String, found: Dictionary, mode: String, matched_here: bool) -> void:
	# The list is read on a worker thread: a search that gets here first shows the project's rows now, and
	# the library's join them when it is ready.
	if not EventSheetPackLibrary.search_ready():
		EventSheetPackLibrary.warm_search()
		_shelf_awaits_reads = true
		_draw_again_when_read()
		return
	if not _search_cache.has("library"):
		_search_cache["library"] = EventSheetPackLibrary.search_members(
			EventSheetPackLibrary.LIBRARY_ROOT, library_project_root)
	var hits: Array[Dictionary] = RowSearch.library_hits(found["reading"], _search_cache["library"],
		{"mode": mode, "host_class": str(_open_sheet().host_class) if _open_sheet() != null else "Node"})
	if hits.is_empty():
		return
	if not matched_here:
		var said: TreeItem = _tree.create_item(root)
		said.set_text(0, EventSheetL10n.translate("Nothing in this project matches \"%s\".") % query.strip_edges())
		said.set_selectable(0, false)
		said.set_custom_color(0, EventSheetPopupUI.readable_on_panel(GROUP_COLOR_NEUTRAL))
	var header: TreeItem = _make_group_item(root,
		EventSheetL10n.translate("In the behaviour library · not in this project yet"), false)
	header.collapsed = false
	var leads: bool = RowSearch.library_leads(hits, found) \
		and not is_instance_valid(_from_code_item)
	for hit: Dictionary in hits:
		var row: TreeItem = _tree.create_item(header)
		row.set_text(0, "%s · %s  ·  %s" % [str(hit["name"]), str(hit["said"]),
			EventSheetL10n.translate("adds the behaviour first")])
		row.set_tooltip_text(0, EventSheetL10n.translate("In the behaviour library, not in this project yet. Add behaviour… opens the Behaviour library on it; nothing is added from here."))
		row.set_metadata(0, {"library_pack": hit})
		if leads:
			leads = false
			_lead_item = row


## Rows built from the open scene. While words are being typed the scene cannot change, so they are built
## once for the open and read again on every key.
func _shelf(name: String, typing: bool, build: Callable) -> Array[ACEDefinition]:
	if typing and _search_cache.has(name):
		return _search_cache[name]
	var built: Array[ACEDefinition] = build.call(_open_sheet(), _registry)
	if typing:
		_search_cache[name] = built
	return built


## What one search needs to know about where the window was opened.
func _search_context(query: String, mode: String, signals_only: bool) -> Dictionary:
	var sheet: EventSheetResource = _open_sheet()
	# The scene and the sheet's variables cannot change while the window is up, so they are walked once.
	if not _search_cache.has("entries"):
		var reached: Array = []
		var outline: Dictionary = _scene_page.outline()
		for entry: Dictionary in outline.get("entries", []):
			reached.append(SceneObjects.reached(entry, str(outline.get("host_path", "."))))
		RowSearch.tell_apart(reached)
		_search_cache["entries"] = reached
		_search_cache["variables"] = _variables_in_scope()
	var entries: Array = [] if signals_only or mode.begins_with("replace") else _search_cache["entries"]
	var event: EventRow = _context.get("selected_resource") as EventRow
	return search_context(_registry, sheet, query, {
		"mode": mode,
		"entries": entries,
		"variables": _search_cache["variables"],
		"gate_context": _gate_context,
		"cache": _search_cache,
		"narrowed": signals_only or not _object_filter_provider.is_empty(),
		"no_event": mode in ["append_condition", "new_sub_condition_event"] \
			and not RowSearch.has_the_event(sheet, event, mode == "new_sub_condition_event"),
		"named_by_code": _rows_named_by_code(query),
		"allowed": _is_allowed_for_mode.bind(mode, signals_only),
	})


## The rows a line of code or another engine's whole name found: typed exactly, so they lead.
func _rows_named_by_code(query: String) -> Dictionary:
	var named: Dictionary = {}
	if _registry == null:
		return named
	var whole: bool = _foreign_phrase_by_id.values().any(
		func(phrase: Variant) -> bool: return str(phrase).to_lower() == query.to_lower())
	for definition: ACEDefinition in _registry.get_all_definitions() if whole else [] as Array[ACEDefinition]:
		if str(_foreign_phrase_by_id.get(str(definition.id), "")).to_lower() == query.to_lower():
			named[RowSearch.row_key(definition)] = true
	if not _code_query.is_empty() and _code_query.contains("_"):
		for definition: ACEDefinition in EventSheetCodeSearch.matching_definitions(
				_registry.get_all_definitions(), _code_query):
			named[RowSearch.row_key(definition)] = true
	return named


func _host_class() -> String:
	var sheet: EventSheetResource = _open_sheet()
	return str(sheet.host_class) if sheet != null else "Node"


## The same search for the quick add box, which has no window: what the add window of `mode` would be asked
## for these words. `lead` is the row that window would highlight, the reactive twin included; `rows` is
## everything in its order; `library` is given only when the behaviour library answers better.
func quick_find(typed: String, modes: PackedStringArray, selected_resource: Resource) -> Dictionary:
	if _registry == null:
		return {}
	# The window's own state is put back afterwards: this borrows its gathering, not its place.
	var held: Array = [_context, _object_filter_provider, _unique_scope, _search_cache, _variable_catalog,
		_variable_catalog_derived, _gate_context]
	var sheet: EventSheetResource = _open_sheet()
	if _quick_cache.get("sheet") != sheet:
		quick_reset()
		_quick_cache["sheet"] = sheet
	_context = {"mode": modes[0], "signals_only": false, "selected_resource": selected_resource,
		"no_near_spellings": true}
	_object_filter_provider = ""
	_unique_scope = {}
	_search_cache = _quick_cache
	_variable_catalog = _quick_variables
	_variable_catalog_derived = _quick_variables_derived
	_readers_hidden = EventSheetVocabularyCatalog.hidden_keys()
	var words: String = EventSheetQuickAdd.words_query(typed)
	if words.is_empty():
		words = typed.strip_edges()
	var definitions: Array[ACEDefinition] = _gather(words, modes[0], false)
	# The first window with a row for it answers; the rows asked are gathered once for them all.
	var found: Dictionary = {}
	for mode: String in modes:
		_context["mode"] = mode
		var here: Dictionary = _quick_found(typed, words, definitions, mode)
		if found.is_empty() or here.get("lead") != null or not (here.get("library", {}) as Dictionary).is_empty():
			found = here
		if found.get("lead") != null or bool(found.get("withheld", false)) \
				or not (found.get("library", {}) as Dictionary).is_empty():
			break
	_quick_variables_derived = _variable_catalog_derived
	_context = held[0]
	_object_filter_provider = held[1]
	_unique_scope = held[2]
	_search_cache = held[3]
	_variable_catalog = held[4]
	_variable_catalog_derived = held[5]
	_gate_context = held[6]
	return found


## One window's answer for the quick add box: {rows, lead, library, …}.
func _quick_found(typed: String, words: String, definitions: Array[ACEDefinition], mode: String) -> Dictionary:
	var sheet: EventSheetResource = _open_sheet()
	var found: Dictionary = RowSearch.find(typed, definitions, _search_context(words, mode, false))
	var lead: ACEDefinition = found.get("lead")
	if lead != null and _prefer_reactive_twin(words, lead):
		var twin_id: String = _reactive_twin_id(lead)
		for row: ACEDefinition in found["rows"]:
			if row.provider_id == lead.provider_id and row.id == twin_id \
					and not RowSearch.directions().says_the_other_side(row, words) and _is_allowed_for_mode(row, mode, false) \
					and not RowSearch.never_heard(row, _host_class()):
				found["lead"] = row
				break
	found["library"] = {}
	if EventSheetPackLibrary.search_ready() and found.has("reading"):
		if not _search_cache.has("library"):
			_search_cache["library"] = EventSheetPackLibrary.search_members(
				EventSheetPackLibrary.LIBRARY_ROOT, library_project_root)
		var hits: Array[Dictionary] = RowSearch.library_hits(found["reading"], _search_cache["library"],
			{"mode": mode, "host_class": str(sheet.host_class) if sheet != null else "Node"})
		if RowSearch.library_leads(hits, found):
			found["library"] = hits[0]
	return found


## Forgets what the quick add box's search read: the scene, the sheet's variables and the rows made from
## them may have changed since. Called when the box is opened and when a line is submitted.
func quick_reset() -> void:
	_quick_cache = {}
	_quick_variables = [] as Array[Dictionary]
	_quick_variables_derived = false
	if _scene_page != null:
		_scene_page.reset()


## What a row about a thing of yours already answers: the node it is aimed at and the values it names.
static func answered_by_row(definition: ACEDefinition) -> Dictionary:
	var values: Dictionary = (definition.metadata.get(SCENE_PREFILL_META, {}) as Dictionary).duplicate()
	var target: String = str(definition.metadata.get(SCENE_TARGET_META, ""))
	if not target.is_empty():
		values["target"] = target
	return values


## The parts of a search's context the picker and quick add share: the phrase tables of this window.
static func search_context(registry: EventSheetACERegistry, sheet: EventSheetResource, query: String,
		more: Dictionary) -> Dictionary:
	var taught: Dictionary = {}
	for table: Dictionary in [SEARCH_SYNONYMS, _extra_synonyms]:
		for phrase: String in table:
			if query.length() >= 3 and phrase == query.to_lower():
				for definition: ACEDefinition in registry.search(str(table[phrase])):
					taught[RowSearch.row_key(definition)] = true
	var context: Dictionary = {
		"registry": registry,
		"host_class": str(sheet.host_class) if sheet != null else "Node",
		"phrases": PHRASE_FIRST,
		"taught": taught,
	}
	context.merge(more, true)
	return context


func _say_read_as(words: PackedStringArray) -> void:
	if _read_as == null:
		return
	_read_as.visible = not words.is_empty()
	_read_as.text = EventSheetL10n.translate("Read as: %s") % ", ".join(words) if not words.is_empty() else ""
	# The line takes its height from the list, so the window never needs to be taller for having it.
	if _body_holder != null:
		var taken: float = _read_as.get_combined_minimum_size().y \
			+ float(_read_as.get_parent().get_theme_constant("separation")) if _read_as.visible else 0.0
		_body_holder.custom_minimum_size.y = BODY_HEIGHT - taken


## Draws the search again once what a worker thread is reading for it has arrived (the behaviour library's
## list, the guides' recipes), if the picker is still open on the empty-result shelf that asked for them.
func _draw_again_when_read() -> void:
	if _waiting_for_reads or _window == null or not _window.is_inside_tree():
		return
	_waiting_for_reads = true
	while is_instance_valid(_window) and _window.is_inside_tree() \
			and not (EventSheetPackLibrary.search_ready() and EventSheetPickerRecipes.ready()):
		EventSheetPackLibrary.warm_search()
		EventSheetPickerRecipes.warm()
		await _window.get_tree().process_frame
	_waiting_for_reads = false
	if is_instance_valid(_window) and _window.visible and _shelf_awaits_reads:
		_redraw_in_place()


## Draws the list again with the selected row and the scroll left where the reader had them, so an Enter
## pressed as the new rows arrive still adds the row that was chosen. With no row chosen, the first match is.
func _redraw_in_place() -> void:
	var selected: TreeItem = _tree.get_selected()
	var key: String = _row_key(selected)
	var bar: VScrollBar = _tree_scroll_bar()
	var scrolled: float = bar.value if bar != null else 0.0
	_refresh_tree()
	var item: TreeItem = _tree.get_root()
	while item != null and not key.is_empty():
		if _row_key(item) == key:
			item.select(0)
			if bar != null:
				bar.value = scrolled
			return
		item = item.get_next_in_tree()
	_select_first_match()


## What a row stands for, the same before and after a redraw. "" for no row, a heading or a note.
static func _row_key(item: TreeItem) -> String:
	if item == null:
		return ""
	var held: Variant = item.get_metadata(0)
	if held is ACEDefinition:
		return "row %s %s" % [(held as ACEDefinition).provider_id, (held as ACEDefinition).id]
	if held is Dictionary:
		var named: Dictionary = held
		if named.has("recipe"):
			return "recipe %s %s" % [named["recipe"].get("page_id", ""), named["recipe"].get("title", "")]
		if named.has("library_pack"):
			return "pack %s" % named["library_pack"].get("dir", "")
		return str(named)
	return ""


func _tree_scroll_bar() -> VScrollBar:
	for child: Node in _tree.get_children(true):
		if child is VScrollBar:
			return child
	return null


## A library pack is highlighted: the panel says it is not in the project yet, and Add becomes
## Add behaviour….
func _show_library_info(hit: Dictionary) -> void:
	_selected_library_pack = hit.duplicate()
	_selected_recipe = {}
	_selected_definition = null
	_blank_event_highlighted = false
	if _favorite_button != null:
		_favorite_button.set_pressed_no_signal(false)
	if _add_button != null:
		_add_button.disabled = false
		_add_button.text = EventSheetL10n.translate("Add behaviour…")
	_say(str(hit.get("name", "")), EventSheetL10n.translate("This behaviour is in the library, not in this project. Add behaviour… opens the Behaviour library on it, where Add to project copies it in. Then add it to a node with Add Child Node (Ctrl+A)."))


func _commit_library_pack(hit: Dictionary) -> void:
	if hit.is_empty():
		return
	close()
	library_pack_requested.emit(str(hit.get("dir", "")))


## Whether the Add event dialog offers its blank first entry. Only for a whole new top-level
## event, never for signals-only or the append modes, and while searching only when the query plainly
## reaches for it.
func _blank_event_offered(mode: String, signals_only: bool, query: String) -> bool:
	if signals_only or mode != "new_event":
		return false
	var lowered: String = query.strip_edges().to_lower()
	if lowered.is_empty():
		return true
	for word: String in ["none", "blank", "every tick", "tick", "every"]:
		if word.begins_with(lowered) or word.contains(lowered):
			return true
	return false


## The blank entry is highlighted: the description panel says what it makes, and Add commits it.
func _on_blank_event_highlighted() -> void:
	_selected_definition = null
	_selected_recipe = {}
	_blank_event_highlighted = true
	if _favorite_button != null:
		_favorite_button.set_pressed_no_signal(false)
	if _add_button != null:
		_add_button.disabled = false
		_add_button.text = EventSheetL10n.translate(_add_default_label)
	_say(EventSheetL10n.translate("(none - runs every frame)"),
		EventSheetL10n.translate("An event with no condition of its own runs every frame. Add its actions with A, or add a condition later to narrow it down."))


## Commits the blank first entry: a new event with no condition, where the dialog was opened.
func _commit_blank_event() -> void:
	close()
	blank_event_selected.emit(_context.duplicate(true))


func _make_group_item(root: TreeItem, group_key: String, is_node_type: bool) -> TreeItem:
	var group_item: TreeItem = _tree.create_item(root)
	group_item.set_text(0, group_key)
	# Every section shows its object/module icon next to its name (event-sheet users expect the
	# icon everywhere): node-type sections use the class's editor icon, vocabulary sections resolve
	# through category_icon_name, which DERIVES one from the category's name or its verbs' host
	# rather than requiring the category to be listed anywhere. A pack class the editor theme
	# doesn't know gets its icon later, from its first definition's own icon (see _rebuild_tree).
	var header_icon: Texture2D = editor_icon(group_key) if is_node_type else category_header_icon(group_key)
	if header_icon != null:
		group_item.set_icon(0, header_icon)
		group_item.set_icon_max_width(0, 16)
	group_item.set_custom_color(0, _group_color_for(group_key, is_node_type))
	_mark_section_header(group_item, group_key)
	return group_item


## Resolves (creating as needed) the tree item a row hangs under. Categories using the
## "Parent: Sub" separator nest one level - the parent folder is shared with any flat ACEs
## in the same category, and each distinct sub gets its own folder. Node-type sections and
## separator-less categories stay flat, exactly as before.
func _resolve_group_item(root: TreeItem, group_nodes: Dictionary, group_key: String, is_node_type: bool) -> TreeItem:
	if group_nodes.has(group_key):
		return group_nodes[group_key]
	var parts: PackedStringArray = PackedStringArray() if is_node_type else split_subcategory(group_key)
	if parts.is_empty():
		var flat_item: TreeItem = _make_group_item(root, group_key, is_node_type)
		group_nodes[group_key] = flat_item
		return flat_item
	var parent_key: String = parts[0]
	var child_label: String = parts[1]
	# A group nested one level deeper ("Variables: Array: Stack" is a Stack folder inside the Array
	# folder) hangs under the group its first two parts name, created on the way when it is not there.
	var deeper: int = child_label.find(SUBCATEGORY_SEPARATOR)
	if deeper != -1:
		parent_key = "%s%s%s" % [parts[0], SUBCATEGORY_SEPARATOR, child_label.substr(0, deeper).strip_edges()]
		child_label = child_label.substr(deeper + SUBCATEGORY_SEPARATOR.length()).strip_edges()
	var parent_item: TreeItem
	if group_nodes.has(parent_key):
		parent_item = group_nodes[parent_key]
	elif deeper != -1:
		parent_item = _resolve_group_item(root, group_nodes, parent_key, false)
	else:
		parent_item = _make_group_item(root, parent_key, false)
		group_nodes[parent_key] = parent_item
	var sub_item: TreeItem = _make_sub_group_item(parent_item, child_label, group_key)
	group_nodes[group_key] = sub_item
	return sub_item


## A nested sub-category folder ("Array" inside "Variables"): same folder styling as a top-level
## group, parented under its category instead of the tree root. The full "Parent: Sub" key is kept
## as the section name so its description looks up unambiguously.
func _make_sub_group_item(parent_item: TreeItem, child_label: String, full_key: String) -> TreeItem:
	var sub_item: TreeItem = _tree.create_item(parent_item)
	sub_item.set_text(0, child_label)
	var sub_icon: Texture2D = category_header_icon(full_key)
	if sub_icon != null:
		sub_item.set_icon(0, sub_icon)
		sub_item.set_icon_max_width(0, 16)
	sub_item.set_custom_color(0, _group_color_for(child_label, false))
	_mark_section_header(sub_item, full_key)
	return sub_item


## Makes a group / sub-group header selectable and tags it with its section name, so selecting the
## header shows a description instead of an ACE. The metadata is a marker Dictionary, never an
## ACEDefinition, so the Add button stays disabled and confirming a header does nothing (see
## _commit_definition, which no-ops on null). Any registered blurb also becomes the hover tooltip.
func _mark_section_header(item: TreeItem, section_name: String) -> void:
	item.set_selectable(0, true)
	item.set_metadata(0, {"section": section_name})
	var blurb: String = EventSheetSectionInfo.description_for(section_name)
	if not blurb.is_empty():
		item.set_tooltip_text(0, blurb)
	# The "?" on a heading: the Manual's page for the whole group of words, when it has one.
	var icon: Texture2D = editor_icon_named("Help")
	if icon != null and not section_doc_id(section_name).is_empty():
		item.add_button(0, icon, HELP_BUTTON_ID, false,
			EventSheetL10n.translate("Help for every word under %s") % item.get_text(0))


## Picker sections that were renamed, by their older title: a project that still holds an older copy of
## a pack shows the old title on its section, and the "?" on it opens the page the pack has now.
const RENAMED_SECTIONS: Dictionary = {"Feedback Player": "Juice Player"}


## The Manual page a picker section heading's "?" opens: the vocabulary module guide for the section
## ("Timers, Waiting and Cooldowns" for Time), asked for the full "Parent: Sub" key first and then
## its parent, or "" when the Manual has no page for that group of words.
static func section_doc_id(section_name: String) -> String:
	var keys: Array[String] = [section_name.strip_edges()]
	var parts: PackedStringArray = split_subcategory(section_name)
	if not parts.is_empty():
		keys.append(parts[0])
	for key: String in keys:
		if key.is_empty():
			continue
		# Asked of the page library, not of the Manual's own router: this runs for every heading of the
		# list, and the router compiles the whole Manual.
		var library: Script = ReadingDoors.doc_library()
		if library.has_page(library.id_for_repo_path(ReadingDoors.api().module_guide_target(key))):
			return "module:%s" % key
		# A behaviour's section is titled as its guide is ("FPS Controller" - Addons/FPS-Controller).
		var pack_page: String = "Addons/%s" % str(RENAMED_SECTIONS.get(key, key)).replace(" ", "-")
		if library.has_page(pack_page):
			return "guide:%s" % pack_page
	return ""


# The icon answers below live in EventSheetACEIcons, which the sheet's rows ask directly. These
# entry points stay because packs, tools and the rest of the dock already call them by this name.


## The editor-theme icon for a category header, or null - see EventSheetACEIcons.category_header_icon.
static func category_header_icon(group_key: String, host_hint: String = "") -> Texture2D:
	return EventSheetACEIcons.category_header_icon(group_key, host_hint)


## The EditorIcons name a category resolves to, "" for a text-only header.
static func category_icon_name(group_key: String, host_hint: String = "") -> String:
	return EventSheetACEIcons.category_icon_name(group_key, host_hint)


## The Godot class a vocabulary entry is scoped to, whichever shape the entry is.
static func host_class_of(entry: Variant) -> String:
	return EventSheetACEIcons.host_class_of(entry)


## Splits a "Parent: Sub" category into [parent, child], or an empty array for a flat category.
static func split_subcategory(group_key: String) -> PackedStringArray:
	return EventSheetACEIcons.split_subcategory(group_key)


## An ACE's icon: its pack's own texture, else a dot in its role colour.
static func resolve_definition_icon(definition: ACEDefinition) -> Texture2D:
	return EventSheetACEIcons.resolve_definition_icon(definition)


## Drops the resolved icons. The editor's filesystem ping calls this; nothing else needs to.
static func clear_icon_cache() -> void:
	EventSheetACEIcons.clear_icon_cache()


## A small filled dot in the given ACE type's role colour.
static func kind_dot(ace_type: int) -> Texture2D:
	return EventSheetACEIcons.kind_dot(ace_type)


## A named editor-theme icon, or null outside the editor or when the name is unknown.
static func editor_icon(icon_name: String) -> Texture2D:
	return EventSheetACEIcons.editor_icon(icon_name)


## System's gear as a texture of `side_px` square in `ink`: a ring and eight spokes, the same mark
## the sheet's rows paint beside "System". Cached per size and colour - one or two per session.
static func system_gear_icon(side_px: int, ink: Color) -> Texture2D:
	var key: String = "%d|%s" % [side_px, ink.to_html()]
	if _gear_icons.has(key):
		return _gear_icons[key]
	var image: Image = Image.new()
	var svg: String = SYSTEM_GEAR_SVG.replace("INK", "#" + ink.to_html(false)).replace("ALPHA", str(snappedf(ink.a, 0.01)))
	var texture: Texture2D = null
	if side_px >= 2 and image.load_svg_from_string(svg, float(side_px) / 16.0) == OK:
		texture = ImageTexture.create_from_image(image)
	_gear_icons[key] = texture
	return texture


## The gear on a 16 px grid: a ring of radius 2.2 and eight spokes from 4.2 to 6.2, stroked 1.3.
const SYSTEM_GEAR_SVG: String = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\" viewBox=\"0 0 16 16\"><g fill=\"none\" stroke=\"INK\" stroke-opacity=\"ALPHA\" stroke-width=\"1.3\" stroke-linecap=\"round\"><circle cx=\"8\" cy=\"8\" r=\"2.2\"/><path d=\"M12.2 8H14.2M10.97 10.97L12.38 12.38M8 12.2V14.2M5.03 10.97L3.62 12.38M3.8 8H1.8M5.03 5.03L3.62 3.62M8 3.8V1.8M10.97 5.03L12.38 3.62\"/></g></svg>"

static var _gear_icons: Dictionary = {}


## The function mark as a texture of `side_px` square: the same glyph a function head leads with on
## the sheet, in the function's own amber for the editor's light or dark theme. Cached per size and ink.
static func function_glyph_icon(side_px: int) -> Texture2D:
	var on_dark: bool = EventSheetPopupUI.text_color().get_luminance() > 0.5
	var ink: Color = EventSheetPalette.COLOR_GLYPH_FUNCTION[0 if on_dark else 1]
	var key: String = "fn|%d|%s" % [side_px, ink.to_html()]
	if _gear_icons.has(key):
		return _gear_icons[key]
	var image: Image = Image.new()
	var svg: String = FUNCTION_GLYPH_SVG.replace("INK", "#" + ink.to_html(false))
	var texture: Texture2D = null
	if side_px >= 2 and image.load_svg_from_string(svg, float(side_px) / 16.0) == OK:
		texture = ImageTexture.create_from_image(image)
	_gear_icons[key] = texture
	return texture


## The function mark on a 16 px grid: a hooked stem and its crossbar, stroked 1.4.
const FUNCTION_GLYPH_SVG: String = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\" viewBox=\"0 0 16 16\"><path d=\"M11 2.5C8.5 2.5 8 4 8 6v8M5 7h6\" fill=\"none\" stroke=\"INK\" stroke-width=\"1.4\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>"


func _category_of(definition: ACEDefinition) -> String:
	var category: String = definition.category.strip_edges()
	return category if not category.is_empty() else "General"


## The Godot call the current search was typed as, "" for an ordinary word search. Held for
## one tree rebuild so the matched rows can write that call beside their names.
var _code_query: String = ""

## The relevance a verb earns when the whole query is the other editor's name for it - above any
## textual score, because the reader typed the exact words that verb answers to.
const FOREIGN_PHRASE_SCORE := 10000

## {ace id: the other editor's phrase} for the current search - held for one tree rebuild so a row the
## phrase found can say it back beside its own name.
var _foreign_phrase_by_id: Dictionary = {}


## The Variables verbs, put back into the order a reader looks for them: set it, change it by an
## amount, the boolean pair, then the two questions. Everything else keeps the order it arrived in,
## and the section as a whole keeps the position its first member had - so this reorders WITHIN the
## Variables group and moves nothing else. Static + pure, so the order is pinned without a dialog.
static func ordered_variable_verbs(definitions: Array[ACEDefinition]) -> Array[ACEDefinition]:
	var variables: Array[ACEDefinition] = []
	for definition: ACEDefinition in definitions:
		if definition.category == VARIABLES_CATEGORY \
				and EventSheetVariableOwners.VARIABLE_VERB_ORDER.has(str(definition.id)):
			variables.append(definition)
	if variables.size() < 2:
		return definitions
	variables.sort_custom(func(left: ACEDefinition, right: ACEDefinition) -> bool:
		return EventSheetVariableOwners.verb_rank(str(left.id)) \
			< EventSheetVariableOwners.verb_rank(str(right.id)))
	var ordered: Array[ACEDefinition] = []
	var next_variable: int = 0
	for definition: ACEDefinition in definitions:
		if definition.category == VARIABLES_CATEGORY \
				and EventSheetVariableOwners.VARIABLE_VERB_ORDER.has(str(definition.id)):
			ordered.append(variables[next_variable])
			next_variable += 1
		else:
			ordered.append(definition)
	return ordered


func _item_label(definition: ACEDefinition) -> String:
	# Display names route through the plugin l10n layer (a pass-through in English), so a pack
	# that ships a translation CSV gets localised picker rows for free. Ids never translate.
	# A row of a script of yours that wrote a sentence and no name reads as that sentence here too.
	var display_name: String = EventSheetL10n.translate(definition.display_name)
	var written_words: String = load(SCRIPT_READER_PATH).row_words(definition)
	if written_words != definition.display_name:
		display_name = written_words
	# BOTH names on a verb the words seam renamed, with the chosen vocabulary leading ("Create
	# object · Instantiate"). The shipped name never disappears from the picker, so the reader who
	# turned the second vocabulary on still learns which Godot verb they are placing.
	display_name = EventSheetWords.picker_name_of(definition.provider_id, definition.id, display_name)
	# The GDScript beside the name, on the rows a code search found: the proof that the sheet's
	# word and the call the reader typed are the same row. Never translated - it is code.
	if not _code_query.is_empty():
		var hint: String = EventSheetCodeSearch.gdscript_hint(definition, _code_query)
		if not hint.is_empty():
			display_name = "%s  ·  %s" % [display_name, hint]
	# A variable verb says which variables it can take, so "Add to" with no numbers in scope
	# reads as empty before it is clicked rather than after.
	var takes: String = str(definition.metadata.get(RowSearch.LABEL_META, ""))
	if takes.is_empty():
		takes = variable_verb_note(_variables_in_scope(), definition)
	if not takes.is_empty():
		display_name = "%s  ·  %s" % [display_name, takes]
	if definition.provider_id.is_empty() or definition.provider_id == "Core":
		return display_name
	# Title-case the pack suffix for display ("weapon_kit" -> "Weapon Kit"): raw snake_case ids
	# read as internals, not as the addon's name. Display-only - the id itself never changes.
	return "%s  ·  %s" % [display_name, str(definition.metadata.get("provider_label", definition.provider_id)).capitalize()]


## The ALSO CALLED line for a verb a search found by another engine's word: that word, as written,
## and that it and this verb are one row. "" when nothing was typed that way, or the two names
## already read the same.
static func also_called_line(display_name: String, phrase: String) -> String:
	if phrase.is_empty() or display_name.to_lower().contains(phrase.to_lower()):
		return ""
	return EventSheetL10n.translate("You may know it as %s from another engine - the word you typed and this verb are one row.") % phrase


## The id every "?" on a row carries. One id, because there is one question a "?" asks.
const HELP_BUTTON_ID := 1


## The small "?" at the end of an entry - "Help for this action" - which opens the verb's entry in
## the Manual without losing the reader's place in the picker.
##
## Silent when this editor build carries no help icon (and headless, where there is no theme at
## all): Tree.add_button needs a texture, and a row with an invisible button is a click target
## nobody can see. The hover mini-page below still answers, and so does F1.
func _add_help_button(item: TreeItem, definition: ACEDefinition) -> void:
	var icon: Texture2D = editor_icon_named("Help")
	if icon == null or definition == null:
		return
	item.add_button(0, icon, HELP_BUTTON_ID, false,
		EventSheetL10n.translate("Help for this %s") % _ace_type_label(definition.ace_type).to_lower())


func _on_tree_button_clicked(item: TreeItem, _column: int, id: int, mouse_button_index: int) -> void:
	if id != HELP_BUTTON_ID or mouse_button_index != MOUSE_BUTTON_LEFT or item == null:
		return
	var marker: Variant = item.get_metadata(0)
	# A heading's metadata is a marker Dictionary, never a definition, so it is asked what it IS first.
	if marker is ACEDefinition:
		help_requested.emit(marker as ACEDefinition)
		return
	if marker is Dictionary and (marker as Dictionary).has("section"):
		var doc_id: String = section_doc_id(str((marker as Dictionary)["section"]))
		if not doc_id.is_empty():
			section_help_requested.emit(doc_id)


## An editor theme icon by name, or null outside the editor and for a name this build lacks.
static func editor_icon_named(icon_name: String) -> Texture2D:
	return EventSheetACEIcons.editor_icon(icon_name)


## The MINI-PAGE a row shows on hover: what it is and what it does, the line it ships as, and -
## when this sheet already uses it - how often. Three facts, which is what a reader hovering a
## row is deciding between two entries with; the whole entry is one "?" away.
static func mini_page(definition: ACEDefinition, used: int) -> String:
	if definition == null:
		return ""
	var lines: PackedStringArray = PackedStringArray()
	var ships_as: String = str(definition.metadata.get("codegen_template", "")).strip_edges()
	if ships_as.is_empty():
		ships_as = definition.instance_backed_template()
	if not ships_as.is_empty():
		lines.append("→ %s" % filled_example(definition, without_tool_lines(ships_as)))
	if used > 0:
		lines.append(EventSheetL10n.translate("Used %d× in this sheet") % used)
	return "\n".join(lines)


func _item_tooltip(definition: ACEDefinition) -> String:
	var body: String = EventSheetL10n.translate(definition.description if not definition.description.is_empty() else definition.display_name)
	var tip: String = "[%s]  %s" % [_ace_type_label(definition.ace_type), body]
	# Deprecated entries are filtered out of the picker, but a still-surfaced one (e.g. via search/recents)
	# carries its deprecation note so the user is steered to the replacement.
	var note: String = str(definition.metadata.get("deprecation_note", ""))
	if not note.is_empty():
		tip += "\n" + note
	# Provenance: a verb derived from the user's own script says so, and says it can be
	# changed - otherwise an inferred name reads as if the plugin decided it and there is
	# no visible way to disagree.
	var provenance: String = EventSheetVocabularyCatalog.provenance_note(definition)
	if not provenance.is_empty():
		tip += "\n" + provenance
	# The mini-page: the line it ships as, and how much the open sheet already uses it. It rides on
	# the tooltip rather than on a popup of its own because a hover that opens a window is a hover
	# that gets in the way of the arrow keys.
	var mini: String = mini_page(definition,
		ReadingDoors.doc_usage().count_in(_usage_in_sheet(), definition.provider_id, definition.id))
	if not mini.is_empty():
		tip += "\n" + mini
	return tip


func _ace_type_label(ace_type: int) -> String:
	match ace_type:
		ACEDefinition.ACEType.TRIGGER:
			return "Trigger"
		ACEDefinition.ACEType.CONDITION:
			return "Condition"
		ACEDefinition.ACEType.EXPRESSION:
			return "Expression"
		_:
			return "Action"


func _group_color_for(_group_key: String, _is_node_type: bool) -> Color:
	# Muted, uniform category headers (Create-New-Node style): the node-type distinction is carried by
	# each section's class icon, so a quiet divider colour reads cleaner than the old bright per-kind
	# amber/teal/blue/purple. Theme-driven in the editor, with a neutral fallback when headless.
	return _muted_header_color()


## The editor's muted "disabled font" colour for quiet category dividers / de-emphasized codegen;
## GROUP_COLOR_NEUTRAL when there is no editor theme (headless tests, non-editor runtime).
func _muted_header_color() -> Color:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var editor_interface: Object = Engine.get_singleton("EditorInterface")
		if editor_interface != null and editor_interface.has_method("get_editor_theme"):
			var theme: Theme = editor_interface.get_editor_theme()
			if theme != null and theme.has_color("font_disabled_color", "Editor"):
				return theme.get_color("font_disabled_color", "Editor")
	return GROUP_COLOR_NEUTRAL

## The everyday "featured" verbs (event-sheet-style highlight): rendered bold and floated to the top of their
## group so the common picks stand out. THE curated Core list lives here in one glance
## (keys are "provider_id/ace_id"; featured_aces_test typo-gates every key against the
## live registry). It leads with INTENTIONS - wait, spawn, destroy, play, move - not
## statements. Addons feature their own hero verbs via `.featured()` (module style) or
## `## @ace_featured` (annotation style), which arrive through definition metadata.
const FEATURED := {
	"Core/OnReady": true, "Core/OnProcess": true, "Core/OnPhysicsProcess": true,
	"Core/IsActionPressed": true, "Core/CompareVar": true, "Core/CompareValues": true,
	"Core/SetVar": true, "Core/AddVar": true, "Core/PrintLog": true,
	"Core/CallFunction": true, "Core/SpawnSceneFull": true,
	"Core/Wait": true, "Core/EveryXSeconds": true, "Core/PlaySound": true,
	"Core/PlayAnimationInObject": true, "Core/QueueFree": true,
	"Core/EmitSignal": true, "Core/MoveTowardValue": true,
}


func _is_featured(definition: ACEDefinition) -> bool:
	if definition == null:
		return false
	if bool(definition.metadata.get("featured", false)):
		return true
	return FEATURED.has("%s/%s" % [definition.provider_id, definition.id])


## The bold font for featured rows: the editor theme's when hosted, else a synthesized
## embolden of the fallback font - so the highlight reads everywhere, not only inside
## a themed editor.
func _bold_font() -> Font:
	if _tree != null and _tree.has_theme_font("bold", "EditorFonts"):
		return _tree.get_theme_font("bold", "EditorFonts")
	var variation: FontVariation = FontVariation.new()
	variation.base_font = ThemeDB.fallback_font
	variation.variation_embolden = 0.7
	return variation


## Whether the row being added to sits in a function that replaces one of the parent's.
func _also_run_offered() -> bool:
	return bool(load("res://addons/eventsheet/editor/dock/class_kinds.gd").also_run_offered(
		_open_sheet(), _context.get("selected_resource") as Resource))


## Whether the row being added to sits under an On Draw event, the only place draw_* calls are valid.
func _draw_offered() -> bool:
	return bool(load("res://addons/eventsheet/editor/dock/class_kinds.gd").draw_offered(
		_open_sheet(), _context.get("selected_resource") as Resource))


## Whether the open sheet is the sheet of an Inspector look: its script extends EventSheetInspectorLook.
func _look_sheet_open() -> bool:
	var sheet: EventSheetResource = _open_sheet()
	return sheet != null and str(sheet.host_class).strip_edges() == EventSheetPickerGates.LOOK_HOST_CLASS


func _is_allowed_for_mode(definition: ACEDefinition, mode: String, signals_only: bool) -> bool:
	if definition == null:
		return false
	# The hides that are facts about the definition - a deprecated row (still compiles where it is
	# used, never offered for new work), a project-scoped TEMPLATE (offered as the copies built from
	# the open scene instead, one per node, both halves already answered) and a row that compiles in
	# one place only (the parent's version, inside a function that replaces it). Asked of the gates
	# so there is one closed list of what may vanish, and the suite walks it.
	# Where the row is going is asked only for the one row whose answer depends on it.
	var where: Dictionary = {}
	if EventSheetPickerGates.is_parent_call(definition):
		where[EventSheetPickerGates.IN_OVERRIDE_CONTEXT] = _also_run_offered()
	if EventSheetPickerGates.is_draw_call(definition):
		where[EventSheetPickerGates.IN_DRAW_CONTEXT] = _draw_offered()
	if EventSheetPickerGates.is_look_row(definition):
		where[EventSheetPickerGates.IN_LOOK_SHEET] = _look_sheet_open()
	if not EventSheetPickerGates.hidden_reason(definition, where).is_empty():
		return false
	# The reader's own choice: an entry they hid, authored or derived.
	if _readers_hidden.has(EventSheetVocabularyCatalog.key_for(definition.provider_id, definition.id)):
		return false
	# Simple Mode hides the advanced / code-drop ACEs (Run GDScript, Evaluate, Breakpoint, …).
	if _simple_mode_provider.is_valid() and bool(_simple_mode_provider.call()) and _SIMPLE_MODE_DENYLIST.has(definition.provider_id + "::" + definition.id):
		return false
	if signals_only:
		# Use source_kind metadata for precise signal detection (set by the generator).
		# Fall back to category string only when metadata is absent.
		var source_kind: String = str(definition.metadata.get("source_kind", ""))
		var is_signal: bool = source_kind == "signal" or (source_kind.is_empty() and definition.category.to_lower().contains("signal"))
		return definition.ace_type == ACEDefinition.ACEType.TRIGGER and is_signal
	match mode:
		"new_condition_event":
			return definition.ace_type in [ACEDefinition.ACEType.CONDITION, ACEDefinition.ACEType.TRIGGER]
		"new_sub_condition_event":
			return definition.ace_type in [ACEDefinition.ACEType.CONDITION, ACEDefinition.ACEType.TRIGGER]
		"append_condition":
			return definition.ace_type in [ACEDefinition.ACEType.CONDITION, ACEDefinition.ACEType.TRIGGER]
		"append_action":
			return definition.ace_type == ACEDefinition.ACEType.ACTION
		"replace_condition":
			return definition.ace_type == ACEDefinition.ACEType.CONDITION
		"replace_trigger":
			return definition.ace_type == ACEDefinition.ACEType.TRIGGER
		"replace_action":
			return definition.ace_type == ACEDefinition.ACEType.ACTION
		_:
			return definition.ace_type in [ACEDefinition.ACEType.TRIGGER, ACEDefinition.ACEType.CONDITION, ACEDefinition.ACEType.ACTION]


## Event-sheet-style bottom info pane: selecting an entry shows its description AND the exact
## GDScript it will generate - the picker doubles as a teaching surface.
func _on_item_selected_for_info() -> void:
	var selected: TreeItem = _tree.get_selected()
	# A section header carries a {"section": name} marker (not an ACE): show the group's description.
	if selected != null:
		var meta: Variant = selected.get_metadata(0)
		if meta is Dictionary and (meta as Dictionary).has("scene_node"):
			_show_scene_node_info(str((meta as Dictionary)["scene_node"]))
			return
		if meta is Dictionary and (meta as Dictionary).has("blank_event"):
			_on_blank_event_highlighted()
			return
		if meta is Dictionary and (meta as Dictionary).has("section"):
			_show_section_info(selected, str((meta as Dictionary)["section"]))
			return
		if meta is Dictionary and (meta as Dictionary).has("recipe"):
			_show_recipe_info((meta as Dictionary)["recipe"] as Dictionary)
			return
		if meta is Dictionary and (meta as Dictionary).has("library_pack"):
			_show_library_info((meta as Dictionary)["library_pack"] as Dictionary)
			return
		if meta is Dictionary and (meta as Dictionary).has("keep_line"):
			_show_keep_line_info(str((meta as Dictionary)["keep_line"]))
			return
	_selected_keep_line = ""
	_blank_event_highlighted = false
	_selected_recipe = {}
	_selected_library_pack = {}
	var definition: ACEDefinition = selected.get_metadata(0) as ACEDefinition if selected != null else null
	# Picking in the main tree clears the side-pane highlight so there is one logical selection.
	if definition != null:
		if _favorites_list != null:
			_favorites_list.deselect_all()
		if _recent_list != null:
			_recent_list.deselect_all()
	_on_definition_selected(definition)


## Right-click pins/unpins the entry under the cursor as a ⭐ Favorite.
## Keyboard bridge out of the search box: Down hands focus to the result tree (its native arrow
## navigation then takes over from the pre-selected first match), Escape closes the picker. Without
## this the caret is trapped in the search field and only the mouse can reach the 2nd+ result.
func _on_search_gui_input(input_event: InputEvent) -> void:
	if not (input_event is InputEventKey):
		return
	var key_event: InputEventKey = input_event
	if not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_DOWN and _objects_page != null and _objects_page.visible:
		var first: TreeItem = _objects_tree.get_root().get_first_child() if _objects_tree.get_root() != null else null
		while first != null and not first.is_selectable(0):
			first = first.get_next_in_tree()
		if first != null:
			if _objects_tree.get_selected() == null:
				first.select(0)
			_objects_tree.grab_focus()
			_search.accept_event()
	elif (key_event.keycode == KEY_LEFT and key_event.alt_pressed \
			or key_event.keycode == KEY_BACKSPACE and _search.text.is_empty()) \
			and _objects_back != null and _objects_back.visible:
		_back_to_objects()
		_search.accept_event()
	elif key_event.keycode == KEY_DOWN:
		if _tree != null and _tree.get_root() != null:
			# Ensure a row is selected (the first match) before handing over, so the tree gains
			# focus on a real item and subsequent arrows navigate predictably.
			if _tree.get_selected() == null:
				_select_first_match()
			# Moving into the list is choosing: with no row highlighted it starts at the first one.
			if _tree.get_selected() == null:
				var first_row: TreeItem = _first_definition_item(_tree.get_root())
				if first_row != null:
					first_row.select(0)
			_tree.grab_focus()
			_search.accept_event()
	elif key_event.keycode == KEY_TAB and not _search.text.strip_edges().is_empty():
		# Tab steps INTO the best match's parameters: the same commit Enter makes, landing on the
		# parameters dialog with whatever the typed sentence already answered in place. Without this
		# Tab is the ordinary move-to-next-control, which from a search box with a result under it
		# is not what the hand means.
		_activate_first_match()
		_search.accept_event()
	elif key_event.keycode == KEY_ESCAPE:
		close()
		_search.accept_event()
	elif key_event.keycode == KEY_F1:
		_request_help()
		_search.accept_event()


func _on_tree_gui_input(input_event: InputEvent) -> void:
	# Escape closes the picker from the tree too (parity with the search box), so a keyboard user
	# browsing results never has to reach for the mouse or the Cancel button.
	if input_event is InputEventKey:
		var key_event: InputEventKey = input_event
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
			close()
			_tree.accept_event()
		elif key_event.pressed and not key_event.echo and key_event.keycode == KEY_F1:
			_request_help()
			_tree.accept_event()
		elif key_event.pressed and not key_event.echo and key_event.keycode == KEY_F2:
			# F2 on a row of a script of yours is the same door as its right-click entry: how it reads.
			var selected_item: TreeItem = _tree.get_selected()
			var selected_meta: Variant = selected_item.get_metadata(0) if selected_item != null else null
			if selected_meta is ACEDefinition and not str(load(SENTENCE_BOX_PATH).script_path_for(selected_meta)).is_empty():
				_change_how_it_reads(selected_meta as ACEDefinition)
				_tree.accept_event()
		return
	if not (input_event is InputEventMouseButton):
		return
	var mouse_event: InputEventMouseButton = input_event
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_RIGHT:
		return
	var clicked: TreeItem = _tree.get_item_at_position(mouse_event.position)
	var clicked_meta: Variant = clicked.get_metadata(0) if clicked != null else null
	if not (clicked_meta is ACEDefinition):
		return
	_open_tree_context_menu(clicked_meta as ACEDefinition)


## Right-click menu on a result row: the favorite toggle plus copy-ready authoring
## stubs, so an author can learn either provider dialect from any existing ACE
## (paste the stub into a provider script and edit).
func _open_tree_context_menu(definition: ACEDefinition) -> void:
	if _tree_context_menu == null:
		_tree_context_menu = PopupMenu.new()
		_window.add_child(_tree_context_menu)
		_tree_context_menu.id_pressed.connect(_on_tree_context_menu_pressed)
	_tree_context_definition = definition
	_tree_context_menu.clear()
	_tree_context_menu.add_item("Pin / Unpin Favorite", 0)
	# Refinement for DERIVED verbs only: an authored verb's identity lives in its script, and
	# the catalog deliberately never overrules source (it would be an invisible second truth).
	if not EventSheetVocabularyCatalog.provenance_of(definition).is_empty():
		_tree_context_menu.add_separator()
		_tree_context_menu.add_item("Rename this entry…", 3)
		_tree_context_menu.add_item("Set its category…", 4)
		_tree_context_menu.add_item("Hide this entry", 5)
		_tree_context_menu.add_item("Hide everything from %s" % definition.provider_id, 6)
		if EventSheetVocabularyCatalog.provenance_of(definition) == "curated":
			_tree_context_menu.add_item("Reset to the inferred name", 7)
	if not str(load(SENTENCE_BOX_PATH).script_path_for(definition)).is_empty():
		_tree_context_menu.add_separator()
		_tree_context_menu.add_item(EventSheetL10n.translate("Change how this reads…"), 8)
	_tree_context_menu.add_separator()
	_tree_context_menu.add_item("Copy annotation stub", 1)
	_tree_context_menu.add_item("Copy registrar snippet", 2)
	EventSheetWindowPlacement.popup_at(_tree_context_menu, EventSheetWindowPlacement.pointer_for(_tree_context_menu))


## A stub whose dialect cannot express everything this ACE does leads with plain `#` notes
## (per-row state, a multi-line template, node scoping, looping, a starting value). Those notes
## are the part a reader most needs and the part most easily pasted past, so the status line
## says they are there.
static func _stub_note_hint(stub_text: String) -> String:
	if not stub_text.begins_with("#") or stub_text.begins_with("##") or EventSheetAnnotationLine.is_annotation(stub_text.get_slice("\n", 0)):
		return ""
	return " Read the # notes on top first - this one needs more than the dialect can declare."


## One-field prompt used by the rename / recategorize actions. Built with the shared popup
## helpers so it reads like every other dialog, and committed on Enter or OK.
func _prompt_override(definition: ACEDefinition, field: String, title: String, seed_value: String) -> void:
	var window: AcceptDialog = AcceptDialog.new()
	window.title = title
	window.ok_button_text = "Apply"
	var box: VBoxContainer = EventSheetPopupUI.form_box()
	var edit: LineEdit = LineEdit.new()
	edit.text = seed_value
	edit.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(320.0), 0.0)
	edit.select_all()
	box.add_child(EventSheetPopupUI.hint_label(
		"Stored in this project's vocabulary catalog - your script is not touched.", 320.0))
	box.add_child(edit)
	window.add_child(EventSheetPopupUI.margined(box))
	var commit: Callable = func() -> void:
		# Confirming without changing anything must not stamp the verb "renamed by you" -
		# that badge is a claim about the user's intent, and an unchanged field states none.
		if edit.text == seed_value:
			window.queue_free()
			return
		EventSheetVocabularyCatalog.set_override(definition.provider_id, definition.id, {field: edit.text})
		_search_cache.erase("row_words")
		_search_cache.erase("row_words_in")
		_refresh_tree()
		_say(definition.display_name, EventSheetL10n.translate("Updated %s - right-click it again to reset, or delete eventsheet_vocabulary.tres to undo every override.") % definition.display_name)
		window.queue_free()
	window.confirmed.connect(commit)
	edit.text_submitted.connect(func(_text: String) -> void: commit.call(); window.hide())
	window.canceled.connect(func() -> void: window.queue_free())
	_window.add_child(window)
	EventSheetWindowPlacement.popup_centered(window)
	edit.grab_focus()


func _on_tree_context_menu_pressed(item_id: int) -> void:
	var definition: ACEDefinition = _tree_context_definition
	if definition == null:
		return
	# Renaming, resetting or rewording a row changes what it says in the list.
	_search_cache.erase("row_words")
	_search_cache.erase("row_words_in")
	match item_id:
		0:
			var pinned: bool = toggle_favorite(definition.provider_id, definition.id)
			_say(definition.display_name, (EventSheetL10n.translate("Pinned %s to Favorites") if pinned
				else EventSheetL10n.translate("Unpinned %s from Favorites")) % definition.display_name)
			if _favorite_button != null and _selected_definition == definition:
				_favorite_button.set_pressed_no_signal(pinned)
			_refresh_side_panes()
		1:
			var comment_stub: String = EventSheetACEAnnotationStub.comment_stub(definition)
			DisplayServer.clipboard_set(comment_stub)
			_say(definition.display_name, EventSheetL10n.translate("Copied the ## @ace_* stub for %s - paste it into a provider script.") % definition.display_name + _stub_note_hint(comment_stub))
		2:
			var registrar_stub: String = EventSheetACEAnnotationStub.registrar_stub(definition)
			DisplayServer.clipboard_set(registrar_stub)
			_say(definition.display_name, EventSheetL10n.translate("Copied the registrar snippet for %s - paste it into a provider script.") % definition.display_name + _stub_note_hint(registrar_stub))
		3:
			_prompt_override(definition, "display_name", "Rename entry", definition.display_name)
		4:
			_prompt_override(definition, "category", "Set category", definition.category)
		5:
			EventSheetVocabularyCatalog.set_override(definition.provider_id, definition.id, {"hidden": true})
			_refresh_tree()
			_say(definition.display_name, EventSheetL10n.translate("Hid %s - delete eventsheet_vocabulary.tres to restore every hidden entry.") % definition.display_name)
		6:
			EventSheetVocabularyCatalog.set_class_excluded(definition.provider_id, true)
			_populate_object_cards()
			_refresh_tree()
			_say(definition.provider_id, EventSheetL10n.translate("Hid everything from %s.") % definition.provider_id)
		8:
			_change_how_it_reads(definition)
		7:
			# Clearing every field drops the entry, which restores the inferred identity.
			EventSheetVocabularyCatalog.set_override(definition.provider_id, definition.id,
				{"display_name": null, "category": null, "hidden": null})
			_refresh_tree()
			_say(definition.id, EventSheetL10n.translate("Reset %s to its inferred name.") % definition.id)


## Opens the box that writes this row's sentence into its script; the picker follows once it is written.
func _change_how_it_reads(definition: ACEDefinition) -> void:
	load(SENTENCE_BOX_PATH).open(_window, definition, func(said: String, ok: bool) -> void:
		if ok:
			_refresh_tree()
		_say(definition.display_name, said))


## Enter in the search box applies the first concrete match - type-and-Enter, no mouse.
## Depth-first so sub-category folders (root → parent → sub → entry) are reached too.
## Picker speed: pre-select the first concrete ACE so the description panel + Add button
## populate immediately and arrow/Enter work without a first click (type → glance → Enter).
func _select_first_match() -> void:
	if _tree == null:
		return
	if _scene_page != null and _scene_page.named_item != null:
		_scene_page.named_item.select(0)
		return
	var best: TreeItem = _best_match_item()
	# With no row drawn selected, Add has nothing to add: it must not keep the row of an earlier search.
	if best == null and (_tree.get_selected() == null or _lead_ruled and not _search.text.strip_edges().is_empty()):
		_highlight_nothing()
	if best != null:
		best.select(0)
		# The best row is the first one drawn, so show the list from its very top (the heading
		# and anything above the row stay in view); a row steered elsewhere is scrolled to.
		if best == _first_definition_item(_tree.get_root()) and _tree.get_root().get_first_child() != null:
			_tree.scroll_to_item(_tree.get_root().get_first_child())
		else:
			_tree.scroll_to_item(best)


func _activate_first_match() -> void:
	if _objects_page != null and _objects_page.visible:
		_on_object_tree_selected()
		return
	var best: TreeItem = _scene_page.named_item if _scene_page != null and _scene_page.named_item != null \
		else _best_match_item()
	if best != null:
		best.select(0)
		_on_item_activated()


## No row says what was typed, so none is highlighted and Enter adds nothing: a wrong row added by accident
## costs more than one more key.
func _highlight_nothing() -> void:
	_tree.deselect_all()
	_selected_definition = null
	_selected_recipe = {}
	_selected_library_pack = {}
	_selected_keep_line = ""
	_blank_event_highlighted = false
	if _add_button != null:
		_add_button.disabled = true
		_add_button.text = EventSheetL10n.translate(_add_default_label)
	_update_info_panel(null)


## Depth-first search for the first tree item carrying an ACEDefinition (a real ACE row),
## descending through group / sub-group folders (which carry no metadata of their own).
func _first_definition_item(item: TreeItem) -> TreeItem:
	if item == null:
		return null
	var child: TreeItem = item.get_first_child()
	while child != null:
		if child.get_metadata(0) is ACEDefinition:
			return child
		var nested: TreeItem = _first_definition_item(child)
		if nested != null:
			return nested
		child = child.get_next()
	return null


## The type-and-Enter target. While a search is typed it is the first row of the list as drawn, so
## Enter adds the row at the top the reader is looking at (the list is already ranked: the whole
## phrase and the other editor's name first, then a row named by the word, then its search words).
## Nothing is pre-selected with an empty query: the sections are collapsed on first open, and a row
## INSIDE a collapsed section is invisible and would arm Enter/Add on something the user never saw.
## The one steering kept: a polling condition's reactive twin is pre-selected in its place (unless
## the exact name was typed), which ties the Enter-target to the Godot idiom (overlap -> On Body
## Entered).
func _best_match_item() -> TreeItem:
	if _tree == null:
		return null
	var query: String = _search.text.strip_edges() if _search != null else ""
	if query.is_empty():
		return null
	# The search decides which row Enter adds; a line of code read as a row stands above it.
	if _lead_ruled and not is_instance_valid(_from_code_item):
		if not is_instance_valid(_lead_item):
			return null
		var held: Variant = _lead_item.get_metadata(0)
		if held is ACEDefinition and _prefer_reactive_twin(query, held):
			var twin: TreeItem = _find_definition_item(held.provider_id, _reactive_twin_id(held))
			if twin != null and not RowSearch.directions().says_the_other_side(twin.get_metadata(0), query) \
					and not RowSearch.never_heard(twin.get_metadata(0), _host_class()):
				return twin
		return _lead_item
	var first: TreeItem = _first_definition_item(_tree.get_root())
	if first != null:
		var first_meta: Variant = first.get_metadata(0)
		var first_definition: ACEDefinition = first_meta if first_meta is ACEDefinition else null
		if _prefer_reactive_twin(query, first_definition):
			var twin_item: TreeItem = _find_definition_item(first_definition.provider_id, _reactive_twin_id(first_definition))
			if twin_item != null:
				return twin_item
	return first


## The reactive trigger id that replaces a polling condition (from the shared ACEDescriptor.REACTS_TO
## map), or "" if the condition has no clean signal twin.
static func _reactive_twin_id(definition: ACEDefinition) -> String:
	if definition == null:
		return ""
	return str(ACEDescriptor.reactive_alternative(definition.provider_id, definition.id).get("trigger_id", ""))


## True when the picker should pre-select a condition's reactive twin instead of the condition: it has
## a twin AND the user did not type the condition's exact display name - so an explicit pick of the
## poll is respected, while a concept query ("overlap") lands on the reactive trigger.
static func _prefer_reactive_twin(query: String, definition: ACEDefinition) -> bool:
	if definition == null or definition.metadata.has(RowSearch.INVERTED_META) or _reactive_twin_id(definition).is_empty():
		return false
	return query.to_lower().strip_edges() != definition.display_name.to_lower().strip_edges()


## The tree item whose definition matches provider+id (the surfaced reactive twin), or null.
func _find_definition_item(provider_id: String, ace_id: String) -> TreeItem:
	if _tree == null:
		return null
	var stack: Array = [_tree.get_root()]
	while not stack.is_empty():
		var node: TreeItem = stack.pop_back()
		var child: TreeItem = node.get_first_child()
		while child != null:
			var child_meta: Variant = child.get_metadata(0)
			if child_meta is ACEDefinition and (child_meta as ACEDefinition).provider_id == provider_id and (child_meta as ACEDefinition).id == ace_id:
				return child
			stack.push_back(child)
			child = child.get_next()
	return null


## Relevance of one row against a whole typed sentence (higher = better), so type-and-Enter targets
## what the reader meant. Every WORD has to hit something - the row's name, the node it is aimed at,
## its category or keywords - and each hit scores by how squarely it lands, which is what lets
## "boss fla 0.4" pick out Boss's Flash verb over everything else the three words touch. A VALUE in
## the query nudges the rows that have somewhere to put it. The reading itself is
## EventSheetQuickAdd, pure and pinned by a table there.
static func _score_match(query: String, definition: ACEDefinition) -> int:
	if definition == null:
		return 0
	var scored: int = EventSheetQuickAdd.score(query, definition.display_name,
		str(definition.metadata.get(SCENE_TARGET_META, "")), definition.get_search_text())
	if scored <= 0:
		return 0
	return scored + EventSheetQuickAdd.value_bonus(query, definition.parameters)


## The rows a typed line of GDScript offers, above everything else: the row it reads as (an ordinary
## verb of the vocabulary, tagged "from your code", so picking it opens the Parameters window with the
## line's own values in place), or - in a lane that takes actions - "Keep as a GDScript line" when no
## row writes it. Words, numbers and bare names add nothing, so a search is never mistaken for code.
func _add_from_code_rows(root: TreeItem, typed: String, mode: String) -> void:
	_from_code_item = null
	_from_code_answer = {}
	_selected_keep_line = ""
	if typed.is_empty() or _registry == null or not EventSheetCodeLine.looks_like_code(typed) and not _typed_is_test(typed, mode):
		return
	var as_condition: bool = mode in ["new_event", "new_condition_event", "new_sub_condition_event", "append_condition", "replace_condition"]
	var answer: Dictionary = EventSheetCodeLine.read(typed, _registry, as_condition)
	if str(answer.get("kind", "")) == EventSheetCodeLine.KIND_ROW:
		var definition: ACEDefinition = answer["definition"] as ACEDefinition
		if not _is_allowed_for_mode(definition, mode, bool(_context.get("signals_only", false))):
			return
		var item: TreeItem = _tree.create_item(root)
		item.set_text(0, "%s  ·  %s" % [EventSheetCodeLine.words_for(definition, answer["params"] as Dictionary), EventSheetL10n.translate("from your code")])
		var icon: Texture2D = resolve_definition_icon(definition)
		if icon != null:
			item.set_icon(0, icon)
			item.set_icon_max_width(0, 16)
		item.set_tooltip_text(0, _item_tooltip(definition))
		item.set_metadata(0, definition)
		_from_code_item = item
		_from_code_answer = answer
		return
	if str(answer.get("kind", "")) == EventSheetCodeLine.KIND_NONE and mode in ["append_action", "replace_action"]:
		var keep: TreeItem = _tree.create_item(root)
		keep.set_text(0, EventSheetL10n.translate("Keep as a GDScript line"))
		keep.set_tooltip_text(0, EventSheetL10n.translate("No row writes this line, so it stays a line of code in the event, exactly as typed."))
		keep.set_metadata(0, {"keep_line": str(answer.get("line", typed))})


## A condition lane takes a bare test too (`hp <= 0`), which has no `=` to give it away as code.
static func _typed_is_test(typed: String, mode: String) -> bool:
	return mode in ["append_condition", "replace_condition", "new_event", "new_condition_event", "new_sub_condition_event"] \
		and (typed.contains("(") or typed.contains("<") or typed.contains(">") or typed.contains("=="))


func _commit_keep_line(line: String) -> void:
	var context: Dictionary = _context.duplicate(true)
	close()
	gdscript_line_kept.emit(line, context)


func _on_item_activated() -> void:
	var item: TreeItem = _tree.get_selected()
	# Double-clicking a section header must fold/unfold, not crash: headers carry a Dictionary
	# marker, and casting a non-Object to an object type is a runtime error.
	var item_meta: Variant = item.get_metadata(0) if item != null else null
	if item_meta is Dictionary and (item_meta as Dictionary).has("keep_line"):
		_commit_keep_line(str((item_meta as Dictionary)["keep_line"]))
		return
	if item_meta is Dictionary and (item_meta as Dictionary).has("scene_node"):
		_enter_scene_node(str((item_meta as Dictionary)["scene_node"]))
		return
	if item_meta is Dictionary and (item_meta as Dictionary).has("blank_event"):
		_commit_blank_event()
		return
	if item_meta is Dictionary and (item_meta as Dictionary).has("alias_index"):
		_commit_alias(int((item_meta as Dictionary)["alias_index"]))
		return
	if item_meta is Dictionary and (item_meta as Dictionary).has("recipe"):
		_commit_recipe((item_meta as Dictionary)["recipe"] as Dictionary)
		return
	if item_meta is Dictionary and (item_meta as Dictionary).has("library_pack"):
		_commit_library_pack((item_meta as Dictionary)["library_pack"] as Dictionary)
		return
	_commit_definition(item_meta if item_meta is ACEDefinition else null)


## The Stack and Queue groups of the Variables: Array page. Each lists, again, the Array rows that make
## that idiom - a stack is Push back and Pop back into with Back to look, a queue is Push back and
## Pop front into with Front - so a reader who comes for "a stack" finds its words together. The rows
## are the ordinary ones (the same row in the Array folder above), so nothing about a row changes with
## the group it is found in. Listed when nothing is typed, or when the query is the idea itself
## ("stack", "queue"): a search for a verb is already answered by the verb.
func _add_stack_queue_rows(root: TreeItem, group_nodes: Dictionary, mode: String, signals_only: bool,
		query: String) -> void:
	var lowered: String = query.strip_edges().to_lower()
	for shelf: Dictionary in stack_queue_shelves():
		var group_key: String = str(shelf["group"])
		var shelf_name: String = group_key.get_slice(SUBCATEGORY_SEPARATOR, 2).to_lower()
		if not lowered.is_empty() and not shelf_name.contains(lowered):
			continue
		var offered: Array[ACEDefinition] = []
		for ace_id: String in (shelf["aces"] as PackedStringArray):
			var shelf_definition: ACEDefinition = _registry.find_definition("Core", ace_id) if _registry != null else null
			if shelf_definition != null and _is_allowed_for_mode(shelf_definition, mode, signals_only):
				offered.append(shelf_definition)
		if offered.is_empty():
			continue
		var group_item: TreeItem = _resolve_group_item(root, group_nodes, group_key, false)
		for shelf_definition: ACEDefinition in offered:
			var shelf_item: TreeItem = _tree.create_item(group_item)
			shelf_item.set_text(0, _item_label(shelf_definition))
			var shelf_icon: Texture2D = resolve_definition_icon(shelf_definition)
			if shelf_icon != null:
				shelf_item.set_icon(0, shelf_icon)
				shelf_item.set_icon_max_width(0, 16)
			shelf_item.set_tooltip_text(0, _item_tooltip(shelf_definition))
			shelf_item.set_metadata(0, shelf_definition)
			_add_help_button(shelf_item, shelf_definition)


## The two groups and the rows each lists, in the order they read: [{"group", "aces"}]. Static so a
## test pins what a stack and a queue are made of without a tree.
static func stack_queue_shelves() -> Array[Dictionary]:
	return [
		{"group": EventForgeCollectionACEs.STACK_GROUP, "aces": EventForgeCollectionACEs.STACK_GROUP_ACES},
		{"group": EventForgeCollectionACEs.QUEUE_GROUP, "aces": EventForgeCollectionACEs.QUEUE_GROUP_ACES},
	]


## The alias rows, in the section their descriptor already lives in, right after it. Only
## shown when the query matches them (or nothing is typed), and only in a mode that would take the
## descriptor anyway - an alias must never offer a condition where only actions can go.
func _add_alias_rows(root: TreeItem, group_nodes: Dictionary, mode: String, signals_only: bool,
		query: String) -> void:
	var lowered: String = query.strip_edges().to_lower()
	for alias_index: int in range(VARIABLE_ALIASES.size()):
		var alias: Dictionary = VARIABLE_ALIASES[alias_index]
		if not lowered.is_empty() and not str(alias.get("search", "")).contains(lowered) \
				and not str(alias.get("display", "")).to_lower().contains(lowered):
			continue
		var definition: ACEDefinition = _alias_definition(alias)
		if definition == null or not _is_allowed_for_mode(definition, mode, signals_only):
			continue
		var group_item: TreeItem = _resolve_group_item(root, group_nodes, _category_of(definition), false)
		var item: TreeItem = _tree.create_item(group_item)
		item.set_text(0, EventSheetL10n.translate(str(alias.get("display", ""))))
		var item_icon: Texture2D = resolve_definition_icon(definition)
		if item_icon != null:
			item.set_icon(0, item_icon)
			item.set_icon_max_width(0, 16)
		# The tooltip says what it IS, because two names for one row is exactly the thing a reader
		# will otherwise wonder about the first time they meet it.
		item.set_tooltip_text(0, EventSheetL10n.translate("%s, with the boolean half already filled in.")
			% definition.display_name)
		item.set_metadata(0, {"alias_index": alias_index})


## The shipped descriptor an alias row stands for, or null when the provider is not loaded.
func _alias_definition(alias: Dictionary) -> ACEDefinition:
	if _registry == null:
		return null
	return _registry.find_definition(str(alias.get("provider", "")), str(alias.get("ace_id", "")))


func _commit_alias(alias_index: int) -> void:
	if alias_index < 0 or alias_index >= VARIABLE_ALIASES.size():
		return
	var alias: Dictionary = VARIABLE_ALIASES[alias_index]
	var definition: ACEDefinition = _alias_definition(alias)
	if definition == null:
		return
	_pending_alias_prefill = (alias.get("prefill", {}) as Dictionary).duplicate()
	_commit_definition(definition)


## A compact single-column Tree for the ⭐ Favorites / ★ Recent side panes (Create-Node style).
func _make_side_tree() -> Tree:
	var tree: Tree = Tree.new()
	tree.hide_root = true
	tree.columns = 1
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.custom_minimum_size = Vector2(0.0, 80.0)
	# Transparent tree background so the panel_section card fill behind it reads as the pane background.
	tree.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	tree.item_selected.connect(_on_side_item_selected.bind(tree))
	tree.item_activated.connect(_on_side_item_activated.bind(tree))
	return tree


## A side pane's body - its title label stacked above the list - as one VBox to drop into a
## panel_section() card, so each of Favorites / Recent reads as a self-contained titled panel.
func _titled_pane(title: Label, list: Tree) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(title)
	box.add_child(list)
	return box


## Fills the Favorites + Recent panes from the persisted lists, filtered to the current mode.
func _refresh_side_panes() -> void:
	if _favorites_list == null or _recent_list == null or _registry == null:
		return
	var mode: String = str(_context.get("mode", "new_event"))
	var signals_only: bool = bool(_context.get("signals_only", false))
	_populate_side_pane(_favorites_list, favorite_ids(), mode, signals_only)
	_populate_side_pane(_recent_list, _recent_ace_ids, mode, signals_only)


func _populate_side_pane(tree: Tree, keys: PackedStringArray, mode: String, signals_only: bool) -> void:
	tree.clear()
	var root: TreeItem = tree.create_item()
	# Fetched ONCE: get_all_definitions() hands back a duplicate of the whole vocabulary, and asking
	# for it inside the key loop copied thousands of entries per favorite.
	var all_definitions: Array[ACEDefinition] = _registry.get_all_definitions()
	for key: String in keys:
		for candidate: ACEDefinition in all_definitions:
			if "%s/%s" % [candidate.provider_id, candidate.id] != key:
				continue
			if not _is_allowed_for_mode(candidate, mode, signals_only):
				break
			var item: TreeItem = tree.create_item(root)
			item.set_text(0, _item_label(candidate))
			var icon: Texture2D = resolve_definition_icon(candidate)
			if icon != null:
				item.set_icon(0, icon)
				item.set_icon_max_width(0, 16)
			# Favorites/Recent render plain like the main tree (Create-New-Node style): the per-row
			# icon carries the type, so no foreground tint on the label - consistent with the node picker.
			item.set_tooltip_text(0, _item_tooltip(candidate))
			item.set_metadata(0, candidate)
			break
	# An empty pane teaches how to fill it instead of sitting silently blank - a first-timer
	# otherwise reads two empty boxes as broken UI.
	if root.get_child_count() == 0:
		var hint_item: TreeItem = tree.create_item(root)
		hint_item.set_text(0, "Right-click any entry to pin it here." if tree == _favorites_list else "Entries you use appear here.")
		hint_item.set_selectable(0, false)
		hint_item.set_custom_color(0, _muted_header_color())
		hint_item.set_autowrap_mode(0, TextServer.AUTOWRAP_WORD_SMART)


func _on_side_item_selected(tree: Tree) -> void:
	var item: TreeItem = tree.get_selected()
	var definition: ACEDefinition = item.get_metadata(0) as ACEDefinition if item != null else null
	if definition == null:
		return
	# One logical selection across the three trees: clear the others.
	if _tree != null:
		_tree.deselect_all()
	var other: Tree = _recent_list if tree == _favorites_list else _favorites_list
	if other != null:
		other.deselect_all()
	_on_definition_selected(definition)


func _on_side_item_activated(tree: Tree) -> void:
	var item: TreeItem = tree.get_selected()
	_commit_definition(item.get_metadata(0) as ACEDefinition if item != null else null)


## Unified selection: the highlighted ACE (tree or side pane) drives the description panel, the
## ⭐ button state, and what Add / Enter will insert.
func _on_definition_selected(definition: ACEDefinition) -> void:
	_selected_definition = definition
	_selected_recipe = {}
	_update_info_panel(definition)
	if _add_button != null:
		_add_button.disabled = definition == null
		# A gated entry stays selectable and its one-line reason IS the fix: the Add button wears
		# the fix's label, and pressing it performs the fix before carrying on to the row.
		var gate: Dictionary = EventSheetPickerGates.gate_for(definition, _gate_context) \
			if definition != null else {}
		_add_button.text = EventSheetPickerGates.fix_text(gate) if not gate.is_empty() \
			else EventSheetL10n.translate(_add_default_label)
	if _favorite_button != null:
		_favorite_button.set_pressed_no_signal(definition != null and _is_favorite(definition))


func _is_favorite(definition: ACEDefinition) -> bool:
	return favorite_ids().has("%s/%s" % [definition.provider_id, definition.id])


## The one-line tip under a polling condition that has a signal twin, naming the trigger that
## reacts once instead of checking every frame.
static func reactive_tip(trigger_name: String) -> String:
	return EventSheetL10n.translate("Reactive alternative: %s - reacts once when it happens, instead of checking every frame.") % trigger_name


## The strip for the highlighted verb: name, kind and category, what it does (and how often this
## sheet already uses it), the line it ships as, the other engine's word a search found it by, and
## its guide. A gated verb speaks in the warning voice, since Add is already wearing the fix. With
## nothing highlighted the strip says what this window is for.
func _update_info_panel(definition: ACEDefinition) -> void:
	if _help_strip == null:
		return
	_help_strip.set_line(_also_called, "")
	_offer_guide(definition)
	if definition == null:
		var mode: String = str(_context.get("mode", "new_event"))
		var signals_only: bool = bool(_context.get("signals_only", false))
		if _objects_page != null and _objects_page.visible:
			_say(EventSheetL10n.translate("Pick an object, then a verb"),
				EventSheetL10n.translate("Typing drops straight into the full search across every object."))
		else:
			_say(_title_for_mode(mode, signals_only), _build_hint_text(mode, signals_only))
		return
	var lines: PackedStringArray = PackedStringArray([EventSheetL10n.translate(
		definition.description if not definition.description.is_empty()
		else str(definition.metadata.get("display_template", definition.display_name)))])
	var used: int = ReadingDoors.doc_usage().count_in(_usage_in_sheet(), definition.provider_id, definition.id)
	if used > 0:
		lines.append(EventSheetL10n.translate("Used %d× in this sheet") % used)
	# Reactivity nudge: a polling condition that has a clean signal twin names the trigger that
	# reacts once instead. Informational only - the condition stays fully pickable.
	var reactive: Dictionary = ACEDescriptor.reactive_alternative(definition.provider_id, definition.id)
	if not reactive.is_empty():
		lines.append(reactive_tip(str(reactive.get("trigger_name", ""))))
	# A variable verb lists every variable it can take, each in the sentence its row reads with.
	var sentences: String = variable_sentences_footer(_variables_in_scope(), definition)
	if not sentences.is_empty():
		lines.append(sentences)
	var info_gate: Dictionary = EventSheetPickerGates.gate_for(definition, _gate_context)
	if not info_gate.is_empty():
		lines.append(EventSheetPickerGates.reason_text(info_gate))
	_help_strip.show_note("%s · %s · %s" % [EventSheetL10n.translate(definition.display_name),
		EventSheetL10n.translate(_ace_type_label(definition.ace_type)), EventSheetL10n.translate(_category_of(definition))],
		"\n".join(lines), EventSheetPopupUI.HelpStrip.TONE_WARNING if not info_gate.is_empty() else "")
	var template: String = str(definition.metadata.get("codegen_template", ""))
	if template.is_empty():
		# Instance-backed reflected methods bake their owned-instance call at APPLY time -
		# preview the same call so the IN CODE line is never blank for a working ACE.
		template = definition.instance_backed_template()
	_help_strip.set_reading("", filled_example(definition, without_tool_lines(template)))
	_help_strip.set_line(_also_called, also_called_line(EventSheetL10n.translate(definition.display_name),
		str(_foreign_phrase_by_id.get(str(definition.id), ""))))


## A template as help shows it, before anything is filled in: each slot holds its starting value, or its own
## name where it has none, and an optional prefix or argument with nothing to say is left out. So a reader
## meets `test_move(transform, offset)`, never the slot marks.
static func filled_example(definition: ACEDefinition, template: String) -> String:
	var values: Dictionary = {"uid": "1"}
	for parameter: Variant in definition.parameters:
		if parameter is Dictionary:
			values[str((parameter as Dictionary).get("id", ""))] = str((parameter as Dictionary).get("default_value", ""))
	# A row built from the scene already knows its node and method, and the line says those.
	values.merge(answered_by_row(definition), true)
	template = EventSheetActionCodegen.collapse_optional_segments(template, values)
	var out: String = ""
	var at: int = 0
	for found: RegExMatch in RegEx.create_from_string("\\{(, )?(\\w+)(\\.)?\\}").search_all(template):
		out += template.substr(at, found.get_start() - at)
		at = found.get_end()
		var comma: String = found.get_string(1)
		var dot: String = found.get_string(3)
		var slot: String = found.get_string(2)
		var value: String = str(values.get(slot, ""))
		if value.is_empty() and comma.is_empty() and dot.is_empty():
			value = slot
		if not value.is_empty():
			out += comma + value + dot
	return out + template.substr(at)


## A template as the IN CODE line shows it: the lines a Building row adds only when it is dropped into a Tool
## sheet (the owner and the mark, and the readable name) are left out, because what the reader is about to
## drop into a game sheet does not write them. The dock adds them when the sheet is a tool.
static func without_tool_lines(template: String) -> String:
	if not template.contains("{?tool="):
		return template
	var tool_lines: RegEx = RegEx.create_from_string("\\{\\?tool=yes\\}[\\s\\S]*?\\{/tool\\}")
	return tool_lines.sub(template, "", true)


## The strip says something that is not a verb: a section, a recipe, a note after a right-click.
## The reading lines go, since there is no one line of code behind it.
func _say(heading: String, body: String) -> void:
	if _help_strip == null:
		return
	_help_strip.show_note(heading, body)
	_help_strip.set_reading("")
	_help_strip.set_line(_also_called, "")


## The variable verbs' footer: one line per variable the highlighted verb can take, written the
## way its row is ("Instance whole number hp = 100   Current health."). "" for every other verb.
## Static + pure, so the footer is pinned without a dialog.
static func variable_sentences_footer(entries: Array[Dictionary], definition: ACEDefinition) -> String:
	if definition == null or definition.category != VARIABLES_CATEGORY:
		return ""
	if not EventSheetVariableOwners.VARIABLE_VERB_ORDER.has(str(definition.id)):
		return ""
	var lines: PackedStringArray = PackedStringArray()
	for entry: Dictionary in EventSheetVariableOwners.variables_for_verb(entries, str(definition.id)):
		lines.append("%s  %s" % [
			EventSheetSystemWord.shown_object(str(entry.get("owner", ""))), EventSheetVariableOwners.sentence(entry)])
	return "\n".join(lines)


## Sets the "read more" affordance's label provider: a Callable taking an ACEDefinition and
## returning the button text ("Open Quest's guide"), or "" for no button. Left unset, the picker
## shows no affordance at all - so the seam costs nothing until a docs surface fills it.
func set_guide_label_provider(provider: Callable) -> void:
	_guide_label_provider = provider


## The strip's "Open <Pack>'s guide" link: offered only when the label provider names a guide for
## this verb (a pack verb), never for builtin verbs, sections or no selection.
func _offer_guide(definition: ACEDefinition) -> void:
	var guide_label: String = ""
	if definition != null and _guide_label_provider.is_valid():
		guide_label = str(_guide_label_provider.call(definition))
	_help_strip.offer_learn_more(guide_label, func() -> void: guide_requested.emit(definition))


## Help (F1, or the footer button): the Manual's page for the highlighted verb - the question the
## row's own "?" asks. Nothing highlighted, nothing to ask about.
func _request_help() -> void:
	if _selected_definition != null:
		help_requested.emit(_selected_definition)


## A recipe is highlighted: the panel says where it comes from, and Add becomes Insert rows.
func _show_recipe_info(recipe: Dictionary) -> void:
	_selected_recipe = recipe.duplicate(true)
	_selected_definition = null
	_blank_event_highlighted = false
	if _favorite_button != null:
		_favorite_button.set_pressed_no_signal(false)
	if _add_button != null:
		_add_button.disabled = false
		_add_button.text = EventSheetL10n.translate("Insert rows")
	_say("%s · %s" % [str(recipe.get("title", "")), EventSheetL10n.translate("recipe")],
		EventSheetL10n.translate("A worked example from %s, inserted as real rows - retune the values on the rows themselves.")
			% str(recipe.get("page_title", "")))


## A kept line is highlighted: nothing writes it as a row, and Add becomes Keep as GDScript.
func _show_keep_line_info(line: String) -> void:
	_selected_keep_line = line
	_selected_definition = null
	_selected_recipe = {}
	_blank_event_highlighted = false
	if _favorite_button != null:
		_favorite_button.set_pressed_no_signal(false)
	if _add_button != null:
		_add_button.disabled = false
		_add_button.text = EventSheetL10n.translate("Keep as GDScript")
	_say(EventSheetL10n.translate("Keep as a GDScript line"),
		EventSheetL10n.translate("No row writes this line, so it stays a line of code in the event, exactly as typed."))


func _commit_recipe(recipe: Dictionary) -> void:
	if recipe.is_empty():
		return
	close()
	recipe_insert_requested.emit(recipe.duplicate(true))


## Selecting a section header shows the group's description instead of an ACE: Add stays disabled,
## and the blurb comes from EventSheetSectionInfo, falling back to a pack's own class doc comment
## (the first provider_description among the group's rows), then to a generic line.
func _show_section_info(item: TreeItem, section_name: String) -> void:
	_selected_definition = null
	_selected_recipe = {}
	if _add_button != null:
		_add_button.disabled = true
		_add_button.text = EventSheetL10n.translate(_add_default_label)
	if _favorite_button != null:
		_favorite_button.set_pressed_no_signal(false)
	var blurb: String = EventSheetSectionInfo.description_for(section_name)
	if blurb.is_empty():
		blurb = _provider_description_in(item)
	if blurb.is_empty():
		blurb = EventSheetL10n.translate("A group of related actions, conditions, and expressions.")
	_say(section_name, blurb)
	# A section is a group of verbs, not a pack verb - no guide link.
	_help_strip.offer_learn_more("")


## The first provider_description among a section's ACE rows (a pack's class doc comment), or "".
## Descends through any sub-section folders (which carry a marker Dictionary, not an ACEDefinition).
func _provider_description_in(item: TreeItem) -> String:
	var child: TreeItem = item.get_first_child()
	while child != null:
		var meta: Variant = child.get_metadata(0)
		if meta is ACEDefinition:
			var provider_desc: String = str((meta as ACEDefinition).metadata.get("provider_description", ""))
			if not provider_desc.is_empty():
				return provider_desc
		elif meta is Dictionary:
			var nested: String = _provider_description_in(child)
			if not nested.is_empty():
				return nested
		child = child.get_next()
	return ""


func _on_favorite_button_pressed() -> void:
	if _selected_definition == null:
		_favorite_button.set_pressed_no_signal(false)
		return
	var pinned: bool = toggle_favorite(_selected_definition.provider_id, _selected_definition.id)
	_favorite_button.set_pressed_no_signal(pinned)
	_refresh_side_panes()


## A search found a node: the strip says what opening it does, and Add becomes Next.
func _show_scene_node_info(path: String) -> void:
	_selected_definition = null
	_selected_recipe = {}
	_selected_library_pack = {}
	_selected_keep_line = ""
	_blank_event_highlighted = false
	var said: Array = _scene_page.describe(_scene_page.NODE_PREFIX + path)
	if not said.is_empty():
		_say(said[0], said[1])
	if _add_button != null:
		_add_button.disabled = false
		_add_button.text = EventSheetL10n.translate("Next")


func _on_add_button_pressed() -> void:
	if _objects_page != null and _objects_page.visible:
		_on_object_tree_selected()
		return
	var highlighted: TreeItem = _tree.get_selected() if _tree != null else null
	var held: Variant = highlighted.get_metadata(0) if highlighted != null else null
	if held is Dictionary and (held as Dictionary).has("scene_node"):
		_enter_scene_node(str((held as Dictionary)["scene_node"]))
		return
	if _selected_definition == null and not _selected_keep_line.is_empty():
		_commit_keep_line(_selected_keep_line)
		return
	# The blank first entry carries no definition, so Add / Enter commit it directly.
	if _blank_event_highlighted and _selected_definition == null:
		_commit_blank_event()
		return
	# So does a highlighted recipe - the button was already wearing "Insert rows".
	if _selected_definition == null and not _selected_recipe.is_empty():
		_commit_recipe(_selected_recipe)
		return
	if _selected_definition == null and not _selected_library_pack.is_empty():
		_commit_library_pack(_selected_library_pack)
		return
	_commit_definition(_selected_definition)


## Picking one of the open script's functions: find its Call Function definition and commit that -
## same path as every other entry, so undo, recents and the params dialog behave identically.
func _commit_function_call(function_name: String) -> void:
	for definition: ACEDefinition in function_call_definitions(_open_sheet(), _registry):
		if str(definition.metadata.get(FUNCTION_META_KEY, "")) == function_name:
			_commit_definition(definition)
			return


## Single commit path for the tree, the side panes, and the Add button.
func _commit_definition(definition: ACEDefinition) -> void:
	if definition == null:
		return
	if _scene_page != null and not _scene_page.scope.is_empty():
		_context["scene_object"] = str(_scene_page.scope.get("path", ""))
	# A gated entry commits its FIX first: the dock performs it (adding the missing node, switching
	# Tool on) and then carries on to this same row, so the wall and its answer are one gesture.
	var gate: Dictionary = EventSheetPickerGates.gate_for(definition, _gate_context)
	if not gate.is_empty():
		var fix_context: Dictionary = _context.duplicate(true)
		close()
		gate_fix_requested.emit(gate, definition, fix_context)
		return
	# Read before the window closes: the sentence the reader typed is what carries the values, and
	# "boss fla 0.4" means the 0.4 as much as it means the verb.
	var typed: String = _search.text.strip_edges() if _search != null else ""
	var typed_code: String = typed if is_instance_valid(_from_code_item) and _tree != null and _tree.get_selected() == _from_code_item else ""
	close()
	note_recent(definition.provider_id, definition.id)
	var context: Dictionary = _context.duplicate(true)
	# A Functions entry is a Call Function row whose target is already chosen, so the params dialog
	# opens on the ARGUMENTS instead of asking again which function was meant.
	var target_function: String = str(definition.metadata.get(FUNCTION_META_KEY, ""))
	if not target_function.is_empty():
		var initial_values: Dictionary = context.get("existing_params", {})
		initial_values["function_name"] = target_function
		context["existing_params"] = initial_values
	# A shelf entry is the ordinary node-scoped row with its target already chosen, so
	# the params dialog opens on the value instead of asking again which node was meant.
	var aimed_light: String = str(definition.metadata.get(SCENE_TARGET_META, ""))
	if not aimed_light.is_empty():
		var light_values: Dictionary = context.get("existing_params", {})
		light_values["target"] = aimed_light
		context["existing_params"] = light_values
	# And whatever else the shelf answered on the reader's behalf - the dial an effect entry was
	# built for, the signal and arguments a signal entry was built for - so the dialog opens on the
	# value rather than asking for the name back. Its own step, because a shelf entry that answers
	# values need not be aimed at a node: a signal entry names the object on the row, not in a field.
	var prefilled: Dictionary = definition.metadata.get(SCENE_PREFILL_META, {}) as Dictionary
	if not prefilled.is_empty():
		var shelf_values: Dictionary = context.get("existing_params", {})
		shelf_values.merge(prefilled, true)
		context["existing_params"] = shelf_values
	# An alias row is the same descriptor with the boolean half of the form already answered.
	# Taken (and cleared) here rather than stamped on the definition, because ACEDefinitions are
	# shared across every tab for the session and must never carry one row's values.
	if not _pending_alias_prefill.is_empty():
		var alias_values: Dictionary = context.get("existing_params", {})
		alias_values.merge(_pending_alias_prefill, true)
		context["existing_params"] = alias_values
		_pending_alias_prefill = {}
	# And the values the query itself carried: a number or a quoted string in the search box lands
	# in the first parameter that can take it and is not already answered, so the parameters dialog
	# opens with it in place. Last, so nothing the picker chose deliberately is overwritten.
	# A line of GDScript the reader typed: the row it read as opens on the line's own values, and the
	# receipt after it lands says it came from their code.
	if is_instance_valid(_from_code_item) and _tree.get_selected() == _from_code_item and not typed_code.is_empty():
		var code_values: Dictionary = context.get("existing_params", {})
		code_values.merge(_from_code_answer.get("params", {}), true)
		context["existing_params"] = code_values
		context["from_code"] = typed_code
	var answered: Dictionary = context.get("existing_params", {})
	var from_query: Dictionary = RowSearch.values_for(typed,
		RowSearch.directions().without_files(definition.parameters), answered)
	if not from_query.is_empty():
		answered.merge(from_query, true)
		context["existing_params"] = answered
	ace_selected.emit(definition, context)


func close() -> void:
	if _window == null:
		return
	# Any fill still in flight is for a dialog that is going away.
	_fill_token += 1
	_window.hide()


func is_open() -> bool:
	return _window != null and _window.visible


## The picker's own dialog, for the surfaces that must follow it opening and closing - the rail's
## Picker preview panel is only on offer while this is on screen.
func window() -> Window:
	return _window


func get_popup_rect() -> Rect2:
	if _window == null:
		return Rect2()
	return Rect2(Vector2(_window.position), Vector2(_window.size))

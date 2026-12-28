@tool
class_name EventSheetDock
extends Control

# .gd is listed first so it is the default format for New Sheet / Save As - a sheet is just plain
# GDScript (no .tres needed). .tres/.res stay available (e.g. library sheets used via Includes).
const EVENT_SHEET_FILTERS: Array[String] = ["*.gd ; GDScript EventSheet", "*.tscn ; Scene (read only)", "*.tres ; EventSheetResource", "*.res ; EventSheetResource"]
## "Teach a Verb" persistence: sheets shared project-wide list their compiled .gd here
## (a PackedStringArray in project settings), and the provider scan appends them - so a
## taught verb survives sessions, unlike the bridge's in-memory registrations.
const TAUGHT_PROVIDERS_SETTING := "eventsheets/vocabulary/taught_provider_scripts"
## The help strip's door, when what it shows is the pattern an event was read as rather than a finding.
const PATTERN_HINT_FAMILY := "pattern_hint"
## ...and when it is a selected variable's own doors (Move into a group…, Properties…).
const VARIABLE_LINKS_FAMILY := "variable_links"
## The help strip's family for a shipped pack file asking once before its first edit.
const PACK_UNLOCK_FAMILY := "pack_unlock"
## ...and when it is the name of the idea the row is in GDScript, with a door to Godot's page on it.
const IDEA_DOCS_FAMILY := "idea_docs"
const EDIT_RECEIPT_FAMILY := "edit_receipt"
## Where the workspace announces itself and keeps its palette commands and row menu items: the
## storage the public API reads, in a file that names nothing, so building this dock never compiles
## the API (and everything the API names) on the way.
const DOCK_REGISTRY := preload("res://addons/eventsheet/api/dock_registry.gd")
## The files this dock reaches BY PATH, at the moment something asks. Naming one of these classes
## anywhere in this file would compile it - and everything it names - into the first open of a
## sheet, for a window, a scan or a write that most sessions never ask for.
const READABLE_INK_PATH := "res://addons/eventsheet/theme/readable_ink.gd"
const EVENTSHEETS_API_PATH := "res://addons/eventsheet/api/eventsheets.gd"
const DOC_EXPLAIN_PATH := "res://addons/eventsheet/editor/docs/doc_explain.gd"
const PROJECT_DOCTOR_PATH := "res://addons/eventforge/project_doctor.gd"
const PROJECT_FILES_PATH := "res://addons/eventforge/project_files.gd"
const MISTAKE_FINDINGS_PATH := "res://addons/eventsheet/editor/interaction/mistake_findings.gd"
const PATH_FOLLOWER_PATH := "res://addons/eventsheet/editor/dock/path_follower.gd"
const PATH_REFERENCES_PATH := "res://addons/eventsheet/editor/dock/path_references.gd"
const NAVIGATE_PATH := "res://addons/eventsheet/editor/dock/navigate.gd"
const FIRST_OPEN_PATHS: PackedStringArray = [
	NAVIGATE_PATH,
	"res://addons/eventsheet/editor/dock/comment_and_scope_dialogs.gd",
	"res://addons/eventsheet/editor/dock/comment_door_open.gd",
	"res://addons/eventsheet/editor/bbcode_selection_bar.gd",
]
const SAID_HERE_PATH := "res://addons/eventsheet/editor/said_here.gd"
const MISTAKE_FIXES_PATH := "res://addons/eventsheet/editor/dock/mistake_fixes.gd"
const SHEET_COMPILER_PATH := "res://addons/eventforge/compiler/sheet_compiler.gd"
## The Inspector drawer plugin, reached by path: naming its class here would compile it into the first open.
const ATTRIBUTE_DRAWERS_PATH := "res://addons/eventsheet/editor/attribute_drawers.gd"
const GDSCRIPT_IMPORTER_PATH := "res://addons/eventforge/importer/gdscript_importer.gd"
const ACE_PICKER_PATH := "res://addons/eventsheet/editor/ace_picker.gd"
const VARIABLE_OWNERS_PATH := "res://addons/eventsheet/editor/interaction/variable_owners.gd"
const BLEND_MODE_FIELD_PATH := "res://addons/eventsheet/editor/blend_mode_field.gd"
const COMPLETIONS_PATH := "res://addons/eventsheet/editor/autocomplete/completion_sources.gd"
## The one shape every quick question takes, loaded the first time a question is asked.
## The function editor Godot's Inspector shows, reached by path the moment a function is selected.
const FUNCTION_INSPECTOR_PATH := "res://addons/eventsheet/editor/dock/function_inspector.gd"
const SMALL_PROMPT_PATH := "res://addons/eventsheet/editor/small_prompt.gd"
const STATE_TRAIL_PATH := "res://addons/eventsheet/editor/state_trail.gd"
## Insert new object: a new script class made the way an object is inserted, loaded when asked for.
const ACE_APPLY_PATH := "res://addons/eventsheet/editor/dock/ace_apply.gd"
const BEHAVIOUR_LIBRARY_WINDOW_PATH := "res://addons/eventsheet/editor/behaviour_library_window.gd"
const ADD_BEHAVIOR_PATH := "res://addons/eventsheet/editor/add_behavior.gd"
const PACK_CATALOG_PATH := "res://addons/eventsheet/ace/pack_catalog.gd"
## The rebuild finding is named by path and by the id its door dispatches on: this file is on the first-open
## path, and naming the class would compile the check into it.
const REBUILD_FINDINGS_PATH := "res://addons/eventsheet/editor/interaction/rebuild_findings.gd"
const REBUILD_FIX_CLEAR_FIRST := "clear_what_it_built_first"

const NODE_REFERENCE_PATH := "res://addons/eventsheet/editor/node_reference.gd"
const PACK_LIBRARY_PATH := "res://addons/eventsheet/ace/pack_library.gd"
## How long after the workspace is built the library's search list is read, so it does not compete with the open.
const LIBRARY_WARM_DELAY := 2.0
const AUTHOR_LOOP_PATH := "res://addons/eventsheet/editor/dock/author_loop.gd"
const BOOKMARKS_PANEL_PATH := "res://addons/eventsheet/editor/dock/bookmarks_panel.gd"
const COMMAND_PALETTE_PATH := "res://addons/eventsheet/editor/dock/command_palette.gd"
const DEBUGGER_WINDOW_PATH := "res://addons/eventsheet/editor/dock/debugger_window.gd"
const DIAGNOSTICS_PATH := "res://addons/eventsheet/ace/diagnostics.gd"
const DOCS_HOUSEKEEPING_DIALOG_PATH := "res://addons/eventsheet/editor/docs/docs_housekeeping_dialog.gd"
const DOC_DOCK_PATH := "res://addons/eventsheet/editor/docs/doc_dock.gd"
const DOC_HELP_TARGET_PATH := "res://addons/eventsheet/editor/docs/doc_help_target.gd"
const DUPLICATE_EVENTS_PATH := "res://addons/eventsheet/editor/dock/duplicate_events.gd"
const EXTRACT_OPS_PATH := "res://addons/eventsheet/editor/dock/extract_ops.gd"
const FIND_REFERENCES_PATH := "res://addons/eventsheet/editor/dock/find_references.gd"
const GAME_CATALOG_PATH := "res://addons/eventsheet/editor/game_catalog.gd"
const HEALTH_CARD_PATH := "res://addons/eventsheet/editor/sheet_health.gd"
const INSPECTOR_DESIGNER_DIALOG_PATH := "res://addons/eventsheet/editor/inspector_designer_dialog.gd"
const INSPECTOR_SHAPE_PATH := "res://addons/eventsheet/editor/inspector_shape.gd"
const LIVE_VALUES_DEBUGGER_PATH := "res://addons/eventsheet/editor/live_values_debugger.gd"
const LIVE_VALUES_PANEL_PATH := "res://addons/eventsheet/editor/dock/live_values_panel.gd"
const LOCAL_TOKENS_PATH := "res://addons/eventforge/local_tokens.gd"
const LOOSE_ENDS_PANEL_PATH := "res://addons/eventsheet/editor/dock/loose_ends_panel.gd"
const MCP_SERVER_PATH := "res://addons/eventsheet/mcp/mcp_server.gd"
const MCP_LIVE_LINK_PATH := "res://addons/eventsheet/mcp/mcp_live_link.gd"
const MODES_DIALOG_PATH := "res://addons/eventsheet/editor/dock/modes_dialog.gd"
const OBJECT_LOOKUP_PATH := "res://addons/eventsheet/editor/dock/object_lookup.gd"
const SCENE_NODE_OFFERS_PATH := "res://addons/eventsheet/editor/dock/scene_node_offers.gd"
const OPTIMISE_DIALOG_PATH := "res://addons/eventsheet/editor/dock/optimise_dialog.gd"
const OUTLINE_PANEL_PATH := "res://addons/eventsheet/editor/dock/outline_panel.gd"
const PATTERN_ADOPT_PATH := "res://addons/eventsheet/editor/dock/pattern_adopt.gd"
const PATTERN_FACTS_PATH := "res://addons/eventsheet/editor/interaction/pattern_facts.gd"
const PATTERN_MANUAL_PATH := "res://addons/eventsheet/editor/docs/doc_patterns.gd"
const PICKER_RECIPES_PATH := "res://addons/eventsheet/editor/picker_recipes.gd"
const PROJECT_FIND_PATH := "res://addons/eventsheet/editor/dock/project_find.gd"
const PROJECT_VIEW_PANEL_PATH := "res://addons/eventsheet/editor/self_doc/project_view_panel.gd"
const QUICK_PROMPT_DIALOGS_PATH := "res://addons/eventsheet/editor/dock/quick_prompt_dialogs.gd"
const REFACTOR_PATH := "res://addons/eventforge/sheet_refactor.gd"
const REPLACE_OBJECT_PATH := "res://addons/eventsheet/editor/dock/replace_object.gd"
const REPLACE_DIALOG_PATH := "res://addons/eventsheet/editor/dock/replace_object_dialog.gd"
const RESCUE_TIPS_PATH := "res://addons/eventsheet/editor/rescue_tips.gd"
const RUNTIME_ERROR_WORDS_PATH := "res://addons/eventsheet/editor/dock/runtime_error_words.gd"
const RUNTIME_ERROR_LOCATOR_PATH := "res://addons/eventsheet/editor/dock/runtime_error_locator.gd"
const RUNTIME_ERROR_OPEN_PATH := "res://addons/eventsheet/editor/dock/runtime_error_open.gd"
const SAVED_VIEWS_PATH := "res://addons/eventsheet/editor/dock/saved_views.gd"
const SCENE_SHEET_MARKS_PATH := "res://addons/eventforge/importer/scene_sheet_marks.gd"
const SCRIPT_MEMBERS_PATH: String = "res://addons/eventsheet/ace/script_members.gd"
const SHADER_UNIFORMS_PATH: String = "res://addons/eventforge/importer/shader_uniforms.gd"
const SHEET_EXPORT_PATH := "res://addons/eventsheet/editor/dock/sheet_export.gd"
const SHEET_MAP_PANEL_PATH := "res://addons/eventsheet/editor/dock/sheet_map_panel.gd"
const STARTER_EVENTS_PATH := "res://addons/eventsheet/editor/dock/starter_events.gd"
const STATES_DIALOG_PATH := "res://addons/eventsheet/editor/dock/states_dialog.gd"
const TEMPLATES_PATH := "res://addons/eventforge/sheet_templates.gd"
const TRANSLATION_SCAN_PATH := "res://addons/eventsheet/editor/translation_scan.gd"
const VARIABLES_MANAGER_PATH := "res://addons/eventsheet/editor/dock/variables_manager.gd"
const VERB_PROPERTIES_PATH := "res://addons/eventsheet/editor/dock/verb_properties_popup.gd"
const VERB_SUGGESTION_PATH := "res://addons/eventsheet/ace/verb_suggestion.gd"
const VOCABULARY_CATALOG_PATH := "res://addons/eventsheet/ace/vocabulary_catalog.gd"
const VOCABULARY_DOC_PATH := "res://addons/eventforge/vocabulary_doc.gd"
const WORDS_SETTINGS_DIALOG_PATH := "res://addons/eventsheet/editor/words_settings_dialog.gd"
const WORKSPACES_PATH := "res://addons/eventsheet/editor/dock/workspaces.gd"
const CONDITION_MENU_EDIT := 1
const CONDITION_MENU_ADD := 2
const CONDITION_MENU_REPLACE := 3
const CONDITION_MENU_INVERT := 4
const CONDITION_MENU_DELETE := 5
const CONDITION_MENU_TOGGLE_ENABLED := 6
const CONDITION_MENU_EDIT_ACE_COMMENT := 21
const ACE_MENU_SELECT_ALL_MATCHING := 22  # shared by the condition + action cell menus
const ACTION_MENU_EDIT := 1
const ACTION_MENU_ADD := 2
const ACTION_MENU_REPLACE := 3
const ACTION_MENU_DELETE := 4
const ACTION_MENU_EXTRACT_FN := 40
## "This raw call looks like one of your own verbs - name it."
const ACTION_MENU_CONVERT_TO_VERB := 41
# Collection-declaration rows (Declare <name> with entry rows) - shown only when the
# right-clicked action IS one; the entry items additionally need the click to have landed
# on an entry line (the span carries decl_entry_index).
const ACTION_MENU_DECL_ADD_ENTRY := 60
const ACTION_MENU_DECL_EDIT_ENTRY := 61
const ACTION_MENU_DECL_REMOVE_ENTRY := 62
const ACTION_MENU_TIMELINE_ADD_STEP := 63
const ACTION_MENU_TOGGLE_ENABLED := 5
const ACTION_MENU_EDIT_ACE_COMMENT := 21
const ROW_MENU_ADD_SUB_EVENT := 1
const ROW_MENU_ADD_EVENT_BELOW := 2
const ROW_MENU_ADD_GROUP_BELOW := 3
const ROW_MENU_ADD_COMMENT_BELOW := 4
const ROW_MENU_COPY := 5
const ROW_MENU_PASTE := 6
const ROW_MENU_DELETE := 7
const ROW_MENU_TOGGLE_CONDITION_BLOCK := 8
const ROW_MENU_TOGGLE_GROUP_FOLD := 9
const ROW_MENU_ADD_SUB_CONDITION := 10
const ROW_MENU_TOGGLE_ENABLED := 11
const ROW_MENU_ADD_VARIABLE_BELOW := 12
const ROW_MENU_ADD_COMMENT_SUB_EVENT := 13
const ROW_MENU_ADD_GDSCRIPT_BELOW := 14
const ROW_MENU_ADD_GDSCRIPT_ACTION := 15
const ROW_MENU_EDIT_COMMENT := 16
const ROW_MENU_ATTACH_COMMENT := 17
const ACTION_MENU_DETACH_COMMENT := 6
const ROW_MENU_ADD_PICK_FILTER := 18
const ROW_MENU_ADD_ENUM := 19
const ROW_MENU_GROUP_COLOR := 27
const ROW_MENU_FIND_USAGES := 29
# 41, not 30: SURROUND_REGION shipped colliding with SAVE_SNIPPET, which made "Save Selection
# as Snippet…" silently run Surround with Region (first match in the dispatch wins).
const ROW_MENU_SURROUND_REGION := 41
const ROW_MENU_SAVE_SNIPPET := 30
const ROW_MENU_INSERT_SNIPPET := 31
const ROW_MENU_BULK_TOGGLE_ENABLED := 32
const ROW_MENU_BULK_DUPLICATE := 33
const ROW_MENU_BULK_GROUP := 34
const ROW_MENU_ADD_SIGNAL := 21
const ROW_MENU_ADD_MATCH := 22
const ROW_MENU_OPEN_IN_SPLIT := 23
const ROW_MENU_MAKE_ELSE := 35
const ROW_MENU_MAKE_ELIF := 36
const ROW_MENU_EXTRACT_GDSCRIPT_FN := 37
const ROW_MENU_BREAKPOINT_CONDITION := 38
const ROW_MENU_SCOPE_TO_NODE := 39
const ROW_MENU_CUT := 42
const ROW_MENU_COPY_AS_TEXT := 43
const ROW_MENU_ADD_EVENT_ABOVE := 44
const ROW_MENU_EDIT_FUNCTION := 45
const ROW_MENU_ADD_FUNCTION_PARAM := 46
const ROW_MENU_MAKE_FUNCTION_EDITABLE := 47
const ROW_MENU_REPLACE_OBJECT := 48
const ROW_MENU_BATCH_EDIT_PARAMS := 49
const ROW_MENU_DATA_CLASS_ADD_FIELD := 50
const ROW_MENU_DATA_CLASS_REMOVE_FIELD := 51
const ROW_MENU_ADD_TIMELINE_BELOW := 52
## Paste Special: paste the clipboard snippet retargeted (dock/paste_special_dialog.gd).
const ROW_MENU_PASTE_SPECIAL := 53
## The group head's own verbs: the one Edit group dialog, the Active-on-start tick, the
## whole-sheet fold, a local variable of this group, and unwrapping the group off its rows.
const ROW_MENU_EDIT_GROUP := 54
const ROW_MENU_GROUP_ENABLED := 55
const ROW_MENU_FOLD_ALL_GROUPS := 56
const ROW_MENU_GROUP_ADD_LOCAL := 57
const ROW_MENU_UNGROUP := 58
## The region verbs. A region is two lines of the file, so what it offers is its own list:
## rename the fence, fold it, turn it into a group (or a group into it), colour it, or drop the
## pair and keep the rows.
const ROW_MENU_REGION_RENAME := 59
const ROW_MENU_FOLD_ALL_REGIONS := 60
const ROW_MENU_REGION_TO_GROUP := 61
const ROW_MENU_REGION_REMOVE := 62
const ROW_MENU_GROUP_TO_REGION := 63
## "Runs on" on the group head, and the three answers behind it. The three have their own run
## of ids because the submenu owns its own id_pressed: the row menu never sees them.
const ROW_MENU_GROUP_RUNS_ON := 64
## "Make it a message…" on a function's own row: the annotation belongs to the function, so the
## gesture belongs to the row that declares it.
const ROW_MENU_MAKE_MESSAGE := 65
## "Rename…" on a function's own row: the name belongs to the function, so the gesture that changes
## it - and the receipt listing every row and file that says it - belongs to the row that declares it.
const ROW_MENU_RENAME_FUNCTION := 66
## "Add an Inspector button for it…" on a function's own row: a tool's verbs (Bake, Clear) are its
## functions, so the button that runs one in the editor is made from the row that declares it.
const ROW_MENU_ADD_TOOL_BUTTON := 67
## "Can Be Switched At Runtime" on the group head, the tick beside Active On Start.
const ROW_MENU_GROUP_SWITCHABLE := 68
## "Open / Close Region" on a region's opening fence. Its own id rather than the group's fold: a
## region is two lines of the file and its fold is the view's, so the group's handler has nothing to
## fold on it.
const ROW_MENU_TOGGLE_REGION_FOLD := 69
const GROUP_RUNS_ON_EVERYONE := 70
const GROUP_RUNS_ON_HOST := 71
const GROUP_RUNS_ON_OWNER := 72
## Which answer each of those ids means, so the menu and the writer read one table.
const GROUP_RUNS_ON_VALUES: Dictionary = {
	GROUP_RUNS_ON_EVERYONE: "",
	GROUP_RUNS_ON_HOST: EventGroup.RUNS_ON_HOST,
	GROUP_RUNS_ON_OWNER: EventGroup.RUNS_ON_OWNER
}
## What the colour picker opens on when a group or a region carries no colour of its own yet.
const DEFAULT_STRUCTURE_COLOR := Color(0.55, 0.45, 0.85, 1.0)
const VARIABLE_MENU_EDIT := 1
const VARIABLE_MENU_CONVERT_SCOPE := 2
const VARIABLE_MENU_TOGGLE_CONST := 3
const VARIABLE_MENU_RENAME := 4
const VARIABLE_MENU_GROUP := 5
const VARIABLE_MENU_SAVE_CHOICE := 6
## Change Type Everywhere / the grid CSV round trip (dock/variable_retype_dialog.gd,
## dock/grid_csv_dialog.gd).
const VARIABLE_MENU_CHANGE_TYPE := 7
const VARIABLE_MENU_GRID_EXPORT := 8
const VARIABLE_MENU_GRID_IMPORT := 9
## The TRANSLATOR's file on the same grid - a different shape from the designer's (Godot's own
## keys,en catalog, one row per key) written by the same codec (dock/grid_csv_dialog.gd).
const VARIABLE_MENU_TEXT_EXPORT := 10
const VARIABLE_MENU_TEXT_IMPORT := 11
## The two accessor events a property can have. "Add setter" writes the `set(value):` block that
## reads as an `On <name> set` trigger, "Add getter" the `get:` block that reads as an expression.
const VARIABLE_MENU_ADD_SETTER := 12
const VARIABLE_MENU_ADD_GETTER := 13
## The variable list reads in AUTHOR order, so alphabetical is something you ask for. It writes
## the order rather than sorting the view, which is why it lands through the undo funnel.
const VARIABLE_MENU_SORT_AZ := 14
## The two verbs the variable row menu was missing: the name as code, ready to paste into a
## field or a script, and the one tick that puts a variable in the Inspector.
const VARIABLE_MENU_COPY_EXPRESSION := 15
const VARIABLE_MENU_SHOW_IN_INSPECTOR := 16
const VARIABLE_MENU_KEEP_IN_STEP := 17
## Inspector look ▸ - the looks the variable's type can wear (VARIABLE_MENU_GROUP is the Group ▸ beside it).
const VARIABLE_MENU_LOOK := 18
## "Keep in step": the modes a MultiplayerSynchronizer in the scene can hold a variable in, and
## the offer to add one to a scene that has none. Their own run of ids, because the submenu owns its
## own id_pressed - the parent menu never sees them.
const VARIABLE_SYNC_OFF := 60
const VARIABLE_SYNC_ALWAYS := 61
const VARIABLE_SYNC_ON_CHANGE := 62
const VARIABLE_SYNC_AT_SPAWN := 63
const VARIABLE_SYNC_ADD := 64
## Which mode each of those ids means, so the menu, the dialog and the writer read one table.
const VARIABLE_SYNC_MODES: Dictionary = {
	VARIABLE_SYNC_OFF: EventSheetSceneReplication.MODE_OFF,
	VARIABLE_SYNC_ALWAYS: EventSheetSceneReplication.MODE_ALWAYS,
	VARIABLE_SYNC_ON_CHANGE: EventSheetSceneReplication.MODE_ON_CHANGE,
	VARIABLE_SYNC_AT_SPAWN: EventSheetSceneReplication.MODE_AT_SPAWN,
}
const EMPTY_MENU_NEW_EVENT := 1
const EMPTY_MENU_NEW_CONDITION := 2
const EMPTY_MENU_ADD_VARIABLE := 3
const EMPTY_MENU_INSERT_SNIPPET := 4
## An Inspector button and the empty function it calls, written in one step.
const EMPTY_MENU_ADD_INSPECTOR_BUTTON := 5
## The Add submenu names the three scopes, because "add a variable" is really three different
## questions and the answer decides where the declaration goes.
const EMPTY_MENU_ADD_LOCAL_VARIABLE := 6
const EMPTY_MENU_ADD_INSTANCE_VARIABLE := 7
## Include another sheet - on the canvas menu the "+ Add…" corner link opens, where a reader from
## another event-sheet editor reaches for it, as well as on the toolbar's Add menu.
const EMPTY_MENU_INCLUDE_SHEET := 8
## The lines a class head could have and does not (an icon, @tool, a description, states) - on the
## canvas menu only while the theme heads the sheet as one quiet class head, which has no "+ add" row.
const EMPTY_MENU_CLASS_HEAD_LINE := 9
# The "New Function" submenu on the empty-space menu. Its items open the function dialog pre-set:
# a plain (unpublished) helper, or a published Action / Condition / Expression.
const NEW_FUNCTION_MENU_PLAIN := 0
const NEW_FUNCTION_MENU_ACTION := 1
const NEW_FUNCTION_MENU_CONDITION := 2
const NEW_FUNCTION_MENU_EXPRESSION := 3
## New Function ▸ Message…: the same dialog for the name and the parameters, then the three
## questions an `@rpc` answers, because a message IS a function before it is anything else.
const NEW_FUNCTION_MENU_MESSAGE := 4
const ACE_DRAG_KINDS := ["condition", "action"]

var _toolbar: HFlowContainer = null
var _title_strip: HBoxContainer = null
var _title_tab_label: Label = null
var _title_path_label: Label = null
var _title_dirty_dot: Label = null
var _status_label: Label = null
## The status bar's right half: "event 4 of 61 · line 38" for the selected row.
var _row_address_label: Label = null
## The status bar's sheet counts: the rows the Doctor has a word about, and the events.
var _problem_count_label: Label = null
var _event_count_label: Label = null
## THE SELECTED ROW'S HELP STRIP. A row in the quiet amber state says nothing in the sheet; this is
## where its sentence and its doors are read, and only while that row is selected. Hidden the rest
## of the time, which is nearly always - a button that can never do anything is worse than no button.
##
## Most findings offer ONE door. A row whose verb the vocabulary no longer has is the one that offers
## two, because the two answers are genuinely different decisions - pick the verb that stands there
## now, or hold the line exactly as written - and neither of them is the obvious one.
var _row_help_label: Label = null
## The shipped-pack notice: a wrapped line above the status strip with its one door (Edit it anyway).
var _pack_notice: Control = null
## A finding's sentence too long for the status bar's share of its width: said whole, wrapped, on a line of its own above the bar.
var _help_sentence_panel: Control = null
var _help_sentence_label: Label = null
## The row whose finding the strip last spoke, so a resize can ask again whether the sentence still fits.
var _row_help_row: EventRowData = null
var _help_fitted_width: float = -1.0
var _pack_notice_label: Label = null
var _pack_notice_button: Button = null
var _row_help_button: Button = null
var _row_help_button_second: Button = null
## A selected variable can offer three doors (Shape in the Inspector…, Edit range…, Properties…).
var _row_help_button_third: Button = null
## The finding the door acts on, held only between the selection that showed it and the click that
## answers it.
var _row_help_finding: Dictionary = {}
var _split: HSplitContainer = null
var _scroll: ScrollContainer = null
# The side panel beside the sheet. _workspace_body is a stable HSplit holding [side panel |
# _content_host]; _content_host wraps _scroll, so the code-panel/split-view machinery (which
# reparents _scroll relative to its parent) stays inside it and never disturbs the panel.
var _workspace_body: HSplitContainer = null
var _content_host: VBoxContainer = null
var _anatomy_panel: EventSheetBehaviourAnatomyPanel = null  # the side panel's Anatomy tab, for a behaviour pack (behaviour_anatomy_panel.gd)
var _picker_preview_panel: EventSheetPickerPreviewPanel = null  # the side panel's tab while the picker is open (picker_preview_panel.gd)
var _functions_panel: EventSheetFunctionsPanel = null  # the side panel's Functions tab (functions_panel.gd)
# The side panel itself: a thin rail that opens to tabs, open or closed and its tab remembered per
# project (dock/rail_panels.gd).
var _rail_panels: EventSheetRailPanels = EventSheetRailPanels.new()
var _minimap: EventSheetMinimap = null  # the thin picture-of-the-sheet column at the canvas's right edge (dock/minimap.gd)
var _identity_banner: EventSheetIdentityBanner = null
var _preview_banner: PanelContainer = null
var _preview_label: Label = null
## The "Opening <file>" strip shown while a .gd's ACE lift runs on a worker thread (dock/open_progress.gd).
## Owns its own widgets - the dock only holds the helper so sheet_io can drive it.
var _open_progress: EventSheetOpenProgress = EventSheetOpenProgress.new()
var _viewport: EventSheetViewport = null
var _side_panel: VBoxContainer = null
var _preview_window: Window = null
var _preview_title: Label = null
var _preview_list: ItemList = null
## The Functions tab's list: every function in the file at a glance (functions_panel.gd).
var _functions_list: Tree = null
var _functions_menu: PopupMenu = null

var _current_sheet: EventSheetResource = null  # the ACTIVE tab's sheet
var _current_sheet_path: String = ""           # the ACTIVE tab's path
var _dirty: bool = false                        # the ACTIVE tab's dirty flag
# Open sheet tabs. Each entry: {sheet: EventSheetResource, path: String, dirty: bool}.
# The active tab's live state mirrors _current_sheet/_current_sheet_path/_dirty.
## Emitted whenever the open-tab set, the active tab, or a tab's dirty flag changes - the
## Open Sheets dock (a left editor dock) listens and re-renders its list.
signal open_tabs_changed
## "New kind of <class>..." was chosen: the plugin opens its New Event Sheet window in `directory`.
signal new_kind_requested(directory: String, kind_of: String)

var _open_tabs: Array[Dictionary] = []
var _active_tab_index: int = -1
var _tab_bar: TabBar = null
var _recent_closed_paths: Array[String] = []  # MRU of recently-closed tab paths (capped) - the Open Sheets dock offers to reopen them
var _suppress_tab_signal: bool = false
# Provider class -> autoload name (rebuilt with the registry): lets picked bus triggers
# bake "autoload:<Name>" sources so consumers connect by singleton name.
var _autoload_provider_names: Dictionary = {}
var _autoload_annotation_regex: RegEx = null
var _ace_registry: EventSheetACERegistry = EventSheetACERegistry.new()
var _editor_param_store: EditorParamStore = EditorParamStore.new()
var _param_resolver: EventSheetParamDefaultResolver = EventSheetParamDefaultResolver.new()
var _exposed_node: EventSheetExposedNode = EventSheetExposedNode.new()
var _ace_sources: Array[Object] = []  # instances we created (sheet providers); freed on refresh
var _manual_ace_sources: Array[Object] = []  # externally supplied (caller-owned, not freed)
var _undo_redo_adapter: EventSheetUndoRedoAdapter = EventSheetUndoRedoAdapter.new()
## The fewest milliseconds between two layouts the live state row asks for, and when it last had one.
const STATE_ROWS_REBUILD_MSEC: int = 250
var _state_rows_rebuilt_at: int = -STATE_ROWS_REBUILD_MSEC
var _state_rows_pending: bool = false

# ── Extracted sub-components ─────────────────────────────────────────────────
# A delegate the first paint does not draw (a dialog, a window, a studio, the row and ACE edit ops)
# is a loosely typed field with a getter: the getter loads its file BY PATH, builds it, wires its
# back-reference and connects what the old eager wiring connected, the first time anything asks for
# it - and is the only place that builds it. Every use site goes through the getter by reading the
# field, so a click that never comes never compiles the file, or anything the file names. The field
# is typed loosely on purpose: a class name here, even as a type, would compile the class with
# this file, which is the cost the getter exists to avoid.
var _ace_picker: RefCounted = null:
	get:
		if _ace_picker == null:
			_ace_picker = load("res://addons/eventsheet/editor/ace_picker.gd").new()
			_ace_picker.init_dialog(self, _ace_registry)
			_ace_picker.set_simple_mode_provider(func() -> bool: return _simple_mode)
			_ace_picker.set_reflect_class_provider(func() -> String: return _current_sheet.host_class if _current_sheet != null else "")
			_ace_picker.set_behavior_mode_provider(func() -> bool: return _current_sheet != null and _current_sheet.behavior_mode)
			# The Editor object is offered on a sheet that runs in the editor and nowhere else.
			_ace_picker.set_tool_mode_provider(func() -> bool: return _current_sheet != null and _current_sheet.tool_mode)
			# The Variables group names the variables each verb can take, and describes the one under the
			# cursor in the sentence its row reads with - both out of the sheet's own catalog.
			_ace_picker.set_variable_catalog_provider(
				func() -> Array: return load("res://addons/eventsheet/editor/dock/global_variable_window.gd").offered_entries(_current_sheet))
			_ace_picker.ace_selected.connect(_on_ace_picker_selected)
			# The rail's Picker preview answers "how will these verbs read in the picker", so it is on
			# offer while the picker is open and gone the rest of the time. The dialog's own visibility is
			# the only honest source for that.
			var picker_window: Window = _ace_picker.window()
			if picker_window != null and not picker_window.visibility_changed.is_connected(_code_panel_glue.refresh_rail_census):
				picker_window.visibility_changed.connect(_code_panel_glue.refresh_rail_census)
			# A greyed entry's one-line reason IS the fix: pressing Add on it lands here instead, the dock
			# performs the fix, and the ordinary selected path runs after it.
			_ace_picker.gate_fix_requested.connect(_picker_gate_fixes.apply)
			# The empty-result shelf's recipes insert as real rows through the snippet path.
			_ace_picker.recipe_insert_requested.connect(_on_picker_recipe_requested)
			# The Add event dialog's first entry, "(none - runs every tick)": a real event with no
			# condition of its own, made where the dialog was opened.
			_ace_picker.blank_event_selected.connect(_ace_apply.add_blank_event)
			# The figure's "read more" affordance, filled in: the label is DERIVED from the verb's pack
			# (provider -> pack directory -> guide name), so a pack that ships tomorrow gets the button
			# with no wiring, and a verb with no pack shows no button at all.
			_ace_picker.set_guide_label_provider(func(definition: ACEDefinition) -> String:
				return str(load(DOC_EXPLAIN_PATH).guide_label(definition.provider_id)) if definition != null else "")
			_ace_picker.guide_requested.connect(_on_picker_guide_requested)
			_ace_picker.help_requested.connect(_on_picker_help_requested)
			_ace_picker.gdscript_line_kept.connect(_ace_apply._on_gdscript_line_kept)
			_ace_picker.section_help_requested.connect(func(doc_id: String) -> void:
				open_documentation(doc_id))
			_ace_picker.global_settings_requested.connect(_ui_builder.later("_new_addon_panel", "open_settings"))
			# An empty search names library packs that would answer it; picking one opens the Add
			# behaviour window on that pack, for the object the sheet is about.
			_ace_picker.library_pack_requested.connect(open_library_pack)
			_ace_picker_built = true
			# The idle warm skips the row icons while the picker is uncompiled, so it is asked again
			# now that the picker exists. Outside the editor this schedules nothing.
			EventSheetPickerWarmup.rearm()
		return _ace_picker
## True once the getter above has built and wired the picker, so a registry refresh can hand a BUILT
## picker the new vocabulary without building one just to hand it over. Set only by that getter.
var _ace_picker_built: bool = false
var _ace_params: RefCounted = null:
	get:
		if _ace_params == null:
			_ace_params = load("res://addons/eventsheet/editor/ace_params_dialog.gd").new()
			_ace_params.init_dialog(self, _ace_registry, _variables._collect_sheet_variable_names)
			_ace_params.simple_mode_provider = func() -> bool: return _simple_mode
			_ace_params.set_lint_context_provider(func() -> EventSheetResource: return _current_sheet)
			_ace_params.set_variable_creator(_create_variable_quickfix)
			_ace_params.set_variable_adder(_variables.open_add_variable_named)
			_ace_params.params_confirmed.connect(_on_ace_params_confirmed)
			_ace_params.gdscript_line_kept.connect(_ace_apply._on_gdscript_line_kept)
			_ace_params.back_requested.connect(_ace_apply._on_ace_params_back_requested)
			_ace_params_built = true
			_wire_params_to_live_debugger()
		return _ace_params
## True once the getter above has built and wired the parameters dialog. Set only by that getter.
var _ace_params_built: bool = false
## The Live Values debugger the plugin handed over, kept for the parameters dialog's expression
## picker until that dialog is built.
var _params_live_debugger: EditorDebuggerPlugin = null
## Registers the Inspector plugin that draws a selected function's fields. Handed over by the editor
## plugin (only it may add an Inspector plugin) and called on the first function selection, so the
## plugin's file loads then and not with the workspace.
var function_fields_door: Callable = Callable()
var _variable_dlg: RefCounted = null:
	get:
		if _variable_dlg == null:
			_variable_dlg = load("res://addons/eventsheet/editor/variable_dialog.gd").new()
			_variable_dlg.simple_mode_provider = func() -> bool: return _simple_mode
			_variable_dlg.init_dialog(self)
			# Feed the active sheet so the name field can flag host-member shadowing (live + blocking).
			_variable_dlg.set_sheet_provider(func() -> EventSheetResource: return _current_sheet)
			_variable_dlg.variable_confirmed.connect(_on_variable_dialog_confirmed)
			# A look's file read as a sheet: the window steps aside and the file opens in a tab.
			_variable_dlg.look_sheet_requested.connect(_on_look_sheet_requested)
			# Scope ▸ Global writes into the autoload the dialog's "Write into" picker named, through the
			# same writer the Add global variable dialog uses, rather than into this file.
			_variable_dlg.project_global_requested.connect(_on_variable_dialog_global_requested)
			# Sheet enums feed the variable dialog's one-click combo fill.
			_variable_dlg.set_enum_provider(func() -> Array:
				var sheet_enums: Array = []
				if _current_sheet != null:
					for row: Variant in _current_sheet.events:
						if row is EnumRow and (row as EnumRow).enabled:
							sheet_enums.append({"name": (row as EnumRow).enum_name, "members": (row as EnumRow).members})
				return sheet_enums)
		return _variable_dlg
## The behaviour library's editor half (dock/behaviour_library_flow.gd): adding a library pack and
## attaching it, Remove from project…, Tidy behaviours… and the Welcome's kits. Built on first use.
var _library_flow: RefCounted = null:
	get:
		if _library_flow == null:
			_library_flow = load("res://addons/eventsheet/editor/dock/behaviour_library_flow.gd").new()
			_library_flow.init(self)
		return _library_flow
var _new_addon_panel: RefCounted = null:  # Sheet ▸ New behaviour… and the settings of a behaviour or global (dock/new_addon_panel.gd)
	get:
		if _new_addon_panel == null:
			_new_addon_panel = load("res://addons/eventsheet/editor/dock/new_addon_panel.gd").new()
			_new_addon_panel.init(self)
		return _new_addon_panel
var _new_look_dialog: RefCounted = null  # Sheet ▸ New inspector look… (dock/new_look_dialog.gd)
var _new_resource_wizard: RefCounted = null:  # Sheet ▸ New Data Table… (dock/new_resource_wizard.gd)
	get:
		if _new_resource_wizard == null:
			_new_resource_wizard = load("res://addons/eventsheet/editor/dock/new_resource_wizard.gd").new()
			_new_resource_wizard.init(self)
		return _new_resource_wizard
var _import_sheet_wizard: RefCounted = null:  # Sheet ▸ Import event sheet… (dock/import_sheet_wizard.gd)
	get:
		if _import_sheet_wizard == null:
			_import_sheet_wizard = load("res://addons/eventsheet/editor/dock/import_sheet_wizard.gd").new()
			_import_sheet_wizard.init(self)
		return _import_sheet_wizard
var _inspector_designer_dialog: AcceptDialog = null  # Sheet ▸ Inspector Designer… (lazy; added to the dock on first open)
var _welcome: RefCounted = null:  # Tools ▸ Welcome… onboarding window (dock/welcome_window.gd)
	get:
		if _welcome == null:
			_welcome = load("res://addons/eventsheet/editor/dock/welcome_window.gd").new()
			_welcome.init(self)
		return _welcome
var _tour: RefCounted = null:  # Tools ▸ Start the Tour… first-time walkthrough (dock/tour_window.gd)
	get:
		if _tour == null:
			_tour = load("res://addons/eventsheet/editor/dock/tour_window.gd").new()
			_tour.init(self)
		return _tour
var _practice: RefCounted = null:  # Row menu > Write this event in GDScript... (dock/practice_window.gd)
	get:
		if _practice == null:
			_practice = load("res://addons/eventsheet/editor/dock/practice_window.gd").new()
			_practice.init(self)
		return _practice
var _panel_edit: RefCounted = null:  # The selected event's lines, editable in the GDScript panel (dock/panel_edit.gd)
	get:
		if _panel_edit == null:
			_panel_edit = load("res://addons/eventsheet/editor/dock/panel_edit.gd").new()
			_panel_edit.init(self)
		return _panel_edit
var _starter: RefCounted = null:  # New-from-template starters (dock/starter_templates.gd)
	get:
		if _starter == null:
			_starter = load("res://addons/eventsheet/editor/dock/starter_templates.gd").new()
			_starter.init(self)
		return _starter
var _comments: RefCounted = null:  # comment/with-node dialogs (dock/comment_and_scope_dialogs.gd)
	get:
		if _comments == null:
			_comments = load("res://addons/eventsheet/editor/dock/comment_and_scope_dialogs.gd").new()
			_comments.init(self)
		return _comments
var _struct_rows: RefCounted = null:  # enum/signal/match row editors (dock/struct_row_dialogs.gd)
	get:
		if _struct_rows == null:
			_struct_rows = load("res://addons/eventsheet/editor/dock/struct_row_dialogs.gd").new()
			_struct_rows.init(self)
		return _struct_rows
var _inline_params: RefCounted = null:  # double-click value / swatch / node-drop editors (dock/inline_param_editor.gd)
	get:
		if _inline_params == null:
			_inline_params = load("res://addons/eventsheet/editor/dock/inline_param_editor.gd").new()
			_inline_params.init(self)
		return _inline_params
var _colour_squares: RefCounted = null:  # the square leading a colour value: picker, preview, Copy As (dock/colour_square_editor.gd)
	get:
		if _colour_squares == null:
			_colour_squares = load("res://addons/eventsheet/editor/dock/colour_square_editor.gd").new()
			_colour_squares.init(self)
		return _colour_squares
var _doctor: RefCounted = null:  # Tools ▸ Project Doctor health-audit window (dock/project_doctor_panel.gd)
	get:
		if _doctor == null:
			_doctor = load("res://addons/eventsheet/editor/dock/project_doctor_panel.gd").new()
			_doctor.init(self)
		return _doctor
var _includes: RefCounted = null:  # Sheet ▸ Manage Includes… window (dock/include_manager.gd)
	get:
		if _includes == null:
			_includes = load("res://addons/eventsheet/editor/dock/include_manager.gd").new()
			_includes.init(self)
		return _includes
var _find_refs: RefCounted = null:  # Edit ▸ Find References… window (dock/find_references_panel.gd)
	get:
		if _find_refs == null:
			_find_refs = load("res://addons/eventsheet/editor/dock/find_references_panel.gd").new()
			_find_refs.init(self)
		return _find_refs
var _pick: RefCounted = null:  # "For Each" pick-filter dialog (dock/pick_filter_dialog.gd)
	get:
		if _pick == null:
			_pick = load("res://addons/eventsheet/editor/dock/pick_filter_dialog.gd").new()
			_pick.init(self)
		return _pick
var _compare: RefCounted = null:  # the one Compare dialog (dock/compare_condition_dialog.gd)
	get:
		if _compare == null:
			_compare = load("res://addons/eventsheet/editor/dock/compare_condition_dialog.gd").new()
			_compare.init(self)
			_compare.compare_confirmed.connect(_on_compare_confirmed)
		return _compare
var _ai: RefCounted = null:  # Edit ▸ Generate from Description… window (dock/ai_generate_window.gd)
	get:
		if _ai == null:
			_ai = load("res://addons/eventsheet/editor/dock/ai_generate_window.gd").new()
			_ai.init(self)
		return _ai
var _ask: RefCounted = null:  # View ▸ Ask… proposed-events window (dock/ask_window.gd)
	get:
		if _ask == null:
			_ask = load("res://addons/eventsheet/editor/dock/ask_window.gd").new()
			_ask.init(self)
		return _ask
var _sheet_type: RefCounted = null:  # Sheet ▸ Sheet Type… dialog shell (dock/sheet_type_dialog.gd)
	get:
		if _sheet_type == null:
			_sheet_type = load("res://addons/eventsheet/editor/dock/sheet_type_dialog.gd").new()
			_sheet_type.init(self)
		return _sheet_type
var _session: EventSheetSessionStore = EventSheetSessionStore.new()  # open-tabs restore across restarts (event_sheet_session_store.gd)
var _docs: RefCounted = null:  # Tools ▸ Documentation… / F1 / "What does this do?" (docs/doc_window.gd)
	get:
		if _docs == null:
			_docs = load("res://addons/eventsheet/editor/docs/doc_window.gd").new()
			_docs.init(self)
		return _docs
var _rename: RefCounted = null:  # variable rename engine + "Rename Everywhere" dialog (event_sheet_rename_refactor.gd)
	get:
		if _rename == null:
			_rename = load("res://addons/eventsheet/editor/event_sheet_rename_refactor.gd").new()
			_rename.init(self)
		return _rename
var _head_actions: RefCounted = null:  # the gestures on the sheet's head bands (dock/sheet_head_actions.gd)
	get:
		if _head_actions == null:
			_head_actions = load("res://addons/eventsheet/editor/dock/sheet_head_actions.gd").new()
			_head_actions.init(self)
		return _head_actions
var _variables: RefCounted = null:  # global/local/tree variable authoring + usage scan (dock/variables_manager.gd)
	get:
		if _variables == null:
			_variables = load("res://addons/eventsheet/editor/dock/variables_manager.gd").new()
			_variables.init(self)
		return _variables
var _multi_view: RefCounted = null:  # split-view subsystem: second pane over the same sheet (dock/multi_view_manager.gd)
	get:
		if _multi_view == null:
			_multi_view = load("res://addons/eventsheet/editor/dock/multi_view_manager.gd").new()
			_multi_view.init(self)
		return _multi_view
var _command_palette: RefCounted = null:  # Ctrl+P command palette: list + fuzzy filter + popup shell (dock/command_palette.gd)
	get:
		if _command_palette == null:
			_command_palette = load("res://addons/eventsheet/editor/dock/command_palette.gd").new()
			_command_palette.init(self)
		return _command_palette
var _sheet_diff: RefCounted = null:  # "What Changed Since Save" - rows a save would touch (dock/sheet_diff.gd)
	get:
		if _sheet_diff == null:
			_sheet_diff = load("res://addons/eventsheet/editor/dock/sheet_diff.gd").new()
			_sheet_diff.init(self)
		return _sheet_diff
var _variable_grouping: RefCounted = null:  # drag-onto-variable folders + rename popup (dock/variable_grouping.gd)
	get:
		if _variable_grouping == null:
			_variable_grouping = load("res://addons/eventsheet/editor/dock/variable_grouping.gd").new()
			_variable_grouping.init(self)
		return _variable_grouping
var _menu_bar: EventSheetMenuBar = EventSheetMenuBar.new()  # top toolbar + the one cascading Menu (Sheet/Add/Edit/View/Tools) + quick-add (dock/menu_bar.gd)
var _run_controls: EventSheetRunControls = EventSheetRunControls.new()  # Run Scene / Debug scene / profiler / host + client, routed to the editor's own run commands (dock/run_controls.gd)
var _beginner_toolbar: EventSheetBeginnerToolbar = EventSheetBeginnerToolbar.new()  # The eight Add gestures as buttons above the canvas, on in Simple mode (dock/beginner_toolbar.gd)
var _optimiser: RefCounted = null:  # the performance findings' fixes, as ordinary undoable row edits (dock/optimiser.gd)
	get:
		if _optimiser == null:
			_optimiser = load("res://addons/eventsheet/editor/dock/optimiser.gd").new()
			_optimiser.init(self)
		return _optimiser
## The Start page. Loaded BY PATH on first open: it names the Manual's tutorials, and the dock is
## constructed at every editor boot - naming it here would pull the whole help corpus into that boot.
var _start_page: RefCounted = null
var _context_menus: EventSheetContextMenus = EventSheetContextMenus.new()  # right-click context menus: condition/action/row/variable/empty-space build + per-click configure (dock/context_menus.gd)
var _external_watcher: EventSheetExternalWatcher = EventSheetExternalWatcher.new()  # GDScript-backed sheet file-watch + reload-on-disk-change dialog (dock/external_watcher.gd)
var _sheet_io: EventSheetSheetIO = EventSheetSheetIO.new()  # sheet FILE-IO: open-from-disk + every write-back path (Save/Save As/Export/Save-as-.gd) (dock/sheet_io.gd)
var _path_follower: RefCounted = null  # follows a renamed or deleted file (dock/path_follower.gd)
var _tab_state: EventSheetTabState = EventSheetTabState.new()  # what an open tab keeps while another is on screen: its reading, undo log, vocabulary and compiled output, and the stamp each is held against (dock/tab_state.gd)
var _live_edit_bar: EventSheetLiveEditBar = EventSheetLiveEditBar.new()  # ⟳ Apply to running game on the status strip (dock/live_edit_bar.gd)
var _shared_sheets: RefCounted = null:  # New shared sheet… + Include sheet… (dock/shared_sheet_dialogs.gd)
	get:
		if _shared_sheets == null:
			_shared_sheets = load("res://addons/eventsheet/editor/dock/shared_sheet_dialogs.gd").new()
			_shared_sheets.init(self)
		return _shared_sheets
var _ui_builder: EventSheetDockUIBuilder = EventSheetDockUIBuilder.new()
var _input_dispatch: EventSheetDockInputDispatch = EventSheetDockInputDispatch.new()
var _code_panel_glue: EventSheetCodePanelGlue = EventSheetCodePanelGlue.new()
var _providers_glue: EventSheetProviderRegistryGlue = EventSheetProviderRegistryGlue.new()  # dock/provider_registry_glue.gd
var _sheet_type_glue: EventSheetTypeGlue = EventSheetTypeGlue.new()  # dock/sheet_type_glue.gd
var _queries: EventSheetDockQueries = EventSheetDockQueries.new()  # dock/sheet_queries.gd
var _add_rows: RefCounted = null:
	get:
		if _add_rows == null:
			_add_rows = load("res://addons/eventsheet/editor/dock/add_row_requests.gd").new()
			_add_rows.init(self)
		return _add_rows
var _extract_ops: RefCounted = null:  # extract-to-function / extract-to-include (dock/extract_ops.gd)  # dock/add_row_requests.gd  # code/provenance + open-sheets panel behavior (dock/code_panel_glue.gd)  # menu/shortcut routing (dock/dock_input_dispatch.gd)  # UI construction pass (dock/dock_ui_builder.gd)
	get:
		if _extract_ops == null:
			_extract_ops = load("res://addons/eventsheet/editor/dock/extract_ops.gd").new()
			_extract_ops.init(self)
		return _extract_ops
var _ace_apply: RefCounted = null:  # ACE application (condition/action/trigger baking + insert) + row/ACE drag-drop reorder (dock/ace_apply.gd)
	get:
		if _ace_apply == null:
			_ace_apply = load("res://addons/eventsheet/editor/dock/ace_apply.gd").new()
			_ace_apply.init(self)
		return _ace_apply
var _picker_gate_fixes: RefCounted = null:  # the picker's greyed-entry fixes: add the missing node, switch Tool on, open Sheet Type (dock/picker_gate_fixes.gd)
	get:
		if _picker_gate_fixes == null:
			_picker_gate_fixes = load("res://addons/eventsheet/editor/dock/picker_gate_fixes.gd").new()
			_picker_gate_fixes.init(self)
		return _picker_gate_fixes
var _editor_tool_bar: EventSheetEditorToolBar = EventSheetEditorToolBar.new()  # Run now / Reload / Output / Enable plugin on a tool sheet's Include bar (dock/editor_tool_bar.gd)
var _pending_built_here: Dictionary = {}  # A recorded "show the events behind this" waiting for its file to finish opening
var _this_editor_bar: EventSheetThisEditorBar = EventSheetThisEditorBar.new()  # Enabled / Reload / Output / plugin.cfg + the read-only guard on a sheet that is part of the running editor (dock/this_editor_bar.gd)
var _row_edit_ops: RefCounted = null:  # context-menu row/ACE edit ops: enable/disable, delete, indent/outdent, else, insert, bulk-selection, invert/OR-AND (dock/row_edit_ops.gd)
	get:
		if _row_edit_ops == null:
			_row_edit_ops = load("res://addons/eventsheet/editor/dock/row_edit_ops.gd").new()
			_row_edit_ops.init(self)
		return _row_edit_ops
var _preview_glue: EventSheetPreviewGlue = EventSheetPreviewGlue.new()  # .gd-preview banner + "Edit Events" unlock + Open-in-Godot script-editor glue + lift-report window (dock/preview_glue.gd)
var _author_actions: RefCounted = null:  # author quick-actions: quick-add match+apply + Run Scene + Save/Insert row snippets (dock/author_actions.gd)
	get:
		if _author_actions == null:
			_author_actions = load("res://addons/eventsheet/editor/dock/author_actions.gd").new()
			_author_actions.init(self)
		return _author_actions
var _verb_properties: RefCounted = null:  # a published verb's header click: the ACE properties popup (kind, category, inputs, inserts) (dock/verb_properties_popup.gd)
	get:
		if _verb_properties == null:
			_verb_properties = load("res://addons/eventsheet/editor/dock/verb_properties_popup.gd").new()
			_verb_properties.init(self)
		return _verb_properties
var _hierarchy_edits: RefCounted = null:  # What the flags chip on an Add child row writes (dock/hierarchy_edits.gd)
	get:
		if _hierarchy_edits == null:
			_hierarchy_edits = load("res://addons/eventsheet/editor/dock/hierarchy_edits.gd").new()
			_hierarchy_edits.init(self)
		return _hierarchy_edits
var _global_variables: RefCounted = null:  # Add ▸ Global variable…: one value the project shares, written into an autoload (dock/global_variable_window.gd)
	get:
		if _global_variables == null:
			_global_variables = load("res://addons/eventsheet/editor/dock/global_variable_window.gd").new()
			_global_variables.init(self)
		return _global_variables
var _find_results: EventSheetFindResultsBar = EventSheetFindResultsBar.new()  # Find all references: the results bar under the sheet, grouped by sheet with event numbers (dock/find_results_bar.gd)
var _function_inspector: RefCounted = null  # the selected function as Godot's Inspector edits it, kept alive while the Inspector shows it (dock/function_inspector.gd)
var _moment_segment: EventSheetMomentSegment = null  # the strip's contextual Moment segment, assigned by the toolbar build (dock/toolbar_moment_segment.gd)
var _objects_panel: EventSheetObjectsPanel = null  # left-rail Objects section: every object the open file uses (editor/objects_panel.gd)
var _ghost_row: RefCounted = null:  # zero-dialog add: E/C/A open a type-a-sentence popup at the selected row (dock/ghost_row.gd)
	get:
		if _ghost_row == null:
			_ghost_row = load("res://addons/eventsheet/editor/dock/ghost_row.gd").new()
			_ghost_row.init(self)
		return _ghost_row
var _idea_strip: RefCounted = null:  # the help strip names the selected row's idea in GDScript, and says a typed line once (dock/idea_strip.gd)
	get:
		if _idea_strip == null:
			_idea_strip = load("res://addons/eventsheet/editor/dock/idea_strip.gd").new()
			_idea_strip.init(self)
		return _idea_strip
var _navigate: RefCounted = null:  # Ctrl+Click go-to-definition: addon verbs open their behaviour as a sheet (dock/navigate.gd)
	get:
		if _navigate == null:
			_navigate = load(NAVIGATE_PATH).new()
			_navigate.init(self)
		return _navigate
var _export_pack: RefCounted = null:  # Sheet ▸ Export Addon Pack: writes eventsheet_addons/<class>/ (.tres + .gd + README, bundles includes) (dock/export_pack.gd)
	get:
		if _export_pack == null:
			_export_pack = load("res://addons/eventsheet/editor/dock/export_pack.gd").new()
			_export_pack.init(self)
		return _export_pack
var _save_studio: RefCounted = null:  # Tools ▸ Save Studio: what gets saved + format preview + slot browser/export (dock/save_studio.gd)
	get:
		if _save_studio == null:
			_save_studio = load("res://addons/eventsheet/editor/dock/save_studio.gd").new()
			_save_studio.init(self)
		return _save_studio
## Tools ▸ Lift Workbench (dock/lift_workbench.gd). Null until somebody asks for it: a developer tool
## nobody opens should not cost a window, and loading it by path keeps it off the boot path.
var _lift_workbench: RefCounted = null
## Command palette ▸ Split Scene Into Chunks / Merge Chunks (chunk_tools_dialog.gd). Null until
## somebody asks: a workspace that never streams a world should not cost a window, and loading it
## by path keeps it off the boot path.
var _chunk_tools_dialog: RefCounted = null
## Command palette ▸ Export Mod Template (mod_template_dialog.gd). Null until somebody asks: a
## project that never ships mod support should not cost a window, and loading it by path keeps it
## off the boot path.
var _mod_template_dialog: RefCounted = null
var _translation_studio: RefCounted = null:  # Tools ▸ Translation Studio: find, fill, check and turn on a game's languages (dock/translation_studio.gd)
	get:
		if _translation_studio == null:
			_translation_studio = load("res://addons/eventsheet/editor/dock/translation_studio.gd").new()
			_translation_studio.init(self)
		return _translation_studio
var _function_dialog_glue: RefCounted = null:  # Add ▾ ▸ Function… dialog wiring + apply-to-sheet (dock/function_dialog_glue.gd)
	get:
		if _function_dialog_glue == null:
			_function_dialog_glue = load("res://addons/eventsheet/editor/dock/function_dialog_glue.gd").new()
			_function_dialog_glue.init(self)
		return _function_dialog_glue
var _theme_manager: EventSheetThemeManager = EventSheetThemeManager.new()  # editor theme: load/apply/pick style + theme file dialog + theme editor + live-reload binding to the active .tres (dock/theme_manager.gd)
var _find_bar_glue: RefCounted = null:  # Ctrl+F find bar + Replace-All across the sheet + _replace_in_rows recursion (dock/find_bar.gd)
	get:
		if _find_bar_glue == null:
			_find_bar_glue = load("res://addons/eventsheet/editor/dock/find_bar.gd").new()
			_find_bar_glue.init(self)
		return _find_bar_glue
var _clipboard_glue: RefCounted = null:  # copy/paste: internal clipboard + portable snippets + raw-GDScript paste (owns _clipboard state) (dock/clipboard.gd)
	get:
		if _clipboard_glue == null:
			_clipboard_glue = load("res://addons/eventsheet/editor/dock/clipboard.gd").new()
			_clipboard_glue.init(self)
		return _clipboard_glue
var _messages: RefCounted = null:  # Make it a message… (the @rpc words) + the Send dialog whose To dropdown picks the Send ACE (dock/message_dialog.gd)
	get:
		if _messages == null:
			_messages = load("res://addons/eventsheet/editor/dock/message_dialog.gd").new()
			_messages.init(self)
			_messages.send_confirmed.connect(_ace_apply._on_send_message_confirmed)
		return _messages
var _quick_prompts: RefCounted = null:  # one-field prompt popups: Extract-to-Function name + Conditional Breakpoint + Group editor (dock/quick_prompt_dialogs.gd)
	get:
		if _quick_prompts == null:
			_quick_prompts = load("res://addons/eventsheet/editor/dock/quick_prompt_dialogs.gd").new()
			_quick_prompts.init(self)
		return _quick_prompts
var _variable_gestures: RefCounted = null:  # a variable's strip doors, Look / Group submenus, group by prefix, the end line, Inspector button (dock/variable_gestures.gd)
	get:
		if _variable_gestures == null:
			_variable_gestures = load("res://addons/eventsheet/editor/dock/variable_gestures.gd").new()
			_variable_gestures.init(self)
		return _variable_gestures
var _custom_block_dialog: RefCounted = null:  # Custom Block API: schema-driven add/edit dialog for registered kinds (dock/custom_block_dialog.gd)
	get:
		if _custom_block_dialog == null:
			_custom_block_dialog = load("res://addons/eventsheet/editor/dock/custom_block_dialog.gd").new()
			_custom_block_dialog.init(self)
		return _custom_block_dialog
var _raw_call_namer: RefCounted = null:  # Sheet ▸ Name Raw Calls: binds raw one-call code rows to existing vocabulary, byte-gated (dock/raw_call_namer.gd)
	get:
		if _raw_call_namer == null:
			_raw_call_namer = load("res://addons/eventsheet/editor/dock/raw_call_namer.gd").new()
			_raw_call_namer.init(self)
		return _raw_call_namer
var _variable_retype_dialog: RefCounted = null:  # variable ▸ Change Type Everywhere…: preview + one-undo-step retype (dock/variable_retype_dialog.gd)
	get:
		if _variable_retype_dialog == null:
			_variable_retype_dialog = load("res://addons/eventsheet/editor/dock/variable_retype_dialog.gd").new()
			_variable_retype_dialog.init(self)
		return _variable_retype_dialog
var _pattern_adopt_dialog: RefCounted = null:  # row ▸ Adopt behavior…: preview-first swap of a hand-written pattern for the shipped one (dock/pattern_adopt_dialog.gd)
	get:
		if _pattern_adopt_dialog == null:
			_pattern_adopt_dialog = load("res://addons/eventsheet/editor/dock/pattern_adopt_dialog.gd").new()
			_pattern_adopt_dialog.init(self)
		return _pattern_adopt_dialog
var _keep_as_code_dialog: RefCounted = null:  # the gone-verb strip's second door: the row held as the verbatim block, receipt and byte gate first (dock/keep_as_code_dialog.gd)
	get:
		if _keep_as_code_dialog == null:
			_keep_as_code_dialog = load("res://addons/eventsheet/editor/dock/keep_as_code_dialog.gd").new()
			_keep_as_code_dialog.init(self)
		return _keep_as_code_dialog
var _rename_receipt: RefCounted = null:  # Rename on a function's or variable's row, and the outside-rename door: every row and file listed before anything moves (dock/rename_receipt.gd)
	get:
		if _rename_receipt == null:
			_rename_receipt = load("res://addons/eventsheet/editor/dock/rename_receipt.gd").new()
			_rename_receipt.init(self)
		return _rename_receipt
var _migrate_dialog: RefCounted = null:  # the head band's migration count: the receipt for every row with a newer spelling, and the one place Apply exists (dock/migrate_dialog.gd)
	get:
		if _migrate_dialog == null:
			_migrate_dialog = load("res://addons/eventsheet/editor/dock/migrate_dialog.gd").new()
			_migrate_dialog.init(self)
		return _migrate_dialog
var _remint_receipt: RefCounted = null:  # the Doctor's Re-mint chip: the two names shown before either of them moves (dock/remint_receipt.gd)
	get:
		if _remint_receipt == null:
			_remint_receipt = load("res://addons/eventsheet/editor/dock/remint_receipt.gd").new()
			_remint_receipt.init(self)
		return _remint_receipt
var _grid_csv_dialog: RefCounted = null:  # variable ▸ Export/Import Grid …CSV: the data-asset grid round trip (dock/grid_csv_dialog.gd)
	get:
		if _grid_csv_dialog == null:
			_grid_csv_dialog = load("res://addons/eventsheet/editor/dock/grid_csv_dialog.gd").new()
			_grid_csv_dialog.init(self)
		return _grid_csv_dialog
var _paste_special_dialog: RefCounted = null:  # row ▸ More ▸ Paste Special…: snippet paste, retargeted (dock/paste_special_dialog.gd)
	get:
		if _paste_special_dialog == null:
			_paste_special_dialog = load("res://addons/eventsheet/editor/dock/paste_special_dialog.gd").new()
			_paste_special_dialog.init(self)
		return _paste_special_dialog
var _translation_key_dialog: RefCounted = null:  # the offer after editing a globe-marked value: rename the key in every catalog (dock/translation_key_dialog.gd)
	get:
		if _translation_key_dialog == null:
			_translation_key_dialog = load("res://addons/eventsheet/editor/dock/translation_key_dialog.gd").new()
			_translation_key_dialog.init(self)
		return _translation_key_dialog
var _condition_context_menu: PopupMenu = null
var _action_context_menu: PopupMenu = null
var _row_context_menu: PopupMenu = null
var _row_insert_submenu: PopupMenu = null
var _row_more_submenu: PopupMenu = null
var _variable_context_menu: PopupMenu = null
var _empty_space_context_menu: PopupMenu = null
var _new_function_submenu: PopupMenu = null
## The Add ▸ Variable submenu (Global / Local / Instance), on the canvas menu.
var _add_variable_submenu: PopupMenu = null
## The variable row's Keep in step ▸ submenu, filled from the scene every time it opens.
var _variable_sync_submenu: PopupMenu = null
var _group_runs_on_submenu: PopupMenu = null
var _context_row: EventRowData = null
var _context_hit: Dictionary = {}
## Simple mode (progressive disclosure for artist-first / first-time users): trims the
## right-click menus to the everyday authoring verbs and hides the advanced/code-leaning
## entries (GDScript blocks, sub-conditions, pick filters, match, signals/enums). Persisted
## per-project in editor metadata. Starts OFF here, but a project's FIRST run flips it on
## (welcome_window.show_if_first_run) - the toolbar pill makes Expert one visible click away.
var _simple_mode: bool = false
# The surface Simple Mode gates live: the Add menu's code item disables while Simple Mode is on
# (set by menu_bar.gd at build). Simple Mode no longer touches the toolbar strip at all - the strip
# rests by itself, and the audience flag reads and flips from View ▸ Simple Mode and Tools ▸ Settings.
# The Add Code button is kept as a reference for anything that wants to address it by name.
var _add_code_button: Button = null
var _add_menu_popup: PopupMenu = null
# Fades informational status messages to muted after a few seconds (errors never fade).
var _status_fade_tween: Tween = null
var _view_popup: PopupMenu = null
## View ▸ Preview In Language (the GAME's locales, never the editor's own) - rebuilt each open so a
## language column a translator just added is pickable without reopening the workspace.
var _preview_language_menu: PopupMenu = null
# Command palette (Ctrl+P): keyboard-first access to every dock action - list + fuzzy filter +
# popup shell live on _command_palette (dock/command_palette.gd); the action targets stay here.


func _init() -> void:
	if not _undo_redo_adapter.has_manager():
		_undo_redo_adapter.set_manager(UndoRedo.new())
	# Wire the file-IO helper's back-reference up front (init() only stores _dock - nothing
	# tree-bound), so a delegate like _load_sheet_from_path works even when a test calls it on a
	# fresh .new() editor BEFORE _ready/setup run the rest of the lazy init cluster. The helper's
	# _dock.setup() then triggers _ui_builder.ensure_editor_dialogs_initialized() exactly as the inline body did.
	_sheet_io.init(self)
	_external_watcher.init(self)
	# What each open tab keeps while another is on screen (its reading, its scroll and selection,
	# its edit log, its compiled output) and the stamp that says whether any of it is still true.
	# Init-only like the helpers around it, so a test can switch tabs on a fresh .new() editor.
	_tab_state.init(self)
	# Same reason as _sheet_io: a test may apply an ACE (or exercise drag-drop) on a fresh .new()
	# editor before _ready. init() only stores _dock, so wiring it here (and again in the cluster) is safe.
	# The helpers a click reaches and the first paint does not (the row ops, the ACE apply, the
	# dialogs and studios) are not wired here: each is built and wired by its own getter the first
	# time anything asks for it, which is also what a test on a fresh .new() editor gets.
	_ui_builder.init(self)
	_input_dispatch.init(self)
	_code_panel_glue.init(self)
	_providers_glue.init(self)
	_sheet_type_glue.init(self)
	_queries.init(self)
	# The workspace announces itself where the public extension API (addons/eventsheet/api/
	# eventsheets.gd) reads it, and the region fold commands register on the list the API keeps as
	# living proof the extension point works - delete these lines and only extensions lose their
	# entries. Both are written through the API's storage file rather than through the API: naming
	# the API here would compile everything it names into the first open of a sheet.
	DOCK_REGISTRY.register_dock(self)
	# The blend-mode strip registers through the same public seam a pack's own field would (the
	# param-editor registry EventSheets.register_param_editor writes), rather than through the
	# dialog's private hint table: a parameter whose words nobody can picture is exactly the case
	# that seam exists for, and using it here is what keeps it working.
	load(BLEND_MODE_FIELD_PATH).ensure_registered()
	_register_godot_palette_commands()
	DOCK_REGISTRY.register_palette_command("Collapse All Regions", func() -> void: _viewport.set_region_folds(true))
	DOCK_REGISTRY.register_palette_command("Expand All Regions", func() -> void: _viewport.set_region_folds(false))
	# The global "don't offer tips" switch for the once-per-session rescue offers (the profiler on
	# the first stutter, Ask-why on the first silent trigger - see EventSheetRescueTips).
	DOCK_REGISTRY.register_palette_command("Toggle Rescue Tips", func() -> void:
		var tips: Script = load(RESCUE_TIPS_PATH)
		tips.set_offers_enabled(not tips.offers_enabled())
		_set_status("Rescue tips on - one quiet offer per moment, per session."
			if tips.offers_enabled() else "Rescue tips off - nothing will be offered."))
	DOCK_REGISTRY.register_palette_command("Collapse Everything (regions + groups)", func() -> void: _viewport.set_region_folds(true, true))
	DOCK_REGISTRY.register_palette_command("Expand Everything", func() -> void: _viewport.set_region_folds(false, true))
	DOCK_REGISTRY.register_palette_command("Collapse All", func() -> void: _viewport.collapse_all())
	DOCK_REGISTRY.register_palette_command("Expand All", func() -> void: _viewport.expand_all())
	DOCK_REGISTRY.register_palette_command("Expand To Level 1", func() -> void: _viewport.expand_to_level(1))
	DOCK_REGISTRY.register_palette_command("Expand To Level 2", func() -> void: _viewport.expand_to_level(2))
	DOCK_REGISTRY.register_palette_command("Expand To Level 3", func() -> void: _viewport.expand_to_level(3))
	DOCK_REGISTRY.register_palette_command("Save Studio", func() -> void: _save_studio.open())
	DOCK_REGISTRY.register_palette_command("Translation Studio", func() -> void: _translation_studio.open(), "Translation")
	# The two chunk tools the Streamer packs ship with. They live on the palette rather than in a
	# menu because they are a world-building errand somebody runs twice in a project's life, and the
	# palette is where this editor already keeps those - the same door the guide tells a reader about.
	DOCK_REGISTRY.register_palette_command("Split Scene Into Chunks", func() -> void: _open_chunk_tools(true), "Streaming")
	DOCK_REGISTRY.register_palette_command("Merge Chunks", func() -> void: _open_chunk_tools(false), "Streaming")
	# The starter folder the Mods pack's guide tells a game to hand its modders. Same reasoning as
	# the two above: an errand run once per project, on the door this editor already keeps those on.
	DOCK_REGISTRY.register_palette_command("Export Mod Template", func() -> void: _open_mod_template(), "Mods")
	_editor_tool_bar.init(self)
	_this_editor_bar.init(self)
	# Preview-glue helper MUST be wired before _ui_builder.build_ui(): _ui_builder.build_ui calls
	# _preview_glue.build_preview_banner(), which assigns _preview_banner/_preview_label back on the dock.
	_preview_glue.init(self)
	# All three are reached from _ui_builder.build_ui() (the View items, the Preview buttons
	# and the beginner strip), so their back-references have to be wired before it. init() only
	# stores _dock; nothing here builds or scans anything.
	_run_controls.init(self)
	_beginner_toolbar.init(self)
	_find_results.init(self)
	# Same rule as _preview_glue: _ui_builder.build_ui() calls _open_progress.build_hairline() and build_link(), so the back-reference
	# has to be wired before it (init() only stores _dock - nothing tree-bound).
	_open_progress.init(self)
	# Theme-manager MUST be wired before _ui_builder.build_ui() too: _ui_builder.build_ui() calls
	# _theme_manager.build_theme_file_dialog() (via the dock delegate). init() only stores _dock.
	_theme_manager.init(self)
	# "What does this do?" rides the shipped row-menu extension seam: the context-menu builder appends every
	# registered item whose filter accepts the clicked row. The reference panel is a caller of the public
	# extension point, not a new hard-wired menu const, so the seam stays dogfooded. The filter
	# keeps the entry off a comment or an empty group - a row that names no verb has nothing to
	# explain, and an entry that opens a blank page is worse than no entry.
	DOCK_REGISTRY.register_row_menu_item("What does this do?",
		func(resource: Resource) -> bool:
			return bool(load(DOC_EXPLAIN_PATH).can_explain(resource)),
		func(resource: Resource) -> void:
			explain_row(resource))
	_ui_builder.build_ui()
	_menu_bar.relabel_words()

var _editor_dialogs_initialized: bool = false



func _ready() -> void:
	# The plugin's translation domain covers the whole dock subtree (windows and dialogs parent
	# here, so they inherit it): every Control string auto-translates when a non-English language
	# is picked, and stays English (the source text) by default. See editor/l10n.gd.
	EventSheetL10n.apply_to(self)
	# Drop-in translations reload live: dropping/editing/removing a CSV (or .translation) in a
	# scan folder re-reads the catalogs on the editor's next filesystem scan and re-translates
	# the open UI - no restart, and a newly dropped locale is immediately pickable.
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var filesystem: Object = Engine.get_singleton("EditorInterface").call("get_resource_filesystem")
		if filesystem != null and filesystem.has_signal("filesystem_changed") \
				and not filesystem.is_connected("filesystem_changed", _on_translations_maybe_changed):
			filesystem.connect("filesystem_changed", _on_translations_maybe_changed)
		# A rename, move or delete in the FileSystem dock reaches the known-sheets record first, and the
		# record tells the open tabs; a change made outside Godot lands after the rescan, and an open tab
		# whose file is gone is treated as deleted (a walk over the open tabs only).
		load("res://addons/eventforge/known_sheets.gd").set_path_listener(follow_file_event)
		# The two scripts that follow a file are only loaded when the first file moves, which is a frame the
		# user is waiting on; asking the engine for them now reads and compiles them on a worker thread, so
		# that first move finds them ready.
		ResourceLoader.load_threaded_request(PATH_FOLLOWER_PATH)
		ResourceLoader.load_threaded_request(PATH_REFERENCES_PATH)
		# What the first open of a sheet reaches for: the jump history it records the sheet it leaves in, and
		# the comment rows' dialogs, doors and selection bar. Each used to be compiled inside that open, so
		# they are asked for here the same way.
		for first_open_path: String in FIRST_OPEN_PATHS:
			ResourceLoader.load_threaded_request(first_open_path)
		# What a search that finds nothing shows takes seconds to read (the behaviour library's list, the guides'
		# recipes), so it is read on worker threads once the workspace has settled.
		# A method of the dock and not a lambda: the timer outlives the dock, and the connection goes with it.
		if is_inside_tree():
			get_tree().create_timer(LIBRARY_WARM_DELAY).timeout.connect(_warm_search_reads)
		# The scene index is read again off the main thread after a filesystem change; when what arrives
		# answers differently, the names that were built from the one before it are built again.
		EventSheetViewportRowBuilder.set_scene_index_changed(_on_scene_index_changed)
		EventSheetSceneConnections.set_index_changed(_on_scene_index_changed)
		if filesystem != null and filesystem.has_signal("filesystem_changed") \
				and not filesystem.is_connected("filesystem_changed", follow_file_event.bind("missing")):
			filesystem.connect("filesystem_changed", follow_file_event.bind("missing"))
	# Project Settings is the OTHER way the facts behind a row change: adding an input action there
	# never touches the filesystem scan, so without this the Object bar kept naming yesterday's
	# actions until a restart.
	if Engine.is_editor_hint() and ProjectSettings.has_signal("settings_changed") \
			and not ProjectSettings.is_connected("settings_changed", _on_project_settings_changed):
		ProjectSettings.connect("settings_changed", _on_project_settings_changed)
	# The Scene dock's selection is the other half of the two-way link, and following it needs the
	# editor's own EditorSelection - which only exists in the editor.
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		_ensure_scene_link().init_selection(EditorInterface.get_selection())
	# "Who else wears this material" is a question about every scene in the project, so it is scanned
	# a slice per frame and a head band asked before it finishes says "counting…". What a band says
	# is worked out while its rows are BUILT, so the scan finishing has to reach back here or the
	# first sheet of a session goes on counting for as long as it is open.
	EventSheetProjectShareIndex.when_counted(_on_shared_resources_counted)
	# The Add picker's first click of a session used to pay for a pile of answers that had nothing
	# to do with what was clicked. They are asked here instead, a few milliseconds per idle frame,
	# and the warm schedules nothing at all outside the editor.
	EventSheetPickerWarmup.set_hold(func() -> bool:
		return _sheet_io != null and _sheet_io.get("_open_job") != null)
	EventSheetPickerWarmup.request()
	_ui_builder.build_ui()
	_ui_builder.ensure_editor_dialogs_initialized()
	_refresh_ace_registry()
	# Restore last session's tabs FIRST (editor only; headless tests drive setup() directly). Only fall
	# back to a blank starting sheet when nothing came back - otherwise an untitled sheet stacks on top
	# of the user's real tabs. The plugin ALSO calls setup() right after add_child() (which already ran
	# this _ready), so the setup() below is a no-op once tabs exist - see setup()'s guard. This is what
	# stopped the "two untitled sheets on open" (one from _ready + one from the plugin's setup()).
	if Engine.is_editor_hint() and is_inside_tree():
		_restore_session()
	if _open_tabs.is_empty():
		if _current_sheet == null:
			_current_sheet = _build_blank_sheet()
			_viewport.set_debug_overlay_states({})
		setup(_current_sheet)
	# The MCP live link: deferred, so the workspace's first paint does not wait for a listener.
	if Engine.is_editor_hint() and is_inside_tree():
		_sync_mcp_live_link.call_deferred()


## The project's scene index arrived from a re-read and says something the one it replaced did not (a
## scene added, removed, or given another script): everything worked out from the old answer is dropped
## and the tab names are read again. A rename or move does not come here - the index followed it in place.
func _on_scene_index_changed() -> void:
	_on_translations_maybe_changed()
	_refresh_tab_bar()
	_refresh_title_strip()
	# Rows built while the first read of the scenes was still going were built without its answer.
	if _viewport != null:
		_viewport.rebuild_after_scene_read()
		_viewport.rebuild_if_scenes_changed()


## Editor filesystem ping: cheap fingerprint check inside; only a REAL translation-folder
## change reloads catalogs and re-translates the live UI (and redraws the canvas-drawn strings).
func _on_translations_maybe_changed() -> void:
	if _viewport != null:
		_viewport.rebuild_if_scenes_changed.call_deferred()
	if _tab_state != null and _tab_state.registry_needs_rebuild():
		_refresh_ace_registry()
	# The object facts, the signal fan-out and the thumbnails are all reads of files that
	# just changed, so they are dropped here rather than kept for a session that has outlived them.
	# Each rebuilds lazily on the next question, which costs one scan and never a wrong answer.
	EventSheetObjectFacts.clear_cache()
	EventSheetSignalFanout.clear_cache()
	EventSheetObjectThumbnails.clear_cache()
	# The picker's row icons are the same kind of read - a res:// path resolved to a texture - so an
	# icon dropped in, replaced or removed is picked up on the next open rather than after a restart.
	# A picker never loaded this session has no cache to drop, and loading it here would compile it.
	_clear_if_loaded(ACE_PICKER_PATH, "clear_icon_cache")
	# And the warm asks for them again during idle, rather than leaving the next open to pay for
	# everything this ping just dropped.
	EventSheetPickerWarmup.rearm()
	# The behaviour-pack index is the same kind of read - the heads of every pack file - so it is
	# dropped with them; a pack dropped into the project appears on the next row that asks.
	EventSheetViewportReadingRows.clear_pack_index()
	EventSheetEditorToolCensus.clear_cache()
	# The lifted-sheet memory stamps the code that lifts (the lifter, the compiler, the packs) once per
	# session; a pack provider edited and saved mid-session is new code, so the stamp is taken again.
	_clear_if_loaded("res://addons/eventforge/importer/lift_cache.gd", "forget_code_stamp")
	# The project-wide scene index (which .tscn a script is the ROOT of) is what names an object on a
	# row, a sheet title and a thumbnail, and it was built ONCE per session: a scene saved, added or
	# re-pointed mid-session went on reading as the object it used to be until a restart.
	EventSheetViewportRowBuilder.refresh_scene_script_index()
	# A shared sheet's head names who includes it, and an included sheet's variables come off its
	# file: both are file reads, dropped here so a saved includer shows on the next rebuild.
	load("res://addons/eventsheet/editor/interaction/native_head_marks.gd").forget_includers()
	# The Input Map is read out of project.godot as TEXT, so an action added in Project Settings (or
	# by another tool writing the file) only lands here when the read is dropped. The editor rescans
	# on both, so this hook covers the settings change as well as the file one.
	EventSheetInputMapFacts.clear_cache()
	# And what the SCENE says about lighting: which lights it holds (the head's `lit by`
	# bands and the picker's shelf), which environment file it shares, and - the one that matters
	# most - what class each node reference is, because that is the gate the lift asks before it
	# claims `$Torch.energy = 1.2` as a light row. Kept for the session, a light added to the scene
	# was invisible and a deleted one went on being claimed until the editor restarted.
	EventSheetSceneLights.clear_cache()
	# And what the mistake checks hold about the project: which groups exist and which scene runs
	# which script. A group added to a scene a second ago must stop being "a group nothing is in".
	_clear_if_loaded(MISTAKE_FINDINGS_PATH, "clear_cache")
	EventSheetSceneLightingFacts.clear_cache()
	# And what it says about COLLISION: the layer census and the group memberships are answers about
	# every scene in the project, so a mask edited in the Inspector a second ago has to reach the head
	# band and the amber state rather than be answered from the numbers before it.
	EventSheetSceneCollisionFacts.clear_cache()
	# And the PARSE those two are derived from. Every scene reader in the plugin walks one shared node
	# list per file, held for as long as the file is unchanged - so dropping the derived answers above
	# without dropping the parse under them would re-derive yesterday's nodes. This clear takes the
	# file stamps with it, which is what makes every by-file reader re-stat rather than trust a saved
	# identity from before the change.
	EventSheetSceneConnections.files_changed()
	# And the listing of the project's own scripts, which every health check and the share index walk
	# (held by the walker and by the Doctor, so there is nothing to drop until something has loaded them).
	_clear_if_loaded(PROJECT_FILES_PATH, "clear")
	_clear_if_loaded(PROJECT_DOCTOR_PATH, "clear_project_scripts")
	# And the tokens those scripts already hold, which the next `{uid}` mint draws against. A file
	# that arrived from a pull holds tokens this session never minted, and a mint that answered from
	# the listing taken before it would be drawing against a project that no longer exists.
	_clear_if_loaded(LOCAL_TOKENS_PATH, "clear_index")
	# And what it says about EFFECTS: which node wears which material, which shader is at the end of
	# that chain, and what dials the shader declares. All three are reads of files that just changed -
	# a uniform renamed in the shader has to reach the rows naming it, and the project-wide "who else
	# wears this file" scan has to start again rather than answer with yesterday's scenes.
	EventSheetSceneEffects.clear_cache()
	load(SHADER_UNIFORMS_PATH).clear_cache()
	EventSheetProjectShareIndex.clear_cache()
	# And what a FIELD can be completed with. Half of those lists are answers about the project - the
	# Input Map, the node groups, the scene's nodes, the project's classes and its files - so a file
	# added, a scene saved or an action declared in Project Settings changes them with nothing in any
	# sheet having moved.
	_clear_if_loaded(COMPLETIONS_PATH, "clear_cache")
	# And what a script the rows are AIMED at declares - the methods a Call Method field offers and
	# the signals a Connect Signal one does. Entries are keyed by the file's identity, so a saved
	# script adds a key and the superseded one would sit there for the rest of the session: correct,
	# and one entry per save of every script until the editor restarts.
	load(SCRIPT_MEMBERS_PATH).clear_cache()
	# And what a call the sheet DERIVED a row from was aimed at. Same reason, one layer up: a method
	# renamed, added or documented in a file nobody opened still has to reach the rows calling it,
	# and the class-name to script map has to see a class declared since the editor started.
	EventSheetDerivedCalls.clear_cache()
	# And the property half of the same layer: an `@export` added, renamed or documented in a file
	# nobody opened has to reach the rows writing it and the rows asking about it.
	EventSheetDerivedProperties.clear_cache()
	if EventSheetL10n.reload_if_changed():
		propagate_notification(MainLoop.NOTIFICATION_TRANSLATION_CHANGED)
		if _viewport != null:
			_viewport.queue_redraw()


## Drops a cache (or one entry of it) kept by a file this dock reaches by path - but only when
## something has loaded that file this session. One that was never loaded holds nothing to drop,
## and loading it just to empty it would compile it (and everything it names) on a filesystem ping
## or an edit.
static func _clear_if_loaded(script_path: String, method: String, arguments: Array = []) -> void:
	if ResourceLoader.has_cached(script_path):
		load(script_path).callv(method, arguments)


## The project-wide scan of who else holds which file has finished, some frames after a sheet opened
## on it. Nothing about the sheet has changed, only what can now be SAID about it - the `effect`
## band's count and the note under a row that turns a dial twelve nodes share - so the rows are built
## again. Once per scan, and only for the view in front: a tab activated later builds its own rows.
func _on_shared_resources_counted() -> void:
	if _viewport != null:
		_viewport.refresh_after_shared_count()


## Project Settings changed: the Input Map lives there, and every row that names an action reads it.
## Dropping the cached read is the whole fix - the next row that asks re-reads project.godot.
func _on_project_settings_changed() -> void:
	EventSheetInputMapFacts.clear_cache()
	EventSheetSentence.clear_autoload_cache()
	if _tab_state != null and _tab_state.registry_needs_rebuild():
		_refresh_ace_registry()
	if _viewport != null:
		_viewport.queue_redraw()


func setup(sheet: EventSheetResource = null) -> void:
	_ui_builder.build_ui()
	_ui_builder.ensure_editor_dialogs_initialized()
	# Idempotent initial state: a null setup() asks for "a blank starting sheet". If tabs already exist
	# (the plugin calls setup() right after add_child(), which already ran _ready), don't stack a second
	# untitled sheet - keep what is open. A null setup() with no tabs still seeds one blank sheet.
	if sheet == null and not _open_tabs.is_empty():
		return
	var target_sheet: EventSheetResource = sheet if sheet != null else _build_blank_sheet()
	var target_path: String = sheet.resource_path if sheet != null else ""
	_open_sheet_in_tab(target_sheet, target_path)


## Opens a sheet in a tab - activating its existing tab if already open, else adding one.
func _open_sheet_in_tab(sheet: EventSheetResource, path: String) -> void:
	# The last profiled run, joined ONCE. It is read here rather than in the draw loop or on a
	# keystroke because that is the whole overlay contract: one parse per editor session, and every
	# question after it a dictionary lookup.
	EventSheetRunProfile.load_stored()
	for i in range(_open_tabs.size()):
		if _open_tabs[i].get("sheet") == sheet:
			# The same sheet handed in again is a caller asking for it to be READ again - it may
			# have been changed since, and nothing about that change came through the edit funnel.
			_tab_state.invalidate(i)
			_activate_tab(i)
			return
	_sync_active_tab_state()
	_open_tabs.append({"sheet": sheet, "path": path, "dirty": false})
	_external_watcher.remember_tab(_open_tabs.size() - 1)
	_activate_tab(_open_tabs.size() - 1)


## Makes the tab at index active, loading its sheet into the shared viewport.
func _activate_tab(index: int) -> void:
	if index < 0 or index >= _open_tabs.size():
		return
	var came_forward: bool = index != _active_tab_index
	if came_forward:
		_let_function_go()
		_sync_active_tab_state()
		# The tab being left keeps its reading - its rows, their layout, the scroll, the selection
		# and its log of edits - so coming back to it costs nothing. Here rather than in the sync
		# above, because that also runs when the session is written to disk, and a tab still on
		# screen must not be packed away underneath the reader.
		_tab_state.capture_active()
	else:
		# Re-activating the tab already on screen is somebody asking for it to be READ again (a
		# finished lift, a Save As, a sheet handed in a second time), so what it was holding before
		# is not what is live and nothing is handed back.
		_tab_state.invalidate(index)
	_active_tab_index = index
	var tab: Dictionary = _open_tabs[index]
	_current_sheet = tab.get("sheet")
	_current_sheet_path = str(tab.get("path", ""))
	_dirty = bool(tab.get("dirty", false))
	_theme_manager.restore_remembered_look()
	_viewport.set_debug_overlay_states({})
	# The vocabulary is kept unless the sheet lists other providers or the addon fleet moved: ACE
	# definitions are immutable and shared across tabs, so keeping one is keeping a list of sources.
	# The exposed node still re-points at the sheet either way - that IS per sheet.
	if _tab_state.registry_needs_rebuild():
		_refresh_ace_registry()
	# The rows, the selection and the scroll this tab was left at - built again only when the
	# sheet changed in memory or on disk since they were put away.
	var seating: String = _tab_state.seat(index)
	_menu_bar.refresh_history_buttons()
	_apply_minimap_pref()
	_multi_view._sync_split_sheet()
	_refresh_anatomy_panel()
	_code_panel_glue.refresh_functions_list()
	_theme_manager._sync_active_theme_binding()
	_refresh_title_strip()
	_theme_manager._refresh_theme_menu_selection()
	_refresh_exposed_node()
	_refresh_tab_bar()
	# The help strip speaks for the selection in front of the reader: this tab's, never the one left.
	_update_row_help_strip(_viewport.get_selected_row_data())
	# So does the toolbar's Moment segment: a beat row selected on the tab left must not leave its buttons
	# on the strip of a tab that has no such row selected.
	_follow_moment_segment(_viewport.get_selected_row_data())
	# A save's engine check that answered while this tab was behind another one says so now.
	if _save_checks != null:
		_save_checks.on_sheet_shown(_current_sheet)
	# Godot-native default (welcome panel choice): the generated-GDScript panel rides
	# along with every sheet, so the honest output is always in view.
	if bool(ProjectSettings.get_setting("eventsheets/editor/open_code_panel_by_default", false)) and not is_code_panel_visible():
		_code_panel_glue.toggle_code_panel()
	# If the GDScript panel is already open, recompile it for the sheet we just switched to so it
	# never shows the previous sheet's output. Self-guards on visibility, so it's a no-op when hidden.
	_code_panel_glue.refresh_code_panel()
	# A switch is not a load, so it says nothing: the tab was already open and its reading was
	# waiting for it. The two things worth saying are a first reading of the tab, and a file that
	# changed on disk behind it while the reader was somewhere else.
	var label: String = _current_sheet_path.get_file() if not _current_sheet_path.is_empty() else "(unsaved EventSheet)"
	if seating == "loaded":
		# A status bar that says what is selected (status_bar_selection_line) keeps its middle quiet
		# on a load: the tab already names the sheet, and the bar is the selection on the left and the
		# counts on the right, nothing between them.
		if EventSheetActiveTheme.active().status_bar_selection_line:
			_set_status("")
		else:
			_set_status("Loaded: %s" % label)
	elif seating == "reloaded" and not _external_watcher.same_bytes(index):
		# The FILE moved while the reader was on another tab, so the rows were built again -
		# from the sheet the editor is holding, which is not the same thing as reading the file
		# back. Saying "reloaded" here told a reader their outside edits were on screen when
		# they were not. The re-import stays where it belongs, with the watcher that offers it.
		_set_status(EventSheetL10n.translate(
			"Changed on disk: %s - these rows are the editor's copy.") % label)
	# THE ONE-TIME NOTE, said over that status line the first time a project that already has sheets
	# in it opens on the resting strip: where the buttons went, and that no key changed. A project
	# whose first sheet is the blank one the workspace seeds never saw the old strip, so it is never
	# told about the new one - which is why the sheet's own path is what decides.
	if _menu_bar != null:
		_menu_bar.announce_resting_strip(not _current_sheet_path.is_empty())
	_persist_session()
	# A tab brought to the front whose file changed behind it is asked about now, not at its next save.
	if came_forward and is_visible_in_tree() and not _external_watcher.quiet:
		_external_watcher.prompt_external_reload_if_changed.call_deferred()


## Makes a real toolbar control pulse, so a tutorial step that says "click Add Action" points at the
## button rather than describing where it is.
##
## Resolved by the control's own LABEL rather than through a map of keys to buttons, and that is the
## whole design: the tutorial names the words the reader can see, the toolbar already carries those
## words, and there is no third list for either of them to fall out of step with. False when this
## toolbar carries no such control, so a caller can say so instead of pulsing nothing.
func pulse_control(control_label: String) -> bool:
	var wanted: String = control_label.strip_edges()
	if wanted.is_empty() or _toolbar == null:
		return false
	for child: Node in _toolbar.get_children():
		var button: Button = child as Button
		if button == null or _toolbar_control_label(button) != wanted:
			continue
		# A resting strip keeps most of its buttons hidden, and pulsing a hidden button points at
		# nothing - so the strip is expanded first, then the control is pulsed where it now is.
		_menu_bar.reveal_control(button)
		# Three slow breaths of the editor's accent over the button, then back to itself. A Tween
		# rather than a Timer so it finishes cleanly if the reader closes the dock mid-pulse. Under
		# Reduced Motion the button is simply left alone: the caller still gets its true, and the
		# thing being pointed at is still where it was.
		if EventSheetAccessibility.reduced_motion():
			return true
		var tween: Tween = create_tween()
		tween.set_loops(3)
		tween.tween_property(button, "modulate", EventSheetPopupUI.accent_color().lightened(0.3), 0.45)
		tween.tween_property(button, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.45)
		return true
	return false


## The words a toolbar control stands for: the label it was BUILT with, which every toolbar button
## keeps in its own meta, and what is written on its face for anything built elsewhere.
##
## The meta leads because a face is not reliably made of words: an icon takes them off entirely, and
## where there is no editor theme to lend one an icon-only face wears a glyph instead. Reading the
## face first meant "pulse Undo" found the button in the editor (empty face, meta answers) and
## missed it everywhere else (the face said "↶").
func _toolbar_control_label(button: Button) -> String:
	var built_as: String = str(button.get_meta(EventSheetMenuBar.LABEL_META_KEY, "")).strip_edges()
	return built_as if not built_as.is_empty() else button.text.strip_edges()


## Persists the live active-tab state (_current_sheet/path/dirty) back into _open_tabs.
func _sync_active_tab_state() -> void:
	if _active_tab_index < 0 or _active_tab_index >= _open_tabs.size():
		return
	# Everything else the entry carries is the TAB's own, not the live state's - the workspace it
	# was opened as part of, its id, its edit revision, the reading it is holding - so the entry is
	# updated in place rather than replaced, and only the three fields the live state owns move.
	var tab: Dictionary = _open_tabs[_active_tab_index]
	tab["sheet"] = _current_sheet
	tab["path"] = _current_sheet_path
	tab["dirty"] = _dirty
	if not tab.has("group"):
		tab["group"] = ""
	_open_tabs[_active_tab_index] = tab


## Closes the tab at index, activating a neighbour (or a fresh demo sheet when none remain).
func _close_tab(index: int) -> void:
	if index < 0 or index >= _open_tabs.size():
		return
	_remember_closed_path(str(_open_tabs[index].get("path", "")))
	# A tab holding a recovered sheet: closing it decides about that copy.
	if _open_tabs[index].has("kept_from"):
		load("res://addons/eventsheet/editor/dock/recovery.gd").settle(_open_tabs[index])
	_open_tabs.remove_at(index)
	# A tab behind the front one goes without a switch.
	if _active_tab_index >= 0 and index != _active_tab_index:
		_active_tab_index -= int(index < _active_tab_index)
		_refresh_tab_bar()
		_persist_session()
		return
	_active_tab_index = -1
	if _open_tabs.is_empty():
		setup(null)
		_persist_session()
		return
	_activate_tab(mini(index, _open_tabs.size() - 1))


## The FileSystem dock moved, renamed or deleted a file or folder a tab may stand on, or the editor's file
## list changed: the open tabs follow or let go (dock/path_follower.gd, loaded when first needed).
## `event` is moved, folder_moved, removed, folder_removed or missing.
func follow_file_event(event: String, first: String = "", second: String = "") -> int:
	if _path_follower == null:
		_path_follower = load(PATH_FOLLOWER_PATH).new()
		_path_follower.init(self)
	return int(_path_follower.handle(event, first, second))


func _refresh_tab_bar() -> void:
	if _tab_bar == null:
		return
	_suppress_tab_signal = true
	_tab_bar.clear_tabs()
	# A tab is named for what the sheet is ABOUT, with the object's own picture; the FILE it is
	# stored in rides on the tooltip, which is where a storage detail belongs.
	var name_counts: Dictionary = {}
	for tab: Dictionary in _open_tabs:
		var counted: String = str(EventSheetObjectFacts.sheet_object_title(
			tab.get("sheet"), str(tab.get("path", ""))).get("name", ""))
		name_counts[counted] = int(name_counts.get(counted, 0)) + 1
	for tab_index in range(_open_tabs.size()):
		var tab: Dictionary = _open_tabs[tab_index]
		var path: String = str(tab.get("path", ""))
		var sheet: EventSheetResource = tab.get("sheet")
		var title: Dictionary = EventSheetObjectFacts.sheet_object_title(sheet, path)
		var shown: String = _format_tab_title(sheet, path, bool(tab.get("dirty", false)))
		# Two objects with one name get the file added, because a pair of identical tabs is worse
		# than a long one.
		if int(name_counts.get(str(title.get("name", "")), 0)) > 1:
			shown = "%s · %s" % [shown, str(title.get("file", path)).get_file()]
		_tab_bar.add_tab(shown)
		# A tab opened as part of a scene workspace says which group it belongs to, where the
		# rest of the storage details already live.
		var group_note: String = str(tab.get("group", "")).strip_edges()
		var tooltip: String = _tab_tooltip(title, path)
		if tooltip.is_empty() and EventSheetActiveTheme.active().fold_workspace_bands:
			# The title strip that said so is folded away under this theme; the tab says it instead.
			tooltip = EventSheetL10n.translate(_format_sheet_path_hint(sheet, path))
		if not group_note.is_empty():
			tooltip = "%s · %s" % [tooltip, group_note]
		_tab_bar.set_tab_tooltip(tab_index, tooltip)
		var mark: Texture2D = _tab_icon(title)
		if mark != null:
			_tab_bar.set_tab_icon(tab_index, mark)
		# A file that is still being read wears the spinner instead, so a refresh mid-open keeps it.
		if _open_progress.is_opening(path):
			_tab_bar.set_tab_icon(tab_index, _open_progress.spinner_texture())
	if _active_tab_index >= 0 and _active_tab_index < _tab_bar.get_tab_count():
		_tab_bar.current_tab = _active_tab_index
	_tab_bar.visible = _open_tabs.size() >= 1
	_suppress_tab_signal = false
	open_tabs_changed.emit()


func _update_active_tab_title() -> void:
	if _tab_bar == null or _active_tab_index < 0 or _active_tab_index >= _tab_bar.get_tab_count():
		return
	_suppress_tab_signal = true
	_tab_bar.set_tab_title(_active_tab_index, _format_tab_title(_current_sheet, _current_sheet_path, _dirty))
	_suppress_tab_signal = false
	open_tabs_changed.emit()


## Push a just-closed sheet's path onto the recently-closed MRU (deduped, capped). Unsaved /
## empty paths are skipped - there's nothing to reopen.
func _remember_closed_path(path: String) -> void:
	if path.strip_edges().is_empty():
		return
	_recent_closed_paths.erase(path)
	_recent_closed_paths.push_front(path)
	while _recent_closed_paths.size() > 12:
		_recent_closed_paths.pop_back()


## ── Open tabs model ─────────────────────────────────────────────────────────────────────
## A read-only snapshot of the tab strip: each open tab's display title / path / dirty flag /
## workspace group, the active index, and recently-closed paths not currently open (the Start
## page offers those to reopen).
func get_open_sheets_state() -> Dictionary:
	var open: Array = []
	var open_paths: Dictionary = {}
	for tab: Dictionary in _open_tabs:
		var p: String = str(tab.get("path", ""))
		if not p.is_empty():
			open_paths[p] = true
		open.append({
			"title": _format_tab_title(tab.get("sheet"), p, bool(tab.get("dirty", false))),
			"path": p,
			"dirty": bool(tab.get("dirty", false)),
			"group": str(tab.get("group", "")),
		})
	var recent: Array[String] = []
	for p2: String in _recent_closed_paths:
		if not open_paths.has(p2):
			recent.append(p2)
	return {"open": open, "active": _active_tab_index, "recent": recent}


## Switch to an open tab by index. A one-click reselect of the
## already-active sheet must re-focus, not reload - reloading clears the viewport and wipes
## the sheet's undo/redo history, so swallow the no-op here (the dock allows reselect).
func activate_open_tab(index: int) -> void:
	if index == _active_tab_index:
		return
	_activate_tab(index)


## Reopen a recently-closed sheet by path (the Start page's recent sheets). Drops it from the MRU
## first - opening it brings its tab forward when that file is already open.
func reopen_sheet_path(path: String) -> void:
	if path.strip_edges().is_empty():
		return
	_recent_closed_paths.erase(path)
	# Drop the row from the dock now, so a failed load (a deleted/renamed file) can't leave a
	# dead "recently closed" entry behind. A successful load re-emits via _refresh_tab_bar.
	open_tabs_changed.emit()
	open_or_focus_sheet(path)


## The file behind a tab, plus the note that says what kind of sheet it is ("addon pack",
## "global"). The hover is where a reader asks "which file is this, again?".
static func _tab_tooltip(title: Dictionary, path: String) -> String:
	var file_path: String = str(title.get("file", "")).strip_edges()
	if file_path.is_empty():
		file_path = path
	var note: String = str(title.get("note", ""))
	if file_path.is_empty():
		return note
	return file_path if note.is_empty() else "%s · %s" % [file_path, note]


## The tab's mark: the object's own sprite when its scene has one, else its class icon.
static func _tab_icon(title: Dictionary) -> Texture2D:
	var icon_class: String = str(title.get("icon_class", ""))
	var picture: Texture2D = EventSheetObjectThumbnails.thumbnail_for(
		{"kind": "script", "label": str(title.get("name", ""))}, str(title.get("file", "")))
	if picture != null:
		return picture
	return EventSheetACEIcons.editor_icon(icon_class) if not icon_class.is_empty() else null


func _format_tab_title(sheet: EventSheetResource, path: String, dirty: bool) -> String:
	var title: String = _format_sheet_title(sheet, path)
	# A behaviour's tab says so with ⚙. A script's own kind is the class icon the tab already leads
	# with, so a custom node wears no second mark in front of its name.
	if sheet != null and sheet.behavior_mode:
		title = "⚙ " + title
	return ("● " + title) if dirty else title


func _on_tab_selected(index: int) -> void:
	if not _suppress_tab_signal:
		_activate_tab(index)


## A right-click on a sheet's tab: for a sheet that names a class, "New kind of <class>...".
func _on_tab_rmb_clicked(index: int) -> void:
	_head_actions.open_tab_menu(index)


func _on_tab_close_pressed(index: int) -> void:
	if _suppress_tab_signal:
		return
	# Guard against losing work: a dirty tab asks Save / Discard / Cancel before it closes. Save is the
	# OK button, so Enter (the key a hand presses without reading) keeps the work; Discard is the red
	# button that must be clicked on purpose; Cancel and Esc just abort.
	if is_tab_dirty(index):
		_pending_close_index = index
		var tab: Dictionary = _open_tabs[index]
		_unsaved_close_dialog = load(SMALL_PROMPT_PATH).open(self, {
			"title": EventSheetL10n.translate("Save %s before closing?") % _format_sheet_title(tab.get("sheet"), str(tab.get("path", ""))),
			"say": EventSheetL10n.translate("This tab has edits that are not saved yet."),
			"note": EventSheetL10n.translate("Discarding closes the tab without them, and Ctrl+Z cannot bring them back."),
			"glyph": "!",
			"main": EventSheetL10n.translate("Save"),
			"danger": EventSheetL10n.translate("Discard"),
			"on_main": _on_unsaved_close_save,
			"on_danger": _discard_pending_close,
		})
		return
	_close_tab(index)

## The "you have unsaved changes" guard for closing a dirty tab, and the tab it was asked for.
var _unsaved_close_dialog: ConfirmationDialog = null
var _pending_close_index: int = -1


## Discard (the risky button): close the tab, losing its unsaved edits.
func _discard_pending_close() -> void:
	var index: int = _pending_close_index
	_pending_close_index = -1
	if index >= 0:
		_close_tab(index)


## Save (the OK button): activate the target tab, save it, and close only if the save succeeded
## (a failed compile leaves the tab open with its error in the status bar, so nothing is lost).
func _on_unsaved_close_save() -> void:
	var index: int = _pending_close_index
	_pending_close_index = -1
	if index < 0 or index >= _open_tabs.size():
		return
	var front: String = _tab_state.active_tab_id()
	if index != _active_tab_index:
		_activate_tab(index)
	# A sheet that was never saved opens Save As instead of writing, so the close waits for that
	# dialog: the tab closes once the file is written, and stays open if it is cancelled.
	var close_after_save_as: Callable = func() -> void:
		var saved_index: int = _active_tab_index
		if saved_index >= 0 and saved_index < _open_tabs.size():
			_close_tab(saved_index)
			_activate_tab(_tab_state.index_of_tab_id(front))
	_sheet_io._on_save_requested(close_after_save_as)
	if not _dirty:
		_close_tab(index)
		_activate_tab(_tab_state.index_of_tab_id(front))


## Whether any open tab has unsaved changes (for an editor-level "discard all?" prompt).
func has_unsaved_tabs() -> bool:
	for tab: Dictionary in _open_tabs:
		if bool(tab.get("dirty", false)):
			return true
	return false


## Number of open sheet tabs.
func get_open_tab_count() -> int:
	return _open_tabs.size()


## Index of the active tab (-1 when none).
func get_active_tab_index() -> int:
	return _active_tab_index


## Activates a tab by index (public entry point for tab navigation).
func activate_tab(index: int) -> void:
	_activate_tab(index)


## Whether the tab at index has unsaved changes.
func is_tab_dirty(index: int) -> bool:
	if index < 0 or index >= _open_tabs.size():
		return false
	return bool(_open_tabs[index].get("dirty", false))


func get_viewport_control() -> EventSheetViewport:
	return _viewport


func get_ace_registry() -> EventSheetACERegistry:
	return _ace_registry


func get_current_sheet() -> EventSheetResource:
	return _current_sheet


func get_editor_param_store() -> EditorParamStore:
	return _editor_param_store


func get_exposed_node() -> EventSheetExposedNode:
	return _exposed_node


# ── Editor theme (load/apply/pick style + file dialog + theme editor + live-reload binding)
# → dock/theme_manager.gd. The dock keeps thin delegates (same names/signatures) for the tests
# (dock.use_default_theme / .load_theme_style_from_path / .reload_active_theme), menu_bar.gd, and
# theme_editor_dialog.gd (which does _dock.call("apply_theme_style", …)).
func use_default_theme() -> bool:  # event_sheet_style_test
	return _theme_manager.use_default_theme()


func load_theme_style_from_path(path: String) -> bool:  # event_sheet_style_test
	return _theme_manager.load_theme_style_from_path(path)


func reload_active_theme() -> bool:  # event_sheet_style_test
	return _theme_manager.reload_active_theme()


func set_undo_redo_manager(undo_redo: Variant) -> void:
	if undo_redo == null:
		return
	_undo_redo_adapter.set_manager(undo_redo)
	_undo_redo_adapter.set_context(self)
	# The toolbar's Undo and Redo answer for the editor's newest step, which a scene edit changes too,
	# so they follow the editor's own history rather than only the sheet's edits.
	var history_source: Object = undo_redo as Object
	# An undo or a redo moves the history's version; a new step, a scene edit's among them, only changes it.
	for moved: String in ["version_changed", "history_changed"]:
		if history_source != null and history_source.has_signal(moved) and not history_source.is_connected(moved, _on_editor_history_moved):
			history_source.connect(moved, _on_editor_history_moved, CONNECT_DEFERRED)
	if _exposed_node != null:
		_exposed_node.set_undo_redo_manager(_undo_redo_adapter.get_manager())
	if not _exposed_node.row_param_changed.is_connected(_on_exposed_row_param_changed):
		_exposed_node.row_param_changed.connect(_on_exposed_row_param_changed)


func _on_editor_history_moved() -> void:
	if _menu_bar != null:
		_menu_bar.refresh_history_buttons()
	if _viewport != null and load("res://addons/eventsheet/editor/interaction/open_scene_nodes.gd").moved():
		_viewport.rebuild_rows()


func add_ace_provider_script(path: String) -> bool:
	return _providers_glue.add_ace_provider_script(path)



func remove_ace_provider_script(path: String) -> bool:
	return _providers_glue.remove_ace_provider_script(path)




## "Inspector Designer" (Sheet menu): the whole sheet's Inspector as one live view - every
## exported variable with its decor, grouping, and widget, through the shared preview cards.
## Editing routes BACK through the dock: ✎ opens the shared Variable dialog, ▲ reorders through
## the undo funnel - the Designer itself never mutates the sheet. `field` and `category` open it with
## that field picked on that kind of choice (the help strip's and the Inspector's doors).
func _open_inspector_designer(field: String = "", category: String = "") -> void:
	if _inspector_designer_dialog == null:
		_inspector_designer_dialog = load(INSPECTOR_DESIGNER_DIALOG_PATH).new()
		_inspector_designer_dialog.wire_editing(
			_designer_edit_variable,
			_designer_move_variable_up,
			func() -> EventSheetResource: return _current_sheet
		)
		_inspector_designer_dialog.wire_shaping(_designer_shape_field)
		add_child(_inspector_designer_dialog)
	_inspector_designer_dialog.open_for_sheet(_current_sheet, field, category)


## The Inspector's "Shape <Class>…" link: the sheet for `path`, then its Designer. A sheet already open
## in a tab is shown as it is - unsaved edits and undo history included - rather than read from disk
## again into a second tab.
func open_designer_for(path: String) -> void:
	var open_index: int = -1
	for index: int in range(_open_tabs.size()):
		if str(_open_tabs[index].get("path", "")) == path:
			open_index = index
	if open_index < 0:
		_load_sheet_from_path(path)
	elif open_index != _active_tab_index:
		_activate_tab(open_index)
	_open_inspector_designer()


## One choice of the Designer's "Shape this field" panel, or its "Groups show as" (category "groups"),
## written through the undo funnel: every line it rewrites and the @tool it turns on or off are ONE step.
func _designer_shape_field(var_name: String, category: String, option_id: String, answers: Dictionary) -> bool:
	var shape: GDScript = load(INSPECTOR_SHAPE_PATH)
	var written: bool
	if category == "groups":
		written = _perform_undoable_sheet_edit(EventSheetL10n.translate("Change how the groups show"), func() -> bool:
			return shape.write_group_style(_current_sheet, option_id))
	else:
		written = _perform_undoable_sheet_edit(EventSheetL10n.translate("Shape %s in the Inspector") % var_name, func() -> bool:
			return shape.write(_current_sheet, var_name, category, option_id, answers))
	if written:
		_save_and_show_in_inspector()
	return written


## "Save and show": a choice made in the Designer is written to the script the way Save writes it, with
## every guard Save has (a file held by merge markers, a read-only preview, the editor's own source), and
## Godot is told the file changed. One `update_file` is all the engine needs: it reloads the script and
## redraws the Inspector of the selected node at once, with no re-inspect. The parsed decor lines are
## forgotten too, so a same-length edit (a colour, `0:200` to `0:300`) is not drawn from the old map.
func _save_and_show_in_inspector() -> void:
	# A sheet with no file yet would open the Save As window; that is a door of its own, not this one.
	if _current_sheet == null or not _dirty or _current_sheet.read_only:
		return
	var has_home: bool = not _current_sheet.external_source_path.is_empty()
	has_home = has_home or not _current_sheet_path.is_empty() or not _current_sheet.resource_path.is_empty()
	if not has_home:
		return
	_sheet_io._on_save_requested()
	if _dirty:
		return
	load(ATTRIBUTE_DRAWERS_PATH).forget_decor()
	var written: String = _current_sheet.external_source_path
	if written.is_empty():
		written = load(SHEET_COMPILER_PATH)._resolve_output_path(_current_sheet, "")
	if Engine.is_editor_hint() and not written.is_empty() and FileAccess.file_exists(written):
		EditorInterface.get_resource_filesystem().update_file(written)


## Designer ✎: route the entry into the SAME context-edit path the viewport uses, resolved LIVE
## by name (never a cached resource - the funnel replaces them on every commit). The Designer
## refreshes once the dialog confirms.
func _designer_edit_variable(entry: Dictionary) -> void:
	if _current_sheet == null:
		return
	var var_name: String = str(entry.get("name", ""))
	var metadata: Dictionary = {"kind": "variable", "variable_name": var_name, "variable_scope": str(entry.get("scope", "global"))}
	var row_data: EventRowData = EventRowData.new()
	row_data.source_resource = _current_sheet
	if str(entry.get("scope", "")) == "tree":
		for sheet_entry: Variant in _current_sheet.events:
			if sheet_entry is LocalVariable and (sheet_entry as LocalVariable).name == var_name:
				row_data.source_resource = sheet_entry
				break
		if not (row_data.source_resource is LocalVariable):
			return
	if not _variable_dlg.variable_confirmed.is_connected(_refresh_inspector_designer_after_edit):
		_variable_dlg.variable_confirmed.connect(_refresh_inspector_designer_after_edit, CONNECT_ONE_SHOT)
	_variables._on_viewport_variable_edit_requested(row_data, metadata)


## Deferred so the funnel's commit (which replaces sheet resources) fully lands first.
func _refresh_inspector_designer_after_edit(_n: Variant = null, _t: Variant = null, _d: Variant = null, _s: Variant = null, _c: Variant = null, _k: Variant = null, _e: Variant = null, _o: Variant = null, _a: Variant = null, _r: Variant = null) -> void:
	if _inspector_designer_dialog != null and _inspector_designer_dialog.visible:
		_inspector_designer_dialog.call_deferred("refresh")
		call_deferred("_save_and_show_in_inspector")


## Designer ▲: move the tree variable above the exported tree variable before it, past any the
## Inspector does not show - one undo step. Sheet-level (dict) variables emit in the order they were added and nothing here reorders that dictionary, so only tree variables move.
func _designer_move_variable_up(var_name: String) -> void:
	if _perform_undoable_sheet_edit("Move Variable Up", func() -> bool:
			return load(INSPECTOR_DESIGNER_DIALOG_PATH).move_up_among_exported(_current_sheet.events, var_name)):
		_save_and_show_in_inspector()




## Starts the two background reads an empty picker search shows: the behaviour library's list and the
## guides' recipes.
func _warm_search_reads() -> void:
	load(PACK_LIBRARY_PATH).warm_search()
	load(PICKER_RECIPES_PATH).warm()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# An audit's worker threads are joined before anything is torn down: one still running as the editor goes is a
		# thread reading what is being freed. Loads nothing when no audit was ever run.
		if ResourceLoader.has_cached(PROJECT_DOCTOR_PATH):
			(load(PROJECT_DOCTOR_PATH) as GDScript).call("stop_workers")
		if ResourceLoader.has_cached(PACK_LIBRARY_PATH):
			(load(PACK_LIBRARY_PATH) as GDScript).call("stop_warm")
		if ResourceLoader.has_cached(PICKER_RECIPES_PATH):
			(load(PICKER_RECIPES_PATH) as GDScript).call("stop_warm")
		# Disconnect the active theme style's `changed` signal + null the field. The live-reload
		# binding is owned by EventSheetThemeManager, so its teardown lives there too.
		_theme_manager.teardown_theme_binding()
		# The palette commands and row items this dock registered are closures over it, so they go
		# with it rather than staying listed against a freed workspace.
		DOCK_REGISTRY.forget(self)
		# A static holding a closure over the UI builder, which reads this dock: it would keep the builder
		# alive and, when a thumbnail lands after a disable, call into the freed dock.
		EventSheetObjectThumbnails.set_arrival_handler(Callable())
		_release_ace_sources()
		# The parameters dialog and its two sub-helpers hold each other: break the loop so the trio is
		# released with the workspace instead of surviving every disable of the plugin.
		if _ace_params_built:
			_ace_params.release()
		# A .gd still opening: join its worker before the job (and its Thread) is freed with us.
		_sheet_io._abandon_open_job()
		# And a save's engine check, if one is still running, for the same reason.
		if _save_checks != null:
			_save_checks.join()
		# The Scene dock outlives this dock: a selection_changed connection left behind would call
		# into a freed Control on the reader's very next click there.
		if _scene_link != null:
			_scene_link.teardown()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		# GDScript-backed sheets: refocusing the editor is the moment external edits (the
		# script editor, another tool, git) usually land - offer to reload from disk. This is also
		# what carries "Open in Godot" edits back into a backed sheet (the .gd changed on disk).
		# Deferred: the engine hands this notification down the tree with every parent blocked from
		# taking children, so a question added to the editor from in here failed with "Parent node is
		# busy setting up children" and the reload question was lost.
		_external_watcher.prompt_external_reload_if_changed.call_deferred()
	elif what == NOTIFICATION_THEME_CHANGED and is_inside_tree():
		# The user switched their editor theme. The follow-up reads the whole sheet again (the rows
		# are built from the style), which compiles stand-in scripts for the type check - and a script
		# compile started from inside the engine's own theme notification never returned (the editor
		# froze, with no thread running, whenever the check's answers had been dropped by a filesystem
		# change since the sheet was opened). So the notification only asks; the work runs from a
		# timer, once per burst of notifications, out of the engine's dispatch.
		_schedule_editor_theme_follow()

# ── External sheet file watching (GDScript-backed sheets; see EventSheetExternalWatcher) ──────
# mtime of the active external .gd at open/save time; divergence = changed on disk. Kept on the
# dock because it's written from several load/save sites here; the watcher reads/writes it through us.
var _external_mtime: int = 0


func _build_preview_window() -> void:
	if _preview_window != null:
		return
	_preview_window = Window.new()
	_preview_window.name = "ACEPreviewWindow"
	_preview_window.title = "Dropped Node Preview"
	_preview_window.visible = false
	_preview_window.min_size = Vector2i(480, 280)
	_preview_window.close_requested.connect(func() -> void:
		if _preview_window != null:
			_preview_window.hide()
	)
	add_child(_preview_window)

	var content: VBoxContainer = VBoxContainer.new()
	_preview_window.add_child(EventSheetPopupUI.window_body(content))

	_preview_title = Label.new()
	_preview_title.name = "ACEPreviewTitle"
	_preview_title.text = "Dropped Node Preview"
	content.add_child(_preview_title)

	_preview_list = ItemList.new()
	_preview_list.name = "ACEPreviewList"
	_preview_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_preview_list)


func _build_theme_file_dialog() -> void:  # called by _ui_builder.build_ui() - theme file dialog now in dock/theme_manager.gd
	_theme_manager.build_theme_file_dialog()


func _unhandled_key_input(event: InputEvent) -> void:
	_input_dispatch.unhandled_key_input(event)


## The sheet's keys, asked BEFORE the editor's own shortcuts while the keyboard is inside the sheet.
## Godot's shortcuts run ahead of unhandled input, so without this F1 opened Search Help, Ctrl+F1
## switched to the 2D screen and Ctrl+P opened Quick Open while the reader was on a sheet. Outside
## the sheet the editor's keys are left exactly as they were.
func _shortcut_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not keyboard_is_inside():
		return
	_input_dispatch.unhandled_key_input(event)


## True while the control that owns the keyboard is part of this sheet editor.
func keyboard_is_inside() -> bool:
	var view: Viewport = get_viewport()
	if view == null:
		return false
	var focus_owner: Control = view.gui_get_focus_owner()
	return focus_owner != null and (focus_owner == self or is_ancestor_of(focus_owner))


## "show the events behind this". Ctrl+Shift+Alt on any control the plugin built opens the
## sheet that built it, scrolled to the row. Handled here rather than on each control because the
## question is asked OF a control and answered BY the dock, and because a chord this deliberate must
## work over the whole editor rather than only where somebody remembered to connect it.
##
## Silent everywhere else: outside the editor's own repo nothing is marked, so this finds nothing and
## the click goes where it always went.
func _input(event: InputEvent) -> void:
	# F1 and Ctrl+F1 are taken by the editor before any shortcut or unhandled pass (Search Help and
	# the 2D screen), so while the keyboard is inside the sheet they are answered here, first.
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null and key_event.keycode == KEY_F1 and keyboard_is_inside():
		if key_event.pressed and not key_event.echo:
			_input_dispatch.unhandled_key_input(event)
		get_viewport().set_input_as_handled()
		return
	if not EventSheetBuiltHere.is_show_source_click(event):
		return
	var view: Viewport = get_viewport()
	if view == null:
		return
	var source: Dictionary = EventSheetBuiltHere.source_for(view.gui_get_hovered_control())
	if source.is_empty():
		return
	get_viewport().set_input_as_handled()
	open_built_here(str(source.get("path", "")), str(source.get("marker", "")))


## Opens the editor's own file that built a control, and lands on the row that names it. Public so a
## test can walk the same path without a mouse.
##
## Opening a .gd is asynchronous - the lift runs while the tab is already there - so the jump is
## RECORDED and finished when the file lands. Revealing straight away would search the sheet that was
## open a moment ago and answer about the wrong file.
func open_built_here(source_path: String, marker: String) -> void:
	if source_path.is_empty():
		return
	_pending_built_here = {"path": source_path, "marker": marker}
	_navigate.record_current()
	_navigate.open_or_focus(source_path)
	if _current_sheet != null and str(_current_sheet.external_source_path) == source_path:
		# Already open: refocusing a tab is immediate, so there is nothing to wait for.
		_complete_built_here(_current_sheet, source_path)


## Finishes a recorded "show the events behind this" once its file is open. Called by the open path.
func _complete_built_here(sheet: EventSheetResource, path: String) -> void:
	if str(_pending_built_here.get("path", "")) != path:
		return
	var marker: String = str(_pending_built_here.get("marker", ""))
	_pending_built_here = {}
	var row: Resource = EventSheetBuiltHere.find_row(sheet, marker)
	if row != null:
		_active_view().reveal_resource(row)
	_set_status(EventSheetBuiltHere.landed_text(path, marker, row != null))



## True when a text-input control owns keyboard focus (so authoring shortcuts are paused).
func _text_field_has_focus() -> bool:
	var view: Viewport = get_viewport()
	if view == null:
		return false
	var focus_owner: Control = view.gui_get_focus_owner()
	return focus_owner is LineEdit or focus_owner is TextEdit or focus_owner is SpinBox


## Closes the ACE picker when the user clicks anywhere outside the popup rect.
func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mouse_event: InputEventMouseButton = event as InputEventMouseButton
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	# The built flag first: reading the field builds the picker, and a stray click on the dock is no
	# reason to compile it.
	if not _ace_picker_built or not _ace_picker.is_open():
		return
	if _ace_picker.get_popup_rect().has_point(get_global_mouse_position()):
		return
	_ace_picker.close()


func _on_open_requested() -> void:
	EventSheetPopupUI.browse_file(self, PackedStringArray(EVENT_SHEET_FILTERS), open_or_focus_sheet, {"plain": true,
		"title": "Open EventSheet", "dir": _sheet_io._suggest_sheet_directory(), "size": Vector2i(860, 580)})


# Theme delegates → dock/theme_manager.gd. menu_bar.gd's View menu drives _on_load_theme_requested /
# _on_reload_theme_requested, and hands View ▸ Sheet theme over with _bind_sheet_theme_menu +
# _populate_sheet_theme_menu (called again each time View opens, so a theme dropped in mid-session is
# pickable and the tick is current).
func _on_load_theme_requested() -> void:  # menu_bar.gd View menu
	_theme_manager._on_load_theme_requested()


func _on_reload_theme_requested() -> void:  # menu_bar.gd View menu
	_theme_manager._on_reload_theme_requested()


func _bind_sheet_theme_menu(menu: PopupMenu) -> void:  # menu_bar.gd (View ▸ Sheet theme)
	_theme_manager.bind_sheet_theme_menu(menu)


func _populate_sheet_theme_menu() -> void:  # menu_bar.gd (every time the View menu opens)
	_theme_manager._populate_theme_menu()


# Sheet FILE-IO delegates → dock/sheet_io.gd (EventSheetSheetIO). Bodies live there; the dock keeps
# these thin forwarders so external callers (plugin.gd, the dock/ helpers, menu_bar, command_palette)
# and the tests reach the same names + signatures unchanged. Methods called only from within the IO
# helper (_exported_script_basename, _suggest_sheet_filename, _build_initial_save_path) have no delegate.
func _load_sheet_from_path(path: String) -> void:
	_sheet_io._load_sheet_from_path(path)


## Opens a sheet by path, or brings its tab forward when that file is already open - the plugin's
## Open as Event Sheet doors land here, so asking twice never makes a second tab of one file.
func open_or_focus_sheet(path: String) -> void:
	_session.asked = path
	_navigate.open_or_focus(path)


## The Variable window's "Open as a sheet" on an Inspector look (the window has closed itself): the look's file opens in a tab, the way
## any script opens from the FileSystem (a look that ships with the plugin is a read-only preview).
func _on_look_sheet_requested(path: String) -> void:
	open_or_focus_sheet(path)


## Opens a freshly-created .gd editable (not the read-only preview a casual Open gives). The plugin's
## "Create New > Event Sheet" glue calls this after writing + rescanning the new file.
func open_new_sheet(path: String) -> void:
	_sheet_io._open_new_sheet(path)


## "Eject" affordance: writes the sheet's compiled, standalone GDScript to a file the user
## chooses. The output depends on no EventForge/EventSheet class (parity covenant), so this
## is the concrete proof a Godot dev can adopt the plugin without lock-in - take the .gd and
## go. Distinct from Save (which keeps the paired generated script alongside the .tres).
## Activate/deactivate the MCP server (AI tools) at will. The server is a separate process,
## so we flip a marker file it re-checks live - toggling off makes a connected AI client's
## tools vanish (and any in-flight call refuse) without a reconnect. Per-machine, uncommitted.
func _toggle_mcp_server(view_popup: PopupMenu) -> void:
	var marker: String = load(MCP_SERVER_PATH).DISABLED_MARKER
	if FileAccess.file_exists(marker):
		DirAccess.remove_absolute(marker)  # was off → turn on
	else:
		var file: FileAccess = FileAccess.open(marker, FileAccess.WRITE)  # turn off
		if file != null:
			file.store_string("MCP server disabled via the EventSheets dock (View ▸ MCP Server). Delete to re-enable.")
			file.close()
	var enabled: bool = load(MCP_SERVER_PATH).is_enabled()
	if view_popup != null:
		view_popup.set_item_checked(view_popup.get_item_index(12), enabled)
	_sync_mcp_live_link()
	_set_status("MCP server (AI tools) is now %s." % ("ON" if enabled else "OFF"))


## The MCP live link (mcp/mcp_live_link.gd): the protocol core served from this editor on
## 127.0.0.1, so an AI client sees the open tabs as they are and edits through the undo funnel. Up
## while the MCP switch is on, down when it is off; loaded by path, and only once it is first wanted.
var _mcp_live_link: Node = null


func _sync_mcp_live_link() -> void:
	var wanted: bool = bool(load(MCP_LIVE_LINK_PATH).switched_on())
	if wanted and _mcp_live_link == null:
		_mcp_live_link = load(MCP_LIVE_LINK_PATH).new()
		_mcp_live_link.name = "MCPLiveLink"
		_mcp_live_link.call("init", self)
		add_child(_mcp_live_link)
	if _mcp_live_link == null:
		return
	if wanted:
		_mcp_live_link.call("start")
	else:
		_mcp_live_link.call("stop")


## Extract Selection to Include: moves the selected top-level events into a NEW library sheet
## and wires the current sheet to include it - copy-paste becomes modularization in one step.
func _extract_to_include_requested() -> void:
	if _current_sheet == null:
		_set_status("Open or create a sheet first.", true)
		return
	var rows: Array[Resource] = _selected_top_level_rows()
	if rows.is_empty():
		_set_status("Select one or more top-level events to extract into a library sheet.", true)
		return
	EventSheetPopupUI.browse_file(self, ["*.tres ; EventSheet library"], _extract_ops.do_extract_to_include.bind(rows), {"plain": true,
		"save": true, "title": "Extract %d row(s) to a new included sheet" % rows.size(), "path": "res://shared_logic.tres",
		"size": Vector2i(860, 580)})


## The selection's TOP-LEVEL source rows (extraction operates on whole top-level events).
func _selected_top_level_rows() -> Array[Resource]:
	var rows: Array[Resource] = []
	for row_data: EventRowData in _queries.get_selected_rows_from_context():
		var resource: Resource = row_data.source_resource
		if resource != null and _current_sheet.events.has(resource) and not rows.has(resource):
			rows.append(resource)
	return rows


static func _scope_capture_offender(event: EventRow, actions: Array) -> String:
	return load(EXTRACT_OPS_PATH)._scope_capture_offender(event, actions)



static func extract_actions_to_function(sheet: EventSheetResource, event: EventRow, actions_to_extract: Array, raw_name: String) -> EventFunction:
	return load(EXTRACT_OPS_PATH).extract_actions_to_function(sheet, event, actions_to_extract, raw_name)



## Turns arbitrary entered text into a valid snake_case GDScript identifier - so a user typing
## "Apply Physics" yields the method `apply_physics` (while ace_display_name keeps the readable text).
static func _sanitize_function_name(raw: String) -> String:
	var cleaned: String = ""
	for ch: String in raw.strip_edges().to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			cleaned += ch
		elif cleaned.length() > 0 and not cleaned.ends_with("_"):
			cleaned += "_"
	cleaned = cleaned.trim_suffix("_")
	if cleaned.is_empty():
		return "extracted_action"
	if cleaned[0] >= "0" and cleaned[0] <= "9":
		cleaned = "_" + cleaned
	return cleaned


## True when `candidate` can't be the extracted method's name - because it's a GDScript reserved word, an
## existing sheet function, or a method ALREADY on the host/base class. Each of those would emit a .gd
## that fails to parse (`func if():`, a `queue_free` override under warnings-as-errors) or silently
## shadows a built-in - so the uniquifier skips past them, keeping the generated script valid (the
## load-bearing invariant). Reuses the shared keyword list the variable/enum dialogs already guard with.
static func _function_name_is_taken(sheet: EventSheetResource, candidate: String) -> bool:
	if EventSheetIdentifierRules.RESERVED.has(candidate):
		return true
	for function_resource: Variant in sheet.functions:
		if function_resource is EventFunction and (function_resource as EventFunction).function_name == candidate:
			return true
	var host: String = sheet.host_class.strip_edges()
	# no_inheritance = false (default) so inherited methods like Node.queue_free count too.
	if not host.is_empty() and ClassDB.class_exists(host) and ClassDB.class_has_method(host, candidate):
		return true
	return false


## A function name that is valid AND free (not reserved, not an existing function, not a host method) -
## extracted_action, apply_physics_2, queue_free_2, func_2, …
static func _unique_extracted_function_name(sheet: EventSheetResource, base: String) -> String:
	if not _function_name_is_taken(sheet, base):
		return base
	var suffix: int = 2
	while _function_name_is_taken(sheet, "%s_%d" % [base, suffix]):
		suffix += 1
	return "%s_%d" % [base, suffix]




## Generate Events from a Description (AI) → dock/ai_generate_window.gd ──
func _open_ai_generate() -> void:  # Edit menu
	_ai.open()


## Reduced Motion (View menu, id 43). Nothing about the sheet changes except that it stops moving:
## pulses land at full strength, fades land at their end value, and every row still says what it said.
func _toggle_reduced_motion(view_popup: PopupMenu) -> void:
	var enabled: bool = not EventSheetAccessibility.reduced_motion()
	EventSheetAccessibility.set_reduced_motion(enabled)
	if view_popup != null:
		view_popup.set_item_checked(view_popup.get_item_index(43), enabled)
	_set_status("Reduced motion is %s." % ("on" if enabled else "off"))


## Speak This Row (View menu, id 44). The keyboard twin of reading the canvas: the selected row's
## own sentence, said aloud through the platform's voice. Says so plainly when the machine has none.
func _speak_selected_row() -> void:
	var sentence: String = _viewport.accessible_name_for_selected_row() if _viewport != null else ""
	if sentence.is_empty():
		_set_status("Select a row first.", true)
		return
	if not EventSheetAccessibility.speak(sentence):
		_set_status("This machine has no voice to read with: %s" % sentence, true)
		return
	_set_status(sentence)


## Manage Includes (browse/add/remove/reorder included library sheets) - see EventSheetIncludeManager.
func _open_include_manager() -> void:
	_includes.open()


func _begin_group_rename(group: EventGroup) -> void:
	_add_rows.begin_group_rename(group)



func apply_group_edit(group: EventGroup, new_name: String, new_desc: String, extras: Dictionary = {}) -> bool:
	return _add_rows.apply_group_edit(group, new_name, new_desc, extras)



static func set_group_fields(group: EventGroup, new_name: String, new_desc: String, extras: Dictionary = {}) -> String:
	return load(QUICK_PROMPT_DIALOGS_PATH).set_group_fields(group, new_name, new_desc, extras)


## A fresh 8-hex-digit token for a baked `{uid}` local. The original random-only draw could repeat
## within one event body (two ACEs → two identical locals → invalid GDScript); this tracks every
## token minted this session and re-draws on a clash, so two mints never collide. Full 32-bit (no
## top-bit mask) keeps the keyspace whole for cross-session distinctness, and the 8-hex width
## matches the re-bake regex `__[a-z_]+_([0-9a-f]{8})`.
static var _minted_uid_tokens: Dictionary = {}


## THE DRAW ALSO CONSULTS THE PROJECT. A session-local set only knows what this editor minted since
## it started, so a token drawn today could still land on one a row in another file baked last year.
## The project index answers for those, and the result is worth more than the collision it avoids:
## once a fresh token is unlike every token already on disk, a duplicate that DOES turn up cannot
## have come from ordinary work. It came from two branches minting in parallel and a merge bringing
## both in - which is a thing the Doctor names plainly, instead of a mystery a random draw failed to
## prevent.
##
## The index is built once per session and is a listing of files, never a write. A token is recorded
## in it the moment it is drawn, so the next draw excludes it even before anything is saved.
static func _fresh_uid_token() -> String:
	var local_tokens: Script = load(LOCAL_TOKENS_PATH)
	var token: String = "%08x" % randi()
	while _minted_uid_tokens.has(token) or local_tokens.is_taken(token):
		token = "%08x" % randi()
	_minted_uid_tokens[token] = true
	local_tokens.remember(token)
	return token


# ── Sheet zoom ──────────────────────────────────────────────────────────────────────
# Ctrl+wheel, Ctrl+= / Ctrl+-, Ctrl+0 and the status-bar pill are four ways into ONE value: the
# sheet zoom, 50% to 200%, remembered per LAYOUT and not per file - open a second sheet and it is
# already at the zoom you were reading at. Row density (Comfortable / Compact) stays its own
# choice: density trades whitespace for rows, zoom changes how big everything is drawn.
var _zoom_pill: MenuButton = null


## The status-bar zoom pill: the current percentage, and the six steps plus Reset behind it.
func _build_zoom_pill() -> MenuButton:
	_zoom_pill = MenuButton.new()
	_zoom_pill.name = "EventSheetZoomPill"
	_zoom_pill.flat = true
	_zoom_pill.tooltip_text = "Zoom the sheet (Ctrl + mouse wheel, Ctrl + + / Ctrl + -, Ctrl + 0 for 100%). Remembered for every sheet you open."
	var popup: PopupMenu = _zoom_pill.get_popup()
	for level_index: int in range(EventSheetPalette.SHEET_ZOOM_LEVELS.size()):
		popup.add_item(EventSheetPalette.sheet_zoom_label(EventSheetPalette.SHEET_ZOOM_LEVELS[level_index]), level_index)
	popup.add_separator()
	popup.add_item("Reset zoom", 100)
	popup.id_pressed.connect(func(id: int) -> void:
		if id == 100:
			_on_zoom_reset_requested()
		elif id >= 0 and id < EventSheetPalette.SHEET_ZOOM_LEVELS.size():
			_apply_sheet_zoom(EventSheetPalette.SHEET_ZOOM_LEVELS[id]))
	_refresh_zoom_pill()
	return _zoom_pill


func _refresh_zoom_pill() -> void:
	if _zoom_pill == null:
		return
	_zoom_pill.text = EventSheetPalette.sheet_zoom_label(EventSheetPalette.sheet_zoom())


## Sets the zoom on every open view at once and remembers it, then says it in the status line.
func _apply_sheet_zoom(factor: float) -> void:
	EventSheetPalette.set_sheet_zoom(factor)
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.set_zoom_factor(EventSheetPalette.sheet_zoom())
	_refresh_zoom_pill()
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var settings: EditorSettings = EditorInterface.get_editor_settings()
		if settings != null:
			settings.set_project_metadata("eventsheets", "sheet_zoom", EventSheetPalette.sheet_zoom())
	_set_status("Zoom: %s" % EventSheetPalette.sheet_zoom_label(EventSheetPalette.sheet_zoom()))


## A view zoomed itself (Ctrl+wheel on the canvas): carry the new factor everywhere else.
func _on_viewport_zoom_changed(factor: float) -> void:
	if is_equal_approx(factor, EventSheetPalette.sheet_zoom()):
		return
	_apply_sheet_zoom(factor)


## Restores the remembered zoom at startup, and onto a view that was only just created.
func _apply_sheet_zoom_pref() -> void:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var settings: EditorSettings = EditorInterface.get_editor_settings()
		if settings != null:
			EventSheetPalette.set_sheet_zoom(float(settings.get_project_metadata("eventsheets", "sheet_zoom", 1.0)))
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.set_zoom_factor(EventSheetPalette.sheet_zoom())
	_refresh_zoom_pill()


func _on_zoom_in_requested() -> void:
	_apply_sheet_zoom(EventSheetPalette.step_sheet_zoom(EventSheetPalette.sheet_zoom(), 1))


func _on_zoom_out_requested() -> void:
	_apply_sheet_zoom(EventSheetPalette.step_sheet_zoom(EventSheetPalette.sheet_zoom(), -1))


func _on_zoom_reset_requested() -> void:
	_apply_sheet_zoom(1.0)


# ── Clipboard / copy-paste → dock/clipboard.gd ──────────────────────────────────────
# The copy/paste cluster (internal clipboard + portable snippets + raw-GDScript paste) lives in
# EventSheetClipboard, which also OWNS the internal `_clipboard` state (no external reader). Thin
# delegates keep the original names/signatures so menu_bar (_dock._on_copy_requested /
# _dock._on_paste_requested), author_actions (_dock._top_level_selected_resources /
# _dock._paste_snippet_text), gdscript_paste_test (editor._paste_gdscript_text),
# inflow_gdscript_test (editor._add_gdscript_action_to_context_row) and the copy/paste tests resolve
# unchanged. `_ensure_sheet_for_editing` / `_ensure_selected_event` (the pre-edit guards that sat
# interleaved right after this block) stay on the dock, just below.
func _on_copy_requested() -> void:  # menu_bar Edit menu + event_sheet_editor_test
	_clipboard_glue._on_copy_requested()


func _top_level_selected_resources() -> Array:  # author_actions + bulk row ops
	return _clipboard_glue._top_level_selected_resources()


func _on_paste_requested() -> void:  # menu_bar Edit menu + event_sheet_editor_test
	_clipboard_glue._on_paste_requested()


func _paste_snippet_text(text: String, action_name: String = "Paste Snippet") -> bool:  # author_actions _insert_snippet_path + snippet_share_test + EventSheets.insert_snippet
	return _clipboard_glue._paste_snippet_text(text, action_name)


## Dashes the rows the LAST snippet insert landed as a worked example's, in every open pane. The
## reader asked for a guide's example, so its literals are the example's values and are marked as
## such until they edit them or reopen the sheet - nothing about the mark is written to the file.
## Returns how many rows were marked, so a caller can say nothing rather than claim a mark it did
## not get.
func mark_last_insert_as_example() -> int:  # EventSheets.insert_snippet(as_example)
	var uids: PackedStringArray = _clipboard_glue.take_landed_event_uids()
	if uids.is_empty():
		return 0
	for pane: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if pane != null:
			pane.set_tunable_events(uids)
	return uids.size()


func _add_gdscript_action_to_context_row() -> void:  # row context menu + inflow_gdscript_test
	_clipboard_glue._add_gdscript_action_to_context_row()


func _paste_gdscript_text(text: String) -> bool:  # paste flow + gdscript_paste_test
	return _clipboard_glue._paste_gdscript_text(text)


func _ensure_sheet_for_editing() -> bool:
	if _current_sheet != null:
		return true
	_set_status("Create or open an EventSheet first.", true)
	return false


func _ensure_selected_event() -> bool:
	if not _ensure_sheet_for_editing():
		return false
	var selected: Resource = _active_view().get_selected_context().get("source_resource", null)
	if selected is EventRow:
		return true
	_set_status("Select an event row first.", true)
	return false


## The selected event (or the event owning a selected condition/action), for actions that need a
## target event without a right-click context - the toolbar/menu "Add Code (GDScript)" path.
func _selected_event_for_action() -> EventRow:
	var context: Dictionary = _active_view().get_selected_context()
	var selected: Resource = context.get("source_resource", null)
	return selected as EventRow if selected is EventRow else null


## Toolbar/menu "Add Code (GDScript)": event-sheet script action on the selected event.
func _on_add_gdscript_action_requested() -> void:
	if not _ensure_sheet_for_editing():
		return
	_clipboard_glue._add_gdscript_action_to_event(null)


# ── ACE application + drag-drop - the bodies live in dock/ace_apply.gd ─────────────────────
# The picker's, the parameter window's and the Compare window's confirmations stay connected to the
# dock itself: the workspace opens those windows lazily and connects them by these names.
func _on_ace_picker_selected(definition: ACEDefinition, context: Dictionary) -> void:
	_ace_apply._on_ace_picker_selected(definition, context)


## A recipe off the picker's empty-result shelf: the guide's worked example inserted as real rows,
## through the same one-undo-step snippet path the Manual's figures use.
func _on_picker_recipe_requested(recipe: Dictionary) -> void:
	var title: String = str(recipe.get("title", ""))
	if load(PICKER_RECIPES_PATH).insert(recipe, "Insert recipe: %s" % title):
		_set_status(EventSheetL10n.translate("Inserted \"%s\" - retune the values on the rows themselves.") % title, false)
	else:
		_set_status(EventSheetL10n.translate("Couldn't insert \"%s\" here - open its guide page from the Manual instead.") % title, true)


func _on_ace_params_confirmed(definition: ACEDefinition, values: Dictionary, context: Dictionary) -> void:
	_ace_apply._on_ace_params_confirmed(definition, values, context)


## The Compare dialog confirmed. It answers with an ACE ID rather than a definition, because
## which of the five comparison conditions the row becomes is exactly what the dialog decides; the
## row is then applied through the ordinary path, so undo, replace-in-place and the picker's context
## all behave as they do for any other condition.
func _on_compare_confirmed(ace_id: String, params: Dictionary, negated: bool, context: Dictionary) -> void:
	_ace_apply._on_compare_confirmed(ace_id, params, negated, context)


func _on_row_drop_requested(source_row: EventRowData, target_row: EventRowData, drop_mode: String = "before", copy_mode: bool = false) -> void:
	# A group's end line is not a row of the sheet: dropping it moves where the group ends.
	if _is_group_end_line(source_row) and _variable_gestures.drop_group_end(source_row, target_row, drop_mode):
		return
	_ace_apply._on_row_drop_requested(source_row, target_row, drop_mode, copy_mode)


## True for the line an `@export_group("")` the lift put on a member draws as.
static func _is_group_end_line(row_data: EventRowData) -> bool:
	return row_data != null and not row_data.spans.is_empty() and row_data.spans[0].metadata is Dictionary \
		and (row_data.spans[0].metadata as Dictionary).has("group_end_owner")


var _raw_code_dialog: ConfirmationDialog = null
var _raw_code_edit: CodeEdit = null
var _raw_code_target: RawCodeRow = null
var _raw_code_in_flow: bool = false
var _raw_code_hint: Label = null
var _raw_code_lint_label: Label = null

# ── "Open in Godot" ──────────────────────────────────────────────────────────
# Hands GDScript to Godot's own script editor - always a REAL file: a custom-ACE provider script, or
# a code-backed sheet's .gd source (which the block/generated actions compile to and then open).
# Sheets with no .gd source (.tres) have nothing to open, so those actions nudge the user to Save As.

# ── GDScript provenance panel ────────────────────────────────────────────────
# Read-only side panel showing the generated GDScript; selecting a sheet row highlights the
# exact lines it compiles to (sheet → code provenance, via the compiler's source_map).
var _code_edit: CodeEdit = null
var _code_source_map: Array = []
var _code_panel_highlight: Vector2i = Vector2i(-1, -1)
const CODE_PANEL_HIGHLIGHT_COLOR := Color(0.35, 0.55, 0.95, 0.18)


func _refresh_anatomy_panel() -> void:
	_code_panel_glue.refresh_anatomy_panel()


func is_code_panel_visible() -> bool:
	return _side_panel != null and _side_panel.visible



func goto_generated_line(line: int) -> void:
	_code_panel_glue.goto_generated_line(line)



func _on_data_class_field_edit_requested(raw_row: Resource, field_index: int, part: String, current_text: String) -> void:  # viewport data_class_field_edit_requested
	_inline_params.on_data_class_field_edit_requested(raw_row, field_index, part, current_text)



func _ensure_raw_code_dialog() -> void:
	_ui_builder.ensure_raw_code_dialog()



## The current line's text up to the caret (what context completion/hints parse).
static func _text_before_caret(edit: CodeEdit) -> String:
	return edit.get_line(edit.get_caret_line()).substr(0, edit.get_caret_column())


# ── Visual theme editor → dock/theme_manager.gd ────────────────────────────────
# menu_bar.gd's View menu opens the editor; theme_editor_dialog.gd's "Apply To Current Sheet" reaches
# apply_theme_style via _dock.has_method("apply_theme_style") + _dock.call("apply_theme_style", …), so
# both keep dock delegates.
func _open_theme_editor() -> void:  # menu_bar.gd View menu
	_theme_manager._open_theme_editor()


func apply_theme_style(style: EventSheetEditorStyle) -> void:  # theme_editor_dialog.gd Apply-To-Current-Sheet
	_theme_manager.apply_theme_style(style)


func open_theme_file(path: String) -> void:  # the FileSystem's Edit in Theme Editor
	_theme_manager.open_theme_file(path)

# ── Inspector per-row param edits ───────────────────────────────────


## The Inspector's "Selected ACE" section delegates writes here: the dock owns the
## undoable sheet edit and the viewport refresh.
func _on_exposed_row_param_changed(target: Resource, param_id: String, value: Variant) -> void:
	if target == null or param_id.is_empty():
		return
	var changed: bool = _perform_undoable_sheet_edit("Edit Param (Inspector)", func() -> bool:
		var params: Dictionary = target.get("params")
		params[param_id] = value
		target.set("params", params)
		return true
	)
	if changed:
		_refresh_after_edit()
		_mark_dirty("Parameter updated from the Inspector.")


# ── Enum / Signal / Match row editors → dock/struct_row_dialogs.gd ──
func _open_enum_dialog(enum_resource: Resource) -> void:  # viewport enum_edit_requested
	_open_block_editor(enum_resource)


func _open_signal_dialog(signal_resource: Resource) -> void:  # viewport signal_edit_requested
	_open_block_editor(signal_resource)


## THE block edit dispatcher: every registered kind may own its editor (kind.edit returns
## true); anything else built on CustomBlockRow gets the generic schema dialog. Built-ins
## (enum, signal) and pack kinds dispatch identically - the registry is the single seam.
func _open_block_editor(entry: Resource) -> void:
	var kind: EventSheetBlockKind = EventSheetBlockRegistry.kind_for(entry)
	if kind != null and kind.edit(self, entry):
		return
	if entry is CustomBlockRow:
		_custom_block_dialog.open_edit(entry)


# Custom Block API rows (dock/custom_block_dialog.gd): edit on double-click, add from the Add menu.
func _open_custom_block_dialog(block_resource: Resource) -> void:  # viewport custom_block_edit_requested
	_open_block_editor(block_resource)


func _open_custom_block_add(kind_id: String) -> void:  # Add menu
	_custom_block_dialog.open_add(kind_id)


func _open_match_dialog(match_resource: Resource) -> void:  # viewport match_edit_requested
	var view: EventSheetViewport = _active_view()
	var arm: Resource = view.take_match_arm() if view != null else null
	_struct_rows.open_match_dialog(match_resource, null, arm)


# ── Rename refactoring (variable rename engine + "Rename Everywhere" dialog) → event_sheet_rename_refactor.gd ──
func _rename_variable_references(old_name: String, new_name: String) -> int:  # variables tree (2 sites)
	return _rename.rename_variable_references(old_name, new_name)


## The muted line an inline rename shows before anything is written: what committing will
## rewrite, counted across the open tabs and the project, and the two keys that finish or abandon it.
## Asked once as the field opens (the count is of the OLD name, so typing cannot change it).
func _variable_rename_note(variable_name: String) -> String:
	if variable_name.strip_edges().is_empty():
		return ""
	return load(FIND_REFERENCES_PATH).inline_rename_note(
		load(FIND_REFERENCES_PATH).find_in_project_rows(
			variable_name, load(FIND_REFERENCES_PATH).open_sheets_of(self)))


func _variable_rename_refusal(old_name: String, new_name: String) -> String:
	var refusal: String = _rename.clash_line(old_name, new_name)
	if not refusal.is_empty():
		_set_status(refusal, true)
	return refusal


func _rename_in_includers(old_name: String, new_name: String, candidate_paths: PackedStringArray) -> PackedStringArray:  # tedium_test
	return _rename.rename_in_includers(old_name, new_name, candidate_paths)


# ── Variables manager (global/local/tree variable authoring + usage scan) → dock/variables_manager.gd ──
# Thin delegates preserve the original public names/signatures so callers and tests don't change.
static func _tree_group_attributes(source: Dictionary) -> Dictionary:  # variable_group_roundtrip_test (static, by class name)
	return load(VARIABLES_MANAGER_PATH)._tree_group_attributes(source)


func _on_variable_dialog_confirmed(var_name: String, type_name: String, default_value: Variant, scope: String, context: Dictionary = {}, is_constant: bool = false, exported: bool = true, combo_options: PackedStringArray = PackedStringArray(), attributes: Dictionary = {}, onready: bool = false, is_static: bool = false) -> void:  # _variable_dlg.variable_confirmed
	_variables._on_variable_dialog_confirmed(var_name, type_name, default_value, scope, context, is_constant, exported, combo_options, attributes, onready, is_static)


func _on_add_global_variable_requested() -> void:
	_variables._on_add_global_variable_requested()


func _on_add_project_global_requested() -> void:  # Add ▸ Global Variable… (V)
	# With a group head selected, V means what it means everywhere else: "declare something
	# HERE". Here is the group, so the variable is one of its locals rather than a project global.
	var selected: Resource = _active_view().get_selected_context().get("source_resource", null) if _active_view() != null else null
	if selected is EventGroup:
		_context_row = _active_view().get_selected_context().get("row_data", _context_row)
		_add_group_local_variable_for(selected as EventGroup)
		return
	_global_variables.open()


## The Add variable dialog was confirmed with Scope ▸ Global: the answers it collected go to the
## global writer, which opens the chosen autoload and adds the line there in one undo step.
func _on_variable_dialog_global_requested(var_name: String, type_name: String, value_text: String, target: Dictionary) -> void:  # _variable_dlg.project_global_requested
	_global_variables.add_global(var_name, type_name, value_text, target)


func _on_viewport_variable_edit_requested(row_data: EventRowData, metadata: Dictionary) -> void:
	_variables._on_viewport_variable_edit_requested(row_data, metadata)


func _create_variable_quickfix(variable_name: String) -> bool:
	return _variables._create_variable_quickfix(variable_name)


# ── Multi-view: split view (same sheet, two panes - VSCode-style) → dock/multi_view_manager.gd ──
# The split widgets + split-pane lifecycle live on _multi_view; the view-access core below
# (_active_view / _active_viewport_ref / _mirroring_selection) stays here because it's shared by
# the primary, split, AND detached panes. The split methods keep one-line delegates further down.
# The pane whose selection drives selection-based ops (toolbar copy/paste, Ctrl+/,
# Alt+arrows, dialogs opened from the toolbar). Updated whenever a pane's selection
# changes; falls back to the primary.
var _active_viewport_ref: EventSheetViewport = null


func _active_view() -> EventSheetViewport:
	if _active_viewport_ref != null and is_instance_valid(_active_viewport_ref):
		return _active_viewport_ref
	return _viewport


## A plain left press in the workspace's side margins - the closed side panel's rail on the left
## and the strip of the scroll area the sheet does not cover - is a press outside every event and
## variable, so it clears the selection the way a press on the empty canvas does. Those strips are
## the dock's own controls, not part of the sheet's canvas, so the canvas never sees the press.
## Focus goes to the sheet, because a selection cleared while focus sat elsewhere would leave Delete
## to Godot's scene tree. Ctrl, Shift and Meta presses change nothing, and a press the sheet itself
## covers (it handles those) is ignored.
func _on_workspace_margin_gui_input(event: InputEvent, source: Control = null) -> void:
	if not margin_press_clears_selection(event):
		return
	var view: EventSheetViewport = _active_view()
	if view == null or not is_instance_valid(view) or not view.is_inside_tree():
		return
	# The press lands in the receiving control's own coordinates; the sheet is asked about the same
	# point in the window's.
	var press_at: Vector2 = (event as InputEventMouseButton).position
	if source != null and source.is_inside_tree():
		press_at = source.get_global_transform() * press_at
	if view.get_global_rect().has_point(press_at):
		return
	view.clear_selection()
	view.grab_focus()


## Whether an event is the plain left press that clears the selection from a side margin: a left
## button going down with no Ctrl, Shift, Alt or Meta.
static func margin_press_clears_selection(event: InputEvent) -> bool:
	var press: InputEventMouseButton = event as InputEventMouseButton
	if press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT:
		return false
	return not (press.ctrl_pressed or press.shift_pressed or press.meta_pressed or press.alt_pressed)


# ── Go to window (Ctrl+P): symbols, sheets, docs and error lines → dock/command_palette.gd ──
# A thin delegate keeps the shortcut caller's name. The commands themselves are Godot's own Command
# Palette (Ctrl+Shift+P): _register_godot_palette_commands puts the plugin's there.
func _open_command_palette() -> void:  # Ctrl+P shortcut (_gui_input)
	_command_palette._open_command_palette()


## Puts every command the plugin has on Godot's own Command Palette, through the registry that
## EventSheets.register_palette_command writes (which forwards each entry there). Run once, as the dock
## is built, so the entries are there before the first sheet opens.
func _register_godot_palette_commands() -> void:
	# Each is a lambda made here, so it belongs to this dock and the registry takes it back when the
	# dock goes, and each reaches its helper when it runs rather than when it is registered.
	var commands: Array[Dictionary] = [
		{"title": "New Sheet…", "run": func() -> void: _open_template_menu()},
		{"title": "Open Sheet…", "run": func() -> void: _on_open_requested()},
		{"title": "Save Sheet", "run": func() -> void: _sheet_io._on_save_requested()},
		{"title": "Save Sheet As…", "run": func() -> void: _sheet_io._on_save_as_requested()},
		{"title": "Export Generated GDScript…", "run": func() -> void: _sheet_io._export_gdscript_requested()},
		{"title": "Run Scene", "run": func() -> void: _run_from_sheet()},
		{"title": "Add Event", "run": func() -> void: _add_rows.on_add_event_requested()},
		{"title": "Add Condition", "run": func() -> void: _add_rows.on_add_condition_requested()},
		{"title": "Add Action", "run": func() -> void: _add_rows.on_add_action_requested()},
		{"title": "Add Global Variable…", "run": func() -> void: _on_add_global_variable_requested()},
		{"title": "Add Function…", "run": func() -> void: _open_function_dialog()},
		{"title": "Go to event… (Ctrl+G)", "run": func() -> void: _open_go_to_event_dialog()},
		{"title": "Outline (groups / regions / functions)…", "run": func() -> void: _open_outline_panel()},
		{"title": "Toggle GDScript Panel", "run": func() -> void: _code_panel_glue.toggle_code_panel()},
		{"title": "What Changed Since Save…", "run": func() -> void: _sheet_diff.open()},
		{"title": "Toggle Simple Mode", "run": func() -> void: set_simple_mode(not _simple_mode)},
		{"title": "Zoom In", "run": func() -> void: _on_zoom_in_requested()},
		{"title": "Zoom Out", "run": func() -> void: _on_zoom_out_requested()},
		{"title": "Sheet Type…", "run": func() -> void: _open_sheet_type_dialog()},
		{"title": "Export Addon Pack…", "run": func() -> void: _export_pack._export_addon_pack()},
		{"title": "Open Welcome", "run": func() -> void: show_welcome()},
		{"title": "Start the Tour", "run": func() -> void: start_tour()},
	]
	for command: Dictionary in commands:
		DOCK_REGISTRY.register_palette_command(str(command["title"]), command["run"])


## True when beginner-friendly Simple mode is active (advanced/code menu entries hidden).
func is_simple_mode() -> bool:
	return _simple_mode


## Toggle/set Simple mode: persists the choice per-project, updates the View-menu check,
## and rebuilds the context menus so the next right-click reflects the new surface.
func set_simple_mode(enabled: bool) -> void:
	_simple_mode = enabled
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		var settings: EditorSettings = EditorInterface.get_editor_settings()
		if settings != null:
			settings.set_project_metadata("eventsheets", "simple_mode", enabled)
	_show_simple_mode()
	_set_status("Simple mode ON - advanced entries hidden." if enabled else "Expert mode - all entries shown.")


## Brings everything built already in line with the flag: the tick, the reading lens and the gates.
func _show_simple_mode() -> void:
	if _view_popup != null:
		var idx: int = _view_popup.get_item_index(11)
		if idx >= 0:
			_view_popup.set_item_checked(idx, _simple_mode)
	# Simple Mode doubles as the READING lens: body comments render as italic captions (intent
	# first, mechanics under it) on every open view. View state only - toggling back restores
	# the programmer look instantly and no row is touched.
	for reading_view: EventSheetViewport in _multi_view.all_views():
		if reading_view != null:
			reading_view.set_reading_mode(_simple_mode)
	_apply_simple_mode_gates()


## Applies Simple Mode to the always-visible surfaces it gates: the Add menu's code item disables
## with a pointer to the toggle, the Properties bar closes, and the project-level bars re-resolve.
## Simple Mode does NOT touch the toolbar strip - the strip rests by itself, so hiding one of its
## buttons for a beginner would only make two calm strips that disagree about what is on them.
## (The picker and the right-click menus apply their own gates when they open.)
func _apply_simple_mode_gates() -> void:
	if _simple_mode or (_view_popup != null and _view_popup.has_meta(&"simple_menus")):
		load("res://addons/eventsheet/editor/dock/simple_menus.gd").apply(self)
	# Simple mode is the audience flag, so it is what decides these two by default. An
	# explicit View-menu choice still wins; these only re-resolve the "nobody said" case.
	_beginner_toolbar.apply_visibility()
	# Simple Mode pins the variable dial at the sentence. Expert mode does not push it back:
	# the reader's own choice of dial is theirs to keep.
	if _simple_mode:
		set_variable_row_view(EventSheetCodeEcho.VIEW_SENTENCE)
	if _add_menu_popup != null:
		var code_index: int = _add_menu_popup.get_item_index(4)
		if code_index >= 0:
			_add_menu_popup.set_item_disabled(code_index, _simple_mode)
			# The pointer names where the flag actually lives. It said "(toolbar)" back when Simple
			# Mode was a pill on the strip; the pill left, so a reader following that word looked
			# for a control the strip does not have.
			_add_menu_popup.set_item_tooltip(code_index, EventSheetL10n.translate("Turn off Simple Mode (Menu ▸ View ▸ Simple Mode) to add script blocks.") if _simple_mode else "")


## The choice kept for this project; without an editor to ask, the one this dock holds.
func _saved_simple_mode() -> bool:
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return _simple_mode
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	return settings != null and bool(settings.get_project_metadata("eventsheets", "simple_mode", false))


## Runs once the menus and the sheet are built, so a kept Simple Mode is shown on them here.
func _load_simple_mode_preference() -> void:
	_simple_mode = _saved_simple_mode()
	if _simple_mode:
		_show_simple_mode()
		_set_status("")
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return
	# Row density rides the same startup read: applied before the first layout, so a
	# Compact-preferring project never flashes Comfortable.
	_apply_compact_rows_pref()
	_apply_humanized_names_pref()
	_apply_familiar_words_pref()
	_apply_patterns_lens_pref()
	_apply_trigger_icons_pref()
	_apply_variable_marks_prefs()
	_apply_hover_add_links_pref()
	# The sheet zoom rides the same startup read: it belongs to the layout, so the first sheet
	# opens at the size the last one was being read at.
	_apply_sheet_zoom_pref()


## Declutter toggle: show/hide the trailing "+ Add event…" affordance rows across every
## live view, and reflect the new state in the View menu checkbox.
## View > Object Icons: show/hide the icons before object/module names (rows + group folders).
## Icons live in span metadata, so a rebuild (set_sheet) applies the flip; the icon cache stays
## warm for flipping back.
## View > Event Numbers: event rows show their stable event-sheet number (sheet order) in the
## gutter (default); off restores the flat row index on every row.
func _toggle_event_numbers(view_popup: PopupMenu) -> void:
	var show_numbers: bool = true
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		view.show_event_numbers = not view.show_event_numbers
		show_numbers = view.show_event_numbers
		view.queue_redraw()
	if view_popup != null:
		view_popup.set_item_checked(view_popup.get_item_index(16), show_numbers)


## Go to Event N (the Command Palette entry): jump to the stable event number.
func _open_go_to_event_dialog() -> void:
	if _current_sheet == null:
		_set_status("Open a sheet first.", true)
		return
	var number_edit: SpinBox = SpinBox.new()
	number_edit.min_value = 1
	number_edit.max_value = 99999
	load(SMALL_PROMPT_PATH).open(self, {
		"title": EventSheetL10n.translate("Go to which event?"),
		"say": EventSheetL10n.translate("Shows the event with this number and selects it."),
		"body": EventSheetPopupUI.form_row(EventSheetL10n.translate("Event number"), number_edit),
		"main": EventSheetL10n.translate("Go"),
		"on_main": func() -> void:
			var target: EventRow = EventSheetViewport.event_by_number(_current_sheet.events,
				_viewport.model_event_number(int(number_edit.value)) if _viewport != null else int(number_edit.value), _current_sheet.functions)
			if target == null:
				_set_status(EventSheetL10n.translate("There is no event %d.") % int(number_edit.value), true)
			elif _viewport != null:
				_viewport.reveal_resource(target)
				_viewport.select_resource(target),
	})
	number_edit.get_line_edit().grab_focus()


## True when the object-name column is ALIGNED (a fixed width, so every row's text starts at the same
## edge) rather than in flow mode, where the text follows each label. Read by the View menu to seed
## its check mark; the conditions lane is the one asked, since the toggle moves both together.
## View ▾ "Compact Rows": Comfortable (default, byte-identical to the pre-toggle layout) or
## Compact - EventSheetPalette.row_density() shrinks line padding, the row-height floor and the
## event-block gap, never the text (theme font) and never the chrome (ui_scale). Per-project,
## per-user (editor metadata, not repo state).
func _compact_rows_enabled() -> bool:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		return bool(EditorInterface.get_editor_settings().get_project_metadata("eventsheets", "compact_rows", false))
	return false


func _apply_compact_rows_pref() -> void:
	EventSheetPalette.set_row_density(EventSheetPalette.COMPACT_ROW_DENSITY if _compact_rows_enabled() else 1.0)


func _toggle_compact_rows(view_popup: PopupMenu) -> void:
	var compact: bool = not _compact_rows_enabled()
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		EditorInterface.get_editor_settings().set_project_metadata("eventsheets", "compact_rows", compact)
	EventSheetPalette.set_row_density(EventSheetPalette.COMPACT_ROW_DENSITY if compact else 1.0)
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		# Geometry changed, spans did not - the same invalidation a live column drag uses.
		view._update_layout_style_signature(view._get_font_size())
		view._layout_cache.clear()
		view.queue_redraw()
	if view_popup != null:
		var item_index: int = view_popup.get_item_index(19)
		if item_index >= 0:
			view_popup.set_item_checked(item_index, compact)
	_set_status("Compact rows - more events on screen, same text size." if compact
		else "Comfortable rows - the default breathing room.")


## View ▾ "Humanized Names". Three states, two of them the user's: AUTO (nothing stored, the
## default) reads names exactly as written everywhere, and an explicit choice, once made, applies
## everywhere and persists per-project per-user (editor metadata, not repo state), exactly like
## Compact Rows. Stored as an int so "no choice yet" stays distinguishable from "off".
const HUMANIZED_NAMES_AUTO := -1


func _humanized_names_override() -> int:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		return int(EditorInterface.get_editor_settings().get_project_metadata("eventsheets", "humanized_names", HUMANIZED_NAMES_AUTO))
	return HUMANIZED_NAMES_AUTO


## What the View menu's check mark shows: the lens as it is actually running right now, which
## under AUTO is whatever the current view resolves it to.
func _humanized_names_enabled() -> bool:
	if _viewport != null:
		return _viewport.humanize_names_enabled()
	return _humanized_names_override() == 1


func _apply_humanized_names_pref() -> void:
	var stored: int = _humanized_names_override()
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.humanize_names_override = stored


func _toggle_humanized_names(view_popup: PopupMenu) -> void:
	var humanized: bool = not _humanized_names_enabled()
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		EditorInterface.get_editor_settings().set_project_metadata("eventsheets", "humanized_names", 1 if humanized else 0)
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		view.humanize_names_override = 1 if humanized else 0
		# Names are baked into span TEXT at build time, so the lens needs a span rebuild, not a
		# redraw - the same reason Object Icons re-sets the sheet rather than queueing a repaint.
		view.set_sheet(_current_sheet)
	if view_popup != null:
		var item_index: int = view_popup.get_item_index(20)
		if item_index >= 0:
			view_popup.set_item_checked(item_index, humanized)
	_set_status("Humanized names - variables read as words; the raw name is on hover." if humanized
		else "Raw names - variables read exactly as they are spelled in the file.")


## View ▾ "Familiar Words". OFF by default and stored as a plain on/off (unlike the
## humanized-names lens, which has an AUTO state): this one does not respell the user's own names, it
## swaps a handful of Godot nouns for the words other event-sheet editors use - scene becomes
## layout, pausing becomes a time scale of 0, a CanvasLayer becomes a layer - with the Godot word
## still on hover. Persisted per project per user in editor metadata, exactly like Compact Rows.
func _familiar_words_enabled() -> bool:
	if _viewport != null:
		return _viewport.familiar_words_enabled()
	return _stored_familiar_words()


## Whether the sheet NAMES the patterns its readings claimed. On by default, because naming
## the pattern is the teaching moment and a beginner is exactly who needs it; turning it off shows
## the plain statement sentences underneath, which is how a doubter checks the claim. Persisted per
## project per user in editor metadata, exactly like Familiar Words.
func _patterns_lens_enabled() -> bool:
	if _viewport != null:
		return _viewport.patterns_lens_enabled()
	return _stored_patterns_lens()


func _stored_patterns_lens() -> bool:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		return bool(EditorInterface.get_editor_settings().get_project_metadata("eventsheets", "patterns_lens", true))
	return true


func _apply_patterns_lens_pref() -> void:
	var stored: bool = _stored_patterns_lens()
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.patterns_lens = stored


func _toggle_patterns_lens(view_popup: PopupMenu) -> void:
	var showing: bool = not _patterns_lens_enabled()
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		EditorInterface.get_editor_settings().set_project_metadata("eventsheets", "patterns_lens", showing)
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		view.patterns_lens = showing
		# The chip is a SPAN built at row-build time, so the lens needs a span rebuild rather than a
		# redraw - the same reason the Familiar Words toggle re-sets the sheet.
		view.set_sheet(_current_sheet)
	if view_popup != null:
		var item_index: int = view_popup.get_item_index(27)
		if item_index >= 0:
			view_popup.set_item_checked(item_index, showing)
	_set_status("Patterns - an event that is a known shape says which one, and its hover says why." if showing
		else "Patterns off - every event reads as its own plain sentences.")


func _stored_familiar_words() -> bool:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		return bool(EditorInterface.get_editor_settings().get_project_metadata("eventsheets", "familiar_words", false))
	return false


func _apply_familiar_words_pref() -> void:
	var stored: bool = _stored_familiar_words()
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.familiar_words = stored


func _toggle_familiar_words(view_popup: PopupMenu) -> void:
	var familiar: bool = not _familiar_words_enabled()
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		EditorInterface.get_editor_settings().set_project_metadata("eventsheets", "familiar_words", familiar)
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		view.familiar_words = familiar
		# The words are baked into span TEXT at build time, so the glossary needs a span rebuild, not
		# a redraw - the same reason the humanized-names toggle re-sets the sheet.
		view.set_sheet(_current_sheet)
	if view_popup != null:
		var item_index: int = view_popup.get_item_index(21)
		if item_index >= 0:
			view_popup.set_item_checked(item_index, familiar)
	_set_status("Familiar words - layout, every tick, time scale, layer; the Godot word is on hover." if familiar
		else "Godot words - scenes, pausing and CanvasLayers read by their Godot names.")


func _object_columns_aligned() -> bool:
	if _viewport == null:
		return false
	var event_style: EventSheetEventStyle = _viewport._get_event_style()
	# No style means nothing is aligned. Reporting "aligned" here made the first click of the toggle
	# switch TO flow on a sheet that was never aligned - the two functions must agree on what null is.
	return event_style != null and event_style.condition_object_column_width > 0


## View ▾ "Aligned Object Columns": flips the event-sheet object column between ALIGNED (the default -
## every row's text starts at the same edge, so a sheet scans as a table) and FLOW (each row's text
## follows its own object name, so it starts somewhere different on every row). The condition lane is
## written through the same handler a divider DRAG uses, so a default-themed sheet is promoted to a
## concrete style, persisted and marked dirty exactly as dragging the column would; the actions lane
## then rides that same promoted style. A hand-dragged width is what turning it back on restores to.
func _toggle_object_column_alignment(view_popup: PopupMenu) -> void:
	if _viewport == null:
		return
	var aligning: bool = not _object_columns_aligned()
	var width: int = EventSheetPalette.OBJECT_COLUMN_WIDTH if aligning else 0
	if _current_sheet == null:
		_set_status("Open a sheet first - there is nothing to store the column setting on.", true)
		return
	_on_viewport_object_column_width_changed("condition", width)
	if _current_sheet.editor_style != null:
		_current_sheet.editor_style.get_event_style().action_object_column_width = width
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		var view_style: EventSheetEventStyle = view._get_event_style()
		if view_style != null:
			view_style.condition_object_column_width = width
			view_style.action_object_column_width = width
		# Geometry changed, spans did not - the same invalidation the live column drag uses.
		view._update_layout_style_signature(view._get_font_size())
		view._layout_cache.clear()
		view.queue_redraw()
	if view_popup != null:
		var aligned_index: int = view_popup.get_item_index(18)
		if aligned_index >= 0:
			view_popup.set_item_checked(aligned_index, aligning)
	_set_status(
		"Object columns aligned - every row's text starts at the same edge."
		if aligning
		else "Object columns flow - each row's text follows its own object name."
	)


## View ▾ "Reset Lane Split": the conditions/actions boundary back where the theme put it. The
## divider is dragged from the column header band, so the way back to the default cannot be another
## gesture on that same band - it is a menu item, and it writes through the very handler a finished
## drag writes through, so a default-themed sheet is promoted and marked dirty exactly the same way.
func _reset_lane_split() -> void:
	if _viewport == null:
		return
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		view.reset_lane_split()
	_set_status("Lane split reset - conditions and actions are back at the theme's own share.")


func _toggle_object_icons(view_popup: PopupMenu) -> void:
	var show_icons: bool = true
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		view.show_object_icons = not view.show_object_icons
		show_icons = view.show_object_icons
		view.set_sheet(_current_sheet)
	if view_popup != null:
		var icons_index: int = view_popup.get_item_index(15)
		if icons_index >= 0:
			view_popup.set_item_checked(icons_index, show_icons)
	_set_status("Object icons shown." if show_icons else "Object icons hidden (text-only sheet).")


## View > Trigger Icons: the small mark beside an event's number that says how the event is started
## - once when ready, every tick, every physics tick, on input, on a signal. It is drawn in the
## margin every event row already reserves, so flipping it is a redraw, never a rebuild, and no row
## moves. On by default; persisted per project per user in editor metadata, like Patterns.
func _trigger_icons_enabled() -> bool:
	if _viewport != null:
		return _viewport.show_trigger_icons
	return _stored_trigger_icons()


func _stored_trigger_icons() -> bool:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		return bool(EditorInterface.get_editor_settings().get_project_metadata("eventsheets", "trigger_icons", true))
	return true


func _apply_trigger_icons_pref() -> void:
	var stored: bool = _stored_trigger_icons()
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.show_trigger_icons = stored


func _toggle_trigger_icons(view_popup: PopupMenu) -> void:
	var showing: bool = not _trigger_icons_enabled()
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		EditorInterface.get_editor_settings().set_project_metadata("eventsheets", "trigger_icons", showing)
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		view.show_trigger_icons = showing
		view.queue_redraw()
	if view_popup != null:
		var item_index: int = view_popup.get_item_index(EventSheetMenuBar.TRIGGER_ICONS_VIEW_ID)
		if item_index >= 0:
			view_popup.set_item_checked(item_index, showing)
	_set_status(EventSheetL10n.translate("Trigger icons shown - each event says how it is started.") if showing
		else EventSheetL10n.translate("Trigger icons hidden."))


## View > Value Glyphs and View > Variable Badges: how a variable row DRAWS its type, its value and
## its note, and the icon tiles at its right. Both take room on the row, so flipping one rebuilds the
## rows (the words never change, only the room the pictures take). On by default; persisted per
## project per user in editor metadata, like Trigger Icons.
func _value_glyphs_enabled() -> bool:
	if _viewport != null:
		return _viewport.show_value_glyphs
	return _stored_view_flag("value_glyphs")


func _variable_badges_enabled() -> bool:
	if _viewport != null:
		return _viewport.show_variable_badges
	return _stored_view_flag("variable_badges")


func _stored_view_flag(key: String) -> bool:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		return bool(EditorInterface.get_editor_settings().get_project_metadata("eventsheets", key, true))
	return true


func _apply_variable_marks_prefs() -> void:
	var glyphs: bool = _stored_view_flag("value_glyphs")
	var badges: bool = _stored_view_flag("variable_badges")
	var included: bool = _stored_view_flag("included_variables")
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.show_value_glyphs = glyphs
			view.show_variable_badges = badges
			view.show_included_variables = included


func _toggle_value_glyphs(view_popup: PopupMenu) -> void:
	var showing: bool = not _value_glyphs_enabled()
	_set_variable_marks_flag("value_glyphs", showing, view_popup, EventSheetMenuBar.VALUE_GLYPHS_VIEW_ID)
	_set_status(EventSheetL10n.translate("Value glyphs shown - variables draw their values as the Inspector does.") if showing
		else EventSheetL10n.translate("Value glyphs hidden."))


func _toggle_variable_badges(view_popup: PopupMenu) -> void:
	var showing: bool = not _variable_badges_enabled()
	_set_variable_marks_flag("variable_badges", showing, view_popup, EventSheetMenuBar.VARIABLE_BADGES_VIEW_ID)
	_set_status(EventSheetL10n.translate("Variable badges shown.") if showing
		else EventSheetL10n.translate("Variable badges hidden."))


## View > Included Variables: the included sheet's own variables, read-only under each Include bar.
## They are rows, so flipping it rebuilds the rows. On by default; persisted like the marks above.
func _included_variables_enabled() -> bool:
	if _viewport != null:
		return _viewport.show_included_variables
	return _stored_view_flag("included_variables")


func _toggle_included_variables(view_popup: PopupMenu) -> void:
	var showing: bool = not _included_variables_enabled()
	_set_variable_marks_flag("included_variables", showing, view_popup, EventSheetMenuBar.INCLUDED_VARIABLES_VIEW_ID)
	_set_status(EventSheetL10n.translate("Included variables shown under each Shared sheet line.") if showing
		else EventSheetL10n.translate("Included variables hidden."))


func _set_variable_marks_flag(key: String, showing: bool, view_popup: PopupMenu, item_id: int) -> void:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		EditorInterface.get_editor_settings().set_project_metadata("eventsheets", key, showing)
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		if key == "value_glyphs":
			view.show_value_glyphs = showing
		elif key == "included_variables":
			view.show_included_variables = showing
		else:
			view.show_variable_badges = showing
		view.rebuild_rows()
	if view_popup != null:
		var item_index: int = view_popup.get_item_index(item_id)
		if item_index >= 0:
			view_popup.set_item_checked(item_index, showing)


## View > Add Links On Hover: "Add condition" and "Add action" as link words under the lanes of the
## event under the pointer, and nowhere else. The add spans are the same either way, so flipping it is
## a redraw; off paints them as the pills they were. On by default; persisted like Trigger Icons.
func _hover_add_links_enabled() -> bool:
	if _viewport != null:
		return _viewport.show_hover_add_links
	return _stored_view_flag("hover_add_links")


func _apply_hover_add_links_pref() -> void:
	var stored: bool = _stored_view_flag("hover_add_links")
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.show_hover_add_links = stored


func _toggle_hover_add_links(view_popup: PopupMenu) -> void:
	var showing: bool = not _hover_add_links_enabled()
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		EditorInterface.get_editor_settings().set_project_metadata("eventsheets", "hover_add_links", showing)
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		view.show_hover_add_links = showing
		view.queue_redraw()
	if view_popup != null:
		var item_index: int = view_popup.get_item_index(EventSheetMenuBar.HOVER_ADD_LINKS_VIEW_ID)
		if item_index >= 0:
			view_popup.set_item_checked(item_index, showing)
	_set_status(EventSheetL10n.translate("Add links shown on the event under the pointer.") if showing
		else EventSheetL10n.translate("Add links drawn as before: on hover, on the selected event and under an empty lane."))


func _toggle_add_event_rows(view_popup: PopupMenu) -> void:
	var show_rows: bool = true
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		view.show_add_event_footers = not view.show_add_event_footers
		show_rows = view.show_add_event_footers
		view.set_sheet(_current_sheet)
	if view_popup != null:
		var idx: int = view_popup.get_item_index(9)
		if idx >= 0:
			view_popup.set_item_checked(idx, show_rows)
	_set_status("Add-event rows shown." if show_rows else "Add-event rows hidden for a cleaner sheet.")


func _connect_view_signals(view: EventSheetViewport) -> void:  # also reused by the detached pane below
	_multi_view._connect_view_signals(view)


func _open_row_in_split(row_data: EventRowData) -> void:
	_multi_view._open_row_in_split(row_data)

# ── Multi-view: detached window (a pane on another monitor) ────────────────────────
var _detached_window: Window = null
var _detached_viewport: EventSheetViewport = null


## Toggles a floating OS window hosting another full-editing pane over the same sheet -
## drag it to a second monitor while debugging. Same shared state + refresh bus as the
## split pane.
func _toggle_detached_view() -> void:
	if _detached_window != null:
		_close_detached_view()
		_set_status("Detached view closed.")
		return
	if _viewport == null:
		return
	_detached_window = Window.new()
	_detached_window.title = "Event Sheet - detached view"
	_detached_window.size = Vector2i(960, 640)
	_detached_window.close_requested.connect(_close_detached_view)
	var detached_scroll: ScrollContainer = ScrollContainer.new()
	detached_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_detached_window.add_child(detached_scroll)
	_detached_viewport = EventSheetViewport.new()
	_detached_viewport.name = "EventSheetDetachedViewport"
	_detached_viewport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detached_viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detached_viewport.set_ace_registry(_ace_registry)
	_detached_viewport.adopt_shared_state(_viewport.get_shared_state())
	# The gutter lenses are per-pane flags; a new pane inherits the choices already made.
	_detached_viewport.show_hit_counts = _viewport.show_hit_counts
	_detached_viewport.show_costs = _viewport.show_costs
	detached_scroll.add_child(_detached_viewport)
	_connect_view_signals(_detached_viewport)
	add_child(_detached_window)
	_detached_viewport.set_sheet(_current_sheet)
	if is_inside_tree():
		EventSheetWindowPlacement.popup_centered(_detached_window, Vector2i(960, 640))
	_set_status("Detached view opened - drag it anywhere; both panes edit the same sheet.")


func _close_detached_view() -> void:
	if _detached_window == null:
		return
	if _active_viewport_ref == _detached_viewport:
		_active_viewport_ref = null
	_detached_window.queue_free()
	_detached_window = null
	_detached_viewport = null

# ── Multi-view: linked panes (follow selection) ─────────────────────────────────────
var _linked_views: bool = false
var _mirroring_selection: bool = false


## Toggles follow-selection: selecting a row in one pane scrolls/selects it in the
## others - e.g. keep the split zoomed out as an overview and click rows to focus them
## in the detail pane.
func _toggle_linked_views() -> void:
	_linked_views = not _linked_views
	_set_status("Linked panes: selection now follows across views." if _linked_views else "Panes unlinked.")


# ── Godot-feel: find bar, keyboard row ops, editor-native defaults ─# ── Godot-feel: find bar, keyboard row ops, editor-native defaults ─# ── Godot-feel: find bar, keyboard row ops, editor-native defaults ────────────────────
var _find_bar: HFlowContainer = null
var _lens_button: Button = null


var _replace_object_dialog: AcceptDialog = null


## Replace Object References (the event-sheet gesture, param-aware): pick a reference the
## selection actually uses, give the new one, and every matching token across the selected
## rows' params, With-Node scopes, pick filters, and raw code rewrites - token-safe
## ($Enemy never touches $EnemySpawner), one undo step.
func _open_replace_object_dialog() -> void:
	var targets: Array = _top_level_selected_resources()
	if targets.is_empty() and _context_row != null and _context_row.source_resource != null:
		targets = [_context_row.source_resource]
	if targets.is_empty():
		_set_status("Select the rows to retarget first.", true)
		return
	var references: Array[String] = load(REFACTOR_PATH).collect_node_references(targets)
	if references.is_empty():
		_set_status("The selection has no node references ($Path, %Unique, self) to replace.", true)
		return
	if _replace_object_dialog != null and is_instance_valid(_replace_object_dialog):
		_replace_object_dialog.queue_free()
	# Suggestions for the target: every reference the whole sheet uses, the edited scene's own nodes
	# ($children, %uniques) and self. Objects that have the SAME conditions and actions come first:
	# those are the swaps that will still read the same afterwards.
	var scene_root: Node = EditorInterface.get_edited_scene_root() if Engine.is_editor_hint() else null
	var to_suggestions: PackedStringArray = load(REPLACE_OBJECT_PATH).rank_suggestions(
		PackedStringArray(load(REFACTOR_PATH).reference_suggestions(_current_sheet.events if _current_sheet != null else [], scene_root, _current_sheet)),
		references[0] if not references.is_empty() else "", scene_root, _current_sheet)
	var parts: Dictionary = load(REPLACE_DIALOG_PATH).build(PackedStringArray(references), to_suggestions,
		EventSheetNodeReference.host_node(scene_root, _current_sheet) if scene_root != null else null)
	_replace_object_dialog = parts["dialog"]
	var from_options: OptionButton = parts["from"]
	var to_edit: LineEdit = parts["to"]
	_replace_object_dialog.confirmed.connect(func() -> void:
		var from_ref: String = from_options.get_item_text(from_options.selected) if from_options.selected >= 0 else ""
		var to_ref: String = to_edit.text.strip_edges()
		if from_ref.is_empty() or to_ref.is_empty():
			_set_status("Pick a reference and give its replacement.", true)
			return
		var counter: Dictionary = {"count": 0}
		var changed: bool = _perform_undoable_sheet_edit("Replace Object References", func() -> bool:
			counter["count"] = load(REFACTOR_PATH).replace_node_reference(targets, from_ref, to_ref)
			return int(counter["count"]) > 0)
		if changed:
			# A parameter that named one of A's instance variables the new object does not have
			# still compiles, and then fails at runtime - so it is said here and recorded for the
			# Doctor rather than left to be discovered by a crash.
			var missing: PackedStringArray = load(REPLACE_OBJECT_PATH).missing_members(targets, from_ref, to_ref, scene_root, _current_sheet)
			load(REPLACE_OBJECT_PATH).last_missing.assign({"from": from_ref, "to": to_ref, "members": missing, "path": _current_sheet_path})
			# Registered only while there IS something to report, so a clean project never carries
			# a check that can only answer "nothing".
			if missing.is_empty():
				load(PROJECT_DOCTOR_PATH).unregister_check("replace-object-members")
			else:
				load(PROJECT_DOCTOR_PATH).register_check("replace-object-members", load(REPLACE_OBJECT_PATH).doctor_check)
			_refresh_after_edit()
			var missing_note: String = "" if missing.is_empty() else " %s does not have %s - see the Doctor." % [to_ref, ", ".join(missing)]
			_mark_dirty("Replaced %d reference(s): %s becomes %s.%s" % [int(counter["count"]), from_ref, to_ref, missing_note])
		else:
			_set_status("Nothing matched %s in the selection." % from_ref, true))
	EventSheetL10n.apply_to(_replace_object_dialog)
	add_child(_replace_object_dialog)
	EventSheetPopupUI.popup_fitted(_replace_object_dialog)
	to_edit.grab_focus()


var _batch_edit_menu: PopupMenu = null
var _data_class_field_dialog: AcceptDialog = null


## The data-class row this context click concerns - delegates to the ONE resolver the menu
## builder also uses (context_menus._data_class_row_target), so menu visibility and the
## Add/Remove Field handlers can never disagree about the target.
func _data_class_context_raw_row() -> RawCodeRow:
	return _context_menus._data_class_row_target(_context_row)


## "+ Add field" clicked at the foot of an open data class: the clicked row and span become the
## context the Add Field dialog resolves its class from, exactly as a right-click on the block does.
func _open_data_class_add_field_for(row_data: EventRowData, metadata: Dictionary) -> void:
	_context_row = row_data
	_context_hit = {"span_metadata": metadata}
	_open_data_class_add_field()


## Add Field (the "add an action" gesture, for data classes): a small Name / Type / Default
## dialog appends a canonical `var name: Type = default` line through the structured model,
## as one undo step. The transform refuses non-lifting classes and duplicate names.
func _open_data_class_add_field() -> void:
	var raw_row: RawCodeRow = _data_class_context_raw_row()
	if raw_row == null or not EventSheetViewportRowBuilder.data_class_lifts(raw_row.code):
		_set_status("Right-click a data-class block to add a field.", true)
		return
	if _data_class_field_dialog != null and is_instance_valid(_data_class_field_dialog):
		_data_class_field_dialog.queue_free()
	_data_class_field_dialog = AcceptDialog.new()
	_data_class_field_dialog.title = "Add Field"
	_data_class_field_dialog.ok_button_text = "Add"
	var content: VBoxContainer = VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	var name_edit: LineEdit = LineEdit.new()
	name_edit.placeholder_text = "field_name"
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(EventSheetPopupUI.form_row("Name", name_edit))
	var type_edit: LineEdit = LineEdit.new()
	type_edit.text = "int"
	type_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(EventSheetPopupUI.form_row("Type", type_edit))
	var default_edit: LineEdit = LineEdit.new()
	default_edit.placeholder_text = "(optional)"
	default_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_data_class_field_dialog.register_text_enter(default_edit)
	content.add_child(EventSheetPopupUI.form_row("Default", default_edit))
	_data_class_field_dialog.add_child(EventSheetPopupUI.titled_card("New field on this data class", content))
	_data_class_field_dialog.confirmed.connect(func() -> void:
		var new_code: String = EventSheetViewportRowBuilder.data_class_add_field(raw_row.code, name_edit.text.strip_edges(), type_edit.text, default_edit.text.strip_edges())
		if new_code.is_empty():
			_set_status("Couldn't add the field - use a plain identifier name that isn't taken, and give a type.", true)
			return
		var changed: bool = _perform_undoable_sheet_edit("Add Field", func() -> bool:
			var live_code: String = EventSheetViewportRowBuilder.data_class_add_field(raw_row.code, name_edit.text.strip_edges(), type_edit.text, default_edit.text.strip_edges())
			if live_code.is_empty():
				return false
			raw_row.code = live_code
			return true)
		if changed:
			_refresh_after_edit()
			_mark_dirty("Added field %s." % name_edit.text.strip_edges()))
	EventSheetL10n.apply_to(_data_class_field_dialog)
	add_child(_data_class_field_dialog)
	EventSheetWindowPlacement.popup_centered(_data_class_field_dialog, Vector2i(420, 240))
	name_edit.grab_focus()


func _remove_data_class_field_from_context() -> void:
	var raw_row: RawCodeRow = _data_class_context_raw_row()
	var field_index: int = _context_menus._data_class_field_index(_context_row)
	if raw_row == null or field_index < 0:
		_set_status("Right-click a field row to remove it.", true)
		return
	var changed: bool = _perform_undoable_sheet_edit("Remove Field", func() -> bool:
		var live_code: String = EventSheetViewportRowBuilder.data_class_remove_field(raw_row.code, field_index)
		if live_code.is_empty():
			return false
		raw_row.code = live_code
		return true)
	if changed:
		_refresh_after_edit()
		_mark_dirty("Removed the field.")


## Batch param edit (the event-sheet edit-many reflex): any condition/action that appears more than
## once across the selected rows can be edited ONCE - the params dialog opens pre-filled
## from the first instance and OK applies those values to every matching instance as a
## single undo step. With several repeated ACEs, a small menu picks which one to edit.
func _open_batch_param_edit() -> void:
	var targets: Array = _top_level_selected_resources()
	if targets.is_empty() and _context_row != null and _context_row.source_resource != null:
		targets = [_context_row.source_resource]
	var groups: Array = load(ACE_APPLY_PATH).batch_edit_groups(targets)
	if groups.is_empty():
		_set_status("No action or condition appears more than once across the selection.", true)
		return
	if groups.size() == 1:
		_open_batch_param_group(groups[0])
		return
	if _batch_edit_menu != null and is_instance_valid(_batch_edit_menu):
		_batch_edit_menu.queue_free()
	_batch_edit_menu = PopupMenu.new()
	for group_index: int in range(groups.size()):
		var group: Dictionary = groups[group_index]
		var definition: ACEDefinition = _find_definition(str(group.get("provider_id", "")), str(group.get("ace_id", "")))
		var display: String = definition.display_name if definition != null else str(group.get("ace_id", ""))
		_batch_edit_menu.add_item("%s (%d %s)" % [display, (group.get("targets", []) as Array).size(), str(group.get("kind", "action")) + "s"], group_index)
	_batch_edit_menu.id_pressed.connect(func(id: int) -> void:
		if id >= 0 and id < groups.size():
			_open_batch_param_group(groups[id]))
	add_child(_batch_edit_menu)
	EventSheetWindowPlacement.popup_at(_batch_edit_menu, Vector2i(get_screen_transform() * get_local_mouse_position()))


func _open_batch_param_group(group: Dictionary) -> void:
	var definition: ACEDefinition = _find_definition(str(group.get("provider_id", "")), str(group.get("ace_id", "")))
	if definition == null:
		_set_status("Couldn't load this ACE's definition (is its pack still installed?).", true)
		return
	if definition.parameters.is_empty():
		_set_status("%s has no parameters to edit." % definition.display_name, true)
		return
	var group_targets: Array = group.get("targets", [])
	var first_params: Dictionary = {}
	if not group_targets.is_empty():
		var first_target: Dictionary = group_targets[0]
		var first_event: EventRow = first_target.get("event", null) as EventRow
		var first_index: int = int(first_target.get("index", -1))
		var lane: Array = first_event.conditions if str(group.get("kind", "")) == "condition" else first_event.actions
		if first_event != null and first_index >= 0 and first_index < lane.size():
			first_params = (lane[first_index].get("params") as Dictionary).duplicate(true)
	_ace_params.open_with_values(definition, {
		"mode": "batch_edit_params",
		"batch_kind": str(group.get("kind", "action")),
		"batch_targets": group_targets,
		"batch_count": group_targets.size()
	}, first_params)


## Applies the live filter lens on the active viewport ("" clears) and reports the hidden
## count in the status line, so the collapsed view never reads as missing data.
func _apply_lens(query: String) -> void:
	if _viewport == null:
		return
	_viewport.set_lens(query)
	if _viewport.lens_active():
		_set_status("Filter: showing only events matching \"%s\" - %d hidden. Esc clears." % [_viewport.lens_query(), _viewport.lens_hidden_count()])
	else:
		if _lens_button != null:
			_lens_button.set_pressed_no_signal(false)
		_set_status("Filter cleared - all events visible.")
var _find_edit: LineEdit = null
var _find_count_label: Label = null
var _replace_edit: LineEdit = null
var _find_resource_matches: Array[Resource] = []
var _find_cursor: int = -1

# ── Live Values panel - extracted to dock/live_values_panel.gd ───────────────────────
var _live_values_panel: RefCounted = null


func _ensure_live_values_panel() -> RefCounted:
	if _live_values_panel == null:
		_live_values_panel = load(LIVE_VALUES_PANEL_PATH).new(self)
	return _live_values_panel


func set_live_values_debugger(debugger: EditorDebuggerPlugin) -> void:
	_ensure_live_values_panel().debugger = debugger
	# Self live grounding: the Expressions dictionary queries the RUNNING game for the sheet's
	# real behaviour children through the same session, and upgrades its Behaviours subgroup
	# when the report lands.
	if debugger != null:
		# The parameters dialog is built on its first use, not with the workspace (the plugin hands the
		# debugger over while the workspace is being built), so the debugger is kept and wired into the
		# dialog when it exists - now if it already does, otherwise by the dialog's getter.
		_params_live_debugger = debugger
		if _ace_params_built:
			_wire_params_to_live_debugger()
		debugger.session_ended.connect(_on_debug_session_ended)


## Points the parameters dialog's expression picker at the running game, through the debugger the
## plugin handed over. Called once the dialog exists; does nothing before a debugger is set.
func _wire_params_to_live_debugger() -> void:
	var debugger: EditorDebuggerPlugin = _params_live_debugger
	if debugger == null:
		return
	_ace_params._expression_picker.live_query = debugger.send_query_children
	var report: Callable = _ace_params._expression_picker._on_live_children_report
	if not debugger.children_report_received.is_connected(report):
		debugger.children_report_received.connect(report)


## The debug session ended: the last streamed frame stops counting as live values. Without this the
## Why didn't this fire? panel would keep answering from a stopped game's final frame - the case a
## reader is most likely to hit, since you stop the game and THEN ask why.
func _on_debug_session_ended() -> void:
	# The game is gone, so "current: Chase · 3.2 s" is gone with it: the band goes back to the states
	# the file declares and nothing more, and the timed row goes back to reading exactly as it reads
	# with nothing running. Stop the game and the sheet is the document it always was.
	EventSheetStateWatch.clear()
	_refresh_state_rows()
	# A game that is not running is not paused anywhere either.
	_paused_row_uid = ""
	_ensure_live_values_panel().clear_live_values()
	if _debugger_window != null:
		_debugger_window.clear_live_values()
	# And the run's numbers go to disk, so tomorrow's editor opens the sheet already annotated. The
	# live tallies are untouched - the run only stops being "this run" when a new one starts.
	EventSheetRunProfile.save_run()


# ── The Debugger window (Inspect · Watch · Profile · Breakpoints) ───────────────────────
## One window over four seams that already shipped. Built the first time it is asked for and kept
## afterwards, like every other detached window here.
var _debugger_window: RefCounted = null


func _ensure_debugger_window() -> RefCounted:
	if _debugger_window == null:
		_debugger_window = load(DEBUGGER_WINDOW_PATH).new(self)
	return _debugger_window


## View ▸ Debugger. `tab` names which tab to land on ("Watch" or "Trail"); the menu opens it where
## the reader left it.
func open_debugger(tab: String = "") -> void:
	_ensure_debugger_window().open(tab)


## Event-trace timings sink (wired by the plugin): the stamps beside the fires reported a moment
## ago. Kept beside the hit counts, which are the other half of the same tally - the fired-events
## message always arrives first, so the uids of THIS window are the ones just counted.
func update_event_times(window: Dictionary) -> void:
	EventSheetTraceTimings.note_window(_last_fired_uids, window.get("stamps", PackedInt64Array()),
		window.get("markers", PackedInt32Array()), int(window.get("flush", 0)))
	# And the same window read for the OTHER question: which row went to the state the values frame of
	# this very flush just reported. Fed here rather than beside the fires themselves because the
	# frame ruler arrives with the times, and without it two fires in one frame cannot be told from
	# two fires in two frames.
	load(STATE_TRAIL_PATH).note_fired(_last_fired_uids, window.get("markers", PackedInt32Array()),
		_state_trail_index())
	# The profiler finds you: the first stuttering window of a run offers Row Timings, once,
	# on the quiet line (see EventSheetRescueTips - one offer per session, and a global switch).
	if EventSheetTraceTimings.last_window_worst_usec() >= EventSheetTraceTimings.STUTTER_USEC:
		var stutter_tip: String = load(RESCUE_TIPS_PATH).offer("first_slow_run")
		if not stutter_tip.is_empty():
			_set_status(stutter_tip)
	if _debugger_window != null:
		_debugger_window.refresh()


## The uids of the last streamed trace window, held for exactly as long as it takes the timings
## message that belongs to them to arrive (the same flush sends both, fires first).
var _last_fired_uids: PackedStringArray = PackedStringArray()

## ONE index of what the open sheet says about its own states, for every reader of the trail. The
## sheet is walked once and the answer kept until the sheet OBJECT changes - which every edit does,
## because a committed edit replaces the resources with snapshot duplicates - so a run streaming four
## frames a second does not re-read the document four times a second, and an edit mid-run is picked
## up on the very next frame.
##
## The index also says WHICH SHEET it is of. The live-values message carries no node and no script,
## so a cause found here is a cause found in whatever document happened to be in front; carrying the
## name means a line keeps its door only while that document still is, instead of a tab switch
## mid-run silently re-pointing every earlier line at another object's rows.
var _state_trail_rows: Dictionary = {}
var _state_trail_rows_for: EventSheetResource = null


func _state_trail_index() -> Dictionary:
	if _state_trail_rows_for != _current_sheet:
		_state_trail_rows_for = _current_sheet
		_state_trail_rows = EventSheetStateFacts.trail_rows(_current_sheet)
		_state_trail_rows[load(STATE_TRAIL_PATH).HOME_KEY] = _current_sheet_path
	return _state_trail_rows

## Whether this run's once-only rescue offers were already considered (reset with the hit counts,
## so a new run gets its own moments).
var _run_tips_checked: bool = false


func _toggle_live_values() -> void:
	_ensure_live_values_panel().toggle()


## Lays the open sheet's rows out again when its state row's live room changed. Only a sheet that has a
## state machine pays for it, and at most once per STATE_ROWS_REBUILD_MSEC: a machine that flips state
## every few frames would otherwise lay out every row of a large sheet that often while the game runs.
## A change inside the window is laid out once, when it closes.
func _refresh_state_rows() -> void:
	if _viewport == null or _current_sheet == null or EventSheetStateFacts.machines(_current_sheet).is_empty():
		return
	var since: int = Time.get_ticks_msec() - _state_rows_rebuilt_at
	if since >= STATE_ROWS_REBUILD_MSEC:
		_rebuild_state_rows_now()
		return
	if _state_rows_pending:
		return
	_state_rows_pending = true
	if is_inside_tree():
		get_tree().create_timer(float(STATE_ROWS_REBUILD_MSEC - since) / 1000.0).timeout.connect(_rebuild_state_rows_now)


func _rebuild_state_rows_now() -> void:
	_state_rows_pending = false
	if _viewport != null:
		_viewport.rebuild_rows()
	# The window opens when the layout ENDS: stamped before it, a layout slower than the window (a big
	# sheet, a loaded machine) left no window at all, and every flip after it laid the sheet out again.
	_state_rows_rebuilt_at = Time.get_ticks_msec()


func update_live_values(values: Dictionary, instance: String = "") -> void:
	# What state the object is in, out of the frame that was arriving anyway. Noted BEFORE the panel
	# forwards the frame to the panes, because forwarding it is what repaints them - so the band and
	# the timed row's progress are drawn from the frame that just landed rather than the one before.
	var live_before: String = EventSheetStateWatch.live_signature()
	EventSheetStateWatch.note_frame(values, instance)
	# The state row holds room for the live state's time, so the rows are laid out again when the state
	# the game is in changes (not at every frame: the seconds change inside the room already held).
	if live_before != EventSheetStateWatch.live_signature():
		_refresh_state_rows()
	# …and what it just DID, out of the same frame. The trail may not reach a sheet at all, so what
	# this sheet says about its own states is handed to it as a plain Dictionary.
	load(STATE_TRAIL_PATH).note_frame(values, instance, _state_trail_index())
	_ensure_live_values_panel().update_values(values, instance)
	if _debugger_window != null:
		_debugger_window.update_values(values)


## Paused-at-row sink (wired by the plugin): the running game announced it is pausing at a sheet
## breakpoint - find that event across the open tabs (by its stable event_uid), switch to its tab
## if needed, and reveal the row, so the pause lands on the EVENT rather than on generated code.
func reveal_paused_row(uid: String) -> void:
	if not reveal_event_row(uid):
		return
	_paused_row_uid = uid
	_set_status("⏸ Paused at this row (sheet breakpoint).")


## Go to the event with this uid, across the open tabs, and say nothing about why. The door every
## deep link into the sheet opens - the paused row above adds its own words on top, and a debugger
## line that is not a pause (a trail sentence, a pattern note) must not borrow them. False when no
## open tab holds that event, which the caller reads as "nothing to go to".
func reveal_event_row(uid: String) -> bool:
	if uid.is_empty():
		return false
	for tab_index: int in range(_open_tabs.size()):
		var tab_sheet: EventSheetResource = _open_tabs[tab_index].get("sheet")
		var found: EventRow = _find_event_by_uid(tab_sheet.events if tab_sheet != null else [], uid)
		if found == null:
			continue
		if tab_index != _active_tab_index:
			_activate_tab(tab_index)
		var view: EventSheetViewport = _active_view()
		if view != null:
			view.reveal_resource(found)
		return true
	return false


## ── The runtime-error strip (a failure in the running game, re-said as the row said it) ────────
##
## The engine reports a crash in the vocabulary of the file it crashed in. The sheet knows the
## other half: the source map says which row that generated line came from, and the row's own
## reading says what it was trying to do. So the failure is said once more as the row said it -
## "player.gd · event 12 · Enemy ▸ Call Hit: target is empty (nothing was picked before this
## action)" - in the Output panel and on the strip under the sheet, with Jump to event, Explain,
## and Godot's own words one button away. Nothing is hidden and nothing is invented: a message the
## table does not recognise is repeated verbatim and gets no Explain.
var _runtime_error_strip: HFlowContainer = null
var _runtime_error_label: Label = null
var _runtime_error_jump_button: Button = null
var _runtime_error_explain_button: Button = null
## The last report, as EventSheetRuntimeErrorWords.report() built it, plus the row it resolved to.
var _runtime_error_report: Dictionary = {}
## The event the running game announced it is paused at, kept rather than only revealed: the
## debugger's Breakpoints tab shows WHERE the pause is, and a reveal that was already scrolled past
## answers nothing.
var _paused_row_uid: String = ""


## One runtime error from the running game (or pasted by the reader) -> the sheet's words. Returns
## the report so a caller - and the suite - can read what was said without looking at a Control.
func report_runtime_error(message: String, script_path: String, line: int = 0) -> Dictionary:
	var located: Dictionary = _locate_runtime_error_row(script_path, line)
	var words: Script = load(RUNTIME_ERROR_WORDS_PATH)
	var report: Dictionary = words.report(message, script_path,
		int(located.get("event_number", 0)), str(located.get("reading", "")))
	report["row_resource"] = located.get("resource")
	report["tab_index"] = int(located.get("tab_index", -1))
	report["candidates"] = located.get("candidates", [])
	report["line"] = line
	report["open_path"] = load(RUNTIME_ERROR_OPEN_PATH).sheet_to_open(script_path, _open_tabs)
	_runtime_error_report = report
	for output_line: String in words.output_lines(report):
		print(output_line)
	_set_status(str(report.get("sentence", "")), true)
	if _runtime_error_strip != null and _runtime_error_label != null:
		_runtime_error_label.text = str(report.get("sentence", ""))
		_runtime_error_label.tooltip_text = "%s\n%s" % [report.get("sentence", ""), report.get("original", "")]
		load(SAID_HERE_PATH).paint_error_words(self)
		_runtime_error_strip.visible = true
	if _runtime_error_jump_button != null:
		_runtime_error_jump_button.disabled = report.get("row_resource") == null and str(report["open_path"]).is_empty()
		_runtime_error_jump_button.text = load(RUNTIME_ERROR_OPEN_PATH).jump_label(report)
	if _runtime_error_explain_button != null:
		_runtime_error_explain_button.disabled = not words.can_explain(report)
	return report


## The row a generated line belongs to, as {resource, event_number, reading}. Empty parts rather
## than a refusal: a failure in a file this tab is not showing still gets its sentence, it just has
## less of an address in front of it.
func _locate_runtime_error_row(script_path: String, line: int) -> Dictionary:
	var located: Dictionary = {"resource": null, "event_number": 0, "reading": "", "tab_index": -1}
	var view: EventSheetViewport = _active_view()
	if view == null or line <= 0:
		return located
	var wanted: String = script_path.strip_edges()
	# The sheet whose script the error names - ANY open tab, not only the one on screen. A path that no
	# tab wrote falls back to the tab on screen, as it always did, unless that tab's file name says the
	# error is about some other script.
	var locator: Script = load(RUNTIME_ERROR_LOCATOR_PATH)
	var tab_index: int = locator.tab_for(_open_tabs, wanted)
	if tab_index < 0:
		if not wanted.is_empty() and not _current_sheet_path.is_empty() \
				and wanted.get_file() != _current_sheet_path.get_file():
			return located
		tab_index = _active_tab_index
	var tab_sheet: EventSheetResource = _current_sheet if tab_index == _active_tab_index \
		else (_open_tabs[tab_index] as Dictionary).get("sheet") as EventSheetResource
	if tab_sheet == null:
		return located
	located["tab_index"] = tab_index
	# The map is computed on demand, so it is there with the Code panel closed and for a tab the reader
	# is not looking at; a sheet edited since its file was written has no row to point at.
	var unsaved: bool = _dirty if tab_index == _active_tab_index \
		else bool((_open_tabs[tab_index] as Dictionary).get("dirty", false))
	var mapped: Dictionary = locator.source_map_for(tab_sheet, unsaved)
	if bool(mapped.get("stale", false)):
		return located
	var entries: Array = EventSheetLineRowMapper.entries_for_line(mapped.get("map", []), line)
	# The map the Code panel last compiled still answers for the tab on screen when the fresh one has no
	# row for the line (the panel compiles a debug build's extra lines the plain echo does not).
	if entries.is_empty() and tab_index == _active_tab_index:
		entries = EventSheetLineRowMapper.entries_for_line(_code_source_map, line)
	var candidates: Array = []
	for entry: Variant in entries:
		var resource: Resource = instance_from_id(
			int(str((entry as Dictionary).get("uid", "0")))) as Resource
		if resource == null:
			continue
		if tab_index != _active_tab_index:
			# A row of a tab on another page: it has no rows on screen to read, so the address is the
			# resources (most specific first) and the tab; Jump brings the tab forward and walks outward
			# until one of them is a row there, the way the Code panel's line click does.
			candidates.append(resource)
			located["resource"] = candidates[0]
			located["candidates"] = candidates
			continue
		for flat: Variant in view.get_flat_rows():
			var row_data: EventRowData = (flat as Dictionary).get("row")
			if row_data == null or row_data.source_resource != resource:
				continue
			located["resource"] = resource
			located["event_number"] = row_data.event_number
			view.ensure_words_in([row_data])
			located["reading"] = row_reading(row_data)
			return located
	return located


## One row read back as the phrase the error sentence puts in front of the failure. The collapsed
## block's summary is nearly this, but not quite: it keeps the "+ Add condition" / "+ Add action"
## affordances, which are click targets rather than anything the row says, and an error message
## reading "event 3 - + Add condition -> Subtract 1 from hp - + Add action: target is empty" says
## the row's furniture back to the reader instead of the row.
##
## Static and pure over the row so the suite pins the words without a viewport.
static func row_reading(row_data: EventRowData) -> String:
	if row_data == null:
		return ""
	var conditions: PackedStringArray = PackedStringArray()
	var actions: PackedStringArray = PackedStringArray()
	for span: EventSheetSemanticSpan in row_data.spans:
		var text: String = span.text.strip_edges()
		if text.is_empty() or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		var kind: String = str(metadata.get("kind", ""))
		if kind == "add_condition" or kind == "add_action":
			continue
		match str(metadata.get("lane", "")):
			"condition":
				conditions.append(text)
			"action":
				actions.append(text)
	if not conditions.is_empty() and not actions.is_empty():
		return "%s ▸ %s" % [" - ".join(conditions), " - ".join(actions)]
	if not conditions.is_empty():
		return " - ".join(conditions)
	return " - ".join(actions)


## Jump to event: the deep-link that already existed, aimed at the row the failure came from.
func _jump_to_runtime_error_row() -> void:
	if not str(_runtime_error_report.get("open_path", "")).is_empty():
		load(RUNTIME_ERROR_OPEN_PATH).open_sheet_of(self, _runtime_error_report)
	var resource: Variant = _runtime_error_report.get("row_resource")
	# The error may belong to a sheet on another tab: bring that tab forward first.
	var report_tab: int = int(_runtime_error_report.get("tab_index", -1))
	if resource != null and report_tab >= 0 and report_tab != _active_tab_index and report_tab < _open_tabs.size():
		_activate_tab(report_tab)
	var view: EventSheetViewport = _active_view()
	if resource == null or view == null:
		goto_generated_line(int(_runtime_error_report.get("line", 0)))
		return
	if view.select_resource(resource as Resource):
		return
	if view.reveal_resource(resource as Resource):
		return
	# The row of a tab that was not on screen: the first resource was the most specific one, which may
	# have no row of its own (a statement inside a function), so walk outward.
	for candidate: Variant in (_runtime_error_report.get("candidates", []) as Array):
		if view.select_resource(candidate as Resource) or view.reveal_resource(candidate as Resource):
			return


## Explain: the Manual page that answers the question this failure raises - picking and existence
## for an empty target, lists for a position that is not there, objects for a name nothing has.
func _explain_runtime_error() -> void:
	var page: String = str(_runtime_error_report.get("explain", "")).strip_edges()
	if page.is_empty():
		return
	load(EVENTSHEETS_API_PATH).open_docs(page)


## Godot's words: the original message, never hidden and never rewritten - it is what every search
## and every issue tracker speaks.
func _show_runtime_error_original() -> void:
	var original: String = str(_runtime_error_report.get("original", "")).strip_edges()
	if original.is_empty():
		return
	_set_status("%s: %s" % [load(RUNTIME_ERROR_WORDS_PATH).GODOT_WORDS_LABEL, original], true)


## The strip goes away when the reader dismisses it, and whenever a new run starts - a failure from
## the last run stamped over this one would be answering a question nobody asked twice.
func clear_runtime_error() -> void:
	_runtime_error_report = {}
	if _runtime_error_strip != null:
		_runtime_error_strip.visible = false


static func _find_event_by_uid(rows: Array, uid: String) -> EventRow:
	for row: Variant in rows:
		if row is EventRow:
			if (row as EventRow).event_uid == uid:
				return row as EventRow
			var in_sub: EventRow = _find_event_by_uid((row as EventRow).sub_events, uid)
			if in_sub != null:
				return in_sub
		elif row is EventGroup:
			var group: EventGroup = row as EventGroup
			var found: EventRow = _find_event_by_uid(group.events if not group.events.is_empty() else group.rows, uid)
			if found != null:
				return found
	return null


## Live event-trace sink (wired by the plugin): highlight the firing rows in every pane.
func update_fired_events(uids: PackedStringArray) -> void:
	# The streamed window is a TALLY (one entry per fire, repeats included), so it is counted
	# before it is deduped into the highlight. Counting always; DRAWING only when the reader
	# ticks View > Row Hit Counts, or hovers one event number.
	EventSheetTraceHitCounts.note_fired(uids)
	# The "nothing happened at all" case says itself: the game is streaming, so it is running -
	# and when no scene carries this sheet's script, the sheet is the one thing that is not.
	# Checked once per run, offered once per session, on the quiet line.
	if not _run_tips_checked and _current_sheet != null:
		_run_tips_checked = true
		var tip_script: String = str(_current_sheet.external_source_path).strip_edges()
		if not tip_script.is_empty() and not tip_script.begins_with("res://eventsheet_addons") \
				and not tip_script.begins_with("res://addons") \
				and EventSheetSceneLights.nodes_for_script(tip_script).is_empty():
			var attached_tip: String = load(RESCUE_TIPS_PATH).offer("first_run_without_this_sheet")
			if not attached_tip.is_empty():
				_set_status(attached_tip, true)
	# Held for the timings message of the same flush, which arrives right after this one and needs
	# to know WHICH fires its stamps belong to.
	_last_fired_uids = uids
	for pane: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if pane != null:
			pane.set_fired_events(uids)


## Tools ▸ Event Trace - highlights the rows whose events fire during a debug run (rung 3). It
## rides the Live Values stream, so it turns that on too. Recompile + run to start.
func _toggle_event_trace() -> void:
	if _current_sheet == null:
		return
	_current_sheet.emit_event_trace = not _current_sheet.emit_event_trace
	if _current_sheet.emit_event_trace:
		_current_sheet.emit_live_values = true
		_set_status("Event Trace ON: recompile and run - firing events highlight live (needs variables to stream).")
	else:
		for pane: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
			if pane != null:
				pane.set_fired_events(PackedStringArray())
		_set_status("Event Trace OFF (recompile to remove the instrumentation).")


# ── Row hit counts + Why didn't this fire? (the trace read as numbers, and one row explained) ──
## The View menu id the Row Hit Counts check item is registered under (menu_bar.gd), kept here
## so the toggle and the tick can never drift onto two different items.
const HIT_COUNTS_VIEW_ID := 9601

## The same, for the costs lens - the profiled run's milliseconds in that same gutter chip.
const COSTS_VIEW_ID := 9605

## The View-menu id the beginner Add toolbar is registered under, kept beside the ones above
## for the same reason: the toggle and the tick must never drift apart.
const ADD_TOOLBAR_VIEW_ID := 9604


# ── the project-level surfaces ────────────────────────────────────────────────────────────────
## View ▸ Add toolbar - the eight Add gestures as buttons above the canvas.
func _toggle_add_toolbar() -> void:
	var strip: Control = _beginner_toolbar_strip()
	_beginner_toolbar.set_shown(strip == null or not strip.visible)


func _beginner_toolbar_strip() -> Control:
	return find_child("EventSheetBeginnerToolbar", true, false) as Control


## Collapse or expand the selected block - the same fold Left / Right do, on one rebindable key so
## the "Another event-sheet editor" preset can put it where that editor's authors expect it.
func _toggle_selected_collapse() -> void:
	var view: EventSheetViewport = _active_view()
	if view != null:
		view._folding.toggle_row_fold(view._selected_row_index)


## Sheet ▸ Start page. Loaded by path so the editor's boot never carries the help corpus.
func _open_start_page() -> void:
	if _start_page == null:
		_start_page = load("res://addons/eventsheet/editor/dock/start_page.gd").new()
		_start_page.init(self)
	_start_page.open()


## View > Row Hit Counts: the gutter chip that says how many times each event fired since Run.
## SHIPS UNTICKED, and that is the design - with it off the sheet is the program and nothing else.
func _toggle_row_hit_counts(view_popup: PopupMenu) -> void:
	var showing: bool = _set_gutter_lens("show_hit_counts", view_popup, HIT_COUNTS_VIEW_ID)
	if not showing:
		_set_status("Row Hit Counts off - the gutter is back to event numbers only.")
	elif EventSheetRunProfile.has_numbers():
		_set_status("Row Hit Counts on: x-counts in the gutter, warm for the busiest rows, x0 for never fired (%s)." % EventSheetRunProfile.label())
		# "Ask it why" finds you at the first never-fired trigger, once per session, on the same
		# quiet line the toggle just used (see EventSheetRescueTips).
		if _sheet_has_never_fired_trigger():
			var why_tip: String = load(RESCUE_TIPS_PATH).offer("first_never_fired_trigger")
			if not why_tip.is_empty():
				_set_status(why_tip)
	else:
		_set_status("Row Hit Counts on - no traced run yet. Tools > Event Trace (live highlight), then run the game.")


## Whether the open sheet holds a trigger row the traced run never fired - the row the Ask-why
## offer exists for. False with no traced run: an unknown count is never read as zero.
func _sheet_has_never_fired_trigger() -> bool:
	if _current_sheet == null or not EventSheetTraceHitCounts.has_run():
		return false
	return _find_never_fired_trigger(_current_sheet.events)


func _find_never_fired_trigger(rows: Array) -> bool:
	for entry: Variant in rows:
		if entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			if _find_never_fired_trigger(group.events if not group.events.is_empty() else group.rows):
				return true
			continue
		if not (entry is EventRow):
			continue
		var event: EventRow = entry as EventRow
		if not event.trigger_id.is_empty() and not event.event_uid.is_empty() \
				and EventSheetTraceHitCounts.count_for(event.event_uid) == 0:
			return true
		if _find_never_fired_trigger(event.sub_events):
			return true
	return false


## View > Costs In The Sheet: the same gutter chip, showing the profiled run's milliseconds per fire.
## SHIPS UNTICKED like its sibling, and reads the LAST run when no game is running - which is the
## state a reader is in whenever they sit down to make something faster.
func _toggle_row_costs(view_popup: PopupMenu) -> void:
	EventSheetRunProfile.load_stored()
	var showing: bool = _set_gutter_lens("show_costs", view_popup, COSTS_VIEW_ID)
	# The costs lens also decides whether the optimiser's notes hang under their rows, and a note is
	# a ROW - so the panes rebuild rather than merely repaint. This is the one gesture that changes
	# what the sheet is made of, which is why it is a menu tick and not something that happens to you.
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.rebuild_rows()
	if not showing:
		_set_status("Costs in the sheet off - the gutter is back to event numbers only.")
	elif EventSheetRunProfile.has_numbers():
		_set_status("Costs in the sheet on: milliseconds per fire in the gutter, amber over %.0f ms, red over %.0f (%s)." % [
			EventSheetRunProfile.COST_WARM_MS, EventSheetRunProfile.COST_HOT_MS, EventSheetRunProfile.label()])
	else:
		_set_status("Costs in the sheet on - nothing measured yet. Run with profiler, play for a while, then stop.")


## ONE target state for every pane, decided from the main viewport. Flipping each pane's own flag
## would desynchronise them the moment a split pane is opened while a lens is on (a fresh pane ships
## OFF), and the tick would then report whichever pane happened to be iterated last.
func _set_gutter_lens(flag: String, view_popup: PopupMenu, menu_id: int) -> bool:
	var showing: bool = not (_viewport != null and bool(_viewport.get(flag)))
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view == null:
			continue
		view.set(flag, showing)
		view.queue_redraw()
	if view_popup != null:
		view_popup.set_item_checked(view_popup.get_item_index(menu_id), showing)
	return showing


## Toolbar / Tools > Run with profiler: arm the trace (which carries the timings) and play. The
## numbers land in the gutter when the run stops, and survive the editor closing.
func _run_with_profiler() -> void:
	if _current_sheet != null:
		_current_sheet.emit_event_trace = true
	EventSheetRunProfile.forget()
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.show_costs = true
	_set_status("Run with profiler: play for a while, then stop - the gutter shows what each row cost.")
	_run_controls.run_current_scene()


## The optimiser's window, built the first time it is asked for and kept, like every other dialog.
var _optimise_dialog: RefCounted = null


func _optimiser_dialog() -> RefCounted:
	if _optimise_dialog == null:
		_optimise_dialog = load(OPTIMISE_DIALOG_PATH).new()
		_optimise_dialog.init(self)
	return _optimise_dialog


## Tools > Optimise this sheet…: every finding, the safe ones ticked, applied as one undo step.
func open_optimiser() -> void:
	_optimiser_dialog().open_batch()


## The Tidy This Script window, built the first time it is asked for and kept.
var _tidy_dialog: RefCounted = null


## Sheet > Tidy This Script...: the lines older spellings would change, shown before anything is written.
func open_tidy_dialog() -> void:
	if _tidy_dialog == null:
		_tidy_dialog = load("res://addons/eventsheet/editor/dock/tidy_dialog.gd").new()
		_tidy_dialog.init(self)
	_tidy_dialog.open()


## The Edit modes dialog, built the first time the modes band is clicked and kept afterwards.
var _modes_dialog: RefCounted = null


## The head's modes band ▸ Edit modes…: the game's modes, declared once, as ordinary rows.
func open_modes_dialog() -> void:
	if _modes_dialog == null:
		_modes_dialog = load(MODES_DIALOG_PATH).new()
		_modes_dialog.init(self)
	_modes_dialog.open()


## The Declare states dialog, built the first time the states band is clicked and kept afterwards.
var _states_dialog: RefCounted = null


## The head's states band ▸ Declare states…: this object's own states, declared once, as ordinary
## rows. The same dialog family as Edit modes above, one level down - the game has a mode, and each
## object has a state.
##
## `variable_name` is the machine (the primary `state`, or another `<x>_state` variable with an enum of its
## own) and `picked` the state to land on: a click on a state of the sheet's row passes both.
func open_states_dialog(variable_name: String = "state", picked: String = "") -> void:
	if _states_dialog == null:
		_states_dialog = load(STATES_DIALOG_PATH).new()
		_states_dialog.init(self)
	_states_dialog.open(variable_name, picked)


## The finding one note row is about, found again by asking the sheet. The note carries WHERE it was
## (the event, the lane, the slot) rather than the finding itself, because the funnel replaces
## resources as it commits and a held finding would be about rows that no longer exist.
func _finding_for_note(fix_kind: String, note_meta: Dictionary) -> Dictionary:
	var event_row: EventRow = note_meta.get("variable_note_event", null) as EventRow
	var index: int = int(note_meta.get("variable_note_index", -1))
	var lane: String = str(note_meta.get("variable_note_lane", ""))
	for finding: Dictionary in _optimiser.findings():
		if str(finding.get("fix", "")) != fix_kind or not is_same(finding.get("event"), event_row):
			continue
		if index >= 0 and (int(finding.get("index", -1)) != index or str(finding.get("lane", "")) != lane):
			continue
		return finding
	return {}


## Tools > Clear Measured Costs: forget every number, this session's and the stored run's, and put
## the gutter back to event numbers. "Clear" has to mean the file too, or the word is a lie.
func _clear_measured_costs() -> void:
	EventSheetRunProfile.forget()
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.queue_redraw()
	if _debugger_window != null:
		_debugger_window.refresh()
	_set_status("Measured costs cleared - the gutter is back to event numbers.")


## Tools > Reset Hit Counts: start the tally over without restarting the game (the "now do it
## again and watch" gesture - reset, trigger the thing, see exactly which rows moved).
func _reset_row_hit_counts() -> void:
	EventSheetTraceHitCounts.reset()
	# The timings are the other half of the same tally: a profile kept from before the reset would
	# be answering about the run the reader just said they were done with.
	EventSheetTraceTimings.reset()
	# A fresh tally is a fresh run's moments: the once-per-run rescue check runs again for it.
	_run_tips_checked = false
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.queue_redraw()
	if _debugger_window != null:
		_debugger_window.refresh()
	_set_status("Hit counts reset - counting starts again from the next streamed window.")


## Row menu > Why didn't this fire?: one row, each condition's verdict against the values the
## Live Values stream is already carrying. Opens a panel and leaves NOTHING on the sheet.
func _open_why_didnt_this_fire() -> void:
	var row: EventRow = _context_row.source_resource as EventRow if _context_row != null else null
	if row == null:
		_set_status("Pick an event row first.", true)
		return
	var panel: GDScript = load("res://addons/eventsheet/editor/docs/doc_why_panel.gd")
	if panel == null:
		return
	# The sheet goes in so the answer can name what is elsewhere in it - the group this row sits in,
	# and the row that switches that group off.
	panel.open_for_row(self, row, _ensure_live_values_panel()._last_values,
		_context_row.event_number if _context_row != null else 0, _current_sheet)


## Row menu > Write this event in GDScript...: the practice window on the clicked event.
func open_practice_window() -> void:
	var row: EventRow = _context_row.source_resource as EventRow if _context_row != null else null
	if row == null:
		_set_status("Pick an event row first.", true)
		return
	_practice.open_for(row, _context_row.event_number)


## Row menu > Explain this reading: opens the pattern's Manual page, where the hand-written
## shape and the events it reads as sit side by side. A pattern reading is a claim spanning several
## lines, and this is the reader's way to go and check it.
func explain_pattern_reading() -> void:
	var claim: Dictionary = _context_pattern_claim()
	if claim.is_empty():
		_set_status("Pick an event with a pattern marker first.", true)
		return
	load(PATTERN_MANUAL_PATH).open_page(str(claim.get("pattern", "")))


## Row menu > Adopt behavior: the preview-first swap of a hand-written pattern for the shipped
## one. Nothing changes until the reader has read what would.
func adopt_pattern_behavior() -> void:
	var claim: Dictionary = _context_pattern_claim(true)
	if claim.is_empty():
		_set_status("Pick an event with a behavior to adopt first.", true)
		return
	_pattern_adopt_dialog.open(claim)


## The claim behind the row that was right-clicked, or {} when there is none. `adoptable_only`
## narrows it to a claim this build can actually rewrite, which is what the Adopt item was offered
## for in the first place.
func _context_pattern_claim(adoptable_only: bool = false) -> Dictionary:
	var row: EventRow = _context_row.source_resource as EventRow if _context_row != null else null
	if row == null or _current_sheet == null:
		return {}
	for entry: Variant in load(PATTERN_FACTS_PATH).claims_for_row(_current_sheet, row.event_uid):
		if adoptable_only and not load(PATTERN_ADOPT_PATH).is_adoptable(entry as Dictionary):
			continue
		return entry as Dictionary
	return {}


# ── Single-param inline editing (double-click value / colour swatch / node drop) → dock/inline_param_editor.gd ──
func _on_param_value_edit_requested(ace: Resource, param_id: String, current_text: String) -> void:  # viewport param_value_edit_requested
	_inline_params.on_param_value_edit_requested(ace, param_id, current_text)


func _on_colour_pick_requested(request: Dictionary) -> void:  # viewport colour_pick_requested
	_colour_squares.open(request)


func _on_colour_menu_requested(request: Dictionary, global_position: Vector2) -> void:  # viewport colour_menu_requested
	_colour_squares.open_menu(request, global_position)


func _on_param_node_drop_requested(ace: Resource, param_id: String, node_reference: String) -> void:  # viewport param_node_drop_requested
	_inline_params.on_param_node_drop_requested(ace, param_id, node_reference)


## Toggles debug compiles: gutter breakpoints (F9) emit real `breakpoint` statements.
func _toggle_breakpoint_emission() -> void:
	if _current_sheet == null:
		return
	_current_sheet.emit_breakpoints = not _current_sheet.emit_breakpoints
	_set_status("Debug compile ON: breakpointed events emit `breakpoint` (recompile to apply)." if _current_sheet.emit_breakpoints else "Debug compile OFF: breakpoints render only.")


# ── Find & Replace bar → dock/find_bar.gd ───────────────────────────────────────────
# The Ctrl+F find bar + Replace-All-across-the-sheet cluster lives in EventSheetFindBar. The
# find-bar WIDGET members (_find_bar/_find_edit/_find_count_label/_replace_edit) and the match
# cursor state (_find_resource_matches/_find_cursor) stay declared on the dock; the helper's
# _ensure_find_bar() constructs the widgets and assigns them back. Thin delegates keep the
# original names/signatures so the in-file .connect(_show_find_bar) site, multi_view_manager
# (_dock._show_find_bar / _dock._find_step), project_find (_dock._ensure_find_bar /
# _dock._replace_in_rows / _dock._replace_all_in_sheet) and the tests resolve unchanged.
func _show_find_bar() -> void:  # _viewport.find_requested + multi_view_manager
	_find_bar_glue._show_find_bar()


func _ensure_find_bar() -> void:  # project_find + tests
	_find_bar_glue._ensure_find_bar()


func _on_find_text_changed(text: String) -> void:  # _find_edit.text_changed + godot_feel_test
	_find_bar_glue._on_find_text_changed(text)


func _find_step(direction: int) -> void:  # multi_view find_step_requested + tests
	# While the Find results bar is open, F3 / Shift+F3 walk THOSE results - it is the list the
	# user is looking at. Closed, they step the find bar's matches as before.
	if _find_results.is_open():
		_find_results.step(direction)
		return
	_find_bar_glue._find_step(direction)


## Right-click ▸ Find all references: every place the clicked variable / function / object /
## signal / behavior is used, in the Find results bar under the sheet.
func open_find_all_references() -> void:
	_find_results.open(_find_reference_symbol())


## The symbol the right-click was about: the clicked variable or object name first (a span knows
## exactly what it is), then the row's own identity, then its leading words.
func _find_reference_symbol() -> String:
	var metadata: Dictionary = _context_hit.get("span_metadata", {}) if _context_hit is Dictionary else {}
	var variable_name: String = str(metadata.get("variable_name", "")).strip_edges()
	if not variable_name.is_empty():
		return variable_name
	if not _variables._context_variable.is_empty():
		return str(_variables._context_variable.get("name", "")).strip_edges()
	var object_label: String = str(metadata.get("object_label", "")).strip_edges()
	if not object_label.is_empty():
		return object_label
	var target: Resource = _context_row.source_resource if _context_row != null else null
	if target is LocalVariable:
		return (target as LocalVariable).name
	if target is SignalRow:
		return (target as SignalRow).signal_name
	if target is EventFunction:
		return (target as EventFunction).function_name
	if target is EventGroup:
		return (target as EventGroup).group_name
	if _context_row != null and not _context_row.spans.is_empty():
		return str(_context_row.spans[0].text).get_slice(":", 0).strip_edges()
	return ""


func _replace_all_in_sheet() -> void:  # Replace All button + project_find + tests
	_find_bar_glue._replace_all_in_sheet()


func _replace_in_rows(rows: Array, find_text: String, replace_text: String, counter: Dictionary) -> void:  # project_find + with_node_editor_test
	_find_bar_glue._replace_in_rows(rows, find_text, replace_text, counter)

# ── Group color tags ──────────────────────────────────────────────────────────────────
var _group_color_popup: PopupPanel = null
var _group_color_picker: ColorPickerButton = null
var _group_color_target: Resource = null


## A mark on a group head was clicked. The switch turns the group on and off; the ring before
## it makes the group switchable at runtime, which is what Set group active needs to reach it.
func _on_group_action_requested(action: String, group: EventGroup) -> void:  # _viewport.group_action_requested
	if group == null:
		return
	match action:
		"enabled":
			_context_row = _active_view().get_selected_context().get("row_data", _context_row) if _active_view() != null else _context_row
			_toggle_group_enabled()
		"toggleable":
			_set_group_runtime_toggleable(group, not group.runtime_toggleable)


## The group the row menu is acting on, or null when the clicked row is not a group head.
func _context_group() -> EventGroup:
	return (_context_row.source_resource as EventGroup) if _context_row != null else null


## Edit group…: everything a group is, in the one dialog.
func _open_group_editor_for_context() -> void:
	var group: EventGroup = _context_group()
	if group == null:
		_set_status("Select a group to edit it.", true)
		return
	_add_rows.on_group_edit_requested(group)


## Active on start, straight off the head's own switch. Off compiles the group out.
func _toggle_group_enabled() -> void:
	var group: EventGroup = _context_group()
	if group == null:
		_set_status("Select a group to switch it on or off.", true)
		return
	var switched_on: bool = not group.enabled
	var changed: bool = _perform_undoable_sheet_edit("Active On Start", func() -> bool:
		group.enabled = switched_on
		return true
	)
	if changed:
		_refresh_after_edit()
		_mark_dirty("Group \"%s\" is %s." % [group.group_name, "active on start" if switched_on
			else "off at start - an event can switch it on" if group.runtime_toggleable
			else "off - it and its rows compile out"])


## Open all / Close all groups: one gesture for the whole sheet, folding when anything is open
## and opening when everything is shut, so the key is a toggle rather than two commands.
func _toggle_all_group_folds() -> void:
	var view: EventSheetViewport = _active_view()
	if view == null:
		return
	# Read BEFORE folding: the call rewrites the fold state, so asking again afterwards answers
	# about the sheet this gesture just made, not the one it was asked about.
	var opening: bool = not view.any_group_open()
	view.set_group_folds(not opening)
	_set_status("Groups opened." if opening else "Groups closed.")


## V (or Add local variable…) with a group head selected: a Local of THIS group, which the
## compiler emits as a class member under the group's own header.
func _add_group_local_variable() -> void:
	var group: EventGroup = _context_group()
	if group == null:
		_set_status("Select a group to add a local variable to it.", true)
		return
	_add_group_local_variable_for(group)


## Opens the Add variable dialog scoped to one group: the answers land in that group's
## `local_variables`, which the compiler emits as class members under the group's own header.
func _add_group_local_variable_for(group: EventGroup) -> void:
	if group == null or not _ensure_sheet_for_editing():
		return
	_variable_dlg.open_for_edit("local", {"group": group}, "", "int", "0", false, "Add Variable")


## Ungroup: the rows the group held move up into its place, in order, and the group itself
## goes. One undo step, and nothing inside it changes.
func _ungroup_context_group() -> void:
	var group: EventGroup = _context_group()
	if group == null:
		_set_status("Select a group to ungroup it.", true)
		return
	var moved: int = EventSheetGroupFacts.children(group).size()
	var location: Dictionary = _ace_apply._find_resource_location(group)
	if location.is_empty():
		_set_status("Couldn't locate that group.", true)
		return
	var changed: bool = _perform_undoable_sheet_edit("Ungroup", func() -> bool:
		var container: Array = location.get("container")
		var at: int = container.find(group)
		if at < 0:
			return false
		container.remove_at(at)
		for entry: Variant in EventSheetGroupFacts.children(group):
			container.insert(at, entry)
			at += 1
		return true
	)
	if changed:
		_mark_dirty("Ungrouped \"%s\" - %d row(s) kept." % [group.group_name, moved])


## The one writer for a group's runtime toggle: one undo step, one status line saying what the two
## group rows can now reach.
func _set_group_runtime_toggleable(group: EventGroup, switchable: bool) -> bool:
	if group == null:
		return false
	var changed: bool = _perform_undoable_sheet_edit("Runtime Toggleable", func() -> bool:
		group.runtime_toggleable = switchable
		return true
	)
	if changed:
		_refresh_after_edit()
		_mark_dirty("Group \"%s\" is %s - Set Group Active targets %s." % [
			group.group_name,
			"switchable at runtime" if switchable else "compile-time only again",
			EventSheetGroupFacts.guard_value(group)
		])
	return changed


## Event-sheet-style group colors: tint the selected group's accent/background (clear = theme).
## A region's colour comes through the same picker: it is the same gesture on the same kind of
## row, and the only difference is that a fence stores its colour as the `#rrggbb` its marker line
## carries rather than as a Color.
func _open_group_color_picker() -> void:
	var target: Resource = _context_row.source_resource if _context_row != null else null
	if not (target is EventGroup) and not EventSheetRegionFacts.is_opening_fence(target):
		_set_status("Right-click a group or a region to color it.", true)
		return
	if _group_color_popup == null:
		_group_color_popup = PopupPanel.new()
		var color_box: HBoxContainer = HBoxContainer.new()
		_group_color_picker = ColorPickerButton.new()
		_group_color_picker.custom_minimum_size = Vector2(120.0, 0.0)
		_group_color_picker.color_changed.connect(func(value: Color) -> void: _apply_group_color(value))
		color_box.add_child(_group_color_picker)
		var clear_button: Button = Button.new()
		clear_button.text = "Theme default"
		clear_button.pressed.connect(func() -> void:
			_apply_group_color(Color(0.0, 0.0, 0.0, 0.0))
			_group_color_popup.hide()
		)
		color_box.add_child(clear_button)
		_group_color_popup.add_child(color_box)
		add_child(_group_color_popup)
	_group_color_target = target
	_group_color_picker.color = _structure_color_of(target)
	EventSheetWindowPlacement.popup_at(_group_color_popup, EventSheetWindowPlacement.pointer_for(_group_color_popup), Vector2i(220, 42))


## What the picker opens on: the group's or fence's own colour, or the default tint when it carries
## none (clearing writes a fully transparent colour, which both structures read as "use the theme").
func _structure_color_of(target: Resource) -> Color:
	if target is EventGroup and (target as EventGroup).custom_color.a > 0.0:
		return (target as EventGroup).custom_color
	var stored: String = EventSheetRegionFacts.accent_hex(target)
	if not stored.is_empty():
		return Color.html(stored)
	return DEFAULT_STRUCTURE_COLOR


func _apply_group_color(value: Color) -> void:
	if _group_color_target == null:
		return
	var target: Resource = _group_color_target
	var changed: bool = _perform_undoable_sheet_edit("Group Color", func() -> bool:
		if target is EventGroup:
			if (target as EventGroup).custom_color == value:
				return false
			(target as EventGroup).custom_color = value
			return true
		var fence: CustomBlockRow = target as CustomBlockRow
		var written: String = "" if value.a <= 0.0 else "#%s" % value.to_html(false)
		if str(fence.fields.get("color", "")) == written:
			return false
		fence.fields["color"] = written
		return true
	)
	if changed:
		_refresh_after_edit()
		_mark_dirty("Color updated.")

# ── the region verbs ───────────────────────────────────────────────────────────────────────────


## The opening fence the row menu is acting on, or null when the clicked row is not one.
func _context_region() -> CustomBlockRow:
	if _context_row == null:
		return null
	var fence: CustomBlockRow = _context_row.source_resource as CustomBlockRow
	return fence if EventSheetRegionFacts.is_opening_fence(fence) else null


## Rename Region: the fence's own name, edited in place on the row (the same edit F2 reaches
## once the title is selected). Only the label changes; the file gains no line and loses none.
func _begin_region_rename() -> void:
	var opener: CustomBlockRow = _context_region()
	if opener == null:
		_set_status("Right-click a region's opening fence to rename it.", true)
		return
	var view: EventSheetViewport = _active_view()
	if view == null:
		return
	view.select_resource(opener, true)
	if not view.begin_edit_selected():
		_set_status("Couldn't start renaming that region.", true)


## Turn Into Group: the fenced rows become an EventGroup and the two fence lines go. One undo
## step, and nothing inside moves.
func _turn_region_into_group() -> void:
	var opener: CustomBlockRow = _context_region()
	if opener == null:
		_set_status("Right-click a region's opening fence to turn it into a group.", true)
		return
	var location: Dictionary = _ace_apply._find_resource_location(opener)
	if location.is_empty():
		_set_status("Couldn't locate that region.", true)
		return
	var made: Array[EventGroup] = []
	var changed: bool = _perform_undoable_sheet_edit("Turn Into Group", func() -> bool:
		var group: EventGroup = load(REFACTOR_PATH).region_to_group(location.get("container"), opener)
		if group == null:
			return false
		made.append(group)
		return true
	)
	if not changed:
		_set_status("That region has no closing #endregion, so there is nothing to wrap.", true)
		return
	_mark_dirty("\"%s\" is a group now - the rows are unchanged." % made[0].display_name())


## Turn Into Region: the group's header goes and its rows sit between two fences instead. A group
## that carries something a region cannot asks first, saying each thing that would go, and Cancel
## leaves it exactly as it is; a plain group turns at once, because nothing about it is lost.
func _turn_group_into_region() -> void:
	var group: EventGroup = _context_group()
	if group == null:
		_set_status(EventSheetL10n.translate("Select a group to turn it into a region."), true)
		return
	var losses: PackedStringArray = EventSheetGroupFacts.region_losses(group)
	if losses.is_empty():
		turn_group_into_region(group.group_uid)
		return
	var said: VBoxContainer = EventSheetPopupUI.form_box()
	for loss: String in losses:
		var note := EventSheetPopupUI.StateNote.new(load(SMALL_PROMPT_PATH).wrap_width())
		note.say(loss, EventSheetPopupUI.TONE_WARNING)
		said.add_child(note)
	# The question holds the group's uid, never the group: the answer runs through the undo funnel,
	# which replaces resources as it commits.
	var uid: String = group.group_uid
	load(SMALL_PROMPT_PATH).open(self, {
		"title": EventSheetL10n.translate("Turn %s into a region?") % group.display_name(),
		"say": EventSheetL10n.translate("A region only folds rows; it does not switch them or choose who runs them."),
		"body": said,
		"note": EventSheetL10n.translate("Ctrl+Z turns it back into the group."),
		"glyph": "!",
		"main": EventSheetL10n.translate("Turn Into Region"),
		"on_main": func() -> void: turn_group_into_region(uid),
	})


## The group whose uid is `uid`, anywhere on the sheet, or null.
func _group_with_uid(uid: String) -> EventGroup:
	if _current_sheet == null or uid.is_empty():
		return null
	for group: EventGroup in EventSheetGroupFacts.collect(_current_sheet.events):
		if group.group_uid == uid:
			return group
	return null


## Turns the group `uid` names into a region, in one undo step. False when it is gone.
func turn_group_into_region(uid: String) -> bool:
	var group: EventGroup = _group_with_uid(uid)
	var location: Dictionary = _ace_apply._find_resource_location(group) if group != null else {}
	if location.is_empty():
		_set_status(EventSheetL10n.translate("Couldn't locate that group."), true)
		return false
	var name_before: String = group.display_name()
	var changed: bool = _perform_undoable_sheet_edit("Turn Into Region", func() -> bool:
		return load(REFACTOR_PATH).group_to_region(location.get("container"), group)
	)
	if changed:
		_mark_dirty(EventSheetL10n.translate("\"%s\" is a #region now - the rows are unchanged.") % name_before)
	return changed


## Remove Region: both fences go, everything they held stays exactly where it was.
func _remove_context_region() -> void:
	var opener: CustomBlockRow = _context_region()
	if opener == null:
		_set_status("Right-click a region's opening fence to remove it.", true)
		return
	var location: Dictionary = _ace_apply._find_resource_location(opener)
	if location.is_empty():
		_set_status("Couldn't locate that region.", true)
		return
	var kept: Array[int] = []
	var changed: bool = _perform_undoable_sheet_edit("Remove Region", func() -> bool:
		var moved: int = load(REFACTOR_PATH).remove_region_keep_rows(location.get("container"), opener)
		if moved < 0:
			return false
		kept.append(moved)
		return true
	)
	if not changed:
		_set_status("That region has no closing #endregion, so there is no pair to remove.", true)
		return
	_mark_dirty("Region removed - %d row(s) kept." % kept[0])


## Open / Close Region on one opening fence: the view folds it exactly as its ▶ mark does, and the
## fold is remembered beside the sheet rather than written into it.
func _toggle_context_region_fold() -> void:
	var view: EventSheetViewport = _active_view()
	if _context_region() == null or view == null:
		return
	if _context_row.children.is_empty():
		_set_status(EventSheetRegionFacts.unclosed_note(_context_row.source_resource), true)
		return
	view.toggle_row_fold_by_uid(_context_row.row_uid)


## Fold all / Unfold all regions: one gesture for the whole sheet, folding when anything is
## open and opening when everything is shut, so the item is a toggle rather than two commands.
func _toggle_all_region_folds() -> void:
	var view: EventSheetViewport = _active_view()
	if view == null:
		return
	var opening: bool = not view.any_region_open()
	view.set_region_folds(not opening)
	_set_status("Regions opened." if opening else "Regions closed.")


## The strip's door on an exported packed list that starts as a bare `[]`: the declaration is written with the
## constructor instead (`PackedStringArray()`), in one undo step. Nothing else about the variable changes.
func fix_packed_list_variable(finding: Dictionary) -> bool:
	var variable: LocalVariable = finding.get("variable") as LocalVariable
	if variable == null or _ace_apply._find_resource_location(variable).is_empty():
		_set_status(EventSheetL10n.translate("Couldn't locate that variable."), true)
		return false
	var changed: bool = _perform_undoable_sheet_edit("Write Packed List Safely", func() -> bool:
		variable.kept_list_spelling = false
		return true
	)
	if changed:
		_mark_dirty(EventSheetL10n.translate("%s is written the safe way now.") % variable.name)
	return changed


## The help strip's door on a fence without its other half: an opener gets its `#endregion` after
## the last row before the next head, a closer that closes nothing is removed. One undo step either
## way. The fence is found by the row the finding was stamped on, never held across the edit.
func fix_region_fence(finding: Dictionary) -> bool:
	var fence: CustomBlockRow = null
	var view: EventSheetViewport = _active_view()
	for entry: Dictionary in view.get_flat_rows() if view != null else []:
		var row_data: EventRowData = entry.get("row")
		if row_data != null and row_data.row_uid == str(finding.get("row_uid", "")):
			fence = row_data.source_resource as CustomBlockRow
	var location: Dictionary = _ace_apply._find_resource_location(fence) if fence != null else {}
	if location.is_empty():
		_set_status(EventSheetL10n.translate("Couldn't locate that region."), true)
		return false
	var closing: bool = str(finding.get("fix", "")) == EventSheetRegionFacts.FIX_ADD_CLOSER
	var changed: bool = _perform_undoable_sheet_edit("Close Region" if closing else "Remove #endregion", func() -> bool:
		var container: Array = location.get("container")
		var at: int = container.find(fence)
		if not closing:
			container.remove_at(at)
			return true
		var close_at: int = EventSheetRegionFacts.closer_insert_index(container, at)
		if close_at < 0:
			return false
		container.insert(close_at, EventSheetRegionFacts.make_fence("", true))
		return true
	)
	if changed:
		_mark_dirty(EventSheetL10n.translate("\"%s\" closes now.") % EventSheetRegionFacts.display_name(fence)
			if closing else EventSheetL10n.translate("Removed the #endregion that closed nothing."))
	return changed


# ── Autoload (Singleton) sheets ───────────────────────────────────────────────────────


## The testable core: compiles next to the sheet and writes the autoload entry.
## Returns "" on success or the user-facing problem.
func _register_autoload_entry(sheet: EventSheetResource, sheet_path: String, omit_banner: bool = false) -> String:
	var autoload_name: String = sheet.autoload_name.strip_edges()
	if autoload_name.is_empty() or not EventSheetIdentifierRules.is_valid(autoload_name):
		return "Autoload needs a valid name (Sheet Type… → Autoload name)."
	if sheet_path.is_empty():
		return "Save the sheet first - the autoload entry must point at a real file."
	var output_path: String = sheet_path.get_basename() + ".gd"
	var guard: GDScript = load("res://addons/eventsheet/editor/dock/autoload_guard.gd")
	guard.adopt_from_disk()
	if not guard.held_elsewhere(autoload_name, output_path).is_empty():
		return "An autoload named \"%s\" already exists and points elsewhere - pick another name." % autoload_name
	var compile_result: Dictionary = load(SHEET_COMPILER_PATH).compile(sheet, output_path, omit_banner)
	if not bool(compile_result.get("success", false)):
		return load("res://addons/eventforge/failure_words.gd").compile_problem(compile_result, "Autoload not registered: the sheet doesn't compile.")
	# One step on Godot's own undo history; the .gd file written above stays on disk.
	return guard.add(autoload_name, output_path)

# ── Addon-author loop - extracted to dock/author_loop.gd ─────────────────────────────
var _author_loop: RefCounted = null


func _ensure_author_loop() -> RefCounted:
	if _author_loop == null:
		_author_loop = load(AUTHOR_LOOP_PATH).new(self)
	return _author_loop


func _collect_publish_surface(sheet: EventSheetResource) -> Dictionary:
	return load(AUTHOR_LOOP_PATH).collect_publish_surface(sheet)


static func publish_surface_text(surface: Dictionary) -> String:
	return load(AUTHOR_LOOP_PATH).publish_surface_text(surface)


func _generate_pack_readme(sheet: EventSheetResource) -> String:
	return load(AUTHOR_LOOP_PATH).generate_pack_readme(sheet)


func _open_publish_preview() -> void:
	_ensure_author_loop().open_publish_preview()


func _open_test_bench() -> void:
	_ensure_author_loop().open_test_bench()


func _build_test_bench(sheet: EventSheetResource, scene_path: String) -> String:
	return _ensure_author_loop().build_test_bench(sheet, scene_path)

# ── Project-wide find / replace / usages - extracted to dock/project_find.gd ─────────
# (Dock decomposition arc: state + logic live in the helper; these delegates keep the
# public/test surface stable.)
var _project_find: RefCounted = null


func _open_project_find(initial_query: String = "") -> void:
	if _project_find == null:
		_project_find = load(PROJECT_FIND_PATH).new(self)
	_project_find.open(initial_query)


# ── Project View - every sheet on one page → self_doc/project_view_panel.gd ──────────
var _project_view: RefCounted = null


## Opens the Project View. The sheets are gathered here, once, from the tabs this session has open;
## the panel joins them and shows the result. Findings and profiler milliseconds are handed in from
## what this session already HAS - the last Doctor run and the last profiled run - and are empty when
## nobody has run either. The window never starts a run of its own to fill a column, because a page
## that costs a run is a page nobody opens twice.
func _open_project_view() -> void:
	if _project_view == null:
		_project_view = load(PROJECT_VIEW_PANEL_PATH).new(self)
	var inputs: Dictionary = _project_view_inputs()
	_project_view.open(inputs["sheets"], inputs["findings"], inputs["timings"], inputs["checked"])


## Everything the page is built from, gathered in one place so what the window is handed is what a
## test can read. All of it is what this session already has: the open tabs, the last Doctor run's
## findings and whether there was one, and what the last profiled run cost each of those sheets.
func _project_view_inputs() -> Dictionary:
	var sheets: Dictionary = _open_sheets_by_path()
	return {
		"sheets": sheets,
		"findings": load("res://addons/eventsheet/editor/dock/project_doctor_panel.gd").doctor_findings(),
		"checked": load("res://addons/eventsheet/editor/dock/project_doctor_panel.gd").doctor_ran(),
		"timings": EventSheetRunProfile.milliseconds_by_sheet(sheets),
	}


## The sheets this session already has in hand, keyed by the path each was opened from. Open tabs
## only: this is a roll-up of what is here, not a scan of res://, and a sheet nobody opened is not
## something this window learned anything new about.
func _open_sheets_by_path() -> Dictionary:
	var sheets: Dictionary = {}
	for tab: Dictionary in _open_tabs:
		var sheet: Variant = tab.get("sheet")
		if not sheet is EventSheetResource:
			continue
		var path: String = str(tab.get("path", "")).strip_edges()
		if path.is_empty():
			path = str((sheet as EventSheetResource).resource_path).strip_edges()
		if not path.is_empty():
			sheets[path] = sheet
	return sheets


# ── Project Doctor - health-audit window → dock/project_doctor_panel.gd ──
func _open_project_doctor() -> void:  # Tools menu (id 7)
	_doctor.open()


## What a save learns about the file it wrote (the engine's check of the whole script, the compiler's
## warnings), built the first time a save needs it.
const SAVE_CHECKS_PATH := "res://addons/eventsheet/editor/dock/save_checks.gd"
var _save_checks: RefCounted = null


func save_checks() -> RefCounted:
	if _save_checks == null:
		_save_checks = load(SAVE_CHECKS_PATH).new()
		_save_checks.init(self)
	return _save_checks


## Runs EventSheetDiagnostics over the current sheet, paints per-row error markers on the active
## view, and jumps to the first flagged row. Returns the flagged-row count. The "error → row"
## deep-link: a bad ƒx expression or GDScript block lands you ON the offending row, not a status
## line you then have to hunt down. Clears markers (and returns 0) when the sheet is clean.
func _run_diagnostics() -> int:
	if _current_sheet == null:
		return 0
	var view: EventSheetViewport = _active_view()
	if view == null:
		return 0
	var diagnostics: Array = load(DIAGNOSTICS_PATH).analyze(_current_sheet, _ace_registry)
	# The lint's marks and the engine's (a save's whole-script check) are painted together: a row the
	# lint could only call "does not compile" takes the engine's sentence, and rows only the engine
	# could place keep their mark.
	load(SAVE_CHECKS_PATH).set_lint_layer(_current_sheet, diagnostics)
	var count: int = view.set_row_diagnostics(load(SAVE_CHECKS_PATH).merged_diagnostics(_current_sheet))
	if count > 0:
		view.reveal_and_select_first_diagnostic()
	# Push the result to the banner's health chip - save-time / on-demand only, so the chip
	# reflects a real check, never an ambient recompile.
	if _identity_banner != null:
		_identity_banner.set_health(count)
	return count


## Tools ▸ Check Sheet for Errors - run diagnostics on demand and report.
func _run_diagnostics_action() -> void:
	if _current_sheet == null:
		_set_status("Open or create a sheet first.", true)
		return
	var count: int = _run_diagnostics()
	if count > 0:
		_set_status("%d row(s) need attention - jumped to the first (hover the red rows for details)." % count, true)
	else:
		_set_status("No issues found - every ƒx expression and script block compiles.")


## Menu ▸ Manual…, F1, and EventSheets.open_docs all land here. With no id, whatever the reader
## has SELECTED answers - a condition or action row with its entry, an object label with the
## object's reference page, a group with the Manual's page on groups, a behavior's Include bar
## with that behavior's reference - which is what makes F1 "help for this", not "open the manual".
## Returns false when the id names nothing, so the caller can say so.
func open_documentation(doc_id: String = "", anchor: String = "") -> bool:
	var target: String = doc_id
	if target.is_empty():
		target = _selected_row_doc_id()
	if _docs.open(target, anchor):
		return true
	if target.is_empty():
		return false
	# A verb the live registry no longer offers (a pack removed since the sheet was written):
	# say so and fall back to the index rather than leaving the reader on a stale page. The
	# ANSWER is still false - the reader gets a page, but the caller asked whether THAT id is
	# documented, and reporting the index as a hit is how a renamed guide ships unnoticed.
	_set_status("No documentation for that row - what it uses is not in this project's vocabulary.", true)
	_docs.open("")
	return false


## Opens the Behaviour library window on a pack that waits in the library - the picker's library
## suggestion and a behaviour page's Add to project both land here.
func open_library_pack(pack_dir: String) -> void:
	open_behaviour_library(pack_dir)


## View > Manual beside the sheet: the Manual as a dock next to the sheet, opened on whatever is
## selected (or the page it was last left on), or put away again when it is already showing.
func toggle_manual_beside() -> void:
	if bool(load(DOC_DOCK_PATH).toggle_beside(_selected_row_doc_id())):
		_set_status(EventSheetL10n.translate("The Manual is beside the sheet and follows what you select."))
	elif not bool(load(DOC_DOCK_PATH).is_shown_beside()):
		_set_status(EventSheetL10n.translate("The Manual is no longer beside the sheet."))


## The last page the reader had open in the Manual, for Ctrl+F1 - "take me back to what I was
## reading" rather than "explain this row". "" when they have not opened it yet, which lands them on
## the index, and that is the right answer: there is nothing to go back to.
func last_read_doc_id() -> String:
	var history: Script = load("res://addons/eventsheet/editor/docs/doc_history.gd") as Script
	return "" if history == null else str(history.call("current"))


## Menu > Manual...: the Manual window on the page the reader was reading last,
## or its home when they have not opened it yet. F1 is the door that explains the selection.
func open_manual_where_left() -> void:
	_docs.open(last_read_doc_id())


## The row menu's "What does this do?". The CLICKED SPAN decides: right-clicking the third
## condition explains that condition, not the row's trigger. The span metadata is the same
## context the row menu itself was built from, so the entry and the page can never disagree.
func explain_row(resource: Resource) -> void:
	open_documentation(load(DOC_EXPLAIN_PATH).doc_id_for_row(resource, _context_hit.get("span_metadata", {})))


## The doc id of the first selected row that names a verb, or "" when the selection explains
## nothing (a comment, a blank group, or no selection at all).
func _selected_row_doc_id() -> String:
	if _viewport == null:
		return ""
	for row_data: EventRowData in _viewport.get_selected_rows():
		if row_data == null:
			continue
		# A clicked condition, action or trigger answers with its own page, not its object's: F1 on
		# the words "Is on floor" asks about Is on floor. A click on the object label still asks about
		# the object, and the router below answers that.
		var verb_page: String = _clicked_verb_doc_id(row_data)
		if not verb_page.is_empty():
			return verb_page
		# The whole selection is offered, not only its verb: an object label, a group band and a
		# behavior's Include bar each have their own page, and one router decides which.
		var doc_id: String = load(DOC_HELP_TARGET_PATH).doc_id_for(_current_sheet,
			row_data.source_resource, _selection_span_metadata(row_data))
		if not doc_id.is_empty():
			return doc_id
	return ""


## The page of the condition, action or trigger whose words the reader clicked in `row_data`, or ""
## when the clicked cell is not a verb's words (an object label, nothing clicked, another row).
func _clicked_verb_doc_id(row_data: EventRowData) -> String:
	var clicked: EventSheetSemanticSpan = _viewport.get_selected_span() if _viewport != null else null
	if clicked == null or not row_data.spans.has(clicked) or not (clicked.metadata is Dictionary):
		return ""
	var metadata: Dictionary = clicked.metadata as Dictionary
	if not (str(metadata.get("kind", "")) in ["condition", "action", "trigger"]):
		return ""
	if str(clicked.text).strip_edges() == str(metadata.get("object_label", "")).strip_edges():
		return ""
	return str(load(DOC_EXPLAIN_PATH).doc_id_for_row(row_data.source_resource, metadata))


## The span metadata F1 answers from. A click has one (the exact condition, the object label that
## was pointed at); a KEY does not, so the row's own leading object label stands in - which is what
## a reader pressing F1 on a row about the player means by "this".
func _selection_span_metadata(row_data: EventRowData) -> Dictionary:
	if row_data == null:
		return {}
	# The cell the reader clicked answers first: F1 on the third condition is help for that condition.
	var clicked: EventSheetSemanticSpan = _viewport.get_selected_span() if _viewport != null else null
	if clicked != null and row_data.spans.has(clicked) and clicked.metadata is Dictionary \
			and not (clicked.metadata as Dictionary).is_empty():
		return clicked.metadata as Dictionary
	for span: EventSheetSemanticSpan in row_data.spans:
		# A span's metadata is a Variant and is routinely null, so it is asked what it IS before it
		# is asked anything else.
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if not str(metadata.get("object_label", "")).strip_edges().is_empty():
			return metadata
		if str(metadata.get("kind", "")) == "pack_include":
			return metadata
	return {}


## The Manual, kept beside the sheet and following the reader. Called on every selection change:
## with Follow selection on, the docked Manual answers for whatever is now selected without a key
## being pressed. Silent when the Manual is not docked, not open, or not following - a reader who
## has not asked for this must never have a page change under them.
func _follow_selection_in_manual() -> void:
	var manual: EditorDock = load(DOC_DOCK_PATH).active_dock()
	if manual == null or not manual.is_following():
		return
	var doc_id: String = _selected_row_doc_id()
	if doc_id.is_empty():
		return
	manual.follow_documentation(doc_id)


## The picker's "read more" affordance: the highlighted verb's pack guide. Routed through the
## public "addon:<pack>" doc id rather than straight at a URL, so this caller needs no edit the
## day that id starts resolving to something other than a browser tab. The picker emits and
## never navigates itself.
## The picker's per-entry "?". It opens the verb's entry in the Manual - docked and following when
## the reader keeps it there, a window otherwise - and the picker stays open behind it, because the
## reader was in the middle of choosing something.
func _on_picker_help_requested(definition: ACEDefinition) -> void:
	if definition == null:
		return
	open_documentation(load(DOC_EXPLAIN_PATH).doc_id_for_definition(definition))


func _on_picker_guide_requested(definition: ACEDefinition) -> void:
	if definition == null:
		return
	var pack_dir: String = load(EVENTSHEETS_API_PATH).addon_pack_directory(definition.provider_id)
	var guide_id: String = "addon:%s" % pack_dir
	if pack_dir.is_empty() or not load(EVENTSHEETS_API_PATH).open_docs(guide_id):
		return
	# Said where it really opened: a guide that ships with the plugin is drawn in the Manual, and
	# only one that did not ship goes to the browser.
	var explain: Script = load(DOC_EXPLAIN_PATH)
	var guide_title: String = str(load(EVENTSHEETS_API_PATH).addon_guide_name(pack_dir)).replace("-", " ")
	_set_status(explain.opened_line(EventSheetL10n.translate("the %s guide") % guide_title,
		bool(explain.opens_inside(guide_id))))


## The report links: the one repository address and the forms the plugin opens (eventforge/report_links.gd).
const REPORT_LINKS = preload("res://addons/eventforge/report_links.gd")
## The addon's issue tracker, derived from the one repository address.
const ISSUES_URL: String = REPORT_LINKS.NEW_ISSUE_URL


## The report skeleton the tracker opens with. Static and pure so the exact text that travels is
## testable without opening a browser. A report that names the plugin build, the Godot build and the
## platform is one a maintainer can act on immediately; asking for them afterwards costs a round trip
## and usually loses the reporter. Exactly those three facts travel - deliberately no project name,
## no file paths, no user name, nothing out of the user's sheets.
static func issue_report_body() -> String:
	return "\n".join([
		"### What happened",
		"",
		"",
		"### What you expected instead",
		"",
		"",
		"### Steps to reproduce",
		"",
		"1. ",
		"2. ",
		"",
		"### Environment",
		"",
		"- EventSheets: %s" % load(SHEET_COMPILER_PATH).VERSION,
		"- Godot: %s" % str(Engine.get_version_info().get("string", "unknown")),
		"- Platform: %s" % OS.get_name(),
	])


## Tools ▾ "Report an Issue…" : opens the tracker's bug form in the
## browser with the plugin version, the Godot version and the platform filled in. The browser shows the
## whole report before anything is sent, so nothing leaves the machine without the user reading it and
## pressing submit.
func _report_issue() -> void:
	REPORT_LINKS.open(issue_report_url())
	_set_status("Opened the issue tracker in your browser - your Godot and plugin versions are pre-filled.")


## The address the bug form opens at. Pure over the running versions, so a test pins what travels.
static func issue_report_url() -> String:
	return REPORT_LINKS.bug_url(load(SHEET_COMPILER_PATH).VERSION,
		str(Engine.get_version_info().get("string", "unknown")), OS.get_name())


## Writes the always-current project vocabulary reference (EventSheetVocabularyDoc) -
## the answer to "what can I say in this project?" as one committed markdown file.
func _generate_vocabulary_doc() -> void:
	var doc_path: String = load(VOCABULARY_DOC_PATH).write()
	if doc_path.is_empty():
		_set_status("Couldn't write the vocabulary doc to %s." % load(VOCABULARY_DOC_PATH).doc_path(), true)
		return
	if Engine.is_editor_hint() and is_inside_tree():
		load("res://addons/eventsheet/editor/project_reading.gd").tell(PackedStringArray([doc_path]))
	_set_status("Vocabulary doc written to %s." % doc_path)


## Command palette ▸ Split Scene Into Chunks / Merge Chunks: the two world-building errands the
## Streamer packs ship with. Built on first open, so a workspace that never streams pays nothing,
## and parented to the editor base control the way every other dialog here is.
func _open_chunk_tools(splitting: bool) -> void:
	if _chunk_tools_dialog == null:
		_chunk_tools_dialog = load("res://addons/eventsheet/editor/chunk_tools_dialog.gd").new()
	var edited: String = ""
	if Engine.is_editor_hint() and EditorInterface.get_edited_scene_root() != null:
		edited = EditorInterface.get_edited_scene_root().scene_file_path
	if splitting:
		_chunk_tools_dialog.open_split(self, edited)
	else:
		_chunk_tools_dialog.open_merge(self, edited)


## Command palette ▸ Export Mod Template: the starter mod folder a game hands its modders, with
## its manifest already filled in (mod_template_dialog.gd). Built on first open, so a project that
## never ships mod support pays nothing.
func _open_mod_template() -> void:
	if _mod_template_dialog == null:
		_mod_template_dialog = load("res://addons/eventsheet/editor/mod_template_dialog.gd").new()
	_mod_template_dialog.open(self)


## Tools ▸ Lift Workbench: the developer-side bench a recogniser is written on - paste code, see per
## line what claims it, the rows it opens as, and whether it saves back byte-identically
## (dock/lift_workbench.gd). Built on first open, so a workspace that never asks for it pays nothing.
func open_lift_workbench() -> void:
	if _lift_workbench == null:
		_lift_workbench = load("res://addons/eventsheet/editor/dock/lift_workbench.gd").new()
		_lift_workbench.init(self)
	_lift_workbench.open()


## View ▸ Preview In Language: renders every globe-marked value in the sheet in the chosen locale
## (or in pseudo), and points Godot's own locale test setting at it so the next Play speaks it too.
## A lens over the SHEET - the sheet on disk is untouched and clearing puts every row back. It is not
## a lens over the PROJECT: `persist` really does write Godot's locale test setting into
## project.godot, which is the point (the next Play speaks the previewed language), so the status
## line says so and picking "As authored" removes the setting again rather than storing an empty one.
## `persist` writes Godot's own locale test setting to project.godot, which is what makes the NEXT
## Play speak the previewed language. The suite drives the same path with it off, so previewing in a
## test can never leave a setting behind in the user's project file.
func _preview_in_language(locale: String, persist: bool = true) -> void:
	if locale.is_empty():
		load(GAME_CATALOG_PATH).clear_preview()
		load(GAME_CATALOG_PATH).set_test_locale("", persist)
		_refresh_after_edit()
		_set_status("Rows read as you wrote them again, and Godot's Locale > Test setting is cleared.")
		return
	var catalog_path: String = _translation_studio.catalog_path()
	var messages: Dictionary = {}
	if locale != load(GAME_CATALOG_PATH).PSEUDO_LOCALE:
		var catalog: Dictionary = load(TRANSLATION_SCAN_PATH).read_catalogs(catalog_path)
		for row: Variant in (catalog["rows"] as Array):
			var text: String = str((row as Dictionary).get(locale, "")).strip_edges()
			if not text.is_empty():
				messages[str((row as Dictionary).get(load(TRANSLATION_SCAN_PATH).KEY_COLUMN, ""))] = text
	load(GAME_CATALOG_PATH).set_preview(locale, messages, catalog_path)
	load(GAME_CATALOG_PATH).set_test_locale(locale, persist)
	_refresh_after_edit()
	if locale == load(GAME_CATALOG_PATH).PSEUDO_LOCALE:
		_set_status("Previewing pseudo - a label that clips here clips in German. The sheet is untouched; Godot's Locale > Test setting now points at pseudo, so the next Play speaks it too. Pick \"As authored\" to put both back.")
		return
	_set_status("Previewing %s - %d translated string(s) from %s. The sheet is untouched; Godot's Locale > Test setting now points at %s, so the next Play speaks it too. Pick \"As authored\" to put both back." % [
		locale, messages.size(), catalog_path, locale])


## Refills the View ▸ Preview In Language submenu from the catalog on disk, so a language column a
## translator just added is pickable without reopening the workspace. Item 0 is always "as
## authored" - the way back, which is what makes previewing safe to try.
func _rebuild_preview_language_menu() -> void:
	if _preview_language_menu == null:
		return
	_preview_language_menu.clear()
	var active: String = load(GAME_CATALOG_PATH).preview_locale()
	_preview_language_menu.add_radio_check_item("As authored (English)", 0)
	_preview_language_menu.set_item_checked(0, active.is_empty())
	var languages: PackedStringArray = _preview_languages()
	for index: int in range(languages.size()):
		var locale: String = languages[index]
		var label: String = "Pseudo (finds clipped labels)" if locale == load(GAME_CATALOG_PATH).PSEUDO_LOCALE \
			else "%s  (%s)" % [TranslationServer.get_locale_name(locale), locale]
		_preview_language_menu.add_radio_check_item(label, index + 1)
		_preview_language_menu.set_item_checked(index + 1, locale == active)


## Every language the sheet can be previewed in: the catalog's own columns plus pseudo.
func _preview_languages() -> PackedStringArray:
	var languages: PackedStringArray = PackedStringArray()
	var catalog: Dictionary = load(TRANSLATION_SCAN_PATH).read_catalogs(_translation_studio.catalog_path())
	for locale: String in (catalog["locales"] as PackedStringArray):
		if locale != load(TRANSLATION_SCAN_PATH).SOURCE_COLUMN and not languages.has(locale):
			languages.append(locale)
	if not languages.has(load(GAME_CATALOG_PATH).PSEUDO_LOCALE):
		languages.append(load(GAME_CATALOG_PATH).PSEUDO_LOCALE)
	return languages


# ── Sheet backups - the save-time ring (core in EventSheetBackups) ────────────────────
var _backups_window: Window = null
var _backups_list: ItemList = null
var _backups_put_back_row: HBoxContainer = null
var _backups_put_back_line: Label = null


func _open_sheet_backups() -> void:
	var nothing_to_put_back: bool = load("res://addons/eventsheet/editor/dock/project_replace.gd").list_sets().is_empty()
	if (_current_sheet == null or _current_sheet_path.is_empty()) and nothing_to_put_back:
		_set_status("Backups track saved sheets - save this sheet first.", true)
		return
	if _backups_window == null:
		_backups_window = Window.new()
		_backups_window.title = "Sheet Backups"
		_backups_window.size = Vector2i(EventSheetPalette.scaled(720), EventSheetPalette.scaled(440))
		_backups_window.close_requested.connect(func() -> void: _backups_window.hide())
		var box: VBoxContainer = VBoxContainer.new()
		_backups_list = ItemList.new()
		_backups_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_backups_list.item_activated.connect(func(_index: int) -> void: _on_restore_backup_pressed())
		var list_card: PanelContainer = EventSheetPopupUI.panel_section(_backups_list)
		list_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(list_card)
		var restore_button: Button = Button.new()
		restore_button.text = EventSheetL10n.translate("Restore into editor (unsaved - Save to keep)")
		restore_button.pressed.connect(_on_restore_backup_pressed)
		box.add_child(restore_button)
		# The way back from the last Replace in Project: what it restores, and the button. Shown only
		# while there is something to put back.
		_backups_put_back_row = HBoxContainer.new()
		_backups_put_back_line = EventSheetPopupUI.hint_label("")
		_backups_put_back_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_backups_put_back_row.add_child(_backups_put_back_line)
		var put_back_button: Button = Button.new()
		put_back_button.text = EventSheetL10n.translate("Put them all back")
		put_back_button.tooltip_text = EventSheetL10n.translate("Puts every file the last Replace in Project wrote back as it was.")
		put_back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		put_back_button.pressed.connect(func() -> void:
			_set_status(load("res://addons/eventsheet/editor/dock/project_replace.gd").put_back_newest())
			_refresh_backups_put_back())
		_backups_put_back_row.add_child(put_back_button)
		box.add_child(_backups_put_back_row)
		_backups_window.add_child(EventSheetPopupUI.window_body(box))
		add_child(_backups_window)
	_refresh_backups_put_back()
	_backups_list.clear()
	for backup_path: String in EventSheetBackups.list_backups(_current_sheet_path):
		var stamp: String = Time.get_datetime_string_from_unix_time(int(FileAccess.get_modified_time(backup_path))).replace("T", " ")
		_backups_list.add_item("%s - %s" % [stamp, backup_path.get_file()])
		_backups_list.set_item_metadata(_backups_list.item_count - 1, backup_path)
	if _backups_list.item_count == 0:
		_backups_list.add_item("(no backups yet - they appear from the second save on)")
		_backups_list.set_item_disabled(0, true)
	EventSheetWindowPlacement.popup_centered(_backups_window)


## Says what Put them all back would restore (how many files, and when), or hides the row when nothing is kept.
func _refresh_backups_put_back() -> void:
	var line: String = load("res://addons/eventsheet/editor/dock/project_replace.gd").newest_set_line()
	_backups_put_back_row.visible = not line.is_empty()
	_backups_put_back_line.text = line


func _on_restore_backup_pressed() -> void:
	var selected: PackedInt32Array = _backups_list.get_selected_items()
	if selected.is_empty() or _backups_list.get_item_metadata(selected[0]) == null:
		return
	var chosen_backup: String = str(_backups_list.get_item_metadata(selected[0]))
	_backups_window.hide()
	if not _dirty:
		_restore_backup_path(chosen_backup)
		return
	# Unsaved edits are about to be replaced and the undo history cleared: ask, and keep them first.
	load("res://addons/eventsheet/editor/dock/ask_first.gd").ask(self,
		EventSheetL10n.translate("Replace your unsaved changes?"),
		EventSheetL10n.translate("Your unsaved changes to this sheet are replaced, and Ctrl+Z cannot bring them back. They are kept in Sheet Backups first."),
		EventSheetL10n.translate("Restore"), func() -> void:
			load("res://addons/eventsheet/editor/dock/restore_guard.gd").keep_unsaved_state(_current_sheet, _current_sheet_path)
			_restore_backup_path(chosen_backup))


## Restores a backup INTO the editor as an unsaved change: every storage property of
## the backup is copied onto the open sheet (same object - tabs, viewport and code
## panel stay coherent), the user reviews and saves to keep it. Nothing on disk
## changes until that save, and the save itself backs up the pre-restore state.
func _restore_backup_path(backup_path: String) -> void:
	var backup: EventSheetResource = null
	if backup_path.get_extension() == "gd":
		# A GDScript-backed sheet's backup IS plain source: re-import it through the lifter,
		# then keep the OPEN sheet's source path + read-only state (the imported copy has
		# neither, and the property loop below would otherwise blank them).
		backup = load(GDSCRIPT_IMPORTER_PATH).new().import_external_source(FileAccess.get_file_as_string(backup_path))
		if backup != null:
			# Reading a file as text takes its byte order mark off: the sheet has to remember it had one.
			if load("res://addons/eventforge/file_layout.gd").starts_with_bom(backup_path):
				backup.file_layout["bom"] = true
			backup.external_source_path = _current_sheet.external_source_path
			backup.read_only = _current_sheet.read_only
	else:
		backup = ResourceLoader.load(backup_path, "", ResourceLoader.CACHE_MODE_IGNORE) as EventSheetResource
	if backup == null:
		_set_status("Couldn't load that backup.", true)
		return
	for property: Dictionary in backup.get_property_list():
		var property_name: String = str(property.get("name"))
		if (int(property.get("usage", 0)) & PROPERTY_USAGE_STORAGE) != 0 \
				and not property_name.begins_with("resource_") and property_name != "script":
			_current_sheet.set(property_name, backup.get(property_name))
	_dirty = true
	_clear_undo_history()
	_refresh_after_edit()
	_refresh_title_strip()
	_set_status("Backup restored into the editor (unsaved) - Save to keep it, reopen the sheet to discard.")


## Writes a deep copy of the current sheet into the project templates dir (never
## overwrites - an existing name gets a -2/-3 suffix). It joins the New… menu
## immediately (the menu rescans on every open).
func _save_as_project_template() -> void:
	if _current_sheet == null:
		return
	var dir_path: String = load(TEMPLATES_PATH).templates_dir()
	DirAccess.make_dir_recursive_absolute(dir_path)
	var base_name: String = _current_sheet.custom_class_name.to_snake_case()
	if base_name.is_empty():
		base_name = _current_sheet_path.get_file().get_basename() if not _current_sheet_path.is_empty() else "template"
	var target: String = dir_path.path_join(base_name + ".tres")
	var suffix: int = 2
	while FileAccess.file_exists(target):
		target = dir_path.path_join("%s-%d.tres" % [base_name, suffix])
		suffix += 1
	if ResourceSaver.save(_current_sheet.duplicate(true), target) != OK:
		_set_status("Couldn't write the template to %s." % target, true)
		return
	if Engine.is_editor_hint() and is_inside_tree():
		load("res://addons/eventsheet/editor/project_reading.gd").tell(PackedStringArray([target]))
	_set_status("Template saved: %s - it's in the New… menu now." % target + load("res://addons/eventsheet/editor/project_reading.gd").later)


static func list_project_sheets() -> PackedStringArray:
	return load(PROJECT_FIND_PATH).list_project_sheets()


static func find_in_sheet(sheet: EventSheetResource, needle: String) -> Array:
	return load(PROJECT_FIND_PATH).find_in_sheet(sheet, needle)


# ── Bookmarks panel - extracted to dock/bookmarks_panel.gd ───────────────────────────
var _bookmarks_panel: RefCounted = null


func _ensure_bookmarks_panel() -> RefCounted:
	if _bookmarks_panel == null:
		_bookmarks_panel = load(BOOKMARKS_PANEL_PATH).new(self)
	return _bookmarks_panel

# ── the minimap column - drawn by dock/minimap.gd ────────────────────────────────────
# Three states, two of them the user's: AUTO (nothing stored, the default) shows the column on a
# sheet long enough to need one and hides it on a short one, and an explicit choice, once made,
# holds for every sheet and persists per-project per-user (editor metadata, never repo state).
const MINIMAP_AUTO := -1
const _MINIMAP_META: String = "minimap"


## Whether the column should be on RIGHT NOW: the user's choice if they made one, else the sheet's
## own length. Pure over the count, so the auto rule is pinned without an editor.
static func minimap_shown_for(choice: int, event_count: int) -> bool:
	if choice == MINIMAP_AUTO:
		return event_count > EventSheetMinimap.AUTO_SHOW_EVENT_COUNT
	return choice == 1


func _minimap_choice() -> int:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		return int(EditorInterface.get_editor_settings().get_project_metadata("eventsheets", _MINIMAP_META, MINIMAP_AUTO))
	return MINIMAP_AUTO


func _minimap_enabled() -> bool:
	var event_count: int = _viewport.get_total_row_count() if _viewport != null else 0
	return minimap_shown_for(_minimap_choice(), event_count)


## Re-decides the column's visibility after a sheet is opened or rebuilt. Hidden costs nothing:
## a hidden Control never draws, and the column holds no state of its own.
func _apply_minimap_pref() -> void:
	if _minimap == null:
		return
	_minimap.set_source(_viewport)
	_minimap.visible = _minimap_enabled()
	if _minimap.visible:
		_minimap.queue_redraw()


func _toggle_minimap(view_popup: PopupMenu) -> void:
	var shown: bool = not _minimap_enabled()
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		EditorInterface.get_editor_settings().set_project_metadata("eventsheets", _MINIMAP_META, 1 if shown else 0)
	if _minimap != null:
		_minimap.set_source(_viewport)
		_minimap.visible = shown
		_minimap.queue_redraw()
	if view_popup != null:
		var item_index: int = view_popup.get_item_index(46)  # View ▸ Minimap (27 is the Patterns lens)
		if item_index >= 0:
			view_popup.set_item_checked(item_index, shown)
	_set_status("Minimap on - the whole sheet down the right edge." if shown
		else "Minimap off.")


# ── Outline panel - extracted to dock/outline_panel.gd ───────────────────────────────
var _outline_panel: RefCounted = null


func _ensure_outline_panel() -> RefCounted:
	if _outline_panel == null:
		_outline_panel = load(OUTLINE_PANEL_PATH).new(self)
	return _outline_panel


func _open_outline_panel() -> void:
	_ensure_outline_panel().open()




# ── Sheet map - extracted to dock/sheet_map_panel.gd ─────────────────────────────────
var _sheet_map_panel: RefCounted = null


func _ensure_sheet_map_panel() -> RefCounted:
	if _sheet_map_panel == null:
		_sheet_map_panel = load(SHEET_MAP_PANEL_PATH).new(self)
	return _sheet_map_panel


func _open_sheet_map_panel() -> void:
	_ensure_sheet_map_panel().open()


var _outline_tree: Tree:
	get: return _ensure_outline_panel().tree
	set(value): _ensure_outline_panel().tree = value


# Forwarding properties (tests reach these directly - keep them settable).
var _bookmarks_tree: Tree:
	get: return _ensure_bookmarks_panel().tree
	set(value): _ensure_bookmarks_panel().tree = value


func _open_bookmarks_panel() -> void:
	_ensure_bookmarks_panel().open()


func _refresh_bookmarks_list() -> void:
	_ensure_bookmarks_panel().refresh()


## Ctrl+/: toggles the selected rows' enabled state (the sheet's "comment out").
func _toggle_selected_rows_enabled() -> void:
	if _viewport == null or _current_sheet == null:
		return
	var targets: Array[Resource] = []
	var blocks: int = 0
	for row_data: EventRowData in _active_view().get_selected_rows():
		if row_data != null and row_data.source_resource is CustomBlockRow:
			blocks += 1
		elif row_data != null and row_data.source_resource != null:
			targets.append(row_data.source_resource)
	if targets.is_empty():
		if blocks > 0:
			_refuse_block_disable()
		return
	var changed: bool = _perform_undoable_sheet_edit("Toggle Row Enabled", func() -> bool:
		for target: Resource in targets:
			target.set("enabled", not bool(target.get("enabled")))
		return true
	)
	if changed:
		_refresh_after_edit()
		_mark_dirty("Toggled %d row(s)." % targets.size())
		if blocks > 0:
			_refuse_block_disable()


## A block writes its line whether or not a flag says otherwise, so the keys that switch a row off
## leave a block alone and say so, in the status bar's refusal voice.
func _refuse_block_disable() -> void:
	_set_status(EventSheetL10n.translate("A block cannot be disabled. Delete it to stop it writing its line."), true)


## Alt+Up/Down: moves the selected row past its flat neighbor (reuses the drag machinery).
func _move_selected_row(direction: int) -> void:
	if _viewport == null:
		return
	# A comment among an event's actions moves within that action list, one place at a time.
	var action_slot: Dictionary = _add_rows.selected_action_slot()
	if not action_slot.is_empty() and (action_slot["event"] as EventRow).actions[int(action_slot["index"])] is CommentRow:
		_move_action_comment(action_slot["event"] as EventRow, int(action_slot["index"]), direction)
		return
	var selected_index: int = _active_view().get_selected_context().get("row_index", -1)
	var row_data: EventRowData = _active_view().get_selected_row_data()
	if row_data == null or selected_index < 0:
		return
	var target_index: int = selected_index + direction
	if target_index < 0 or target_index >= _viewport.get_flat_rows().size():
		return
	var target_row: EventRowData = _viewport.get_flat_rows()[target_index].get("row")
	if target_row == null or target_row.source_resource == null:
		return
	_ace_apply._move_rows([row_data], target_row, "before" if direction < 0 else "after")


## Moves the comment at `index` in `event`'s action list one place up (`direction` -1) or down, as one
## undo step; nothing at either end of the list.
func _move_action_comment(event: EventRow, index: int, direction: int) -> void:
	var to: int = index + direction
	if to < 0 or to >= event.actions.size():
		return
	var changed: bool = _perform_undoable_sheet_edit("Move Comment", func() -> bool:
		var moving: Resource = event.actions[index]
		event.actions.remove_at(index)
		event.actions.insert(to, moving)
		return true
	)
	if changed:
		_refresh_after_edit()
		_mark_dirty("Moved comment.")


## Editor-native defaults: inherit the user's editor theme when no explicit sheet theme was chosen
## (presets / per-sheet themes still override). DISPLAY SCALE is deliberately NOT applied here - the
## canvas font comes from get_theme_default_font_size(), into which the editor theme has already
## multiplied the display scale (Godot bakes EDSCALE into every fixed size it generates). Zooming the
## canvas by the scale on top of that applied it TWICE: on a Retina Mac at 200% the sheet drew its text
## about 1.8x the size of the surrounding editor chrome (1.8 rather than 2 because MAX_ZOOM_FACTOR
## clamped it, which also left Zoom In dead from the very first frame). Zoom is a USER control and
## starts at 1.0; HiDPI reaches the canvas through the font, as it does for every other editor Control.
func _apply_editor_native_defaults() -> void:
	if not Engine.is_editor_hint() or _viewport == null:
		return
	# A sheet with no theme of its own is painted with the default the viewport resolves at every
	# seat (Editor Native moved onto the editor's base colour), and a theme that follows the editor
	# (the Editor Native starter) is moved onto that base at every seat too - so a new editor theme
	# only needs the sheet re-seated and the chrome republished, never a theme written onto the sheet,
	# which would mark it unsaved and pin the old colours to it. A theme that does not follow the
	# editor is left as it is. The active style lives on EventSheetThemeManager; read it through the
	# getter.
	if reseats_on_editor_theme(_current_sheet, _theme_manager.get_active_theme_style()):
		_viewport.set_sheet(_current_sheet)
		_theme_manager._publish_active_style()


## How long after the last theme notification the dock follows the new editor theme. A burst of
## notifications (one per control of the editor) folds into one follow-up.
const EDITOR_THEME_FOLLOW_DELAY_SEC: float = 0.1

var _editor_theme_follow_pending: bool = false


## Asks for the follow-up to an editor theme switch, once per burst, from a timer rather than from the
## notification that announced it (see the notification handler for why).
func _schedule_editor_theme_follow() -> void:
	if _editor_theme_follow_pending or not is_inside_tree():
		return
	_editor_theme_follow_pending = true
	get_tree().create_timer(EDITOR_THEME_FOLLOW_DELAY_SEC).timeout.connect(_follow_editor_theme)


## Re-derives the "Match Editor" default (no-op when an explicit sheet theme is active), follows a
## dark/light switch of the icon set and re-skins the code panel. Never resets the user's zoom.
func _follow_editor_theme() -> void:
	_editor_theme_follow_pending = false
	if not is_inside_tree():
		return
	_apply_editor_native_defaults()
	load(SAID_HERE_PATH).paint_error_words(self)
	_follow_editor_icons()
	if _code_edit != null:
		_code_panel_glue.apply_editor_code_settings(_code_edit)


## A switch between a dark and a light editor hands out new icon textures: every icon a control of
## this dock was given earlier is the old theme's, so the controls are re-pointed at the same names
## in the new set, the sheet's rows are built again (their icons were fetched at build time) and the
## strip is restyled. Nothing happens when the icon set did not change.
func _follow_editor_icons() -> void:
	if not Engine.is_editor_hint():
		return
	EventSheetEditorIcons.retarget(self)
	if not _icons_stale():
		return
	_icons_seen = EventSheetEditorIcons.generation()
	if _viewport != null:
		_viewport.rebuild_rows()
	if _menu_bar != null:
		_menu_bar.apply_theme_chrome()


var _icons_seen: int = 0


func _icons_stale() -> bool:
	return EventSheetEditorIcons.generation() != _icons_seen


## Whether a switch of the editor's theme re-seats the open sheet: a sheet is open, and it either has
## no theme of its own, or wears one that follows the editor's greys (the Editor Native starter) or holds
## a light colour.
static func reseats_on_editor_theme(sheet: EventSheetResource, active: EventSheetEditorStyle) -> bool:
	return sheet != null and (active == null or active.follow_editor_greys
		or load("res://addons/eventsheet/theme/light_colors.gd").has_entries(active))


# ── Quick-add bar ("type to insert", and to ASK) - bodies in EventSheetAuthorActions
# (dock/author_actions.gd) and EventSheetAskField (dock/ask_field.gd).
# The WIDGET stays declared here (menu_bar.gd builds it and assigns it back; its text_submitted
# closure calls the _quick_add delegate below). The match+apply brain delegates to _author_actions;
# what the same typing ANSWERS - the states, rows, names, modes and findings it matches - is
# _ask_field's, and rides the same field on the shipped completion popup.
var _quick_add_edit: LineEdit = null
var _ask_field: RefCounted = null:
	get:
		if _ask_field == null:
			_ask_field = load("res://addons/eventsheet/editor/dock/ask_field.gd").new()
			_ask_field.init(self)
		return _ask_field

## Where a door clicked in a comment row leads. Three of its five kinds are handed straight to
## _ask_field above, so a name opened from a note and the same name opened from the ask arrive in
## the same place.
var _comment_door_open: RefCounted = null:
	get:
		if _comment_door_open == null:
			_comment_door_open = load("res://addons/eventsheet/editor/dock/comment_door_open.gd").new()
			_comment_door_open.init(self)
		return _comment_door_open


## Where a door clicked in a comment leads. A thin delegate like every other one on this facade, so
## the wiring reads as one call on the dock rather than as a reach through it.
func open_comment_door(door: Dictionary) -> void:
	_comment_door_open.open(door)


func _quick_match(query: String) -> Dictionary:  # intellisense_test
	return _author_actions._quick_match(query)


func _quick_reset() -> void:  # dock/ghost_row.gd as it opens
	_author_actions._quick_reset()


func _quick_add(query: String, side: String = "") -> bool:  # menu_bar.gd quick-add closure + intellisense_test
	return _author_actions._quick_add(query, side)


func _quick_match_ranked(query: String, limit: int = 5, prefer_type: int = -1) -> Array:  # dock/ghost_row.gd suggestion list
	return _author_actions._quick_match_ranked(query, limit, prefer_type)


func _quick_suggestions(origin: String, limit: int = 4) -> Array:  # dock/ghost_row.gd chips
	return _author_actions.suggested_definitions(origin, limit)


# The E/C/A single keys open the Ghost Row (type-a-sentence add at the selected row, zero dialogs);
# the toolbar buttons + the Ctrl chords keep the classic full pickers, and Ctrl+Enter inside the ghost
# row reaches them too - the browsable catalog is never more than one keystroke away.
func _open_ghost_event() -> void:
	_ghost_row.open("event")


func _open_ghost_condition() -> void:
	_ghost_row.open("condition")


func _open_ghost_action() -> void:
	_ghost_row.open("action")


# ── Pick-filter dialog ("for each" picking) → dock/pick_filter_dialog.gd ──
func _open_pick_filter_dialog(event_resource: Resource, pick_index: int = -1) -> void:  # viewport/view pick_filter_edit_requested + row menu
	_pick.open(event_resource, pick_index)


# ── Comment + With-node dialogs + comment<->action conversion → dock/comment_and_scope_dialogs.gd ──
func _open_comment_dialog(comment_resource: Resource) -> void:  # viewport comment_edit_requested + row menu
	_comments.open_comment_dialog(comment_resource)


func _open_with_node_dialog(event_resource: Resource) -> void:  # viewport with_node_edit_requested
	_comments.open_with_node_dialog(event_resource)


func _attach_comment_to_event_above(comment_row: CommentRow) -> void:  # row context menu
	_comments.attach_comment_to_event_above(comment_row)


func _detach_comment_to_row(comment_row: CommentRow) -> void:  # action-cell context menu
	_comments.detach_comment_to_row(comment_row)


func _open_sheet_type_dialog() -> void:
	_sheet_type_glue.open_sheet_type_dialog()




## Footer "Add event…" rows: opens the event picker; the new event is appended into the
## clicked footer's owner (a group, or the sheet end).
func _on_viewport_add_event_requested(owner_resource: Resource) -> void:
	if not _ensure_sheet_for_editing():
		return
	_ace_picker.open(
		"new_condition_event",
		false,
		null,
		{"mode": "new_condition_event", "insert_into": owner_resource}
	)


## Persists a lane-divider resize. A default-themed sheet is promoted to a concrete editor
## style so the ratio saves with the sheet; an already-styled sheet is edited in place.
func _on_viewport_lane_ratio_changed(ratio: float) -> void:
	if _current_sheet == null:
		return
	if _current_sheet.editor_style == null:
		var style: EventSheetEditorStyle = EventSheetEditorThemeDeriver.promoted_default_style()
		style.get_event_style().condition_lane_ratio = ratio
		_current_sheet.editor_style = style
		_viewport.apply_editor_style(EventSheetEditorThemeDeriver.sheet_look(
			style, EventSheetEditorThemeDeriver.running_editor_base()))
	else:
		_current_sheet.editor_style.get_event_style().condition_lane_ratio = ratio
	_theme_manager.note_look_change("lane_ratio", ratio, "Resized conditions/actions lane to %d%%." % int(round(ratio * 100.0)))


## Persists an object-column resize (the event-sheet sub-lane between object names and display text),
## same promote-or-edit flow as the lane ratio so the width saves with the sheet.
func _on_viewport_object_column_width_changed(lane: String, width: int) -> void:
	if _current_sheet == null:
		return
	var promoted: bool = false
	if _current_sheet.editor_style == null:
		_current_sheet.editor_style = EventSheetEditorThemeDeriver.promoted_default_style()
		promoted = true
	var event_style: EventSheetEventStyle = _current_sheet.editor_style.get_event_style()
	if lane == "condition":
		event_style.condition_object_column_width = width
	else:
		event_style.action_object_column_width = width
	if promoted:
		_viewport.apply_editor_style(EventSheetEditorThemeDeriver.sheet_look(
			_current_sheet.editor_style, EventSheetEditorThemeDeriver.running_editor_base()))
	_theme_manager.note_look_change("%s_column" % lane, width, "Resized the %s lane's object column to %dpx." % [lane, width])


func _on_viewport_context_menu_requested(row_data: EventRowData, hit: Dictionary, global_position: Vector2) -> void:
	_context_row = row_data
	_context_hit = hit.duplicate(true)
	_variables._context_variable = {}
	if row_data == null:
		return
	var metadata: Dictionary = hit.get("span_metadata", {})
	# A row that names its own menu (an inherited function: replace it in this kind) opens that one.
	if not str(metadata.get("context_action", "")).is_empty():
		_head_actions.open_context_door(str(metadata.get("context_action", "")), global_position)
		return
	if str(metadata.get("kind", "")) == "variable":
		_variables._context_variable = _variables._context_variable_entry_from_metadata(row_data, metadata)
		if not _variables._context_variable.is_empty():
			_context_menus._show_popup_menu(_variable_context_menu, global_position)
			return
	var kind: String = str(metadata.get("kind", ""))
	if kind in ["condition", "trigger"]:
		_context_menus._show_popup_menu(_condition_context_menu, global_position)
		return
	if kind == "action":
		_refresh_convert_to_verb_item()
		_refresh_collection_decl_items()
		_refresh_timeline_items()
		load("res://addons/eventsheet/editor/dock/juice_row_menu.gd").refresh(self, _action_context_menu)
		_context_menus._show_popup_menu(_action_context_menu, global_position)
		return
	# Everything else - including data_class_field spans - routes to the row menu: the
	# builder scopes a synthetic FIELD row's menu to Add/Remove Field only (an early
	# return that used to swallow field-span clicks here left Remove Field unreachable).
	_context_menus._build_row_context_menu(row_data)
	_context_menus._show_popup_menu(_row_context_menu, global_position)


func _on_viewport_empty_space_double_clicked() -> void:
	# With NO sheet open, the empty state invites this exact gesture - honor it. The old path died
	# inside _ensure_sheet_for_editing with only a status-bar warning, which read as a broken
	# promise to a first-time user. Opening the starter menu makes the double-click CREATE the
	# sheet it needs instead of scolding.
	if _current_sheet == null:
		_open_template_menu()
		return
	if not _ensure_sheet_for_editing():
		return
	# Double-clicking empty space reads as "I want a new event here" - open the ACE picker in new-event
	# mode so the user picks the first condition/trigger immediately, rather than dropping a blank event
	# they then have to fill. Selection is cleared first so the new event lands at the end (where they
	# clicked), not nested under whatever happened to be selected. Mirrors the "Add Event" toolbar button
	# and the "+ Add event…" footer, so every "make a new event" path opens the same picker.
	if _viewport != null:
		_viewport.clear_selection()
	# The event-sheet gesture in full: double-click empty space leads with OBJECT cards (System,
	# behaviors, packs), then that object's verbs. Toolbar/footer adds keep the classic tree.
	_ace_picker.open("new_event", false, null, {"object_first": true})


## The canvas's two corner links. Neither is a new power: "Add event" runs the same add path the E
## key, the Ghost Row, the trailing "+ Add event…" row and the (chevron-away) toolbar button run, and
## "+ Add…" opens the very PopupMenu a right-click on empty space opens. The links exist so the
## adding lives where the reader is looking - in the sheet - rather than only on the strip.
func _on_viewport_corner_link_activated(link_id: String, screen_position: Vector2) -> void:
	match link_id:
		"add_event":
			_add_rows.on_add_event_requested()
		"add_menu":
			_on_viewport_empty_space_context_menu_requested(screen_position)


func _on_viewport_empty_space_context_menu_requested(global_position: Vector2) -> void:
	_context_row = null
	_context_hit = {}
	_variables._context_variable = {}
	_sync_class_head_line_item()
	_context_menus._show_popup_menu(_empty_space_context_menu, global_position)


## Lists "Add to Class Head…" on the canvas menu exactly while the head has no "+ add" row of its own
## to offer those lines from: a quiet class head, on a sheet that can still gain one.
func _sync_class_head_line_item() -> void:
	if _empty_space_context_menu == null:
		return
	var index: int = _empty_space_context_menu.get_item_index(EMPTY_MENU_CLASS_HEAD_LINE)
	if index >= 0:
		_empty_space_context_menu.remove_item(index)
	if _current_sheet == null or _current_sheet.read_only or _viewport == null:
		return
	if not _viewport.get_event_style().inspector_class_head:
		return
	if not _head_actions.has_lines_to_add():
		return
	_empty_space_context_menu.add_item(EventSheetL10n.translate("Add to Class Head…"), EMPTY_MENU_CLASS_HEAD_LINE)


func _on_empty_space_context_menu_id_pressed(id: int) -> void:
	match id:
		EMPTY_MENU_NEW_EVENT:
			_on_viewport_empty_space_double_clicked()
		EMPTY_MENU_NEW_CONDITION:
			if _viewport != null:
				_viewport.clear_selection()
			_add_rows.on_add_condition_requested()
		EMPTY_MENU_ADD_VARIABLE:
			_on_add_global_variable_requested()
		EMPTY_MENU_ADD_LOCAL_VARIABLE:
			_variables._on_add_local_variable_requested()
		EMPTY_MENU_ADD_INSTANCE_VARIABLE:
			_variables._on_add_instance_variable_requested()
		EMPTY_MENU_ADD_INSPECTOR_BUTTON:
			_variable_gestures.prompt_inspector_button()
		EMPTY_MENU_INSERT_SNIPPET:
			_open_insert_snippet()
		EMPTY_MENU_INCLUDE_SHEET:
			_shared_sheets.open_include_sheet()
		EMPTY_MENU_CLASS_HEAD_LINE:
			_head_actions.open_add_menu()


## "Add an Inspector button for it…": asks what the button says (the function's name, read as words, to
## start with) and labels THIS function, so the Inspector shows a button that runs it while editing.
func prompt_inspector_button_for(function_name: String) -> void:
	var edit: LineEdit = LineEdit.new()
	edit.text = function_name.trim_prefix("_").capitalize()
	var small_prompt: GDScript = load(SMALL_PROMPT_PATH)
	var code_for: Callable = func(label: String) -> String:
		return "@export_tool_button(\"%s\") var _btn_%s: Callable = %s" % [label.strip_edges().c_escape(), function_name, function_name]
	var prompt: ConfirmationDialog = small_prompt.open(self, {
		"title": EventSheetL10n.translate("Add an Inspector button?"),
		"say": EventSheetL10n.translate("Pressing the button in the Inspector runs this function in the editor. The sheet has to be a Tool sheet for it to run there."),
		"body": EventSheetPopupUI.form_row(EventSheetL10n.translate("Button says"), edit),
		"code": code_for.call(edit.text),
		"note": EventSheetL10n.translate("Ctrl+Z removes the button again."),
		"main": EventSheetL10n.translate("Add Button"),
		"on_main": func() -> void: label_tool_button(function_name, edit.text),
	})
	edit.text_changed.connect(func(typed: String) -> void: small_prompt.set_code(prompt, code_for.call(typed)))
	if edit.is_inside_tree():
		edit.grab_focus()
		edit.select_all()


## Gives the sheet function `function_name` an Inspector button saying `label`, in one undo step: the
## compiler writes `@export_tool_button("<label>") var _btn_<name>: Callable = <name>` for a labelled
## function. False when there is no such function, it already has a button, or the label is blank.
func label_tool_button(function_name: String, label: String) -> bool:
	var button_label: String = label.strip_edges()
	if button_label.is_empty() or _current_sheet == null:
		return false
	var changed: bool = _perform_undoable_sheet_edit("Add Inspector Button", func() -> bool:
		for entry: Variant in _current_sheet.functions:
			if entry is EventFunction and (entry as EventFunction).function_name == function_name:
				if not (entry as EventFunction).tool_button_label.strip_edges().is_empty():
					return false
				(entry as EventFunction).tool_button_label = button_label
				return true
		return false)
	if changed:
		var note: String = EventSheetL10n.translate("Added the Inspector button \"%s\" for %s.") % [button_label, function_name]
		if not _current_sheet.tool_mode:
			note += " " + EventSheetL10n.translate("(turn on Tool in the Sheet Type dialog for it to run in the editor.)")
		_mark_dirty(note)
	return changed


## The "New Function ▸" submenu: a plain helper, or a published Action / Condition / Expression - each
## opens the function dialog pre-configured, so "New Action" lands on the Action card with Publish ticked.
func _on_new_function_submenu_id_pressed(id: int) -> void:
	match id:
		NEW_FUNCTION_MENU_PLAIN:
			_function_dialog_glue._open_function_dialog_new("", false)
		NEW_FUNCTION_MENU_ACTION:
			_function_dialog_glue._open_function_dialog_new("action", true)
		NEW_FUNCTION_MENU_CONDITION:
			_function_dialog_glue._open_function_dialog_new("condition", true)
		NEW_FUNCTION_MENU_EXPRESSION:
			_function_dialog_glue._open_function_dialog_new("expression", true)
		NEW_FUNCTION_MENU_MESSAGE:
			# Name and parameters first (a message is a function), then the Message dialog on the
			# function that was just added.
			_function_dialog_glue.open_function_dialog_for_new_message()


func _on_condition_context_menu_id_pressed(id: int) -> void:
	if _context_row == null or not (_context_row.source_resource is EventRow):
		return
	match id:
		CONDITION_MENU_EDIT:
			_ace_apply._on_viewport_ace_edit_requested(_context_row, int(_context_hit.get("span_index", -1)), _context_hit.get("span_metadata", {}))
		CONDITION_MENU_ADD:
			_ace_picker.open("append_condition", false, _context_row.source_resource, {"object_first": true, "cell": _context_hit.get("span_metadata", {})})
		CONDITION_MENU_REPLACE:
			var replace_context: Dictionary = _queries.build_ace_edit_context(_context_row.source_resource as EventRow, int(_context_hit.get("span_index", -1)), _context_hit.get("span_metadata", {}))
			if not replace_context.is_empty():
				var replace_def: ACEDefinition = replace_context.get("definition", null)
				if replace_def != null:
					replace_context["preselect_ace_id"] = replace_def.id
				_ace_picker.open(str(replace_context.get("mode", "replace_condition")), false, _context_row.source_resource, replace_context)
		CONDITION_MENU_INVERT:
			_row_edit_ops._toggle_context_condition_inversion()
		CONDITION_MENU_EDIT_ACE_COMMENT:
			# Offered only on a condition that still carries a note from an older sheet: it clears it.
			var noted: Resource = _row_edit_ops._context_ace_resource("condition")
			if noted is ACECondition:
				_on_ace_comment_confirmed("", noted)
		CONDITION_MENU_TOGGLE_ENABLED:
			_row_edit_ops._toggle_context_ace_enabled()
		ACE_MENU_SELECT_ALL_MATCHING:
			_select_all_matching_from_context("condition")
		CONDITION_MENU_DELETE:
			_delete_context_ace()


## Shows "Convert to <verb>" only when the right-clicked raw call matches exactly one of the
## project's own verbs - a permanently greyed item on every other action would be clutter,
## and a wrong offer is worse than none.
func _refresh_convert_to_verb_item() -> void:
	if _action_context_menu == null:
		return
	var existing: int = _action_context_menu.get_item_index(ACTION_MENU_CONVERT_TO_VERB)
	if existing >= 0:
		_action_context_menu.remove_item(existing)
	var suggestion: Dictionary = suggested_verb_for_action(_row_edit_ops._context_ace_resource("action"))
	if suggestion.is_empty():
		return
	_action_context_menu.add_item("Convert to %s ▸ %s" % [str(suggestion["provider_id"]),
		str(suggestion["display_name"])], ACTION_MENU_CONVERT_TO_VERB)
	_action_context_menu.set_item_tooltip(_action_context_menu.get_item_index(ACTION_MENU_CONVERT_TO_VERB),
		"This raw call matches one of your project's actions. Converting names the row and gives it that action's parameter fields; the emitted code is unchanged.")


## Option 2 of the collection-declaration work: entry verbs on the action menu, shown only
## when the right-clicked action IS a Declare row (a permanently greyed trio elsewhere would
## be clutter). Edit/Remove appear only when the click landed on an entry line.
func _refresh_collection_decl_items() -> void:
	if _action_context_menu == null:
		return
	for decl_id: int in [ACTION_MENU_DECL_ADD_ENTRY, ACTION_MENU_DECL_EDIT_ENTRY, ACTION_MENU_DECL_REMOVE_ENTRY]:
		var existing_index: int = _action_context_menu.get_item_index(decl_id)
		if existing_index >= 0:
			_action_context_menu.remove_item(existing_index)
	var decl: CollectionDeclRow = _row_edit_ops._context_ace_resource("action") as CollectionDeclRow
	if decl == null:
		return
	_action_context_menu.add_item("Add Entry…", ACTION_MENU_DECL_ADD_ENTRY)
	var entry_index: int = _context_decl_entry_index()
	if entry_index >= 0 and entry_index < decl.entry_values.size():
		_action_context_menu.add_item("Edit Entry…", ACTION_MENU_DECL_EDIT_ENTRY)
		_action_context_menu.add_item("Remove Entry", ACTION_MENU_DECL_REMOVE_ENTRY)


## "Add Step..." appears on the action menu whenever the context click targets a Timeline
## (its caption or one of its beat rows). Mirrors the Declare entry-menu wiring.
func _refresh_timeline_items() -> void:
	if _action_context_menu == null:
		return
	var existing_index: int = _action_context_menu.get_item_index(ACTION_MENU_TIMELINE_ADD_STEP)
	if existing_index >= 0:
		_action_context_menu.remove_item(existing_index)
	if _context_timeline() == null:
		return
	_action_context_menu.add_item("Add Step…", ACTION_MENU_TIMELINE_ADD_STEP)


## The Timeline the context click targets: the right-clicked ACTION when it is one, else the
## row's own resource (a beat child row carries its TimelineRow as source_resource).
func _context_timeline() -> TimelineRow:
	var action_timeline: TimelineRow = _row_edit_ops._context_ace_resource("action") as TimelineRow
	if action_timeline != null:
		return action_timeline
	if _context_row != null:
		return _context_row.source_resource as TimelineRow
	return null


## Appends one beat through the undo funnel; the schedule stays time-sorted.
func _apply_timeline_step(timeline: TimelineRow, at_seconds: float, code_line: String) -> void:
	if timeline == null or code_line.strip_edges().is_empty():
		return
	var changed: bool = _perform_undoable_sheet_edit("Add Timeline Step", func() -> bool:
		var step_action: RawCodeRow = RawCodeRow.new()
		step_action.code = code_line.strip_edges()
		timeline.add_step(maxf(at_seconds, 0.0), step_action)
		return true)
	if changed:
		_mark_dirty("Added a timeline step.")


## The declaration the context click targets: the right-clicked ACTION when it is one (the
## in-body form), else the row's own resource (the top-level form). One resolver so the action
## menu and the row menu share the same three handlers.
func _context_decl() -> CollectionDeclRow:
	var action_decl: CollectionDeclRow = _row_edit_ops._context_ace_resource("action") as CollectionDeclRow
	if action_decl != null:
		return action_decl
	if _context_row != null:
		return _context_row.source_resource as CollectionDeclRow
	return null


## The entry line the context click landed on, or -1 (the header line carries no entry index).
func _context_decl_entry_index() -> int:
	var metadata: Variant = _context_hit.get("span_metadata", {})
	if not (metadata is Dictionary):
		return -1
	return int((metadata as Dictionary).get("decl_entry_index", -1))


## Removes one entry of a Declare row undoably. Add/Edit go through the quick-prompt dialog;
## removal needs no input, so it applies directly.
func _remove_collection_entry(decl: CollectionDeclRow, entry_index: int) -> void:
	if decl == null or entry_index < 0 or entry_index >= decl.entry_values.size():
		return
	var removed: bool = _perform_undoable_sheet_edit("Remove Entry", func() -> bool:
		decl.entry_keys.remove_at(entry_index)
		decl.entry_values.remove_at(entry_index)
		return true
	)
	if removed:
		_mark_dirty("Removed entry.")


## The project verb a raw Call Method row looks like, or {} when there is no single answer.
## Reads the action's own params, so it works on any generic call however it got here (typed
## by hand, pasted, or lifted from foreign GDScript).
func suggested_verb_for_action(action: Resource) -> Dictionary:
	if action == null or str(action.get("ace_id")) != "CallMethod":
		return {}
	var params: Dictionary = action.get("params")
	var class_id: String = load(VERB_SUGGESTION_PATH).class_from_target(str(params.get("target", "")))
	if class_id.is_empty():
		return {}
	var candidates: Array = []
	# A class that publishes through `@ace_*` annotations (a behaviour pack, or your own
	# annotated script) is NOT in the reflected scan - it is already in the registry, with the
	# author's own names. Those are the best conversions available, so they are searched
	# first: `$Health.take_damage(10)` should become the Health pack's own Take Damage.
	if _ace_registry != null:
		for definition: ACEDefinition in _ace_registry.get_all_definitions():
			if str(definition.provider_id) == class_id:
				candidates.append(definition)
	if candidates.is_empty():
		for entry: Dictionary in EventSheetProjectScanner.list_project_classes():
			if str(entry.get("name", "")) != class_id:
				continue
			candidates = load(VOCABULARY_CATALOG_PATH).apply(
				EventSheetClassDBSource.definitions_for_class(class_id, str(entry.get("autoload", ""))))
			break
	if candidates.is_empty():
		return {}
	return load(VERB_SUGGESTION_PATH).suggest(str(params.get("target", "")), str(params.get("method", "")),
		str(params.get("args", "")), candidates)


## Converts the right-clicked raw call into the verb it matches, through the ORDINARY apply
## path - so the template bakes at apply time and the row is indistinguishable from one
## picked out of the picker. One undo step, and never automatic: the user asked for it.
func _convert_context_action_to_verb() -> void:
	var action: Resource = _row_edit_ops._context_ace_resource("action")
	var suggestion: Dictionary = suggested_verb_for_action(action)
	if suggestion.is_empty():
		return
	var definition: ACEDefinition = _ace_registry.find_definition(
		str(suggestion["provider_id"]), str(suggestion["ace_id"])) if _ace_registry != null else null
	if definition == null:
		# Reflected verbs are not in the registry - resolve from the same source the
		# suggestion came from.
		for candidate: ACEDefinition in EventSheetClassDBSource.definitions_for_class(str(suggestion["provider_id"])):
			if str(candidate.id) == str(suggestion["ace_id"]):
				definition = candidate
				break
	if definition == null:
		return
	var call_params: Dictionary = (action as ACEAction).params if action is ACEAction else {}
	var params: Dictionary = load(VERB_SUGGESTION_PATH).mapped_params(definition, suggestion["arguments"],
		str(call_params.get("target", "")))
	if params.is_empty() and definition.parameters.size() > 0:
		return
	_ace_apply._apply_ace_definition(definition, params, {
		"mode": "replace_action",
		"selected_resource": _context_row.source_resource,
		"ace_index": int(_context_hit.get("ace_index", -1)),
	})
	_set_status("Converted to %s." % str(suggestion["display_name"]))


func _on_action_context_menu_id_pressed(id: int) -> void:
	if _context_row == null or not (_context_row.source_resource is EventRow):
		return
	match id:
		ACTION_MENU_EDIT:
			_ace_apply._on_viewport_ace_edit_requested(_context_row, int(_context_hit.get("span_index", -1)), _context_hit.get("span_metadata", {}))
		ACTION_MENU_ADD:
			_ace_picker.open("append_action", false, _context_row.source_resource, {"object_first": true, "cell": _context_hit.get("span_metadata", {})})
		ACTION_MENU_REPLACE:
			var replace_context: Dictionary = _queries.build_ace_edit_context(_context_row.source_resource as EventRow, int(_context_hit.get("span_index", -1)), _context_hit.get("span_metadata", {}))
			if not replace_context.is_empty():
				var replace_def: ACEDefinition = replace_context.get("definition", null)
				if replace_def != null:
					replace_context["preselect_ace_id"] = replace_def.id
				_ace_picker.open("replace_action", false, _context_row.source_resource, replace_context)
		ACTION_MENU_CONVERT_TO_VERB:
			_convert_context_action_to_verb()
		ACTION_MENU_EDIT_ACE_COMMENT:
			_open_ace_comment_dialog(_row_edit_ops._context_ace_resource("action"))
		ACTION_MENU_TOGGLE_ENABLED:
			_row_edit_ops._toggle_context_ace_enabled()
		ACE_MENU_SELECT_ALL_MATCHING:
			_select_all_matching_from_context("action")
		ACTION_MENU_DETACH_COMMENT:
			var detach_index: int = int(_context_hit.get("ace_index", -1))
			var context_event: EventRow = _context_row.source_resource as EventRow
			if context_event != null and detach_index >= 0 and detach_index < context_event.actions.size() and context_event.actions[detach_index] is CommentRow:
				_detach_comment_to_row(context_event.actions[detach_index] as CommentRow)
			else:
				_set_status("Right-click an action-cell comment to detach it.", true)
		ACTION_MENU_DELETE:
			_delete_context_ace()
		ACTION_MENU_EXTRACT_FN:
			_extract_ops.extract_to_function_requested()
		ACTION_MENU_DECL_ADD_ENTRY:
			_quick_prompts.prompt_collection_entry(_context_decl(), -1)
		ACTION_MENU_DECL_EDIT_ENTRY:
			_quick_prompts.prompt_collection_entry(_context_decl(), _context_decl_entry_index())
		ACTION_MENU_DECL_REMOVE_ENTRY:
			_remove_collection_entry(_context_decl(), _context_decl_entry_index())
		ACTION_MENU_TIMELINE_ADD_STEP:
			_quick_prompts.prompt_timeline_step(_context_timeline())


## Select All Matching (the event-sheet "find my other uses" reflex): selects every event in the
## sheet that uses the right-clicked cell's ACE - as trigger, condition, or action - so
## Replace Object References and Edit Values Across Selection have their rows one click
## later. Pure view-layer: nothing is mutated.
func _select_all_matching_from_context(lane: String) -> void:
	if _current_sheet == null or _viewport == null:
		return
	var provider_id: String = ""
	var ace_id: String = ""
	var ace: Resource = _row_edit_ops._context_ace_resource(lane)
	if ace != null:
		provider_id = str(ace.get("provider_id"))
		ace_id = str(ace.get("ace_id"))
	elif lane == "condition" and _context_row != null and _context_row.source_resource is EventRow:
		# A baked trigger row can have ids without a trigger resource - still matchable.
		provider_id = (_context_row.source_resource as EventRow).trigger_provider_id
		ace_id = (_context_row.source_resource as EventRow).trigger_id
	if provider_id.is_empty() or ace_id.is_empty():
		_set_status("Right-click a condition or action cell to select its other uses.", true)
		return
	var matches: Array = load(ACE_APPLY_PATH).matching_event_rows(_current_sheet.events, provider_id, ace_id)
	var selected: int = _viewport.select_resources(matches)
	if selected == 0:
		_set_status("No events use %s.%s." % [provider_id, ace_id], true)
		return
	var definition: ACEDefinition = _find_definition(provider_id, ace_id)
	_set_status("Selected %d event(s) using %s." % [selected, definition.display_name if definition != null else ace_id])



## Fresh uids on a duplicated row tree (groups recurse; EventRows re-bake stateful
## member uids - the paste contract).
func _refresh_clone_uids(resource: Resource) -> void:
	if resource is EventRow:
		_add_rows.assign_fresh_event_uids(resource as EventRow)
	elif resource is EventGroup:
		var group: EventGroup = resource as EventGroup
		for child: Variant in (group.events if not group.events.is_empty() else group.rows):
			if child is Resource:
				_refresh_clone_uids(child as Resource)

# ── Asset drops with intent (the drag-into-layout reflex, grafted onto events):
# a scene dropped on an event row spawns, a sound plays - pre-filled, undoable. ───────


## Inspector property dropped on the sheet: build a Set Property action targeting that
## node + property, current value pre-filled - on the row it landed on, or as a new event.
func _apply_property_drop(target_event: Resource, node_reference: String, property_name: String, value_literal: String) -> void:
	if property_name.is_empty() or not _ensure_sheet_for_editing():
		return
	var definition: ACEDefinition = _find_definition("Core", "SetProperty")
	if definition == null:
		_set_status("The Set Property action is unavailable - is the Helpers module disabled?", true)
		return
	var params: Dictionary = {
		"target": node_reference,
		"property": property_name,
		"value": value_literal if not value_literal.is_empty() else str(definition.parameters[2].get("default_value", "null")),
	}
	var mode: String = "append_action" if target_event is EventRow else "new_event"
	_ace_apply._apply_ace_definition(definition, params, {"mode": mode, "selected_resource": target_event, "at_end": true})


## Routes each dropped file through the EventSheets asset-drop seam (the built-in
## handlers register there too - scenes spawn, sounds play, images and resources/scripts
## preload, JSON loads into a variable). ACEActions land on the event row the file hit, or
## open a fresh On Ready event on an empty-space drop; any other row resource (the preload
## block) is a top-level declaration. One undo step either way. The generated sheet must
## always compile, so an action that assigns to a variable auto-declares it, and a preload
## const can never redefine an existing top-level name (deduped by path, suffixed on clash).
func _apply_asset_drop(target_event: Resource, asset_paths: PackedStringArray) -> void:
	# ONE scene dropped on the empty space of a READING opens that scene as a sheet. On an
	# editable sheet a dropped scene means what it always meant (the action that creates it), and on a
	# row it names that row's target; but a reading cannot take an action at all, so there the gesture
	# can only mean "read this scene too".
	if target_event == null and asset_paths.size() == 1 and asset_paths[0].get_extension().to_lower() == "tscn" \
			and (_current_sheet == null or _current_sheet.read_only):
		_load_sheet_from_path(asset_paths[0])
		return
	if not _ensure_sheet_for_editing():
		return
	var counters: Dictionary = {"added": 0}
	var changed: bool = _perform_undoable_sheet_edit("Drop Asset", func() -> bool:
		var event_target: EventRow = target_event as EventRow
		for asset_path: String in asset_paths:
			var build: Callable = load(EVENTSHEETS_API_PATH).asset_drop_builder_for(asset_path.get_extension())
			if not build.is_valid():
				continue
			var built: Resource = build.call(asset_path, target_event)
			if built is ACEAction:
				# A dropped action can assign to a variable (Load JSON -> a variable); auto-declare
				# any it names but the sheet doesn't have, so the generated script still compiles.
				_ensure_action_variables_declared(built as ACEAction)
				# The effect maps onto the ACTION lane: dropped on a row it joins that
				# event; on empty space it starts a fresh On Ready event (shared by every
				# action in this drop, so a multi-file drop reads as one event).
				if event_target == null:
					event_target = EventRow.new()
					event_target.trigger_provider_id = "Core"
					event_target.trigger_id = "OnReady"
					_current_sheet.events.append(event_target)
				event_target.actions.append(built)
				counters["added"] = int(counters["added"]) + 1
			elif built is CustomBlockRow and (built as CustomBlockRow).kind_id == "preload":
				# A preload declaration: skip an exact-path duplicate, and never let its const
				# name redefine an existing declaration (suffix it), or the sheet won't compile.
				if _adopt_preload_block(built as CustomBlockRow):
					counters["added"] = int(counters["added"]) + 1
			elif built != null:
				# Any other declaration row - top level.
				_current_sheet.events.append(built)
				counters["added"] = int(counters["added"]) + 1
		return int(counters["added"]) > 0)
	if changed:
		_mark_dirty("Added %d row(s) from the dropped asset(s)." % int(counters["added"]))
	else:
		_set_status("Nothing to add for that file type - drop scenes, sounds, images, JSON, or resources.", true)


## Declares (as an internal Variant, null default) any variable an action ASSIGNS to via a
## variable_reference param but the sheet doesn't already have - so a dropped Load JSON row
## whose "data" target doesn't exist can't emit an assignment to an undeclared identifier.
func _ensure_action_variables_declared(action: ACEAction) -> void:
	var definition: ACEDefinition = _find_definition(action.provider_id, action.ace_id)
	if definition == null:
		return
	for param: Dictionary in definition.parameters:
		if not str(param.get("hint", "")).begins_with("variable_reference"):
			continue
		var var_name: String = str(action.params.get(str(param.get("id", "")), "")).strip_edges()
		if var_name.is_empty() or not EventSheetIdentifierRules.is_valid(var_name):
			continue
		if not (_current_sheet.variables is Dictionary and (_current_sheet.variables as Dictionary).has(var_name)):
			if not (_current_sheet.variables is Dictionary):
				_current_sheet.variables = {}
			_current_sheet.variables[var_name] = {"type": "Variant", "default": null, "exported": false}


## Inserts a preload block unless the sheet already preloads that exact path (returns false,
## nothing added); if only the const NAME collides with an existing top-level declaration, the
## name is suffixed (_2, _3, ...) so `const X := preload(...)` can never be redefined.
func _adopt_preload_block(block: CustomBlockRow) -> bool:
	var path: String = str(block.fields.get("path", ""))
	var taken_names: Dictionary = {}
	for entry: Variant in _current_sheet.events:
		if entry is CustomBlockRow and (entry as CustomBlockRow).kind_id == "preload":
			if str((entry as CustomBlockRow).fields.get("path", "")) == path:
				return false  # already preloaded - a second identical drop adds nothing
			taken_names[str((entry as CustomBlockRow).fields.get("name", ""))] = true
	if _current_sheet.variables is Dictionary:
		for existing_name: Variant in (_current_sheet.variables as Dictionary).keys():
			taken_names[str(existing_name)] = true
	var base_name: String = str(block.fields.get("name", "Res"))
	var unique_name: String = base_name
	var suffix: int = 2
	while taken_names.has(unique_name):
		unique_name = "%s_%d" % [base_name, suffix]
		suffix += 1
	block.fields = block.fields.duplicate(true)
	block.fields["name"] = unique_name
	_current_sheet.events.append(block)
	return true

# The .gd preview banner, open-in-Godot and the lift report live in dock/preview_glue.gd. The banner's
# widgets stay on the dock (`_preview_banner`, `_preview_label`): the glue builds the panel and hands
# them back, so _refresh_title_strip reads them by name.


# ── Sheet functions: the Add ▾ → Function… dialog glue → dock/function_dialog_glue.gd ─
# The quick fixes reach _open_function_dialog on the dock by name.
func _open_function_dialog() -> void:
	_function_dialog_glue._open_function_dialog()


## A selected function on a sheet that can be written is handed to Godot's Inspector, which edits
## its name, description, return, settings and parameters (dock/function_inspector.gd). Every call
## after that lets the Inspector read the fields again, so an edit or an undo shows there; once
## another row is selected or the sheet closes, the Inspector lets the function go.
func _follow_function() -> void:
	var view: EventSheetViewport = _active_view()
	var selected: Variant = view.get_selected_context().get("source_resource", null) if view != null else null
	if not (selected is EventFunction) or not _preview_glue.can_inspect_function():
		_let_function_go()
	elif _function_inspector == null or not _function_inspector.edits(selected as EventFunction):
		_function_inspector = load(FUNCTION_INSPECTOR_PATH).new(self, selected as EventFunction)
		_function_inspector.inspect()
	else:
		_function_inspector.refresh()


## The Inspector lets the function go, writing text still held while its own sheet is on screen. Called
## before another tab comes up, so held text lands in the sheet it was typed for.
func _let_function_go() -> void:
	var leaving: RefCounted = _function_inspector
	_function_inspector = null
	if leaving != null:
		leaving.release()


# ── ACE properties: a published verb's header click → dock/verb_properties_popup.gd ─────
## Clicking a function's header shows what it is. On a sheet you are writing, and on a script opened
## from disk as a preview, the click selects the function and Godot's Inspector edits it (its first
## change unlocks the preview); any other read-only view keeps the popup, which only reads.
func open_verb_properties(event_function: Resource) -> void:
	if _preview_glue.can_inspect_function():
		_follow_function()
		return
	_verb_properties.open_for(event_function)


## A double-click on a function's name: its description, edited in a small window beside the row.
func open_function_description(event_function: Resource, at: Vector2) -> void:
	if event_function is EventFunction and _current_sheet != null and not _current_sheet.read_only:
		load(FUNCTION_INSPECTOR_PATH).open_description_editor(self, event_function, at)


## The button on a variable note. An unknown name offers "Use hp", which rewrites every use of
## the misspelling in the sheet to the one it declares; a variable of the wrong kind offers "Change
## to Set value", which swaps the verb for the one that fits. One undo step either way.
func _apply_variable_note_fix(note_row: EventRowData) -> void:
	if note_row == null or _current_sheet == null:
		return
	var wrong: String = ""
	var right: String = ""
	var fix_kind: String = ""
	var note_meta: Dictionary = {}
	for span: EventSheetSemanticSpan in note_row.spans:
		if not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		wrong = str(metadata.get("variable_note_name", wrong))
		right = str(metadata.get("variable_note_to", right))
		fix_kind = str(metadata.get("variable_note_fix", fix_kind))
		if metadata.has("variable_note_event"):
			note_meta = metadata
	# The networking and lighting fixes ride the same note row and the same click, because
	# they are the same gesture: a line under the row, a button at its right edge, one undo step.
	if _apply_finding_note_fix(fix_kind, wrong, note_meta):
		return
	if fix_kind == "retarget":
		_retarget_variable_row(note_meta, right)
		return
	if wrong.is_empty() or right.is_empty() or wrong == right:
		return
	if not _variable_rename_refusal(wrong, right).is_empty():
		return
	var counted: Dictionary = {"renamed": 0}
	# One undo step, through the funnel every other mutation takes - nothing is held across it.
	if not _perform_undoable_sheet_edit(EventSheetL10n.translate("Use %s") % right, func() -> bool:
			counted["renamed"] = _rename_variable_references(wrong, right)
			return int(counted["renamed"]) > 0):
		_set_status(EventSheetL10n.translate("Nothing to rename."))
		return
	_set_status(EventSheetL10n.translate("Renamed %s to %s.") % [wrong, right])


## The button on a networking or lighting note. "Make heal a message…" opens the Message
## dialog on that function, "Keep in step" hands the value to a synchronizer in the scene, "Wrap in an
## owner group" puts the event in a group only the owner of this object runs, and "Make the
## environment this scene's own" writes the row that takes the copy. True when the click was one of
## those, so the variable-note fixes above stay exactly as they were.
func _apply_finding_note_fix(fix_kind: String, subject: String, note_meta: Dictionary) -> bool:
	match fix_kind:
		EventSheetPerformanceFindings.FIX_HOIST, EventSheetPerformanceFindings.FIX_EVERY_N:
			# Diff first, always: the confirm shows the line before and the line after, and nothing
			# is written until the reader has read it.
			_optimiser_dialog().confirm_one(_finding_for_note(fix_kind, note_meta))
			return true
		EventSheetPerformanceFindings.FIX_TIME_SLICER:
			open_add_behavior_dialog(_sheet_object_label(), "time_slicer")
			return true
		EventSheetPerformanceFindings.FIX_OBJECT_POOL:
			open_add_behavior_dialog(_sheet_object_label(), "object_pool")
			return true
		EventSheetViewportRowBuilder.FIX_PUT_BACK:
			if not _optimiser.put_back(note_meta.get("variable_note_event", null) as EventRow):
				_set_status(EventSheetL10n.translate("There is nothing recorded to put back on this row."), true)
			else:
				_refresh_after_edit()
			return true
		EventSheetLightingFindings.FIX_OWN_ENVIRONMENT:
			give_the_scene_its_own_environment(subject)
			return true
		EventSheetMultiplayerFindings.FIX_MAKE_MESSAGE:
			for entry: Variant in _current_sheet.functions:
				var event_function: EventFunction = entry as EventFunction
				if event_function != null and event_function.function_name.strip_edges() == subject:
					_messages.open_message(event_function)
					return true
			return true
		EventSheetMultiplayerFindings.FIX_KEEP_IN_STEP:
			var written: Dictionary = _variables.keep_in_step(
				subject, EventSheetSceneReplication.MODE_ALWAYS)
			_set_status(str(written.get("message", "")), not bool(written.get("ok", false)))
			if bool(written.get("ok", false)):
				_refresh_after_edit()
			return true
		EventSheetMultiplayerFindings.FIX_OWNER_GROUP:
			_wrap_event_in_owner_group(note_meta.get("variable_note_event", null) as EventRow)
			return true
		EventSheetSpawnFindings.FIX_DEFER_THE_ADD:
			_defer_the_add(note_meta)
			return true
		EventSheetSpawnFindings.FIX_GUARD_IT:
			_guard_the_reference(note_meta, subject)
			return true
		EventSheetSpawnFindings.FIX_REMOVE_LAST:
			_move_the_removal_last(note_meta)
			return true
		EventSheetSceneTrustFindings.FIX_ASK_FIRST:
			_ask_whether_the_scene_is_data(note_meta, subject)
			return true
		EventSheetUndoableFindings.FIX_MAKE_IT_UNDOABLE:
			_make_the_edit_undoable(note_meta)
			return true
		REBUILD_FIX_CLEAR_FIRST:
			_clear_what_it_built_first(note_meta)
			return true
		EventSheetEffectFindings.FIX_PICK_DIAL:
			_repick_effect_dial(note_meta)
			return true
		EventSheetEffectFindings.FIX_OWN_MATERIAL:
			give_the_node_its_own_material(subject)
			return true
	return false


## "Add it on the next idle moment" / "Use the safe spawn row". Godot refuses to parent a node while
## the physics server is flushing its queries, which is most of what a collision callback is - so this
## writes the deferred spelling of the very same line. A verbatim block is respelled in place; a spawn
## row is swapped for the deferred row standing beside it, which takes the same parameters and admits
## the deferral in its own sentence.
##
## RECEIPT FIRST: the status line says the line before and the line after, and the whole thing is one
## undo step through the funnel every other mutation takes. The row is found by its lane and slot
## rather than held across that funnel, which replaces resources as it commits.
func _defer_the_add(note_meta: Dictionary) -> void:
	var event_row: EventRow = note_meta.get("variable_note_event", null) as EventRow
	var slot: int = int(note_meta.get("variable_note_index", -1))
	if _current_sheet == null or event_row == null or slot < 0:
		return
	var lane: Array = event_row.conditions if str(note_meta.get("variable_note_lane", "")) \
		== "condition" else event_row.actions
	if slot >= lane.size():
		return
	var twin: String = str(note_meta.get("variable_note_to", "")).strip_edges()
	var receipt: Dictionary = {"line": ""}
	if not _perform_undoable_sheet_edit(
			EventSheetL10n.translate("Add it on the next idle moment"), func() -> bool:
				var row: Resource = lane[slot] as Resource
				if row is RawCodeRow:
					var block: RawCodeRow = row as RawCodeRow
					var written: String = EventSheetSpawnFindings.deferred_spelling(block.code)
					if written == block.code:
						return false
					receipt["line"] = EventSheetSpawnFindings.respell_receipt(
						_parenting_line(block.code), _parenting_line(written))
					block.code = written
					return true
				if twin.is_empty() or row == null:
					return false
				receipt["line"] = EventSheetSpawnFindings.respell_receipt(
					str(row.get("ace_id")), twin)
				row.set("ace_id", twin)
				# The baked template is the row's own copy of the spelling it compiles through, and it
				# is the OLD spelling. Clearing it is what lets the deferred row's own template answer.
				row.set("codegen_template", "")
				return true):
		_set_status(EventSheetL10n.translate("This row is already added on the next idle moment."))
		return
	_set_status(str(receipt["line"]))


## "Make it undoable". A tool that changes the scene somebody has open owes them their Ctrl+Z, and
## the answer is the undoable row standing beside the plain one: it takes the same parameters under
## the same names, so the repair is a change of WHICH ROW IT IS and nothing else - no value is
## rewritten, so nothing can be lost. The compiler writes the create/commit bracket around every
## undoable row of the event, which is why one press here is the whole change and there is nothing
## further to add.
##
## RECEIPT FIRST: the status line says the row before and the row after, and the whole thing is one
## undo step through the funnel every other mutation takes. The row is found by its lane and slot
## rather than held across that funnel, which replaces resources as it commits.
func _make_the_edit_undoable(note_meta: Dictionary) -> void:
	var event_row: EventRow = note_meta.get("variable_note_event", null) as EventRow
	var slot: int = int(note_meta.get("variable_note_index", -1))
	var twin: String = str(note_meta.get("variable_note_to", "")).strip_edges()
	if _current_sheet == null or event_row == null or slot < 0 or twin.is_empty():
		return
	if slot >= event_row.actions.size():
		return
	var was: String = str((event_row.actions[slot] as Resource).get("ace_id"))
	if not _perform_undoable_sheet_edit(EventSheetL10n.translate("Make it undoable"),
			func() -> bool:
				return EventSheetUndoableFindings.make_it_undoable({
					"event": event_row, "index": slot, "to": twin})):
		_set_status(EventSheetL10n.translate("This row already goes through the editor's undo history."))
		return
	_set_status(EventSheetSpawnFindings.respell_receipt(was, twin))


## "Clear what it built first". A tool sheet event that builds nodes in the open scene adds another copy every
## time it runs; this puts the row that removes what the last run built at the top of the event, under the
## node the building row builds under. One undo step through the funnel every other mutation takes, and the
## status line says what was added.
func _clear_what_it_built_first(note_meta: Dictionary) -> void:
	var event_row: EventRow = note_meta.get("variable_note_event", null) as EventRow
	if _current_sheet == null or event_row == null:
		return
	var finding: Dictionary = {"event": event_row, "to": str(note_meta.get("variable_note_to", ""))}
	var uid: String = _fresh_uid_token()
	if not _perform_undoable_sheet_edit(EventSheetL10n.translate("Clear what it built first"),
			func() -> bool: return load(REBUILD_FINDINGS_PATH).clear_first(finding, uid)):
		_set_status(EventSheetL10n.translate("This event already clears what it built."))
		return
	_set_status(EventSheetL10n.translate("Added Remove What This Sheet Built at the top of the event, so a rebuild starts from nothing."))


## The one line of a block that parents a node - what the receipt above shows on each side of the
## arrow, so the reader sees the change rather than the whole block twice.
func _parenting_line(code: String) -> String:
	for line: String in code.split("\n"):
		if EventSheetSpawnFindings.parents_a_node(line) \
				or line.contains(EventSheetSpawnFindings.DEFERRED_ADD):
			return line.strip_edges()
	return code.strip_edges()


## "Guard it". A node kept in a variable across frames may have been removed by anything since, and
## Godot's answer is `is_instance_valid`. This adds that question to the event as an ORDINARY
## condition row - visible, editable, deletable, a plain `if` on disk - rather than as a wrapper the
## compiler adds behind the row, which is the same rule the removal guard states about itself.
func _guard_the_reference(note_meta: Dictionary, subject: String) -> void:
	var event_row: EventRow = note_meta.get("variable_note_event", null) as EventRow
	var name_text: String = subject.strip_edges()
	if _current_sheet == null or event_row == null or not name_text.is_valid_identifier():
		return
	if not _perform_undoable_sheet_edit(EventSheetL10n.translate("Guard %s") % name_text,
			func() -> bool:
				# BY THE NAME, not by the row kind. Two stored names reached into by rows of the same
				# event each earn their own finding, so a dedupe on "this event already has an Is Still
				# Here" refused the second repair for a question asked about something else entirely.
				# Asked through the compiler's own rule, which reads both shipped spellings of the
				# question and counts a negated one as not asked - the same answer the guard gives.
				if EventForgeRemovalGuard.asked_names(event_row).has(name_text):
					return false
				var guard: ACECondition = ACECondition.new()
				guard.provider_id = "Core"
				guard.ace_id = EventSheetSpawnFindings.GUARD_ACE_ID
				guard.params = {EventSheetSpawnFindings.GUARD_PARAM: name_text}
				# In FRONT of the questions already there: a guard asked after something has already
				# reached into the name is a guard that ran too late.
				event_row.conditions.insert(0, guard)
				return true):
		_set_status(EventSheetL10n.translate("This event already asks whether %s is still here.") % name_text)
		return
	_set_status(EventSheetSpawnFindings.respell_receipt(name_text,
		"is_instance_valid(%s)" % name_text))


## "Ask whether it is data first". A scene file is a table that may name a SCRIPT, so building one
## that did not come with the game runs its author's code with everything this game can reach. This
## puts the shipped Scene File Is Data-Only question into the event as an ORDINARY condition row,
## over the very file the row builds - visible, editable, deletable, a plain `if` on disk - rather
## than as a wrapper the compiler adds behind the row, which is the same rule the still-here guard
## beside it states about itself.
##
## RECEIPT FIRST: the status line says the file and the question now asked about it, and the whole
## thing is one undo step through the funnel every other mutation takes.
func _ask_whether_the_scene_is_data(note_meta: Dictionary, subject: String) -> void:
	var event_row: EventRow = note_meta.get("variable_note_event", null) as EventRow
	var path_expression: String = subject.strip_edges()
	if _current_sheet == null or event_row == null or path_expression.is_empty():
		return
	if not _perform_undoable_sheet_edit(
			EventSheetL10n.translate("Ask whether %s is data") % path_expression,
			func() -> bool:
				return EventSheetSceneTrustFindings.ask_first({
					"event": event_row, "subject": path_expression})):
		_set_status(EventSheetL10n.translate("This event already asks whether %s is data.") % path_expression)
		return
	_set_status(EventSheetSpawnFindings.respell_receipt(path_expression,
		"%s(%s)" % [EventForgeSceneTrust.HELPER_NAME, path_expression]))


## "Move the destroy last". A row that destroys a node and a later row in the same event that books a
## timer or a tween against it are in the wrong order, and the order is the whole of the bug: the
## removal is marked at once and the booking is then made against something on its way out. This puts
## the removal at the end of the event, where everything else has already run.
func _move_the_removal_last(note_meta: Dictionary) -> void:
	var event_row: EventRow = note_meta.get("variable_note_event", null) as EventRow
	var slot: int = int(note_meta.get("variable_note_index", -1))
	if _current_sheet == null or event_row == null or slot < 0:
		return
	if not _perform_undoable_sheet_edit(EventSheetL10n.translate("Move the destroy last"),
			func() -> bool:
				if slot >= event_row.actions.size() or slot == event_row.actions.size() - 1:
					return false
				var moved: Variant = event_row.actions[slot]
				event_row.actions.remove_at(slot)
				event_row.actions.append(moved)
				return true):
		_set_status(EventSheetL10n.translate("The destroy is already the last row of this event."))
		return
	_set_status(EventSheetL10n.translate("The destroy runs last now, after everything that reads it."))


## "Make the effect this node's own". The rows turn dials on a material file other nodes wear, so
## every one of them turns for those nodes too; this writes the row that takes a copy first, on
## ready, above everything that reads through it. One undo step, through the funnel every other
## mutation takes.
func give_the_node_its_own_material(target: String) -> bool:
	if _current_sheet == null:
		return false
	if not _perform_undoable_sheet_edit(
			EventSheetL10n.translate("Make the effect this node's own"), func() -> bool:
				return EventSheetEffectFindings.insert_own_material(_current_sheet, target)):
		_set_status(EventSheetL10n.translate("This sheet already takes its own copy."))
		return false
	_mark_dirty(EventSheetL10n.translate("This node has its own material now - the dials stop here."))
	return true


## "Use dissolve" on an effect note: the row names a dial its shader does not declare, and one
## declared name is close enough to be what was meant. Rewrites that ONE row's dial - the re-pick, in
## one click and one undo step. The row is found by its lane and slot rather than held across the
## funnel, which replaces resources as it commits.
##
## Written back into the slot THIS row keeps the name in, and in the shape it keeps it: a picked dial
## row holds it bare in `dial`, the frozen free-string row holds it quoted in `param`, and a line
## lifted with a name the shader never had is always the second of those.
func _repick_effect_dial(note_meta: Dictionary) -> void:
	var event_row: EventRow = note_meta.get("variable_note_event", null) as EventRow
	var slot: int = int(note_meta.get("variable_note_index", -1))
	var picked: String = str(note_meta.get("variable_note_to", "")).strip_edges()
	if event_row == null or slot < 0 or picked.is_empty():
		return
	var lane: Array = event_row.conditions if str(note_meta.get("variable_note_lane", "")) \
		== "condition" else event_row.actions
	if slot >= lane.size() or not (lane[slot] is Resource):
		return
	var dial_param: String = str(note_meta.get("variable_note_param", ""))
	if dial_param.is_empty():
		dial_param = EventForgeEffectDialACEs.DIAL_PARAM
	if not _perform_undoable_sheet_edit(EventSheetL10n.translate("Use %s") % picked, func() -> bool:
			var row: Resource = lane[slot] as Resource
			var params: Variant = row.get("params")
			if not (params is Dictionary):
				return false
			var written: Dictionary = (params as Dictionary).duplicate()
			written[dial_param] = picked if dial_param == EventForgeEffectDialACEs.DIAL_PARAM \
				else "\"%s\"" % picked
			row.set("params", written)
			return true):
		return
	_set_status(EventSheetL10n.translate("Picked %s.") % picked)


## "Make the environment this scene's own". A WorldEnvironment usually points at a `.tres`, and a
## `.tres` is a FILE: writing fog into it at run time writes it for every other scene that loads the
## same file, so the change follows the player out of the room. The copy has to exist BEFORE anything
## writes through it, which is why the row goes in an event of its own at the top of the sheet. One
## undo step, through the funnel every other mutation takes. True when the sheet changed.
func give_the_scene_its_own_environment(target: String) -> bool:
	if _current_sheet == null:
		return false
	if not _perform_undoable_sheet_edit(
			EventSheetL10n.translate("Make the environment this scene's own"), func() -> bool:
				return EventSheetLightingFindings.insert_own_environment(_current_sheet, target)):
		_set_status(EventSheetL10n.translate("This sheet already takes its own copy."))
		return false
	_mark_dirty(EventSheetL10n.translate("This scene has its own environment now - the change stops here."))
	return true


## "Wrap in an owner group". The event moves an object every peer keeps in step, so it belongs
## behind `is_multiplayer_authority()`; a group that runs on the owner IS that guard, written once
## on the group rather than as a condition on every row inside it. One undo step, through the funnel
## every other mutation takes.
func _wrap_event_in_owner_group(event_row: EventRow) -> void:
	if event_row == null:
		return
	var location: Dictionary = _ace_apply._find_resource_location(event_row)
	if location.is_empty():
		_set_status(EventSheetL10n.translate("Couldn't find that event to group."), true)
		return
	var container: Array = location.get("container")
	var made := EventGroup.new()
	made.group_name = EventSheetL10n.translate("Only the owner")
	made.name = made.group_name
	made.runs_on = EventGroup.RUNS_ON_OWNER
	if _perform_undoable_sheet_edit(EventSheetL10n.translate("Wrap in an owner group"), func() -> bool:
			var at: int = container.find(event_row)
			if at < 0:
				return false
			container.remove_at(at)
			made.events.append(event_row)
			container.insert(mini(at, container.size()), made)
			return true):
		_mark_dirty(EventSheetL10n.translate("Only the owner of this object runs it now."))


## "Change to Set value" on a type-mismatch note. The row is replaced with the verb that fits,
## carrying what was typed across to whatever that verb calls it, through the very path the
## Parameters dialog's OK takes - so the swap is one undo step and one writer.
func _retarget_variable_row(note_meta: Dictionary, to_ace_id: String) -> void:
	var event_row: EventRow = note_meta.get("variable_note_event", null) as EventRow
	var lane: String = str(note_meta.get("variable_note_lane", ""))
	var slot: int = int(note_meta.get("variable_note_index", -1))
	if event_row == null or to_ace_id.is_empty() or slot < 0:
		return
	var lane_rows: Array = event_row.conditions if lane == "condition" else event_row.actions
	if slot >= lane_rows.size() or not (lane_rows[slot] is Resource):
		return
	var picked: Resource = lane_rows[slot] as Resource
	var definition: ACEDefinition = _ace_registry.find_definition(str(picked.get("provider_id")), to_ace_id)
	if definition == null:
		_set_status(EventSheetL10n.translate("Couldn't find %s to write this row with.") % to_ace_id, true)
		return
	_ace_apply._apply_ace_definition(definition, EventSheetVariableOwners.rekeyed_params(
		picked.get("params") if picked.get("params") is Dictionary else {},
		str(picked.get("ace_id")), to_ace_id
	), {
		"mode": "replace_condition" if lane == "condition" else "replace_action",
		"selected_resource": event_row,
		"ace_index": slot
	})


## The flags chip on an Add child ROW: edits
## the run the chip sits on, in place.
func hierarchy_edit_row_flags(payload: Dictionary) -> void:
	if _ensure_sheet_for_editing():
		_hierarchy_edits.row_flags_requested(payload)


## Show only the rows that use one object, through the SAME filter lens the Filter button
## drives, so there is one notion of "the sheet is filtered" and one way out of it. Asking for the
## object that is already highlighted clears the filter, which is what makes the rail entry a toggle.
func highlight_object_rows(object_label: String) -> void:
	var wanted: String = object_label.strip_edges()
	if _viewport == null or wanted.is_empty():
		return
	if _viewport.lens_active() and _viewport.lens_query() == wanted:
		_apply_lens("")
		if _objects_panel != null:
			_objects_panel.tree.deselect_all()
		return
	_apply_lens(wanted)


## The Scene dock's "Show events", and the offer a scene selection makes: filter the sheet to one
## object, without the toggle-off half. Separate from highlight_object_rows for exactly that
## reason - arriving from another dock, "filter to this" must SET the filter, never clear a filter
## that happens to already be on that object.
func filter_events_to_object(object_label: String) -> void:
	var wanted: String = object_label.strip_edges()
	if _viewport == null or wanted.is_empty():
		return
	_apply_lens(wanted)
	if _objects_panel != null:
		_objects_panel.highlight_object(wanted)


## ── The Scene dock and the sheet on one selection (the two-way link) ───────────────────────────
## Built with the dock and torn down with it. The class holds the ping-pong guard; the dock only
## owns the lifetime and the menu toggle.
var _scene_link: EventSheetSceneSelectionLink = null


func _ensure_scene_link() -> EventSheetSceneSelectionLink:
	if _scene_link == null:
		_scene_link = EventSheetSceneSelectionLink.new(self)
	return _scene_link


## View ▸ Follow Scene Selection. Writes the project setting (so the choice outlives the session)
## and re-ticks the item from what the setting now says, rather than from what this code assumed.
func _toggle_follow_scene_selection(view_popup: PopupMenu) -> void:
	var now_on: bool = not EventSheetSceneSelectionLink.follow_enabled()
	ProjectSettings.set_setting(EventSheetSceneSelectionLink.FOLLOW_SETTING, now_on)
	ProjectSettings.save()
	if view_popup != null:
		# 9805 is View ▸ Follow Scene Selection; 9801 is Auto-apply while debugging.
		view_popup.set_item_checked(view_popup.get_item_index(9805),
			EventSheetSceneSelectionLink.follow_enabled())
	_set_status("Follow Scene Selection %s." % ("ON" if now_on else "OFF"))


## HOVER previews before a click pins: the object's rows glow while the pointer rests on its
## bar entry and forget the moment it leaves, so a reader can sweep the bar without committing to
## anything. A preview never touches the filter lens, which is what makes it a preview.
func preview_object_rows(object_label: String) -> void:
	if _viewport == null:
		return
	_viewport.set_object_preview(object_label.strip_edges())


## Add condition / Add action for ONE object: the picker opens with the object step already
## answered, so the row lands on that object instead of on whatever the reader picks next. The scope
## is the object's CLASS, because that is what the picker's verbs are grouped by.
func add_row_for_object(object_label: String, as_action: bool) -> void:
	if not _ensure_sheet_for_editing():
		return
	var entry: Dictionary = load(OBJECT_LOOKUP_PATH).find_entry(_current_sheet, object_label)
	var scope: String = str(entry.get("class", "")).strip_edges()
	if scope.is_empty() and Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		# A node the sheet has not used yet (dragged from the Scene dock) has no census entry; the open
		# scene still knows what it is, so the picker opens on that kind.
		var unused: Node = load(SCENE_NODE_OFFERS_PATH).find_node(EditorInterface.get_edited_scene_root(), object_label)
		scope = unused.get_class() if unused != null else ""
	var context: Dictionary = {
		"object_scope": scope,
		"object_label": object_label
	}
	var selected_resource: Resource = _active_view().get_selected_context().get("source_resource", null)
	if as_action:
		_ace_picker.open("append_action" if selected_resource is EventRow else "new_event",
			false, selected_resource, context)
		return
	_ace_picker.open("append_condition" if selected_resource is EventRow else "new_condition_event",
		false, selected_resource, context)


## An object dragged off the Object bar and dropped on the canvas: the sheet's way of "start
## using an object". The drop selects where it lands, then opens the picker already scoped to that
## object - Add action when it landed in an event's action lane, Add condition anywhere else.
func apply_object_bar_drop(object_label: String, target_event: Resource, on_action_lane: bool) -> void:
	if not _ensure_sheet_for_editing():
		return
	if target_event != null and _active_view() != null:
		_active_view().select_resource(target_event, true)
	# What Godot knows about the node decides the offer: the group `secret` has one event worth
	# writing, a script that exports `needs_key` has the door event, the group `water` has the pair
	# that raise and lower the in-water flag. An offer, not a rule: dismissing the dialog falls
	# through to the picker the drop has always opened, and nothing is written until the reader says
	# yes. A node the open scene does not hold, or that is in none of these, gets the picker alone.
	var entry: Dictionary = load(OBJECT_LOOKUP_PATH).find_entry(_current_sheet, object_label)
	var offers: GDScript = load(SCENE_NODE_OFFERS_PATH)
	match offers.offer_in_open_scene(object_label, str(entry.get("path", "")), _current_sheet):
		"secret":
			_offer_marked_drop(object_label, on_action_lane, EventSheetL10n.translate("Count This Secret"),
				EventSheetL10n.translate("%s is in the secret group. Add the event that counts it the first time the player walks in?")
				% object_label, EventSheetL10n.translate("Count it"), _on_secret_counter_offer_accepted)
			return
		"door":
			_offer_marked_drop(object_label, on_action_lane, EventSheetL10n.translate("Try This Door"),
				EventSheetL10n.translate("%s exports a needs_key variable. Add the event that tries it when the player walks in?")
				% object_label, EventSheetL10n.translate("Add the door event"), _on_locked_door_offer_accepted)
			return
		"water":
			_offer_marked_drop(object_label, on_action_lane, EventSheetL10n.translate("Add The Water Rows"),
				EventSheetL10n.translate("%s is in the water group. Add the two rows that raise the flag on the way in and lower it on the way out?")
				% object_label, EventSheetL10n.translate("Add them"), _on_water_rows_offer_accepted)
			return
	add_row_for_object(object_label, on_action_lane)


## The offer a drop opens for a node in the group secret or water, or with a needs_key variable: the quick
## question saying what it would write, `main` to write it, and "Just add a row" (or Esc) for the
## ordinary drop instead. Nothing is written until the reader says yes.
func _offer_marked_drop(object_label: String, on_action_lane: bool, title: String, say: String, main: String,
		accept: Callable) -> void:
	load(SMALL_PROMPT_PATH).open(self, {"title": title, "say": say, "main": main,
		"cancel": EventSheetL10n.translate("Just add a row"), "on_main": accept.bind(object_label),
		"on_cancel": add_row_for_object.bind(object_label, on_action_lane)})


## "Count it": the secret's own walked-into event with the shipped Mark Secret Found row in it, plus
## the list it counts into when the sheet does not declare one yet. One undo step.
func _on_secret_counter_offer_accepted(object_label: String) -> void:
	var entry: Dictionary = load(OBJECT_LOOKUP_PATH).find_entry(_current_sheet, object_label)
	var host_class: String = str(entry.get("class", "")).strip_edges()
	var changed: bool = _perform_undoable_sheet_edit("Count Secret", func() -> bool:
		if not _current_sheet.variables.has(load(STARTER_EVENTS_PATH).SECRETS_VARIABLE):
			_current_sheet.variables[load(STARTER_EVENTS_PATH).SECRETS_VARIABLE] = \
				load(STARTER_EVENTS_PATH).secrets_variable_entry()
		_current_sheet.events.append(load(STARTER_EVENTS_PATH).secret_counter_event(
			object_label, host_class if not host_class.is_empty() else "Area3D",
			load(NODE_REFERENCE_PATH).offered(_current_sheet, object_label).get("source")))
		return true)
	if not changed:
		return
	_refresh_after_edit()
	_mark_dirty(EventSheetL10n.translate("Counting %s as a secret.") % object_label)


## "Add the door event": the door's own walked-into event with the shipped Try Door row in it, plus
## the key list it reads when the sheet does not declare one yet. One undo step.
func _on_locked_door_offer_accepted(object_label: String) -> void:
	var entry: Dictionary = load(OBJECT_LOOKUP_PATH).find_entry(_current_sheet, object_label)
	var host_class: String = str(entry.get("class", "")).strip_edges()
	var changed: bool = _perform_undoable_sheet_edit("Add Door Event", func() -> bool:
		if not _current_sheet.variables.has(load(STARTER_EVENTS_PATH).KEYS_VARIABLE):
			_current_sheet.variables[load(STARTER_EVENTS_PATH).KEYS_VARIABLE] = \
				load(STARTER_EVENTS_PATH).keys_variable_entry()
		var reached: Dictionary = load(NODE_REFERENCE_PATH).offered(_current_sheet, object_label)
		var door_event: EventRow = load(STARTER_EVENTS_PATH).locked_door_event(
			object_label, host_class if not host_class.is_empty() else "StaticBody3D",
			reached.get("source"), str(reached.get("reference", "")))
		var try_it: ACEAction = door_event.actions[0]
		try_it.codegen_template = try_it.codegen_template.replace("{uid}", _fresh_uid_token())
		_current_sheet.events.append(door_event)
		return true)
	if not changed:
		return
	_refresh_after_edit()
	_mark_dirty(EventSheetL10n.translate("Trying %s when the player walks in.") % object_label)


## "Add them": the two events that hold the sheet's in-water flag, plus the flag itself when the
## sheet does not declare one yet. One undo step.
func _on_water_rows_offer_accepted(object_label: String) -> void:
	var entry: Dictionary = load(OBJECT_LOOKUP_PATH).find_entry(_current_sheet, object_label)
	var host_class: String = str(entry.get("class", "")).strip_edges()
	var changed: bool = _perform_undoable_sheet_edit("Add Water Rows", func() -> bool:
		if not _current_sheet.variables.has(load(STARTER_EVENTS_PATH).WATER_VARIABLE):
			_current_sheet.variables[load(STARTER_EVENTS_PATH).WATER_VARIABLE] = \
				load(STARTER_EVENTS_PATH).water_variable_entry()
		for event: EventRow in load(STARTER_EVENTS_PATH).water_volume_events(
				object_label, host_class if not host_class.is_empty() else "Area3D",
				load(NODE_REFERENCE_PATH).offered(_current_sheet, object_label).get("source")):
			_current_sheet.events.append(event)
		return true)
	if not changed:
		return
	_refresh_after_edit()
	_mark_dirty(EventSheetL10n.translate("Marking %s as water.") % object_label)


## An Input Map action dragged off the bar's INPUT section and dropped on the canvas. An action
## is not an object: there is exactly one thing a reader means by dropping "jump" on a sheet, so this
## writes that event outright instead of opening the picker. It lands after the event it was dropped
## on, or at the end when it was dropped on empty canvas.
func apply_input_action_drop(action_name: String, target_event: Resource) -> void:
	if not _ensure_sheet_for_editing():
		return
	var clean: String = action_name.strip_edges()
	if clean.is_empty():
		return
	var changed: bool = _perform_undoable_sheet_edit("Add Input Action Event", func() -> bool:
		return _insert_input_action_event(clean, target_event))
	if changed:
		_set_status("Added On %s pressed." % clean)


## The event the drop writes: the sheet's own "On <action> pressed" condition, nothing else, so what
## lands is exactly what the picker's Add condition would have produced.
func _insert_input_action_event(action_name: String, target_event: Resource) -> bool:
	var event_row: EventRow = EventRow.new()
	var pressed: ACECondition = ACECondition.new()
	pressed.provider_id = "Core"
	pressed.ace_id = "IsActionJustPressed"
	pressed.codegen_template = "Input.is_action_just_pressed(&{action})"
	pressed.params = {"action": "\"%s\"" % action_name}
	event_row.conditions.append(pressed)
	var at: int = _current_sheet.events.find(target_event)
	if at >= 0:
		_current_sheet.events.insert(at + 1, event_row)
	else:
		_current_sheet.events.append(event_row)
	return true


## Open the file that says what an object IS, as a sheet. Goes through the same navigation the
## Include bar's "open as a sheet" uses, so Alt+Left walks back the way a reader expects.
func open_object_file_as_sheet(script_path: String) -> void:
	var path: String = script_path.strip_edges()
	if path.is_empty():
		_set_status("This object has no script of its own to open.", true)
		return
	_navigate.record_current()
	_navigate.open_or_focus(path)


## Reveal an object in the Godot scene dock. Only meaningful while the scene holding it is the
## one open in the editor, which is why the popup's button is disabled otherwise; this still guards,
## because a scene can be closed between the popup opening and the button being pressed. `quiet` is
## for a selection the reader did not ask for (a row followed into the Scene dock): a node that is not
## there is then left alone without a word on the status bar.
func select_object_in_scene(node_path: String, quiet: bool = false) -> void:
	var path: String = node_path.strip_edges().trim_prefix("$").trim_prefix("%").trim_prefix("\"").trim_suffix("\"")
	if path.is_empty() or not Engine.has_singleton("EditorInterface"):
		return
	var edited_root: Node = EditorInterface.get_edited_scene_root()
	if edited_root == null:
		if not quiet:
			_set_status("Open the scene this object lives in to select it there.", true)
		return
	var found: Node = load(SCENE_NODE_OFFERS_PATH).find_node(edited_root, "", node_path, _current_sheet)
	if found == null:
		if not quiet:
			_set_status("No node named %s in the open scene." % path, true)
		return
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(found)


## The popup's "Edit…": the existing verb dialog, pre-filled - the ONE place a verb's name, category,
## description, parameters and featured flag are edited, reached from here instead of duplicated.
func edit_function(event_function: Resource) -> void:
	if event_function == null:
		return
	_function_dialog_glue._open_function_dialog_for(event_function)


## The popup's "Open guide": the guide of the pack the open sheet came from, through the same public
## "addon:<pack>" doc id the picker's read-more link uses.
func open_pack_guide_for_sheet() -> bool:
	if _current_sheet == null:
		return false
	# The pack a .gd-backed sheet belongs to IS the folder it was opened from - no registry lookup
	# needed, and it answers for a pack whose provider has not been scanned yet.
	var pack_dir: String = _current_sheet.external_source_path.get_base_dir()
	if not pack_dir.begins_with("res://eventsheet_addons/"):
		pack_dir = ""
	if pack_dir.is_empty():
		_set_status("This sheet is not part of an addon pack, so it has no pack guide.", true)
		return false
	return load(EVENTSHEETS_API_PATH).open_docs("addon:%s" % pack_dir)


## Opens a script in Godot's own script editor on a line - the door a finding about a line of a script
## uses. False outside the editor or when the script cannot be opened.
func open_script_at_line(script_path: String, line: int) -> bool:
	return _preview_glue._open_gdscript_path_in_godot(script_path, line)


## The popup's "Show in code": the verb's own function in Godot's script editor. Falls back to the top
## of the file when the line cannot be found - landing in the right file always beats not opening.
func show_verb_in_code(event_function: Resource) -> void:
	if _current_sheet == null or _current_sheet.external_source_path.is_empty():
		_set_status("This sheet has no .gd file behind it - Save As… a .gd to read its code.", true)
		return
	var verb: EventFunction = event_function as EventFunction
	var line: int = -1
	if verb != null:
		line = load(VERB_PROPERTIES_PATH).function_line_in(_current_sheet.external_source_path, verb.function_name)
	_preview_glue._open_gdscript_path_in_godot(_current_sheet.external_source_path, line)


# ── Welcome (Tools → Welcome…) - the window lives in dock/welcome_window.gd ──
func show_welcome_if_first_run() -> void:  # plugin calls this at editor startup (first run pops it)
	# The window's own first-run test, asked here first: the plugin calls this on every first open,
	# and a project that has been welcomed already should not build (or compile) the window to hear
	# "no". The window asks the same question again before it shows.
	if not Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	var welcomed: Array = DOCK_REGISTRY.WELCOMED_METADATA
	if bool(EditorInterface.get_editor_settings().get_project_metadata(welcomed[0], welcomed[1], false)):
		return
	_welcome.show_if_first_run()


func show_welcome() -> void:  # Tools menu (id 13) + command palette ("Open Welcome")
	_welcome.show()


func start_tour() -> void:  # Tools menu (id 17) and the Welcome.s first answer
	_tour.start()


func start_practice_tour(tour_id: String) -> void:  # the Start page's Learn column
	_tour.start_practice(tour_id)


# ── Loop closers: attach the behavior where you're looking, run the scene that
# uses this sheet (core lookups are headless; playing needs the editor) ───────────────


func _attach_behavior_to_selection() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	var _here: RefCounted = load(SAID_HERE_PATH).here(self, "menu")
	if _current_sheet == null or not _current_sheet.behavior_mode:
		load("res://addons/eventsheet/editor/attach_and_run.gd").attach_to_selected(self)
		return
	if not load("res://addons/eventsheet/editor/dock/unsaved_sheets.gd").save_current_first(self):
		return
	# Attaching writes a script sheet's own file, clean tab or not.
	if _external_watcher.refuse_save():
		return
	var selected: Array[Node] = EditorInterface.get_selection().get_selected_nodes()
	var result: Dictionary = load(AUTHOR_LOOP_PATH).attach_behavior(_current_sheet, selected[0] if not selected.is_empty() else null)
	if bool(result.get("ok", false)):
		EditorInterface.mark_scene_as_unsaved()
	_set_status(str(result.get("message", "")), not bool(result.get("ok", false)))


# ── Run Scene ("sheet → playing game") - bodies in EventSheetAuthorActions (dock/author_actions.gd) ──
func _run_from_sheet() -> void:  # command_palette.gd + menu_bar.gd Run-Scene button + tedium_test
	_author_actions._run_from_sheet()


func _run_target_script_path() -> String:  # godot_workflow_test
	return _author_actions._run_target_script_path()


## "Play as host + client". Two copies of the game at once, one tagged `host` and one tagged
## `client`, so a sheet can host itself and join itself and both windows are right there. The
## setting is Godot's own (Debug > Run Multiple Instances) and the tooltip says how to take it
## back; all this does is set it and then run, which is the Run Scene gesture unchanged.
func _play_as_host_and_client() -> void:  # menu_bar.gd toolbar button
	var applied: Dictionary = EventSheetRunInstances.apply_tags(EventSheetRunInstances.TEST_TAGS)
	if not bool(applied.get("ok", false)):
		_set_status(str(applied.get("reason", "")), true)
		return
	_set_status(str(applied.get("message", "")))
	_run_from_sheet()


# ── Session restore (open tabs survive an editor restart) → event_sheet_session_store.gd ──
func _persist_session() -> void:  # startup, tab edits, "Edit Events" unlock + session tests
	_session.persist()


func _restore_session() -> void:  # called once on setup
	_session.restore()


# ── Row snippets (Save Selection / Insert) - bodies in EventSheetAuthorActions
# (dock/author_actions.gd). _insert_snippet_path reaches _paste_snippet_text (which STAYS on the
# dock, in the copy/paste cluster) via _dock. ─────────────
func _open_save_snippet_dialog() -> void:  # in-file row context-menu dispatcher
	_author_actions._open_save_snippet_dialog()


func _save_selection_snippet_named(snippet_name: String) -> String:  # testable save core
	return _author_actions._save_selection_snippet_named(snippet_name)


func _open_insert_snippet() -> void:  # in-file context-menu dispatchers
	_author_actions._open_insert_snippet()


func _insert_snippet_path(snippet_path: String) -> void:  # tedium_test
	_author_actions._insert_snippet_path(snippet_path)


# ── Context-driven row/ACE edit ops - bodies in EventSheetRowEditOps (dock/row_edit_ops.gd).
# The four dispatchers below (_on_*_context_menu_id_pressed) call these by bare name, context_menus.gd
# reads the is-disabled / is-negated probes via _dock.<name>, multi_view_manager wires
# _row_edit_ops._delete_selected_content, and the tests call the enable/indent/outdent/insert ops directly - so the
# dock keeps a thin one-line delegate (original name + signature) for each. The ops read the shared
# _context_row / _context_hit state (which stays on this dock) back through _dock inside the helper.
func _delete_context_ace() -> void:
	_row_edit_ops._delete_context_ace()


# ── Single-key reflexes: B blank sub-event · I invert · R replace ─────────────
## Seeds the context-menu state (_context_row/_context_hit) from the CURRENT selection, so the
## single-key reflexes reuse the right-click handlers verbatim - one behavior, two entry points.
## False when no row is selected.
func _seed_context_from_selection() -> bool:
	var view: EventSheetViewport = _active_view()
	if view == null:
		return false
	var context: Dictionary = view.get_selected_context()
	if context.get("row_data") == null:
		return false
	_context_row = context.get("row_data")
	_context_hit = {"span_index": int(context.get("span_index", -1)), "span_metadata": context.get("span_metadata", {})}
	return true


## B - add a blank sub-event under the selected event (the context menu's Add Sub-Event, keyed).
func _on_add_blank_subevent_key() -> void:
	if not _seed_context_from_selection() or _context_row == null or not (_context_row.source_resource is EventRow):
		_set_status("Select an event first - B adds a blank sub-event under it.", true)
		return
	_row_edit_ops._insert_child_event_for_context_row()


## Add ▸ Make 'Or' block: the right-click command, driven from the SELECTION rather than a
## right-clicked row, so the Add menu and the row menu do the same thing in the same words.
## On an opened .gd this rewrites the event's joined condition (`a and b` <-> `a or b`) and
## nothing else in the file - the mode is what the emitter joins the conditions with.
func _make_or_block_from_selection() -> void:
	if not _seed_context_from_selection() or _context_row == null or not (_context_row.source_resource is EventRow):
		_set_status("Select an event first - an 'Or' block joins that event's conditions.", true)
		return
	_row_edit_ops._toggle_context_condition_block()


## Add ▸ Add 'Else': the same command as the row menu's, driven from the selection.
func _make_else_from_selection() -> void:
	if not _seed_context_from_selection() or _context_row == null or not (_context_row.source_resource is EventRow):
		_set_status("Select an event first - 'Else' runs when the event above it did not.", true)
		return
	_row_edit_ops._set_context_else_mode(EventRow.ElseMode.ELSE)


## S - add a picker-backed sub-event under the selected event (the event-sheet add-sub-event key).
func _on_add_sub_condition_key() -> void:
	if not _seed_context_from_selection() or _context_row == null or not (_context_row.source_resource is EventRow):
		_set_status("Select an event first - S adds a sub-event under it.", true)
		return
	_row_edit_ops._open_sub_condition_picker_for_context_row()


## I - invert the selected condition (click its cell, then press I; compiles as `not (…)`).
func _on_invert_condition_key() -> void:
	var kind: String = ""
	if _seed_context_from_selection():
		kind = str((_context_hit.get("span_metadata", {}) as Dictionary).get("kind", ""))
	if kind == "trigger":
		_set_status("Triggers can't be inverted - there's no \"not On X\".", true)
		return
	if kind != "condition":
		_set_status("Select a condition cell first - I inverts it.", true)
		return
	_row_edit_ops._toggle_context_condition_inversion()


## R - replace the selected trigger / condition / action via the picker, pre-selected on the current
## ACE and keeping params whose ids match (the context menu's Replace, keyed).
func _on_replace_ace_key() -> void:
	if not _seed_context_from_selection() or _context_row == null or not (_context_row.source_resource is EventRow):
		_set_status("Select a trigger, condition, or action cell first - R replaces it.", true)
		return
	var replace_context: Dictionary = _queries.build_ace_edit_context(_context_row.source_resource as EventRow, int(_context_hit.get("span_index", -1)), _context_hit.get("span_metadata", {}))
	if replace_context.is_empty():
		_set_status("Select a trigger, condition, or action cell first - R replaces it.", true)
		return
	var replace_def: ACEDefinition = replace_context.get("definition", null)
	if replace_def != null:
		replace_context["preselect_ace_id"] = replace_def.id
	_ace_picker.open(str(replace_context.get("mode", "replace_condition")), false, _context_row.source_resource, replace_context)


## Cut = Copy + Delete: the copy is clipboard-only state, so the delete is the ONE undo step
## (undoing a Cut restores the rows and the clipboard still holds the copy - the event-sheet behaviour).
func _cut_selected_rows() -> void:
	load("res://addons/eventsheet/editor/dock/cell_clipboard.gd").cut(_clipboard_glue)


# ── Per-ACE comments (condition/action notes) ──────────────────────────────────────
## An action's note: the words shown after the action on the sheet, written as the comment at the end
## of its code line. Actions only - a condition takes no note, so its `if` line stays plain.
func _open_ace_comment_dialog(target: Resource) -> void:
	if not (target is ACEAction):
		_set_status("Right-click an action to add a note to it.", true)
		return
	_ask_for_line(EventSheetL10n.translate("Add note"), EventSheetL10n.translate("Why this action is here…"), str(target.get("comment")),
		_on_ace_comment_confirmed.bind(target))


## A one-line question - a row's comment, a view's name, the objects to copy events for: the quick
## question with one text field, whose OK hands `on_ok` what was typed, trimmed.
func _ask_for_line(title: String, placeholder: String, text: String, on_ok: Callable) -> void:
	var edit: LineEdit = LineEdit.new()
	edit.placeholder_text = placeholder
	edit.text = text
	edit.custom_minimum_size = Vector2(360.0, 0.0)
	var dialog: ConfirmationDialog = load(SMALL_PROMPT_PATH).open(self, {"title": title, "body": edit,
		"on_main": func() -> void: on_ok.call(edit.text.strip_edges())})
	# The field is the whole question: no sentence above it.
	dialog.find_child("Say", true, false).visible = false


func _on_ace_comment_confirmed(new_comment: String, target: Resource) -> void:
	var changed: bool = _perform_undoable_sheet_edit("Edit Cell Note", func() -> bool:
		target.set("comment", new_comment)
		return true
	)
	if changed:
		_refresh_after_edit()
		_mark_dirty("Cell note saved.")


# ── Starter templates ("new from template") - menu + sheet construction in dock/starter_templates.gd ──
func _open_template_menu() -> void:  # New-Sheet shortcut (id 0) + command palette
	_starter.open_menu()


func _on_viewport_selection_changed(_row_data: EventRowData) -> void:
	_update_row_address_status()
	_update_row_help_strip(_row_data)
	_code_panel_glue.update_code_panel_highlight()
	_follow_selection_in_manual()
	# The Scene dock's half of the two-way link: the node this row is about is selected there (and
	# in the 2D view), so the two surfaces stay on one selection.
	_ensure_scene_link().follow_row(_row_data)
	if _exposed_node != null and _viewport != null:
		_exposed_node.set_row_context(_active_view().get_selected_ace_resource())
	# The toolbar's contextual Moment segment: Play, Stop, Skip and a strength appear on the
	# strip while a row about a beat is selected, and go away when it is not. The sheet row itself
	# never grows a button - this is where the buttons for a selection live.
	_follow_moment_segment(_row_data)
	_follow_function()


## The toolbar's Moment segment answers for the selection in front of the reader: a row about a beat on
## the sheet being looked at, and nothing at all when that sheet has no such row selected.
func _follow_moment_segment(row_data: EventRowData) -> void:
	if _moment_segment != null and _viewport != null:
		_moment_segment.follow(_active_view().get_selected_ace_resource(), _selected_block_kind(row_data))


## The block kind the selected row is the head of, or "" for every other row. A block's head carries
## no ACE resource, so a segment that reads only the selection's ACE can never see one - which is
## why this is asked separately rather than derived inside the segment.
func _selected_block_kind(row_data: EventRowData) -> String:
	if row_data == null or row_data.source_resource == null:
		return ""
	var kind: EventSheetBlockKind = EventSheetBlockRegistry.kind_for(row_data.source_resource)
	return "" if kind == null else kind.kind_id


## Writes a variable's initial value from the row's own inline field, through the undo funnel.
## Refuses a literal the declared type cannot hold and says why, because the row must never show a
## value the file does not have. Handles both kinds of declaration: a sheet-level entry in the
## variables dictionary, and a `var` line placed in the event list.
func _apply_variable_value_edit(row_data: EventRowData, new_value: String) -> void:
	if row_data == null or row_data.spans.is_empty():
		return
	var metadata: Dictionary = row_data.spans[0].metadata if row_data.spans[0].metadata is Dictionary else {}
	var var_name: String = str(metadata.get("variable_name", "")).strip_edges()
	var declared_type: String = ""
	for span: EventSheetSemanticSpan in row_data.spans:
		var span_meta: Dictionary = span.metadata if span.metadata is Dictionary else {}
		if bool(span_meta.get("variable_value_span", false)):
			declared_type = str(span_meta.get("variable_type_name", ""))
	if var_name.is_empty():
		return
	if not EventSheetVariableSentence.value_fits(declared_type, new_value):
		_set_status(EventSheetL10n.translate("%s is a %s - it cannot hold %s.") % [
			var_name, EventSheetViewportRowBuilder.friendly_type_word(declared_type), new_value], true)
		return
	var declaring: LocalVariable = row_data.source_resource as LocalVariable
	var written: bool = _perform_undoable_sheet_edit("Edit Variable Value", func() -> bool:
		if declaring != null:
			declaring.default_value = str(new_value) if declaring.expression_default or declaring.inferred_type \
				else EventSheetVariableSentence.parse_value(declared_type, new_value)
			return true
		if _current_sheet == null or not _current_sheet.variables.has(var_name):
			return false
		var descriptor: Dictionary = (_current_sheet.variables[var_name] as Dictionary).duplicate(true)
		descriptor["default"] = EventSheetVariableSentence.parse_value(declared_type, new_value)
		_current_sheet.variables[var_name] = descriptor
		return true
	)
	if written:
		_mark_dirty(EventSheetL10n.translate("%s starts at %s.") % [var_name, new_value])


func _on_viewport_span_edit_requested(row_data: EventRowData, edit_kind: String, old_value: String, new_value: String) -> void:
	if row_data == null:
		return
	if old_value == new_value:
		return
	# The head's `##` band is an inert row (a band owns no resource of its own), so it is
	# answered BEFORE the source-resource guard: the block it rewrites travels in span metadata.
	if edit_kind == "sheet_description":
		_head_actions.apply_band_value(EventSheetHeadBands.BAND_DESCRIPTION, new_value)
		return
	if row_data.source_resource == null:
		return
	if edit_kind.begins_with("decl_entry_line:"):
		var entry_updated: bool = _perform_undoable_sheet_edit("Edit Entry", func() -> bool:
			return EventSheetViewport._apply_decl_entry_edit(row_data.source_resource, edit_kind, new_value)
		)
		if entry_updated:
			_mark_dirty("Updated entry.")
		return
	# The same edit for a table or list written as a VALUE, whose entries are still one
	# verbatim row each: the chip rewrites that row's line and leaves every other line alone.
	if edit_kind.begins_with("literal_entry_line:"):
		var literal_updated: bool = _perform_undoable_sheet_edit("Edit Entry", func() -> bool:
			return EventSheetValueLiteralRows.apply_entry_edit(row_data.source_resource, edit_kind, new_value)
		)
		if literal_updated:
			_mark_dirty("Updated entry.")
		return
	# A variable's value, edited in place on its row. The type word beside it is the guide rail:
	# a literal that does not fit is refused here rather than written as something the row does not
	# say (the field already turned amber while it was being typed).
	if edit_kind == "variable_value":
		_apply_variable_value_edit(row_data, new_value)
		return
	# A variable's NAME, edited in place. Committing is Rename Everywhere: the declaration, every
	# use of it in this sheet, and every sheet that includes this one - the same writer the row menu's
	# dialog calls, so the inline field is that gesture without the dialog.
	if edit_kind == "variable_rename":
		_rename.rename_in_place(old_value, new_value.strip_edges())
		return
	# A group's NAME, edited in place, is the Edit group window's rename without the window: the
	# Set/Is Group Active rows that name it follow, in the same undo step.
	if edit_kind == "group_name" and row_data.source_resource is EventGroup:
		var renamed: EventGroup = row_data.source_resource as EventGroup
		_quick_prompts.apply_group_edit(renamed, new_value, renamed.description)
		return
	var updated: bool = _perform_undoable_sheet_edit("Edit Row Text", func() -> bool:
		match edit_kind:
			"comment_text":
				if row_data.source_resource is CommentRow:
					(row_data.source_resource as CommentRow).text = new_value
					return true
			"group_description":
				if row_data.source_resource is EventGroup:
					(row_data.source_resource as EventGroup).description = new_value
					return true
			"region_name":
				if EventSheetRegionFacts.is_opening_fence(row_data.source_resource):
					(row_data.source_resource as CustomBlockRow).fields["label"] = new_value.strip_edges()
					return true
			"event_comment":
				if row_data.source_resource is EventRow:
					(row_data.source_resource as EventRow).comment = new_value
					return true
		return false
	)
	if updated:
		_mark_dirty("Updated row text.")






func _find_definition(provider_id: String, ace_id: String) -> ACEDefinition:
	return _queries.find_definition(provider_id, ace_id)



func _refresh_after_edit() -> void:
	if _viewport == null:
		return
	# The sheet changed, so the reading this tab is holding is one edit out of date: the stamp
	# moves here, at the one refresh every mutation ends with, and the rows rebuilt below are what
	# the next capture of this tab keeps.
	_tab_state.bump_active_revision()
	# A variable added, a function renamed, a group declared: the edit that changed the sheet is the
	# only thing that can change what its fields complete with, so the built lists go here. A
	# keystroke in a field must never pay for this. The undo funnel drops them a moment EARLIER,
	# before it swaps the sheet object the lists are keyed by; this covers every caller that
	# refreshes a sheet it edited in place.
	_clear_if_loaded(COMPLETIONS_PATH, "invalidate", [_current_sheet])
	_viewport.set_sheet(_current_sheet)
	_multi_view._sync_split_sheet()
	_theme_manager._sync_active_theme_binding()
	_refresh_exposed_node()
	_code_panel_glue.refresh_code_panel()
	_refresh_anatomy_panel()
	_code_panel_glue.refresh_functions_list()
	_follow_function()
	_apply_minimap_pref()


## Marks the open sheet changed: the title gains its star, the status line says what changed, and a
## running game is offered the edit.
func _mark_dirty(message: String) -> void:
	_dirty = true
	_refresh_title_strip()
	_set_status("%s%s" % [message, " *" if _dirty else ""])
	# Live edit: an edit made while a game is running is one keystroke from being in it. The
	# offer re-words itself here rather than on a timer, so it is never stale and never guessed at.
	_live_edit_bar.refresh()
	if EventSheetLiveEdit.is_running() and EventSheetLiveEdit.auto_apply_enabled():
		_live_edit_bar.apply()


## A notice that says where things stand and nothing failed: it stays at full strength until the next
## message replaces it, in the amber the sheet already uses for "look at this" (the flagged count, the
## unsaved dot), with no red and no warning sign. For the one sentence a reader must still be able to read
## a minute later, such as a file that is gone while its edits are still here.
func _set_status_notice(text: String) -> void:
	if _status_label == null:
		return
	if _status_fade_tween != null:
		_status_fade_tween.kill()
		_status_fade_tween = null
	_status_label.text = text
	_status_label.tooltip_text = text
	load(READABLE_INK_PATH).paint_label(_status_label, EventSheetActiveTheme.chrome().object_bar_warning_color)


func _set_status(text: String, is_error: bool = false) -> void:
	if _status_label == null or is_error and load(SAID_HERE_PATH).took(self, text):
		return
	load(SAID_HERE_PATH).fit_line(_status_label, is_error)
	# A notice painted a font colour of its own; every other message goes back to the ordinary one.
	_status_label.remove_theme_color_override("font_color")
	# A leading ⚠ marks errors textually (not just by colour - colour-blind-safe and more salient so
	# a "won't compile / save failed" isn't missed). The full text is on the tooltip since the status
	# bar truncates long messages.
	_status_label.text = ("⚠  %s" % text) if is_error else text
	_status_label.tooltip_text = text
	_status_label.modulate = EventSheetActiveTheme.chrome().status_text_color
	if is_error:
		load(READABLE_INK_PATH).paint_label(_status_label, EventSheetActiveTheme.chrome().status_error_color)
	# Tiered presence: an error keeps its full-strength red until something replaces it, while an
	# informational message fades to muted after a few seconds - a stale tip should never carry
	# the same visual weight as fresh feedback (236 call sites share this one label).
	if _status_fade_tween != null:
		_status_fade_tween.kill()
		_status_fade_tween = null
	if not is_error and is_inside_tree() and not EventSheetAccessibility.reduced_motion():
		_status_fade_tween = create_tween()
		_status_fade_tween.tween_interval(6.0)
		_status_fade_tween.tween_property(_status_label, "modulate:a", 0.45, 1.5)


## The right-hand half of the status bar: where the selected row sits, said the way an event
## sheet says it - "event 4 of 61 · line 38". The number is the sheet's own margin number
## (stable through folds and filters), the count is how many events the sheet has, and the line
## is the file line the row came from (omitted on a sheet that has no file behind it). A row
## that is not an event (a comment, a group bar, a variable) keeps the last event's address
## empty rather than inventing one, so the bar never names a row the margin does not number.
## The status bar's two sheet counts, refreshed whenever the rows are built and whenever the open
## sheet changes. The problem count is the number of rows drawn red or amber; the event count is the one the
## address's "of N" uses.
func _update_sheet_counts_status() -> void:
	if _problem_count_label == null or _event_count_label == null:
		return
	var has_sheet: bool = _current_sheet != null and _viewport != null
	_problem_count_label.visible = has_sheet
	_event_count_label.visible = has_sheet
	if not has_sheet:
		return
	var problems: int = _viewport.attention_row_count()
	_problem_count_label.text = problem_count_text(problems)
	_problem_count_label.tooltip_text = EventSheetL10n.translate(
		"Rows drawn red have an error: point at one to read it. The Doctor has something to say about rows drawn amber: select one to read why.")
	var chrome: EventSheetChromeStyle = EventSheetActiveTheme.chrome()
	# "No problems" in the ok colour when the theme gives one (status_ok_color); quiet otherwise.
	var quiet: Color = chrome.status_ok_color if chrome.status_ok_color.a > 0.0 else chrome.row_address_color
	load(READABLE_INK_PATH).paint_label(_problem_count_label, chrome.object_bar_warning_color if problems > 0 else quiet)
	# The selection line follows the theme in the same breath as the counts (a theme switch lands
	# here); the classic address keeps its own selection-driven refresh.
	if _apply_status_layout() or EventSheetActiveTheme.active().status_bar_selection_line:
		_update_row_address_status()
	# Every event the margin numbers, a function's body included: a behaviour pack is mostly functions.
	_event_count_label.text = event_count_text(EventSheetResource.event_count(_current_sheet.events, _current_sheet.functions))
	load(READABLE_INK_PATH).paint_label(_event_count_label, chrome.row_address_color)


## "No problems in this sheet", "1 problem" or "N problems".
static func problem_count_text(count: int) -> String:
	if count <= 0:
		return EventSheetL10n.translate("No problems in this sheet")
	if count == 1:
		return EventSheetL10n.translate("1 problem")
	return EventSheetL10n.translate("%d problems") % count


## "1 event" or "N events" - the same words a group head counts its events in.
static func event_count_text(count: int) -> String:
	if count == 1:
		return EventSheetL10n.translate("1 event")
	return EventSheetL10n.translate("%d events") % count


func _update_row_address_status() -> void:
	if _row_address_label == null:
		return
	_apply_status_layout()
	var selected_row: EventRowData = _viewport.get_selected_row_data() if _viewport != null else null
	var address: String = row_address_text(selected_row, _current_sheet, _viewport.branch_growth() if _viewport != null else 0)
	var leading: bool = EventSheetActiveTheme.active().status_bar_selection_line
	_row_address_label.text = selection_line_text(selected_row) if leading else address
	_row_address_label.tooltip_text = "%s\n%s" % [_row_address_label.text, address] if leading and not address.is_empty() \
		else _row_address_label.text
	# A clipped label asks for no width of its own, so words are given a share of the strip.
	_row_address_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if _row_address_label.text.is_empty() \
		else Control.SIZE_EXPAND_FILL
	_row_address_label.size_flags_stretch_ratio = 2.0 if leading else 1.0


## Where the selected row's words sit in the status bar. A theme that says what is selected the way
## the sheet reads it (status_bar_selection_line) puts them first, at the strip's left edge, ahead of
## the passing message; otherwise they sit with the counts, beside the zoom. The same Label moved
## inside the same strip, so every caller and every test that names it is unmoved. True when it moved.
func _apply_status_layout() -> bool:
	if _row_address_label == null or _event_count_label == null:
		return false
	var strip: Node = _row_address_label.get_parent()
	if strip == null or strip != _event_count_label.get_parent():
		return false
	var leading: bool = EventSheetActiveTheme.active().status_bar_selection_line
	_row_address_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if leading \
		else HORIZONTAL_ALIGNMENT_RIGHT
	if leading == (_row_address_label.get_index() == 0):
		return false
	if leading:
		strip.move_child(_row_address_label, 0)
	else:
		# Taken out from the front, everything after it moves up one: the slot right after the
		# event count is then the count's own index.
		strip.move_child(_row_address_label, _event_count_label.get_index())
	return true


## The status bar's left edge under status_bar_selection_line: "Event 3 selected · Every tick, Space
## is down" - the margin number, then the event's trigger and conditions as the sheet words them,
## joined by commas. "" for no selection or a row the margin does not number (a comment, a group).
static func selection_line_text(row_data: EventRowData) -> String:
	if row_data == null or row_data.event_number <= 0:
		return ""
	var head: String = EventSheetL10n.translate("Event %d selected") % row_data.event_number
	var words: PackedStringArray = PackedStringArray()
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if str(metadata.get("lane", "condition")) != "condition" or bool(metadata.get("placeholder", false)):
			continue
		if not (str(metadata.get("kind", "")) in ["trigger", "condition"]):
			continue
		var said: String = EventSheetBBCodeLite.strip(span.text) if EventSheetBBCodeLite.has_markup(span.text) \
			else span.text
		said = said.strip_edges()
		if not said.is_empty():
			words.append(said)
	if words.is_empty():
		return head
	return "%s · %s" % [head, ", ".join(words)]


## The selected row's help strip. A row in the quiet amber state carries its finding's sentence and
## nothing else; here is where that sentence is read, with the one door it offers beside it. Both are
## hidden the moment the selection moves to a row with nothing wrong, so the strip is only ever
## present when there is something for it to say.
func _update_row_help_strip(row_data: EventRowData) -> void:
	_row_help_finding = {}
	if _pack_notice != null:
		_pack_notice.visible = false
	if _help_sentence_panel != null:
		_help_sentence_panel.visible = false
	_row_help_row = null
	if _row_help_label == null or _row_help_button == null:
		return
	_row_help_label.visible = false
	_row_help_button.visible = false
	for door: Button in [_row_help_button_second, _row_help_button_third]:
		if door != null:
			door.visible = false
	# A narrow dock hid the counts and folded a variable's doors into one menu: they come back here,
	# asked only once that menu exists, so a dock that never fitted a strip loads nothing for it.
	if _row_help_label.get_parent().has_node("EventSheetRowHelpMore"):
		_variable_gestures.fit_strip()
	if row_data == null or _current_sheet == null:
		return
	if _idea_strip.show_receipt(row_data):
		return
	# The findings were joined onto the row when the sheet was built - one join, read back here, so
	# the amber state and this strip can never disagree about what is wrong. Any row can carry one:
	# an event, a variable's declaration, a message's function head.
	var found: Array[Dictionary] = row_data.attention_findings
	if found.is_empty():
		# Nothing is wrong with this row - but the verb in it may have a newer spelling, which is a
		# different kind of thing to say and is said differently: muted, with no door and no colour,
		# because the row is not a problem and neither is leaving it exactly as it is.
		if not _show_successor_hint(row_data) and not _show_pattern_hint(row_data):
			_idea_strip.show_idea(row_data)
		return
	_row_help_label.text = row_data.attention_note
	_row_help_label.tooltip_text = _row_help_label.text
	# A finding outranks the pattern line, but under a theme that moved the pattern out of the lane
	# the strip's hover still teaches it, so selecting the event never loses what the chip said.
	var pattern_line: String = _pattern_hint_text(row_data)
	if not pattern_line.is_empty():
		_row_help_label.tooltip_text = "%s\n\n%s" % [_row_help_label.text, pattern_line]
	# The colour is read from the theme every time the strip is shown, not once when it was built: a
	# theme reloaded mid-session would otherwise leave it wearing the old theme's warning colour.
	_row_help_row = row_data
	_say_finding_sentence(EventSheetActiveTheme.reading().error_text_color if row_data.attention_severe \
		else EventSheetActiveTheme.chrome().object_bar_warning_color)
	# The door is the first finding's that has one, because one row rarely has two and offering two
	# buttons for one row would be a menu rather than a strip.
	_row_help_finding = found[0]
	for candidate: Dictionary in found:
		if not str(candidate.get("fix_label", "")).is_empty():
			_row_help_finding = candidate
			break
	# A finding Godot itself put in words keeps them, exactly, on the strip's hover.
	var godot_says: String = str(_row_help_finding.get("original", ""))
	if not godot_says.is_empty():
		_row_help_label.tooltip_text = "%s\n\n%s %s" % [_row_help_label.tooltip_text, EventSheetL10n.translate("Godot says:"), godot_says]
	var label: String = str(_row_help_finding.get("fix_label", ""))
	_row_help_button.text = label
	_row_help_button.visible = not label.is_empty()
	# The second door, when the finding has one. Only the gone-verb finding does, and it does because
	# its two answers are different decisions rather than a fix and a way of declining one.
	var second: String = str(_row_help_finding.get("second_fix_label", ""))
	if _row_help_button_second != null:
		_row_help_button_second.text = second
		_row_help_button_second.visible = not second.is_empty()
	# The mistake checks have three doors at most (use the name, add it, pick another).
	var third: String = str(_row_help_finding.get("third_fix_label", ""))
	if _row_help_button_third != null:
		_row_help_button_third.text = third
		_row_help_button_third.visible = not third.is_empty()


## Says the finding's sentence in the status bar's strip when it fits there, and otherwise whole, wrapped, on its own
## line above the bar (plain hairline panel, the state colour on the text only), with the doors left in the bar. The
## bar's width is only known once it is laid out, so a dock that has not been laid out keeps the sentence in the bar.
func _say_finding_sentence(color: Color) -> void:
	load(READABLE_INK_PATH).paint_label(_row_help_label, color)
	_row_help_label.visible = true
	if _help_sentence_panel == null or _help_sentence_label == null:
		return
	var strip: HFlowContainer = _row_help_label.get_parent() as HFlowContainer
	_help_fitted_width = strip.size.x if strip != null else -1.0
	if strip == null or strip.size.x <= 0.0:
		return
	var font: Font = _row_help_label.get_theme_font("font")
	var needed: float = font.get_string_size(_row_help_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _row_help_label.get_theme_font_size("font_size")).x
	if _variable_gestures.sentence_room(strip, strip.size.x) >= needed:
		return
	_row_help_label.visible = false
	_help_sentence_label.text = _row_help_label.text
	_help_sentence_label.tooltip_text = _row_help_label.tooltip_text
	_help_sentence_label.add_theme_color_override("font_color", load(READABLE_INK_PATH).on_editor_panels(color))
	_help_sentence_panel.visible = true


## The rows were built again under a selection that did not move (an undo, or a one-click fix made from
## the strip itself): a finding being said is read again from the new row, so a fixed one goes quiet.
func _respeak_row_help() -> void:
	if _row_help_row != null:
		_update_row_help_strip(_viewport.get_selected_row_data())


## The bar changed width: a sentence that fitted may not any more (and the other way round), so the strip speaks again.
func _on_status_strip_resized() -> void:
	var strip: Control = _row_help_label.get_parent() as Control if _row_help_label != null else null
	if _row_help_row == null or strip == null or is_equal_approx(strip.size.x, _help_fitted_width):
		return
	_update_row_help_strip.call_deferred(_row_help_row)


## The muted half of the same strip: "newer spelling: Go to state", for a selected row whose verb has
## been superseded. It carries no door - following an address is an edit somebody approves, and the
## place that offers it is the head band's migrate dialog, not a button under one row - and it wears
## the strip's ordinary muted colour rather than the warning one, because a row written in the older
## spelling is not a warning. A row with a finding never reaches here: something being wrong outranks
## something being older. A selected variable is said the same way when there is no newer spelling -
## its type, name and value, whether and where the Inspector shows it, why it is outside the group
## above it - with its own doors (Shape in the Inspector…, Move into a group…, Edit range…, Properties…; a fourth waits in the "…" menu).
func _show_successor_hint(row_data: EventRowData) -> bool:
	var said: String = row_data.successor_hint
	var links: PackedStringArray = PackedStringArray()
	var detail: String = ""
	if said.is_empty() and row_data.variable_row:
		var strip: Dictionary = _variable_gestures.strip_for(row_data, _current_sheet)
		said = str(strip.get("text", ""))
		links = strip.get("links", PackedStringArray())
		detail = str(strip.get("detail", ""))
	if said.is_empty():
		said = row_data.help_note
	if said.is_empty():
		return false
	_row_help_label.text = said
	_row_help_label.tooltip_text = detail if not detail.is_empty() else said
	_row_help_label.modulate = EventSheetActiveTheme.reading().muted_text_color
	_row_help_label.visible = true
	if not links.is_empty():
		_row_help_finding = {"family": VARIABLE_LINKS_FAMILY, "links": links, "row": row_data}
		var doors: Array = [_row_help_button, _row_help_button_second, _row_help_button_third]
		for index: int in doors.size():
			if doors[index] != null:
				(doors[index] as Button).visible = index < links.size()
				(doors[index] as Button).text = _variable_gestures.link_label(links[index]) if index < links.size() else ""
		_variable_gestures.fit_strip()
	return true


## One of a selected variable's doors, by its place on the strip; false when the strip is not showing them.
func _run_variable_link(index: int) -> bool:
	if str(_row_help_finding.get("family", "")) != VARIABLE_LINKS_FAMILY:
		return false
	var links: PackedStringArray = _row_help_finding.get("links", PackedStringArray())
	if index < links.size():
		_variable_gestures.run_link(links[index], _row_help_finding.get("row") as EventRowData)
	return true


## The pattern an event was read as: "⟡ Making an object and putting it somewhere - why", muted like
## the newer-spelling hint because it teaches rather than warns, with a door to its page in the
## Manual. The pattern is never a chip inside the row, so this line and the event number's hover card
## are where it is said. Only when nothing about the row is wrong or older, and only with the
## Patterns lens on.
func _show_pattern_hint(row_data: EventRowData) -> bool:
	var said: Dictionary = _pattern_hint(row_data)
	if said.is_empty():
		return false
	_row_help_label.text = str(said.get("text", ""))
	_row_help_label.tooltip_text = _row_help_label.text
	_row_help_label.modulate = EventSheetActiveTheme.reading().muted_text_color
	_row_help_label.visible = true
	_row_help_finding = {"family": PATTERN_HINT_FAMILY, "pattern": str(said.get("pattern", ""))}
	_row_help_button.text = EventSheetL10n.translate("Open in the Manual")
	_row_help_button.visible = true
	return true


## The pattern line for a selected event, or {} when the Patterns lens is off or the event owns no
## pattern claim. Every look says it here: no theme puts the pattern back inside the row.
func _pattern_hint(row_data: EventRowData) -> Dictionary:
	if _viewport == null or row_data == null or not (row_data.source_resource is EventRow) \
			or not _viewport.patterns_lens_enabled():
		return {}
	return EventSheetViewportTooltipHelper.pattern_strip_line(_current_sheet, (row_data.source_resource as EventRow).event_uid)


func _pattern_hint_text(row_data: EventRowData) -> String:
	return str(_pattern_hint(row_data).get("text", ""))


## An edit gesture landed on a locked function body. A function the user locked by hand says so in the
## status bar, with the menu item that undoes it. A function of a shipped behaviour pack says on its
## own wrapped line above the status bar, once, why editing it is risky, and offers the one door
## that unlocks the whole file; the gesture itself is not performed, so the user repeats it once the file is unlocked.
func _show_locked_body(function_name: String) -> void:
	var view: EventSheetViewport = _active_view()
	if view == null:
		return
	var message: String = view.locked_body_message(function_name)
	if not (view.is_shipped_pack_sheet() and not view.is_function_locked_by_hand(function_name)) \
			or _pack_notice == null:
		_set_status(message, true)
		return
	# The sentence has the dock's whole width on a line of its own, so it reads whole; the strip's own
	# sentence and doors are put away so the two never speak at once.
	_update_row_help_strip(null)
	_pack_notice_label.text = message
	_pack_notice_label.tooltip_text = message
	_pack_notice_label.add_theme_color_override("font_color", EventSheetActiveTheme.chrome().object_bar_warning_color)
	_pack_notice_button.text = EventSheetL10n.translate("Edit it anyway")
	_pack_notice.visible = true
	_row_help_finding = {"family": PACK_UNLOCK_FAMILY}


## "Edit it anyway": the shipped pack file the strip named is unlocked, every function in it, and
## remembered for the project. The strip then goes back to describing the selected row.
func _unlock_pack_file_from_strip() -> void:
	var view: EventSheetViewport = _active_view()
	if view == null:
		return
	view.unlock_pack_file()
	_set_status(EventSheetL10n.translate("%s is now editable.") % str(_current_sheet.external_source_path).get_file())
	_update_row_help_strip(_viewport.get_selected_row_data())


## The help strip's door was clicked. The finding's family tag says whose door it is: a collision
## finding writes one property of the SCENE through the editor's own undo, and every other family's
## fix is the very dock operation its inbox chip runs - one gesture, wherever it was clicked from.
func apply_selected_row_fix() -> void:
	var finding: Dictionary = _row_help_finding
	if finding.is_empty() or _run_variable_link(0):
		return
	if str(finding.get("family", "")) == EDIT_RECEIPT_FAMILY:
		_on_undo_requested()
		return
	if str(finding.get("family", "")) == EventSheetViewportRowBuilder.FINDINGS_PACKED_LIST:
		fix_packed_list_variable(finding)
		return
	if str(finding.get("family", "")) == PACK_UNLOCK_FAMILY:
		_unlock_pack_file_from_strip()
		return
	if str(finding.get("family", "")) == PATTERN_HINT_FAMILY:
		load(PATTERN_MANUAL_PATH).open_page(str(finding.get("pattern", "")))
		return
	if str(finding.get("family", "")) == IDEA_DOCS_FAMILY:
		OS.shell_open(str(finding.get("url", "")))
		return
	if str(finding.get("family", "")) == EventSheetViewportRowBuilder.FINDINGS_COLLISIONS:
		apply_collision_fix(finding)
		return
	if str(finding.get("family", "")) == EventSheetRegionFacts.FINDING_FAMILY:
		fix_region_fence(finding)
		return
	if str(finding.get("family", "")) == EventSheetViewportRowBuilder.FINDINGS_MISTAKES:
		load(MISTAKE_FIXES_PATH).apply(self, finding, "fix")
		return
	if str(finding.get("fix", "")) == EventSheetMigrationFindings.FIX_SEE_REPLACEMENT:
		see_what_replaced_it(finding)
		return
	if str(finding.get("fix", "")) == EventSheetRenameFindings.FIX_POINT_THE_ROWS:
		point_the_rows_there(finding)
		return
	# The row the fix will rewrite is named by its LANE and SLOT rather than held: the fix runs
	# through the undo funnel, and the funnel replaces resources as it commits.
	_apply_finding_note_fix(str(finding.get("fix", "")), str(finding.get("subject", "")), {
		"variable_note_name": str(finding.get("subject", "")),
		"variable_note_fix": str(finding.get("fix", "")),
		"variable_note_event": finding.get("event"),
		"variable_note_to": str(finding.get("to", "")),
		"variable_note_lane": str(finding.get("lane", "")),
		"variable_note_index": int(finding.get("index", -1)),
		"variable_note_param": str(finding.get("param", ""))
	})


## The strip's SECOND door, which only the gone-verb finding has. It is a separate button rather than
## a menu on the first, because the two answers are different decisions and a reader deciding between
## them should be able to see both words at once.
func apply_selected_row_second_fix() -> void:
	var finding: Dictionary = _row_help_finding
	if _run_variable_link(1):
		return
	if str(finding.get("family", "")) == EDIT_RECEIPT_FAMILY:
		if not str(finding.get("url", "")).is_empty():
			OS.shell_open(str(finding.get("url", "")))
		return
	if str(finding.get("family", "")) == EventSheetViewportRowBuilder.FINDINGS_MISTAKES:
		load(MISTAKE_FIXES_PATH).apply(self, finding, "second_fix")
		return
	if str(finding.get("family", "")) == EventSheetViewportRowBuilder.FINDINGS_COLLISIONS:
		apply_collision_fix(finding, "second_fix")
		return
	if str(finding.get("second_fix", "")) != EventSheetMigrationFindings.FIX_KEEP_AS_CODE:
		return
	_keep_as_code_dialog.open(finding)


## The strip's THIRD door: a variable's third link, or the third answer of a mistake check.
func apply_selected_row_third_fix() -> void:
	if _run_variable_link(2):
		return
	if str(_row_help_finding.get("family", "")) == EventSheetViewportRowBuilder.FINDINGS_MISTAKES:
		load(MISTAKE_FIXES_PATH).apply(self, _row_help_finding, "third_fix")


## The head band's migration count, pressed. It is the ONE place a row is rewritten onto a newer
## spelling: never on open, never on save, never automatically, and never from a report. The dialog
## draws the receipt - every row as the sentence it reads today beside the one it would read, and the
## line it writes today beside the one it would write - and its button is the only Apply there is.
## `vocabulary` is the corpus to answer against, and empty means the packs installed today - which is
## what the head band's own door wants. The pack update's dry run hands in the vocabulary its update
## would leave instead, so the receipt is about the addresses the new version brings.
func open_migrate_dialog(vocabulary: Dictionary = {}) -> void:
	_migrate_dialog.open(vocabulary)


## The Doctor's Re-mint chip, pressed. Like every other door in this pass it opens a receipt rather
## than making the edit: the two names are shown - the one the row declares now and the one it would
## declare, digits and all - and the button behind them is the only place the rename happens. Returns
## false when this sheet does not declare that token twice, so the chip can say where the gesture
## lives instead of showing an empty window.
func open_remint_receipt(token: String) -> bool:
	return _remint_receipt.open(token)


## RENAME, from a function's own row, a variable's menu, or the variables table's name cell (which
## passes the name already `typed`). The receipt comes first: every row of this sheet that says the
## name, as the words it says now beside the words it would say, and every other file in the project
## that calls it by that name, listed and marked as one this will not touch. The button behind that
## receipt is the only place a rename happens.
func open_rename_receipt(old_name: String, typed: String = "") -> void:
	_rename_receipt.open(old_name, typed)


## "Point the rows there". The door under a row whose name was renamed out from under it, and only
## ever offered when the file's own last save proved what the name became - one name out, one name
## in, one gesture. It opens the same receipt the typed rename draws, over a name nobody can edit
## here: the answer is the file's, and a field would turn evidence back into a guess.
func point_the_rows_there(finding: Dictionary) -> void:
	if str(finding.get("to", "")).strip_edges().is_empty():
		return
	_rename_receipt.open_for_finding(finding)


## "See what replaced it". A door, not a fix: which verb stands where the old one did is the reader's
## call, so this opens the ordinary picker over the row and stops there. Nothing is written, and the
## picker's own Replace path makes whatever change follows - one writer for every re-pick in the
## editor, rather than a second one that only migrations use.
##
## The picker opens AT the forwarding address when the vocabulary carries one, and on the words of
## the old verb when it does not, so the list is already near the answer either way.
func see_what_replaced_it(finding: Dictionary) -> void:
	var event_row: EventRow = finding.get("event", null) as EventRow
	var slot: int = int(finding.get("index", -1))
	if event_row == null or slot < 0:
		return
	var lane: String = str(finding.get("lane", ""))
	var context: Dictionary = {"selected_resource": event_row, "ace_index": slot}
	# Asked here rather than during the sweep that made the finding: answering it reflects every
	# installed pack, which is a fine price for a button somebody pressed and a terrible one for a
	# walk that runs every time a sheet is drawn.
	var replacement: String = EventSheetMigrationFindings.replacement_key_of(
		str(finding.get("from", "")))
	if replacement.is_empty():
		context["search_seed"] = EventSheetMigrationFindings.near_names(
			str(finding.get("subject", "")))
	else:
		context["preselect_ace_id"] = EventForgeSuccessors.split_key(replacement)[1]
	_ace_picker.open("replace_condition" if lane == "condition" else "replace_action",
		false, event_row, context)


## One collision finding's door, wherever it was clicked from - the row's help strip, or the chip in
## the Doctor's inbox. Returns the sentence it put on the status line, so the inbox can show the same
## receipt the sheet does.
func apply_collision_fix(finding: Dictionary, slot: String = "fix") -> String:
	if finding.is_empty():
		return ""
	var scene_path: String = str(finding.get("scene", ""))
	var node_path: String = str(finding.get("node", ""))
	var said: String = ""
	# Only a write earns a rebuild: the third door selects a node and changes nothing, and rebuilding
	# a sheet to show that nothing moved is a scan nobody asked for.
	var wrote: bool = false
	match str(finding.get(slot, "")):
		EventSheetCollisionFindings.FIX_ADD_SHAPE:
			var added: Dictionary = EventSheetSceneCollisionFacts.add_shape(scene_path, node_path)
			wrote = bool(added.get("ok", false))
			said = EventSheetL10n.agree_article(EventSheetL10n.translate("%s now has a %s.") % [str(finding.get("node_name", "")), str(added.get("added", ""))], str(added.get("added", ""))) if wrote \
				else str(added.get("reason", ""))
			_set_status(said, not wrote)
		EventSheetCollisionFindings.FIX_SEE_THE_LAYER:
			var written: Dictionary = EventSheetSceneCollisionFacts.let_it_see(
				scene_path, node_path, int(finding.get("layer", 0)))
			wrote = bool(written.get("ok", false))
			said = EventSheetSceneCollisionFacts.receipt(written) if wrote \
				else str(written.get("reason", ""))
			_set_status(said, not wrote)
		EventSheetCollisionFindings.FIX_MONITORING_ON:
			var switched: Dictionary = EventSheetSceneCollisionFacts.turn_monitoring_on(
				scene_path, node_path)
			wrote = bool(switched.get("ok", false))
			said = EventSheetSceneCollisionFacts.receipt(switched) if wrote \
				else str(switched.get("reason", ""))
			_set_status(said, not wrote)
		EventSheetCollisionFindings.FIX_SHOW_IN_SCENE:
			# Not a fix: a door. Adding a shape or turning a platform over is a decision about the
			# game's geometry, so this takes the reader to the node and stops there.
			var shown: bool = EventSheetSceneReplication.reveal_node(scene_path, node_path)
			said = EventSheetL10n.translate("%s is selected in %s.") % [
				str(finding.get("node_name", "")), scene_path.get_file()] if shown \
				else EventSheetL10n.translate("%s is not in the project any more.") % scene_path.get_file()
			_set_status(said, not shown)
	if wrote:
		_refresh_after_edit()
	return said


## The status bar's address sentence for one row, as a pure function so tests can pin the words.
static func row_address_text(row_data: EventRowData, sheet: EventSheetResource, branch_growth: int = 0) -> String:
	if row_data == null or sheet == null or row_data.event_number <= 0:
		return ""
	var total: int = EventSheetResource.event_count(sheet.events, sheet.functions) + branch_growth
	var text: String = EventSheetL10n.translate("event %d of %d") % [row_data.event_number, total]
	if row_data.line_number > 0:
		text += " · " + EventSheetL10n.translate("line %d") % row_data.line_number
	return text


func _refresh_title_strip() -> void:
	# Keep the active tab's persisted state and tab title in sync with the live state.
	_sync_active_tab_state()
	_update_active_tab_title()
	_update_sheet_counts_status()
	if _title_tab_label == null or _title_path_label == null or _title_dirty_dot == null:
		return
	_title_tab_label.text = _format_sheet_title(_current_sheet, _current_sheet_path)
	_title_path_label.text = _format_sheet_path_hint(_current_sheet, _current_sheet_path)
	_title_dirty_dot.visible = _dirty and _current_sheet != null
	if _identity_banner != null:
		_identity_banner.update_from_sheet(_current_sheet, _current_sheet_path)
	_preview_glue._refresh_preview_banner()
	_code_panel_glue.refresh_view_switch()


## A sheet is named for the OBJECT it is about, not for the file it is stored in: the tab, the
## Open Sheets list, the window title and the recents all read "Player" where they read "player.gd".
## The file is still one hover away (_tab_tooltip / _format_sheet_path_hint).
static func _format_sheet_title(sheet: EventSheetResource, explicit_path: String) -> String:
	if sheet == null:
		return "No Sheet Loaded"
	# A scene opened as one sheet is named after the SCENE, extension and all: it is not one
	# script's tab, and the file name is the thing the reader picked in the FileSystem.
	if load(SCENE_SHEET_MARKS_PATH).is_scene_sheet(sheet):
		return load(SCENE_SHEET_MARKS_PATH).scene_path_of(sheet).get_file()
	var resolved_path: String = _resolve_sheet_path(sheet, explicit_path)
	# A sheet whose file was deleted behind its tab keeps the name its work had.
	if resolved_path.is_empty():
		resolved_path = sheet.gone_file_path
	if resolved_path.is_empty():
		return "Untitled EventSheet"
	var object_name: String = str(EventSheetObjectFacts.sheet_object_title(sheet, resolved_path).get("name", ""))
	return object_name if not object_name.is_empty() else resolved_path.get_file().get_basename()


static func _format_sheet_path_hint(sheet: EventSheetResource, explicit_path: String) -> String:
	if sheet == null:
		return "Open or create a sheet to begin"
	var resolved_path: String = _resolve_sheet_path(sheet, explicit_path)
	if resolved_path.is_empty():
		return "Unsaved (in-memory)"
	return resolved_path


static func _resolve_sheet_path(sheet: EventSheetResource, explicit_path: String) -> String:
	if sheet == null:
		return explicit_path
	if not explicit_path.is_empty():
		return explicit_path
	return sheet.resource_path


func _refresh_ace_registry() -> void:
	if has_meta(&"packs_coming_in") and _ace_registry != null:
		return  # Their scripts load once Godot has their classes (dock/behaviour_library_flow.gd).
	if _ace_registry == null:
		_ace_registry = EventSheetACERegistry.new()
	_release_ace_sources()
	var owned_sources: Array[Object] = _build_sheet_ace_sources()
	var combined_sources: Array[Object] = owned_sources.duplicate()
	combined_sources.append_array(_manual_ace_sources)
	# Zero-config addons (res://eventsheet_addons/) are additive: they never displace the builtins or the
	# sheet's own providers. Unchanged scripts answer from the last session's memory, so they are neither
	# compiled nor reflected again; they are stored after every source.
	var addon_definitions: Array[ACEDefinition] = _build_addon_ace_definitions()
	_ace_sources = owned_sources
	_ace_registry.refresh_from_sources(combined_sources, true, addon_definitions)
	# What this vocabulary was built from, so a switch to a tab with the same sources keeps it.
	_tab_state.note_registry_built()
	if _viewport != null:
		_viewport.set_ace_registry(_ace_registry)
	# A picker not built yet takes the registry when it is built (its getter passes it on), so it is
	# only handed over here once one exists - reading the field would build the picker, and compile
	# the picker and all it names, on every workspace's first registry refresh.
	if _ace_picker_built:
		_ace_picker.set_registry(_ace_registry)
	_refresh_exposed_node()


## Instantiates the current sheet's registered provider scripts into reflectable sources.
func _build_sheet_ace_sources() -> Array[Object]:
	var sources: Array[Object] = []
	if _current_sheet == null:
		return sources
	for path: Variant in _current_sheet.ace_provider_scripts:
		var instance: Object = _instantiate_provider_script(str(path))
		if instance != null:
			sources.append(instance)
	return sources


## The definitions of every scanned zero-config addon script (res://eventsheet_addons/), plus the
## code-registered, taught and annotated-autoload providers, skipping paths the sheet already
## registers explicitly. Answered by EventSheetPackVocabularyCache: a script unchanged since it was
## last reflected is not loaded at all.
func _build_addon_ace_definitions() -> Array[ACEDefinition]:
	# Same scan, second registry: pack-defined Custom Block kinds (scripts extending
	# EventSheetBlockKind) register here so a newly dropped kind is usable without a restart.
	var stats: Dictionary = {}  # This refresh's file stamps, shared by both scans.
	EventSheetBlockRegistry._ensure_built_ins()
	EventSheetBlockRegistry._scan_pack_kinds(stats)
	var sheet_paths: Array = _current_sheet.ace_provider_scripts if _current_sheet != null else []
	# Folder scan + code-registered providers (EventForgeBridge.register_script_as_provider
	# lets other plugins/tools extend the vocabulary without touching eventsheet_addons/).
	var provider_paths: Array[String] = EventSheetAddonScanner.list_addon_scripts()
	for registered_path: String in EventForgeBridgeRuntime.get_registered_provider_scripts():
		if not provider_paths.has(registered_path):
			provider_paths.append(registered_path)
	# Taught verbs: sheets shared via "Teach a Verb" persist project-wide through this
	# setting (durable across sessions, unlike the bridge's in-memory registrations) -
	# every listed script's exposed verbs join the picker exactly like a pack's.
	for taught_path: Variant in ProjectSettings.get_setting(TAUGHT_PROVIDERS_SETTING, PackedStringArray()):
		var taught: String = str(taught_path)
		if not taught.is_empty() and not provider_paths.has(taught) and ResourceLoader.exists(taught):
			provider_paths.append(taught)
	# Registered autoloads with annotated scripts publish project-wide (event buses,
	# game state) - zero-config, like eventsheet_addons/.
	_autoload_provider_names.clear()
	var globals: Dictionary = EventSheetAutoloads.all()
	for global_name: String in globals:
		var autoload_path: String = globals[global_name]
		if autoload_path.ends_with(".tscn"):
			autoload_path = EventSheetACEGenerator.scene_root_script(autoload_path)
		if not autoload_path.ends_with(".gd"):
			continue
		# Only ANNOTATED autoloads publish (reflection would otherwise dump every
		# public method of e.g. the plugin's own bridge into every picker - silent
		# vocabulary pollution). The regex anchors on the annotation form so a passing
		# doc-comment mention of "@ace_*" doesn't count.
		var autoload_source: String = EventSheetAnnotationLine.canonical_text(FileAccess.get_file_as_string(autoload_path))
		if _autoload_annotation_regex == null:
			_autoload_annotation_regex = RegEx.new()
			_autoload_annotation_regex.compile("(?m)^\\s*## @ace_")
		if _autoload_annotation_regex.search(autoload_source) == null:
			continue
		var autoload_script: Script = load(autoload_path) if ResourceLoader.exists(autoload_path) else null
		if autoload_script == null:
			continue
		# Map class -> singleton name even when the script is ALREADY scanned (an addon
		# registered as an autoload still needs bus-style trigger baking).
		var provider_class: String = str(autoload_script.get_global_name())
		if provider_class.is_empty():
			# Must match get_provider_id's fallback (to_pascal_case(), "MyBus") - the trigger
			# baking looks this map up BY definition.provider_id, so a key in any other shape
			# here silently skipped autoload trigger baking for class_name-less scripts.
			provider_class = autoload_path.get_file().get_basename().to_pascal_case()
		_autoload_provider_names[provider_class] = global_name
		if not provider_paths.has(autoload_path):
			provider_paths.append(autoload_path)
	var reflected_paths: Array[String] = []
	for path: String in provider_paths:
		if not sheet_paths.has(path):
			reflected_paths.append(path)
	return EventSheetPackVocabularyCache.definitions_for(reflected_paths, stats)


## Loads and instantiates a provider script (Node/Resource/RefCounted) for reflection. Where the
## editor refuses to instantiate it - every script that is not `@tool`, which is most packs - the
## SCRIPT itself is the source: the registry reflects a Script as the provider it is. Returns null
## when the path is not a script.
func _instantiate_provider_script(path: String) -> Object:
	if path.strip_edges().is_empty() or not ResourceLoader.exists(path):
		return null
	var resource: Resource = load(path)
	if not (resource is Script):
		return null
	var script: Script = resource as Script
	if not script.can_instantiate():
		return script
	var instance: Variant = script.new()
	return instance if instance is Object else script


## The starting sheet when there is nothing to restore: EMPTY, on purpose.
##
## This used to hand back a fabricated example (health/score variables and an On Process row that
## counted them), so the dock could never be seen empty - every fresh open landed on rows the user had
## not written and had to delete before starting. An empty sheet lets the viewport's own empty state do
## the teaching instead: it draws the "add your first event" call to action and the starter-template
## shortcut, which is the guidance the example was standing in for.
func _build_blank_sheet() -> EventSheetResource:
	return EventSheetResource.new()


func _release_ace_sources() -> void:
	for source_object in _ace_sources:
		if source_object is Node:
			(source_object as Node).free()
	_ace_sources.clear()


func _refresh_exposed_node() -> void:
	if _exposed_node == null:
		return
	_exposed_node.setup(_ace_registry, _editor_param_store, _current_sheet, _param_resolver)
	_exposed_node.set_undo_redo_manager(_undo_redo_adapter.get_manager())


func _on_undo_requested() -> void:
	if not _undo_redo_adapter.has_undo():
		_set_status("Nothing to undo.", true)
		return
	_undo_redo_adapter.undo()
	_menu_bar.refresh_history_buttons()


func _on_redo_requested() -> void:
	if not _undo_redo_adapter.has_redo():
		_set_status("Nothing to redo.", true)
		return
	_undo_redo_adapter.redo()
	_menu_bar.refresh_history_buttons()


func _capture_sheet_snapshot() -> EventSheetResource:
	if _current_sheet == null:
		return null
	return _current_sheet.duplicate(true)


## Writes the other project scripts one edit reached ({path: text}), each backed up first, and tells the
## editor's file system so the files re-import. Callers check first (project_texts_changed) that every file
## still holds the text the step expects, so a file is only ever written back to a text it was read as.
func _write_project_texts(texts: Dictionary) -> void:
	var failed: String = load("res://addons/eventsheet/editor/dock/scene_values.gd").write_all(texts)
	if not failed.is_empty():
		_set_status(EventSheetL10n.translate("%s could not be written, so no file was changed.") % failed.get_file(), true)
		return
	if _current_sheet != null and texts.has(_external_watcher.watched_path()):
		_external_watcher.remember()
	# A clean tab holding one of those files shows what was just written.
	_external_watcher.reread_clean_tabs(texts)


## The files of `expected` ({path: text}) that no longer hold that text: changed on disk since the step,
## or open in Godot's script editor with changes not yet saved. Writing over either would lose somebody's
## work, so a step that finds any writes none of them.
func project_texts_changed(expected: Dictionary) -> PackedStringArray:
	var changed: PackedStringArray = PackedStringArray()
	var unsaved: Dictionary = _scripts_with_unsaved_changes()
	for path: Variant in expected:
		var on_disk: String = FileAccess.get_file_as_string(str(path)) if FileAccess.file_exists(str(path)) else ""
		if on_disk != str(expected[path]) or unsaved.has(str(path)):
			changed.append(str(path))
	return changed


## Every script open in Godot's script editor whose text has changes not yet saved: {path: true}.
func _scripts_with_unsaved_changes() -> Dictionary:
	var unsaved: Dictionary = {}
	if not Engine.is_editor_hint():
		return unsaved
	var script_editor: ScriptEditor = EditorInterface.get_script_editor()
	if script_editor == null:
		return unsaved
	var scripts: Array[Script] = script_editor.get_open_scripts()
	var editors: Array[ScriptEditorBase] = script_editor.get_open_script_editors()
	for index: int in mini(scripts.size(), editors.size()):
		var code: Control = editors[index].get_base_editor()
		if code is TextEdit and (code as TextEdit).get_version() != (code as TextEdit).get_saved_version():
			unsaved[scripts[index].resource_path] = true
	return unsaved


## One side of an edit that reaches other project files (a state renamed project-wide): the sheet goes
## back to `snapshot`, is SAVED, and only then are the other files written - so the declaring file and
## every file naming its states are on disk together, and the project compiles whether or not the tab is
## ever saved again. A file that no longer holds the text this step expects is never written over; the
## step then writes nothing, leaves the sheet unsaved, and says which file.
func _restore_with_project_texts(snapshot: EventSheetResource, texts: Dictionary, expected: Dictionary) -> void:
	_restore_sheet_snapshot(snapshot)
	var owner_tab: String = _tab_state.snapshot_owner(snapshot)
	if not owner_tab.is_empty() and owner_tab != _tab_state.active_tab_id():
		return
	_save_with_project_texts(texts, expected)


## Saves the open sheet, then writes `texts` - refusing both when a file of `expected` has changed since.
## Returns whether everything was written.
func _save_with_project_texts(texts: Dictionary, expected: Dictionary) -> bool:
	if texts.is_empty():
		return true
	var changed: PackedStringArray = project_texts_changed(expected)
	if not changed.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for path: String in changed:
			names.append(path.get_file())
		_set_status(EventSheetL10n.translate("%s changed since this step, so no file was written and the sheet is not saved.") % ", ".join(names), true)
		return false
	_sheet_io._on_save_requested()
	if _dirty:
		return false
	_write_project_texts(texts)
	# A step that writes the open sheet's OWN file (an include written into the script) changes what the
	# head's Include lines and the forwarding rows read from that file, and the rows were drawn before the
	# file was written: draw them again from the file as it now is.
	if _current_sheet != null and not str(_current_sheet.external_source_path).is_empty() \
			and texts.has(str(_current_sheet.external_source_path)):
		_refresh_after_edit()
	return true


func _restore_sheet_snapshot(snapshot: EventSheetResource) -> void:
	if snapshot == null:
		return
	# The undo stack outlives a tab switch, so every edit is tagged with the tab it was made on: that
	# tab comes back to the screen first and the restore lands where the edit did. An edit whose tab
	# has since been closed restores nothing - there is nowhere for it to go.
	var owner_tab: String = _tab_state.snapshot_owner(snapshot)
	var landed_elsewhere: bool = false
	if not owner_tab.is_empty() and owner_tab != _tab_state.active_tab_id():
		var owner_index: int = _tab_state.index_of_tab_id(owner_tab)
		if owner_index < 0:
			# The tab that made this edit has been closed, so there is nowhere to put the sheet
			# back. The step is spent either way - the host stack has already handed it over - and
			# a reader who presses Ctrl+Z and sees nothing move is owed the reason, not silence.
			_set_status(_external_watcher.gone_step_words(owner_tab), true)
			return
		_activate_tab(owner_index)
		landed_elsewhere = true
	# What a field completes with is held against the sheet OBJECT, which is replaced below, so it is
	# dropped while that sheet is still the current one: afterwards nothing is dropped, and every
	# superseded version's lists push out ones that are still being asked for.
	_clear_if_loaded(COMPLETIONS_PATH, "invalidate", [_current_sheet])
	var was: EventSheetResource = _current_sheet
	_current_sheet = load("res://addons/eventsheet/editor/dock/step_file.gd").onto(self, snapshot)
	# Only a sheet saved as its own resource owns its path. One read from a .gd (or a scene) is a reading
	# of somebody else's file: taking that path over would hand every later load of the script this sheet.
	if _current_sheet_path.get_extension() in ["tres", "res"]:
		_current_sheet.take_over_path(_current_sheet_path)
	_refresh_after_edit()
	_mark_dirty(load("res://addons/eventsheet/editor/dock/step_said.gd").say(self, was, snapshot, landed_elsewhere))


## True when the last edit sent through the funnel below was taken back because it would have written one function twice;
## its own message is on the status line, and a caller does not put a message of its own over it.
var _last_edit_refused: bool = false
## Asked once by the next edit: Callable(before) -> why it is taken back, "" to keep it.
var _next_edit_check: Callable = Callable()


##
## `file_edits` is the edit's reach beyond the open sheet: {path: {"before", "after"}} of other project
## scripts the same change rewrites (a state renamed in the States window, named by other files). They are
## written with the edit and written back by its Undo, in the same step, so the project is one undo.
func _perform_undoable_sheet_edit(action_name: String, operation: Callable, file_edits: Dictionary = {}) -> bool:
	if _current_sheet == null or not operation.is_valid():
		return false
	# A file a merge has not finished with is blocked TOTALLY, and this is the funnel every edit in
	# the editor comes through - so refusing here is what makes "no edits" true rather than merely
	# likely. Nothing was lifted out of that file, so an edit here would be an edit to a reading of
	# marker lines, and the sheet it produced would be nobody's work.
	if _current_sheet.blocked_by_conflict():
		_set_status(EventSheetConflictGuard.save_refusal(
			_current_sheet.external_source_path.get_file()), true)
		return false
	# A .gd preview unlocks on the first real edit (this is the mutation funnel), so editing your
	# own sheet never hits a "click Edit Events" wall. Saving keeps its own read-only guard, so a
	# casual look + Ctrl+S still can't overwrite a file you only opened to view.
	_ace_apply._unlock_preview_for_edit()
	# A script that is not UTF-8 stays locked, and the unlock has just said why.
	if _current_sheet.foreign_text:
		return false
	_last_edit_refused = false
	var check: Callable = _next_edit_check
	_next_edit_check = Callable()
	var was_dirty: bool = _dirty
	var before: EventSheetResource = _capture_sheet_snapshot()
	var changed: bool = bool(operation.call())
	if not changed:
		return false
	# A script written before typed node variables existed is written in the new form from its first edit
	# on, so the next save declares `@onready var hud_kit: HudKitBehavior = $HudKit` for the behaviours it
	# calls. The step's own undo puts the old form back, since `before` was taken above.
	if _current_sheet.external_source_path.ends_with(".gd"):
		_current_sheet.typed_node_variables = true
	# An edit that leaves the script declaring one function name twice (a trigger row for a callback a
	# function row already writes, say) is taken back whole: Godot does not load such a script.
	if file_edits.is_empty() and before != null:
		var new_clash: String = _new_function_name_clash(before)
		if not new_clash.is_empty():
			_restore_sheet_snapshot(before)
			# The sheet is as it was, so the tab is as saved as it was.
			_dirty = was_dirty
			_refresh_title_strip()
			_last_edit_refused = true
			_set_status(EventSheetL10n.translate(
				"%s is already a function of this sheet, so an event for it would write it twice. Put the rows inside that function, or rename one.") % new_clash, true)
			return false
	if check.is_valid():
		var why: String = check.call(before)
		if not why.is_empty():
			_restore_sheet_snapshot(before)
			_last_edit_refused = true
			_set_status(why, true)
			return false
	var after: EventSheetResource = _capture_sheet_snapshot()
	if before == null or after == null:
		return false
	var texts_after: Dictionary = {}
	var texts_before: Dictionary = {}
	for edited: Variant in file_edits:
		texts_after[edited] = str((file_edits[edited] as Dictionary)["after"])
		texts_before[edited] = str((file_edits[edited] as Dictionary)["before"])
	if not _undo_redo_adapter.has_manager():
		_refresh_after_edit()
		_save_with_project_texts(texts_after, texts_before)
		return true
	# Both sides of the step are tagged with the tab they were made on, before the commit runs the
	# do method: the undo stack is the host editor's and outlives a tab switch, so a restore has to
	# be able to say which sheet it belongs to.
	_tab_state.remember_snapshot_owner(before)
	_tab_state.remember_snapshot_owner(after)
	_undo_redo_adapter.create_action(action_name)
	load("res://addons/eventsheet/editor/dock/step_said.gd").remember(before, after, action_name)
	if texts_after.is_empty():
		_undo_redo_adapter.add_do_method(self, "_restore_sheet_snapshot", [after])
		_undo_redo_adapter.add_undo_method(self, "_restore_sheet_snapshot", [before])
	else:
		# Each side saves the sheet and writes the files it reached, in that order, so the project on
		# disk is whole after the edit, after its Undo and after its Redo.
		_undo_redo_adapter.add_do_method(self, "_restore_with_project_texts", [after, texts_after, texts_before])
		_undo_redo_adapter.add_undo_method(self, "_restore_with_project_texts", [before, texts_before, texts_after])
	_undo_redo_adapter.commit_action()
	# The plain UndoRedo (no editor around) records the step without running it, so the save and the
	# file writes the do method would have made are made here.
	if not texts_after.is_empty() and not _undo_redo_adapter.runs_step_on_commit():
		_save_with_project_texts(texts_after, texts_before)
	# The toolbar's Undo/Redo icons follow the history, and this is the one place every edit passes
	# through - so they are refreshed here rather than polled every frame.
	_menu_bar.refresh_history_buttons()
	# The step is on Godot's own EditorUndoRedoManager under the name the edit gave itself, so Godot's
	# History dock lists it (Global history) and Ctrl+Z walks it; the plugin keeps no list of its own.
	return true


## The first function name the open sheet now writes twice that `before` did not, or "" when the edit
## made none. A name that was already written twice does not stop an edit that leaves it alone.
func _new_function_name_clash(before: EventSheetResource) -> String:
	# By path, like every other reach of the dock into the compiler: the boot closure never names it.
	var compiler: GDScript = load("res://addons/eventforge/compiler/sheet_compiler.gd")
	var now: PackedStringArray = compiler.handler_name_clashes(_current_sheet)
	if now.is_empty():
		return ""
	var earlier: PackedStringArray = compiler.handler_name_clashes(before)
	for clash_name: String in now:
		if not earlier.has(clash_name):
			return clash_name
	return ""


## Drops the WHOLE undo log. The host editor owns one stack for the dock, so there is no way to
## clear one tab's share of it - which is why opening a sheet no longer calls this. An open makes
## a new tab, and the tags every edit carries already keep that tab's undo apart from the tabs
## around it; clearing here would have taken their history with it. What is left is the one gesture
## that replaces a sheet's whole contents under the reader, where every step on the stack is about
## a sheet that is no longer there.
func _clear_undo_history() -> void:
	_undo_redo_adapter.clear_history()
	_menu_bar.refresh_history_buttons()


func _resource_contains_descendant(source: Resource, candidate: Resource) -> bool:
	if source == null or candidate == null:
		return false
	if source == candidate:
		return true
	if source is EventRow:
		for child in (source as EventRow).sub_events:
			if _resource_contains_descendant(child, candidate):
				return true
	elif source is EventGroup:
		var group: EventGroup = source as EventGroup
		var children: Array = group.events if not group.events.is_empty() else group.rows
		for child in children:
			if _resource_contains_descendant(child, candidate):
				return true
	return false


# ── Tools ▸ Words, Tools ▸ Docs Housekeeping, Add behavior… ─────────────────────────────────
# The vocabulary is a choice, the documentation chores are one report, and adding a behaviour to an
# object is Godot's own Create Node window. The packs themselves are plain scripts in folders under
# eventsheet_addons/. Each window is built on first open and kept, because a session that never
# opens one should pay nothing for it.
var _words_settings_dialog: AcceptDialog = null
var _behaviour_library_window: ConfirmationDialog = null
var _docs_housekeeping_dialog: AcceptDialog = null


## Tools ▸ Words. A word change is baked into row TEXT, so every open view is rebuilt.
func open_words_settings() -> void:
	open_settings(1)


## Tools ▸ Settings (0) and Words (1), each a window of its own.
func open_settings(tab: int = 0) -> void:
	if tab != 1:
		load("res://addons/eventsheet/editor/dock/general_settings_tab.gd").open(self)
		return
	if _words_settings_dialog == null:
		_words_settings_dialog = load(WORDS_SETTINGS_DIALOG_PATH).new()
		_words_settings_dialog.words_changed.connect(_on_words_changed)
		add_child(_words_settings_dialog)
	_words_settings_dialog.refresh()
	EventSheetPopupUI.popup_fitted(_words_settings_dialog, Vector2i(580, 0))


func _on_words_changed() -> void:
	# The Words page's preset row can set the Familiar Words half as well as the verbs, and every
	# view carries that state as a flag it builds rows from - so the stored preference is pushed
	# back out before the rebuild rather than after the next tab switch.
	_apply_familiar_words_pref()
	_menu_bar.relabel_words()
	for view: EventSheetViewport in [_viewport, _multi_view._split_viewport, _detached_viewport]:
		if view != null:
			view.set_sheet(_current_sheet)


## Tools ▸ Docs Housekeeping: the documentation chores, with checkboxes and one report. The window
## is handed the sheets this session has open, so the chores document what the person can see as
## well as what is on disk.
func open_docs_housekeeping() -> void:
	if _docs_housekeeping_dialog == null:
		_docs_housekeeping_dialog = load(DOCS_HOUSEKEEPING_DIALOG_PATH).new()
		_docs_housekeeping_dialog.configure(func() -> Dictionary: return _open_sheets_by_path())
		add_child(_docs_housekeeping_dialog)
	EventSheetPopupUI.popup_fitted(_docs_housekeeping_dialog)


## Every "Add behavior…" door (the Objects list's right-click, the head's Behaviors folder, the
## picker's library suggestion) lands here: Godot's own Create Node window, which already lists every
## behaviour as a Node with its icon, with the node the sheet calls `object_label` as the parent.
## What is chosen goes under that node as one undo step and is selected, so Godot's Inspector shows
## its values. A behaviour the project does not hold yet is added to the project first, from the
## Behaviour library window (`preselect` is its folder).
func open_add_behavior_dialog(object_label: String, preselect: String = "") -> void:
	# By path, never by class name: naming the class here would compile the library reader with the dock.
	var library: Script = load(PACK_LIBRARY_PATH)
	if not preselect.is_empty() and library.folders().has(preselect) and not library.in_project(preselect):
		open_behaviour_library(preselect)
		return
	var host: Node = _host_for_behaviour(object_label)
	if host == null:
		_set_status(EventSheetL10n.translate("%s is not in the open scene, so there is nothing to add a behaviour to. Open its scene first.") % object_label, true)
		return
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return
	EditorInterface.popup_create_dialog(func(chosen: Variant) -> void: add_behaviour_node(host, str(chosen)),
		&"Node", "", EventSheetL10n.translate("Add a behaviour to %s") % object_label)
	_rename_create_button()


## Godot's Create Node window words its button "Change" when it is handed no starting type; this
## is an add, so the button says so.
func _rename_create_button() -> void:
	if not is_inside_tree():
		return
	for window: Node in get_tree().root.find_children("*", "CreateDialog", true, false):
		var dialog: ConfirmationDialog = window as ConfirmationDialog
		if dialog != null and dialog.visible:
			dialog.ok_button_text = EventSheetL10n.translate("Add")


## The name of the object this sheet is about, as the head's Behaviors folder offers it.
func _sheet_object_label() -> String:
	return str(EventSheetObjectFacts.sheet_object_title(_current_sheet,
		str(_current_sheet.external_source_path) if _current_sheet != null else "").get("name", ""))


## Sheet ▸ New inspector look…: asks a name and the types, writes the look, opens it as a sheet.
func open_new_inspector_look() -> void:
	if _new_look_dialog == null:
		_new_look_dialog = load("res://addons/eventsheet/editor/dock/new_look_dialog.gd").new()
		_new_look_dialog.init_dialog(self)
		_new_look_dialog.created.connect(open_new_sheet)
	_new_look_dialog.open()


## Sheet ▸ Behaviour library…: the behaviours the plugin carries that the project does not hold yet,
## each added with one button; `preselect` opens it on one pack's folder, `updates` on those to update.
func open_behaviour_library(preselect: String = "", updates: bool = false) -> void:
	if _behaviour_library_window == null:
		_behaviour_library_window = load(BEHAVIOUR_LIBRARY_WINDOW_PATH).new()
		_behaviour_library_window.configure(
			func(pack: Dictionary) -> Dictionary: return await _library_flow.add_to_project(pack),
			func(pack: Dictionary) -> void: _library_flow.confirm_remove(pack),
			func(folders: PackedStringArray) -> Dictionary: return await _library_flow.update_in_project(folders))
		_library_flow.on_changed = func() -> void:
			if _behaviour_library_window != null and _behaviour_library_window.visible:
				_behaviour_library_window.refresh()
		add_child(_behaviour_library_window)
	_behaviour_library_window.open(preselect, updates)


## Project Doctor ▸ the unused-packs note ▸ Tidy behaviours…: the project's packs, unused ones ticked.
func open_tidy_behaviours() -> void:
	_library_flow.open_tidy()


## A behaviour the New behaviour form just made, added to the object it was made for.
func _add_made_behaviour(script_path: String, object_label: String) -> void:
	var host: Node = _host_for_behaviour(object_label)
	if host != null:
		add_behaviour_node(host, script_path)


## Puts what the Create Node window handed back under `host` in the edited scene: `picked` is a
## script's path (a behaviour or any script class) or the name of a built-in node type. One undo step,
## like Godot's own Add Child Node, and the new node is selected so the Inspector shows its values.
## A pack that ships a scene of its own, or a shader its node wears, is added the way the pack says.
func add_behaviour_node(host: Node, picked: String) -> void:
	if not is_instance_valid(host):
		return
	var added: Node = null
	var said: String = ""
	var script: Script = _script_for_picked(picked)
	var pack: Dictionary = {}
	if script != null:
		pack = load(PACK_CATALOG_PATH).describe(script.resource_path.get_base_dir().get_file())
	if not pack.is_empty() and str(pack.get("path", "")) == script.resource_path:
		var result: Dictionary = load(ADD_BEHAVIOR_PATH).attach_node(pack, host, {})
		added = result.get("node") as Node
		said = str(result.get("message", ""))
	else:
		if script != null:
			added = ClassDB.instantiate(script.get_instance_base_type()) as Node
			if added != null:
				added.set_script(script)
				added.name = script.get_global_name() if not str(script.get_global_name()).is_empty() \
					else script.resource_path.get_file().get_basename().to_pascal_case()
		elif ClassDB.class_exists(picked) and ClassDB.can_instantiate(picked):
			added = ClassDB.instantiate(picked) as Node
			if added != null:
				added.name = picked
		if added != null:
			host.add_child(added)
			added.owner = host.owner if host.owner != null else host
			said = EventSheetL10n.translate("Added %s to %s.") % [added.name, host.name]
	if added == null:
		_set_status(said if not said.is_empty() else EventSheetL10n.translate("%s could not be added.") % picked, true)
		return
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		# The node is already in the scene; the step teaches Ctrl+Z (and Ctrl+Y) to take it out and put
		# it back, the way Godot's own Add Child Node does.
		var undo: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
		undo.create_action(EventSheetL10n.translate("Add behaviour %s") % added.name, UndoRedo.MERGE_DISABLE, host)
		undo.add_do_method(host, "add_child", added)
		undo.add_do_property(added, "owner", added.owner)
		undo.add_do_reference(added)
		undo.add_undo_method(host, "remove_child", added)
		undo.commit_action(false)
		EditorInterface.mark_scene_as_unsaved()
		EditorInterface.get_selection().clear()
		EditorInterface.get_selection().add_node(added)
		EditorInterface.edit_node(added)
	_refresh_ace_registry()
	_set_status(said)


## The script a Create Node pick stands for: its own path, or - for a script class named by its
## class_name - the path the project's class list holds. Null for a built-in node type.
func _script_for_picked(picked: String) -> Script:
	if picked.begins_with("res://"):
		return load(picked) as Script
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if str(entry.get("class", "")) == picked:
			return load(str(entry.get("path", ""))) as Script
	return null


## The node an "Add behavior…" door means: the one the Objects list's label stands for, else the
## scene root when it is that object (the label is its name, or the sheet is its script).
func _host_for_behaviour(object_label: String) -> Node:
	var found: Node = _scene_node_for_object(object_label)
	if found != null or not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return found
	var edited_root: Node = EditorInterface.get_edited_scene_root()
	if edited_root == null:
		return null
	if str(edited_root.name) == object_label:
		return edited_root
	var root_script: Script = edited_root.get_script() as Script
	if root_script != null and _current_sheet != null and not str(_current_sheet.external_source_path).is_empty() \
			and root_script.resource_path == str(_current_sheet.external_source_path):
		return edited_root
	return null


## The node an Object bar label stands for in the open scene, or null when the scene is not open.
func _scene_node_for_object(object_label: String) -> Node:
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return null
	var edited_root: Node = EditorInterface.get_edited_scene_root()
	if edited_root == null:
		return null
	var path: String = str(load(OBJECT_LOOKUP_PATH).find_entry(
		_current_sheet, object_label).get("path", object_label))
	return load(SCENE_NODE_OFFERS_PATH).find_node(edited_root, "", path, _current_sheet)


# ── Arrange by, and saved views (appended block - keep together) ──────────────────────────────
# Display only from end to end: the arrangement re-groups the ROWS a view has built, never the
# sheet, so the events array keeps its order, the emitted GDScript cannot move and the byte
# round-trip is untouched. Every pane of the same sheet is arranged together, because "arranged by
# Object" is a way of reading the sheet, not a property of one pane.


## The arrangement the sheet is being read under right now (file order unless asked otherwise).
func arrangement_mode() -> int:
	var view: EventSheetViewport = _active_view()
	return view.arrangement_mode if view != null else EventSheetArrangement.MODE_FILE_ORDER


## The View dial for variable rows: sentence / both / code. Per view, like every other lens.
func variable_row_view() -> int:
	var view: EventSheetViewport = _active_view()
	return view.variable_row_view if view != null else EventSheetCodeEcho.VIEW_BOTH


## Reads every variable row at `mode` in every open pane. Simple Mode pins the dial at the sentence:
## a beginner's sheet is the sheet, and the declaration is what they came here NOT to write.
func set_variable_row_view(mode: int) -> void:
	var wanted: int = EventSheetCodeEcho.VIEW_SENTENCE if _simple_mode else mode
	for view: Variant in _multi_view.all_views():
		var pane: EventSheetViewport = view as EventSheetViewport
		if pane != null:
			pane.set_variable_row_view(wanted)
	_set_status(EventSheetL10n.translate("Variable rows: %s.") % EventSheetCodeEcho.VIEW_LABELS[wanted])


## Reads the sheet arranged by `mode`, in every open pane, and points the Outline at it too.
func set_arrangement_mode(mode: int) -> void:
	for view: Variant in _multi_view.all_views():
		var pane: EventSheetViewport = view as EventSheetViewport
		if pane != null:
			pane.set_arrangement_mode(mode)
	if _outline_panel != null:
		_outline_panel.refresh()
	if mode == EventSheetArrangement.MODE_FILE_ORDER:
		_set_status(EventSheetL10n.translate("Reading in file order."))
	else:
		_set_status(EventSheetL10n.translate("Arranged by %s. The file is unchanged.") % EventSheetL10n.translate(EventSheetArrangement.mode_label(mode)))


## The reading lenses a saved view remembers alongside the arrangement and the filter.
func current_view_lenses() -> Dictionary:
	var view: EventSheetViewport = _active_view()
	return {
		"humanized_names": _humanized_names_enabled(),
		"familiar_words": _familiar_words_enabled(),
		"compact_rows": _compact_rows_enabled(),
		"event_numbers": view != null and view.show_event_numbers,
		"object_icons": view != null and view.show_object_icons,
		"trigger_icons": view != null and view.show_trigger_icons,
		"value_glyphs": view != null and view.show_value_glyphs,
		"variable_badges": view != null and view.show_variable_badges,
		"included_variables": view != null and view.show_included_variables,
		"hover_add_links": view != null and view.show_hover_add_links,
	}


## Puts a saved view back: its arrangement, its filter, and each lens it named.
func apply_saved_view(name: String) -> void:
	var blob: Dictionary = load(SAVED_VIEWS_PATH).view(name)
	if blob.is_empty():
		_set_status(EventSheetL10n.translate("No saved view by that name."), true)
		return
	set_arrangement_mode(load(SAVED_VIEWS_PATH).arrangement_of(blob))
	_apply_lens(load(SAVED_VIEWS_PATH).filter_of(blob))
	var lenses: Dictionary = load(SAVED_VIEWS_PATH).lenses_of(blob)
	for pane_entry: Variant in _multi_view.all_views():
		var pane: EventSheetViewport = pane_entry as EventSheetViewport
		if pane == null:
			continue
		if lenses.has("event_numbers"):
			pane.show_event_numbers = bool(lenses["event_numbers"])
		if lenses.has("object_icons"):
			pane.show_object_icons = bool(lenses["object_icons"])
		if lenses.has("trigger_icons"):
			pane.show_trigger_icons = bool(lenses["trigger_icons"])
		if lenses.has("hover_add_links"):
			pane.show_hover_add_links = bool(lenses["hover_add_links"])
		var marks_changed: bool = false
		if lenses.has("value_glyphs") and pane.show_value_glyphs != bool(lenses["value_glyphs"]):
			pane.show_value_glyphs = bool(lenses["value_glyphs"])
			marks_changed = true
		if lenses.has("variable_badges") and pane.show_variable_badges != bool(lenses["variable_badges"]):
			pane.show_variable_badges = bool(lenses["variable_badges"])
			marks_changed = true
		if lenses.has("included_variables") and pane.show_included_variables != bool(lenses["included_variables"]):
			pane.show_included_variables = bool(lenses["included_variables"])
			marks_changed = true
		# Each changes the rows (room on a variable row, or rows of their own), so a saved view that
		# changes one lays the rows out again.
		if marks_changed:
			pane.rebuild_rows()
		pane.queue_redraw()
	_set_status(EventSheetL10n.translate("View: %s") % name)


## Names the way the sheet is being read right now and keeps it in the View menu.
func save_current_view_requested() -> void:
	_ask_for_line(EventSheetL10n.translate("Save View"), EventSheetL10n.translate("Name this way of reading the sheet…"),
		"", _on_save_view_confirmed)


func _on_save_view_confirmed(name: String) -> void:
	var view: EventSheetViewport = _active_view()
	var blob: Dictionary = load(SAVED_VIEWS_PATH).describe(arrangement_mode(),
		view.lens_query() if view != null else "", current_view_lenses())
	if load(SAVED_VIEWS_PATH).save_view(name, blob):
		_set_status(EventSheetL10n.translate("Saved the view %s.") % name)
	else:
		_set_status(EventSheetL10n.translate("A view needs a name."), true)


## Forgets a saved view.
func delete_saved_view(name: String) -> void:
	if load(SAVED_VIEWS_PATH).delete_view(name):
		_set_status(EventSheetL10n.translate("Forgot the view %s.") % name)


# ── Starter events per object, and the same events for another object (appended block) ────────
# Two gestures on the Object bar's right-click menu. Both are ordinary sheet edits through the one
# undo funnel - the starters ADD events (a trigger each, and the sheet's own "+ Add action"
# placeholder waiting under it), the duplicate COPIES the events an object already has and points
# each copy at another object.


## The class the sheet knows this object is, and the triggers any behaviour pack on it fires.
func _object_starter_facts(object_label: String) -> Dictionary:
	var entry: Dictionary = load(OBJECT_LOOKUP_PATH).find_entry(_current_sheet, object_label)
	var host_class: String = str(entry.get("class", "")).strip_edges()
	if host_class.is_empty() and _current_sheet != null:
		host_class = str(_current_sheet.host_class).strip_edges()
	var pack_triggers: PackedStringArray = PackedStringArray()
	var declared: Variant = entry.get("signals", PackedStringArray())
	if declared is PackedStringArray:
		pack_triggers = declared as PackedStringArray
	elif declared is Array:
		for name_entry: Variant in (declared as Array):
			pack_triggers.append(str(name_entry))
	return {"class": host_class, "pack_triggers": pack_triggers}


## Adds the events this object's class is usually given - one event per starter trigger, with an
## empty action lane, plus a declaration for any signal the starters name that the sheet does not
## declare yet. One undo step.
func add_common_events_for(object_label: String) -> void:
	if not _ensure_sheet_for_editing():
		return
	var facts: Dictionary = _object_starter_facts(object_label)
	var starters: Array = load(STARTER_EVENTS_PATH).starters_for(str(facts.get("class", "")),
		facts.get("pack_triggers", PackedStringArray()))
	if starters.is_empty():
		_set_status(EventSheetL10n.translate("No common events are known for %s.") % object_label, true)
		return
	var added: Dictionary = {"events": 0, "signals": 0}
	var changed: bool = _perform_undoable_sheet_edit("Add Common Events", func() -> bool:
		for declaration: Variant in load(STARTER_EVENTS_PATH).missing_signal_rows(starters, _current_sheet):
			_current_sheet.events.append(declaration)
			added["signals"] = int(added["signals"]) + 1
		for starter: Variant in starters:
			_current_sheet.events.append(load(STARTER_EVENTS_PATH).build_event(starter as Dictionary))
			added["events"] = int(added["events"]) + 1
		return int(added["events"]) > 0)
	if not changed:
		return
	_refresh_after_edit()
	var words: PackedStringArray = PackedStringArray()
	for starter: Variant in starters:
		words.append(str((starter as Dictionary).get("label", "")))
	_mark_dirty(EventSheetL10n.translate("Added %s.") % ", ".join(words))


## "Duplicate events for…": every event that names this object, copied once per object you list,
## each copy pointing at that object instead. One undo step for the whole batch.
func open_duplicate_events_dialog(object_label: String) -> void:
	if not _ensure_sheet_for_editing():
		return
	# The title names the object, so a sheet with four objects says whose events are about to be copied.
	_ask_for_line("%s %s" % [EventSheetL10n.translate("Duplicate Events For"), object_label], EventSheetL10n.translate("Enemy2, Enemy3"), "",
		_on_duplicate_events_confirmed.bind(object_label))


func _on_duplicate_events_confirmed(typed: String, source: String) -> void:
	var targets: PackedStringArray = PackedStringArray()
	for piece: String in typed.split(","):
		var clean: String = piece.strip_edges()
		if not clean.is_empty():
			targets.append(clean)
	if targets.is_empty():
		_set_status(EventSheetL10n.translate("Name at least one object to duplicate for."), true)
		return
	var made: Dictionary = {"count": 0}
	var changed: bool = _perform_undoable_sheet_edit("Duplicate Events For", func() -> bool:
		var source_reference: String = load(DUPLICATE_EVENTS_PATH).reference_for(_current_sheet, source)
		for target: String in targets:
			var copies: Array = load(DUPLICATE_EVENTS_PATH).copies_for(_current_sheet, source_reference, target)
			for copy: Variant in copies:
				_add_rows.assign_fresh_event_uids(copy as Resource)
				_current_sheet.events.append(copy)
				made["count"] = int(made["count"]) + 1
		return int(made["count"]) > 0)
	if not changed:
		_set_status(EventSheetL10n.translate("No events name %s.") % source, true)
		return
	_refresh_after_edit()
	_mark_dirty(EventSheetL10n.translate("Duplicated %d event(s).") % int(made["count"]))


# ── Scene workspaces (appended block - keep together) ─────────────────────────────────────────
# The unit of work is the scene, so it opens as one: the scene-as-sheet plus every script in it, in
# tree order, as a named tab group that is remembered. Tabs stay individually closable - a
# workspace is a way of OPENING, never a cage - and nothing is written into the project.


## Opens every sheet of one scene as a named tab group, and remembers the group.
func open_scene_workspace(scene_path: String) -> void:
	var name: String = load(WORKSPACES_PATH).remember_scene(scene_path)
	if name.is_empty():
		_set_status(EventSheetL10n.translate("That scene has no sheets to open."), true)
		return
	_open_workspace_paths(name, load(WORKSPACES_PATH).members_of_scene(scene_path))


## Reopens a remembered workspace by name.
func open_workspace(name: String) -> void:
	var paths: PackedStringArray = load(WORKSPACES_PATH).paths_of(name)
	if paths.is_empty():
		_set_status(EventSheetL10n.translate("That workspace has nothing left to open."), true)
		return
	_open_workspace_paths(name, paths)


## Forgets a remembered workspace (the sheets themselves are untouched).
func forget_workspace(name: String) -> void:
	if load(WORKSPACES_PATH).forget(name):
		_set_status(EventSheetL10n.translate("Forgot the workspace %s.") % name)


func _open_workspace_paths(name: String, paths: PackedStringArray) -> void:
	var opened: int = 0
	for path: String in paths:
		if not FileAccess.file_exists(path):
			continue
		open_or_focus_sheet(path)
		opened += 1
	if opened == 0:
		_set_status(EventSheetL10n.translate("That workspace has nothing left to open."), true)
		return
	for tab: Dictionary in _open_tabs:
		if Array(paths).has(str(tab.get("path", ""))):
			tab["group"] = name
	_refresh_tab_bar()
	_persist_session()
	_set_status(EventSheetL10n.translate("Workspace %s: %d sheet(s).") % [name, opened])


# ── Export the sheet as a picture (appended block - keep together) ────────────────────────────
# Sheet ▸ Export ▸ Image (PNG) / PDF / Markdown with figures. The picture is the CANVAS, captured
# as it is being read - current theme, density, arrangement, lenses, event numbers - so an exported
# sheet and the sheet on screen can never be two different readings of the same file. The canvas is
# virtualized (it only ever draws what is on screen), so the whole sheet is captured a screenful at
# a time and stitched; everything that follows from that picture - the page split, the PDF, the
# Markdown - is arithmetic and lives in sheet_export.gd.

var _export_picture_dialog: EditorFileDialog = null
var _export_picture_kind: String = "png"


## Opens the save dialog for one export kind ("png", "pdf" or "md").
func export_sheet_picture_requested(kind: String) -> void:
	if _active_view() == null:
		_set_status(EventSheetL10n.translate("Open a sheet first."), true)
		return
	_export_picture_kind = kind
	if _export_picture_dialog == null:
		_export_picture_dialog = EditorFileDialog.new()
		_export_picture_dialog.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE
		_export_picture_dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
		_export_picture_dialog.file_selected.connect(_on_export_picture_path_chosen)
		add_child(_export_picture_dialog)
		EventSheetL10n.apply_to(_export_picture_dialog)
	match kind:
		"pdf":
			_export_picture_dialog.filters = PackedStringArray(["*.pdf ; PDF"])
			_export_picture_dialog.title = "Export the sheet as a PDF"
		"md":
			_export_picture_dialog.filters = PackedStringArray(["*.md ; Markdown"])
			_export_picture_dialog.title = "Export the sheet as Markdown with figures"
		_:
			_export_picture_dialog.filters = PackedStringArray(["*.png ; PNG image"])
			_export_picture_dialog.title = "Export the sheet as an image"
	_export_picture_dialog.current_file = "%s.%s" % [_sheet_io._exported_script_basename(), kind]
	EventSheetWindowPlacement.popup_centered_ratio(_export_picture_dialog, 0.6)


func _on_export_picture_path_chosen(path: String) -> void:
	_write_sheet_picture(path, _export_picture_kind)


## Captures the sheet and writes it in the asked-for shape. A capture that could not happen (a
## headless build, no window to draw in) says so rather than writing an empty file.
func _write_sheet_picture(path: String, kind: String) -> void:
	_set_status(EventSheetL10n.translate("Rendering the sheet…"))
	var picture: Image = await capture_sheet_picture()
	if picture == null:
		_set_status(EventSheetL10n.translate("The sheet could not be rendered here."), true)
		return
	match kind:
		"pdf":
			var pages: Array = load(SHEET_EXPORT_PATH).split_pages(picture)
			var bytes: PackedByteArray = load(SHEET_EXPORT_PATH).pdf_bytes(pages)
			var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
			if file == null:
				_set_status(EventSheetL10n.translate("Could not write %s.") % path, true)
				return
			file.store_buffer(bytes)
			file.close()
			_set_status(EventSheetL10n.translate("Exported %d page(s) to %s.") % [pages.size(), path])
		"md":
			var figures: Array = _write_sheet_figures(path, picture)
			_active_view().ensure_words_in(_active_view().get_row_tree())
			var text: String = load(SHEET_EXPORT_PATH).markdown_with_figures(
				_active_view().get_row_tree(), _sheet_io._exported_script_basename(), figures)
			var document: FileAccess = FileAccess.open(path, FileAccess.WRITE)
			if document == null:
				_set_status(EventSheetL10n.translate("Could not write %s.") % path, true)
				return
			document.store_string(text)
			document.close()
			_set_status(EventSheetL10n.translate("Exported %s with %d figure(s).") % [path, figures.size()])
		_:
			if picture.save_png(path) != OK:
				_set_status(EventSheetL10n.translate("Could not write %s.") % path, true)
				return
			_set_status(EventSheetL10n.translate("Exported the sheet to %s.") % path)


## One figure per group, cropped out of the whole-sheet picture and written beside the document.
## A sheet with no groups gets one figure of the whole thing, which is the honest answer to "a
## figure per group" when the sheet IS one group.
func _write_sheet_figures(document_path: String, picture: Image) -> Array:
	var figures: Array = []
	var view: EventSheetViewport = _active_view()
	var bands: Array = view.group_row_bands() if view.has_method("group_row_bands") else []
	if bands.is_empty():
		bands = [{"title": _sheet_io._exported_script_basename(), "from": 0, "to": picture.get_height()}]
	var folder: String = document_path.get_base_dir()
	for band_index: int in bands.size():
		var band: Dictionary = bands[band_index]
		var from_y: int = clampi(int(band.get("from", 0)), 0, picture.get_height())
		var to_y: int = clampi(int(band.get("to", 0)), from_y, picture.get_height())
		if to_y - from_y <= 0:
			continue
		var title: String = str(band.get("title", ""))
		var file_name: String = load(SHEET_EXPORT_PATH).figure_file_name(document_path, title, band_index)
		var figure: Image = picture.get_region(Rect2i(0, from_y, picture.get_width(), to_y - from_y))
		if figure.save_png("%s/%s" % [folder, file_name]) == OK:
			figures.append({"title": title, "path": file_name})
	return figures


## The whole sheet as one tall picture: the canvas captured a screenful at a time and stitched,
## because a virtualized canvas only ever draws what is on screen. Null when there is no window to
## draw in (a headless build).
func capture_sheet_picture() -> Image:
	var view: EventSheetViewport = _active_view()
	if view == null or DisplayServer.get_name() == "headless":
		return null
	var scroll: ScrollContainer = view._get_scroll_container()
	var window: Viewport = get_viewport()
	if scroll == null or window == null:
		return null
	# Every row at the height its words need BEFORE the total is read: a row first drawn half way down
	# the capture would otherwise grow under it and push the bottom of the sheet out of the picture.
	view.get_row_tree()
	view.settle_all_row_heights()
	await get_tree().process_frame
	var band: Rect2i = Rect2i(scroll.get_global_rect())
	var total_height: int = maxi(int(scroll.get_v_scroll_bar().max_value), band.size.y)
	if band.size.x <= 0 or band.size.y <= 0:
		return null
	var stitched: Image = Image.create_empty(band.size.x, total_height, false, Image.FORMAT_RGBA8)
	var restore_to: int = scroll.scroll_vertical
	var cursor: int = 0
	while cursor < total_height:
		scroll.scroll_vertical = cursor
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var screen: Image = load(SHEET_EXPORT_PATH).matched_to(window.get_texture().get_image(),
			stitched.get_format())
		var visible: Rect2i = band.intersection(Rect2i(Vector2i.ZERO, screen.get_size()))
		if visible.size.x <= 0 or visible.size.y <= 0:
			break
		# The last band overlaps the one before it (the scroll simply stops), so only the part that
		# has not been stitched yet is copied.
		var taken: int = mini(visible.size.y, total_height - cursor)
		var actual: int = scroll.scroll_vertical
		stitched.blit_rect(screen,
			Rect2i(visible.position, Vector2i(visible.size.x, taken)), Vector2i(0, actual))
		if actual < cursor:
			break
		cursor = actual + taken
	scroll.scroll_vertical = restore_to
	return stitched


# ── The sheet's health card (appended block - keep together) ──────────────────────────────────
# How this sheet is doing, at a glance: how much of it reads as events, its patterns and which of
# them a shipped behaviour could take over, what the Doctor says about it, its Test Sheets and how
# they last went, and how much of it nothing uses. Every line clicks through to the panel that owns
# it, so the card stays a summary rather than becoming a sixth place where things live. Also the
# hover on an entry in the Open Sheets panel, which is where a sheet is picked.

var _health_dialog: AcceptDialog = null


## The card for the sheet in front of the reader, with the Doctor's own findings folded in.
func sheet_health_card() -> Dictionary:
	var findings: Array = []
	var report: Dictionary = load(EVENTSHEETS_API_PATH).doctor()
	if report.get("findings") is Array:
		findings = report["findings"]
	return load(HEALTH_CARD_PATH).card_for(_current_sheet, _health_sheet_path(), findings)


## The file this sheet IS, which for an opened .gd is its source rather than its resource path.
func _health_sheet_path() -> String:
	if _current_sheet == null:
		return ""
	var external: String = str(_current_sheet.get("external_source_path")).strip_edges()
	if not external.is_empty():
		return external
	return _current_sheet_path if not _current_sheet_path.is_empty() else str(_current_sheet.resource_path)


## Sheet ▸ Health… - the card as a small window, one clickable line per panel behind it.
func open_sheet_health() -> void:
	if _current_sheet == null:
		_set_status(EventSheetL10n.translate("Open a sheet first."), true)
		return
	var card: Dictionary = sheet_health_card()
	var lines: VBoxContainer = EventSheetPopupUI.form_box()
	for entry: Variant in load(HEALTH_CARD_PATH).card_lines(card):
		var line: Dictionary = entry
		var button: Button = Button.new()
		button.text = str(line.get("text", ""))
		button.flat = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var panel: String = str(line.get("panel", ""))
		button.pressed.connect(func() -> void: open_health_panel(panel))
		lines.add_child(button)
	if _health_dialog != null:
		_health_dialog.queue_free()
	_health_dialog = AcceptDialog.new()
	_health_dialog.title = "Sheet Health"
	_health_dialog.add_child(EventSheetPopupUI.margined(
		EventSheetPopupUI.titled_card(str(card.get("title", "")), lines)))
	add_child(_health_dialog)
	EventSheetL10n.apply_to(_health_dialog)
	EventSheetWindowPlacement.popup_centered(_health_dialog, Vector2i(EventSheetPalette.scaled(460), EventSheetPalette.scaled(240)))


## Clicking a line of the card opens the panel that owns that line.
func open_health_panel(panel: String) -> void:
	if _health_dialog != null:
		_health_dialog.hide()
	match panel:
		"coverage":
			_preview_glue._open_lift_report()
		"doctor":
			_open_project_doctor()
		"tests":
			_menu_bar._open_run_tests()
		"loose_ends":
			_open_loose_ends_panel()


var _loose_ends_health_panel: RefCounted = null


func _open_loose_ends_panel() -> void:
	if _loose_ends_health_panel == null:
		_loose_ends_health_panel = load(LOOSE_ENDS_PANEL_PATH).new()
		_loose_ends_health_panel.init(self)
	_loose_ends_health_panel.open()

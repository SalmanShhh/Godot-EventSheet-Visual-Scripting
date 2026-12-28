@tool
class_name EventSheetViewport
extends Control

signal selection_changed(row_data: EventRowData)
signal row_drop_requested(source_row: EventRowData, target_row: EventRowData, drop_mode: String, copy_mode: bool)
## The drop mode a comment row dropped on an event's action column carries: this prefix, then the index
## in that event's action list it joins at.
const NODE_REFERENCE_PATH := "res://addons/eventsheet/editor/node_reference.gd"
const ACTION_LIST_DROP_PREFIX: String = "actions:"
signal variable_group_requested(source_row: EventRowData, target_row: EventRowData)
signal variable_group_rename_requested(group_name: String)
signal rows_drop_requested(source_rows: Array, target_row: EventRowData, drop_mode: String, copy_mode: bool)
signal ace_preview_requested(source_label: String, definitions: Array[ACEDefinition])
signal asset_dropped(target_event: Resource, asset_paths: PackedStringArray)

## An object was dragged off the Object bar onto the canvas. `on_action_lane` says the drop
## landed in an existing event's action lane, which is what turns "start an event on it" into "do
## something to it here".
signal object_bar_dropped(object_label: String, target_event: Resource, on_action_lane: bool)

## An Input Map action dragged off the bar's INPUT section and dropped on the canvas: the sheet
## starts an "On <action> pressed" event for it, after the event it landed on.
signal input_action_dropped(action_name: String, target_event: Resource)

signal ace_picker_requested(row_data: EventRowData, lane: String)
signal span_edit_requested(row_data: EventRowData, edit_kind: String, old_value: String, new_value: String)
signal ace_edit_requested(row_data: EventRowData, span_index: int, metadata: Dictionary)
## The fastest gesture: double-click a highlighted VALUE inside an ACE to edit just
## that parameter (no full dialog). Emitted with the resolved ACE + param id.
signal param_value_edit_requested(ace: Resource, param_id: String, current_text: String)
signal param_value_edit_at_rect_requested(ace: Resource, param_id: String, current_text: String, anchor_screen: Rect2)
## Clicking the square that leads a colour value (on a variable, a condition or an action) - opens the
## colour picker under it, with no parameters window. The request is built by colour_request_for.
signal colour_pick_requested(request: Dictionary)
## Right-clicking a colour value's square: Copy As and Read Colours As, at the pointer.
signal colour_menu_requested(request: Dictionary, global_position: Vector2)
## Dropping a scene-tree node onto a condition/action param VALUE - sets that param to the node reference.
signal param_node_drop_requested(ace: Resource, param_id: String, node_reference: String)
## Dropping an Inspector property onto the sheet - the dock builds a Set Property action
## (on the row it landed on, or as a new event) targeting that node + property.
signal property_dropped(target_event: Resource, node_reference: String, property_name: String, value_literal: String)
signal ace_drop_requested(
	source_entries: Array,
	target_row: EventRowData,
	target_lane: String,
	target_ace_index: int,
	insert_mode: String,
	copy_mode: bool
)
signal context_menu_requested(row_data: EventRowData, hit: Dictionary, global_position: Vector2)
signal empty_space_context_menu_requested(global_position: Vector2)
signal empty_space_double_clicked
# The empty-state "New from template…" / "Create an event sheet…" CTA buttons - the dock opens
# its starter-template menu.
signal template_menu_requested
## One of the two CORNER LINKS on the canvas was clicked - "add_event" (the top-left link) or
## "add_menu" (the "+ Add…" link at the top right). The viewport only names the link and where the
## pointer was; the dock owns the add path and the menu, exactly as it does for every other door.
signal corner_link_activated(link_id: String, screen_position: Vector2)
## Ctrl+Click on a cell the dock can resolve to a definition (see navigation_probe below).
signal navigate_requested(row_data: EventRowData, span_index: int, metadata: Dictionary)
## A button on a tool sheet's Include bar was pressed (Run now / Reload / Output / Enable
## plugin). The viewport never runs anything itself - it says which button, and the dock acts.
signal editor_tool_action_requested(kind: String)

## A chip on the bar of a sheet that is part of the RUNNING editor was pressed (Enabled /
## Reload / Output / plugin.cfg / Edit anyway). Kept apart from the tool bar's signal above because
## the two Reloads mean different things and must never be routed to the same handler.
signal this_editor_action_requested(kind: String)

## A control on one of the sheet's HEAD bands was used - the name band's rename, the extends
## band's "change…", the icon swatch, the `@tool` switch, the autoload band's Project Settings link,
## the "attach to a node" prompt, the "+ add" row. The viewport only names the band; the dock owns
## every dialog and every undoable write.
signal sheet_head_action_requested(action: String)
## A mark on a GROUP head was clicked: "enabled" (the switch) or "toggleable" (the ring
## before it). The viewport only names the mark; the group is the sheet's, so the dock writes it.
signal group_action_requested(action: String, group: EventGroup)
## The "Use hp" beside an unknown-variable note: one click renames every use of the
## misspelled name on that event to the one the sheet actually declares.
signal variable_note_fix_requested(note_row: EventRowData)
signal drag_status_requested(message: String, is_error: bool)
## An edit gesture (a drag, a double-click) landed on a function body that is locked. The dock says why
## - or, for a shipped pack file, asks once whether to edit it anyway - and the gesture is not performed.
signal locked_body_gesture(function_name: String)
signal variable_edit_requested(row_data: EventRowData, metadata: Dictionary)
## A click on a variable's Inspector mark: open the Variable window on the look list.
signal variable_look_requested(row_data: EventRowData)
## The code echo beside a variable row was activated: open the code panel at the line it is.
signal code_echo_activated(row_data: EventRowData)
## Emitted when a comment needs the dialog editor (multiline comment rows and action-cell
## comments; single-line comment rows keep fast inline editing).
signal comment_edit_requested(comment_row: Resource)

## Emitted when a group header is activated (double-click / slow-click / Enter); the dock opens a
## popup to edit the group's name + optional description instead of an inline title field.
signal group_edit_requested(group: EventGroup)
## Emitted when a pick-filter row is double-clicked (event + index into pick_filters).
signal pick_filter_edit_requested(event_row: Resource, pick_index: int)
## Emitted when a "With node X:" scope chip is double-clicked (the scoped event row).
signal with_node_edit_requested(event_row: Resource)
## Emitted when an enum row is double-clicked.
signal enum_edit_requested(enum_row: Resource)
signal custom_block_edit_requested(block_row: Resource)
## Emitted when a signal row is double-clicked.
signal signal_edit_requested(signal_row: Resource)
signal function_edit_requested(event_function: Resource)
## A function's NAME was double-clicked: its description is edited in a small window beside the row,
## opened at `at` (a screen position).
signal function_description_requested(event_function: Resource, at: Vector2)
## A published verb's header was CLICKED: the row carries the Function block (ƒ, name,
## inputs) and everything else the verb is - kind, category, description, what it gives back, the
## line it inserts - answers in the ACE properties popup this asks the dock to open.
signal verb_properties_requested(event_function: Resource)
## The flags chip on an Add child row was clicked: the ticks it was written with travel in the
## payload, and the dock opens them as the tick dialog and writes the answer back.
signal hierarchy_flags_requested(payload: Dictionary)
## "+ Add field" at the foot of an open data class was clicked: the row and the clicked span's
## metadata (which carries the class's raw row) travel, and the dock opens its Add Field dialog.
signal data_class_add_field_requested(row_data: EventRowData, metadata: Dictionary)
## A door in a comment was clicked - a noun the project's own indexes could prove. The payload is the
## door itself ({kind, target, text}); the dock owns where each kind leads, because arriving is
## navigation and the viewport never navigates.
signal comment_door_requested(door: Dictionary)
## Emitted when a match action cell is double-clicked.
signal match_edit_requested(match_row: Resource)

## The arm a double-click landed on, set just before match_edit_requested fires so the Match window
## can put that arm's pattern in front. Read once with take_match_arm and then cleared.
var match_arm_picked: Resource = null


func take_match_arm() -> Resource:
	var arm: Resource = match_arm_picked
	match_arm_picked = null
	return arm
## Emitted on Ctrl+/ - the dock toggles the selected rows' enabled state (undoable).
signal row_disable_toggle_requested()
## Emitted on Alt+Up/Down - the dock moves the selected row (direction -1 = up).
signal row_move_requested(direction: int)
# Delete / Backspace on the focused viewport. Emitted so the dock removes the selected rows / ACEs.
# Handled in _gui_input (not only the dock's _unhandled_key_input) so it wins Godot's input ordering
# and can never fall through to the editor's Scene-tree "delete node" shortcut.
signal delete_requested()
## Emitted on Ctrl+F - the dock shows the find bar.
signal find_requested()
## Emitted on F3 / Shift+F3 - the dock steps through find matches.
signal find_step_requested(direction: int)
## The sheet was zoomed (Ctrl+wheel, Ctrl+= / Ctrl+-, Ctrl+0, or the status-bar pill). The dock
## carries the new factor to every other open view, the pill and the remembered preference, because
## zoom belongs to the LAYOUT and not to one view.
signal zoom_changed(factor: float)
## Emitted when the user finishes dragging the conditions/actions lane divider.
signal lane_ratio_changed(ratio: float)
## An object-column resize finished (lane is "condition" or "action"; width 0 restores flow).
## The dock persists it onto the sheet's editor style, like the lane ratio.
signal object_column_width_changed(lane: String, width: int)
## Emitted when a footer "Add event…" row is clicked. owner_resource is the EventGroup the
## event should be appended into, or the EventSheetResource for the sheet-end footer.
signal add_event_requested(owner_resource: Resource)
## The "+ Add..." door at the right of an event or a block's foot was pressed: the row it belongs to, the
## block it closes (null for an event) and where the pointer is.
signal add_menu_requested(row_data: EventRowData, owner_resource: Resource, screen_position: Vector2)
## Emitted when a GDScript block is double-clicked for editing. in_flow is true for blocks
## living inside an event's actions (statements), false for class-level tree blocks.
signal raw_code_edit_requested(raw_row: Resource, in_flow: bool)
## Emitted when a "Data class" block field's name / type / default value is double-clicked. The dock opens
## a one-field inline editor; committing re-emits the class from its model (parse_data_class -> mutate the
## field at field_index -> emit_data_class) into raw_row.code through the undo funnel. field_index is the
## field's index in the parsed model's body array; part is "name", "type" or "default".
signal data_class_field_edit_requested(raw_row: Resource, field_index: int, part: String, current_text: String)
## The rows were built again (a sheet set, an edit, a fold, a rescan). The status bar's sheet counts
## listen, so the number of events and of rows the Doctor has a word about follow the sheet.
signal rows_rebuilt

## The dialogs, the Manual's reference and the public API, loaded by path the first hover or drop
## that asks them anything - naming any of those classes here would compile it, and all it names,
## with the canvas on the first sheet open.
const SceneSheetMarks := preload("res://addons/eventforge/importer/scene_sheet_marks.gd")
const ReadingDoors := preload("res://addons/eventsheet/editor/interaction/reading_doors.gd")
const FunctionLocks := preload("res://addons/eventsheet/editor/interaction/function_locks.gd")
## What only an edit or a copy asks for, read by path at that moment.
const FORMAT_BAR_PATH := "res://addons/eventsheet/editor/bbcode_selection_bar.gd"
const TEXT_LISTING_PATH := "res://addons/eventsheet/editor/dock/text_listing.gd"
## The hover card behind a word of the head bar, read by path the first time a pointer rests on one.
const HEAD_CARD_PATH := "res://addons/eventsheet/editor/interaction/sheet_head_card.gd"

# The DEFAULT density's numbers. Every layout read goes through row_height_floor() /
# indent_width() / event_block_gap() below, which ask the sheet's own theme; these two are the
# fallback that answer names, and what a caller with no theme in hand (a measurement harness, a
# figure) gets.
const ROW_HEIGHT := EventSheetPalette.ROW_HEIGHT
## How many rows above a hovered block are read to learn whether a triple-quoted text is open there.
const LONG_TEXT_LOOKBACK := 400
const INDENT_WIDTH := EventSheetPalette.INDENT_WIDTH
const FONT_SIZE := EventSheetPalette.FONT_SIZE
# The `not` badge carries no colour of its own: the builder fills badge_bg / badge_fg from the live
# theme (the condition lane's badge pair and the event style's invert marker), so a preset dresses it
# like every other badge in the lane. The reading style's OR pair now dresses the "or" DIVIDER the
# renderer rules between two OR'd conditions - there is no OR badge any more.
const BADGE_NEGATED_METADATA := {
	"lane": "condition",
	"hoverable": false,
	"badge": true
}
const BADGE_TRIGGER_METADATA := {
	"lane": "condition",
	"hoverable": false,
	"badge": true,
	"badge_bg": EventSheetPalette.COLOR_TRIGGER_ARROW_BG,
	"badge_fg": EventSheetPalette.COLOR_TRIGGER_ARROW_FG
}
const BADGE_EXTRA_WIDTH := 12.0
const CHIP_EXTRA_WIDTH := 16.0
const CHIP_GAP := 8.0
const ACE_DRAG_KINDS := ["trigger", "condition", "action"]
# Sheet zoom runs 50% to 200% in the six steps the status-bar pill offers; the levels and the
# remembered value live on the palette, beside row density, because the zoom belongs to the LAYOUT
# (every open sheet at once) and not to any one view.
const MIN_ZOOM_FACTOR := EventSheetPalette.MIN_SHEET_ZOOM
const MAX_ZOOM_FACTOR := EventSheetPalette.MAX_SHEET_ZOOM
const DROP_ZONE_INSIDE_TOP := 0.33
const DROP_ZONE_INSIDE_BOTTOM := 0.67
const DROP_ZONE_AFTER_THRESHOLD := 0.5
const MIN_BOX_SELECT_DISTANCE := 1.0
const MIN_BOX_SELECT_DISTANCE_SQ := MIN_BOX_SELECT_DISTANCE * MIN_BOX_SELECT_DISTANCE
const COMMENT_DEFAULT_LINE_INDEX := 1
const MIN_SPAN_WIDTH := 10.0
## Comment text wraps to the row width and the row grows vertically so the whole note is
## readable (no more single-line clipping off the right edge). This is the narrowest the
## wrap column is ever allowed to get, so a very deep indent / narrow panel still wraps
## sanely instead of collapsing to one glyph per line.
const MIN_COMMENT_WRAP_WIDTH := 80.0
## Sheets with at most this many rows build all event spans up front (matching the
## original non-virtualized behavior exactly). Larger sheets keep spans lazy - built
## on demand during layout/hit/selection - so they load fast regardless of size.
##
## 100, not 1500: the limit sat 8 rows above the biggest shipped pack, so the lazy path never ran in
## the field and every shipped sheet paid for the sentence reading of ALL its rows on every rebuild
## (3.7 - 5.4 s of the 1,492-row pathfinding pack's rebuild) although only a screenful is ever seen.
## Heights come from a line count that is pinned equal to the built spans' count, and every
## consumer that needs a row's words (layout, hit-test, selection, search, fold, copy) builds that
## row's spans on the way in.
const EAGER_SPAN_LIMIT := 100

var _renderer: EventSheetRowRenderer = EventSheetRowRenderer.new()
var _layout_cache: EventSheetRowLayoutCache = EventSheetRowLayoutCache.new()
var _selection_helper: EventSheetViewportSelectionHelper = EventSheetViewportSelectionHelper.new()
var _hit_test_helper: EventSheetViewportHitTestHelper = EventSheetViewportHitTestHelper.new()
var _drag_preview_helper: EventSheetViewportDragPreviewHelper = EventSheetViewportDragPreviewHelper.new()
## What the sheet looks like while something is carried: the ghost, the gap, the fold, the slide.
var _drag_motion: EventSheetViewportDragMotion = EventSheetViewportDragMotion.new()
var _drag_motion_was_moving: bool = false
## The row and cell the press that may become a drag landed on: {"row_index", "span_index"}.
var _drag_press_hit: Dictionary = {}
## A click on a row of a selection of several, held until the button comes up: a drag carries the
## whole selection, and only a click that never lifted narrows it to the one row. {} when none.
var _pending_click_select: Dictionary = {}
## A plain press on a state of the state row, waiting for the button to come up without a drag:
## {row_index, row, metadata}. Empty otherwise.
var _pending_state_pick: Dictionary = {}
# The ROW-BUILDER layer: owns "model → SemanticSpans" construction (span assembly, per-ACE
# descriptors, non-event row builders). See interaction/viewport_row_builder.gd. The methods
# below keep one-line delegates so internal STAY callers and tests reach it by the original names.
var _row_builder: EventSheetViewportRowBuilder = EventSheetViewportRowBuilder.new()
## Builds the words of the rows not yet drawn while the editor is idle (see viewport_word_filler.gd).
var _word_filler: RefCounted = preload("res://addons/eventsheet/editor/interaction/viewport_word_filler.gd").new()
var _folding: EventSheetViewportFolding = EventSheetViewportFolding.new()
var _layout_builder: EventSheetViewportLayoutBuilder = EventSheetViewportLayoutBuilder.new()
var _drag: EventSheetViewportDragInteractions = EventSheetViewportDragInteractions.new()
var _input_handlers: EventSheetViewportInputHandlers = EventSheetViewportInputHandlers.new()  # mouse/key handling behind _gui_input (interaction/viewport_input.gd)  # box selection + row/ACE drag gestures (interaction/viewport_drag.gd)  # per-row geometry pass (interaction/viewport_layout_builder.gd)  # fold gestures + region fold persistence (interaction/viewport_folding.gd)
var _ace_registry: EventSheetACERegistry = EventSheetACERegistry.new()
var _sheet: EventSheetResource = null
var _editor_style: EventSheetEditorStyle = EventSheetEditorStyle.new()
var _root_rows: Array[EventRowData] = []
var _flat_rows: Array[Dictionary] = []
var _selected_row_index: int = -1
var _selected_span_index: int = -1
var _selected_row_uids: Dictionary = {}
var _selected_span_indices: Dictionary = {}
## Rows that landed in `_selected_row_uids` purely because a span of theirs was Ctrl-toggled
## on (not via a whole-row select). Tracks selection provenance so that toggling the last span
## of such a row back off also releases the row from the row-selection set - otherwise the row
## stays phantom-selected (highlighted, drag/delete/edit-eligible) after the user deselects it.
var _span_only_row_uids: Dictionary = {}
var _hovered_row_index: int = -1
var _hovered_span_index: int = -1
## {row index: [span indices]} - every use of the local variable under the cursor, in its scope.
var _hover_match_spans: Dictionary = {}
## Bumped by every row rebuild. The hover answer is a function of (row, span, these rows), so this is
## what lets a repeat of the same hover be recognised as already answered - see _set_hover_state.
var _rows_revision: int = 0
## How many row builds this view has ever done. Unlike _rows_revision it is never restored from a
## kept reading, so it answers "was anything built?" across a tab switch - see row_builds().
var _row_builds: int = 0
## The engine frame the canvas was last drawn in, so a frame asks for one draw, not two.
var _last_draw_frame: int = -1
## Retained row paint (see _retained_paint_active): the item under the rows, one item per visible row
## by flat index, the recycled ones, the indices placed this frame, and what the base layer draws.
var _base_item: EventSheetRetainedPaintItem = null
var _row_items: Dictionary = {}
var _row_item_pool: Array = []
var _row_items_placed: Dictionary = {}
var _base_paint: Dictionary = {}
var _retained_paint_on: bool = false
var _retained_record_checks: int = 0
var _retained_records_requested: int = 0
## Bumped whenever the flat row list is replaced or reseated (a rebuild, a kept reading adopted). Never
## restored from a kept reading, so two readings can never share a number: it is what keys the two
## whole-sheet answers a draw reuses below.
var _flat_generation: int = 0
## The margin brackets for the flat rows as they stand: {key, strokes}. Worked out once per
## (rows, layout, width, look) instead of once per frame - a walk of EVERY row, 9 - 10 ms of a 40 ms
## draw on the 1,500-row pathfinding pack.
var _bracket_memo: Dictionary = {}
## The variable-folder runs for the flat rows as they stand: {key, runs}. Two walks of every row per
## frame before, 3 ms each.
var _group_run_memo: Dictionary = {}
## How many times each memo was recomputed, for the test that holds the memo to one per change.
var _bracket_computes: int = 0
var _group_run_computes: int = 0
## The (row, span, revision) the current _hover_match_spans was computed for.
var _hover_match_key: Vector3i = Vector3i(-1, -1, -1)
var _hover_is_drag_zone: bool = false  # pointer over an event's empty lane band (the move-cursor grab zone)
## The head bar's hover card (sheet_head_card.gd), built on the first hover of a word that has one.
var _head_card: Control = null
## Whether a sheet that lives only in memory still opens on the head bar, named "Untitled" and with no
## file doors. The editor's own sheet views set it; a figure in the Manual or a theme preview, which
## shows rows rather than a file, does not.
var heads_unsaved_sheets: bool = false
var _editing_row_index: int = -1
var _editing_span_index: int = -1
var _editing_buffer: String = ""
var _editing_caret: int = 0
# Inline text selection (Shift+arrows / Ctrl+A while editing): -1 = none, else the
# selection spans anchor..caret. Comment rows get the floating BBCode format bar on it.
var _editing_select_anchor: int = -1
## What an inline editor has to say before it is committed - "renames 6 uses in 2 sheets · Enter
## to apply · Esc". Muted, drawn beside the field, claiming no layout: it is a hint, not a cell.
## Settled ONCE when the edit begins (the count is of the OLD name, which does not change as the new
## one is typed) and cleared with the edit.
var _editing_note: String = ""
var _inline_format_bar: Control = null
var _drag_row_index: int = -1
var _drag_row_indices: Array[int] = []
var _drag_target_index: int = -1
var _drag_target_mode: String = "before"
# Where a comment row dragged onto an event's action column would join its actions, as the lane slot
# _resolve_lane_drop_target answers ({ace_index, insert_mode}); read by the drop line while the drag is live.
var _drag_comment_action_slot: Dictionary = {}
var _drag_row_copy_mode: bool = false
var _drag_ace_entries: Array = []
var _drag_ace_target_row_index: int = -1
var _drag_ace_target_lane: String = ""
var _drag_ace_target_ace_index: int = -1
var _drag_ace_insert_mode: String = "append"
var _drag_ace_copy_mode: bool = false
var _drag_ace_drop_valid: bool = true
var _drag_feedback_text: String = ""
var _drag_feedback_is_error: bool = false
## The function a held drag would drop into while its body is locked, "" otherwise.
var _drag_locked_function: String = ""
var _last_scroll: int = -1
var _last_scroll_size: Vector2 = Vector2.ZERO
var _fold_state: Dictionary = {}
# Which function bodies of an opened .gd are locked (see function_locks.gd). Editor state, remembered
# in the project's editor metadata keyed by the file's path - NEVER written to the .gd - so it survives
# the undo funnel's resource replacement and closing the editor, and never touches the byte round trip.
# `locked`: functions the user locked by hand. `unlocked`: functions unlocked one by one inside a shipped
# pack file. `file`: the whole shipped pack file unlocked ("Edit it anyway"). An authored sheet ignores
# all of it: its verb bodies are editable already.
var _function_locks: Dictionary = FunctionLocks.empty_state()
## The file `_function_locks` was read for.
var _function_locks_key: String = ""
var _debug_rows: Dictionary = {}
var _breakpoint_rows: Dictionary = {}
# Session bookmarks (navigation aid; not persisted): row_uid -> true. Ctrl+M / F4.
var _bookmark_rows: Dictionary = {}
var _row_disabled_state: Dictionary = {}
# Multi-view: panes over the same sheet share the three dictionaries above through this
# state object (adopted by reference). Null until a second view asks for it.
var _shared_state: EventSheetViewState = null
# Companion panes (split view) are read/navigate-only: inline editing is disabled and the
# dock connects no edit signals to them. Selection, scroll, zoom, folds all work.
var companion_mode: bool = false
## FIGURE MODE: this viewport is a read-only documentation illustration, not an editing
## surface. Set through set_figure_mode() - never assigned directly, because turning it on
## also has to reconfigure focus, mouse filter and processing (see that method).
var figure_mode: bool = false
## The narrowest the canvas sits at. A host narrower than a sheet reads well in raises it, and its
## scroll container scrolls sideways across the rest.
var canvas_width_floor: float = CANVAS_WIDTH_FLOOR
## The width a figure MEASURES at before it knows its own. Deliberately SMALL: the object-name
## column is a fraction of its lane, so a measurement taken at a wide probe demands a wide column,
## which demands a wider figure. Settling upward from a narrow start finds the smallest width at
## which the rows fit; settling downward from a wide one finds the widest, which is not the answer.
const FIGURE_PROBE_WIDTH := 240.0
## How many measure-and-relayout passes a figure gets before it accepts the width it has. The
## measurement depends on the width it is taken at, so one pass under-reports.
const FIGURE_SETTLE_PASSES := 6
## The logical width a figure lays its rows out at. Starts at the probe width and settles on
## content_width() (or the host's override) the first time the canvas is sized.
var _figure_logical_width: float = FIGURE_PROBE_WIDTH
## An explicit width a figure host imposes instead of the measured content width; <= 0 = measure.
var _figure_width_override: float = -1.0
## A ceiling on the measured width: content wider than its host wraps inside the host instead of
## overflowing it, exactly as it would in the reader's own sheet at that width. <= 0 = no ceiling.
var _figure_max_width: float = -1.0
## Cached content_width(), invalidated whenever the rows are rebuilt. The measurement reads the
## current logical width (object columns scale with the lane), so caching it also stops the
## width and the measurement chasing each other frame to frame.
var _figure_content_width: float = -1.0
var _focused_lane: String = "condition"
var _selection_anchor_index: int = -1
## The row_uid of the ONE branch row of a pair a plain click picked, or "". The pair is one statement
## and every edit addresses it as one, but a branch is an event of its own in the margin, so a click on
## it marks just that row; any other selection gesture (a range, a toggle, a click elsewhere) drops it.
var _branch_focus_uid: String = ""
var _external_span_edit_handler_enabled: bool = false
var _zoom_factor: float = 1.0
## Reading Mode (the Simple Mode pill's lens): comment rows in an event body render as italic
## captions, so a beginner reads the author's INTENT line before the mechanics under it. View
## state only - nothing about the rows changes, and programmers who never toggle the pill
## never see it.
var reading_mode: bool = false
var _layout_style_signature: String = ""
var _dragging_lane_divider: bool = false
## True while a boundary drag begun inside an event (fold_workspace_bands) is in hand, so the motion
## and the release that follow belong to the drag rather than to the rows under the pointer.
var _event_boundary_drag: bool = false
# The full-sheet DIVIDER GUIDE (the event-sheet cue): the logical X of the column boundary under the
# pointer, or the one being dragged. Negative = none. A per-row divider only ever paints inside its own
# row band, so a boundary reads as a broken, dashed hint and the object-column boundary has no resting
# line at all - this draws ONE continuous line through the whole sheet instead, faint while hovering
# (so a grabbable boundary is discoverable) and solid while dragging (so the landing spot is exact).
var _divider_guide_x: float = -1.0
var _divider_guide_dragging: bool = false
# Event-sheet object-column resize: dragging the gap between an object name and its display text
# sets the lane's fixed object-column width ("condition"/"action"; "" = not dragging). The
# anchor is where the column starts (span x + icon advance) so width = cursor x - anchor.
var _dragging_object_column_lane: String = ""
var _object_column_drag_anchor_x: float = 0.0
const LANE_DIVIDER_GRAB_TOLERANCE := 5.0
## The air above the first row when the workspace bands are folded away, in logical pixels: the
## design's canvas padding between the toolbar and the class head.
const FOLDED_CANVAS_TOP_PADDING := 8.0
## Event-sheet-style trailing "Add event…" footer rows (sheet-end and per-group). On by default;
## settable so headless tests can assert raw row counts/indices without the affordance
## shifting them, and so the dock can offer a "hide add-event rows" declutter option.
var show_add_event_footers: bool = true
## Object/module icons before names (rows + group folders). Toggleable (View menu) for users
## who prefer a text-only sheet; span builds read it, so flipping it rebuilds via set_sheet.
var show_object_icons: bool = true
## The humanized-names lens: "_coyote_timer" reads "coyote timer", an @export knob reads with
## its Inspector capitalisation, and the raw name stays on hover. Tri-state on purpose: -1 AUTO
## (the default) reads every name exactly as the file writes it, on a sheet being read as much as on
## one being authored - a second spelling of one identifier blurs which line a row is. 0/1 are the
## user's explicit View-menu choice, which persists and then applies everywhere. Span builds read
## this, so flipping it rebuilds via set_sheet, exactly like show_object_icons.
var humanize_names_override: int = -1
## The familiar-words glossary: the few Godot nouns other event-sheet editors have a different
## word for read in that word (scene -> layout, pause -> time scale 0, CanvasLayer -> layer), with
## the Godot word still one hover away. OFF by default and never automatic: unlike the humanized-names lens,
## this one teaches a SECOND vocabulary rather than respelling the user's own names, so it is only
## ever on because somebody asked for it in View ▾. Span builds read it, so flipping it rebuilds via
## set_sheet, exactly like show_object_icons.
var familiar_words: bool = false
## Whether the "From <parent>" group of a kind of a project class is folded to its one bar. It starts
## folded, as the class board draws it: what a kind inherits is one bar until somebody opens it.
var inherited_folded: bool = true
## The Patterns lens: an event that a reading recognised as a known code pattern (a Cooldown,
## an Object pool, a Wait sequence) is named on its number's hover card and in the help strip -
## never as a chip inside the row - and the row's hover says what the evidence for that claim was.
## ON by default, because naming the pattern is the teaching moment and a beginner is exactly who
## needs it; View ▾ turns it off so a doubter can read the plain statement sentences underneath and
## compare. Span builds read it, so flipping it rebuilds via set_sheet.
var patterns_lens: bool = true
## The words naming what a drag carries, for a drag that has no motion drawn (EventSheetViewportDragMotion
## carries the real row once the press has lifted).
var _drag_ghost_label: String = ""
var _drag_pointer_position: Vector2 = Vector2.ZERO
## Vertical gap inserted before an event/group that starts a new sibling block (indent <=
## previous), so sub-events read as tightly grouped under their parent. The DEFAULT density's
## number - the live one is the theme's, read through event_block_gap().
const EVENT_BLOCK_GAP := float(EventSheetPalette.EVENT_BLOCK_GAP)
var _box_select_active: bool = false
var _box_select_additive: bool = false
var _box_select_start: Vector2 = Vector2.ZERO
var _box_select_current: Vector2 = Vector2.ZERO


func _init() -> void:
	_configure_viewport()
	_row_builder.init(self)
	_folding.init(self)
	_layout_builder.init(self)
	_drag.init(self)
	_drag_motion.init(self)
	_input_handlers.init(self)
	_row_metrics_helper.init(self)
	_word_filler.init(self)
	_group_breadcrumb.init(self)
	_corner_links.init(self)
	_live_values_helper.init(self)
	_tooltip_helper.init(self)
	_empty_state_helper.init(self)


func _ready() -> void:
	_configure_viewport()
	# The window the canvas scrolls in can narrow while the canvas itself stays at its floor, and the rows
	# are laid out to what the window shows: that is a layout change the canvas's own resize never reports.
	var host: ScrollContainer = _get_scroll_container()
	if host != null and not host.resized.is_connected(_on_scroll_window_resized):
		host.resized.connect(_on_scroll_window_resized)
	# A figure has no scroll container to poll and no firing intensity to decay, so the
	# per-frame poll would be pure cost. _ready runs AFTER set_figure_mode in every host that
	# builds the figure before adding it, which is why the flag is honored here and not only
	# in the setter - an unconditional set_process(true) silently re-enabled it.
	set_process(not figure_mode)
	_refresh_rows()


func _on_scroll_window_resized() -> void:
	if figure_mode or _row_metrics_helper.is_empty():
		return
	# Above its floor the canvas follows the window and reports its own resize, which does this work once.
	if size.x > CANVAS_WIDTH_FLOOR * maxf(_zoom_factor, 0.001) + 0.5:
		return
	if absf(_get_logical_canvas_width() - _row_metrics_helper.metrics_width()) > 0.5:
		_row_metrics_helper.rebuild()
		_layout_cache.clear()
		_update_canvas_min_size()
		queue_redraw()


func _process(_delta: float) -> void:
	if not _fired_intensity.is_empty():
		_decay_firing(_delta)
	# A gap opening, a fold folding, Esc's slide home: one frame of it per frame, and one more when
	# it stops, so the last frame drawn is the rest position.
	if _drag_motion.active:
		var moving: bool = _drag_motion.advance()
		if slide_needs_redraw(moving, _drag_motion_was_moving):
			queue_redraw()
		_drag_motion_was_moving = moving
	elif _drag_motion_was_moving:
		_drag_motion_was_moving = false
		queue_redraw()
	var scroll_value: int = _get_scroll_offset()
	if scroll_value != _last_scroll:
		_last_scroll = scroll_value
		queue_redraw()
	var scroll: ScrollContainer = _get_scroll_container()
	if scroll != null and scroll.size != _last_scroll_size:
		_last_scroll_size = scroll.size
		_update_canvas_min_size()
		queue_redraw()


## Whether a slide frame still owes a redraw. The slide is a function of the clock, so a draw that
## already ran in this frame (the pointer move that drove the drag queues one) shows the slide as it
## stands: a second full draw in the same frame is the same picture twice. The frame the slide stops
## is never skipped - the last picture drawn must be the rest position, and the draw before it was
## taken while the slide was still moving.
func slide_needs_redraw(moving: bool, was_moving: bool) -> bool:
	if not moving:
		return was_moving
	return _last_draw_frame != Engine.get_process_frames()


## The shared per-sheet view state (created on demand around this view's dictionaries).
func get_shared_state() -> EventSheetViewState:
	if _shared_state == null:
		_shared_state = EventSheetViewState.new()
		_shared_state.breakpoint_rows = _breakpoint_rows
		_shared_state.bookmark_rows = _bookmark_rows
		_shared_state.row_disabled_state = _row_disabled_state
	return _shared_state


## Adopts another view's shared state: the dictionaries are taken BY REFERENCE, so a
## breakpoint toggled in any pane is instantly true in all of them.
func adopt_shared_state(state: EventSheetViewState) -> void:
	if state == null:
		return
	_shared_state = state
	_breakpoint_rows = state.breakpoint_rows
	_bookmark_rows = state.bookmark_rows
	_row_disabled_state = state.row_disabled_state


## True when this view is being READ rather than authored - the Simple pill's Reading lens, OR a
## read-only preview, which is what a .gd opens as. A preview is a reading surface by definition, so
## it wears the lens without the user asking and without the Simple pill being able to clear it.
func is_reading_mode() -> bool:
	return reading_mode or (_sheet != null and _sheet.read_only)


func set_reading_mode(enabled: bool) -> void:
	if reading_mode == enabled:
		return
	reading_mode = enabled
	_refresh_rows()
	queue_redraw()


## Whether the humanized-names lens is running for this view right now: only when the View menu
## turned it on. AUTO (-1, the default) shows the identifiers as written on every surface.
func humanize_names_enabled() -> bool:
	return humanize_names_override == 1


## Whether this view reads the few renamed nouns in their familiar words. Plain on/off: there is
## no reading surface where a second vocabulary is the honest default, so nothing resolves it for the
## user the way the humanized-names lens does.
func familiar_words_enabled() -> bool:
	return familiar_words


## Whether this view names the patterns its readings claimed. The claims are made either way
## (the Doctor, the coverage chip and the Manual read them); this is only whether the sheet SAYS so.
func patterns_lens_enabled() -> bool:
	return patterns_lens


func set_sheet(sheet: EventSheetResource) -> void:
	# The tune-me marks belong to the rows of the sheet that was on screen. A pane handed a DIFFERENT
	# sheet - a tab switched, a file opened in this pane - drops them, or a row of the new sheet that
	# happens to share an event uid with a marked one draws dashes it never earned. Only on a real
	# change: the same sheet re-seated after an edit is the same reading, still being read.
	if sheet != _sheet:
		clear_tunable_events()
		close_head_card()
	_sheet = sheet
	_folding.load_persisted_region_folds()
	_folding.load_persisted_collapse_level()
	_load_function_locks()
	_editor_style = _resolve_editor_style(sheet)
	_update_layout_style_signature(_get_font_size())
	_refresh_rows()
	# The remembered collapse level is re-applied ONCE per file, right after its rows first
	# exist. Re-applying it on every set_sheet would undo every fold the user opened by hand
	# the moment anything else re-seated the same sheet.
	if persisted_collapse_level > 0 and _applied_collapse_sheet != sheet:
		_applied_collapse_sheet = sheet
		_folding.apply_collapse_level(persisted_collapse_level)


## How many times this view has BUILT its rows, over its whole life. Monotonic and never reset -
## it is the receipt that a switch back to an unchanged sheet built nothing, which no other
## counter can give: _rows_revision is a cache key that travels with a kept reading, so it moves
## backwards when one is handed back.
func row_builds() -> int:
	return _row_builds


## How many times the margin brackets and the variable-folder runs were worked out, in that order.
## A draw that changed nothing leaves both alone.
func group_memo_computes() -> Vector2i:
	return Vector2i(_bracket_computes, _group_run_computes)


## Everything this view holds ABOUT the sheet on screen, as one dictionary its host can put away
## and hand back later: the built rows, their layout and metrics, the selection, the folds, the
## scroll and the style the lanes are split by. A host that keeps one per open tab pays for a
## reading once instead of once per glance.
##
## The ROWS in it are the live ones, not copies - they were built from the sheet named in the
## state, and adopt_view_state refuses every other sheet, so a kept reading can never be seated
## over rows it was not built from. The LISTS that hold them are copies, and the layout cache is
## handed over outright (the view takes a fresh one), because a row build empties both in place -
## share either and the next sheet to be read would empty the reading this one just put away.
func capture_view_state() -> Dictionary:
	var handed_over: EventSheetRowLayoutCache = _layout_cache
	_layout_cache = EventSheetRowLayoutCache.new()
	return {
		"sheet": _sheet,
		"root_rows": _root_rows.duplicate(),
		"flat_rows": _flat_rows.duplicate(),
		"layout_cache": handed_over,
		"metrics": _row_metrics_helper.capture(),
		"rows_revision": _rows_revision,
		"layout_style_signature": _layout_style_signature,
		"editor_style": _editor_style,
		"applied_collapse_sheet": _applied_collapse_sheet,
		"selected_row_index": _selected_row_index,
		"selected_span_index": _selected_span_index,
		"selected_row_uids": _selected_row_uids.duplicate(),
		"selected_span_indices": _selected_span_indices.duplicate(),
		"span_only_row_uids": _span_only_row_uids.duplicate(),
		"selection_anchor_index": _selection_anchor_index,
		"focused_lane": _focused_lane,
		"fold_state": _fold_state.duplicate(),
		"tunable_uids": _tunable_uids.duplicate(),
		"display_by_model": _display_by_model.duplicate(),
		"branch_growth": _branch_growth,
		"scroll_vertical": get_scroll_offset(),
		"scroll_horizontal": get_horizontal_scroll()
	}


## Seats a sheet back into this view from a state capture_view_state() made, building nothing.
## False (and nothing touched) when the state is empty or was captured from another sheet - the
## caller then falls back to set_sheet, which is the reading path.
##
## The pointer is deliberately NOT restored: the hover under a kept reading belongs to wherever
## the mouse is now, not to where it was when the tab was left.
func adopt_view_state(sheet: EventSheetResource, state: Dictionary) -> bool:
	if sheet == null or state.is_empty() or state.get("sheet") != sheet:
		return false
	var kept_rows: Variant = state.get("root_rows")
	var kept_flat: Variant = state.get("flat_rows")
	var kept_cache: EventSheetRowLayoutCache = state.get("layout_cache") as EventSheetRowLayoutCache
	if not (kept_rows is Array) or not (kept_flat is Array) or kept_cache == null:
		return false
	_sheet = sheet
	_root_rows = kept_rows
	_flat_rows = kept_flat
	_flat_generation += 1
	_layout_cache = kept_cache
	_row_metrics_helper.adopt(state.get("metrics", {}))
	var kept_style: EventSheetEditorStyle = state.get("editor_style") as EventSheetEditorStyle
	if kept_style != null:
		_editor_style = kept_style
	_applied_collapse_sheet = state.get("applied_collapse_sheet") as EventSheetResource
	_rows_revision = int(state.get("rows_revision", _rows_revision))
	_word_filler.restart()
	_layout_style_signature = str(state.get("layout_style_signature", _layout_style_signature))
	_selected_row_index = int(state.get("selected_row_index", -1))
	_selected_span_index = int(state.get("selected_span_index", -1))
	_selected_row_uids = (state.get("selected_row_uids", {}) as Dictionary).duplicate()
	_selected_span_indices = (state.get("selected_span_indices", {}) as Dictionary).duplicate()
	_span_only_row_uids = (state.get("span_only_row_uids", {}) as Dictionary).duplicate()
	_selection_anchor_index = int(state.get("selection_anchor_index", -1))
	_focused_lane = str(state.get("focused_lane", _focused_lane))
	_fold_state = (state.get("fold_state", {}) as Dictionary).duplicate()
	_load_function_locks()
	_tunable_uids = (state.get("tunable_uids", {}) as Dictionary).duplicate()
	# The branch numbering belongs to the sheet these rows were read from, not the last one built.
	_display_by_model = (state.get("display_by_model", {}) as Dictionary).duplicate()
	_branch_growth = int(state.get("branch_growth", 0))
	_branch_focus_uid = ""
	# Answers keyed to the rows that were on screen a moment ago, which these are not.
	_param_cursor = {}
	_hover_match_spans = {}
	_hover_match_key = Vector3i(-1, -1, -1)
	_hovered_row_index = -1
	_selection_helper.apply_hover_state(_flat_rows, -1)
	_hovered_span_index = -1
	_hover_is_drag_zone = false
	_update_canvas_min_size()
	# The canvas is the size of these rows again first, so the scroll container has somewhere to
	# scroll TO - set before it, the offset is clamped against the previous sheet's height.
	var scroll: ScrollContainer = _get_scroll_container()
	if scroll != null:
		scroll.scroll_vertical = int(state.get("scroll_vertical", 0))
		scroll.scroll_horizontal = int(state.get("scroll_horizontal", 0))
	queue_redraw()
	return true


## True when the open sheet is a script opened from a .gd - an editable one, or a preview its first edit
## unlocks - which is where function bodies can be locked. Not a sheet a merge left blocked, and not a
## read-only view of anything else (a scene's, a workbench's).
func function_locks_apply() -> bool:
	if _sheet == null or _sheet.external_source_path.strip_edges().is_empty():
		return false
	if not _sheet.read_only:
		return true
	return _sheet.external_source_path.get_extension().to_lower() == "gd" and not _sheet.blocked_by_conflict()


## True when the file this view shows is a shipped behaviour pack file (a script in a folder the
## shipped-pack list names): its function bodies stay locked until the user unlocks the file.
func is_shipped_pack_sheet() -> bool:
	return _sheet != null and FunctionLocks.is_shipped_pack_file(str(_sheet.external_source_path))


## True when the whole shipped pack file was unlocked with "Edit it anyway".
func is_pack_file_unlocked() -> bool:
	return bool(_function_locks.get("file", false))


## Whether a function's body edits like any event. A script the user wrote has no lock at all; a
## function the user locked by hand is locked; a shipped pack's function is locked until its file (or
## that one function) was unlocked.
func is_function_body_unlocked(function_name: String) -> bool:
	var key: String = function_name.strip_edges()
	if (_function_locks["locked"] as Dictionary).has(key):
		return false
	if is_shipped_pack_sheet():
		return is_pack_file_unlocked() or (_function_locks["unlocked"] as Dictionary).has(key)
	return true


## True when the user locked this function by hand (the grey a locked body wears, and the refusal that
## names the menu item, are for these; a shipped pack's lock says something else).
func is_function_locked_by_hand(function_name: String) -> bool:
	return (_function_locks["locked"] as Dictionary).has(function_name.strip_edges())


## The right-click item: locks an editable function, unlocks a locked one. Remembered for the project;
## the .gd is untouched, so the flip alone never dirties the sheet - only a later edit of the body does.
func toggle_function_body_lock(function_name: String) -> void:
	var key: String = function_name.strip_edges()
	if key.is_empty():
		return
	var locked: Dictionary = _function_locks["locked"]
	var unlocked: Dictionary = _function_locks["unlocked"]
	if is_function_body_unlocked(key):
		if is_shipped_pack_sheet() and not is_pack_file_unlocked():
			unlocked.erase(key)
		else:
			locked[key] = true
	else:
		locked.erase(key)
		if is_shipped_pack_sheet() and not is_pack_file_unlocked():
			unlocked[key] = true
	_save_function_locks()
	_refresh_rows()


## The function whose LOCKED body this row belongs to, or "" when the row is not in one. The head of a
## function draws its own actions, so a click there counts only when it lands on one of them (the
## name and the parameters are the function's signature, not its body); a row inside a locked body is
## inert and counts wherever it is hit.
func locked_function_for_row(row_data: EventRowData, span_metadata: Dictionary = {}) -> String:
	if row_data == null or not function_locks_apply():
		return ""
	var function_row: EventFunction = row_data.source_resource as EventFunction
	if function_row != null:
		var kind: String = str(span_metadata.get("kind", ""))
		if not ["trigger", "condition", "action"].has(kind) or _row_builder._function_body_editable(function_row):
			return ""
		return function_row.function_name
	if row_data.in_verb_body and row_data.source_resource == null and row_data.verb_function != null \
			and not _row_builder._function_body_editable(row_data.verb_function):
		return row_data.verb_function.function_name
	return ""


## The sentence a refused edit on a locked function says: why it did not happen, and the way out.
func locked_body_message(function_name: String) -> String:
	if is_shipped_pack_sheet() and not is_function_locked_by_hand(function_name):
		return EventSheetL10n.translate("%s is a shipped behaviour: adding a newer version of the pack replaces this file and your edits.") \
			% str(_sheet.external_source_path).get_file()
	return EventSheetL10n.translate("This function is locked - right-click it and choose Unlock this function")


## "Edit it anyway": unlocks every function of the shipped pack file this view shows, and remembers it.
## A function the user locked by hand stays locked.
func unlock_pack_file() -> void:
	_function_locks["file"] = true
	_save_function_locks()
	_refresh_rows()


func _load_function_locks() -> void:
	# The same file again (the undo funnel re-seats its sheet) keeps what this view already holds: every
	# change is written through to the metadata as it is made, so there is nothing newer to read.
	var key: String = _folding.sheet_persist_key()
	if key == _function_locks_key and not key.is_empty():
		return
	_function_locks_key = key
	_function_locks = FunctionLocks.load_state(key)


func _save_function_locks() -> void:
	FunctionLocks.save_state(_folding.sheet_persist_key(), _function_locks)


# ── Region fold persistence (editor state, NEVER the sheet's bytes) ────────────────────────────
# Folds are editor state, so they live in per-project editor metadata keyed by the
# sheet's path and the region's stable "label#occurrence" key - a fold survives
# closing and reopening the project without the .gd changing by a single byte.
# Guarded to the editor: headless runs (tests) seed persisted_region_folds directly.

## stable region key ("label#n") -> true, seeding fold defaults at pairing time.
## Session fold state (_fold_state, row-uid keyed) always wins over this layer.
var persisted_region_folds: Dictionary = {}


## How deep this file was last read at ("expanded to level N"); 0 = fully expanded, the
## default. A LEVEL rather than a list of rows because row uids embed live instance ids and
## therefore name nothing at all in the next session, while a depth means the same thing
## every time the file is opened.
var persisted_collapse_level: int = 0
## The sheet the remembered level has already been applied to, so reopening the file applies
## it once instead of re-collapsing rows the user has since opened by hand.
var _applied_collapse_sheet: EventSheetResource = null


## Collapse every row that holds other rows (Ctrl+Shift+[).
func collapse_all() -> void:
	_folding.set_all_folds(true)


## Expand every row (Ctrl+Shift+]).
func expand_all() -> void:
	_folding.set_all_folds(false)


## Expand down to `level` and collapse everything at or below it (View > Expand To Level).
func expand_to_level(level: int) -> void:
	_folding.expand_to_level(level)


## The muted one-line summary a collapsed row wears after its own text; "" for any row that
## is not collapsed. Called by the renderer through this control.
func collapsed_row_summary(row_data: EventRowData) -> String:
	return _folding.collapsed_summary(row_data)


func region_fold_snapshot() -> Dictionary:
	return _folding.region_fold_snapshot()


## Builds the rows again from the sheet exactly as it stands. For an answer that arrives AFTER the
## view was built and changes what a row or a head band SAYS while changing nothing about the sheet:
## a project-wide count that finishes a few frames later is the case this exists for.
func rebuild_rows() -> void:
	_refresh_rows()
	queue_redraw()


## The project's first read of its scenes landed after the rows were built without it: they are built again,
## but only when something in them was actually built without an answer.
func rebuild_after_scene_read() -> void:
	if EventSheetSceneConnections.take_withheld():
		rebuild_rows()


## The names on the rows come from the scenes that run the sheet's script: built again when one was saved.
func rebuild_if_scenes_changed() -> void:
	if _row_builder.node_names_stale():
		rebuild_rows()


## The project index finished counting, so the answers the rows were built without have landed. A
## function head's card is written again in place; the rows are built again only when a band about a
## scene was laid out while that half was still counting.
func refresh_after_shared_count() -> void:
	if EventSheetProjectShareIndex.take_scene_waits():
		rebuild_rows()
		return
	_row_builder.refresh_function_cards(_root_rows)
	queue_redraw()


func set_ace_registry(ace_registry: EventSheetACERegistry) -> void:
	if ace_registry == null:
		_ace_registry = EventSheetACERegistry.new()
	else:
		_ace_registry = ace_registry
	_row_builder._ace_icon_cache.clear()  # icons derive from definitions; a new registry invalidates them
	_refresh_rows()


func get_ace_registry() -> EventSheetACERegistry:
	return _ace_registry


func set_debug_overlay_states(states: Dictionary) -> void:
	# Clearing an overlay that is already clear changes no row, and rebuilding for it would throw
	# away a kept reading for nothing - which is what every tab switch used to do on its way in.
	if _debug_rows.is_empty() and states.is_empty():
		return
	_debug_rows = states.duplicate(true)
	_refresh_rows()


func get_total_row_count() -> int:
	return _flat_rows.size()


## The row uids one history step touched, washed while the pointer rests on that step in the
## History panel. Display-only: nothing here changes a row, a resource or a byte.
func set_row_highlight(uids: PackedStringArray) -> void:
	_row_highlight.clear()
	for uid: String in uids:
		_row_highlight[uid] = true
	queue_redraw()


func clear_row_highlight() -> void:
	if _row_highlight.is_empty():
		return
	_row_highlight.clear()
	queue_redraw()


## The geometry the minimap column draws from. It paints the SAME rows the canvas holds, so
## it reads them here instead of duplicating the flattened list (get_flat_rows deep-copies, which a
## per-frame column must never do). Index-checked, so a stale column cannot crash a rebuild.
func get_row_data(index: int) -> EventRowData:
	return _row_at(index)


func get_row_top(index: int) -> float:
	return _row_metrics_helper.row_top(index)


func get_row_height(index: int) -> float:
	return _row_metrics_helper.row_height(index)


## The height of the window onto the sheet (the scroll container's, not the canvas's), and where
## that window currently sits. The minimap draws one as a box over the other and drags it.
func get_visible_height() -> float:
	return _get_viewport_height()


## The width of that same window onto the sheet. The corner links pin themselves to its edges, so a
## canvas wider than the window (a zoomed-in sheet) still puts them where the reader can see them.
func get_visible_width() -> float:
	return _get_scroll_width()


## The width of the window onto the sheet that a row can actually be read in: the scrolling window
## less the vertical scrollbar when one is showing, in the sheet's own (unzoomed) pixels. The canvas is
## never narrower than its 640 px floor, so in a narrow dock this is the smaller of the two and the
## one row that pins its words to the reader's edge (the sheet's head bar) lays out to it.
func get_visible_content_width() -> float:
	var scroll: ScrollContainer = _get_scroll_container()
	var bar: float = 0.0
	if scroll != null:
		var vertical: VScrollBar = scroll.get_v_scroll_bar()
		if vertical != null and vertical.visible:
			bar = vertical.size.x
	return maxf(_get_scroll_width() - bar, 1.0) / maxf(_zoom_factor, 0.001)


func get_scroll_offset() -> int:
	return _get_scroll_offset()


func set_scroll_offset(value: int) -> void:
	var scroll: ScrollContainer = _get_scroll_container()
	if scroll != null:
		scroll.scroll_vertical = value


## Returns the x of the condition/action lane divider for a canvas of the given logical
## width. Shared by row layout and the pinned column header so they stay aligned.
func get_lane_divider_x(width: float) -> float:
	var event_style: EventSheetEventStyle = _get_event_style()
	var content_left: float = EventSheetPalette.GUTTER_WIDTH
	var content_width: float = max(width - content_left, 120.0)
	return content_left + max(
		float(event_style.minimum_conditions_lane_width),
		floor(content_width * event_style.condition_lane_ratio)
	)


## The narrowest a NESTED event's conditions lane may be squeezed to by its own steps.
const NESTED_LANE_FLOOR := 150.0


## The divider x one ROW uses: the sheet's one divider, unless this event is nested so deep that its
## condition lane (the divider minus the steps it has taken right) would be narrower than the floor -
## only then does its own divider, and so its actions, move right. Every other depth shares the one x.
func row_lane_divider_x(width: float, indent: int) -> float:
	var divider_x: float = get_lane_divider_x(width)
	return maxf(divider_x, event_lane_origin_x(indent) + NESTED_LANE_FLOOR)


## The x an event's lane (its condition cell) begins at for a nesting depth: past the margin and the
## lines of its ancestors, one step in for every level - the board's 52 px for a top-level event, 70
## for its sub-events - in a look that nests by lines, and the classic row-type advance elsewhere.
func event_lane_origin_x(indent: int) -> float:
	var event_style: EventSheetEventStyle = _get_event_style()
	if event_style != null and event_style.sub_event_strips:
		return EventSheetRowRenderer.nested_block_left_for(maxi(indent, 0), event_style.sub_event_indent)
	return EventSheetPalette.ROW_HORIZONTAL_PADDING + EventSheetPalette.GUTTER_WIDTH \
		+ float(maxi(indent, 0) * indent_width()) + 18.0


## Logical (unzoomed) width of the sheet canvas.
func get_canvas_logical_width() -> float:
	return _get_logical_canvas_width()


## Current horizontal scroll offset of the hosting scroll container.
func get_horizontal_scroll() -> int:
	var scroll: ScrollContainer = _get_scroll_container()
	return scroll.scroll_horizontal if scroll != null else 0


## Active event style tokens (for surfaces outside the renderer, e.g. the column header).
func get_event_style() -> EventSheetEventStyle:
	return _get_event_style()


func get_selected_row_index() -> int:
	return _selected_row_index


func get_flat_rows() -> Array[Dictionary]:
	return _flat_rows.duplicate(true)


## Every built row of the sheet with its spans ready, folded subtrees included - the source the
## plain-text listing (Copy as text / Save as text) reads, because a listing of half a sheet
## would be a listing of nothing. Not a copy: the live rows, so nobody may mutate them.
func get_row_tree() -> Array[EventRowData]:
	for row_data: EventRowData in _root_rows:
		_ensure_spans_deep(row_data)
	return _root_rows


## The built rows standing for `resources`, in sheet order, each with its whole subtree - what
## "copy the selection as text" copies. Returns {"rows": Array[EventRowData], "indent": int}: the
## shallowest indent found, so the listing starts flush left wherever the selection sat.
func rows_for_resources(resources: Array) -> Dictionary:
	var found: Array[EventRowData] = []
	var shallowest: int = 0
	var first: bool = true
	# The live roots, not get_row_tree(): that builds the words of EVERY row of the sheet (seconds on a
	# long one) to answer which rows stand for a selection. A caller that reads the found rows' words
	# asks for exactly those through ensure_words_in.
	for row_data: EventRowData in _root_rows:
		_collect_rows_for_resources(row_data, resources, found)
	for row_data: EventRowData in found:
		if first or row_data.indent < shallowest:
			shallowest = row_data.indent
			first = false
	return {"rows": found, "indent": shallowest}


## Gives the rows about to be drawn the heights their words need. A row past the first screenful was
## measured from its line count before its words existed, and a cell that wraps (or the add lines a
## resting row hides) makes the real height another; drawn into the guessed one, the words spilled
## into the row below. Measured again here, the rows below move, and the window is asked again since
## more or fewer rows may now fit. Returns the window to draw.
func _settle_rows_in_view(visible_range: Vector2i) -> Vector2i:
	for _pass: int in range(4):
		var settled: Dictionary = _row_metrics_helper.settle_built_rows(visible_range.x, visible_range.y)
		if not bool(settled.get("changed", false)):
			return visible_range
		_layout_cache.clear()
		_update_canvas_min_size.call_deferred()
		visible_range = get_visible_row_range()
	return visible_range


## Every row measured again with its words built, for a caller that is about to read the whole canvas
## (the sheet as one picture) rather than a screenful. The view stays on the rows it was showing: what
## the rows above the scroll position gained or lost is scrolled by.
func settle_all_row_heights() -> void:
	if _flat_rows.is_empty():
		return
	var zoom: float = max(_zoom_factor, 0.001)
	var scroll: ScrollContainer = _get_scroll_container()
	var anchor: float = float(scroll.scroll_vertical) / zoom if scroll != null else -1.0
	var settled: Dictionary = _row_metrics_helper.settle_built_rows(0, _flat_rows.size() - 1, anchor)
	if not bool(settled.get("changed", false)):
		return
	_layout_cache.clear()
	_update_canvas_min_size()
	if scroll != null:
		scroll.scroll_vertical += int(round(float(settled.get("shift_above", 0.0)) * zoom))
	queue_redraw()


## Builds the words of these rows and everything under them, for a window or an export that reads a
## row's text without ever laying it out (the bookmarks list, the sheet as text, a copy as text, an
## error's address). Rows past the first screenful keep their words unbuilt until something asks.
func ensure_words_in(rows: Array) -> void:
	for entry: Variant in rows:
		var row_data: EventRowData = entry.get("row") if entry is Dictionary else entry as EventRowData
		if row_data == null:
			continue
		_row_builder._ensure_event_spans(row_data)
		ensure_words_in(row_data.children)


func _collect_rows_for_resources(row_data: EventRowData, resources: Array, into: Array[EventRowData]) -> void:
	if row_data.source_resource != null and resources.has(row_data.source_resource):
		into.append(row_data)
		return  # its subtree travels with it
	for child: EventRowData in row_data.children:
		_collect_rows_for_resources(child, resources, into)


func _ensure_spans_deep(row_data: EventRowData) -> void:
	_row_builder._ensure_event_spans(row_data)
	for child: EventRowData in row_data.children:
		_ensure_spans_deep(child)


func get_selected_row_data() -> EventRowData:
	return _row_at(_selected_row_index)


func get_selected_span() -> EventSheetSemanticSpan:
	var row_data: EventRowData = get_selected_row_data()
	if row_data == null:
		return null
	if _selected_span_index < 0 or _selected_span_index >= row_data.spans.size():
		return null
	return row_data.spans[_selected_span_index]


func get_selected_context() -> Dictionary:
	var row_data: EventRowData = get_selected_row_data()
	var span: EventSheetSemanticSpan = get_selected_span()
	return {
		"row_index": _selected_row_index,
		"span_index": _selected_span_index,
		"row_data": row_data,
		"source_resource": row_data.source_resource if row_data != null else null,
		"span": span,
		"span_metadata": span.metadata if span != null and span.metadata is Dictionary else {}
	}


## The ACE resource backing the selected span (condition/trigger/action), or null -
## drives the Inspector's per-row "Selected ACE" section.
func get_selected_ace_resource() -> Resource:
	var context: Dictionary = get_selected_context()
	var metadata: Dictionary = context.get("span_metadata", {})
	var row_resource: Resource = context.get("source_resource", null)
	if not (row_resource is EventRow):
		return null
	match str(metadata.get("kind", "")):
		"condition":
			return _resolve_ace_resource(row_resource, "condition", int(metadata.get("ace_index", -1)))
		"action":
			var action_resource: Resource = _resolve_ace_resource(row_resource, "action", int(metadata.get("ace_index", -1)))
			return action_resource if action_resource is ACEAction else null
		"trigger":
			return (row_resource as EventRow).trigger
	return null


func get_selected_rows() -> Array[EventRowData]:
	var rows: Array[EventRowData] = []
	for index in _get_selected_row_indices():
		var row_data: EventRowData = _row_at(index)
		if row_data != null:
			rows.append(row_data)
	return rows


func get_selected_ace_entries() -> Array:
	var entries: Array = []
	for index in range(_flat_rows.size()):
		var row_data: EventRowData = _row_at(index)
		if row_data == null:
			continue
		var row_uid: String = row_data.row_uid
		var selected_indices: Array = _selected_span_indices.get(row_uid, []).duplicate()
		selected_indices.sort()
		for span_index in selected_indices:
			if span_index < 0 or span_index >= row_data.spans.size():
				continue
			var span: EventSheetSemanticSpan = row_data.spans[span_index]
			if span == null or not (span.metadata is Dictionary):
				continue
			var metadata: Dictionary = span.metadata as Dictionary
			var kind: String = str(metadata.get("kind", ""))
			var ace_index: int = int(metadata.get("ace_index", -1))
			if not ACE_DRAG_KINDS.has(kind) or ace_index < 0:
				continue
			entries.append(_build_ace_drag_entry(row_data, kind, ace_index))
	return entries


func get_selected_span_targets() -> Array:
	var targets: Array = []
	for index in range(_flat_rows.size()):
		var row_data: EventRowData = _row_at(index)
		if row_data == null:
			continue
		var row_uid: String = row_data.row_uid
		var selected_indices: Array = _selected_span_indices.get(row_uid, []).duplicate()
		selected_indices.sort()
		for span_index in selected_indices:
			if span_index < 0 or span_index >= row_data.spans.size():
				continue
			var span: EventSheetSemanticSpan = row_data.spans[span_index]
			if span == null or not (span.metadata is Dictionary):
				continue
			var metadata: Dictionary = span.metadata as Dictionary
			var kind: String = str(metadata.get("kind", ""))
			if not ["trigger", "condition", "action"].has(kind):
				continue
			targets.append({
				"row_uid": row_uid,
				"kind": kind,
				"ace_index": int(metadata.get("ace_index", -1)),
				"source_resource": row_data.source_resource
			})
	return targets


func get_editor_state_snapshot() -> Dictionary:
	return {
		"focused_lane": _focused_lane,
		"selection_anchor_index": _selection_anchor_index,
		"breakpoint_row_count": _breakpoint_rows.size(),
		"disabled_row_count": _row_disabled_state.size(),
		"selected_row_count": _selected_row_uids.size(),
		"selected_span_count": _get_selected_span_count(),
		"zoom_factor": _zoom_factor
	}


func get_editor_style() -> EventSheetEditorStyle:
	return _editor_style


## The editor base colour this viewport draws its sheet for instead of the running editor's (the Theme Editor's
## preview of the other side); clear asks the running editor.
var editor_base_override: Color = Color(0.0, 0.0, 0.0, 0.0)


func _resolve_editor_style(sheet: EventSheetResource) -> EventSheetEditorStyle:
	# A chosen theme comes back as saved (one that asks to follow the editor, the Editor Native
	# starter, is painted from a copy moved onto the running editor's base colour). A sheet with no
	# theme of its own wears Editor Native; outside the editor, the bare bundled style, keeping tests
	# deterministic.
	var chosen: EventSheetEditorStyle = null
	if sheet != null and sheet.editor_style is EventSheetEditorStyle:
		chosen = sheet.editor_style as EventSheetEditorStyle
	var base: Color = editor_base_override if editor_base_override.a > 0.0 else EventSheetEditorThemeDeriver.running_editor_base()
	return EventSheetEditorThemeDeriver.sheet_look(chosen, base)


func _get_event_style() -> EventSheetEventStyle:
	if _editor_style == null:
		_editor_style = EventSheetEditorStyle.new()
	return _editor_style.get_event_style()


## ── The density seams ─────────────────────────────────────────────────────────────────────────
## The three distances the LAYOUT is built from, each asked of the sheet's own theme rather than
## of a plugin constant. Every measure, hit-test and painter comes through these, so a project that
## states its own density cannot end up with the rows one size and the gaps another.


## How tall an event row is before its text asks for more.
func row_height_floor() -> float:
	var event_style: EventSheetEventStyle = _get_event_style()
	return float(event_style.minimum_row_height) if event_style != null else float(ROW_HEIGHT)


## How far one nesting level indents a sub-event.
func indent_width() -> int:
	var event_style: EventSheetEventStyle = _get_event_style()
	return event_style.sub_event_indent if event_style != null else INDENT_WIDTH


## The gap opened before an event or group that starts a new sibling block.
func event_block_gap() -> float:
	var event_style: EventSheetEventStyle = _get_event_style()
	return float(event_style.event_block_gap) if event_style != null else EVENT_BLOCK_GAP


## The marks that say what a row IS - chips, badges, tempo, guides, stripes, the refusal bubble.
## Reached the same way the event style is, so a row builder never has to know where a theme lives.
func _get_reading_style() -> EventSheetReadingStyle:
	if _editor_style == null:
		_editor_style = EventSheetEditorStyle.new()
	return _editor_style.get_reading_style()


func _get_chrome_style() -> EventSheetChromeStyle:
	if _editor_style == null:
		_editor_style = EventSheetEditorStyle.new()
	return _editor_style.get_chrome_style()


## Active chrome tokens (for surfaces outside the renderer, e.g. the minimap column).
func get_chrome_style() -> EventSheetChromeStyle:
	return _get_chrome_style()


func _get_condition_style() -> EventSheetElementStyle:
	if _editor_style == null:
		_editor_style = EventSheetEditorStyle.new()
	return _editor_style.get_condition_style()


func _get_action_style() -> EventSheetElementStyle:
	if _editor_style == null:
		_editor_style = EventSheetEditorStyle.new()
	return _editor_style.get_action_style()


func _has_event_rows() -> bool:
	for entry in _flat_rows:
		var row_data: EventRowData = entry.get("row")
		if row_data != null and row_data.row_type == EventRowData.RowType.EVENT:
			return true
	return false


## The drawable width of a lane in logical pixels. Used to BOUND the object column, so a themed or
## dragged column can never grow wider than the lane it lives in. Every consumer of
## object_column_width_for goes through this, so draw, measure, hit-test and the drag boundary keep
## agreeing about where the column ends even as the window resizes.
##
## `indent` is the depth of the row asking. A nested row's conditions lane starts one step further
## right per level and ends at that row's own divider (the sheet's, until the row is nested past the
## floor), and its actions lane starts at that divider - so each depth bounds its name column by the
## lane it actually has.
func lane_width_for(lane: String, indent: int = 0) -> float:
	var width: float = _get_logical_canvas_width()
	var divider_x: float = row_lane_divider_x(width, indent)
	var event_style: EventSheetEventStyle = _get_event_style()
	if lane == "action":
		return maxf(width - divider_x - float(event_style.action_lane_padding), 1.0)
	# What the column and the text actually SHARE - the lane minus its fixed lead-in (row padding,
	# gutter, the row-type advance, the badge column and its gap). Measured against the whole lane
	# instead, a 420px canvas still handed the column a share of room the text never had: the lead-in
	# alone consumes most of the 160px minimum lane before the column starts.
	var lead_in: float = (
		event_lane_origin_x(indent)
		+ float(event_style.condition_badge_column_width)
		+ EventSheetPalette.SPAN_GAP
	)
	return maxf(divider_x - lead_in, 1.0)


## The widest object name of `lane` in the rows built so far, in pixels: the object column grows to hold it.
func object_label_floor(lane: String) -> float:
	return float(load("res://addons/eventsheet/editor/interaction/object_label_floor.gd").floors_for(self).get(lane, 0.0))


## True when a logical x sits over the draggable conditions/actions lane divider. Asked by the
## COLUMN HEADER only: down the sheet the divider is a line, not a handle, so a press five pixels
## from it selects the event it landed in instead of starting a resize the reader never asked for.
func _is_near_lane_divider(local_x: float) -> bool:
	if not _has_event_rows():
		return false
	return absf(local_x - get_lane_divider_x(_get_logical_canvas_width())) <= LANE_DIVIDER_GRAB_TOLERANCE


## Live-resizes the conditions/actions split from a logical X (during a divider drag).
## The object-column boundary under the cursor, if any: {"lane": "condition"/"action",
## "anchor_x": float} or {} when not near one. The boundary of a span with a fixed column
## sits at anchor + column width; a flow-mode span's boundary sits right after its label,
## so grabbing THERE is how a fixed column is first created. Tolerance matches the lane
## divider's grab feel.
func object_column_boundary_hit(local_position: Vector2) -> Dictionary:
	var hit: Dictionary = _hit_test(local_position)
	var row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
	var span_index: int = int(hit.get("span_index", -1))
	if row_data == null or span_index < 0 or span_index >= row_data.spans.size():
		return {}
	var boundary: Dictionary = _object_column_boundary_of(row_data.spans[span_index])
	if boundary.is_empty():
		return {}
	if absf(local_position.x - float(boundary.get("boundary_x", -1.0))) > LANE_DIVIDER_GRAB_TOLERANCE:
		return {}
	return boundary


## WHERE ONE SPAN'S OBJECT COLUMN ENDS: its anchor (where the column starts being drawn) and its
## boundary (where it ends), or {} for a span that has no object label to column at all. The one
## computation behind both readings of that edge - the point the column header's grabber sits on,
## and the point a drag is measured from - so the grabber can never sit somewhere the drag would
## not have started.
func _object_column_boundary_of(span: EventSheetSemanticSpan) -> Dictionary:
	if span == null or not (span.metadata is Dictionary):
		return {}
	var metadata: Dictionary = span.metadata as Dictionary
	var lane: String = str(metadata.get("lane", ""))
	if lane != "condition" and lane != "action":
		return {}
	if str(metadata.get("object_label", "")).is_empty():
		return {}
	var font: Font = _get_font()
	var font_size: int = _get_font_size()
	var anchor_x: float = span.rect.position.x
	# The renderer starts chip spans at rect.x + padding_x - mirror it or the resize
	# grab zone sits ~8px left of the drawn column boundary.
	if bool(metadata.get("chip", false)):
		anchor_x += float(metadata.get("padding_x", 0.0))
	if metadata.get("object_icon") is Texture2D:
		anchor_x += EventSheetRowRenderer.object_icon_advance(_get_event_style())
	var boundary_x: float = anchor_x
	var column_width: float = EventSheetRowRenderer.object_column_width_for(_get_event_style(), lane, lane_width_for(lane, int(metadata.get("row_indent", 0))), object_label_floor(lane))
	# The layout stamps the aligned per-span column (shared separator x); grab where it is
	# actually drawn, not where the raw style width would put it.
	var aligned_column: Variant = metadata.get("object_column_px")
	if column_width > 0.0 and aligned_column is float and is_equal_approx(float(metadata.get("object_column_base", -1.0)), column_width):
		column_width = aligned_column
	if column_width > 0.0:
		boundary_x += column_width
	else:
		boundary_x += font.get_string_size(str(metadata.get("object_label", "")) + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, _span_draw_font_size(span, font_size)).x
	# boundary_x rides along so the hover guide can draw ON the boundary rather than under the cursor.
	return {"kind": "object_column", "lane": lane, "anchor_x": anchor_x, "boundary_x": boundary_x}


## The object-column boundary of a LANE, read off the first event row that carries an object label
## in it. The header's grabber needs one x for the whole sheet, and the first labelled row is the
## honest one to take it from: it is the row the column's alignment is measured against, and a drag
## sets a WIDTH from the anchor, so deeper-indented rows follow it exactly. {} on a sheet with no
## such row - and the header then draws no grabber, because there is no column to drag.
func object_column_boundary_for_lane(lane: String) -> Dictionary:
	if lane != "condition" and lane != "action":
		return {}
	var width: float = _get_logical_canvas_width()
	var font: Font = _get_font()
	var font_size: int = _get_font_size()
	for index in range(_flat_rows.size()):
		var row_data: EventRowData = _row_at(index)
		if row_data == null or row_data.row_type != EventRowData.RowType.EVENT:
			continue
		_layout_builder.get_or_build_row_layout(index, width, font, font_size)
		for span: EventSheetSemanticSpan in row_data.spans:
			var boundary: Dictionary = _object_column_boundary_of(span)
			if not boundary.is_empty() and str(boundary.get("lane", "")) == lane:
				return boundary
	return {}


## WHAT THE COLUMN HEADER'S GRABBERS ARE OVER, at a logical x. The band at the top of the sheet
## that already names the two lanes ("Conditions | Actions") is where both boundaries are dragged
## from. {} when the x is over neither of them.
##   {"kind": "lane_divider", "boundary_x": float}
##   {"kind": "object_column", "lane": ..., "anchor_x": float, "boundary_x": float}
func column_header_grab_at(local_x: float) -> Dictionary:
	if _is_near_lane_divider(local_x):
		return {"kind": "lane_divider", "boundary_x": get_lane_divider_x(_get_logical_canvas_width())}
	for lane: String in ["condition", "action"]:
		var boundary: Dictionary = object_column_boundary_for_lane(lane)
		if boundary.is_empty():
			continue
		if absf(local_x - float(boundary.get("boundary_x", -1.0))) <= LANE_DIVIDER_GRAB_TOLERANCE:
			return boundary
	return {}


## Starts the drag the header's grabber was pressed on. The drag STATE stays here, on the canvas
## that has to relayout under it, so the band above only has to say where the press landed.
func begin_column_header_drag(grab: Dictionary) -> bool:
	var kind: String = str(grab.get("kind", ""))
	if kind == "lane_divider":
		_dragging_lane_divider = true
		set_divider_guide(float(grab.get("boundary_x", -1.0)), true)
		return true
	if kind == "object_column":
		_dragging_object_column_lane = str(grab.get("lane", ""))
		_object_column_drag_anchor_x = float(grab.get("anchor_x", 0.0))
		set_divider_guide(float(grab.get("boundary_x", -1.0)), true)
		return true
	return false


## The live half of that drag: whichever boundary is in hand follows the logical x.
func drag_column_header_to(local_x: float) -> bool:
	if _dragging_lane_divider:
		_set_lane_ratio_from_x(local_x)
		return true
	if not _dragging_object_column_lane.is_empty():
		_set_object_column_width_from_x(local_x)
		return true
	return false


## Finishes whichever boundary drag is in hand and announces it, so the dock persists the new split
## onto the sheet's own style exactly as it always did. False when nothing was being dragged.
func end_column_header_drag() -> bool:
	if _dragging_lane_divider:
		_dragging_lane_divider = false
		# The guide is a DRAG cue - drop it on release, so letting go never leaves a stray line.
		clear_divider_guide()
		lane_ratio_changed.emit(_get_event_style().condition_lane_ratio)
		return true
	if not _dragging_object_column_lane.is_empty():
		var resized_lane: String = _dragging_object_column_lane
		_dragging_object_column_lane = ""
		clear_divider_guide()
		var event_style: EventSheetEventStyle = _get_event_style()
		var resized_width: int = (
			event_style.condition_object_column_width
			if resized_lane == "condition"
			else event_style.action_object_column_width
		)
		object_column_width_changed.emit(resized_lane, resized_width)
		return true
	return false


## WHAT A PRESS INSIDE AN EVENT WOULD DRAG, at a logical position: the lane split from the divider
## between the event's lanes, or a fixed object column from the hairline after its object names.
## There is no band above the sheet to grab them from - the two sides are told apart by their colour
## and their kind labels - so the line on any event IS the handle, in every theme. The same answer
## shapes column_header_grab_at gives. {} off an event, in a figure, and for a column that flows
## after its names (that edge sits on the words, where a press selects).
func event_boundary_grab_at(local_position: Vector2) -> Dictionary:
	if figure_mode:
		return {}
	var row_data: EventRowData = _row_at(_row_metrics_helper.row_index_at_y(local_position.y))
	if row_data == null or row_data.row_type != EventRowData.RowType.EVENT:
		return {}
	# The line this ROW draws is the handle: an event nested past the floor draws its divider further
	# right than the sheet's, and a press at the sheet's x is then inside its conditions, not on a line.
	var row_divider_x: float = row_lane_divider_x(_get_logical_canvas_width(), row_data.indent)
	if absf(local_position.x - row_divider_x) <= LANE_DIVIDER_GRAB_TOLERANCE:
		return {"kind": "lane_divider", "boundary_x": row_divider_x}
	var boundary: Dictionary = object_column_boundary_hit(local_position)
	if boundary.is_empty():
		return {}
	var lane: String = str(boundary.get("lane", ""))
	if EventSheetRowRenderer.object_column_width_for(_get_event_style(), lane, lane_width_for(lane, row_data.indent)) <= 0.0:
		return {}
	return boundary


## A left press or release that starts or finishes a boundary drag inside an event. True when it
## did, so the row under the press is neither selected nor dragged.
func _handle_event_boundary_press(mouse_button: InputEventMouseButton) -> bool:
	if not mouse_button.pressed:
		if not _event_boundary_drag:
			return false
		_event_boundary_drag = false
		end_column_header_drag()
		return true
	var grab: Dictionary = event_boundary_grab_at(_to_logical_position(mouse_button.position))
	if grab.is_empty() or not begin_column_header_drag(grab):
		return false
	_event_boundary_drag = true
	return true


## The resize cursor over a boundary an event can be dragged by, so the line says it is a handle
## before the button goes down; anything else gives the arrow back only if this put the resize
## cursor up.
func _show_event_boundary_cursor(control_position: Vector2) -> void:
	if not event_boundary_grab_at(_to_logical_position(control_position)).is_empty():
		mouse_default_cursor_shape = Control.CURSOR_HSIZE
	elif mouse_default_cursor_shape == Control.CURSOR_HSIZE:
		mouse_default_cursor_shape = Control.CURSOR_ARROW


## Back to the split the theme was authored with. The drag is a gesture on an event's divider, so
## the way back to the default cannot live only in that gesture: this is what the View menu calls,
## and it announces the new ratio the way a finished drag does.
func reset_lane_split() -> void:
	var default_ratio: float = EventSheetEventStyle.new().condition_lane_ratio
	_get_event_style().condition_lane_ratio = default_ratio
	_update_layout_style_signature(_get_font_size())
	# Cells wrap to their lane, so moving the split changes row heights, not just span rects.
	_row_metrics_helper.rebuild()
	_layout_cache.clear()
	_update_canvas_min_size()
	queue_redraw()
	lane_ratio_changed.emit(default_ratio)


## Live object-column resize during the drag: width follows the cursor (clamped so the label
## never vanishes and the column never eats the lane). Same invalidation as the lane ratio -
## geometry changed, spans did not.
func _set_object_column_width_from_x(local_x: float) -> void:
	if _dragging_object_column_lane.is_empty():
		return
	var width: int = int(clampf(local_x - _object_column_drag_anchor_x, 24.0, 480.0))
	var event_style: EventSheetEventStyle = _get_event_style()
	if _dragging_object_column_lane == "condition":
		event_style.condition_object_column_width = width
	else:
		event_style.action_object_column_width = width
	# On the CLAMPED boundary, not the cursor, so the guide stops where the column stops.
	set_divider_guide(_object_column_drag_anchor_x + float(width), true)
	_update_layout_style_signature(_get_font_size())
	# Cell text wraps to the lane, so moving a lane boundary can change row HEIGHTS, not
	# just span rects - rebuild metrics live or rows clip until the next full rebuild.
	_row_metrics_helper.rebuild()
	_layout_cache.clear()
	_update_canvas_min_size()
	queue_redraw()


func _set_lane_ratio_from_x(local_x: float) -> void:
	var content_left: float = EventSheetPalette.GUTTER_WIDTH
	var content_width: float = max(_get_logical_canvas_width() - content_left, 120.0)
	_get_event_style().condition_lane_ratio = clampf((local_x - content_left) / content_width, 0.2, 0.8)
	# The guide follows the CLAMPED divider, not the raw cursor, so it stops where the lane actually
	# stops instead of sliding on past the 20%/80% limit.
	set_divider_guide(get_lane_divider_x(_get_logical_canvas_width()), true)
	_update_layout_style_signature(_get_font_size())
	# Condition/action cells wrap to their lane, so dragging the divider changes row
	# heights too - rebuild metrics live so the canvas grows/shrinks under the cursor.
	_row_metrics_helper.rebuild()
	_layout_cache.clear()
	_update_canvas_min_size()
	queue_redraw()


## Positions the full-sheet divider guide. `dragging` paints it solid (a commitment to where the
## boundary lands); otherwise it is the faint hover cue that the boundary can be grabbed at all.
## Redraws only on an actual change, so plain mouse motion never thrashes the canvas.
func set_divider_guide(guide_x: float, dragging: bool) -> void:
	if is_equal_approx(_divider_guide_x, guide_x) and _divider_guide_dragging == dragging:
		return
	_divider_guide_x = guide_x
	_divider_guide_dragging = dragging
	queue_redraw()


func clear_divider_guide() -> void:
	set_divider_guide(-1.0, false)


## Swaps the active editor style and repaints without rebuilding the row list (cheap). Used
## when the dock promotes a default-themed sheet to a concrete style after a divider drag.
func apply_editor_style(style: EventSheetEditorStyle) -> void:
	if style == null:
		return
	style.ensure_defaults()
	_editor_style = style
	_update_layout_style_signature(_get_font_size())
	_layout_cache.clear()
	queue_redraw()


func _get_event_line_height(base_font_size: int = FONT_SIZE) -> float:
	var event_style: EventSheetEventStyle = _get_event_style()
	var condition_height: float = _get_condition_style().resolve_line_height(base_font_size, event_style.minimum_row_height)
	var action_height: float = _get_action_style().resolve_line_height(base_font_size, event_style.minimum_row_height)
	# The outer floor scales with density like the per-lane floors inside resolve_line_height do -
	# an unscaled floor here would swallow Compact entirely on default-sized fonts.
	return max(float(event_style.minimum_row_height) * EventSheetPalette.row_density(), max(condition_height, action_height))


func _build_element_style_metadata(style: EventSheetElementStyle) -> Dictionary:
	if style == null:
		return {}
	return {
		"text_color": style.text_color,
		"chip_bg": style.chip_background_color,
		"chip_border": style.chip_border_color,
		"chip_hover_bg": style.chip_hover_color,
		"font_size_delta": style.font_size_delta,
		"padding_x": style.horizontal_padding,
		"padding_y": style.vertical_padding,
		"gap_after": style.gap_after,
		"corner_radius": style.corner_radius,
		"badge_bg": style.badge_background_color,
		"badge_fg": style.badge_foreground_color,
		"badge_extra_width": style.badge_extra_width
	}


func _get_span_gap(span: EventSheetSemanticSpan) -> float:
	if span == null or not (span.metadata is Dictionary):
		return EventSheetPalette.SPAN_GAP
	var metadata: Dictionary = span.metadata as Dictionary
	# The Inspector mark stands among a variable's badge tiles while they are shown, and leaves no gap.
	if show_variable_badges and bool(metadata.get("inspector_badge", false)):
		return 0.0
	var fallback_gap: float = CHIP_GAP if bool(metadata.get("chip", false)) else EventSheetPalette.SPAN_GAP
	# A typed name of the look that nests by lines ends on its bold name, whose measured width already
	# holds the bold stroke: the value after it keeps the typed name's own gap from there.
	if EventSheetRowRenderer.is_typed_name_span(metadata) and _get_event_style().sub_event_strips:
		fallback_gap = EventSheetRowRenderer.TYPED_LOCAL_GAP - float(EventSheetRowRenderer.BOLD_OUTLINE_SIZE)
	return max(float(metadata.get("gap_after", fallback_gap)), 0.0)


func _build_layout_style_signature(font_size: int) -> String:
	var event_style: EventSheetEventStyle = _get_event_style()
	var condition_style: EventSheetElementStyle = _get_condition_style()
	var action_style: EventSheetElementStyle = _get_action_style()
	return "%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d" % [
		int(round(_get_event_line_height(font_size))),
		event_style.minimum_conditions_lane_width,
		event_style.condition_lane_padding,
		event_style.condition_badge_column_width,
		event_style.action_lane_padding,
		event_style.lane_divider_width,
		int(round(event_style.condition_lane_ratio * 100.0)),
		event_style.condition_object_column_width,
		event_style.action_object_column_width,
		condition_style.horizontal_padding,
		condition_style.gap_after,
		action_style.horizontal_padding,
		action_style.gap_after
	]


func _update_layout_style_signature(font_size: int) -> void:
	_layout_style_signature = _build_layout_style_signature(font_size)


func get_row_layout_for_test(row_index: int, width: float = -1.0) -> Dictionary:
	var resolved_width: float = (
		width if width > 0.0 else _get_logical_canvas_width()
	)
	return _layout_builder.get_or_build_row_layout(row_index, resolved_width, _get_font(), _get_font_size())


func set_external_span_edit_handler_enabled(enabled: bool) -> void:
	_external_span_edit_handler_enabled = enabled


func clear_selection() -> void:
	_clear_selection()


func get_zoom_factor() -> float:
	return _zoom_factor


func set_zoom_factor(value: float) -> void:
	var clamped_value: float = clampf(value, MIN_ZOOM_FACTOR, MAX_ZOOM_FACTOR)
	if is_equal_approx(_zoom_factor, clamped_value):
		return
	_zoom_factor = clamped_value
	_update_canvas_min_size()
	queue_redraw()
	zoom_changed.emit(_zoom_factor)


func zoom_in(anchor_position: Vector2 = Vector2(-1.0, -1.0)) -> void:
	_apply_zoom_delta(1, anchor_position)


func zoom_out(anchor_position: Vector2 = Vector2(-1.0, -1.0)) -> void:
	_apply_zoom_delta(-1, anchor_position)


## Back to 100% (Ctrl+0), the reading the sheet is authored at.
func zoom_reset() -> void:
	set_zoom_factor(1.0)


func toggle_row_fold_by_uid(row_uid: String) -> bool:
	return _folding.toggle_row_fold_by_uid(row_uid)


func get_visible_row_range() -> Vector2i:
	if _flat_rows.is_empty():
		return Vector2i(-1, -1)
	var zoom: float = max(_zoom_factor, 0.001)
	var viewport_height: float = max(_get_viewport_height() / zoom, _get_event_line_height(_get_font_size()))
	return visible_rows_at(float(_get_scroll_offset()) / zoom, viewport_height)


## The rows a window of `viewport_height` at `scroll_offset` shows (logical pixels). An offset past the
## end of the rows (zooming out while scrolled deep, for the one frame before the scroller catches up)
## shows the last row, not every row from the first.
func visible_rows_at(scroll_offset: float, viewport_height: float) -> Vector2i:
	var last_row: int = _flat_rows.size() - 1
	if scroll_offset >= _row_metrics_helper.row_top(last_row) + _row_metrics_helper.row_height(last_row):
		return Vector2i(last_row, last_row)
	var start_index: int = _row_metrics_helper.row_index_at_y(scroll_offset)
	var end_index: int = _row_metrics_helper.row_index_at_y(scroll_offset + viewport_height)
	if start_index < 0:
		start_index = 0
	if end_index < 0:
		end_index = _flat_rows.size() - 1
	if end_index < start_index:
		end_index = start_index
	return Vector2i(start_index, end_index)


## Selects (and scrolls to) the row backed by the given resource. Used by reverse
## provenance - clicking generated code in the GDScript panel selects its sheet row.
## Returns false when the resource has no row of its own (e.g. an ACE resource inside an
## event); callers fall back to the enclosing row's resource. `typing` keeps the edge rule.
func select_resource(resource: Resource, typing: bool = false) -> bool:
	if resource == null:
		return false
	for index in range(_flat_rows.size()):
		var row_data: EventRowData = _flat_rows[index].get("row")
		if row_data != null and row_data.source_resource == resource:
			_select_row(index, -1)
			load("res://addons/eventsheet/editor/interaction/row_centre.gd").bring(self, index, typing)
			queue_redraw()
			return true
	return false


## Selects every flat row whose source_resource is in the given array (the Select All
## Matching gesture): the first match anchors the selection like a click, the rest join
## as a multi-select (descendants included, matching shift/ctrl selection semantics).
func select_resources(resources: Array) -> int:
	# Membership as a set: Array.has is a linear scan, and this runs once per flat row -
	# on a big sheet with many matches that's rows x matches comparisons for one click.
	var wanted: Dictionary = {}
	for resource: Variant in resources:
		if resource != null:
			wanted[resource] = true
	var count: int = 0
	for index in range(_flat_rows.size()):
		var row_data: EventRowData = _row_at(index)
		if row_data == null or row_data.source_resource == null or not wanted.has(row_data.source_resource):
			continue
		if count == 0:
			_select_row(index, -1)
			ensure_selection_visible()
		else:
			_selected_row_uids[row_data.row_uid] = true
			for descendant_uid: Variant in _collect_descendant_row_uids(row_data):
				_selected_row_uids[str(descendant_uid)] = true
		count += 1
	# The renderer reads row_data.selected - re-stamp through the ONE shared helper (the
	# same one clicks and refreshes use), so stamping semantics can never drift here.
	_sync_row_selection_flags()
	queue_redraw()
	return count



## The keyboard cell walk (the event-sheet arrow-through-cells): the selected row's ACE cells -
## trigger, conditions, actions - in span order. Left/Right move the cell focus through
## them; Enter (the existing handler) edits the focused cell; Esc drops back to the row.
func interactive_span_indices(row_data: EventRowData) -> Array[int]:
	var indices: Array[int] = []
	if row_data == null:
		return indices
	for span_index in range(row_data.spans.size()):
		var span: EventSheetSemanticSpan = row_data.spans[span_index]
		if span != null and span.metadata is Dictionary and str(span.metadata.get("kind", "")) in ["trigger", "condition", "action"]:
			indices.append(span_index)
	return indices


## Moves the cell focus one ACE cell left/right within the selected row. Returns false
## when there is nothing to walk (no row, no cells, already at the end) so the caller can
## leave the key to its other meaning (fold/unfold).
func step_cell_focus(direction: int) -> bool:
	var row_data: EventRowData = _row_at(_selected_row_index)
	var cells: Array[int] = interactive_span_indices(row_data)
	if cells.is_empty():
		return false
	var position: int = cells.find(_selected_span_index)
	if position == -1:
		position = 0 if direction >= 0 else cells.size() - 1
	else:
		var stepped: int = position + signi(direction)
		if stepped < 0 or stepped >= cells.size():
			return false
		position = stepped
	_select_row(_selected_row_index, cells[position])
	queue_redraw()
	return true


## Whether plain Left should FOLD the selected row: it has something to fold AND no cell
## focus is active. With a cell focused, Left belongs to the cell walk (stepping back) -
## without this gate, walking into an unfolded parent's cells was a one-way trip: Right
## entered them but Left folded the row instead of stepping back.
func left_key_folds() -> bool:
	var row_data: EventRowData = _row_at(_selected_row_index)
	return row_data != null and not row_data.children.is_empty() and not row_data.folded and _selected_span_index < 0


## The Right-side mirror: plain Right UNFOLDS only at row scope. A folded parent still
## renders its own cells, so clicking one sets a span focus while the row stays folded -
## Right must then step the cell walk, not unfold the row out from under it.
func right_key_unfolds() -> bool:
	var row_data: EventRowData = _row_at(_selected_row_index)
	return row_data != null and not row_data.children.is_empty() and row_data.folded and _selected_span_index < 0


## Esc from a focused cell back to plain row selection. Returns false when no cell focus
## was active (so Esc keeps its other meanings - lens clear, dialog close).
func clear_cell_focus() -> bool:
	if _selected_row_index < 0 or _selected_span_index < 0:
		return false
	_select_row(_selected_row_index, -1)
	queue_redraw()
	return true


const SLOW_CLICK_MIN_MS := 450   # beyond the OS double-click window
const SLOW_CLICK_MAX_MS := 1600
var _slow_click: Dictionary = {"row": -1, "span": -1, "msec": 0}


## Explorer-style slow double-click: a second single click on the SAME editable span,
## after the double-click window but within the slow window, begins inline editing
## (multiline comments route to their dialog instead). now_msec is injectable for tests.
## Which highlighted value (if any) sits under logical x in a span: [text, occurrence]
## where occurrence counts earlier ranges with IDENTICAL text (disambiguates "0" vs "0").
func _value_text_at(span: EventSheetSemanticSpan, logical_x: float, font: Font, font_size: int) -> Array:
	var ranges: Array = span.metadata.get("value_ranges", []) if span.metadata is Dictionary else []
	if ranges.is_empty():
		return []
	# The span's TEXT draws after the object icon/label prefixes - hit-test against where the text
	# actually is, or clicks on values in labelled rows resolve against a rect shifted left by the
	# whole label width.
	var draw_font_size: int = _span_draw_font_size(span, font_size)
	var origin_x: float = _span_text_origin_x(span, font, font_size)
	for range_index in range(ranges.size()):
		var range_entry: Array = ranges[range_index]
		var start: int = int(range_entry[0])
		var length: int = int(range_entry[1])
		var prefix_width: float = _span_gapped_prefix_width(span, start, font, draw_font_size)
		var value_width: float = font.get_string_size(span.text.substr(start, length), HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
		if logical_x >= origin_x + prefix_width and logical_x <= origin_x + prefix_width + value_width:
			var value_text: String = span.text.substr(start, length)
			var occurrence: int = 0
			for earlier_index in range(range_index):
				if span.text.substr(int(ranges[earlier_index][0]), int(ranges[earlier_index][1])) == value_text:
					occurrence += 1
			return [value_text, occurrence]
	return []


## How far into a span's text `offset` lands once the squares that lead its colour values have taken their
## room: a value that starts at a square starts after it.
func _span_gapped_prefix_width(span: EventSheetSemanticSpan, offset: int, font: Font, draw_font_size: int) -> float:
	var prefix: String = span.text.substr(0, offset)
	var marks: Array = EventSheetRowRenderer.colour_square_marks(span.metadata) if span.metadata is Dictionary else []
	if not marks.is_empty():
		var leading: Array = []
		for mark: Dictionary in marks:
			if int(mark["at"]) <= offset:
				leading.append(mark)
		prefix = EventSheetRowRenderer.text_with_colour_gaps(prefix, leading, EventSheetRowRenderer.colour_gap_text(font, draw_font_size))
	return font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x


## Where the span's TEXT begins, in logical coordinates - the renderer indents it past the object
## icon and object label prefixes (matching _draw_spans' advances exactly). Shared by the value
## hit-test and the Param Hop cursor so their geometry can never drift from the draw.
func _span_text_origin_x(span: EventSheetSemanticSpan, font: Font, font_size: int) -> float:
	var metadata: Dictionary = span.metadata if span.metadata is Dictionary else {}
	var origin_x: float = span.rect.position.x
	# Chip spans draw their text padding_x inside the plate - the renderer starts at
	# rect.x + padding_x, so the hit-test must too or every value click lands ~8px left
	# of the value the user aimed at.
	if bool(metadata.get("chip", false)):
		origin_x += float(metadata.get("padding_x", 0.0))
	if metadata.get("object_icon") is Texture2D:
		origin_x += EventSheetRowRenderer.object_icon_advance(_get_event_style())
	var object_label: String = str(metadata.get("object_label", ""))
	if not object_label.is_empty():
		# Fixed object column (the event-sheet sub-lane) advances by the column width; flow mode by the
		# label's own width - mirrors the renderer exactly.
		var span_lane: String = str(metadata.get("lane", ""))
		var object_column_width: float = EventSheetRowRenderer.object_column_width_for(_get_event_style(), span_lane, lane_width_for(span_lane, int(metadata.get("row_indent", 0))), object_label_floor(span_lane))
		if object_column_width > 0.0:
			# The layout stamps the aligned per-span column (shared-separator rule); the
			# hit-test origin must advance by the DRAWN column or value clicks drift.
			var origin_aligned: Variant = metadata.get("object_column_px")
			if origin_aligned is float and is_equal_approx(float(metadata.get("object_column_base", -1.0)), object_column_width):
				object_column_width = origin_aligned
			origin_x += object_column_width
		else:
			origin_x += font.get_string_size(object_label + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, _span_draw_font_size(span, font_size)).x
	return origin_x


func _span_draw_font_size(span: EventSheetSemanticSpan, font_size: int) -> int:
	var metadata: Dictionary = span.metadata if span.metadata is Dictionary else {}
	return EventSheetPalette.resolve_font_size(font_size, int(metadata.get("font_size_delta", 0)))


## Maps a displayed value back to the param that produced it (params are substituted
## verbatim into display templates, so str(param) == shown text; equal values
## disambiguate by occurrence order). "" when nothing matches.
static func param_id_for_value(ace: Resource, value_text: String, occurrence: int) -> String:
	if ace == null or not (ace.get("params") is Dictionary):
		return ""
	var seen: int = 0
	for param_key: Variant in (ace.get("params") as Dictionary).keys():
		if str((ace.get("params") as Dictionary)[param_key]) == value_text:
			if seen == occurrence:
				return str(param_key)
			seen += 1
	return ""

# ── Param scope (the Param Hop) ───────────────────────────────────────────────────────────────────
# A keyboard cursor over the SELECTED row's highlighted parameter values. Tab at row scope already
# means nest/outdent (the dock's structural key), so param scope is entered EXPLICITLY - Enter on a
# selected row that has values - and inside it Tab/Shift+Tab cycle values, Enter (or typing) opens the
# one-field editor anchored at the value, Esc drops back to row scope. The cursor is {entry_index}
# into _param_value_entries; it clears on any selection change or row rebuild (spans are replaced).
var _param_cursor: Dictionary = {}


func param_scope_active() -> bool:
	return not _param_cursor.is_empty()


func exit_param_scope() -> void:
	_param_cursor = {}
	queue_redraw()


## Every editable parameter VALUE on a row, in visual order: for each condition/trigger/action span,
## each highlighted range that maps back to a real param (template literals that aren't params are
## skipped). Entries: {span_index, range_index, text, occurrence, param_id, ace}.
func _param_value_entries(row_data: EventRowData) -> Array:
	var entries: Array = []
	if row_data == null or not (row_data.source_resource is EventRow):
		return entries
	for span_index in range(row_data.spans.size()):
		var span: EventSheetSemanticSpan = row_data.spans[span_index]
		var metadata: Dictionary = span.metadata if span.metadata is Dictionary else {}
		var kind: String = str(metadata.get("kind", ""))
		if kind not in ["condition", "trigger", "action"]:
			continue
		var ranges: Array = metadata.get("value_ranges", [])
		var colour_values: Array = EventSheetRowRenderer.colour_square_marks(metadata)
		if ranges.is_empty() and colour_values.is_empty():
			continue
		var lane: String = "action" if kind == "action" else "condition"
		var ace: Resource = row_data.source_resource.trigger if kind == "trigger" \
				else _resolve_ace_resource(row_data.source_resource, lane, int(metadata.get("ace_index", -1)))
		if ace == null:
			continue
		# A colour value is a stop of its own: Enter on it opens the picker, not a text field.
		var span_entries_from: int = entries.size()
		for colour_index: int in range(colour_values.size()):
			var colour_mark: Dictionary = colour_values[colour_index]
			if str(colour_mark.get("param", "")).is_empty():
				continue
			entries.append({"span_index": span_index, "range_index": -1, "colour_index": colour_index,
				"text": str(colour_mark.get("raw", "")), "occurrence": 0, "param_id": str(colour_mark.get("param", "")),
				"ace": ace, "start": int(colour_mark.get("at", 0))})
		for range_index in range(ranges.size()):
			var text: String = span.text.substr(int(ranges[range_index][0]), int(ranges[range_index][1]))
			var occurrence: int = 0
			for earlier_index in range(range_index):
				if span.text.substr(int(ranges[earlier_index][0]), int(ranges[earlier_index][1])) == text:
					occurrence += 1
			var param_id: String = param_id_for_value(ace, text, occurrence)
			if param_id.is_empty():
				continue
			entries.append({
				"span_index": span_index,
				"range_index": range_index,
				"text": text,
				"occurrence": occurrence,
				"param_id": param_id,
				"ace": ace,
				"start": int(ranges[range_index][0]),
			})
		# One span's stops read left to right, colours among its numbers and words.
		var span_group: Array = entries.slice(span_entries_from)
		span_group.sort_custom(func(left: Dictionary, right: Dictionary) -> bool: return int(left.get("start", 0)) < int(right.get("start", 0)))
		entries = entries.slice(0, span_entries_from) + span_group
	return entries


## Enter param scope on the selected row (cursor on its first value). False when the row has none -
## the caller falls back to plain inline span editing, so Enter still works on comment/variable rows.
func enter_param_scope() -> bool:
	var entries: Array = _param_value_entries(_row_at(_selected_row_index))
	if entries.is_empty():
		return false
	_param_cursor = {"entry_index": 0}
	queue_redraw()
	return true


func _param_scope_step(delta: int) -> void:
	var entries: Array = _param_value_entries(_row_at(_selected_row_index))
	if entries.is_empty():
		exit_param_scope()
		return
	var index: int = (int(_param_cursor.get("entry_index", 0)) + delta) % entries.size()
	if index < 0:
		index += entries.size()
	_param_cursor = {"entry_index": index}
	queue_redraw()


func _param_cursor_entry() -> Dictionary:
	var entries: Array = _param_value_entries(_row_at(_selected_row_index))
	var index: int = int(_param_cursor.get("entry_index", -1))
	if index < 0 or index >= entries.size():
		return {}
	return entries[index]


## The Enter key, param-scope aware: inside scope it opens the editor on the cursor value; on a row
## with values it enters scope; otherwise it falls back to inline span editing. One funnel shared by
## the viewport's own key handler and the dock's unhandled-key fallback, so both Enters agree.
func handle_enter_key() -> bool:
	if param_scope_active():
		_open_param_cursor_editor()
		return true
	if enter_param_scope():
		return true
	return begin_edit_selected()


## Opens the shipped one-field editor on the cursor value, anchored at the value's on-screen rect
## (keyboard flow - the mouse is nowhere near the value).
func _open_param_cursor_editor() -> void:
	var entry: Dictionary = _param_cursor_entry()
	if entry.is_empty():
		return
	# On a colour value Enter opens the colour picker under its square (a worked-out expression opens the
	# parameters window instead), exactly as a click on the square does.
	if int(entry.get("colour_index", -1)) >= 0:
		var colour_row: EventRowData = _row_at(_selected_row_index)
		var colour_span: EventSheetSemanticSpan = colour_row.spans[int(entry["span_index"])]
		var found: Dictionary = {"mark": EventSheetRowRenderer.colour_square_marks(colour_span.metadata)[int(entry["colour_index"])],
			"rect": ((colour_span.metadata.get("colour_square_rects", []) as Array)[int(entry["colour_index"])] as Rect2)
				if (colour_span.metadata.get("colour_square_rects", []) as Array).size() > int(entry["colour_index"]) else Rect2(),
			"index": int(entry["colour_index"])}
		var colour_request: Dictionary = colour_request_for(colour_row, colour_span.metadata, found)
		if not colour_request.is_empty():
			exit_param_scope()
			if bool(colour_request.get("editable", true)):
				colour_pick_requested.emit(colour_request)
			else:
				ace_edit_requested.emit(colour_row, int(entry["span_index"]), colour_span.metadata)
		return
	param_value_edit_at_rect_requested.emit(
		entry.get("ace"),
		str(entry.get("param_id")),
		str((entry.get("ace").get("params") as Dictionary).get(str(entry.get("param_id")), entry.get("text"))),
		_param_value_screen_rect(entry)
	)


## The cursor value's rect in screen coordinates (logical span rect + prefix measurement, zoomed,
## offset by the control's screen position). Builds the row layout on demand so span.rect is fresh.
func _param_value_screen_rect(entry: Dictionary) -> Rect2:
	var row_data: EventRowData = _row_at(_selected_row_index)
	if row_data == null:
		return Rect2()
	var font: Font = _get_font()
	var font_size: int = _get_font_size()
	_layout_builder.get_or_build_row_layout(_selected_row_index, _get_logical_canvas_width(), font, font_size)
	var local: Rect2 = _param_value_logical_rect(row_data, entry, font, font_size)
	var zoom: float = max(_zoom_factor, 0.001)
	# Headless/detached (tests): no window to be relative to - the zoomed local rect still carries
	# the size information the assertions care about.
	var origin: Vector2 = get_screen_position() if is_inside_tree() else Vector2.ZERO
	return Rect2(origin + local.position * zoom, local.size * zoom)


func _param_value_logical_rect(row_data: EventRowData, entry: Dictionary, font: Font, font_size: int) -> Rect2:
	var span_index: int = int(entry.get("span_index", -1))
	if span_index < 0 or span_index >= row_data.spans.size():
		return Rect2()
	var span: EventSheetSemanticSpan = row_data.spans[span_index]
	var metadata: Dictionary = span.metadata if span.metadata is Dictionary else {}
	var ranges: Array = metadata.get("value_ranges", [])
	var range_index: int = int(entry.get("range_index", -1))
	if int(entry.get("colour_index", -1)) >= 0:
		var colour_rects: Variant = metadata.get("colour_value_rects")
		var colour_index: int = int(entry["colour_index"])
		if colour_rects is Array and colour_index < (colour_rects as Array).size():
			return (colour_rects as Array)[colour_index] as Rect2
		return Rect2()
	if range_index < 0 or range_index >= ranges.size():
		return Rect2()
	var draw_font_size: int = _span_draw_font_size(span, font_size)
	var text_x: float = _span_text_origin_x(span, font, font_size)
	var start: int = int(ranges[range_index][0])
	var length: int = int(ranges[range_index][1])
	var prefix_width: float = _span_gapped_prefix_width(span, start, font, draw_font_size)
	var value_width: float = font.get_string_size(span.text.substr(start, length), HORIZONTAL_ALIGNMENT_LEFT, -1.0, draw_font_size).x
	return Rect2(text_x + prefix_width, span.rect.position.y, value_width, span.rect.size.y)


## The param cursor overlay: a soft accent box around the cursor value plus a muted param-name chip
## just below it - blind Tab-cycling with no name would read worse than the params dialog it replaces.
func _draw_param_cursor(font: Font, font_size: int) -> void:
	if not param_scope_active():
		return
	var row_data: EventRowData = _row_at(_selected_row_index)
	var entry: Dictionary = _param_cursor_entry()
	if row_data == null or entry.is_empty():
		return
	var rect: Rect2 = _param_value_logical_rect(row_data, entry, font, font_size).grow_individual(3.0, 1.0, 3.0, 1.0)
	if rect.size.x <= 0.0:
		return
	var accent: Color = _get_event_style().behavior_accent_color
	draw_rect(rect, Color(accent.r, accent.g, accent.b, 0.26), true)
	var hint: String = str(entry.get("param_id"))
	var hint_size: int = maxi(font_size - 3, 9)
	var hint_width: float = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1.0, hint_size).x
	var chip: Rect2 = Rect2(rect.position + Vector2(0.0, rect.size.y + 2.0), Vector2(hint_width + 10.0, font.get_height(hint_size) + 4.0))
	var hint_reading: EventSheetReadingStyle = _get_reading_style()
	draw_rect(chip, Color(hint_reading.drag_bubble_background_color, 0.96), true)
	draw_string(font, Vector2(chip.position.x + 5.0, chip.position.y + 2.0 + font.get_ascent(hint_size)), hint,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, hint_size, hint_reading.drag_bubble_text_color)


func _maybe_begin_slow_edit(row_index: int, span_index: int, now_msec: int = -1) -> bool:
	var now: int = now_msec if now_msec >= 0 else Time.get_ticks_msec()
	var was_same: bool = int(_slow_click.get("row", -1)) == row_index and int(_slow_click.get("span", -1)) == span_index
	var elapsed: int = now - int(_slow_click.get("msec", 0))
	_slow_click = {"row": row_index, "span": span_index, "msec": now}
	if not was_same or elapsed < SLOW_CLICK_MIN_MS or elapsed > SLOW_CLICK_MAX_MS:
		return false
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null or span_index < 0 or span_index >= row_data.spans.size():
		return false
	var metadata: Dictionary = row_data.spans[span_index].metadata if row_data.spans[span_index].metadata is Dictionary else {}
	if not bool(metadata.get("editable", false)):
		return false
	if row_data.source_resource is CommentRow:
		# Every comment edits through its dialog (text + colour), not a per-line inline caret.
		comment_edit_requested.emit(row_data.source_resource)
		return true
	_begin_edit(row_index, span_index)
	return true


# ── Event numbers (the event-sheet margin numbers; view-only, computed from the sheet) ──
## Shown in the gutter for event rows when on (View menu); the numbers come from the
## SHEET's order - flat and sequential through groups and sub-events - so folding or
## filtering never renumbers anything and "check event 34" stays stable.
var show_event_numbers: bool = true

## A canvas drawing ONE event on a sheet of its own (the practice window) would number it 1. When this
## is above zero, the first event wears this number instead - the number the real sheet gives it - and
## any later ones count on from it. 0, the default, numbers as the sheet's order says.
var event_number_base: int = 0

## Trigger Icons (View menu, on by default): the mark beside an event's number that says how the
## event is started. Draw-only - it sits in the margin every event row already reserves - so flipping
## it is a redraw and no span, row height or layout ever moves.
var show_trigger_icons: bool = true
const NativeRowMarks := preload("res://addons/eventsheet/editor/interaction/native_row_marks.gd")
const NativeVariableMarks := preload("res://addons/eventsheet/editor/interaction/native_variable_marks.gd")

## Value Glyphs (View menu, on by default): a variable row's type word in its colour family and a
## monospaced face, its value as the Inspector draws it (a tick box, X / Y fields, a resource chip)
## and its `##` note in italics. The words never change; the glyphs take room, so the span builds
## read this and flipping it rebuilds the rows.
var show_value_glyphs: bool = true
## Variable Badges (View menu, on by default): the small icon tiles at a variable row's right that
## say how the Inspector treats it - shown in it, kept in a range, given a tooltip, kept by the Save
## System. Off keeps the one Inspector mark beside the name, as it was. The tiles reserve room at
## the row's right, so flipping it rebuilds the rows.
var show_variable_badges: bool = true
## Included Variables (View menu, on by default): under each Include bar, the included sheet's own
## variables as read-only rows. They are rows of their own, so flipping it rebuilds the rows.
var show_included_variables: bool = true
## Add Links On Hover (View menu, on by default): "Add condition" and "Add action" drawn as link words
## under the lanes of the hovered event only. The add spans exist either way, in the same places, so
## flipping it is a redraw: off paints them as the pills they were, on hover, on selection and under
## an empty lane.
var show_hover_add_links: bool = true

## Row Hit Counts (View menu, SHIPS OFF): the Event Trace's per-row tally, drawn as a small chip
## under the event number in the GUTTER. Off is the default forever - debugger information is a
## lens the reader picks up, so with this false the sheet paints exactly as it did before the
## feature existed. The counts themselves are always kept (EventSheetTraceHitCounts); this flag
## only decides whether they are drawn.
var show_hit_counts: bool = false

## Costs In The Sheet (View menu, SHIPS OFF): the same gutter chip, showing the profiled run's
## milliseconds per fire instead of the fire count. One overlay, two numbers, one place to look -
## and the same rule as above: with both flags false the gutter is what it always was.
var show_costs: bool = false

## How much of a variable row is drawn: the sentence alone, the sentence with the declaration
## echoed at the right edge (the shipped default), or the declaration as the whole row. A View-menu
## dial, per view, never a row on the sheet; Simple Mode pins it to the sentence.
var variable_row_view: int = EventSheetCodeEcho.VIEW_BOTH


## Reads every variable row at `mode` (an EventSheetCodeEcho.VIEW_*), rebuilding the rows because
## the dial decides which spans a variable row HAS, not merely how they are painted.
func set_variable_row_view(mode: int) -> void:
	var wanted: int = clampi(mode, EventSheetCodeEcho.VIEW_SENTENCE, EventSheetCodeEcho.VIEW_CODE)
	if variable_row_view == wanted:
		return
	variable_row_view = wanted
	_refresh_rows()
	queue_redraw()


## instance-id -> 1-based event number, walking the sheet the way an event sheet counts: every
## EventRow in order, descending into groups and sub-events, and - given the sheet's functions - every
## function head where the sheet draws it, then its body. Pure and static.
## The walk itself lives on EventSheetResource, so the Project Doctor (which never touches the
## editor) names a row exactly the way this margin does. This stays the editor's spelling of it.
static func event_numbers_for(entries: Array, functions: Array = []) -> Dictionary:
	return EventSheetResource.event_numbers(entries, functions)


## The EventRow carrying the given number ("Go to Event N"), or null. A function head's number finds
## the step it draws as its own actions.
static func event_by_number(entries: Array, number: int, functions: Array = []) -> EventRow:
	if number < 1:
		return null
	var numbers: Dictionary = event_numbers_for(entries, functions)
	for id: int in numbers:
		if int(numbers[id]) == number and instance_from_id(id) is EventRow:
			return instance_from_id(id) as EventRow
	return null


## The event number of the event that OWNS a resource - the event itself, or the event whose
## conditions/actions/comment the resource is one of - so a bookmark, a Find result and a Doctor
## finding can all name the row the way the margin does ("event 4"). 0 when nothing owns it.
static func event_number_containing(entries: Array, target: Resource, functions: Array = []) -> int:
	if target == null:
		return 0
	var numbers: Dictionary = event_numbers_for(entries, functions)
	if numbers.has(target.get_instance_id()):
		return int(numbers[target.get_instance_id()])
	var found: int = _event_number_owning(entries, target, numbers)
	for entry: Variant in functions:
		if found == 0 and entry is EventFunction:
			found = _event_number_owning((entry as EventFunction).events, target, numbers)
	return found


static func _event_number_owning(entries: Array, target: Resource, numbers: Dictionary) -> int:
	for entry: Variant in entries:
		if entry is EventRow:
			var event_row: EventRow = entry as EventRow
			var owned: Array = []
			owned.append_array(event_row.conditions)
			owned.append_array(event_row.actions)
			for candidate: Variant in owned:
				if candidate == target:
					return int(numbers.get(event_row.get_instance_id(), 0))
			var in_subs: int = _event_number_owning(event_row.sub_events, target, numbers)
			if in_subs > 0:
				return in_subs
		elif entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			var in_group: int = _event_number_owning(
				group.events if not group.events.is_empty() else group.rows, target, numbers)
			if in_group > 0:
				return in_group
	return 0


# ── Live filter lens (view-only; see _refresh_rows) ─────────────────────────────
var _lens_query: String = ""
var _lens_hidden_count: int = 0

# ── Arrange by (view-only; applied in _build_rows_from_sheet) ─────────────────────────────────
# 0 is file order - the untouched reading, and the default every sheet opens in.
var arrangement_mode: int = 0


## Where each top-level group (a real one, or an Arrange-by header) starts and ends on the
## canvas: `[{"title": String, "from": int, "to": int}]` in canvas pixels, top to bottom. What "a
## figure per group" means when a sheet is exported as Markdown. Empty when the sheet has no groups
## at all, which is the caller's cue that the sheet IS one figure.
func group_row_bands() -> Array:
	var bands: Array = []
	for row_index: int in _flat_rows.size():
		var row_data: EventRowData = (_flat_rows[row_index] as Dictionary).get("row")
		if row_data == null or row_data.indent != 0 or row_data.row_type != EventRowData.RowType.GROUP:
			continue
		var title: String = ""
		if row_data.source_resource is EventGroup:
			title = _group_name(row_data.source_resource as EventGroup)
		else:
			title = EventSheetViewportGroupBreadcrumb.header_title_of(row_data)
		if title.is_empty():
			continue
		if not bands.is_empty():
			(bands[bands.size() - 1] as Dictionary)["to"] = int(_row_metrics_helper.row_top(row_index))
		bands.append({"title": title, "from": int(_row_metrics_helper.row_top(row_index)),
			"to": int(_row_metrics_helper.total_height())})
	return bands


## Re-reads the sheet under `mode` (an EventSheetArrangement mode). Display only: the sheet, the
## emitted GDScript and the byte round-trip are untouched, and the events keep their numbers.
func set_arrangement_mode(mode: int) -> void:
	if arrangement_mode == mode:
		return
	arrangement_mode = mode
	_refresh_rows()
	queue_redraw()


## Applies (or with "" clears) the live filter lens: only top-level rows whose subtree
## mentions the term stay visible. View-layer only - the sheet is never mutated.
func set_lens(query: String) -> void:
	_lens_query = query.strip_edges()
	_refresh_rows()


func clear_lens() -> void:
	set_lens("")


# ── The Object bar's hover preview (view-only, never the lens) ────────────────────────────────
# Hovering an object in the bar makes its events glow softly; nothing is hidden and nothing sticks,
# which is the whole difference between a preview and the pinned filter a click applies.
var _object_preview: String = ""
# Row uids the hovered History step touched. Display-only, cleared when the pointer leaves.
var _row_highlight: Dictionary = {}


func set_object_preview(object_label: String) -> void:
	var wanted: String = object_label.strip_edges()
	if wanted == _object_preview:
		return
	_object_preview = wanted
	queue_redraw()


## True when a row's own cells name the previewed object - matched on the OBJECT COLUMN, so a row
## about Player glows and a row that merely mentions the word does not.
static func row_previews_object(row_data: EventRowData, object_label: String) -> bool:
	if row_data == null or object_label.is_empty():
		return false
	for span: EventSheetSemanticSpan in row_data.spans:
		if not (span.metadata is Dictionary):
			continue
		if str((span.metadata as Dictionary).get("object_label", "")) == object_label:
			return true
	return false


func lens_active() -> bool:
	return not _lens_query.is_empty()


func lens_query() -> String:
	return _lens_query


func lens_hidden_count() -> int:
	return _lens_hidden_count


## Tree-wide search (the find bar's data source): walks the FULL row tree - including
## rows hidden inside folded groups - and returns matching source resources in order.
func search_all(query: String) -> Array[Resource]:
	var matches: Array[Resource] = []
	var needle: String = query.strip_edges().to_lower()
	if needle.is_empty():
		return matches
	for root in _root_rows:
		_search_row_tree(root, needle, matches)
	return matches


func _search_row_tree(row_data: EventRowData, needle: String, into: Array[Resource]) -> void:
	if row_data == null:
		return
	if row_data.row_type == EventRowData.RowType.EVENT and row_data.spans.is_empty():
		_row_builder._ensure_event_spans(row_data)
	var haystack: String = ""
	for span: EventSheetSemanticSpan in row_data.spans:
		haystack += span.text + " "
	if row_data.source_resource is RawCodeRow:
		haystack += (row_data.source_resource as RawCodeRow).code
	if haystack.to_lower().contains(needle) and row_data.source_resource != null:
		into.append(row_data.source_resource)
	for child in row_data.children:
		_search_row_tree(child, needle, into)


## Selects and scrolls to the row backing `resource`, unfolding any folded ancestor
## groups so find can land inside collapsed regions. Returns false when not found.
func reveal_resource(resource: Resource, typing: bool = false) -> bool:
	if resource == null:
		return false
	for attempt in range(2):
		for index in range(_flat_rows.size()):
			var row_data: EventRowData = _row_at(index)
			if row_data != null and row_data.source_resource == resource:
				_select_row(index, -1)
				load("res://addons/eventsheet/editor/interaction/row_centre.gd").bring(self, index, typing)
				queue_redraw()
				return true
		# Hidden inside folded groups: unfold the ancestors on the path and re-flatten.
		var unfolded: bool = false
		for root in _root_rows:
			if _unfold_path_to(root, resource):
				unfolded = true
		if not unfolded:
			return false
		_refresh_rows()
	return false


func _unfold_path_to(row_data: EventRowData, resource: Resource) -> bool:
	if row_data == null:
		return false
	if row_data.source_resource == resource:
		return true
	for child in row_data.children:
		if _unfold_path_to(child, resource):
			if row_data.folded:
				row_data.folded = false
				_fold_state[row_data.row_uid] = false
			return true
	return false


## Flat indices of rows whose visible text (or GDScript block code) contains the query,
## case-insensitively - the find bar's data source.
func search_rows(query: String) -> Array[int]:
	var matches: Array[int] = []
	var needle: String = query.strip_edges().to_lower()
	if needle.is_empty():
		return matches
	for index in range(_flat_rows.size()):
		var row_data: EventRowData = _row_at(index)
		if row_data == null:
			continue
		if row_data.row_type == EventRowData.RowType.EVENT and row_data.spans.is_empty():
			_row_builder._ensure_event_spans(row_data)
		var haystack: String = ""
		for span: EventSheetSemanticSpan in row_data.spans:
			haystack += span.text + " "
		if row_data.source_resource is RawCodeRow:
			haystack += (row_data.source_resource as RawCodeRow).code
		if haystack.to_lower().contains(needle):
			matches.append(index)
	return matches


## Toggles a session bookmark on the selected row (Ctrl+M; F4 / Shift+F4 navigate).
func toggle_bookmark_selected() -> void:
	var row_data: EventRowData = _row_at(_selected_row_index)
	if row_data == null:
		return
	# Bookmarked per EVENT, like the breakpoint beside it: a ternary pair marks and unmarks as one,
	# and only the row the pair leads with flies the pennant.
	var bookmark_key: String = row_data.statement_uid()
	if _bookmark_rows.has(bookmark_key):
		_bookmark_rows.erase(bookmark_key)
	else:
		_bookmark_rows[bookmark_key] = true
	row_data.bookmark_enabled = _bookmark_rows.has(bookmark_key)
	queue_redraw()


## Removes every session bookmark (the panel's Clear All).
func clear_bookmarks() -> void:
	_bookmark_rows.clear()
	for index in range(_flat_rows.size()):
		var row_data: EventRowData = _row_at(index)
		if row_data != null:
			row_data.bookmark_enabled = false
	queue_redraw()


## Selects the next (direction >= 0) or previous bookmarked row, wrapping around.
## Returns false when nothing is bookmarked.
func jump_to_bookmark(direction: int = 1) -> bool:
	var marked: Array[int] = []
	for index in range(_flat_rows.size()):
		var marked_row: EventRowData = _row_at(index)
		# Keyed on the statement, but only the pair's lead row is a jump stop - F4 must never park the
		# selection on a reading of the row it just left.
		if marked_row != null and _bookmark_rows.has(marked_row.statement_uid()) and (marked_row.ternary_anchor_uid.is_empty() or marked_row.ternary_lead):
			marked.append(index)
	if marked.is_empty():
		return false
	var target: int = -1
	if direction >= 0:
		for index: int in marked:
			if index > _selected_row_index:
				target = index
				break
		if target == -1:
			target = marked[0]
	else:
		for index: int in marked:
			if index < _selected_row_index:
				target = index
		if target == -1:
			target = marked[marked.size() - 1]
	_select_row(target, -1)
	load("res://addons/eventsheet/editor/interaction/row_centre.gd").bring(self, target)
	queue_redraw()
	return true


func ensure_selection_visible() -> void:
	if _selected_row_index < 0:
		return
	var scroll: ScrollContainer = _get_scroll_container()
	if scroll == null:
		return
	var row_top: int = int(round(_row_metrics_helper.row_top(_selected_row_index) * _zoom_factor))
	var row_bottom: int = int(round((_row_metrics_helper.row_top(_selected_row_index) + _row_metrics_helper.row_height(_selected_row_index)) * _zoom_factor))
	if row_top < scroll.scroll_vertical:
		scroll.scroll_vertical = row_top
	elif row_bottom > scroll.scroll_vertical + int(_get_viewport_height()):
		scroll.scroll_vertical = row_bottom - int(_get_viewport_height())


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		# Comments wrap to the canvas width, so a real width change means their heights (and
		# therefore the row layout) must be recomputed. Guard on the LOGICAL width so the
		# height-driven size changes _update_canvas_min_size() makes don't loop back in.
		if not _row_metrics_helper.is_empty() and absf(_get_logical_canvas_width() - _row_metrics_helper.metrics_width()) > 0.5:
			_row_metrics_helper.rebuild()
			_layout_cache.clear()
		_update_canvas_min_size()
		queue_redraw()
	elif what == NOTIFICATION_MOUSE_EXIT:
		# The divider guide is lit from mouse MOTION, so moving the pointer straight out of the canvas
		# (to a dock, the Inspector, off-window) stops the motion events while the line is still drawn
		# and strands it on the sheet. Leaving clears it; a drag in progress keeps it, because the
		# button is still held and the pointer is expected to roam outside the control.
		if not _dragging_lane_divider and _dragging_object_column_lane.is_empty():
			clear_divider_guide()
		# Off the canvas is off the word: a card left open closes unless the pointer went onto it.
		if _head_card != null:
			_head_card.call("leave_word")


func _draw() -> void:
	_last_draw_frame = Engine.get_process_frames()
	var zoom: float = max(_zoom_factor, 0.001)
	var width: float = _get_logical_canvas_width()
	var background_color: Color = _get_event_style().sheet_background_color
	_layout_cache.reset(width)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(zoom, zoom))
	# A figure is exactly as tall as its rows; the 240 px floor is the editing surface's.
	var background_height: float = size.y / zoom if figure_mode else max(size.y / zoom, 240.0)
	var retained: bool = _retained_paint_active()
	_retained_paint_on = retained
	if retained:
		# The background and the fills under the rows live on the base layer, behind the rows' own
		# items; the viewport's paint (this function) lands over all of them.
		_base_paint = {"zoom": zoom, "width": width, "height": background_height, "color": background_color,
			"group_fills": false, "selection_fills": [], "selection_fill_color": Color()}
		_sync_base_item()
	else:
		_release_all_row_items()
		draw_rect(
			Rect2(Vector2.ZERO, Vector2(width, background_height)),
			background_color,
			true
		)
	# The getting-started overlay registers real clickable CTA rects, so it must never appear in
	# an illustration. EventSheetDocFigure refuses an empty sheet up front; this is the backstop.
	if not figure_mode and _empty_state_helper.is_sheet_visually_empty():
		_release_all_row_items(false)
		_empty_state_helper.draw_empty_state(width)
		# The corner links are on EVERY sheet, an empty one included: a sheet with nothing in it is
		# exactly where "Add event" has the most to say.
		_corner_links.draw(_get_font(), _get_font_size(), 0.0)
		return
	# Populated sheet: drop any button rects from a previous empty frame so they can't eat clicks.
	_empty_state_helper.clear_cta_rects()
	var visible_range: Vector2i = get_visible_row_range()
	if visible_range.x < 0:
		_release_all_row_items(false)
		return
	visible_range = _settle_rows_in_view(visible_range)
	_word_filler.resume()
	var font: Font = _get_font()
	var font_size: int = _get_font_size()
	# Read once per frame, not per row: the flag is constant across the frame and a
	# dynamic control.get() per row is exactly the draw-loop lookup the repo rule forbids.
	_renderer.show_event_numbers = show_event_numbers
	# Same once-per-frame rule as the numbers above: the hit-count lens is constant across a frame.
	_renderer.show_hit_counts = show_hit_counts
	_renderer.show_costs = show_costs
	_renderer.show_trigger_icons = show_trigger_icons
	_renderer.show_value_glyphs = show_value_glyphs
	_renderer.show_variable_badges = show_variable_badges
	_renderer.show_hover_add_links = show_hover_add_links
	if retained:
		_base_paint["group_fills"] = true
	else:
		_draw_variable_group_fills(width)
	var selection_runs: Array = _stamp_selection_runs(visible_range)
	if retained:
		_collect_selection_fills(selection_runs)
	else:
		_draw_selection_run_fills(selection_runs)
	var drag_moving: bool = _drag_motion.active
	if drag_moving:
		# A fold pulls rows up from below the window, so a few more are drawn while a drag is in hand.
		visible_range.y = mini(visible_range.y + 8, _flat_rows.size() - 1)
	var frame_signature: int = _frame_paint_signature(zoom, font, font_size) if retained else 0
	_row_items_placed.clear()
	for index in range(visible_range.x, visible_range.y + 1):
		var row_info: Dictionary = _flat_rows[index]
		var row_data: EventRowData = row_info.get("row")
		if row_data == null:
			continue
		var layout: Dictionary = _layout_builder.get_or_build_row_layout(index, width, font, font_size)
		if retained:
			var offset: float = 0.0
			var in_motion: bool = false
			if drag_moving:
				# A row a drag in hand leaves alone is the same paint moved down: its item is placed at the
				# offset. A row the drag changes (a veil, a gap in its lane, a cell lifted) is recorded again
				# each frame through the motion path, still on its own item so it keeps its place in the
				# row order: the row below it slides over it, not under it.
				var plan: Dictionary = _drag_motion.row_plan(index)
				if float(plan["faded"]) <= 0.01:
					continue
				in_motion = float(plan["faded"]) < 0.999 or not (plan["span_shift"] as Dictionary).is_empty() \
					or not (plan["hidden"] as Array).is_empty() or absf(float(plan["growth"])) >= 0.01 \
					or (_drag_motion.kind == "cells" and index == int(_drag_motion._source_cell.get("row", -1)))
				offset = float(plan["offset"])
			_place_row_item(index, layout, row_data, font, font_size, zoom, offset, frame_signature, in_motion)
			if drag_moving:
				draw_set_transform(Vector2(0.0, offset * zoom), 0.0, Vector2(zoom, zoom))
		elif drag_moving:
			if not _draw_row_in_motion(self, index, layout, row_data, font, font_size, zoom):
				continue
		else:
			_renderer.draw_row(self, layout, row_data, font, font_size, _editor_style)
		# The laid-out band of THIS row. Read under the name the layout builder writes it as: a
		# mistaken key here fails silently as an empty rect at the top of the canvas, which is
		# where every chip, wash and grip dot below then lands.
		var row_rect: Rect2 = layout.get("row_rect", Rect2())
		_live_values_helper.draw_chip(row_data, row_rect.position.y, row_rect.size.y, font, font_size)
		# And the timed state row's progress, right after the cell that asks for it. Same draw pass,
		# same transience: it exists while a frame is in hand and nowhere else.
		_live_values_helper.draw_state_progress(row_data, row_rect.position.y, row_rect.size.y,
			font, font_size)
		# Drag-handle affordance: grip dots on the hovered row's left edge so reordering is
		# discoverable without being told. They brighten when the pointer is in the whole-event drag
		# zone (the empty lane band, not on an ACE cell) - the cue that "grab here to move the event".
		# The Object bar's hover preview: a soft wash over the rows that object appears in.
		var chrome_style: EventSheetChromeStyle = _get_chrome_style()
		if not _object_preview.is_empty() and row_previews_object(row_data, _object_preview):
			draw_rect(row_rect, chrome_style.object_bar_hover_wash_color, true)
		# The rows one history step touched, lit while the pointer rests on that step.
		if not _row_highlight.is_empty() and _row_highlight.has(row_data.statement_uid()):
			draw_rect(row_rect, chrome_style.object_bar_hover_wash_color, true)
		if index == _hovered_row_index and not _flat_rows.is_empty():
			var grip_color: Color = chrome_style.object_bar_grip_active_color if _hover_is_drag_zone else chrome_style.object_bar_grip_color
			for dot_row in range(3):
				draw_circle(Vector2(row_rect.position.x + 5.0, row_rect.position.y + row_rect.size.y * 0.5 + (dot_row - 1) * 5.0), 1.4, grip_color)
		if drag_moving:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(zoom, zoom))
	if retained:
		_release_unplaced_row_items()
	_draw_event_cards(visible_range)
	if drag_moving:
		_draw_drag_gaps()
	_draw_selection_run_frames(selection_runs)
	_draw_variable_group_bubbles(width)
	_draw_group_brackets(width)
	_draw_region_drop_glow(width)
	_drag.draw_box_selection_overlay()
	_draw_divider_guide(width)
	_draw_param_cursor(font, font_size)
	# A brand-new sheet shows its head row and the "+ Add event" line, and the getting-started words
	# below them. Drawn here, after the rows, so they sit under the rows and never over them.
	if not figure_mode and _empty_state_helper.is_sheet_only_head_band():
		_empty_state_helper.draw_empty_state(width, _empty_state_helper.rows_bottom(), false)
	_group_breadcrumb.draw(width, font, font_size)
	# After the pinned parent strip, and under it: the strip owns the top edge whenever it is
	# showing, so the links move down by its height rather than being drawn through it.
	_corner_links.draw(font, font_size,
		EventSheetViewportGroupBreadcrumb.STRIP_HEIGHT if _group_breadcrumb.is_showing() else 0.0)
	_drag.draw_drag_ghost(font, font_size)


# ── Retained row paint ─────────────────────────────────────────────────────────────────────────
# Every hover, keystroke and selection used to repaint every visible row (0.6 - 1.2 ms a row), although
# one row changed. Each visible row now lives on a retained canvas item (EventSheetRetainedPaintItem)
# that is recorded again only when the row's paint signature changes; a row that merely moves (a drag's
# slide) is repositioned, not repainted. The items draw BEHIND the viewport's own paint, so the stacking
# is the old one: background and fills, the rows, then everything this function draws over them.


## How many items are kept for reuse beyond the ones on screen: a screenful, near enough. A frame with
## far more rows on it than that (zoomed right out) gives the surplus back instead of keeping the nodes.
const RETAINED_POOL_SPARE: int = 64
## Switched off for A/B comparison and as an escape hatch: EVENTFORGE_NO_RETAINED_PAINT=1.
static var retained_paint_allowed: bool = OS.get_environment("EVENTFORGE_NO_RETAINED_PAINT") != "1"


## Whether this frame's rows are drawn through retained items. Not in an illustration (a figure is
## drawn once, headless, by something that reads the canvas back), not while a lens that reads live
## run numbers is showing (those change without the row doing so), and only in a tree that draws.
func _retained_paint_active() -> bool:
	return retained_paint_allowed and is_inside_tree() and not figure_mode \
		and not show_hit_counts and not show_costs


## The part of every row's signature that is the same for the whole frame.
func _frame_paint_signature(zoom: float, font: Font, font_size: int) -> int:
	# Only the width: a row's paint reads the canvas' right edge, and the canvas' height changes whenever
	# an event grows its add lines, which must not record every visible row again.
	return hash([zoom, size.x, font.get_instance_id() if font != null else 0, font_size,
		_editor_style.get_instance_id() if _editor_style != null else 0, _layout_style_signature,
		EventSheetRetainedPaintItem.look_signature(_editor_style),
		EventSheetActiveTheme.chrome().object_bar_warning_color, EventSheetEditorIcons.generation(),
		_renderer.show_event_numbers, _renderer.show_trigger_icons, _renderer.show_value_glyphs,
		_renderer.show_variable_badges, _renderer.show_hover_add_links])


func _new_retained_item(item_kind: int) -> EventSheetRetainedPaintItem:
	var item: EventSheetRetainedPaintItem = EventSheetRetainedPaintItem.new()
	item.kind = item_kind
	item.viewport = self
	add_child(item)
	return item


func _sync_base_item() -> void:
	if _base_item == null or not is_instance_valid(_base_item):
		_base_item = _new_retained_item(EventSheetRetainedPaintItem.KIND_BASE)
	_base_item.visible = true
	_base_item.record({}, null, 0)


## Records the base layer: the sheet background and the fills the rows sit over.
func draw_retained_base(item: CanvasItem) -> void:
	var zoom: float = float(_base_paint.get("zoom", 1.0))
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2(zoom, zoom))
	item.draw_rect(Rect2(Vector2.ZERO, Vector2(float(_base_paint.get("width", 0.0)), float(_base_paint.get("height", 0.0)))),
		_base_paint.get("color", Color.BLACK) as Color, true)
	if bool(_base_paint.get("group_fills", false)):
		_draw_variable_group_fills(float(_base_paint.get("width", 0.0)), item)
	var fill: Color = _base_paint.get("selection_fill_color", Color()) as Color
	for rect: Variant in _base_paint.get("selection_fills", []):
		item.draw_rect(rect as Rect2, fill, true)


## The selection runs' fills, worked out now (a drag moves them) and painted on the base layer.
func _collect_selection_fills(runs: Array) -> void:
	var event_style: EventSheetEventStyle = _get_event_style()
	if runs.is_empty() or event_style == null:
		return
	_base_paint["selection_fill_color"] = event_style.row_background_color.blend(event_style.selection_fill_color)
	var rects: Array = []
	for run: Dictionary in runs:
		if int(run["statements"]) < 2 or _drag_motion.row_carried_away(int(run["first"])):
			continue
		rects.append(drag_shifted_rect(selection_run_rect(run), int(run["first"]), int(run["last"])))
	_base_paint["selection_fills"] = rects


## Draws one row onto its retained item: the very call the viewport used to make inline.
func paint_retained_row(item: CanvasItem, layout: Dictionary, row_data: EventRowData, font: Font, font_size: int) -> void:
	_renderer.draw_row(item, layout, row_data, font, font_size, _editor_style)


## Draws a row a drag in hand changes onto its retained item, through the motion path.
func paint_retained_row_in_motion(item: CanvasItem, index: int, layout: Dictionary, row_data: EventRowData,
		font: Font, font_size: int, zoom: float) -> void:
	_draw_row_in_motion(item, index, layout, row_data, font, font_size, zoom)


## Puts row `index` on an item (taking a recycled one when it has none) and records it when its
## paint changed.
func _place_row_item(index: int, layout: Dictionary, row_data: EventRowData, font: Font, font_size: int,
		zoom: float, offset: float, frame_signature: int, in_motion: bool = false) -> void:
	var item: EventSheetRetainedPaintItem = _row_items.get(index) as EventSheetRetainedPaintItem
	if item == null or not is_instance_valid(item):
		item = _row_item_pool.pop_back() as EventSheetRetainedPaintItem if not _row_item_pool.is_empty() else null
		if item == null or not is_instance_valid(item):
			item = _new_retained_item(EventSheetRetainedPaintItem.KIND_ROW)
		_row_items[index] = item
	_row_items_placed[index] = true
	item.visible = true
	# A row in motion draws its own offset along with its veil and its moved cells.
	var placed_at := Vector2.ZERO if in_motion else Vector2(0.0, offset * zoom)
	if item.position != placed_at:
		item.position = placed_at
	var signature: int = EventSheetRetainedPaintItem.paint_signature(row_data, layout, frame_signature)
	if in_motion or item.in_motion or item.needs_record(layout, row_data, signature):
		item.in_motion = in_motion
		item.row_index = index
		item.font = font
		item.font_size = font_size
		item.zoom = zoom
		item.size = size
		item.record(layout, row_data, signature)
		_retained_records_requested += 1
	_retained_record_checks += 1


## Takes back the items of rows that are no longer on screen this frame, and puts the rest in row order
## (a row that is drawn over its neighbour's edge must stay over it).
func _release_unplaced_row_items() -> void:
	for index: Variant in _row_items.keys():
		if _row_items_placed.has(index):
			continue
		var item: EventSheetRetainedPaintItem = _row_items[index] as EventSheetRetainedPaintItem
		_row_items.erase(index)
		if item != null and is_instance_valid(item):
			item.forget()
			_row_item_pool.append(item)
	while _row_item_pool.size() > RETAINED_POOL_SPARE:
		var spare: Variant = _row_item_pool.pop_back()
		if is_instance_valid(spare):
			(spare as Node).queue_free()
	var placed: Array = _row_items_placed.keys()
	placed.sort()
	var previous_position: int = -1
	var in_order: bool = true
	for index: Variant in placed:
		var position_now: int = (_row_items[index] as Node).get_index()
		if position_now < previous_position:
			in_order = false
			break
		previous_position = position_now
	if in_order:
		return
	var slot: int = _base_item.get_index() + 1 if _base_item != null and is_instance_valid(_base_item) else 0
	for index: Variant in placed:
		move_child(_row_items[index] as Node, mini(slot, get_child_count() - 1))
		slot += 1


## Hides every row's item (the sheet shows none this frame). The base layer goes too unless the
## caller still wants the background it draws (an empty sheet's).
func _release_all_row_items(hide_base: bool = true) -> void:
	for index: Variant in _row_items.keys():
		var item: EventSheetRetainedPaintItem = _row_items[index] as EventSheetRetainedPaintItem
		if item != null and is_instance_valid(item):
			item.forget()
			_row_item_pool.append(item)
	_row_items.clear()
	_row_items_placed.clear()
	if hide_base and _base_item != null and is_instance_valid(_base_item):
		_base_item.visible = false


## How the retained paint stands, for the tests and the bench: items alive, items recorded in all.
func retained_paint_stats() -> Dictionary:
	var recorded: int = 0
	var alive: int = 0
	for index: Variant in _row_items.keys():
		var item: EventSheetRetainedPaintItem = _row_items[index] as EventSheetRetainedPaintItem
		if item != null and is_instance_valid(item):
			alive += 1
			recorded += item.records
	return {"placed": alive, "pooled": _row_item_pool.size(), "records": recorded,
		"requests": _retained_records_requested, "checks": _retained_record_checks}


## THE EVENT CARD: one border per event, drawn AFTER the row loop and once per EVENT rather than
## once per row, for the same two reasons the selection frame is - a shape taller than one row would
## be cut by the next row's lane fill, and an event drawn as several rows is still one card. Pure
## paint: nothing here is measured or hit-tested, so a theme that draws no card lays out identically
## to one that does. The nesting RAIL is the other half of the shape and lives with the row, in the
## renderer, because a rail belongs to the row it hangs beside rather than to the whole card.
func _draw_event_cards(visible_range: Vector2i) -> void:
	if visible_range.x < 0:
		return
	var event_style: EventSheetEventStyle = _get_event_style()
	if event_style == null:
		return
	if event_style.event_card_border_width <= 0:
		return
	var carded: Dictionary = {}
	for index: int in range(visible_range.x, visible_range.y + 1):
		var row_data: EventRowData = _row_at(index)
		if row_data == null or row_data.row_type != EventRowData.RowType.EVENT:
			continue
		var lead: int = statement_lead_index(index)
		if carded.has(lead):
			continue
		carded[lead] = true
		if _drag_motion.row_carried_away(lead):
			continue
		_renderer.draw_event_card(self, drag_shifted_rect(event_card_border_rect(lead), lead, statement_last_index(lead)), event_style)


## The selection runs the visible rows belong to (EventSheetViewportSelectionHelper.selection_runs), read
## before the rows are painted: each row of a run of two or more statements is stamped
## `in_selection_run`, so it takes the run's one fill and draws no frame of its own. A run that
## starts above the window or ends below it is followed out to its real ends, so its frame is the
## whole run's and its edge is never drawn across the middle of a branch.
func _stamp_selection_runs(visible_range: Vector2i) -> Array:
	if visible_range.x < 0:
		return []
	for index: int in range(visible_range.x, visible_range.y + 1):
		var stamped: EventRowData = _row_at(index)
		if stamped != null:
			stamped.in_selection_run = false
			stamped.in_selection_branch = false
	if _selected_row_uids.is_empty():
		return []
	var first: int = visible_range.x
	while first > 0 and _row_at(first - 1) != null and _row_at(first - 1).selected:
		first -= 1
	var last: int = visible_range.y
	while last + 1 < _flat_rows.size() and _row_at(last + 1) != null and _row_at(last + 1).selected:
		last += 1
	var runs: Array = EventSheetViewportSelectionHelper.selection_runs(first, last, _row_at, statement_lead_index,
		func(index: int) -> bool: return not (_selected_span_indices.get(_row_at(index).row_uid, []) as Array).is_empty())
	for run: Dictionary in runs:
		if int(run["statements"]) < 2:
			continue
		for index: int in range(int(run["first"]), int(run["last"]) + 1):
			_row_at(index).in_selection_run = true
			_row_at(index).in_selection_branch = bool(run["has_event"])
	return runs


## ONE FILL, EDGE TO EDGE: under a run of two or more statements, the run's whole rectangle takes the
## selection fill before any row is painted, so the air between two events' cards inside the run is
## the same colour as the rows themselves rather than a stripe of sheet across the selection.
func _draw_selection_run_fills(runs: Array) -> void:
	if runs.is_empty():
		return
	var event_style: EventSheetEventStyle = _get_event_style()
	if event_style == null:
		return
	var fill: Color = event_style.row_background_color.blend(event_style.selection_fill_color)
	for run: Dictionary in runs:
		if int(run["statements"]) < 2 or _drag_motion.row_carried_away(int(run["first"])):
			continue
		draw_rect(drag_shifted_rect(selection_run_rect(run), int(run["first"]), int(run["last"])), fill, true)


## ONE SELECTION, ONE FRAME: the frame round every selection run, drawn once per run over the union
## of its rows - one event and everything under it, or a run of neighbouring variables. It runs AFTER
## the row loop because a frame taller than one row would be cut by the lane fill of the row below
## it. A single variable, enum or signal line keeps the outline its own row draws, and a statement
## whose cell is the selection is in no run at all: the per-cell outline is what says so.
func _draw_selection_run_frames(runs: Array) -> void:
	if runs.is_empty():
		return
	var event_style: EventSheetEventStyle = _get_event_style()
	for run: Dictionary in runs:
		if not bool(run["has_event"]) and int(run["statements"]) < 2:
			continue
		if _drag_motion.row_carried_away(int(run["first"])):
			continue
		_renderer.draw_event_selection_outline(self,
			drag_shifted_rect(selection_run_rect(run), int(run["first"]), int(run["last"])), event_style)


## One row drawn where a drag in hand puts it: moved down by the gaps above it and up by what folded
## away above it, its later cells moved down by a gap opened in its own lane, a carried cell left out
## once the pointer has left it, and a lifted source drawn faint with a dashed edge. False when the
## row is not drawn at all (a carried row that has folded away). The row's spans are put back as they
## were before this returns, so hit-testing and the layout cache never see a moved rect.
func _draw_row_in_motion(canvas: CanvasItem, index: int, layout: Dictionary, row_data: EventRowData, font: Font, font_size: int, zoom: float) -> bool:
	var plan: Dictionary = _drag_motion.row_plan(index)
	var faded: float = float(plan["faded"])
	if faded <= 0.01:
		return false
	canvas.draw_set_transform(Vector2(0.0, float(plan["offset"]) * zoom), 0.0, Vector2(zoom, zoom))
	var shifts: Dictionary = plan["span_shift"]
	var hidden: Array = plan["hidden"]
	var resize: float = float(plan["growth"])
	if shifts.is_empty() and hidden.is_empty() and absf(resize) < 0.01:
		_renderer.draw_row(canvas, layout, row_data, font, font_size, _editor_style)
	else:
		var kept_spans: Array[EventSheetSemanticSpan] = row_data.spans.duplicate()
		var moved_layout: Dictionary = layout.duplicate()
		for key: String in ["row_rect", "condition_lane_rect", "action_lane_rect", "lane_divider_rect", "gutter_rect"]:
			var band: Rect2 = moved_layout.get(key, Rect2())
			if band.size != Vector2.ZERO:
				band.size.y = maxf(band.size.y + resize, 0.0)
				moved_layout[key] = band
		for span_index: int in range(row_data.spans.size()):
			var span: EventSheetSemanticSpan = row_data.spans[span_index]
			if span == null:
				continue
			if hidden.has(span_index):
				row_data.spans[span_index] = EventSheetSemanticSpan.new()
				continue
			if shifts.has(span_index):
				var moved: EventSheetSemanticSpan = EventSheetSemanticSpan.new()
				moved.text = span.text
				moved.type = span.type
				moved.metadata = span.metadata
				moved.hoverable = span.hoverable
				moved.rect = Rect2(span.rect.position + Vector2(0.0, float(shifts[span_index])), span.rect.size)
				row_data.spans[span_index] = moved
		_renderer.draw_row(canvas, moved_layout, row_data, font, font_size, _editor_style)
		row_data.spans = kept_spans
	if faded < 1.0:
		# The place a lifted row came from: the row under a veil of the sheet, and a dashed edge.
		var row_rect: Rect2 = layout.get("row_rect", Rect2())
		var veil: Color = _get_event_style().sheet_background_color
		veil.a = 1.0 - faded
		canvas.draw_rect(row_rect, veil, true)
		_draw_dashed_rect(row_rect.grow(-1.0), _get_reading_style().drag_line_color, canvas)
	if _drag_motion.kind == "cells" and index == int(_drag_motion._source_cell.get("row", -1)) \
			and not _drag_motion.left_source:
		var cell: Rect2 = Rect2(_drag_motion._lane_rect(index, str(_drag_motion._source_cell["lane"])).position.x,
			_drag_motion.source_cell_top() - 1.0,
			_drag_motion._lane_rect(index, str(_drag_motion._source_cell["lane"])).size.x,
			_drag_motion.source_cell_bottom() - _drag_motion.source_cell_top() + 2.0)
		var veil_cell: Color = _get_event_style().sheet_background_color
		veil_cell.a = 1.0 - EventSheetViewportDragMotion.LIFTED_ALPHA
		canvas.draw_rect(cell, veil_cell, true)
		_draw_dashed_rect(cell, _get_reading_style().drag_line_color, canvas)
	return true


## The dashed gaps a drag in hand has opened, drawn over the rows that slid apart round them.
func _draw_drag_gaps() -> void:
	var line: Color = _get_reading_style().drag_line_color
	for entry: Variant in _drag_motion.gap_rects():
		var rect: Rect2 = (entry as Dictionary)["rect"]
		var wash: Color = line
		wash.a = 0.10 * clampf(float((entry as Dictionary)["open"]), 0.0, 1.0)
		draw_rect(rect.grow(-2.0), wash, true)
		_draw_dashed_rect(rect.grow(-2.0), line)


func _draw_dashed_rect(rect: Rect2, color: Color, canvas: CanvasItem = null) -> void:
	if rect.size.x <= 2.0 or rect.size.y <= 2.0:
		return
	var target: CanvasItem = canvas if canvas != null else self
	var corners: PackedVector2Array = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y), rect.position])
	for side: int in range(4):
		target.draw_dashed_line(corners[side], corners[side + 1], color, 1.0, EventSheetViewportDragMotion.GAP_DASH)


## A rectangle over rows `first` to `last`, moved and stretched the way a drag in hand draws those
## rows - so an event's card and a selection's frame stay round their rows while the rows slide.
func drag_shifted_rect(rect: Rect2, first: int, last: int) -> Rect2:
	if not _drag_motion.active or rect.size == Vector2.ZERO:
		return rect
	var top_offset: float = _drag_motion.row_offset(first)
	var bottom_offset: float = _drag_motion.row_offset(last) + _drag_motion.lane_growth(last)
	return Rect2(rect.position.x, rect.position.y + top_offset, rect.size.x, maxf(rect.size.y + bottom_offset - top_offset, 0.0))


## The held press has travelled: what it pressed lifts. A cell carries its line (several selected
## cells stack, with their count); a row carries itself, or every selected row, each with its subtree.
func lift_drag(at: Vector2) -> void:
	# A card left open by the hover before the press would sit over the sheet the drag moves across.
	close_head_card()
	if not _drag_ace_entries.is_empty():
		var row_index: int = int(_drag_press_hit.get("row_index", -1))
		var span_index: int = int(_drag_press_hit.get("span_index", -1))
		var row_data: EventRowData = _row_at(row_index)
		if row_data == null or span_index < 0 or span_index >= row_data.spans.size():
			return
		var kind: String = str((_drag_ace_entries[0] as Dictionary).get("kind", ""))
		_drag_motion.lift_cells(row_index, "action" if kind == "action" else "condition", [span_index],
			_drag_ace_entries.size(), at)
	elif _drag_row_index >= 0:
		_drag_motion.lift_rows(_drag_row_indices.duplicate(), at)
	queue_redraw()


## True when a plain press on `row_index` should keep the selection for a drag: the row's statement
## is selected along with at least one other statement it does not hold (a parent with only its own
## subtree selected is one thing, and a press on it selects it the ordinary way).
func press_keeps_selection(row_index: int) -> bool:
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null or not row_data.selected or not _selected_span_indices.is_empty():
		return false
	var pressed_block: Vector2i = Vector2i(statement_lead_index(row_index), _drag_motion.subtree_last(row_index))
	for index: int in _get_selected_row_indices():
		if index < pressed_block.x or index > pressed_block.y:
			return true
	return false


## Esc while carrying: the drag ends with no drop, and the motion slides everything back home.
func cancel_drag() -> void:
	_drag_motion.cancel()
	_drag.clear_ace_drag()
	_drag.clear_row_drag()
	queue_redraw()


## Tells the motion where the gap opens for the drop target the drag has just worked out - or that
## the place under the pointer refuses what is carried, and why.
func place_drag_gap(hit: Dictionary) -> void:
	if not _drag_motion.active:
		return
	if not _drag_ace_entries.is_empty():
		var carried_kind: String = str((_drag_ace_entries[0] as Dictionary).get("kind", ""))
		var carried_lane: String = "action" if carried_kind == "action" else "condition"
		var target_index: int = _drag_ace_target_row_index
		if target_index < 0:
			var over: EventRowData = _row_at(int(hit.get("row_index", -1)))
			var over_lane: String = str(hit.get("lane", ""))
			if over != null and over.source_resource is EventRow and over.row_type == EventRowData.RowType.EVENT \
					and over_lane in ["condition", "action"] and over_lane != carried_lane:
				_drag_motion.refuse(EventSheetL10n.translate("Conditions go on the left") if carried_lane == "condition"
					else EventSheetL10n.translate("Actions go on the right"))
			else:
				_drag_motion.target_lane(-1, "", 0.0)
			return
		if not _drag_ace_drop_valid:
			_drag_motion.refuse(_drag_feedback_text)
			return
		var target_row: EventRowData = _row_at(target_index)
		var span_index: int = _find_ace_span_index(target_row, carried_kind if carried_kind != "trigger" else "condition",
			_drag_ace_target_ace_index) if _drag_ace_target_ace_index >= 0 else -1
		var gap_y: float = _drag_motion._lane_bottom(target_index, _drag_ace_target_lane)
		if span_index >= 0 and _drag_ace_insert_mode != "append":
			var cell: Rect2 = target_row.spans[span_index].rect
			gap_y = cell.position.y if _drag_ace_insert_mode == "before" else cell.end.y
		_drag_motion.target_lane(target_index, _drag_ace_target_lane, gap_y)
		return
	var target: int = _drag_target_index
	var mode: String = _drag_target_mode
	var target_row_data: EventRowData = _row_at(target)
	if target_row_data == null or mode == "group" or mode.begins_with(ACTION_LIST_DROP_PREFIX) \
			or _drag_row_indices.has(target) or drag_targets_dragged_statement(target_row_data):
		_drag_motion.target_row_slot(-1, 0)
		return
	# A target on a reading of a statement (a branch of a pair) stands for the statement's LEAD: the drop
	# is made on the event the pair belongs to, so the gap opens at that event's level and after
	# everything it draws (its branches, the run after them, its sub-events), not between its rows.
	var anchor: int = statement_lead_index(target)
	var anchor_row: EventRowData = _row_at(anchor)
	if anchor_row == null:
		anchor_row = target_row_data
		anchor = target
	match mode:
		"before":
			_drag_motion.target_row_slot(anchor, anchor_row.indent)
		"inside":
			_drag_motion.target_row_slot(_drag_motion.subtree_last(anchor) + 1, anchor_row.indent + 1)
		_:
			_drag_motion.target_row_slot(_drag_motion.subtree_last(anchor) + 1, anchor_row.indent)


## The pointer moved INSIDE the open gap of a carried event: the gap stays where it is, and the
## pointer's half says how deep it opens. The right half nests the event in the event just above the
## gap (as its last sub-event, which is this same place); the left half makes it that event's
## sibling again. Nothing else about the target changes, so moving across the gap never sends it
## anywhere the reader cannot see.
func reconsider_gap_nesting(at: Vector2) -> void:
	var carried: EventRowData = _row_at(_drag_row_index)
	var target_row: EventRowData = _row_at(_drag_target_index)
	if carried == null or target_row == null or not (carried.source_resource is EventRow):
		return
	var nest: bool = at.x >= _get_logical_canvas_width() * 0.5
	var target: int = _drag_target_index
	var mode: String = _drag_target_mode
	if mode == "inside" and not nest:
		mode = "after"
	elif mode == "after" and nest and target_row.source_resource is EventRow:
		mode = "inside"
	elif mode == "before" and nest:
		# The event just above the gap, at the depth the gap opens at: the place before `target` is
		# the place after that event's subtree.
		var above: int = statement_lead_index(target) - 1
		while above >= 0 and _row_at(above) != null and _row_at(above).indent > target_row.indent:
			above -= 1
		var above_row: EventRowData = _row_at(above)
		if above_row == null or above_row.indent != target_row.indent or not (above_row.source_resource is EventRow) \
				or _drag_row_indices.has(statement_lead_index(above)):
			return
		target = statement_lead_index(above)
		mode = "inside"
	if target == _drag_target_index and mode == _drag_target_mode:
		return
	_drag_target_index = target
	_drag_target_mode = mode
	place_drag_gap({"row_index": target})


## What the drag in hand looks like right now (EventSheetViewportDragMotion.facts) - for the tests and harnesses.
func drag_display_facts() -> Dictionary:
	return _drag_motion.facts()


## The rectangle one selection run is framed by: from the top of its first row to the bottom of its
## last. A run that holds an event spans the event's own width, number gutter included, exactly as one
## selected event's frame does; a run of variable lines spans the lines' own band.
func selection_run_rect(run: Dictionary) -> Rect2:
	var first: int = int(run.get("first", -1))
	var last: int = int(run.get("last", -1))
	if first < 0 or last < first or last >= _flat_rows.size():
		return Rect2()
	var top: float = _row_metrics_helper.row_top(first)
	var bottom: float = _row_metrics_helper.row_top(last) + _row_metrics_helper.row_height(last)
	var width: float = _get_logical_canvas_width()
	if bool(run.get("has_event", false)):
		return Rect2(0.0, top, width, maxf(bottom - top, 0.0))
	var band: Rect2 = _layout_builder.get_or_build_row_layout(first, width, _get_font(), _get_font_size()).get("row_rect", Rect2())
	return Rect2(band.position.x, top, band.size.x, maxf(bottom - top, 0.0))


## The selection runs the canvas would frame right now, over every row - for the tests and harnesses
## that check which frames a selection draws ({"first", "last", "has_event", "statements", "rect"}).
func selection_run_frames() -> Array:
	var runs: Array = EventSheetViewportSelectionHelper.selection_runs(0, _flat_rows.size() - 1, _row_at, statement_lead_index,
		func(index: int) -> bool: return not (_selected_span_indices.get(_row_at(index).row_uid, []) as Array).is_empty())
	var framed: Array = []
	for run: Dictionary in runs:
		if not bool(run["has_event"]) and int(run["statements"]) < 2:
			continue
		var entry: Dictionary = run.duplicate()
		entry["rect"] = selection_run_rect(run)
		framed.append(entry)
	return framed


## True when any row of one statement carries a selected cell. Asked of the whole statement rather
## than of one row, because a statement that reads as several rows keeps its span selection on the
## row the cell was clicked on - and a cell selected on either row is still a cell's selection.
func _statement_has_selected_span(lead_index: int) -> bool:
	for index in range(lead_index, statement_last_index(lead_index) + 1):
		var row_data: EventRowData = _row_at(index)
		if row_data == null:
			continue
		if not (_selected_span_indices.get(row_data.row_uid, []) as Array).is_empty():
			return true
	return false


## The full-sheet DIVIDER GUIDE: one continuous vertical line at the column boundary under the pointer,
## or the one being dragged - the event-sheet cue. Per-row dividers only paint inside their own row band,
## so a boundary reads as a broken dashed hint, and the object-column boundary draws nothing at all at
## rest; a single line spanning the whole canvas makes it obvious where the split IS and where a drag
## will leave it. Faint while hovering (discoverable, not loud), solid and wider while dragging, with a
## soft halo so it stays readable over both lane fills. Drawn over the rows, under the drag ghost.
func _draw_divider_guide(width: float) -> void:
	if _divider_guide_x < 0.0 or _divider_guide_x > width:
		return
	var accent: Color = _get_event_style().behavior_accent_color
	# Span the taller of the viewport and the content, so the line reaches the bottom on a short sheet
	# AND stays full-height while scrolled through a long one.
	var height: float = maxf(size.y / max(_zoom_factor, 0.001), _row_metrics_helper.total_height())
	var line_width: float = 2.0 if _divider_guide_dragging else 1.0
	var line_alpha: float = 0.9 if _divider_guide_dragging else 0.4
	if _divider_guide_dragging:
		draw_rect(Rect2(_divider_guide_x - 3.0, 0.0, 6.0, height), Color(accent.r, accent.g, accent.b, 0.14), true)
	draw_line(
		Vector2(_divider_guide_x, 0.0),
		Vector2(_divider_guide_x, height),
		Color(accent.r, accent.g, accent.b, line_alpha),
		line_width
	)


## The variable-folder bubbles: one rounded outline + soft tint around each run of consecutive
## variable rows sharing an Inspector group, so a grouped set reads as ONE visual folder (the
## Discord-folder look) instead of rows that merely repeat a chip. Drawn OVER the rows (their
## alternating backgrounds are opaque), so the tint stays faint enough to never fight the text.
func _draw_variable_group_bubbles(width: float) -> void:
	var runs: Array = variable_group_runs_cached()
	if runs.is_empty():
		return
	var event_style: EventSheetEventStyle = _get_event_style()
	var bubble: StyleBoxFlat = StyleBoxFlat.new()
	# A theme that states the box's fill had it painted UNDER the rows (_draw_variable_group_fills),
	# so only the edge is drawn over them here.
	bubble.bg_color = (
		Color(0.0, 0.0, 0.0, 0.0) if event_style.variable_group_fill_color.a > 0.01
		else Color(EventSheetPalette.COLOR_CAT_CHIP_BG.r, EventSheetPalette.COLOR_CAT_CHIP_BG.g, EventSheetPalette.COLOR_CAT_CHIP_BG.b, 0.16)
	)
	bubble.border_color = EventSheetEventStyle.stated_or(event_style.variable_group_border_color,
		Color(EventSheetPalette.COLOR_CAT_CHIP_FG.r, EventSheetPalette.COLOR_CAT_CHIP_FG.g, EventSheetPalette.COLOR_CAT_CHIP_FG.b, 0.55))
	bubble.set_border_width_all(1)
	bubble.set_corner_radius_all(event_style.variable_group_corner_radius)
	for run: Dictionary in runs:
		var start_index: int = int(run.get("start"))
		var end_index: int = int(run.get("end"))
		var top: float = _row_metrics_helper.row_top(start_index)
		var bottom: float = _row_metrics_helper.row_top(end_index) + _row_metrics_helper.row_height(end_index)
		bubble.draw(get_canvas_item(), Rect2(3.0, top + 1.0, width - 6.0, bottom - top - 2.0))
		# The folder says its own name. A list the sheet builds leads its run with a folder
		# STRIP that already carries the label (and the fold arrow); a run of declarations lifted
		# from a file has no such row, so the outline writes the name itself rather than leaving an
		# unlabelled bracket around three rows.
		if not _run_leads_with_folder_strip(start_index):
			_draw_variable_group_label(str(run.get("group", "")), top)


## The box behind each run of grouped variables, painted before the rows so the cards sit on it and
## the gaps between them show it - for a theme that states the box's fill. One rounded fill per run,
## at the same rect the edge is drawn at afterwards.
func _draw_variable_group_fills(width: float, canvas: CanvasItem = null) -> void:
	var event_style: EventSheetEventStyle = _get_event_style()
	if event_style.variable_group_fill_color.a <= 0.01:
		return
	var runs: Array = variable_group_runs_cached()
	if runs.is_empty():
		return
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = event_style.variable_group_fill_color
	box.set_corner_radius_all(event_style.variable_group_corner_radius)
	for run: Dictionary in runs:
		var start_index: int = int(run.get("start"))
		var end_index: int = int(run.get("end"))
		var top: float = _row_metrics_helper.row_top(start_index)
		var bottom: float = _row_metrics_helper.row_top(end_index) + _row_metrics_helper.row_height(end_index)
		box.draw((canvas if canvas != null else self).get_canvas_item(), Rect2(3.0, top + 1.0, width - 6.0, bottom - top - 2.0))


## The structure brackets: a 2px rule in the block's own colour down the LEFT EDGE of its
## body, from the head's bottom to its last row's bottom, so where a group or a region ends is
## visible without reading indents. Nested blocks inset 2px each, and rows are never pushed sideways
## for one. A group is SOLID and a region DASHED - the script editor's own fold stroke - which is the
## whole difference between the two on the canvas. A group's rule ends in a slim tick turning right,
## where a region's closing fence row does that job. A group that is switched off fades its body here
## too, in the same pass that knows the body's range.
func _draw_group_brackets(width: float) -> void:
	for stroke: Dictionary in group_bracket_strokes(width):
		var rect: Rect2 = stroke["rect"] as Rect2
		if str(stroke["kind"]) == "dash":
			draw_dashed_line(Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y),
				Vector2(rect.position.x + rect.size.x * 0.5, rect.end.y), stroke["color"] as Color,
				rect.size.x, EventSheetRowRenderer.REGION_DASH_LENGTH)
		else:
			draw_rect(rect, stroke["color"] as Color, true)


## The variable-folder runs of the rows as they stand, worked out once per change of the rows. A run
## is a function of the flat rows alone, so the rows' generation is the whole key; a caller must not
## edit the answer.
func variable_group_runs_cached() -> Array:
	var key: Array = [_flat_generation, _rows_revision, _flat_rows.size()]
	if _group_run_memo.get("key") != key:
		_group_run_computes += 1
		_group_run_memo = {"key": key, "runs": EventSheetViewportRowBuilder.variable_group_runs(_flat_rows)}
	return _group_run_memo["runs"]


## What the margin brackets paint, in paint order: per group or region {kind, part, rect, color} -
## an off group's faded backdrop ("backdrop"), then a group's solid bar ("bar") and the slim tick at
## its foot ("tick"), or a region's dashed rule ("dash"). Worked out apart from drawing so what the
## sheet paints can be read back without a screen.
##
## The answer is held while nothing it depends on moves: the rows (a rebuild, a fold, an edit all
## replace them), the layout that gives each row its top and height, the width, the font and zoom,
## and the look's colours. A caller must not edit the answer.
func group_bracket_strokes(width: float) -> Array:
	var event_style: EventSheetEventStyle = _get_event_style()
	var key: Array = [_flat_generation, _rows_revision, _flat_rows.size(), _row_metrics_helper.generation(),
		width, _get_font_size(), _zoom_factor, _editor_style.get_instance_id() if _editor_style != null else 0,
		event_style.group_title_color, event_style.sub_event_strips, _get_reading_style().disabled_row_color]
	if _bracket_memo.get("key") != key:
		_bracket_computes += 1
		_bracket_memo = {"key": key, "strokes": _compute_group_bracket_strokes(width)}
	return _bracket_memo["strokes"]


func _compute_group_bracket_strokes(width: float) -> Array:
	var strokes: Array = []
	var shape: Array = []
	for index: int in range(_flat_rows.size()):
		var row_data: EventRowData = _flat_rows[index].get("row")
		shape.append({
			"group": row_data != null and row_data.row_type in [
				EventRowData.RowType.GROUP, EventRowData.RowType.REGION
			],
			"indent": row_data.indent if row_data != null else 0,
			"top": _row_metrics_helper.row_top(index),
			"height": _row_metrics_helper.row_height(index)
		})
	var reading_style: EventSheetReadingStyle = _get_reading_style()
	var theme_color: Color = _get_event_style().group_title_color
	for bracket: Dictionary in EventSheetGroupFacts.brackets(shape):
		var row_data: EventRowData = _flat_rows[int(bracket["index"])].get("row")
		if row_data == null:
			continue
		var accent: Color = theme_color
		if row_data.source_resource is EventGroup and (row_data.source_resource as EventGroup).custom_color.a > 0.01:
			accent = (row_data.source_resource as EventGroup).custom_color
		elif row_data.custom_color.a > 0.01:
			accent = row_data.custom_color
		var top: float = float(bracket["top"])
		var height: float = float(bracket["bottom"]) - top
		var left: float = float(bracket["x"])
		if row_data.disabled:
			strokes.append({"kind": "fill", "part": "backdrop", "rect": Rect2(left, top, width - left, height),
				"color": reading_style.disabled_row_color})
		# A group's rule is structure, not an accent: the theme's own neutral guide colour, whatever
		# colour the group's bar wears.
		var ink: Color = reading_style.tree_guide_color
		if row_data.row_type == EventRowData.RowType.REGION:
			strokes.append({"kind": "dash", "part": "dash",
				"rect": Rect2(left, top, EventSheetGroupFacts.BRACKET_WIDTH, height), "color": ink})
			continue
		# A look that nests by lines marks a group's body with its slot's line, drawn by the rows inside
		# it, not with a bracket at the canvas edge.
		if _get_event_style().sub_event_strips:
			continue
		strokes.append({"kind": "fill", "part": "bar",
			"rect": Rect2(left, top, EventSheetGroupFacts.BRACKET_WIDTH, height), "color": ink})
		strokes.append({"kind": "fill", "part": "tick", "rect": EventSheetGroupFacts.end_tick_rect(bracket),
			"color": ink})
	return strokes


## True when the row at `index` IS the folder strip that names its run - the row the builder puts
## over a list of grouped variables, which carries the label and the fold arrow.
func _run_leads_with_folder_strip(index: int) -> bool:
	var row_data: EventRowData = _row_at(index)
	if row_data == null or row_data.spans.is_empty() or not (row_data.spans[0].metadata is Dictionary):
		return false
	return bool((row_data.spans[0].metadata as Dictionary).get("group_chip", false))


## The Inspector section's name as a slim label over its run, in the folder's own ink. Drawn at the
## bubble's top-left inset, never as an offset on the rows: a bracket around rows must not push them
## sideways.
func _draw_variable_group_label(group_name: String, run_top: float) -> void:
	if group_name.strip_edges().is_empty():
		return
	var font: Font = _get_font()
	var font_size: int = EventSheetPalette.resolve_font_size(_get_font_size(), -1)
	draw_string(
		font,
		Vector2(EventSheetPalette.ROW_HORIZONTAL_PADDING + 8.0, run_top + float(font_size)),
		group_name,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		_get_reading_style().category_chip_foreground_color
	)


## The drop glow: while a row/ACE drag is live, the region range the pointer would land INSIDE
## is washed in its own colour, so "this drops into Debug helpers" is visible before the drop. The
## range's own outline is the dashed rule the bracket pass draws; this is only the target cue.
func _draw_region_drop_glow(width: float) -> void:
	var drag_target: int = -1
	if _drag_row_index >= 0 and _drag_target_index >= 0:
		drag_target = _drag_target_index
	elif not _drag_ace_entries.is_empty() and _drag_ace_target_row_index >= 0:
		drag_target = _drag_ace_target_row_index
	if drag_target < 0:
		return
	for index in range(_flat_rows.size()):
		var row_data: EventRowData = _flat_rows[index].get("row")
		if row_data == null or row_data.folded or row_data.children.is_empty():
			continue
		if not _row_builder._is_region_row(row_data):
			continue
		var last_index: int = index + _folding.visible_descendant_count(row_data)
		if last_index <= index or last_index >= _flat_rows.size():
			continue
		if drag_target <= index or drag_target > last_index + 1:
			continue
		var accent: Color = row_data.custom_color
		if accent.a <= 0.01:
			accent = _get_event_style().behavior_accent_color
		var glow := StyleBoxFlat.new()
		glow.bg_color = Color(accent.r, accent.g, accent.b, EventSheetRowRenderer.REGION_ROW_WASH_ALPHA)
		glow.border_color = Color(accent.r, accent.g, accent.b, EventSheetRowRenderer.REGION_RULE_ALPHA)
		glow.set_border_width_all(_get_event_style().region_line_width)
		glow.set_corner_radius_all(_get_event_style().region_corner_radius)
		var left: float = 3.0 + float(row_data.indent * indent_width())
		var top: float = _row_metrics_helper.row_top(index)
		var bottom: float = _row_metrics_helper.row_top(last_index) + _row_metrics_helper.row_height(last_index)
		glow.draw(get_canvas_item(), Rect2(left, top + 1.0, width - left - 3.0, bottom - top - 2.0))


## Folds or unfolds every paired region in one step (Command Palette: Fold All
## Regions / Unfold All Regions). include_groups extends the sweep to event
## groups for the whole-sheet Fold Everything command.
func set_region_folds(folded: bool, include_groups: bool = false) -> void:
	_folding.set_region_folds(folded, include_groups)


## Folds or unfolds every event group on the sheet (the Open all / Close all).
func set_group_folds(folded: bool) -> void:
	_folding.set_group_folds(folded)


## True while any group on the sheet is still open.
func any_group_open() -> bool:
	return _folding.any_group_open()


func any_region_open() -> bool:
	return _folding.any_region_open()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if _event_boundary_drag:
			drag_column_header_to(_to_logical_position(motion.position).x)
			accept_event()
			return
		_input_handlers.handle_mouse_motion(motion)
		_show_event_boundary_cursor(motion.position)
		return
	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT and _handle_event_boundary_press(mouse_button):
			accept_event()
			return
		# The sticky breadcrumb claims a plain left click on its strip (jump to the group bar)
		# before the row hit-test can read the same click as a row selection underneath it.
		if mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_LEFT and _group_breadcrumb.handle_click(mouse_button.position):
			accept_event()
			return
		# And the two corner links, claimed before the row hit-test for the same reason: they are
		# pinned over whatever row happens to be under them.
		if mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_LEFT:
			var corner_link: String = _corner_links.link_at_control_position(mouse_button.position)
			if not corner_link.is_empty():
				corner_link_activated.emit(corner_link, EventSheetWindowPlacement.pointer_over(self))
				accept_event()
				return
		_input_handlers.handle_mouse_button(mouse_button)
		return
	if event is InputEventKey:
		_input_handlers.handle_key(event as InputEventKey)

# The dock installs this probe: (row_data, span_metadata) -> bool, true when Ctrl+Clicking that cell
# can jump somewhere real (e.g. a behaviour-pack verb opens its behaviour as a sheet). Kept as a probe
# so cells with no jump target keep Ctrl+Click's multi-select meaning.
var navigation_probe: Callable = Callable()

# The dock installs this too: (variable_name: String) -> String, the muted line an inline rename
# shows before anything is written ("renames 6 uses in 2 sheets · Enter to apply · Esc"). A
# project-wide walk, so it is asked ONCE as the field opens and never per keystroke; unwired, the
# field opens without a count rather than not opening.
var rename_note_provider: Callable = Callable()
## Why a name typed on a variable row cannot be written, or "": (old_name, new_name) -> String. The
## field stays open with the line beside it.
var rename_refusal_provider: Callable = Callable()


## True when a hover/press landed on an EVENT row but NOT on one of its ACE cells (span_index < 0) -
## the empty band of the condition/action lane below the cells. A press there begins a whole-event
## drag (reorder / nest), so this drives the move-cursor affordance AND the "grab here" hover. Pure,
## so it is unit-testable without a live viewport. Groups/comments/variables aren't included: they're
## single-cell rows with no ambiguous empty band.
static func is_event_drag_zone(row_data: EventRowData, span_index: int) -> bool:
	# A published verb (Define) row lays out as an EVENT row but is a pure READ view of sheet.functions -
	# its order IS the file's emission order, so it is never a drag handle. A signal/trigger row lays out
	# in the same two lanes for readability, but it is a DECLARATION, not a step in the flow: it was never
	# grabbable while it drew as a single-cell row, and reading in two lanes is not a reason to start.
	return (
		row_data != null
		and row_data.row_type == EventRowData.RowType.EVENT
		and not (row_data.source_resource is EventFunction)
		and not (row_data.source_resource is SignalRow)
		and span_index < 0
	)


func _refresh_rows() -> void:
	# Spans are rebuilt below; a param cursor into the old spans would dangle.
	_param_cursor = {}
	# New rows, so every answer keyed to the old ones (the hover highlight) is stale by definition.
	_rows_revision += 1
	_row_builds += 1
	# A figure's measured width is a property of its rows, so it dies with them - and the settle
	# restarts from the narrow probe, or new rows would only ever be measured against the width
	# the OLD rows happened to need.
	_figure_content_width = -1.0
	if figure_mode:
		_figure_logical_width = FIGURE_PROBE_WIDTH
	# The pattern registry lives exactly as long as one row build: the readings that recognise a
	# known code shape claim it as they go, and everything that talks ABOUT patterns reads those
	# claims. Cleared here (the one place a whole sweep starts) so a claim can never outlive the
	# rows it was made from - the recursive builds below fill it back in, member sheets included.
	EventSheetPatternFacts.clear(_sheet)
	# The same goes for the row builder's answers about the sheet (its variable names, its knobs):
	# an edit changes the sheet in place, so they are read again for every sweep.
	_row_builder.invalidate_lens_caches()
	# Building rows never waits for the project's first read of its scenes: a band that needs it is built without
	# its answer and the rows are built again when it lands (see `rebuild_after_scene_read`).
	EventSheetSceneConnections.set_withhold_answers(true)
	_row_builder.name_nodes(true)
	_root_rows = _build_rows_from_sheet(_sheet)
	_row_builder.name_nodes(false)
	EventSheetSceneConnections.set_withhold_answers(false)
	_update_layout_style_signature(_get_font_size())
	_reflow_flat_rows()


## A fold changed what the rows SHOW, not what they ARE: the same built rows, flattened again. Skips
## the sweep that reads the whole sheet back into rows (the sentence reading of every row, the
## pattern registry, the lens caches), which is almost all of a rebuild's time. `changed` are the
## rows whose fold just flipped; each is re-dressed where its own words say its fold state (a
## folded group names what it holds, a folded region counts its events). Answers false, having
## touched nothing, when a row's kind has words this cannot re-dress - the caller then rebuilds in
## full, which is always correct.
func reflow_after_fold(changed: Array[EventRowData]) -> bool:
	for row_data: EventRowData in changed:
		if not _row_builder.can_redress_fold(row_data):
			return false
	for row_data: EventRowData in changed:
		_row_builder.redress_fold(row_data)
	# Every row but the re-dressed ones is the row it was a moment ago, so it keeps its measurement:
	# the sheet is laid out again from the rows above each row, not measured again row by row.
	var kept_metrics: Dictionary = _row_metrics_helper.measured_rows()
	for row_data: EventRowData in changed:
		kept_metrics.erase(row_data.get_instance_id())
	_param_cursor = {}
	_rows_revision += 1
	_figure_content_width = -1.0
	if figure_mode:
		_figure_logical_width = FIGURE_PROBE_WIDTH
	_reflow_flat_rows(kept_metrics)
	return true


## Everything a rebuild does once the rows exist: flatten them (honouring folds and the lens),
## build the words of a small sheet, measure, number, restore the selection and hover flags, and
## ask for a draw. The one place both a full rebuild and a fold's reflow end up.
## `kept_metrics` (see EventSheetViewportRowMetrics.rebuild) are the measurements a fold keeps; a full rebuild keeps none.
func _reflow_flat_rows(kept_metrics: Dictionary = {}) -> void:
	_group_breadcrumb.invalidate()
	_flat_rows.clear()
	_flat_generation += 1
	# Live filter lens (the event-sheet "show only matching events" view): a non-mutating view
	# predicate - top-level rows whose subtree never mentions the term are skipped at
	# flatten time (the sheet itself is untouched; clearing the lens restores everything).
	_lens_hidden_count = 0
	var visible_roots: Array = _root_rows
	if not _lens_query.is_empty():
		visible_roots = []
		var lens_needle: String = _lens_query.to_lower()
		for root_candidate: EventRowData in _root_rows:
			var lens_matches: Array[Resource] = []
			_search_row_tree(root_candidate, lens_needle, lens_matches)
			if lens_matches.is_empty():
				# The count reports hidden EVENTS (what the user cares about); structural
				# rows (variable headers, spacers) hide silently alongside them.
				if root_candidate.source_resource is EventRow or root_candidate.source_resource is EventGroup:
					_lens_hidden_count += 1
			else:
				visible_roots.append(root_candidate)
	for row_data in visible_roots:
		_flatten_row(row_data, null)
	# Small/medium sheets build all spans up front (before metrics) so behavior is
	# byte-identical to the non-virtualized path. Large sheets keep spans lazy.
	if _flat_rows.size() <= EAGER_SPAN_LIMIT:
		for entry in _flat_rows:
			_row_builder._ensure_event_spans(entry.get("row"))
	_row_metrics_helper.rebuild(kept_metrics)
	_word_filler.restart()
	var event_numbers: Dictionary = event_numbers_for(_sheet.events if _sheet != null else [], _sheet.functions if _sheet != null else [])
	# The look that nests by lines numbers a pair's branches as events of their own, so the events after
	# a pair move down by the branches before them. Read off the whole tree, folded rows included, so a
	# fold never renumbers anything.
	var branch_shifts: Dictionary = _branch_number_shifts(event_numbers)
	var numbers_worn: Dictionary = {}
	for index in range(_flat_rows.size()):
		var line_row: EventRowData = _flat_rows[index].get("row")
		if line_row == null:
			continue
		# A ternary pair is ONE event drawn over several rows, so only the row it leads with wears the
		# gutter: the event number, the breakpoint dot, the bookmark pennant and the trace hit chip all
		# belong to the event, and repeating them down the pair would number a reading as an event.
		var gutter_owner: bool = line_row.ternary_anchor_uid.is_empty() or line_row.ternary_lead
		var state_uid: String = line_row.statement_uid()
		line_row.line_number = (index + 1) if gutter_owner else 0
		# A function's body rows read without being editable, so their number comes off the event
		# they read from.
		var numbered: Resource = line_row.source_resource if line_row.source_resource != null else line_row.reading_resource
		line_row.event_number = int(event_numbers.get(numbered.get_instance_id(), 0)) if (gutter_owner and numbered != null) else 0
		if event_number_base > 0 and line_row.event_number > 0:
			line_row.event_number += event_number_base - 1
		if branch_shifts.has(line_row.get_instance_id()):
			var shift: Array = branch_shifts[line_row.get_instance_id()]
			if line_row.row_type == EventRowData.RowType.GROUP:
				line_row.branch_number = int(shift[1])
			elif gutter_owner:
				line_row.event_number += int(shift[0]) if line_row.event_number > 0 else 0
			else:
				line_row.branch_number = int(shift[1])
		# One event wears its number once: the later rows of it (the step a function's head leads with, the
		# Local rows an event reads as) keep the number for the status line and Go to event, and the margin
		# leaves them bare.
		line_row.number_worn_above = line_row.event_number > 0 and numbers_worn.has(line_row.event_number)
		if line_row.event_number > 0:
			numbers_worn[line_row.event_number] = true
		if _breakpoint_rows.has(state_uid):
			line_row.breakpoint_enabled = gutter_owner and bool(_breakpoint_rows[state_uid])
		line_row.bookmark_enabled = gutter_owner and _bookmark_rows.has(state_uid)
		if _row_disabled_state.has(state_uid):
			line_row.disabled = bool(_row_disabled_state[state_uid])
	# The two notes that name a GUTTER NUMBER, filled now that the numbers exist: an unmatched
	# fence's "close after row N", and an Else row's "event N did not run". Both are no-ops on a
	# sheet that has neither, and both are safe to run again after a fold re-numbers the rows.
	_row_builder.apply_numbered_labels(_flat_rows)
	if _selected_row_index >= _flat_rows.size():
		_selected_row_index = _flat_rows.size() - 1
	# Re-derive the caret from the SELECTION when they disagree: after a delete/undo/fold the
	# numeric index can land on a row that isn't selected, so arrow keys and single-key verbs
	# then acted on a different row than the highlight showed. Keep the index when it already
	# points at a selected row (multi-select caret position is meaningful); otherwise snap it
	# to the first selected row.
	if not _selected_row_uids.is_empty():
		var caret_row: EventRowData = _flat_rows[_selected_row_index].get("row") if _selected_row_index >= 0 and _selected_row_index < _flat_rows.size() else null
		if caret_row == null or not _selected_row_uids.has(caret_row.statement_uid()):
			for index in range(_flat_rows.size()):
				var candidate: EventRowData = _flat_rows[index].get("row")
				if candidate != null and _selected_row_uids.has(candidate.row_uid):
					_selected_row_index = index
					break
	for index in range(_flat_rows.size()):
		var row_data_state: EventRowData = _flat_rows[index].get("row")
		if row_data_state == null:
			continue
		row_data_state.selected = _selected_row_uids.has(row_data_state.statement_uid())
		row_data_state.hovered = index == _hovered_row_index
	_refresh_resting_add_lines()
	_update_canvas_min_size()
	_layout_cache.clear()
	queue_redraw()
	rows_rebuilt.emit()


## In the look that nests by lines, a branch of a pair (and the run of actions after one) is an event
## of its own: it takes the next number in the sequence and every event after it moves down one. Answers
## {row instance id: [events before it that the sequence grew by, its own number]} for each row the
## numbering touches - a numbered row after a branch carries the growth, a branch row carries its number
## - and is empty when the look does not nest by lines or nothing branches. A walk of the whole tree in
## drawing order, folded rows included, so folding never renumbers anything.
func _branch_number_shifts(event_numbers: Dictionary) -> Dictionary:
	var shifts: Dictionary = {}
	_display_by_model = {}
	_branch_growth = 0
	var style: EventSheetEventStyle = _get_event_style()
	if style == null or not style.sub_event_strips:
		return shifts
	var state: Dictionary = {"grown": 0, "last": 0, "by_model": {}}
	_walk_branch_numbers(_root_rows, event_numbers, state, shifts)
	if int(state["grown"]) > 0:
		_display_by_model = state["by_model"]
		_branch_growth = int(state["grown"])
	return shifts


## The number each real event wears in the margin, by the number the sheet itself gives it. Empty (every
## event wears its own) unless the look nests by lines and a pair has branched.
var _display_by_model: Dictionary = {}
## How many places the numbering has grown by - the rows of pairs that took a number of their own.
var _branch_growth: int = 0


## The events the margin counts beyond the sheet's own: the total "event N of M" speaks of is the
## sheet's event count plus this.
func branch_growth() -> int:
	return _branch_growth


## The number the margin shows for the event the sheet numbers `model_number`: the same number, unless a
## pair's branches before it have taken places in the sequence.
func display_event_number(model_number: int) -> int:
	return int(_display_by_model.get(model_number, model_number))


## The number the sheet itself gives the event the margin shows as `display_number`: the inverse of
## display_event_number, 0 when that margin number is a branch (which has no event of its own).
func model_event_number(display_number: int) -> int:
	if _display_by_model.is_empty():
		return display_number
	for model_number: Variant in _display_by_model:
		if int(_display_by_model[model_number]) == display_number:
			return int(model_number)
	return 0


func _walk_branch_numbers(rows: Array, event_numbers: Dictionary, state: Dictionary, shifts: Dictionary) -> void:
	for row_data: EventRowData in rows:
		if row_data == null:
			continue
		var is_owner: bool = row_data.ternary_anchor_uid.is_empty() or row_data.ternary_lead
		var numbered: Resource = row_data.source_resource if row_data.source_resource != null else row_data.reading_resource
		if row_data.row_type == EventRowData.RowType.GROUP and row_data.source_resource is EventGroup:
			# A group takes a place in the margin sequence of its own, ahead of what it holds, the way
			# a branch does: the events after it move down one.
			state["grown"] = int(state["grown"]) + 1
			state["last"] = int(state["last"]) + 1
			shifts[row_data.get_instance_id()] = [int(state["grown"]), int(state["last"])]
		elif row_data.row_type == EventRowData.RowType.EVENT:
			var own: int = int(event_numbers.get(numbered.get_instance_id(), 0)) if (is_owner and numbered != null) else 0
			if own > 0:
				state["last"] = own + int(state["grown"])
				(state["by_model"] as Dictionary)[own] = int(state["last"])
				if int(state["grown"]) > 0:
					shifts[row_data.get_instance_id()] = [int(state["grown"]), 0]
			elif row_data.ternary_view and not is_owner:
				state["grown"] = int(state["grown"]) + 1
				state["last"] = int(state["last"]) + 1
				shifts[row_data.get_instance_id()] = [int(state["grown"]), int(state["last"])]
		_walk_branch_numbers(row_data.children, event_numbers, state, shifts)


## How many rows of this sheet are drawn red for an error or amber for a finding of the Doctor, folded
## ones included, a row that is both once. A count read off the rows the canvas
## already holds, so it can never disagree with what the sheet draws.
func attention_row_count() -> int:
	return _count_attention_rows(_root_rows)


func _count_attention_rows(rows: Array) -> int:
	var counted: int = 0
	for row_data: EventRowData in rows:
		if row_data == null:
			continue
		if not row_data.attention_note.is_empty() or not row_data.error_message.is_empty():
			counted += 1
		counted += _count_attention_rows(row_data.children)
	return counted


func _build_rows_from_sheet(sheet: EventSheetResource) -> Array[EventRowData]:
	var root_rows: Array[EventRowData] = []
	# A whole SCENE opened as one sheet: the scene's bar, then every script it uses under its own
	# object bar, each read by this very function. A composite has no events of its own, so the
	# registry it holds is cleared and stated here, once; a script of the scene clears and states
	# its own when it is read.
	if SceneSheetMarks.is_scene_sheet(sheet):
		EventSheetPatternFacts.clear(sheet)
		EventSheetViewportReadingRows.claim_patterns(sheet)
		EventSheetViewportReadingRows.claim_behavior_shape_patterns(sheet)
		return _build_scene_sheet_rows(sheet)
	# Per-sweep class-uid counters: same-named class blocks suffix "-2"/"-3" in build order.
	# Reset HERE (not lazily) so the suffixes stay stable across rebuilds.
	_row_builder._class_uid_counts.clear()
	# And the code echo's token colours, so a theme change reaches the next sweep's echoes.
	_row_builder._code_echo_palette.clear()
	# And the line each group declares itself on, which a head echoes at its right edge.
	_row_builder._group_declaration_lines.clear()
	# And which of the sheet's names may already be gone, so a removal row can echo the guard the
	# compiler writes for it.
	_row_builder._removal_guard_facts.clear()
	# And who owns each variable the sheet names, so a row that touches `hp` can lead with the
	# object that HAS an hp. Derived once per sweep: it reads the autoloads' scripts.
	_row_builder._variable_owner_catalog.clear()
	# And the networking and lighting mistakes, read from the whole sheet and then hung under
	# the rows they are about. Derived once per sweep for the same reason: each walks every row.
	_row_builder._sheet_findings_cache.clear()
	# And what the sweep asks over and over of a sheet that does not change under it.
	_row_builder._visibility_filters_by_sheet.clear()
	_row_builder._sub_event_ids_by_sheet.clear()
	_row_builder._declaration_memo.clear()
	# And which matches read as branches: the answer hangs on the menus and combos around the match,
	# which this sweep may read differently, and every edit's snapshot is a new match to ask about.
	_row_builder._branch_matches.clear()
	if sheet == null:
		return root_rows
	# ── The pattern registry ──────────────────────────────────────────────────────────────────
	# Claims live exactly as long as one row build, so they are forgotten here and filled again as
	# this sweep recognises them. Everything that talks ABOUT patterns - the chip on the owning
	# event, the hover evidence, Adopt behavior, the Doctor's smells - reads the claims rather than
	# re-deriving anything, and this is the one moment they are all keyed to. This is the last clear
	# of a sweep, so every claim made from the file is made AFTER it: the walk over the whole file
	# (EventSheetViewportReadingRows.ensure_claims) waits for the first reader, once, and the
	# nearest-in-family loop - a shape spread over a `for`, the compare inside it and the assignment
	# after - is claimed here. (Both used to be made before this line and thrown away by it.)
	EventSheetPatternFacts.clear(sheet)
	EventSheetViewportReadingRows.claim_godot_systems_patterns(sheet)
	EventSheetViewportReadingRows.claim_behavior_patterns(sheet)
	EventSheetViewportReadingRows.claim_behavior_shape_patterns(sheet)
	# Read the LEADING run of class scaffolding (prelude / annotations / host-binding) as the
	# sheet's HEAD: one band per line, so an opened .gd reads as its own first lines rather than as a
	# wall of boilerplate. The threshold is LINE-based, not row-based: the importer bundles a whole prelude into
	# ONE multi-line RawCodeRow, so requiring ≥3 boilerplate lines (rather than ≥2 rows) is what makes the
	# strip actually fire on real opened .gd files. The detector is conservative so real logic is never
	# swept in. Pure editor view-state: the underlying RawCodeRows are unchanged + still selected/edited
	# normally as the strip's children. Measure the run first (cheap, no row build) so a sub-threshold
	# prelude isn't built twice.
	# The notes written above a file's first line stay rows of their own above the head; they are not
	# part of it, but they must not hide it either - a head that follows a note is still the head.
	var leading_notes: int = 0
	while leading_notes < sheet.events.size() and sheet.events[leading_notes] is CommentRow:
		leading_notes += 1
	var scaffold_end: int = leading_notes
	var scaffold_lines: int = 0
	var scaffold_has_identity: bool = false
	while scaffold_end < sheet.events.size() \
			and ((sheet.events[scaffold_end] is RawCodeRow and is_scaffolding_code((sheet.events[scaffold_end] as RawCodeRow).code)) \
			or (sheet.events[scaffold_end] is CommentRow and scaffold_end > leading_notes)):
		for scaffold_line: String in (sheet.events[scaffold_end].code if sheet.events[scaffold_end] is RawCodeRow else "").split("\n"):
			# An identity line means this run IS the prelude, so even a lone `extends X` folds -
			# after the beginner-style lifts, that one line is often all that remains up top, and
			# a naked GDScript row there reads as unfinished business. A comment-only run still
			# needs the 3-line threshold (a short note is content, not scaffolding).
			if scaffold_line.strip_edges().begins_with("extends ") or scaffold_line.strip_edges().begins_with("class_name ") \
					or scaffold_line.strip_edges() == "@tool":
				scaffold_has_identity = true
		scaffold_lines += maxi((sheet.events[scaffold_end].code if sheet.events[scaffold_end] is RawCodeRow else "").split("\n").size(), 1)
		scaffold_end += 1
	# A note that ends the run belongs to what follows it, not to the head.
	while scaffold_end > leading_notes and sheet.events[scaffold_end - 1] is CommentRow:
		scaffold_end -= 1
		scaffold_lines -= 1
	var event_start: int = 0
	if scaffold_lines >= 3 or (scaffold_has_identity and scaffold_lines >= 1):
		var scaffold_rows: Array[EventRowData] = []
		for scaffold_index in range(leading_notes, scaffold_end):
			# Build through the shared dispatcher (not _row_builder._build_raw_code_row directly) so a compile-error
			# marker on a prelude block survives beside the head instead of being dropped.
			var child: EventRowData = _build_row_from_resource(sheet.events[scaffold_index], 1)
			if child != null:
				scaffold_rows.append(child)
		if not scaffold_rows.is_empty():
			# The head bar stays first, as it is on every opened script; the notes written above the file's first
			# line follow it, as rows of their own.
			root_rows.append_array(_row_builder.build_head_band_rows(sheet, scaffold_rows))
			for note_index: int in range(leading_notes):
				var note_row: EventRowData = _build_row_from_resource(sheet.events[note_index], 0)
				if note_row != null:
					root_rows.append(note_row)
			event_start = scaffold_end
	# A file whose head lines are not text of its own (a `.tres` sheet the compiler writes them for)
	# still opens on the one head bar: it is the sheet's name, kind and counts, not a line of the file.
	if event_start == 0 and (EventSheetViewportRowBuilder.opens_on_head_bar(sheet) or heads_unsaved_sheets):
		root_rows.append(_row_builder.build_sheet_head_bar_row(sheet))
		root_rows.append_array(_row_builder.build_migration_band_rows(sheet))
	# The declarations, under the head that names the file and above the events that use them:
	# first the globals this sheet only BORROWS (with a hairline closing that block), then the ones
	# it declares itself. A reader meets `Game.Score` where it is used, not only where it lives.
	root_rows.append_array(_row_builder.build_globals_used_here_rows(sheet))
	root_rows.append_array(_row_builder._build_global_variable_rows(sheet))
	# An Inspector-style sheet (inspector_variable_rows) reads a `##` line kept on its own above a plain
	# `var` as that variable's note, so the line is not listed twice. View only: the file keeps it.
	var inspector_rows: bool = _get_event_style().inspector_variable_rows
	var pending_doc: String = ""
	for entry_index in range(event_start, sheet.events.size()):
		var entry: Resource = sheet.events[entry_index]
		if entry is LocalVariable and _row_builder.hides_compiler_variable((entry as LocalVariable).name):
			pending_doc = ""
			continue
		if inspector_rows and entry is RawCodeRow and entry_index + 1 < sheet.events.size() \
				and _takes_doc_line(sheet.events[entry_index + 1]):
			var doc: String = EventSheetViewportRowBuilder.doc_comment_only_prose((entry as RawCodeRow).code)
			if not doc.is_empty():
				pending_doc = doc
				continue
		if entry is LocalVariable and not pending_doc.is_empty():
			var documented: EventRowData = _row_builder._build_tree_variable_row(entry as LocalVariable, 0, pending_doc)
			pending_doc = ""
			if documented != null:
				if not _row_diagnostics.is_empty():
					documented.error_message = str(_row_diagnostics.get(str(entry.get_instance_id()), ""))
				root_rows.append(documented)
			continue
		pending_doc = ""
		# A lifted MID-FILE function emits at its anchor slot, so the canvas splices the whole verb block
		# in HERE too: the vocabulary reads where it actually lives in the file instead of being hoisted
		# above everything. A missing verb keeps the anchor's muted "defined here" stub as the fallback.
		if entry is FunctionAnchorRow:
			var anchored: EventFunction = EventSheetViewportRowBuilder.find_function_by_name(
				sheet, (entry as FunctionAnchorRow).function_name
			)
			if anchored != null:
				root_rows.append_array(_row_builder.build_verb_block_rows(anchored, 0))
				continue
		var row_data: EventRowData = _build_row_from_resource(entry, 0)
		if row_data != null:
			root_rows.append(row_data)
	# A read-only preview reads its HEAD in the event-sheet grammar: one Include bar for the pack's
	# identity, the description once as a comment bar, then foldable Triggers / setting / state bars -
	# in place of the prelude, signal and variable rows that used to fill two and a half screens before
	# the first rule. Pure view, run over the already-built rows (the resources are untouched), and
	# BEFORE the fence pairing so a #region opened mid-file still walks a settled list.
	# A behaviour, a global or any other file of a pack reads in its file's own order instead, under
	# the title row an edited sheet has.
	var file_order: bool = EventSheetViewportRowBuilder.reads_in_file_order(sheet)
	if not file_order:
		root_rows = _row_builder.build_read_only_head_rows(root_rows, sheet)
	# Pair #region/#endregion fences into foldable ranges (view layer only; the
	# data model and emission stay flat). Runs before the footer so the trailing
	# "Add event…" row can never be swallowed by an unclosed fence.
	root_rows = _row_builder._pair_region_fences(root_rows)
	# A run of consecutive member variables sharing one `@export_group` wears the labelled,
	# foldable strip the sheet's own variables wear. After the fence pairing and the read-only head,
	# both of which walk a flat list of declarations and must not meet a strip in their place.
	root_rows = _row_builder.group_variable_rows_by_folder(root_rows, sheet)
	# The remaining verbs, in sheet.functions order - the compiler's trailing-functions section mirrored,
	# so a behaviour pack reads events-then-vocabulary exactly like its .gd. After the fence pairing (an
	# unclosed #region must not swallow the vocabulary) and before the footer.
	# An opened script writes its top-level `#` notes after those functions, at the very end of the
	# file, so the notes the rows end on wait until the verbs are in: a closing paragraph written
	# under the last function reads under it, not above it.
	var closing_notes: Array[EventRowData] = []
	if sheet != null and not sheet.external_source_path.is_empty():
		while not root_rows.is_empty() and root_rows[root_rows.size() - 1].indent == 0 \
				and root_rows[root_rows.size() - 1].source_resource is CommentRow:
			closing_notes.push_front(root_rows.pop_back())
	root_rows.append_array(_row_builder.build_trailing_verb_rows(sheet))
	# The paragraph the head bar's name card says as the file's description reads THERE, once: its row
	# stays off the canvas, and the card's Edit description… edits it. Pure view - the note is still in
	# sheet.events and the file.
	root_rows.append_array(closing_notes)
	var claimed_note: CommentRow = EventSheetViewportRowBuilder.claimed_description_note(root_rows)
	if claimed_note != null:
		root_rows.assign(root_rows.filter(func(note_row: EventRowData) -> bool:
			return note_row.indent != 0 or note_row.source_resource != claimed_note))
	# Every function reads where the file writes it; a read-only preview only drops the two helpers
	# its head already says (a constructor that stores its object, a test's harness). Pure view.
	if not file_order:
		root_rows = _row_builder.drop_said_helper_rows(root_rows, sheet)
	# The same events, re-grouped under headers by object / trigger / group. Display only - the
	# events array keeps its order, the file is never rewritten, and every event keeps its number.
	root_rows = _row_builder.arrange_rows(root_rows, sheet, arrangement_mode)
	# Verbs open by default; this re-folds only the ones the fence pairing just moved inside a #region
	# (or that sit inside a group), where the enclosing block owns the fold.
	_row_builder.fold_nested_verb_rows(root_rows)
	# A statement carrying a ternary reads as the sub-event pair an event sheet would draw,
	# never as an `if ... else` inside an action cell - on EVERY sheet, editable ones included, because
	# a sheet reader must never meet an `if ... else` in an action cell. Pure view over the
	# already-built rows: the resources, the emitted GDScript and the byte round-trip are untouched.
	# The pair changes how many ROWS one statement occupies, so every row it produces carries
	# `ternary_anchor_uid` and the interaction layer addresses the pair through that, as one statement.
	root_rows = _row_builder.expand_ternary_rows(root_rows)
	# Event-sheet-style trailing "Add event…" footer at the end of the sheet - not on a read-only
	# preview, where it is an offer the view cannot honour.
	if add_event_footer_wanted(sheet != null and not sheet.events.is_empty()) \
			and not (sheet != null and sheet.read_only):
		root_rows.append(_row_builder._build_add_event_footer_row(sheet, 0, "+ Add event…"))
	return root_rows


## The whole layout in one place: the scene's own bar, then one script's reading after another in
## tree order. Each member is read by the ordinary path, with `_sheet` pointed at it for the duration
## so every lens (the object map, the sheet's own functions) answers about the script being read
## rather than about the composite. Row uids are prefixed per member, because two scripts may well
## hold same-named blocks and a fold is remembered by uid.
func _build_scene_sheet_rows(sheet: EventSheetResource) -> Array[EventRowData]:
	var rows: Array[EventRowData] = []
	rows.append(_row_builder.build_scene_bar_row(sheet))
	var outer_sheet: EventSheetResource = _sheet
	var member_index: int = 0
	for entry: Variant in SceneSheetMarks.members_of(sheet):
		var member: Dictionary = entry
		var member_sheet: EventSheetResource = member.get("sheet") as EventSheetResource
		if member_sheet == null:
			continue
		_sheet = member_sheet
		var member_rows: Array[EventRowData] = _build_rows_from_sheet(member_sheet)
		_sheet = outer_sheet
		_prefix_scene_row_uids(member_rows, "scene%d_" % member_index)
		rows.append_array(member_rows)
		member_index += 1
	return rows


## A class written inside the file: the head, and under it the class's own members read by the
## ordinary row path with `_sheet` pointed at the class's body for the duration - so its variables are
## variable rows and its functions are function events, exactly as they would read in a file of their
## own. The members are READ here, not edited: their resources live in the class's body sheet, not in
## the sheet every edit commits to, so each is made inert (and its words are built now, while the body
## is the sheet they belong to). Uids carry the head's, so a member's fold never aliases the file's.
func _build_inner_class_row(inner: InnerClassRow, indent: int) -> EventRowData:
	var row_data: EventRowData = _row_builder.build_inner_class_head(inner, indent)
	if inner.body == null:
		return row_data
	var outer_sheet: EventSheetResource = _sheet
	# Read as a read-only sheet is: nothing here can be added to, so no row offers to.
	var body_read_only: bool = inner.body.read_only
	inner.body.read_only = true
	_sheet = inner.body
	_row_builder.inner_class_object = inner.inner_class_name()
	# The builder derives "the sheet's variables" and "the sheet's findings" once per sweep. Asked
	# while the body stands in for the sheet, they would answer for the class - and stay cached for
	# the file's own rows built after it, so every member the file declares read as "not a variable".
	# The body gets answers of its own, and the file's are put back untouched.
	var outer_catalog: Dictionary = _row_builder._variable_owner_catalog
	var outer_findings: Dictionary = _row_builder._sheet_findings_cache
	_row_builder._variable_owner_catalog = {}
	_row_builder._sheet_findings_cache = {}
	var members: Array[EventRowData] = []
	for entry: Variant in inner.body.events:
		if entry is FunctionAnchorRow:
			var anchored: EventFunction = EventSheetViewportRowBuilder.find_function_by_name(
				inner.body, (entry as FunctionAnchorRow).function_name)
			if anchored != null:
				members.append_array(_row_builder.build_verb_block_rows(anchored, 0))
				continue
		var member: EventRowData = _build_row_from_resource(entry as Resource, 0)
		if member != null:
			members.append(member)
	members.append_array(_row_builder.build_trailing_verb_rows(inner.body))
	for member: EventRowData in members:
		_read_inner_class_member(member, indent + 1)
	_sheet = outer_sheet
	_row_builder.inner_class_object = ""
	_row_builder._variable_owner_catalog = outer_catalog
	_row_builder._sheet_findings_cache = outer_findings
	inner.body.read_only = body_read_only
	_prefix_scene_row_uids(members, row_data.row_uid + "/")
	row_data.children = members
	row_data.folded = bool(_fold_state.get(row_data.row_uid, false))
	return row_data


## One member row of a class, and everything under it: moved under the class head, its words built
## while the body is the sheet, and made inert.
func _read_inner_class_member(member: EventRowData, depth: int) -> void:
	member.indent += depth
	member.frame_indent += depth if member.frame_color.a > 0.0 else 0
	_row_builder._ensure_event_spans(member)
	for child: EventRowData in member.children:
		_read_inner_class_member(child, depth)
	member.reading_resource = member.source_resource if member.source_resource != null else member.reading_resource
	member.source_resource = null


## Whether a `##` line written above `entry` is read as its note on an Inspector-style sheet: a plain
## variable row the view lists, with no description of its own to say instead.
func _takes_doc_line(entry: Resource) -> bool:
	var variable: LocalVariable = entry as LocalVariable
	if variable == null or _row_builder.hides_compiler_variable(variable.name):
		return false
	if variable.onready or not variable.description.strip_edges().is_empty():
		return false
	return not (variable.attributes is Dictionary \
		and not str((variable.attributes as Dictionary).get("tooltip", "")).strip_edges().is_empty())


## Makes one member's row uids its own, children included.
func _prefix_scene_row_uids(rows: Array[EventRowData], prefix: String) -> void:
	for row_data: EventRowData in rows:
		row_data.row_uid = prefix + row_data.row_uid
		if not row_data.ternary_anchor_uid.is_empty():
			row_data.ternary_anchor_uid = prefix + row_data.ternary_anchor_uid
		_prefix_scene_row_uids(row_data.children, prefix)


func _row_is_add_event_footer(row_data: EventRowData) -> bool:
	return row_data != null and row_data.row_uid.begins_with("add_event_footer_")


## "+ Add..." at the right of an event's add line, or "+ Add to 'name'..." at the right of a block's
## foot: selects the event (or the block the foot closes) and asks the dock for the small menu of what
## it can gain, at the pointer. The links add no power the picker and the row menu lack - they put
## the doors where the reader is looking.
func open_add_menu_for(row_index: int) -> void:
	var target_index: int = row_index
	var row_data: EventRowData = _row_at(row_index)
	var owner_resource: Resource = null
	if _row_is_add_event_footer(row_data):
		for span: EventSheetSemanticSpan in row_data.spans:
			if span != null and span.metadata is Dictionary and (span.metadata as Dictionary).get("add_event_owner") is Resource:
				owner_resource = (span.metadata as Dictionary)["add_event_owner"] as Resource
				break
		var entry: Variant = _flat_rows[row_index] if row_index >= 0 and row_index < _flat_rows.size() else null
		var head_row: Variant = (entry as Dictionary).get("parent", null) if entry is Dictionary else null
		target_index = -1
		for candidate: int in range(_flat_rows.size()):
			if _row_at(candidate) == head_row:
				target_index = candidate
				break
	var target: EventRowData = _row_at(target_index)
	if target == null:
		return
	_select_from_click(target_index, -1, false)
	add_menu_requested.emit(target, owner_resource, DisplayServer.mouse_get_position())


## The param KEY holding that first Color literal ("" when none) - needed to write a picked colour back.
## The colour square under a logical point on one span: {mark, rect, index}, or {} when the point is on
## none. `whole_value` also counts the value's own words beside the square (the hover and the menu use
## them; a click on the words is the ordinary edit, so the click does not).
static func colour_square_at(metadata: Dictionary, logical_position: Vector2, whole_value: bool = false) -> Dictionary:
	var rects: Variant = metadata.get("colour_value_rects" if whole_value else "colour_square_rects")
	var marks: Variant = metadata.get("colour_square_marks")
	if not (rects is Array) or not (marks is Array):
		return {}
	for index: int in range(mini((rects as Array).size(), (marks as Array).size())):
		if ((rects as Array)[index] as Rect2).has_point(logical_position):
			return {"mark": (marks as Array)[index], "rect": ((metadata.get("colour_square_rects") as Array)[index] as Rect2), "index": index}
	return {}


## Everything the dock needs to work on one colour square: the thing it edits (a variable, or an action or
## condition and the parameter the value fills), the text the file holds, where the square is on screen,
## and whether a pick may replace the value (a folded expression is read, never overwritten).
func colour_request_for(row_data: EventRowData, metadata: Dictionary, found: Dictionary) -> Dictionary:
	if row_data == null or found.is_empty():
		return {}
	var mark: Dictionary = found["mark"]
	var kind: String = str(metadata.get("kind", ""))
	var target: Resource = null
	if kind == "variable":
		target = row_data.source_resource
	elif row_data.source_resource is EventRow or row_data.source_resource is EventFunction:
		target = (ace_owner(row_data.source_resource).trigger if ace_owner(row_data.source_resource) != null else null) if kind == "trigger" \
			else _resolve_ace_resource(row_data.source_resource, "action" if kind == "action" else "condition", int(metadata.get("ace_index", -1)))
	if target == null:
		return {}
	var zoom: float = maxf(_zoom_factor, 0.001)
	var rect: Rect2 = found["rect"]
	# Where the picker opens, in the coordinates a window opens in: the screen's, unless the editor embeds it.
	var on_screen: Rect2 = get_global_transform() * Rect2(rect.position * zoom, rect.size * zoom)
	on_screen.position += get_screen_position() - get_global_position()
	return {"target": target, "param": str(mark.get("param", "")), "variable": str(mark.get("variable", "")),
		"raw": str(mark.get("raw", "")), "alpha_slot": bool(mark.get("alpha_slot", true)),
		"editable": bool(mark.get("editable", true)), "anchor": Rect2i(on_screen), "kind": kind,
		"row_data": row_data, "span_metadata": metadata}

# uid (str instance id) -> error message, from set_row_diagnostics(). Re-applied to row_data
# on every rebuild so the marker survives edits/scrolling (the "error → row" deep-link).
var _row_diagnostics: Dictionary = {}
var _first_diagnostic_uid: String = ""
# Live event trace: uid set of events that fired in the latest streamed frame (transient highlight).
var _fired_uids: Dictionary = {}
# uid -> pulse intensity (1.0 on fire, decayed toward 0 in _process) - the fade that makes
# a fire read as a flash instead of a hard blink.
var _fired_intensity: Dictionary = {}
const FIRING_FADE_SECONDS := 0.6
# The rows that arrived as a worked example, by event uid: the dashed tune-me marks under their
# literals. Session-only and view-only, exactly like the trace highlight above - nothing about a
# worked example is written into the sheet, so the marks survive scrolling and edits but never a
# reopen, and a `.gd` still round-trips byte for byte.
var _tunable_uids: Dictionary = {}


func _build_row_from_resource(entry: Resource, indent: int) -> EventRowData:
	if entry == null:
		return null
	# A behaviour shows its host ONCE, on the `host` variable row where the file declares it. The
	# generated `_enter_tree` that binds it is not a second row: the title's hover already says what
	# the behaviour works on. The block stays in the sheet and is emitted as before, so the file still
	# round-trips byte for byte; one that fails to compile keeps its row so the error has a place.
	if entry is RawCodeRow and not _row_diagnostics.has(str(entry.get_instance_id())) \
			and not EventSheetViewportRowBuilder.host_binding_class((entry as RawCodeRow).code).is_empty():
		return null
	# A state machine is ONE row. The enum row stands for it, and the declarations that only serve it
	# (the state variable, the previous state, the entered time, the state_changed signal) are not drawn:
	# they stay in the code, and the state row's own card lists them.
	if (entry is LocalVariable or entry is SignalRow) and EventSheetStateFacts.hides_declaration(_sheet, entry):
		return null
	var row_data: EventRowData = null
	var drawn_machine: Dictionary = EventSheetStateFacts.machine_for_enum(_sheet, entry) if entry is EnumRow else {}
	if not drawn_machine.is_empty():
		row_data = _row_builder.build_state_row(drawn_machine, indent)
	elif entry is EventGroup:
		row_data = _row_builder._build_group_row(entry as EventGroup, indent)
	elif entry is CommentRow:
		row_data = _row_builder._build_comment_row(entry as CommentRow, indent)
	elif entry is LocalVariable:
		row_data = _row_builder._build_tree_variable_row(entry as LocalVariable, indent)
	elif entry is RawCodeRow:
		row_data = _row_builder._build_raw_code_row(entry as RawCodeRow, indent)
		if (entry as RawCodeRow).code.contains("func _on_"):
			load("res://addons/eventsheet/editor/interaction/unrun_findings.gd").stamp_block(_row_builder, row_data, entry)
	elif entry is EnumRow:
		row_data = _row_builder._build_enum_row(entry as EnumRow, indent)
	elif entry is SignalRow:
		row_data = _row_builder._build_signal_row(entry as SignalRow, indent)
	elif entry is CustomBlockRow:
		row_data = _row_builder._build_custom_block_row(entry as CustomBlockRow, indent)
	elif entry is MomentBlockRow:
		row_data = _row_builder._build_moment_block_row(entry as MomentBlockRow, indent)
	elif entry is CollectionDeclRow:
		row_data = _row_builder._build_collection_decl_row(entry as CollectionDeclRow, indent)
	elif entry is FunctionAnchorRow:
		row_data = _row_builder._build_function_anchor_row(entry as FunctionAnchorRow, indent)
	elif entry is InnerClassRow:
		row_data = _build_inner_class_row(entry as InnerClassRow, indent)
	elif entry is EventRow:
		row_data = _row_builder._build_event_row(entry as EventRow, indent)
	if row_data != null and not _row_diagnostics.is_empty():
		row_data.error_message = str(_row_diagnostics.get(str(entry.get_instance_id()), ""))
	if row_data != null and entry is EventRow and (not _fired_uids.is_empty() or not _fired_intensity.is_empty()):
		row_data.firing = _fired_uids.has((entry as EventRow).event_uid)
		row_data.firing_intensity = float(_fired_intensity.get((entry as EventRow).event_uid, 0.0))
	if row_data != null and entry is EventRow and not _tunable_uids.is_empty():
		row_data.tunable = _tunable_uids.has((entry as EventRow).event_uid)
	return row_data


## Paints per-row error markers from EventSheetDiagnostics (each: {uid, message, suggestion}).
## Returns the number of distinct flagged rows; re-applied on every rebuild. Replaces the prior
## set, so passing [] clears it.
##
## A set that equals the one already painted changes nothing on screen, so the rows are NOT rebuilt:
## the usual save finds no problems on a sheet that had none, and rebuilding every row for that cost
## 13 s of a 14.4 s save on the 1,492-row pathfinding pack. Rows built since the last set already
## carry their marks (_build_row_from_resource re-applies the map), so equal maps mean equal rows.
func set_row_diagnostics(diagnostics: Array) -> int:
	var next: Dictionary = {}
	var first_uid: String = ""
	for diagnostic in diagnostics:
		if not (diagnostic is Dictionary):
			continue
		var uid: String = str((diagnostic as Dictionary).get("uid", ""))
		if uid.is_empty() or next.has(uid):
			continue
		var message: String = str((diagnostic as Dictionary).get("message", ""))
		var suggestion: String = str((diagnostic as Dictionary).get("suggestion", ""))
		next[uid] = message + ("  " + suggestion if not suggestion.is_empty() else "")
		if first_uid.is_empty():
			first_uid = uid
	var changed: bool = next != _row_diagnostics
	_row_diagnostics = next
	_first_diagnostic_uid = first_uid
	if changed:
		_refresh_rows()
	return _row_diagnostics.size()


func clear_row_diagnostics() -> void:
	if _row_diagnostics.is_empty():
		return
	_row_diagnostics.clear()
	_first_diagnostic_uid = ""
	_refresh_rows()


## Live event trace: highlights the rows whose events fired in the latest streamed frame. Updates
## the existing rows + redraws (no full rebuild) since it arrives ~every 0.25s during a debug run.
func set_fired_events(uids: PackedStringArray) -> void:
	_fired_uids.clear()
	for uid: String in uids:
		_fired_uids[uid] = true
		_fired_intensity[uid] = 1.0
	_apply_firing_to_rows()
	queue_redraw()


## The tune-me marks: the rows named here arrived as a worked example, so every literal in them is
## dashed to say it is the example's value and not an answer. ADDS to what is already marked, because
## a reader who inserts two examples is reading both of them.
##
## Nothing is stored - a row is marked while this session has it on screen, and a reopened sheet has
## no marks at all, which is the honest state: by then the values are the reader's own.
func set_tunable_events(uids: PackedStringArray) -> void:
	if uids.is_empty():
		return
	for uid: String in uids:
		if not uid.strip_edges().is_empty():
			_tunable_uids[uid] = true
	_apply_tunable_to_rows()
	queue_redraw()


## Whether a row is currently marked as a worked example's, by its event uid. The one read of the
## set, so a test asks the viewport rather than reaching into it.
func is_event_tunable(uid: String) -> bool:
	return _tunable_uids.has(uid)


## Drops every tune-me mark. Called by set_sheet when this pane is handed a DIFFERENT sheet, which is
## what stops the marks outliving the reading they belong to: nothing about them is written to a
## file, so the moment the rows they described are off screen they are the wrong answer.
func clear_tunable_events() -> void:
	if _tunable_uids.is_empty():
		return
	_tunable_uids.clear()
	_apply_tunable_to_rows()
	queue_redraw()


func _apply_tunable_to_rows() -> void:
	for entry: Dictionary in get_flat_rows():
		var row_data: EventRowData = entry.get("row")
		if row_data != null and row_data.source_resource is EventRow:
			row_data.tunable = _tunable_uids.has((row_data.source_resource as EventRow).event_uid)


## Fades every pulse toward 0 and repaints while any is alive; an event still firing gets
## re-bumped to 1.0 by each streamed batch, so sustained fire holds near full glow while a
## stopped one fades out over FIRING_FADE_SECONDS.
func _decay_firing(delta: float) -> void:
	var faded: Array = []
	# Reduced Motion: a stopped event stops glowing on the same frame instead of over a second.
	# The mark still appears while the event fires - it just never animates.
	if EventSheetAccessibility.reduced_motion():
		delta = FIRING_FADE_SECONDS
	for uid: Variant in _fired_intensity:
		var next_intensity: float = float(_fired_intensity[uid]) - delta / FIRING_FADE_SECONDS
		if next_intensity <= 0.0:
			faded.append(uid)
		else:
			_fired_intensity[uid] = next_intensity
	for uid: Variant in faded:
		_fired_intensity.erase(uid)
	_apply_firing_to_rows()
	queue_redraw()


func _apply_firing_to_rows() -> void:
	for entry: Dictionary in get_flat_rows():
		var row_data: EventRowData = entry.get("row")
		if row_data != null and row_data.source_resource is EventRow:
			var uid: String = (row_data.source_resource as EventRow).event_uid
			row_data.firing = _fired_uids.has(uid)
			row_data.firing_intensity = float(_fired_intensity.get(uid, 0.0))


## Reveals (unfolds ancestors) + selects the first flagged row, so a failed compile lands you
## straight on the offending event instead of leaving you to hunt. False if nothing is flagged.
func reveal_and_select_first_diagnostic() -> bool:
	if _first_diagnostic_uid.is_empty():
		return false
	for entry: Dictionary in get_flat_rows():
		var row_data: EventRowData = entry.get("row")
		if row_data != null and row_data.source_resource != null and str(row_data.source_resource.get_instance_id()) == _first_diagnostic_uid:
			reveal_resource(row_data.source_resource)
			select_resource(row_data.source_resource)
			return true
	return false


## True when a top-level GDScript block is pure class SCAFFOLDING - the structural boilerplate a
## behaviour / custom-node / family sheet always carries (class prelude, `## …` doc + `## @ace_*`
## annotations, a `const X := preload(…)` import, the generated host-binding `_enter_tree`, blank
## separators) rather than game LOGIC.
## Drives both type-aware styling (scaffolding rendered muted) and the leading-run collapse below, so an
## opened .gd reads as logic instead of boilerplate. Pure + static so the classification is unit-testable
## without standing up the viewport. CONSERVATIVE by design: any line that isn't recognizably scaffolding
## makes the whole block "logic", so real code is never mistaken for boilerplate and hidden.
static func is_scaffolding_code(code: String) -> bool:
	for raw_line: String in code.split("\n"):
		var line: String = raw_line.strip_edges()
		if line.is_empty():
			continue  # blank separator
		# Prelude declarations + any comment. Plain `#` counts as well as `##`: a hand-written
		# script almost always opens with a `#` file-header comment, and while only `##` was
		# accepted that one line made the whole prelude "real content" - so every such file
		# opened with its header, @tool, class_name and extends showing as a GDScript block
		# instead of the collapsed Class setup strip. A comment is never logic.
		if line.begins_with("class_name ") or line.begins_with("extends ") \
				or line.begins_with("@icon") or line.begins_with("@tool") or line.begins_with("#"):
			continue
		# A PRELOADED constant is an import rather than logic: `const Lib := preload("res://…")` is
		# how one file names another, and it sits up in the prelude for exactly that reason. Only a
		# const whose value is a preload - `const SPEED := 200.0` is a number the game plays by and
		# stays content, which is what keeps this as conservative as the rest of the list.
		if line.begins_with("const ") and line.contains("preload("):
			continue
		# The generated host binding (behaviour sheets): `func _enter_tree(): host = get_parent() as X`.
		if line.begins_with("func _enter_tree") or line.begins_with("host = get_parent"):
			continue
		return false  # any other statement is real content → treat the whole block as logic
	return true


func _build_action_line_reservations(
	row_data: EventRowData,
	action_lane_rect: Rect2,
	font: Font,
	font_size: int
) -> Dictionary:
	var reservations: Dictionary = {}
	if action_lane_rect.size == Vector2.ZERO or row_data == null:
		return reservations
	var action_lane_padding: float = float(_get_event_style().action_lane_padding)
	for span_index in range(row_data.spans.size()):
		var span: EventSheetSemanticSpan = row_data.spans[span_index]
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if _row_builder._resolve_span_lane(span) != "action" or not bool(metadata.get("align_right", false)):
			continue
		var display_text: String = span.text
		var span_width: float = _row_builder._measure_span_width(span, display_text, font, font_size)
		var span_x: float = max(
			action_lane_rect.position.x + action_lane_padding,
			action_lane_rect.end.x - action_lane_padding - span_width - 2.0
		)
		var line_index: int = int(metadata.get("line_index", 0))
		var current_start: float = float(reservations.get(line_index, action_lane_rect.end.x - action_lane_padding))
		reservations[line_index] = min(current_start, span_x)
	return reservations


func _get_condition_track_start(
	row_data: EventRowData,
	default_x: float,
	condition_lane_rect: Rect2
) -> float:
	if row_data == null or row_data.row_type != EventRowData.RowType.EVENT or condition_lane_rect.size.x <= 0.0:
		return default_x
	return max(default_x, condition_lane_rect.position.x + float(_get_event_style().condition_lane_padding))


func _flatten_row(row_data: EventRowData, parent_row: EventRowData) -> void:
	_flat_rows.append({"row": row_data, "parent": parent_row})
	if parent_row != null:
		row_data.inside_event = parent_row.row_type == EventRowData.RowType.EVENT or row_data.event_local
	else:
		row_data.inside_event = row_data.event_local
	# A local declared in an event's body is one tight line at its step, never a card of its own: in
	# a look that nests by lines it stands on the sheet with no band and no gap round it.
	if row_data.inside_event and row_data.variable_card and _get_event_style().sub_event_strips:
		row_data.variable_card = false
		row_data.height_scale = 1.0
	if row_data.folded:
		return
	for child in row_data.children:
		_flatten_row(child, row_data)


## Identity context for the pinned column header: behavior sheets show their host class so
## it is always visible what the conditions/actions act on.
func get_host_context_label() -> String:
	if _sheet != null and _sheet.behavior_mode:
		return " - host: %s" % _sheet.host_class
	return ""

# ── Row metrics (per-row top/height vertical layout; see EventSheetViewportRowMetrics) ──
var _row_metrics_helper: EventSheetViewportRowMetrics = EventSheetViewportRowMetrics.new()
# ── Sticky group breadcrumb (a draw pass pinned at the scroll offset; see its file) ──
var _group_breadcrumb: EventSheetViewportGroupBreadcrumb = EventSheetViewportGroupBreadcrumb.new()
var _corner_links: EventSheetViewportCornerLinks = EventSheetViewportCornerLinks.new()

# ── Live values (rung 3): inline chips next to variable rows (see EventSheetViewportLiveValuesHelper) ──
var _live_values_helper: EventSheetViewportLiveValuesHelper = EventSheetViewportLiveValuesHelper.new()

# ── Hover tooltips (ACE/function descriptions + GDScript codegen preview; see EventSheetViewportTooltipHelper) ──
var _tooltip_helper: EventSheetViewportTooltipHelper = EventSheetViewportTooltipHelper.new()

# ── Empty state (getting-started overlay drawn over a sheet with no authored rows; see EventSheetViewportEmptyStateHelper) ──
var _empty_state_helper: EventSheetViewportEmptyStateHelper = EventSheetViewportEmptyStateHelper.new()


## Streamed name->value frame (debug runs). Redraws value chips on variable rows. `instance` names
## which running copy of the game it came from, "" for a lone run.
func set_live_values(values: Dictionary, instance: String = "") -> void:
	_live_values_helper.set_live_values(values, instance)


## The run ended: nothing streamed is live any more, so the chips go.
func clear_live_values() -> void:
	_live_values_helper.clear_live_values()


## The "= value" chip for a row, or "" (variable rows whose name has a live frame).
func live_value_chip_for(row_data: EventRowData) -> String:
	return _live_values_helper.chip_for(row_data)


## Figure mode: this viewport is a read-only doc illustration, not an editing surface.
## Suppresses the footer CTA, ALL pointer interaction, the per-frame scroll poll, and sizes the
## canvas to its rows instead of filling the host - in BOTH axes.
##
## Turning it on is more than a flag: the shipped defaults actively fight a figure (focus is
## FOCUS_ALL, the mouse filter is STOP, a right-press grabs focus before any hit test, Ctrl+wheel
## zooms, and _ready re-enables processing). Every one of those is handled here or in the place
## that would undo it, so a host only ever calls this one method.
func set_figure_mode(enabled: bool) -> void:
	if figure_mode == enabled:
		return
	figure_mode = enabled
	if enabled:
		# Inline editing off (the one thing companion_mode already gated), footers off - an
		# illustration must never offer "+ Add event…".
		companion_mode = true
		show_add_event_footers = false
		set_process(false)
	else:
		companion_mode = false
		show_add_event_footers = true
		_figure_logical_width = FIGURE_PROBE_WIDTH
		if is_inside_tree():
			set_process(true)
	_figure_content_width = -1.0
	_configure_viewport()
	_refresh_rows()


## An explicit logical width for a figure, instead of the measured content width. Pass a value
## <= 0 to go back to measuring. Figure mode only; the editing surface always fills its host.
func set_figure_width_override(width: float) -> void:
	_figure_width_override = width
	_figure_content_width = -1.0
	if figure_mode:
		_update_canvas_min_size()


## A CEILING on a figure's measured width. Content that wants more room than its host has wraps
## inside the host rather than overflowing it - which is what the same rows do in the reader's own
## sheet at that width. Pass a value <= 0 to remove the ceiling. Figure mode only.
func set_figure_max_width(width: float) -> void:
	if is_equal_approx(_figure_max_width, width):
		return
	_figure_max_width = width
	if figure_mode:
		_update_canvas_min_size()


## The measured height of the rows, ignoring the host-fill and the 240 px editor floor.
func content_height() -> float:
	return _row_metrics_helper.total_height()


## The measured width of the widest row, ignoring the 640 px canvas floor. Figures in narrow
## hosts (the ACE picker panel, a side dock) depend on this; without it every figure is >= 640 px.
func content_width() -> float:
	if _figure_content_width < 0.0:
		_figure_content_width = _row_metrics_helper.natural_content_width()
	return _figure_content_width


func _update_canvas_min_size() -> void:
	if figure_mode:
		_update_figure_min_size()
		return
	var zoom: float = max(_zoom_factor, 0.001)
	var canvas_width: float = max(_get_scroll_width(), canvas_width_floor * zoom)
	var total_height: float = _row_metrics_helper.total_height()
	var target_size: Vector2 = Vector2(
		canvas_width,
		max(total_height * zoom, max(_get_viewport_height(), 240.0))
	)
	custom_minimum_size = target_size
	update_minimum_size()
	if size != target_size:
		set_size(target_size)


## A figure's canvas is its CONTENT in both axes: no host fill, no 240 px height floor, no
## 640 px width floor. Row heights wrap to the canvas width, so the width has to settle before
## the height is read - hence the rebuild when the settled width differs from the probe.
func _update_figure_min_size() -> void:
	var zoom: float = max(_zoom_factor, 0.001)
	var width: float = maxf(_figure_width_override, 1.0)
	if _figure_width_override <= 0.0:
		# The measurement is taken at the current logical width (object columns scale with the
		# lane), so measuring once at the probe width and settling there under-reports. Re-measure
		# at the width just chosen until it stops moving - two passes in practice, bounded so a
		# pathological row can never spin here.
		width = 1.0
		for _pass in range(FIGURE_SETTLE_PASSES):
			# Widest measurement wins, so the settle can only grow. Taking the LAST measurement
			# instead lets two widths trade places forever and leaves the figure at whichever the
			# bound happened to stop on - which is how a cell ends up one pixel short and wraps.
			width = maxf(width, content_width())
			if is_equal_approx(width, _figure_logical_width):
				break
			_figure_logical_width = width
			_figure_content_width = -1.0
			_row_metrics_helper.rebuild()
		# The settle's answer IS the content width, so content_width() reports what the figure
		# settled on rather than whichever pass happened to be measured last.
		_figure_content_width = width
		if _figure_max_width > 0.0:
			width = minf(width, _figure_max_width)
	if not is_equal_approx(width, _figure_logical_width):
		_figure_logical_width = width
		_row_metrics_helper.rebuild()
	var target_size: Vector2 = Vector2(width * zoom, maxf(_row_metrics_helper.total_height() * zoom, 1.0))
	custom_minimum_size = target_size
	update_minimum_size()
	if size != target_size:
		set_size(target_size)


## `direction` +1 zooms one step in, -1 one step out, keeping the point under the mouse still.
func _apply_zoom_delta(direction: int, anchor_position: Vector2) -> void:
	var scroll: ScrollContainer = _get_scroll_container()
	var old_zoom: float = _zoom_factor
	set_zoom_factor(EventSheetPalette.step_sheet_zoom(_zoom_factor, direction))
	if scroll == null or is_equal_approx(old_zoom, _zoom_factor):
		return
	if anchor_position.x < 0.0 or anchor_position.y < 0.0:
		return
	var logical_anchor_x: float = (float(scroll.scroll_horizontal) + anchor_position.x) / old_zoom
	var logical_anchor_y: float = (float(scroll.scroll_vertical) + anchor_position.y) / old_zoom
	scroll.scroll_horizontal = max(int(round(logical_anchor_x * _zoom_factor - anchor_position.x)), 0)
	scroll.scroll_vertical = max(int(round(logical_anchor_y * _zoom_factor - anchor_position.y)), 0)


## THE BAND AT THE TOP OF THE SHEET, in logical canvas pixels: what the rows owe the two corner
## links before the first of them starts. Zero on a sheet that carries no links - an illustration,
## and anything being read rather than edited - so a figure is exactly as tall as its rows and a
## read-only preview starts where it always did.
##
## A theme that folds the workspace bands away (fold_workspace_bands) draws no links, so the sheet
## owes them nothing; it keeps only the canvas's own top padding, the air the design leaves between
## the toolbar and the class head. A figure is still exactly as tall as its rows.
func content_top_offset() -> float:
	if workspace_bands_folded():
		return 0.0 if figure_mode else FOLDED_CANVAS_TOP_PADDING
	if not EventSheetViewportCornerLinks.shown_on(self):
		return 0.0
	return EventSheetViewportCornerLinks.band_height(EventSheetPalette.resolve_font_size(_get_font_size(), -1))


## True when the sheet's theme folds the bands between the toolbar and the sheet away
## (fold_workspace_bands): no corner links and the top padding alone.
func workspace_bands_folded() -> bool:
	return _editor_style != null and _editor_style.fold_workspace_bands


## Whether a trailing "+ Add event…" row closes a body (the sheet, a group, a verb) that does or does
## not hold events yet. A theme that folds the workspace bands away (fold_workspace_bands) draws none
## under a body that already has events - its events offer Add on hover, so the sheet ends on its last
## row - and keeps it on an empty body, where it is the only way in.
##
## A GROUP is the exception in the look that nests by lines: it closes every time with its foot ("Add
## event to 'name'" and "+ Add to 'name'..."), so the end of a block can always be found, whatever it holds.
func add_event_footer_wanted(has_events: bool, closes_a_group: bool = false) -> bool:
	if not show_add_event_footers:
		return false
	if closes_a_group and _get_event_style() != null and _get_event_style().sub_event_strips:
		return true
	return not has_events or not workspace_bands_folded()


func _to_logical_position(position: Vector2) -> Vector2:
	return position / max(_zoom_factor, 0.001)


## The narrowest the canvas sits at (what a narrow dock scrolls sideways across), and the narrowest a row is
## laid out to even when less than that is visible, so the lanes keep room for their words.
const CANVAS_WIDTH_FLOOR := 640.0
const LAYOUT_WIDTH_FLOOR := 480.0


func _get_logical_canvas_width() -> float:
	# A figure lays out at its own settled width - the 640 px floor below is exactly what a
	# narrow host (a picker panel, a side dock) cannot afford.
	if figure_mode:
		return maxf(_figure_logical_width, 1.0)
	var zoom: float = max(_zoom_factor, 0.001)
	# The canvas never SITS narrower than 640 px (a narrow dock scrolls sideways), but its rows are laid out
	# to the width the reader can see: a note or an action wrapped to the full 640 ran under the visible
	# edge and was cut mid-word. Only while the canvas is at its floor; above it nothing changes.
	if size.x <= CANVAS_WIDTH_FLOOR * zoom + 0.5:
		return maxf(_get_scroll_width(), LAYOUT_WIDTH_FLOOR) / zoom
	return maxf(size.x, _get_scroll_width()) / zoom


func _select_row(row_index: int, span_index: int = -1) -> void:
	_branch_focus_uid = ""
	# The param cursor is bound to the previously selected row's values - moving selection drops it.
	_param_cursor = {}
	# Selection state is delegated so event-body selection can include descendant
	# rows without duplicating toggle/anchor bookkeeping in multiple call sites.
	var selection_state: Dictionary = _selection_helper.build_single_selection(
		_flat_rows,
		row_index,
		span_index,
		_focused_lane,
		_collect_descendant_row_uids,
		_resolve_lane_for_row
	)
	_selected_row_uids = selection_state.get("selected_row_uids", {}).duplicate(true)
	_selected_span_indices = selection_state.get("selected_span_indices", {}).duplicate(true)
	# Non-toggle single selection replaces the whole selection set, so any span-only
	# provenance from a prior Ctrl-toggle is no longer meaningful.
	_span_only_row_uids.clear()
	_selected_row_index = int(selection_state.get("selected_row_index", -1))
	_selected_span_index = int(selection_state.get("selected_span_index", -1))
	_selection_anchor_index = int(selection_state.get("selection_anchor_index", -1))
	_focused_lane = str(selection_state.get("focused_lane", _focused_lane))
	var selected_row: EventRowData = _row_at(_selected_row_index)
	# Keyboard/programmatic selection can target a row that has not been drawn yet,
	# so ensure its spans before selection consumers read them.
	_row_builder._ensure_event_spans(selected_row)
	_sync_row_selection_flags()
	# The canvas is one Control, so the only thing a screen reader can be told about it is what is
	# focused right now. The row's own sentence is that thing: whatever the reader would have read
	# on screen is what the platform is handed, updated as the selection moves.
	accessibility_name = accessible_name_for_row(_selected_row_index)
	selection_changed.emit(selected_row)
	queue_redraw()


## Select every row between the selection anchor and target_index (inclusive) - the Shift+click /
## Shift+Arrow range gesture. Preserves _selection_anchor_index so the range can grow or shrink
## from the same origin, and clears any span-level selection (range selection is whole-row).
func _select_range(target_index: int) -> void:
	_branch_focus_uid = ""
	if _flat_rows.is_empty():
		return
	var anchor: int = _selection_anchor_index if _selection_anchor_index >= 0 else _selected_row_index
	if anchor < 0:
		anchor = target_index
	anchor = clampi(anchor, 0, _flat_rows.size() - 1)
	target_index = clampi(target_index, 0, _flat_rows.size() - 1)
	_selected_row_uids.clear()
	_selected_span_indices.clear()
	_span_only_row_uids.clear()
	for i in range(mini(anchor, target_index), maxi(anchor, target_index) + 1):
		var range_row: EventRowData = _row_at(i)
		if range_row != null:
			_selected_row_uids[range_row.statement_uid()] = true
	_selected_row_index = target_index
	_selected_span_index = -1
	_selection_anchor_index = anchor
	var lead_row: EventRowData = _row_at(target_index)
	_row_builder._ensure_event_spans(lead_row)
	_sync_row_selection_flags()
	selection_changed.emit(lead_row)
	queue_redraw()


func _select_from_click(row_index: int, span_index: int, toggle: bool) -> void:
	if row_index < 0:
		if not toggle:
			_clear_selection()
		return
	if not toggle:
		_branch_focus_uid = ""
		_select_row(row_index, span_index)
		# A branch of a pair is an event of its own in the margin, so a click on it marks that row alone.
		var clicked: EventRowData = _row_at(row_index)
		var nests: bool = _get_event_style() != null and _get_event_style().sub_event_strips
		if nests and clicked != null and clicked.ternary_view and not clicked.ternary_anchor_uid.is_empty() \
				and clicked.row_uid.contains("_branch_"):
			_branch_focus_uid = clicked.row_uid
			_sync_row_selection_flags()
			queue_redraw()
		return
	_branch_focus_uid = ""
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null:
		return
	_row_builder._ensure_event_spans(row_data)
	# Whole-row membership is keyed on the STATEMENT (a ternary pair toggles as one); span membership
	# stays keyed on the clicked row, because a span index is only meaningful against its own row.
	var row_uid: String = row_data.statement_uid()
	var span_row_uid: String = row_data.row_uid
	var changed: bool = false
	if span_index >= 0:
		var indices: Array = _selected_span_indices.get(span_row_uid, []).duplicate()
		if indices.has(span_index):
			indices.erase(span_index)
		else:
			indices.append(span_index)
			changed = true
		if indices.is_empty():
			_selected_span_indices.erase(span_row_uid)
			# If the row was pulled into the selection set only by a span toggle (never
			# whole-row selected), removing its last span must release the row too -
			# otherwise it stays phantom-selected. Whole-row-selected rows are left intact.
			if _span_only_row_uids.has(row_uid):
				_span_only_row_uids.erase(row_uid)
				_selected_row_uids.erase(row_uid)
			if not _selected_row_uids.has(row_uid):
				if _selected_row_index == row_index:
					_selected_row_index = -1
					_selected_span_index = -1
		else:
			_selected_span_indices[span_row_uid] = indices
			# Record provenance only when the span add is what introduces this row to the
			# row-selection set; do not downgrade a genuinely whole-row-selected row.
			if not _selected_row_uids.has(row_uid):
				_span_only_row_uids[row_uid] = true
			_selected_row_uids[row_uid] = true
			_selected_row_index = row_index
			_selected_span_index = span_index
			changed = true
	else:
		if _selected_row_uids.has(row_uid) and not _selected_span_indices.has(span_row_uid):
			_selected_row_uids.erase(row_uid)
			_span_only_row_uids.erase(row_uid)
			if _selected_row_index == row_index:
				_selected_row_index = -1
				_selected_span_index = -1
		else:
			# Whole-row select: this row (and any descendants) are now genuinely selected,
			# so drop any span-only provenance - they must survive a later span on/off toggle.
			_selected_row_uids[row_uid] = true
			_span_only_row_uids.erase(row_uid)
			if not row_data.children.is_empty():
				for descendant_uid in _collect_descendant_row_uids(row_data):
					_selected_row_uids[str(descendant_uid)] = true
					_span_only_row_uids.erase(str(descendant_uid))
			_selected_row_index = row_index
			_selected_span_index = -1
			changed = true
	if changed:
		_selection_anchor_index = row_index
		_focused_lane = _resolve_lane_for_row(row_data, span_index)
	_sync_row_selection_flags()
	selection_changed.emit(_row_at(_selected_row_index))
	queue_redraw()


func _clear_selection() -> void:
	_branch_focus_uid = ""
	_selected_row_uids.clear()
	_selected_span_indices.clear()
	_span_only_row_uids.clear()
	_selected_row_index = -1
	_selected_span_index = -1
	_selection_anchor_index = -1
	_sync_row_selection_flags()
	selection_changed.emit(null)
	queue_redraw()


## Stamps the selection onto the rows, and re-measures any event a theme that shows the add lines on
## hover grows or shrinks by it.
func _sync_row_selection_flags() -> void:
	_selection_helper.sync_row_selection_flags(_flat_rows, _selected_row_uids)
	if not _branch_focus_uid.is_empty():
		for flat: Variant in _flat_rows:
			var flat_row: EventRowData = (flat as Dictionary).get("row")
			if flat_row != null and flat_row.selected and flat_row.statement_uid() == _branch_focus_uid.get_slice("_branch_", 0):
				flat_row.selected = flat_row.row_uid == _branch_focus_uid
	_refresh_resting_add_lines()


## A theme that shows the add lines on hover (add_lines_on_hover) gives an event its add lines only
## while it is hovered or selected: when either changes, the events it changed are measured again and
## the canvas laid out afresh. Any other theme reserves the lines always, and this does nothing.
func _refresh_resting_add_lines(candidates: Variant = null) -> void:
	var event_style: EventSheetEventStyle = _get_event_style()
	if event_style == null or not event_style.add_lines_on_hover or _row_metrics_helper.is_empty():
		return
	# Only the rows the change moved are laid out again; the rest keep their layouts (a pointer moving
	# between two neighbouring events grows one and shrinks the other, and nothing else moves).
	var moved: Vector2i = _row_metrics_helper.remeasure_open_rows(candidates)
	if moved.x >= 0:
		_layout_cache.erase_rows(moved.x, moved.y)
		_update_canvas_min_size()
		queue_redraw()


func _set_hover_state(row_index: int, span_index: int) -> void:
	# A mouse-motion event fires many times per second while the pointer sits inside one cell, and
	# every one of them used to re-answer "where else is this local used?" - a walk of the whole sheet
	# per candidate name, then a scan of every span of every row in scope. The answer depends on
	# nothing but the cell and the rows themselves, so a repeat of the same cell over the same rows is
	# already answered. A rebuild bumps the revision, so an edit never leaves a stale highlight.
	var key: Vector3i = Vector3i(row_index, span_index, _rows_revision)
	if key == _hover_match_key:
		return
	_hover_match_key = key
	var previous_row_index: int = _hovered_row_index
	_hovered_row_index = row_index
	_hovered_span_index = span_index
	_hover_match_spans = _compute_hover_matches(row_index, span_index)
	_selection_helper.move_hover_state(_flat_rows, previous_row_index, _hovered_row_index)
	_refresh_resting_add_lines([previous_row_index, row_index])
	queue_redraw()


## {row index: [span indices]} for every USE of the local variable the cursor is on, anywhere in
## that variable's scope. Hovering a name is how a reader asks "where does this go?", and a local's
## answer is bounded - its event and the events under it - so the highlight can show all of it.
##
## {} for anything that is not a local of this sheet: a member, a global, a keyword and a plain word
## all mean something outside this event, and lighting them up would say a scope they do not have.
func _compute_hover_matches(row_index: int, span_index: int) -> Dictionary:
	var matches: Dictionary = {}
	if _sheet == null or row_index < 0 or span_index < 0:
		return matches
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null or span_index >= row_data.spans.size():
		return matches
	# A local's own line names it in its object column, not in its words.
	var name_text: String = _span_local_name(row_data.spans[span_index])
	if not EventSheetSentence.is_identifier(name_text):
		return matches
	var scope_ids: Dictionary = EventSheetLocalScope.scope_event_ids(_sheet, name_text)
	if scope_ids.is_empty():
		return matches
	for index in range(_flat_rows.size()):
		var candidate: EventRowData = _row_at(index)
		if candidate == null:
			continue
		var owner: EventRow = candidate.source_resource as EventRow
		if owner == null or not scope_ids.has(owner.get_instance_id()):
			continue
		# A use in a row not drawn yet still lights up when it scrolls in: the answer is kept for as long
		# as the pointer stays on this cell, so it is worked out from built words.
		_row_builder._ensure_event_spans(candidate)
		var span_indices: PackedInt32Array = PackedInt32Array()
		for candidate_span in range(candidate.spans.size()):
			var candidate_text: String = candidate.spans[candidate_span].text
			if EventSheetLocalScope.mentions_name(candidate_text, name_text) or _span_local_name(candidate.spans[candidate_span]) == name_text:
				span_indices.append(candidate_span)
		if not span_indices.is_empty():
			matches[index] = span_indices
	return matches


## The local a span names: the name in a local line's object column, else the span's own words.
static func _span_local_name(span: EventSheetSemanticSpan) -> String:
	if span != null and span.metadata is Dictionary:
		var local_name: String = str((span.metadata as Dictionary).get("local_name", ""))
		if not local_name.is_empty():
			return local_name
	return span.text.strip_edges() if span != null else ""


func _begin_edit(row_index: int, span_index: int) -> void:
	if companion_mode:
		return
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null:
		return
	# Group headers edit through a popup (name + description), not an inline title field - so the
	# description, which only renders once non-empty, is always reachable. The dock owns the popup.
	if row_data.source_resource is EventGroup:
		group_edit_requested.emit(row_data.source_resource as EventGroup)
		return
	var resolved_span_index: int = span_index
	# Fall back to the row's first editable span whenever the clicked span isn't editable, so
	# double-clicking anywhere on a comment / group row (its badge, icon, or padding) still
	# edits the text, not just a pixel-perfect hit on the label.
	if resolved_span_index < 0 or resolved_span_index >= row_data.spans.size() or not _span_is_editable(row_data, resolved_span_index):
		resolved_span_index = _find_first_editable_span(row_data)
	if resolved_span_index < 0 or resolved_span_index >= row_data.spans.size():
		return
	var span: EventSheetSemanticSpan = row_data.spans[resolved_span_index]
	var metadata: Dictionary = span.metadata if span.metadata is Dictionary else {}
	if not bool(metadata.get("editable", false)):
		return
	_editing_row_index = row_index
	_editing_span_index = resolved_span_index
	# An ordinary edit has nothing to say before it commits; a cell that knows something the typist
	# needs (a value the running game takes from whoever owns the object) carries the sentence
	# on the span, and a named gesture fills this in afterwards.
	_editing_note = str(metadata.get("edit_note", ""))
	# A placeholder span (an empty verb description / category showing "+ ...") starts the buffer EMPTY,
	# not with the placeholder text - the user is filling in a blank field, not editing that prompt.
	# A span whose TEXT is a reading edits the source it stands for: a table entry chip reads
	# `span index = 3` and is written `"span_index": 3`, and putting the reading in the field would
	# have the user's first keystroke rewrite a quoted key into a bare one. `edit_text` is the
	# characters the file actually holds; a span without one edits exactly what it shows.
	var source_text: String = str(metadata.get("edit_text", ""))
	if bool(metadata.get("edit_placeholder", false)):
		_editing_buffer = ""
	else:
		_editing_buffer = source_text if not source_text.is_empty() else span.text
	_editing_caret = _editing_buffer.length()
	_editing_select_anchor = -1
	_update_inline_format_bar()
	queue_redraw()


func begin_edit_selected() -> bool:
	if _selected_row_index < 0:
		return false
	var row_data: EventRowData = _row_at(_selected_row_index)
	if row_data == null:
		return false
	var resolved_span_index: int = _selected_span_index
	if resolved_span_index < 0:
		resolved_span_index = _find_first_editable_span(row_data)
	if resolved_span_index < 0 or resolved_span_index >= row_data.spans.size():
		return false
	var span: EventSheetSemanticSpan = row_data.spans[resolved_span_index]
	var metadata: Dictionary = span.metadata if span != null and span.metadata is Dictionary else {}
	if not bool(metadata.get("editable", false)):
		return false
	_begin_edit(_selected_row_index, resolved_span_index)
	return _editing_row_index == _selected_row_index and _editing_span_index == resolved_span_index


func get_editing_context_for_test() -> Dictionary:
	return {
		"row_index": _editing_row_index,
		"span_index": _editing_span_index,
		"buffer": _editing_buffer
	}


## F2 on a variable row: its NAME edits in place, with the muted count of what committing will
## rewrite beside it. The count is a project-wide walk, so it comes from the dock through
## `rename_note_provider`; without one the field still opens, just without the count. False when the
## row is not a variable row (the key then means what it always meant - begin editing this cell).
func begin_variable_rename(row_index: int) -> bool:
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null:
		return false
	for index: int in range(row_data.spans.size()):
		var span: EventSheetSemanticSpan = row_data.spans[index]
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if str(metadata.get("edit_gesture", "")) != "rename":
			continue
		_begin_edit(row_index, index)
		if _editing_row_index != row_index:
			return false
		var name_text: String = str(metadata.get("variable_name", span.text))
		if rename_note_provider.is_valid():
			_editing_note = str(rename_note_provider.call(name_text))
		queue_redraw()
		return true
	return false


func _find_first_editable_span(row_data: EventRowData) -> int:
	for index in range(row_data.spans.size()):
		var span: EventSheetSemanticSpan = row_data.spans[index]
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		# A cell with a gesture of its own is never the row's DEFAULT edit: the name renames on F2,
		# so Enter on a variable row keeps meaning "edit the value" the way it always did.
		if not str(metadata.get("edit_gesture", "")).is_empty():
			continue
		if bool(metadata.get("editable", false)):
			return index
	return -1


func _span_is_editable(row_data: EventRowData, span_index: int) -> bool:
	if row_data == null or span_index < 0 or span_index >= row_data.spans.size():
		return false
	var span: EventSheetSemanticSpan = row_data.spans[span_index]
	if span == null or not (span.metadata is Dictionary):
		return false
	return bool((span.metadata as Dictionary).get("editable", false))


func _commit_edit() -> void:
	var row_data: EventRowData = _row_at(_editing_row_index)
	if row_data == null or _editing_span_index < 0 or _editing_span_index >= row_data.spans.size():
		_cancel_edit()
		return
	var span: EventSheetSemanticSpan = row_data.spans[_editing_span_index]
	var previous_value: String = span.text
	var metadata: Dictionary = span.metadata if span.metadata is Dictionary else {}
	# A variable row that SHOWS a reading (a tool button's label, a colour's hex) edits the
	# characters the file holds, so what it held before is that text, not the reading.
	if str(metadata.get("kind", "")) == "variable" and not str(metadata.get("edit_text", "")).is_empty():
		previous_value = str(metadata["edit_text"])
	var edit_kind: String = str(metadata.get("edit_kind", ""))
	if edit_kind == "variable_rename" and rename_refusal_provider.is_valid():
		var refusal: String = str(rename_refusal_provider.call(previous_value, _editing_buffer.strip_edges()))
		if not refusal.is_empty():
			_editing_note = refusal
			queue_redraw()
			return
	span.text = _editing_buffer
	if _external_span_edit_handler_enabled:
		span_edit_requested.emit(row_data, edit_kind, previous_value, _editing_buffer)
	else:
		_apply_span_edit(row_data, span, _editing_buffer)
	_editing_row_index = -1
	_editing_span_index = -1
	_editing_buffer = ""
	_editing_caret = 0
	_editing_select_anchor = -1
	_editing_note = ""
	_update_inline_format_bar()
	_refresh_rows()


func _cancel_edit() -> void:
	_editing_row_index = -1
	_editing_span_index = -1
	_editing_buffer = ""
	_editing_caret = 0
	_editing_select_anchor = -1
	_editing_note = ""
	_update_inline_format_bar()
	queue_redraw()


# ── Inline text selection + the floating BBCode bar (comment rows) ─────────────────
# The inline span editor is custom-drawn (no Control), so it carries its own tiny
# selection model: Shift+Left/Right extends anchor..caret, Ctrl+A selects all, and on
# COMMENT rows the same Discord-style bar the comment dialog uses floats above the
# selection to toggle BBCode wraps.


func _editing_has_selection() -> bool:
	return _editing_row_index >= 0 and _editing_select_anchor >= 0 and _editing_select_anchor != _editing_caret


func _editing_selection_range() -> Vector2i:
	return Vector2i(mini(_editing_select_anchor, _editing_caret), maxi(_editing_select_anchor, _editing_caret))


func _delete_editing_selection() -> void:
	if not _editing_has_selection():
		return
	var span_range: Vector2i = _editing_selection_range()
	_editing_buffer = _editing_buffer.substr(0, span_range.x) + _editing_buffer.substr(span_range.y)
	_editing_caret = span_range.x
	_editing_select_anchor = -1


## Toggle-wraps the inline selection in BBCode (same semantics as the comment dialog's
## bar: an exactly-wrapped selection unwraps; the result stays selected so formats stack).
func _wrap_editing_selection(open_tag: String, close_tag: String) -> void:
	if not _editing_has_selection():
		return
	var span_range: Vector2i = _editing_selection_range()
	var selected: String = _editing_buffer.substr(span_range.x, span_range.y - span_range.x)
	var already_wrapped: bool = selected.begins_with(open_tag) and selected.ends_with(close_tag)
	if open_tag.begins_with("[color=") and selected.begins_with("[color=") and selected.ends_with(close_tag):
		already_wrapped = true
	var replacement: String
	if already_wrapped:
		var inner_start: int = (selected.find("]") + 1) if open_tag.begins_with("[color=") else open_tag.length()
		replacement = selected.substr(inner_start, selected.length() - inner_start - close_tag.length())
	else:
		replacement = open_tag + selected + close_tag
	_editing_buffer = _editing_buffer.substr(0, span_range.x) + replacement + _editing_buffer.substr(span_range.y)
	_editing_select_anchor = span_range.x
	_editing_caret = span_range.x + replacement.length()
	_update_inline_format_bar()
	queue_redraw()


## The editing span belongs to a comment row (the only inline surface where BBCode wraps
## make sense - ACE cells hold expressions).
func _editing_span_is_comment() -> bool:
	var row_data: EventRowData = _row_at(_editing_row_index)
	return row_data != null and row_data.source_resource is CommentRow


## Shows/positions the floating format bar while a comment selection exists, hides it
## otherwise. Lazily built; positioned above the selection start inside the editing span.
func _update_inline_format_bar() -> void:
	var wants_bar: bool = _editing_has_selection() and _editing_span_is_comment()
	if not wants_bar:
		if _inline_format_bar != null:
			_inline_format_bar.visible = false
		return
	if _inline_format_bar == null:
		_inline_format_bar = load(FORMAT_BAR_PATH).attach_floating(self)
		_inline_format_bar.format_requested.connect(_wrap_editing_selection)
	var row_data: EventRowData = _row_at(_editing_row_index)
	if row_data == null or _editing_span_index >= row_data.spans.size():
		_inline_format_bar.visible = false
		return
	var span: EventSheetSemanticSpan = row_data.spans[_editing_span_index]
	var font: Font = get_theme_default_font()
	var prefix_width: float = 0.0
	if font != null:
		prefix_width = font.get_string_size(_editing_buffer.substr(0, _editing_selection_range().x), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _get_font_size()).x
	_inline_format_bar.visible = true
	var bar_size: Vector2 = _inline_format_bar.get_combined_minimum_size()
	var target: Vector2 = span.rect.position + Vector2(prefix_width, -bar_size.y - 4.0)
	if target.y < 0.0:
		target.y = span.rect.end.y + 4.0
	target.x = clampf(target.x, 0.0, maxf(size.x - bar_size.x - 8.0, 0.0))
	_inline_format_bar.position = target


func _apply_span_edit(row_data: EventRowData, span: EventSheetSemanticSpan, value: String) -> void:
	if not (span.metadata is Dictionary):
		return
	var metadata: Dictionary = span.metadata as Dictionary
	var edit_kind: String = str(metadata.get("edit_kind", ""))
	if edit_kind.begins_with("decl_entry_line:"):
		_apply_decl_entry_edit(row_data.source_resource, edit_kind, value)
		return
	# A chip of a multi-line table or list rewrites the one verbatim row its entry came from.
	if edit_kind.begins_with("literal_entry_line:"):
		EventSheetValueLiteralRows.apply_entry_edit(row_data.source_resource, edit_kind, value)
		return
	match edit_kind:
		"group_name":
			if row_data.source_resource is EventGroup:
				(row_data.source_resource as EventGroup).rename(value)
		"comment_text":
			if row_data.source_resource is CommentRow:
				(row_data.source_resource as CommentRow).text = value
		"event_comment":
			if row_data.source_resource is EventRow:
				(row_data.source_resource as EventRow).comment = value


## Shared by the internal span-edit fallback and the dock handler: applies one edited entry
## LINE of a collection declaration (`"calm" = 12` - either side may have changed). The indexes
## ride in edit_kind ("decl_entry_line:<action>:<entry>") because the span-edit signal carries
## no metadata. Whatever would break the one-entry-per-line shape is refused by the row itself.
static func _apply_decl_entry_edit(source: Resource, edit_kind: String, value: String) -> bool:
	var parts: PackedStringArray = edit_kind.split(":")
	if parts.size() != 3 or source == null:
		return false
	var action_index: int = int(parts[1])
	var entry_index: int = int(parts[2])
	# An action index of -1 is the TOP-LEVEL form: the row's own resource is the declaration
	# (a const table has no enclosing event to index into).
	var decl: CollectionDeclRow = null
	if action_index < 0:
		decl = source as CollectionDeclRow
	elif source is EventRow and action_index < (source as EventRow).actions.size():
		decl = (source as EventRow).actions[action_index] as CollectionDeclRow
	if decl == null or entry_index < 0 or entry_index >= decl.entry_values.size():
		return false
	return decl.set_entry_text(entry_index, value.strip_edges().trim_suffix(","))


## Hovering a condition/action/trigger shows the GDScript it compiles to (the codegen
## template with the ACE's parameter values substituted) - the sheet continuously teaches
## the GDScript mapping. Falls back to tooltip_text (drag feedback) otherwise.
## What the kind mark under `logical_position` on row `row_index` means - the trigger arrow says how
## the event is started, the cross that the condition is checked the other way round; "" off a mark.
## Asks the same rect the renderer paints the mark in, so the hover is exactly where the mark is.
func _trigger_icon_tooltip(row_index: int, logical_position: Vector2) -> String:
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null or row_data.row_type != EventRowData.RowType.EVENT:
		return ""
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary) or not bool((span.metadata as Dictionary).get("badge", false)):
			continue
		var mark: String = NativeRowMarks.kind_mark_for(span.metadata, span.text)
		if mark == NativeRowMarks.KIND_MARK_TRIGGER and not show_trigger_icons:
			continue
		if mark.is_empty() or not NativeRowMarks.kind_mark_rect(span.rect).grow(3.0).has_point(logical_position):
			continue
		if mark == NativeRowMarks.KIND_MARK_INVERTED:
			return EventSheetL10n.translate("Inverted: the event runs while this condition is NOT true.")
		return NativeRowMarks.trigger_tooltip(NativeRowMarks.trigger_kind(row_data))
	return ""


## The hover card behind a word of the head bar: opened when the pointer has rested on the name or a
## count (at once on a click, `at_once`), and let go when it leaves the word and the card both. The
## card is a Control floated over the canvas - the row only carries its words in the span's metadata
## (`head_card`) - and its doors come back as head actions, the same signal the bands' gestures use.
## The word card under a logical point, from the rectangles the renderer recorded for the words of
## one span: {"card": Dictionary, "rect": Rect2}, or {} when the point is on no such word.
static func word_card_at(metadata: Dictionary, logical_position: Vector2) -> Dictionary:
	for entry: Variant in (metadata.get("word_card_rects", []) as Array):
		if entry is Dictionary and ((entry as Dictionary).get("rect") as Rect2).has_point(logical_position):
			return entry as Dictionary
	return {}


func update_head_card(hit: Dictionary, at_once: bool = false, logical_position: Vector2 = Vector2(-1.0, -1.0)) -> void:
	var metadata: Variant = hit.get("span_metadata", {})
	var card: Variant = (metadata as Dictionary).get("head_card") if metadata is Dictionary else null
	# A word INSIDE a sentence (a state's name in "is RUN") carries its card in the rectangle it drew in,
	# so the card is the one under the pointer, and the card hangs from that word and not from the cell.
	var word_rect: Rect2 = Rect2()
	if (not (card is Dictionary) or (card as Dictionary).is_empty()) and metadata is Dictionary:
		var word_entry: Dictionary = word_card_at(metadata as Dictionary, logical_position)
		if not word_entry.is_empty():
			card = word_entry.get("card")
			word_rect = word_entry.get("rect") as Rect2
	if not (card is Dictionary) or (card as Dictionary).is_empty():
		if _head_card != null:
			_head_card.call("leave_word")
		return
	var row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
	var span_index: int = int(hit.get("span_index", -1))
	if row_data == null or span_index < 0 or span_index >= row_data.spans.size():
		return
	if _head_card == null:
		_head_card = load(HEAD_CARD_PATH).new()
		_head_card.connect("door_pressed", func(action: String) -> void: sheet_head_action_requested.emit(action))
		add_child(_head_card)
	var zoom: float = maxf(_zoom_factor, 0.001)
	var word: Rect2 = row_data.spans[span_index].rect if word_rect.size == Vector2.ZERO else word_rect
	var on_screen: Rect2 = get_global_transform() * Rect2(word.position * zoom, word.size * zoom)
	_head_card.call("hover_word", card, on_screen, at_once)


## The hover card behind a variable's mark tile (in the Inspector, kept in a range, has a
## description): the same floating card the head bar's words open, with the tile's title, its
## sentence and the code that earns it. True when the pointer is on a tile, so the caller leaves the
## head bar's own card alone.
func update_badge_card(hit: Dictionary, logical_position: Vector2, at_once: bool = false) -> bool:
	if not show_variable_badges:
		return _update_inline_mark_card(hit, at_once)
	var badge_row: EventRowData = _row_at(int(hit.get("row_index", -1)))
	var badge: String = NativeVariableMarks.badge_at(badge_row, logical_position)
	if badge.is_empty():
		return false
	var shown: LocalVariable = badge_row.source_resource as LocalVariable
	# The state row acts for its enum; its marks are the state variable's.
	if shown == null and EventSheetViewportRowBuilder._is_state_machine_row(badge_row):
		shown = EventSheetStateFacts.machine_of_entry(_sheet as EventSheetResource, badge_row.source_resource).get("variable") as LocalVariable
	var card: Dictionary = NativeVariableMarks.badge_card(badge, shown, NativeVariableMarks.row_mark(badge_row))
	if card.is_empty():
		return false
	if _head_card == null:
		_head_card = load(HEAD_CARD_PATH).new()
		_head_card.connect("door_pressed", func(action: String) -> void: sheet_head_action_requested.emit(action))
		add_child(_head_card)
	var span: EventSheetSemanticSpan = NativeVariableMarks.badge_span(badge_row)
	var tiles: Array[Rect2] = NativeVariableMarks.tile_rects(float((span.metadata as Dictionary)["badge_tiles_x"]),
		span.rect.get_center().y, NativeVariableMarks.row_badges(badge_row).size())
	var tile: Rect2 = tiles[maxi(NativeVariableMarks.row_badges(badge_row).find(badge), 0)]
	var zoom: float = maxf(_zoom_factor, 0.001)
	var on_screen: Rect2 = get_global_transform() * Rect2(tile.position * zoom, tile.size * zoom)
	_head_card.call("hover_word", card, on_screen, at_once)
	return true


## The same card for the mark when the tiles are off and the mark is the glyph at the end of the row: only a
## mark that wears a look has one (a plain mark keeps its plain tooltip). True when the pointer is on one.
func _update_inline_mark_card(hit: Dictionary, at_once: bool) -> bool:
	var metadata: Variant = hit.get("span_metadata", {})
	if not (metadata is Dictionary) or not bool((metadata as Dictionary).get("inspector_badge", false)):
		return false
	var mark: Variant = (metadata as Dictionary).get("inspector_mark", {})
	if not (mark is Dictionary) or str((mark as Dictionary).get("picture", "")).is_empty():
		return false
	var mark_row: EventRowData = _row_at(int(hit.get("row_index", -1)))
	var span_index: int = int(hit.get("span_index", -1))
	if mark_row == null or span_index < 0 or span_index >= mark_row.spans.size():
		return false
	var card: Dictionary = NativeVariableMarks.badge_card(NativeVariableMarks.BADGE_INSPECTOR, mark_row.source_resource as LocalVariable, mark as Dictionary)
	if card.is_empty():
		return false
	if _head_card == null:
		_head_card = load(HEAD_CARD_PATH).new()
		_head_card.connect("door_pressed", func(action: String) -> void: sheet_head_action_requested.emit(action))
		add_child(_head_card)
	var zoom: float = maxf(_zoom_factor, 0.001)
	var word: Rect2 = mark_row.spans[span_index].rect
	_head_card.call("hover_word", card, get_global_transform() * Rect2(word.position * zoom, word.size * zoom), at_once)
	return true


## The hover card behind a colour value: what colour it is, and anything the reader should know about the way
## it is written - or that the running game works it out. The same floating card the head bar's words open.
## True when the pointer is on a colour, so the caller leaves the head bar's own card alone.
func update_colour_card(hit: Dictionary, logical_position: Vector2, at_once: bool = false) -> bool:
	var metadata: Variant = hit.get("span_metadata", {})
	if not (metadata is Dictionary):
		return false
	var found: Dictionary = colour_square_at(metadata as Dictionary, logical_position, true)
	if found.is_empty():
		var marks: Variant = (metadata as Dictionary).get("colour_marks")
		if marks is Array:
			for entry: Variant in (marks as Array):
				if entry is Dictionary and not bool((entry as Dictionary).get("square", true)) \
						and _runtime_colour_hover_rect(hit, entry as Dictionary).has_point(logical_position):
					return _show_colour_card(hit, EventSheetColourValue.runtime_card(str((entry as Dictionary).get("raw", ""))),
						_runtime_colour_hover_rect(hit, entry as Dictionary), at_once)
		return false
	var mark: Dictionary = found["mark"]
	var card: Dictionary = EventSheetColourValue.hover_card(str(mark.get("raw", "")), bool(mark.get("alpha_slot", true)),
		colour_switch_note(str(mark.get("raw", ""))))
	if card.is_empty():
		return false
	return _show_colour_card(hit, card, ((metadata as Dictionary)["colour_value_rects"] as Array)[int(found["index"])] as Rect2, at_once)


## The hover card for a value with no square (worked out while the game runs) is hung from the span.
func _runtime_colour_hover_rect(hit: Dictionary, _mark: Dictionary) -> Rect2:
	var row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
	var span_index: int = int(hit.get("span_index", -1))
	if row_data == null or span_index < 0 or span_index >= row_data.spans.size():
		return Rect2()
	return row_data.spans[span_index].rect


func _show_colour_card(hit: Dictionary, said: Dictionary, logical_rect: Rect2, at_once: bool) -> bool:
	if said.is_empty():
		return false
	var code: String = str(said.get("code", ""))
	var card: Dictionary = {"id": "colour:%s:%s" % [code, str(said.get("text", ""))], "title": str(said.get("title", "")),
		"mono": code, "lines": PackedStringArray([str(said.get("text", ""))]), "width": 270.0, "anchor": "right", "code_last": true}
	if _head_card == null:
		_head_card = load(HEAD_CARD_PATH).new()
		_head_card.connect("door_pressed", func(action: String) -> void: sheet_head_action_requested.emit(action))
		add_child(_head_card)
	var zoom: float = maxf(_zoom_factor, 0.001)
	var on_screen: Rect2 = get_global_transform() * Rect2(logical_rect.position * zoom, logical_rect.size * zoom)
	_head_card.call("hover_word", card, on_screen, at_once)
	return true


## The sentence the hover adds when a value last had to change its form (a name picked to one with no name).
## Session-only: nothing about it is written into the sheet.
var _colour_switch_notes: Dictionary = {}


func colour_switch_note(written_text: String) -> String:
	return str(_colour_switch_notes.get(written_text.strip_edges(), ""))


func remember_colour_switch(written_text: String, note: String) -> void:
	if note.is_empty():
		_colour_switch_notes.erase(written_text.strip_edges())
	else:
		_colour_switch_notes[written_text.strip_edges()] = note


## The hover card behind an event's NUMBER (EventSheetViewportTooltipHelper.event_number_card): the event,
## the pattern it was read as and the door to the pattern's page, floated over the canvas like the
## head bar's cards. True when the pointer is on the number of an event that has one, so the caller
## leaves the other cards alone. Only with the Patterns lens on, the same switch the help strip obeys.
func update_event_number_card(hit: Dictionary, at_once: bool = false) -> bool:
	if not bool(hit.get("gutter", false)) or not patterns_lens_enabled():
		return false
	var row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
	var card: Dictionary = event_number_card_for(row_data)
	if card.is_empty():
		return false
	if _head_card == null:
		_head_card = load(HEAD_CARD_PATH).new()
		_head_card.connect("door_pressed", func(action: String) -> void: sheet_head_action_requested.emit(action))
		add_child(_head_card)
	var row_index: int = int(hit.get("row_index", -1))
	var zoom: float = maxf(_zoom_factor, 0.001)
	var number_rect: Rect2 = Rect2(0.0, _row_metrics_helper.row_top(row_index),
		float(EventSheetPalette.GUTTER_WIDTH), _row_metrics_helper.row_height(row_index))
	var on_screen: Rect2 = get_global_transform() * Rect2(number_rect.position * zoom, number_rect.size * zoom)
	_head_card.call("hover_word", card, on_screen, at_once)
	return true


## The card an event row's number opens ({} when it has none): the event's own claim, or - for a
## published verb's head, which wears the number of the step it leads with - the claim on that step.
func event_number_card_for(row_data: EventRowData) -> Dictionary:
	if row_data == null or row_data.row_type != EventRowData.RowType.EVENT or row_data.margin_number() <= 0:
		return {}
	var event_uid: String = ""
	if row_data.source_resource is EventRow:
		event_uid = (row_data.source_resource as EventRow).event_uid
	elif row_data.source_resource is EventFunction and not (row_data.source_resource as EventFunction).events.is_empty() \
			and (row_data.source_resource as EventFunction).events[0] is EventRow:
		event_uid = ((row_data.source_resource as EventFunction).events[0] as EventRow).event_uid
	if event_uid.is_empty():
		return {}
	var notes: PackedStringArray = PackedStringArray()
	var ran: String = EventSheetRunProfile.tooltip_for(event_uid, row_data.event_number)
	if not ran.is_empty():
		notes.append(ran)
	return EventSheetViewportTooltipHelper.event_number_card(_sheet, event_uid, row_data.event_number, notes)


## Closes the head bar's card, if one is open - a sheet change, or a test that opened one.
func close_head_card() -> void:
	if _head_card != null:
		_head_card.call("close")


## The head bar's card while it is built, or null - for the harnesses and tests that read it.
func head_card() -> Control:
	return _head_card


## The whole object name of the span at `span_index` when its fixed column drew it elided and
## `logical` is over that column, else "". The same limit the renderer elides to, so the two agree.
func elided_object_name_at(row_index: int, span_index: int, logical: Vector2) -> String:
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null or span_index < 0 or span_index >= row_data.spans.size():
		return ""
	var span: EventSheetSemanticSpan = row_data.spans[span_index]
	if span == null or not span.metadata is Dictionary:
		return ""
	var label: String = str((span.metadata as Dictionary).get("object_label", ""))
	if label.is_empty():
		return ""
	label = EventSheetSystemWord.shown_object(label)
	var font: Font = _get_font()
	var font_size: int = _get_font_size()
	var text_origin: float = _span_text_origin_x(span, font, font_size)
	if logical.x < span.rect.position.x or logical.x >= text_origin:
		return ""
	# The column starts where the renderer starts it: after a chip's padding and the icon. Its limit is
	# the column less 6 px, the very number the renderer elides to, so the hover and the "…" agree.
	var metadata: Dictionary = span.metadata as Dictionary
	var column_start: float = span.rect.position.x
	if bool(metadata.get("chip", false)):
		column_start += float(metadata.get("padding_x", 0.0))
	if metadata.get("object_icon") is Texture2D:
		column_start += EventSheetRowRenderer.object_icon_advance(_get_event_style())
	var limit: float = text_origin - column_start - 6.0
	var draw_size: int = _span_draw_font_size(span, font_size)
	if EventSheetRowRenderer._elide(label, limit, font, draw_size) == label:
		return ""
	return label


## Godot asks this with the text `_get_tooltip` answered, and shows the Control it returns in place of
## that text. Without it the staged marker for an exported variable's Inspector card would be drawn as
## plain words. The helper owns the answer; the virtual has to stay on the Control.
func _make_custom_tooltip(for_text: String) -> Object:
	return _tooltip_helper.build_custom_tooltip(for_text)


## What Godot shows on hover. Text from the user's sheet and code is written here with each "[" hidden
## (EventSheetBBCodeLite.literal), so the plugin's own tags are the only markup in the string; the card
## that shows it (build_custom_tooltip) writes the hidden brackets back as brackets.
func _get_tooltip(at_position: Vector2) -> String:
	# While something is carried the ghost is the only thing that talks.
	if _drag_motion.active:
		return ""
	# The pinned head shows the last two parent names; the hover is where the whole chain is.
	if _group_breadcrumb.covers(at_position):
		return _group_breadcrumb.full_chain()
	# A corner link says what it opens, and prints its key from the shortcut table.
	var hovered_link: String = _corner_links.link_at_control_position(at_position)
	if not hovered_link.is_empty():
		return EventSheetViewportCornerLinks.tooltip_for(hovered_link)
	var hit: Dictionary = _hit_test(_to_logical_position(at_position))
	# A word with a hover card says everything on the card; a tooltip as well would say it twice.
	var card_meta: Variant = hit.get("span_metadata", {})
	if card_meta is Dictionary and (card_meta as Dictionary).get("head_card") is Dictionary:
		return ""
	# And so does a word inside a sentence that has its own card (a state's name in "is RUN").
	if card_meta is Dictionary:
		var logical: Vector2 = _to_logical_position(at_position)
		for word: Variant in ((card_meta as Dictionary).get("word_card_rects", []) as Array):
			if word is Dictionary and ((word as Dictionary).get("rect") as Rect2).has_point(logical):
				return ""
	# Error → row deep-link: a flagged row leads its tooltip with the diagnostic (it matters
	# more than the codegen preview).
	var hovered_error_row: EventRowData = _row_at(int(hit.get("row_index", -1)))
	if hovered_error_row != null and not hovered_error_row.error_message.is_empty():
		return "⚠ %s" % EventSheetBBCodeLite.literal(hovered_error_row.error_message)
	# The quiet amber state is deliberately NOT read here. A row that runs and cannot do what it says
	# wears the stripe and nothing else: the sheet's only signal is that state, and the words live in
	# the Doctor's triage inbox and in the row's help strip once the row is selected. A tooltip would
	# be a third place the sentence is said inside the sheet, which is the thing the rule forbids.
	# The event number answers "has this even run?" on hover, with nothing turned on and nothing
	# left behind - the one-off form of the hit-count lens. Silent unless a traced run has actually
	# streamed: an unknown count is never dressed up as a zero.
	if bool(hit.get("gutter", false)) and hovered_error_row != null and hovered_error_row.source_resource is EventRow:
		# A number with a card (the pattern the event was read as) says the count on the card.
		if patterns_lens_enabled() and not event_number_card_for(hovered_error_row).is_empty():
			return ""
		var hit_count_hover: String = EventSheetRunProfile.tooltip_for(
			(hovered_error_row.source_resource as EventRow).event_uid, hovered_error_row.event_number)
		if not hit_count_hover.is_empty():
			return hit_count_hover
	# A line's kind mark (the trigger arrow, the inverted cross) is a picture; its hover says what it means.
	var trigger_hover: String = _trigger_icon_tooltip(int(hit.get("row_index", -1)), _to_logical_position(at_position))
	if not trigger_hover.is_empty():
		return trigger_hover
	# A variable's mark tiles are pictures too; each opens its hover card (update_badge_card), so a
	# tooltip as well would say it twice.
	if show_variable_badges:
		var badge_row: EventRowData = _row_at(int(hit.get("row_index", -1)))
		if not NativeVariableMarks.badge_at(badge_row, _to_logical_position(at_position)).is_empty():
			return ""
	var metadata: Dictionary = hit.get("span_metadata", {}) if hit.get("span_metadata", {}) is Dictionary else {}
	# The glyph mark of a variable that wears a look opens its card instead (update_badge_card).
	if not show_variable_badges and bool(metadata.get("inspector_badge", false)) and not str(metadata.get("inspector_picture", "")).is_empty():
		return ""
	var kind: String = str(metadata.get("kind", ""))
	# A MARK explains itself. The glyphs a sheet puts on a row (runs every frame, trigger, calls a
	# function, function, inverted, disabled) are the one thing a reader cannot look up by reading
	# the row, so hovering one says what it means and where the whole legend lives.
	var mark_help: String = _mark_tooltip(hit)
	if not mark_help.is_empty():
		return mark_help
	# A span may carry its OWN one-line explanation ("one for the whole editor, kept between sheets"):
	# a muted hint on a row is a summary, and the hover is where the rest of the sentence lives.
	var span_note: String = str(metadata.get("hover_note", "")).strip_edges()
	if not span_note.is_empty():
		return span_note
	# The glossary lens. A tool sheet reads in the editor-building words (Properties bar,
	# Panel (dock), Command tool, Shared store), and a reader who knows Godot's own name for the
	# thing has nowhere to look it up. Hovering the word says it. Asked of the span TEXT rather than
	# stamped on every reading, so a word renamed in Settings > Words keeps its hover with no
	# reading to update, and a span that is not one of the vocabulary's nouns costs one dictionary
	# walk and falls through to everything below.
	var glossary_help: String = _glossary_tooltip(hit)
	if not glossary_help.is_empty():
		return glossary_help
	# An object name the fixed column cut short ("CharacterBo...") is read whole on hover.
	var cut_name: String = elided_object_name_at(int(hit.get("row_index", -1)), int(hit.get("span_index", -1)),
		_to_logical_position(at_position))
	if not cut_name.is_empty():
		return cut_name
	# A sentence or chip view over a raw statement keeps the CODE one hover away - the flat exit
	# ramp in miniature. Resolved through the action index so the tooltip always shows the very
	# line the row is, not a reconstruction of it.
	if bool(metadata.get("raw_action", false)) and str(metadata.get("kind", "")) == "action":
		var raw_row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
		if raw_row_data != null and raw_row_data.source_resource is EventRow:
			var raw_source: Resource = _resolve_ace_resource(raw_row_data.source_resource, "action", int(metadata.get("ace_index", -1)))
			if raw_source is RawCodeRow:
				# A DERIVED row's verb has words of its own - the engine's sentence for a built-in
				# member, the `##` lines above a project script's own declaration - so the hover
				# leads with them and keeps the code underneath, exactly where a reader of any
				# other raw row already knows to find it. The engine's
				# sentence is looked up here, when somebody rests on the row.
				var derived_words: String = EventSheetDerivedCalls.words_of(metadata)
				if derived_words.is_empty():
					return EventSheetBBCodeLite.literal((raw_source as RawCodeRow).code)
				return "%s\n\n%s" % [derived_words, EventSheetBBCodeLite.literal((raw_source as RawCodeRow).code)]
	# An EXPORTED variable row hovers as a live mock of its Inspector (drawers, decor, grouping) -
	# the payload stages here and _tooltip_helper.build_custom_tooltip swaps the sentinel for the preview card.
	if kind == "variable":
		var preview_payload: Dictionary = _inspector_preview_payload(hit, metadata)
		if not preview_payload.is_empty():
			_tooltip_helper.set_pending_inspector_preview(preview_payload)
			return EventSheetViewportTooltipHelper.INSPECTOR_PREVIEW_SENTINEL
	# A published verb's Define row: the row shows the verb's shape, but a long name clips inside the
	# condition lane and the per-parameter detail has nowhere to go, so the hover carries the full
	# declaration - name, description, every parameter with its type / default / blurb, and the markers.
	if kind == "define_function":
		var verb_row: EventRowData = _row_at(int(hit.get("row_index", -1)))
		if verb_row != null and verb_row.source_resource is EventFunction:
			return _tooltip_helper.verb_definition_tooltip(verb_row.source_resource as EventFunction)
	# A signal row reads by its friendly name, so the hover is where the actual `signal …` line lives -
	# the thing a reader needs when they go to connect to it from code.
	if kind == "signal_row":
		var signal_row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
		if signal_row_data != null and signal_row_data.source_resource is SignalRow:
			return EventSheetViewportTooltipHelper.signal_declaration_tooltip(signal_row_data.source_resource as SignalRow)
	if kind in ["condition", "trigger", "action"]:
		var row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
		if row_data != null and ace_owner(row_data.source_resource) != null:
			# LEAD the tooltip with the whole event read as one plain-English sentence
			# (built from the same descriptors the cells draw), then the hovered cell's own description.
			var sentence: String = _row_builder.row_sentence(ace_owner(row_data.source_resource), true)
			# A pattern reading is a claim spanning several lines, so every row of the event
			# that owns one carries the evidence for it right under the sentence: which pattern, and
			# the exact source lines that were the grounds for saying so.
			var evidence_line: String = EventSheetViewportTooltipHelper.pattern_evidence_line(
				_sheet, ace_owner(row_data.source_resource).event_uid) if patterns_lens_enabled() else ""
			evidence_line = EventSheetBBCodeLite.literal(evidence_line)
			if not evidence_line.is_empty():
				sentence = "%s\n%s" % [sentence, evidence_line] if not sentence.is_empty() else evidence_line
			var sentence_prefix: String = "%s\n\n" % sentence if not sentence.is_empty() else ""
			var axis_note: String = _axis_note(hit) if kind == "action" else ""
			if not axis_note.is_empty():
				sentence_prefix += "%s\n\n" % axis_note
			# A Create object cell stands for two or three statements. Hover shows all of them, so
			# the shorter reading never costs the reader the ability to see what the file actually says.
			# A folded literal shows its first three entries and says how many are left. The
			# hover is the whole thing, so the shorter reading never costs the reader an entry.
			var literal_hover: String = str(metadata.get("literal_full_text", ""))
			if not literal_hover.is_empty():
				return sentence_prefix + EventSheetBBCodeLite.literal(literal_hover)
			var create_indices: Array = metadata.get("create_object_indices", []) as Array
			if not create_indices.is_empty():
				var create_lines: PackedStringArray = PackedStringArray()
				for create_index: Variant in create_indices:
					var created: ACEAction = _resolve_ace_resource(row_data.source_resource, "action", int(create_index)) as ACEAction
					if created == null:
						continue
					var created_code: String = _tooltip_helper.codegen_preview_for(created.provider_id, created.ace_id,
						created.params if not created.params.is_empty() else created.parameters)
					created_code = EventSheetBBCodeLite.literal(created_code)
					if not created_code.strip_edges().is_empty():
						create_lines.append(created_code)
				# A scene instance is a hierarchy somebody already built, so the row that makes
				# one shows it: the root and two levels beneath it, read out of the .tscn as text.
				# An instance this scene opened up and changed wears the "edited inside" mark, which
				# is the one thing about such a child that is not in the file it came from.
				var made_scene: PackedStringArray = EventSheetObjectFacts.scene_tree_lines(
					str(metadata.get("create_object_scene", "")))
				var made_text: String = "" if made_scene.is_empty() else "\n\n%s\n%s" % [
					EventSheetL10n.translate("What it makes:"), EventSheetBBCodeLite.literal("\n".join(made_scene))]
				if not create_lines.is_empty():
					return sentence_prefix + "GDScript:\n%s%s" % ["\n".join(create_lines), made_text]
			var ace_resource: Resource = _resolve_ace_resource(row_data.source_resource, kind, int(metadata.get("ace_index", -1)))
			# A row the DERIVED layer read has the method's own words, and they beat the generic
			# "Call Method" description the catch-all row would otherwise show: that one says what
			# the ROW KIND is, and this says what the verb on it actually does. The engine's
			# sentence is looked up here, when somebody rests on the row.
			var derived_words: String = EventSheetDerivedCalls.words_of(metadata)
			if not derived_words.is_empty():
				return sentence_prefix + derived_words
			# Show the plain-language DESCRIPTION of the ACE / function (what it does) on hover. Built-in
			# ACEs get theirs from the generated map; custom ACEs + functions carry their own.
			var description: String = ""
			if ace_resource is ACECondition:
				var condition: ACECondition = ace_resource as ACECondition
				description = _tooltip_helper.ace_description(condition.provider_id, condition.ace_id)
			elif ace_resource is ACEAction:
				var action: ACEAction = ace_resource as ACEAction
				description = "" if _row_builder._is_function_call_action(action) else _tooltip_helper.ace_description(action.provider_id, action.ace_id)
			description = _tooltip_helper.function_call_description(ace_resource, description)
			if not description.strip_edges().is_empty():
				return sentence_prefix + description + _tooltip_helper.code_tail(ace_resource)
			# No description (rare) → fall back to the GDScript the row compiles to, so hover is never empty.
			var code: String = ""
			if ace_resource is ACECondition:
				var c: ACECondition = ace_resource as ACECondition
				code = _tooltip_helper.codegen_preview_for(c.provider_id, c.ace_id, c.params if not c.params.is_empty() else c.parameters)
			elif ace_resource is ACEAction:
				var a: ACEAction = ace_resource as ACEAction
				code = _tooltip_helper.codegen_preview_for(a.provider_id, a.ace_id, a.params if not a.params.is_empty() else a.parameters)
			if not code.strip_edges().is_empty():
				return sentence_prefix + "GDScript:\n%s" % EventSheetBBCodeLite.literal(code)
			# Nothing else to say → at least the sentence (a trigger cell with no ACE description).
			if not sentence_prefix.is_empty():
				return sentence.strip_edges()
	# Custom block rows ask their registered kind first: hover_text() lets a pack-defined kind
	# explain its row on hover (BBCode renders styled), the same way built-ins do.
	var kind_row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
	if kind_row_data != null and kind_row_data.source_resource != null:
		var block_kind: EventSheetBlockKind = EventSheetBlockRegistry.kind_for(kind_row_data.source_resource)
		if block_kind != null:
			var kind_hover: String = block_kind.hover_text(kind_row_data.source_resource)
			if not kind_hover.strip_edges().is_empty():
				return kind_hover
	# Raw GDScript blocks are the one row whose codegen is literally themselves - advertise
	# that the block compiles verbatim (the escape hatch is transparent, not a black box).
	var raw_row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
	if raw_row_data != null and raw_row_data.source_resource is RawCodeRow:
		var raw_block: RawCodeRow = raw_row_data.source_resource as RawCodeRow
		var first_line: String = EventSheetBBCodeLite.literal(raw_block.code.split("\n")[0]) if not raw_block.code.is_empty() else ""
		var tip: String = "GDScript (verbatim):\n%s\nEmitted as-is into the generated script - select to highlight its lines in the GDScript panel." % first_line
		if not raw_block.note.strip_edges().is_empty():
			tip = "%s - %s\n%s" % [EventSheetBBCodeLite.literal(raw_block.note),"GDScript (verbatim)", tip.split("\n", true, 1)[1] if tip.contains("\n") else tip]
		# Import triage: when a line couldn't lift into a structured ACE, say why right here.
		if not raw_block.lift_note.strip_edges().is_empty():
			tip += "\n⚠ Stayed as code: %s" % EventSheetBBCodeLite.literal(raw_block.lift_note)
		# A block kept as code on purpose says why, so it is never mistaken for one the reader missed.
		var on_purpose: String = EventSheetValueLiteralRows.code_on_purpose(raw_block.code,
			_inside_long_text(int(hit.get("row_index", -1))))
		if not on_purpose.is_empty():
			tip += "\n%s" % on_purpose
		return tip
	return tooltip_text


## What a hovered mark means, or "" when the hovered span is not one. The text comes from the
## Manual's own legend table, so the hover and the legend page can never say two different things.
## What the OTHER vocabulary calls the hovered word, or "" when the hovered span is not one of
## the sheet's nouns. The whole lens is one lookup on the span's own text, so nothing about a row
## has to know it is being read through a glossary.
func _glossary_tooltip(hit: Dictionary) -> String:
	var row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
	var span_index: int = int(hit.get("span_index", -1))
	if row_data == null or span_index < 0 or span_index >= row_data.spans.size():
		return ""
	var span: EventSheetSemanticSpan = row_data.spans[span_index]
	if span == null:
		return ""
	return EventSheetWords.glossary_hover(span.text)


## What an action cell that writes one axis of a node's place adds to its hover: which place the
## axis measures and the name of the other one. "" for every other cell.
func _axis_note(hit: Dictionary) -> String:
	var row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
	var metadata: Dictionary = hit.get("span_metadata", {}) if hit.get("span_metadata", {}) is Dictionary else {}
	if row_data == null:
		return ""
	var action: Resource = _resolve_ace_resource(row_data.source_resource, "action", int(metadata.get("ace_index", -1)))
	return EventSheetSentence.axis_hover_of_action(action,
			EventSheetViewportReadingRows.variable_value_types(_sheet))


func _mark_tooltip(hit: Dictionary) -> String:
	var row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
	var span_index: int = int(hit.get("span_index", -1))
	if row_data == null or span_index < 0 or span_index >= row_data.spans.size():
		return ""
	var span: EventSheetSemanticSpan = row_data.spans[span_index]
	if span == null:
		return ""
	var help: String = ReadingDoors.doc_reference().mark_help(span.text)
	if help.is_empty():
		return ""
	return "%s
%s" % [help, EventSheetL10n.translate("Press F1 for the Manual's page on the marks.")]


## The hover-preview payload for a variable row, or {} when the variable is not exported (nothing to
## preview - the Inspector never shows it). Tree variables carry themselves as source_resource; dict
## (sheet-level) variables resolve through the sheet's descriptor, with combo options riding along so
## the mock shows the dropdown.
func _inspector_preview_payload(hit: Dictionary, metadata: Dictionary) -> Dictionary:
	var row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
	if row_data == null:
		return {}
	if row_data.source_resource is LocalVariable:
		var tree_var: LocalVariable = row_data.source_resource as LocalVariable
		if not tree_var.exported:
			return {}
		return {
			"name": tree_var.name,
			"type_name": tree_var.type_name,
			"default_text": EventSheetVariableOwners.default_text(tree_var.default_value),
			"attributes": (tree_var.attributes as Dictionary).duplicate() if tree_var.attributes is Dictionary else {},
			"constant": tree_var.is_constant
		}
	if str(metadata.get("variable_scope", "")) == "global" and _sheet != null:
		var descriptor: Variant = _sheet.variables.get(str(metadata.get("variable_name", "")))
		if not (descriptor is Dictionary):
			return {}
		var descriptor_dict: Dictionary = descriptor as Dictionary
		if not bool(descriptor_dict.get("exported", true)):
			return {}
		var attributes: Dictionary = (descriptor_dict.get("attributes") as Dictionary).duplicate() if descriptor_dict.get("attributes") is Dictionary else {}
		var combo_options: Array = descriptor_dict.get("options") if descriptor_dict.get("options") is Array else []
		if not combo_options.is_empty():
			attributes["options"] = combo_options
		return {
			"name": str(metadata.get("variable_name", "")),
			"type_name": str(descriptor_dict.get("type", "Variant")),
			"default_text": EventSheetVariableOwners.default_text(descriptor_dict.get("default")),
			"attributes": attributes,
			"constant": bool(metadata.get("is_constant", false))
		}
	return {}


## Static shim kept for callers that reach in by class name (e.g. tests/gdscript_pairing_test.gd
## calls EventSheetViewport.fill_codegen_template(...)). Forwards to the helper's pure implementation.
static func fill_codegen_template(template: String, params: Dictionary) -> String:
	return EventSheetViewportTooltipHelper.fill_codegen_template(template, params)


func _hit_test(position: Vector2) -> Dictionary:
	var row_index: int = _row_metrics_helper.row_index_at_y(position.y)
	if row_index < 0 or row_index >= _flat_rows.size():
		return {}
	var layout: Dictionary = _layout_builder.get_or_build_row_layout(
		row_index,
		_get_logical_canvas_width(),
		_get_font(),
		_get_font_size()
	)
	var row_data: EventRowData = _row_at(row_index)
	return _hit_test_helper.hit_test_row(
		position,
		row_index,
		layout,
		row_data,
		_row_builder._resolve_span_lane,
		_find_condition_span_index
	)


## THE WHOLE CARD IS THE TARGET. What a left press at a logical point aims at, in one answer the
## input handler and the tests both read: the event it landed in, the cell it landed ON, or the
## canvas outside every card. An event's card is everything the event is drawn as - its number in
## the gutter, both lanes, the padding, the gaps between its cells, the band under the shorter lane
## and every row of a statement that reads as several - so the only places left to the canvas are
## above the first event and below the last, which is exactly where a box selection should start.
## The strips either side of the sheet (the side panel's rail, the scroll area's padding) are not part of
## this canvas at all: the dock's margin handler clears the selection for a press there.
##
## A press that resolved to a cell only because it was somewhere on that cell's LINE (to the right
## of the words, in the gap under them) is an event press: the cell keeps its own body, and the
## empty band beside an OR'd condition stops selecting that one condition alone.
##   {"target": "event"/"cell"/"canvas", "row_index": int, "event_index": int, "span_index": int}
func press_target_at(local_position: Vector2) -> Dictionary:
	var hit: Dictionary = _hit_test(local_position)
	var row_index: int = int(hit.get("row_index", -1))
	if row_index < 0:
		return {"target": "canvas", "row_index": -1, "event_index": -1, "span_index": -1}
	var span_index: int = int(hit.get("span_index", -1))
	if bool(hit.get("line_fallback", false)):
		span_index = -1
	return {
		"target": "cell" if span_index >= 0 else "event",
		"row_index": row_index,
		"event_index": statement_lead_index(row_index),
		"span_index": span_index
	}


## Where a nested event's block begins when the look draws nesting as lines in the margin: the slot
## its trigger mark sits in, one step in from its parent's. 0.0 for a top-level event, a row that is
## not an event, or a look that nests by other means.
func nested_block_left(row_index: int) -> float:
	var row_data: EventRowData = _row_at(statement_lead_index(row_index))
	var event_style: EventSheetEventStyle = _get_event_style()
	if row_data == null or event_style == null or not event_style.sub_event_strips:
		return 0.0
	if row_data.row_type != EventRowData.RowType.EVENT:
		return 0.0
	return EventSheetRowRenderer.nested_block_left_for(row_data.indent, event_style.sub_event_indent)


## THE EVENT'S OWN RECTANGLE: the union of every row one event is drawn on, from the left edge of
## the number gutter to the end of the action lane. One event is one shape whether it reads as one
## row or several, and a press anywhere in it lands on that event. The card PAINTED round it is
## event_card_border_rect, which takes the number gutter off the front and, for a nested event in a
## look that nests by lines, starts where its block does (nested_block_left).
func event_card_rect(row_index: int) -> Rect2:
	if row_index < 0 or row_index >= _flat_rows.size():
		return Rect2()
	var lead: int = statement_lead_index(row_index)
	var last: int = statement_last_index(row_index)
	var top: float = _row_metrics_helper.row_top(lead)
	var bottom: float = _row_metrics_helper.row_top(last) + _row_metrics_helper.row_height(last)
	return Rect2(0.0, top, _get_logical_canvas_width(), maxf(bottom - top, 0.0))


## THE CARD'S PAINTED RECTANGLE: the event's own rectangle with the number gutter taken off the
## front, because the number is a MARGIN mark and a card that swallowed it would say the number was
## part of the event's content. The theme's gutter gap widens that margin; the right edge sits one
## pixel inside the canvas so the stroke is drawn rather than clipped.
func event_card_border_rect(row_index: int) -> Rect2:
	var card: Rect2 = event_card_rect(row_index)
	if card.size.y <= 0.0:
		return card
	var event_style: EventSheetEventStyle = _get_event_style()
	var gap: float = float(event_style.event_card_gutter_gap) if event_style != null else 0.0
	var left: float = float(EventSheetPalette.GUTTER_WIDTH) + gap
	# A theme that draws the trigger icon in the number gutter frames the gutter as the card's first
	# column, so the number sits inside the event the way the Inspector's rows hold their labels.
	if event_style != null and event_style.trigger_icon_in_gutter:
		left = 0.0
	# A look that draws nesting as lines in the margin frames a NESTED event from where its block
	# starts, so the number column and the lines of its ancestors stand outside the card.
	var nested_left: float = nested_block_left(row_index)
	if nested_left > 0.0:
		left = nested_left
	return Rect2(left, card.position.y, maxf(card.size.x - left - 1.0, 0.0), card.size.y)


func _maybe_request_ace_edit(hit: Dictionary, row_index: int) -> bool:
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null or row_data.row_type != EventRowData.RowType.EVENT:
		return false
	var span_index: int = int(hit.get("span_index", -1))
	if span_index >= 0 and span_index < row_data.spans.size():
		var span: EventSheetSemanticSpan = row_data.spans[span_index]
		var metadata: Dictionary = span.metadata if span != null and span.metadata is Dictionary else {}
		var kind: String = str(metadata.get("kind", ""))
		# A published verb's parameter cells ride the SAME edit path as condition/action cells: clicking
		# one opens the thing it names. The dock routes them to the verb's dialog rather than the ACE
		# editor (a parameter is part of a DEFINITION, not a call site).
		if kind in ["condition", "trigger", "action", "verb_param", "verb_param_add"]:
			ace_edit_requested.emit(row_data, span_index, metadata.duplicate(true))
			return true
	return false


func _maybe_request_variable_edit(hit: Dictionary, row_index: int) -> bool:
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null or row_data.row_type != EventRowData.RowType.SECTION:
		return false
	var metadata: Dictionary = {}
	var span_index: int = int(hit.get("span_index", -1))
	if span_index >= 0 and span_index < row_data.spans.size():
		var span: EventSheetSemanticSpan = row_data.spans[span_index]
		if span != null and span.metadata is Dictionary:
			metadata = (span.metadata as Dictionary).duplicate(true)
	if str(metadata.get("kind", "")) != "variable":
		metadata = _row_builder._get_variable_metadata_for_row(row_data)
	if str(metadata.get("kind", "")) != "variable":
		return false
	variable_edit_requested.emit(row_data, metadata)
	return true


func _resolve_drop_mode(hit: Dictionary, position: Vector2) -> String:
	var row_index: int = int(hit.get("row_index", -1))
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null:
		return "before"
	var row_top: float = _row_metrics_helper.row_top(row_index)
	var row_height: float = _row_metrics_helper.row_height(row_index)
	var relative_y: float = clampf(position.y - row_top, 0.0, row_height)
	var inside_zone_top: float = row_height * DROP_ZONE_INSIDE_TOP
	var inside_zone_bottom: float = row_height * DROP_ZONE_INSIDE_BOTTOM
	var is_in_inside_zone: bool = (
		relative_y >= inside_zone_top and relative_y <= inside_zone_bottom
	)
	# Dragging a variable onto another variable's middle band folds them into one Inspector-group
	# "folder" (edges keep meaning reorder-before/after, exactly like dropping between rows).
	if is_in_inside_zone and _drag_row_indices.size() == 1 \
			and _row_is_variable(_row_at(_drag_row_index)) and _row_is_variable(row_data) \
			and row_index != _drag_row_index:
		return "group"
	# A comment row dropped on an event's action column joins that action list, between the actions it
	# is dropped between: a `#` line among the event's statements.
	var action_slot: int = comment_action_drop_slot(hit, position)
	if action_slot >= 0:
		return "%s%d" % [ACTION_LIST_DROP_PREFIX, action_slot]
	# An EVENT carried over another event: its right half takes it as a sub-event, its left half as a
	# sibling before or after it - the half the pointer is on says which, whatever the row's height.
	var carried: EventRowData = _row_at(_drag_row_index)
	if carried != null and carried.row_type == EventRowData.RowType.EVENT and carried.source_resource is EventRow \
			and row_data.row_type == EventRowData.RowType.EVENT and row_data.source_resource is EventRow:
		if position.x >= _get_logical_canvas_width() * 0.5:
			return "inside"
		return "after" if relative_y > row_height * DROP_ZONE_AFTER_THRESHOLD else "before"
	# An enum or a signal is a class-level declaration: GDScript has no place for one inside an event's
	# body, and the state row (which acts for its enum) dropped there would take the machine apart. It
	# goes before or after the row it is carried over, never into it.
	var class_level_only: bool = carried != null and (carried.source_resource is EnumRow or carried.source_resource is SignalRow)
	var supports_inside_drop: bool = not class_level_only and row_data.row_type in [
		EventRowData.RowType.EVENT,
		EventRowData.RowType.GROUP,
		EventRowData.RowType.REGION
	]
	if supports_inside_drop and is_in_inside_zone:
		return "inside"
	return "after" if relative_y > row_height * DROP_ZONE_AFTER_THRESHOLD else "before"


## The place in an event's action list a dragged comment row would take when let go at `position`
## over `hit`: the index it is inserted at, or -1 when this is no such drop (one comment row dragged,
## over the action column of an event that is not itself). Also keeps the slot for the drop line.
func comment_action_drop_slot(hit: Dictionary, position: Vector2) -> int:
	_drag_comment_action_slot = {}
	var row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
	var dragged: EventRowData = _row_at(_drag_row_index)
	if row_data == null or dragged == null or _drag_row_indices.size() > 1 or dragged == row_data:
		return -1
	if not (dragged.source_resource is CommentRow) or not (row_data.source_resource is EventRow):
		return -1
	if row_data.row_type != EventRowData.RowType.EVENT or str(hit.get("lane", "")) != "action":
		return -1
	var slot: Dictionary = _resolve_lane_drop_target(row_data, "action", position)
	_drag_comment_action_slot = slot
	var ace_index: int = int(slot.get("ace_index", -1))
	match str(slot.get("insert_mode", "append")):
		"before":
			return maxi(ace_index, 0)
		"after":
			return ace_index + 1
	return (row_data.source_resource as EventRow).actions.size()


## True for any variable row (global dict var or tree LocalVariable) - the grouping gesture's guard.
func _row_is_variable(row_data: EventRowData) -> bool:
	return row_data != null and not row_data.spans.is_empty() \
		and row_data.spans[0].metadata is Dictionary \
		and str((row_data.spans[0].metadata as Dictionary).get("kind", "")) == "variable"


func _resolve_lane_drop_target(row_data: EventRowData, lane: String, position: Vector2) -> Dictionary:
	var target_kind: String = "action" if lane == "action" else "condition"
	var ace_span_indices: Array[int] = _get_lane_ace_span_indices(row_data, target_kind)
	if ace_span_indices.is_empty():
		return {"ace_index": -1, "insert_mode": "append"}
	for span_index in ace_span_indices:
		var span: EventSheetSemanticSpan = row_data.spans[span_index]
		if span == null:
			continue
		var ace_index: int = int((span.metadata as Dictionary).get("ace_index", -1))
		if position.x <= span.rect.get_center().x:
			return {"ace_index": ace_index, "insert_mode": "before"}
	var last_span: EventSheetSemanticSpan = row_data.spans[ace_span_indices[ace_span_indices.size() - 1]]
	var last_ace_index: int = int((last_span.metadata as Dictionary).get("ace_index", -1))
	return {"ace_index": last_ace_index, "insert_mode": "after"}


func _validate_ace_drag_target(row_data: EventRowData, lane: String) -> Dictionary:
	if row_data == null:
		return {"valid": true}
	var target_event: EventRow = ace_owner(row_data.source_resource)
	if target_event == null:
		return {"valid": true}
	# A local is visible to the event that declares it and to that event's sub-events, and to
	# nothing else - so an action that USES one may not be dropped where the name means nothing. The
	# refusal names the variable, because that is the one thing a reader has to move or rename.
	var out_of_scope: String = _out_of_scope_drag_name(target_event)
	if not out_of_scope.is_empty():
		return {
			"valid": false,
			"message": EventSheetL10n.translate("%s is not visible here") % out_of_scope
		}
	# The other half of the same promise: a Local row may be dragged into another event - that
	# MOVES the declaration - but not out from under rows that still use the name.
	var stranded: String = _stranded_drag_name(target_event)
	if not stranded.is_empty():
		return {
			"valid": false,
			"message": EventSheetL10n.translate("%s is still used here") % stranded
		}
	if lane != "condition":
		return {"valid": true}
	var trigger_entry_count: int = 0
	var excluded_resources: Array = []
	for entry in _drag_ace_entries:
		if not _entry_is_trigger_like(entry):
			continue
		trigger_entry_count += 1
		if not _drag_ace_copy_mode:
			var ace_resource: Resource = entry.get("ace_resource", null) as Resource
			if ace_resource != null:
				excluded_resources.append(ace_resource)
	if trigger_entry_count <= 0:
		return {"valid": true}
	if trigger_entry_count > 1:
		return {
			"valid": false,
			"message": "Events can only have one trigger."
		}
	if _event_has_trigger_like(target_event, excluded_resources):
		return {
			"valid": false,
			"message": "This event already has a trigger."
		}
	return {"valid": true}


## The local variable the rows being dragged USE that `target_event` cannot see, or "" when the
## drop keeps every name in scope. Answered per drag rather than cached: the sheet is what decides,
## and a drag is the only moment the question is asked.
func _out_of_scope_drag_name(target_event: EventRow) -> String:
	if _drag_ace_entries.is_empty() or _sheet == null:
		return ""
	var resources: Array = []
	for entry in _drag_ace_entries:
		var ace_resource: Resource = entry.get("ace_resource", null) as Resource
		if ace_resource != null:
			resources.append(ace_resource)
	if resources.is_empty():
		return ""
	return EventSheetLocalScope.out_of_scope_name(_sheet as EventSheetResource, target_event, resources)


## The local a moved DECLARATION would strand - a name the dragged rows declare that a row
## staying behind still uses - or "" when nothing is left without it.
func _stranded_drag_name(target_event: EventRow) -> String:
	if _drag_ace_entries.is_empty() or _sheet == null:
		return ""
	var resources: Array = []
	for entry in _drag_ace_entries:
		var ace_resource: Resource = entry.get("ace_resource", null) as Resource
		if ace_resource != null:
			resources.append(ace_resource)
	if resources.is_empty():
		return ""
	return EventSheetLocalScope.stranded_name(_sheet as EventSheetResource, target_event, resources)


# Static forwarders: tests call these BY CLASS NAME (EventSheetViewport.wrapped_line_count / 
# EventSheetViewport._row_index_at_y). They forward to the pure statics on EventSheetViewportRowMetrics.
static func wrapped_line_count(text: String, wrap_width: float, font: Font, font_size: int) -> int:
	return EventSheetViewportRowMetrics.wrapped_line_count(text, wrap_width, font, font_size)


static func _row_index_at_y(metrics: Array, y: float) -> int:
	return EventSheetViewportRowMetrics._row_index_at_y(metrics, y)


func _get_selected_span_count() -> int:
	var total: int = 0
	for indices in _selected_span_indices.values():
		total += (indices as Array).size()
	return total


# ── a ternary pair is ONE statement ─────────────────────────────────────────────────────────────
# A statement carrying a ternary draws as a condition row, its branch rows and an Else - several rows
# over ONE unchanged action inside ONE unchanged event. Every row of that reading carries the same
# `ternary_anchor_uid`, and the four helpers below are the only places the rest of the editor has to
# know about it: which row leads a pair, where a pair ends, how a drop target inside one is snapped
# out of it, and how the arrow keys step past it. Everything else (delete, cut/copy, the context menu,
# the ACE editors) already addresses the RESOURCE, which never changed.


## The flat index of the row a statement leads with. Handed any row of a ternary pair it walks back to
## the pair's first row; handed anything else it answers with the index it was given.
func statement_lead_index(row_index: int) -> int:
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null or row_data.ternary_anchor_uid.is_empty():
		return row_index
	var statement: String = row_data.statement_uid()
	var lead: int = row_index
	while lead > 0:
		var previous: EventRowData = _row_at(lead - 1)
		if previous == null or previous.statement_uid() != statement:
			break
		lead -= 1
	return lead


## The flat index of a statement's LAST row - the bottom of a ternary pair, or the row itself.
func statement_last_index(row_index: int) -> int:
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null or row_data.ternary_anchor_uid.is_empty():
		return row_index
	var statement: String = row_data.statement_uid()
	var last: int = row_index
	while last + 1 < _flat_rows.size():
		var next_row: EventRowData = _row_at(last + 1)
		if next_row == null or next_row.statement_uid() != statement:
			break
		last += 1
	return last


## Snaps a row drop target OUT of a ternary pair. A pair is one statement, not an editable event, so
## there is no such thing as dropping between its rows: "before" lands above the whole pair, "after"
## below it, and an "inside" that landed on a reading rather than on the pair's own lead row becomes
## "after" the pair. Dropping inside the LEAD row still nests (the head is the event itself, and its
## sub-events draw below the branch rows exactly as they did before the pair existed).
func normalize_row_drop_target(row_index: int, drop_mode: String) -> Dictionary:
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null or row_data.ternary_anchor_uid.is_empty():
		return {"index": row_index, "mode": drop_mode}
	var lead: int = statement_lead_index(row_index)
	if drop_mode == "before":
		return {"index": lead, "mode": "before"}
	if drop_mode == "inside" and row_index == lead:
		return {"index": lead, "mode": "inside"}
	return {"index": statement_last_index(row_index), "mode": "after"}


## The next row an arrow key should land on: the pair the caret is standing in is stepped over as the
## one row it reads as, so Up/Down can never park on a phantom half of a statement.
func step_selection_index(from_index: int, direction: int) -> int:
	if _flat_rows.is_empty() or direction == 0:
		return from_index
	var from_row: EventRowData = _row_at(from_index)
	var statement: String = from_row.statement_uid() if from_row != null else ""
	var index: int = from_index + direction
	while index >= 0 and index < _flat_rows.size():
		var candidate: EventRowData = _row_at(index)
		if candidate == null or statement.is_empty() or candidate.statement_uid() != statement:
			return index
		index += direction
	return index


## True when a drop target is another reading of a statement the drag is already carrying. The
## indices differ (a pair draws several rows), the statement does not, so the drop is a no-op.
func drag_targets_dragged_statement(target_row: EventRowData) -> bool:
	if target_row == null:
		return false
	var target_statement: String = target_row.statement_uid()
	for dragged_index: int in _drag_row_indices:
		var dragged: EventRowData = _row_at(dragged_index)
		if dragged != null and dragged.statement_uid() == target_statement:
			return true
	return false


## Opens the ONE statement a ternary pair reads, from any of its rows. Returns false for every row
## that is not part of such a pair, so the caller's normal edit routing runs unchanged.
func request_ternary_statement_edit(row_data: EventRowData) -> bool:
	if row_data == null or row_data.ternary_action_index < 0:
		return false
	if not (row_data.source_resource is EventRow):
		return false
	var event_row: EventRow = row_data.source_resource as EventRow
	var action_index: int = row_data.ternary_action_index
	if action_index >= event_row.actions.size():
		return false
	var statement: Resource = event_row.actions[action_index]
	if statement is RawCodeRow:
		raw_code_edit_requested.emit(statement, true)
		return true
	if statement is ACEAction:
		ace_edit_requested.emit(row_data, -1, {"kind": "action", "ace_index": action_index})
		return true
	return false


## The flat indices the selection stands for - ONE per selected statement. A ternary pair draws
## several rows over a single statement, so only the first of them is returned: everything downstream
## (delete, cut/copy, move, indent, drag payloads) then acts on that statement exactly once.
func _get_selected_row_indices() -> Array[int]:
	var indices: Array[int] = []
	var seen: Dictionary = {}
	for index in range(_flat_rows.size()):
		var row_data: EventRowData = _row_at(index)
		if row_data == null:
			continue
		var statement_key: String = row_data.statement_uid()
		if not _selected_row_uids.has(statement_key) or seen.has(statement_key):
			continue
		seen[statement_key] = true
		indices.append(index)
	return indices


func _collect_descendant_row_uids(row_data: EventRowData) -> Array:
	var uids: Array = []
	if row_data == null:
		return uids
	var stack: Array = row_data.children.duplicate()
	while not stack.is_empty():
		var child: EventRowData = stack.pop_back() as EventRowData
		if child == null:
			continue
		# A branch row of a ternary pair answers with the head's uid, so cascading a selection down a
		# subtree can never introduce a second key for one statement.
		uids.append(child.statement_uid())
		for grand_child in child.children:
			stack.append(grand_child)
	return uids


func _get_draggable_ace_entries(
	row_data: EventRowData,
	kind: String,
	ace_index: int,
	_span_index: int
) -> Array:
	var selected_entries: Array = get_selected_ace_entries()
	if not selected_entries.is_empty():
		var matching_entries: Array = []
		for entry in selected_entries:
			if str(entry.get("kind", "")) == kind:
				matching_entries.append(entry)
		if not matching_entries.is_empty():
			for entry in matching_entries:
				if (
					entry.get("row_uid", "") == row_data.row_uid
					and int(entry.get("ace_index", -1)) == ace_index
				):
					return matching_entries
	return [_build_ace_drag_entry(row_data, kind, ace_index)]


func _build_ace_drag_entry(row_data: EventRowData, kind: String, ace_index: int) -> Dictionary:
	return {
		"row_uid": row_data.row_uid if row_data != null else "",
		"kind": kind,
		"ace_index": ace_index,
		"source_resource": row_data.source_resource if row_data != null else null,
		"ace_resource": _resolve_ace_resource(
			row_data.source_resource if row_data != null else null,
			kind,
			ace_index
		)
	}


func _resolve_ace_resource(source_resource: Resource, kind: String, ace_index: int) -> Resource:
	var event_row: EventRow = ace_owner(source_resource)
	if event_row == null or ace_index < 0:
		return null
	match kind:
		"trigger":
			return event_row.trigger
		"condition":
			if ace_index < event_row.conditions.size():
				return event_row.conditions[ace_index]
		"action":
			if ace_index < event_row.actions.size() and event_row.actions[ace_index] is Resource:
				return event_row.actions[ace_index]
	return null


## The event whose conditions and actions a row's cells are: the row's own event, or - on a
## function's head - the step whose actions the head draws, while that function's body can be edited.
## Null for every other row.
func ace_owner(resource: Resource) -> EventRow:
	if resource is EventRow:
		return resource as EventRow
	if resource is EventFunction and _row_builder._function_body_editable(resource as EventFunction):
		return (resource as EventFunction).lane_event()
	return null


func _find_condition_span_index(row_data: EventRowData, ace_index: int) -> int:
	return _find_ace_span_index(row_data, "condition", ace_index)


func _get_lane_ace_span_indices(row_data: EventRowData, kind: String) -> Array[int]:
	var span_indices: Array[int] = []
	if row_data == null:
		return span_indices
	for span_index in range(row_data.spans.size()):
		var span: EventSheetSemanticSpan = row_data.spans[span_index]
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if str(metadata.get("kind", "")) != kind:
			continue
		if int(metadata.get("ace_index", -1)) < 0:
			continue
		span_indices.append(span_index)
	return span_indices


func _build_ace_drag_preview_rect(
	row_data: EventRowData,
	lane: String,
	ace_index: int,
	insert_mode: String,
	condition_lane_rect: Rect2,
	action_lane_rect: Rect2
) -> Rect2:
	return _drag_preview_helper.build_ace_drag_preview_rect(
		row_data,
		lane,
		ace_index,
		insert_mode,
		condition_lane_rect,
		action_lane_rect,
		_get_event_line_height(_get_font_size()),
		float(_get_event_style().action_lane_padding),
		float(_get_event_style().condition_lane_padding),
		_find_ace_span_index,
		_get_lane_ace_span_indices,
		_get_span_gap
	)


func _build_drag_feedback_rect(
	preview_rect: Rect2,
	lane_rect: Rect2,
	message: String,
	font: Font,
	font_size: int
) -> Rect2:
	if lane_rect.size == Vector2.ZERO or message.is_empty():
		return Rect2()
	var text_size: Vector2 = font.get_string_size(
		message,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		max(font_size - 1, 10)
	)
	var bubble_size: Vector2 = Vector2(text_size.x + 16.0, text_size.y + 10.0)
	var bubble_x: float = preview_rect.position.x if preview_rect.size != Vector2.ZERO else lane_rect.position.x + 8.0
	bubble_x = clampf(
		bubble_x,
		lane_rect.position.x + 6.0,
		max(lane_rect.end.x - bubble_size.x - 6.0, lane_rect.position.x + 6.0)
	)
	var bubble_y: float = (
		preview_rect.position.y - bubble_size.y - 6.0
		if preview_rect.size != Vector2.ZERO
		else lane_rect.position.y + 6.0
	)
	bubble_y = max(bubble_y, lane_rect.position.y + 4.0)
	return Rect2(Vector2(bubble_x, bubble_y), bubble_size)


func _find_ace_span_index(row_data: EventRowData, kind: String, ace_index: int) -> int:
	if row_data == null:
		return -1
	for span_index in range(row_data.spans.size()):
		var span: EventSheetSemanticSpan = row_data.spans[span_index]
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if (
			str(metadata.get("kind", "")) == kind
			and int(metadata.get("ace_index", -1)) == ace_index
		):
			return span_index
	return -1


## True when the row at `row_index` sits inside a text opened by triple quotes on a row above it: the
## quotes the rows above it write are counted, and an odd count leaves a text open. Asked on hover only.
func _inside_long_text(row_index: int) -> bool:
	var quotes: int = 0
	var counted: Resource = null
	for index: int in range(row_index - 1, maxi(row_index - LONG_TEXT_LOOKBACK, 0) - 1, -1):
		var row_data: EventRowData = _row_at(index)
		# An opened code card is two rows of one block; its quotes are counted once.
		if row_data == null or (row_data.source_resource != null and row_data.source_resource == counted):
			continue
		counted = row_data.source_resource
		if row_data.source_resource is RawCodeRow:
			quotes += (row_data.source_resource as RawCodeRow).code.count("\"\"\"")
			continue
		# Any other row may show its value twice (the value, then its code echo), so the quotes it
		# writes are the most any one of its spans shows.
		var most: int = 0
		for span: EventSheetSemanticSpan in row_data.spans:
			most = maxi(most, span.text.count("\"\"\"") if span != null else 0)
		quotes += most
	return quotes % 2 == 1


func _row_at(index: int) -> EventRowData:
	if index < 0 or index >= _flat_rows.size():
		return null
	return _flat_rows[index].get("row")


func _group_children(group: EventGroup) -> Array[Resource]:
	return EventSheetGroupFacts.children(group)


func _group_name(group: EventGroup) -> String:
	return EventSheetGroupFacts.display_name(group)


func _function_call_label(action: ACEAction) -> String:
	return _row_builder._function_call_label(action)


func _format_condition_descriptor(condition: ACECondition) -> String:
	return _row_builder._format_condition_descriptor(condition)


func _entry_is_trigger_like(entry: Dictionary) -> bool:
	if str(entry.get("kind", "")) == "trigger":
		return true
	var ace_resource: Resource = entry.get("ace_resource", null) as Resource
	return ace_resource is ACECondition and _row_builder._is_trigger_condition(ace_resource as ACECondition)


func _event_has_trigger_like(event_row: EventRow, excluded_resources: Array = []) -> bool:
	if event_row == null:
		return false
	if event_row.trigger != null and not excluded_resources.has(event_row.trigger):
		return true
	if not event_row.trigger_id.is_empty():
		return true
	for condition in event_row.conditions:
		if not (condition is ACECondition):
			continue
		if excluded_resources.has(condition):
			continue
		if _row_builder._is_trigger_condition(condition as ACECondition):
			return true
	return false


# Static forwarder: value-range extraction is a pure text → ranges helper that now lives on
# EventSheetViewportRowBuilder. Kept here in case anything resolves it by the viewport's class name.
static func _value_ranges_for(text: String) -> Array:
	return EventSheetViewportRowBuilder._value_ranges_for(text)

# Test-only bridge for the row builder's private _pending_display_bbcode one-shot flag. On the real
# render path the flag never crosses this boundary - the writers (_format_*_descriptor) and the reader
# (_make_span) all live in EventSheetViewportRowBuilder and run against its own private flag. bbcode_and_pill_test
# pokes THIS field then calls the _make_span delegate below, which pushes it into the builder; so the
# test needs no edit. Nothing internal reads this var.
var _pending_display_bbcode: bool = false

# Same bridge for the builder's _pending_param_ranges one-shot (the event-sheet parameter emphasis):
# tests poke this then call the delegate; the real render path never crosses here.
var _pending_param_ranges: Dictionary = {}


func _make_span(text: String, span_type: int, metadata: Dictionary = {}) -> EventSheetSemanticSpan:
	_row_builder._pending_display_bbcode = _pending_display_bbcode
	_pending_display_bbcode = false
	if not _pending_param_ranges.is_empty():
		_row_builder._pending_param_ranges = _pending_param_ranges
		_pending_param_ranges = {}
	return _row_builder._make_span(text, span_type, metadata)


func _resolve_lane_for_row(row_data: EventRowData, span_index: int) -> String:
	if row_data == null:
		return "condition"
	if row_data.row_type != EventRowData.RowType.EVENT:
		return "condition"
	if span_index >= 0 and span_index < row_data.spans.size():
		return _row_builder._resolve_span_lane(row_data.spans[span_index])
	return _focused_lane


func _toggle_breakpoint(row_index: int) -> void:
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null:
		return
	# A breakpoint is per EVENT, so it is stored against the statement uid: F9 on any row of a ternary
	# pair breaks on the one event, and the dot draws once, on the row the pair leads with.
	var breakpoint_key: String = row_data.statement_uid()
	var breakpoint_on: bool = not _breakpoint_rows.has(breakpoint_key)
	row_data.breakpoint_enabled = breakpoint_on
	# Persist onto the model so debug compiles (sheet.emit_breakpoints) see it.
	if row_data.source_resource is EventRow:
		(row_data.source_resource as EventRow).debug_break = breakpoint_on
	if breakpoint_on:
		_breakpoint_rows[breakpoint_key] = true
	else:
		_breakpoint_rows.erase(breakpoint_key)
	queue_redraw()


func set_row_disabled(row_uid: String, disabled: bool) -> void:
	if row_uid.is_empty():
		return
	if disabled:
		_row_disabled_state[row_uid] = true
	else:
		_row_disabled_state.erase(row_uid)
	_refresh_rows()


func _configure_viewport() -> void:
	# Runs from _init AND from _ready, so a figure configured before it entered the tree would
	# otherwise be handed the editing surface's focus and mouse settings back on tree entry.
	if figure_mode:
		_configure_figure_viewport()
		return
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _configure_figure_viewport() -> void:
	focus_mode = Control.FOCUS_NONE
	# Pointer events never reach a figure at all: the input handlers early-return as well, but
	# an illustration that highlights rows under the cursor already reads as an editing surface.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A figure sizes to its rows, so it must not be stretched by its host in either axis.
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN


func _find_definition(provider_id: String, ace_id: String) -> ACEDefinition:
	if _ace_registry == null:
		return null
	return _ace_registry.find_definition(provider_id, ace_id)


func _get_font() -> Font:
	var font: Font = get_theme_default_font()
	if font == null:
		font = ThemeDB.fallback_font
	# The reader's own way of reading, applied last: a font they pointed the sheet at, and the
	# open letter spacing of dyslexia-friendly text. Costs nothing when neither was asked for.
	return EventSheetAccessibility.reading_font(font)


func _get_font_size() -> int:
	var theme_size: int = get_theme_default_font_size()
	var font_size: int = theme_size if theme_size > 0 else FONT_SIZE
	# A theme that states its own text size (the Editor Native starter's 12 px) draws at that size,
	# scaled for the editor, and never larger than the editor's own font.
	var stated: int = _get_event_style().row_font_size
	if stated > 0:
		font_size = mini(font_size, EventSheetPalette.scaled(stated))
	return font_size


func _get_scroll_container() -> ScrollContainer:
	return get_parent() as ScrollContainer


func _get_scroll_offset() -> int:
	var scroll: ScrollContainer = _get_scroll_container()
	if scroll == null:
		return 0
	return scroll.scroll_vertical


func _get_viewport_height() -> float:
	var scroll: ScrollContainer = _get_scroll_container()
	if scroll != null and scroll.size.y > 0.0:
		return scroll.size.y
	return size.y if size.y > 0.0 else 240.0


func _get_scroll_width() -> float:
	var scroll: ScrollContainer = _get_scroll_container()
	if scroll != null and scroll.size.x > 0.0:
		if not workspace_bands_folded():
			return scroll.size.x
		# The folded workspace pads the scroll's panel at both sides, so the sheet fills what is
		# inside the padding rather than overflowing it into a sideways scroll.
		var panel: StyleBox = scroll.get_theme_stylebox("panel")
		var padding: float = panel.get_margin(SIDE_LEFT) + panel.get_margin(SIDE_RIGHT) if panel != null else 0.0
		return maxf(scroll.size.x - padding, 1.0)
	return size.x if size.x > 0.0 else 640.0


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	# An object dragged off the Object bar is welcome anywhere on the canvas: that drag IS how
	# an event sheet starts using an object, and where it lands decides whether it opens Add condition
	# (empty canvas or an event's own band) or Add action (an existing event's action lane).
	if is_object_bar_drag(data) or is_input_action_drag(data):
		return true
	# A scene-tree node dragged ONTO a condition/action param VALUE → fill that param with the node
	# reference, but only when the param can hold one (not a plain number/bool cell), so the cursor reads
	# as droppable exactly where the drop will land somewhere sensible.
	if _is_node_path_drag(data):
		var node_target: Dictionary = _param_value_at(_to_logical_position(at_position))
		if not node_target.is_empty() and _param_accepts_node_ref(node_target.get("ace"), str(node_target.get("param_id", ""))):
			return true
		# Anywhere else it is a node the sheet may start using: the same welcome an Objects-list drag gets.
		return _scene_drag_names_a_node(data)
	# An Inspector property drag is welcome anywhere: on a param VALUE it inserts the
	# access expression, anywhere else it becomes a Set Property action.
	if is_property_drag(data):
		return true
	return not _resolve_dropped_source_objects(data).is_empty() \
		or not _resolve_dropped_asset_paths(data).is_empty()


func _drop_data(at_position: Vector2, data: Variant) -> void:
	var _here: RefCounted = load("res://addons/eventsheet/editor/said_here.gd").here(self, "pointer")
	# An Input Map action dropped on the canvas starts the event it is for: "On <action>
	# pressed". Where it lands only decides where the new event goes.
	if is_input_action_drag(data):
		var action_row_index: int = _row_metrics_helper.row_index_at_y(at_position.y)
		var action_row: EventRowData = _row_at(action_row_index) if action_row_index >= 0 else null
		input_action_dropped.emit(str((data as Dictionary).get("label", "")),
			action_row.source_resource if action_row != null else null)
		return
	# An object dropped from the Object bar. Landing on an existing event's ACTION lane means
	# "do something to it here"; landing anywhere else means "start an event on it".
	if is_object_bar_drag(data):
		_emit_object_drop(str((data as Dictionary).get("label", "")), at_position)
		return
	# Scene-tree node dropped on a param value: set that param to the node reference (prefers %unique-names
	# via the same converter the params dialog uses), no dialog - the deep-node-friendly gesture.
	if _is_node_path_drag(data):
		var target: Dictionary = _param_value_at(_to_logical_position(at_position))
		if not target.is_empty() and _param_accepts_node_ref(target.get("ace"), str(target.get("param_id", ""))):
			var reference: String = ReadingDoors.params_dialog().drop_data_to_expression(data, _sheet)
			if not reference.is_empty():
				param_node_drop_requested.emit(target.get("ace"), str(target.get("param_id", "")), reference)
				return
	# A Scene-dock node not dropped on a param value is the same gesture as that object dragged off the
	# Objects list: "start an event on it" - Godot's Scene dock is where an unused node comes from.
	if _is_node_path_drag(data):
		var scene_label: String = _scene_drag_label(data)
		if not scene_label.is_empty():
			_emit_object_drop(scene_label, at_position)
			return
	# Inspector property drops: on a param VALUE that takes expressions, insert the access
	# expression ($Sprite.modulate); anywhere else, the dock builds a Set Property action
	# (on the row it landed on, or as a new event) with the CURRENT value pre-filled.
	if is_property_drag(data):
		var parts: Dictionary = property_drop_parts(data, EditorInterface.get_edited_scene_root() if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface") else null, _sheet)
		var value_target: Dictionary = _param_value_at(_to_logical_position(at_position))
		if not value_target.is_empty() and _param_accepts_node_ref(value_target.get("ace"), str(value_target.get("param_id", ""))):
			param_node_drop_requested.emit(value_target.get("ace"), str(value_target.get("param_id", "")), str(parts.get("access", "")))
			return
		var property_row_index: int = _row_metrics_helper.row_index_at_y(at_position.y)
		var property_row: EventRowData = _row_at(property_row_index) if property_row_index >= 0 else null
		property_dropped.emit(property_row.source_resource if property_row != null else null,
			str(parts.get("reference", "")), str(parts.get("property", "")), str(parts.get("value", "")))
		return
	# FileSystem asset drops carry intent: a scene or sound dropped ON an event row
	# becomes a pre-filled action (the dock builds it). Recognized assets are accepted
	# anywhere on the canvas so an empty-space drop can explain itself instead of
	# silently bouncing.
	var asset_paths: PackedStringArray = _resolve_dropped_asset_paths(data)
	if not asset_paths.is_empty():
		var row_index: int = _row_metrics_helper.row_index_at_y(at_position.y)
		var row_data: EventRowData = _row_at(row_index) if row_index >= 0 else null
		asset_dropped.emit(row_data.source_resource if row_data != null else null, asset_paths)
		return
	var source_objects: Array[Object] = _resolve_dropped_source_objects(data)
	if source_objects.is_empty():
		return
	var preview_registry: EventSheetACERegistry = EventSheetACERegistry.new()
	preview_registry.refresh_from_sources(source_objects, false)
	var definitions: Array[ACEDefinition] = preview_registry.get_all_definitions()
	var source_label: String = source_objects[0].get_class()
	if source_objects[0] is Node:
		source_label = (source_objects[0] as Node).name
	ace_preview_requested.emit(source_label, definitions)


## Where an object dropped on the canvas lands: landing on an existing event's ACTION lane means "do
## something to it here"; anywhere else means "start an event on it".
func _emit_object_drop(object_label: String, at_position: Vector2) -> void:
	var object_row_index: int = _row_metrics_helper.row_index_at_y(at_position.y)
	var object_row: EventRowData = _row_at(object_row_index) if object_row_index >= 0 else null
	var in_action_lane: bool = object_row != null \
		and _to_logical_position(at_position).x > size.x * 0.5 \
		and object_row.source_resource is EventRow
	object_bar_dropped.emit(object_label, object_row.source_resource if object_row != null else null, in_action_lane)


## The scene the paths of a Scene-dock drag are read against: `drop_scene_root` when one is set (a test
## sets it), else the scene open in the editor.
var drop_scene_root: Node = null


func _drop_scene_root() -> Node:
	if drop_scene_root != null:
		return drop_scene_root
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		return EditorInterface.get_edited_scene_root()
	return null


## True when a Scene-dock drag names a node of the scene (cheap: asked on every mouse move of a drag).
func _scene_drag_names_a_node(data: Variant) -> bool:
	var offers: Script = load("res://addons/eventsheet/editor/dock/scene_node_offers.gd")
	var node_path: String = offers.dragged_path(data)
	if node_path.is_empty():
		return false
	var scene_root: Node = _drop_scene_root()
	return scene_root == null or offers.node_for_dragged_path(scene_root, node_path) != null


## The object label a Scene-dock node drag stands for, or "" when it names no node of the open scene.
func _scene_drag_label(data: Variant) -> String:
	return load("res://addons/eventsheet/editor/dock/scene_node_offers.gd").object_label_for_drag(data, _drop_scene_root(), _sheet)


## True for an Input Map action dragged off the bar's INPUT section
## ({type: "eventsheet_input_action", label}).
static func is_input_action_drag(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var payload: Dictionary = data
	return str(payload.get("type", "")) == EventSheetObjectsPanel.DRAG_TYPE_INPUT_ACTION \
		and not str(payload.get("label", "")).strip_edges().is_empty()


## True for the Object bar's own drag payload ({type: "eventsheet_object", label}).
static func is_object_bar_drag(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var payload: Dictionary = data
	return str(payload.get("type", "")) == EventSheetObjectsPanel.DRAG_TYPE \
		and not str(payload.get("label", "")).strip_edges().is_empty()


## True for Godot's Inspector property drag ({type: "obj_property", object, property})
## when the dragged owner is a Node - the payload EditorProperty hands every drag.
static func is_property_drag(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var payload: Dictionary = data as Dictionary
	return str(payload.get("type", "")) == "obj_property" \
		and payload.get("object") is Node \
		and not str(payload.get("property", "")).is_empty()


## Resolves an Inspector property drop into everything the sheet needs:
## reference (the node as "self" / %Unique / $Path), property (bare name), access (the
## read expression), and value (the property's CURRENT value as a GDScript literal, ""
## when it has no literal form). Pure given a scene root, so tests pin it headless.
static func property_drop_parts(data: Variant, scene_root: Node, sheet: EventSheetResource = null) -> Dictionary:
	var payload: Dictionary = data as Dictionary
	var node: Node = payload.get("object") as Node
	var property_name: String = str(payload.get("property", ""))
	var reference: String = "self"
	var away: String = load(NODE_REFERENCE_PATH).reference_from_script(scene_root, sheet, node)
	if not away.is_empty():
		reference = away
	elif scene_root != null and node != scene_root:
		reference = ReadingDoors.params_dialog()._best_node_reference(scene_root, str(scene_root.get_path_to(node)))
	elif scene_root == null:
		reference = load(NODE_REFERENCE_PATH).dollar(str(node.name))
	var access: String = property_name if reference == "self" else "%s.%s" % [reference, property_name]
	return {
		"reference": reference,
		"property": property_name,
		"access": access,
		"value": property_value_literal(node.get(property_name)),
	}


## A property value as a GDScript literal the Set Property action can carry - primitives
## and math types only ("" for objects/null/multi-line forms; the user fills those in).
static func property_value_literal(value: Variant) -> String:
	if value == null or value is Object:
		return ""
	var literal: String = var_to_str(value)
	if literal.contains("\n"):
		return ""
	# var_to_str writes StringNames as &"x" and NodePaths as ^"x" - both valid GDScript.
	return literal


## FileSystem-dock drop payload files with a registered asset-drop handler (the
## EventSheets seam - built-ins cover scenes/sounds/images/JSON/resources, and any
## extension can register more, which lights up the drop cursor here automatically).
static func _resolve_dropped_asset_paths(data: Variant) -> PackedStringArray:
	var assets: PackedStringArray = PackedStringArray()
	if data is Dictionary and str((data as Dictionary).get("type", "")) == "files":
		var handled: PackedStringArray = ReadingDoors.api().handled_asset_extensions()
		for file_path: Variant in ((data as Dictionary).get("files", []) as Array):
			if str(file_path).get_extension().to_lower() in handled:
				assets.append(str(file_path))
	return assets


func _resolve_dropped_source_objects(data: Variant) -> Array[Object]:
	var objects: Array[Object] = []
	if data is Object:
		objects.append(data as Object)
		return objects
	if data is Dictionary:
		var payload: Dictionary = data as Dictionary
		var source_object: Variant = payload.get("source_object", null)
		if source_object is Object:
			objects.append(source_object as Object)
			return objects
		var source_node: Variant = payload.get("node", null)
		if source_node is Object:
			objects.append(source_node as Object)
			return objects
		var source_nodes: Variant = payload.get("nodes", [])
		if source_nodes is Array:
			for candidate in source_nodes:
				if candidate is Object:
					objects.append(candidate as Object)
			if not objects.is_empty():
				return objects
	return objects


## True for a Scene-dock node drag (type "nodes" carrying NodePath/String entries) - as opposed to an
## Object-valued "nodes" payload, which is a behaviour-source drag handled by _resolve_dropped_source_objects.
static func _is_node_path_drag(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var payload: Dictionary = data as Dictionary
	if str(payload.get("type", "")) != "nodes":
		return false
	var nodes: Variant = payload.get("nodes", [])
	return nodes is Array and not (nodes as Array).is_empty() and not ((nodes as Array)[0] is Object)


## The {ace, param_id, current} under a logical position when it sits on an editable condition/action param
## VALUE, else {}. Shared by double-click-to-edit and the node-drop-onto-param gesture.
## What a parameter field must receive when this variable ROW is let go on it: bare for an
## instance variable or a local, `Game.Score` for a global, because inside an expression the prefix
## is real code and cannot be dropped. "" for any row that is not a variable declaration, which is
## what keeps every other drag a reorder.
func variable_insert_text(row_data: EventRowData) -> String:
	if row_data == null or _sheet == null:
		return ""
	for span: EventSheetSemanticSpan in row_data.spans:
		if span == null or not (span.metadata is Dictionary):
			continue
		var metadata: Dictionary = span.metadata as Dictionary
		if not bool(metadata.get("variable_name_span", false)):
			continue
		var name_text: String = str(metadata.get("variable_name", span.text)).strip_edges()
		if name_text.is_empty():
			return ""
		var entry: Dictionary = EventSheetVariableOwners.find(ReadingDoors.api().sheet_variables(_sheet), name_text)
		return str(entry.get("insert_text", name_text))
	return ""


func _param_value_at(local_position: Vector2) -> Dictionary:
	var hit: Dictionary = _hit_test(local_position)
	var span_index: int = int(hit.get("span_index", -1))
	var row_data: EventRowData = _row_at(int(hit.get("row_index", -1)))
	var meta: Dictionary = hit.get("span_metadata", {}) if hit.get("span_metadata", {}) is Dictionary else {}
	var kind: String = str(meta.get("kind", ""))
	if kind in ["condition", "trigger", "action"] and row_data != null and row_data.source_resource is EventRow and span_index >= 0 and span_index < row_data.spans.size():
		var value_hit: Array = _value_text_at(row_data.spans[span_index], local_position.x, _get_font(), _get_font_size())
		if not value_hit.is_empty():
			var lane: String = "action" if kind == "action" else "condition"
			var ace: Resource = (row_data.source_resource as EventRow).trigger if kind == "trigger" else _resolve_ace_resource(row_data.source_resource, lane, int(meta.get("ace_index", -1)))
			if ace != null:
				var param: String = param_id_for_value(ace, str(value_hit[0]), int(value_hit[1]))
				if not param.is_empty():
					return {"ace": ace, "param_id": param, "current": str(value_hit[0])}
	return {}


## A dropped node reference ($Path / %Name) fits a param that holds an object / expression, NOT a plain
## numeric or bool cell (where it would be nonsense). Conservative: an expression-hinted param takes any
## GDScript, so it always accepts; only int / float / bool declared types reject.
static func _node_ref_fits_param_type(type_name: String, hint: String) -> bool:
	if hint == "expression":
		return true
	return not (type_name.to_lower() in ["int", "integer", "float", "double", "bool", "boolean"])


## Whether a node reference may be dropped onto this ACE param. Unknown definition / param (nothing found)
## stays PERMISSIVE - the gate only blocks the clear footgun (a node ref onto a numeric/bool cell), never a
## legitimate or unrecognized param.
func _param_accepts_node_ref(ace: Variant, param_id: String) -> bool:
	if not (ace is Resource) or param_id.is_empty():
		return true
	var definition: ACEDefinition = _find_definition(str((ace as Resource).get("provider_id")), str((ace as Resource).get("ace_id")))
	if definition == null:
		return true
	for parameter: Variant in definition.parameters:
		if parameter is ACEParam and (parameter as ACEParam).id == param_id:
			return _node_ref_fits_param_type((parameter as ACEParam).type_name, (parameter as ACEParam).hint)
	return true


## The sentence a row reads as, on one line - what the platform is told this canvas is showing,
## and what "Speak This Row" says aloud. The words are the CANVAS's words: the listing assembles
## them from the very spans the row was drawn with, so a screen reader and a pair of eyes are
## never given two different grammars for the same row.
func accessible_name_for_row(row_index: int) -> String:
	var row_data: EventRowData = _row_at(row_index)
	if row_data == null:
		return ""
	# The listing reads the row's sub-events too, so their words are built with its own: a row just
	# past the window's edge would otherwise be spoken without the events under it.
	ensure_words_in([row_data])
	var parts: PackedStringArray = PackedStringArray()
	for line: String in load(TEXT_LISTING_PATH).lines_for_rows([row_data]):
		var trimmed: String = line.strip_edges()
		if not trimmed.is_empty():
			parts.append(trimmed)
	return " ".join(parts)


## The selected row's sentence, so a caller can say it aloud without reaching for row indices.
func accessible_name_for_selected_row() -> String:
	return accessible_name_for_row(_selected_row_index)

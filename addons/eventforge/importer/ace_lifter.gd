# EventForge - ACE-level import lifting (reverse template matching)
#
# Turns generated GDScript back into real sheet events when a file is opened as a
# GDScript-backed sheet: lifecycle trigger functions (_ready/_process/_physics_process)
# lift into EventRows - `if <condition templates>:` blocks become conditioned events,
# adjacent `elif`/`else:` chains become else_mode siblings, NESTED if/elif/else become
# sub-events (recursively), and action-template lines become ACEActions; statements
# that match no template become in-flow GDScript blocks, so the event still lifts.
# Reverse templates come from the builtin descriptor registry (`{param}` placeholders
# become named captures; params round-trip as strings because codegen substitutes with
# plain str()).
#
# THE CONTRACT (lossless rule): every lift is verified by recompiling the whole sheet - if
# the output is not byte-identical to the source, the lift is reverted and every function
# stays a verbatim block row. Per-function byte gates screen each candidate FIRST (a function
# whose lifted form cannot re-emit its own bytes re-anchors alone as a verbatim block), so
# the whole-file verify is the backstop, not the everyday judge. Only the trailing run of
# trigger functions plus the mid-file anchor pass are considered (EventForge's own layout);
# files with other layouts simply keep their blocks.
@tool
class_name EventSheetACELifter
extends RefCounted

## The four group-filtered touch triggers, read through the one file the resolver and the
## compiler read them through too. By path rather than by class name, like every other constant
## here, so the lifter never waits on the editor's class cache.
const CollisionFilters := preload("res://addons/eventforge/registration/collision_filters.gd")

## The eight EDGE triggers and their gates, read through the one file every reader of them shares.
## By path, so the importer never waits on the editor class cache.
const CollisionEdges := preload("res://addons/eventforge/registration/collision_edges.gd")

## The one reading of an annotation spec line. Held here rather than written out twice, because the
## provider scanner reads the SAME lines and a split only one of them gets right publishes one
## vocabulary and opens as another - invisibly, since the byte gate only asks whether the compiler
## reproduces what this file read.
const SpecText := preload("res://addons/eventforge/registration/annotation_spec_text.gd")

## Where the Every X Seconds clock lift lives, loaded by path where it is used so the first open of a
## sheet does not compile it along with the importer.
const EVERY_CLOCK_LIFT_PATH: String = "res://addons/eventforge/importer/every_clock_lift.gd"

## The families that recognise a spelling by what it MEANS rather than by its shape, asked in this
## order before the general reverse index. Each answers `match_line(line)` with the row that spelling
## is, or {} when it does not claim it - so adding a family here is adding one line, and a family
## that reads the scene to be sure (a light, a shader dial) simply says nothing when it cannot be.
const SPELLING_FAMILIES: Array[GDScript] = [
	preload("res://addons/eventforge/importer/multiplayer_lift.gd"),
	preload("res://addons/eventforge/importer/lighting_lift.gd"),
	preload("res://addons/eventforge/importer/effect_lift.gd"),
	preload("res://addons/eventforge/importer/animation_lift.gd"),
	preload("res://addons/eventforge/importer/removal_lift.gd"),
	preload("res://addons/eventforge/importer/collision_layer_lift.gd"),
	preload("res://addons/eventforge/importer/collision_filter_lift.gd"),
	preload("res://addons/eventforge/importer/collision_edge_lift.gd"),
	# The four gesture questions that are two terms to the splitter and one sentence to a reader.
	preload("res://addons/eventforge/importer/input_gesture_lift.gd"),
	preload("res://addons/eventforge/importer/input_event_lift.gd"),
	preload("res://addons/eventforge/importer/state_lift.gd"),
	# The compact one-line cast, whose `var hit = <the whole query>` shape the local-declaration
	# reading would otherwise claim and say nothing about the ray in it.
	preload("res://addons/eventforge/importer/physics_query_lift.gd"),
	# The six BBCode effect tags a rich text label wears. Asked here, before the general index,
	# because the line is an ordinary `text = ...` assignment and the catch-all property write would
	# otherwise claim it and say nothing about the effect in it.
	preload("res://addons/eventforge/importer/text_effect_lift.gd"),
	# The two node dignities whose spelling the general index would claim as the wrong row: the owner
	# a node is written out as part of (a Set Property to the index) and a reparent that says which of
	# the two things should happen to where the node is (a bare Reparent To to the index, with the
	# answer swallowed into its one slot). Asked here, before the index, for exactly that reason.
	preload("res://addons/eventforge/importer/node_dignity_lift.gd"),
	# The pops of a stack and a queue, `var last = list.pop_back()` and its front twin, typed or with
	# a fallback. Asked here because the general index would read the line as a plain local.
	preload("res://addons/eventforge/importer/stack_lift.gd"),
]

## The families that claim a RUN of statements rather than a single line - two or three statements
## that only mean something together. Most are lift-table entries written as a run of patterns
## (EventForgeLiftTable.match_run); the rest match by hand, and each says in its own header what its
## run has in it that a list of patterns cannot say. Each answers `match_run(lines, index, depth)`
## with {ace_id, params, template, consumed}, or {} when it does not claim the run, and they are
## asked in this order before any single line of the run is looked at on its own. Adding a family
## here is adding one line.
const RUN_FAMILIES: Array[GDScript] = [
	preload("res://addons/eventforge/importer/multiplayer_lift.gd"),
	preload("res://addons/eventforge/importer/layout_on_top_lift.gd"),
	# The runs an editor panel is built from: Make Panel, Remove Panel and the control rows.
	preload("res://addons/eventforge/importer/editor_panel_lift.gd"),
	preload("res://addons/eventforge/importer/camera_lift.gd"),
	preload("res://addons/eventforge/importer/scene_save_lift.gd"),
	# The three runs a FILE vocabulary row is several statements of: the table read that lands in
	# a Set's value slot, the table write, and the append. Each is claimed here so a sheet that
	# reads or writes a spreadsheet opens as the sentence it was written in rather than as the
	# statements underneath it.
	preload("res://addons/eventforge/importer/file_runs_lift.gd"),
	# The branch an Ask row is: the platform's own file chooser where there is one, a FileDialog
	# where there is not. It is the one run here that opens on an `if`, which is why the walk asks
	# the families before its if grammar as well as after it.
	preload("res://addons/eventforge/importer/ask_run_lift.gd"),
	# The three edits a tool makes through the editor's undo history. Each is a local, a do half and
	# an undo half that only mean a change together; the create_action/commit_action bracket around
	# them is the COMPILER's, and is consumed rather than lifted - see _parse_body.
	preload("res://addons/eventforge/importer/undoable_edit_lift.gd"),
	# The still a view is asked for: a wait and a write, whose two lines are each already claimed by
	# an older row on their own. Asked here so the pair reads as the one row that emits it.
	preload("res://addons/eventforge/importer/view_lift.gd"),
	# A pause request: the change to the set of who is asking, then the switch set from it. Asked
	# here because the second line alone is Pause The Game, which would lose who asked.
	preload("res://addons/eventforge/importer/pause_request_lift.gd"),
	# The three array runs: Move all (append_array then clear), Swap (a `__swap` temporary and two
	# writes) and Push back keeping the last N (an append, then a while that pops the front).
	preload("res://addons/eventforge/importer/stack_lift.gd"),
	# The three statements a ray asked of the physics world directly has always been written as -
	# the space state, the query, the cast - which mean the one Cast Ray Into row together and three
	# unrelated declarations apart.
	preload("res://addons/eventforge/importer/physics_query_lift.gd"),
	# The spawn runs that are several statements and one sentence: the formation loop, the copy that
	# is spawned already facing somewhere and already moving, and the copy of the node's own scene.
	# Asked last of the run families because all three open on shapes the others have already refused.
	preload("res://addons/eventforge/importer/spawn_run_lift.gd"),
	# The Building runs: a node made from a type and given a parent, a behaviour added or taken away,
	# a sprite, a collision shape or a timer made and added, a branch packed into a variable. Asked
	# after the spawn runs, whose statements open on an `instantiate()` these never contain.
	preload("res://addons/eventforge/importer/building_run_lift.gd"),
	# The graph a Show In Monitors row adds to the debugger panel (guard, add, clean-up) and the
	# guarded removal of one. Asked last: both open on an `if` over Performance and nothing else.
	preload("res://addons/eventforge/importer/monitor_lift.gd"),
]

## The spawn runs again, named on its own because the file is told which dimension it is reading
## before the walk starts - the one fact its two same-in-both-dimensions shapes cannot get from the
## line. By path, like every other name here, so the importer never waits on the class cache.
const SpawnRunLift := preload("res://addons/eventforge/importer/spawn_run_lift.gd")
## A guarded plain number read back as the same verb as the guarded spelling.
const LiteralFold := preload("res://addons/eventforge/compiler/literal_fold.gd")
## When `not x` needs no brackets, as the compiler writes it.
const PlainNegation := preload("res://addons/eventforge/compiler/plain_negation.gd")
## How the compiler spells a handler's unread parameters (`_delta`), read back here.
const UnusedParams := preload("res://addons/eventforge/compiler/unused_params.gd")

## The undoable family again, named on its own because the statement loop asks it a second question
## the run seam has no shape for: where the gesture opened at this line is committed.
const UndoableEditLift := preload("res://addons/eventforge/importer/undoable_edit_lift.gd")

## The bracket's own spelling and the words a gesture is named after, by path like everything else
## here, so the importer never waits on the editor's class cache.
const UndoableEdits := preload("res://addons/eventforge/undoable_edits.gd")

## The static a run family declares.
const RUN_SPELLING_METHOD: String = "match_run"

## The families that also recognise a CONDITION term - the same list, filtered by the second static
## a family declares when its vocabulary has a question in it as well as verbs. Asked before the
## general reverse index for the same reason: the index reads a term by its shape alone and cannot
## know which of two identically spelled rows a file means.
## The static a family declares when its vocabulary has VERBS in it. A family of questions only
## (the filtered-overlap one) declares none, and is simply not asked.
const ACTION_SPELLING_METHOD: String = "match_line"

const CONDITION_SPELLING_METHOD: String = "match_condition"

## The static a family declares when a WHOLE `if` expression is one row to it rather than a term of
## one. An edge question ("on the floor now, and not last step") is two terms to the splitter and one
## sentence to a reader, and the two terms separately mean nothing - so a family may claim the whole
## expression, and is asked before it is split.
const WHOLE_CONDITION_SPELLING_METHOD: String = "match_whole_condition"

## Lifecycle handlers reversible from the header alone (signal handlers reverse via the
## `_ready` connection map - see _parse_connections/_lift_function).
const LIFECYCLE_TRIGGERS: Dictionary = {
	"func _ready() -> void:": "OnReady",
	"func _process(delta: float) -> void:": "OnProcess",
	"func _physics_process(delta: float) -> void:": "OnPhysicsProcess",
	"func _input(event: InputEvent) -> void:": "OnInput",
	"func _unhandled_input(event: InputEvent) -> void:": "OnUnhandledInput",
	"func _unhandled_key_input(event: InputEvent) -> void:": "OnUnhandledKeyInput",
	# The callback a clickable body gets when input lands ON it. It is an input handler like the
	# three above - the body branches on the event exactly the same way - so it lifts to a trigger
	# rather than staying the raw handler it used to be.
	"func _input_event(viewport: Viewport, event: InputEvent, shape_idx: int) -> void:": "OnInputEvent",
	# The same callback for a UI element: input that landed on THIS Control, after the ones above
	# have passed on it. A tool's whole canvas is one of these, and it branches on the event exactly
	# like the handlers above, so it lifts to a trigger and its branches read as Mouse / Keyboard.
	"func _gui_input(event: InputEvent) -> void:": "OnControlInput",
	# The tree + paint callbacks. They carry authored logic as often as `_ready` does, so they read as
	# the object's own lifecycle triggers rather than as helper functions. `_enter_tree` is the one that
	# needs a body check as well as a header one: the host-binding boilerplate every host-targeting pack
	# emits wears the same header, and the compiler regenerates THAT from the sheet's host metadata, so
	# lifting it would emit the function twice (see _is_host_binding_body).
	"func _draw() -> void:": "OnDraw",
	"func _enter_tree() -> void:": "OnEnterTree",
	"func _exit_tree() -> void:": "OnExitTree",
	"func _run() -> void:": "OnEditorRun",
	"func _on_project_export(is_debug: bool, features: PackedStringArray) -> void:": "OnProjectExport",
	"func _on_files_imported(paths: PackedStringArray) -> void:": "OnFileImported",
	# The half of Make Noise that RECEIVES. A guard's `hear` is a handler the noise maker calls
	# by name, so an opened stealth script reads it as the reaction it is rather than as a helper.
	"func hear(at: Variant) -> void:": "OnNoiseHeard",
	# The same seam, twice more: an enemy told who to come for, and a door tried without
	# its key. Both are handlers something else calls by name, so an opened level reads them as the
	# reactions they are rather than as two helpers nobody can see the caller of.
	"func alerted(who: Variant) -> void:": "OnAlerted",
	"func locked_door_tried(key: Variant) -> void:": "OnLockedDoorTried",
	# The editor's own callbacks. An opened plugin or gizmo script is one of the least
	# readable files there is until these read as what the editor calls them for: an object was
	# selected, the 2D overlay is being painted, input landed in the viewport, a gizmo is redrawing.
	"func _edit(object: Object) -> void:": "OnEditorObjectSelected",
	"func _forward_canvas_draw_over_viewport(overlay: Control) -> void:": "OnDrawOver2DViewport",
	"func _forward_canvas_gui_input(event: InputEvent) -> bool:": "On2DViewportInput",
	"func _redraw() -> void:": "OnDrawGizmo"
}

## The three functions Godot's Inspector calls on an Inspector look. They lift to triggers only in a file that
## extends EventSheetInspectorLook: anywhere else the same header is an ordinary function of the author's.
const LOOK_LIFECYCLE_TRIGGERS: Dictionary = {
	"func _look_built() -> void:": "OnLookBuilt",
	"func _value_shown(value: Variant) -> void:": "OnValueShown",
	"func _value_changed_from_outside(value: Variant) -> void:": "OnValueChangedFromOutside"
}
const LOOK_HOST_CLASS: String = "EventSheetInspectorLook"

## The two tree callbacks that mean something DIFFERENT on an EditorPlugin: `_enter_tree` is not
## "on created" there, it is the moment the plugin was switched on. Keyed on the trigger the header
## table already resolved, so the rename is a display-level re-pin and the emitted function is the
## same one either way (see EventSheetTriggerResolver).
const PLUGIN_LIFECYCLE_TRIGGERS: Dictionary = {
	"OnEnterTree": "OnPluginEnabled",
	"OnExitTree": "OnPluginDisabled"
}

## The class the file being lifted extends, as the importer read it off the `extends` line. Set by
## _attempt_lift_body around each lift and read by exactly one question: is this an EditorPlugin, so
## that `_enter_tree` reads as On plugin enabled rather than On created. Display-level attribution
## only - both trigger ids resolve to the same emitted `_enter_tree`, so a stale value cannot move a
## single byte of what the file compiles to.
static var _lift_host_class: String = ""

## The matcher behind "which functions does this file publish as verbs" - an `## @ace_*` block and
## the `func` it belongs to. Compiled once for the session, like every other pattern here, because it
## runs over every raw block of every opened file.
static var _annotated_function_matcher: RegEx = null

## ACEs whose template reads its TRIGGER'S OWN ARGUMENTS rather than the host, mapped to the trigger
## that supplies them. Such a template only compiles inside that handler, so it may only lift there:
## `is_debug` is a bare identifier with nine literal characters, so admitted to the index globally it
## outranks every generic reading and would claim `if is_debug:` in any game script, labelling the row
## "the export is a debug build". _match_entry drops a scoped entry everywhere else, which hands the
## line back to the generic conditions that used to take it (`is_debug` reads as Expression Is True,
## `features.has(x)` as Dict Has Key) - a wrong row is worse than a plain one.
## (Condition lifting carries the scope today; a scoped ACTION would simply never claim a line.)
const TRIGGER_SCOPED_ACES: Dictionary = {
	"ExportIsDebug": "OnProjectExport",
	"ExportHasFeature": "OnProjectExport",
}
## The lift that reads a class written inside a script. Loaded by path, and only for a file that has
## one, so every other file's lift never compiles it.
const INNER_CLASS_LIFT_PATH: String = "res://addons/eventforge/importer/inner_class_lift.gd"

## Async-open progress, published for the editor's "Opening <file>" strip. The lift can run on a
## worker thread (see EventSheetOpenJob) while the main thread paints, so these are DISPLAY ONLY:
## plain ints/strings written by the worker and read by the poller without a lock. A torn read
## shows a stale count for one frame and nothing else - no sheet data crosses this seam.
static var progress_phase: String = ""
## How many times a lift has been started in this process. Read by the test that holds the second open
## of an unchanged file to none (see lift_cache.gd).
static var lift_attempts: int = 0
static var progress_functions_total: int = 0
static var progress_functions_done: int = 0
## Set by the main thread to abandon the lift ("Show as code instead"). Checked before each
## function; the lift then reverts whatever it mutated and reports failure, so the caller keeps the
## raw (unlifted) sheet - exactly the state a file that cannot lift at all ends in.
static var cancel_requested: bool = false

## The res:// path of the file being lifted, when the caller knows it. Used for exactly one
## question the source text cannot answer: which scene(s) wire signals to this script, so a handler
## the Godot editor connected reads as the trigger it is rather than as a nameless helper. The
## importer sets it around the lift and clears it after; a caller that hands over a bare sheet with
## `external_source_path` already on it (the async open job) is picked up from there instead.
static var scene_source_path: String = ""


## The reverse index, shared by every caller that needs one (see _build_reverse_entries). Composing it
## compiles one RegEx per descriptor template - hundreds of them - so it is built once per descriptor
## set and handed out by reference. Keyed on the descriptor count so a rescan that publishes new ACEs
## rebuilds it.
static var _cached_reverse_entries: Array = []
## [an entry list, its size, {kind: [that kind's entries, their gram index]}] - what _possible_entries reads.
## Files are also lifted on worker threads, so it is only ever replaced whole.
static var _kind_index: Array = []
## The loop-index prelude probe, compiled once (see _parse_body). Built on the main thread by
## warm_registries' reverse-index pass before the worker ever reads it.
static var _loop_index_probe: RegEx = null
static var _cached_reverse_count: int = -1

## Member names the file being lifted declares with an OBJECT type ({name: true}) - `var host: Node`,
## `@onready var cam: Camera2D`. Written by each lift entry point before it matches a line, and read
## only by _is_object_expression, which is what lets `candidate == host` stay an identity test while
## `i == 1` reads as the comparison it is. Display-level attribution only: both spellings emit the
## same `{a} == {b}` bytes, so a stale set can never change what a file compiles to.
static var _object_reference_names: Dictionary = {}

## GDScript's VALUE types - everything a `var x: T` can be annotated with that is NOT an object.
## Anything else (Node2D, PackedScene, Resource, a project class_name) is a reference, which is the
## only question _object_names_from_source asks.
const VALUE_TYPE_NAMES: Array[String] = [
	"bool", "int", "float", "String", "StringName", "NodePath", "RID", "Callable", "Signal",
	"Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i", "Rect2", "Rect2i",
	"Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis", "Projection", "Color",
	"Array", "Dictionary", "Variant", "PackedByteArray", "PackedInt32Array", "PackedInt64Array",
	"PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array",
	"PackedVector3Array", "PackedVector4Array", "PackedColorArray"
]


## Lifts a run of DEDENTED body lines (a lambda body, a snippet) into event rows, exactly as a
## function body lifts: statements become actions, an `if`/`for`/`while` becomes a nested event.
## Nothing is written to a sheet and nothing is byte-verified, because nothing is being changed -
## this is for a reading of code that stays exactly where it is. Returns [] when the run does not
## lift cleanly.
static func lift_body_rows(body_lines: PackedStringArray, object_names: PackedStringArray = PackedStringArray()) -> Array:
	if body_lines.is_empty():
		return []
	# The caller knows the file's object-typed members; without them an identity test in a lambda
	# body would read differently from the identical line in a declared handler.
	_object_reference_names = {}
	for name: String in object_names:
		_object_reference_names[name] = true
	var parsed: Dictionary = _parse_body(
		body_lines, 0, 0, "", "", "", "", _build_reverse_entries(), true, false, "")
	if not bool(parsed.get("ok", false)):
		return []
	return parsed.get("rows", []) as Array


## Clears the progress/cancel state before a new open. Called on the MAIN thread by the job, never
## from attempt_lift itself - the event-only retry pass must not clear a cancel the user just asked for.
static func reset_progress() -> void:
	progress_phase = ""
	progress_functions_total = 0
	progress_functions_done = 0
	cancel_requested = false


## The lift body, with the comments of a handler the per-handler gate does not ask (`_ready`, a handler
## that inlines its coroutines) read as comment rows too. Only the whole-file verify judges those, so when
## the lift fails after taking such comments out it is read once more with them left in the events, the
## way it always was - a file that lifted before still lifts.
##
## Only when the verify was refused AT such a handler, though (or its seams ran out before it could
## say where): a file that fails somewhere else would fail the second read the same way, and on a big
## hand-written file that second read is a second full lift - seconds of "working out the events".
static func _lift_body_reading_comments(sheet: EventSheetResource, source: String, lift_functions: bool) -> bool:
	_ungated_comment_rows_taken = false
	_ungated_comment_handlers = {}
	_ungated_comment_seam = false
	_handler_fences_taken = false
	var lifted: bool = _attempt_lift_body(sheet, source, lift_functions)
	# A region read as rows out of a handler the gate does not ask is left as text if the file refuses.
	if not lifted and _handler_fences_taken:
		_handler_fences_ride = false
		lifted = _attempt_lift_body(sheet, source, lift_functions)
		_handler_fences_ride = true
	if lifted or not _ungated_comment_rows_taken or not _ungated_comment_seam:
		return lifted
	comment_retries += 1
	_ungated_comment_rows = false
	lifted = _attempt_lift_body(sheet, source, lift_functions)
	_ungated_comment_rows = true
	return lifted


## Attempts the lift on an imported external sheet. Mutates sheet.events only when the
## byte-identical round-trip verifies; otherwise leaves the sheet untouched.
## Two-pass: the full lift (events + sheet functions + trailing comments) is tried first;
## if its byte-verify fails (e.g. annotations we can't regenerate), the event-only lift is
## retried so files keep at least the coverage older versions had.
## Taken by every lift once the Project Doctor has started a worker that lifts (it makes it, see
## doctor_sheet_prefetch.gd): the lifter keeps its working state in statics, so two lifts never run at once - the one
## on the editor's own thread waits for the worker, and the reverse. A mutex here is re-entrant. Null until then, so
## a process that never lifts on a second thread (the command line, the tests) makes and frees none.
static var lift_lock: Mutex = null


static func attempt_lift(sheet: EventSheetResource, source: String, lift_functions: bool = true) -> bool:
	# A sheet that keeps the file's line layout is lifted against the plain text it was read from.
	if not sheet.file_layout.is_empty():
		var layout: Dictionary = sheet.file_layout
		var plain: String = load(EventSheetGDScriptImporter.FILE_LAYOUT_PATH).plain_text(layout, source)
		sheet.file_layout = {}
		var lifted: bool = attempt_lift(sheet, plain, lift_functions)
		sheet.file_layout = layout
		return lifted
	var lock: Mutex = lift_lock
	if lock == null:
		return _attempt_lift_locked(sheet, source, lift_functions)
	lock.lock()
	var lifted: bool = _attempt_lift_locked(sheet, source, lift_functions)
	lock.unlock()
	return lifted


static func _attempt_lift_locked(sheet: EventSheetResource, source: String, lift_functions: bool = true) -> bool:
	lift_attempts += 1
	# Only the OUTER pass owns the progress counters - the event-only retry below re-enters this
	# function and must not restart the bar the user is watching. The body has many early returns
	# (GDScript has no try/finally), so the finalize lives here in the wrapper.
	if sheet == null or not lift_functions:
		var lifted_events_only: bool = _lift_body_reading_comments(sheet, source, lift_functions)
		SpawnRunLift.note_host_class("")
		read_comment_runs(sheet)
		return lifted_events_only
	progress_phase = "lifting"
	progress_functions_done = 0
	progress_functions_total = _count_lift_candidates(sheet)
	var lifted: bool = _lift_body_reading_comments(sheet, source, lift_functions)
	# A class written inside the script is read last, from the code rows the lift above left, so its
	# body is opened as a sheet of its own; byte-gated inside, and loaded only for a file that has one.
	if not cancel_requested and (source.begins_with("class ") or source.contains("\nclass ")):
		load(INNER_CLASS_LIFT_PATH).lift(sheet, source)
	# And the dimension the read was about is dropped here, in the same wrapper and for the same
	# reason: the body sets it per file and has no single exit to clear it at, and a value left
	# standing would be the NEXT read's answer to a question that read never asked. CI runs the suite
	# in one process, so a carried value is a row shown in the wrong dimension a whole test later.
	SpawnRunLift.note_host_class("")
	read_comment_runs(sheet)
	progress_functions_done = progress_functions_total
	progress_phase = "done"
	return lifted


## The `#` notes a file keeps at its top level - above a function, over a declaration, between two blocks -
## read as comment rows of the sheet, each written back exactly where it sits (CommentRow.written_in_place).
## They are lines of the verbatim blocks the lift left, so this takes them out of those blocks and nothing
## else: the blocks before and after keep every other line, in order, and the rows re-emit the same bytes.
## A `##` paragraph with an empty line above and below it is a note as well (one that shows in the manual).
## Any other `##` line stays with what it describes, `#region` fences and the markers this plugin writes
## (`# @ace_...`) are code to other readers, and a line inside a triple-quoted string is text, not a note.
static func read_comment_runs(sheet: EventSheetResource) -> void:
	if sheet == null:
		return
	var rebuilt: Array = []
	var changed: bool = false
	for row_index: int in range(sheet.events.size()):
		var entry: Variant = sheet.events[row_index]
		var block: RawCodeRow = entry as RawCodeRow
		if block == null or not block.enabled or not block.code.contains("#"):
			rebuilt.append(entry)
			continue
		var above: RawCodeRow = sheet.events[row_index - 1] as RawCodeRow if row_index > 0 else null
		var below: Variant = sheet.events[row_index + 1] if row_index + 1 < sheet.events.size() else null
		# An event with no anchor is written with an empty line above it, and so is what follows the last row.
		var blank_below: bool = below == null or below is EventRow or below is EventGroup \
				or (below is RawCodeRow and ((below as RawCodeRow).code.is_empty() or (below as RawCodeRow).code.begins_with("\n")))
		var blank_above: bool = above != null and (above.code.is_empty() or above.code.ends_with("\n"))
		var pieces: Array = _split_block_comments(block, blank_above, blank_below)
		if pieces.is_empty():
			rebuilt.append(entry)
			continue
		rebuilt.append_array(pieces)
		changed = true
	if changed:
		sheet.events = _to_resource_array(rebuilt)


## A `#` note written among a function's statements belongs to the statement it sits directly above, so
## it is that action's note (ACEAction.note_above) rather than a comment row of its own: dragging the
## action drags its note, and emission writes the same lines in the same place. Only the note touching
## the action is taken - one directly above, with no empty line between - and only a plain private note:
## `##` documentation, a commented-out statement (a row switched off) and a note that opens TODO or FIXME
## (which the sheet already reads as a task) stay the comment rows they are. The empty lines the file kept
## above the note ride on the action, so the bytes come back exactly.
static func _attach_notes_above(entries: Array) -> void:
	for entry: Variant in entries:
		if entry is EventGroup:
			_attach_notes_above((entry as EventGroup).events)
		elif entry is EventRow:
			var event: EventRow = entry as EventRow
			_attach_notes_above_in_event(event)
			_attach_notes_above(event.sub_events)
	# A note between a branch and the plain statements after it stands in the body's own list, directly
	# above the row that carries those statements: it is the note of the first of them, as long as that
	# row is a bare run of statements (no trigger, no condition, no loop, not an else and not switched off)
	# so its first line is its first action's line.
	var index: int = 1
	while index < entries.size():
		var note: CommentRow = entries[index - 1] as CommentRow
		var carrier: EventRow = entries[index] as EventRow
		if note != null and carrier != null and _is_attachable_note(note) and carrier.trigger_id.is_empty() \
				and carrier.conditions.is_empty() and carrier.pick_filters.is_empty() \
				and carrier.enabled and carrier.else_mode == EventRow.ElseMode.NONE \
				and not carrier.has_meta("__source_body_blanks") and not carrier.actions.is_empty():
			var first: ACEAction = carrier.actions[0] as ACEAction
			if first != null and first.enabled and first.note_above.is_empty() and not first.has_meta("__source_body_blanks"):
				first.note_above = note.text
				first.note_above_marker = note.source_marker
				if note.has_meta("__source_body_blanks"):
					first.set_meta("__source_body_blanks", note.get_meta("__source_body_blanks"))
				entries.remove_at(index - 1)
				continue
		index += 1


static func _attach_notes_above_in_event(event: EventRow) -> void:
	# A note opening the body stays where it is: the sheet reads it as the note of the event itself.
	var index: int = 1
	while index < event.actions.size():
		var note: CommentRow = event.actions[index - 1] as CommentRow
		var action: ACEAction = event.actions[index] as ACEAction
		if index == 1 or note == null or action == null or not _is_attachable_note(note) or not action.enabled \
				or not action.note_above.is_empty() or action.has_meta("__source_body_blanks"):
			index += 1
			continue
		action.note_above = note.text
		action.note_above_marker = note.source_marker
		if note.has_meta("__source_body_blanks"):
			action.set_meta("__source_body_blanks", note.get_meta("__source_body_blanks"))
		event.actions.remove_at(index - 1)
		# The action now stands where the note stood; the next pair starts one step on.


## True for a comment row that is one plain private note a statement can carry.
static func _is_attachable_note(note: CommentRow) -> bool:
	if note.text.begins_with("region") or note.text.begins_with("endregion"):
		return false
	if not note.enabled or note.written_in_place or note.style != CommentRow.CommentStyle.NORMAL \
			or note.source_marker.begins_with("##") or note.text.is_empty():
		return false
	if not note.color_tag.is_empty() or note.custom_color.a > 0.0:
		return false
	if not CommentRow.code_text(note.text).is_empty() or _opens_with_task_word(note.text):
		return false
	for note_line: String in note.text.split("\n"):
		if note_line.strip_edges().is_empty():
			return false
	return true


## True when a note opens with one of the words the sheet reads as a task or a flag (TODO, FIXME, HACK,
## NOTE), with or without a colon.
static func _opens_with_task_word(text: String) -> bool:
	var words: String = text.strip_edges().trim_prefix("#").strip_edges()
	for marker: String in ["TODO", "FIXME", "HACK", "NOTE"]:
		if words == marker or words.begins_with("%s " % marker) or words.begins_with("%s:" % marker):
			return true
	return false


## The rows a verbatim block turns into when its top-level `#` notes are taken out as comment rows, in
## order, or [] when it holds none (or the pieces would not write the block's lines back exactly).
## `blank_above` and `blank_below` say whether the file has an empty line (or its end) on that side of the block.
static func _split_block_comments(block: RawCodeRow, blank_above: bool, blank_below: bool) -> Array:
	var lines: PackedStringArray = block.code.split("\n")
	var interior: PackedInt32Array = EventForgeValueLines.interior_mask(lines)
	var free: PackedByteArray = _free_doc_lines(lines, interior, blank_above, blank_below)
	var pieces: Array = []
	var code_run: PackedStringArray = PackedStringArray()
	var found_note: bool = false
	var line_index: int = 0
	while line_index < lines.size():
		if interior[line_index] != 0 or _note_marker(lines[line_index], free[line_index] == 1).is_empty():
			code_run.append(lines[line_index])
			line_index += 1
			continue
		found_note = true
		# The empty lines right above the run are the spacing the note sits in, so they ride on it.
		var blanks_above: int = 0
		while not code_run.is_empty() and code_run[code_run.size() - 1].is_empty():
			code_run.remove_at(code_run.size() - 1)
			blanks_above += 1
		if not code_run.is_empty():
			pieces.append(_block_from(block, code_run))
			code_run = PackedStringArray()
		var note_run: PackedStringArray = lines.slice(line_index, _note_run_end(lines, interior, free, line_index))
		line_index += note_run.size()
		var blanks_below: int = 0
		while line_index < lines.size() and lines[line_index].is_empty() and interior[line_index] == 0:
			blanks_below += 1
			line_index += 1
		var note_rows: Array = _note_rows(note_run)
		(note_rows[0] as CommentRow).blank_lines_before = blanks_above
		(note_rows[note_rows.size() - 1] as CommentRow).blank_lines_after = blanks_below
		pieces.append_array(note_rows)
	if not found_note:
		return []
	if not code_run.is_empty():
		pieces.append(_block_from(block, code_run))
	return pieces


## True for a top-level line that is a note somebody wrote to be read: a single `#`, not a `##`
## documentation line, a `#region` / `#endregion` fence or a `# @...` marker the compiler or a tool reads.
static func _is_plain_note_line(line: String) -> bool:
	if not line.begins_with("#") or line.begins_with("##"):
		return false
	if line.begins_with("#region") or line.begins_with("#endregion") or line.begins_with("# @") or line.begins_with("#@"):
		return false
	return not line.strip_edges().trim_prefix("#").strip_edges().is_empty()


## True for a line the compiler writes for a sheet-level comment row that is switched off, with words on it.
static func _is_off_note_line(line: String) -> bool:
	return line.begins_with(EventSheetCompiler.OFF_CELL_PREFIX) and line.length() > EventSheetCompiler.OFF_CELL_PREFIX.length()


## True for a line this plugin writes for itself or its tools (`# @ace_name(...)`), with one `#` or two.
static func _is_written_marker_line(line: String) -> bool:
	var words: String = line.lstrip("#").strip_edges()
	return words == "@off" or ["@off:", "@ace_", "@inspector_", "@group:", "@static_local:"].any(words.begins_with)


## Which lines are `##` prose that describes nothing: their run of notes has an empty line above and below
## it and holds only what a comment row writes. Godot and the lift give every other `##` line to a declaration.
static func _free_doc_lines(lines: PackedStringArray, interior: PackedInt32Array, blank_above: bool, blank_below: bool) -> PackedByteArray:
	var free: PackedByteArray = PackedByteArray()
	free.resize(lines.size())
	var from: int = 0
	while from < lines.size():
		var end: int = from
		var written: bool = true
		while end < lines.size() and interior[end] == 0 and lines[end].begins_with("#"):
			written = written and (lines[end].begins_with("# ") or lines[end].begins_with("## ")) \
					and (_is_off_note_line(lines[end]) or not _is_written_marker_line(lines[end]))
			end += 1
		if end == from:
			from += 1
			continue
		var opens: bool = lines[from - 1].is_empty() if from > 0 else blank_above
		var closes: bool = lines[end].is_empty() if end < lines.size() else blank_below
		if written and opens and closes:
			for index: int in range(from, end):
				free[index] = 1 if lines[index].begins_with("## ") else 0
		from = end
	return free


## The marker of the comment row a top-level line belongs to - on, switched off, or shown in the manual -
## or "" when the line is not a note with words on it. `free_doc` is the line's answer from _free_doc_lines.
static func _note_marker(line: String, free_doc: bool) -> String:
	if _is_off_note_line(line):
		return EventSheetCompiler.OFF_CELL_PREFIX
	if free_doc:
		return CommentRow.DOC_MARKER if not line.lstrip("#").strip_edges().is_empty() else ""
	if _is_plain_note_line(line) or (line.begins_with("# @") and not _is_written_marker_line(line)):
		return CommentRow.PRIVATE_MARKER
	return ""


## The index after the last line of the notes that open at `from`: all on, all switched off, or all shown in
## the manual, so each kind reads as rows of its own. A line holding only the marker is an empty line of the comment row it
## stands inside, taken when prose with that same marker is on both sides; anywhere else it stays code.
static func _note_run_end(lines: PackedStringArray, interior: PackedInt32Array, free: PackedByteArray, from: int) -> int:
	var marker: String = _note_marker(lines[from], free[from] == 1)
	var end: int = from + 1
	for index: int in range(from + 1, lines.size()):
		if interior[index] != 0:
			break
		if lines[index] == marker:
			continue
		if _note_marker(lines[index], free[index] == 1) != marker:
			break
		if index > end and not [lines[end - 1], lines[index]].all(func(line: String) -> bool:
				return line.begins_with(marker) and CommentRow.code_text(line.trim_prefix(marker)).is_empty()):
			break
		end = index + 1
	return end


## A note that names a GDScript annotation (`# @onready: deferred init`) is prose about the code, like any other note:
## written between an `if` block and its `elif` it does not end the chain. The markers this plugin writes into a
## body (`# @group:`, `# @off`, `# @inspector_...`) are not on the list.
static func _is_annotation_note_line(line: String) -> bool:
	for annotation: String in ["# @onready", "# @export", "# @warning_ignore", "# @tool", "# @icon", "# @rpc"]:
		if line.begins_with(annotation):
			return true
	return false


static func _block_from(source_block: RawCodeRow, lines: PackedStringArray) -> RawCodeRow:
	var piece: RawCodeRow = RawCodeRow.new()
	piece.code = "\n".join(lines)
	piece.lift_note = source_block.lift_note
	return piece


## One comment row per run of notes that share a marker (and per commented-out statement), each kept where it sits.
static func _note_rows(note_lines: PackedStringArray) -> Array:
	var rows: Array = []
	for group: Dictionary in _split_comment_run(note_lines):
		var marker: String = str(group["marker"])
		var texts: PackedStringArray = PackedStringArray()
		for note_line: String in (group["lines"] as PackedStringArray):
			texts.append(note_line.substr(marker.length()))
		var note: CommentRow = CommentRow.new()
		note.text = "\n".join(texts)
		note.source_marker = "" if marker == "# " else marker
		note.written_in_place = true
		_take_off_note(note)
		rows.append(note)
	return rows


## Every top-level function row the two lift passes below may attempt, counted before either runs -
## the stable denominator the progress strip divides into. An upper bound by construction (the
## trailing scan can re-anchor and the mid-file pass skips virtuals), which is why the per-function
## increment clamps and the wrapper above snaps the bar to full when the lift returns.
static func _count_lift_candidates(sheet: EventSheetResource) -> int:
	var total: int = 0
	for entry: Variant in sheet.events:
		var row: RawCodeRow = entry as RawCodeRow
		if row != null and (row.code.begins_with("func ") or row.code.begins_with("static func ")):
			total += 1
	return total


## One more function attempted. Clamped: the counters are display state read without a lock, and a
## bar that reads "9 of 7" is worse than one that sits at full for a beat.
static func _note_function_progress() -> void:
	progress_functions_done = mini(progress_functions_done + 1, progress_functions_total)


## `held_back` names the functions an earlier attempt over this same file found at the seam where its
## re-emission first went wrong (see _seam_functions). They stay code blocks on this attempt, so one
## seam costs its own function rather than every function in the file.
static func _attempt_lift_body(sheet: EventSheetResource, source: String, lift_functions: bool = true, held_back: Dictionary = {}) -> bool:
	if sheet == null:
		return false
	# The file's own object-typed members, read before any line is matched: they are what tells
	# `candidate == host` apart from `i == 1` (see _is_object_expression).
	_object_reference_names = _object_names_from_source(source)
	# And its own function names, for the same reason: `restart()` beside a `func restart():` is the
	# author's own call, not whichever verb of the vocabulary is spelled the same way.
	_note_own_functions(source)
	# And the names it keeps a ray's answer in: `not hit.is_empty()` only means "hit something" on one of
	# those. On a list, a text or a dictionary it asks whether anything is in it.
	_note_ray_results(source)
	# And what its variables are declared as: a point of an AStar2D is not a cell of a grid.
	_note_declared_kinds(source)
	# And its network peers, for the same reason: `peer.create_server(…)` only means "host a
	# game" when `peer` really is a multiplayer peer this file declared.
	EventForgeMultiplayerLift.note_source(source)
	# And the lights of the file's own scene, for the same reason again: `$Torch.enabled = false`
	# only means "turn the light off" when the scene says Torch is a light. Nothing else can say so,
	# and a row that guessed would relabel somebody's door.
	EventForgeLightingLift.note_source(source, _scene_source_path_of(sheet))
	# And the Juice Players of that scene, so a line on `$HitJuice` reads as the pack's row when the scene says so.
	EventForgePackSpellings.note_source(_scene_source_path_of(sheet))
	# And the material-wearing nodes of that same scene, for the third time the same reason:
	# `material.set_shader_parameter(&"dissolve", 0.7)` only means "turn the dissolve dial" when the
	# scene says this node wears a material and that material's shader declares `dissolve`.
	EventForgeEffectLift.note_source(source, _scene_source_path_of(sheet))
	# And which of the project's two lists of layer names this file's collision lines are about:
	# `set_collision_mask_value(2, true)` is spelled identically in 2D and 3D, and only the class the
	# file extends says which "layer 2" it means.
	EventForgeCollisionLayerLift.note_source(source, _scene_source_path_of(sheet))
	# And the groups' own "who runs it", resolved per slug (a group inherits its parent's
	# answer), so the guard the compiler wrote in front of each event can be taken back off.
	_note_group_guards(source)
	_lift_host_class = str(sheet.host_class).strip_edges()
	# And which dimension the spawn runs in this file are about. A line formation and a copy of the
	# node's own scene are the same characters in both dimensions, so the run table holds one entry
	# for each and the class the file extends is what says which row a reader is shown.
	SpawnRunLift.note_host_class(_lift_host_class)
	# The trailing run: function blocks, their @ace annotation blocks, blank separators,
	# and a final top-level comment block - EventForge's emission layout in row form.
	var first_run_index: int = sheet.events.size()
	for index in range(sheet.events.size() - 1, -1, -1):
		var row: Variant = sheet.events[index]
		if row is RawCodeRow and _run_row_kind((row as RawCodeRow).code, lift_functions) != "other":
			first_run_index = index
			continue
		break
	# When the first run function directly follows the prelude, its annotation block is
	# glued to that preceding "other" row - split it off (stripped at mutation time).
	var boundary_annotations_text: String = ""
	var pending_annotations: Dictionary = {}
	# Verbatim `@rpc`-style function annotations riding onto the next lifted function (see annotation_lines).
	var pending_annotation_lines: PackedStringArray = PackedStringArray()
	# The plain `##` Godot doc-comment text riding onto the next lifted function (see doc_comment).
	var pending_doc_comment: String = ""
	# The exact header text (annotation block, doc lines, @rpc lines) the next lifted function must
	# re-emit byte-for-byte - the per-function gate below, so one body the grammar cannot reproduce
	# re-anchors instead of failing the whole file at the end.
	var pending_header_text: String = ""
	if lift_functions and first_run_index > 0 and sheet.events[first_run_index - 1] is RawCodeRow:
		var boundary_lines: PackedStringArray = (sheet.events[first_run_index - 1] as RawCodeRow).code.split("\n")
		var annotation_start: int = boundary_lines.size()
		# Peel the trailing `## @ace_*` doc block, a plain `##` doc comment, AND any `@rpc`-style annotations.
		while annotation_start > 0 and (boundary_lines[annotation_start - 1].begins_with("## ") or boundary_lines[annotation_start - 1] == "##" or _is_function_annotation_line(boundary_lines[annotation_start - 1])):
			annotation_start -= 1
		if annotation_start < boundary_lines.size():
			var annotation_lines: PackedStringArray = boundary_lines.slice(annotation_start)
			boundary_annotations_text = "\n" + "\n".join(annotation_lines)
			pending_annotations = _parse_annotations("\n".join(annotation_lines))
			pending_annotation_lines = _collect_gd_annotation_lines("\n".join(annotation_lines))
			pending_doc_comment = _collect_doc_comment_text("\n".join(annotation_lines))
			pending_header_text = "\n".join(annotation_lines)
	# `_ready`'s leading connect lines reveal which functions are signal handlers
	# (and for which signal/source node). Emission regenerates the connects.
	# And so does the project's own scene wiring, for a handler the editor connected instead of
	# `_ready`. A handler sitting at the END of the file never reaches the mid-file pass below, so the
	# scene map has to seed this one too or the commonest shape of all (a UI script whose only
	# functions are `_on_*` handlers) still opens as a list of helpers.
	var connections: Dictionary = _scene_connections_of(sheet)
	for index in range(first_run_index, sheet.events.size()):
		var ready_row: RawCodeRow = sheet.events[index] as RawCodeRow
		if ready_row != null and ready_row.code.begins_with("func _ready() -> void:"):
			connections.merge(_parse_connections(ready_row.code.split("\n")), true)
	# The same map over the WHOLE file, for the mid-file anchor pass below: a hand-written script
	# writes `_ready` FIRST, above the handlers it connects, so the trailing-run map above (which
	# only sees the tail) is empty there and every `_on_<node>_<signal>` would read as a helper
	# function instead of the trigger it is. Kept separate on purpose - widening the trailing
	# scan's map would change which functions that scan tries to lift as events.
	var all_connections: Dictionary = _parse_all_connections(sheet)
	# Lift the run PER FUNCTION with re-anchoring: when a function's body (or a stray row) can't
	# lift, everything scanned so far - including it - stays raw and the run RE-ANCHORS just after
	# it, so the longest cleanly-lifting TRAILING subset still becomes real functions instead of one
	# hairy body reverting the whole file. Only a trailing subset can lift at all: emission places
	# sheet.functions after the in-place raw rows, so a raw leftover BETWEEN lifted functions would
	# reorder the file (the byte-verify at the end still gates whatever the scan produced).
	# Sibling-isolation inverse: the compiler splits an awaiting per-frame event into its own
	# `func _event_<uid>_async(delta...)` coroutine, called fire-and-forget from the shared
	# handler. Index those funcs up front so the handler lift can inline them back as events
	# (uid preserved); a func the handler actually inlined is then CONSUMED below - emission
	# regenerates both the call and the func, so keeping it would double it.
	var async_funcs: Dictionary = {}
	var async_header_regex: RegEx = RegEx.create_from_string("^func _event_([A-Za-z0-9_]+)_async\\(_?delta: float\\) -> void:$")
	for scan_index in range(first_run_index, sheet.events.size()):
		var scan_row: RawCodeRow = sheet.events[scan_index] as RawCodeRow
		if scan_row != null and _run_row_kind(scan_row.code, lift_functions) == "func":
			var async_match: RegExMatch = async_header_regex.search(scan_row.code.split("\n")[0])
			if async_match != null:
				async_funcs[async_match.get_string(1)] = scan_row.code
	var inlined_async_uids: Dictionary = {}
	var lifted_events: Array = []
	var lifted_functions: Array = []
	var lifted_comments: Array = []
	var handler_order: Array = []
	var saw_function: bool = false
	var anchor_index: int = first_run_index
	# The blank-line count separating the previous lifted function from the next one. Emission re-adds a
	# single blank by default; this carries the SOURCE count so a hand-written two-blank gap round-trips.
	# It survives ONLY from a "blank" row to the immediately following row (the "blank" branch continues
	# past the end-of-body reset below); every other row type clears it.
	var pending_blank_count: int = 0
	# The gap measured immediately before the FIRST section this run produces (-1 = none seen).
	# The per-section stamping below only records a gap WIDER than emission's default separator;
	# this carries the narrow ones too, so a run that re-anchors onto a boundary ending in text
	# can state "no blank here" instead of silently inheriting that default.
	var first_section_blanks: int = -1
	# A connects-only `_ready` lifts to ZERO events (emission regenerates it from the handlers'
	# connect metas), so no OnReady event survives to carry its leading gap or a non-canonical
	# header spelling. Both are remembered here and stamped onto the first lifted event below,
	# where the compiler's synthesized `_ready` reads them back. Without this, the idiomatic
	# two-blank gap above a connects-only `_ready` re-emitted as ONE blank, failed the whole-file
	# byte-verify, and reverted EVERY function in the file to raw blocks.
	var connects_ready_blanks: int = 0
	var connects_ready_header: String = ""
	# Whether THIS run has taken the `_ready` that holds the connect lines. A handler may only lift to
	# an event once it has: emission regenerates the connect for every lifted handler, so one lifted
	# beside a still-verbatim `_ready` writes that line twice. Cleared with everything else on a
	# re-anchor, because the restarted run no longer owns the `_ready` behind it.
	var ready_lifted: bool = false
	# The blank lines the file ENDS with, under its last function: a blank row with nothing after it.
	# Layout, like every other gap here, so it is counted onto the sheet rather than kept as a row.
	var trailing_blanks: int = 0
	for index in range(first_run_index, sheet.events.size()):
		var row: RawCodeRow = sheet.events[index] as RawCodeRow
		var failed: bool = false
		var row_kind: String = _run_row_kind(row.code, lift_functions)
		trailing_blanks = 0
		match row_kind:
			"blank":
				# N blank lines import as a joined "\n"*(N-1) block, so size() == N. Stamped onto the next
				# lifted function's first event below; the compiler re-emits it on the external path.
				pending_blank_count = row.code.split("\n").size()
				trailing_blanks = pending_blank_count
				continue  # separator; emission re-adds it
			"annotations":
				# The gap before a DOCUMENTED function lives here, not in a "blank" row: the import
				# groups contiguous non-func lines, so the separating blanks and the `##` block arrive
				# as one row. Its leading blanks are therefore this function's gap and must ride
				# through - without this the count was dropped and emission re-added a single blank,
				# so every style-guide file (two blanks between top-level functions) failed the
				# byte-verify and reverted to raw blocks, one line short per documented function.
				# Plus a blank row standing on its own right above: the importer hands the two blank
				# lines after a closing `]` or `}` over as a row of their own, and dropping their count
				# re-emitted the gap as one line.
				# The import hands a top-level `@` line (`@warning_ignore(...)` under a `## @ace_*` block) over
				# as a row of its own. Butting straight onto the block above it, it is the same header:
				# read the two as one, or the second row's reading replaced the first's and the verb lost
				# its whole `## @ace_*` block.
				var header_code: String = row.code
				if not pending_header_text.is_empty() and _leading_blank_count(row.code) == 0:
					header_code = pending_header_text + "\n" + row.code
				else:
					pending_blank_count += _leading_blank_count(row.code)
				pending_annotations = _parse_annotations(header_code)
				pending_annotation_lines = _collect_gd_annotation_lines(header_code)
				pending_doc_comment = _collect_doc_comment_text(header_code)
				# The header is the row minus its leading blank lines (those are the gap).
				var header_lines: PackedStringArray = header_code.split("\n")
				while not header_lines.is_empty() and header_lines[0].strip_edges().is_empty():
					header_lines.remove_at(0)
				pending_header_text = "\n".join(header_lines)
				if pending_annotations.is_empty() and pending_annotation_lines.is_empty() and pending_doc_comment.is_empty():
					failed = true
			"comments":
				# TRAILING top-level comments (deferred emission): one CommentRow per
				# blank-separated chunk. Comments lifted this way emit at the END of the file, so
				# this is only correct when nothing but comments follows. A plain `#` note above a
				# function - the ordinary way anyone annotates one - would otherwise be relocated
				# to the file's end, fail the whole-file verify, and revert every function in the
				# file (twelve of them, in one dock helper). Re-anchoring instead leaves the note
				# where it is and lets the functions below it lift, and the mid-file anchor pass
				# can still claim the ones above it in place.
				if _run_has_later_code(sheet, index, lift_functions):
					failed = true
				else:
					for chunk: String in row.code.strip_edges().split("\n\n"):
						var comment: CommentRow = CommentRow.new()
						comment.text = chunk.trim_prefix("# ").replace("\n# ", "\n")
						_take_off_note(comment)
						lifted_comments.append(comment)
			"func":
				# The user asked for the raw code instead ("Show as code instead"). Nothing in this
				# scan has mutated the sheet yet - the backup below is taken after the loop - so
				# bailing here simply hands back the unlifted sheet.
				if cancel_requested:
					return false
				_note_function_progress()
				var header: String = row.code.split("\n")[0]
				# A split-out async coroutine the handler above already inlined back as an
				# event: consumed here (emission regenerates it, single-blank attached).
				var consumed_async: RegExMatch = async_header_regex.search(header)
				if consumed_async != null and inlined_async_uids.has(consumed_async.get_string(1)):
					pending_blank_count = 0
					continue
				if held_back.has(_header_function_name(header)):
					failed = true
				if _is_lifecycle_header(header) or _is_connected_handler(header, connections):
					if not pending_annotations.is_empty() or not pending_annotation_lines.is_empty() or not pending_doc_comment.is_empty():
						failed = true  # a lifecycle handler lifts to events, not an EventFunction, so it can't carry a doc
					elif not lifted_functions.is_empty():
						# A handler that sits AFTER functions in the file cannot lift as an event from
						# here: emission writes every event before the trailing functions, so lifting it
						# would move it above them and fail the whole-file verify - which used to revert
						# the ENTIRE file (every published verb of a pack whose `_unhandled_input` follows
						# its verbs). Re-anchor instead: the handler stays a verbatim block where it is,
						# the functions after it still lift here, and the ones before it anchor in place
						# in the mid-file pass below.
						failed = true
					elif _connects_through_ready(header, connections) and not ready_lifted:
						# A handler wired by a `_ready` this run did NOT take. Emission regenerates the
						# connect line for every lifted handler, so lifting one while its `_ready` stays a
						# verbatim block above it writes that connect TWICE - the signal wired twice at
						# runtime, and a whole-file byte-verify that fails and reverts every function in
						# the file. It happens whenever anything sits between the `_ready` and its
						# handlers (one plain helper in a lobby autoload was enough): the run re-anchors
						# past the helper, leaving the `_ready` outside it and the handlers below still
						# willing. Re-anchor here too - the mid-file pass anchors these handlers in place
						# instead, which is where they already are.
						failed = true
					else:
						# Lenient ifs: unmatched control flow becomes in-flow GDScript inside
						# the event instead of failing the file (byte-verify still gates).
						# A `_ready` may only drop the connect lines whose handler is still AHEAD of it in
						# this run: emission writes a connect back only for a handler that lifts in the
						# trailing section, and one sitting above `_ready` never does (it stayed a block
						# above, or anchors in place, which writes no connect). Dropping its line anyway
						# lost it from the file, and the whole-file verify reverted EVERY row - which is
						# what a sheet whose mode rows came before its On created row opened as.
						var claimable: Dictionary = _claims_still_ahead(sheet, index, connections) \
								if header.begins_with("func _ready(") else connections
						# Per-function gate, the trigger-branch twin of the sheet-function gate below:
						# the lifted events must re-emit this handler's exact bytes, or the handler
						# stays raw and the run re-anchors after it (a mis-emitting handler used to
						# surface only at the whole-file verify, which reverted EVERY function in the
						# file). Exempt: `_ready` (its emission regenerates connect lines that live
						# outside its own events) and a `_process`/`_physics_process` that may inline
						# split-out async coroutines (its re-emission spans other rows by design).
						var gate_exempt: bool = header.begins_with("func _ready(") \
								or (not async_funcs.is_empty() and (header.begins_with("func _process(") or header.begins_with("func _physics_process(")))
						# A handler the gate does not ask keeps its comments in its events, as it always
						# did: only a gated read may lift them out as comment rows.
						_comment_rows_ride = not gate_exempt or _ungated_comment_rows
						var lift: Dictionary = _lift_handler(row.code.split("\n"), claimable)
						if gate_exempt and _comment_rows_ride and _holds_comment_row(lift.get("events", [])):
							_ungated_comment_rows_taken = true
							_ungated_comment_handlers[_header_function_name(header)] = true
						# Group markers are stripped from BOTH sides exactly as the whole-file verify
						# strips them: the `# @group:` tags re-emit from a registry the full compile
						# fills, which this per-function probe does not have.
						if bool(lift.get("ok", false)) and not gate_exempt \
								and not (lift.get("events", []) as Array).is_empty() \
								and _strip_group_markers(EventSheetCompiler.emit_anchored_trigger_text(lift.get("events", []),
									_group_guards_for(lift.get("events", [])), sheet.tool_mode)) != _strip_group_markers(row.code):
							# Once more with the comments left in the events, before the handler stays raw.
							_comment_rows_ride = false
							_handler_fences_ride = false
							lift = _lift_handler(row.code.split("\n"), claimable)
							_handler_fences_ride = true
							if bool(lift.get("ok", false)) and _strip_group_markers(EventSheetCompiler.emit_anchored_trigger_text(lift.get("events", []),
									_group_guards_for(lift.get("events", [])), sheet.tool_mode)) != _strip_group_markers(row.code):
								lift = {"ok": false}
						_comment_rows_ride = true
						if bool(lift.get("ok", false)):
							saw_function = true
							if header.begins_with("func _ready("):
								ready_lifted = true
							var lift_events: Array = lift.get("events", [])
							if header.begins_with("func _ready(") and not _has_trigger(lift_events, "OnReady"):
								# A `_ready` that lifted to no OnReady event of its own - it held
								# nothing but connections, or nothing but connect lambdas. Emission
								# synthesizes it, so its gap (and any non-canonical header spelling)
								# have to be remembered here - see the declarations above.
								connects_ready_blanks = pending_blank_count
								if header != "func _ready() -> void:":
									connects_ready_header = header
							if not async_funcs.is_empty() and (header.begins_with("func _process(") or header.begins_with("func _physics_process(")):
								lift_events = _inline_async_events(lift_events, header, async_funcs, connections, inlined_async_uids)
							# Preserve the source's inter-function spacing: stamp the gap count onto this
							# function's FIRST event (only when >1, so ordinary single-blank sources stay
							# meta-free). The first lifted function's gap is owned by the boundary-detach path
							# below, so this only governs gaps BETWEEN lifted sections and never double-counts.
							var gap_bearer: Resource = _gap_bearing_event(lift_events)
							if pending_blank_count > 1 and gap_bearer != null:
								gap_bearer.set_meta("__source_leading_blanks", pending_blank_count)
							if lifted_events.is_empty() and lifted_functions.is_empty():
								first_section_blanks = pending_blank_count
							lifted_events.append_array(lift_events)
							handler_order.append([_header_function_name(header), pending_blank_count,
								header if header.begins_with("func _ready(") else ""])
						else:
							failed = true
				else:
					# A function this file WIRES is a handler, and a `while true: await ...` body is a beat.
					# Neither is a helper, and the trailing scan cannot say so: its connection map reads only
					# the leading connects of a `_ready` in the tail, so a hand-written `_ready` (which puts
					# `super._ready()` or a `wait_time` line first) leaves the map empty and every handler
					# below it looks like a plain function. Lifting one here SPENDS it: it becomes an
					# EventFunction, and the mid-file pass - which does read the whole file's connects, and
					# would have anchored it as its trigger - never sees it again.
					#
					# So hand it to that pass instead, by leaving it raw. Only ever when this run is still
					# EMPTY, though: re-anchoring throws away everything collected so far, and a handler
					# sitting after a run of lifted verbs is not worth the whole file degrading to code
					# blocks (43 verbatim rows in one pack, measured). Nothing collected, nothing lost - the
					# run simply re-anchors one row on. The handler case is asked with the anchor itself,
					# byte gate and all, so a handler that could not anchor cleanly is not left raw for a
					# pass that would refuse it too.
					var nothing_lost: bool = lifted_events.is_empty() and lifted_functions.is_empty()
					var wired_handler: bool = nothing_lost \
							and _is_connected_handler(header, all_connections) \
							and not _anchor_handler_events(row, all_connections, sheet.tool_mode).is_empty()
					if wired_handler or (nothing_lost and not await_beat_seconds(row.code).is_empty()):
						failed = true
					elif not lift_functions:
						failed = true  # event-only pass: helper funcs stay raw; the run restarts after
					else:
						var function_lift: Dictionary = _lift_sheet_function(row.code.split("\n"), pending_annotations, false, pending_annotation_lines, pending_doc_comment)
						pending_annotations = {}
						pending_annotation_lines = PackedStringArray()
						pending_doc_comment = ""
						var expected_block: String = (pending_header_text + "\n" if not pending_header_text.is_empty() else "") + row.code
						pending_header_text = ""
						# Per-function gate: the lifted function must re-emit header + body exactly, or it
						# stays raw and the run re-anchors after it (a bad body used to revert the file).
						if bool(function_lift.get("ok", false)):
							var emitted_block: String = _emit_for_gate(function_lift.get("function"), sheet, expected_block)
							if emitted_block != expected_block:
								# A verb that fails this gate opens as a verbatim block, and the reader
								# is owed the reason when the reason is one line of its own annotations.
								var why: String = _annotation_difference_note(expected_block, emitted_block)
								if not why.is_empty():
									row.lift_note = why
								function_lift = {"ok": false}
						if bool(function_lift.get("ok", false)):
							saw_function = true
							var lifted_function: Variant = function_lift.get("function")
							# Same source-spacing preservation as the trigger branch, for a helper/sheet function:
							# stamp the gap count so a hand-written two-blank gap before a helper round-trips.
							# Only when >1; the first lifted function's gap lives in the prelude (boundary-detach),
							# never a "blank" row here, so it is never stamped and can't double-count.
							if pending_blank_count > 1 and lifted_function is EventFunction:
								(lifted_function as EventFunction).set_meta("__source_leading_blanks", pending_blank_count)
							if lifted_events.is_empty() and lifted_functions.is_empty():
								first_section_blanks = pending_blank_count
							lifted_functions.append(lifted_function)
						else:
							failed = true
			_:
				failed = true
		if failed:
			# This row (and everything collected before it) stays raw; restart the run after it.
			lifted_events.clear()
			lifted_functions.clear()
			handler_order.clear()
			lifted_comments.clear()
			pending_annotations = {}
			pending_annotation_lines = PackedStringArray()
			pending_doc_comment = ""
			pending_header_text = ""
			saw_function = false
			first_section_blanks = -1
			connects_ready_blanks = 0
			ready_lifted = false
			connects_ready_header = ""
			# A row that stays raw keeps the gap above it as its own lines, so the gap is spent here.
			# An annotations row is the one kind that carries its gap forward below, and when IT is
			# the row that stayed raw, carrying it on doubled the blank lines under it.
			pending_blank_count = 0
			anchor_index = index + 1
		# A blank separator's count was just consumed by (or is irrelevant to) this non-blank row - clear it
		# so it never leaks onto a later function. The "blank" branch continues past here, keeping its
		# count, and an "annotations" row carries the gap it owns forward to the function it documents.
		if row_kind != "annotations":
			pending_blank_count = 0
	var trailing_lifted: bool = saw_function and not (lifted_events.is_empty() and lifted_functions.is_empty())
	var backup: Array[Resource] = sheet.events.duplicate()
	# The groups this read rebuilds, shared by the trailing handlers and the stranded ones below, so one
	# group is one group wherever its rows sit.
	var group_store: Dictionary = {}
	var functions_backup: Array[Resource] = sheet.functions.duplicate()
	var boundary: RawCodeRow = null
	var boundary_code: String = ""
	if trailing_lifted:
		# The boundary-annotation split (glued to the prelude row) belongs to the FIRST run function -
		# it only applies when the anchor never moved past it.
		if anchor_index != first_run_index:
			boundary_annotations_text = ""
		sheet.events.resize(anchor_index)
		# Emission inserts one blank line before each section; the import attached that blank
		# (and possibly the first function's annotation block) to the preceding row, so drop
		# them to avoid doubling. The backup array is SHALLOW - the boundary row's original
		# code must be restored explicitly on revert.
		if not sheet.events.is_empty() and sheet.events[sheet.events.size() - 1] is RawCodeRow:
			boundary = sheet.events[sheet.events.size() - 1] as RawCodeRow
			boundary_code = boundary.code
			if not boundary_annotations_text.is_empty() and boundary.code.ends_with(boundary_annotations_text):
				boundary.code = boundary.code.substr(0, boundary.code.length() - boundary_annotations_text.length())
			if boundary.code.ends_with("\n"):
				boundary.code = boundary.code.substr(0, boundary.code.length() - 1)
			elif boundary.code.strip_edges().is_empty():
				sheet.events.remove_at(sheet.events.size() - 1)
			else:
				# The boundary ends on real TEXT, so it carries no trailing blank for the strip above
				# to hand back - whatever gap exists was measured by the scan instead, and emission
				# must reproduce exactly that rather than fall back to its default separator. A `#`
				# note written directly above a function measures 0, which the default would turn
				# into a line the file never had.
				_stamp_leading_blanks(lifted_events, lifted_functions, maxi(first_section_blanks, 0))
		elif sheet.events.is_empty():
			# NOTHING precedes the run: the file's very first line is the first lifted function, so
			# there is no gap at all and emission's default separator would add a blank line the file
			# never had. Same stamp as the ends-on-text case above, for the same reason.
			_stamp_leading_blanks(lifted_events, lifted_functions, maxi(first_section_blanks, 0))
		# The connects-only `_ready`'s remembered gap/header ride the first lifted event (the
		# synthesized `_ready` has no OnReady event of its own to carry them) - stamped on exactly
		# one event; the compiler scans for whichever event carries the metas.
		if connects_ready_blanks > 1 or not connects_ready_header.is_empty():
			for stamped_event: Variant in lifted_events:
				if stamped_event is EventRow:
					if connects_ready_blanks > 1:
						(stamped_event as EventRow).set_meta("__source_ready_blanks", connects_ready_blanks)
					if not connects_ready_header.is_empty():
						(stamped_event as EventRow).set_meta("__source_ready_header", connects_ready_header)
					break
		# Reconstruct event groups from the recovered `## @ace_group` declarations + the per-row `# @group:`
		# tags the lift captured (transient meta on the rows). A no-op when the source declares no groups.
		lifted_events = _reconstruct_groups(lifted_events, _recover_group_declarations(source), group_store)
		# Which headers belonged to a group the file opened with, so a save can tell a deleted
		# group's header (removed) from one that never had rows to open (left as written).
		var rebuilt_slugs: PackedStringArray = PackedStringArray()
		_rebuilt_group_slugs(lifted_events, rebuilt_slugs)
		if not rebuilt_slugs.is_empty():
			sheet.set_meta(EventSheetCompiler.SOURCE_GROUP_SLUGS_META, rebuilt_slugs)
		for event: Variant in lifted_events:
			sheet.events.append(event)
		for comment: Variant in lifted_comments:
			(comment as Resource).set_meta(EventForgeRowPlace.CLOSES_FILE_META, true)
			sheet.events.append(comment)
		for function: Variant in lifted_functions:
			sheet.functions.append(function)
		if trailing_blanks > 0:
			sheet.set_meta(EventSheetCompiler.TRAILING_BLANKS_META, trailing_blanks)
		if not handler_order.is_empty():
			sheet.set_meta(EventSheetCompiler.HANDLER_ORDER_META, handler_order)

	# MID-FILE helper functions: the trailing run above can only lift functions at the file's
	# end (they emit in the trailing functions section). A helper stranded between raw blocks
	# lifts here instead, anchored in place: its row becomes a FunctionAnchorRow and the
	# external compile path emits the function AT THAT SLOT. Each candidate is gated
	# individually - it anchors only when the compiler's re-emission reproduces the row's bytes
	# exactly - so this pass can never regress a file that already lifts (a failed candidate
	# just stays a raw block). Runs after the backup above, so the whole-file revert undoes it.
	var anchored_count: int = 0
	# Raw rows whose trailing annotation block was peeled onto an anchored function, with their
	# original code - the events backup is SHALLOW, so a revert must restore these explicitly.
	var peeled_rows: Array = []
	if lift_functions:
		var mid_index: int = 0
		while mid_index < sheet.events.size():
			var mid_row: RawCodeRow = sheet.events[mid_index] as RawCodeRow
			if mid_row == null or not (mid_row.code.begins_with("func ") or mid_row.code.begins_with("static func ")):
				mid_index += 1
				continue
			# Cancelled mid-run: this pass HAS mutated the sheet (the trailing lift above, and any
			# anchor already placed), so unwind it all before handing the raw sheet back.
			if cancel_requested:
				_revert_lift(sheet, backup, functions_backup, boundary, boundary_code, peeled_rows)
				return false
			_note_function_progress()
			var mid_header: String = mid_row.code.split("\n")[0]
			var handler_events: Array = []
			if held_back.has(_header_function_name(mid_header)):
				mid_index += 1
				continue
			if _is_lifecycle_header(mid_header) or _is_connected_handler(mid_header, all_connections):
				handler_events = _anchor_handler_events(mid_row, all_connections, sheet.tool_mode)
			if not handler_events.is_empty():
				# A lifecycle/signal handler stranded between raw blocks. The trailing scan above
				# cannot lift it (emission writes events BEFORE the trailing functions, so lifting
				# it there would hoist the handler above every verb below it and break the verify),
				# which is why an `_unhandled_input` written under a pack's vocabulary used to stay
				# a code block. Anchor it in place instead: an EventAnchorRow takes the slot, the
				# lifted EventRows follow it in the array, and the external compile path emits one
				# function for them right there. Gated exactly like a mid-file function - the
				# re-emitted handler text must equal this row's bytes, or it stays raw.
				#
				# A handler that cannot read as its trigger falls through to the function anchor below
				# instead: `button.pressed.connect(apply)` wires a verb that RETURNS a value, and an event
				# has nowhere to keep `-> bool`, so it used to stay a code block although it lifts as the
				# function it also is. A lifecycle header stays as it was.
				var event_anchor: EventAnchorRow = EventAnchorRow.new()
				for handler_lead: Variant in handler_events:
					if handler_lead is EventRow:
						event_anchor.trigger_id = (handler_lead as EventRow).trigger_id
						break
				var handler_uids: PackedStringArray = PackedStringArray()
				for handler_event: Variant in handler_events:
					if handler_event is EventRow:
						handler_uids.append((handler_event as EventRow).event_uid)
				event_anchor.event_uids = handler_uids
				sheet.events[mid_index] = event_anchor
				# Events a group the file declares holds go back into it (the one group, wherever its rows sit); the
				# anchor finds them there by their ids.
				var placed_rows: Array = _reconstruct_groups(handler_events, _declared_groups, group_store)
				for insert_offset in range(placed_rows.size()):
					sheet.events.insert(mid_index + 1 + insert_offset, placed_rows[insert_offset])
				anchored_count += 1
				mid_index += 1 + placed_rows.size()
				continue
			# Engine virtual callbacks are STRUCTURE, not sheet vocabulary: `_enter_tree` is the
			# host binding (folds to metadata on open) and `_get_configuration_warnings` is the
			# requires-behavior guard; lifting one to an editable EventFunction would hide
			# load-bearing boilerplate inside the Functions panel. Private HELPERS (`_get_pool`)
			# still lift. Any other callback that could not read as its trigger above (a
			# `_notification` that guards before it tests which notification, a `_process` whose
			# events would not re-emit its bytes) is the function it also is, so it anchors in
			# place and reads as that function's rows instead of staying a block of code.
			if _is_engine_virtual_header(mid_header) and _is_structural_virtual_header(mid_header):
				mid_index += 1
				continue
			# A beat written as `while true: await ...` is a TRIGGER, not a verb with a name: the canvas
			# titles the card with the beat it keeps. Anchoring it as a function here would spend it the
			# same way the trailing scan would, so it stays the verbatim card that reading is drawn over.
			if not await_beat_seconds(mid_row.code).is_empty():
				mid_index += 1
				continue
			# A `## @ace_*` block, a plain `##` doc, or an `@rpc`-style annotation right above
			# belongs to this function. It rides onto the anchored function (exposure metadata, doc
			# comment, verbatim annotations) and is peeled off the raw row above - but ONLY when the
			# compiler's re-emission of the whole annotated block reproduces annotations + function
			# byte-for-byte. Before this, any function wearing a `## @ace_*` line was skipped here
			# outright, so a pack whose file layout defeated the trailing scan opened with every
			# published verb as a code block.
			var previous_row: RawCodeRow = sheet.events[mid_index - 1] as RawCodeRow if mid_index > 0 else null
			var previous_lines: PackedStringArray = previous_row.code.split("\n") if previous_row != null else PackedStringArray()
			var tail_start: int = previous_lines.size()
			while tail_start > 0 and (previous_lines[tail_start - 1].begins_with("## ") or previous_lines[tail_start - 1] == "##" or _is_function_annotation_line(previous_lines[tail_start - 1])):
				tail_start -= 1
			var tail_text: String = "\n".join(previous_lines.slice(tail_start)) if tail_start < previous_lines.size() else ""
			var mid_function: EventFunction = null
			var strip_tail: bool = false
			if not tail_text.is_empty():
				var tail_annotations: Dictionary = _parse_annotations(tail_text)
				var tail_gd_lines: PackedStringArray = _collect_gd_annotation_lines(tail_text)
				var tail_doc: String = _collect_doc_comment_text(tail_text)
				if not (tail_annotations.is_empty() and tail_gd_lines.is_empty() and tail_doc.is_empty()):
					var annotated_lift: Dictionary = _lift_sheet_function(mid_row.code.split("\n"), tail_annotations, true, tail_gd_lines, tail_doc)
					if bool(annotated_lift.get("ok", false)):
						var candidate: EventFunction = annotated_lift.get("function")
						if candidate != null and EventSheetCompiler._find_function_by_name(sheet, candidate.function_name) == null:
							var emitted_annotated: String = _emit_for_gate(candidate, sheet, tail_text + "\n" + mid_row.code)
							if emitted_annotated == tail_text + "\n" + mid_row.code:
								mid_function = candidate
								strip_tail = true
							else:
								# Same gate, same debt: say which annotation line did not come back.
								var annotated_why: String = _annotation_difference_note(
									tail_text + "\n" + mid_row.code, emitted_annotated)
								if not annotated_why.is_empty():
									mid_row.lift_note = annotated_why
			if mid_function == null and tail_text.contains("@ace_"):
				# Annotation lines the sheet does not save the way they are written (a legacy hash
				# spelling, a line of prose that happens to open with `@ace_`) ride onto the function
				# as the lines they are. Nothing about them is read, so nothing about them can move:
				# the function reads as its rows and the gate below holds the block to its own bytes.
				var kept_lift: Dictionary = _lift_sheet_function(mid_row.code.split("\n"), {}, true,
					PackedStringArray(tail_text.split("\n")), "")
				if bool(kept_lift.get("ok", false)):
					var kept_candidate: EventFunction = kept_lift.get("function")
					if kept_candidate != null and EventSheetCompiler._find_function_by_name(sheet, kept_candidate.function_name) == null \
							and _emit_for_gate(kept_candidate, sheet, tail_text + "\n" + mid_row.code) == tail_text + "\n" + mid_row.code:
						mid_function = kept_candidate
						strip_tail = true
						mid_row.lift_note = ""
			if mid_function == null:
				# The tail (if any) stays where it is - but a `## @ace_*` block that could NOT be
				# absorbed must not be orphaned by anchoring the bare function under it.
				if tail_text.contains("## @ace_"):
					mid_index += 1
					continue
				var mid_lift: Dictionary = _lift_sheet_function(mid_row.code.split("\n"), {}, true)
				if not bool(mid_lift.get("ok", false)):
					mid_index += 1
					continue
				mid_function = mid_lift.get("function")
				if mid_function == null or EventSheetCompiler._find_function_by_name(sheet, mid_function.function_name) != null:
					mid_index += 1
					continue
				if _emit_for_gate(mid_function, sheet, mid_row.code) != mid_row.code:
					mid_index += 1
					continue
			var anchor: FunctionAnchorRow = FunctionAnchorRow.new()
			anchor.function_name = mid_function.function_name
			sheet.events[mid_index] = anchor
			sheet.functions.append(mid_function)
			anchored_count += 1
			if strip_tail:
				peeled_rows.append([previous_row, previous_row.code])
				if tail_start == 0:
					# The row above was NOTHING but this function's block: drop it, or an empty raw
					# row would emit a blank line the source never had.
					sheet.events.remove_at(mid_index - 1)
					mid_index -= 1
				else:
					previous_row.code = "\n".join(previous_lines.slice(0, tail_start))
			mid_index += 1
	if not trailing_lifted and anchored_count == 0:
		# Nothing lifted anywhere and nothing was mutated - same exit the trailing-only lift had.
		return _retry_or_fail(sheet, source, lift_functions) if anchor_index != first_run_index else false

	# The groups a stranded handler rebuilt join the headers the file opened with, so a save tells a group
	# deleted from the sheet (its header goes) from a header that never had rows to open.
	if anchored_count > 0 and not group_store.is_empty():
		var opened_slugs: PackedStringArray = PackedStringArray()
		_rebuilt_group_slugs(sheet.events, opened_slugs)
		if not opened_slugs.is_empty():
			sheet.set_meta(EventSheetCompiler.SOURCE_GROUP_SLUGS_META, opened_slugs)
	# The notes ride on their statements before the file is compared, so a note that moved is refused too.
	_attach_notes_above(sheet.events)
	for noted_function: EventFunction in sheet.functions:
		_attach_notes_above(noted_function.events)
	# Verify: the lifted sheet must reproduce the source byte-for-byte.
	progress_phase = "verifying"
	var saved_path: String = sheet.external_source_path
	sheet.external_source_path = "user://eventforge_lift_verify.gd"
	var output: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	sheet.external_source_path = saved_path
	if output == source:
		# The whole file reproduces. One reading is still owed: a lifted `_on_state_changed` is a run
		# of signal-handler rows comparing the handler's own arguments, which is the mechanism rather
		# than the meaning - so the arms of a CANONICAL one are adopted as the two rows that wrote
		# them, On leaving and On entering. Byte-gated in the same breath, and put straight back when
		# the gate refuses: an adoption that moved a byte is not an adoption, and the file that was
		# already reproducing must go on doing so.
		_adopt_state_change_triggers(sheet, source)
		# And the clock of an Every X Seconds row: the line above its `if` and the restart inside it
		# are the row's own, not two more rows of their own. Gated the same way.
		_adopt_every_clocks(sheet, source)
		return true
	if OS.get_environment("EVENTFORGE_LIFT_DEBUG") == "1":
		var src_lines: PackedStringArray = source.split("\n")
		var out_lines: PackedStringArray = output.split("\n")
		for diff_index in range(mini(src_lines.size(), out_lines.size())):
			if src_lines[diff_index] != out_lines[diff_index]:
				print("[lift-debug] FIRST DIFF line ", diff_index + 1)
				print("[lift-debug]   src: <", src_lines[diff_index], ">")
				print("[lift-debug]   out: <", out_lines[diff_index], ">")
				# Print surrounding OUTPUT context so the mis-emitted construct is identifiable.
				for context_index in range(maxi(diff_index - 6, 0), mini(diff_index + 3, out_lines.size())):
					print("[lift-debug]   out L", context_index + 1, ": <", out_lines[context_index], ">")
				break
		print("[lift-debug] src=", src_lines.size(), " out=", out_lines.size(), " lines")
	_revert_lift(sheet, backup, functions_backup, boundary, boundary_code, peeled_rows)
	var seam: Dictionary = _seam_functions(source, output)
	_ungated_comment_seam = _ungated_comment_seam or comment_rows_could_refuse(seam, _ungated_comment_handlers,
		not lift_functions or held_back.size() >= SEAM_HOLD_BACK_LIMIT)
	# Before giving up on every function, hold back the one at the seam and try again: a file of six
	# hundred functions used to open as six hundred code blocks because ONE of them re-emitted a line
	# differently. Bounded, because each round is a whole lift and a whole compile.
	if lift_functions and held_back.size() < SEAM_HOLD_BACK_LIMIT:
		var widened: Dictionary = held_back.duplicate()
		widened.merge(seam)
		if widened.size() > held_back.size():
			return _attempt_lift_body(sheet, source, true, widened)
	return _retry_or_fail(sheet, source, lift_functions)


## Whether a whole-file refusal is one the comment rows of an ungated handler could have caused: the
## seam sits in a handler that read comment rows, or no more seams will be tried to find out (`last`).
## Pure, so the rule is pinned headless.
static func comment_rows_could_refuse(seam: Dictionary, comment_handlers: Dictionary, last: bool) -> bool:
	if comment_handlers.is_empty():
		return false
	for seam_name: Variant in seam:
		if comment_handlers.has(seam_name):
			return true
	return last


## How many functions one file may hold back at its seams before the lift gives up and opens it with
## events only. Each round is a whole lift and a whole compile of the file.
const SEAM_HOLD_BACK_LIMIT: int = 4


## The functions at the seam where `output` first stops reproducing `source`, read off both texts:
## a differing line inside a body belongs to the function above it, and one at column 0 (a doc
## line, a blank, a header) to the function it sits over. Empty when the texts never differ or no
## function stands at the seam.
static func _seam_functions(source: String, output: String) -> Dictionary:
	var source_lines: PackedStringArray = source.split("\n")
	var output_lines: PackedStringArray = output.split("\n")
	var first_difference: int = -1
	for line_index: int in range(maxi(source_lines.size(), output_lines.size())):
		if line_index >= source_lines.size() or line_index >= output_lines.size() \
				or source_lines[line_index] != output_lines[line_index]:
			first_difference = line_index
			break
	var seam: Dictionary = {}
	if first_difference < 0:
		return seam
	for lines: PackedStringArray in [source_lines, output_lines]:
		var name: String = _function_at_line(lines, mini(first_difference, lines.size() - 1))
		if not name.is_empty():
			seam[name] = true
	return seam


## The function a line belongs to: the header above an indented line, the next header below any other.
static func _function_at_line(lines: PackedStringArray, line_index: int) -> String:
	if line_index < 0:
		return ""
	var step: int = -1 if lines[line_index].begins_with("\t") or lines[line_index].begins_with(" ") else 1
	var scan: int = line_index
	while scan >= 0 and scan < lines.size():
		var name: String = _header_function_name(lines[scan])
		if not name.is_empty():
			return name
		scan += step
	return ""


## The name a top-level `func` / `static func` header declares, or "" for any other line.
static func _header_function_name(header: String) -> String:
	var bare: String = header.substr(7) if header.begins_with("static func ") else header
	if not bare.begins_with("func "):
		return ""
	var name_end: int = bare.find("(")
	return bare.substr(5, name_end - 5).strip_edges() if name_end > 5 else ""


## The one reading that is taken AFTER the file has already proved it reproduces: the arms of a
## canonical `_on_state_changed` become On leaving / On entering rows. Nothing is attempted for a
## sheet that has no such handler (the check is a walk of the top-level rows, so the ordinary file
## pays a scan and no compile), and what is attempted is compiled once and put back unless the bytes
## are the ones the file arrived with.
static func _adopt_state_change_triggers(sheet: EventSheetResource, source: String) -> void:
	var adopted: Array[Dictionary] = EventForgeStateLift.adopt_change_handler(sheet)
	if adopted.is_empty():
		return
	var saved_path: String = sheet.external_source_path
	sheet.external_source_path = "user://eventforge_lift_verify.gd"
	var output: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	sheet.external_source_path = saved_path
	if output != source:
		EventForgeStateLift.restore(adopted)


## The clock and the restart of every Every X Seconds row folded into the row, and put straight back
## when the file no longer reproduces. A sheet with no such clock pays a walk of its rows and no compile.
static func _adopt_every_clocks(sheet: EventSheetResource, source: String) -> void:
	var clock_lift: GDScript = load(EVERY_CLOCK_LIFT_PATH)
	var folded: Array[Dictionary] = clock_lift.call("adopt", sheet)
	if folded.is_empty():
		return
	var saved_path: String = sheet.external_source_path
	sheet.external_source_path = "user://eventforge_lift_verify.gd"
	var output: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	sheet.external_source_path = saved_path
	if output != source:
		clock_lift.call("restore", folded)


## Puts the sheet back exactly as the import left it. The events backup is SHALLOW, so the two rows
## the lift edited in place - the boundary row it stripped a separator/annotation block off, and any
## raw row it peeled an annotation tail from - have to be restored by hand. Shared by the byte-verify
## failure path and the cancel path, which must land in the identical state.
static func _revert_lift(sheet: EventSheetResource, backup: Array[Resource], functions_backup: Array[Resource], boundary: RawCodeRow, boundary_code: String, peeled_rows: Array) -> void:
	sheet.events = backup
	sheet.functions = functions_backup
	sheet.remove_meta(EventSheetCompiler.TRAILING_BLANKS_META)
	sheet.remove_meta(EventSheetCompiler.HANDLER_ORDER_META)
	sheet.remove_meta(EventSheetCompiler.SOURCE_GROUP_SLUGS_META)
	if boundary != null:
		boundary.code = boundary_code
	for peeled: Array in peeled_rows:
		(peeled[0] as RawCodeRow).code = str(peeled[1])


## Records the source's blank-line gap before the FIRST section a lift produced, so emission
## reproduces it instead of falling back to its default single separator. Events emit before
## trailing functions on the opened-file path, so the first event wins when there is one.
static func _stamp_leading_blanks(lift_events: Array, lift_functions: Array, count: int) -> void:
	var target: Resource = _gap_bearing_event(lift_events)
	if target == null and not lift_functions.is_empty() and lift_functions[0] is EventFunction:
		target = lift_functions[0] as Resource
	# A gap the run actually MEASURED always wins. The scan sees a real blank row between the
	# boundary and the first lifted function and records its count there; this call only fills in
	# the case where the scan measured nothing, so it must never overwrite that.
	if target == null or target.has_meta("__source_leading_blanks"):
		return
	target.set_meta("__source_leading_blanks", count)


## The first lifted event that owns the gap before its own function - which is the first one that is
## not a connect LAMBDA. A lambda's event is a statement INSIDE `_ready`, so the blank lines above
## `_ready` are not its to carry; stamping them on it left the gap on a row emission never reads and
## re-emitted the file one line short.
static func _gap_bearing_event(lift_events: Array) -> Resource:
	for event: Variant in lift_events:
		if event is EventRow and not (event as EventRow).has_meta(EventSheetCompiler.LAMBDA_CONNECT_ID_META):
			return event as Resource
	return null


## True when any row after `index` still carries code rather than comments or blank separators.
## Deferred comment emission moves a comment to the file's end, so it is only safe for a comment
## block with nothing but comments behind it.
static func _run_has_later_code(sheet: EventSheetResource, index: int, lift_functions: bool) -> bool:
	for later_index in range(index + 1, sheet.events.size()):
		var later_row: RawCodeRow = sheet.events[later_index] as RawCodeRow
		if later_row == null:
			return true
		var later_kind: String = _run_row_kind(later_row.code, lift_functions)
		if later_kind != "comments" and later_kind != "blank":
			return true
	return false


## How many blank lines a row opens with - the inter-function gap an annotation row carries.
static func _leading_blank_count(code: String) -> int:
	var count: int = 0
	for line: String in code.split("\n"):
		if not line.strip_edges().is_empty():
			break
		count += 1
	return count


## Godot engine virtual callbacks by header name - excluded from the mid-file anchor lift (they
## are structural boilerplate, not vocabulary; several are regenerated from sheet metadata).
static func _is_engine_virtual_header(header: String) -> bool:
	# Strip a leading `static ` so the name extraction (substr past "func ") works for a static engine
	# hook like `_static_init`, which stays structural boilerplate rather than an editable row.
	var bare: String = header.substr(7) if header.begins_with("static func ") else header
	var name_end: int = bare.find("(")
	if name_end < 0:
		return false
	var function_name: String = bare.substr(5, name_end - 5).strip_edges()
	# `_get_property_list` is not on this list: nothing regenerates it from sheet metadata, and the
	# list it builds is ordinary statements, so it opens as the function row it is, in its place.
	# `_init` and `_validate_property` are NOT here: nothing regenerates either from metadata (a sheet
	# that writes its own `_validate_property` makes the generated one stand aside), and the trailing
	# run already lifts both as functions. Stranded mid-file - a command tool's `_init` under its
	# constants, a Control's constructor above its helpers - they stayed code for position alone.
	return function_name in [
		"_static_init", "_ready", "_enter_tree", "_exit_tree", "_process", "_physics_process",
		"_input", "_unhandled_input", "_unhandled_key_input", "_shortcut_input", "_gui_input",
		"_input_event",
		"_draw", "_notification", "_get_configuration_warnings", "_to_string",
		"_property_can_revert", "_property_get_revert",
		"_integrate_forces", "_physics_process_internal",
	]


## The engine callbacks the compiler itself writes from the sheet's metadata, which therefore never
## read as a function of their own: the host binding of a behaviour and its requires guard.
static func _is_structural_virtual_header(header: String) -> bool:
	var bare: String = header.substr(7) if header.begins_with("static func ") else header
	var name_end: int = bare.find("(")
	if name_end < 0:
		return true
	return bare.substr(5, name_end - 5).strip_edges() in ["_enter_tree", "_get_configuration_warnings"]


## The two-pass fallback: a failed full lift retries event-only before giving up, so the
## function/comment upgrades can never regress what already lifted before them.
static func _retry_or_fail(sheet: EventSheetResource, source: String, lift_functions: bool) -> bool:
	if lift_functions:
		return attempt_lift(sheet, source, false)
	return false


## Removes the event-group marker lines (`## @ace_group(…)` declarations and `# @group:<slug>` row tags), for
## the check of one handler alone, which writes no tags. The whole-file check compares every line.
static func _strip_group_markers(text: String) -> String:
	var kept: PackedStringArray = PackedStringArray()
	for line: String in text.split("\n"):
		var trimmed: String = line.strip_edges()
		if trimmed.begins_with("## @ace_group(") or trimmed.begins_with("# @group:"):
			continue
		kept.append(line)
	return "\n".join(kept)


## Recovers every `## @ace_group(uid="…", name="…", parent?, description?, color?, collapsed?,
## toggleable?, enabled?)` declaration from the source into a {slug → fields} registry, the reverse of the
## compiler's _emit_group_declarations. Used to rebuild EventGroup resources during the lift.
static func _recover_group_declarations(source: String) -> Dictionary:
	var registry: Dictionary = {}
	var decl_regex: RegEx = RegEx.new()
	if decl_regex.compile("(?m)^##? @ace_group\\((.*)\\)\\s*$") != OK:
		return registry
	for decl_match: RegExMatch in decl_regex.search_all(source):
		var fields: Dictionary = EventSheetCompiler.GroupHeaders.parse_fields(decl_match.get_string(1))
		var slug: String = str(fields.get("uid", ""))
		if not slug.is_empty():
			registry[slug] = fields
	return registry


## Rebuilds EventGroup resources from the flat lifted event list using the recovered `## @ace_group`
## registry - the reverse of the compiler dissolving groups into the trigger sections. Each EventRow
## carrying the transient `__group_slug` meta is routed into its group; a group nests under its parent
## by slug, and its top-level ancestor is inserted into the output at the position its first member is
## met. Ungrouped events keep their place. Groups whose rows scatter across trigger buckets reconstruct
## approximately (member order may differ) - the byte-verify in attempt_lift gates the whole thing, so
## a mis-grouping reverts to verbatim rather than corrupting. Returns the new top-level events array.
static func _reconstruct_groups(events: Array, registry: Dictionary, store: Dictionary = {}) -> Array:
	if registry.is_empty():
		return events
	# `store` carries the groups from one call to the next within a lift, so a group whose rows sit in two
	# handlers is ONE group (two same-named groups would be handed different uids by a compile).
	if not store.has("groups"):
		store["groups"] = {}
		store["parent_of"] = {}
		store["placed"] = {}
	var groups: Dictionary = store["groups"]      # slug -> EventGroup
	var parent_of: Dictionary = store["parent_of"]   # slug -> parent slug ("" = top level)
	for slug: String in registry:
		if groups.has(slug):
			continue
		var fields: Dictionary = registry[slug]
		# Read through the one reading of a header the compiler also asks, so "does this header still
		# say what its group says" can never read a field differently from opening the file.
		var group: EventGroup = EventSheetCompiler.GroupHeaders.group_from_fields(fields)
		# The uid this group's header line was read from: a renamed group still finds its own line.
		group.set_meta(EventSheetCompiler.SOURCE_GROUP_SLUG_META, slug)
		groups[slug] = group
		parent_of[slug] = str(fields.get("parent", ""))
	var output: Array = []
	var placed: Dictionary = store["placed"]       # slug -> true once its subtree is linked into output/parent
	for event: Variant in events:
		var slug: String = ""
		# An event, or a region fence the group held (_grouped_fence_at), goes back into its group.
		if (event is EventRow or event is CustomBlockRow or event is CommentRow) and (event as Object).has_meta("__group_slug"):
			slug = str((event as Object).get_meta("__group_slug"))
			(event as Object).remove_meta("__group_slug")
		if slug.is_empty() or not groups.has(slug):
			output.append(event)
			continue
		if event is EventRow and (event as EventRow).has_meta("__region_before"):
			for opener: Variant in (event as EventRow).get_meta("__region_before"):
				(groups[slug] as EventGroup).events.append(opener)
			(event as EventRow).remove_meta("__region_before")
		(groups[slug] as EventGroup).events.append(event)
		# Link this group's ancestor chain into place on first encounter: the group nests into its
		# parent's events (or lands in the output if top-level), walking up until an already-placed
		# ancestor or the top level.
		var chain_slug: String = slug
		while not chain_slug.is_empty() and not bool(placed.get(chain_slug, false)):
			placed[chain_slug] = true
			var parent_slug: String = str(parent_of.get(chain_slug, ""))
			if parent_slug.is_empty() or not groups.has(parent_slug):
				output.append(groups[chain_slug])
			else:
				(groups[parent_slug] as EventGroup).events.append(groups[chain_slug])
			chain_slug = parent_slug
	return output


## The uids of every group the lift rebuilt, read off the groups in `rows` (nested ones included).
static func _rebuilt_group_slugs(rows: Array, into: PackedStringArray) -> void:
	for row: Variant in rows:
		if row is EventGroup:
			var source_slug: String = str((row as EventGroup).get_meta(EventSheetCompiler.SOURCE_GROUP_SLUG_META, ""))
			if not source_slug.is_empty():
				into.append(source_slug)
			_rebuilt_group_slugs((row as EventGroup).events, into)


## ONE emitted line, read back the way opening the file would read it - the ACE row it lifts to, or
## null when nothing in the vocabulary claims it as a verb.
##
## This is the seam a rewrite proves itself through. A migrated row is only honest if the line it
## writes is a line this editor reads back as the same row: emit, lift here, emit again, and the
## three have to agree. Anything else is a row that would change identity the next time somebody
## opened the file, which is the lossless round-trip law asked one row at a time.
##
## An ACTION lifts as a statement inside a throwaway handler; a CONDITION lifts as the term of an
## `if`, which is the only shape a condition ever has. Both go through the same reverse grammar the
## importer uses, so a line this refuses is a line the importer would refuse too.
static func lift_one_line(line: String, as_condition: bool = false) -> Resource:
	# One line arrives with no file around it, so there is no `extends` to read a dimension off.
	# Cleared rather than set: no host class is the honest answer here, and a read that states its
	# own answer cannot inherit the last read's. (A single line can never fill a multi-statement run,
	# so nothing here reads the value today - it is stated so that the four doors agree.)
	SpawnRunLift.note_host_class("")
	_declared_kinds.clear()
	var statement: String = line.strip_edges()
	if statement.is_empty() or statement.contains("\n"):
		return null
	var reverse_entries: Array = _build_reverse_entries()
	if as_condition:
		var host_event: EventRow = EventRow.new()
		if not _parse_conditions(statement, host_event, reverse_entries, ""):
			return null
		return host_event.conditions[0] if host_event.conditions.size() == 1 else null
	var lines: PackedStringArray = PackedStringArray(["func _ready() -> void:", "\t" + statement])
	var parsed: Dictionary = _parse_body(lines, 1, 1, "", "", "", "", reverse_entries, true)
	if not bool(parsed.get("ok", false)):
		return null
	var rows: Array = parsed.get("rows", [])
	if rows.size() != 1 or not (rows[0] is EventRow):
		return null
	var lifted: EventRow = rows[0]
	if not lifted.conditions.is_empty() or lifted.actions.size() != 1:
		return null
	return lifted.actions[0]


## Build-time de-coding for behaviour packs: replaces each sheet function's single-RawCode body with
## lifted ACE rows (the same reverse grammar that opens a .gd as events), kept ONLY when the whole
## sheet still recompiles BYTE-IDENTICALLY - a PER-FUNCTION gate, so one un-liftable body never reverts
## the others. Lets pack builders ship code-free without hand-authoring every row; bodies that can't
## round-trip (inner classes, exotic control flow) keep their RawCode. Idempotent + deterministic, so
## the regenerated .tres stays byte-stable (drift=0). Returns the number of functions de-coded.
static func lift_function_bodies(sheet: EventSheetResource) -> int:
	if sheet == null or sheet.functions.is_empty():
		return 0
	# Which dimension these bodies are about, told the same way the whole-file read tells it: off the
	# sheet's own host class. A pack's bodies reach the spawn run families exactly as a file's do, so
	# without this a 3D pack built after a 2D one read its runs as the 2D rows.
	SpawnRunLift.note_host_class(str(sheet.host_class).strip_edges())
	var reverse_entries: Array = _build_reverse_entries()
	var swaps: Array[Callable] = []
	for fn_variant: Variant in sheet.functions:
		var fn: EventFunction = fn_variant as EventFunction
		if fn == null:
			continue
		var body_rows: Array = fn.events if not fn.events.is_empty() else fn.rows
		if body_rows.size() != 1 or not (body_rows[0] is RawCodeRow):
			continue  # only the un-converted shape (one verbatim block)
		var lifted: Array = _lift_verbatim_body((body_rows[0] as RawCodeRow).code, reverse_entries)
		if lifted.is_empty():
			continue
		var had_events: bool = not fn.events.is_empty()
		var backup: Array[Resource] = []
		backup.assign(body_rows)
		var swap: Callable = func(lift: bool) -> void:
			if lift:
				fn.events = _to_resource_array(lifted)
				fn.rows = []
			elif had_events:
				fn.events = backup.duplicate()
				fn.rows = []
			else:
				fn.rows = backup.duplicate()
				fn.events = []
		# A body whose own block already reads differently once lifted cannot leave the file as it
		# was, so it is put back here, at the price of one function's emission instead of the file's.
		var block_before: String = EventSheetCompiler.emit_function_block_text(fn, sheet)
		swap.call(true)
		var block_after: String = EventSheetCompiler.emit_function_block_text(fn, sheet)
		swap.call(false)
		if block_after == block_before:
			swaps.append(swap)
	var converted: int = _adopt_byte_identical(sheet, swaps)
	# Dropped at the end of the read, so the next thing this process lifts asks its own question.
	SpawnRunLift.note_host_class("")
	return converted


## A verbatim body read as rows under a throwaway depth-1 header: the rows, or empty when any line of
## it does not read.
static func _lift_verbatim_body(code: String, reverse_entries: Array) -> Array:
	if code.strip_edges().is_empty():
		return []
	var lines: PackedStringArray = PackedStringArray(["func _ready() -> void:"])
	for line: String in code.split("\n"):
		lines.append("\t" + line)
	var parsed: Dictionary = _parse_body(lines, 1, 1, "", "", "", "", reverse_entries, true)
	if not bool(parsed.get("ok", false)) or int(parsed.get("next", 0)) < lines.size():
		return []
	return parsed.get("rows", [])


## Keeps every swap in `swaps` (a Callable: true puts a body's lifted rows in, false puts its verbatim
## block back) that leaves what the sheet compiles to byte for byte as it was, and returns how many it
## kept. The whole file is still the gate; what changed is how often it is asked. A kept swap leaves
## the output as it was, so that output is ONE string for the whole pass: it is compiled once, and the
## swaps are tried in halves - a half that keeps the bytes is kept whole after one compile, and only a
## half that moves them is split further, down to the one body that moved them. A pack whose bodies
## all lift costs two compiles instead of two per function: on the largest pack (127 functions, 3,500
## lines) the per-function gate was over four minutes of a four-and-a-half-minute build.
static func _adopt_byte_identical(sheet: EventSheetResource, swaps: Array[Callable]) -> int:
	if swaps.is_empty():
		return 0
	var baseline: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	return _adopt_run(sheet, swaps, 0, swaps.size(), baseline)


## The swaps from `from` up to (not including) `to`, tried together on top of every swap already kept.
static func _adopt_run(sheet: EventSheetResource, swaps: Array[Callable], from: int, to: int, baseline: String) -> int:
	for index: int in range(from, to):
		swaps[index].call(true)
	if str(EventSheetCompiler.echo(sheet).get("output", "")) == baseline:
		return to - from
	for index: int in range(from, to):
		swaps[index].call(false)
	if to - from == 1:
		return 0
	var middle: int = from + (to - from) / 2
	return _adopt_run(sheet, swaps, from, middle, baseline) + _adopt_run(sheet, swaps, middle, to, baseline)


static func _to_resource_array(rows: Array) -> Array[Resource]:
	var out: Array[Resource] = []
	for r: Variant in rows:
		if r is Resource:
			out.append(r as Resource)
	return out


## Build-time de-coding for EVENT bodies - the sibling of lift_function_bodies, for sheet.events.
## An event whose body is a single verbatim RawCode block (e.g. a behaviour's OnProcess /
## OnPhysicsProcess tick) is reverse-lifted into the SAME ordered row list a function body uses, then
## folded into the event's sub_events (the compiler walks sub_events in order: a condition-less row
## emits its actions inline, a conditioned row emits if/elif/else). Kept ONLY when the whole sheet
## still recompiles BYTE-IDENTICALLY - a PER-EVENT gate, so one stubborn body never reverts the rest.
## This is what turns a behaviour's code cell into the event-sheet-style if/else/elseif + action rows.
## Idempotent + deterministic (byte-stable regeneration, drift=0). Returns the number of events lifted.
static func lift_event_bodies(sheet: EventSheetResource) -> int:
	if sheet == null or sheet.events.is_empty():
		return 0
	# The same dimension question its function-body sibling asks, answered off the same host class.
	SpawnRunLift.note_host_class(str(sheet.host_class).strip_edges())
	var reverse_entries: Array = _build_reverse_entries()
	var verify_path: String = "user://_eventforge_event_body_verify.gd"
	var targets: Array[EventRow] = []
	_collect_single_block_event_rows(sheet.events, targets)
	var converted: int = 0
	for row: EventRow in targets:
		var code: String = (row.actions[0] as RawCodeRow).code
		if code.strip_edges().is_empty():
			continue
		var before: String = str(EventSheetCompiler.compile(sheet, verify_path).get("output", ""))
		# Parse the body under a throwaway depth-1 header, exactly like the function-body path.
		var lines: PackedStringArray = PackedStringArray(["func _ready() -> void:"])
		for line: String in code.split("\n"):
			lines.append("\t" + line)
		var parsed: Dictionary = _parse_body(lines, 1, 1, "", "", "", "", reverse_entries, true)
		if not bool(parsed.get("ok", false)) or int(parsed.get("next", 0)) < lines.size():
			continue
		var lifted: Array = parsed.get("rows", [])
		if lifted.is_empty():
			continue
		var backup_actions: Array[Resource] = row.actions.duplicate()
		var backup_subs: Array[Resource] = row.sub_events.duplicate()
		row.actions = []
		row.sub_events = _to_resource_array(lifted)
		var after: String = str(EventSheetCompiler.compile(sheet, verify_path).get("output", ""))
		if after == before:
			converted += 1
		else:
			row.actions = backup_actions
			row.sub_events = backup_subs
	# Dropped at the end of the read, exactly as the function-body pass drops it.
	SpawnRunLift.note_host_class("")
	return converted


## Converts hand-written `## @ace_trigger` (+ @ace_name / @ace_category) `signal X` declaration blocks
## inside top-level RawCode rows into SignalRow rows, so a behaviour's trigger signals read as
## keyword-badged Trigger rows (and feed the On Signal / Emit Signal pickers + autocomplete) instead
## of a code cell. The declarations relocate to the compiler's signal prelude - behaviour-identical,
## the SAME `## @ace_trigger` annotations, just emitted as rows. At pack-build time the .gd regenerates
## (byte_gated=false); the importer calls it byte_gated=true so a user's .gd only converts when the
## recompile stays byte-identical. Returns the number of signals lifted.
static func lift_signal_declarations(sheet: EventSheetResource, byte_gated: bool = false) -> int:
	if sheet == null or sheet.events.is_empty():
		return 0
	var verify_path: String = "user://_eventforge_signal_verify.gd"
	var before: String = ""
	if byte_gated:
		before = str(EventSheetCompiler.compile(sheet, verify_path).get("output", ""))
	var new_events: Array[Resource] = []
	var lifted_total: int = 0
	for item: Variant in sheet.events:
		if item is RawCodeRow:
			var split: Dictionary = _split_signal_declarations(item as RawCodeRow)
			lifted_total += int(split.get("count", 0))
			for produced: Variant in split.get("rows", []):
				new_events.append(produced as Resource)
		else:
			new_events.append(item as Resource)
	if lifted_total == 0:
		return 0
	var backup: Array[Resource] = sheet.events.duplicate()
	sheet.events = new_events
	if byte_gated:
		var after: String = str(EventSheetCompiler.compile(sheet, verify_path).get("output", ""))
		if after != before:
			sheet.events = backup  # reorder/spacing changed - keep the verbatim block (round-trip safe)
			return 0
	return lifted_total


## Splits one RawCode block into [SignalRow…, remainder RawCode]: each leading `## @ace_trigger`
## signal group becomes a trigger SignalRow; everything else stays a single verbatim block (its
## relative order preserved), so @ace_condition/@ace_expression helper functions are untouched.
static func _split_signal_declarations(raw: RawCodeRow) -> Dictionary:
	var src_lines: PackedStringArray = raw.code.split("\n")
	var signal_rows: Array = []
	var remainder: PackedStringArray = PackedStringArray()
	var count: int = 0
	var i: int = 0
	while i < src_lines.size():
		if src_lines[i].strip_edges() == "## @ace_trigger":
			# Collect the annotation lines, then require a `signal …` line to confirm a signal group.
			var j: int = i + 1
			var ace_name: String = ""
			var ace_category: String = ""
			while j < src_lines.size() and src_lines[j].strip_edges().begins_with("## @ace_"):
				var annotation: String = src_lines[j].strip_edges()
				var name_arg: String = _extract_annotation_arg(annotation, "@ace_name")
				if not name_arg.is_empty():
					ace_name = name_arg
				var category_arg: String = _extract_annotation_arg(annotation, "@ace_category")
				if not category_arg.is_empty():
					ace_category = category_arg
				j += 1
			if j < src_lines.size() and src_lines[j].strip_edges().begins_with("signal "):
				var parsed_signal: Dictionary = _parse_signal_line(src_lines[j].strip_edges())
				var signal_row: SignalRow = SignalRow.new()
				signal_row.signal_name = str(parsed_signal.get("name", ""))
				signal_row.params = parsed_signal.get("params", PackedStringArray())
				signal_row.trigger = true
				signal_row.ace_name = ace_name
				signal_row.ace_category = ace_category
				signal_row.description = _take_trailing_doc_prose(remainder)
				signal_rows.append(signal_row)
				count += 1
				i = j + 1
				if i < src_lines.size() and src_lines[i].strip_edges().is_empty():
					i += 1  # consume the blank that separated this signal from the next block
				continue
		remainder.append(src_lines[i])
		i += 1
	var out: Array = []
	for produced: Variant in signal_rows:
		out.append(produced)
	if not "\n".join(remainder).strip_edges().is_empty():
		var remainder_row: RawCodeRow = RawCodeRow.new()
		remainder_row.code = "\n".join(remainder)
		out.append(remainder_row)
	return {"rows": out, "count": count}


## Takes the plain `##` prose off the END of the remainder and hands it back newline-separated -
## the doc comment that sat directly above a `## @ace_trigger` block. That prose IS the trigger's
## picker description (a doc comment over a member is what the analyzer reads), so leaving it in
## the remainder strands the sentence in a code block while the signal moves to the top of the
## file and ships with an EMPTY description. Stops at the first line that is not `##` prose, so an
## unrelated comment two lines up is never claimed.
static func _take_trailing_doc_prose(remainder: PackedStringArray) -> String:
	var doc_lines: PackedStringArray = PackedStringArray()
	while not remainder.is_empty():
		var tail: String = remainder[remainder.size() - 1].strip_edges()
		if not tail.begins_with("##") or tail.begins_with("## @ace_"):
			break
		doc_lines.insert(0, tail.trim_prefix("##").trim_prefix(" "))
		remainder.remove_at(remainder.size() - 1)
	return "\n".join(doc_lines)


## What a lifted function writes back, for the gate that compares it with the source. A file may or may not
## repeat the class's icon and category above each verb: the function is first asked in the form that writes
## them, and when only the form that leaves them off matches the source, the function remembers that, so the
## file comes back as it was written.
static func _emit_for_gate(event_function: EventFunction, sheet: EventSheetResource, expected: String) -> String:
	var text: String = EventSheetCompiler.emit_function_block_text(event_function, sheet, true)
	if text == expected or event_function == null:
		return text
	event_function.lean_annotations = true
	var lean: String = EventSheetCompiler.emit_function_block_text(event_function, sheet, true)
	if lean == expected:
		return lean
	event_function.lean_annotations = false
	return text


## Pulls the quoted argument out of an annotation line, e.g. `## @ace_name("On Jumped")` → `On Jumped`.
## Returns "" when the key is absent or unquoted.
static func _extract_annotation_arg(line: String, key: String) -> String:
	var anchor: String = "%s(\"" % key
	var start: int = line.find(anchor)
	if start == -1:
		return ""
	start += anchor.length()
	var end: int = line.find("\"", start)
	if end == -1:
		return ""
	return line.substr(start, end - start)


## Parses a `signal name` / `signal name(a, b: int)` declaration into {name, params}.
static func _parse_signal_line(line: String) -> Dictionary:
	var rest: String = line.substr("signal ".length()).strip_edges()
	var params: PackedStringArray = PackedStringArray()
	var paren: int = rest.find("(")
	if paren != -1:
		var name: String = rest.substr(0, paren).strip_edges()
		var inside: String = rest.substr(paren + 1, rest.rfind(")") - paren - 1)
		for piece: String in inside.split(","):
			if not piece.strip_edges().is_empty():
				params.append(piece.strip_edges())
		return {"name": name, "params": params}
	return {"name": rest, "params": params}


## Converts hand-written `func` declarations inside top-level RawCode rows into EventFunction rows,
## reusing the importer's _lift_sheet_function (so a `## @ace_*` block exposes the function as an
## ACE, and a plain helper becomes an un-exposed function). This is what makes a behaviour's helper
## functions (Is Moving, Can Jump, _perform_jump…) read as Function rows instead of one code block.
## At pack-build time the .gd regenerates (byte_gated=false) - exposed functions gain the sheet's
## `@ace_icon`; the importer calls it byte_gated=true. Returns the number of functions lifted.
static func lift_function_declarations(sheet: EventSheetResource, byte_gated: bool = false) -> int:
	if sheet == null or sheet.events.is_empty():
		return 0
	var verify_path: String = "user://_eventforge_function_verify.gd"
	var before: String = ""
	if byte_gated:
		before = str(EventSheetCompiler.compile(sheet, verify_path).get("output", ""))
	var new_events: Array[Resource] = []
	var harvested: Array = []
	for item: Variant in sheet.events:
		if item is RawCodeRow:
			var split: Dictionary = _split_function_declarations(item as RawCodeRow)
			for produced: Variant in split.get("functions", []):
				harvested.append(produced)
			var remainder: Variant = split.get("remainder")
			if remainder != null:
				new_events.append(remainder as Resource)
		else:
			new_events.append(item as Resource)
	if harvested.is_empty():
		return 0
	var backup_events: Array[Resource] = sheet.events.duplicate()
	var backup_functions: Array[Resource] = sheet.functions.duplicate()
	sheet.events = new_events
	for produced: Variant in harvested:
		if not byte_gated and produced is EventFunction:
			# A pack build REGENERATES these lines from the sheet (its call, its class icon), so what the
			# source happened to leave out or name per verb is not kept - that is only for opening a file.
			(produced as EventFunction).no_codegen_annotation = false
			(produced as EventFunction).ace_icon = ""
		sheet.functions.append(produced as Resource)
	if byte_gated:
		var after: String = str(EventSheetCompiler.compile(sheet, verify_path).get("output", ""))
		if after != before:
			sheet.events = backup_events
			sheet.functions = backup_functions
			return 0
	return harvested.size()


## Splits one RawCode block into [EventFunction…, remainder RawCode]: each `func …:` block (with its
## preceding `## @ace_*` annotations) becomes an EventFunction; a plain `#` comment above an
## un-annotated function relocates into the function body so nothing is lost. Lines that aren't part
## of a liftable function stay in the verbatim remainder.
static func _split_function_declarations(raw: RawCodeRow) -> Dictionary:
	var src: PackedStringArray = raw.code.split("\n")
	var remainder: PackedStringArray = PackedStringArray()
	var functions: Array = []
	var i: int = 0
	while i < src.size():
		var line: String = src[i]
		if (line.begins_with("func ") or line.begins_with("static func ")) and line.strip_edges().ends_with(":"):
			var function_lines: PackedStringArray = PackedStringArray([line])
			var k: int = i + 1
			while k < src.size() and (src[k].strip_edges().is_empty() or src[k].begins_with("\t") or src[k].begins_with(" ")):
				function_lines.append(src[k])
				k += 1
			while function_lines.size() > 1 and function_lines[function_lines.size() - 1].strip_edges().is_empty():
				function_lines.remove_at(function_lines.size() - 1)
			# Pull the contiguous comment/annotation block that precedes the function off the remainder.
			var lead: PackedStringArray = PackedStringArray()
			while remainder.size() > 0 and remainder[remainder.size() - 1].strip_edges().begins_with("#"):
				lead.insert(0, remainder[remainder.size() - 1])
				remainder.remove_at(remainder.size() - 1)
			while remainder.size() > 0 and remainder[remainder.size() - 1].strip_edges().is_empty():
				remainder.remove_at(remainder.size() - 1)
			var ace_block: PackedStringArray = PackedStringArray()
			var plain_comments: PackedStringArray = PackedStringArray()
			var has_ace_directive: bool = false
			for lead_line: String in lead:
				if lead_line.strip_edges().begins_with("##"):
					ace_block.append(lead_line)
					if lead_line.strip_edges().begins_with("## @"):
						has_ace_directive = true
				else:
					plain_comments.append(lead_line.strip_edges().trim_prefix("#").strip_edges())
			var annotations: Dictionary = _parse_annotations("\n".join(ace_block)) if not ace_block.is_empty() else {}
			if has_ace_directive and annotations.is_empty():
				# `## @` directives were present but the block wasn't recognized (e.g. @ace_name
				# without a type marker): lifting would silently eat them. Keep it all verbatim.
				for lead_line: String in lead:
					remainder.append(lead_line)
				for function_line: String in function_lines:
					remainder.append(function_line)
				i = k
				continue
			# The plain `##` lines above ANY function are its Godot doc comment, annotated or not, so
			# re-emission keeps the prose an author wrote instead of collapsing it into one
			# @ace_description line. An annotated block's prose is ALSO the ACE description, which
			# _parse_annotations folds in and flags, so it is never written out twice.
			var doc_comment: String = _collect_doc_comment_text("\n".join(ace_block))
			var lift: Dictionary = _lift_sheet_function(function_lines, annotations, false, PackedStringArray(), doc_comment)
			if bool(lift.get("ok", false)):
				var event_function: EventFunction = lift.get("function") as EventFunction
				if not plain_comments.is_empty():
					var comment_row: CommentRow = CommentRow.new()
					comment_row.text = "\n".join(plain_comments)
					event_function.events.insert(0, comment_row)
				functions.append(event_function)
				i = k
				continue
			for lead_line: String in lead:
				remainder.append(lead_line)
			for function_line: String in function_lines:
				remainder.append(function_line)
			i = k
			continue
		remainder.append(line)
		i += 1
	var out: Dictionary = {"functions": functions, "remainder": null}
	if not "\n".join(remainder).strip_edges().is_empty():
		var remainder_row: RawCodeRow = RawCodeRow.new()
		remainder_row.code = "\n".join(remainder)
		out["remainder"] = remainder_row
	return out


## Collects EventRows whose body is exactly one verbatim RawCode block (the un-converted shape:
## a single RawCodeRow action and no sub-events). Recurses through sub-events and groups so a
## nested single-block tick lifts too.
static func _collect_single_block_event_rows(events: Array, into: Array[EventRow]) -> void:
	for item: Variant in events:
		if item is EventRow:
			var row: EventRow = item as EventRow
			if row.actions.size() == 1 and row.actions[0] is RawCodeRow and row.sub_events.is_empty():
				into.append(row)
			else:
				_collect_single_block_event_rows(row.sub_events, into)
		elif item is EventGroup:
			_collect_single_block_event_rows((item as EventGroup).events, into)


## True for a leading GDScript annotation that decorates a FUNCTION (`@rpc`, `@warning_ignore`, `@abstract`,
## `@static_unload`, ...). Excludes variable annotations (`@export`/`@onready var ...`), which lift as their
## own LocalVariable rows, so this never steals a variable's annotation.
static func _is_function_annotation_line(line: String) -> bool:
	var text: String = line.strip_edges()
	return text.begins_with("@") and not text.begins_with("@export") and not text.begins_with("@onready")


## The function-annotation lines of a block, verbatim and in order (the `@rpc(...)` etc. that ride onto the
## next function as EventFunction.annotation_lines). Skips `## @ace_*` doc lines and blanks.
static func _collect_gd_annotation_lines(code: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for line: String in code.split("\n"):
		if _is_function_annotation_line(line):
			out.append(line)
	return out


## The Godot DOC-comment text of a block (plain `##` lines that are NOT `## @ace_*` directives), stripped of
## the `## ` prefix and joined - what rides onto the next function as EventFunction.doc_comment. Returns ""
## when the block carries no plain doc lines. A block of ONLY doc lines is a documented plain helper.
static func _collect_doc_comment_text(code: String) -> String:
	var out: PackedStringArray = PackedStringArray()
	for line: String in code.split("\n"):
		var text: String = line.strip_edges()
		if line == "##":
			out.append("")  # a bare `##` is a blank doc line (a paragraph break)
		elif line.begins_with("## ") and not text.begins_with("## @"):
			out.append(line.substr(3))  # drop the "## " prefix
	return "\n".join(out)


## Classifies a trailing-run row: "func", "annotations" (## @ace and/or @rpc-style annotation block),
## "blank", "comments" (top-level # lines), or "other" (breaks the run).
static func _run_row_kind(code: String, lift_functions: bool) -> String:
	if code.begins_with("func ") or code.begins_with("static func "):
		return "func"
	if code.strip_edges().is_empty():
		return "blank"
	var saw_annotation: bool = false
	var saw_gd_annotation: bool = false
	var saw_comment: bool = false
	for line: String in code.split("\n"):
		if line.strip_edges().is_empty():
			continue
		# A bare `##` is the paragraph break of a doc block, not the end of one. Read as "other", it cut
		# a multi-paragraph doc off the run as a prelude row, and the function under it lifted with
		# the same doc riding on it - written twice, refused by the whole-file verify.
		if line.begins_with("## ") or line == "##":
			saw_annotation = true
		elif line.begins_with("# "):
			saw_comment = true
		elif _is_function_annotation_line(line):
			saw_gd_annotation = true  # @rpc / @warning_ignore / ... - rides onto the next function
		else:
			return "other"
	# A doc / annotation block that ENDS on a blank line is not attached to what follows - it is a
	# class-level doc paragraph (the importer splits it off the function header below it), and it
	# must stay a verbatim row rather than ride onto the next function as its doc.
	if (saw_annotation or saw_gd_annotation) and not saw_comment and lift_functions:
		var block_lines: PackedStringArray = code.split("\n")
		if block_lines[block_lines.size() - 1].strip_edges().is_empty():
			return "other"
		return "annotations"
	if saw_comment and not saw_annotation and not saw_gd_annotation and lift_functions:
		return "comments"
	return "other"


## True when this handler's connection is a CODE connect line (a `_ready` wired it) rather than one
## the project made in its scene file. Only a code connect is re-emitted by the lift, so only a code
## connect can end up written twice.
static func _connects_through_ready(header: String, connections: Dictionary) -> bool:
	var header_regex: RegEx = RegEx.create_from_string("^func ([A-Za-z_][A-Za-z0-9_]*)")
	var header_match: RegExMatch = header_regex.search(header)
	if header_match == null:
		return false
	var connection: Dictionary = connections.get(header_match.get_string(1), {}) as Dictionary
	return not str(connection.get("line", "")).is_empty()


## The connection map cut down to what a `_ready` at `ready_index` may claim: every connection whose
## handler function is a row AFTER it in the sheet, plus the scene-wired ones (they have no line in
## the file to claim). A connect whose handler sits above the `_ready` is left out, so the lift keeps
## that line as an ordinary statement of the On created row instead of counting on a re-emission
## that never comes.
static func _claims_still_ahead(sheet: EventSheetResource, ready_index: int, connections: Dictionary) -> Dictionary:
	var header_regex: RegEx = RegEx.create_from_string("^func ([A-Za-z_][A-Za-z0-9_]*)")
	var ahead: Dictionary = {}
	for later_index in range(ready_index + 1, sheet.events.size()):
		var later_row: RawCodeRow = sheet.events[later_index] as RawCodeRow
		if later_row == null:
			continue
		var header_match: RegExMatch = header_regex.search(later_row.code)
		if header_match != null:
			ahead[header_match.get_string(1)] = true
	var claimable: Dictionary = {}
	for handler: Variant in connections:
		var connection: Dictionary = connections[handler] as Dictionary
		if str(connection.get("line", "")).is_empty() or ahead.has(str(handler)):
			claimable[handler] = connection
	return claimable


## True when the header is a signal handler present in the `_ready` connection map.
static func _is_connected_handler(header: String, connections: Dictionary) -> bool:
	var header_regex: RegEx = RegEx.new()
	header_regex.compile("^func ([A-Za-z_][A-Za-z0-9_]*)")
	var header_match: RegExMatch = header_regex.search(header)
	return header_match != null and connections.has(header_match.get_string(1))


## Reverse of _emit_expose_annotations: parses a `## @ace_*` block into EventFunction
## exposure fields. {} = unrecognized shape (lift falls back).
static func _parse_annotations(code: String) -> Dictionary:
	var fields: Dictionary = {"expose": false, "name": "", "category": "", "description": "", "display_template": "", "lift_examples": PackedStringArray(), "param_options": {}, "param_hints": {}, "param_autocomplete": {}, "param_defaults": {}, "param_default_spellings": {}, "param_descriptions": {}}
	var recognized: bool = false
	var doc_lines: PackedStringArray = PackedStringArray()
	for line: String in code.split("\n"):
		var text: String = line.strip_edges()
		if text.is_empty():
			continue
		if text == "## @ace_hidden":
			recognized = true
		elif text == "## @ace_featured":
			fields["featured"] = true
		elif text.begins_with("## @ace_looping(") and text.ends_with(")"):
			# A LOOPING verb: exposed like the three below, and its iterator is written back in place of
			# the directive the return type would pick.
			fields["expose"] = true
			fields["looping_iterator"] = text.substr(16, text.length() - 17)
			recognized = true
		elif text == "## @ace_action" or text == "## @ace_condition" or text == "## @ace_expression":
			# Three-way expose (action / condition / expression). The exposed TYPE is re-derived from the
			# function's return type on emit, so all three directives simply mark the function exposed.
			fields["expose"] = true
			recognized = true
		elif text.begins_with("## @ace_name(\"") and text.ends_with("\")"):
			fields["name"] = text.substr(14, text.length() - 16)
		elif text.begins_with("## @ace_category(\"") and text.ends_with("\")"):
			fields["category"] = text.substr(18, text.length() - 20)
		elif text.begins_with("## @ace_description(\"") and text.ends_with("\")"):
			fields["description"] = text.substr(21, text.length() - 23)
		elif text.begins_with("## @ace_succeeded_by(") and text.ends_with(")"):
			# The forwarding address: where this verb's newer spelling lives, what its parameters are
			# called over there, and a value for any the old row never had. Read back into the three
			# fields the emitter writes it from, so a pack that names a successor round-trips.
			fields.merge(_parse_successor_annotation(text.substr(21, text.length() - 22)), true)
		elif text.begins_with("## @ace_display_template(\"") and text.ends_with("\")"):
			fields["display_template"] = text.substr(26, text.length() - 28)
		elif text.begins_with("## @ace_lift_example(\"") and text.ends_with("\")"):
			# A spelling the verb is written as by hand. Kept verbatim in written order: the importer
			# reads these to recognise somebody else's file, and the emitter writes them back. Read
			# out and put back rather than appended in place - a PackedStringArray is a VALUE, so a
			# cast of the dictionary entry appends to a copy and loses every example.
			var examples: PackedStringArray = fields["lift_examples"]
			examples.append(text.substr(22, text.length() - 24))
			fields["lift_examples"] = examples
		elif text.begins_with("## @ace_param_options(") and text.ends_with(")"):
			# `@ace_param_options(mode add, multiply, override)` -> dropdown options; carried
			# onto the lifted param so emission ships them (they used to be dropped here,
			# silently unpublishing the whole function).
			var options_inner: String = text.substr(22, text.length() - 23)
			var options_space: int = options_inner.find(" ")
			if options_space > 0:
				var option_values: Array = []
				for value: String in options_inner.substr(options_space + 1).split(","):
					option_values.append(value.strip_edges())
				(fields["param_options"] as Dictionary)[options_inner.substr(0, options_space)] = option_values
		elif text.begins_with("## @ace_param_hint(") and text.ends_with(")"):
			# `@ace_param_hint(amount expression)` -> the params-dialog widget hint.
			var hint_inner: String = text.substr(19, text.length() - 20)
			var hint_space: int = hint_inner.find(" ")
			if hint_space > 0:
				(fields["param_hints"] as Dictionary)[hint_inner.substr(0, hint_space)] = hint_inner.substr(hint_space + 1).strip_edges()
		elif text.begins_with("## @ace_param(") and text.ends_with(")"):
			# `@ace_param(amount, hint: expression, options: a=A|b=B, default: 1.0, desc: "Help.")` -
			# the one-line form, and the only spelling that can carry a per-parameter starting value
			# or help text. Read into the same channels the two older lines fill, so emission writes
			# back the line it read.
			_parse_param_spec(text.substr(14, text.length() - 15), fields)
		elif text.begins_with("## @ace_codegen_template(\"") and text.ends_with("\")"):
			# Kept: the call prefix (or a custom template) is re-emitted from the function, because a
			# pack opened outside its own project cannot re-derive an autoload / static prefix.
			fields["codegen_template"] = text.substr(26, text.length() - 28)
		elif text.begins_with("## @ace_icon(\"") and text.ends_with("\")"):
			# Regenerated from the sheet's class icon when it has one; kept on the verb for a file that
			# marks each verb instead. The byte gate confirms whichever it was.
			fields["icon"] = text.substr(14, text.length() - 16)
		elif text.begins_with("## @ace_icon("):
			pass  # regenerated from the sheet's custom_class_icon; byte-verify confirms
		elif text.begins_with("## @"):
			# An @ace annotation this parser doesn't know - refuse the block rather than
			# silently dropping information.
			return {}
		else:
			# A plain doc comment above the annotations - the human description. Folded into
			# the ACE description (doc-comment-as-description), never a reason to refuse.
			doc_lines.append(text.trim_prefix("##").strip_edges())
	if str(fields["description"]).is_empty() and not doc_lines.is_empty():
		# Folded in - and MARKED as folded, because the same prose is also carried back verbatim as
		# the function's doc comment. Writing it out again as an @ace_description line would add a
		# line the file never had, and the per-function byte gate would then refuse the whole verb.
		fields["description"] = " ".join(doc_lines)
		fields["description_from_doc"] = true
	return fields if recognized else {}


## The inside of one `@ace_param(<id>, key: value, ...)` line, read into the channels the emitter
## writes that line back from. The keys are the analyzer's own - hint, options, autocomplete, default,
## desc - because a pack's annotations are read by BOTH this and the provider scanner, and a line the
## two disagreed about would publish one vocabulary and open as another.
##
## Options split on `|` OUTSIDE QUOTES and each entry on its first `=`, so `set=Set it|inc=Increase`
## keeps its labels and a quoted key may contain the separator. Everything else is taken verbatim
## apart from one surrounding pair of quotes.
static func _parse_param_spec(spec: String, fields: Dictionary) -> void:
	var segments: PackedStringArray = _split_outside_quotes(spec, ",")
	if segments.is_empty():
		return
	var param_name: String = segments[0].strip_edges()
	if param_name.is_empty():
		return
	for segment_index: int in range(1, segments.size()):
		var segment: String = segments[segment_index]
		var colon_index: int = segment.find(":")
		if colon_index == -1:
			continue
		var key: String = segment.substr(0, colon_index).strip_edges()
		var value: String = segment.substr(colon_index + 1).strip_edges()
		match key:
			"hint":
				(fields["param_hints"] as Dictionary)[param_name] = value
			"options":
				(fields["param_options"] as Dictionary)[param_name] = _split_option_pairs(value)
			"autocomplete":
				var suggestions: Array = []
				for suggestion: String in _split_outside_quotes(value, "|"):
					if not suggestion.strip_edges().is_empty():
						suggestions.append(suggestion.strip_edges())
				(fields["param_autocomplete"] as Dictionary)[param_name] = suggestions
			"default":
				# The shorthand every shipped line uses: read as a WORD, one surrounding quote pair
				# off. Left exactly as it always was, so no line already on disk changes meaning.
				(fields["param_defaults"] as Dictionary)[param_name] = _unquoted_once(value)
			"default_word":
				# A word for a slot the template quotes itself. Read the way `default:` is read, but
				# SPELLED - which is what lets it be empty, and what lets the compiler write the same
				# key back rather than dropping a value it could not tell from an absent one.
				(fields["param_defaults"] as Dictionary)[param_name] = _unquoted_once(value)
				(fields["param_default_spellings"] as Dictionary)[param_name] = "word"
			"default_code":
				# GDScript for a slot the template leaves unquoted. Verbatim, so `"impact"` keeps the
				# quotes the emitted call needs.
				(fields["param_defaults"] as Dictionary)[param_name] = value
				(fields["param_default_spellings"] as Dictionary)[param_name] = "code"
			"desc":
				(fields["param_descriptions"] as Dictionary)[param_name] = _unquoted_once(value)


## Why an annotated verb stayed a block of raw code, in the words of the one line that did not come
## back - or "" when the difference is not on an annotation line and this file has nothing to add.
##
## A verb is lifted only when the compiler reproduces its whole block byte for byte, and a block
## that fails opens as verbatim GDScript with no explanation at all. Almost always the cause is one
## annotation line written in a form the emitter does not write back. The one that keeps happening
## is a quoted simple word: `default_word: "x"` is read as the word `x` by both readers, exactly as
## intended, and then written back BARE, because bare is the canonical spelling of a word and the
## quotes exist only for a word that is empty, holds a comma, or wears quotes of its own. The line
## means the right thing and still costs the author their whole verb, so the row now says so.
static func _annotation_difference_note(source_block: String, emitted_block: String) -> String:
	var written: PackedStringArray = source_block.split("\n")
	var read_back: PackedStringArray = emitted_block.split("\n")
	for index: int in range(written.size()):
		var written_line: String = written[index]
		if index < read_back.size() and written_line == read_back[index]:
			continue
		if not written_line.strip_edges().begins_with("##"):
			return ""
		var read_line: String = read_back[index].strip_edges() if index < read_back.size() else "(nothing)"
		return "this annotation line is not saved the way it is written, so the whole verb stays code: %s would be saved as %s" % [
			_short_quote(written_line.strip_edges()), _short_quote(read_line)]
	return ""


## One line as a note quotes it: long enough to recognise, short enough that the tooltip stays a
## tooltip. Cut deterministically, so two machines reading the same file say the same thing.
static func _short_quote(line: String) -> String:
	const WIDTH: int = 90
	return "\"%s\"" % (line if line.length() <= WIDTH else line.substr(0, WIDTH) + "...")


## An `options:` value as the {key, label} pairs an ACEParam holds - `a|b` plain, `set=Set it` labeled.
static func _split_option_pairs(value: String) -> Array:
	var pairs: Array = []
	for raw_entry: String in _split_outside_quotes(value, "|"):
		var entry: String = raw_entry.strip_edges()
		if entry.is_empty():
			continue
		var equals_index: int = entry.find("=")
		if entry.begins_with("\""):
			# A key that contains the separator ships QUOTED, so its end is the closing quote and the
			# `=` after that one is what divides key from label.
			var closing: int = entry.find("\"", 1)
			equals_index = entry.find("=", closing + 1) if closing > 0 else -1
		if equals_index <= 0:
			# An entry with no label is its own label - and it is UNQUOTED here, exactly as the
			# analyzer unquotes it, because the quotes an emitted key wears are the escape that let
			# it hold a separator (or be empty at all), never characters of the key itself.
			var bare: String = _unquoted_once(entry)
			pairs.append({"key": bare, "label": bare})
			continue
		var key: String = _unquoted_once(entry.substr(0, equals_index).strip_edges())
		pairs.append({"key": key, "label": entry.substr(equals_index + 1).strip_edges()})
	return pairs


## One surrounding pair of quotes off a value, and no more: a description IS quoted, a number is not,
## and a quoted key keeps the quotes that are part of the GDScript it inserts.
static func _unquoted_once(value: String) -> String:
	if value.length() >= 2 and value.begins_with("\"") and value.ends_with("\""):
		return value.substr(1, value.length() - 2)
	return value


## The inside of one `@ace_succeeded_by(<id>, renames: a=b, defaults: c=1)` line, as the three
## annotation fields the emitter writes it back from. {} when no successor is named - the line said
## nothing, so nothing is remembered and the emitter writes no line either.
##
## THE SECTIONS SPLIT OUTSIDE QUOTES, the way the analyzer splits them. A default may be a string
## literal, and a comma inside one is a character of that literal rather than a separator - so a
## plain `split(",")` read `defaults: msg="a,b"` as two sections, remembered a different line from
## the one on disk, and the per-function byte gate then degraded the whole function to a verbatim
## block. The analyzer has always read that line correctly, which is exactly what made the two
## disagree about a file neither of them is allowed to change.
static func _parse_successor_annotation(inner: String) -> Dictionary:
	var sections: PackedStringArray = _split_outside_quotes(inner, ",")
	if sections.is_empty():
		return {}
	var successor_id: String = sections[0].strip_edges()
	if successor_id.is_empty():
		return {}
	var read: Dictionary = {"successor_ace_id": successor_id}
	for index: int in range(1, sections.size()):
		var section: String = sections[index]
		var colon: int = section.find(":")
		if colon == -1:
			continue
		var pairs: Dictionary = {}
		for raw_pair: String in _split_outside_quotes(section.substr(colon + 1), "|"):
			var equals: int = raw_pair.find("=")
			if equals <= 0:
				continue
			pairs[raw_pair.substr(0, equals).strip_edges()] = raw_pair.substr(equals + 1).strip_edges()
		match section.substr(0, colon).strip_edges():
			"renames":
				read["successor_param_renames"] = pairs
			"defaults":
				read["successor_param_defaults"] = pairs
	return read


## True when every bracket outside a quoted string in `text` is closed by its own kind, in order.
## Asked BEFORE the split so a malformed line - prose with a stray `(`, a truncated annotation -
## reads exactly the way it read before groups were understood at all, rather than swallowing the
## rest of the line into one runaway segment.
static func _brackets_balance(text: String) -> bool:
	return SpecText.brackets_balance(text)


## One text split on a separator that is OUTSIDE any quoted string AND outside any bracketed value -
## the same reading the analyzer gives an annotation, because it is literally the same function. A
## separator inside a string literal, or between the braces of a Dictionary default, is a character
## of that value and nothing else: `default: {"verb": "shake", "amount": 0.4}` is ONE segment, not
## three, and a default cut at its first comma is a line the byte gate then refuses, which degrades
## the whole verb to a verbatim block.
static func _split_outside_quotes(text: String, separator: String) -> PackedStringArray:
	return SpecText.split_outside_quotes(text, separator)


## A non-trigger function → EventFunction (sheet function), body parsed with the same
## grammar as event bodies (events without triggers). {} fields come from the preceding
## annotation block (every generated sheet function has one: @ace_action… or @ace_hidden).
static func _lift_sheet_function(function_lines: PackedStringArray, annotations: Dictionary, allow_custom_return: bool = false, annotation_lines: PackedStringArray = PackedStringArray(), doc_comment: String = "") -> Dictionary:
	# A generated sheet function always carries an annotation block (@ace_action… or @ace_hidden); a
	# hand-written helper in an opened .gd has none. Both lift - the un-annotated one becomes an
	# un-exposed function whose @ace_hidden emission is suppressed (lifted_unannotated), so it
	# round-trips byte-identically.
	var unannotated: bool = annotations.is_empty()
	# A note at the end of the head line is read apart from the head and written back behind it.
	var head_note: Dictionary = {}
	if function_lines[0].contains("#") and not function_lines[0].strip_edges(false, true).ends_with(":"):
		head_note = trailing_note_of(function_lines[0])
		if not head_note.is_empty() and str(head_note["code"]).ends_with(":"):
			function_lines = function_lines.duplicate()
			function_lines[0] = str(head_note["code"])
		else:
			head_note = {}
	# A head whose parameters run over several lines is read on one, and the lines it was written over
	# are kept beside the function so an untouched save writes them back.
	var wrapped_head: Dictionary = _wrapped_head_of(function_lines)
	if not wrapped_head.is_empty():
		function_lines = (wrapped_head["lines"] as PackedStringArray)
	var header_regex: RegEx = RegEx.new()
	# Optional non-emitting `(static )?` prefix (group 1) shifts the name/args/return captures to 2/3/4.
	# The return capture admits a TYPED COLLECTION (`Array[Dictionary]`, `Dictionary[String, int]`,
	# nested forms) as well as a bare name. Those are ordinary modern GDScript, and while the regex
	# refused them the header matched nothing at all: the helper stayed a block AND, because a
	# failure re-anchors the trailing run, it took every function above it down with it. Such a
	# return is not a Variant.Type, so it resolves through the verbatim return_type_name branch
	# below - which means only the individually byte-gated anchor path claims it.
	# The whole ` -> Type` is OPTIONAL, because `func hurt(amount):` is ordinary GDScript and the
	# commonest head in code written by anyone who did not meet the style guide first. It lifts into
	# the same function block its typed twin does; the only thing remembered is that the annotation
	# was absent, so emission writes the head back exactly as it was typed rather than correcting it.
	header_regex.compile("^(static )?func ([A-Za-z_][A-Za-z0-9_]*)\\((.*)\\)(?: -> ([A-Za-z_][A-Za-z0-9_]*(?:\\.[A-Za-z_][A-Za-z0-9_]*)*(?:\\[[A-Za-z_][A-Za-z0-9_, \\[\\]]*\\])?))?:$")
	var header_match: RegExMatch = header_regex.search(function_lines[0])
	if header_match == null:
		return {"ok": false}
	var event_function: EventFunction = EventFunction.new()
	event_function.lifted_unannotated = unannotated
	event_function.annotation_lines = annotation_lines
	event_function.doc_comment = doc_comment
	event_function.is_static = not header_match.get_string(1).is_empty()
	event_function.function_name = header_match.get_string(2)
	event_function.no_return_annotation = header_match.get_string(4).is_empty()
	var return_name: String = "void" if event_function.no_return_annotation else header_match.get_string(4)
	# The six PACKED arrays are here beside the plain ones because they are Variant types with names
	# `type_string` reproduces exactly, so a `-> PackedStringArray` helper re-emits its own header
	# byte-for-byte. Without them a verb answering with a list of words - the words a pack offers, the
	# names a registry holds - fell to the custom-return branch the trailing scan refuses, and opened
	# as a code block while every verb around it lifted.
	var return_types: Dictionary = {"void": TYPE_NIL, "bool": TYPE_BOOL, "int": TYPE_INT, "float": TYPE_FLOAT, "String": TYPE_STRING, "Vector2": TYPE_VECTOR2, "Vector3": TYPE_VECTOR3, "Color": TYPE_COLOR, "Array": TYPE_ARRAY, "Dictionary": TYPE_DICTIONARY, "Variant": TYPE_MAX, "PackedByteArray": TYPE_PACKED_BYTE_ARRAY, "PackedInt32Array": TYPE_PACKED_INT32_ARRAY, "PackedInt64Array": TYPE_PACKED_INT64_ARRAY, "PackedFloat32Array": TYPE_PACKED_FLOAT32_ARRAY, "PackedFloat64Array": TYPE_PACKED_FLOAT64_ARRAY, "PackedStringArray": TYPE_PACKED_STRING_ARRAY, "PackedVector2Array": TYPE_PACKED_VECTOR2_ARRAY, "PackedVector3Array": TYPE_PACKED_VECTOR3_ARRAY, "PackedColorArray": TYPE_PACKED_COLOR_ARRAY}
	if return_types.has(return_name):
		event_function.return_type = return_types[return_name]
	elif allow_custom_return:
		# A custom / engine class the Variant.Type set can't name (`HealthPool`, `Camera2D`):
		# return_type_name carries it verbatim and the emitter re-emits it exactly. ONLY the
		# FunctionAnchorRow pass may take this branch - anchored emission stays in source
		# position and each anchor is byte-gated. The TRAILING scan must keep refusing these:
		# claiming a mid-run custom-return helper there re-emits it at the file's end, reorders
		# the output, fails the whole-file verify, and reverts EVERYTHING the run lifted
		# (health went 34 lifted functions -> 0 when this gate was opened for both paths).
		event_function.return_type = TYPE_MAX
		event_function.return_type_name = return_name
	else:
		return {"ok": false}
	event_function.params = load(EventSheetCompiler.PARAM_SPELLING).read(header_match.get_string(3))
	event_function.expose_as_ace = bool(annotations.get("expose", false))
	event_function.ace_display_name = str(annotations.get("name", ""))
	event_function.ace_category = str(annotations.get("category", ""))
	event_function.description = str(annotations.get("description", ""))
	if bool(annotations.get("description_from_doc", false)) and not doc_comment.strip_edges().is_empty():
		# The prose IS the description, and it is already going back verbatim above the annotations.
		event_function.description = ""
	event_function.display_template = str(annotations.get("display_template", ""))
	event_function.lift_examples = annotations.get("lift_examples", PackedStringArray())
	event_function.featured = bool(annotations.get("featured", false))
	event_function.successor_ace_id = str(annotations.get("successor_ace_id", ""))
	event_function.successor_param_renames = annotations.get("successor_param_renames", {})
	event_function.successor_param_defaults = annotations.get("successor_param_defaults", {})
	event_function.looping_iterator = str(annotations.get("looping_iterator", ""))
	event_function.ace_icon = str(annotations.get("icon", ""))
	# A published verb whose block carries no call line keeps it that way (a pack source's builder
	# derives the call); an unpublished helper writes none in any case.
	event_function.no_codegen_annotation = event_function.expose_as_ace and not annotations.has("codegen_template")
	# The source's call template: `<prefix>name({a}, {b})` keeps just the prefix (renames and
	# parameter edits still track); any other shape is kept verbatim.
	var source_template: String = str(annotations.get("codegen_template", ""))
	if not source_template.is_empty():
		var call_tokens: PackedStringArray = PackedStringArray()
		for template_param: ACEParam in event_function.params:
			if not template_param.id.strip_edges().is_empty():
				call_tokens.append("{%s}" % template_param.id)
		var derived_call: String = "%s(%s)" % [event_function.function_name, ", ".join(call_tokens)]
		if source_template.ends_with(derived_call):
			event_function.codegen_call_prefix = source_template.substr(0, source_template.length() - derived_call.length())
			event_function.codegen_prefix_known = true
		else:
			event_function.codegen_template_override = source_template
	# @ace_param_options / @ace_param_hint ride on the params themselves, so emission can
	# ship them back out and the picker gets its dropdowns and widgets.
	var lifted_param_options: Dictionary = annotations.get("param_options", {})
	var lifted_param_hints: Dictionary = annotations.get("param_hints", {})
	var lifted_param_autocomplete: Dictionary = annotations.get("param_autocomplete", {})
	var lifted_param_defaults: Dictionary = annotations.get("param_defaults", {})
	var lifted_param_default_spellings: Dictionary = annotations.get("param_default_spellings", {})
	var lifted_param_descriptions: Dictionary = annotations.get("param_descriptions", {})
	for lifted_param: ACEParam in event_function.params:
		if lifted_param_options.has(lifted_param.id):
			for option_value: Variant in (lifted_param_options[lifted_param.id] as Array):
				lifted_param.options.append(option_value if option_value is Dictionary else str(option_value))
		if lifted_param_hints.has(lifted_param.id):
			lifted_param.hint = str(lifted_param_hints[lifted_param.id])
		if lifted_param_autocomplete.has(lifted_param.id):
			for suggestion: Variant in (lifted_param_autocomplete[lifted_param.id] as Array):
				lifted_param.autocomplete.append(str(suggestion))
		if lifted_param_defaults.has(lifted_param.id):
			lifted_param.default_value = str(lifted_param_defaults[lifted_param.id])
		if lifted_param_default_spellings.has(lifted_param.id):
			# WHICH key said it, remembered so emission writes that key back. Without this an
			# explicitly EMPTY word is indistinguishable from a param that named no default at all,
			# and the line the compiler makes of the file would differ from the line on disk - which
			# the byte gate answers by degrading the whole verb to a verbatim code block.
			lifted_param.default_spelling = str(lifted_param_default_spellings[lifted_param.id])
		if lifted_param_descriptions.has(lifted_param.id):
			# Both spellings, because an ACEParam carries the event-sheet alias beside the name - and
			# a reader that only ever looks at one of them must not find an empty description.
			lifted_param.description = str(lifted_param_descriptions[lifted_param.id])
			lifted_param.desc = lifted_param.description
	# A function body's own region fences are rows of the body, so they are read as fences here (a
	# handler's fences are read only when they belong to a group - a hand-written one stays a comment).
	_fence_body_lift = _fences_read_as_rows(function_lines)
	_sheet_function_body_lift = true
	var body: Dictionary = _lift_function(PackedStringArray(["func _ready() -> void:"]) + function_lines.slice(1), {}, true, false)
	_sheet_function_body_lift = false
	_fence_body_lift = false
	if not bool(body.get("ok", false)):
		return {"ok": false}
	# Function-body events carry no trigger (the function header is the entry point).
	for event: Variant in body.get("events", []):
		if event is EventRow:
			(event as EventRow).trigger_provider_id = ""
			(event as EventRow).trigger_id = ""
		event_function.events.append(event)
	if not head_note.is_empty():
		event_function.head_note = str(head_note["note"])
		event_function.head_note_marker = "" if str(head_note["marker"]) == EventSheetCompiler.ACTION_NOTE_MARKER else str(head_note["marker"])
	if not wrapped_head.is_empty():
		event_function.head_layout = {"one_line": function_lines[0], "written": str(wrapped_head["written"])}
	return {"ok": true, "function": event_function}

## Core signal names ↔ trigger ids, mirroring EventSheetTriggerResolver's signal-backed table.
const CORE_SIGNAL_TRIGGERS: Dictionary = {
	"body_entered": "OnBodyEntered",
	"area_entered": "OnAreaEntered",
	"body_exited": "OnBodyExited",
	"area_exited": "OnAreaExited",
	"timeout": "OnTimeout",
	"animation_finished": "OnAnimationFinished",
	# The sprite's own "I just moved to another frame". The clip-and-frame question stays a
	# condition inside the handler, so a lifted row and a picked one hold the same two resources.
	"frame_changed": "OnAnimationFrame",
	"tree_entered": "OnTreeEntered",
	"tree_exiting": "OnTreeExiting",
	"tree_exited": "OnTreeExited",
	"renamed": "OnRenamed",
	"child_entered_tree": "OnChildEnteredTree",
	"child_exiting_tree": "OnChildExitingTree",
	# The scene side's three. Keyed on the bare signal like every other entry here, and safe for
	# the same reason: a project with a `spawned` signal of its own reads as "On spawned" either way -
	# through this table, or through the `signal:<name>` fallback - so the words a reader gets are the
	# same, and the connect line re-emits from the author's own spelling regardless.
	"spawned": "OnSpawned",
	"despawned": "OnDespawned",
	"synchronized": "OnSynchronized"
}

## Two editor signals that only mean what the Editor object says they mean when they came off
## the editor's OWN objects. Keyed by the connect line's source FIRST and the signal second on
## purpose: `settings_changed` is a name any project could give its own object, and a table keyed on
## the bare signal would relabel every such handler in every game as "On preferences changed".
const EDITOR_SOURCE_SIGNAL_TRIGGERS: Dictionary = {
	"EditorInterface.get_resource_filesystem()": {"filesystem_changed": "OnProjectFilesChanged"},
	"EditorInterface.get_editor_settings()": {"settings_changed": "OnPreferencesChanged"}
}

## The signals a project connects on the WINDOW ITSELF, keyed by the source for the same reason the
## editor ones are: `close_requested` is a name any dialog in any project has, and a table keyed on
## the bare signal would relabel every one of them. Off `get_window()` the two mean exactly what the
## sheet's own two triggers mean, so a hand-written `get_window().files_dropped.connect(...)` opens
## as the drop event rather than as a handler nobody can see the caller of.
const WINDOW_SOURCE_SIGNAL_TRIGGERS: Dictionary = {
	"get_window()": {"files_dropped": "OnFilesDropped", "close_requested": "OnCloseRequested"}
}

## The scene tree itself, as a connect line spells it.
const TREE_CONNECT_SOURCE: String = "get_tree()"

## The two tree signals this reading has words for, keyed by the HANDLER NAME rather than by the
## signal. `node_removed` is wired by two different rows - the crowd trigger, which asks two further
## questions in its gate, and On Node Leaves Group, which asks one - so the signal alone cannot say
## which reading a handler is, and the function's own name can. Every other `get_tree()` connect is
## refused outright (see _parse_connect_line) and keeps reading exactly as it did before.
const TREE_HANDLER_TRIGGERS: Dictionary = {
	"_on_node_joined_group": {"signal": "node_added", "trigger": "OnNodeJoinsGroup"},
	"_on_node_left_group": {"signal": "node_removed", "trigger": "OnNodeLeavesGroup"}
}

## The two rows whose signal alone cannot say which reading a handler is, keyed by the END of the
## handler name for the same reason TREE_HANDLER_TRIGGERS is keyed by the whole of one. `tree_exiting`
## is wired by two rows - On Tree Exiting, which is the bare lifecycle question, and On Retired, which
## is the retirement sentence - and `spawn_skipped` is a signal the SHEET declares, so a table keyed
## on the bare signal would hand every project's own `spawn_skipped` handler the same words. The
## handler's own ending says which, because the resolver writes it: `_on_retired` off self,
## `_on_<node>_retired` off another node, and the same pair for a skipped spawn. Unlike the tree
## table, the source is left exactly as it was read - both signals are raised by the node the connect
## line names, so there is nothing global to move it to.
const OWN_SIGNAL_HANDLER_TRIGGERS: Dictionary = {
	"_retired": {"signal": "tree_exiting", "trigger": "OnRetired"},
	"_spawn_skipped": {"signal": "spawn_skipped", "trigger": "OnSpawnSkipped"},
	# A Test sheet's own start signal, which the compiler declares and the runner raises: the handler
	# the trigger writes is `_on_test_started`, so a test sheet reads back as On Test Start.
	"_test_started": {"signal": "test_started", "trigger": "OnTestStart"}
}


## The answers a row calls BY NAME, by the exact header each compiles to: the two endings of an Ask,
## and the three an unpack raises as it walks an archive. Plain functions rather than signal handlers
## - the emitted line calls them - so they lift from the header alone, the way a lifecycle callback
## does. Claimed only when the file did NOT also wire that name to a signal: a project that connected
## its own `_on_file_chosen` somewhere owns the name, and its connect line has to keep the handler it
## points at or the line would vanish from the file.
const ASK_ANSWER_TRIGGERS: Dictionary = {
	"func _on_file_chosen(path: String) -> void:": "OnFileChosen",
	"func _on_ask_cancelled() -> void:": "OnAskCancelled",
	"func _on_unpack_progress(entries: int, bytes: int, total: int) -> void:": "OnUnpackProgress",
	"func _on_unpack_refused(entry: String, reason: String) -> void:": "OnUnpackRefused",
	"func _on_unpack_finished(entries: int, bytes: int, skipped: int) -> void:": "OnUnpackFinished"
}


## The trigger a handler name and a signal say together, or "" when the pair says nothing. A handler
## has to be one the resolver could have written - it opens on `_on` - and end on the word the row is
## named for, which is what keeps a project's own `_retired` helper out of it.
static func _own_signal_trigger(handler: String, signal_name: String) -> String:
	if not handler.begins_with("_on"):
		return ""
	for ending: String in OWN_SIGNAL_HANDLER_TRIGGERS:
		var entry: Dictionary = OWN_SIGNAL_HANDLER_TRIGGERS[ending] as Dictionary
		if handler.ends_with(ending) and str(entry.get("signal", "")) == signal_name:
			return str(entry.get("trigger", ""))
	return ""


## One `<something>.<signal>.connect(<handler>)` / `<something>.connect("<signal>", <handler>)` line
## -> {handler, signal, source, line}, or {} when the line is not a connect. Covers the shape
## _emit_grouped_trigger_functions writes AND the shapes people type by hand (`$Node`, `%Unique`,
## a member variable, the string-name overload). The verbatim `line` rides along so emission can
## reproduce the author's own spelling instead of the canonical one - the byte-verify is absolute,
## and rewriting a hand-written `$Hurtbox` connect as `get_node("Hurtbox")` would fail it.
static func _parse_connect_line(line: String) -> Dictionary:
	# The two editor objects a tool connects to, and the window a game connects to, are call chains
	# rather than identifiers, so each is spelled out instead of allowed as a general `x.y()`
	# alternative - widening the pattern to any call chain would start claiming connect lines in
	# every project that this reading has no words for.
	var source_pattern: String = "(?:(EditorInterface\\.get_resource_filesystem\\(\\)|EditorInterface\\.get_editor_settings\\(\\)|get_window\\(\\)|get_tree\\(\\)|get_node\\(\"[^\"]+\"\\)|\\$\"[^\"]+\"|%\"[^\"]+\"|\\$[A-Za-z0-9_/]+|%[A-Za-z0-9_]+|[A-Za-z_][A-Za-z0-9_]*)\\.)?"
	# The optional trailing CONNECT_* flags. Godot's own one-shot spelling is a second argument, and
	# a handler wired with it is still exactly this shape - refusing the line only stranded the whole
	# handler as a code block. The line rides along VERBATIM as before, so emission reproduces the
	# flags without the compiler ever having to understand them.
	var flags_pattern: String = "(?:, *((?:Object\\.)?CONNECT_[A-Z_]+(?: *\\| *(?:Object\\.)?CONNECT_[A-Z_]+)*))?"
	# The optional `.bind(…)` between the handler's name and the closing bracket. Godot's way of
	# handing a handler something the SIGNAL does not carry - which button of five was pressed, which
	# door this timer belongs to - and it is spelled onto the connect rather than onto the handler, so
	# a parser that stopped at the handler's name refused the whole line and stranded the handler as a
	# helper function nobody could see the caller of. The bound values ride along as text: they are
	# read for the chips beside the trigger row and are otherwise never taken apart, because the line
	# itself is what gets written back (see __source_connect_line).
	#
	# One level of brackets inside, which is what `.bind(Vector2(0, 1))` needs and as far as a pattern
	# can count. A bind whose arguments nest deeper is not claimed, and its handler stays the helper it
	# reads as today.
	var bind_pattern: String = "(?:\\.bind\\(([^()]*(?:\\([^()]*\\)[^()]*)*)\\))?"
	var member_regex: RegEx = RegEx.create_from_string("^\\t+" + source_pattern + "([A-Za-z_][A-Za-z0-9_]*)\\.connect\\(([A-Za-z_][A-Za-z0-9_]*)" + bind_pattern + flags_pattern + "\\)$")
	var string_regex: RegEx = RegEx.create_from_string("^\\t+" + source_pattern + "connect\\(\"([A-Za-z_][A-Za-z0-9_]*)\", *([A-Za-z_][A-Za-z0-9_]*)" + bind_pattern + flags_pattern + "\\)$")
	var line_match: RegExMatch = member_regex.search(line)
	if line_match == null:
		line_match = string_regex.search(line)
	if line_match == null:
		return {}
	var source: String = line_match.get_string(1)
	# A connect on the SCENE TREE is claimed only for the two handlers this reading has words for.
	# `get_tree()` carries a dozen signals a project may wire for reasons the sheet cannot say - the
	# crowd trigger's own node_removed handler among them - and a parser that claimed all of them
	# would pull every such handler into a reading that then failed the byte-verify and reverted the
	# whole file to code. Narrow here rather than in the pattern, because only the handler's NAME
	# separates the two readings of one signal.
	if source == TREE_CONNECT_SOURCE and not TREE_HANDLER_TRIGGERS.has(line_match.get_string(3)):
		return {}
	# A unique name keeps its mark, so a row picked on the same node is the same trigger.
	if source.begins_with("get_node("):
		source = source.trim_prefix("get_node(\"").trim_suffix("\")")
	elif source.begins_with("%"):
		source = "%" + source.substr(1).trim_prefix("\"").trim_suffix("\"")
	else:
		source = source.trim_prefix("$").trim_prefix("\"").trim_suffix("\"")
	return {
		"handler": line_match.get_string(3),
		"signal": line_match.get_string(2),
		"source": source,
		"bound": line_match.get_string(4),
		"flags": line_match.get_string(5),
		"line": line,
	}


## The values a connect line BOUND to its handler, one per chip, or [] when it bound nothing.
## Read off the connect line the lift kept verbatim - the same place the one-shot flag is read from -
## so nothing new is stored on the row and nothing here can move a byte of what the file emits.
##
## Split at TOP-LEVEL commas only, because `bind(Vector2(0, 1), 2)` binds two values and not three.
static func bound_arguments(connect_line: String) -> PackedStringArray:
	var values: PackedStringArray = PackedStringArray()
	var parsed: Dictionary = _parse_connect_line(connect_line)
	var bound: String = str(parsed.get("bound", "")).strip_edges()
	if bound.is_empty():
		return values
	for piece: String in EventSheetBlockRegistry.split_params_top_level(bound):
		var value: String = piece.strip_edges()
		if not value.is_empty():
			values.append(value)
	return values


## The file the sheet under lift came from: the importer's hint when it set one, else whatever the
## sheet already knows. "" for an in-memory import, which simply gets no scene-connection reading.
static func _scene_source_path_of(sheet: EventSheetResource) -> String:
	if not scene_source_path.is_empty():
		return scene_source_path
	return sheet.external_source_path if sheet != null else ""


## Parses `_ready`'s leading connect lines into {handler_name: {signal, source, line}}.
## Shapes (what _emit_grouped_trigger_functions emits, plus the hand-written spellings):
##   	body_entered.connect(_on_body_entered)
##   	get_node("Platform").landed.connect(_on_platform_landed)
##   	$Hurtbox.body_entered.connect(_on_hurtbox_body_entered)
static func _parse_connections(ready_lines: PackedStringArray) -> Dictionary:
	var connections: Dictionary = {}
	for index in range(1, ready_lines.size()):
		var parsed: Dictionary = _parse_connect_line(ready_lines[index])
		if parsed.is_empty():
			break  # connects are emitted first; the rest is OnReady body
		connections[str(parsed["handler"])] = parsed
	return connections


## Every connect line ANYWHERE in the imported file, as handler_name -> {signal, source, line}. The
## trailing-run map above only reads the connects at the top of a `_ready` in the tail; a
## hand-written script puts `_ready` first and often mixes connects with other setup, so the
## mid-file anchor pass reads this wider map instead. Position-blind on purpose: the byte-verify is
## what decides whether a handler actually lifts.
static func _parse_all_connections(sheet: EventSheetResource) -> Dictionary:
	# The wiring a project did in the Godot editor lives in the .tscn, not here. Those handlers
	# are read FIRST so a connect actually written in the file still wins: the code is the closer
	# authority on its own bytes, and only a code connect has a line to re-emit.
	var connections: Dictionary = _scene_connections_of(sheet)
	var published: Dictionary = _published_verb_names(sheet)
	for entry: Variant in sheet.events:
		var raw_row: RawCodeRow = entry as RawCodeRow
		if raw_row == null or not raw_row.code.contains(".connect("):
			continue
		for line: String in raw_row.code.split("\n"):
			var parsed: Dictionary = _parse_connect_line(line)
			if parsed.is_empty():
				continue
			# A function the file PUBLISHES AS A VERB is not a signal handler, whatever is wired to
			# it. The two readings are not equal and the choice is not close: "On pressed" says when
			# one wiring of it runs, and the verb says what it IS, everywhere in the project, with its
			# own name, parameters and description. A pack wires the same verb to a button per action
			# in a loop - so reading it as a handler would take a published row away and put a trigger
			# in its place that could only ever describe one of those wirings.
			if published.has(str(parsed["handler"])):
				continue
			connections[str(parsed["handler"])] = parsed
	return connections


## The handlers the project's scenes wire to the sheet's script. A behaviour on a child node may have one of
## its published verbs wired to a button: it stays the verb, as one wired in code does.
static func _scene_connections_of(sheet: EventSheetResource) -> Dictionary:
	var connections: Dictionary = EventSheetSceneConnections.for_script(_scene_source_path_of(sheet)).duplicate(true)
	var published: Dictionary = {}
	for handler: String in connections.keys():
		if not bool((connections[handler] as Dictionary).get("child", false)):
			continue
		if published.is_empty():
			published = _published_verb_names(sheet)
		if published.has(handler):
			connections.erase(handler)
	return connections


## The functions this file publishes as VERBS, as a set of names. A verb is a function carrying an
## `## @ace_*` annotation block, which is the same thing the ACE Studio writes and the same thing the
## analyzer reads off disk - so a pack's own rows and this question can never disagree about which
## functions are vocabulary.
## The rows are JOINED before they are read, because by this point in the lift an annotation block
## and the function it belongs to are often two rows rather than one - the trailing-run pass peels a
## `## @ace_*` header off the function under it so the two can be lifted separately. Read per row,
## the block would name no function and the function would carry no block, and every verb in every
## pack would answer "no" to this question.
static func _published_verb_names(sheet: EventSheetResource) -> Dictionary:
	var names: Dictionary = {}
	if sheet == null:
		return names
	var joined: PackedStringArray = PackedStringArray()
	for entry: Variant in sheet.events:
		var raw_row: RawCodeRow = entry as RawCodeRow
		if raw_row != null:
			joined.append(raw_row.code)
	var text: String = "\n".join(joined)
	if not text.contains("## @ace_"):
		return names
	for hit: RegExMatch in _annotated_function_regex().search_all(text):
		names[hit.get_string(1)] = true
	return names


## An `## @ace_*` line, whatever else sits between it and the `func` it belongs to (more annotations,
## a plain `##` doc, an `@rpc`), and then that function's name. Compiled once for the session.
static func _annotated_function_regex() -> RegEx:
	if _annotated_function_matcher == null:
		_annotated_function_matcher = RegEx.create_from_string(
			"(?m)^## @ace_[^\\n]*\\n(?:^(?:##|@)[^\\n]*\\n)*^(?:static )?func ([A-Za-z_][A-Za-z0-9_]*)\\(")
	return _annotated_function_matcher


## The EventRows a mid-file lifecycle/signal handler lifts to, or [] when it must stay raw. The
## gate: the compiler's in-place re-emission of those events has to reproduce this row's bytes
## exactly, so anchoring can never change a file.
static func _anchor_handler_events(mid_row: RawCodeRow, connections: Dictionary, tool_sheet: bool = false) -> Array:
	var handler_events: Array = _anchored_handler_try(mid_row, connections, tool_sheet)
	if handler_events.is_empty() and _comment_rows_ride:
		# Read again with the comments left in the events, the way they always were.
		_comment_rows_ride = false
		handler_events = _anchored_handler_try(mid_row, connections, tool_sheet)
		_comment_rows_ride = true
	return handler_events


## One read of a handler for _anchor_handler_events: its events (comment rows among them), or [] when
## they do not write the handler back byte for byte.
static func _anchored_handler_try(mid_row: RawCodeRow, connections: Dictionary, tool_sheet: bool) -> Array:
	# A handler whose events sit in groups the file declares is read WITH the groups: the `# @group:` line
	# above an event tags it, and the bytes are judged with the tags, the groups' guards and all. Read
	# without them (the tags left as notes of the body) when that does not write the handler back.
	if not _declared_groups.is_empty() and mid_row.code.contains("# @group:"):
		var grouped: Array = _anchored_handler_read(mid_row, connections, tool_sheet, false)
		if not grouped.is_empty():
			return grouped
	return _anchored_handler_read(mid_row, connections, tool_sheet, true)


## A handler read as its events, with the clock line of every Every X Seconds row folded into the row so the
## rows the clocks sit between are neighbours (a group of them is one group).
static func _lift_handler(function_lines: PackedStringArray, connections: Dictionary) -> Dictionary:
	_fence_body_lift = _handler_fences_ride and _handler_fences_read_as_rows(function_lines)
	var lifted: Dictionary = _lift_function(function_lines, connections, true)
	# Half a pair read as a row would be half a region: the handler is read again with both left as text.
	if _fence_body_lift and EventSheetRegionFacts.pairing(lifted.get("events", [])).values().slice(1) != [[], []]:
		_fence_body_lift = false
		lifted = _lift_function(function_lines, connections, true)
	_fence_body_lift = false
	if bool(lifted.get("ok", false)):
		(load(EVERY_CLOCK_LIFT_PATH) as GDScript).call("fold_list", lifted.get("events", []))
	return lifted


static func _anchored_handler_read(mid_row: RawCodeRow, connections: Dictionary, tool_sheet: bool, tags_are_notes: bool) -> Array:
	_group_tags_stay_notes = tags_are_notes
	var handler_lift: Dictionary = _lift_handler(mid_row.code.split("\n"), connections)
	_group_tags_stay_notes = false
	if not bool(handler_lift.get("ok", false)):
		return []
	var handler_events: Array = handler_lift.get("events", [])
	var has_event: bool = false
	for handler_event: Variant in handler_events:
		if not (handler_event is EventRow or handler_event is CommentRow or EventSheetRegionFacts.is_fence(handler_event)):
			return []
		has_event = has_event or handler_event is EventRow
	if not has_event:
		return []
	var slugs: Dictionary = {}
	for handler_event: Variant in handler_events:
		if handler_event is EventRow and (handler_event as EventRow).has_meta("__group_slug"):
			slugs[handler_event] = str((handler_event as EventRow).get_meta("__group_slug"))
	if EventSheetCompiler.emit_anchored_trigger_text(handler_events, _group_guards_for(handler_events), tool_sheet, slugs) != mid_row.code:
		return []
	return handler_events


## One trigger function → {ok: bool, events: Array}. Recognizes lifecycle headers and -
## via the `_ready` connection map - signal handlers, which lift to signal-trigger events
## (Core signals reverse to their trigger ids; others become "signal:<name>" triggers with
## the handler's argument signature baked as trigger_args and the connect's source node as
## trigger_source_path). `_ready`'s connect lines are skipped: emission regenerates them.
## True when a header names a lifecycle handler in ANY spelling - the canonical typed table
## entry, or the loose beginner form (`func _physics_process(delta):` - untyped param, no return
## arrow). Both dispatch to the event lift; the loose form carries its source header as meta so
## emission reproduces it exactly.
static func _is_lifecycle_header(header: String) -> bool:
	# The two Ask answers stand with the lifecycle callbacks here for the same reason they do in
	# _lift_function: nothing connects them, the emitted Ask line calls them by name, so the header
	# is the only thing that says what they are.
	# A head whose unread parameters are underscored (`func _process(_delta: float)`) names the same
	# callback; which ones the body reads is _lift_function's question, asked with the body in hand.
	var bare: String = UnusedParams.strip_underscores(header)
	return _lifecycle_has(header) or ASK_ANSWER_TRIGGERS.has(header) \
		or _lifecycle_has(bare) or ASK_ANSWER_TRIGGERS.has(bare) \
		or header == NOTIFICATION_HEADER or _loose_lifecycle_match(header) != null


## Whether a header is in the lifecycle table, counting the Inspector look's three functions when the file
## being lifted is one.
static func _lifecycle_has(header: String) -> bool:
	return LIFECYCLE_TRIGGERS.has(header) or (_lift_host_class == LOOK_HOST_CLASS and LOOK_LIFECYCLE_TRIGGERS.has(header))


static func _lifecycle_trigger(header: String) -> String:
	return str(LIFECYCLE_TRIGGERS[header]) if LIFECYCLE_TRIGGERS.has(header) else str(LOOK_LIFECYCLE_TRIGGERS[header])


static func _loose_lifecycle_match(header: String) -> RegExMatch:
	var loose_regex: RegEx = RegEx.create_from_string("^func (_ready|_process|_physics_process|_input|_unhandled_input|_unhandled_key_input|_input_event|_gui_input)\\((.*)\\)(?: -> void)?:$")
	return loose_regex.search(header)


## True when an `_enter_tree` body is EXACTLY the host-binding boilerplate a host-targeting behaviour
## pack ships (`host = get_parent() as <Class>` plus the null warning). The compiler emits that block
## from the sheet's host metadata, never from an event, so it must stay a raw row: lifting it would
## emit the same function twice. The match is strict on all four lines, so a hand-modified
## `_enter_tree` - the case this rule is actually about - lifts to its trigger as normal.
static func _is_host_binding_body(function_lines: PackedStringArray) -> bool:
	var lines: PackedStringArray = function_lines.duplicate()
	while lines.size() > 0 and lines[lines.size() - 1].strip_edges().is_empty():
		lines.remove_at(lines.size() - 1)
	if lines.size() != 4 or lines[0] != "func _enter_tree() -> void:":
		return false
	var bind: RegEx = RegEx.create_from_string("^\\thost = (?:acts_on if acts_on != null else )?get_parent\\(\\) as [A-Za-z_][A-Za-z0-9_]*$")
	if bind == null or bind.search(lines[1]) == null:
		return false
	if lines[2] != "\tif host == null:":
		return false
	return lines[3].begins_with("\t\tpush_warning(\"") and lines[3].rstrip(" ").ends_with(".\")")


## `_notification(what)` whose whole body is a `match what:` over NOTIFICATION_* constants: one
## trigger event per case, id "OnNotification:<CONSTANT>". The engine calls the ONE handler for every
## notification, so the cases - not a function each - are what the sheet's events map onto, and the
## compiler re-emits exactly this shape back from those ids. The `if what == ...` spelling is handed
## to _lift_notification_chain below; anything else in the body (a statement beside the match, a
## case that is not a NOTIFICATION_ constant, or a case needing more than one event row) fails the
## lift and the function stays a code block.
static func _lift_notification_function(function_lines: PackedStringArray) -> Dictionary:
	if function_lines.size() >= 3 and function_lines[1].begins_with("\tif what == "):
		return _lift_notification_chain(function_lines)
	if function_lines.size() < 3 or function_lines[1] != "\tmatch what:":
		return {"ok": false}
	var case_regex: RegEx = RegEx.create_from_string("^\\t\\t(NOTIFICATION_[A-Z0-9_]+):$")
	if case_regex == null:
		return {"ok": false}
	var reverse_entries: Array = _build_reverse_entries()
	var events: Array = []
	var index: int = 2
	while index < function_lines.size():
		var case_match: RegExMatch = case_regex.search(function_lines[index])
		if case_match == null:
			return {"ok": false}
		var trigger_id: String = "OnNotification:%s" % case_match.get_string(1)
		var parsed: Dictionary = _parse_body(function_lines, index + 1, 3, trigger_id, "Core", "", "", reverse_entries, false, false, trigger_id)
		if not bool(parsed.get("ok", false)):
			return {"ok": false}
		var case_rows: Array = parsed.get("rows", [])
		# One case is one event. A case whose body needs several top-level rows has no single event to
		# hang the trigger on, so the handler stays code rather than lifting a shape the emitter - which
		# writes exactly one event per case - could not put back byte-for-byte.
		if case_rows.size() != 1 or not (case_rows[0] is EventRow):
			return {"ok": false}
		var next_index: int = int(parsed.get("next", index + 1))
		if next_index <= index:
			return {"ok": false}
		events.append(case_rows[0])
		index = next_index
	if events.is_empty():
		return {"ok": false}
	return {"ok": true, "events": events}


## The other way the same handler is written - the way the engine's own docs write it:
##
##	func _notification(what: int) -> void:
##		if what == NOTIFICATION_RESIZED:
##			…
##		elif what == NOTIFICATION_MOUSE_EXIT:
##			…
##
## Each arm is its notification's trigger, exactly as a `match` case is, and may hold several rows
## (a branch inside an arm is a row of its own). Every event carries the number of the arm it came
## from in EventSheetCompiler.NOTIFICATION_CHAIN_META, which is what tells emission to write this chain back rather than
## a `match`. An arm that tests anything besides `what` (`elif what == X and is_inside_tree():`) keeps
## the whole handler a code block, and the per-function byte gate decides the rest.
static func _lift_notification_chain(function_lines: PackedStringArray) -> Dictionary:
	var arm_regex: RegEx = RegEx.create_from_string("^\\t(if|elif) what == (NOTIFICATION_[A-Z0-9_]+):$")
	var reverse_entries: Array = _build_reverse_entries()
	var events: Array = []
	var index: int = 1
	var arm_number: int = 0
	while index < function_lines.size():
		var arm: RegExMatch = arm_regex.search(function_lines[index])
		if arm == null or (arm.get_string(1) == "if") != (arm_number == 0):
			return {"ok": false}
		# The translation arm is what On Language Changed itself compiles to, gate and all, and it
		# keeps the path that row already has rather than becoming a second spelling of it.
		if arm.get_string(2) == "NOTIFICATION_TRANSLATION_CHANGED":
			return {"ok": false}
		var trigger_id: String = "OnNotification:%s" % arm.get_string(2)
		var parsed: Dictionary = _parse_body(function_lines, index + 1, 2, trigger_id, "Core", "", "",
			reverse_entries, true, false, trigger_id)
		var next_index: int = int(parsed.get("next", index + 1))
		var arm_rows: Array = parsed.get("rows", [])
		if not bool(parsed.get("ok", false)) or arm_rows.is_empty() or next_index <= index:
			return {"ok": false}
		for arm_row: Variant in arm_rows:
			if not (arm_row is EventRow):
				return {"ok": false}
			(arm_row as EventRow).set_meta(EventSheetCompiler.NOTIFICATION_CHAIN_META, arm_number)
		events.append_array(arm_rows)
		arm_number += 1
		index = next_index
	return {"ok": true, "events": events}


## The one `_notification` header the two notification lifts (a `match`, an `if`/`elif` chain) read.
## Any other spelling stays a code block, and the chain lift refuses the
## `if what == NOTIFICATION_TRANSLATION_CHANGED:` arm, which keeps the language-changed trigger on
## the path it already had.
const NOTIFICATION_HEADER: String = "func _notification(what: int) -> void:"


## `own_ready` is false when the `_ready` header is only borrowed to read another function's body: its
## leading connects are then read where they sit, since that body is not `_ready` and has none to keep.
static func _lift_function(function_lines: PackedStringArray, connections: Dictionary = {}, lenient_ifs: bool = false,
		own_ready: bool = true) -> Dictionary:
	if function_lines.is_empty():
		return {"ok": false}
	if function_lines[0] == NOTIFICATION_HEADER:
		return _lift_notification_function(function_lines)
	var trigger_id: String = ""
	var trigger_provider: String = "Core"
	var trigger_args: String = ""
	var trigger_source: String = ""
	# The name of the function a signal handler is, read off its header.
	var handler_name: String = ""
	# The connect line VERBATIM, so emission reproduces the author's own spelling of it.
	var connect_line: String = ""
	# The group a FILTERED touch handler guards on, and the guard exactly as it was written. Both
	# ride onto every event of the handler below: the group is what the row shows in its With
	# field, the lines are what emission writes back, so the file returns byte-for-byte.
	var filter_group: String = ""
	var filter_guard: PackedStringArray = PackedStringArray()
	# True when the wiring lives in the .tscn instead. There is no connect line to reproduce and
	# none may be invented: the script's bytes must come back exactly as they went in.
	var scene_connected: bool = false
	# The emitting node's class as the scene declares it, so the row can draw its picture.
	var source_class: String = ""
	# The events `_ready`'s leading connect-LAMBDAS lifted to. They are siblings of whatever the
	# rest of `_ready` becomes, not part of it: each is its own trigger.
	var lambda_rows: Array = []
	var index: int = 1
	# A lifecycle header the canonical table missed but that still NAMES a lifecycle function is
	# beginner spelling (`func _physics_process(delta):` - untyped param, no return arrow). It
	# lifts to the same trigger with the source header carried as meta, so emission reproduces
	# the exact spelling and the byte gate holds on files no style guide ever touched.
	var source_header: String = ""
	# The head as the trigger names its parameters: an `_name` the body never reads is `name` here, and
	# the compiler underscores it again on the way out. `head_spelled` is false when the file left an
	# unread parameter WITHOUT the underscore - the author's own spelling, which is then kept verbatim.
	var spelling: Dictionary = UnusedParams.normalize(function_lines[0], function_lines.slice(1))
	var head: String = str(spelling.get("header", function_lines[0]))
	var head_spelled: bool = bool(spelling.get("follows", true))
	var loose_lifecycle: RegExMatch = null
	if not _lifecycle_has(head):
		loose_lifecycle = _loose_lifecycle_match(head)
	# An Ask row's answer is a named function nothing connects, so it lifts from its header - unless
	# this file wired the same name to a signal, in which case that connect line owns the handler.
	var ask_answer: String = ""
	if ASK_ANSWER_TRIGGERS.has(head):
		var answered: String = head.trim_prefix("func ").split("(")[0]
		if not connections.has(answered):
			ask_answer = str(ASK_ANSWER_TRIGGERS[head])
	if _lifecycle_has(head) or loose_lifecycle != null or not ask_answer.is_empty():
		if not ask_answer.is_empty():
			trigger_id = ask_answer
		elif loose_lifecycle != null:
			var loose_map: Dictionary = {
				"_ready": "OnReady", "_process": "OnProcess", "_physics_process": "OnPhysicsProcess",
				"_input": "OnInput", "_unhandled_input": "OnUnhandledInput",
				"_unhandled_key_input": "OnUnhandledKeyInput", "_input_event": "OnInputEvent",
				"_gui_input": "OnControlInput",
			}
			trigger_id = str(loose_map[loose_lifecycle.get_string(1)])
			source_header = head
		else:
			trigger_id = _lifecycle_trigger(head)
		# The canonical head with an unread parameter left plain is kept as the file wrote it: the
		# compiler would underscore it, and the round trip gives back what it was handed.
		if source_header.is_empty() and not head_spelled:
			source_header = function_lines[0]
		if trigger_id == "OnEnterTree" and _is_host_binding_body(function_lines):
			# The host-binding `_enter_tree` a host-targeting behaviour pack ships. The compiler
			# regenerates it from the sheet's host metadata, so lifting it to a trigger event would
			# emit the function a second time and fail the byte-verify - reverting the WHOLE file to
			# code blocks. Left raw, it draws no row: the `host` variable row already names the host.
			return {"ok": false}
		# On an EditorPlugin the same two callbacks are the plugin being switched on and off.
		if _lift_host_class == "EditorPlugin" and PLUGIN_LIFECYCLE_TRIGGERS.has(trigger_id):
			trigger_id = str(PLUGIN_LIFECYCLE_TRIGGERS[trigger_id])
		if own_ready and function_lines[0].begins_with("func _ready()"):
			# Skip the connect lines the map above CLAIMED; what remains is the OnReady body. Only
			# claimed lines are skipped: a connect the map could not read would otherwise vanish from
			# the file (emission regenerates only what a lifted trigger asked for), and the whole file
			# would revert on the byte-verify rather than lift with that line kept as a statement.
			# A connect whose handler is a LAMBDA has no named function to find, so it is read here
			# instead: the body becomes the event's rows and the wrapper is kept verbatim. Only in
			# this leading run, because emission writes every connection at the top of `_ready` - a
			# lambda from the middle of it would come back somewhere it never was.
			while index < function_lines.size():
				if _is_known_connect_line(function_lines[index], connections):
					index += 1
					continue
				var lambda_lift: Dictionary = _lift_connect_lambda(function_lines, index, lenient_ifs)
				if not bool(lambda_lift.get("ok", false)):
					break
				lambda_rows.append_array(lambda_lift.get("events", []) as Array)
				index = int(lambda_lift.get("next", index))
			if index >= function_lines.size():
				return {"ok": true, "events": lambda_rows}  # connects-only _ready
	else:
		var header_regex: RegEx = RegEx.new()
		header_regex.compile("^func ([A-Za-z_][A-Za-z0-9_]*)\\((.*)\\) -> void:$")
		var header_match: RegExMatch = header_regex.search(head)
		if header_match == null or not connections.has(header_match.get_string(1)):
			return {"ok": false}
		var connection: Dictionary = connections[header_match.get_string(1)]
		handler_name = header_match.get_string(1)
		var signal_name: String = str(connection.get("signal", ""))
		trigger_source = str(connection.get("source", ""))
		connect_line = str(connection.get("line", ""))
		scene_connected = bool(connection.get("scene", false))
		source_class = str(connection.get("source_class", ""))
		# A hand-written handler types the payload the way its scene needs it (`body: Node2D` where
		# the canonical Core trigger says `body: Node`), so the source header rides along and
		# emission reproduces it - otherwise the re-typed argument fails the byte-verify.
		source_header = head
		# The handler's own parameter list, kept for EVERY signal trigger (not just custom ones):
		# it is the payload the editor draws as chips beside the trigger row. The resolver only
		# consults it for a `signal:` id, so recording it on a Core trigger changes no emission.
		trigger_args = header_match.get_string(2)
		var editor_signals: Dictionary = EDITOR_SOURCE_SIGNAL_TRIGGERS.get(trigger_source, {}) as Dictionary
		if editor_signals.has(signal_name):
			# An editor signal off an editor object. The source is the editor itself rather than a
			# node in the scene, so it is cleared here: the resolver knows where to reconnect it, and a
			# leftover path would have emission reach for get_node("EditorInterface…").
			trigger_id = str(editor_signals[signal_name])
			trigger_source = ""
		elif (WINDOW_SOURCE_SIGNAL_TRIGGERS.get(trigger_source, {}) as Dictionary).has(signal_name):
			# A signal off the window itself - the drop, and the close request. The source moves to
			# the global "@window" token the resolver knows how to write back, exactly as an editor
			# signal's does: `get_window()` is a call, not a node path, so a leftover source would
			# have emission reach for get_node("get_window()").
			trigger_id = str((WINDOW_SOURCE_SIGNAL_TRIGGERS[trigger_source] as Dictionary)[signal_name])
			trigger_source = ""
		elif trigger_source == TREE_CONNECT_SOURCE \
				and str((TREE_HANDLER_TRIGGERS.get(header_match.get_string(1), {}) as Dictionary).get("signal", "")) == signal_name:
			# A group arrival, off the scene tree itself. The source moves to the global "@tree" token
			# the resolver knows how to write back, exactly as an editor or window signal's does -
			# `get_tree()` is a call, not a node path, so a leftover source would have emission reach
			# for get_node("get_tree()"). The group the event filters on is NOT read here: it is the
			# ordinary Is In Group condition at the top of the body, and the reverse index lifts it as
			# the row it is, which is what makes the filter editable rather than baked into a trigger.
			trigger_id = str((TREE_HANDLER_TRIGGERS[header_match.get_string(1)] as Dictionary).get("trigger", ""))
			trigger_source = ""
		elif trigger_source == EventForgeMultiplayerLift.CONNECT_SOURCE \
				and EventForgeMultiplayerLift.SIGNAL_TRIGGERS.has(signal_name):
			# MultiplayerAPI's own signals, off the `multiplayer` object the connect line names.
			# The source moves to the global "@multiplayer" token the resolver knows how to write
			# back, exactly as an editor signal's does - `multiplayer` is a property, not a node, so
			# a leftover path would have emission reach for get_node("multiplayer").
			trigger_id = str(EventForgeMultiplayerLift.SIGNAL_TRIGGERS[signal_name])
			trigger_source = EventSheetTriggerResolver.MULTIPLAYER_SOURCE
		elif _own_signal_trigger(header_match.get_string(1), signal_name) != "":
			# A retirement, or a spawn that found no room. Both are ordinary connects on the node the
			# line names, so nothing is moved: only the trigger id changes, from the reading the bare
			# signal would have given to the one the handler's own name says it is.
			trigger_id = _own_signal_trigger(header_match.get_string(1), signal_name)
		elif CORE_SIGNAL_TRIGGERS.has(signal_name):
			trigger_id = str(CORE_SIGNAL_TRIGGERS[signal_name])
		else:
			trigger_id = "signal:%s" % signal_name
			trigger_provider = ""
			trigger_args = header_match.get_string(2)
	# A retirement handler opens with the guard that makes `tree_exiting` mean a retirement, so that
	# line is read here rather than left to be a row of its own: it is the trigger, not something the
	# sheet said. Recorded EVEN WHEN THERE IS NONE (an empty list), because a hand-written handler
	# that came in bare has to go back out bare - the byte-verify is absolute, and a canonical guard
	# written into somebody's file would revert the whole of it to code blocks.
	var retire_guard: PackedStringArray = PackedStringArray()
	var read_a_retire_guard: bool = false
	if trigger_id == EventSheetTriggerResolver.RETIRE_TRIGGER_ID:
		read_a_retire_guard = true
		var retire_guard_next: int = EventSheetTriggerResolver.retire_guard_end(function_lines, index)
		for guard_index: int in range(index, retire_guard_next):
			retire_guard.append(function_lines[guard_index])
		index = retire_guard_next
	# A handler whose FIRST statement is a group early return is not a bare touch trigger with an
	# odd line at the top - it is the filtered one, and the guard IS the filter. Read here so the
	# row opens with its With field filled instead of stranding the line as something the sheet
	# has no words for. Only the exact early-return shape is claimed; an `if` that guards on more
	# than the group means more than this row can say, and is left to read as itself.
	if CollisionFilters.FILTERED_FOR_BARE.has(trigger_id):
		var guard: Dictionary = CollisionFilters.match_guard(function_lines, index)
		var subject: String = str(guard.get("subject", ""))
		if not subject.is_empty() and subject == CollisionFilters.first_argument_name(trigger_args):
			# Which of the two wordings this is comes from the class that raises the signal: a body
			# blocks what it hits and reads as a collision, an Area only notices and reads as an
			# overlap. An unknown class reads as the collision, which is the primary wording - and
			# either way the bytes are identical, so a mis-read side costs words and nothing else.
			var emitting_class: String = source_class
			if emitting_class.is_empty() and trigger_source.is_empty():
				emitting_class = _lift_host_class
			var filtered_id: String = CollisionFilters.filtered_trigger_for(trigger_id, emitting_class)
			if not filtered_id.is_empty():
				trigger_id = filtered_id
				filter_group = str(guard.get("group", ""))
				for guard_index: int in range(index, int(guard.get("next", index))):
					filter_guard.append(function_lines[guard_index])
				index = int(guard.get("next", index))
	var reverse_entries: Array = _build_reverse_entries()
	# The trigger id doubles as the lift SCOPE: an ACE reading this handler's own arguments is only in
	# the running here (see TRIGGER_SCOPED_ACES), and the scope rides every nested block with it.
	var parsed: Dictionary = _parse_body(function_lines, index, 1, trigger_id, trigger_provider, trigger_args, trigger_source, reverse_entries, lenient_ifs, false, trigger_id)
	if not bool(parsed.get("ok", false)) or int(parsed.get("next", 0)) < function_lines.size():
		return {"ok": false}  # dedented/blank content inside a function - not our shape
	var events: Array = parsed.get("rows", [])
	# A handler's region lines sit among its events as fence rows; what is stamped here goes on the events.
	var handler_rows: Array = events.filter(func(row: Variant) -> bool: return row is EventRow)
	for event: Variant in handler_rows:
		if _is_plain_collector(event as EventRow) and (event as EventRow).actions.is_empty() \
				and (event as EventRow).sub_events.is_empty():
			return {"ok": false}
	if trigger_id == "OnPhysicsProcess":
		_read_floor_edges_back(events)
	if read_a_retire_guard:
		# What the source spelled, kept on every event of the handler so the section emitter finds it
		# on whichever event leads the group - exactly as the group filter's own guard is kept.
		for event: Variant in handler_rows:
			(event as EventRow).set_meta(EventSheetTriggerResolver.SOURCE_RETIRE_GUARD_META, retire_guard)
	if not filter_group.is_empty():
		for event: Variant in handler_rows:
			(event as EventRow).trigger_params[CollisionFilters.GROUP_PARAM] = filter_group
			(event as EventRow).set_meta(CollisionFilters.SOURCE_GUARD_META, filter_guard)
	if not source_header.is_empty():
		# Every event of this handler carries the source spelling - the section emitter reads
		# it off whichever event leads the group, so top-of-sheet reordering cannot lose it.
		# A head the file already spelled the compiler's way is kept with its parameters named as
		# the trigger names them, and marked so the compiler spells it again against the body.
		var spelled_again: bool = head_spelled and source_header == head
		for event: Variant in handler_rows:
			(event as EventRow).set_meta("__source_trigger_header", source_header)
			if spelled_again:
				(event as EventRow).set_meta(EventSheetCompiler.UNUSED_PARAMS_SPELLED_META, true)
	if not handler_name.is_empty():
		# A file that already names the handler for its path alone (`_on_services_settings_setting_changed`) opens as
		# a handler placed that way, so writing it back reproduces the name; a numbered name is the default.
		for event: Variant in handler_rows:
			if event is EventRow and EventSheetTriggerResolver.spells_plain_name(event as EventRow, handler_name):
				(event as EventRow).readable_handler_name = true
	if not connect_line.is_empty():
		# The handler carries the exact connect line that wired it, so the regenerated ready
		# handler reproduces the author's spelling rather than the canonical get_node() one.
		for event: Variant in handler_rows:
			(event as EventRow).set_meta("__source_connect_line", connect_line)
	if scene_connected:
		# The .tscn already holds this wiring. Emission must add NOTHING: a generated
		# `<node>.<signal>.connect(<handler>)` would both duplicate the connection at runtime and
		# fail the byte-verify, reverting the whole file to code blocks.
		for event: Variant in handler_rows:
			(event as EventRow).set_meta("__scene_connected", true)
			if not source_class.is_empty():
				(event as EventRow).set_meta("__scene_source_class", source_class)
	if _comment_rows_ride:
		events = _comment_rows_out(events)
	return {"ok": true, "events": lambda_rows + events}


## True when `rows` holds a comment row of its own (one _comment_rows_out took out of the events).
static func _holds_comment_row(rows: Array) -> bool:
	for row: Variant in rows:
		if row is CommentRow:
			return true
	return false


## A handler's events with the comments written right above an event read back as the comment rows
## they are, standing above that event as a row of the sheet (the compiler writes a comment row
## exactly there: _flatten_trigger_rows). The walk reads them as the trailing comments of the
## statements before the event (or of a run that holds nothing but them), so they are taken off that
## run's end. Only the shapes the compiler writes are taken; anything else is left as it was read.
##
## A run of comments under a `# @group:` tag belongs to that group and takes the event below it into
## the group too (the compiler writes a grouped event's own comments under its tag); a run above the
## tag stays outside the group.
##
## A run at the HEAD of a no-condition event that follows another event of the handler (the lines after
## a blank line, above a plain statement) is that event's comment the same way: the walk reads the
## comment and the statements under it as one event, so the run is taken off its front and stands
## above it. The first lines of a handler stay the note on its first statement, a switched-off line
## stays a switched-off row, and a region fence stays a fence.
static func _comment_rows_out(events: Array) -> Array:
	# A note read between two blocks of a handler is a row of the handler (the compiler writes it with the
	# event below it, else included), not a note the file keeps in a slot of its own: in a slot of its own it
	# would come back at the top of the class.
	for held_note: Variant in events:
		if held_note is CommentRow:
			(held_note as CommentRow).written_in_place = false
	var out: Array = []
	for index: int in range(events.size()):
		var event: Variant = events[index]
		# A region opening between the two does not part a comment from the event it sits over.
		var after: int = index + 1
		while after < events.size() and EventSheetRegionFacts.is_opening_fence(events[after]):
			after += 1
		var next: Variant = events[after] if after < events.size() else null
		if index > 0:
			_head_comments_out(event, out)
		if not (event is EventRow) or not (next is EventRow) or not _is_plain_collector(event as EventRow) \
				or not (event as EventRow).sub_events.is_empty() or (next as EventRow).else_mode != EventRow.ElseMode.NONE:
			out.append(event)
			continue
		var collector: EventRow = event as EventRow
		var below: EventRow = next as EventRow
		var first_comment: int = collector.actions.size()
		while first_comment > 0 and collector.actions[first_comment - 1] is CommentRow:
			first_comment -= 1
		if first_comment == collector.actions.size():
			out.append(event)
			continue
		var run_slug: String = str(collector.get_meta("__group_slug", ""))
		var below_slug: String = str(below.get_meta("__group_slug", ""))
		var whole_run: bool = first_comment == 0
		var taken: bool = run_slug.is_empty() and (below_slug.is_empty() or whole_run)
		# Under the tag: the run is the whole collector, and the event below was read with no tag of
		# its own because the run took it.
		var under_tag: bool = whole_run and not run_slug.is_empty() and below_slug.is_empty()
		if not taken and not under_tag:
			out.append(event)
			continue
		var comments: Array = collector.actions.slice(first_comment)
		collector.actions.resize(first_comment)
		if not whole_run:
			out.append(collector)
		for comment: Variant in comments:
			if under_tag:
				(comment as Object).set_meta("__group_slug", run_slug)
			out.append(comment)
		if under_tag:
			below.set_meta("__group_slug", run_slug)
	return out


## Moves the comments at the front of a no-condition event, above at least one statement of its own,
## to `out` as the rows standing above that event: plain comments only, never a fence or a line that
## is switched off. A grouped event keeps them: the compiler writes a
## grouped event's comments under its tag, which the run above (_comment_rows_out) reads.
static func _head_comments_out(event: Variant, out: Array) -> void:
	if not (event is EventRow) or not _is_plain_collector(event as EventRow) or not (event as EventRow).sub_events.is_empty() \
			or not str((event as EventRow).get_meta("__group_slug", "")).is_empty():
		return
	var collector: EventRow = event as EventRow
	var lead: int = 0
	while lead < collector.actions.size() and collector.actions[lead] is CommentRow \
			and (collector.actions[lead] as CommentRow).enabled and not EventSheetRegionFacts.is_fence(collector.actions[lead]):
		lead += 1
	if lead == 0 or lead == collector.actions.size():
		return
	for comment_index: int in range(lead):
		out.append(collector.actions[0])
		collector.actions.remove_at(0)


## One `signal.connect(func(…): …)` statement in `_ready` → {ok, events, next}. The body becomes the
## event's own rows and the wrapper is kept verbatim, so emission substitutes the body back between
## the two halves and the line comes back exactly as it was written.
##
## Every row of one lambda carries the same group token, which is what keeps a second lambda on the
## same signal from being folded into the first at emission - and what lets a body that reads as
## several rows (a statement and then a branch) belong to one wiring.
static func _lift_connect_lambda(function_lines: PackedStringArray, index: int, lenient_ifs: bool) -> Dictionary:
	var parts: Dictionary = EventForgeConnectLambdaLift.match_statement(function_lines, index)
	if parts.is_empty():
		return {"ok": false}
	# A connect that goes on after the lambda with more arguments (`..., CONNECT_DEFERRED)`) is one call with a
	# lambda in it, which the call row reads whole; the trigger reading would leave those arguments behind.
	var statement_end: int = _statement_end_through_texts(function_lines, index, 120)
	if statement_end > index and RegEx.create_from_string("\\), [A-Za-z_][A-Za-z0-9_.| ]*\\)$").search(function_lines[statement_end]) != null:
		return {"ok": false}
	var signal_name: String = str(parts.get("signal", ""))
	var trigger_id: String = str(CORE_SIGNAL_TRIGGERS.get(signal_name, "signal:%s" % signal_name))
	var trigger_provider: String = "Core" if CORE_SIGNAL_TRIGGERS.has(signal_name) else ""
	var depth: int = int(parts.get("depth", 1))
	var body_lines: PackedStringArray = EventForgeConnectLambdaLift.body_lines(function_lines, parts)
	if bool(parts.get("inline", false)):
		# An inline body has no line of its own; give it one at the indent the block form would
		# have used, so one body grammar reads both shapes.
		body_lines = PackedStringArray(["%s%s" % ["\t".repeat(depth + 1), str(parts.get("inline_body", ""))]])
	var body_start: int = 0
	var body_end: int = body_lines.size()
	var parsed: Dictionary = _parse_body(body_lines, body_start, depth + 1, trigger_id,
		trigger_provider, str(parts.get("params", "")), str(parts.get("source", "")),
		_build_reverse_entries(), lenient_ifs, false, trigger_id)
	if not bool(parsed.get("ok", false)) or int(parsed.get("next", 0)) != body_end:
		return {"ok": false}
	var events: Array = parsed.get("rows", [])
	if events.is_empty() or not (events[0] is EventRow):
		return {"ok": false}
	var lead: EventRow = events[0] as EventRow
	if _is_plain_collector(lead) and lead.actions.is_empty():
		return {"ok": false}
	lead.set_meta(EventSheetCompiler.LAMBDA_CONNECT_META, EventForgeConnectLambdaLift.spelling_of(parts))
	for event: Variant in events:
		if not (event is EventRow):
			return {"ok": false}
		(event as EventRow).set_meta(EventSheetCompiler.LAMBDA_CONNECT_ID_META, lead.event_uid)
	return {"ok": true, "events": events, "next": int(parts.get("next", index + 1))}


## The same statement read where it SITS - anywhere but the top of `_ready` - as {ok, event, next}.
## One event: the signal is its trigger, the lambda's statements its actions and what follows them its
## sub-events. It carries the kept spelling (LAMBDA_IN_PLACE_META), so the compiler writes the connect
## back at this exact place instead of moving it into `_ready`.
static func _lift_connect_lambda_in_place(lines: PackedStringArray, index: int, lenient_ifs: bool) -> Dictionary:
	var lifted: Dictionary = _lift_connect_lambda(lines, index, lenient_ifs)
	if not bool(lifted.get("ok", false)):
		return {"ok": false}
	var events: Array = lifted.get("events", []) as Array
	var lead: EventRow = events[0] as EventRow
	var spelling: Dictionary = lead.get_meta(EventSheetCompiler.LAMBDA_CONNECT_META, {}) as Dictionary
	var wired: EventRow = lead
	if not _is_plain_collector(lead):
		wired = _make_event(lead.trigger_id, lead.trigger_provider_id, lead.trigger_args, lead.trigger_source_path)
	for event: Variant in events:
		var row: EventRow = event as EventRow
		row.remove_meta(EventSheetCompiler.LAMBDA_CONNECT_META)
		row.remove_meta(EventSheetCompiler.LAMBDA_CONNECT_ID_META)
		if row == wired:
			continue
		# Under the trigger, a row is a sub-event like any other: the trigger is the wired event's.
		row.trigger_id = ""
		row.trigger_provider_id = ""
		row.trigger_args = ""
		row.trigger_source_path = ""
		wired.sub_events.append(row)
	wired.set_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META, spelling)
	return {"ok": true, "event": wired, "next": int(lifted.get("next", index + 1))}


## The connect event that is off: the OFF_GROUP_GUARD header at `index` with one connect read in place as
## its whole body, one level under it. {ok: false} for any other body, or an else or elif after it: an off event.
static func _lift_off_connect(lines: PackedStringArray, index: int, depth: int, lenient_ifs: bool) -> Dictionary:
	var inner: String = "\t".repeat(depth + 1)
	if index + 1 >= lines.size() or not lines[index + 1].begins_with(inner) or not lines[index + 1].contains(".connect(func("):
		return {"ok": false}
	var found: Dictionary = _lift_connect_lambda_in_place(lines, index + 1, lenient_ifs)
	if not bool(found.get("ok", false)):
		return found
	var after: int = int(found.get("next", index + 2))
	# Notes, and the marker of an else that is off too, stand between a block and the else that goes on with it.
	while after < lines.size() and (lines[after].strip_edges().is_empty() or lines[after].begins_with(inner.substr(1) + "#")):
		after += 1
	if after < lines.size():
		if lines[after].begins_with(inner) or RegEx.create_from_string("^\\t{%d}(elif|else)\\b" % depth).search(lines[after]) != null:
			return {"ok": false}
	(found.get("event") as EventRow).enabled = false
	return found


## Recursive body grammar (the reverse of _emit_event_body): at each depth,
## `if <conds>:` opens a conditioned row, an adjacent `elif <conds>:`/`else:` chains
## onto it via else_mode (ELSE + conditions == ELIF - the emitter's rule), and the
## block's own body parses one level deeper - statements become the row's actions,
## nested blocks its sub_events, and statements interleaved AFTER a nested block become
## condition-less sub_events (the emitter sequences them in place). Anything still
## unrepresentable (unmatched conditions, arbitrary control flow) falls back to the
## lenient path: the raw line + its deeper lines stay in-flow GDScript with their
## relative indentation, exactly as before this grammar existed. The byte-identical
## recompile in attempt_lift gates every shape this parser produces.
## Returns {ok, rows: Array[EventRow], next: int}; a "plain collector" row (no
## conditions, no else_mode) holds the statements between blocks.
static func _parse_body(lines: PackedStringArray, start: int, depth: int, trigger_id: String, trigger_provider: String, trigger_args: String, trigger_source: String, reverse_entries: Array, lenient_ifs: bool, in_loop: bool = false, scope_trigger: String = "") -> Dictionary:
	var indent: String = "\t".repeat(depth)
	var rows: Array = []
	var current: EventRow = null
	var pending_raw: PackedStringArray = PackedStringArray()
	var chain_open: bool = false
	# An event-group marker (`# @group:<slug>`) written above a grouped event, stamped on the next opened event as
	# transient meta: attempt_lift rebuilds the EventGroups from these, and the group writes the line back.
	var pending_group_slug: String = ""
	# An event that is switched off, in a sheet that is its own .gd: the compiler writes an
	# OFF_ROW_MARKER line above it and a false guard at the front of its header. The marker is taken
	# here and the guard off the header below, and the event they wrap comes back switched off.
	var pending_off: bool = false
	# Region openers read above a grouped event, and the rows index that event will have.
	var openers_waiting: Array = []
	var openers_from: int = -1
	# Author-facing blank lines inside a hand-written body: a run of empty lines between two statements
	# (or before a nested block) is layout, not logic. We count each internal run and carry it onto the
	# NEXT visible row/action as transient meta (__source_body_blanks), so the compiler re-emits the exact
	# spacing and the whole-file byte-verify holds - turning a paragraph-formatted function into clean
	# rows instead of reverting the entire body to a verbatim wall. Boxed (single-element Array) so the
	# count survives across _flush_raw / _consume_action_line, which append the resource it must land on.
	var blank_box: Array = [0]
	# Where the undo gesture opened at this depth is committed, or -1 while none is open. The
	# create_action / commit_action pair around a tool's undoable rows is written by the COMPILER
	# (one gesture per event), so it is consumed here rather than lifted into rows the sheet never
	# had - and it is only consumed when the whole bracket is the one the compiler would write here,
	# name included, so a tool whose author named their own action keeps it verbatim.
	var undo_commit_line: int = -1
	var index: int = start
	while index < lines.size():
		var line: String = lines[index]
		if line.strip_edges().is_empty():
			# Measure the whole run of consecutive blank lines.
			var blank_run_start: int = index
			var blank_run: int = 0
			while index < lines.size() and lines[index].strip_edges().is_empty():
				blank_run += 1
				index += 1
			# A blank whose following line dedents out of this body (or ends it) belongs to an OUTER
			# scope, not here - rewind and break so the caller (or the function boundary) owns it. Only
			# a blank still FOLLOWED by content at this depth is internal spacing we can round-trip.
			if index >= lines.size() or not lines[index].begins_with(indent):
				index = blank_run_start
				break
			# Between the lines of a block that stayed code (a loop with a note behind its header) the empty lines are
			# the block's own: it stays one row, so its header is never switched off without the rest of its body.
			if not pending_raw.is_empty() and lines[index].begins_with(indent + "\t") and not _is_comment_run(pending_raw) \
					and "".join(lines.slice(blank_run_start, index)).is_empty():
				pending_raw.append_array(lines.slice(blank_run_start, index))
				continue
			# Internal run: close any open raw block first (so the blank lands at a clean row boundary),
			# then carry the count onto whatever visible row/action comes next.
			_flush_raw(current, pending_raw, blank_box)
			blank_box[0] += blank_run
			continue
		if not line.begins_with(indent):
			break  # dedent: this body is done; the caller resumes here
		var rest: String = line.substr(depth)
		# A block header written over several lines (`if a and \` / `b:`, `for x in [` ... `]:`) is read on one;
		# `header_extra` is how many source lines it spans past the first, `header_written` the lines as written.
		var header_extra: int = 0
		var header_written: String = ""
		var wrapped_header: Dictionary = _wrapped_block_header(lines, index, depth)
		if not wrapped_header.is_empty():
			rest = str(wrapped_header["text"])
			header_extra = int(wrapped_header["extra"])
			header_written = str(wrapped_header["written"])
		# Only where a group's events can stand: in a handler's own body, over a line, in a group the file declares.
		if rest.begins_with("# @group:") and not _group_tags_stay_notes and not trigger_id.is_empty() \
				and _declared_groups.has(rest.substr(9)) and index + 1 < lines.size() and lines[index + 1].begins_with(indent):
			pending_group_slug = rest.substr(9)  # 9 == len("# @group:")
			index += 1
			continue
		if rest == EventSheetCompiler.OFF_ROW_MARKER and not pending_off and _heads_off_block(lines, index + 1, depth):
			pending_off = true
			index += 1
			continue
		# A `#region` fence a group holds is written beside the group's events, inside this body. It
		# comes back as the fence it was, in the same group, so the group keeps its region. A closer
		# is a row after the event it ends on; an opener rides on the event it opens before
		# (__region_before) until the group is rebuilt, so a body's first row is always an event.
		if openers_from >= 0 and rows.size() > openers_from:
			_ride_openers(rows[openers_from], openers_waiting)
			openers_waiting = []
			openers_from = -1
		if rest.begins_with("#region") or rest == "#endregion" or rest.begins_with("## @ace_region("):
			var fence_claim: Dictionary = _grouped_fence_at(lines, index, depth, rows)
			if not fence_claim.is_empty() and (pending_raw.is_empty() or current != null):
				_flush_raw(current, pending_raw, blank_box)
				current = null
				var fence_row: CustomBlockRow = fence_claim["row"]
				if EventSheetRegionFacts.is_closing_fence(fence_row):
					rows.append(fence_row)
				else:
					openers_waiting.append(fence_row)
					openers_from = rows.size()
				index += int(fence_claim["consumed"])
				continue
			# A fence drawn around rows of a SHEET FUNCTION's body is a row of that body, written where
			# it sits, so it reads back as the fence row it was. Only with no blank pending: the
			# compiler writes a fence above the blank lines of the row after it, never below them.
			if fence_claim.is_empty() and _fence_body_lift and depth == 1 and blank_box[0] == 0 \
					and (pending_raw.is_empty() or current != null):
				var body_claim: Dictionary = _fence_claim(lines, index, depth)
				if not body_claim.is_empty():
					_flush_raw(current, pending_raw, blank_box)
					current = null
					var body_fence: CustomBlockRow = CustomBlockRow.new()
					body_fence.kind_id = EventSheetRegionFacts.KIND_ID
					body_fence.fields = body_claim["fields"]
					if not _sheet_function_body_lift:
						# A handler's events are rows of the sheet, so the compiler is told this fence
						# is written inside their function.
						body_fence.set_meta(load(EventSheetCompiler.BODY_REGIONS_PATH).IN_BODY_META, true)
						_handler_fences_taken = true
					rows.append(body_fence)
					index += int(body_claim["consumed"])
					continue
		var at_this_depth: bool = not rest.begins_with("\t")
		# Notes written between an `if` block and the `elif` / `else` that goes on with it stay notes among the
		# rows, and the chain stays open: the compiler writes a comment between the two without breaking it.
		if chain_open and current == null and at_this_depth and (_is_plain_note_line(rest) or _is_annotation_note_line(rest)):
			var note_end: int = index
			var note_lines: PackedStringArray = PackedStringArray()
			while note_end < lines.size() and lines[note_end].begins_with(indent) and not lines[note_end].substr(depth).begins_with("\t") \
					and (_is_plain_note_line(lines[note_end].substr(depth)) or _is_annotation_note_line(lines[note_end].substr(depth))):
				note_lines.append(lines[note_end].substr(depth))
				note_end += 1
			# The marker of an else that is off stands between the notes and its header.
			var goes_on: int = note_end + int(note_end < lines.size() and lines[note_end] == indent + EventSheetCompiler.OFF_ROW_MARKER)
			if goes_on < lines.size() and lines[goes_on].begins_with(indent) \
					and (lines[goes_on].substr(depth).begins_with("elif ") or lines[goes_on].substr(depth).begins_with("else:")):
				var between: Array = _note_rows(note_lines)
				if not between.is_empty():
					_stamp_body_blanks(between[0], blank_box)
					rows.append_array(between)
					index = note_end
					continue
		# A guard clause written on ONE line (`if target == null: return`, `else: play("hurt")`) is the
		# same block as its multi-line twin, and a beginner writes far more of them than of the indented
		# form. The header is separated here so the whole if/elif/else grammar below runs unchanged; the
		# one-line shape is remembered on the row (__source_inline_block) and the compiler folds the body
		# back onto the header, so the file it came from re-emits byte for byte.
		var block_head: String = rest
		var inline_body: String = ""
		# A note at the end of an `if` / `elif` line (`if alive:  # player only`) belongs to the condition
		# it follows; the header is read without it and the words ride on the condition (see below).
		var header_note: Dictionary = {}
		if at_this_depth and (rest.begins_with("if ") or rest.begins_with("elif ")):
			header_note = trailing_note_of(rest)
			if not header_note.is_empty() and str(header_note["code"]).ends_with(":"):
				block_head = str(header_note["code"])
			else:
				header_note = {}
		if header_note.is_empty() and at_this_depth and not rest.ends_with(":"):
			var inline_split: Dictionary = _inline_block_split(rest)
			if not inline_split.is_empty():
				block_head = str(inline_split.get("head", ""))
				inline_body = str(inline_split.get("body", ""))
		# A signal connected to a function written inside the connect is an event of its own, read
		# where it sits. In a handler's own body it hangs under the statements before it, because a
		# top-level row there is one of the handler's events; anywhere deeper it is a row like a block.
		# Switched off, the connect sits alone behind the false guard, and is read back as that same event.
		var off_connect: bool = pending_off and rest == "if %s:" % EventSheetCompiler.OFF_GROUP_GUARD
		if at_this_depth and pending_group_slug.is_empty() and (off_connect or rest.contains(".connect(func(")):
			var in_place: Dictionary = _lift_off_connect(lines, index, depth, lenient_ifs) if off_connect \
					else _lift_connect_lambda_in_place(lines, index, lenient_ifs)
			if bool(in_place.get("ok", false)):
				var wired: EventRow = in_place.get("event") as EventRow
				if trigger_id.is_empty():
					_flush_raw(current, pending_raw, blank_box)
					rows.append(wired)
				else:
					if current == null:
						current = _make_event(trigger_id, trigger_provider, trigger_args, trigger_source)
						rows.append(current)
					_flush_raw(current, pending_raw, blank_box)
					current.sub_events.append(wired)
				_stamp_body_blanks(wired, blank_box)
				current = null
				pending_off = false
				index = int(in_place.get("next", index + 1))
				chain_open = false
				continue
		var is_if: bool = at_this_depth and block_head.begins_with("if ") and block_head.ends_with(":")
		var is_elif: bool = at_this_depth and chain_open and block_head.begins_with("elif ") and block_head.ends_with(":")
		var is_else: bool = at_this_depth and chain_open and block_head == "else:"
		# A run whose FIRST statement is an `if` has to be claimed before the if grammar takes it.
		# An Ask row emits a BRANCH - the platform's own chooser where there is one, a FileDialog
		# where there is not - and both halves are that one row's code, so read as a block it comes
		# back as two events and the sentence the sheet was written in is gone. Every other run
		# family opens on a statement and refuses this line on its own mark.
		if is_if and not pending_off:
			var branch_run: Dictionary = _claimed_run(lines, index, depth)
			if not branch_run.is_empty():
				if current != null and not pending_group_slug.is_empty():
					_flush_raw(current, pending_raw, blank_box)
					current = null
				if current == null:
					current = _make_event(trigger_id, trigger_provider, trigger_args, trigger_source)
					pending_group_slug = _stamp_group(current, pending_group_slug)
					rows.append(current)
				_flush_raw(current, pending_raw, blank_box)
				current.actions.append(_matched_spelling_action(branch_run, blank_box))
				index += int(branch_run["consumed"])
				chain_open = false
				continue
		if is_if or is_elif or is_else:
			var expression: String = ""
			if is_if:
				expression = block_head.substr(3, block_head.length() - 4)
			elif is_elif:
				expression = block_head.substr(5, block_head.length() - 6)
			# A group that says who runs it wears its guard on every event under it. The guard is
			# the GROUP's fact, so it comes off here and rides the EventGroup instead; re-emission puts
			# back exactly the term that was taken away, which is what keeps the file byte-identical.
			# A comment under the tag has taken the tag's slug, and the guard on the event below it is that group's.
			var guard_slug: String = pending_group_slug
			if guard_slug.is_empty() and current != null and current.has_meta("__group_slug") \
					and not EventSheetCompiler._has_statement(pending_raw, 0) \
					and current.actions.all(func(held: Variant) -> bool: return held is CommentRow):
				guard_slug = str(current.get_meta("__group_slug"))
			if pending_off:
				expression = _without_off_guard(expression, guard_slug if is_if else "")
			if is_if:
				expression = _without_group_guard(expression, guard_slug)
			var block_event: EventRow = _make_event(trigger_id, trigger_provider, trigger_args, trigger_source)
			if pending_off:
				block_event.enabled = false
			if not is_if:
				block_event.else_mode = EventRow.ElseMode.ELSE
			var representable: bool = expression.is_empty() or _parse_conditions(expression, block_event, reverse_entries, scope_trigger)
			if representable and not header_note.is_empty():
				# The note rides on the last condition; a header with none to carry it stays code.
				if block_event.conditions.is_empty():
					representable = false
				else:
					var noted_condition: ACECondition = block_event.conditions.back() as ACECondition
					noted_condition.comment = str(header_note["note"])
					noted_condition.comment_marker = str(header_note["marker"])
			if representable and header_extra > 0:
				for held: Variant in block_event.conditions:
					if held is ACECondition:
						for param_key: Variant in (held as ACECondition).params.keys():
							if (held as ACECondition).params[param_key] is String:
								(held as ACECondition).params[param_key] = str((held as ACECondition).params[param_key]).replace(BREAK_MARK, "\n")
			var inner: Dictionary = {}
			if representable:
				# An `if` inherits the loop context of its parent (a break/continue inside it belongs to the
				# enclosing loop), so pass in_loop straight through. A one-line body is parsed through the
				# very same walk, from a synthetic line at the depth it would have occupied - so a lifted
				# `if c: return` holds exactly the rows its indented twin holds.
				var body_lines: PackedStringArray = lines
				var body_start: int = index + 1 + header_extra
				if not inline_body.is_empty():
					body_lines = _inline_body_lines(inline_body, "\t".repeat(depth + 1))
					body_start = 0
				inner = _parse_body(body_lines, body_start, depth + 1, "", "", "", "", reverse_entries, lenient_ifs, in_loop, scope_trigger)
				representable = bool(inner.get("ok", false)) and _adopt_block_body(block_event, inner.get("rows", []))
				if pending_off and is_if and expression.is_empty():
					_take_off_loop(block_event)
			if not representable:
				if not lenient_ifs:
					return {"ok": false}
				# Raw fallback: the header line joins the open collector; its deeper
				# lines arrive through the statement branch below, tabs preserved.
				if current == null:
					current = _make_event(trigger_id, trigger_provider, trigger_args, trigger_source)
					pending_group_slug = _stamp_group(current, pending_group_slug)
					rows.append(current)
				# The marker the block was read under goes back with it, so no line is lost.
				if pending_off:
					pending_raw.append(EventSheetCompiler.OFF_ROW_MARKER)
					pending_off = false
				if header_extra > 0:
					pending_raw.append_array(header_written.split("\n"))
				else:
					pending_raw.append(rest)
				index += 1 + header_extra
				chain_open = false
				continue
			pending_off = false
			_flush_raw(current, pending_raw, blank_box)
			current = null
			if is_if:
				# Stamp only once the lift is CONFIRMED - a failed if degrades to the raw
				# collector above, which then carries the group instead. (elif/else rows never
				# start a group; the compiler emits markers only before else_mode NONE events.)
				pending_group_slug = _stamp_group(block_event, pending_group_slug)
			# A blank before this block re-emits above its `if`/`elif`/`else` header.
			_stamp_body_blanks(block_event, blank_box)
			if not inline_body.is_empty():
				# The one bit of the source shape a row cannot otherwise remember: this block was
				# written on its header's line. The compiler reads it back and re-folds exactly one
				# emitted body line onto the header, which is what keeps the file byte-identical.
				block_event.set_meta("__source_inline_block", true)
			if header_extra > 0:
				# Without the guard of an event that is off, so the lines are the file's again once it is on.
				var guard: String = EventSheetCompiler.OFF_GROUP_GUARD + " and " if not block_event.enabled else ""
				var guard_at: int = rest.find("if ") + 3
				block_event.set_meta(EventSheetCompiler.SOURCE_HEADER_META, {"one_line": rest.erase(guard_at, guard.length()).replace(BREAK_MARK, "\n"),
					"written": header_written.erase(guard_at, guard.length())})
			rows.append(block_event)
			index = index + 1 if not inline_body.is_empty() else int(inner.get("next"))
			chain_open = true
			continue
		# Loops ('For Each' / repeat / while): `for X in EXPR:` or `while EXPR:` at this
		# depth opens a pick-filter row whose body parses one level deeper - exactly the if/elif/else
		# grammar above, but the wrapper is a PickFilter, not conditions. _adopt_block_body folds the
		# body (leading statements → actions, nested blocks → sub_events); a statement AFTER a nested
		# block is unrepresentable (actions emit before sub-events) and falls to the lenient raw path.
		# Loop-index prelude (the emitter's exact three-line shape): `var X: int = -1` directly
		# above a loop whose body's FIRST line is `X += 1` lifts back into PickFilter.index_name -
		# the loop index counter. All three lines must match or the var stays an ordinary statement.
		var loop_index_lift: String = ""
		if at_this_depth and index + 2 < lines.size():
			# Compiled once: this sits inside the statement loop, so it is asked of every line of
			# every function the lift walks.
			if _loop_index_probe == null:
				_loop_index_probe = RegEx.new()
				_loop_index_probe.compile("^var ([A-Za-z_][A-Za-z0-9_]*): int = -1$")
			var index_match: RegExMatch = _loop_index_probe.search(rest)
			if index_match != null:
				var candidate_name: String = index_match.get_string(1)
				var header_line: String = lines[index + 1]
				var header_at_depth: bool = header_line.begins_with(indent) and not header_line.substr(depth).begins_with("\t")
				var header_rest: String = header_line.substr(depth) if header_at_depth else ""
				var header_is_loop: bool = header_at_depth and ((header_rest.begins_with("for ") and header_rest.contains(" in ")) or header_rest.begins_with("while ")) and header_rest.ends_with(":")
				var bump_expected: String = "\t".repeat(depth + 1) + candidate_name + " += 1"
				if header_is_loop and lines[index + 2] == bump_expected:
					loop_index_lift = candidate_name
					rest = header_rest
					index += 1  # the loop header takes over as the current line; body starts past the bump
		var is_for: bool = (at_this_depth or not loop_index_lift.is_empty()) and rest.begins_with("for ") and rest.contains(" in ") and rest.ends_with(":")
		var is_while: bool = (at_this_depth or not loop_index_lift.is_empty()) and rest.begins_with("while ") and rest.ends_with(":")
		if is_for or is_while:
			var loop_event: EventRow = _make_event(trigger_id, trigger_provider, trigger_args, trigger_source)
			var lifted_pick: PickFilter = _loop_pick_filter(rest, is_while)
			lifted_pick.collection_value = lifted_pick.collection_value.replace(BREAK_MARK, "\n")
			lifted_pick.index_name = loop_index_lift
			loop_event.pick_filters.append(lifted_pick)
			var loop_body_start: int = index + (2 if not loop_index_lift.is_empty() else 1) + header_extra
			# A drain loop: `while not L.is_empty():` whose first statement takes from that same list. The
			# take is the loop's own and regenerates from the row, so the body starts past it.
			if is_while and loop_body_start < lines.size() and _lift_drain_loop(lifted_pick, lines[loop_body_start], depth + 1):
				loop_body_start += 1
			# The check a waiting loop makes for freed objects is the loop's own as well.
			var freed_check: String = ""
			if is_for and loop_body_start < lines.size():
				freed_check = load(EventSheetCompiler.FREED_GUARD_PATH).spelling_of(lines[loop_body_start], "\t".repeat(depth + 1), lifted_pick.iterator_name)
				loop_body_start += 0 if freed_check.is_empty() else 1
			# A filter the row places over the loop (`if not ((node is Node2D)):` then `continue`) is the loop's
			# own, written by the pick filter, so it is read back as that filter rather than as a block and a
			# Next row under it. Only the one-term shape the compiler writes, and only straight under the header.
			var loop_filter: ACECondition = _loop_filter_term(lines, loop_body_start, depth + 1)
			if loop_filter != null:
				lifted_pick.filter_conditions.append(loop_filter)
				loop_body_start += 2
			# The loop body IS a loop context: break/continue in it (or in an `if` nested in it) lift.
			# A lifted loop index skips its bump line - it regenerates from index_name on emit.
			var loop_inner: Dictionary = _parse_body(lines, loop_body_start, depth + 1, "", "", "", "", reverse_entries, lenient_ifs, true, scope_trigger)
			var loop_ok: bool = bool(loop_inner.get("ok", false)) and _adopt_block_body(loop_event, loop_inner.get("rows", []))
			if not loop_ok:
				if not lenient_ifs:
					return {"ok": false}
				# Raw fallback: the header joins the open collector; its deeper lines arrive
				# through the statement branch below, tabs preserved (same as if/elif/else).
				# A consumed loop-index prelude re-joins first so no source line is ever lost.
				if current == null:
					current = _make_event(trigger_id, trigger_provider, trigger_args, trigger_source)
					pending_group_slug = _stamp_group(current, pending_group_slug)
					rows.append(current)
				if not loop_index_lift.is_empty():
					pending_raw.append("var %s: int = -1" % loop_index_lift)
				if header_extra > 0:
					pending_raw.append_array(header_written.split("\n"))
				else:
					pending_raw.append(rest)
				index += 1 + header_extra
				chain_open = false
				continue
			_flush_raw(current, pending_raw, blank_box)
			current = null
			if is_for and EventSheetCompiler._subtree_awaits(loop_event):
				load(EventSheetCompiler.FREED_GUARD_PATH).keep(lifted_pick, freed_check)
			elif not freed_check.is_empty():
				# Nothing in the loop waits, so the compiler will not write the check: it stays a line of its own.
				var written_check: RawCodeRow = RawCodeRow.new()
				written_check.code = freed_check % [lifted_pick.iterator_name, lifted_pick.iterator_name] + " continue"
				loop_event.actions.push_front(written_check)
			if header_extra > 0:
				loop_event.set_meta(EventSheetCompiler.SOURCE_HEADER_META, {"one_line": rest.replace(BREAK_MARK, "\n"), "written": header_written})
			# A grouped loop event carries its group too (the marker precedes ANY grouped
			# event's first line, not just `if` headers). Stamped only after the lift held.
			pending_group_slug = _stamp_group(loop_event, pending_group_slug)
			# A blank before this loop re-emits above its `for`/`while` header.
			_stamp_body_blanks(loop_event, blank_box)
			rows.append(loop_event)
			index = int(loop_inner.get("next"))
			chain_open = false  # a loop never opens an if/elif/else chain
			continue
		# Match ("switch"): `match EXPR:` at this depth plus its arm lines (one level deeper)
		# become a MatchRow ACTION - subject + verbatim branch text, exactly as the emitter re-prefixes
		# body_indent+tab onto each line. A blank inside the arms (the lifter's hand-written-code signal)
		# ends collection, so the whole function safely stays blocks; byte-verify gates the rebuild.
		var is_match: bool = at_this_depth and rest.begins_with("match ") and rest.ends_with(":")
		if is_match:
			var branch_indent: String = "\t".repeat(depth + 1)
			var branch_lines: PackedStringArray = PackedStringArray()
			var scan: int = index + 1
			# The quote a text written over several lines is still inside: its next lines are part of it, as they are.
			var arm_text: String = ""
			while scan < lines.size():
				var branch_line: String = lines[scan]
				if not arm_text.is_empty():
					branch_lines.append(branch_line)
					arm_text = EventForgeValueLines.open_quote_after(branch_line, arm_text)
					scan += 1
					continue
				if branch_line.is_empty():
					# A blank line inside the arms belongs to them while the next line that says anything is still
					# one of theirs; otherwise it is the spacing after the match.
					var after_blank: int = scan + 1
					while after_blank < lines.size() and lines[after_blank].is_empty():
						after_blank += 1
					if after_blank >= lines.size() or not lines[after_blank].begins_with(branch_indent):
						break
					while scan < after_blank:
						branch_lines.append("")
						scan += 1
					continue
				if branch_line.strip_edges().is_empty() or not branch_line.begins_with(branch_indent):
					break  # dedent (or a line of only spaces) closes the match block
				branch_lines.append(branch_line.substr(depth + 1))  # strip body_indent + the arm tab
				arm_text = EventForgeValueLines.open_quote_after(branch_line.substr(depth + 1), "")
				scan += 1
			if not branch_lines.is_empty():
				if current != null and not pending_group_slug.is_empty():
					# A group marker right before the match starts a NEW grouped event - merging
					# into the open collector would silently drop the group on round-trip.
					_flush_raw(current, pending_raw, blank_box)
					current = null
				if current == null:
					current = _make_event(trigger_id, trigger_provider, trigger_args, trigger_source)
					pending_group_slug = _stamp_group(current, pending_group_slug)
					rows.append(current)
				_flush_raw(current, pending_raw, blank_box)  # any raw before the match emits before it (order)
				var match_row: MatchRow = MatchRow.new()
				match_row.match_expression = rest.substr(6, rest.length() - 7)  # strip "match " and ":"
				match_row.branches_text = "\n".join(branch_lines)
				# Structured lift: parse the branch text into first-class cases (pattern + body) so the switch
				# reads and (later) edits as event-sheet blocks, not a text blob. Byte-gated - the cases are
				# only taken when re-emitting them reproduces the branch text exactly; otherwise the verbatim
				# branches_text stands (the raw fallback), so this never risks the round-trip.
				match_row.cases = _structure_match_cases(branch_lines)
				# A blank before the match re-emits above its `match EXPR:` line.
				_stamp_body_blanks(match_row, blank_box)
				current.actions.append(match_row)
				index = scan
				chain_open = false
				continue
			# An empty arm list isn't our shape - fall through and treat `match …:` as a raw line.
		# The ends of a gesture bracket written AROUND a loop (one undo step for every pass) stand between
		# events, so they are taken before a collector is made for them: a collector holding nothing is a
		# row the sheet never had.
		if current == null and at_this_depth and pending_raw.is_empty():
			if index == undo_commit_line:
				undo_commit_line = -1
				index += 1
				chain_open = false
				continue
			if undo_commit_line < 0 and rest.begins_with(UndoableEdits.CREATE_PREFIX):
				var around_commit: int = UndoableEditLift.bracket_span(lines, index, depth,
					UndoableEdits.FALLBACK_GESTURE if _sheet_function_body_lift else UndoableEdits.gesture_of_trigger("Core", scope_trigger))
				if around_commit > index:
					undo_commit_line = around_commit
					index += 1
					chain_open = false
					continue
		# Statement at this depth (or deeper, inside an unlifted block): collect with
		# relative indentation intact.
		if current != null and not pending_group_slug.is_empty():
			# A group marker between statements means a NEW grouped event starts here - the
			# collector would otherwise merge it into the previous event and lose the group.
			_flush_raw(current, pending_raw, blank_box)
			current = null
		if current == null:
			current = _make_event(trigger_id, trigger_provider, trigger_args, trigger_source)
			pending_group_slug = _stamp_group(current, pending_group_slug)
			rows.append(current)
		if at_this_depth:
			# The gesture bracket, consumed rather than lifted (see undo_commit_line above). The
			# closing line is recognised by the position the opening line already worked out, so a
			# bare commit_action somebody wrote on its own is never eaten.
			if index == undo_commit_line:
				undo_commit_line = -1
				index += 1
				chain_open = false
				continue
			if undo_commit_line < 0 and rest.begins_with(UndoableEdits.CREATE_PREFIX):
				var commit_at: int = UndoableEditLift.bracket_span(lines, index, depth,
					UndoableEdits.FALLBACK_GESTURE if _sheet_function_body_lift else UndoableEdits.gesture_of_trigger("Core", scope_trigger))
				if commit_at > index:
					undo_commit_line = commit_at
					index += 1
					chain_open = false
					continue
			# An action that is off, in a sheet that is its own .gd: its lines behind OFF_CELL_PREFIX
			# read back as the same action, off. Lines that do not read as actions stay comments.
			var off_actions: Dictionary = _off_actions_at(lines, index, depth, reverse_entries, in_loop)
			if not off_actions.is_empty():
				_flush_raw(current, pending_raw, blank_box)
				for off_action: Variant in off_actions["actions"]:
					current.actions.append(off_action)
				index += int(off_actions["consumed"])
				chain_open = false
				continue
			# The `pass` the compiler adds under a body whose every action is off (comments are no
			# statement) is the stub of that body, not a row of its own.
			if rest == "pass" and not EventSheetCompiler._has_statement(pending_raw, 0) and _only_off_actions(current) \
					and (index + 1 >= lines.size() or not lines[index + 1].begins_with(indent)):
				index += 1
				chain_open = false
				continue
			# A run that only means something as a group: the two or three lines that open a game,
			# and the three that put a layout over the running one, are each ONE row, so they are
			# claimed together before any single line is. The matched spelling rides back as the
			# row's baked template, which is what re-emits the author's own bytes instead of the
			# canonical multi-line form.
			var claimed_run: Dictionary = _claimed_run(lines, index, depth)
			if not claimed_run.is_empty():
				_flush_raw(current, pending_raw, blank_box)
				current.actions.append(_matched_spelling_action(claimed_run, blank_box))
				index += int(claimed_run["consumed"])
				chain_open = false
				continue
			# A line that OPENS a multi-line collection literal takes the whole literal with it.
			# Matching only its head once published `var metadata := {` as an action and stranded the
			# entries in a block below it, so a table of defaults read as a wall of orphaned strings.
			var literal_end: int = _body_literal_close(lines, index, depth)
			if literal_end > index:
				# Close whatever was pending first: a comment run above the literal is a note in its own
				# right, and merged into the same block neither it nor the literal can be recognised.
				_flush_raw(current, pending_raw, blank_box)
				var decl_lines: PackedStringArray = PackedStringArray()
				for literal_index: int in range(index, literal_end + 1):
					decl_lines.append(lines[literal_index].substr(depth))
				# STRUCTURED first: a canonical `var name := { ... }` becomes ONE Declare action whose
				# entries are rows of their own - no bracket rows at all. parse() carries its own byte
				# gate (emit_lines() must reproduce the source exactly), so anything it cannot claim
				# falls to the per-line rows below, and the whole-file verify still gates everything.
				# The same holds for a literal a STATEMENT hands on (`return {`, `rows.append({`): one
				# action whose entries are structure, so the statement moves, switches off and edits as
				# the one thing it is. Not inside a triple-quoted string, whose lines only look like code.
				var decl: CollectionDeclRow = CollectionDeclRow.parse(decl_lines,
					not _inside_long_string(lines, index))
				if decl != null:
					_stamp_body_blanks(decl, blank_box)
					current.actions.append(decl)
				elif _took_written_statement(current, lines, index, literal_end, depth, pending_raw, reverse_entries, in_loop, blank_box):
					pass
				else:
					for decl_line: String in decl_lines:
						pending_raw.append(decl_line)
						_flush_raw(current, pending_raw, blank_box)
				index = literal_end + 1
				chain_open = false
				continue
			# A line whose BRACKETS are still open does not end here - the rest of the call or collection
			# is on the lines below it. Matching an ACE on the opening line alone consumed it and left the
			# continuation stranded, so the run that followed began mid-expression with a lone `)` as its
			# shallowest line - which then made the real statements around it look like continuations of
			# nothing. Take the whole bracketed run as one statement instead.
			var lambda_end: int = _lambda_run_close(lines, index, depth)
			if lambda_end > index:
				var lambda_run: PackedStringArray = PackedStringArray()
				for lambda_index: int in range(index, lambda_end + 1):
					lambda_run.append(lines[lambda_index].substr(depth) if lines[lambda_index].begins_with(indent) else lines[lambda_index])
				if _took_statement_with_block_value(current, lambda_run, pending_raw, reverse_entries, in_loop, blank_box):
					index = lambda_end + 1
					chain_open = false
					continue
			var text_end: int = _text_run_close(lines, index, depth)
			if text_end > index:
				if _took_written_statement(current, lines, index, text_end, depth, pending_raw, reverse_entries, in_loop, blank_box):
					index = text_end + 1
					chain_open = false
					continue
				for text_index: int in range(index, text_end + 1):
					pending_raw.append(lines[text_index].substr(depth) if text_index == index else lines[text_index])
				_flush_raw(current, pending_raw, blank_box)
				index = text_end + 1
				chain_open = false
				continue
			var bracket_end: int = _bracket_run_close(lines, index)
			if bracket_end > index and ends_in_continuation(lines[bracket_end]):
				# The brackets close on a line that goes on through a `\`: the statement runs to where both are done.
				bracket_end = maxi(bracket_end, _statement_end_through_texts(lines, index, 200))
			if bracket_end > index:
				if _took_written_statement(current, lines, index, bracket_end, depth, pending_raw, reverse_entries, in_loop, blank_box):
					index = bracket_end + 1
					chain_open = false
					continue
				for bracket_index: int in range(index, bracket_end + 1):
					pending_raw.append(lines[bracket_index].substr(depth))
				_flush_raw(current, pending_raw, blank_box)
				index = bracket_end + 1
				chain_open = false
				continue
			# The same for a line ending in `\`: the statement goes on below it. Matching an ACE on the
			# first line alone made a row whose value ended in a stray `\`, and left the rest - an
			# `else …` or a `+ "…" \` - as orphan rows that began mid-expression.
			var continued_end: int = _continuation_close(lines, index, depth)
			if continued_end > index:
				if _took_written_statement(current, lines, index, continued_end, depth, pending_raw, reverse_entries, in_loop, blank_box):
					index = continued_end + 1
					chain_open = false
					continue
				for continued_index: int in range(index, continued_end + 1):
					pending_raw.append(lines[continued_index].substr(depth))
				_flush_raw(current, pending_raw, blank_box)
				index = continued_end + 1
				chain_open = false
				continue
			if header_extra > 0:
				# A block header written over several lines that no block takes (an elif after a chain that
				# was read as code) stays the lines it was written over, not the one line they were read on.
				for written_line: String in header_written.split("\n"):
					_append_raw_line(current, pending_raw, blank_box, written_line)
				index += header_extra
			else:
				_consume_action_line(current, rest, 0, pending_raw, reverse_entries, in_loop, blank_box)
		else:
			# A DEEPER line lives inside an unlifted control block above it. Template-matching it
			# would tear it out as a standalone ACTION that re-emits at the event's depth - one tab
			# shallower than the source - and fail the byte-verify. Keep it raw, tabs intact. A
			# pending blank rides the box onto the raw block this line eventually flushes into.
			_append_raw_line(current, pending_raw, blank_box, rest)
		index += 1
		chain_open = false
	_flush_raw(current, pending_raw, blank_box)
	if not openers_waiting.is_empty():
		if openers_from >= 0 and rows.size() > openers_from:
			_ride_openers(rows[openers_from], openers_waiting)
		else:
			# No event followed the opener in this body: the compiler only writes that shape for a
			# region with nothing left in it, which it places after the group's last event.
			rows.append_array(openers_waiting)
	return {"ok": true, "rows": rows, "next": index}


## Puts the region openers read just above an event onto that event (see _parse_body), for the
## group rebuild to turn back into fence rows in front of it.
static func _ride_openers(target: Variant, openers: Array) -> void:
	if not (target is EventRow):
		return
	var riding: Array = (target as EventRow).get_meta("__region_before", []).duplicate()
	riding.append_array(openers)
	(target as EventRow).set_meta("__region_before", riding)


## The row a RUN of statements at `index` means, asked of every run family in turn, or {} when none
## of them claims it. One seam for the two places a run can open: an ordinary statement, and the `if`
## an Ask row's branch opens on - so a family added to RUN_FAMILIES is offered both without knowing
## that either exists.
static func _claimed_run(lines: PackedStringArray, index: int, depth: int) -> Dictionary:
	for run_family: GDScript in RUN_FAMILIES:
		var claimed: Dictionary = run_family.call(RUN_SPELLING_METHOD, lines, index, depth)
		if not claimed.is_empty():
			return claimed
	return {}


## Splits a ONE-LINE `if`/`elif`/`else` (`if hp <= 0: die()`) into {head "if hp <= 0:", body "die()"},
## or {} when the line is not that shape. The split is deliberately strict, because it is only safe as
## far as it is byte-reversible: the colon must be followed by EXACTLY one space (the separator the
## compiler writes back), the body must carry no leading or trailing whitespace of its own, and a body
## that itself opens a block is refused - a nested one-liner would re-emit as two indented lines and
## fail the whole-file verify, taking the entire function back to a verbatim wall with it.
static func _inline_block_split(rest: String) -> Dictionary:
	var keyword: String = ""
	for candidate: String in ["if ", "elif ", "else:"]:
		if rest.begins_with(candidate):
			keyword = candidate
			break
	if keyword.is_empty():
		return {}
	var colon: int = 4 if keyword == "else:" else _top_level_colon(rest, keyword.length())
	if colon < 0 or colon + 2 >= rest.length():
		return {}
	if rest[colon + 1] != " ":
		return {}
	var body: String = rest.substr(colon + 2)
	if body != body.strip_edges() or body.is_empty():
		return {}
	for opener: String in ["if ", "elif ", "else:", "for ", "while ", "match "]:
		if body.begins_with(opener):
			return {}
	return {"head": rest.substr(0, colon + 1), "body": body}


## The index of the first `:` at bracket depth 0 outside a string literal, scanning from `from`, or -1.
## Bracket-aware so a lambda argument list (`func(v): …` inside a call) and a dictionary literal keep
## their own colons; a condition itself can hold none, so the first top-level one always ends it.
static func _top_level_colon(text: String, from: int) -> int:
	var depth: int = 0
	var in_string: bool = false
	var quote: String = ""
	var index: int = from
	while index < text.length():
		var character: String = text[index]
		if in_string:
			if character == "\\":
				index += 2
				continue
			if character == quote:
				in_string = false
			index += 1
			continue
		if character == "\"" or character == "'":
			in_string = true
			quote = character
		elif character == "(" or character == "[" or character == "{":
			depth += 1
		elif character == ")" or character == "]" or character == "}":
			depth -= 1
		elif depth == 0 and character == ":":
			return index
		index += 1
	return -1


## Every group slug in a source mapped to the guard its events are wrapped in - its own runs_on
## answer, or the closest enclosing group's. Filled once per lift, for the same reason the peer variables
## are: it is one fact about the file being read.
static var _group_runs_on: Dictionary = {}

## True while a SHEET FUNCTION's body is read: its top-level `#region` / `#endregion` lines are rows
## of the body (a region drawn around them), read as fences. Set and cleared around that one read.
static var _fence_body_lift: bool = false
## True while a SHEET FUNCTION's body is read. The body is read through the lifecycle lift under a made-up
## `_ready` head, so the trigger it sees is not the body's own: a function has none, and the gesture the
## compiler writes around its undoable rows is the fallback name, not "On Ready". Without this the bracket
## of a body never matched, stayed as code lines, and the function would not read back at all.
static var _sheet_function_body_lift: bool = false
# Whether a handler's lift reads a comment written right above an event as a comment row of the sheet
# (_comment_rows_out). Switched off for a second try when the handler with them cannot be written back
# byte for byte, so a shape the compiler cannot reproduce still lifts the way it always did.
static var _comment_rows_ride: bool = true
# True while a handler stranded in the middle of the file is read for its anchor. Its events cannot sit in
# a group there (the anchor collects them by id from the top level), so the `# @group:` line above one
# stays a note of the body, written back where it was, instead of being taken off and lost.
static var _group_tags_stay_notes: bool = false
# The `## @ace_group` declarations of the file being read, {slug: fields}. A `# @group:` tag above an event of a
# stranded handler is only taken for a group the file declares; any other stays a note, written back where it was.
static var _declared_groups: Dictionary = {}
# Whether a handler the per-handler gate does not ask may read its comments as rows (only the whole-file
# verify judges it), and whether one did in the lift running now: _lift_body_reading_comments reads the
# file again without them when that lift fails.
static var _ungated_comment_rows: bool = true
static var _ungated_comment_rows_taken: bool = false
# The ungated handlers (by function name) that read comment rows in the lift running now, and whether a
# whole-file refusal was at one of them: only then is the file read again without those rows.
static var _ungated_comment_handlers: Dictionary = {}
static var _ungated_comment_seam: bool = false
## How many times a file was read a second time with its ungated handlers' comments left in their
## events. A count, so a test can tell one full lift from two.
static var comment_retries: int = 0


# Whether a handler's `#region` lines are read as rows, and whether any were in the lift running now.
static var _handler_fences_ride: bool = true
static var _handler_fences_taken: bool = false


## True when a handler's top-level fence lines pair up, each pair holds a statement, and every one can be
## written back where it sits (_fences_read_as_rows).
static func _handler_fences_read_as_rows(function_lines: PackedStringArray) -> bool:
	var holds_statement: Array[bool] = []
	var pairs: int = 0
	for line: String in function_lines.slice(1):
		if line.begins_with("\t#region"):
			holds_statement.append(false)
		elif line == "\t#endregion":
			if holds_statement.is_empty() or not holds_statement.pop_back():
				return false
			pairs += 1
		elif not line.strip_edges().is_empty() and not line.strip_edges().begins_with("#"):
			holds_statement.fill(true)
	return pairs > 0 and holds_statement.is_empty() and _fences_read_as_rows(function_lines)


## True when every top-level fence line of a function's body is one the compiler could have written:
## none sits straight under a blank line. All or nothing, so a body never reads as half fences and
## half comments - one fence refused would leave its partner standing alone.
static func _fences_read_as_rows(function_lines: PackedStringArray) -> bool:
	for index: int in range(1, function_lines.size()):
		var line: String = function_lines[index]
		if not (line.begins_with("\t#region") or line == "\t#endregion" or line.begins_with("\t## @ace_region(")):
			continue
		if function_lines[index - 1].strip_edges().is_empty():
			return false
	return true


## Records that mapping. A source with no groups, or none that says who runs it, leaves it empty and
## every expression below passes through untouched.
static func _note_group_guards(source: String) -> void:
	_group_runs_on = {}
	_declared_groups = _recover_group_declarations(source) if source.contains("@ace_group(") else {}
	if not source.contains("runs_on=\"") and not source.contains("runs_in=\"") \
			and not source.contains("toggleable=true") and not source.contains("enabled=false"):
		return
	var registry: Dictionary = _recover_group_declarations(source)
	for slug: String in registry:
		var walk: String = slug
		var seen: Dictionary = {}
		# Both answers ride the same walk up the tree, each taken from the CLOSEST enclosing group that
		# gives one - the rule the compiler follows on the way down - and joined in the order the
		# compiler joins them: who runs it, then which mode.
		var found: Dictionary = {"switch": "", "runs_on": "", "runs_in": ""}
		while not walk.is_empty() and registry.has(walk) and not seen.has(walk):
			seen[walk] = true
			var declared: Dictionary = registry[walk]
			# The runtime switch leads the chain: the innermost switchable group's flag - unless some
			# group on the way up is off and cannot be switched, whose constant false guard holds
			# everything inside it (the compiler passes it down unchanged).
			if not bool(declared.get("toggleable", false)) and not bool(declared.get("enabled", true)):
				found["switch"] = EventSheetCompiler.OFF_GROUP_GUARD
			elif str(found["switch"]).is_empty() and bool(declared.get("toggleable", false)):
				found["switch"] = "__group_%s_active" % EventSheetCompiler.guard_token(str(declared.get("name", walk)))
			if str(found["runs_on"]).is_empty():
				found["runs_on"] = EventGroup.runs_on_guard(str(declared.get("runs_on", "")))
			if str(found["runs_in"]).is_empty():
				found["runs_in"] = EventGroup.runs_in_guard(str(declared.get("runs_in", "")))
			walk = str(declared.get("parent", ""))
		var terms: PackedStringArray = PackedStringArray()
		for key: String in ["switch", "runs_on", "runs_in"]:
			if not str(found[key]).is_empty():
				terms.append(str(found[key]))
		if not terms.is_empty():
			_group_runs_on[slug] = " and ".join(terms)


## The runs_on guard each of a handler's lifted events sits behind, keyed by the row it guards.
## A full compile fills this while flattening the group tree; the PER-FUNCTION probe re-emits one
## handler with no groups around it, so without this it would read a body that lifted perfectly as a
## mismatch and leave the whole function raw.
static func _group_guards_for(events: Array) -> Dictionary:
	var guards: Dictionary = {}
	if _group_runs_on.is_empty():
		return guards
	for event: Variant in events:
		if not (event is EventRow) or not (event as EventRow).has_meta("__group_slug"):
			continue
		var guard: String = str(_group_runs_on.get(str((event as EventRow).get_meta("__group_slug")), ""))
		if not guard.is_empty():
			guards[event] = guard
	return guards


## `expression` with the leading runs_on guard of `slug`'s group taken off, unwrapping the brackets
## the compiler puts around an Or list that sits behind a guard - so `a or b` splits as the Or block
## it was, rather than lifting as one opaque term. Unchanged when the group says nothing about who
## runs it, or when the expression does not open on that guard.
static func _without_group_guard(expression: String, slug: String) -> String:
	var guard: String = str(_group_runs_on.get(slug, ""))
	if guard.is_empty():
		return expression
	if expression == guard:
		return ""
	if not expression.begins_with(guard + " and "):
		return expression
	var rest: String = expression.substr(guard.length() + 5)
	if rest.begins_with("(") and rest.ends_with(")") and _split_top_level(rest, " or ").size() == 1:
		var inner: String = rest.substr(1, rest.length() - 2)
		if _split_top_level(inner, " or ").size() > 1:
			return inner
	return rest


## The actions a run of OFF_CELL_PREFIX lines at `index` (this depth) holds, switched off, as
## {actions, consumed} - or {} when the run does not read back as cells only, in which case the
## lines stay the comments they are. The run is read one statement at a time, the way the same
## lines read with the prefix taken away: a run a family claims is that family's row; a statement
## that goes on below its first line (a deeper line, or brackets still open) is the code block it is,
## an off GDScript row; any other line is read through the same statement reading every action uses,
## and must come back as an action.
static func _off_actions_at(lines: PackedStringArray, index: int, depth: int, reverse_entries: Array, in_loop: bool) -> Dictionary:
	var indent: String = "\t".repeat(depth)
	var prefix: String = indent + EventSheetCompiler.OFF_CELL_PREFIX
	var statements: PackedStringArray = PackedStringArray()
	var cursor: int = index
	while cursor < lines.size() and lines[cursor].begins_with(prefix):
		statements.append(lines[cursor].substr(prefix.length()))
		cursor += 1
	if statements.is_empty():
		return {}
	# The run with the prefix taken away, at this depth: what the family and bracket readings ask.
	var plain: PackedStringArray = PackedStringArray()
	for statement: String in statements:
		plain.append(indent + statement if not statement.is_empty() else "")
	var read_back: Array = []
	var at: int = 0
	while at < statements.size():
		var claimed: Dictionary = _claimed_run(plain, at, depth)
		if not claimed.is_empty() and int(claimed["consumed"]) > 0:
			read_back.append(_matched_spelling_action(claimed, [0]))
			at += int(claimed["consumed"])
			continue
		var block_end: int = at
		var ahead: int = at + 1
		while ahead < statements.size() and (statements[ahead].is_empty() or statements[ahead].begins_with("\t")):
			# A blank line belongs to the block while a line of it still follows.
			if not statements[ahead].is_empty():
				block_end = ahead
			ahead += 1
		block_end = maxi(block_end, mini(_bracket_run_close(plain, at), statements.size() - 1))
		if block_end > at:
			var block: RawCodeRow = RawCodeRow.new()
			block.code = "\n".join(statements.slice(at, block_end + 1))
			var as_match: Array = _parse_body(plain.slice(at, block_end + 1), 0, depth, "", "", "", "", reverse_entries, true, in_loop).get("rows", []) \
					if block.code.begins_with("match ") else []
			var is_match: bool = as_match.size() == 1 and as_match[0] is EventRow and as_match[0].actions.size() == 1 and as_match[0].actions[0] is MatchRow
			read_back.append(as_match[0].actions[0] if is_match else block)
			at = block_end + 1
			continue
		var holder: EventRow = EventRow.new()
		var unread: PackedStringArray = PackedStringArray()
		_consume_action_line(holder, statements[at], 0, unread, reverse_entries, in_loop, [0])
		_flush_raw(holder, unread, [0])
		if holder.actions.size() != 1 or not (holder.actions[0] is ACEAction):
			return {}
		read_back.append(holder.actions[0])
		at += 1
	for read: Variant in read_back:
		read.set("enabled", false)
	return {"actions": read_back, "consumed": cursor - index}


## A comment row whose every line opens on the `@off: ` the compiler writes for a comment row that
## is off (in a sheet that is its own .gd) is that row, off: the prefix comes away and the row is
## switched off. Only for the ordinary `# ` marker, the one that write uses. Any other note is untouched.
static func _take_off_note(note: CommentRow) -> void:
	if note == null or not note.source_marker.is_empty():
		return
	var prefix: String = EventSheetCompiler.OFF_CELL_PREFIX.trim_prefix("# ")
	var kept: PackedStringArray = PackedStringArray()
	for note_line: String in note.text.split("\n"):
		if not note_line.begins_with(prefix):
			return
		kept.append(note_line.substr(prefix.length()))
	if "\n".join(kept).strip_edges().is_empty():
		return
	note.text = "\n".join(kept)
	note.enabled = false


## True when an event holds an action (or a GDScript row or a match) that is off, and nothing beside such rows but notes.
static func _only_off_actions(event: EventRow) -> bool:
	var any_off: bool = false
	for action: Variant in event.actions:
		if not (action is ACEAction or action is RawCodeRow or action is MatchRow or action is CommentRow) or (bool(action.get("enabled")) and not action is CommentRow):
			return false
		any_off = any_off or not action is CommentRow
	return any_off


## True when the line at `index` is the header an OFF_ROW_MARKER is written above: an `if` or `elif`
## at this depth that opens on the false guard. Anything else under the marker reads it as the
## comment it would otherwise be.
static func _heads_off_block(lines: PackedStringArray, index: int, depth: int) -> bool:
	var indent: String = "\t".repeat(depth)
	if index >= lines.size() or not lines[index].begins_with(indent):
		return false
	var wrapped: Dictionary = _wrapped_block_header(lines, index, depth)
	var head: String = lines[index].substr(depth) if wrapped.is_empty() else str(wrapped["text"])
	var guard: String = EventSheetCompiler.OFF_GROUP_GUARD
	for keyword: String in ["if ", "elif "]:
		if head.begins_with(keyword + guard + ":") or head.begins_with(keyword + guard + " and "):
			return head.ends_with(":") or str(trailing_note_of(head).get("code", "")).ends_with(":") \
					or not _inline_block_split(head).is_empty()
	return false


## The body of a block written on its header's line, as the lines it would be under it. An action that is
## off there is written behind a `pass`, which comes away again with it.
static func _inline_body_lines(body: String, indent: String) -> PackedStringArray:
	var off_lead: String = (EventSheetCompiler.OFF_ON_ONE_LINE + EventSheetCompiler.OFF_CELL_PREFIX).strip_edges(true, false)
	if body.begins_with(off_lead):
		return PackedStringArray([indent + EventSheetCompiler.OFF_CELL_PREFIX + body.substr(off_lead.length()), indent + "pass"])
	return PackedStringArray([indent + body])


## A loop that is off is written whole under `if false:`, which reads as an event with no condition around the
## loop. When that one loop is all the event holds, the event is the loop: it takes its filters and rows.
static func _take_off_loop(event: EventRow) -> void:
	if not event.actions.is_empty() or event.sub_events.size() != 1 or not event.sub_events[0] is EventRow:
		return
	var loop: EventRow = event.sub_events[0]
	if loop.pick_filters.is_empty() or not loop.conditions.is_empty() or not loop.enabled or loop.has_meta("__source_body_blanks"):
		return
	event.pick_filters = loop.pick_filters
	event.actions = loop.actions
	event.sub_events = loop.sub_events
	for key: StringName in loop.get_meta_list():
		event.set_meta(key, loop.get_meta(key))


## `expression` with the false guard of an event that is off taken from its front - and, inside a
## group, the group's own guard after it - unwrapping the brackets the compiler puts around an Or list
## behind a guard. The group's guard stays when no group is named (an `elif` row), exactly as the
## compiler wrote it.
static func _without_off_guard(expression: String, slug: String) -> String:
	var guard: String = EventSheetCompiler.OFF_GROUP_GUARD
	var group_guard: String = str(_group_runs_on.get(slug, "")) if not slug.is_empty() else ""
	if not group_guard.is_empty() and (expression == guard + " and " + group_guard or expression.begins_with(guard + " and " + group_guard + " and ")):
		guard += " and " + group_guard
	if expression == guard:
		return ""
	if not expression.begins_with(guard + " and "):
		return expression
	var rest: String = expression.substr(guard.length() + 5)
	if not group_guard.is_empty() and not guard.ends_with(group_guard):
		return rest
	if rest.begins_with("(") and rest.ends_with(")") and _split_top_level(rest, " or ").size() == 1:
		var inner: String = rest.substr(1, rest.length() - 2)
		if _split_top_level(inner, " or ").size() > 1:
			return inner
	return rest


## The region fence at `index` when it belongs to a group, as {row, consumed}, or {} when it does not.
## The compiler writes a group's fences inside the trigger function, at the indent of the group's
## events: an opener just before the `# @group:` tag of the event it wraps, a closer just after the
## grouped event it ends on. Any other fence (one a person typed in a function) is left to the body.
static func _grouped_fence_at(lines: PackedStringArray, index: int, depth: int, rows: Array) -> Dictionary:
	var claim: Dictionary = _fence_claim(lines, index, depth)
	if claim.is_empty():
		return {}
	var slug: String = ""
	if bool((claim["fields"] as Dictionary).get("is_end", false)):
		if not rows.is_empty() and (rows.back() as Object).has_meta("__group_slug"):
			slug = str((rows.back() as Object).get_meta("__group_slug"))
	else:
		var ahead: int = index + int(claim["consumed"])
		while ahead < lines.size():
			var ahead_rest: String = lines[ahead].substr(depth) if lines[ahead].begins_with("\t".repeat(depth)) else ""
			if ahead_rest.begins_with("# @group:"):
				slug = ahead_rest.substr(9)
				break
			var next_fence: Dictionary = _fence_claim(lines, ahead, depth)
			if next_fence.is_empty() or bool((next_fence["fields"] as Dictionary).get("is_end", false)):
				break
			ahead += int(next_fence["consumed"])
	if slug.is_empty():
		return {}
	var fence: CustomBlockRow = CustomBlockRow.new()
	fence.kind_id = EventSheetRegionFacts.KIND_ID
	fence.fields = claim["fields"]
	fence.set_meta("__group_slug", slug)
	return {"row": fence, "consumed": claim["consumed"]}


## The region kind's own claim on the fence at `index`, read one indent level in ({} when none).
static func _fence_claim(lines: PackedStringArray, index: int, depth: int) -> Dictionary:
	var indent: String = "\t".repeat(depth)
	var dedented: PackedStringArray = PackedStringArray()
	for offset: int in range(2):
		if index + offset >= lines.size() or not lines[index + offset].begins_with(indent):
			break
		var dedented_line: String = lines[index + offset].substr(depth)
		if dedented_line.begins_with("\t"):
			break
		dedented.append(dedented_line)
	if dedented.is_empty():
		return {}
	var kind: EventSheetBlockKind = EventSheetBlockRegistry.get_kind(EventSheetRegionFacts.KIND_ID)
	return {} if kind == null else kind.lift(dedented, 0)


## Stamps a pending `# @group:<slug>` breadcrumb onto a freshly lifted event (any row kind -
## conditioned, loop, match-carrier, or plain action collector) and consumes it. Returns the new
## pending value ("" when stamped) so call sites stay one line: `pending = _stamp_group(row, pending)`.
static func _stamp_group(event: EventRow, pending_group_slug: String) -> String:
	if event == null or pending_group_slug.is_empty():
		return pending_group_slug
	event.set_meta("__group_slug", pending_group_slug)
	return ""


## Parses a match's dedented branch lines (patterns at column 0, bodies one tab deeper) into structured
## MatchCases (pattern + a RawCodeRow body dedented one more tab). Returns [] - so the caller keeps the
## verbatim branches_text - unless the parse is clean AND re-emitting the cases reproduces the branch lines
## byte-for-byte (the verify-lift gate: a case body compiles at pattern-indent + one tab, exactly where the
## branch line sat, so a structured re-emit equals the raw one, and the whole-match round-trip is preserved).
static func _structure_match_cases(branch_lines: PackedStringArray) -> Array[MatchCase]:
	var cases: Array[MatchCase] = []
	var current_case: MatchCase = null
	var current_body: PackedStringArray = PackedStringArray()
	for line: String in branch_lines:
		if not line.begins_with("\t"):
			# A pattern line at column 0; it must end with ":" to be a branch head.
			if not line.ends_with(":"):
				return []
			if current_case != null:
				_finish_match_case(current_case, current_body)
				current_body = PackedStringArray()
			current_case = MatchCase.new()
			current_case.pattern = line.substr(0, line.length() - 1)
			cases.append(current_case)
		else:
			if current_case == null:
				return []  # a body line before any pattern - not a clean case list
			current_body.append(line.substr(1))  # dedent one tab, relative to its pattern
	if current_case != null:
		_finish_match_case(current_case, current_body)
	if cases.is_empty():
		return []
	# Every branch must carry a body (a match arm is never empty in real code) and re-emitting the cases must
	# reproduce the exact branch lines - otherwise fall back to the verbatim text so the round-trip is safe.
	for match_case: MatchCase in cases:
		if (match_case.events as Array).is_empty():
			return []
	if _reconstruct_match_branches(cases) != "\n".join(branch_lines):
		return []
	return cases


static func _finish_match_case(match_case: MatchCase, body: PackedStringArray) -> void:
	if body.is_empty():
		return
	match_case.events = _statement_rows(body)


## Rebuilds the dedented branch-line text from structured cases (the inverse of _structure_match_cases): each
## `pattern:` line plus its body re-indented one tab. Used only to verify a structured lift is lossless.
static func _reconstruct_match_branches(cases: Array[MatchCase]) -> String:
	var out: PackedStringArray = PackedStringArray()
	for match_case: MatchCase in cases:
		out.append(match_case.pattern + ":")
		for item: Variant in match_case.events:
			if item is RawCodeRow:
				for code_line: String in (item as RawCodeRow).code.split("\n"):
					out.append("\t" + code_line)
	return "\n".join(out)


## Folds a parsed block body into its event: a LEADING plain collector's statements become the event's
## actions, every conditioned/chained/loop row becomes a sub-event, and a plain collector that appears
## AFTER a block becomes a condition-less sub-event too. The emitter sequences actions-then-(blocks
## interleaved with condition-less collectors) at the parent's body depth, so `do A; if C: D; do E` reads
## as actions=[A] + sub_events=[if C -> D, condition-less -> E] and re-emits byte-exact - a post-block
## statement no longer collapses the whole block to a verbatim cell. The byte-verify still gates it.
static func _adopt_block_body(block_event: EventRow, inner_rows: Array) -> bool:
	var cursor: int = 0
	if cursor < inner_rows.size() and _is_plain_collector(inner_rows[cursor] as EventRow):
		for action: Variant in (inner_rows[cursor] as EventRow).actions:
			block_event.actions.append(action)
		cursor += 1
	while cursor < inner_rows.size():
		# A note written between two branches of a chain stays where it was, among the sub-events.
		if inner_rows[cursor] is CommentRow:
			block_event.sub_events.append(inner_rows[cursor])
			cursor += 1
			continue
		var child: EventRow = inner_rows[cursor] as EventRow
		if child == null:
			return false
		# An empty plain collector can't arise from _parse_body (collectors are created lazily on a
		# consumed statement); bail defensively rather than emit a stray no-op sub-event.
		if _is_plain_collector(child) and child.actions.is_empty() and child.sub_events.is_empty():
			return false
		block_event.sub_events.append(child)
		cursor += 1
	return true


## A "plain collector" holds only the loose statements between blocks - no conditions, no loop
## wrapper, no else-chain. A pick_filter-bearing loop row is NOT plain (its body belongs in
## sub_events, and its wrapper must survive _adopt_block_body / the _lift_function empty-row drop).
## A connect lambda read in place is not one either: it is an event of its own, trigger and all.
static func _is_plain_collector(event: EventRow) -> bool:
	return event != null and event.conditions.is_empty() and event.pick_filters.is_empty() \
		and event.else_mode == EventRow.ElseMode.NONE and not event.has_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META)


## The sibling-isolation inverse: a lifted per-frame handler may contain fire-and-forget
## dispatcher calls (`_event_<uid>_async(delta)`) whose bodies live in split-out coroutine
## funcs. Each call statement is replaced by the lift of its func's body (as an event of
## this handler's trigger, uid restored), and the func is marked consumed. A call whose
## func is missing stays a plain statement; the byte-verify gates whatever this produces.
static func _inline_async_events(lift_events: Array, handler_header: String, async_funcs: Dictionary, connections: Dictionary, inlined_async_uids: Dictionary) -> Array:
	var call_regex: RegEx = RegEx.create_from_string("^_event_([A-Za-z0-9_]+)_async\\(delta\\)$")
	var out: Array = []
	for event_entry: Variant in lift_events:
		var row: EventRow = event_entry as EventRow
		# Only a plain collector row (no conditions, no chain, no loop) can hold the calls.
		if row == null or not row.conditions.is_empty() or row.else_mode != EventRow.ElseMode.NONE or not row.pick_filters.is_empty():
			out.append(event_entry)
			continue
		var rebuilt_actions: Array = []
		var emitted_inline: bool = false
		for action_item: Variant in row.actions:
			# The dispatcher call usually reverse-matches as a Call Function ACE
			# ("{function_name}({args})") rather than staying a raw statement.
			if action_item is ACEAction and (action_item as ACEAction).ace_id == "CallFunction":
				var called: String = str((action_item as ACEAction).params.get("function_name", ""))
				var call_args: String = str((action_item as ACEAction).params.get("args", ""))
				var name_match: RegExMatch = RegEx.create_from_string("^_event_([A-Za-z0-9_]+)_async$").search(called)
				if name_match != null and call_args == "delta" and async_funcs.has(name_match.get_string(1)):
					var inlined_from_call: EventRow = _lift_async_func_event(str(async_funcs[name_match.get_string(1)]), handler_header, connections, name_match.get_string(1))
					if inlined_from_call != null:
						if not rebuilt_actions.is_empty():
							out.append(_collector_like(row, rebuilt_actions, PackedStringArray()))
							rebuilt_actions = []
						out.append(inlined_from_call)
						emitted_inline = true
						inlined_async_uids[name_match.get_string(1)] = true
						continue
			if not (action_item is RawCodeRow):
				rebuilt_actions.append(action_item)
				continue
			var pending_lines: PackedStringArray = PackedStringArray()
			for raw_line: String in (action_item as RawCodeRow).code.split("\n"):
				var call_match: RegExMatch = call_regex.search(raw_line)
				var inlined: EventRow = null
				if call_match != null and async_funcs.has(call_match.get_string(1)):
					inlined = _lift_async_func_event(str(async_funcs[call_match.get_string(1)]), handler_header, connections, call_match.get_string(1))
				if inlined == null:
					pending_lines.append(raw_line)
					continue
				# Flush statements collected before the call as their own collector row,
				# then splice the inlined event - order preserved exactly.
				if not pending_lines.is_empty() or not rebuilt_actions.is_empty():
					out.append(_collector_like(row, rebuilt_actions, pending_lines))
					rebuilt_actions = []
					pending_lines = PackedStringArray()
				out.append(inlined)
				emitted_inline = true
				inlined_async_uids[call_match.get_string(1)] = true
			if not pending_lines.is_empty():
				for residue: RawCodeRow in _statement_rows(pending_lines):
					rebuilt_actions.append(residue)
		if not emitted_inline:
			out.append(event_entry)
		elif not rebuilt_actions.is_empty():
			out.append(_collector_like(row, rebuilt_actions, PackedStringArray()))
	return out


## A collector row cloned from `like` (same trigger identity) holding the given actions
## plus an optional trailing raw statement block.
static func _collector_like(like: EventRow, actions: Array, extra_lines: PackedStringArray) -> EventRow:
	var collector: EventRow = _make_event(like.trigger_id, like.trigger_provider_id, like.trigger_args, like.trigger_source_path)
	for action_item: Variant in actions:
		collector.actions.append(action_item)
	if not extra_lines.is_empty():
		for extra_row: RawCodeRow in _statement_rows(extra_lines):
			collector.actions.append(extra_row)
	return collector


## Lifts one split-out coroutine's body as a single event of the handler's trigger, with
## the split uid restored so re-emission regenerates the same func name. Returns null when
## the body doesn't lift to exactly one event (the caller keeps the call verbatim then).
static func _lift_async_func_event(func_code: String, handler_header: String, connections: Dictionary, uid: String) -> EventRow:
	var func_lines: PackedStringArray = func_code.split("\n")
	var faked: PackedStringArray = PackedStringArray([handler_header])
	for line_index: int in range(1, func_lines.size()):
		faked.append(func_lines[line_index])
	var lift: Dictionary = _lift_function(faked, connections, true)
	if not bool(lift.get("ok", false)):
		return null
	var events: Array = lift.get("events", [])
	if events.size() != 1 or not (events[0] is EventRow):
		return null
	(events[0] as EventRow).event_uid = uid
	return events[0]


## The one filter term a loop's first two lines place over it - `if not ((<expression>)):` and, under it,
## `continue` - as the Expression Is True condition it was written from, or null when the lines are
## anything else. The brackets must be ONE group round the whole expression: `((a) and b)` is two terms
## and stays as the block it reads as today.
static func _loop_filter_term(lines: PackedStringArray, at: int, depth: int) -> ACECondition:
	if at + 1 >= lines.size():
		return null
	var head: String = "\t".repeat(depth) + "if not (("
	if not lines[at].begins_with(head) or not lines[at].ends_with(")):"):
		return null
	if lines[at + 1] != "\t".repeat(depth + 1) + "continue":
		return null
	var inner: String = lines[at].substr(head.length(), lines[at].length() - head.length() - 3)
	if inner.is_empty() or inner.strip_edges() != inner:
		return null
	# The two outer brackets belong together: scanning the text between them, the depth never dips below 0.
	var level: int = 0
	var in_text: String = ""
	for character: String in inner:
		if in_text.is_empty():
			if character == "\"" or character == "'":
				in_text = character
			elif character == "(" or character == "[" or character == "{":
				level += 1
			elif character == ")" or character == "]" or character == "}":
				level -= 1
				if level < 0:
					return null
		elif character == in_text:
			in_text = ""
	if level != 0 or not in_text.is_empty():
		return null
	var term: ACECondition = ACECondition.new()
	term.provider_id = "Core"
	term.ace_id = "ExpressionIsTrue"
	term.codegen_template = "{expr}"
	term.params = {"expr": inner}
	return term


## Builds the PickFilter for a `for`/`while` header (already stripped to this depth, trailing `:`).
## `while EXPR:` → WHILE (no loop variable). `for X in EXPR:` → REPEAT when EXPR is a pure
## `range(...)` call, else EXPRESSION (`X` is kept verbatim, so tuple targets like `k, v` survive).
## Mirrors _emit_pick_filters / _pick_collection_expression so the minimal loop (predicate, order-by,
## first-N and frame-spread all left at their empty/zero defaults) round-trips byte-identically.
static func _loop_pick_filter(rest: String, is_while: bool) -> PickFilter:
	var pick: PickFilter = PickFilter.new()
	if is_while:
		pick.collection_kind = PickFilter.CollectionKind.WHILE
		pick.collection_value = rest.substr(6, rest.length() - 7)  # strip "while " and trailing ":"
		pick.iterator_name = ""  # a while loop has no loop variable (the emitter ignores it)
		return pick
	var header: String = rest.substr(4, rest.length() - 5)  # strip "for " and ":" -> "X in EXPR"
	var split_at: int = header.find(" in ")
	pick.iterator_name = header.substr(0, split_at)
	var collection: String = header.substr(split_at + 4)
	if _is_pure_range(collection):
		pick.collection_kind = PickFilter.CollectionKind.REPEAT
		pick.collection_value = collection.substr(6, collection.length() - 7)  # the args inside range(...)
	else:
		pick.collection_kind = PickFilter.CollectionKind.EXPRESSION
		pick.collection_value = collection
	return pick


## Turns a lifted `while not L.is_empty():` into a DRAIN loop when its body's first statement takes from
## that same list: `var name = L.pop_front()` (or pop_back), typed or not. `take_line` is that statement
## with its indentation still on, and `body_depth` the tabs it must carry - a line deeper or shallower is
## not the loop's first statement. Returns true when the loop was claimed; the pick is changed only then.
static func _lift_drain_loop(pick: PickFilter, take_line: String, body_depth: int) -> bool:
	if pick.collection_kind != PickFilter.CollectionKind.WHILE:
		return false
	if _drain_header_probe == null:
		_drain_header_probe = RegEx.create_from_string("^not (?<list>" + EventForgeStackLift.LIST + ")\\.is_empty\\(\\)$")
		_drain_take_probe = RegEx.create_from_string("^var (?<name>[A-Za-z_][A-Za-z0-9_]*)(?:: (?<type>[A-Za-z_][A-Za-z0-9_.]*(?:\\[[^\\]]*\\])?))? = (?<list>" \
			+ EventForgeStackLift.LIST + ")\\.(?<end>pop_front|pop_back)\\(\\)$")
	var header: RegExMatch = _drain_header_probe.search(pick.collection_value)
	var prefix: String = "\t".repeat(body_depth)
	if header == null or not take_line.begins_with(prefix) or take_line.substr(prefix.length()).begins_with("\t"):
		return false
	var take: RegExMatch = _drain_take_probe.search(take_line.substr(prefix.length()))
	if take == null or take.get_string("list") != header.get_string("list"):
		return false
	pick.collection_kind = PickFilter.CollectionKind.DRAIN_FRONT if take.get_string("end") == "pop_front" \
		else PickFilter.CollectionKind.DRAIN_BACK
	pick.collection_value = header.get_string("list")
	pick.iterator_name = take.get_string("name")
	pick.iterator_type = take.get_string("type")
	return true


static var _drain_header_probe: RegEx = null
static var _drain_take_probe: RegEx = null


## True only when EXPR is exactly a `range(...)` call whose opening paren closes at the final
## character, so it round-trips through REPEAT. `range(5) + 1` is NOT pure (stays EXPRESSION).
static func _is_pure_range(expr: String) -> bool:
	# Needs at least one char between the parens - a bare `range()` is invalid GDScript and would
	# classify as a Repeat with an empty count; let it stay EXPRESSION (still round-trips verbatim).
	if expr.length() <= 7 or not expr.begins_with("range(") or not expr.ends_with(")"):
		return false
	var depth: int = 0
	for i in range(5, expr.length()):
		var c: String = expr[i]
		if c == "(":
			depth += 1
		elif c == ")":
			depth -= 1
			if depth == 0:
				return i == expr.length() - 1
	return false


## True when this line is one of the connects the connection map already claimed - the only ones a
## lifted `_ready` may drop, because only those come back when the handler they wire re-emits.
static func _is_known_connect_line(line: String, connections: Dictionary) -> bool:
	var parsed: Dictionary = _parse_connect_line(line)
	if parsed.is_empty():
		return false
	var claimed: Variant = connections.get(str(parsed["handler"]))
	return claimed is Dictionary and str((claimed as Dictionary).get("line", "")) == line


# Compiled once and shared: the canvas asks this of every function card it paints.
static var _await_beat_regex: RegEx = null


## The seconds a function body loops on when it IS the await spelling of a repeating beat - a body
## whose first two statements are `while true:` and `await get_tree().create_timer(X).timeout`.
## "" for every other body, so nothing else is ever claimed.
##
## THE ONE SPELLING OF THAT SHAPE, because two readers ask about it and they have to agree: the lift
## leaves such a function verbatim (it is a beat, not a helper - its header is a trigger rather than
## a name), and the canvas titles that verbatim card with the beat. Spelled twice, the two would
## drift into a function that lifts here and then reads as a helper there.
static func await_beat_seconds(code: String) -> String:
	var lines: PackedStringArray = code.split("\n")
	var header_index: int = -1
	for index: int in range(lines.size()):
		var text: String = lines[index].strip_edges()
		if text.is_empty():
			continue
		if not text.begins_with("func ") and not text.begins_with("static func "):
			return ""
		header_index = index
		break
	if header_index < 0:
		return ""
	var body: PackedStringArray = PackedStringArray()
	for index: int in range(header_index + 1, lines.size()):
		if not lines[index].strip_edges().is_empty():
			body.append(lines[index].strip_edges())
	if body.size() < 2 or body[0] != "while true:":
		return ""
	# A beat is a function nothing hands anything to; one that takes a parameter is a helper that
	# loops, and reads as the function it is.
	var beat_head: String = lines[header_index].strip_edges()
	if not beat_head.contains("()"):
		return ""
	if _await_beat_regex == null:
		_await_beat_regex = RegEx.new()
		if _await_beat_regex.compile("^await get_tree\\(\\)\\.create_timer\\((.+)\\)\\.timeout$") != OK:
			return ""
	var await_match: RegExMatch = _await_beat_regex.search(body[1])
	if await_match == null:
		return ""
	return await_match.get_string(1).strip_edges()


## The plain function names the file under lift declares, so a call to one of them can be read as the
## call it is. Filled once per file, before any line is matched; empty for a paste with no functions
## in it, which simply leaves the vocabulary to answer as it always did.
static var _own_function_names: Dictionary = {}


## The prefix the compiler's own SHARED HELPERS carry - the aimed-floor ray, the 2D point query, the
## tile lookups, the scene-trust reading. A file that uses one of those rows carries its definition,
## because that is how a shared helper reaches the file at all, and it is emphatically NOT the
## author's own function: the rule below exists so `restart()` beside a hand-written `func restart()`
## reads as the author's call rather than as a particle verb, and a definition the compiler wrote for
## a row is the opposite case. Left in, every helper-backed row in every emitted file would read as
## "Call function __eventsheets_…" instead of as the sentence that wrote it. The bytes are identical
## either way - only the words move - which is exactly why the words are worth getting right.
## THE COMPILER'S OWN CONSTANT, not a second copy of the spelling. The prefix is the emitter's, and
## the day it changes there must be nothing here to change with it.
const SHARED_HELPER_PREFIX := EventSheetCompiler.SHARED_HELPER_PREFIX


## Notes the file's own function headers. Every `func name(` at the top level of the source, whether
## or not that function itself goes on to lift - except the compiler's shared helpers, for the
## reason the prefix above gives.
static func _note_own_functions(source: String) -> void:
	_own_function_names.clear()
	var header: RegEx = RegEx.create_from_string("^(?:static )?func ([A-Za-z_][A-Za-z0-9_]*)\\(")
	for line: String in source.split("\n"):
		var found: RegExMatch = header.search(line)
		if found != null and not found.get_string(1).begins_with(SHARED_HELPER_PREFIX):
			_own_function_names[found.get_string(1)] = true


## The names the file under lift puts the answer of a ray cast in, `self.` left off. Filled once per file.
static var _ray_result_names: Dictionary = {}
static var _ray_result_regex: RegEx = null


static func _note_ray_results(source: String) -> void:
	_ray_result_names.clear()
	if not source.contains("intersect_ray("):
		return
	if _ray_result_regex == null:
		_ray_result_regex = RegEx.create_from_string("(?m)^[ \\t]*(?:var[ \\t]+)?(?:self\\.)?([\\w.]+)[ \\t]*(?::[ \\t]*\\w+[ \\t]*)?:?=[^=\\n][^\\n]*\\bintersect_ray\\(")
	for found: RegExMatch in _ray_result_regex.search_all(source):
		_ray_result_names[found.get_string(1)] = true


## name -> the kinds the file under lift declares it as or makes it with. Filled once per file, and only for a
## file with a line that AStarGrid2D, AStar2D and AStar3D all have.
static var _declared_kinds: Dictionary = {}


static func _note_declared_kinds(source: String) -> void:
	_declared_kinds.clear()
	if not source.contains(".set_point_weight_scale("):
		return
	var declared: RegEx = RegEx.create_from_string("\\b(\\w+)[ \\t]*(?::[ \\t]*(\\w+(?:\\[[^\\]\\n]*\\])?)|:?=[ \\t]*(\\w+)\\.new\\()")
	for found: RegExMatch in declared.search_all(source):
		(_declared_kinds.get_or_add(found.get_string(1), []) as Array).append(found.get_string(2) + found.get_string(3))


## Whether `grid.set_point_weight_scale(cell, cost)` can be about a cell of a grid. A cell is never a whole
## number, and `grid` is not one where the file says it is something else, such as an AStar2D, whose points
## have numbers. A name the file says nothing about may be one.
static func _names_a_grid_cell(params: Dictionary) -> bool:
	if str(params.get("cell", "")).strip_edges().is_valid_int():
		return false
	var kinds: Array = _declared_kinds.get(str(params.get("grid", "")).trim_prefix("self.").get_slice("[", 0), [])
	return kinds.is_empty() or (str(kinds).contains("AStarGrid2D") and not str(kinds).contains("AStar2D") and not str(kinds).contains("AStar3D"))


## True when the line is a bare call to one of this file's own functions - `restart()`, `heal(5)` -
## and nothing else. A receiver in front of it (`$Timer.restart()`) is a call on something else and
## is left to the vocabulary, which is what knows about other objects.
static func _is_own_function_call(line: String) -> bool:
	if _own_function_names.is_empty():
		return false
	var call: RegEx = RegEx.create_from_string("^([A-Za-z_][A-Za-z0-9_]*)\\((.*)\\)$")
	var found: RegExMatch = call.search(line.strip_edges())
	# The bracket that opens the call must be the one the line ends on: `_make().add_child(x)` calls a method on
	# the answer of the file's own function, which is a call of that method and not of the function.
	return found != null and _own_function_names.has(found.get_string(1)) \
		and _bracket_closes_at_end(line.strip_edges(), found.get_string(1).length())


## Whether any of these lifted rows is an event on one named trigger. Asked of a `_ready` lift, whose
## rows may now be a mixture: its own OnReady body, and one event per connect lambda it wired.
static func _has_trigger(events: Array, trigger_id: String) -> bool:
	for event: Variant in events:
		if event is EventRow and (event as EventRow).trigger_id == trigger_id:
			return true
	return false


static func _make_event(trigger_id: String, trigger_provider: String = "Core", trigger_args: String = "", trigger_source: String = "") -> EventRow:
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = trigger_provider
	event.trigger_id = trigger_id
	event.trigger_args = trigger_args
	event.trigger_source_path = trigger_source
	return event


## Splits a joined expression on a TOP-LEVEL separator (" and ", " or ", ", ") only - ignoring the
## separator inside (), [], {} or a string literal - so a compound term like `f(a and b)`, `x == "a or b"`,
## `not (a and b)`, or a typed collection `Dictionary[String, int]` stays ONE piece. The naive
## String.split(sep) fragmented these into garbage; each piece still round-tripped when rejoined, but the
## structure was nonsense.
static func _split_top_level(expression: String, sep: String) -> PackedStringArray:
	var parts: PackedStringArray = PackedStringArray()
	var depth: int = 0
	var in_string: bool = false
	var quote: String = ""
	var start: int = 0
	var i: int = 0
	var n: int = expression.length()
	var sep_len: int = sep.length()
	while i < n:
		var c: String = expression[i]
		if in_string:
			if c == "\\":
				i += 2  # skip the escaped char, whatever it is
				continue
			if c == quote:
				in_string = false
			i += 1
			continue
		if c == "\"" or c == "'":
			in_string = true
			quote = c
		elif c == "(" or c == "[" or c == "{":
			depth += 1
		elif c == ")" or c == "]" or c == "}":
			depth -= 1
		elif depth == 0 and c == sep[0] and expression.substr(i, sep_len) == sep:
			parts.append(expression.substr(start, i - start))
			i += sep_len
			start = i
			continue
		i += 1
	parts.append(expression.substr(start))
	return parts


## Splits a joined condition expression into terms and reverse-matches every term (supporting `not (...)`
## negation), setting the event's AND/OR condition_mode. All terms must match or the lift fails - though
## the generic Expression Is True condition (bare {expr}) catches any term no specific ACE claims.
## Top-level ` or ` splits FIRST (matching GDScript, where `or` binds loosest): any ` or ` at the top
## makes an event-sheet "Or block" whose terms keep their inner `and`s whole, and only a pure-AND
## expression splits on ` and ` into AND'd conditions.
static func _parse_conditions(expression: String, event: EventRow, reverse_entries: Array, scope_trigger: String = "") -> bool:
	# Precedence-correct split order: `or` binds LOOSEST in GDScript, so `a and b or c`
	# means `(a and b) or c` - split top-level ` or ` FIRST (an OR block whose terms keep
	# their inner `and`s whole), and only a pure-AND expression splits on ` and `. The old
	# and-first order lifted the mixed form as `a AND (b or c)`: the bytes round-tripped,
	# but the reconstructed structure was semantically wrong, so editing a condition in
	# the reopened sheet emitted different runtime behavior than the source expressed.
	# A family may claim the WHOLE expression rather than a term of it. Asked before the split, so a
	# claim wins over the halves it is made of; when nobody claims it, nothing about the split changes.
	var whole: Dictionary = _matched_whole_condition_spelling(expression)
	if not whole.is_empty():
		var whole_condition: ACECondition = ACECondition.new()
		whole_condition.provider_id = str(whole.get("provider", ""))
		whole_condition.ace_id = CollisionEdges.for_class(str(whole.get("ace_id", "")), _lift_host_class)
		whole_condition.params = whole.get("params", {})
		whole_condition.codegen_template = str(whole.get("template", ""))
		event.conditions.append(whole_condition)
		return true
	var terms: PackedStringArray = _split_top_level(expression, " or ")
	if terms.size() > 1:
		event.condition_mode = EventRow.ConditionMode.OR
	else:
		terms = _split_top_level(expression, " and ")
	for term: String in terms:
		var negated: bool = false
		var candidate: String = term
		# A condition that is off, in a sheet that is its own .gd, is written as a term whose answer
		# it cannot change (the compiler's _off_condition_term): read back as that condition, off.
		var off_condition: String = _off_condition_inside(candidate, event.condition_mode == EventRow.ConditionMode.OR)
		if not off_condition.is_empty():
			candidate = off_condition
		if candidate.begins_with("not (") and candidate.ends_with(")") and _bracket_closes_at_end(candidate, 4):
			negated = true
			candidate = candidate.substr(5, candidate.length() - 6)
		# `not route(...)` is There Is A Route turned round; the same test keeps its short spelling.
		var bare_not: bool = candidate.begins_with("not __eventsheets_grid_route(") and PlainNegation.is_plain(candidate.substr(4))
		if bare_not:
			negated = true
			candidate = candidate.substr(4)
		var matched: Dictionary = _matched_condition_spelling(candidate)
		if matched.is_empty():
			matched = EventForgePackSpellings.match_condition(candidate)
		if matched.is_empty():
			matched = _match_entry(candidate, reverse_entries, "condition", true, scope_trigger)
		if matched.is_empty():
			return false
		var condition: ACECondition = ACECondition.new()
		# `not bag.is_empty()` is the question about `bag` turned round, not one about something called `not bag`.
		var emptied: String = str((matched.get("params", {}) as Dictionary).get("var_name", ""))
		if not negated and str(matched.get("ace_id", "")) in ["DictIsEmpty", "ArrayIsEmpty"] \
				and emptied.begins_with("not ") and PlainNegation.is_plain(emptied.substr(4)):
			(matched["params"] as Dictionary)["var_name"] = emptied.substr(4)
			negated = true
			condition.plain_negation = true
		condition.provider_id = str(matched.get("provider", ""))
		condition.ace_id = str(matched.get("ace_id", ""))
		condition.params = matched.get("params", {})
		condition.codegen_template = str(matched.get("template", ""))
		condition.negated = negated
		condition.plain_negation = condition.plain_negation or bare_not
		# Both spellings of an inverted comparison are the SAME row: `not (hp <= 0)` lifts to the
		# comparison with the invert on, reading `hp > 0` exactly as a file that wrote the short form
		# does, so the Compare dialog, the operator glyphs and the invert toggle all still apply. The
		# file's own spelling is remembered on the row, because the compiler writes the opposite
		# operator by default and re-emitting the short form here would lose the byte gate.
		condition.negation_wrapped = negated and not _flips_when_inverted(matched).is_empty()
		condition.folds_literals = bool(matched.get("folds_literals", false))
		if not off_condition.is_empty():
			condition.enabled = false
		event.conditions.append(condition)
	return true


## True when the bracket opened at `open` in `text` is the one that closes the text's last character, so
## `not (a or b)` is one negated group and `not (x as T).y.is_empty()` - whose first bracket closes early,
## at the cast - is not. Quote-aware.
static func _bracket_closes_at_end(text: String, open: int) -> bool:
	var level: int = 0
	var quote: String = ""
	var index: int = open
	while index < text.length():
		var character: String = text[index]
		if not quote.is_empty():
			if character == "\\":
				index += 2
				continue
			if character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
		elif character == "(":
			level += 1
		elif character == ")":
			level -= 1
			if level == 0:
				return index == text.length() - 1
		index += 1
	return false


## The condition inside a term the compiler writes for a condition that is off - `(true or <it>)`,
## and among Or terms `(false and <it>)` as well - or "" when the term is not one. The brackets have
## to close at the end, so `(true or a) and (b)` is never taken apart here.
static func _off_condition_inside(term: String, among_or: bool) -> String:
	var openings: Array[String] = ["(true or "]
	if among_or:
		openings.append("(false and ")
	for opening: String in openings:
		if not term.begins_with(opening) or not term.ends_with(")"):
			continue
		var inner: String = term.substr(opening.length(), term.length() - opening.length() - 1)
		if _brackets_balance(inner):
			return inner
	return ""


## The row one condition TERM means to a family that knows what such a term is about, or {} when no
## family claims it. The same seam the action path has, and asked first for the same reason: a family
## reads the file it is lifting and the general index reads only the shape of the line.
## An event of the physics step whose ONE question is a floor edge is not a physics event that
## happens to ask about landing - it IS the landing event, and reads better as one. So its trigger is
## re-attributed to the edge trigger that gate belongs under, exactly as a picked row would carry it.
##
## Nothing about the file changes: an edge trigger compiles into the physics handler it is a moment
## of, and the gate stays the visible condition it already was, so the same three lines come back.
## Only an event whose SOLE condition is the gate is claimed - a landing check with something else
## and-ed onto it is a physics event with two questions, which is what it looks like and what it is.
static func _read_floor_edges_back(events: Array) -> void:
	for entry: Variant in events:
		if not (entry is EventRow):
			continue
		var event: EventRow = entry as EventRow
		if event.conditions.size() != 1 or not (event.conditions[0] is ACECondition):
			continue
		var gate: ACECondition = event.conditions[0] as ACECondition
		var edge_trigger: String = CollisionEdges.trigger_for_gate(gate.ace_id)
		if edge_trigger.is_empty():
			continue
		event.trigger_id = edge_trigger
		event.trigger_provider_id = gate.provider_id


## The row a WHOLE `if` expression means to a family that reads such expressions, or {} when none
## claims it. Separate from the term seam above because the question is a different one: not "what
## does this half say" but "do these halves only mean something together".
static func _matched_whole_condition_spelling(expression: String) -> Dictionary:
	for family: GDScript in SPELLING_FAMILIES:
		if not family.has_method(WHOLE_CONDITION_SPELLING_METHOD):
			continue
		var spelled: Dictionary = family.call(WHOLE_CONDITION_SPELLING_METHOD, expression)
		if not spelled.is_empty():
			return spelled
	return {}


static func _matched_condition_spelling(term: String) -> Dictionary:
	for family: GDScript in SPELLING_FAMILIES:
		if not family.has_method(CONDITION_SPELLING_METHOD):
			continue
		var spelled: Dictionary = family.call(CONDITION_SPELLING_METHOD, term)
		if not spelled.is_empty():
			return spelled
	return {}


## The flipped params of a matched condition, or {} when its ACE is not the plain `{a} {op} {b}`
## shape - which is the same question the compiler asks before writing the opposite operator.
static func _flips_when_inverted(matched: Dictionary) -> Dictionary:
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor(
		str(matched.get("provider", "")), str(matched.get("ace_id", "")))
	if descriptor == null:
		return {}
	return EventForgeACEFactory.flipped_comparison_params(descriptor.codegen_template,
		matched.get("params", {}))


## The index of the line on which a bracketed run STARTING at `start` closes, or -1 when the line
## is already balanced. Mirrors GDScript: a statement continues while `(`/`[`/`{` are open, so the
## whole run is one statement and must be kept together.
static func _bracket_run_close(lines: PackedStringArray, start: int) -> int:
	var depth: int = _bracket_delta(lines[start])
	if depth <= 0:
		return -1
	# A plain text written over several lines holds its line breaks: the lines of it count no brackets, and
	# whatever column they start at they are inside the statement.
	var quote: String = EventForgeValueLines.open_quote_after(lines[start], "")
	for scan: int in range(start + 1, lines.size()):
		depth += EventForgeConnectLambdaLift._bracket_delta(lines[scan], quote)
		quote = EventForgeValueLines.open_quote_after(lines[scan], quote)
		if depth <= 0 and quote.is_empty():
			return scan
	return -1


## A function whose head is written over several lines (`func f(a: int,` / `\t\tb: int) -> void:`), as
## {"lines": the function with its head on one line, "written": the head as the file has it}. {} when the
## head sits on one line, or cannot be read on one without changing what it says.
static func _wrapped_head_of(function_lines: PackedStringArray) -> Dictionary:
	if function_lines.size() < 2 or function_lines[0].strip_edges(false, true).ends_with(":"):
		return {}
	var last: int = 0
	var depth: int = 0
	while last < function_lines.size():
		depth += _bracket_delta(function_lines[last])
		if depth <= 0 or last > 40:
			break
		last += 1
	if depth > 0 or last + 1 >= function_lines.size() or not function_lines[last].strip_edges(false, true).ends_with(":"):
		return {}
	var head_lines: PackedStringArray = function_lines.slice(0, last + 1)
	var joined: Dictionary = EventForgeValueLines.join(head_lines)
	if joined.is_empty():
		return {}
	# A trailing comma before the closing bracket is layout, not a parameter.
	var lines: PackedStringArray = PackedStringArray([str(joined["text"]).replace(",)", ")")])
	lines.append_array(function_lines.slice(last + 1))
	return {"lines": lines, "written": str(joined["written"])}


## The last line of the statement that starts at `start`, walking characters with the brackets, the texts
## (plain and triple-quoted, whatever their indent) and the trailing `\\` of the lines in view: the first line
## at which no bracket and no text is open and the line does not go on. -1 past `limit` lines.
static func _statement_end_through_texts(lines: PackedStringArray, start: int, limit: int) -> int:
	var depth: int = 0
	var quote: String = ""
	for scan: int in range(start, mini(lines.size(), start + limit)):
		var line: String = lines[scan]
		var at: int = 0
		while at < line.length():
			var character: String = line[at]
			if not quote.is_empty():
				if character == "\\":
					at += 2
					continue
				if quote.length() == 3:
					if line.substr(at, 3) == quote:
						quote = ""
						at += 3
						continue
				elif character == quote:
					quote = ""
			elif character == "\"" or character == "'":
				if line.substr(at, 3) == character.repeat(3):
					quote = character.repeat(3)
					at += 3
					continue
				quote = character
			elif character == "#":
				break
			elif character in "([{":
				depth += 1
			elif character in ")]}":
				depth -= 1
			at += 1
		if quote.is_empty() and depth <= 0 and not ends_in_continuation(line):
			return scan
	return -1


## A block header (`if` / `elif` / `for` / `while`) written over several lines at `index`, read on one:
## {"text": the header on one line without its indent, "extra": the lines it spans past the first,
## "written": the lines as the file has them, without the body indent}. {} when the header sits on one line,
## or the lines cannot be read on one without changing what they say.
static func _wrapped_block_header(lines: PackedStringArray, index: int, depth: int) -> Dictionary:
	var indent: String = "\t".repeat(depth)
	var first: String = lines[index]
	if not first.begins_with(indent) or first.substr(depth).begins_with("\t") or first.substr(depth).begins_with(" "):
		return {}
	var head: String = first.substr(depth)
	if not (head.begins_with("if ") or head.begins_with("elif ") or head.begins_with("for ") or head.begins_with("while ")):
		return {}
	var last: int = _statement_end_through_texts(lines, index, 200)
	if last <= index or not lines[last].strip_edges(false, true).ends_with(":"):
		return {}
	var run: PackedStringArray = PackedStringArray()
	var inside_text: String = ""
	for scan: int in range(index, last + 1):
		if inside_text.is_empty():
			if not lines[scan].begins_with(indent):
				return {}
			run.append(lines[scan].substr(depth))
			inside_text = EventForgeValueLines.open_quote_after(lines[scan].substr(depth), "")
		else:
			run.append(lines[scan])
			inside_text = EventForgeValueLines.open_quote_after(lines[scan], inside_text)
	if _inside_long_string(lines, index):
		return {}
	var joined: Dictionary = EventForgeValueLines.join(run)
	if joined.is_empty():
		# A header whose lines hold notes or a lambda cannot be joined into one line; a `for` over such a list is
		# still read, with the line breaks kept in the list's own text behind a mark (see BREAK_MARK).
		if "\n".join(run).contains(BREAK_MARK) or _inside_long_string(lines, index):
			return {}
		return {"text": BREAK_MARK.join(run), "extra": last - index, "written": "\n".join(run)}
	return {"text": str(joined["text"]), "extra": last - index, "written": str(joined["written"])}


## The last line of a statement that stores a lambda written under its own line (`var f: Callable = func(x) -> void:`
## and its body below, one level deeper), or -1 when the line at `start` is not one. Blank lines inside the body
## stay in it; the body ends at the first line that is not deeper than the statement.
static func _lambda_run_close(lines: PackedStringArray, start: int, depth: int) -> int:
	var head: String = lines[start]
	var indent: String = "\t".repeat(depth)
	if not head.begins_with(indent) or head.substr(depth).begins_with("\t") or not head.strip_edges(false, true).ends_with(":"):
		return -1
	var text: String = head.substr(depth)
	if not (text.begins_with("var ") or text.contains(" = func(") or text.contains("(func(")) or not text.contains("func("):
		return -1
	if text.begins_with("func ") or text.begins_with("if ") or text.begins_with("for ") or text.begins_with("while "):
		return -1
	var deeper: String = indent + "\t"
	var last: int = start
	var scan: int = start + 1
	while scan < lines.size():
		if lines[scan].strip_edges().is_empty():
			scan += 1
			continue
		if not lines[scan].begins_with(deeper):
			break
		last = scan
		scan += 1
	return last if last > start else -1


## The index of the line that closes a plain text (`"..."` or `'...'`) a statement STARTING at `start` opens and
## leaves open at the end of its line, or -1 when the line leaves no text open. The statement may go on past
## that line when brackets are still open there, so the run ends where brackets and text are both closed.
static func _text_run_close(lines: PackedStringArray, start: int, depth: int) -> int:
	if not lines[start].begins_with("\t".repeat(depth)):
		return -1
	var quote: String = EventForgeValueLines.open_quote_after(lines[start].substr(depth), "")
	if quote.is_empty() or _inside_long_string(lines, start):
		return -1
	for scan: int in range(start + 1, mini(lines.size(), start + 600)):
		quote = EventForgeValueLines.open_quote_after(lines[scan], quote)
		if not quote.is_empty():
			continue
		# The statement may go on past the line that closes the text (brackets still open, a `\\`), so it ends
		# where the characters of the lines say it does.
		var end: int = _statement_end_through_texts(lines, start, 600)
		if end < scan:
			return -1
		var probe: Dictionary = EventForgeValueLines.join(lines.slice(start, end + 1))
		return end if not probe.is_empty() else -1
	return -1


## The index of the line closing a multi-line collection literal that STARTS at `start` inside a
## function body at `depth`, or -1 when none does. Mirrors the top-level rule: the head sits at
## the body depth and ends on `{` or `[` (a bare `(` is a wrapped call), the lines between are
## indented deeper and non-blank, and the closing line returns to the body depth carrying only
## bracket characters.
static func _body_literal_close(lines: PackedStringArray, start: int, depth: int) -> int:
	var indent: String = "	".repeat(depth)
	var head: String = lines[start]
	if not head.begins_with(indent) or head.substr(depth).begins_with("	"):
		return -1
	var head_text: String = head.strip_edges()
	if not (head_text.ends_with("{") or head_text.ends_with("[")):
		return -1
	for scan: int in range(start + 1, lines.size()):
		var line: String = lines[scan]
		if line.strip_edges().is_empty():
			return -1
		if not line.begins_with(indent):
			return -1
		if line.substr(depth).begins_with("	"):
			continue
		for character: String in line.strip_edges():
			if not (character in "}]),"):
				return -1
		return scan if scan > start + 1 else -1
	return -1


## The index of the last line of a statement that STARTS at `start` and goes on past a trailing `\`,
## or -1 when the line does not continue. Every continuation line must still sit inside the body at
## `depth` (GDScript lets one dedent, and a line this run cannot strip its indent from is not taken).
static func _continuation_close(lines: PackedStringArray, start: int, depth: int) -> int:
	var indent: String = "\t".repeat(depth)
	if not ends_in_continuation(lines[start]):
		return -1
	var scan: int = start
	var open: int = _bracket_delta(lines[start])
	# A line goes on while it ends in `\` or a bracket it opened is still open, whichever comes first.
	while scan < lines.size() and (ends_in_continuation(lines[scan]) or open > 0):
		scan += 1
		if scan >= lines.size() or not lines[scan].begins_with(indent) or lines[scan].strip_edges().is_empty():
			return -1
		open += _bracket_delta(lines[scan])
	# A block HEADER continued over lines (`if a and \` ... `b:`) owns the body below it, which the
	# ordinary path keeps with it; only a plain statement is taken here.
	if scan == start or lines[scan].strip_edges().ends_with(":") or _inside_long_string(lines, start):
		return -1
	return scan


## True when a line goes on to the next one through a trailing `\` - outside any string and any `#`
## comment, which is the only place GDScript reads it as a continuation.
static func ends_in_continuation(line: String) -> bool:
	if not line.ends_with("\\"):
		return false
	var quote: String = ""
	var index: int = 0
	while index < line.length() - 1:
		var character: String = line[index]
		if not quote.is_empty():
			if character == "\\":
				index += 2
				continue
			if character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
		elif character == "#":
			return false
		index += 1
	return quote.is_empty() and index == line.length() - 1


## True when line `index` sits inside a triple-quoted string opened above it in `lines`.
static func _inside_long_string(lines: PackedStringArray, index: int) -> bool:
	var open_text: String = ""
	for scan: int in range(mini(index, lines.size())):
		if lines[scan].contains("\"\"\""):
			open_text = EventForgeValueLines.open_quote_after(lines[scan], open_text if open_text.length() == 3 else "")
	return open_text.length() == 3


## A statement written over lines `start`..`last` - a declaration, an assignment, a call - read as ONE
## action, its value on one line: the lines are joined (EventForgeValueLines), the joined statement is
## matched like any other, and the row keeps the lines its values were written over, the line breaks and
## indents between the parts of the call included. Taken only when that row writes the lines back exactly
## as they stand; true when it was taken and appended to `event`.
static func _took_written_statement(event: EventRow, lines: PackedStringArray, start: int, last: int, depth: int,
		pending_raw: PackedStringArray, reverse_entries: Array, in_loop: bool, blank_box: Array) -> bool:
	# An edit handed to the mutation funnel is read as one undoable step with its own lines as sub-events;
	# that reading belongs to the raw statement, so it is left as the line it is.
	if _opens_undo_step(lines[start].strip_edges()):
		return false
	var run: PackedStringArray = PackedStringArray()
	var inside_text: String = ""
	for line_index: int in range(start, last + 1):
		# A line that begins inside a plain text written over several lines is part of that text, indent and all.
		if inside_text.is_empty():
			if not lines[line_index].begins_with("\t".repeat(depth)):
				return false
			run.append(lines[line_index].substr(depth))
			inside_text = EventForgeValueLines.open_quote_after(lines[line_index].substr(depth), "")
		else:
			run.append(lines[line_index])
			inside_text = EventForgeValueLines.open_quote_after(lines[line_index], inside_text)
	if _inside_long_string(lines, start):
		return false
	var joined: Dictionary = EventForgeValueLines.join(run)
	if joined.is_empty():
		return _took_statement_with_block_value(event, run, pending_raw, reverse_entries, in_loop, blank_box)
	var probe: EventRow = EventRow.new()
	var probe_raw: PackedStringArray = PackedStringArray()
	_consume_action_line(probe, str(joined["text"]), 0, probe_raw, reverse_entries, in_loop)
	if probe.actions.size() != 1 or not (probe.actions[0] is ACEAction) or not probe_raw.is_empty():
		return false
	var action: ACEAction = probe.actions[0] as ACEAction
	for param_id: Variant in action.params.keys():
		if action.params[param_id] is String:
			var layout: Dictionary = EventForgeValueLines.layout_of(joined, str(action.params[param_id]))
			if not layout.is_empty():
				action.written_params[param_id] = layout
	if action.written_params.is_empty() or EventSheetActionCodegen.generate_action(action) != str(joined["written"]):
		# The parts of a call that stand on separate parameters are joined by text the verb's template owns (the
		# commas between its arguments), so the lines cannot be kept value by value. They are kept for the whole
		# statement instead: written back while the row still says what it said, once it reads as the very
		# statement that was joined.
		action.written_params.clear()
		var read_as: String = EventSheetActionCodegen.generate_action(action)
		if read_as != str(joined["text"]):
			return false
		action.written_params[EventForgeValueLines.STATEMENT] = {"one_line": read_as, "written": str(joined["written"])}
		if EventSheetActionCodegen.generate_action(action) != str(joined["written"]):
			return false
	_flush_raw(event, pending_raw, blank_box)
	_stamp_body_blanks(action, blank_box)
	event.actions.append(action)
	return true


## True when a line is the head of an edit handed to the mutation funnel: `[var x[: T] = ]receiver.method("label",
## func(...) -> T:`, with the method the funnel or an alias that says "undoable" in its name.
static func _opens_undo_step(first: String) -> bool:
	if first.begins_with("var "):
		var assign_at: int = first.find(" = ")
		if assign_at < 0:
			return false
		first = first.substr(assign_at + 3).strip_edges()
	var open_at: int = first.find("(")
	if open_at <= 0 or not first.ends_with(":"):
		return false
	var head: String = first.substr(0, open_at)
	var dot_at: int = head.rfind(".")
	if dot_at <= 0 or not EventSheetEditorSourceFacts.is_funnel_method(head.substr(dot_at + 1)):
		return false
	var arguments: String = first.substr(open_at + 1)
	var comma_at: int = arguments.find(",")
	if comma_at < 0:
		return false
	var label: String = arguments.substr(0, comma_at).strip_edges()
	return (label.begins_with("\"") or label.begins_with("'")) and arguments.substr(comma_at + 1).strip_edges().begins_with("func(")


## The mark that stands for a line break while a statement whose value holds a block (a lambda written over
## several lines) is matched: a character no GDScript source holds, so `.` in the matching patterns runs across it.
const BREAK_MARK: String = "\uE000"


## A statement written over several lines whose value holds a block - a lambda handed to a call, its body
## written under it - read as ONE action. The lines cannot be joined into one (the body is read by its
## indentation), so the action keeps them as they were written: the line breaks stay in the values, and the
## row is taken only when it writes exactly those lines back. True when it was taken and appended.
static func _took_statement_with_block_value(event: EventRow, run: PackedStringArray, pending_raw: PackedStringArray,
		reverse_entries: Array, in_loop: bool, blank_box: Array) -> bool:
	var written: String = "\n".join(run)
	if written.contains(BREAK_MARK) or written.contains("\"\"\"") or run.size() > 400 or _opens_undo_step(run[0].strip_edges()):
		return false
	var probe: EventRow = EventRow.new()
	var probe_raw: PackedStringArray = PackedStringArray()
	_consume_action_line(probe, BREAK_MARK.join(run), 0, probe_raw, reverse_entries, in_loop)
	if probe.actions.size() != 1 or not (probe.actions[0] is ACEAction) or not probe_raw.is_empty():
		return false
	var action: ACEAction = probe.actions[0] as ACEAction
	for param_id: Variant in action.params.keys():
		if action.params[param_id] is String:
			action.params[param_id] = str(action.params[param_id]).replace(BREAK_MARK, "\n")
	if EventSheetActionCodegen.generate_action(action) != written:
		return false
	_flush_raw(event, pending_raw, blank_box)
	_stamp_body_blanks(action, blank_box)
	event.actions.append(action)
	return true


## Action line → ACEAction when a template matches; otherwise queued as raw GDScript so the
## event still lifts (in-flow blocks re-emit verbatim at the body indent).
static func _consume_action_line(event: EventRow, line: String, _depth: int, pending_raw: PackedStringArray, reverse_entries: Array, in_loop: bool = false, blank_box: Array = []) -> void:
	# A COMMENT is never an action, whatever it says. The reverse index matches on shape, so a
	# commented-out `# velocity.x = 0.0` used to claim the Set-property template with `# velocity` as
	# its target, and the row then read `set # velocity X = 0.0` - the `#` swallowed into a sentence.
	# Comment lines go to the raw path, which turns a run of them into the CommentRow they are.
	if line.strip_edges().begins_with("#"):
		_append_raw_line(event, pending_raw, blank_box, line)
		return
	# A statement with a comment at the end of its line is the action with a note: the code before the
	# comment is read as it would be alone, and the words after it ride on the action it becomes. When
	# the code reads as no action the whole line stays verbatim, note and all.
	var noted: Dictionary = trailing_note_of(line)
	if not noted.is_empty():
		var code_part: String = str(noted["code"])
		var last_before: Variant = event.actions.back() if not event.actions.is_empty() else null
		_consume_action_line(event, code_part, _depth, pending_raw, reverse_entries, in_loop, blank_box)
		if not pending_raw.is_empty() and pending_raw[pending_raw.size() - 1] == code_part:
			pending_raw[pending_raw.size() - 1] = line
		elif not event.actions.is_empty() and event.actions.back() is ACEAction and event.actions.back() != last_before:
			var noted_action: ACEAction = event.actions.back() as ACEAction
			noted_action.comment = str(noted["note"])
			# The spacing before the `#` is kept as written; the ordinary one is not stored at all.
			noted_action.comment_marker = "" if noted["marker"] == EventSheetCompiler.ACTION_NOTE_MARKER else str(noted["marker"])
		else:
			pending_raw.append(line)
		return
	# The families that know what a line is ABOUT are asked first, each with the spelling it matched
	# baked on so emission writes the author's bytes back. They win over the general index because it
	# reads a line by its shape alone: `rpc(&"f", …)` is "Call rpc" to it, and a light's `energy = 1.2`
	# is a property write. A family whose guard cannot confirm what it is looking at (the node is not
	# a light, the shader has never heard of that dial) simply does not claim the line, which falls
	# through to the general index and stays whatever it already was.
	for family: GDScript in SPELLING_FAMILIES:
		# A family whose vocabulary is all QUESTIONS declares no verb matcher, exactly as one with
		# no questions declares no condition matcher. Asked the same way on both sides.
		if not family.has_method(ACTION_SPELLING_METHOD):
			continue
		var spelled: Dictionary = family.call(ACTION_SPELLING_METHOD, line)
		if spelled.is_empty():
			continue
		_flush_raw(event, pending_raw, blank_box)
		event.actions.append(_matched_spelling_action(spelled, blank_box))
		return
	# Then the spellings the installed PACKS teach (EventForgePackSpellings). A pack knows the lines
	# its own verbs are written as by hand, and saying so upgrades those rows from the generic reading
	# they land on ("call start_flickering on flicker") to the pack's own sentence - without moving a
	# byte, because the matched line is baked onto the row exactly as the built-in families bake
	# theirs. Asked AFTER the built-in families (a pack may not shadow one; the pack gate says so) and
	# BEFORE the general index, which is the generic reading a pack spelling exists to improve on.
	var taught: Dictionary = EventForgePackSpellings.match_line(line)
	if not taught.is_empty():
		_flush_raw(event, pending_raw, blank_box)
		event.actions.append(_matched_spelling_action(taught, blank_box))
		return
	var matched: Dictionary = _match_entry(line, reverse_entries, "action", in_loop)
	if matched.is_empty():
		# No ACE claims it - defer to the raw block. Any pending blank rides along and lands on that
		# block when it flushes (its position among the raw lines is what needs the spacing).
		_append_raw_line(event, pending_raw, blank_box, line)
		return
	_flush_raw(event, pending_raw, blank_box)
	var action: ACEAction = ACEAction.new()
	action.provider_id = str(matched.get("provider", ""))
	action.ace_id = str(matched.get("ace_id", ""))
	action.params = matched.get("params", {})
	action.folds_literals = bool(matched.get("folds_literals", false))
	_stamp_body_blanks(action, blank_box)
	event.actions.append(action)


## The note at the end of a statement line, split from the code before it: {code, marker, note}, or {}
## when the line has none. The marker is the text between the code and the note exactly as written - the
## spaces or tab before the `#` and the one space after it - so the save puts the same bytes back. A `#`
## inside a string is not a comment, a note has words in it and no spaces at its edges, and a `# @` marker
## is code (a template writes it itself).
static func trailing_note_of(line: String) -> Dictionary:
	# A statement held together across line breaks (see BREAK_MARK) has no one note at its end: a `#` inside it
	# belongs to a line of its own.
	if line.contains(BREAK_MARK):
		return {}
	var quote: String = ""
	var index: int = 0
	while index < line.length():
		var character: String = line[index]
		if not quote.is_empty():
			if character == "\\":
				index += 2
				continue
			if character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
		elif character == "#":
			var gap_start: int = index
			while gap_start > 0 and (line[gap_start - 1] == " " or line[gap_start - 1] == "\t"):
				gap_start -= 1
			if gap_start == 0 or gap_start == index:
				return {}
			var marker_end: int = index + 1
			if marker_end < line.length() and line[marker_end] == " ":
				marker_end += 1
			var note: String = line.substr(marker_end)
			# A `# @...` after a statement is a marker a template writes itself (`# @ace:Core.ConsoleLog`),
			# part of the code the action is read from, never a note somebody typed.
			if note.is_empty() or note != note.strip_edges() or note.begins_with("@"):
				return {}
			return {"code": line.substr(0, gap_start), "marker": line.substr(gap_start, marker_end - gap_start), "note": note}
		index += 1
	return {}


## One matched spelling as the row it is, for every family that recognises the author's own
## text rather than the canonical template. The template the matcher handed back is BAKED onto the
## action, where it outranks the descriptor's canonical one - so a row lifted from a hand-written
## file writes that file's own line, and a row the sheet authored writes the canonical form. One
## field, already serialized, already the way an addon ACE carries its own template.
static func _matched_spelling_action(matched: Dictionary, blank_box: Array) -> ACEAction:
	var action: ACEAction = ACEAction.new()
	# The provider the matcher named. Every built-in family is Core (the table engine's default), so
	# this reads the same for them as the literal it replaced; a PACK's spelling names the pack, which
	# is what makes the lifted row that pack's verb rather than an unattributed one.
	action.provider_id = str(matched.get("provider", "Core"))
	action.ace_id = str(matched.get("ace_id", ""))
	action.params = matched.get("params", {})
	action.codegen_template = str(matched.get("template", ""))
	_stamp_body_blanks(action, blank_box)
	return action


## Appends a verbatim line, closing a pending COMMENT run first when this line does not continue
## it. Without this a note and the code beneath it accumulate into one block, and a block that is
## part comment and part code can be neither - which is why most comments in real bodies were
## still rendering as code even after comment runs learned to lift.
static func _append_raw_line(event: EventRow, pending_raw: PackedStringArray, blank_box: Array, line: String) -> void:
	if not pending_raw.is_empty() and _is_comment_run(pending_raw) and not _is_comment_line(line):
		_flush_raw(event, pending_raw, blank_box)
	pending_raw.append(line)


## Splits a run of comment lines wherever it changes character - a commented-out statement beside a
## note about the code, or a `# ` note broken by the bare `#` that separates two paragraphs of it.
## Each group is {marker, lines} and carries its own marker, which is what lets those spellings sit
## in one run at all: the concatenation of the groups is always the input, so emission is unchanged.
static func _split_comment_run(pending_raw: PackedStringArray) -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	var current: PackedStringArray = PackedStringArray()
	var current_marker: String = ""
	var current_is_code: bool = false
	for line: String in pending_raw:
		var marker: String = _comment_marker_of(line)
		var is_code: bool = not CommentRow.code_text(line.substr(marker.length())).is_empty()
		if not current.is_empty() and (is_code != current_is_code or marker != current_marker):
			groups.append({"marker": current_marker, "lines": current})
			current = PackedStringArray()
		current.append(line)
		current_marker = marker
		current_is_code = is_code
	if not current.is_empty():
		groups.append({"marker": current_marker, "lines": current})
	return groups


static func _flush_raw(event: EventRow, pending_raw: PackedStringArray, blank_box: Array = []) -> void:
	if pending_raw.is_empty() or event == null:
		return
	# A run that is ENTIRELY `# ` comments becomes a real CommentRow - the same resource a comment
	# authored in the sheet uses - so it drags, disables and converts like any other comment rather
	# than being a code block that merely looks like one. Emission writes it back as
	# `<indent># <text>`, which is byte-identical only for lines starting with exactly "# ";
	# anything else (a `#comment` with no space, a `##` doc line) stays verbatim rather than risk
	# the round-trip.
	if _is_comment_run(pending_raw):
		# A run that mixes a commented-out STATEMENT with a note about it is two different things
		# said in the same marker: one is a row somebody switched off, the other is prose. Split at
		# that boundary so each becomes its own comment row - which is also what lets the switched-off
		# one be read, dragged and switched back on by itself. Byte-neutral: consecutive comment rows
		# re-emit their lines in order with their own marker.
		var first_note: bool = true
		for group: Dictionary in _split_comment_run(pending_raw):
			var comment_marker: String = str(group["marker"])
			var note: CommentRow = CommentRow.new()
			var note_lines: PackedStringArray = PackedStringArray()
			for comment_line: String in (group["lines"] as PackedStringArray):
				note_lines.append(comment_line.substr(comment_marker.length()))
			note.text = "
".join(note_lines)
			# Recording the marker is what lets an unusual one be claimed at all: emission writes it
			# back verbatim, so `#no space` and `## doc` reproduce as written instead of gaining or
			# losing a character. Left empty for the ordinary "# ", which every authored comment uses.
			note.source_marker = "" if comment_marker == "# " else comment_marker
			_take_off_note(note)
			if first_note:
				_stamp_body_blanks(note, blank_box)
				first_note = false
			event.actions.append(note)
		pending_raw.clear()
		return
	# One STATEMENT, one action. A run of unmatched lines used to arrive as a single wall of code;
	# split at statement boundaries each line becomes its own action row - selectable, disableable
	# and draggable into a different order - which is what the condition/action model means. A
	# statement that OWNS indented lines (a `for` header, a multi-line string) keeps them, because
	# they are one statement and separating them would be a lie about the code.
	#
	# Byte-neutral: consecutive verbatim rows re-emit by appending their lines in order, so the
	# pieces re-join exactly. The guard re-joins them and falls back to the single block if they
	# ever do not.
	var statements: Array[PackedStringArray] = _split_statements(pending_raw)
	var rejoined: PackedStringArray = PackedStringArray()
	for piece: PackedStringArray in statements:
		rejoined.append_array(piece)
	if (statements.size() < 2 and _note_indent(pending_raw).is_empty()) or rejoined != pending_raw:
		var block: RawCodeRow = RawCodeRow.new()
		block.code = "\n".join(pending_raw)
		# Import triage: these lines matched no ACE template, so they stayed verbatim. Record why
		# (non-emitted - never affects the byte-exact round-trip) so the editor can show an
		# actionable "stayed as code" hint instead of an opaque block. See RawCodeRow.lift_note.
		block.lift_note = "no matching ACE template"
		_stamp_body_blanks(block, blank_box)
		event.actions.append(block)
		pending_raw.clear()
		return
	var first: bool = true
	var piece_index: int = 0
	while piece_index < statements.size():
		# A note written INSIDE a block that stayed code (a callback's body, an unlifted branch) is
		# still a note: the run of comment lines at one indent becomes comment rows whose marker
		# carries that indent, so each line writes back exactly as it was.
		# The same holds for a note at the run's own depth, written among the statements it explains: it
		# is a comment row in the lane, between the actions on either side of it, not a line of code.
		var note_indent: String = _note_indent(statements[piece_index])
		if not note_indent.is_empty() or _is_base_note_piece(statements[piece_index]):
			var note_lines: PackedStringArray = PackedStringArray()
			while piece_index < statements.size() and ((note_indent.is_empty() and _is_base_note_piece(statements[piece_index])) \
					or (not note_indent.is_empty() and _note_indent(statements[piece_index]) == note_indent)):
				for note_line: String in statements[piece_index]:
					note_lines.append(note_line.substr(note_indent.length()))
				piece_index += 1
			for group: Dictionary in _split_comment_run(note_lines):
				var indented_note: CommentRow = CommentRow.new()
				var group_marker: String = str(group["marker"])
				var group_text: PackedStringArray = PackedStringArray()
				for group_line: String in (group["lines"] as PackedStringArray):
					group_text.append(group_line.substr(group_marker.length()))
				indented_note.text = "\n".join(group_text)
				indented_note.source_marker = note_indent + group_marker if not note_indent.is_empty() \
					else ("" if group_marker == "# " else group_marker)
				if first:
					_stamp_body_blanks(indented_note, blank_box)
					first = false
				event.actions.append(indented_note)
			continue
		var statement_row: RawCodeRow = RawCodeRow.new()
		statement_row.code = "\n".join(statements[piece_index])
		statement_row.lift_note = "no matching ACE template"
		if first:
			_stamp_body_blanks(statement_row, blank_box)
			first = false
		event.actions.append(statement_row)
		piece_index += 1
	pending_raw.clear()


## The tabs every line of a statement piece opens with when the piece is a COMMENT sitting deeper than
## the row it belongs to (`\t# why`), or "" when it is anything else - code, or a comment at the row's
## own depth, which the ordinary note path already reads.
static func _note_indent(piece: PackedStringArray) -> String:
	if piece.is_empty():
		return ""
	var tabs: String = piece[0].substr(0, piece[0].length() - piece[0].lstrip("\t").length())
	if tabs.is_empty():
		return ""
	for line: String in piece:
		if not line.begins_with(tabs) or not line.substr(tabs.length()).begins_with("#"):
			return ""
	return tabs


## True when a statement piece is nothing but notes at the run's own depth (`# why`), not a fence
## (`#region`) or a marker the compiler or a tool reads (`# @off`, `# @group`).
static func _is_base_note_piece(piece: PackedStringArray) -> bool:
	if piece.is_empty():
		return false
	for line: String in piece:
		if not line.begins_with("#") or line.begins_with("#region") or line.begins_with("#endregion") \
				or line.begins_with("# @") or line.begins_with("#@"):
			return false
	return true


## One verbatim row PER STATEMENT for a run of lines. Every place that parks unmatched code on an
## event goes through this, so a match-case body, an inlined-async residue and an ordinary run all
## produce the same thing: rows, not a wall. Byte-neutral - the rows re-emit by appending their
## lines in order, so the run reproduces exactly.
static func _statement_rows(run: PackedStringArray) -> Array[RawCodeRow]:
	var rows: Array[RawCodeRow] = []
	for piece: PackedStringArray in _split_statements(run):
		var row: RawCodeRow = RawCodeRow.new()
		row.code = "
".join(piece)
		row.lift_note = "no matching ACE template"
		rows.append(row)
	return rows


## The net change in bracket depth a line makes, ignoring anything inside a string literal or
## after a `#` comment. A statement CONTINUES while brackets are open, so a wrapped call or a
## multi-line collection is one statement however many lines it spans - without this a split
## lands inside the brackets and leaves rows holding a fragment of one expression, with its
## closing bracket stranded on a row of its own.
static func _bracket_delta(line: String) -> int:
	var depth: int = 0
	var quote: String = ""
	var index: int = 0
	while index < line.length():
		var character: String = line[index]
		if not quote.is_empty():
			if character == "\\":
				index += 2
				continue
			if character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
		elif character == "#":
			break
		elif character == "(" or character == "[" or character == "{":
			depth += 1
		elif character == ")" or character == "]" or character == "}":
			depth -= 1
		index += 1
	return depth


## Splits a run of verbatim body lines into ONE PIECE PER STATEMENT. The run's own shallowest
## indent is the statement level - not column 0 - because a run collected from inside an unlifted
## `if` or `for` is entirely indented, and measuring from column 0 would see no statements there
## at all and leave the whole nested body as one wall. A statement takes every following
## deeper-indented line with it (its block body, or the rest of a multi-line string), and blank
## lines ride with the statement they follow. Line-preserving: the pieces always concatenate back
## to the input, which is what lets the caller prove the split changed no bytes.
static func _split_statements(pending_raw: PackedStringArray) -> Array[PackedStringArray]:
	var interior: PackedInt32Array = EventForgeValueLines.interior_mask(pending_raw)
	var base_indent: int = -1
	for scan_index: int in pending_raw.size():
		if pending_raw[scan_index].strip_edges().is_empty() or interior[scan_index] == 1:
			continue
		var indent: int = pending_raw[scan_index].length() - pending_raw[scan_index].lstrip("\t ").length()
		base_indent = indent if base_indent < 0 else mini(base_indent, indent)
	if base_indent < 0:
		return [pending_raw]
	var pieces: Array[PackedStringArray] = []
	var current: PackedStringArray = PackedStringArray()
	var open_brackets: int = 0
	# A line after a trailing `\` continues the statement above it, at whatever indent it sits.
	var continued: bool = false
	for line_index: int in pending_raw.size():
		var line: String = pending_raw[line_index]
		var line_indent: int = line.length() - line.lstrip("\t ").length()
		var at_statement_level: bool = line_indent == base_indent and interior[line_index] == 0 and open_brackets == 0 and not continued
		var starts_statement: bool = not line.strip_edges().is_empty() and at_statement_level
		if starts_statement and not current.is_empty():
			pieces.append(current)
			current = PackedStringArray()
		current.append(line)
		if interior[line_index] == 0:
			open_brackets = maxi(open_brackets + _bracket_delta(line), 0)
		continued = interior[line_index] == 0 and ends_in_continuation(line)
	if not current.is_empty():
		pieces.append(current)
	# A LEADING run of deeper-than-base lines is the body of an unlifted control block above the
	# run (only the first piece can have this shape - every later piece starts with a base-level
	# statement). Left as one piece it renders as the last wall of code in the corpus; re-split at
	# its OWN shallowest indent it becomes ordinary statement rows under the header row, exactly
	# the rule everything else already gets. Recursion terminates because the sub-run's base is
	# strictly deeper, and the result is still line-preserving.
	if pieces.size() > 0 and _no_line_at_indent(pieces[0], base_indent, EventForgeValueLines.interior_mask(pieces[0])):
		var lead_pieces: Array[PackedStringArray] = _split_statements(pieces[0])
		if lead_pieces.size() > 1:
			pieces = lead_pieces + pieces.slice(1)
	return pieces


## True when NO non-blank line of the run sits at `indent` (outside string interiors) - the
## orphan-continuation shape the re-split above exists for.
static func _no_line_at_indent(run: PackedStringArray, indent: int, interior: PackedInt32Array) -> bool:
	for line_index: int in run.size():
		if run[line_index].strip_edges().is_empty() or interior[line_index] == 1:
			continue
		if run[line_index].length() - run[line_index].lstrip("	 ").length() == indent:
			return false
	return true


## The comment marker EVERY line of a run shares, or "" when the run is not all comments (or the
## lines disagree). A run must be uniform, because emission writes one marker before every line -
## claiming a mixed run would rewrite half of it.
static func _comment_marker_of(line: String) -> String:
	if not line.begins_with("#"):
		return ""
	if line.begins_with("## "):
		return "## "
	if line.begins_with("##"):
		return "##"
	if line.begins_with("# "):
		return "# "
	return "#"


static func _is_comment_line(line: String) -> bool:
	return line.begins_with("#")


## Whether every line of a run is a comment. The MARKERS need not agree: a paragraph of `# ` notes
## broken by the bare `#` that separates two of them is one run of comments and reads as one, and
## before the split below carried a marker per group that whole run - and the function it sat in -
## stayed a wall of code.
static func _is_comment_run(pending_raw: PackedStringArray) -> bool:
	if pending_raw.is_empty():
		return false
	for line: String in pending_raw:
		if not _is_comment_line(line):
			return false
	return true


## Carries a captured run of author-facing blank lines onto the visible row/action that follows it,
## as transient meta the compiler re-emits (see __source_body_blanks in _emit_event_body). The count
## lives in a single-element box so it can survive across the append helpers above; stamping clears it
## so exactly one row wears each run. A no-op when the box is empty or zero (the ordinary no-blank path,
## and every authored sheet - the meta only ever originates here at lift time).
static func _stamp_body_blanks(resource: Resource, blank_box: Array) -> void:
	if resource == null or blank_box.is_empty() or int(blank_box[0]) <= 0:
		return
	resource.set_meta("__source_body_blanks", int(blank_box[0]))
	blank_box[0] = 0


## Reverse index over builtin descriptors: template → anchored regex with named captures.
## The reverse index every lift pass matches lines against, built once per descriptor set and then
## handed out BY REFERENCE. Composing it compiles a RegEx for every reversible descriptor template
## (hundreds), which is why it is memoized rather than rebuilt: the per-function lift path used to
## call this once per function, so opening a file with N functions paid N full index builds and that
## single line was ~80% of the time an open took. Entries are read-only by contract - _match_entry
## only reads them, and nothing anywhere assigns into an entry - so sharing one Array is safe,
## including with the import worker thread (the job warms this on the main thread before starting).
## Builds the lift's compiled-once matchers on the CALLING thread. The open job calls this from the
## main thread before starting the worker, so the worker only ever reads them - the same discipline
## the reverse index above follows, and for the same reason.
static func warm_matchers() -> void:
	if _loop_index_probe == null:
		_loop_index_probe = RegEx.new()
		_loop_index_probe.compile("^var ([A-Za-z_][A-Za-z0-9_]*): int = -1$")


static func _build_reverse_entries() -> Array:
	# The memo is keyed on how many descriptors the registry holds, and that count is asked for
	# WITHOUT a copy of the vocabulary. Asking through get_all_descriptors() duplicated a
	# two-thousand-entry array on the way to reading its size, on every one of the several calls
	# each lifted function makes - the answer was thrown away nine times out of ten.
	var count: int = ACERegistry.descriptor_count()
	if _cached_reverse_count == count and not _cached_reverse_entries.is_empty():
		return _cached_reverse_entries
	var descriptors: Array = ACERegistry.get_all_descriptors()
	var built: Array = _compose_reverse_entries(descriptors)
	_kind_index = _index_by_kind(built)
	_cached_reverse_entries = built
	_cached_reverse_count = descriptors.size()
	return built


## The picker categories kept OUT of the reverse index, because the sentence grammar
## already has a better sentence for every line they write. Frozen alongside the readings: adding a
## category here is a promise that the reading covers it, and dropping one back in would silently
## swap those rows' words.
## Join them: every row on the 3D page writes a line the sentence grammar reads in the
## sheet's own words - "Move forward at speed", "Is within 45° of facing enemy" - where the lifted row
## could only repeat the template with the raw basis expression in it. The move template is the other
## half of the reason: `global_position += {direction} * {speed} * {delta_t}` is a GENERAL spelling,
## and admitting it to the reverse index would have it claim every three-part movement line in every
## project, shadowing readings that say more than it can.
const REVERSE_LIFT_EXCLUDED_CATEGORIES: PackedStringArray = [
	"AJAX", "Lighting", "Video", "3D: Move & Turn", "3D: Place", "3D: See"
]

## The rows whose `{, x}` optional comma IS reversed, each into its two shapes - the line without the
## trailing argument and the line with it. Opt-in by id rather than for every such template, because
## admitting the rest would move lines that already lift (`get_tree().call_group(g, m, v)` reads as
## Call Method On Group today) onto their siblings, and that is a reading change nobody asked for. The
## longer shape is tried first; a capture split inside a string is lopsided and refused, so the line
## falls to the shorter shape with its whole argument list in the one field, which re-emits the same.
const OPTIONAL_COMMA_REVERSIBLE_ACE_IDS: PackedStringArray = ["TellChildren"]

## The rows that spell Godot's own call, whose optional trailing arguments are an ORDERED chain: the
## line is the call with its first k optional arguments given, for every k, and never one skipped for a
## later one - Godot's call has no way to leave an argument out of the middle. Reversed into those
## shapes only (n + 1 of them, where the unordered spelling above makes 2 to the n), so a three
## argument `draw_rect(r, c, false)` cannot read as "width" or "antialiased" by registry order alone.
## Their arguments are also read as whole expressions, commas inside brackets and strings included:
## `Rect2(a, b)` is ONE argument, which the lazy capture the other rows use would cut in half.
## An id here must also have its optional tail written in call order in its template.
const ORDERED_OPTIONAL_COMMA_ACE_IDS: PackedStringArray = [
	"CanvasItemDrawLine", "CanvasItemDrawRect", "CanvasItemDrawRectOutline", "CanvasItemDrawCircle",
	"CanvasItemDrawCircleOutline", "CanvasItemDrawArc", "CanvasItemDrawPolyline", "CanvasItemDrawPolygon",
	"CanvasItemDrawString", "CanvasItemDrawTexture", "CanvasItemDrawTextureRect",
	"CanvasItemDrawTextureRectRegion", "CanvasItemDrawSetTransform",
]

## What a row's parameter may read for the row to claim a line, for the rows whose template cannot say
## it in literal text. The filled rectangle and circle have a `filled` slot that the call fills with
## whatever it was given - but the row only means "filled", so a line passing `false` (the outline
## rows' literal) or a variable keeps the reading it already had instead of a row that would not say so.
const ENTRY_PARAM_GUARDS: Dictionary = {
	"CanvasItemDrawRect": {"filled": ["true"]},
	"CanvasItemDrawCircle": {"filled": ["true"]},
}

## The same promise, for two rows that live in a category most of whose verbs SHOULD lift. A
## positional sound's two knobs read under the player they belong to, which the lifted row cannot say.
const REVERSE_LIFT_EXCLUDED_ACE_IDS: PackedStringArray = [
	"AudioSetHearingDistance", "AudioSetFalloff",
	# Set Opacity and Opacity, for the reason Make A Copy gives below: `modulate.a = x` already opens as
	# "Set opacity to 50%" under the object's own name, and the row would claim the same line while
	# losing that name. They author; a hand-written line keeps the reading it already had.
	"SetOpacity", "Opacity",
	# The two drain loops are read as LOOPS (a `while` whose first statement takes from the list), never
	# as a term of an `if`: their template is the loop's guard, written for reading only.
	"ForEachPoppedFromFront", "ForEachPoppedFromBack",
	# The two mission-clock rows whose templates are a plain Set and a plain Add. Their VALUE is
	# the minutes:seconds field the picker offers, not a new spelling - so admitting them to the
	# reverse index would have them claim every assignment and every increment in every project, and
	# the shipped countdown reading already says what those lines are.
	"StartMissionTimer", "AddMissionTime",
	# The boolean pair. `x = y` is Set value's own template and `{var_name}` alone would claim
	# every bare identifier in every file - both rows say a CLEARER sentence about a line that
	# already lifts, so they author only and the general spellings keep their existing rows.
	"SetBool", "IsBoolSet",
	# The two Reset rows, for the same reason. What they write is a plain assignment - the value the
	# declaration starts the variable on, filled in by the compiler - so the line they leave is Set
	# value's own line and reopens as that row. Their templates hold slots no line spells, so admitted
	# they could only claim nothing or, worse, everything.
	"ResetVariable", "ResetVariables",
	# Make A Copy, for the same reason and no other: its template IS the instancing line, and the
	# shipped reading of an instantiate already says more about that line than the row can - it
	# gathers the instancing, the layer it went onto, where it was put and the property set on the
	# way in into ONE sentence, and it keeps the author's own name for the copy in it. The row is an
	# authoring word here; the reading stays the one that opens the line.
	"MakeNewCopy",
	# Place Of (3D), for a reason of the same kind: `{node}.global_position` is the line its 2D twin
	# already speaks for, character for character - global_position is the node's own word in both
	# dimensions. Two rows with one template would split every such line between them by registry
	# order alone, so the row that shipped first keeps the reading and this one is an authoring word.
	# Nothing is lost by it: the sentence the file gets is the same sentence either way, and the
	# emitted bytes are identical.
	"PlaceAtNode3D",
	# Set Position To Another Object (2D), for the same reason and one more: `global_position =
	# {other}.global_position` is its 3D twin's line to the character, and that twin's page is kept out
	# of this index above. Admitted, the 2D row would claim the line in EVERY script - a 3D one
	# included, where a Node2D row has no business - and the reading would trade the line's own object
	# for the row's. It authors; a hand-written copy keeps the reading the line already had.
	"SetPositionToObject2D",
	# The two view-and-layer rows whose template is a bare, very common property write. `size = {size}`
	# is a Control's size, a box shape's size, a viewport's size and a dozen more, and `offset = {by}`
	# is a line the shipped Set Offset row already speaks for. Admitted, the first would relabel every
	# `size = ...` line in every project as a view being resized; the second would split every
	# `offset = ...` line between two rows by registry order alone. Both are perfectly good AUTHORING
	# words on their own shelves - a view really is sized this way, a layer really is nudged this way -
	# and the emitted bytes are identical either way, so nothing is lost by leaving the reading to the
	# sentence that already covers those lines.
	"ViewSetSize", "LayerOffset",
	# The two destroy sentences that stand BESIDE a frozen row writing the identical line: Queue Free Now
	# writes `{object}.queue_free()`, which is Free Node's own template, and Is Still Here writes
	# `is_instance_valid({object})`, which is Object Still Exists's. Two rows with one template would
	# split every one of those lines between them by registry order alone; the shipped rows keep the
	# reading, and these two are authoring words. Nothing is lost by it - the sentence the file gets
	# is the same sentence either way, down to the byte.
	"DestroyNow", "IsStillHere",
	# Rows whose template is a perfectly ordinary line - `x = y`, `x = ""`,
	# `x += 1`, `x = load(p)`, `list[i]`, `list.size()`, `a in b`, `absf(a - b)`. Each is exactly
	# right for the row that writes it and hopelessly general for the index that reads lines BACK:
	# admitted, they would claim every assignment, every resource load and every list length in
	# every project, and the specific rows those lines belong to would stop being recognised. They
	# author fine; they just do not get to speak for lines nobody wrote them for.
	# CloseInputWindow stays out for a second reason now that it carries an optional Prompt tail:
	# `{open_flag} = false{prompt}` ends in a capture that needs at least one character, so admitted
	# it would claim every `x = false…` line in every project rather than the one row it writes.
	# (Its sibling OpenInputWindow needs no entry here: a template spanning two lines can never match
	# the single lines the reverse index is asked about, so the tail widens nothing.)
	"StartListeningForControl", "StopListeningForControl", "CloseInputWindow", "CountMashPress",
	# Buffer Input, now that it is counted in SECONDS, writes `{input} = <now> + {seconds}` -
	# which is the SAME line Open Input Window writes as its second one. That template spans two
	# lines and so never enters the index itself, and the window is put back together by the
	# reading; admitting the one-line buffer would have it claim the deadline line first and
	# leave the window as two unrelated rows. Every other "a moment from now" line in every
	# project is the same story. The FRAME-counted twin stays in the index, where
	# `Engine.get_physics_frames() + {frames}` means one thing and nothing else writes it.
	"BufferInput",
	# Show Only To writes `visibility_layer = 2`, and 2 is the whole problem: the READING says
	# `Show only to "minimap"` because it asks the project what it called that layer, where the
	# lifted row can only repeat the template's own words with the bitmask in them. Same rule as the
	# three excluded categories above - a lift is worth making only when the row reads at least as
	# well as the line it replaced, and here it does not. The row authors the same bytes either way.
	# (Draw In Front Of stays in: `z_index = other.z_index + 1` reads as its own sentence with the
	# node's own spelling in it, and the lifted row is the editable one.)
	"RenderingShowOnlyTo",
	"UsePalette", "CurrentWeapon", "SecretsFoundCount", "SecretAlreadyFound", "OffBeatBy",
	# The keycard rows, out for exactly the reason the secrets rows above are: `list.append(x)`,
	# `(a in b)` and `(not a in b)` are the list operations every project writes, and a keycard row
	# admitted to the index would speak for all of them. They author the same bytes either way; which
	# WORDS a line reads in is settled by the reading, which asks what the line is about (a list named
	# for keys, a key name beside it) before it says the word "key" at all.
	"PickUpKey", "HasKey", "NeedsKey",
	# Add Item authors one line of a menu; `x.add_item("y", 1)` is written by dropdowns, lists
	# and trees as well, and the whole point of the menu reading is that the RUN of those lines is
	# one bar naming the menu's items in order. Admitted to the reverse index the row would claim
	# each line separately, and the bar would never see a run to collapse.
	"MenuAddItem",
	# The facing rows exist once per HOST, because `flip_h` lives on four unrelated classes
	# and the picker must offer the row only where the node can do it. That is a picker fact, not a
	# reading one: `flip_h = true` is one line whichever class wrote it, so exactly ONE row speaks for
	# it in the reverse index and the rest of the host table authors only. The kept ones are the
	# shipped SetFlipH / SetFlipV and, for the scale spellings, the Node2D / Node3D rows.
	"SetMirroredSprite2D", "SetMirroredSprite3D", "SetMirroredTextureRect",
	"SetFlippedSprite3D", "SetFlippedTextureRect", "SetFlippedAnimatedSprite2D",
	"IsMirroredAnimatedSprite2D", "IsMirroredSprite3D", "IsMirroredTextureRect",
	"IsFlippedAnimatedSprite2D", "IsFlippedSprite3D", "IsFlippedTextureRect",
	"IsMirroredSpatial", "IsMirroredControl", "SetMirroredLabel3D",
	# Two Multiplayer rows whose template is another row's template, letter for letter. Reject
	# player writes the same `disconnect_peer(id)` line Kick player writes, and only the event above
	# it says which of the two a reader means - so the bare line reads as Kick, and Reject authors.
	# Started as writes `OS.has_feature(tag)`, which is exactly Platform Has Feature's line; that row
	# already speaks for every feature test in every project, multiplayer tag or not.
	"RejectPlayer", "StartedAs",
	# Despawn writes `queue_free()`, which is the line every project writes to remove any node at
	# all - the networked meaning is in WHERE it runs (on the owner, with a spawner watching), not in
	# the line. Admitted to the index it would relabel every removal in every project as a networking
	# row, so it authors only and a bare `queue_free()` keeps the row it already had.
	"Despawn",
	# Bone Position (2D), for the same reason Place Of (3D) is here: its template IS
	# `global_position`, which is the line the shipped place rows already speak for, character for
	# character. A bone in 2D is a node, and asking where a node is has one spelling - so admitting
	# this row would split every `global_position` read in every project between two rows by
	# registry order alone. It is an authoring word; the reading stays the one that opens the line.
	"BonePosition2D",
	# Just Reached Marker, for a different reason: its template names the state the compiler
	# synthesizes for it (`__marker_<uid>`), which exists only inside a sheet that applied the row.
	# There is no hand-written line for it to claim, and the shipped Reached Marker already speaks
	# for the marker comparison a person writes by hand.
	"AnimationJustPastMarker",
	# The two blend-tree writes whose template is `set("parameters/<something>/<field>", value)`.
	# That line already HAS a reading, and a richer one: the shipped animation aspect says
	# `CharacterBody3D ▸ Animation ▸ Set Locomotion blend to pace`, naming the object the tree
	# belongs to and grouping the line with the travel and one-shot lines written beside it.
	# Admitted to the reverse index these two claim the line first and it reads
	# `System ▸ set Locomotion blend to pace` instead - the object gone, the aspect gone, and two
	# of four lines of one block reading in a different shape from the other two. Same rule as the
	# rows above: a lift is worth making only when it reads at least as well as the line it
	# replaced. Both author the same bytes either way, so the picker keeps its blend-tree words and
	# a hand-written tree keeps the sentence that already opens it.
	"SetBlendPosition", "SetTreeTimeScale",
	# The weapon wheel's two steps. `{index} = ({index} + 1) % {weapons}.size()` is how ANY list is
	# stepped round - a patrol's next point, a menu's next entry - so as a template match they read
	# every such line as "Switch to next weapon" about a list that holds no weapons. The line keeps
	# its own words instead; the picker still offers both rows, and they still write the same bytes.
	"SwitchToNextWeapon", "SwitchToPreviousWeapon"
]


## The entries without any short spelling that another entry already has. A short spelling that read the
## same as a verb's own line (or as another short spelling) would change what a hand-written file opens
## as, so it is dropped and that verb keeps only its long spelling. Compared with the slot names blanked.
static func _without_colliding_folds(entries: Array) -> Array:
	var seen: Dictionary = {}
	var folded_count: Dictionary = {}
	for entry: Variant in entries:
		var shape: String = LiteralFold.shape(str((entry as Dictionary).get("variant", "")))
		if (entry as Dictionary).get("fold_floors", {}).is_empty():
			seen[shape] = true
		else:
			folded_count[shape] = int(folded_count.get(shape, 0)) + 1
	var kept: Array = []
	for entry: Variant in entries:
		if not (entry as Dictionary).get("fold_floors", {}).is_empty():
			var shape: String = LiteralFold.shape(str((entry as Dictionary).get("variant", "")))
			if seen.has(shape) or int(folded_count.get(shape, 0)) > 1:
				continue
		kept.append(entry)
	return kept


static func _compose_reverse_entries(all_descriptors: Array) -> Array:
	var entries: Array = []
	var brace_regex: RegEx = RegEx.new()
	brace_regex.compile("\\{[^}]*\\}")
	_append_reverse_entries(entries, brace_regex, all_descriptors, 0, all_descriptors.size())
	return _finish_reverse_entries(entries)


## The reverse index built a few descriptors at a time, for a caller that must not hold a frame (the Doctor warming
## the lifter's registries while the editor draws). Call it once a frame with a budget in microseconds until it
## answers true; the index it leaves is the one `_build_reverse_entries` builds in one go, entry for entry, because
## it runs the same two helpers over the same descriptors in the same order.
static var _stepped_build: Dictionary = {}


static func build_reverse_entries_step(budget_usec: int) -> bool:
	var count: int = ACERegistry.descriptor_count()
	if _cached_reverse_count == count and not _cached_reverse_entries.is_empty():
		_stepped_build = {}
		return true
	if _stepped_build.is_empty() or int(_stepped_build["count"]) != count:
		var brace_regex: RegEx = RegEx.new()
		brace_regex.compile("\\{[^}]*\\}")
		_stepped_build = {"count": count, "descriptors": ACERegistry.get_all_descriptors(), "entries": [], "brace": brace_regex, "at": 0}
	var descriptors: Array = _stepped_build["descriptors"]
	var started: int = Time.get_ticks_usec()
	var at: int = int(_stepped_build["at"])
	while at < descriptors.size():
		# A descriptor at a time, so the budget is looked at often: one is a fraction of a millisecond.
		_append_reverse_entries(_stepped_build["entries"], _stepped_build["brace"], descriptors, at, at + 1)
		at += 1
		if Time.get_ticks_usec() - started >= budget_usec:
			_stepped_build["at"] = at
			return false
	var built: Array = _finish_reverse_entries(_stepped_build["entries"])
	_kind_index = _index_by_kind(built)
	_cached_reverse_entries = built
	_cached_reverse_count = descriptors.size()
	_stepped_build = {}
	return true


static func _append_reverse_entries(entries: Array, brace_regex: RegEx, all_descriptors: Array, from: int, to: int) -> void:
	for descriptor_index: int in range(from, to):
		var descriptor: ACEDescriptor = all_descriptors[descriptor_index]
		var template: String = descriptor.codegen_template.strip_edges()
		var ordered_chain: bool = ORDERED_OPTIONAL_COMMA_ACE_IDS.has(descriptor.ace_id)
		if template.is_empty() or (template.contains("{,") and not OPTIONAL_COMMA_REVERSIBLE_ACE_IDS.has(descriptor.ace_id) and not ordered_chain):
			continue  # optional-segment templates are not reversible (v1), bar the rows named below
		# Helper ACEs are mostly forward-authoring conveniences with deliberately generic templates
		# ({code}, math expressions) that would shadow specific ACEs - kept out of the reverse index.
		# EXCEPT the statement catch-alls, admitted at LOWEST specificity (the literal_len sort at the
		# bottom puts them after every specific ACE) so they reverse-lift only what nothing else claims:
		# Set Property (`{target}.{property} = {value}`) and its compound-assign twins (`+= -= *= /=`),
		# Call Method (`{target}.{method}({args})`) (Stage B), plus Set Local Variable (`var {name} = {value}`)
		# and its typed/inferred siblings (Stage D) AND their `const` twins (`const {name} = {value}`, typed,
		# inferred), so a local declaration or constant in a hand-written body becomes a row, not a code cell.
		# Each has more literal chars than the bare-var forms, so `self.x += 1` prefers the property twin over
		# Add Variable, and typed outranks plain (`const N: int = 3` binds name="N"). Byte-verify gates all.
		if descriptor.category == "Helpers" and not (descriptor.ace_id in ["SetProperty", "AddToProperty", "SubtractFromProperty", "MultiplyProperty", "DivideProperty", "CallMethod", "DeclareLocalVar", "DoNothing", "KeepOnlyBits", "TurnBitsOn", "FlipBits", "ShiftBitsLeft", "ShiftBitsRight", "KeepRemainder", "RaiseToPower", "SetLocalVar", "SetLocalVarTyped", "SetLocalVarInferred", "SetLocalConst", "SetLocalConstTyped", "SetLocalConstInferred"]):
			continue
		# The categories whose lines the READING already says better than the row would. A lift is only
		# ever worth making when the row it produces reads at least as well as the line it replaced,
		# and for these three it does not: the reading names the object the row belongs to (AJAX, the
		# light itself, Video) and says a brightness as the percentage a reader set, where the lifted
		# row can only repeat the template's own words with the raw value in them. Nothing about the
		# bytes changes either way - a line kept verbatim re-emits exactly as it came in - so the only
		# question is which of the two a reader would rather have, and it is the reading.
		if REVERSE_LIFT_EXCLUDED_CATEGORIES.has(descriptor.category) \
				or REVERSE_LIFT_EXCLUDED_ACE_IDS.has(descriptor.ace_id):
			continue
		# And a row whose choices come out of the open project is never claimed by a template match,
		# for the reason its own flag gives: deciding that `material.set_shader_parameter(&"x", v)` is
		# a DIAL row takes a question only the project can answer - does that node wear a material,
		# and does its shader declare `x`. The family's matcher asks it before this index is reached,
		# and a line it cannot answer for keeps whichever row it already had.
		if descriptor.is_project_scoped:
			continue
		# `break` / `continue` are admitted but tagged loop_control: _match_entry only claims them inside a
		# lifted loop body (they are invalid GDScript anywhere else), so they never mis-claim a bare keyword
		# at function scope. (`pass` has no ACE - the compiler emits it only as an empty-body stub, so there
		# is nothing to reverse-lift and an empty block stays empty rather than gaining a spurious action.)
		var loop_control: bool = template in ["break", "continue"]
		var kind: String = ""
		match descriptor.ace_type:
			ACEDescriptor.ACEType.CONDITION:
				kind = "condition"
			ACEDescriptor.ACEType.ACTION:
				kind = "action"
			_:
				continue
		# Optional-prefix `{target.}` templates compile to two shapes - the blank-target host form
		# (`play()`) and the set-target form (`$Enemy.play()`) - so register a reverse entry for each.
		var spellings: Array = _ordered_comma_variants(_optional_prefix_variants(template)) if ordered_chain \
			else _optional_comma_variants(_optional_prefix_variants(template))
		# A template that guards a value (`maxf({seconds}, 0.001)`) is also written without the guard when
		# the value is a plain number, so the same verb reads both. The short spelling is added after the
		# long ones and only claims a line whose value really is a float literal at the floor or above.
		var fold_floors_of: Dictionary = {}
		for plain_variant: String in spellings.duplicate():
			var folded: Dictionary = LiteralFold.folded_variant(plain_variant)
			if not folded.is_empty() and not spellings.has(str(folded["template"])):
				spellings.append(str(folded["template"]))
				fold_floors_of[str(folded["template"])] = folded["floors"]
		for variant: String in spellings:
			# The grid rows take cells, and a cell written out has a comma of its own: `Vector2i(4, 1), 3.0`.
			var regex: RegEx = _template_to_regex(variant, ordered_chain or descriptor.category == "Grid Pathfinding")
			if regex == null:
				continue
			var literal_len: int = brace_regex.sub(variant, "", true).length()
			# A compound-assign template (`… += …`) can match a PLAIN assignment whose string value happens
			# to contain the operator (`label.text = "score += 1"`), producing a byte-identical but wrong row.
			# Record the operator so _match_entry can reject that case and fall through to Set Property / Set
			# Variable. (A real lvalue never has a plain ` = ` before the operator.)
			var assign_op: String = ""
			for op: String in [" += ", " -= ", " *= ", " /= ", " %= ", " &= ", " |= ", " ^= ", " <<= ", " >>= ", " **= "]:
				if variant.contains(op):
					assign_op = op
					break
			# A local declaration template (`var {name}…` / `const {name}…`) whose `{name}` capture is lazy
			# `.+?` can mis-carve a string value that contains `:`/`=` (a typed const `const S: T = V` regex
			# eats `const FMT = "a: b = c"` into name=`FMT = "a`). Flag it so _match_entry rejects any match
			# whose captured name is not a bare identifier, letting the plain (correct) template win.
			var decl_name: bool = variant.begins_with("var ") or variant.begins_with("const ")
			# A verb carrying a forwarding address is a SUPERSEDED spelling of a line the vocabulary
			# now writes another way. Recorded here so the sort below can prefer the current verb
			# whenever the two spell the same template - see the tie-break note there.
			var superseded: bool = not descriptor.successor_map().is_empty()
			entries.append({"provider": descriptor.provider_id, "ace_id": descriptor.ace_id, "kind": kind, "regex": regex, "literal_len": literal_len, "order": entries.size(), "assign_op": assign_op, "loop_control": loop_control, "decl_name": decl_name, "superseded": superseded, "variant": variant, "required_literal": _longest_literal_run(variant), "scope_trigger": str(TRIGGER_SCOPED_ACES.get(descriptor.ace_id, "")), "fold_floors": fold_floors_of.get(variant, {}), "dimension": _dimension_of(descriptor), "retry_regex": _call_on_answer_regex() if descriptor.ace_id == "CallMethod" else null})


## The second half of composing the reverse index: drops the short spellings that collide, orders the entries
## specific-first and marks the 2D / 3D twins.
static func _finish_reverse_entries(entries: Array) -> Array:
	entries = _without_colliding_folds(entries)
	# Try SPECIFIC templates before generic catch-alls. The Core generics (SetVar `{var_name} = {value}`,
	# CallFunction `{function_name}({args})`, …) use lazy `.+?` captures that match almost any
	# assignment/call, so in raw registry order they SHADOW every specific node ACE (`position = …`
	# would reverse-lift as SetVar). _match_entry is first-match, so stable-sort by literal-char count
	# (descending) - `velocity = {vel}` outranks `{var_name} = {value}`; the `order` tiebreaker keeps
	# registry order among equal-specificity twins (sort_custom is not guaranteed stable).
	#
	# A SUPERSEDED SPELLING NEVER WINS A TIE. Where a retired verb and the verb that replaced it write
	# the same template - `{target.}play({from_position})` and `{target.}play({from})` are the same
	# line to the character once the slots are taken out - the two entries have equal literal_len, and
	# a tie broken by registration order alone means a hand-written `$Sfx.play(0.5)` reads back as
	# whichever module happens to sort first. That is an alphabetical accident deciding whether an
	# opened `.gd` file grows a migration row, so it is decided here instead: a verb with no
	# forwarding address is preferred over a verb that has one, and only then does registry order
	# speak. A superseded verb keeps its entry - a stored `.tres` sheet still names it, and its
	# template still compiles - it simply stops claiming lines the current spelling would claim.
	entries.sort_custom(func(a, b):
		if a["literal_len"] != b["literal_len"]:
			return a["literal_len"] > b["literal_len"]
		if bool(a["superseded"]) != bool(b["superseded"]):
			return not bool(a["superseded"])
		if (a["fold_floors"] as Dictionary).is_empty() != (b["fold_floors"] as Dictionary).is_empty():
			return (a["fold_floors"] as Dictionary).is_empty()
		return a["order"] < b["order"])
	_note_dimension_twins(entries)
	return entries


## Which dimension a verb is written for: "2d", "3d" or "" (either, or not about one). The node class it
## names says first, then its id, then its picker category.
static func _dimension_of(descriptor: ACEDescriptor) -> String:
	for text: String in [descriptor.node_type, descriptor.ace_id, descriptor.category]:
		if text.ends_with("3D") or text.contains("3D"):
			return "3d"
		if text.ends_with("2D") or text.contains("2D"):
			return "2d"
	return ""


## A 2D verb and its 3D twin write the same line, and whichever registered first claims it. In the sorted
## index, marks each such first-place 2D entry with the first 3D entry that writes the same template, so a
## 3D file can read the line as the 3D verb. Entries are shared and read-only afterwards, so this is the
## only place they are written to.
static func _note_dimension_twins(entries: Array) -> void:
	var first_of: Dictionary = {}
	var first_3d_of: Dictionary = {}
	for entry: Variant in entries:
		var key: String = "%s|%s" % [str((entry as Dictionary)["kind"]), str((entry as Dictionary)["variant"])]
		if not first_of.has(key):
			first_of[key] = entry
		if str((entry as Dictionary)["dimension"]) == "3d" and not first_3d_of.has(key):
			first_3d_of[key] = entry
	for key: Variant in first_of.keys():
		var winner: Dictionary = first_of[key]
		if str(winner["dimension"]) == "2d" and first_3d_of.has(key):
			winner["twin_3d"] = {"provider": (first_3d_of[key] as Dictionary)["provider"], "ace_id": (first_3d_of[key] as Dictionary)["ace_id"]}


static func _index_by_kind(reverse_entries: Array) -> Array:
	var by_kind: Dictionary = {}
	for entry: Variant in reverse_entries:
		(by_kind.get_or_add(str((entry as Dictionary).get("kind", "")), []) as Array).append(entry)
	for kind: String in by_kind:
		var of_kind: Array = by_kind[kind]
		by_kind[kind] = [of_kind, EventForgeLiftTable.gram_index(of_kind, "required_literal")]
	return [reverse_entries, reverse_entries.size(), by_kind]


## The entries of one kind whose required text the line holds, in the reverse index's own order. Every other
## test an entry has to pass is still asked by the caller.
static func _possible_entries(line: String, reverse_entries: Array, kind: String) -> Array:
	var held: Array = _kind_index
	if held.is_empty() or not is_same(held[0], reverse_entries) or int(held[1]) != reverse_entries.size():
		held = _index_by_kind(reverse_entries)
		_kind_index = held
	var of_kind: Array = (held[2] as Dictionary).get(kind, [])
	var possible: Array = []
	if of_kind.is_empty():
		return possible
	for position: int in EventForgeLiftTable.gram_positions(of_kind[1], line):
		possible.append((of_kind[0] as Array)[position])
	return possible


static func _match_entry(line: String, reverse_entries: Array, kind: String, in_loop: bool = true, scope_trigger: String = "") -> Dictionary:
	# A call to a function THIS FILE declares is that call, whatever else in the vocabulary happens to
	# spell the same words. `restart()` beside a `func restart():` in the same script means the
	# author's own function; a particle verb whose template is also `restart()` is more specific by
	# character count and used to win, so the row said "Restart particles" about a call that restarts
	# a menu. The emitted line is identical either way - only the sentence was wrong.
	var own_call: bool = kind == "action" and _is_own_function_call(line)
	for entry: Variant in _possible_entries(line, reverse_entries, kind):
		if str((entry as Dictionary).get("kind", "")) != kind:
			continue
		if own_call and str((entry as Dictionary).get("ace_id", "")) != "CallFunction":
			continue
		# A loop-control action (`break`/`continue`) is only valid - and only lifts - inside a loop body.
		if bool((entry as Dictionary).get("loop_control", false)) and not in_loop:
			continue
		# A trigger-scoped entry reads that trigger's arguments (see TRIGGER_SCOPED_ACES), so it is only
		# in the running inside that handler - elsewhere the same text is ordinary game code.
		var entry_scope: String = str((entry as Dictionary).get("scope_trigger", ""))
		if not entry_scope.is_empty() and entry_scope != scope_trigger:
			continue
		# Cheap necessary conditions before the expensive one. The pattern is anchored and every
		# placeholder needs at least one character, so a line shorter than the template's literal text
		# cannot match; and it must contain the template's longest literal run (see
		# _longest_literal_run). Hundreds of entries are scanned per line, so rejecting the impossible
		# ones with a length compare and a substring search - instead of a PCRE run each - is where
		# most of the matching time went. Neither test can reject a line the regex would have matched.
		if line.length() < int((entry as Dictionary).get("literal_len", 0)):
			continue
		var required_literal: String = str((entry as Dictionary).get("required_literal", ""))
		if not required_literal.is_empty() and not line.contains(required_literal):
			continue
		var regex: RegEx = (entry as Dictionary).get("regex")
		var regex_match: RegExMatch = regex.search(line)
		if regex_match == null:
			continue
		# Reject a compound-assign that only matched because the operator sits inside a plain assignment's
		# string value (`x = "a += b"`): a genuine `x += …` has no plain ` = ` before the operator.
		var assign_op: String = str((entry as Dictionary).get("assign_op", ""))
		if not assign_op.is_empty():
			var op_index: int = line.find(assign_op)
			if op_index != -1 and line.substr(0, op_index).contains(" = "):
				continue
		var params: Dictionary = {}
		var lopsided: bool = false
		for group_name: String in regex.get_names():
			params[group_name] = regex_match.get_string(group_name)
			# A captured param is always a WHOLE expression, so its brackets and quotes must balance.
			# A lazy capture that stopped mid-expression produces a lopsided one - `add_look((event as
			# InputEventMouseMotion).relative.x, …)` matched Call Method as target `add_look((event as
			# InputEventMouseMotion)`, method `relative.x, `, which reads as nonsense on the row. Reject
			# it here and the next candidate (Call Function, whose capture spans the whole argument
			# list) claims the line instead.
			if not _is_balanced_expression(str(params[group_name])):
				lopsided = true
				break
		if lopsided:
			# The lazy capture stopped at the first `(` of a call that is itself the receiver of another
			# (`a().b(x)`), so the answer of the first call is split in two. The same line is read once
			# more with the receiver kept whole: each capture balanced, the method a bare name.
			var retry_regex: RegEx = (entry as Dictionary).get("retry_regex")
			if retry_regex == null:
				continue
			regex_match = retry_regex.search(line)
			if regex_match == null:
				continue
			params = {}
			for group_name: String in retry_regex.get_names():
				params[group_name] = regex_match.get_string(group_name)
				if not _is_balanced_expression(str(params[group_name])):
					lopsided = true
					break
				lopsided = false
			if lopsided:
				continue
		# A row that means one answer for a slot (see ENTRY_PARAM_GUARDS) only claims a line that gives it.
		var guards: Dictionary = ENTRY_PARAM_GUARDS.get(str((entry as Dictionary).get("ace_id", "")), {})
		var guarded: bool = false
		for guarded_param: Variant in guards.keys():
			if params.has(guarded_param) and not (guards[guarded_param] as Array).has(str(params[guarded_param]).strip_edges()):
				guarded = true
		if guarded:
			continue
		# A row must say what its line does: a box cut out of the middle of an expression would not.
		if not _reads_truly(str((entry as Dictionary).get("variant", "")), kind, params):
			continue
		# A declaration template's `{name}` must be a bare identifier - otherwise the lazy capture carved a
		# string/expression value at an internal `:` or `=` (see decl_name). Reject so the plain form wins.
		if bool((entry as Dictionary).get("decl_name", false)) and not _is_bare_identifier(str(params.get("name", ""))):
			continue
		# A local declared with no first value names a type and nothing after it: `var x: int = 5` is a
		# declaration WITH a value, whichever entry reads it, and a type word never holds an `=` or a space.
		if str((entry as Dictionary).get("ace_id", "")) == "DeclareLocalVar" and (str(params.get("var_type", "")).contains("=") or str(params.get("var_type", "")).contains(" ") and not str(params.get("var_type", "")).contains(",")):
			continue
		# Is The Same Object's `{a} == {b}` matches every equality there is. It may only CLAIM one
		# that reads as an identity test; anything else falls through to Compare Variable, whose
		# `{var_name} {op} {value}` says what `i == 1` actually asks. Same bytes either way.
		if str((entry as Dictionary).get("ace_id", "")) == "IsSameObject" and not _reads_as_object_identity(params):
			continue
		# Is A Kind Of writes the `is` type test, which an opened file already reads in its own words (the
		# narrowed-receiver reading: "other is a Node2D", and the calls under it that use the narrowed
		# type). The row AUTHORS the line; a hand-written one keeps that reading, so no file's rows
		# move words because the verb exists. Same bytes either way.
		# Also Run Parent Function (`super(...)`) is held to the same rule: a file that already calls super
		# keeps the words its call rows have.
		if str((entry as Dictionary).get("ace_id", "")) in ["IsAKindOf", "CallParentFunction"]:
			continue
		# Ray Result Hit Something writes `not {result}.is_empty()`, which is how any list, text or dictionary
		# is asked whether it holds something. It only claims a ray's answer: the cast itself, or a name the
		# file keeps one in (see _note_ray_results).
		if str((entry as Dictionary).get("ace_id", "")) in ["RayResultHit2D", "RayResultHit3D"] \
				and not str(params.get("result", "")).contains("intersect_ray(") \
				and not _ray_result_names.has(str(params.get("result", "")).trim_prefix("self.")):
			continue
		if str((entry as Dictionary).get("ace_id", "")) == "GridCellCost" and not _names_a_grid_cell(params):
			continue
		# A keycard is a name in a list, so `keys.append("red_key")` is Push Back's spelling
		# exactly. Push Back steps aside for the one shape that is unmistakably about keys - a list
		# named for keys, with a key name going into it - which leaves the line for the reading that
		# says "Pick up key". Every other append in every project still reads as Push Back, and the
		# bytes are the same line either way, so nothing about what the file compiles to moves.
		if KEYCARD_SHADOWED_ACES.has(str((entry as Dictionary).get("ace_id", ""))) and _reads_as_keycard(params):
			continue
		# A spelling without the guard only claims a line whose value is a float literal at the floor or
		# above; anything else (a name, an int, a smaller number) was not written by a row that folds.
		var fold_floors: Dictionary = (entry as Dictionary).get("fold_floors", {})
		var fold_refused: bool = false
		for folded_slot: Variant in fold_floors.keys():
			if not LiteralFold.is_foldable_value(str(params.get(folded_slot, "")), str(fold_floors[folded_slot])):
				fold_refused = true
		if fold_refused:
			continue
		# In a 3D file the same line read by the 2D verb that registered first is read by its 3D twin.
		var twin: Dictionary = (entry as Dictionary).get("twin_3d", {})
		if not twin.is_empty() and SpawnRunLift.host_is_3d():
			return {"provider": twin["provider"], "ace_id": twin["ace_id"], "params": params, "folds_literals": not fold_floors.is_empty()}
		return {"provider": (entry as Dictionary).get("provider"), "ace_id": (entry as Dictionary).get("ace_id"), "params": params, "folds_literals": not fold_floors.is_empty()}
	return {}


## Whether a row filled with `params` says what the line says. A comparison's side may not hold an `and`
## or an `or` of its own (`hp > 3 and speed < 5` is not "hp > (3 and speed < 5)"), and what is multiplied
## by the frame time may not hold anything that binds looser than `*`.
static func _reads_truly(template: String, kind: String, params: Dictionary) -> bool:
	var comparison: bool = kind == "condition" and (template.contains("{op}") or template.contains("} == {")
		or template.contains("} != {") or template.contains("} < ") or template.contains("} > ")
		or template.contains("} <= ") or template.contains("} >= "))
	var timed: bool = template.contains("} * {delta_t}")
	if not comparison and not timed:
		return true
	for param_name: Variant in params.keys():
		var bare: String = _top_level_of(str(params[param_name]))
		if comparison and (bare.contains(" and ") or bare.contains(" or ") or bare.contains("&&") or bare.contains("||")):
			return false
		if timed and template.contains("{%s} * {delta_t}" % param_name):
			for looser: String in [" + ", " - ", " and ", " or ", " if ", " < ", " > ", " == ", " != ", " <= ", " >= "]:
				if bare.contains(looser):
					return false
	return true


## `expression` with its strings and everything inside brackets taken out.
static func _top_level_of(expression: String) -> String:
	var bare: PackedStringArray = PackedStringArray()
	var depth: int = 0
	var quote: String = ""
	var index: int = 0
	while index < expression.length():
		var character: String = expression[index]
		if not quote.is_empty():
			if character == "\\":
				index += 1
			elif character == quote:
				quote = ""
		elif character == "\"" or character == "'":
			quote = character
		elif character in "([{":
			depth += 1
		elif character in ")]}":
			depth -= 1
		elif depth == 0:
			bare.append(character)
		index += 1
	return "".join(bare)


## The generic list rows that must NOT claim a keycard line, because the reading has better
## words for it. Frozen alongside the keycard reading: dropping an id back out here would silently
## swap those rows' words back to the list spelling.
const KEYCARD_SHADOWED_ACES: Dictionary = {"ArrayAppend": true}


## Whether a matched row is about KEYS rather than about a list: it names a list called `keys`
## (or `<colour>_keys`) AND a key beside it - a quoted name ending `_key`, or the `needs_key` a door
## carries. Both halves are required, so a `keys.append(score)` is still a plain push back and an
## `inventory.append("red_key")` still reads as the inventory line it is.
static func _reads_as_keycard(params: Dictionary) -> bool:
	var names_a_list: bool = false
	var names_a_key: bool = false
	for value: Variant in params.values():
		var text: String = str(value).strip_edges()
		if _is_bare_identifier(text) and (text == "keys" or text.ends_with("_keys")):
			names_a_list = true
		elif text.begins_with("\"") and text.ends_with("_key\""):
			names_a_key = true
		elif text == "needs_key" or text.ends_with(".needs_key"):
			names_a_key = true
	return names_a_list and names_a_key


## True when brackets and quotes balance across the text - the shape any complete GDScript expression
## has. Quote-aware, so a bracket inside a string literal never counts. Empty text is balanced.
static func _is_balanced_expression(text: String) -> bool:
	var round_depth: int = 0
	var square_depth: int = 0
	var curly_depth: int = 0
	var quote: String = ""
	var index: int = 0
	while index < text.length():
		var character: String = text[index]
		if not quote.is_empty():
			if character == "\\":
				index += 2
				continue
			if character == quote:
				quote = ""
			index += 1
			continue
		if character == "#":
			# A note ends at its line's end, which in a statement held together across lines is the next break mark.
			var note_end: int = text.find(BREAK_MARK, index)
			if note_end < 0:
				break
			index = note_end
			continue
		match character:
			"\"", "'":
				quote = character
			"(":
				round_depth += 1
			")":
				round_depth -= 1
			"[":
				square_depth += 1
			"]":
				square_depth -= 1
			"{":
				curly_depth += 1
			"}":
				curly_depth -= 1
		if round_depth < 0 or square_depth < 0 or curly_depth < 0:
			return false
		index += 1
	return round_depth == 0 and square_depth == 0 and curly_depth == 0 and quote.is_empty()


## The file's object-typed member names, read off its `var`/`@onready var` declarations. Only a
## declaration with an EXPLICIT annotation counts: `var host: Node` says what it holds, `var best = null`
## does not, and guessing would be exactly the confident lie this whole grammar refuses.
static func _object_names_from_source(source: String) -> Dictionary:
	var names: Dictionary = {}
	var declaration: RegEx = RegEx.new()
	if declaration.compile("^(?:@onready\\s+)?var\\s+([A-Za-z_][A-Za-z0-9_]*)\\s*:\\s*([A-Za-z_][A-Za-z0-9_]*)") != OK:
		return names
	for line: String in source.split("\n"):
		if line.begins_with("\t") or line.begins_with(" "):
			continue  # a member is written at file scope; a local is somebody else's business
		var found: RegExMatch = declaration.search(line.strip_edges())
		if found == null:
			continue
		if found.get_string(2) in VALUE_TYPE_NAMES:
			continue
		names[found.get_string(1)] = true
	return names


## True when an `==` / `!=` is really asking "are these the SAME OBJECT" rather than "is this value
## that value". The reverse template of Is The Same Object is the bare `{a} == {b}`, which matches
## every equality ever written, so without this test `if i == 1:` read "i is the same object as 1".
## One side has to be recognisably a reference: `null`, `self`, a `$Node` / `%Node` path, a lookup that
## returns a node, or a member the file declared with an object type.
static func _reads_as_object_identity(params: Dictionary) -> bool:
	return _is_object_expression(str(params.get("a", ""))) or _is_object_expression(str(params.get("b", "")))


## True when one side of an equality is clearly a node/object reference (see _reads_as_object_identity).
static func _is_object_expression(text: String) -> bool:
	var expression: String = text.strip_edges()
	if expression.is_empty():
		return false
	if expression in ["null", "self"]:
		return true
	if expression.begins_with("$") or expression.begins_with("%"):
		return true
	for lookup: String in ["get_node(", "get_parent()", "get_owner()", "get_tree()", "instantiate()"]:
		if expression.contains(lookup):
			return true
	return _is_bare_identifier(expression) and _object_reference_names.has(expression)


## True when the text is a single GDScript identifier (no spaces, operators, or quotes) - used to reject a
## declaration whose `{name}` capture actually swallowed part of a string/typed value.
static func _is_bare_identifier(text: String) -> bool:
	if text.is_empty():
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("^[A-Za-z_][A-Za-z0-9_]*$")
	return regex.search(text) != null


## Expands an optional-prefix template `{name.}foo` into the two shapes it can compile to, so both
## round-trip: the blank-target form (`foo`) and the set-target form (`{name}.foo`, where `{name}`
## reverses to a named capture). Templates without `{name.}` pass through as a one-element list.
## (Multi-line `{name.}` templates also expand, but stay single-line-unmatchable like every multi-line
## template - harmless; they were never line-reversible.)
static func _optional_prefix_variants(template: String) -> Array:
	var prefix_re: RegEx = RegEx.new()
	prefix_re.compile("\\{([A-Za-z_][A-Za-z0-9_]*)\\.\\}")
	var hit: RegExMatch = prefix_re.search(template)
	if hit == null:
		return [template]
	var placeholder: String = hit.get_string(0)  # e.g. "{target.}"
	var capture_name: String = hit.get_string(1)  # e.g. "target"
	return [template.replace(placeholder, ""), template.replace(placeholder, "{%s}." % capture_name)]


## Each template with every `{, x}` optional comma spelled both ways: dropped, and as `, {x}`. A
## template with none comes back as it went in, so this only ever widens the opted-in rows.
static func _optional_comma_variants(templates: Array) -> Array:
	var comma_re: RegEx = RegEx.new()
	comma_re.compile("\\{, ([A-Za-z_][A-Za-z0-9_]*)\\}")
	var spelled: Array = []
	for template: Variant in templates:
		var text: String = str(template)
		var hit: RegExMatch = comma_re.search(text)
		if hit == null:
			spelled.append(text)
			continue
		spelled.append_array(_optional_comma_variants([text.replace(hit.get_string(0), ""),
			text.replace(hit.get_string(0), ", {%s}" % hit.get_string(1))]))
	return spelled


## Each template with its `{, x}` optional commas read as an ordered chain: the first k given and the
## rest dropped, for k from all down to none. The chain is what a call with trailing default arguments is.
static func _ordered_comma_variants(templates: Array) -> Array:
	var comma_re: RegEx = RegEx.new()
	comma_re.compile("\\{, ([A-Za-z_][A-Za-z0-9_]*)\\}")
	var spelled: Array = []
	for template: Variant in templates:
		var text: String = str(template)
		var hits: Array[RegExMatch] = comma_re.search_all(text)
		if hits.is_empty():
			spelled.append(text)
			continue
		for given: int in range(hits.size(), -1, -1):
			var written: String = ""
			var cursor: int = 0
			for index: int in range(hits.size()):
				written += text.substr(cursor, hits[index].get_start() - cursor)
				if index < given:
					written += ", {%s}" % hits[index].get_string(1)
				cursor = hits[index].get_end()
			spelled.append(written + text.substr(cursor))
	return spelled


## The pattern for ONE call argument: any expression with its brackets and quotes balanced and no comma
## outside them. Built once to a depth of four nested brackets, which is more than any argument a
## sheet is likely to hold (`Rect2(Vector2(a, b), Vector2(c, d))` is two deep).
static func _argument_pattern() -> String:
	if _argument_pattern_cache.is_empty():
		var quoted: String = "\"(?:[^\"\\\\]|\\\\.)*\"|'(?:[^'\\\\]|\\\\.)*'"
		var plain: String = "[^()\\[\\]{}\"']"
		var inside: String = "(?:" + plain + "|" + quoted + ")*"
		for _depth: int in range(4):
			var group: String = "\\(" + inside + "\\)|\\[" + inside + "\\]|\\{" + inside + "\\}"
			inside = "(?:" + plain + "|" + quoted + "|" + group + ")*"
		_argument_pattern_cache = "(?:[^()\\[\\]{}\"',]|" + quoted + "|\\(" + inside + "\\)|\\[" + inside + "\\]|\\{" + inside + "\\})+"
	return _argument_pattern_cache


static var _argument_pattern_cache: String = ""


## `{target}.{method}({args})` read with the receiver kept whole, for a call whose receiver is the
## answer of another call (`a().b(x)`, `load(p).f()`, `x.get_y().sig.connect(f)`). The target is the
## longest balanced run that still leaves `.name(...)` after it, the method a bare name, and the
## arguments everything inside the last brackets.
static func _call_on_answer_regex() -> RegEx:
	var regex: RegEx = RegEx.new()
	regex.compile("^(?<target>" + _argument_pattern() + ")\\.(?<method>[A-Za-z_][A-Za-z0-9_]*)\\((?<args>.*)\\)$")
	return regex


## "{amount}" placeholders become lazy named captures; everything else matches literally.
## The longest run of LITERAL text in a template - the cheap prefilter _match_entry tries before it
## pays for a regex. _template_to_regex emits every literal run escaped verbatim into an anchored
## pattern, and no run sits inside an alternation or an optional group, so any line the pattern can
## match must CONTAIN this run. String.contains is far cheaper than a PCRE search, and the index holds
## hundreds of entries that are scanned per line, so skipping the ones that cannot possibly match is
## most of the matching cost. Segmented exactly like _template_to_regex (same brace walk, same
## "a brace pair that is not a parameter name is literal text" rule) so the two cannot drift.
## Empty when the template is all placeholders - then there is nothing to prefilter on.
static func _longest_literal_run(template: String) -> String:
	var longest: String = ""
	var cursor: int = 0
	while cursor < template.length():
		var open: int = template.find("{", cursor)
		if open == -1:
			var tail: String = template.substr(cursor)
			return tail if tail.length() > longest.length() else longest
		var close: int = template.find("}", open)
		if close == -1:
			var rest: String = template.substr(cursor)
			return rest if rest.length() > longest.length() else longest
		var literal: String = template.substr(cursor, open - cursor)
		if literal.length() > longest.length():
			longest = literal
		var param_name: String = template.substr(open + 1, close - open - 1)
		if not _is_bare_identifier(param_name):
			# Not a capture - the braces are literal code (an empty dictionary literal above all), and
			# _template_to_regex escapes them into the pattern as text, so they may join this run.
			var braced: String = template.substr(open, close - open + 1)
			if braced.length() > longest.length():
				longest = braced
		cursor = close + 1
	return longest


static func _template_to_regex(template: String, balanced: bool = false) -> RegEx:
	var pattern: String = "^"
	var cursor: int = 0
	while cursor < template.length():
		var open: int = template.find("{", cursor)
		if open == -1:
			pattern += _escape_regex(template.substr(cursor))
			break
		var close: int = template.find("}", open)
		if close == -1:
			pattern += _escape_regex(template.substr(cursor))
			break
		pattern += _escape_regex(template.substr(cursor, open - cursor))
		var param_name: String = template.substr(open + 1, close - open - 1)
		# A brace pair that does not spell a parameter NAME is literal code, not a capture - GDScript's
		# empty-dictionary literal `{}` above all. Injected raw it becomes an illegal group name
		# (`(?<>.+?)`), which fails the whole compile: the ACE drops out of the reverse index and every
		# lift attempt prints a PCRE error. Matching it as text keeps both the pattern and the console clean.
		if not _is_bare_identifier(param_name):
			pattern += _escape_regex(template.substr(open, close - open + 1))
			cursor = close + 1
			continue
		# Call-argument captures may legitimately be empty - a zero-arg call like `landed.emit()`,
		# `jump()` or `super()` - so `{args}` uses a zero-or-more lazy capture; every other placeholder
		# (value, expression, target…) still requires at least one char. An empty match can only land
		# against the literal `()` in the template, so this never over-claims, and it round-trips.
		var quantifier: String = "*?" if param_name == "args" else "+?"
		# A placeholder the template REPEATS (`{var_name} = not {var_name}`) must match the same text
		# both times - a backreference, not a second capture. Without it Toggle claimed
		# `_running = not _phases.is_empty() and ...` with var_name = _running, re-emitted it as
		# `_running = not _running`, and the whole file reverted on the byte-verify.
		if pattern.contains("(?<%s>" % param_name):
			pattern += "\\k<%s>" % param_name
		else:
			# The frame time is `delta` or the call that answers it, and nothing longer: a factor written in front of it belongs to the rate,
			# where the row shows it.
			var wanted: String = "delta|get_process_delta_time\\(\\)|get_physics_process_delta_time\\(\\)" if param_name == "delta_t" else (_argument_pattern() if balanced else "." + quantifier)
			pattern += "(?<%s>%s)" % [param_name, wanted]
		cursor = close + 1
	pattern += "$"
	var regex: RegEx = RegEx.new()
	return regex if regex.compile(pattern) == OK else null


static func _escape_regex(text: String) -> String:
	var escaped: String = ""
	for character in text:
		escaped += ("\\" + character) if character in "\\^$.|?*+()[]{}" else character
	return escaped


## Sets `cancel_requested` on behalf of another script. A static variable assigned from outside its own script marks that script as
## edited, and Godot's scene save then rewrites every edited script (a reload each, seconds in all); a write made here does not.
static func set_cancel_requested(value: bool) -> void:
	cancel_requested = value


## Sets `lift_lock` on behalf of another script. A static variable assigned from outside its own script marks that script as
## edited, and Godot's scene save then rewrites every edited script (a reload each, seconds in all); a write made here does not.
static func set_lift_lock(value: Mutex) -> void:
	lift_lock = value


## Sets `progress_functions_done` on behalf of another script. A static variable assigned from outside its own script marks that script as
## edited, and Godot's scene save then rewrites every edited script (a reload each, seconds in all); a write made here does not.
static func set_progress_functions_done(value: int) -> void:
	progress_functions_done = value


## Sets `progress_functions_total` on behalf of another script. A static variable assigned from outside its own script marks that script as
## edited, and Godot's scene save then rewrites every edited script (a reload each, seconds in all); a write made here does not.
static func set_progress_functions_total(value: int) -> void:
	progress_functions_total = value


## Sets `progress_phase` on behalf of another script. A static variable assigned from outside its own script marks that script as
## edited, and Godot's scene save then rewrites every edited script (a reload each, seconds in all); a write made here does not.
static func set_progress_phase(value: String) -> void:
	progress_phase = value


## Sets `scene_source_path` on behalf of another script. A static variable assigned from outside its own script marks that script as
## edited, and Godot's scene save then rewrites every edited script (a reload each, seconds in all); a write made here does not.
static func set_scene_source_path(value: String) -> void:
	scene_source_path = value

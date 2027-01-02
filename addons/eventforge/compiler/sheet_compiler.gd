# EventForge - Event sheet compiler
# Compiles EventSheetResource assets into deterministic GDScript output.
#
# THE PIPELINE (main path, in emission order - each phase is a "## …" section below):
#   1. includes merge (event-sheet-style; policy-gated - see _merge_includes/_addon_policy)
#   2. header comments, @tool, @ace_tags, @icon, class_name, extends
#   3. behavior host accessor (behavior_mode)
#   4. enums → signals → variables (with Inspector attributes) → tree variables
#      → group locals → stateful-condition members → Lane B uses-instances
#   5. class-level raw GDScript blocks
#   6. trigger sections (events grouped per trigger; _emit_event_body does rows,
#      pick filters/loops, stateful preludes, breakpoints, actions, sub-events)
#   7. sheet functions, deferred comments, provider/stateful member insertion
# The EXTERNAL path (_compile_external) is order-preserving instead: rows re-emit in
# file order so untouched GDScript-backed sheets reproduce byte-identically.
# CONTRACTS: parity (plain GDScript, no runtime indirection), lossless round-trips,
# bake-at-apply (templates), policy-gates-never-bytes (composition).
@tool
class_name EventSheetCompiler
extends RefCounted

## The four group-filtered touch triggers. Loaded by path rather than by class name so the
## compiler stays usable before the editor's class cache has seen the script.
const CollisionFilters := preload("res://addons/eventforge/registration/collision_filters.gd")

## The one reading of the trust line a scene file draws - the name of the function Scene File Is
## Data-Only compiles to, and the definition written in beside it. Loaded by path for the same reason
## the filters are: the compiler runs before the editor's class cache has seen anything.
const SceneTrust := preload("res://addons/eventforge/scene_trust.gd")

## The one reading of an annotation spec line - the split both annotation readers use. The emitter
## reads its OWN output back through it before shipping a line, because a line that does not read
## back the way it was meant publishes one vocabulary and opens as another. Loaded by path for the
## same reason the two above are.
const SpecText := preload("res://addons/eventforge/registration/annotation_spec_text.gd")
## The one place the starting value of an exported packed list is spelled (loaded by path).
const PACKED_LISTS := "res://addons/eventforge/packed_lists.gd"
## How the parameters of a function are written, read and written back.
const PARAM_SPELLING := "res://addons/eventforge/param_spelling.gd"

## A guarded plain number written as the number, for the rows that ask for it.
const LiteralFold := preload("res://addons/eventforge/compiler/literal_fold.gd")

## The spellings the editor's readers recognise this compiler's output by. They live in a file that
## names nothing heavy, so a reader can ask for them without compiling this one.
const Spellings := preload("res://addons/eventforge/compiler/compiler_spellings.gd")
## What a variable's Save choice compiles to, and the importer's way of reading it back.
const SaveChoices := preload("res://addons/eventforge/compiler/save_choices.gd")
## A group's header line and switch flag in a script that is its own sheet, kept in step with the group.
const GroupHeaders := preload("res://addons/eventforge/compiler/group_headers.gd")
## A trigger handler's parameters the events under it never read, written `_name` (Godot's own cure for
## "The parameter is never used"). Heads are marked as they are written and spelled once the file is.
const UnusedParams := preload("res://addons/eventforge/compiler/unused_params.gd")
## Typed variables for the nodes a sheet calls. Loaded by path, and only for a sheet that keeps them, so a sheet
## that does not never compiles it.
const NODE_VARIABLES_PATH := "res://addons/eventforge/compiler/node_variables.gd"
## Who wires a trigger's signal, the script or the scene. By path: the first open of a sheet does not compile it.
const SCENE_WIRING_PATH := "res://addons/eventforge/compiler/scene_wiring.gd"
const BehaviorPreviewEmit := preload("res://addons/eventforge/compiler/behavior_preview_emit.gd")
## Stamped by the lift on a kept handler head that was already spelled the compiler's way, so the
## compiler may spell it again against the body it has now.
const UNUSED_PARAMS_SPELLED_META: String = "__source_trigger_header_spelled"

const VERSION: String = "0.22.0"
## How many blank lines an opened file ended with under its last lifted function, as transient meta
## on the sheet. The lift writes it and the external path writes the lines back.
const TRAILING_BLANKS_META: StringName = &"__source_trailing_blanks"
## The handlers an opened file ended with, in its order: [name, blank lines above, `_ready` header].
const HANDLER_ORDER_META := "__source_handler_order"
## The uid an opened group's header line was read from, as transient meta on the EventGroup, so a
## renamed group still finds its own line (the group headers pass, compiler/group_headers.gd).
const SOURCE_GROUP_SLUG_META: StringName = &"__source_group_slug"
## Every uid the opened file's groups were read from, as transient meta on the sheet: a header whose
## uid is here and whose group is gone belonged to a group that was deleted.
const SOURCE_GROUP_SLUGS_META: StringName = &"__source_group_slugs"
## The doc line above the generated _validate_property. Frozen: files already carry it, and the
## importer reads it to know the function below is the generated one.
const INSPECTOR_CONDITIONS_DOC: String = "## Inspector conditions (Show If / Lock Unless) — generated; edit via the Variable dialog."

## The prefix EVERY shared helper this compiler writes carries. They are the compiler's own plumbing -
## one definition per file, appended last, never something anybody sat down and wrote - so a reader
## opening an emitted file must not be shown them as the author's own functions, and the reading layer
## asks the same spelling rather than keeping a second copy of it.
const SHARED_HELPER_PREFIX: String = Spellings.SHARED_HELPER_PREFIX

## The name of the shared aimed-floor helper the cursor and floor expressions call. One
## definition per file, whichever of them the picker wrote first.
const AIMED_CURSOR_HELPER: String = "__eventsheets_aim_floor"

## The 2D twins. The point query that answers what the cursor is over on a 2D canvas, and the
## tile lookup that answers which cell it is over. Same discipline as the aimed-floor helper above:
## one definition per file, appended last, skipped outright when the file already defines it.
const POINT_CURSOR_HELPER: String = "__eventsheets_object_at_2d"
const TILE_CURSOR_HELPER: String = "__eventsheets_tile_under"

## The level-query helpers the tilemap and GridMap rows call. Same discipline as the three above:
## one definition per file, appended last so no source-map line moves, and skipped outright when the
## file already defines it, which is what makes reopening an emitted file and saving it again
## byte-identical. They exist so a row that asks a level a question emits ONE readable sentence
## rather than the three-call, null-guarded shape the question really is.
const TILE_DATA_HELPER: String = "__eventsheets_tile_data_at"
const TILE_SOLID_HELPER: String = "__eventsheets_cell_is_solid"
const TILE_RAY_HELPER: String = "__eventsheets_first_solid_cell"
const TILE_DATA_CELLS_HELPER: String = "__eventsheets_cells_with_data"
const TILE_CELLS_AROUND_HELPER: String = "__eventsheets_cells_around"
const TILE_ERASE_CIRCLE_HELPER: String = "__eventsheets_erase_tiles_in_circle"
const TILE_FILL_RECT_HELPER: String = "__eventsheets_fill_tile_rect"
const TILE_FLOOD_FILL_HELPER: String = "__eventsheets_flood_fill_tiles"
const TILE_SAVE_HELPER: String = "__eventsheets_save_tile_layer"
const TILE_LOAD_HELPER: String = "__eventsheets_load_tile_layer"
const GRIDMAP_FILL_BOX_HELPER: String = "__eventsheets_gridmap_fill_box"

## The walk up the tree First Parent Of Type calls. Same discipline as the helpers above: one
## definition per file, appended last, skipped outright when the file already defines it.
const FIRST_PARENT_HELPER: String = "__eventsheets_first_parent_of_type"

## The running total Distance Travelled reads, and the line that adds to it every physics frame.
## Kept beside the class only when a row reads it - see _keep_distance_travelled.
const TRAVELLED_MEMBER: String = Spellings.TRAVELLED_MEMBER

## Who is asking the game to pause, for the three pause-request rows: the member they read, the
## helper its starting value comes from, and the Engine metadata name the one shared set is kept
## under. Declared beside the class only when a row reads it - see _keep_pause_requests.
const PAUSE_REQUESTS_MEMBER: String = "_pause_requests"
const PAUSE_REQUESTS_HELPER: String = "__eventsheets_pause_requests"
const PAUSE_REQUESTS_META: String = "pause_requests"

## The comment written above a hoisted Static local, naming the ROW the member belongs to. A
## cosmetic marker with zero runtime weight, exactly like the `# @group:` row tags: it is what lets an
## opened file hand the member back to the row instead of reading it as an ordinary private member.
const STATIC_LOCAL_MARKER: String = "# @static_local:%s"
## Where the variables one event keeps are declared, and their names when two events keep the same one.
const KEPT_VARIABLES_PATH: String = "res://addons/eventforge/compiler/kept_variables.gd"
## How an action that is off is written, and which rows that are off a script has no place for.
const OFF_ROWS_PATH: String = "res://addons/eventforge/compiler/off_rows.gd"

## An event lifted from `signal.connect(func(…): …)` carries the kept spelling of that statement
## (LAMBDA_CONNECT_META) and a token of its own (LAMBDA_CONNECT_ID_META). Wiring and handler are one
## statement there, so the event is written into `_ready` whole and gets no handler function; the
## token is what keeps two lambdas on the SAME signal from being folded into one.
const LAMBDA_CONNECT_META: String = "__source_lambda_connect"
const LAMBDA_CONNECT_ID_META: String = "__lambda_connect_id"
## The same kept spelling on an event read where its connect SITS (anywhere but the top of `_ready`):
## a sub-event, written back in place as the connect statement with its rows as the body.
const LAMBDA_IN_PLACE_META: String = "__source_lambda_in_place"

static var _plain_comparison_re: RegEx = null

# Set per-compile from sheet.emit_breakpoints (single-threaded compiles).
static var _emit_breakpoints_flag: bool = false
static var _emit_event_trace_flag: bool = false

# Whether this compile is of a TOOL sheet - a sheet that runs inside the editor. Read by exactly one
# rule: the undoable edits write into the editor's undo history, which a running game does not have,
# so on a game sheet they refuse here rather than compiling into a line that fails at run time.
static var _tool_sheet_flag: bool = false

# Live-values payload for the current compile (same single-threaded pattern as the
# breakpoints flag - the trigger-section helper injects it into _process).
static var _live_values_payload: String = ""
# Whether the current debug compile still needs the edit-back receiver emitted (the
# Live Values window's value edits arrive through it). Cleared once injected.
static var _live_values_receiver_pending: bool = false
# Whether the throttled _process (live-values and/or event-trace senders) has been emitted yet,
# so the synthesized _process and the user-_process injection never both emit it. This is the
# coordination signal that lets the event trace run WITHOUT live values (empty payload).
static var _throttle_process_emitted: bool = false
# Whether the current debug compile still needs the runtime-error reporter ARMED in _ready
# (OS.add_logger of the emitted Logger subclass). Cleared once injected, like the receiver flag.
static var _error_reporter_pending: bool = false
# Whether this compile carries the On Something Went Wrong trigger, and therefore needs the signal
# declared, the logger armed in _ready, and the reporter class emitted. Unlike the flag above this
# one is nothing to do with debugging: it ships in the build, because the player is not in the
# editor and a game that can say what broke can save the report or skip the broken thing.
static var _trouble_reporter_pending: bool = false

## The signal that trigger arrives on, and the id of the trigger itself. Frozen: an author's own
## `signal something_went_wrong(report)` is the same channel, which is what lets a hand-written
## reporter open as the row.
const TROUBLE_SIGNAL: String = "something_went_wrong"
const TROUBLE_TRIGGER_ID: String = "OnSomethingWentWrong"
## The guard the rows of an off group that cannot be switched are written behind in a sheet that is
## its own .gd: the rows stay in the file and never run. Frozen - the lift reads it back.
const OFF_GROUP_GUARD: String = "false"
## The line written just above an event that is switched off, in a sheet that is its own .gd: the
## event follows behind the OFF_GROUP_GUARD term, so it stays in the file and never runs. Frozen -
## the lift reads the pair back as the same event, switched off.
const OFF_ROW_MARKER: String = "# @off"
## The prefix each line of an ACTION that is switched off is written behind, in a sheet that is its
## own .gd: the action stays in the file as a comment and comes back as the same action, off. Frozen.
const OFF_CELL_PREFIX: String = "# @off: "

## What stands on a header's own line before an action that is off there: ` pass  # @off: return`.
const OFF_ON_ONE_LINE: String = " pass  "
# What stands between an action's code and its note on the same line (action_note_suffix); the lift
# reads a statement ending in it back as the action, with the words after it as its note.
const ACTION_NOTE_MARKER: String = "  # "

# Runtime-toggleable groups: event -> "__group_<snake>_active" guard (per-compile).
static var _runtime_group_guards: Dictionary = {}
# [group snake-name, initially_active] pairs for member emission, in encounter order.
static var _runtime_group_members: Array = []
# Event-group round-trip (EventGroup ↔ GDScript). Groups dissolve into the flat trigger sections at
# compile, so they're preserved with cosmetic comment markers the importer reconstructs them from:
# a class-scope `## @ace_group(...)` declaration per group, and a `# @group:<slug>` line before each
# member event. _group_slugs maps each EventGroup → its deterministic slug; _row_group_path maps each
# direct member EventRow → its group's slug. Both are filled per-compile (see _collect_groups) and
# read during emit; they carry NO runtime weight (the markers are comments).
static var _group_slugs: Dictionary = {}
static var _row_group_path: Dictionary = {}
# The uids of the events an EventAnchorRow writes in place (an opened file's mid-file handlers). The trailing
# flatten leaves them out, wherever they sit - at the top or inside a group - because their handler
# already wrote them. `_flatten_only` is the other direction: while one handler collects its events, only
# the uids it names are taken from a group.
static var _anchored_uids: Dictionary = {}
static var _flatten_only: Dictionary = {}
# A `#region` fence a group holds has no class-level slot of its own: the group's events land inside
# the trigger functions, so its fences land there too, beside the events they wrap. Each grouped
# EventRow maps to the fence rows written just before it (an opener) and just after it (a closer);
# filled by _flatten_trigger_rows, written by _emit_event_body, read back by the lifter.
static var _row_fences_before: Dictionary = {}
static var _row_fences_after: Dictionary = {}
# The regions drawn around events of an opened file (compiler/body_regions.gd): the rows its events
# carry, which are written nowhere else.
const BODY_REGIONS_PATH := "res://addons/eventforge/compiler/body_regions.gd"
const CODE_SCAN_PATH := "res://addons/eventforge/code_scan.gd"
const FREED_GUARD_PATH := "res://addons/eventforge/compiler/freed_guard.gd"
static var _body_region_rows: Dictionary = {}
# A comment row among a sheet's top-level or grouped rows is written right above the event it sits
# over, at that event's indent, inside the function the event lands in. Each such EventRow maps to the
# comment rows it carries: the OUTER ones (they sit outside the event's group, so they are written above
# its `# @group:` tag) and the INNER ones (the event's own group holds them, so they are written under
# the tag, which is what tells the lift which group they came from). Filled by _flatten_trigger_rows.
static var _row_comments_outer: Dictionary = {}
static var _row_comments_inner: Dictionary = {}
# True while the file being written is a sheet that is its own .gd (the opened-file path, the lift's
# probes of it, and a Save As .gd): only there is a comment row written above its event. A generated companion and every
# pack keep writing theirs at the end of the file, so their bytes do not move. Per-compile.
static var _comments_in_place: bool = false
## A new sheet written as its own .gd puts a comment over an event above the event's function.
static var _comments_above_functions: bool = false
# True when the file being written is the sheet itself (a .gd opened as a sheet, or a Save As .gd):
# then what is switched off stays in the file and never runs, because the file is the only copy of
# it - a group that is off and cannot be switched keeps its rows behind a constant `false` guard, and
# an event that is off is written behind one too, under an OFF_ROW_MARKER line. A .tres sheet's
# generated companion leaves both out, as it always has. Per-compile.
static var _keeps_off_rows: bool = false
# Host-targeting prefix for {host.} ACE templates: "host" inside a behavior sheet (where node-scoped
# ACEs must call on the parent host, not the behavior Node itself), "" everywhere else. Per-compile.
static var _behavior_host_default: String = ""

# Serializes every compile. The per-compile working-state statics above (and the temporary output
# file a verify compile writes) are shared process-wide, and opening a .gd as a sheet now runs its
# lift - which recompiles the whole sheet to byte-verify it - on a WORKER THREAD while the editor
# keeps painting. A compile-on-save or a Project Doctor pass on the main thread would otherwise stomp
# that working state mid-emission. Locked at the PUBLIC entry points ONLY (compile and echo, through
# _compile_locked, and emit_function_block_text); no helper takes it. The one entry point that calls
# another is _compile_locked writing a class's body before the file around it, and Godot's Mutex is
# recursive, so taking it twice on one thread cannot deadlock.
static var _compile_mutex: Mutex = Mutex.new()
## False while echo() compiles: the output is returned and written nowhere. Set under the lock.
static var _writes_output: bool = true
## The warnings of the compile under way that belong to ONE event, as [{uid, message}] - the same
## sentences as result["warnings"], told which row they came from. Filled by _emit_event_body, which
## claims every warning appended while an event wrote its lines; the sentences themselves (and so
## every emitted byte) are untouched. Handed to the caller as result["warning_rows"].
static var _warning_rows: Array = []
## Which indexes of the running compile's warnings an event has already claimed, so a sub-event's
## warning stays the sub-event's and is not claimed again by the event around it.
static var _warning_claimed: Dictionary = {}
## The lines each class written inside the file emits, by the InnerClassRow's instance id: its body,
## written by echo() before the file around it and set here for that file's compile alone.
static var _inner_class_lines: Dictionary = {}

## What the removal guard knows about THIS sheet's names (see EventForgeRemovalGuard.facts): which
## ones hold a node across frames, and which events have already asked whether one is still here.
## Filled once per compile, read per removal row.
static var _removal_guard_facts: Dictionary = {}


## Clears every per-compile static above, and is the ONLY place that does. Each public emission entry
## point calls it first, so no caller can inherit what the last one left: the flags are shared
## process-wide, and what they change is never visible where they were set. A behaviour compile
## leaving `host` standing rewrote the importer's byte gate into `host.move_and_slide()` and dropped
## an unrelated opened file back to verbatim blocks; a debug compile leaving the event-trace flag
## standing stapled a trace call into the same gate. Both are the same bug, and one reset is the
## answer to the whole class of them (tests/compiler_state_leak_test.gd sweeps for the next one).
##
## `sheet` is the compile about to run, for the one flag that is a SETTING of the sheet rather than
## per-compile working state; the text emitters pass nothing, because a gate never emits breakpoints.
static func _reset_per_compile_state(sheet: EventSheetResource = null) -> void:
	_behavior_host_default = ""
	_emit_breakpoints_flag = sheet != null and sheet.emit_breakpoints
	_emit_event_trace_flag = false
	_tool_sheet_flag = sheet != null and sheet.tool_mode
	_live_values_payload = ""
	_live_values_receiver_pending = false
	_error_reporter_pending = false
	_trouble_reporter_pending = false
	_throttle_process_emitted = false
	_runtime_group_guards = {}
	_runtime_group_members = []
	_group_slugs = {}
	_row_group_path = {}
	_anchored_uids = {}
	_flatten_only = {}
	_row_fences_before = {}
	_row_fences_after = {}
	_body_region_rows = {}
	_row_comments_outer = {}
	_row_comments_inner = {}
	_comments_in_place = false
	_comments_above_functions = false
	_keeps_off_rows = false
	# What this sheet's names MEAN, for the removal guard: which of them hold a node across frames and
	# which were minted by a spawn row in some other event. Gathered once here rather than per row,
	# because it is a walk of the whole sheet and the answer cannot change during a compile.
	_removal_guard_facts = EventForgeRemovalGuard.facts(sheet)
	# What each variable's declaration starts it on, for the Reset rows - read once here for the same
	# reason: a walk of the whole sheet whose answer cannot change during a compile.
	EventSheetActionCodegen.set_starting_values(declared_starting_values(sheet))
	EventSheetActionCodegen.set_unresolved_starting_values(PackedStringArray())


## Compiles an event sheet resource to a GDScript output file.
## omit_generated_banner drops the "AUTO-GENERATED / DO NOT EDIT" header - used when the .gd IS the
## user's source of truth (Save As .gd), not a regenerated companion of a .tres sheet.
## With no output_path the file is the sheet's own: a script-backed sheet's .gd, else a generated
## file beside it (or nothing, with a warning, for a sheet with no path). To READ what a sheet
## compiles to, ask echo(), which writes nothing.
## own_file says the .gd written is the sheet from now on (Save As .gd): its comment rows are written
## above the events they sit over, as an opened .gd writes them, so reopening it keeps them there. A
## pack publish and a generated companion leave it false and keep their bytes.
## comments_above (with own_file) writes a comment that sits over an event ABOVE the function that
## event becomes, where a person writes it and where an opened .gd reads it back as a row over the
## event, instead of as the first line inside the function. The writers of a NEW sheet ask for it; a
## pack publish keeps its bytes by leaving it off.
static func compile(sheet: EventSheetResource, output_path: String = "", omit_generated_banner: bool = false, own_file: bool = false, comments_above: bool = false) -> Dictionary:
	return _compile_locked(sheet, output_path, omit_generated_banner, true, own_file, comments_above)


## What `sheet` compiles to - the same result compile() returns - written NOWHERE. A window that only
## shows the code, counts its lines or checks it parses asks this: through compile() with no path it
## saved the open sheet's unsaved edits into its file, and a sheet with no file left a stray
## res://event_sheet_generated.gd declaring its class_name in the reader's project.
static func echo(sheet: EventSheetResource, omit_generated_banner: bool = false, own_file: bool = false, comments_above: bool = false) -> Dictionary:
	return _compile_locked(sheet, "", omit_generated_banner, false, own_file, comments_above)


## The body lives in _compile_body so this can hold the compile lock across every early return
## (GDScript has no try/finally, so a wrapper is the only leak-proof shape).
static func _compile_locked(sheet: EventSheetResource, output_path: String, omit_generated_banner: bool, writes: bool, own_file: bool = false, comments_above: bool = false) -> Dictionary:
	_compile_mutex.lock()
	# Each class's body first: it is a compile of its own, so it runs before this one sets anything up.
	var outer_inner_class_lines: Dictionary = _inner_class_lines
	var inner_class_lines: Dictionary = _write_inner_class_bodies(sheet)
	_writes_output = writes
	_inner_class_lines = inner_class_lines
	_warning_rows = []
	_warning_claimed = {}
	var locked_result: Dictionary = _compile_body(sheet, output_path, omit_generated_banner, own_file, comments_above)
	locked_result["warning_rows"] = _warning_rows
	_warning_rows = []
	_warning_claimed = {}
	_inner_class_lines = outer_inner_class_lines
	# A Reset row naming a variable this sheet does not declare wrote nothing, so it says why here.
	for unresolved: String in EventSheetActionCodegen.unresolved_starting_values:
		(locked_result["warnings"] as Array).append("Reset Variable: %s is not declared on this sheet, so there is no starting value to put back - the row writes nothing." % unresolved)
	EventSheetActionCodegen.set_starting_values({})
	EventSheetActionCodegen.set_unresolved_starting_values(PackedStringArray())
	_writes_output = true
	_compile_mutex.unlock()
	return locked_result


## The lines one class written inside a file emits: its header, then its body one tab deeper.
static func inner_class_lines(inner: InnerClassRow) -> PackedStringArray:
	return InnerClassRow.indent_body(inner.header, str(_echo_inner_class_body(inner).get("output", "")))


## Every class written inside this file, its body written out: {instance id: {lines, source_map,
## errors}}, the lines one tab deeper under the class's own header. Empty for a file with none.
static func _write_inner_class_bodies(sheet: EventSheetResource) -> Dictionary:
	var written: Dictionary = {}
	if sheet == null or sheet.external_source_path.is_empty():
		return written
	for entry: Variant in sheet.events:
		var inner: InnerClassRow = entry as InnerClassRow
		if inner == null:
			continue
		var body_result: Dictionary = _echo_inner_class_body(inner)
		written[inner.get_instance_id()] = {
			"lines": InnerClassRow.indent_body(inner.header, str(body_result.get("output", ""))),
			"source_map": body_result.get("source_map", []),
			"errors": body_result.get("errors", []),
		}
	return written


## What a class's body compiles to, through echo() on the path that keeps a file's own order. A class
## with no body writes nothing under its header.
static func _echo_inner_class_body(inner: InnerClassRow) -> Dictionary:
	if inner.body == null:
		return {}
	var body_path: String = inner.body.external_source_path
	if body_path.is_empty():
		inner.body.external_source_path = InnerClassRow.BODY_PATH
	var body_result: Dictionary = echo(inner.body)
	inner.body.external_source_path = body_path
	return body_result


static func _compile_body(sheet: EventSheetResource, output_path: String = "", omit_generated_banner: bool = false, own_file: bool = false, comments_above: bool = false) -> Dictionary:
	var result: Dictionary = {
		"success": true,
		"errors": [] as Array[String],
		"warnings": [] as Array[String],
		"output": "",
		# Provenance: [{uid: String (resource instance id), start: int, end: int, kind: String}]
		# with 1-based inclusive line numbers into "output". Lets the editor highlight the
		# generated lines for a selected sheet row.
		"source_map": [] as Array
	}

	if sheet == null:
		result["success"] = false
		(result["errors"] as Array[String]).append("Sheet is null")
		return result

	# Everything the LAST compile left in the working state above, cleared before the
	# external-source path so no branch of this function can inherit it
	# (see _reset_per_compile_state).
	_reset_per_compile_state(sheet)
	_keeps_off_rows = omit_generated_banner or not sheet.external_source_path.is_empty()
	_comments_in_place = own_file
	_comments_above_functions = own_file and comments_above

	# GDScript-backed sheets (opened FROM a .gd file) compile via the order-preserving
	# external path: no generated header, no synthesized extends, rows emit in sheet order
	# so an untouched file reproduces byte-identically.
	if not sheet.external_source_path.is_empty():
		return _compile_external(sheet, result, output_path)

	# Event-sheet-style includes: merge included sheets' rows/variables/functions (compile-time
	# only; the root sheet wins collisions, cycles are skipped with warnings).
	# Include ORDER: an included (library) sheet's events run BEFORE the root sheet's own events -
	# shared setup/library logic initializes first (the common "include the library at the top"). So the
	# merged list is seeded with the includes, and the root's own events are appended last.
	var all_events: Array = []
	var all_functions: Array = sheet.functions.duplicate()
	var merged_variables: Dictionary = sheet.variables.duplicate(true)
	if not sheet.includes.is_empty():
		var visited: Dictionary = {}
		if not sheet.resource_path.is_empty():
			visited[sheet.resource_path] = true
		_merge_includes(sheet, all_events, all_functions, merged_variables, visited, result["warnings"], result["errors"], 1)
		if not (result["errors"] as Array).is_empty():
			result["success"] = false
			return result
	all_events.append_array(sheet.events)
	# Event-group round-trip: collect every group → deterministic slug now (includes' groups are
	# already merged in), so the `## @ace_group` declarations can emit after the class description and
	# the per-row `# @group:` tags emit in the trigger sections. Fills _group_slugs read during emit.
	var group_decls: Array = []
	_collect_groups(all_events, group_decls, {}, _group_slugs)

	var lines: PackedStringArray = PackedStringArray()
	if not omit_generated_banner:
		lines.append("# AUTO-GENERATED by EventForge v%s" % VERSION)
		lines.append("# Source: %s" % sheet.resource_path)
		lines.append("# DO NOT EDIT — this file is regenerated on every compile.")
		lines.append("")
	# Tool sheets (EXPERIMENTAL): @tool must precede class_name/extends.
	# A previewing behaviour's `@tool` sits BELOW its `## @ace_*` header lines instead: the pack
	# analyzer reads those lines from the top of the file and stops at the first annotation.
	var preview_tool_line: bool = sheet.behavior_mode and sheet.previews and not sheet.tool_mode and not sheet.custom_class_name.strip_edges().is_empty()
	if sheet.tool_mode or (sheet.behavior_mode and sheet.previews and not preview_tool_line):
		lines.append("@tool")
	# Test sheets carry a marker line so a runner can FIND them without a registry: the headless
	# tools/run_test_sheets.gd and the editor's Run Tests panel both scan for this exact comment.
	# Metadata only (the importer recovers it without removing it from a .gd sheet's verbatim
	# prelude, exactly like @ace_tags), so it can never double-emit.
	if sheet.test_mode:
		lines.append("## @ace_test_sheet")
	# A named sheet defines a custom node type: `@icon` + `class_name` make the generated
	# script register in the Create Node dialog exactly like hand-written GDScript.
	if not sheet.custom_class_name.strip_edges().is_empty():
		if not sheet.addon_tags.is_empty():
			lines.append("## @ace_tags(%s)" % ", ".join(sheet.addon_tags))
		# Class-level picker defaults + the expose-all opt-in: metadata-only lines like
		# @ace_tags above (the importer recovers them without removing them from the
		# prelude, so they can never double-emit).
		if not sheet.addon_category.strip_edges().is_empty():
			lines.append("## @ace_category(\"%s\")" % sheet.addon_category.strip_edges())
		if not sheet.addon_provider_id.strip_edges().is_empty():
			lines.append("## @ace_provider_id(%s)" % sheet.addon_provider_id.strip_edges())
		if sheet.ace_expose_all_mode == "node":
			lines.append("## @ace_expose_all(node)")
		elif sheet.ace_expose_all_mode == "all":
			lines.append("## @ace_expose_all")
		# Family marker (metadata only, exactly like @ace_tags above): declares that this class is an
		# event-sheet Family, so other sheets can write one rule over ALL its instances. No code is
		# emitted from this flag - membership is an explicit "Add To Family" action - so the annotation
		# round-trips byte-exact and can never double-emit.
		if sheet.is_family:
			lines.append("## @ace_family(%s)" % sheet.custom_class_name.strip_edges())
		# Dependency declaration (metadata only, same family as @ace_tags): what this pack
		# needs installed - class names, autoload:Name, pack:folder - for the Doctor to audit.
		if not sheet.addon_requires.is_empty():
			lines.append("## @ace_requires(%s)" % ", ".join(sheet.addon_requires))
		# Pack identity metadata (version/author/help), same family: metadata-only lines the
		# importer recovers without removing, so they can never double-emit.
		if not sheet.addon_version.strip_edges().is_empty():
			lines.append("## @ace_version(%s)" % sheet.addon_version.strip_edges())
		if not sheet.addon_author.strip_edges().is_empty():
			lines.append("## @ace_author(\"%s\")" % sheet.addon_author.strip_edges())
		if not sheet.addon_help_url.strip_edges().is_empty():
			lines.append("## @ace_help(\"%s\")" % sheet.addon_help_url.strip_edges())
		if preview_tool_line:
			lines.append("@tool")
		if not sheet.custom_class_icon.strip_edges().is_empty():
			lines.append("@icon(\"%s\")" % sheet.custom_class_icon)
		lines.append("class_name %s" % sheet.custom_class_name.strip_edges())
	# Behavior sheets compile to attachable Node components that act on their PARENT (the
	# host) - Godot's component idiom standing in for node-attached behaviors. host_class is
	# the declared required host type, not the script's base.
	if sheet.behavior_mode:
		# Node-scoped ACEs ({host.} templates) target the parent host, not the behavior Node.
		_behavior_host_default = "host"
		lines.append("extends Node")
	else:
		lines.append("extends %s" % sheet.host_class)
	# Class description: a `##` doc comment immediately after `extends` (Godot's class-doc position),
	# so a behaviour/custom node shows its blurb in the Create Node dialog. The importer recovers the
	# `##` block right after `extends`, so it round-trips byte-identically.
	for description_line: String in _class_description_lines(sheet):
		lines.append(description_line)
	# Event-group declarations: one `## @ace_group(...)` per group at class scope, right after the doc
	# block. Main path only - the external/.gd path keeps these verbatim in its preserved prelude, so
	# emitting here too would duplicate them (compile() returns into _compile_external before this).
	_emit_group_declarations(lines, group_decls)
	# Family without a type: the @ace_family marker (and the derived family_<class> group) both need a
	# class name, so a flagged-but-unnamed sheet would silently be no family at all - surface it.
	if sheet.is_family and sheet.custom_class_name.strip_edges().is_empty():
		(result["warnings"] as Array).append("Sheet is marked as a Family but has no custom class name; a Family needs a type its instances share - give it a Custom Node class name. The @ace_family marker was skipped.")

	var source_map: Array = result["source_map"]
	if sheet.behavior_mode:
		var host_type: String = sheet.host_class if ClassDB.class_exists(sheet.host_class) else "Node"
		var behavior_label: String = sheet.custom_class_name.strip_edges()
		if behavior_label.is_empty():
			behavior_label = "This"
		lines.append("")
		lines.append("## @ace_hidden")
		lines.append("## The node this behavior acts on. Empty: its parent.")
		lines.append("@export var acts_on: %s = null" % host_type)
		lines.append("")
		lines.append("## The node this behavior acts on (Acts on, or else its parent). Required host: %s." % host_type)
		lines.append("var host: %s = null" % host_type)
		lines.append("")
		lines.append("func _enter_tree() -> void:")
		lines.append("\thost = acts_on if acts_on != null else get_parent() as %s" % host_type)
		lines.append("\tif host == null:")
		# Names the node, so a scene with forty of one behaviour says which one has no host. The tree path is safe to ask here: the node is in the tree in _enter_tree.
		lines.append("\t\tpush_warning(\"%s This one is at \" + str(get_path()) + \".\")" % host_warning_sentence(behavior_label, host_type))
		# Lane B.2: declared sibling dependencies surface as the editor's ⚠ badge.
		var required_behaviors: PackedStringArray = PackedStringArray()
		for required_entry: String in sheet.requires_behaviors:
			if EventSheetIdentifierRules.is_valid(required_entry.strip_edges()):
				required_behaviors.append("\"%s\"" % required_entry.strip_edges())
			elif not required_entry.strip_edges().is_empty():
				(result["warnings"] as Array).append("Requires entry \"%s\" isn't a valid class name - skipped." % required_entry.strip_edges())
		if not required_behaviors.is_empty():
			lines.append("")
			lines.append("## Declared sibling dependencies (attach these to the same parent).")
			lines.append("func _get_configuration_warnings() -> PackedStringArray:")
			lines.append("\tvar dependency_warnings: PackedStringArray = PackedStringArray()")
			lines.append("\tfor required_class: String in [%s]:" % ", ".join(required_behaviors))
			lines.append("\t\tvar dependency_found: bool = false")
			lines.append("\t\tfor sibling: Node in (get_parent().get_children() if get_parent() != null else []):")
			lines.append("\t\t\tif sibling.is_class(required_class) or (sibling.get_script() != null and str(sibling.get_script().get_global_name()) == required_class):")
			lines.append("\t\t\t\tdependency_found = true")
			lines.append("\t\t\t\tbreak")
			lines.append("\t\tif not dependency_found:")
			lines.append("\t\t\tdependency_warnings.append(\"Requires a %s sibling behavior.\" % required_class)")
			lines.append("\treturn dependency_warnings")
	if sheet.behavior_mode and sheet.previews:
		# The Preview button and the scene-safety plumbing behind it (see behavior_preview_emit.gd).
		lines.append("")
		lines.append_array(BehaviorPreviewEmit.block_lines(sheet.preview_begin_code, sheet.preview_nudge_code, sheet.preview_repeat_seconds))
	# Enums emit FIRST so enum-typed variable declarations below can reference them.
	var enum_rows: Array = []
	_collect_enum_rows(all_events, enum_rows)
	if not enum_rows.is_empty():
		lines.append("")
		for enum_entry: Variant in enum_rows:
			var enum_lines: PackedStringArray = _emit_enum_lines(enum_entry as EnumRow)
			if enum_lines.is_empty():
				continue
			var enum_start: int = lines.size() + 1
			lines.append_array(enum_lines)
			source_map.append({"uid": str((enum_entry as EnumRow).get_instance_id()), "start": enum_start, "end": lines.size(), "kind": "enum"})
	var signal_rows: Array = []
	_collect_signal_rows(all_events, signal_rows)
	if not signal_rows.is_empty():
		lines.append("")
		for signal_entry: Variant in signal_rows:
			var signal_row: SignalRow = signal_entry as SignalRow
			var signal_line: String = _emit_signal_line(signal_row)
			if signal_line.is_empty():
				continue
			# Trigger signals carry a `## @ace_*` annotation block above the declaration; plain
			# signals emit none (byte-identical). The source-map span covers the whole block.
			var signal_start: int = lines.size() + 1
			for annotation_line: String in _emit_signal_annotations(signal_row, EventSheetAnnotationLine.intends_hash(sheet)):
				lines.append(annotation_line)
			lines.append_array(signal_line.split("\n"))
			source_map.append({"uid": str(signal_row.get_instance_id()), "start": signal_start, "end": lines.size(), "kind": "signal"})
	# A Test sheet's own start signal - the thing behind the On Test Start trigger. Declared HERE
	# rather than asked of the author, because a test sheet that cannot be started is not a test
	# sheet; a runner emits it with the test's name. Skipped when the sheet already declares one
	# itself, so a hand-written declaration is never duplicated into a parse error.
	if sheet.test_mode and not _declares_signal_named(signal_rows, "test_started"):
		lines.append("")
		lines.append("## Emitted by a test runner as this test begins - On Test Start events handle it.")
		lines.append("signal test_started(test_name: String)")
	# The channel On Something Went Wrong arrives on, declared for the same reason: a sheet that
	# asks to hear about trouble cannot also be asked to declare the wire it comes down. Unlike the
	# editor's own error strip this one is in the SHIPPED game, so a build can save the report, show
	# the player something, or skip the broken thing and keep playing.
	_trouble_reporter_pending = _wants_trouble_reporter(all_events)
	if _trouble_reporter_pending and not _declares_signal_named(signal_rows, TROUBLE_SIGNAL):
		lines.append("")
		lines.append("## Emitted when a script error happens while the game runs - On Something Went Wrong events handle it.")
		lines.append("signal %s(report: String)" % TROUBLE_SIGNAL)
	# Custom Block API rows (preloads, region markers, registered pack kinds) emit before the
	# variables so a `const … := preload(…)` can be referenced by a variable default below.
	var custom_block_rows: Array = []
	_collect_custom_blocks(all_events, custom_block_rows)
	var pending_custom_sections: Array = []
	for block_entry: Variant in custom_block_rows:
		var custom_lines: PackedStringArray = _custom_block_lines(block_entry as CustomBlockRow, result)
		if not custom_lines.is_empty():
			pending_custom_sections.append({"row": block_entry, "lines": custom_lines})
	if not pending_custom_sections.is_empty():
		lines.append("")
		for custom_section: Variant in pending_custom_sections:
			var custom_start: int = lines.size() + 1
			for custom_line: String in (custom_section as Dictionary)["lines"]:
				lines.append(custom_line)
			source_map.append({"uid": str(((custom_section as Dictionary)["row"] as CustomBlockRow).get_instance_id()), "start": custom_start, "end": lines.size(), "kind": "custom_block"})
	var tree_variables: Array = []
	_collect_tree_variables(all_events, tree_variables)
	# Nudge (never an error): a deprecated ACE still compiles, but warn once per distinct one so the user
	# is steered to its replacement even without hovering the row.
	_collect_deprecated_aces(all_events, result["warnings"], {})
	var sheet_function_names: Dictionary = {}
	for known_function: Variant in all_functions:
		if known_function is EventFunction:
			sheet_function_names[(known_function as EventFunction).function_name] = true
	# Show if / Lock unless from BOTH variable stores, written as one _validate_property after the last
	# variable, unless the sheet writes that function itself.
	var class_raw_rows: Array = []
	_collect_class_level_raw_rows(all_events, class_raw_rows)
	var inspector_condition_entries: Array = _conditions_to_write(
		inspector_conditions(merged_variables, tree_variables, result["warnings"]),
		_sheet_writes_function(class_raw_rows, all_functions, "_validate_property"), result["warnings"])
	var controllers: Dictionary = inspector_condition_controllers(inspector_condition_entries)
	_warn_conditions_need_tool(inspector_condition_entries, sheet.tool_mode, result["warnings"])
	_warn_unread_reactions(tree_variables, sheet_function_names, class_raw_rows, result["warnings"])
	var variable_lines: PackedStringArray = _emit_variables(merged_variables, result["warnings"], sheet_function_names, controllers)
	if variable_lines.size() > 0:
		lines.append("")
		for line: String in variable_lines:
			lines.append(line)
	if not tree_variables.is_empty():
		if variable_lines.is_empty():
			lines.append("")
		for tree_entry: Variant in tree_variables:
			var declaration: String = _emit_tree_variable_line(tree_entry as LocalVariable, controllers.has((tree_entry as LocalVariable).name))
			if declaration.is_empty():
				continue
			# Split multi-line declarations (a `## doc` comment above the `@export var`) so lines.size()
			# and every later row's map range count the true line total, not one element for two lines.
			var tree_var_start: int = lines.size() + 1
			for declaration_line: String in declaration.split("\n"):
				lines.append(declaration_line)
			source_map.append({"uid": str((tree_entry as LocalVariable).get_instance_id()), "start": tree_var_start, "end": lines.size(), "kind": "variable"})
	lines.append_array(inspector_conditions_function(inspector_condition_entries))

	# Group-local variables: class members under a per-group header comment.
	var group_local_sets: Array = []
	_collect_group_locals(all_events, group_local_sets)
	for group_set: Dictionary in group_local_sets:
		lines.append("")
		lines.append("# %s — group locals" % str(group_set.get("group", "Group")))
		for local_entry: Variant in group_set.get("locals", []):
			var local_line: String = _emit_tree_variable_line(local_entry as LocalVariable)
			if not local_line.is_empty():
				var local_var_start: int = lines.size() + 1
				for local_declaration_line: String in local_line.split("\n"):
					lines.append(local_declaration_line)
				source_map.append({"uid": str((local_entry as LocalVariable).get_instance_id()), "start": local_var_start, "end": lines.size(), "kind": "variable"})

	# Static locals: class members for the locals whose rows sit under an event. GDScript has no
	# function-scope `static`, so a local that must keep its value between runs of its event is
	# hoisted here (beside the group locals, which solve the same problem one scope wider) and the
	# event's uses are rewritten onto the member by _rewrite_static_local_uses.
	var static_locals: Array = _collect_sheet_static_locals(all_events, all_functions, result["warnings"])
	if not static_locals.is_empty():
		lines.append("")
		for static_entry: Variant in static_locals:
			var static_start: int = lines.size() + 1
			for static_line: String in _emit_tree_variable_line(static_entry as LocalVariable).split("\n"):
				lines.append(static_line)
			source_map.append({"uid": str((static_entry as LocalVariable).get_instance_id()), "start": static_start, "end": lines.size(), "kind": "variable"})

	# Runtime-toggleable group flags (Set Group Active targets these members). Collected
	# in a dedicated early pass - the flatten that ALSO maps guards runs later, in the
	# trigger-section phase, after this member block has already emitted.
	_collect_runtime_group_members(all_events)
	if not _runtime_group_members.is_empty():
		if variable_lines.is_empty() and tree_variables.is_empty():
			lines.append("")
		for group_member: Array in _runtime_group_members:
			lines.append("var %s: bool = %s" % [str(group_member[0]), "true" if bool(group_member[1]) else "false"])

	# Stateful-condition members (Every X Seconds…): one class member per applied instance.
	var stateful_members: Array = []
	_collect_stateful_members(all_events, stateful_members)
	for function_entry: Variant in all_functions:
		if function_entry is EventFunction:
			_collect_stateful_members(_function_body_rows(function_entry as EventFunction), stateful_members)
	if not stateful_members.is_empty():
		if variable_lines.is_empty() and tree_variables.is_empty():
			lines.append("")
		# A member may span SEVERAL lines (a condition can ship a helper beside its state var). Append ONE
		# ENTRY PER LINE - the source map indexes `lines` one line per entry, so a multi-line entry here would
		# mis-map every event row below it - with the plain one-liner vars first, so no `var` follows a `func`.
		for member_line: String in _order_stateful_members(stateful_members):
			lines.append(member_line)

	# Live values (debugging rung 2): a throttle timer member; the send block itself
	# lands inside _process below. Variables list is baked at compile time.
	_live_values_payload = ""
	_live_values_receiver_pending = false
	if sheet.emit_live_values:
		var live_keys: Array = merged_variables.keys()
		live_keys.sort()
		var payload_parts: PackedStringArray = PackedStringArray()
		for live_key: Variant in live_keys:
			payload_parts.append("\"%s\", %s" % [str(live_key), str(live_key)])
		# The game's MODE is a plain class-level `var` rather than an exported one - which mode a game
		# is in is not a knob a designer turns - so it is not in the list above. It is also the first
		# value anybody watching a running game wants, so a sheet that declares modes streams it and
		# its stack, as the NAMES rather than as the numbers a reader would have to count out.
		# BY VALUE, NEVER BY POSITION. `Mode.keys()[mode]` reads the enum's key list as though a
		# member's value were its index, which is only true while every member takes the default. An
		# enum that names one (`STAGGER = 7`) is ordinary hand-written GDScript and the feature
		# supports it everywhere else, so an index would stream out of bounds four times a second in
		# the player. `find_key` asks the question that was meant: which member holds this value.
		if _declares_modes(all_events):
			payload_parts.append("\"mode\", Mode.find_key(mode)")
			payload_parts.append("\"mode_stack\", mode_stack.map(func(__m: int) -> String: return str(Mode.find_key(__m)))")
		# And an OBJECT's own state, the same fact one level down and streamed the same way: the
		# state as its NAME rather than as a number a reader would have to count out, and how long it
		# has held. The second entry is deliberately not a number invented for a readout - it is the
		# left-hand side of the line Is in X for over Ns compiles to, character for character, so the
		# editor's progress beside that row is the very quantity the row compares.
		if _declares_states(all_events):
			payload_parts.append("\"state\", State.find_key(state)")
			payload_parts.append("\"state_seconds\", (Time.get_ticks_msec() - state_entered_msec) / 1000.0")
		if payload_parts.is_empty():
			(result["warnings"] as Array).append("Live values: this sheet has no variables to stream - add some or turn the toggle off.")
		else:
			_live_values_payload = ", ".join(payload_parts)
			_live_values_receiver_pending = true
	if sheet.emit_event_trace:
		_emit_event_trace_flag = true
	# Runtime errors (debugging rung 5): with ANY sheet-debug switch armed, the compiled script
	# carries a Logger that announces script errors to the editor (message, file, line) over the
	# sheet's channel. Announced, not captured: the engine's own error channel never reaches
	# editor debugger plugins, so the game says its own trouble - the paused-row pattern.
	_error_reporter_pending = _wants_error_reporter(sheet)
	# Live values and the event trace share one throttled _process, so they share the timer member;
	# the trace also needs its per-frame buffer. Declared whenever either is enabled - the trace can
	# run on its own (without live values), so this is no longer gated behind emit_live_values.
	if _live_values_receiver_pending or _emit_event_trace_flag:
		if variable_lines.is_empty() and tree_variables.is_empty():
			lines.append("")
		lines.append("var __live_values_timer: float = 0.0")
		if _emit_event_trace_flag:
			lines.append("var __eventsheets_fired: PackedStringArray = PackedStringArray()")
			# The trace's WHEN: one microsecond stamp beside every recorded fire, and the fire-count
			# at the top of each frame. The editor reads a fire's self time as the gap to the NEXT
			# fire in the SAME frame - which is why the frame ruler exists, and why the last fire of
			# a frame is left unmeasured rather than charged the frame's idle time.
			lines.append("var __eventsheets_timed: PackedInt64Array = PackedInt64Array()")
			lines.append("var __eventsheets_frames: PackedInt32Array = PackedInt32Array()")

	# Lane B composition (has-a): owned helper instances for the declared addon classes.
	if not sheet.uses_addons.is_empty():
		if variable_lines.is_empty() and tree_variables.is_empty():
			lines.append("")
		for uses_class: String in sheet.uses_addons:
			var trimmed_class: String = uses_class.strip_edges()
			if trimmed_class.is_empty():
				continue
			if not EventSheetIdentifierRules.is_valid(trimmed_class):
				(result["warnings"] as Array).append("Uses entry \"%s\" isn't a valid class name - skipped." % trimmed_class)
				continue
			lines.append("var __uses_%s := %s.new()" % [trimmed_class.to_snake_case(), trimmed_class])

	# Tool buttons (Inspector-attributes spec, Tier 2): one Callable export per labeled
	# sheet function. The Callable resolves at class scope, so emitting before the
	# function bodies is fine.
	var emitted_tool_button: bool = false
	for button_function: Variant in all_functions:
		if button_function is EventFunction and not (button_function as EventFunction).tool_button_label.strip_edges().is_empty():
			var button_label: String = (button_function as EventFunction).tool_button_label.strip_edges()
			var button_target: String = (button_function as EventFunction).function_name
			if not emitted_tool_button:
				lines.append("")
				emitted_tool_button = true
			lines.append("@export_tool_button(\"%s\") var _btn_%s: Callable = %s" % [button_label.c_escape(), button_target, button_target])
	if emitted_tool_button and not sheet.tool_mode:
		(result["warnings"] as Array).append("Tool buttons need a @tool sheet to run in the editor - enable Tool in the Sheet Type dialog.")

	# Tree-placed GDScript blocks (top level / inside groups) are emitted verbatim at class
	# level - helper functions, @onready vars, signal declarations, etc.
	var raw_blocks: Array = class_raw_rows
	for raw_entry: Variant in raw_blocks:
		var raw_block: RawCodeRow = raw_entry as RawCodeRow
		if raw_block == null or not raw_block.enabled or raw_block.code.strip_edges().is_empty():
			continue
		lines.append("")
		var raw_start: int = lines.size() + 1
		for code_line: String in raw_block.code.split("\n"):
			lines.append(code_line)
		source_map.append({"uid": str(raw_block.get_instance_id()), "start": raw_start, "end": lines.size(), "kind": "raw"})

	for hook_name: String in ["_get_configuration_warnings", "_process", "_ready", "_physics_process"]:
		var hook_generated: bool = false
		for emitted_line: String in lines:
			if emitted_line.begins_with("func %s(" % hook_name):
				hook_generated = true
				break
		if hook_generated:
			for raw_entry2: Variant in raw_blocks:
				if raw_entry2 is RawCodeRow and (raw_entry2 as RawCodeRow).code.contains("func %s(" % hook_name):
					(result["warnings"] as Array).append("A script block also defines %s() - remove it or clear the Inspector/Requires settings (duplicate functions don't compile)." % hook_name)

	var deferred_rows: PackedStringArray = PackedStringArray()
	var top_level_events: Array = []
	for row: Variant in all_events:
		if not (row is Resource):
			continue
		if row is LocalVariable:
			continue  # emitted above as a class-level variable
		if row is RawCodeRow:
			continue  # emitted above as a class-level GDScript block
		if row is CommentRow and _comments_in_place:
			# A Save As .gd: the file is the sheet from now on, so a comment rides on the event below it
			# (_flatten_trigger_rows), exactly as an opened .gd writes it.
			top_level_events.append(row)
			continue
		if row is CommentRow:
			# A generated companion (a .tres sheet's script, a pack) writes its top-level comments after
			# the trigger sections, as it always has; a sheet that is its own .gd takes the other path.
			for comment_line: String in _comment_text_lines(row as CommentRow):
				deferred_rows.append("# %s" % comment_line)
			continue
		if row is EventGroup:
			# Groups are organizational: their events compile inline (the helper flattens,
			# honoring event-sheet semantics - a DISABLED group drops all of its children).
			top_level_events.append(row)
			continue
		if row is EnumRow or row is SignalRow:
			continue  # emitted above as class-level declarations
		if row is MomentBlockRow:
			continue  # emitted below as its own coroutine, beside the sheet's other functions
		if row.has_method("get_row_kind") and str(row.call("get_row_kind")) != "event":
			deferred_rows.append("# (unknown row type — preserved as a comment so nothing is silently dropped)")
			continue
		if not (row is EventRow):
			continue
		var event_row: EventRow = row
		if not event_row.enabled and not _keeps_off_rows:
			continue
		# A BLANK top-level event - no trigger picked - runs every tick, which is what a blank event
		# means in an event sheet. It compiles exactly as an every-tick event would (the resolver
		# reads the blank id as the tick one), so its actions land in `_process(delta)` and its
		# conditions, if any, are checked there. Nothing is written onto the row: blank stays blank.
		top_level_events.append(event_row)
	var declared_signals: Array = _scan_declared_signals(raw_blocks)
	for signal_entry: Variant in signal_rows:
		if signal_entry is SignalRow and (signal_entry as SignalRow).enabled:
			declared_signals.append((signal_entry as SignalRow).signal_name)
	if sheet.test_mode:
		declared_signals.append("test_started")  # emitted above; On Test Start connects to it
	if _trouble_reporter_pending:
		declared_signals.append(TROUBLE_SIGNAL)  # emitted above; On Something Went Wrong connects to it
	var connect_context: Dictionary = {
		"self_class": "Node" if sheet.behavior_mode else (sheet.host_class if ClassDB.class_exists(sheet.host_class) else "Node"),
		"declared_signals": declared_signals,
		"script_path": output_path,
	}
	var group_comment_lines: PackedStringArray = PackedStringArray()
	_emit_grouped_trigger_functions(top_level_events, lines, source_map, result, connect_context, group_comment_lines)
	# A sheet that is its own .gd and holds notes and functions but no event: the notes go over the
	# first function written, where the opened file reads them back, and not under the last one where
	# nothing reads them as that function's. With no function written they stay with the other notes.
	var notes_over_first_function: PackedStringArray = PackedStringArray()
	if _comments_above_functions and not group_comment_lines.is_empty() and all_functions.any(func(f: Variant) -> bool: return f is EventFunction and f.enabled and not f.function_name.strip_edges().is_empty()):
		var any_event_row: bool = false
		for top_row: Variant in top_level_events:
			if not (top_row is CommentRow):
				any_event_row = true
				break
		if not any_event_row:
			notes_over_first_function = group_comment_lines
			group_comment_lines = PackedStringArray()
	deferred_rows.append_array(group_comment_lines)

	if not _throttle_process_emitted and (not _live_values_payload.is_empty() or _emit_event_trace_flag):
		lines.append("")
		lines.append("func _process(delta: float) -> void:")
		# The trace's frame ruler: how many fires had happened by the top of THIS frame.
		# Unthrottled on purpose - it marks every frame, not every streamed window, and
		# without it a gap between two frames is indistinguishable from a slow event.
		if _emit_event_trace_flag:
			lines.append("\tif EngineDebugger.is_active():")
			lines.append("\t\t__eventsheets_frames.append(__eventsheets_fired.size())")
		lines.append("\t__live_values_timer += delta")
		lines.append("\tif __live_values_timer >= 0.25 and EngineDebugger.is_active():")
		lines.append("\t\t__live_values_timer = 0.0")
		if not _live_values_payload.is_empty():
			_emit_live_values_send(lines)
		if _emit_event_trace_flag:
			lines.append("\t\tEngineDebugger.send_message(\"eventsheets:fired_events\", __eventsheets_fired)")
			lines.append("\t\t__eventsheets_fired.clear()")
			lines.append("\t\tEngineDebugger.send_message(\"eventsheets:event_times\", [__eventsheets_timed, __eventsheets_frames, Time.get_ticks_usec()])")
			lines.append("\t\t__eventsheets_timed.clear()")
			lines.append("\t\t__eventsheets_frames.clear()")
		_throttle_process_emitted = true
		_live_values_payload = ""

	if sheet.emit_live_values and not sheet.variables.is_empty():
		lines.append("")
		lines.append("## Live Values edit-back receiver (debug sessions only).")
		lines.append("func _eventsheets_debug_set(message: String, data: Array) -> bool:")
		lines.append("\tif message == \"query_children\" and data.size() >= 1:")
		lines.append("\t\t__eventsheets_report_children(str(data[0]))")
		lines.append("\t\treturn true")
		lines.append("\tif message != \"set_value\" or data.size() < 2:")
		lines.append("\t\treturn false")
		lines.append("\tset(str(data[0]), data[1])")
		lines.append("\treturn true")
		lines.append("")
		lines.append("## Live grounding (debug sessions only): reports the behaviour children of the first node")
		lines.append("## running the asked-for script, so the editor reads real runtime names - including")
		lines.append("## behaviours attached at runtime. One receiver answers for every sheet in the game.")
		lines.append("func __eventsheets_report_children(script_path: String) -> void:")
		lines.append("\tvar __matches: Array = []")
		lines.append("\t__eventsheets_collect_running(get_tree().root, script_path, __matches)")
		lines.append("\tvar __reply: Array = [script_path, __matches.size()]")
		lines.append("\tif not __matches.is_empty():")
		lines.append("\t\tvar __owner: Node = __matches[0]")
		lines.append("\t\t__reply.append(str(__owner.name))")
		lines.append("\t\tfor __child in __owner.get_children():")
		lines.append("\t\t\tvar __child_script: Script = __child.get_script() as Script")
		lines.append("\t\t\tif __child_script != null and not str(__child_script.get_global_name()).is_empty():")
		lines.append("\t\t\t\t__reply.append_array([str(__child.name), str(__child_script.get_global_name()), str(__child_script.resource_path)])")
		lines.append("\tEngineDebugger.send_message(\"eventsheets:children_report\", __reply)")
		lines.append("")
		lines.append("func __eventsheets_collect_running(node: Node, script_path: String, matches: Array) -> void:")
		lines.append("\tvar __node_script: Script = node.get_script() as Script")
		lines.append("\tif __node_script != null and __node_script.resource_path == script_path:")
		lines.append("\t\tmatches.append(node)")
		lines.append("\tfor __child in node.get_children():")
		lines.append("\t\t__eventsheets_collect_running(__child, script_path, matches)")

	# Replay recording (debug compiles only): report every CONTROL the player presses or releases,
	# with the frame it happened on, so the editor's replay recorder can write the play back as a
	# Test sheet. Controls, never raw device events - a mouse jiggle cannot be replayed and "jump
	# pressed on frame 12" can. Skipped without a word of complaint when the sheet already handles
	# unhandled input itself: a second _unhandled_input would be a parse error, and a recording is
	# never worth breaking someone's script for.
	if sheet.emit_input_recording and not _handles_unhandled_input(lines):
		lines.append("")
		lines.append("## Replay recording receiver (debug sessions only).")
		lines.append("func _unhandled_input(event: InputEvent) -> void:")
		lines.append("\tif not EngineDebugger.is_active():")
		lines.append("\t\treturn")
		lines.append("\tfor __recorded_action: StringName in InputMap.get_actions():")
		lines.append("\t\tif not event.is_action(__recorded_action):")
		lines.append("\t\t\tcontinue")
		lines.append("\t\tEngineDebugger.send_message(\"eventsheets:input\", [str(__recorded_action), event.is_action_pressed(__recorded_action), Engine.get_frames_drawn()])")

	# Runtime-error reporter (debugging rung 5, debug compiles only): a Logger subclass the game
	# registers in _ready, announcing each script error's message, file and line to the editor over
	# the sheet's channel, so the dock can re-say the failure as the row said it. Each failing line
	# is announced once per run - the strip says a failure the FIRST time it happens, and a row that
	# fails every tick must not flood the debugger wire on its way there. The engine hands the
	# message in `rationale` for asserts and in `code` for plain script errors, so whichever is
	# non-empty wins.
	if _wants_error_reporter(sheet):
		lines.append("")
		lines.append("## Runtime-error reporter (debug sessions only): announces each script error's message,")
		lines.append("## file and line to the editor, once per failing line per run.")
		lines.append("class __EventSheetsErrorReporter extends Logger:")
		lines.append("\tstatic var armed: bool = false")
		lines.append("\tvar _said: Dictionary = {}")
		lines.append("")
		lines.append("\tfunc _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:")
		lines.append("\t\tif error_type != ERROR_TYPE_SCRIPT or not EngineDebugger.is_active():")
		lines.append("\t\t\treturn")
		lines.append("\t\tvar location: String = \"%s:%d\" % [file, line]")
		lines.append("\t\tif _said.has(location):")
		lines.append("\t\t\treturn")
		lines.append("\t\t_said[location] = true")
		lines.append("\t\tvar message: String = rationale if not rationale.is_empty() else code")
		# Said at once on the main thread: a script error stops the game in the debugger right after this
		# call returns, and a deferred send would wait for Continue and be lost to Stop. A logger can also
		# fire on another thread, where only the deferred call is safe.
		lines.append("\t\tif OS.get_thread_caller_id() == OS.get_main_thread_id():")
		lines.append("\t\t\tEngineDebugger.send_message(\"eventsheets:runtime_error\", [message, file, line])")
		lines.append("\t\telse:")
		lines.append("\t\t\tEngineDebugger.send_message.call_deferred(\"eventsheets:runtime_error\", [message, file, line])")

	# The SHIPPED reporter, emitted only for a sheet that carries the On Something Went Wrong
	# trigger. The same idea as the one above and none of its conditions: no debugger, no editor,
	# no session - it runs wherever the game runs, which is the whole point of it. Each failing line
	# is reported once per run, so a row that fails every tick cannot drown the handler it feeds.
	#
	# Asked of the EVENTS rather than of the pending flag, exactly as the reporter above asks the
	# sheet: the trigger functions were emitted further up and consumed that flag when they armed it.
	if _wants_trouble_reporter(all_events):
		lines.append("")
		lines.append("## Announces each script error to this sheet, once per failing line, wherever the game")
		lines.append("## is running - in the editor or in a build a player is holding. ONE logger for the")
		lines.append("## whole game: every logger hears every error, so a second one would say each failure")
		lines.append("## twice. `armed` is the one that is registered, and it is taken off the engine again")
		lines.append("## when the node holding it leaves the tree.")
		lines.append("class __EventSheetsTroubleReporter extends Logger:")
		lines.append("\tstatic var armed: Object = null")
		lines.append("\tvar sheet: Object = null")
		lines.append("\tvar _said: Dictionary = {}")
		lines.append("")
		lines.append("\tfunc _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:")
		lines.append("\t\tif error_type != ERROR_TYPE_SCRIPT or not is_instance_valid(sheet):")
		lines.append("\t\t\treturn")
		lines.append("\t\tvar location: String = \"%s:%d\" % [file, line]")
		lines.append("\t\tif _said.has(location):")
		lines.append("\t\t\treturn")
		lines.append("\t\t_said[location] = true")
		lines.append("\t\tvar message: String = rationale if not rationale.is_empty() else code")
		lines.append("\t\tsheet.call_deferred(\"emit_signal\", \"%s\", \"%%s (%%s)\" %% [message, location])" % TROUBLE_SIGNAL)

	# Emit sheet functions as callable GDScript methods (after the trigger handlers).
	for function_resource: Variant in all_functions:
		if not (function_resource is EventFunction):
			continue
		var event_function: EventFunction = function_resource as EventFunction
		if not event_function.enabled or event_function.function_name.strip_edges().is_empty():
			continue
		lines.append("")
		if not notes_over_first_function.is_empty():
			for note_block: String in notes_over_first_function:
				lines.append_array(note_block.split("\n"))
			notes_over_first_function = PackedStringArray()
			lines.append("")
		var function_start: int = lines.size() + 1
		_emit_function_head(event_function, sheet, lines, true)
		lines.append_array(_function_header_line(event_function).split("\n"))
		var function_events: Array = _function_body_rows(event_function)
		var function_body_start: int = lines.size()
		_emit_event_body(function_events, lines, source_map, 1, result["warnings"])
		if not _has_statement(lines, function_body_start):
			lines.append(_empty_function_stub(event_function))
		source_map.append({"uid": str(event_function.get_instance_id()), "start": function_start, "end": lines.size(), "kind": "function"})

	# Moment blocks: each one is a coroutine of its own, beside the sheet's other functions,
	# because that is what a moment IS - a beat something else plays by name.
	var moment_blocks: Array = []
	_collect_moment_blocks(all_events, moment_blocks)
	for moment_entry: Variant in moment_blocks:
		var moment_block: MomentBlockRow = moment_entry as MomentBlockRow
		var moment_lines: PackedStringArray = _moment_block_lines(moment_block)
		if moment_lines.is_empty():
			continue
		lines.append("")
		var moment_start: int = lines.size() + 1
		lines.append_array(moment_lines)
		source_map.append({"uid": str(moment_block.get_instance_id()), "start": moment_start, "end": lines.size(), "kind": "moment"})

	for deferred: String in deferred_rows:
		lines.append("")
		lines.append_array(deferred.split("
"))

	_insert_missing_member_declarations(lines, sheet, result.get("source_map", []))
	_insert_provider_member_declarations(lines, result)
	_keep_distance_travelled(lines, sheet, result)
	_keep_pause_requests(lines, sheet, result)
	# What the ROWS asked for, told apart from what merely rode through: the shared helpers are
	# appended for the calls this compile wrote, never for one sitting inside a verbatim block.
	var verbatim_lines: PackedStringArray = _verbatim_code_lines(sheet)
	_append_aimed_cursor_helper(lines, verbatim_lines)
	_append_scene_trust_helper(lines, verbatim_lines)
	_append_level_query_helpers(lines, verbatim_lines)
	_append_hierarchy_helpers(lines, verbatim_lines)
	_append_pause_requests_helper(lines, verbatim_lines)
	_append_saved_variables(lines, sheet, result)
	UnusedParams.finish(lines)
	_write_node_variables(lines, sheet, result)
	load(FREED_GUARD_PATH).settle(lines, result.get("source_map", []))
	if sheet.behavior_mode and sheet.previews:
		BehaviorPreviewEmit.guard_callbacks(lines, result.get("source_map", []))
	if sheet.behavior_mode:
		_add_host_contract_line(lines, result.get("source_map", []))
	var output: String = _spelled(sheet, "\n".join(lines) + "\n")
	result["output"] = output

	# A sheet with no file and no path given has nowhere to be written: say so, and keep the text.
	if _writes_output and output_path.is_empty() and sheet.resource_path.is_empty():
		(result["warnings"] as Array).append("Nothing was written: this sheet has no file yet. Pass an output path to write the script, or ask echo() for its text.")
		return result
	var final_output_path: String = _resolve_output_path(sheet, output_path)
	# A script the plugin did not write for this sheet is never written over: a hand-written one, or one
	# another sheet wrote. The text is still in "output"; the sheet itself is the caller's to save.
	if _writes_output and result["success"] and not omit_generated_banner:
		var claim: GDScript = load("res://addons/eventforge/compiler/generated_script_claim.gd")
		if claim.is_companion_of(final_output_path, sheet.resource_path):
			var refusal: String = claim.refusal(final_output_path, sheet.resource_path)
			if not refusal.is_empty():
				result["success"] = false
				result["refused_path"] = final_output_path
				(result["errors"] as Array[String]).append(refusal)
				return result
	var unwritten: String = _write_failure(final_output_path, output) if _writes_output and result["success"] else ""
	if not unwritten.is_empty():
		result["success"] = false
		(result["errors"] as Array[String]).append(unwritten)
	return result


## True when the file at `path` already holds exactly `output` - used to skip no-op rewrites.
## Rewriting a byte-identical file bumps its mtime, which makes the Godot editor prompt
## "Files have been modified outside Godot" on the next scene open/close - even though the
## generated code is byte-stable (the drift audit proves it) and nothing actually changed.
static func _output_is_current(path: String, output: String, bom: bool = false) -> bool:
	return FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) == output \
		and (not bom or load("res://addons/eventforge/file_layout.gd").starts_with_bom(path))


## Writes `output` to `path` only when it differs from what is already on disk, so an unchanged
## recompile (sheet save, Attach to Node, Test Bench, export - all funnel through compile()) never
## touches the file and never trips Godot's external-change watcher. Returns true on success,
## including the "already up to date" no-op; false only if a genuinely-needed write failed.
## The write goes through a temporary file (safe_file.gd): opening the target with FileAccess.WRITE
## truncates it FIRST, so a crash or a full disk mid-write left a zero-byte or half-written .gd with no
## way back.
static func _write_output_if_changed(path: String, output: String, bom: bool = false) -> bool:
	return _write_failure(path, output, bom).is_empty()


## The same write, answering "" when the file holds `output`, else the words for the failure, which say
## whether the file could be left as it was.
static func _write_failure(path: String, output: String, bom: bool = false) -> String:
	if _output_is_current(path, output, bom):
		return ""
	var writer: GDScript = load("res://addons/eventforge/safe_file.gd")
	var wrote: int = writer.write(path, writer.text_bytes(output, bom))
	return "" if wrote == writer.WRITTEN \
		else load("res://addons/eventforge/failure_words.gd").write_failed(path, wrote == writer.DAMAGED)


## Order-preserving emission for GDScript-backed sheets: rows reproduce the original file
## (verbatim blocks + verify-lifted variables) in sheet order; events/groups the user adds
## afterwards append as standard trigger functions at the end. Disabled blocks still emit -
## external mode is lossless, never a filter.
static func _compile_external(sheet: EventSheetResource, result: Dictionary, output_path: String) -> Dictionary:
	_comments_in_place = true
	# The working state was cleared by the caller. External mode is lossless, so it carries no
	# synthesized debug members either - the runtime-error reporter and live values ride
	# sheet-native compiles only, and their flags stay off for this whole path.
	#
	# Event groups dissolve into the trigger sections here too, so refill the per-compile slug map for
	# THIS sheet, so _emit_event_body re-emits the `# @group:` markers (else an imported grouped sheet
	# would lose them on the next save). The `## @ace_group` declarations ride along verbatim in the
	# preserved prelude rows, and the group headers pass below rewrites only the ones whose group changed.
	var group_decls: Array = []
	_collect_groups(sheet.events, group_decls, {}, _group_slugs)
	_body_region_rows = load(BODY_REGIONS_PATH).ride(sheet.events, _row_fences_before, _row_fences_after)
	if not sheet.includes.is_empty() or not sheet.uses_addons.is_empty() or not sheet.requires_behaviors.is_empty():
		(result["warnings"] as Array).append("GDScript-backed sheets ignore Includes/Uses/Requires - the .gd file is the source of truth (write the equivalent code directly).")
	var lines: PackedStringArray = PackedStringArray()
	var source_map: Array = result["source_map"]
	var added_event_rows: Array = []
	var deferred_comment_lines_external: PackedStringArray = PackedStringArray()
	var closing_comments: PackedStringArray = PackedStringArray()
	# Lifted MID-FILE lifecycle handlers (EventAnchorRow): the events they own emit as one function
	# at the anchor's slot below, so the trailing grouped section must not claim them a second time.
	var anchored_event_uids: Dictionary = {}
	# The comment rows that sit right above an anchored handler's events: written in place with them.
	var anchored_comments: Dictionary = {}
	# The opened file's own variables (its top-level rows) and the Show if / Lock unless they carry. The
	# generated _validate_property lands straight after the last of them, which is where a sheet-written
	# file has it, so a file that came from a sheet reopens and saves byte for byte.
	var external_variables: Array = []
	var external_raw_rows: Array = []
	var placed: Dictionary = (load(SCENE_WIRING_PATH) as GDScript).anchored(sheet.events)
	for wanted: Dictionary in placed.values():
		anchored_event_uids.merge(wanted)
	for entry: Variant in sheet.events:
		if entry is LocalVariable:
			external_variables.append(entry)
		elif entry is RawCodeRow:
			external_raw_rows.append(entry)
	_anchored_uids = anchored_event_uids
	for anchored_comment: Variant in _comments_above_anchored_events(sheet.events, anchored_event_uids):
		anchored_comments[anchored_comment] = true
	var class_level_comments: Dictionary = _comments_over_class_rows(sheet.events)
	# The sheet's own variable table. The Variable window keeps an Instance variable there, and a
	# sheet opened from a .gd has no other place for it than these rows, so what it holds is written
	# beside the file's own variables. An opened file never fills the table itself (its variables are
	# rows), so an untouched file is unchanged; a name a row already declares is not declared twice.
	var table_variables: Dictionary = {}
	for table_name: Variant in sheet.variables:
		var already_declared: bool = false
		for declared: Variant in external_variables:
			if (declared as LocalVariable).name == str(table_name):
				already_declared = true
		if not already_declared:
			table_variables[table_name] = sheet.variables[table_name]
	var external_conditions: Array = _conditions_to_write(inspector_conditions(table_variables, external_variables, result["warnings"]),
		_sheet_writes_function(external_raw_rows, sheet.functions, "_validate_property"), result["warnings"])
	var external_controllers: Dictionary = inspector_condition_controllers(external_conditions)
	_warn_conditions_need_tool(external_conditions, sheet.tool_mode, result["warnings"])
	var external_function_names: Dictionary = {}
	for known_function: Variant in sheet.functions:
		if known_function is EventFunction:
			external_function_names[(known_function as EventFunction).function_name] = true
	_warn_unread_reactions(external_variables, external_function_names, external_raw_rows, result["warnings"])
	for entry: Variant in sheet.events:
		if _body_region_rows.has(entry):
			pass  # written inside the function, by the events it goes around
		elif entry is LocalVariable:
			# The declaration can be MULTI-LINE (a `## doc` comment above the `@export var` line).
			# Append each output line separately so lines.size() - and every row's map range after
			# this one - counts the true line total; appending the whole string as one element would
			# undercount and drift the source map for the rest of the file.
			var variable_start: int = lines.size() + 1
			var external_variable: LocalVariable = entry as LocalVariable
			for declaration_line: String in _emit_tree_variable_line(external_variable, external_controllers.has(external_variable.name)).split("\n"):
				lines.append(declaration_line)
			source_map.append({"uid": str((entry as LocalVariable).get_instance_id()), "start": variable_start, "end": lines.size(), "kind": "variable"})
			if entry == external_variables.back():
				lines.append_array(inspector_conditions_function(external_conditions))
		elif entry is CollectionDeclRow:
			# A top-level structured collection declaration (a const table, a var default set): the
			# brackets exist only in this emission, which parse() byte-gates against.
			var decl_top: CollectionDeclRow = entry as CollectionDeclRow
			var decl_top_start: int = lines.size() + 1
			for decl_top_line: String in decl_top.emit_lines():
				lines.append(decl_top_line)
			source_map.append({"uid": str(decl_top.get_instance_id()), "start": decl_top_start, "end": lines.size(), "kind": "collection_decl"})
		elif entry is RawCodeRow:
			var block_start: int = lines.size() + 1
			for code_line: String in (entry as RawCodeRow).code.split("\n"):
				lines.append(code_line)
			source_map.append({"uid": str((entry as RawCodeRow).get_instance_id()), "start": block_start, "end": lines.size(), "kind": "raw"})
		elif entry is InnerClassRow:
			# A class written inside the file: its header and its body, one tab deeper, written by
			# _write_inner_class_bodies before this compile. The body's own rows keep their map
			# entries, moved down to the lines they landed on under the header.
			var inner_class: InnerClassRow = entry as InnerClassRow
			var inner_written: Dictionary = _inner_class_lines.get(inner_class.get_instance_id(), {})
			var inner_start: int = lines.size() + 1
			lines.append_array(inner_written.get("lines", PackedStringArray([inner_class.header])))
			source_map.append({"uid": str(inner_class.get_instance_id()), "start": inner_start, "end": lines.size(), "kind": "inner_class"})
			for body_entry: Variant in inner_written.get("source_map", []):
				var moved: Dictionary = (body_entry as Dictionary).duplicate()
				moved["start"] = int(moved.get("start", 0)) + inner_start
				moved["end"] = int(moved.get("end", 0)) + inner_start
				source_map.append(moved)
			for body_error: Variant in inner_written.get("errors", []):
				(result["errors"] as Array).append("%s: %s" % [inner_class.header.trim_suffix(":"), str(body_error)])
		elif entry is EventRow and anchored_event_uids.has((entry as EventRow).event_uid):
			pass  # emitted in place by its EventAnchorRow, just above it in this array
		elif entry is EventRow or entry is EventGroup:
			added_event_rows.append(entry)
		elif entry is CommentRow and (entry as CommentRow).written_in_place:
			# A comment of the opened file, written exactly where it sits: its own lines, no blank added.
			var slot_comment: CommentRow = entry as CommentRow
			for _blank_above: int in range(maxi(slot_comment.blank_lines_before, 0)):
				lines.append("")
			var slot_lines: PackedStringArray = _comment_written_lines(slot_comment)
			if not slot_lines.is_empty():
				var slot_start: int = lines.size() + 1
				lines.append_array(slot_lines)
				source_map.append({"uid": str(slot_comment.get_instance_id()), "start": slot_start, "end": lines.size(), "kind": "comment"})
			for _blank_below: int in range(maxi(slot_comment.blank_lines_after, 0)):
				lines.append("")
		elif entry is CommentRow and (entry as CommentRow).has_meta(EventForgeRowPlace.CLOSES_FILE_META) \
				and not (entry as CommentRow).written_in_place:
			# A comment that closed the opened file stays under the last function.
			var closing: PackedStringArray = _comment_written_lines(entry as CommentRow)
			if not closing.is_empty():
				closing_comments.append("\n".join(closing))
		elif entry is CommentRow and anchored_comments.has(entry):
			pass  # emitted in place by its EventAnchorRow, above the event it sits over
		elif entry is CommentRow and class_level_comments.has(entry):
			# Over a variable, a code block or a function: written right there, one blank line above it
			# when the line before is not already blank.
			var class_comment_lines: PackedStringArray = _comment_written_lines(entry as CommentRow)
			if not class_comment_lines.is_empty():
				if not lines.is_empty() and not lines[lines.size() - 1].strip_edges().is_empty():
					lines.append("")
				var class_comment_start: int = lines.size() + 1
				lines.append_array(class_comment_lines)
				source_map.append({"uid": str((entry as CommentRow).get_instance_id()), "start": class_comment_start, "end": lines.size(), "kind": "comment"})
		elif entry is CommentRow:
			added_event_rows.append(entry)
		elif entry is EnumRow:
			var external_enum_lines: PackedStringArray = _emit_enum_lines(entry as EnumRow)
			if not external_enum_lines.is_empty():
				var external_enum_start: int = lines.size() + 1
				lines.append_array(external_enum_lines)
				source_map.append({"uid": str((entry as EnumRow).get_instance_id()), "start": external_enum_start, "end": lines.size(), "kind": "enum"})
		elif entry is SignalRow:
			var external_signal_line: String = _emit_signal_line(entry as SignalRow)
			if not external_signal_line.is_empty():
				# A trigger signal carries its `## @ace_trigger` (+ @ace_name / @ace_category) block ABOVE
				# the declaration, exactly like the main path (:216-222) - so a behaviour's exposed trigger
				# signal round-trips as a first-class row instead of stranding those annotations in a separate
				# GDScript block. Plain signals emit none (byte-identical → existing .gd sheets never change).
				var external_signal_start: int = lines.size() + 1
				for external_annotation_line: String in _emit_signal_annotations(entry as SignalRow, EventSheetAnnotationLine.intends_hash(sheet)):
					lines.append(external_annotation_line)
				lines.append_array(external_signal_line.split("\n"))
				source_map.append({"uid": str((entry as SignalRow).get_instance_id()), "start": external_signal_start, "end": lines.size(), "kind": "signal"})
		elif entry is CustomBlockRow:
			# Custom Block API: the registered kind owns the GDScript. Emission is in array
			# position (the same ordering contract enums/signals follow), so a lifted block
			# re-emits exactly where it came from and the whole-file byte-verify holds.
			var block_lines: PackedStringArray = _custom_block_lines(entry as CustomBlockRow, result)
			if not block_lines.is_empty():
				var custom_block_start: int = lines.size() + 1
				for block_line: String in block_lines:
					lines.append(block_line)
				source_map.append({"uid": str((entry as CustomBlockRow).get_instance_id()), "start": custom_block_start, "end": lines.size(), "kind": "custom_block"})
		elif entry is MomentBlockRow:
			# A Moment block emits IN ARRAY POSITION on the opened-file path (the ordering contract
			# enums, signals and custom blocks all follow), so a coroutine lifted out of a
			# hand-written script re-emits exactly where it came from and the whole-file
			# byte-verify holds.
			var external_moment: MomentBlockRow = entry as MomentBlockRow
			var external_moment_lines: PackedStringArray = _moment_block_lines(external_moment)
			if not external_moment_lines.is_empty():
				var external_moment_start: int = lines.size() + 1
				lines.append_array(external_moment_lines)
				source_map.append({"uid": str(external_moment.get_instance_id()), "start": external_moment_start, "end": lines.size(), "kind": "moment"})
		elif entry is FunctionAnchorRow:
			# A lifted MID-FILE function emits at its original slot (no added blank - the
			# separator blank lives verbatim in the raw block above). The trailing functions
			# section skips anchored names, so the function emits exactly once.
			var anchored_function: EventFunction = _find_function_by_name(sheet, (entry as FunctionAnchorRow).function_name)
			if anchored_function != null and anchored_function.enabled:
				_emit_function_block(anchored_function, sheet, lines, source_map, result)
		elif entry is EventAnchorRow:
			# A lifted MID-FILE lifecycle handler emits its ONE function at the original slot (no
			# added blank - the separator lives verbatim in the raw block above), so a
			# `_unhandled_input` written below a pack's verbs keeps its place in the file.
			_emit_anchored_trigger_function(_collect_anchored_events(sheet, placed.get((entry as EventAnchorRow).get_instance_id(), {})), lines, source_map, result)
	# External sheets: raw rows include the original file's verbatim segments, so signals
	# declared anywhere in the source validate self-connections.
	var external_connect_context: Dictionary = {
		"self_class": sheet.host_class if ClassDB.class_exists(sheet.host_class) else "Node",
		"declared_signals": _scan_declared_signals(external_raw_rows),
		"script_path": sheet.external_source_path,
		# Opened-file path: honor each lifted function's source blank-line spacing (the main/generated path
		# omits this flag, so packs keep the fixed single blank and stay byte-identical).
		"external": true,
		"handler_order": sheet.get_meta(HANDLER_ORDER_META, []),
	}
	_emit_grouped_trigger_functions(added_event_rows, lines, source_map, result, external_connect_context, deferred_comment_lines_external)
	# Anchored functions (FunctionAnchorRow) already emitted at their in-file slot above - the
	# trailing section emits only the rest, so a mid-file lifted helper never re-emits at the end.
	var anchored_names: Dictionary = {}
	for entry: Variant in sheet.events:
		if entry is FunctionAnchorRow:
			anchored_names[(entry as FunctionAnchorRow).function_name] = true
	for function_resource: Variant in sheet.functions:
		if not (function_resource is EventFunction):
			continue
		var event_function: EventFunction = function_resource as EventFunction
		if not event_function.enabled or event_function.function_name.strip_edges().is_empty():
			continue
		if anchored_names.has(event_function.function_name):
			continue
		# One blank before each trailing function. This loop is the EXTERNAL (opened-file) path only, so it
		# honors the function's captured source blank spacing (__source_leading_blanks) - a hand-written
		# two-blank gap before a helper round-trips instead of reverting. Default 1 (a lifted function with
		# no captured multi-blank gap, and every generated pack, which emits via the main path) is unchanged.
		# Floor 0, not 1: a lift can legitimately record that the source had NO blank here (a `#`
		# note written directly above the function). Absent meta still defaults to a single blank,
		# so every generated file and every pack is unchanged.
		var function_blanks: int = maxi(int(event_function.get_meta("__source_leading_blanks", 1)), 0)
		for _blank_index: int in range(function_blanks):
			lines.append("")
		_emit_function_block(event_function, sheet, lines, source_map, result)

	# Comments with no event after them emit last, one blank above each row (the main path's format).
	deferred_comment_lines_external.append_array(closing_comments)
	for deferred_comment: String in deferred_comment_lines_external:
		lines.append("")
		lines.append_array(deferred_comment.split("
"))
	# Blank lines the opened file ended with, under its last function. They are layout, so the lift
	# counts them rather than keeping a row for them; absent, the file ends on its final newline.
	for _trailing_blank: int in range(maxi(int(sheet.get_meta(TRAILING_BLANKS_META, 0)), 0)):
		lines.append("")
	# The groups' header lines and switch flags, in step with the groups: an untouched header stays
	# as the file wrote it, a changed one is rewritten, and every flag the code above reads is declared.
	_collect_runtime_group_members(sheet.events)
	lines = GroupHeaders.keep_in_step(lines, sheet, group_decls, _runtime_group_members, source_map)
	# And the class description, which the lift reads from the `##` block under `extends`: an edit made
	# in the Sheet Type dialog reaches the file, an untouched block stays as written.
	lines = _keep_class_description(lines, sheet, source_map)
	_insert_missing_member_declarations(lines, sheet, result.get("source_map", []))
	_insert_provider_member_declarations(lines, result)
	_keep_distance_travelled(lines, sheet, result)
	_keep_pause_requests(lines, sheet, result)
	# What the ROWS asked for, told apart from what merely rode through: the shared helpers are
	# appended for the calls this compile wrote, never for one sitting inside a verbatim block.
	var verbatim_lines: PackedStringArray = _verbatim_code_lines(sheet)
	_append_aimed_cursor_helper(lines, verbatim_lines)
	_append_scene_trust_helper(lines, verbatim_lines)
	_append_level_query_helpers(lines, verbatim_lines)
	_append_hierarchy_helpers(lines, verbatim_lines)
	_append_pause_requests_helper(lines, verbatim_lines)
	_append_saved_variables(lines, sheet, result)
	UnusedParams.finish(lines)
	_write_node_variables(lines, sheet, result)
	# The sheet's own variables, each on the line a person would declare it on.
	for exported_ones: bool in [true, false]:
		var held: Dictionary = {}
		for table_name: Variant in table_variables:
			if bool((table_variables[table_name] as Dictionary).get("exported", (table_variables[table_name] as Dictionary).get("exposed", true))) == exported_ones:
				held[table_name] = table_variables[table_name]
		if not held.is_empty():
			_insert_declarations(lines, _emit_variables(held, result["warnings"], external_function_names, external_controllers),
				exported_ones, source_map)
	load(FREED_GUARD_PATH).settle(lines, source_map)
	var output: String = _spelled(sheet, "\n".join(lines) + "\n")
	result["output"] = output
	var final_output_path: String = output_path if not output_path.is_empty() else sheet.external_source_path
	var unwritten: String = _write_failure(final_output_path, output, sheet.file_layout.has("bom")) \
			if _writes_output and result["success"] else ""
	if not unwritten.is_empty():
		result["success"] = false
		(result["errors"] as Array[String]).append(unwritten)
	return result


## The name a handler is written under: the one in the head its file spelled, else the trigger's own.
static func _written_name(signature: Dictionary, events: Array) -> String:
	if not events.is_empty():
		var spoken: EventRow = (load(SCENE_WIRING_PATH) as GDScript).speaker(events)
		var head: String = str(spoken.get_meta("__source_trigger_header", ""))
		if not head.is_empty():
			return head.get_slice("(", 0).trim_prefix("func ").strip_edges()
	return str(signature.get("function_name", ""))


## Puts the lines of new member variables into an opened file's header (row_place.gd says where).
static func _insert_declarations(lines: PackedStringArray, declared: PackedStringArray, exported: bool, source_map: Array) -> void:
	var added: PackedStringArray = "\n".join(declared).split("\n")
	var place: Dictionary = EventForgeRowPlace.slot(lines, exported)
	if place["blank_above"]:
		added.insert(0, "")
	if place["blank_below"]:
		added.append("")
	var at: int = int(place["line"])
	for offset: int in added.size():
		lines.insert(at + offset, added[offset])
	_shift_source_map(source_map, at + 1, added.size())


## How many lines sit above the first one an event added to `function_name` landed on.
static func _first_difference_after(before: PackedStringArray, after: PackedStringArray, function_name: String) -> int:
	var index: int = 0
	while index < before.size() and not before[index].begins_with("func %s(" % function_name):
		index += 1
	index += 1
	while index < before.size() and before[index] == after[index]:
		index += 1
	return index


## Writes into a function the opened file already has what a new event would otherwise have written as a
## second function of that name: the connections at its top, the event's lines at its end. False when the
## file has no such function, or one written on a single line.
static func _write_into_existing(lines: PackedStringArray, function_name: String, top: Array, body: PackedStringArray, source_map: Array) -> bool:
	var head: int = -1
	for index: int in lines.size():
		if lines[index].begins_with("func %s(" % function_name):
			head = index
			break
	if head < 0 or not lines[head].get_slice("#", 0).strip_edges().ends_with(":"):
		return false
	# The function's own statement, so a list or a string with lines at the margin is not cut in two.
	var last: int = int(load(CODE_SCAN_PATH).statement_end(lines, head)) - 1
	while last > head and lines[last].strip_edges().is_empty():
		last -= 1
	if not body.is_empty():
		lines[head] = load(CODE_SCAN_PATH).use_own_delta(lines[head], body, 0, lines)
		if last > head and lines[last].strip_edges() == "pass" and lines[last].count("\t") == 1:
			lines.remove_at(last)
			_shift_source_map(source_map, last + 2, -1)
			last -= 1
		for offset: int in body.size():
			lines.insert(last + 1 + offset, body[offset])
		_shift_source_map(source_map, last + 2, body.size())
	var missing: PackedStringArray = PackedStringArray()
	for connection: Variant in top:
		if not lines.slice(head + 1, last + 1).has(str(connection)):
			missing.append(str(connection))
	for offset: int in missing.size():
		lines.insert(head + 1 + offset, missing[offset])
	_shift_source_map(source_map, head + 2, missing.size())
	return true


## The typed variables for the nodes the sheet calls, for a sheet that keeps them (compiler/node_variables.gd
## says what is written and where, and moves the source map down by the lines it adds). A script that runs in the
## editor gets them only when it knows classes already: its file has some, or had when `@tool` came.
static func _write_node_variables(lines: PackedStringArray, sheet: EventSheetResource, result: Dictionary) -> void:
	if sheet.typed_node_variables and not sheet.behavior_mode and not (sheet.tool_mode and sheet.node_variable_types.is_empty()):
		var node_variables: GDScript = load(NODE_VARIABLES_PATH)
		node_variables.write_into(lines, sheet, result.get("source_map", []))


## The text with its annotation comments in the spelling the sheet keeps: one hash for a sheet built from rows
## and for a file that was read that way, two for a file that was read with two. Every line is written with
## two internally; only a line that reads as an annotation either way is changed, so an ordinary comment or
## a mistyped word is never touched.
static func _spelled(sheet: EventSheetResource, text: String) -> String:
	var spelled: String = text
	if EventSheetAnnotationLine.writes_hash(sheet):
		spelled = EventSheetAnnotationLine.hashed_text(text, sheet.external_source_path.is_empty() or sheet.annotation_words_first)
	# Then in the line layout of the file it was read from, when that is not the usual one.
	if not sheet.file_layout.is_empty():
		spelled = load("res://addons/eventforge/file_layout.gd").write(sheet.file_layout, spelled)
	return spelled


## The variables' Save choices (compiler/save_choices.gd says what each one writes): one block at the
## very end of the file, so the source map is untouched and the importer can read it back off the tail.
static func _append_saved_variables(lines: PackedStringArray, sheet: EventSheetResource, result: Dictionary) -> void:
	# Asked only for a sheet that saves something, so every other compile skips the verbatim walk.
	var declared: Callable = func(function_name: String) -> bool:
		return _find_function_by_name(sheet, function_name) != null \
			or "\n".join(_verbatim_code_lines(sheet)).contains("func %s(" % function_name)
	lines.append_array(SaveChoices.block_lines(sheet, declared, result["warnings"]))


static func _find_function_by_name(sheet: EventSheetResource, function_name: String) -> EventFunction:
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction and (function_entry as EventFunction).function_name == function_name:
			return function_entry
	return null


## One function block (annotations + typed header + body/stub + its source-map range), shared by
## the trailing functions section, the in-place FunctionAnchorRow slots, and the lifter's
## per-anchor byte-gate. Deliberately does NOT emit the separating blank line - each call site
## owns that decision (an anchored mid-file function's preceding blank already lives verbatim in
## the raw block above it).
static func _emit_function_block(event_function: EventFunction, sheet: EventSheetResource, lines: PackedStringArray, source_map: Array, result: Dictionary) -> void:
	var function_start: int = lines.size() + 1
	_emit_function_head(event_function, sheet, lines, event_function.lean_annotations)
	lines.append_array(_function_header_line(event_function).split("\n"))
	var function_events: Array = _function_body_rows(event_function)
	var function_body_start: int = lines.size()
	_emit_event_body(function_events, lines, source_map, 1, result["warnings"])
	if not _has_statement(lines, function_body_start):
		lines.append(_empty_function_stub(event_function))
	source_map.append({"uid": str(event_function.get_instance_id()), "start": function_start, "end": lines.size(), "kind": "function"})


## The lifter's per-anchor gate: exactly what _emit_function_block would produce for this
## function, as text, with no side effects. A mid-file helper lifts only when this equals the
## original source lines byte-for-byte, so anchoring can never change a file.
## Takes the same compile lock as compile(): the lifter calls this per candidate function from the
## async-open worker thread, and _emit_function_block reads the same per-compile working state.
## The EventRows an anchor owns, in sheet order - they follow the anchor in sheet.events and are
## addressed by event_uid, so an edit that reorders or removes one simply narrows the handler
## rather than emitting a stale copy.
static func _collect_anchored_events(sheet: EventSheetResource, wanted: Dictionary) -> Array:
	# A comment row right above one of the handler's events is written with it, in place, so the
	# events and the comments between them come back in the order they were read.
	var comments: Dictionary = {}
	for anchored_comment: Variant in _comments_above_anchored_events(sheet.events, wanted):
		comments[anchored_comment] = true
	var events: Array = []
	for entry: Variant in sheet.events:
		if (entry is EventRow and wanted.has((entry as EventRow).event_uid)) or comments.has(entry):
			events.append(entry)
		elif entry is EventGroup and _group_holds_uid(entry as EventGroup, wanted):
			# A group the handler's events sit in is written as the events it flattens to: each one behind the
			# group's guard and under its `# @group:` tag, exactly as the trailing handlers write a group.
			_flatten_only = wanted
			var flat: Array = []
			_flatten_trigger_rows([entry], flat, PackedStringArray(), "", "", "", "", [])
			_flatten_only = {}
			events.append_array(flat)
	return events


## Whether a group, or one inside it, holds an event whose uid is in `uids`.
static func _group_holds_uid(group: EventGroup, uids: Dictionary) -> bool:
	for row: Variant in group.child_rows():
		if row is EventRow and uids.has((row as EventRow).event_uid):
			return true
		if row is EventGroup and _group_holds_uid(row as EventGroup, uids):
			return true
	return false


## The comment rows of `rows` that sit among the events whose uid is in `uids`: a run right above one
## of them, or right under one with another row after the run. They are written in that handler.
static func _comments_above_anchored_events(rows: Array, uids: Dictionary) -> Array:
	var found: Array = []
	var waiting: Array = []
	var after_anchored: bool = false
	for entry: Variant in rows:
		# A comment the file keeps where it sits is written in its own slot, not with the event below it.
		if entry is CommentRow and not (entry as CommentRow).written_in_place:
			waiting.append(entry)
			continue
		var anchored: bool = entry is EventRow and uids.has((entry as EventRow).event_uid)
		anchored = anchored or (entry is EventGroup and _group_holds_uid(entry as EventGroup, uids))
		if anchored or after_anchored:
			found.append_array(waiting)
		waiting.clear()
		after_anchored = anchored
	# A run with nothing at all after it closes the file instead (the lift reads a file's closing
	# comments back that way), even when the row above it is one of the handler's events.
	return found


## Where each top-level comment row of an opened file's `rows` is written, by the row under it: a comment
## over an event or a group rides on that event, and one with nothing under it closes the file (both
## through _emit_grouped_trigger_functions); one over any other row (a variable, a code block, a
## function) is written right there, at class level. Returns the comment rows of that last kind.
static func _comments_over_class_rows(rows: Array) -> Dictionary:
	var in_place: Dictionary = {}
	var waiting: Array = []
	for entry: Variant in rows:
		if entry is CommentRow and not (entry as CommentRow).written_in_place:
			waiting.append(entry)
			continue
		if not (entry is EventRow or entry is EventGroup):
			for comment: Variant in waiting:
				in_place[comment] = true
		waiting.clear()
	return in_place


## One trigger handler emitted at an EventAnchorRow's slot: the header (the source's own spelling
## when the lift captured one) plus the events' body, and nothing else. Deliberately narrower than
## _emit_grouped_trigger_functions - no leading blank (the raw block above owns the separator), no
## regenerated `_ready` connections (a handler whose connects live in a raw block must keep them
## there), no live-values plumbing (an opened hand-written file is not a streaming sheet). Anything
## outside that narrow shape simply fails the lifter's byte gate and stays a raw block.
static func _emit_anchored_trigger_function(events: Array, lines: PackedStringArray, source_map: Array, result: Dictionary) -> void:
	# The handler's first EventRow leads it (a comment row may sit above it); the comment rows are
	# written in place by the body walk, and only the events reach the readers of a whole handler.
	var event_rows: Array = []
	for entry: Variant in events:
		if entry is EventRow:
			event_rows.append(entry)
	if event_rows.is_empty():
		return
	var lead: EventRow = (load(SCENE_WIRING_PATH) as GDScript).speaker(event_rows)
	var signature: Dictionary = EventSheetTriggerResolver.resolve_trigger(lead)
	var function_name: String = str(signature.get("function_name", ""))
	if function_name.is_empty():
		(result["warnings"] as Array[String]).append("Unsupported anchored trigger %s" % lead.trigger_id)
		return
	var source_header: String = str(lead.get_meta("__source_trigger_header", ""))
	var args: String = str(signature.get("args", ""))
	var returns: String = str(signature.get("return_type", "void"))
	if not source_header.is_empty():
		lines.append(_source_trigger_header(lead, source_header))
	elif args.is_empty():
		lines.append("func %s() -> %s:" % [function_name, returns])
	else:
		lines.append(UnusedParams.mark("func %s(%s) -> %s:" % [function_name, args, returns]))
	# The filter's own line, first in the handler: an early return for anything not in the group.
	# Kept verbatim from the source on this path, which is what lets an opened handler come back
	# byte-for-byte with the author's own spelling of it.
	var handler_body_start: int = lines.size()
	for guard_line: String in CollisionFilters.guard_lines(lead, args):
		lines.append(guard_line)
	# And the retirement's own first line, for the same reason: `tree_exiting` is raised every time
	# the node leaves the tree - a reparent, a pool handing it out again - and only sometimes because
	# it is being retired. The guard is what makes the handler mean what the row says.
	for retire_line: String in EventSheetTriggerResolver.retire_guard_lines(lead,
			EventSheetTriggerResolver.effective_trigger_id(lead),
			str(signature.get("source_path", ""))):
		lines.append(retire_line)
	if _emit_notification_match(event_rows, lines, source_map, result["warnings"]):
		return
	if _emit_menu_match(event_rows, lines, source_map, result["warnings"]):
		return
	if _emit_mode_change_body(event_rows, lines, source_map, result["warnings"]):
		return
	if _emit_state_change_body(event_rows, lines, source_map, result["warnings"]):
		return
	_emit_event_body(events, lines, source_map, 1, result["warnings"])
	if not _has_statement(lines, handler_body_start):
		lines.append("\tpass")
	if not source_header.is_empty():
		var anchored_head: int = handler_body_start - 1
		while anchored_head > 0 and not lines[anchored_head].begins_with("func "):
			anchored_head -= 1
		lines[anchored_head] = load(CODE_SCAN_PATH).use_own_delta(lines[anchored_head], lines, handler_body_start, lines)


## A menu handler's body: `match id:` with one case per item of that menu, in sheet order - the
## shape every menu in Godot is already written in, and the shape the reading reads back as one
## trigger per item. Returns false (emitting nothing) unless EVERY event in the group is a menu item,
## which keeps every other trigger on the ordinary body path.
static func _emit_menu_match(events: Array, lines: PackedStringArray, source_map: Array, warnings: Array) -> bool:
	var ids: PackedStringArray = PackedStringArray()
	for event_entry: Variant in events:
		if not (event_entry is EventRow):
			return false
		var item_id: String = EventSheetTriggerResolver.menu_item_id_of(event_entry as EventRow)
		if item_id.is_empty():
			return false
		ids.append(item_id)
	if ids.is_empty():
		return false
	lines.append("\tmatch id:")
	for case_index: int in range(events.size()):
		lines.append("\t\t%s:" % ids[case_index])
		var case_body_start: int = lines.size()
		_emit_event_body([events[case_index]], lines, source_map, 3, warnings)
		if not _has_statement(lines, case_body_start):
			lines.append("\t\t\tpass")
	return true


## The `_notification` handler's body: `match what:` with one case per notification the sheet reacts
## to, in sheet order. Returns false (emitting nothing) unless EVERY event in the group names a
## notification, which is what keeps every other trigger on the ordinary body path. The engine calls
## `_notification` once for every notification, so the match - not one function each - is the shape.
static func _emit_notification_match(events: Array, lines: PackedStringArray, source_map: Array, warnings: Array) -> bool:
	var constants: PackedStringArray = PackedStringArray()
	for event_entry: Variant in events:
		if not (event_entry is EventRow):
			return false
		var constant: String = EventSheetTriggerResolver.notification_constant_for((event_entry as EventRow).trigger_id)
		if constant.is_empty():
			return false
		constants.append(constant)
	if constants.is_empty():
		return false
	if _emit_notification_chain(events, constants, lines, source_map, warnings):
		return true
	lines.append("\tmatch what:")
	for case_index: int in range(events.size()):
		lines.append("\t\t%s:" % constants[case_index])
		var case_body_start: int = lines.size()
		_emit_event_body([events[case_index]], lines, source_map, 3, warnings)
		if not _has_statement(lines, case_body_start):
			lines.append("\t\t\tpass")
	return true


## The meta an event opened from an `if what == NOTIFICATION_X:` arm carries: that arm's number in
## its chain. Set by the importer, read only by the emitter below.
const NOTIFICATION_CHAIN_META := "__notification_if_chain"


## The same handler in the spelling a hand-written file opened it with: `if what == X:` then
## `elif what == Y:`, one arm per run of events that came from one arm. Only when EVERY event carries
## the arm number the importer gave it, and no notification is split over two runs (an `elif` naming
## a notification an earlier arm already took would never run) - otherwise the `match` above is the
## shape, as it is for every handler a sheet authored.
static func _emit_notification_chain(events: Array, constants: PackedStringArray, lines: PackedStringArray,
		source_map: Array, warnings: Array) -> bool:
	var arms: Array = []
	var seen: Dictionary = {}
	for event_index: int in range(events.size()):
		var event_row: EventRow = events[event_index] as EventRow
		if not event_row.has_meta(NOTIFICATION_CHAIN_META):
			return false
		var arm_number: int = int(event_row.get_meta(NOTIFICATION_CHAIN_META))
		var last: Dictionary = arms.back() if not arms.is_empty() else {}
		if not last.is_empty() and int(last["arm"]) == arm_number and str(last["constant"]) == constants[event_index]:
			(last["events"] as Array).append(event_row)
			continue
		if seen.has(constants[event_index]):
			return false
		seen[constants[event_index]] = true
		arms.append({"arm": arm_number, "constant": constants[event_index], "events": [event_row]})
	for arm_index: int in range(arms.size()):
		lines.append("\t%s what == %s:" % ["if" if arm_index == 0 else "elif", str(arms[arm_index]["constant"])])
		var arm_body_start: int = lines.size()
		_emit_event_body(arms[arm_index]["events"], lines, source_map, 2, warnings)
		if not _has_statement(lines, arm_body_start):
			lines.append("\t\tpass")
	return true


## The mode-change handler's body: every On leaving row first, then every On entering row, each
## under the test that says which mode it is about. Returns false (emitting nothing) unless EVERY
## event in the group is one of those two, which is what keeps every other trigger on the ordinary
## body path.
##
## ONE handler, because the engine raises one signal for a change and two same-named functions do not
## parse - the same shape the notification match above has, for the same reason. The ORDER is the
## feature: leaving fires before entering, always, so the room is emptied before the next one is
## filled and nobody discovers that by bug.
static func _emit_mode_change_body(events: Array, lines: PackedStringArray, source_map: Array,
		warnings: Array) -> bool:
	return _emit_change_body(events, lines, source_map, warnings, MODE_LEAVING_TRIGGER_ID,
		MODE_ENTERING_TRIGGER_ID, "Mode", "mode", "from_mode", "to_mode")


## The same handler for ONE OBJECT's own state - the enum a sheet's states band declares. The game's
## mode and an object's state are the same machine one level apart, so they are the same emission
## with different declarations named; writing it twice would be two chances to disagree about the
## order leaving and entering run in, which is the part authors depend on.
static func _emit_state_change_body(events: Array, lines: PackedStringArray, source_map: Array,
		warnings: Array) -> bool:
	return _emit_change_body(events, lines, source_map, warnings, STATE_LEAVING_TRIGGER_ID,
		STATE_ENTERING_TRIGGER_ID, "State", "state", "from_state", "to_state")


## The body both of them are: every leaving row first, then every entering row, each under the test
## that says which member of `enum_name` it is about. `param` is the trigger parameter naming that
## member, and `from_argument` / `to_argument` are the handler's own two arguments.
static func _emit_change_body(events: Array, lines: PackedStringArray, source_map: Array,
		warnings: Array, leaving_id: String, entering_id: String, enum_name: String, param: String,
		from_argument: String, to_argument: String) -> bool:
	var leaving: Array = []
	var entering: Array = []
	for event_entry: Variant in events:
		var event_row: EventRow = event_entry as EventRow
		if event_row == null:
			return false
		if event_row.trigger_id == leaving_id:
			leaving.append(event_row)
		elif event_row.trigger_id == entering_id:
			entering.append(event_row)
		else:
			return false
	if leaving.is_empty() and entering.is_empty():
		return false
	var wrote: bool = false
	for pass_entry: Array in [[leaving, from_argument], [entering, to_argument]]:
		for event_entry: Variant in pass_entry[0] as Array:
			var event_row: EventRow = event_entry as EventRow
			var member: String = str(event_row.trigger_params.get(param, "")).strip_edges()
			if member.is_empty():
				warnings.append("A %s trigger names no %s - the row was skipped." % [param, param])
				continue
			lines.append("\tif %s == %s.%s:" % [str(pass_entry[1]), enum_name, member])
			var body_start: int = lines.size()
			_emit_event_body([event_row], lines, source_map, 2, warnings)
			if not _has_statement(lines, body_start):
				lines.append("\t\tpass")
			wrote = true
	return wrote


## The two triggers that answer a change of mode. They share one handler, so they share one key.
const MODE_ENTERING_TRIGGER_ID: String = "OnEnteringMode"
const MODE_LEAVING_TRIGGER_ID: String = "OnLeavingMode"

## And the two that answer a change of one object's own state, for the same reason and in the same
## order: leaving before entering, always.
const STATE_ENTERING_TRIGGER_ID: String = "OnEnteringState"
const STATE_LEAVING_TRIGGER_ID: String = "OnLeavingState"


## The lifter's per-anchor gate for a lifecycle handler: exactly what the slot above would emit for
## these events, as text, with no side effects. The handler anchors only when this equals the
## original source lines byte-for-byte, so anchoring can never change a file.
## Both text emitters below clear the per-compile working state first, exactly as compile() does.
## Their two helpers are reached from _compile_external ONLY, where that state is always at its
## defaults - so leaving a previous BEHAVIOR compile's "host" standing would emit
## `host.velocity.y += …` for a line the file spells `velocity.y += …` (and a previous DEBUG
## compile's event-trace flag would staple a trace call into it), the byte gate would refuse the
## match, and every function in the opened file would fall back to a verbatim block. The gate has
## to emit what the compile of this sheet emits.
## `group_guards` is {EventRow: guard expression} - what a full compile fills from the group tree
## while flattening it. The anchored probe re-emits ONE handler with no groups around it, so a caller
## that took a group's guard off a row hands it back here; every other caller passes nothing and the
## emission is exactly what it always was.
## `group_slugs` is {EventRow: slug}, the same for the `# @group:<slug>` line a grouped row is written under.
## `tool_sheet` is the ONE thing about the whole sheet this probe cannot work out from the rows it is
## handed, and it changes what they emit: the undoable edits refuse on a sheet that runs in the game,
## so a probe that assumed a game sheet would emit a shorter body than the real compile and the
## caller's byte gate would refuse a handler that reproduces perfectly well. Defaulted to false so
## every existing caller reads exactly as it did.
static func emit_anchored_trigger_text(events: Array, group_guards: Dictionary = {}, tool_sheet: bool = false, group_slugs: Dictionary = {}) -> String:
	_compile_mutex.lock()
	_reset_per_compile_state()
	_tool_sheet_flag = tool_sheet
	# Only the lift of an opened .gd asks for this text, and that file keeps its rows that are off.
	_keeps_off_rows = true
	_comments_in_place = true
	_runtime_group_guards = group_guards
	_row_group_path = group_slugs
	var lines: PackedStringArray = PackedStringArray()
	var discarded_result: Dictionary = {"warnings": [], "errors": []}
	_emit_anchored_trigger_function(events, lines, [], discarded_result)
	_runtime_group_guards = {}
	_row_group_path = {}
	_compile_mutex.unlock()
	UnusedParams.finish(lines)
	load(FREED_GUARD_PATH).settle(lines)
	return "\n".join(lines)


## `keeps_off_rows` is the lift's: it reads a .gd before the sheet knows its file, and that file keeps
## the rows that are off. Any other caller is answered from the sheet itself.
static func emit_function_block_text(event_function: EventFunction, sheet: EventSheetResource, keeps_off_rows: bool = false) -> String:
	_compile_mutex.lock()
	_reset_per_compile_state()
	# The gate never emits breakpoints (which is why the reset above is handed nothing), but it does
	# have to know whether this is a tool sheet: the undoable edits refuse on a game sheet, and a probe
	# that guessed wrong would emit a shorter body than the real compile.
	_tool_sheet_flag = sheet != null and sheet.tool_mode
	# The function as its file holds it: a sheet that is its own .gd keeps the rows that are off.
	_keeps_off_rows = keeps_off_rows or (sheet != null and not sheet.external_source_path.is_empty())
	var lines: PackedStringArray = PackedStringArray()
	var discarded_result: Dictionary = {"warnings": [], "errors": []}
	_emit_function_block(event_function, sheet, lines, [], discarded_result)
	_compile_mutex.unlock()
	load(FREED_GUARD_PATH).settle(lines)
	return "\n".join(lines)


## Instance-backed addon ACEs: baked templates may call through a per-provider member
## (`__eventsheet_provider_<Class>.method(...)`). This pass scans the emitted lines for
## those members and declares each one ONCE as a plain owned instance of the addon class -
## a direct, typed call path with zero EventForge dependency in the output (the addon
## script ships with the game like any other class). Providers extending Node should
## prefer behaviors/autoloads; RefCounted providers are the intended shape.
## External-path counterpart of the main path's stateful-member emission: declares the
## members baked onto stateful conditions (Every X Seconds…) before the first function,
## skipping any already present verbatim (untouched files stay byte-identical).
## Insertions happen AFTER the source map was built, so every mapped range at or past the insertion
## point must shift down with the text or line→row lookups (the GDScript panel's click-to-select,
## error deep-links) land a few rows off - exactly the bug this fixes. A range that STRADDLES the
## insertion grows (its end shifts, its start doesn't).
static func _shift_source_map(source_map: Array, first_inserted_line: int, count: int) -> void:
	if count == 0:
		return
	for entry: Variant in source_map:
		if not (entry is Dictionary):
			continue
		if int((entry as Dictionary).get("start", 0)) >= first_inserted_line:
			(entry as Dictionary)["start"] = int((entry as Dictionary)["start"]) + count
		if int((entry as Dictionary).get("end", 0)) >= first_inserted_line:
			(entry as Dictionary)["end"] = int((entry as Dictionary)["end"]) + count


## The class members a path did not write itself: the stateful-condition declarations (Every X
## Seconds and friends), and the hoisted member of any Static local whose row is under an event on a
## path that emits rows in file order. Each is inserted before the first function, and only when the
## file does not already carry it - so an opened .gd, whose member lines are rows of their own,
## comes back untouched.
static func _insert_missing_member_declarations(lines: PackedStringArray, sheet: EventSheetResource, source_map: Array = []) -> void:
	var members: Array = []
	_collect_stateful_members(sheet.events, members)
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction:
			_collect_stateful_members(_function_body_rows(function_entry as EventFunction), members)
	for static_local: Variant in _collect_sheet_static_locals(sheet.events, sheet.functions):
		members.append(_emit_tree_variable_line(static_local as LocalVariable))
	# A member may span several lines, so its identity is its FIRST line (the state var) - a plain
	# `lines.has()` of the whole multi-line string never matches once it has been emitted one line per entry.
	var missing: Array = []
	for member_line: Variant in members:
		if not lines.has(str(member_line).split("\n")[0]):
			missing.append(str(member_line))
	if missing.is_empty():
		return
	var insert_index: int = -1
	for index in range(lines.size()):
		if lines[index].begins_with("func ") or lines[index].begins_with("## @ace"):
			insert_index = index
			break
	if insert_index < 0:
		insert_index = lines.size()
	# Flatten to ONE ENTRY PER LINE (see _order_stateful_members) and shift the source map by the REAL
	# emitted line count, not the number of member entries.
	var ordered: PackedStringArray = _order_stateful_members(missing)
	for offset in range(ordered.size()):
		lines.insert(insert_index + offset, ordered[offset])
	lines.insert(insert_index + ordered.size(), "")
	_shift_source_map(source_map, insert_index + 1, ordered.size() + 1)


## True for an edge-gate condition the compiler must evaluate LAST in the chain (Trigger Once style,
## descriptor `.evaluated_last()`): the flag baked at apply time wins; the registry lookup covers
## conditions the importer rebuilt from source, where apply-time baking never ran.
static func _condition_evaluates_last(condition: ACECondition) -> bool:
	if condition.evaluate_last:
		return true
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor(condition.provider_id, condition.ace_id)
	return descriptor != null and descriptor.evaluate_last


## Flattens stateful members to one line per entry (a member may carry a helper function beside its state
## var), the plain one-liner declarations first so no `var` ever trails a `func`.
static func _order_stateful_members(members: Array) -> PackedStringArray:
	var ordered: PackedStringArray = PackedStringArray()
	for member_text: Variant in members:
		if not str(member_text).contains("\n"):
			ordered.append(str(member_text))
	for member_text: Variant in members:
		if str(member_text).contains("\n"):
			for member_line: String in str(member_text).split("\n"):
				ordered.append(member_line)
	return ordered


static func _insert_provider_member_declarations(lines: PackedStringArray, result: Dictionary) -> void:
	# A real use-site is always a MEMBER ACCESS - every emitter of this convention writes
	# `__eventsheet_provider_<Class>.<member>` (the Project Doctor's matching check already
	# requires the dot). Requiring it here too stops prose from being read as code: an opened
	# .gd whose COMMENTS merely discuss the convention was having provider declarations
	# injected into it on save, which silently rewrote a hand-written file - the one thing the
	# lossless rule forbids. Comment lines are skipped for the same reason.
	var member_regex: RegEx = RegEx.new()
	if member_regex.compile("__eventsheet_provider_([A-Za-z_][A-Za-z0-9_]*)(?=\\.)") != OK:
		return
	# A member the file already declares needs no injection. On the external (opened-file) path the
	# declaration rides verbatim in the source's own rows, so injecting it again would duplicate the
	# line and rewrite a hand-written file on save - an untouched round-trip must never change a byte.
	var declaration_regex: RegEx = RegEx.new()
	if declaration_regex.compile("^\\s*var\\s+(__eventsheet_provider_[A-Za-z_][A-Za-z0-9_]*)\\b") != OK:
		return
	var providers: Dictionary = {}  # member name -> class name, deduped
	var declared: Dictionary = {}  # member name -> true, already present in the emitted lines
	for line: String in lines:
		if line.strip_edges().begins_with("#"):
			continue
		var declaration_match: RegExMatch = declaration_regex.search(line)
		if declaration_match != null:
			declared[declaration_match.get_string(1)] = true
		# String literals are prose, not use-sites: a hand-written file whose STRINGS merely quote the
		# convention (a harness pinning "__eventsheet_provider_X.y()") was having a declaration
		# injected into it on save - the same silent rewrite the comment skip above prevents.
		for regex_match: RegExMatch in member_regex.search_all(_without_string_literals(line)):
			providers[regex_match.get_string(0)] = regex_match.get_string(1)
	for declared_name: Variant in declared:
		providers.erase(declared_name)
	if providers.is_empty():
		return
	# Members are declared right before the first function (GDScript allows members
	# anywhere at class level; this placement keeps the generated file readable).
	var insert_index: int = -1
	for index in range(lines.size()):
		if lines[index].begins_with("func ") or lines[index].begins_with("## @ace"):
			insert_index = index
			break
	if insert_index < 0:
		return
	if insert_index > 0 and lines[insert_index - 1].is_empty():
		insert_index -= 1
	var member_names: Array = providers.keys()
	member_names.sort()
	var declarations: PackedStringArray = PackedStringArray()
	declarations.append("")
	declarations.append("# Owned addon-provider instances (instance-backed ACEs).")
	for member_name: Variant in member_names:
		var provider_class: String = str(providers[member_name])
		declarations.append("var %s := %s.new()" % [str(member_name), provider_class])
	for offset in range(declarations.size()):
		lines.insert(insert_index + offset, declarations[offset])
	_shift_source_map(result.get("source_map", []), insert_index + 1, declarations.size())


## `line` with every quoted string literal's content blanked out, so a scan for code constructs never
## reads text inside a string as code. Handles both quote styles and backslash escapes; the interior
## lines of a triple-quoted literal are out of scope for a per-line scan (the declared-member dedup
## in the provider pass backstops that shape).
static func _without_string_literals(line: String) -> String:
	if not line.contains("\"") and not line.contains("'"):
		return line
	# The kept runs are sliced out and joined: adding one character at a time to a string copies it each
	# time, which on one long line of data took seconds.
	var kept: PackedStringArray = PackedStringArray()
	var open_quote: String = ""
	var from: int = 0
	var index: int = 0
	while index < line.length():
		var character: String = line[index]
		if open_quote.is_empty():
			if character == "\"" or character == "'":
				kept.append(line.substr(from, index + 1 - from))
				open_quote = character
		elif character == "\\":
			index += 1
		elif character == open_quote:
			open_quote = ""
			from = index
		index += 1
	if open_quote.is_empty():
		kept.append(line.substr(from))
	return "".join(kept)


## Recursively merges included sheets (see EventSheetResource.includes): variables and
## functions skip name collisions with a warning (root wins), rows append in include
## order. Compile-time only - included rows never enter the editing model.
## Composition policy: ProjectSettings gates under
## "eventsheets/addons/*". THE INVARIANT: policy never changes emitted bytes - it only
## decides allowed (error), flagged (warning) or clean. Defaults are permissive so jams
## never meet the policy system.
static func _addon_policy(key: String, default_value: Variant) -> Variant:
	var setting_name: String = "eventsheets/addons/%s" % key
	if ProjectSettings.has_setting(setting_name):
		return ProjectSettings.get_setting(setting_name)
	return default_value


static func _merge_includes(sheet: EventSheetResource, all_events: Array, all_functions: Array, merged_variables: Dictionary, visited: Dictionary, warnings: Array, errors: Array = [], depth: int = 1) -> void:
	var composition_mode: String = str(_addon_policy("composition_mode", "allowed"))
	var max_depth: int = int(_addon_policy("max_include_depth", 2))
	var collision_policy: String = str(_addon_policy("collision_policy", "warn"))
	var include_sources: String = str(_addon_policy("include_sources", "anywhere"))
	var deprecated_blocks: String = str(_addon_policy("deprecated_tag_blocks", "warn"))
	for include_entry: Variant in sheet.includes:
		var include_path: String = str(include_entry).strip_edges()
		if include_path.is_empty():
			continue
		if composition_mode == "off" and sheet.behavior_mode:
			var sheet_label: String = sheet.resource_path.get_file() if not sheet.resource_path.is_empty() else (sheet.custom_class_name if not sheet.custom_class_name.is_empty() else "this sheet")
			errors.append("Policy: addon composition is off (eventsheets/addons/composition_mode) - %s can't include %s." % [sheet_label, include_path.get_file()])
			continue
		if depth > max_depth:
			var depth_message: String = "Include chain deeper than policy max (%d): %s. Deep chains are where addon ecosystems rot - consider flattening." % [max_depth, include_path.get_file()]
			if str(_addon_policy("depth_overflow", "warn")) == "error":
				errors.append(depth_message)
				continue
			warnings.append(depth_message)
		if visited.has(include_path):
			warnings.append("Include skipped (cycle or duplicate): %s" % include_path)
			continue
		visited[include_path] = true
		if not ResourceLoader.exists(include_path):
			warnings.append("Include not found: %s" % include_path)
			continue
		var included: EventSheetResource = load(include_path) as EventSheetResource
		if included == null:
			warnings.append("Include is not an EventSheetResource: %s" % include_path)
			continue
		if include_sources.begins_with("tagged:"):
			var required_tag: String = include_sources.trim_prefix("tagged:").strip_edges()
			if not included.addon_tags.has(required_tag):
				errors.append("Policy: includes must be tagged \"%s\" (eventsheets/addons/include_sources) - %s isn't." % [required_tag, include_path.get_file()])
				continue
		if included.addon_tags.has("deprecated") and deprecated_blocks != "off":
			var deprecated_message: String = "Include %s is tagged deprecated." % include_path.get_file()
			if deprecated_blocks == "error":
				errors.append(deprecated_message)
				continue
			warnings.append(deprecated_message)
		for variable_name: Variant in included.variables.keys():
			if merged_variables.has(variable_name):
				if collision_policy == "error":
					errors.append("Include %s: variable \"%s\" already defined (collision_policy = error)." % [include_path.get_file(), variable_name])
				elif collision_policy != "silent":
					warnings.append("Include %s: variable \"%s\" already defined - root wins." % [include_path.get_file(), variable_name])
			else:
				merged_variables[variable_name] = included.variables[variable_name]
		var existing_function_names: Dictionary = {}
		for existing: Variant in all_functions:
			if existing is EventFunction:
				existing_function_names[(existing as EventFunction).function_name] = true
		for function_resource: Variant in included.functions:
			if function_resource is EventFunction and existing_function_names.has((function_resource as EventFunction).function_name):
				if collision_policy == "error":
					errors.append("Include %s: function \"%s\" already defined (collision_policy = error)." % [include_path.get_file(), (function_resource as EventFunction).function_name])
					continue
				warnings.append("Include %s: function \"%s\" already defined - root wins." % [include_path.get_file(), (function_resource as EventFunction).function_name])
			else:
				all_functions.append(function_resource)
		all_events.append_array(included.events)
		_merge_includes(included, all_events, all_functions, merged_variables, visited, warnings, errors, depth + 1)


## Counts the EventRows nested anywhere under a row list (recursing groups) - drives the
## "N rows omitted" figure in the disabled-group breadcrumb.
static func _count_event_rows(rows: Array) -> int:
	var total: int = 0
	for row: Variant in rows:
		if row is EventRow:
			total += 1
		elif row is EventGroup:
			var inner: EventGroup = row as EventGroup
			total += _count_event_rows(inner.child_rows())
	return total


## A group name sanitized to a legal GDScript identifier fragment: lowercase snake-case,
## non-alphanumerics collapsed to a single underscore, trimmed, "group" when nothing remains.
## Used for BOTH the runtime-toggle guard member and (via _group_slug) the round-trip markers.
## Public: the editor's group picker writes the very token Set/Is Group Active address here.
## No collision suffix here ON PURPOSE: Set/Is Group Active address guards BY NAME
## ("__group_" + name + "_active"), so same-named toggleable groups deliberately share one
## guard - a suffix would make the second group unaddressable from those ACEs.
static func guard_token(group_name: String) -> String:
	var token: String = group_name.strip_edges().to_snake_case()
	var sanitizer: RegEx = RegEx.new()
	sanitizer.compile("[^a-z0-9]+")
	token = sanitizer.sub(token, "_", true)
	while token.begins_with("_"):
		token = token.substr(1)
	while token.ends_with("_"):
		token = token.substr(0, token.length() - 1)
	if token.is_empty():
		token = "group"
	return token


## A deterministic, GDScript-safe slug for a group name - NOT the random group_uid (which would make
## the emitted markers churn on every save). Lowercase, snake-cased, non-alphanumerics collapsed to a
## single underscore, with a numeric suffix on collision so two same-named groups stay distinct.
## `used` accumulates the slugs already handed out this compile.
static func _group_slug(group_name: String, used: Dictionary) -> String:
	var slug: String = guard_token(group_name)
	var candidate: String = slug
	var suffix: int = 2
	while used.has(candidate):
		candidate = "%s_%d" % [slug, suffix]
		suffix += 1
	used[candidate] = true
	return candidate


## Walks the event tree assigning every EventGroup a deterministic slug (filling `slugs`) and
## appending an ordered {slug, parent, group} record to `decls` (parents before children, so the
## importer can rebuild nesting). Recurses into group bodies, mirroring _flatten_trigger_rows' walk.
## A compile hands it the per-compile `_group_slugs`; group_declaration_lines hands it a throwaway
## dictionary, so asking what a group's line says never disturbs a compile in flight.
static func _collect_groups(rows: Array, decls: Array, used: Dictionary, slugs: Dictionary,
		parent_slug: String = "") -> void:
	for row: Variant in rows:
		if row is EventGroup:
			var group: EventGroup = row as EventGroup
			var group_name: String = group.group_name if not group.group_name.is_empty() else group.name
			var slug: String = _group_slug(group_name, used)
			slugs[group] = slug
			decls.append({"slug": slug, "parent": parent_slug, "group": group})
			_collect_groups(group.child_rows(), decls, used, slugs, slug)


## The `## @ace_group(...)` declaration line this compiler writes for every group in `rows`, keyed by
## the EventGroup itself: {EventGroup: String}. PURE - it slugs the tree exactly the way a compile
## does and writes through the same emitter, so a head echoing its group's line can never drift from
## the file, and nothing a compile in flight holds is touched.
static func group_declaration_lines(rows: Array) -> Dictionary:
	var decls: Array = []
	_collect_groups(rows, decls, {}, {})
	var lines: PackedStringArray = PackedStringArray()
	_emit_group_declarations(lines, decls)
	var by_group: Dictionary = {}
	for index: int in range(mini(decls.size(), lines.size())):
		by_group[(decls[index] as Dictionary)["group"]] = lines[index]
	return by_group


## True when free text can be written inside a double-quoted annotation field without breaking it.
static func _group_text_is_safe(text: String) -> bool:
	return not text.contains("\"") and not text.contains("\n")


## Emits the class-scope `## @ace_group(...)` declaration block (one line per group, parents first).
## Only non-default fields are written, and any free-text field with a quote or newline is dropped so
## the single-line annotation always parses - the round-trip degrades gracefully (the group still
## reconstructs from its slug) rather than emitting a line the importer can't read back.
static func _emit_group_declarations(lines: PackedStringArray, decls: Array) -> void:
	for decl: Dictionary in decls:
		var group: EventGroup = decl["group"] as EventGroup
		var group_name: String = group.group_name if not group.group_name.is_empty() else group.name
		var parts: PackedStringArray = PackedStringArray()
		parts.append("uid=\"%s\"" % str(decl["slug"]))
		parts.append("name=\"%s\"" % (group_name if _group_text_is_safe(group_name) else ""))
		if not str(decl["parent"]).is_empty():
			parts.append("parent=\"%s\"" % str(decl["parent"]))
		var description: String = group.description.strip_edges()
		if not description.is_empty() and _group_text_is_safe(description):
			parts.append("description=\"%s\"" % description)
		var color: String = group.header_color()
		if not color.is_empty() and _group_text_is_safe(color):
			parts.append("color=\"%s\"" % color)
		if group.collapsed:
			parts.append("collapsed=true")
		if group.runtime_toggleable:
			parts.append("toggleable=true")
		# Off at start: this is the one place a .gd sheet keeps the "off" half. Switchable, the group
		# is in the game behind a flag that starts false; not switchable, its rows sit behind a
		# constant false guard. A group that is on writes exactly the header it always wrote, and so
		# does a .tres sheet's companion, which leaves an off group that cannot be switched out.
		if not group.enabled and (group.runtime_toggleable or _keeps_off_rows):
			parts.append("enabled=false")
		# Who runs it, written only when the answer is not "everybody". A single-player sheet
		# therefore emits exactly the header it always emitted.
		if not EventGroup.runs_on_guard(group.runs_on).is_empty():
			parts.append("runs_on=\"%s\"" % group.runs_on.strip_edges())
		# And which MODE of the game it runs in, written only when the group named one. A sheet with
		# no modes therefore emits exactly the header it always emitted.
		if not group.runs_in.strip_edges().is_empty():
			parts.append("runs_in=\"%s\"" % group.runs_in.strip_edges())
		lines.append("## @ace_group(%s)" % ", ".join(parts))


## The guards a row inherits from its groups, joined as one and-chain in the order they gate:
## the runtime switch, then who runs it, then which mode the game is in. Any of them may be empty,
## and all empty means no guard at all.
static func _joined_group_guard(runtime_guard: String, runs_on_guard: String,
		runs_in_guard: String = "") -> String:
	var terms: PackedStringArray = PackedStringArray()
	for guard: String in [runtime_guard, runs_on_guard, runs_in_guard]:
		if not guard.strip_edges().is_empty():
			terms.append(guard)
	return " and ".join(terms)


## Flattens trigger-bearing rows for emission: EventRows kept, ENABLED groups recursed (a disabled
## group is dropped but leaves a breadcrumb comment - group-disable semantics), and comment rows
## carried by the event below them (_row_comments_outer / _inner). `comments_waiting` holds the comment
## rows not yet carried, each as [row, slug of the group it sits in], and is shared with the nested
## calls, so a comment above a group rides on the group's first event.
static func _flatten_trigger_rows(rows: Array, into_events: Array, deferred_comment_lines: PackedStringArray, runtime_guard: String = "", group_slug: String = "", runs_on_guard: String = "", runs_in_guard: String = "", comments_waiting: Array = []) -> void:
	# Inside a group, a region fence rides on its neighbouring event: an opener on the next one, a
	# closer on the one before. Fences at the top level keep their own class-level slot.
	var first_here: int = into_events.size()
	var openers_waiting: Array = []
	for row: Variant in rows:
		if _body_region_rows.has(row):
			continue
		# An event an anchored handler writes in place is not written again here; while a handler collects
		# its own events (`_flatten_only`), only the uids it names are taken.
		if row is EventRow:
			if not _flatten_only.is_empty():
				if not _flatten_only.has((row as EventRow).event_uid):
					continue
			elif _anchored_uids.has((row as EventRow).event_uid):
				continue
		if not group_slug.is_empty() and EventSheetRegionFacts.is_fence(row):
			if EventSheetRegionFacts.is_closing_fence(row) and into_events.size() > first_here:
				_ride_fence(_row_fences_after, into_events.back(), row)
			else:
				openers_waiting.append(row)
			continue
		if row is EventRow and not openers_waiting.is_empty():
			for opener: Variant in openers_waiting:
				_ride_fence(_row_fences_before, row, opener)
			openers_waiting.clear()
		if row is CommentRow and not _comments_in_place:
			for legacy_line: String in _comment_text_lines(row as CommentRow):
				deferred_comment_lines.append("# %s" % legacy_line)
			continue
		if row is CommentRow:
			comments_waiting.append([row, group_slug])
			continue
		if row is EventRow and not comments_waiting.is_empty() and _carries_comments(row as EventRow):
			for waiting: Variant in comments_waiting:
				var own_group: bool = not group_slug.is_empty() and str((waiting as Array)[1]) == group_slug
				_ride_fence(_row_comments_inner if own_group else _row_comments_outer, row, (waiting as Array)[0])
			comments_waiting.clear()
		if row is EventRow:
			# The three group guards a row can inherit, as the one and-chain the emitter wraps its
			# conditions in: the runtime switch first (a group that is off runs nothing at all), then
			# who runs it, then which mode the game has to be in. Any one alone is the whole guard;
			# none of them leaves the row exactly as it was.
			var guards: String = _joined_group_guard(runtime_guard, runs_on_guard, runs_in_guard)
			if not guards.is_empty():
				_runtime_group_guards[row] = guards
			# Tag the row with its group's slug so _emit_event_body can emit a `# @group:` marker before
			# it - the breadcrumb the importer reconstructs the EventGroup from.
			if not group_slug.is_empty():
				_row_group_path[row] = group_slug
			into_events.append(row)
		elif row is EventGroup:
			var group: EventGroup = row as EventGroup
			# A group that is off at start but can be switched at runtime stays in the game behind
			# its flag, which starts false - leaving it out would leave Set group active nothing to
			# turn on. Only a group that is off AND cannot be switched is left out.
			# In a sheet that IS its .gd, an off group that cannot be switched keeps its rows too,
			# behind a constant false guard that also holds every group inside it: the file is the
			# only copy of those rows, and leaving them out lost them on save.
			var held_off: bool = runtime_guard == OFF_GROUP_GUARD or (_keeps_off_rows and not group.enabled and not group.runtime_toggleable)
			if group.enabled or group.runtime_toggleable or held_off:
				# Runtime-toggleable groups guard their events (nested groups inherit the
				# INNERMOST toggleable guard - toggling the inner group wins, event-sheet-style).
				var child_guard: String = runtime_guard
				if held_off:
					child_guard = OFF_GROUP_GUARD
				elif group.runtime_toggleable:
					# guard_token, not raw to_snake_case: "Wave 1!" used to emit
					# `__group_wave_1!_active` - a parse error in the generated script.
					child_guard = "__group_%s_active" % guard_token(group.group_name)
					var already_known: bool = false
					for member_pair: Array in _runtime_group_members:
						if str(member_pair[0]) == child_guard:
							already_known = true
					if not already_known:
						_runtime_group_members.append([child_guard, group.enabled])
				# Who runs it inherits exactly as the switch does, and the INNERMOST answer wins:
				# an owner group inside a host group is the owner's, because that is the one the
				# reader put closest to the rows.
				var child_runs_on: String = EventGroup.runs_on_guard(group.runs_on)
				if child_runs_on.is_empty():
					child_runs_on = runs_on_guard
				# Which mode inherits the same way and for the same reason: the innermost answer is
				# the one the reader put closest to the rows.
				var child_runs_in: String = EventGroup.runs_in_guard(group.runs_in)
				if child_runs_in.is_empty():
					child_runs_in = runs_in_guard
				_flatten_trigger_rows(group.child_rows(), into_events, deferred_comment_lines, child_guard, _group_slugs.get(group, ""), child_runs_on, child_runs_in, comments_waiting)
			else:
				# Don't silently drop a disabled group: leave a breadcrumb so the omission is visible
				# in the generated code. Disabling a group intentionally excludes its events (the
				# editor's "Set Group Active" toggle), but vanishing them with no trace is a footgun.
				var omitted: int = _count_event_rows(group.child_rows())
				if omitted > 0:
					var disabled_label: String = (group.group_name if not group.group_name.is_empty() else group.name).strip_edges()
					if disabled_label.is_empty():
						disabled_label = "group"
					deferred_comment_lines.append("# (disabled group \"%s\" — %d row%s omitted)" % [disabled_label, omitted, "" if omitted == 1 else "s"])
	# Fences with no event after them (a region closing a group's last rows, or an empty one) ride on
	# the last event the group wrote. A group that wrote no event has nowhere to put them.
	if not openers_waiting.is_empty() and into_events.size() > first_here:
		for leftover: Variant in openers_waiting:
			_ride_fence(_row_fences_after, into_events.back(), leftover)


## Adds a fence row to the list a neighbouring event carries (see _row_fences_before / _after).
static func _ride_fence(table: Dictionary, event: Variant, fence: Variant) -> void:
	if not (event is EventRow):
		return
	if not table.has(event):
		table[event] = []
	(table[event] as Array).append(fence)


## Writes the fences an event carries and the comments between them, in the order the sheet has them.
static func _emit_riding_rows(rows: Array, indent: String, lines: PackedStringArray, source_map: Array) -> void:
	for row: Variant in rows:
		if row is CommentRow:
			_emit_riding_comments([row], indent, lines, source_map)
		else:
			_emit_riding_fences([row], indent, lines, source_map)


## Writes the fences an event carries, each at the event's indent and mapped to its own row.
static func _emit_riding_fences(fences: Array, indent: String, lines: PackedStringArray, source_map: Array) -> void:
	var kind: EventSheetBlockKind = EventSheetBlockRegistry.get_kind(EventSheetRegionFacts.KIND_ID)
	if kind == null:
		return
	for fence: Variant in fences:
		var fence_start: int = lines.size() + 1
		for fence_line: String in kind.emit(fence as CustomBlockRow):
			lines.append(indent + fence_line)
		source_map.append({"uid": str((fence as CustomBlockRow).get_instance_id()), "start": fence_start, "end": lines.size(), "kind": "custom_block"})


## Signal names declared in class-level GDScript blocks, so self-connections to
## block-declared signals validate at compile time.
static func _scan_declared_signals(raw_blocks: Array) -> Array:
	var declared: Array = []
	var regex: RegEx = RegEx.new()
	regex.compile("(?m)^\\s*signal\\s+([A-Za-z_][A-Za-z0-9_]*)")
	for entry: Variant in raw_blocks:
		if not (entry is RawCodeRow):
			continue
		for regex_match in regex.search_all((entry as RawCodeRow).code):
			declared.append(regex_match.get_string(1))
	return declared


## Groups event rows by trigger and emits one handler function per trigger (the standard
## trigger sections), plus the `_ready` connections signal-backed triggers need. Shared by
## the main compile path and the external (GDScript-backed sheet) path.
## connect_context: {self_class: String, declared_signals: Array} - self-connections are
## validated against these at compile time (emitting a connect to a missing signal would
## make the whole generated script fail to parse).
## The connection lines at the top of `_ready`, written into `lines`. One entry is either a finished
## line (an authored connect, or the exact one a lifted handler was wired with) or the events of a
## connect LAMBDA, whose body is emitted between the two halves of its kept spelling. Shared by the
## synthesized `_ready` and the one an OnReady event already owns, so the two cannot drift.
static func _emit_ready_connections(ready_connections: Array, lines: PackedStringArray,
		source_map: Array, result: Dictionary) -> void:
	for connection: Variant in ready_connections:
		if not (connection is Array):
			lines.append(str(connection))
			continue
		var lambda_events: Array = connection as Array
		_emit_lambda_connect(lambda_events, (lambda_events[0] as EventRow).get_meta(LAMBDA_CONNECT_META, {}),
			lines, source_map, result["warnings"])


## One connect lambda written out: `body_events` emitted one level under the kept spelling's open line
## and put between its two halves.
static func _emit_lambda_connect(body_events: Array, spelling: Dictionary, lines: PackedStringArray,
		source_map: Array, warnings: Array, kept_around: PackedStringArray = PackedStringArray()) -> void:
	var body: PackedStringArray = PackedStringArray()
	var body_map: Array = []
	var open: String = str(spelling.get("open", "\t"))
	var depth: int = open.length() - open.lstrip("\t").length()
	# A body of its own: the names the lines around it declare are taken, the lines themselves are not here.
	var kept: GDScript = load(KEPT_VARIABLES_PATH)
	var around: PackedStringArray = kept_around
	if kept.any_kept(body_events):
		around = around + kept.names_above(lines + PackedStringArray(["\t".repeat(depth)]), lines.size()) + kept.declared(open.strip_edges(), true)
	_emit_event_body(body_events, body, body_map, depth + 1, warnings, "", "", null, around)
	var written: PackedStringArray = EventForgeConnectLambdaLift.emitted_lines(spelling, body)
	var start_index: int = lines.size()
	lines.append_array(written)
	# The body's own line numbers are relative to `body`; shift them onto the lines just written
	# (past the opening half), or onto the one line an inline statement collapsed into.
	for entry: Variant in body_map:
		var mapped: Dictionary = entry as Dictionary
		if written.size() == 1:
			mapped["start"] = start_index + 1
			mapped["end"] = start_index + 1
		else:
			mapped["start"] = int(mapped.get("start", 1)) + start_index + 1
			mapped["end"] = int(mapped.get("end", 1)) + start_index + 1
		source_map.append(mapped)


## A connect lambda read where it sits, written back there: the kept spelling re-indented to this
## depth, and the event's own actions and sub-events as the body - so the row can be dragged to
## another depth and still write a connect that parses.
## The row is an ordinary event on the canvas, so whatever the reader adds to it is written too: its
## conditions, picks, node target and locals guard the body INSIDE the lambda, exactly as a trigger's
## conditions guard its handler. Only an else has no place there (the connect is a statement, not a
## branch), and that one is named in the warnings instead of vanishing.
static func _emit_lambda_in_place(event_row: EventRow, depth: int, lines: PackedStringArray,
		source_map: Array, warnings: Array, kept_around: PackedStringArray = PackedStringArray()) -> void:
	var spelling: Dictionary = (event_row.get_meta(LAMBDA_IN_PLACE_META, {}) as Dictionary).duplicate()
	spelling["open"] = "\t".repeat(depth) + str(spelling.get("open", "")).lstrip("\t")
	if not bool(spelling.get("inline", false)) and not bool(spelling.get("glued", false)):
		spelling["close"] = "\t".repeat(depth) + ")"
	if event_row.else_mode != EventRow.ElseMode.NONE:
		warnings.append("A signal connected where it sits cannot be an else - the else was not written.")
	var body_row: EventRow = EventRow.new()
	body_row.event_uid = event_row.event_uid
	body_row.conditions = event_row.conditions
	body_row.condition_mode = event_row.condition_mode
	body_row.pick_filters = event_row.pick_filters
	body_row.with_node_target = event_row.with_node_target
	body_row.local_variables = event_row.local_variables
	body_row.actions = event_row.actions
	body_row.sub_events = event_row.sub_events
	_emit_lambda_connect([body_row], spelling, lines, source_map, warnings, kept_around)


## The names of the functions the sheet writes twice: a function row and the handler of a trigger row
## (or of a row with no trigger, which is the every-frame one) that both come out as `func <name>(`.
## A function still held as GDScript counts as one written.
## Godot does not load a script that declares one name twice, so the editor refuses an edit that makes
## one. Asked by the editor between edits, never from inside a compile: asked there it held the editor
## on a large project. Reads the rows only: nothing is emitted, nothing on a row changes.
static func handler_name_clashes(sheet: EventSheetResource) -> PackedStringArray:
	var clashes: PackedStringArray = PackedStringArray()
	if sheet == null:
		return clashes
	var function_names: Dictionary = {}
	# The functions of an opened file's own code that a new event is written into, not written beside.
	var joinable: Dictionary = {}
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction and (function_entry as EventFunction).enabled:
			var written: String = (function_entry as EventFunction).function_name.strip_edges()
			if not written.is_empty():
				function_names[written] = true
	# Functions written as code in a top-level block: their `func` line starts at the margin.
	var blocks: Array = [sheet.events]
	while not blocks.is_empty():
		var block_rows: Array = blocks.pop_back()
		var top_level: bool = is_same(block_rows, sheet.events) and not sheet.external_source_path.is_empty()
		for row: Variant in block_rows:
			if row is EventGroup and (row as EventGroup).enabled:
				blocks.append((row as EventGroup).child_rows())
			if not (row is RawCodeRow) or not (row as RawCodeRow).enabled:
				continue
			for line: String in (row as RawCodeRow).code.split("\n"):
				var from: int = 7 if line.begins_with("static ") else 0
				if line.substr(from).begins_with("func ") and line.contains("("):
					var code_name: String = line.substr(from + 5, line.find("(") - from - 5).strip_edges()
					if top_level and from == 0 and code_name != "_notification" and not function_names.has(code_name) \
							and line.get_slice("#", 0).strip_edges().ends_with(":"):
						joinable[code_name] = true
					else:
						joinable.erase(code_name)
					function_names[code_name] = true
	if function_names.is_empty():
		return clashes
	var seen_keys: Dictionary = {}
	var pending: Array = [sheet.events]
	while not pending.is_empty():
		var rows: Array = pending.pop_back()
		for row: Variant in rows:
			if row is EventGroup:
				if (row as EventGroup).enabled:
					pending.append((row as EventGroup).child_rows())
				continue
			if not (row is EventRow):
				continue
			var event_row: EventRow = row as EventRow
			if not event_row.enabled or event_row.has_meta(LAMBDA_CONNECT_META):
				continue
			var key: String = EventSheetTriggerResolver.get_trigger_key(event_row)
			if seen_keys.has(key):
				continue
			seen_keys[key] = true
			var signature: Dictionary = EventSheetTriggerResolver.resolve_trigger(event_row)
			var handler: String = str(signature.get("function_name", ""))
			if function_names.has(handler) and not clashes.has(handler) \
					and not (joinable.has(handler) and _is_plain_statements(event_row, signature)):
				clashes.append(handler)
	return clashes


## True for an event that is only its own lines: no filter or retirement guard first, and no `match` or
## mode test its handler is built around. Only such an event can be added to the end of a written function.
static func _is_plain_statements(event_row: EventRow, signature: Dictionary) -> bool:
	return EventSheetTriggerResolver.menu_item_id_of(event_row).is_empty() \
			and EventSheetTriggerResolver.notification_constant_for(event_row.trigger_id).is_empty() \
			and not event_row.trigger_id in [MODE_LEAVING_TRIGGER_ID, MODE_ENTERING_TRIGGER_ID,
				STATE_LEAVING_TRIGGER_ID, STATE_ENTERING_TRIGGER_ID] \
			and CollisionFilters.guard_lines(event_row, str(signature.get("args", ""))).is_empty() \
			and EventSheetTriggerResolver.retire_guard_lines(event_row,
				EventSheetTriggerResolver.effective_trigger_id(event_row), str(signature.get("source_path", ""))).is_empty()


static func _emit_grouped_trigger_functions(event_rows: Array, lines: PackedStringArray, source_map: Array, result: Dictionary, connect_context: Dictionary = {}, deferred_comment_lines: PackedStringArray = PackedStringArray()) -> void:
	var flattened: Array = []
	var comments_waiting: Array = []
	_flatten_trigger_rows(event_rows, flattened, deferred_comment_lines, "", "", "", "", comments_waiting)
	# A comment with no event below it has nothing to sit over: it closes the file, one entry a row.
	for waiting: Variant in comments_waiting:
		var closing_lines: PackedStringArray = _comment_written_lines((waiting as Array)[0] as CommentRow)
		if not closing_lines.is_empty():
			deferred_comment_lines.append("\n".join(closing_lines))
	var grouped: Dictionary = {}
	var trigger_order: PackedStringArray = PackedStringArray()
	for entry: Variant in flattened:
		if not (entry is EventRow):
			continue
		var event_row: EventRow = entry as EventRow
		# A blank trigger is not "no event": it is the every-tick event (EventSheetTriggerResolver reads it
		# that way), so a blank top-level event groups into `_process` with the explicit ones.
		# An event that is off stays in a sheet that is its own .gd (see _keeps_off_rows).
		if not event_row.enabled and not _keeps_off_rows:
			continue
		var key: String = EventSheetTriggerResolver.get_trigger_key(event_row)
		# An event lifted from a connect LAMBDA is its own wiring, body and all - two lambdas on the
		# same signal are two statements in `_ready` and must never be folded into one handler. Its
		# own token in the key is what keeps them apart.
		if event_row.has_meta(LAMBDA_CONNECT_ID_META):
			key = "%s#%s" % [key, str(event_row.get_meta(LAMBDA_CONNECT_ID_META))]
		if not grouped.has(key):
			grouped[key] = []
			trigger_order.append(key)
		(grouped[key] as Array).append(event_row)

	# Resolve all signatures first so signal-backed triggers' `_ready` connections are
	# known up front (handlers used to be generated but never connected - they only fired
	# when the user wired the signal manually in the scene).
	var signatures: Dictionary = {}
	var function_names_taken: Dictionary = {}
	var ready_connections: Array = []
	# Handlers a written connect line keeps to itself (once, bound, deferred). A new event may not take the name.
	var kept_names: Dictionary = {}
	for key: String in trigger_order:
		if key.ends_with("::kept"):
			kept_names[str(grouped[key][0].get_meta("__source_trigger_header", "")).get_slice("(", 0).trim_prefix("func ")] = true
	for key: String in trigger_order:
		var events: Array = grouped.get(key, [])
		if events.is_empty():
			continue
		var signature: Dictionary = EventSheetTriggerResolver.resolve_trigger(events[0])
		# Two paths whose plain names meet (`A/B` and `A_B`) would be two functions of one name, which does
		# not parse: the later one gets back the short number it would have had, so only it is named differently.
		if (events[0] as EventRow).readable_handler_name and function_names_taken.has(str(signature.get("function_name", ""))):
			signature = EventSheetTriggerResolver.resolve_trigger(events[0], true)
		if not key.ends_with("::kept") and kept_names.has(signature["function_name"]):
			signature["function_name"] += "_2"
		function_names_taken[str(signature.get("function_name", ""))] = true
		signatures[key] = signature
		# A lambda-wired event IS its connect line: the wiring and the handler are one statement, so
		# the whole group goes into `_ready` and no separate handler function is written for it.
		if (events[0] as EventRow).has_meta(LAMBDA_CONNECT_META):
			ready_connections.append(events)
			continue
		var signal_name: String = str(signature.get("signal_name", ""))
		var function_name: String = str(signature.get("function_name", ""))
		if signal_name.is_empty() or function_name.is_empty():
			continue
		var wiring: GDScript = load(SCENE_WIRING_PATH)
		var spoken: EventRow = wiring.speaker(events)
		# A LIFTED handler carries the connect line that actually wired it in the source. Re-emit that
		# verbatim: the canonical `get_node("X").sig.connect(fn)` spelling would rewrite a hand-written
		# `$X.sig.connect(fn)` and fail the byte-verify, reverting the whole file to code blocks. Only
		# ever set at lift time, so every authored sheet still gets the generated line below.
		var lifted_connect: String = str(spoken.get_meta("__source_connect_line", ""))
		if not lifted_connect.is_empty():
			ready_connections.append(lifted_connect)
			continue
		# A handler the project wired in its SCENE FILE. The .tscn owns that connection; the script
		# never held one, so emitting the canonical line here would add a second connection at runtime
		# and put a line into a file that must come back byte-identical. Only ever set at lift time.
		if bool(spoken.get_meta("__scene_connected", false)):
			continue
		var source_path: String = str(signature.get("source_path", ""))
		# A connection the user made in the scene for this same handler: connecting it here too would
		# connect it twice.
		var header_name: String = str(spoken.get_meta("__source_trigger_header", "")).get_slice("(", 0).trim_prefix("func ")
		if wiring.scene_connects(str(connect_context.get("script_path", "")), signal_name, source_path,
				function_name if header_name.is_empty() else header_name):
			continue
		if source_path.is_empty():
			# Self-connection: the signal must exist on the script's base class or be
			# declared in a class-level GDScript block, or the generated script would not
			# parse. Skipped connections keep the old behavior (wire it in the scene).
			var self_class: String = str(connect_context.get("self_class", "Node"))
			var declared_signals: Array = connect_context.get("declared_signals", [])
			if not ClassDB.class_has_signal(self_class, signal_name) and not declared_signals.has(signal_name):
				(result["warnings"] as Array[String]).append(
					"Trigger %s: %s has no signal \"%s\" - connection skipped (connect it in the scene or declare the signal in a script block)." % [key, self_class, signal_name]
				)
				continue
		var source_prefix: String = ""
		if source_path == "@tree":
			# Global SceneTree signals (process_frame / physics_frame) - post-tick triggers connect here.
			source_prefix = "get_tree()."
		elif source_path == "@editor_files":
			# The editor's file watcher (filesystem_changed) - On project files changed connects here.
			source_prefix = "EditorInterface.get_resource_filesystem()."
		elif source_path == "@editor_preferences":
			# The user's Editor Settings (settings_changed) - On preferences changed connects here.
			source_prefix = "EditorInterface.get_editor_settings()."
		elif source_path == "@window":
			# Root-window signals (close_requested) - the On Close Requested trigger connects here.
			source_prefix = "get_window()."
		elif source_path == EventSheetTriggerResolver.MULTIPLAYER_SOURCE:
			# The scene tree's own MultiplayerAPI (peer_connected, server_disconnected, …) - the
			# seven connection triggers connect here. `multiplayer` is a property of every node, which
			# is why the line needs no lookup at all and reads exactly as a hand-written one does.
			source_prefix = "multiplayer."
		elif source_path.begins_with(EventSheetTriggerResolver.MEMBER_SOURCE_PREFIX):
			# A menu is a variable of this script, not a node looked up by path: the line that
			# wires it is `sheet_popup.id_pressed.connect(...)`, which is what every hand-written
			# menu already says.
			source_prefix = "%s." % source_path.trim_prefix(EventSheetTriggerResolver.MEMBER_SOURCE_PREFIX)
		elif source_path.begins_with("autoload:"):
			# Bus triggers: autoloads are global - connect by name, no node paths.
			source_prefix = "%s." % source_path.trim_prefix("autoload:")
		elif not source_path.is_empty():
			source_prefix = "get_node(\"%s\")." % source_path
			# A handler placed now connects the way a person types the node: $Name, $"../Name" or %Name. A path
			# `$` would have to quote for another reason (a space in a name) keeps get_node.
			if _all_connect_short(events):
				var paths: GDScript = load("res://addons/eventsheet/editor/node_reference.gd")
				var typed: String = paths.percent(source_path.substr(1)) if source_path.begins_with("%") \
					else paths.dollar(source_path)
				if source_path.begins_with("%") or source_path.begins_with("../") or typed == "$" + source_path:
					source_prefix = "%s." % typed
		ready_connections.append("\t%s%s.connect(%s)" % [source_prefix, signal_name,
			function_name if header_name.is_empty() else header_name])

	# The handlers an opened file had keep their order and the blank lines above each, whatever was
	# deleted from them or added: the order and the gaps belong to the functions, not to their events.
	var source_order: Dictionary = {}
	for recorded: Variant in connect_context.get("handler_order", []):
		source_order[str((recorded as Array)[0])] = [source_order.size(), int((recorded as Array)[1]), str((recorded as Array)[2])]
	if not source_order.is_empty():
		var places: Array = []
		for position: int in trigger_order.size():
			var name_here: String = _written_name(signatures.get(trigger_order[position], {}), grouped.get(trigger_order[position], []))
			places.append([int((source_order.get(name_here, [source_order.size() + position]) as Array)[0]), position, trigger_order[position]])
		places.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
		trigger_order = PackedStringArray()
		for placed_key: Array in places:
			trigger_order.append(str(placed_key[2]))

	var has_ready_group: bool = false
	for key: String in trigger_order:
		if str((signatures.get(key, {}) as Dictionary).get("function_name", "")) == "_ready":
			has_ready_group = true
	var opened: bool = bool(connect_context.get("external", false))
	# No OnReady events but connections/receiver needed → synthesize a `_ready`: above the handlers, or
	# where the opened file had it among them.
	var ready_owed: bool = not has_ready_group and (not ready_connections.is_empty() or _live_values_receiver_pending \
			or _error_reporter_pending or _trouble_reporter_pending)
	if ready_owed and opened and _write_into_existing(lines, "_ready", ready_connections, PackedStringArray(), source_map):
		ready_owed = false
	var ready_place: int = int((source_order.get("_ready", [0]) as Array)[0])
	for key: String in trigger_order:
		var here: String = _written_name(signatures.get(key, {}), grouped.get(key, []))
		if ready_owed and (not source_order.has(here) or int((source_order[here] as Array)[0]) > ready_place):
			_emit_synthesized_ready(flattened, ready_connections, lines, source_map, result, connect_context)
			ready_owed = false
		var events: Array = grouped.get(key, [])
		if events.is_empty():
			continue
		# The lambda-wired events were written into `_ready` above, wiring and body together.
		if (events[0] as EventRow).has_meta(LAMBDA_CONNECT_META):
			continue
		var signature: Dictionary = signatures.get(key, {})
		var function_name: String = str(signature.get("function_name", ""))
		if function_name.is_empty():
			(result["warnings"] as Array[String]).append("Unsupported trigger %s" % key)
			continue
		# A function the file already has takes the event where it stands, never a second copy of it.
		if opened and not function_name in ["_notification"]:
			var into: PackedStringArray = PackedStringArray()
			var into_map: Array = []
			var top: Array = ready_connections if function_name == "_ready" else []
			var head_found: bool = false
			for line: String in lines:
				if line.begins_with("func %s(" % here):
					head_found = true
					break
			if head_found:
				_emit_event_body(events, into, into_map, 1, result["warnings"])
				var at: PackedStringArray = lines.duplicate()
				if _write_into_existing(lines, here, top, into, source_map):
					var first: int = _first_difference_after(at, lines, here)
					_shift_source_map(into_map, 1, first)
					source_map.append_array(into_map)
					continue
		var args: String = str(signature.get("args", ""))
		# One blank line before each trigger func on the generated path. On the EXTERNAL (opened-file) path,
		# honor the source's own inter-function spacing captured at lift time (__source_leading_blanks on the
		# group's leading event), so a hand-written file with the idiomatic two blank lines between functions
		# round-trips byte-for-byte instead of reverting to a raw block. Default 1 keeps packs single-blank.
		var spoken_for: EventRow = (load(SCENE_WIRING_PATH) as GDScript).speaker(events)
		var leading_blanks: int = 1
		if bool(connect_context.get("external", false)):
			leading_blanks = maxi(int((source_order[here] as Array)[1]) if source_order.has(here) \
					else int(spoken_for.get_meta("__source_leading_blanks", 1)), 1)
		for _blank_index: int in range(leading_blanks):
			lines.append("")
		# A lifted handler whose SOURCE spelled the signature differently (beginner-style
		# `func _physics_process(delta):` - untyped param, no return arrow) re-emits that exact
		# header. Stamped at lift time; the whole-file byte gate verifies it like everything else.
		var source_header: String = str(spoken_for.get_meta("__source_trigger_header", ""))
		# A sheet that is its own .gd keeps the comment written over an event ABOVE the function it
		# becomes, where a person writes it and where the opened file reads it back as a row over the
		# event. Written inside the body it came back as a note inside the event, so a saved starter
		# lost its place at the top of the file.
		if _comments_above_functions and source_header.is_empty() and events[0] is EventRow \
				and not (events[0] as EventRow).has_meta("__source_leading_blanks"):
			var comments_above: Array = _row_comments_outer.get(events[0], [])
			if not comments_above.is_empty():
				_emit_riding_comments(comments_above, "", lines, source_map)
				# One blank line between the note and the function: an opened file reads a note stuck to
				# the line under it as part of that line's block and gives up on the function, where a
				# note with a blank under it is its own row and the function still opens as an event.
				lines.append("")
				_row_comments_outer.erase(events[0])
		var returns: String = str(signature.get("return_type", "void"))
		var head_at: int = lines.size()
		if not source_header.is_empty():
			lines.append(_source_trigger_header(spoken_for, source_header))
		elif args.is_empty():
			lines.append("func %s() -> %s:" % [function_name, returns])
		else:
			lines.append(UnusedParams.mark("func %s(%s) -> %s:" % [function_name, args, returns]))
		var had_body: bool = false
		var handler_body_start: int = lines.size()
		# The filter's own line, first in the handler: an early return for anything that is not in
		# the group this event named. It is emitted as visible code because it IS the code - the
		# line a reader would have written, the line the row's echo shows, and the line an opened
		# file is recognised back by. Nothing is emitted for an unfiltered trigger.
		for guard_line: String in CollisionFilters.guard_lines(events[0] as EventRow, args):
			lines.append(guard_line)
			had_body = true
		# And the retirement's own first line, emitted as visible code for the same reasons: it IS
		# the code, and `tree_exiting` alone does not mean what On Retired says - a pool hands a node
		# out again by putting it back in the tree, so the bare signal fires on every spawn too.
		for retire_line: String in EventSheetTriggerResolver.retire_guard_lines(events[0] as EventRow,
				EventSheetTriggerResolver.effective_trigger_id(events[0] as EventRow),
				str(signature.get("source_path", ""))):
			lines.append(retire_line)
			had_body = true
		if function_name == "_ready" and _live_values_receiver_pending:
			# Edit-back channel: the Live Values window's edits arrive as
			# "eventsheets:set_value" messages (debug sessions only; one receiver per
			# game - the first streaming sheet wins, noted in the window).
			lines.append("\tif EngineDebugger.is_active() and not EngineDebugger.has_capture(\"eventsheets\"):")
			lines.append("\t\tEngineDebugger.register_message_capture(&\"eventsheets\", _eventsheets_debug_set)")
			had_body = true
			_live_values_receiver_pending = false
		if function_name == "_ready" and _error_reporter_pending:
			_emit_error_reporter_arming(lines)
			had_body = true
			_error_reporter_pending = false
		if function_name == "_ready" and _trouble_reporter_pending:
			_emit_trouble_reporter_arming(lines)
			had_body = true
			_trouble_reporter_pending = false
		if function_name == "_process" and not _throttle_process_emitted and (not _live_values_payload.is_empty() or _emit_event_trace_flag):
			# Live-values stream and/or the event trace: throttled, debug-session-only, before user logic.
			# The trace's frame ruler: how many fires had happened by the top of THIS frame.
			# Unthrottled on purpose - it marks every frame, not every streamed window, and
			# without it a gap between two frames is indistinguishable from a slow event.
			if _emit_event_trace_flag:
				lines.append("\tif EngineDebugger.is_active():")
				lines.append("\t\t__eventsheets_frames.append(__eventsheets_fired.size())")
			lines.append("\t__live_values_timer += delta")
			lines.append("\tif __live_values_timer >= 0.25 and EngineDebugger.is_active():")
			lines.append("\t\t__live_values_timer = 0.0")
			if not _live_values_payload.is_empty():
				_emit_live_values_send(lines)
			if _emit_event_trace_flag:
				lines.append("\t\tEngineDebugger.send_message(\"eventsheets:fired_events\", __eventsheets_fired)")
				lines.append("\t\t__eventsheets_fired.clear()")
				lines.append("\t\tEngineDebugger.send_message(\"eventsheets:event_times\", [__eventsheets_timed, __eventsheets_frames, Time.get_ticks_usec()])")
				lines.append("\t\t__eventsheets_timed.clear()")
				lines.append("\t\t__eventsheets_frames.clear()")
			had_body = true
			_throttle_process_emitted = true
			_live_values_payload = ""
		if function_name == "_ready" and not ready_connections.is_empty():
			# Signal connections run before the user's OnReady logic.
			_emit_ready_connections(ready_connections, lines, source_map, result)
			had_body = true
		# Sibling isolation (the async-events rule): in a SHARED per-frame handler, an await
		# in one event would suspend the whole function - its sibling events below would
		# freeze until the wait ends. An awaiting event therefore splits into its own
		# coroutine, called WITHOUT await (fire-and-forget) so siblings never wait. Gated
		# to per-frame groups with 2+ events and no else-chains (a chain crossing a split
		# boundary has no meaning); single-event handlers keep the plain shape.
		var split_events: Array = []
		if function_name in ["_process", "_physics_process"] and events.size() > 1:
			var group_chains: bool = false
			for event_entry: Variant in events:
				if event_entry is EventRow and (event_entry as EventRow).else_mode != EventRow.ElseMode.NONE:
					group_chains = true
			if not group_chains:
				for event_entry: Variant in events:
					if event_entry is EventRow and _subtree_awaits(event_entry as EventRow):
						split_events.append(event_entry)
		if _emit_notification_match(events, lines, source_map, result["warnings"]):
			continue
		if _emit_menu_match(events, lines, source_map, result["warnings"]):
			continue
		if _emit_mode_change_body(events, lines, source_map, result["warnings"]):
			had_body = true
			continue
		if _emit_state_change_body(events, lines, source_map, result["warnings"]):
			had_body = true
			continue
		if split_events.is_empty():
			had_body = _emit_event_body(events, lines, source_map, 1, result["warnings"]) or had_body
		else:
			for event_entry: Variant in events:
				if split_events.has(event_entry):
					lines.append("\t_event_%s_async(delta)" % (event_entry as EventRow).event_uid)
					had_body = true
				else:
					had_body = _emit_event_body([event_entry], lines, source_map, 1, result["warnings"]) or had_body
		if not _has_statement(lines, handler_body_start):
			lines.append("\tpass")
		if not source_header.is_empty():
			lines[head_at] = load(CODE_SCAN_PATH).use_own_delta(lines[head_at], lines, handler_body_start, lines)
		# The split-out coroutines follow their dispatcher immediately, in event order.
		for event_entry: Variant in split_events:
			lines.append("")
			lines.append(UnusedParams.mark("func _event_%s_async(delta: float) -> void:" % (event_entry as EventRow).event_uid))
			var async_body_start: int = lines.size()
			_emit_event_body([event_entry], lines, source_map, 1, result["warnings"])
			if not _has_statement(lines, async_body_start):
				lines.append("\tpass")


## The `_ready` written for connections alone, with no OnReady event of its own.
static func _emit_synthesized_ready(flattened: Array, ready_connections: Array, lines: PackedStringArray, source_map: Array, result: Dictionary, connect_context: Dictionary) -> void:
	var ready_blanks: int = 1
	var ready_header: String = "func _ready() -> void:"
	if bool(connect_context.get("external", false)):
		for entry: Variant in flattened:
			if not (entry is EventRow):
				continue
			var flat_event: EventRow = entry as EventRow
			if flat_event.has_meta("__source_ready_blanks") or flat_event.has_meta("__source_ready_header"):
				ready_blanks = maxi(int(flat_event.get_meta("__source_ready_blanks", 1)), 1)
				ready_header = str(flat_event.get_meta("__source_ready_header", ready_header))
				break
	for _ready_blank_index: int in range(ready_blanks):
		lines.append("")
	lines.append(ready_header)
	if _live_values_receiver_pending:
		lines.append("\tif EngineDebugger.is_active() and not EngineDebugger.has_capture(\"eventsheets\"):")
		lines.append("\t\tEngineDebugger.register_message_capture(&\"eventsheets\", _eventsheets_debug_set)")
		_live_values_receiver_pending = false
	if _error_reporter_pending:
		_emit_error_reporter_arming(lines)
		_error_reporter_pending = false
	if _trouble_reporter_pending:
		_emit_trouble_reporter_arming(lines)
		_trouble_reporter_pending = false
	_emit_ready_connections(ready_connections, lines, source_map, result)


## Emits the condition/action body for a list of event rows, appending to lines.
## Shared by trigger handlers, sheet functions, and (recursively) sub-events.
##
## Semantics, mirroring the visual event-sheet model:
## - Each event's conditions emit one `if` at `depth`; its actions and sub-events nest one
##   level deeper. Sub-events therefore run only when the parent's conditions held.
## - An ELSE/ELIF sibling chains onto the previous sibling's `if` (`else:` / `elif c:`).
##   ELSE with conditions is the same thing as ELIF. A chain row without a preceding `if`
##   degrades to a plain event and a warning is recorded.
## - Comments compile to `#` comment lines; GDScript blocks emit with adaptive indentation
##   (pre-indented imported code keeps its own tabs; flat user code is indented for them);
##   variables dropped into an event's flow become function-local `var` declarations.
##
## When source_map is provided, records {uid, start, end, kind} (1-based inclusive lines)
## per emitted row so the editor can highlight a row's generated code.
## Re-emits the author-facing blank lines a lifted body item carries (__source_body_blanks, stamped by
## the lifter). They emit as truly-empty lines (no indent), mirroring the inter-function spacing
## re-emitted from __source_leading_blanks - so a paragraph-formatted hand-written body round-trips
## byte-exact instead of reverting to a verbatim wall. A no-op for every authored row (the meta only
## ever originates at lift time), so ordinary emission is untouched.
static func _emit_leading_body_blanks(item: Variant, lines: PackedStringArray) -> void:
	# An action that is off is written as comment lines, with no blank line of its own.
	if not (item is Resource) or (item.get("enabled") == false and not (item is EventRow or item is CommentRow)):
		return
	var blanks: int = int((item as Resource).get_meta("__source_body_blanks", 0))
	for _blank_index: int in range(blanks):
		lines.append("")


static func _emit_event_body(
	events: Array,
	lines: PackedStringArray,
	source_map: Array = [],
	depth: int = 1,
	warnings: Array = [],
	inherited_node_target: String = "",
	inherited_gesture: String = "",
	kept_names: Variant = null,
	kept_around: PackedStringArray = PackedStringArray()
) -> bool:
	var had_body: bool = false
	var indent: String = "\t".repeat(depth)
	# The event whose lines are being written and where its warnings start, so the warnings it adds
	# can be filed under it when the next turn of the loop (or the end of it) is reached.
	var warned_event: EventRow = null
	var warning_mark: int = warnings.size()
	# True while the previous sibling ended an if/elif block at this depth, meaning an
	# ELSE/ELIF sibling may legally chain onto it.
	var chain_open: bool = false
	# The closers the previous event carries are written once its lines are done: at the top of the
	# next turn of this loop, or after it.
	var closers_owed: Array = []
	# What the events here keep is settled once, by the outermost call, over the lines of the whole body:
	# `kept_names` gathers it on the way, `kept_around` is what the code around a body of its own declares.
	var settles_names: bool = kept_names == null
	if settles_names:
		kept_names = []
	# The kept variables already declared above an if / elif chain, for the events later in it.
	var kept_above: Dictionary = {}
	var keeps_any: bool = events.any(func(row: Variant) -> bool: return row is EventRow and not (row as EventRow).local_variables.is_empty())
	for event_item: Variant in events:
		_claim_warnings(warnings, warning_mark, warned_event)
		warned_event = null
		warning_mark = warnings.size()
		if not closers_owed.is_empty():
			_emit_riding_rows(closers_owed, indent, lines, source_map)
			closers_owed = []
		if EventSheetRegionFacts.is_fence(event_item):
			# A fence among a body's own rows (as the lift reads a group's fences back) is written where
			# it stands. Like a comment, it does not break an if/elif chain.
			_emit_riding_fences([event_item], indent, lines, source_map)
			continue
		if event_item is EventRow:
			_emit_riding_rows(_row_fences_before.get(event_item, []), indent, lines, source_map)
			# The same openers as the lift carries them, before the group is rebuilt around them.
			_emit_riding_fences((event_item as EventRow).get_meta("__region_before", []), indent, lines, source_map)
			closers_owed = _row_fences_after.get(event_item, [])
			_emit_riding_comments(_row_comments_outer.get(event_item, []), indent, lines, source_map)
		if event_item is RawCodeRow:
			var raw_row: RawCodeRow = event_item as RawCodeRow
			if raw_row.enabled and not raw_row.code.is_empty():
				_emit_leading_body_blanks(raw_row, lines)
				var raw_start: int = lines.size() + 1
				for code_line: String in _indent_raw_lines(raw_row.code, depth):
					lines.append(code_line)
					had_body = true
				source_map.append({"uid": str(raw_row.get_instance_id()), "start": raw_start, "end": lines.size(), "kind": "raw"})
			chain_open = false
			continue
		if event_item is CommentRow:
			var comment_row: CommentRow = event_item as CommentRow
			if comment_row.writes_a_line():
				_emit_leading_body_blanks(comment_row, lines)
				var comment_start: int = lines.size() + 1
				for comment_line: String in comment_row.text.split("\n"):
					lines.append("%s%s%s" % [indent, comment_row.emit_marker(), comment_line])
					had_body = true
				source_map.append({"uid": str(comment_row.get_instance_id()), "start": comment_start, "end": lines.size(), "kind": "comment"})
			else:
				_emit_off_comment(comment_row, indent, lines, source_map)
			# Comments are transparent to else-chaining (annotating a chain shouldn't break it).
			continue
		if event_item is LocalVariable:
			# A variable inside an event's flow is a function-local declaration. @export is
			# meaningless locally and const is not allowed in function scope, so both emit
			# as plain locals (with a warning so the author knows).
			var local_variable: LocalVariable = event_item as LocalVariable
			if not local_variable.name.strip_edges().is_empty():
				_emit_leading_body_blanks(local_variable, lines)
				if local_variable.exported or local_variable.is_constant:
					warnings.append("Variable '%s' inside an event compiles as a plain local var." % local_variable.name)
				lines.append("%svar %s: %s = %s" % [indent, local_variable.name, local_variable.type_name, _to_code_literal(local_variable.default_value)])
				source_map.append({"uid": str(local_variable.get_instance_id()), "start": lines.size(), "end": lines.size(), "kind": "variable"})
				had_body = true
			chain_open = false
			continue
		if not (event_item is EventRow):
			continue
		var event_row: EventRow = event_item as EventRow
		warned_event = event_row
		# An event that is off is left out - except in a sheet that is its own .gd, the file's only copy:
		# there it is written behind a false guard under OFF_ROW_MARKER, a connect whole, and never runs.
		var held_off: bool = not event_row.enabled
		if held_off and not _keeps_off_rows:
			continue
		# A blank run captured before this block re-emits above its group marker / condition header.
		_emit_leading_body_blanks(event_row, lines)
		# A connect lambda read in place is its connect statement, written where the event sits.
		if event_row.has_meta(LAMBDA_IN_PLACE_META):
			if held_off:
				lines.append_array([indent + OFF_ROW_MARKER, "%sif %s:" % [indent, OFF_GROUP_GUARD]])
			_emit_lambda_in_place(event_row, depth + int(held_off), lines, source_map, warnings, kept_around)
			had_body = true
			chain_open = false
			continue
		# "With node X:" scope: this row's own target (if set) wins, otherwise it inherits an enclosing
		# With-node block's. Threaded into action codegen (blank/self targets inline to X) and down to
		# sub-events. Empty = host-scoped, exactly as before.
		var own_node_target: String = event_row.with_node_target.strip_edges()
		var effective_node_target: String = own_node_target if not own_node_target.is_empty() else inherited_node_target
		var event_start_line: int = lines.size() + 1
		var condition_texts: PackedStringArray = PackedStringArray()
		# Edge-gate terms (Trigger Once style, descriptor `.evaluated_last()`) are hoisted to the END of
		# the chain regardless of their cell position: the edge test asks "was I reached last tick?",
		# which only means "were the OTHER conditions true then?" when every other term short-circuits
		# before it. Collected apart, appended last below.
		var tail_condition_texts: PackedStringArray = PackedStringArray()
		var runtime_group_guard: String = str(_runtime_group_guards.get(event_row, ""))
		# A condition that is off, in a sheet that is its own .gd, stays in the header as a term that
		# cannot change the answer (see _off_condition_term). When every condition of an Or event is
		# off, the event runs as one with no conditions does, so each term says true.
		var every_condition_off: bool = not event_row.conditions.is_empty()
		for any_condition: ACECondition in event_row.conditions:
			if any_condition == null or any_condition.enabled:
				every_condition_off = false
		var off_terms_say_true: bool = event_row.condition_mode != EventRow.ConditionMode.OR or every_condition_off
		if held_off:
			runtime_group_guard = OFF_GROUP_GUARD if runtime_group_guard.is_empty() \
					else "%s and %s" % [OFF_GROUP_GUARD, runtime_group_guard]
		for condition: ACECondition in event_row.conditions:
			if _keeps_off_rows and condition != null and not condition.enabled:
				var off_term: String = _off_condition_term(condition, off_terms_say_true)
				if not off_term.is_empty():
					condition_texts.append(off_term)
				elif _keeps_state(condition):
					# Said out loud: the file is the sheet's only copy, and this condition is not in it.
					warnings.append("Condition %s/%s is off and keeps state of its own (Every X Seconds, Trigger Once...) - a .gd sheet has no way to hold it switched off, so it was left out of the file. Delete it, or switch it back on, to silence this." % [condition.provider_id, condition.ace_id])
				continue
			var condition_line: String = EventSheetConditionCodegen.generate_condition(condition, _behavior_host_default)
			if not condition_line.is_empty():
				if _condition_evaluates_last(condition):
					tail_condition_texts.append(condition_line)
				else:
					condition_texts.append(condition_line)
			elif condition != null and condition.enabled and condition.codegen_template.strip_edges().is_empty() and (not condition.ace_id.is_empty() or not condition.provider_id.is_empty()):
				# Unresolvable ACE (addon uninstalled / stale provider_id|ace_id). Fail CLOSED so a
				# vanished gate can never silently run the event body unconditionally every tick.
				warnings.append("Condition %s/%s could not be resolved (addon missing or stale) - gate forced closed (if false)." % [condition.provider_id, condition.ace_id])
				condition_texts.append("false")
		var joiner: String = " or " if event_row.condition_mode == EventRow.ConditionMode.OR else " and "
		var joined_conditions: String = joiner.join(condition_texts)
		# Runtime-group guards AND-wrap the whole condition - joining a guard into an
		# OR list would silently disable the gate (`guard or a or b`).
		if not runtime_group_guard.is_empty():
			if condition_texts.is_empty():
				joined_conditions = runtime_group_guard
			elif event_row.condition_mode == EventRow.ConditionMode.OR and condition_texts.size() > 1:
				joined_conditions = "%s and (%s)" % [runtime_group_guard, joined_conditions]
			else:
				joined_conditions = "%s and %s" % [runtime_group_guard, joined_conditions]
			condition_texts.append(runtime_group_guard)
		# Append the hoisted edge-gate terms as the FINAL and-terms. An OR list is parenthesized first
		# (unless the guard wrap above already did), so the edge test gates the whole OR result -
		# `(a or b) and __trigger_once_x()` - instead of leaking in by precedence.
		if not tail_condition_texts.is_empty():
			var tail_expression: String = " and ".join(tail_condition_texts)
			if joined_conditions.is_empty():
				joined_conditions = tail_expression
			else:
				if event_row.condition_mode == EventRow.ConditionMode.OR and condition_texts.size() > 1 and runtime_group_guard.is_empty():
					joined_conditions = "(%s)" % joined_conditions
				joined_conditions = "%s and %s" % [joined_conditions, tail_expression]
			condition_texts.append_array(tail_condition_texts)

		# Stateful conditions: prelude lines run every tick BEFORE the if (so they must
		# not sit between an if and its elif - stateful events never chain).
		var stateful_preludes: PackedStringArray = PackedStringArray()
		var stateful_on_true: PackedStringArray = PackedStringArray()
		var stateful_on_exit: PackedStringArray = PackedStringArray()
		for condition: ACECondition in event_row.conditions:
			if not condition.enabled:
				continue
			if not condition.codegen_prelude.is_empty():
				stateful_preludes.append_array(_substitute_params(condition.codegen_prelude, condition.params).split("\n"))
			# ANY stateful condition breaks when inverted - it would advance its state on the ticks it does
			# not fire. Keyed on the member (Trigger Once carries no on-true rebase, so the old check missed it).
			if condition.negated and not condition.member_declaration.is_empty():
				warnings.append("Stateful conditions (Every X Seconds\u2026) can not be inverted; ignoring the negation.")
			if not condition.codegen_on_true.is_empty():
				var on_true_text: String = condition.codegen_on_true
				if condition.folds_literals:
					on_true_text = LiteralFold.fold_template(on_true_text, condition.params)
				stateful_on_true.append_array(_substitute_params(on_true_text, condition.params).split("\n"))
			if not condition.codegen_on_exit.is_empty():
				stateful_on_exit.append_array(_substitute_params(condition.codegen_on_exit, condition.params).split("\n"))
		# A variable of this event that its own condition or For each says is declared above them - and one
		# an Else If further down says stands up here too, since nothing can be written inside a chain.
		if keeps_any:
			# The first event that is really written heads the chain, whatever stands above it switched off.
			var heads_chain: bool = event_row.else_mode == EventRow.ElseMode.NONE or not chain_open or not stateful_preludes.is_empty()
			had_body = load(KEPT_VARIABLES_PATH).declare_above(events, event_row, heads_chain, _behavior_host_default, _keeps_off_rows,
				kept_above, indent, lines, source_map) or had_body
		# Group breadcrumb: a `# @group:<slug>` line before a grouped event's block, so the importer can
		# reconstruct the EventGroup. Only top-of-group events (else_mode NONE) are tagged - chained
		# else/elif rows belong to the same group as the `if` they continue.
		var group_breadcrumb: String = ""
		if event_row.else_mode == EventRow.ElseMode.NONE and _row_group_path.has(event_row):
			group_breadcrumb = "%s# @group:%s" % [indent, str(_row_group_path[event_row])]
		# An event that never runs (off, or in an off group that cannot be switched) keeps its stateful
		# bookkeeping behind the same guard, so a timer does not go on counting while the event is off.
		# The lines are written as the event with no conditions the lift reads them back as: the
		# breadcrumb, the marker and the guarded header, with the bookkeeping as its body.
		var never_runs: bool = held_off or runtime_group_guard == OFF_GROUP_GUARD \
				or runtime_group_guard.begins_with(OFF_GROUP_GUARD + " and ")
		if never_runs and not stateful_preludes.is_empty():
			if not group_breadcrumb.is_empty():
				lines.append(group_breadcrumb)
			if held_off:
				lines.append(indent + OFF_ROW_MARKER)
			lines.append("%sif %s:" % [indent, runtime_group_guard])
			for prelude_line: String in stateful_preludes:
				lines.append(indent + "\t" + prelude_line)
			had_body = true
		else:
			for prelude_line: String in stateful_preludes:
				lines.append(indent + prelude_line)
				had_body = true
		# The comment rows the event's own group holds above it are written under its tag, which is
		# what reads them back into that group; their first blank lines stay above the tag.
		var inner_comments: Array = _row_comments_inner.get(event_row, [])
		if not inner_comments.is_empty() and not group_breadcrumb.is_empty():
			_emit_leading_body_blanks(inner_comments[0], lines)
		if not group_breadcrumb.is_empty():
			lines.append(group_breadcrumb)
		_emit_riding_comments(inner_comments, indent, lines, source_map, not group_breadcrumb.is_empty())
		if held_off:
			lines.append(indent + OFF_ROW_MARKER)
		# Resolve the block header: if / elif / else, per the chaining rules above.
		var wants_chain: bool = event_row.else_mode != EventRow.ElseMode.NONE
		if wants_chain and not stateful_preludes.is_empty():
			warnings.append("Stateful conditions (Every X Seconds…) can't chain as Else/Else-If; emitted standalone.")
			wants_chain = false
		if not stateful_on_true.is_empty() and event_row.condition_mode == EventRow.ConditionMode.OR and event_row.conditions.size() > 1:
			warnings.append("Stateful conditions in OR events rebase whenever ANY condition passes - consider a dedicated event.")
		if wants_chain and not chain_open:
			warnings.append("Else/Else-If event has no preceding conditioned event to chain onto; emitted standalone.")
			wants_chain = false
		var emitted_block: bool = false
		var block_header_line: int = -1
		if wants_chain:
			block_header_line = lines.size()
			if condition_texts.size() > 0:
				lines.append_array(_header_as_written(event_row, "%selif %s:%s" % [indent, joined_conditions, condition_note_suffix(event_row)], indent))
			else:
				lines.append("%selse:" % indent)
			emitted_block = true
			had_body = true
		elif condition_texts.size() > 0:
			block_header_line = lines.size()
			lines.append_array(_header_as_written(event_row, "%sif %s:%s" % [indent, joined_conditions, condition_note_suffix(event_row)], indent))
			emitted_block = true
			had_body = true

		var body_depth: int = depth + (1 if emitted_block else 0)
		if emitted_block:
			for on_true_line: String in stateful_on_true:
				lines.append("\t".repeat(body_depth) + on_true_line)
		# Pick filters ('for each' picking, the Godot way): each enabled filter wraps the
		# event's body in a direct `for` loop - group members, children, or any GDScript
		# iterable - with an optional predicate and first-N cap. Conditions gate the whole
		# loop; multiple filters nest in order. Plain loops keep the parity contract.
		var pick_start_size: int = lines.size()
		var loop_open_depth: int = body_depth
		body_depth = _emit_pick_filters(event_row, lines, body_depth, warnings)
		var emitted_pick_loop: bool = lines.size() > pick_start_size
		had_body = had_body or emitted_pick_loop
		var body_indent: String = "\t".repeat(body_depth)
		if _emit_event_trace_flag:
			lines.append("%s__eventsheets_fired.append(\"%s\")" % [body_indent, event_row.event_uid])
			lines.append("%s__eventsheets_timed.append(Time.get_ticks_usec())" % body_indent)
			had_body = true
		# The variables of this event, declared where its body starts. A Static local is a class member
		# written elsewhere; an opened file's own `var` lines are rows of the body, never these.
		var kept_here: Array = []
		if not event_row.local_variables.is_empty():
			kept_here = load(KEPT_VARIABLES_PATH).declare_here(event_row, kept_above, body_indent, lines, source_map)
			had_body = had_body or not kept_here.is_empty()
		if _emit_breakpoints_flag and event_row.debug_break:
			var break_condition: String = event_row.debug_break_condition.strip_edges()
			# Announce WHICH row is about to pause before the breakpoint statement: the editor-side
			# debugger bridge captures "eventsheets:paused_row" and reveals that row on the sheet -
			# core debugger messages (stack dumps) never reach editor plugins, so the generated code
			# reports its own location over the same custom channel live-values already uses.
			var announce: String = "if EngineDebugger.is_active(): EngineDebugger.send_message(\"eventsheets:paused_row\", [\"%s\"])" % event_row.event_uid
			if break_condition.is_empty():
				lines.append(body_indent + announce)
				lines.append(body_indent + "breakpoint")
			else:
				lines.append("%sif %s:" % [body_indent, break_condition])
				lines.append("%s	%s" % [body_indent, announce])
				lines.append("%s	breakpoint" % body_indent)
			had_body = true
		var body_start_size: int = lines.size()

		# THE ONE-GESTURE RULE. Every undoable row of this event shares ONE step in the editor's undo
		# history: the action is opened before the first of them and committed after the last, so one
		# Ctrl+Z takes back everything the event did rather than one property at a time. Committing is
		# also what PERFORMS the change, which is why the bracket is written here and not inside each
		# row's own template - three rows writing their own brackets would be three history entries and
		# three presses of Ctrl+Z. The name is the event's own trigger, inherited by its sub-events so
		# one gesture keeps one name however deep the rows that make it are.
		#
		# The bracket cannot nest: it opens and closes inside this block with nothing held between
		# fires, so an event that fires again next frame opens a fresh action over a closed one.
		var gesture_words: String = EventForgeUndoableEdits.gesture_name(event_row, inherited_gesture)
		var gesture_span: Vector2i = EventForgeUndoableEdits.gesture_span(event_row.actions)
		# The refusal, said in the trigger's words at COMPILE time rather than as a run-time surprise:
		# the undo history belongs to the editor, and a sheet that runs in the game has none to add a
		# step to. The picker already keeps these rows off a game sheet; this is the same answer for a
		# row that got there by being pasted, and the rows are left out rather than emitted broken.
		var gesture_refused: bool = gesture_span.x >= 0 and not _tool_sheet_flag
		if gesture_refused:
			warnings.append("%s: the undoable edits under it need a Tool sheet - the editor's undo history is the editor's, and a running game has none. They were left out; enable Tool in the Sheet Type dialog to run this sheet in the editor." % gesture_words)
		# The one shape the bracket cannot close on its own: a row that WAITS between the first and
		# the last undoable row suspends this function with the action still open, so the gesture is
		# open while other events run and one of them may open its own. Said out loud rather than
		# quietly reordered - which of the two the reader meant is theirs to decide.
		elif EventForgeUndoableEdits.waits_inside(event_row.actions, gesture_span):
			warnings.append(EventForgeUndoableEdits.waits_inside_warning(gesture_words))
		# A loop over a selection is ONE edit to the person who asked for it: the action opens before the
		# loop and commits after it, so one Ctrl+Z puts back every node. Only when nothing inside the loop
		# waits and no sub-event brackets rows of its own (the bracket cannot nest); otherwise each pass
		# is its own step, as it always was.
		var gesture_around_loop: bool = emitted_pick_loop and gesture_span.x >= 0 and not gesture_refused \
				and not _subtree_awaits(event_row) and not _subtree_has_undoable(event_row.sub_events)
		if gesture_around_loop:
			lines.insert(pick_start_size, "\t".repeat(loop_open_depth) + EventForgeUndoableEdits.create_line(gesture_words))
			body_start_size += 1
			for one: Dictionary in kept_here:
				if int(one["line"]) >= pick_start_size:
					one["line"] = int(one["line"]) + 1
		var action_slot: int = -1

		for action_item: Variant in event_row.actions:
			action_slot += 1
			if gesture_refused and EventForgeUndoableEdits.is_undoable(action_item):
				continue
			# An action that is off stays in a sheet that is its own .gd, as comment lines that never run.
			if _keeps_off_rows and action_item is ACEAction and not (action_item as ACEAction).enabled:
				load(OFF_ROWS_PATH).write_action(action_item, effective_node_target, _behavior_host_default, body_indent, lines, source_map)
				continue
			# So do a GDScript block, a match, a timeline and a collection: written as they run, then put behind it.
			var off_block: bool = _keeps_off_rows and not action_item is CommentRow and action_item.get("enabled") == false
			var body_before: Array = [lines.size(), had_body]
			if action_item is ACEAction:
				var action_line: String = EventSheetActionCodegen.generate_action(action_item, effective_node_target, _behavior_host_default)
				if action_line.is_empty():
					continue
				_emit_leading_body_blanks(action_item, lines)
				lines.append_array((action_item as ACEAction).note_above_lines(body_indent))
				if not gesture_refused and not gesture_around_loop and action_slot == gesture_span.x:
					lines.append(body_indent + EventForgeUndoableEdits.create_line(gesture_words))
				# THE REMOVAL GUARD, written where it is needed and shown where it is written: a row
				# that reaches into an object which may already be gone - a variable holding a node
				# across frames - compiles inside `if is_instance_valid(<it>):`. The rule lives in one
				# place and stands down whenever the sheet's own conditions already asked - see
				# EventForgeRemovalGuard.
				var removal_guard: String = EventForgeRemovalGuard.guard_expression(
					action_item, event_row, _removal_guard_facts)
				var statement_indent: String = body_indent
				if not removal_guard.is_empty():
					lines.append(EventForgeRemovalGuard.guard_line(removal_guard, body_indent))
					statement_indent = body_indent + "\t"
				# Multi-statement templates (Instantiate Scene At…) emit one line each; an awaited action
				# awaits only its LAST statement (the actual call) - prefixing `await` onto the joined
				# multi-line string would land it on a `var … =` declaration line (a parse error).
				var action_lines: PackedStringArray = action_line.split("\n")
				# A line that begins inside a text written over several lines is part of that text: no indent.
				var open_text: String = ""
				for line_index: int in action_lines.size():
					var emitted_line: String = action_lines[line_index]
					var line_indent: String = statement_indent if open_text.is_empty() else ""
					open_text = EventForgeValueLines.open_quote_after(emitted_line, open_text)
					if (action_item.is_awaited or action_item.await_call) and line_index == action_lines.size() - 1:
						emitted_line = "await %s" % emitted_line
					# The action's note is the comment at the end of its own line (its last one).
					if line_index == action_lines.size() - 1:
						emitted_line += action_note_suffix(action_item as ACEAction)
					lines.append(line_indent + emitted_line)
				if not gesture_refused and not gesture_around_loop and action_slot == gesture_span.y:
					lines.append(body_indent + EventForgeUndoableEdits.COMMIT_LINE)
				had_body = true
			elif action_item is RawCodeRow:
				# In-flow GDScript block (inline scripting): emitted verbatim inside the
				# event body at the body indent (inner indentation preserved beneath it).
				var inline_raw: RawCodeRow = action_item as RawCodeRow
				if inline_raw.code.strip_edges().is_empty() or (not inline_raw.enabled and not off_block):
					continue
				_emit_leading_body_blanks(inline_raw, lines)
				var inline_start: int = lines.size() + 1
				for inline_line: String in inline_raw.code.split("\n"):
					# A blank line inside the block (a gap in a list written over lines) stays empty: the indent would
					# be a line of trailing whitespace the source never had.
					lines.append(body_indent + inline_line if not inline_line.is_empty() else "")
				had_body = true
				source_map.append({"uid": str(inline_raw.get_instance_id()), "start": inline_start, "end": lines.size(), "kind": "raw"})
			elif action_item is CollectionDeclRow:
				# A structured in-body collection declaration (Declare <name> with entry rows). The
				# brackets exist only HERE: emit_lines() writes them back around the entries, and it is
				# the same function the importer's parse() byte-gate compares against, so the two can
				# never disagree about what an untouched declaration looks like on disk.
				var decl: CollectionDeclRow = action_item as CollectionDeclRow
				if not decl.enabled and not off_block:
					continue
				_emit_leading_body_blanks(decl, lines)
				var decl_start: int = lines.size() + 1
				for decl_line: String in decl.emit_lines():
					lines.append(body_indent + decl_line)
				had_body = true
				source_map.append({"uid": str(decl.get_instance_id()), "start": decl_start, "end": lines.size(), "kind": "collection_decl"})
			elif action_item is MatchRow:
				# A GDScript `match` as a structured action row (the switch idiom): subject + branches one
				# level deeper. Structured `cases` (each an editable action body) win when present; otherwise
				# the verbatim branches_text form (the raw escape hatch + what today's importer lifts).
				var match_row: MatchRow = action_item as MatchRow
				if (not match_row.enabled and not off_block) or match_row.match_expression.strip_edges().is_empty():
					continue
				_emit_leading_body_blanks(match_row, lines)
				var match_start: int = lines.size() + 1
				lines.append(body_indent + "match %s:" % match_row.match_expression.strip_edges())
				if not match_row.cases.is_empty():
					for match_case: MatchCase in match_row.cases:
						if match_case == null or not match_case.enabled:
							continue
						lines.append(body_indent + "\t" + match_case.pattern.strip_edges() + ":")
						var case_lines: PackedStringArray = _emit_match_case_body(match_case.events, body_indent + "\t\t", effective_node_target, event_row)
						if case_lines.is_empty():
							lines.append(body_indent + "\t\tpass")  # a match branch may not be empty
						else:
							lines.append_array(case_lines)
				else:
					var open_text: String = ""
					for branch_line: String in match_row.branches_text.split("\n"):
						# A line that begins inside a text written over several lines is part of that text as it is.
						if not open_text.is_empty():
							lines.append(branch_line)
						else:
							# A blank line between two arms is written as nothing, not as the indent of the arm.
							lines.append(body_indent + "\t" + branch_line if not branch_line.is_empty() else "")
						open_text = EventForgeValueLines.open_quote_after(branch_line, open_text)
				had_body = true
				source_map.append({"uid": str(match_row.get_instance_id()), "start": match_start, "end": lines.size(), "kind": "match"})
			elif action_item is TimelineRow:
				# A Timeline: the schedule as an await-chain, exactly what a GDScript author would
				# write by hand. Steps emit in stored order; only FORWARD gaps await, so equal
				# times run back to back. The whole chain suspends - same contract as Wait.
				var timeline: TimelineRow = action_item as TimelineRow
				if (not timeline.enabled and not off_block) or timeline.steps.is_empty():
					continue
				_emit_leading_body_blanks(timeline, lines)
				var timeline_start: int = lines.size() + 1
				var timeline_cursor: float = 0.0
				for step: TimelineStep in timeline.steps:
					if step == null or not step.enabled or step.action == null:
						continue
					if step.at > timeline_cursor + 0.0001:
						# snappedf keeps 1.2 - 1.0 reading "0.2", not "0.19999999999999996".
						lines.append(body_indent + "await get_tree().create_timer(%s).timeout" % var_to_str(snappedf(step.at - timeline_cursor, 0.001)))
						timeline_cursor = step.at
					var step_lines: PackedStringArray = _emit_match_case_body([step.action], body_indent, effective_node_target, event_row)
					lines.append_array(step_lines)
				had_body = true
				source_map.append({"uid": str(timeline.get_instance_id()), "start": timeline_start, "end": lines.size(), "kind": "timeline"})
			elif action_item is CommentRow:
				# Action-cell comment: annotates the flow, compiles to comment lines.
				var action_comment: CommentRow = action_item as CommentRow
				if action_comment.writes_a_line():
					_emit_leading_body_blanks(action_comment, lines)
					var action_comment_start: int = lines.size() + 1
					# The marker is whatever the source used, so a `#no space` note re-emits as written rather
					# than gaining a space. Authored comments carry none and get the ordinary "# ".
					var comment_marker: String = action_comment.emit_marker()
					for comment_line: String in action_comment.text.split("\n"):
						lines.append("%s%s%s" % [body_indent, comment_marker, comment_line])
					had_body = true
					source_map.append({"uid": str(action_comment.get_instance_id()), "start": action_comment_start, "end": lines.size(), "kind": "comment"})
				else:
					_emit_off_comment(action_comment, body_indent, lines, source_map)
			elif action_item is Resource and action_item.has_method("get_row_kind"):
				lines.append(body_indent + "# (unknown row type — preserved as a comment so nothing is silently dropped)")
				had_body = true
			if off_block:
				had_body = body_before[1]
				load(OFF_ROWS_PATH).hold_off(lines, body_before[0], body_indent)

		# Sub-events run inside the parent's block (under its conditions).
		if not event_row.sub_events.is_empty():
			had_body = _emit_event_body(event_row.sub_events, lines, source_map, body_depth, warnings, effective_node_target, gesture_words, kept_names, kept_around) or had_body

		if gesture_around_loop:
			lines.append("\t".repeat(loop_open_depth) + EventForgeUndoableEdits.COMMIT_LINE)

		# The run-finished hook (Once At A Time's reset): emitted INSIDE the event's block,
		# after actions and sub-events - in a coroutine body this line runs when the last
		# await has completed, which is exactly what "the run is over" means. Emitted at the
		# CONDITION depth, not the pick depth, so a gated loop resets once per whole run.
		if emitted_block and not stateful_on_exit.is_empty():
			for on_exit_line: String in stateful_on_exit:
				lines.append("\t".repeat(depth + 1) + on_exit_line)
			had_body = true
		# An if/elif/else block (or pick loop) whose body emitted nothing needs `pass` to
		# stay valid GDScript (e.g. a condition-only event, or one whose actions all
		# compiled to nothing).
		if (emitted_block or emitted_pick_loop) and not _has_statement(lines, body_start_size):
			lines.append(body_indent + "pass")
			had_body = true
		# A block the importer lifted from a ONE-LINE source (`if target == null: return`) folds its
		# single body line back onto its header, which is where that line was written. Only ever taken
		# for a row carrying the lift's own flag, so nothing an author builds in the editor changes
		# shape; refused the moment the body is not exactly one line (a pick loop, a sub-event, a
		# multi-statement template), because then there is no one line to fold.
		if emitted_block and not emitted_pick_loop and block_header_line >= 0 \
				and bool(event_row.get_meta("__source_inline_block", false)) \
				and lines.size() == block_header_line + 2:
			lines[block_header_line] = "%s %s" % [lines[block_header_line], lines[block_header_line + 1].substr(body_indent.length())]
			lines.remove_at(block_header_line + 1)
		# Its one action off, the line keeps the shape too: `if target == null: pass  # @off: return`.
		elif emitted_block and block_header_line >= 0 and bool(event_row.get_meta("__source_inline_block", false)) \
				and lines.size() == block_header_line + 3 and lines[block_header_line + 1].begins_with(body_indent + OFF_CELL_PREFIX):
			lines[block_header_line] += OFF_ON_ONE_LINE + lines[block_header_line + 1].trim_prefix(body_indent)
			lines.resize(block_header_line + 1)
		# The row's Static locals live as class members, so every line this event just wrote -
		# its condition header and its sub-events included, which is exactly the scope the local had -
		# says the member's name instead of the row's. The rewrite happens on the emitted TEXT, never
		# on the row model: what the author typed stays what the author typed.
		_rewrite_static_local_uses(event_row, lines, event_start_line - 1)
		for one: Dictionary in kept_here:
			one["event"] = event_row.get_instance_id()
			one["from"] = event_start_line - 1
			one["to"] = lines.size()
			(kept_names as Array).append(one)
		if lines.size() >= event_start_line:
			source_map.append({"uid": str(event_row.get_instance_id()), "start": event_start_line, "end": lines.size(), "kind": "event"})
		# A bare `else:` ENDS the chain - nothing may follow it but a fresh `if`. Left open, a second
		# Else sibling chained onto the first and wrote `else:` twice in a row, which is a file that
		# does not parse. An `elif` keeps the chain open, because more may still follow it.
		chain_open = emitted_block and not (wants_chain and condition_texts.is_empty())
	_claim_warnings(warnings, warning_mark, warned_event)
	_emit_riding_rows(closers_owed, indent, lines, source_map)
	if settles_names and not (kept_names as Array).is_empty():
		load(KEPT_VARIABLES_PATH).settle(lines, kept_names, kept_around)
	return had_body


## Files the warnings added since `from_index` under `event_row`, skipping any a deeper event already
## claimed. Only the bookkeeping beside the warnings: no warning is added, changed or dropped.
static func _claim_warnings(warnings: Array, from_index: int, event_row: EventRow) -> void:
	if event_row == null:
		return
	for index: int in range(from_index, warnings.size()):
		var claim: String = "%d|%s" % [index, str(warnings[index])]
		if _warning_claimed.has(claim):
			continue
		_warning_claimed[claim] = true
		_warning_rows.append({"uid": str(event_row.get_instance_id()), "message": str(warnings[index])})


## Rewrites an event's uses of its Static locals onto the members they were hoisted to, over the
## lines the event emitted from `from_index` on. Whole-word and literal-safe (a printed sentence that
## happens to contain the name is displayed text), through the one rename the refactors already use.
static func _rewrite_static_local_uses(event_row: EventRow, lines: PackedStringArray, from_index: int) -> void:
	for local_entry: Variant in event_row.local_variables:
		if not (local_entry is LocalVariable) or not (local_entry as LocalVariable).static_local:
			continue
		var local_var: LocalVariable = local_entry as LocalVariable
		var member: String = LocalVariable.static_local_member(local_var.name)
		_rename_in_lines(lines, maxi(from_index, 0), lines.size(), local_var.name, member)


## Rewrites a variable of one event over the lines `from` to `to` (not included), read as one piece so
## a text written over several lines is a text.
static func _rename_in_lines(lines: PackedStringArray, from: int, to: int, old_name: String, new_name: String) -> void:
	var before: String = "\n".join(lines.slice(from, to))
	var after: String = EventSheetRefactor.rename_in_code(before, old_name, new_name)
	if after == before:
		return
	var index: int = from
	for line: String in after.split("\n"):
		lines[index] = line
		index += 1


## Emits one structured match branch's body (the action-lane items of a MatchCase) at `indent`, reusing the
## ordinary action codegen so a case runs actions exactly like an event body does. Returns the lines (empty
## when the case has no emittable body, so the caller can substitute `pass`). Handles ACEAction (with the
## same last-statement `await` rule the main loop uses), a verbatim RawCodeRow, and a CommentRow.
##
## THE REMOVAL GUARD IS ASKED HERE TOO, and `event_row` is why the parameter exists: a removal on a
## maybe-gone name is the same line whether it sits in the action lane or inside a match case, and a
## state machine puts its removals in the case. Guarding one and not the other would be the rule
## disagreeing with itself two lines apart in the same file.
static func _emit_match_case_body(events: Array, indent: String, node_target: String,
		event_row: EventRow = null) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for item: Variant in events:
		if item is ACEAction:
			var action: ACEAction = item as ACEAction
			var action_line: String = EventSheetActionCodegen.generate_action(action, node_target, _behavior_host_default)
			if action_line.is_empty():
				continue
			out.append_array(action.note_above_lines(indent))
			var removal_guard: String = EventForgeRemovalGuard.guard_expression(
				action, event_row, _removal_guard_facts)
			var statement_indent: String = indent
			if not removal_guard.is_empty():
				out.append(EventForgeRemovalGuard.guard_line(removal_guard, indent))
				statement_indent = indent + "\t"
			var action_lines: PackedStringArray = action_line.split("\n")
			var open_text: String = ""
			for line_index: int in action_lines.size():
				var emitted: String = action_lines[line_index]
				var line_indent: String = statement_indent if open_text.is_empty() else ""
				open_text = EventForgeValueLines.open_quote_after(emitted, open_text)
				if (action.is_awaited or action.await_call) and line_index == action_lines.size() - 1:
					emitted = "await %s" % emitted
				if line_index == action_lines.size() - 1:
					emitted += action_note_suffix(action)
				out.append(line_indent + emitted)
		elif item is RawCodeRow:
			var raw: RawCodeRow = item as RawCodeRow
			if not raw.enabled or raw.code.strip_edges().is_empty():
				continue
			for raw_line: String in raw.code.split("\n"):
				out.append(indent + raw_line)
		elif item is CommentRow:
			# Written as a comment row is everywhere else: its own marker (`## ` for a paragraph that
			# shows in the manual), and when it is off, behind OFF_CELL_PREFIX in a sheet that is its own
			# .gd (left out of any other file).
			var comment: CommentRow = item as CommentRow
			if comment.writes_a_line():
				for comment_line: String in comment.text.split("\n"):
					out.append("%s%s%s" % [indent, comment.emit_marker(), comment_line])
			elif not comment.enabled and _keeps_off_rows and not comment.text.strip_edges().is_empty():
				for comment_line: String in comment.text.split("\n"):
					out.append(indent + OFF_CELL_PREFIX + comment_line)
	return out


## The header term a condition that is off is written as, in a sheet that is its own .gd: the
## condition's own code inside a term whose answer it cannot change - `(true or <it>)` among And
## terms, `(false and <it>)` among Or terms - so the event runs exactly as if the condition were not
## there, and the lift reads the term back as the same condition, off. A condition that keeps state
## of its own (a member, a line run before the header) has nowhere to keep it and is left out.
static func _off_condition_term(condition: ACECondition, says_true: bool) -> String:
	if _keeps_state(condition):
		return ""
	var switched_on: ACECondition = condition.duplicate() as ACECondition
	switched_on.enabled = true
	var code: String = EventSheetConditionCodegen.generate_condition(switched_on, _behavior_host_default)
	if code.is_empty():
		return ""
	return ("(%s or %s)" if says_true else "(%s and %s)") % ["true" if says_true else "false", code]


## True when a condition keeps state of its own: a member, or a line run before, inside or after
## the event it gates.
static func _keeps_state(condition: ACECondition) -> bool:
	return not condition.member_declaration.is_empty() or not condition.codegen_prelude.is_empty() \
			or not condition.codegen_on_true.is_empty() or not condition.codegen_on_exit.is_empty()


## What an action's note adds to the end of its code line: two spaces and `# ` before the note (or the
## spacing the file it came from used), or nothing when the action has no note. A line break typed into
## a note is written as a space so the statement stays on its line.
static func action_note_suffix(action: ACEAction) -> String:
	if action == null:
		return ""
	var note: String = action.comment.replace("\r", "").replace("\n", " ").strip_edges()
	return "" if note.is_empty() else (ACTION_NOTE_MARKER if action.comment_marker.is_empty() else action.comment_marker) + note


## What the note on an event's condition adds to the end of its `if` line, when the file it came from
## wrote one there: the spacing it used and the words. Nothing for a note typed in the sheet, which stays
## in the sheet as it always has - only a note the lift read off a line (and so has its spacing) is
## written back. The last condition carrying one speaks for the line.
static func condition_note_suffix(event_row: EventRow) -> String:
	for index: int in range(event_row.conditions.size() - 1, -1, -1):
		var condition: ACECondition = event_row.conditions[index] as ACECondition
		if condition == null or not (condition.enabled or _keeps_off_rows) or condition.comment_marker.is_empty():
			continue
		var note: String = condition.comment.replace("\r", "").replace("\n", " ").strip_edges()
		return "" if note.is_empty() else condition.comment_marker + note
	return ""


## The text lines a generated companion writes for a comment row, each to go behind `# ` at the end of
## the file: its own lines when it is on; when it is off, nothing - except in a sheet that keeps what is
## off, where each line goes behind the `@off: ` half of OFF_CELL_PREFIX.
static func _comment_text_lines(comment: CommentRow) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if comment == null or comment.text.strip_edges().is_empty():
		return out
	if not comment.enabled and not _keeps_off_rows:
		return out
	for comment_line: String in comment.text.split("\n"):
		out.append(comment_line if comment.enabled else OFF_CELL_PREFIX.trim_prefix("# ") + comment_line)
	return out


## The lines a sheet-level comment row writes at the end of the file (it had no event below it), with
## their marker: its own lines when it is on, behind its own marker (`# `, or `## ` for a paragraph that
## shows in the manual); when it is off, nothing - except in a sheet that is its own .gd, where each line
## goes behind OFF_CELL_PREFIX, so the row stays in the file and reopens off.
static func _comment_written_lines(comment: CommentRow) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if comment == null or comment.text.strip_edges().is_empty():
		return out
	if not comment.enabled and not _keeps_off_rows:
		return out
	for comment_line: String in comment.text.split("\n"):
		out.append(comment.emit_marker() + comment_line if comment.enabled else OFF_CELL_PREFIX + comment_line)
	return out


## True when `event` is written where it sits, so a comment row above it can be written right above it: an
## event that is left out of the file has no place for one. A chained else counts: GDScript reads a note
## between an `if` block and its `else` as part of the chain, and the reading takes it back the same way.
static func _carries_comments(event: EventRow) -> bool:
	return event.enabled or _keeps_off_rows


## Writes the comment rows an event carries, each at `indent` with its own blank lines above it.
## `skip_first_blanks` is set when the first one's blank lines were already written (above the
## event's `# @group:` tag, which the comments sit under).
static func _emit_riding_comments(comments: Array, indent: String, lines: PackedStringArray, source_map: Array, skip_first_blanks: bool = false) -> void:
	var first: bool = true
	for entry: Variant in comments:
		var comment: CommentRow = entry as CommentRow
		if comment == null:
			continue
		if not (first and skip_first_blanks):
			_emit_leading_body_blanks(comment, lines)
		first = false
		if comment.writes_a_line():
			var comment_start: int = lines.size() + 1
			for comment_line: String in comment.text.split("\n"):
				lines.append("%s%s%s" % [indent, comment.emit_marker(), comment_line])
			source_map.append({"uid": str(comment.get_instance_id()), "start": comment_start, "end": lines.size(), "kind": "comment"})
		else:
			_emit_off_comment(comment, indent, lines, source_map)


## Writes a comment row that is off, in a sheet that is its own .gd, as its lines behind
## OFF_CELL_PREFIX at `indent`; nothing for one that is on or empty.
static func _emit_off_comment(comment: CommentRow, indent: String, lines: PackedStringArray, source_map: Array) -> void:
	if comment.enabled or not _keeps_off_rows or comment.text.strip_edges().is_empty():
		return
	var start: int = lines.size() + 1
	for comment_line: String in comment.text.split("\n"):
		lines.append(indent + OFF_CELL_PREFIX + comment_line)
	source_map.append({"uid": str(comment.get_instance_id()), "start": start, "end": lines.size(), "kind": "comment"})


## Emits the `for` loop headers for an event's pick filters and returns the new body depth.
## Supported per filter: collection (GROUP → get_nodes_in_group, CHILDREN → get_children,
## EXPRESSION/ARRAY → verbatim GDScript iterable), predicate_expression (iterator-scoped
## GDScript), pick_first_n. order_by is not compiled yet (warning); filter_conditions use
## host-context templates and are likewise warned - write the predicate instead.
static func _emit_pick_filters(event_row: EventRow, lines: PackedStringArray, body_depth: int, warnings: Array) -> int:
	var loop_index: int = 0
	var pick_idx: int = -1
	var event_awaits: bool = _subtree_awaits(event_row)
	for filter_entry: Variant in event_row.pick_filters:
		pick_idx += 1
		if not (filter_entry is PickFilter) or not (filter_entry as PickFilter).enabled:
			continue
		var pick: PickFilter = filter_entry as PickFilter
		var collection: String = _pick_collection_expression(pick)
		if collection.is_empty():
			warnings.append("Pick filter skipped: no collection for kind %d (set collection_value)." % pick.collection_kind)
			continue
		var iterator: String = pick.iterator_name.strip_edges()
		if iterator.is_empty():
			iterator = "item"
		var indent: String = "\t".repeat(body_depth)
		var counter_name: String = "__pick_count_%d" % loop_index
		# Budgeted For Each (frame-spreading): process a slice per frame over a persistent snapshot, then
		# resume next frame. The cursor + snapshot are class members (see _collect_stateful_members); BOTH
		# the budget/count break and the pass-restart sit at the TOP of the loop (the body is emitted by the
		# caller, so there is no after-body hook). Not yet combined with While/Repeat/order-by/pick-first-N.
		var is_budgeted: bool = pick.frame_spread_count > 0 or pick.frame_spread_budget_ms > 0.0
		var is_drain: bool = pick.collection_kind == PickFilter.CollectionKind.DRAIN_FRONT or pick.collection_kind == PickFilter.CollectionKind.DRAIN_BACK
		if is_budgeted and (pick.collection_kind == PickFilter.CollectionKind.WHILE or is_drain or pick.collection_kind == PickFilter.CollectionKind.REPEAT or not pick.order_by_expression.strip_edges().is_empty() or pick.pick_first_n > 0):
			warnings.append("Frame-spreading ignored on this loop: not yet supported with While/Repeat, order-by, or pick-first-N - emitting a normal loop.")
			is_budgeted = false
		if is_budgeted and not pick.index_name.strip_edges().is_empty():
			warnings.append("Loop index ignored on this loop: not yet supported with frame-spreading (the cursor would reset every frame).")
		if is_budgeted:
			var uid: String = "%s_%d" % [event_row.event_uid, pick_idx]
			# A budgeted loop only resumes because its trigger re-fires every frame. Warn on the common
			# footgun: a top-level event whose trigger is one-shot would process only the first slice. (A
			# sub-event has no trigger_id of its own, so it can't be checked here - that's documented.)
			if not event_row.trigger_id.is_empty() and event_row.trigger_id != "OnProcess" and event_row.trigger_id != "OnPhysicsProcess":
				warnings.append("Budgeted For Each under a one-shot trigger ('%s') only processes the first slice - drive it from On Process, or clear the frame-spread budget." % event_row.trigger_id)
			var count_lit: int = pick.frame_spread_count
			var budget_str: String = str(pick.frame_spread_budget_ms)
			lines.append("%sif __loop_cursor_%s >= __loop_items_%s.size():" % [indent, uid, uid])
			lines.append("%s\t__loop_cursor_%s = 0" % [indent, uid])
			lines.append("%sif __loop_cursor_%s == 0:" % [indent, uid])
			lines.append("%s\t__loop_items_%s = Array(%s)" % [indent, uid, collection])
			# A loop placed now declares the deadline only when it has a time limit to read it.
			if not pick.tidy_budget or pick.frame_spread_budget_ms > 0.0:
				lines.append("%svar __loop_end_%s: int = Time.get_ticks_usec() + int(%s * 1000.0)" % [indent, uid, budget_str])
			lines.append("%svar __done_%s: int = 0" % [indent, uid])
			lines.append("%swhile __loop_cursor_%s < __loop_items_%s.size():" % [indent, uid, uid])
			body_depth += 1
			indent = "\t".repeat(body_depth)
			# Break only AFTER at least one item this frame (__done > 0); otherwise a tiny ms budget that is
			# already spent at loop entry would break with the cursor unmoved and stall the pass forever.
			if not pick.tidy_budget:
				lines.append("%sif __done_%s > 0 and ((%d > 0 and __done_%s >= %d) or (%s > 0.0 and Time.get_ticks_usec() >= __loop_end_%s)):" % [indent, uid, count_lit, uid, count_lit, budget_str, uid])
			elif count_lit > 0 and pick.frame_spread_budget_ms > 0.0:
				lines.append("%sif __done_%s > 0 and (__done_%s >= %d or Time.get_ticks_usec() >= __loop_end_%s):" % [indent, uid, uid, count_lit, uid])
			elif count_lit > 0:
				lines.append("%sif __done_%s >= %d:" % [indent, uid, count_lit])
			else:
				lines.append("%sif __done_%s > 0 and Time.get_ticks_usec() >= __loop_end_%s:" % [indent, uid, uid])
			lines.append("%s\tbreak" % indent)
			lines.append("%svar %s = __loop_items_%s[__loop_cursor_%s]" % [indent, iterator, uid, uid])
			lines.append("%s__loop_cursor_%s += 1" % [indent, uid])
			lines.append("%s__done_%s += 1" % [indent, uid])
			load(FREED_GUARD_PATH).add_to_slice(lines, indent, iterator)
		else:
			# Event-sheet loop index (opt-in): a named 0-based counter - declared just above
			# the loop, bumped as the body's FIRST statement. The importer lifts this exact
			# three-line shape back into index_name, so it round-trips byte-identically. Kept
			# 0-based independently of the iterator (a Repeat over range(2, 8) still counts from
			# 0), which is what makes it the loop index counter rather than "the iterator again".
			var loop_index_name: String = pick.index_name.strip_edges()
			if not loop_index_name.is_valid_identifier():
				loop_index_name = ""
			if not loop_index_name.is_empty():
				lines.append("%svar %s: int = -1" % [indent, loop_index_name])
			if pick.pick_first_n > 0:
				lines.append("%svar %s: int = 0" % [indent, counter_name])
			if pick.collection_kind == PickFilter.CollectionKind.WHILE:
				# While loops reuse the picking pipeline (predicate/first-N still apply).
				lines.append_array(_header_as_written(event_row, "%swhile %s:" % [indent, collection], indent))
			elif is_drain:
				# A drain loop takes each item off the list as it uses it: the loop runs while the list has
				# something in it, and its first statement is the take. Items pushed while it runs are handled
				# too, and the list is empty when it ends.
				lines.append("%swhile not %s.is_empty():" % [indent, collection])
			else:
				# Ordered picking (pick nearest/furthest): sort a copy by the order
				# expression (written in terms of the iterator) before looping.
				if not pick.order_by_expression.strip_edges().is_empty():
					var sorted_name: String = "__pick_sorted_%d" % loop_index
					var iterator_regex: RegEx = RegEx.new()
					iterator_regex.compile("\\b%s\\b" % iterator)
					var key_a: String = iterator_regex.sub(pick.order_by_expression.strip_edges(), "__pick_a", true)
					var key_b: String = iterator_regex.sub(pick.order_by_expression.strip_edges(), "__pick_b", true)
					lines.append("%svar %s: Array = Array(%s)" % [indent, sorted_name, collection])
					lines.append("%s%s.sort_custom(func(__pick_a, __pick_b): return (%s) %s (%s))" % [indent, sorted_name, key_a, ">" if pick.order_descending else "<", key_b])
					collection = sorted_name
				lines.append_array(_header_as_written(event_row, "%sfor %s in %s:" % [indent, iterator, collection], indent))
			body_depth += 1
			indent = "\t".repeat(body_depth)
			if not loop_index_name.is_empty():
				lines.append("%s%s += 1" % [indent, loop_index_name])
			if is_drain:
				var taken_type: String = pick.iterator_type.strip_edges()
				lines.append("%svar %s%s = %s.%s()" % [indent, iterator, (": " + taken_type) if not taken_type.is_empty() else "",
					collection, "pop_front" if pick.collection_kind == PickFilter.CollectionKind.DRAIN_FRONT else "pop_back"])
			# Unpick-on-free: an awaiting body skips an item freed while it was suspended. One flat line,
			# which the lift reads back as part of the loop.
			# Only `for <iterator> in <collection>` gets it: a `while` has no loop variable, a repeat ints.
			var guards_iterator: bool = pick.collection_kind != PickFilter.CollectionKind.WHILE \
				and not is_drain \
				and pick.collection_kind != PickFilter.CollectionKind.REPEAT \
				and iterator.is_valid_identifier()
			if event_awaits and guards_iterator:
				load(FREED_GUARD_PATH).add(lines, pick, indent, iterator)
		var predicate: String = pick.predicate_expression.strip_edges()
		if not predicate.is_empty():
			lines.append(_skip_unless_line(indent, predicate, pick.filter_flipped))
			lines.append("%s\tcontinue" % indent)
		var filter_guard: String = _compile_filter_conditions(pick, iterator)
		if not filter_guard.is_empty():
			# A filter placed now whose guard is one condition has no brackets of its own around it, so it
			# never writes `not ((a > b))`; a guard of several conditions keeps the brackets that group them.
			var single_part: String = _unwrapped_single_part(filter_guard) if pick.filter_flipped else ""
			if single_part.is_empty():
				lines.append("%sif not (%s):" % [indent, filter_guard])
			else:
				lines.append(_skip_unless_line(indent, single_part, true))
			lines.append("%s\tcontinue" % indent)
		if not is_budgeted and pick.pick_first_n > 0:
			lines.append("%s%s += 1" % [indent, counter_name])
			lines.append("%sif %s > %d:" % [indent, counter_name, pick.pick_first_n])
			lines.append("%s\tbreak" % indent)
		loop_index += 1
	return body_depth


## True when every event that shares one handler asks for the short `$Name` connect line.
static func _all_connect_short(events: Array) -> bool:
	for event: Variant in events:
		if not (event is EventRow) or not (event as EventRow).connect_short:
			return false
	return not events.is_empty()


## The line that skips an item unless `test` holds. A row placed now (`flipped`) whose test is one plain
## comparison writes the comparison it means, `if star.y <= 560.0:`; every other test keeps the
## `if not (...)` it always had. The flip is the one the condition rows already make for an inverted
## comparison, so a NaN reads the way it does there.
static func _skip_unless_line(indent: String, test: String, flipped: bool) -> String:
	if flipped:
		var opposite: String = _opposite_plain_comparison(test)
		if not opposite.is_empty():
			return "%sif %s:" % [indent, opposite]
	return "%sif not (%s):" % [indent, test]


## `a op b` with plain operands (a name, a dotted path or a number) turned into the opposite comparison,
## or "" when the text is anything else.
static func _opposite_plain_comparison(text: String) -> String:
	if _plain_comparison_re == null:
		var operand: String = "([A-Za-z_][A-Za-z0-9_.]*|-?[0-9]+(?:\\.[0-9]+)?)"
		_plain_comparison_re = RegEx.create_from_string("^%s (<=|>=|==|!=|<|>) %s$" % [operand, operand])
	var hit: RegExMatch = _plain_comparison_re.search(text.strip_edges())
	if hit == null:
		return ""
	var opposite: String = EventForgeACEFactory.opposite_operator(hit.get_string(2))
	if opposite.is_empty():
		return ""
	return "%s %s %s" % [hit.get_string(1), opposite, hit.get_string(3)]


## The text inside one pair of brackets that wraps the whole of `guard` (`(a > b)` gives `a > b`), or ""
## when the brackets close before the end (`(a) and (b)`) or there are none. Brackets inside a string are
## not counted.
static func _unwrapped_single_part(guard: String) -> String:
	if not guard.begins_with("(") or not guard.ends_with(")"):
		return ""
	var depth: int = 0
	var quote: String = ""
	var index: int = -1
	while index < guard.length() - 1:
		index += 1
		var letter: String = guard[index]
		if not quote.is_empty():
			if letter == "\\":
				index += 1
			elif letter == quote:
				quote = ""
			continue
		if letter == "\"" or letter == "'":
			quote = letter
		elif letter == "(":
			depth += 1
		elif letter == ")":
			depth -= 1
			if depth == 0 and index < guard.length() - 1:
				return ""
	return guard.substr(1, guard.length() - 2) if depth == 0 else ""


## Whether an event's body (actions, raw blocks, sub-events) contains an await - i.e. the
## handler can suspend mid-loop and picked objects may be freed before it resumes. Checks
## the baked template AND the builtin coroutine ids: a lifted builtin action carries only
## its ace_id (the template re-resolves at emit), so the id list is load-bearing here.
##
## It is one of THREE lists of the same ids, and they have to agree: the Doctor's
## COROUTINE_ACE_IDS warns about one under a per-frame trigger, and the row builder's
## `action_awaits` draws the hourglass on the canvas. A row added to two of them and not
## the third suspends the handler without saying so anywhere a reader looks.
##
## THE LIST IS FOR ONE CASE ONLY: a LIFTED builtin action, which carries its ace_id and no baked
## template (the template re-resolves at emit). Every other awaiting row is already answered by the
## template beside the id, because all three readers ask the template first - so a pack verb, a
## custom ACE and a row a picker applied never belong here, and adding one buys nothing.
const _COROUTINE_ACE_IDS: Array[String] = ["Wait", "AwaitSignal", "AwaitNextFrame", "AwaitIfOverBudget", "ViewSaveStill", "tween_along_and_wait", "play_and_wait"]


static func _subtree_awaits(event_row: EventRow) -> bool:
	for action_item: Variant in event_row.actions:
		if action_item is ACEAction:
			var action: ACEAction = action_item as ACEAction
			if action.is_awaited or action.await_call or action.codegen_template.contains("await ") or _COROUTINE_ACE_IDS.has(action.ace_id):
				return true
		elif action_item is RawCodeRow and (action_item as RawCodeRow).code.contains("await "):
			return true
	for sub: Variant in event_row.sub_events:
		if sub is EventRow and _subtree_awaits(sub as EventRow):
			return true
	return false


## True when any row under `events` (sub-events, at any depth) brackets undoable rows of its own.
static func _subtree_has_undoable(events: Array) -> bool:
	for sub: Variant in events:
		if not (sub is EventRow):
			continue
		if (sub as EventRow).actions.any(func(item: Variant) -> bool: return EventForgeUndoableEdits.is_undoable(item)):
			return true
		if _subtree_has_undoable((sub as EventRow).sub_events):
			return true
	return false


## Compiles a pick filter's structured conditions into one iterator-scoped boolean guard.
## Node-typed conditions are called on the picked instance ({iterator}.<expr>); global
## templates (Input.*, variable compares) stay as-is. AND (filter_mode 0) or OR (1).
static func _compile_filter_conditions(pick: PickFilter, iterator: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for entry: Variant in pick.filter_conditions:
		if not (entry is ACECondition) or not (entry as ACECondition).enabled:
			continue
		var cond: ACECondition = entry as ACECondition
		var base: String = _condition_base_expr(cond)
		if base.strip_edges().is_empty():
			continue
		# An inverted comparison flips its operator instead of wearing a `not (...)`, exactly as it
		# does in an event header (EventSheetConditionCodegen). "" whenever the condition is not the plain
		# `{a} {op} {b}` shape, which is what keeps every other inverted filter term wrapped.
		var flipped: String = _flipped_condition_expr(cond) if cond.negated else ""
		var inverted: bool = cond.negated and flipped.is_empty()
		if not flipped.is_empty():
			base = flipped
		if _condition_is_node_scoped(cond):
			base = "%s.%s" % [iterator, base]
		var part: String = "not (%s)" % base if inverted else base
		parts.append("(%s)" % part)
	if parts.is_empty():
		return ""
	var joiner: String = " or " if pick.filter_mode == 1 else " and "
	return joiner.join(parts)


## The condition's boolean template with params applied, WITHOUT negation (so a node scope
## can be inserted before the `not`). Mirrors EventSheetConditionCodegen.generate_condition lookup.
static func _condition_base_expr(condition: ACECondition) -> String:
	var template: String = condition.codegen_template.strip_edges()
	if template.is_empty():
		var descriptor: ACEDescriptor = ACERegistry.find_descriptor(condition.provider_id, condition.ace_id)
		if descriptor == null:
			return ""
		template = descriptor.codegen_template
	var params: Dictionary = condition.params if not condition.params.is_empty() else condition.parameters
	return EventSheetActionCodegen._apply_template(template, params)


## The same expression with the comparison operator flipped to its opposite, or "" when the condition
## is not the plain `{a} {op} {b}` shape - or when it was lifted from a file that wrote the long
## spelling, which re-emits the words its own file has. The short spelling of an inverted comparison.
static func _flipped_condition_expr(condition: ACECondition) -> String:
	if condition.negation_wrapped:
		return ""
	var template: String = condition.codegen_template.strip_edges()
	if template.is_empty():
		var descriptor: ACEDescriptor = ACERegistry.find_descriptor(condition.provider_id, condition.ace_id)
		if descriptor == null:
			return ""
		template = descriptor.codegen_template
	var params: Dictionary = condition.params if not condition.params.is_empty() else condition.parameters
	var flipped: Dictionary = EventForgeACEFactory.flipped_comparison_params(template, params)
	return "" if flipped.is_empty() else EventSheetActionCodegen._apply_template(template, flipped)


## The GDScript a condition compiles to, negation aside - the editor's readers use it to recognize
## shapes no single template names, like the input-event type test a handler branches on. Public
## because reading a row must never have to guess at what the row will emit.
static func condition_source_text(condition: ACECondition) -> String:
	return _condition_base_expr(condition) if condition != null else ""


## True when a condition targets the implicit node (node_type set), so in a pick loop it
## must be scoped to the picked instance. Resolves node_type via the registry; a custom/addon
## condition carrying ONLY a baked codegen_template with no findable descriptor is treated as
## non-node-scoped (its base expression still compiles, it just isn't iterator-prefixed).
## Builtins + registered addons - the common case - resolve correctly.
static func _condition_is_node_scoped(condition: ACECondition) -> bool:
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor(condition.provider_id, condition.ace_id)
	return descriptor != null and not descriptor.node_type.strip_edges().is_empty()


## The GDScript iterable a pick filter loops over ("" = unsupported configuration).
static func _pick_collection_expression(pick: PickFilter) -> String:
	var value: String = pick.collection_value.strip_edges()
	if value.is_empty():
		value = pick.source_expression.strip_edges()
	match pick.collection_kind:
		PickFilter.CollectionKind.REPEAT:
			return "range(%s)" % value
		PickFilter.CollectionKind.WHILE:
			return value
		PickFilter.CollectionKind.GROUP:
			return "get_tree().get_nodes_in_group(\"%s\")" % value if not value.is_empty() else ""
		PickFilter.CollectionKind.CHILDREN:
			return "get_children()"
		PickFilter.CollectionKind.EXPRESSION, PickFilter.CollectionKind.ARRAY:
			return value
		_:
			# NODE_PATH_ARRAY / NODE_TREE / CUSTOM: honor an explicit expression, else skip.
			return value


## Indents a sibling GDScript block's lines for `depth`. Imported code already carries its
## own leading tab (function bodies arrive pre-indented for depth 1), while code written in
## the block editor is flat - detect which and prepend accordingly so both emit correctly.
static func _indent_raw_lines(code: String, depth: int) -> PackedStringArray:
	var raw_lines: PackedStringArray = code.split("\n")
	var self_indented: bool = false
	for raw_line: String in raw_lines:
		if not raw_line.strip_edges().is_empty():
			self_indented = raw_line.begins_with("\t")
			break
	var prefix: String = "\t".repeat(depth - 1 if self_indented else depth)
	var output: PackedStringArray = PackedStringArray()
	for raw_line: String in raw_lines:
		output.append(prefix + raw_line if not raw_line.strip_edges().is_empty() else raw_line)
	return output


## The lines above a function: its description, its `@ace_*` words and its code annotations. In a file whose
## annotations are one-hash comments the words come first and the `##` description sits directly above the
## function, which is where Godot reads documentation from (one ordinary comment between the two would drop
## it); in a two-hash file the description leads, as it always has.
static func _emit_function_head(event_function: EventFunction, sheet: EventSheetResource, lines: PackedStringArray, leave_out_repeats: bool) -> void:
	if EventSheetAnnotationLine.intends_hash(sheet):
		_emit_expose_annotations(event_function, sheet, lines, leave_out_repeats)
		_emit_function_doc_comment(event_function, lines)
	else:
		_emit_function_doc_comment(event_function, lines)
		_emit_expose_annotations(event_function, sheet, lines, leave_out_repeats)
	_emit_function_annotation_prefix(event_function, lines)


## Emits the `@ace_*` annotation block above an exposed sheet function. The annotations are
## parsed back by EventSheetSemanticAnalyzer when the compiled script is registered as a
## provider (drop it into res://eventsheet_addons/), publishing the function as an ACE in
## every sheet - the sheet → script → addon loop behaviors and custom nodes build on.
## Emits the function's Godot doc comment (the plain `##` block) ABOVE everything else - the topmost lines,
## matching Godot's convention that a member's doc comment sits directly above it (and above annotations).
## A blank stored line emits a bare `##`. Empty doc_comment emits nothing, so existing output is unchanged.
static func _emit_function_doc_comment(event_function: EventFunction, lines: PackedStringArray) -> void:
	if event_function.doc_comment.strip_edges().is_empty():
		return
	for doc_line: String in event_function.doc_comment.split("\n"):
		lines.append("##" if doc_line.is_empty() else "## %s" % doc_line)


## Emits any verbatim GDScript annotation lines (`@rpc(...)`, `@warning_ignore(...)`, ...) carried on the
## function, between the `## @ace_*` block and the `func` header. Empty for every function without them, so
## existing output is byte-unchanged.
static func _emit_function_annotation_prefix(event_function: EventFunction, lines: PackedStringArray) -> void:
	for annotation_line: String in event_function.annotation_lines:
		lines.append(annotation_line)


## `leave_out_repeats` (a sheet built from rows, never one opened from a file) leaves out a member's icon and
## category line when the class above it already says the same, because the reader gives a member the class's
## own when it has none. An opened file keeps every line it has, so saving it untouched moves nothing.
static func _emit_expose_annotations(event_function: EventFunction, sheet: EventSheetResource, lines: PackedStringArray, leave_out_repeats: bool = false) -> void:
	var class_category: String = sheet.addon_category.strip_edges() if not sheet.custom_class_name.strip_edges().is_empty() else ""
	var class_has_icon: bool = not sheet.custom_class_name.strip_edges().is_empty() and not sheet.custom_class_icon.strip_edges().is_empty()
	if event_function.lifted_unannotated:
		# Reverse-lifted from a hand-written helper with no annotation block - the source had no
		# `## @ace_hidden`, so emit none (keeps the opened .gd byte-identical on save).
		return
	if not event_function.expose_as_ace:
		# Reflection publishes any public method of a provider script, so unexposed sheet
		# functions are explicitly hidden - expose_as_ace is the single publication switch.
		lines.append("## @ace_hidden")
		return
	# Three-way expose: the return type picks the directive - void = action, bool = condition, any
	# other value = expression (one method → one ACE, so exactly ONE directive). The shared
	# @ace_codegen_template ($Class.fn(args)) serves all three: a method call returning bool/value is a
	# valid condition/expression. The lifter re-derives the type from the return type on round-trip.
	# A looping verb names its iterator instead: it sits with the conditions whatever it returns.
	if not event_function.looping_iterator.is_empty():
		lines.append("## @ace_looping(%s)" % event_function.looping_iterator)
	else:
		match event_function.return_type:
			TYPE_NIL:
				lines.append("## @ace_action")
			TYPE_BOOL:
				lines.append("## @ace_condition")
			_:
				lines.append("## @ace_expression")
	# Featured rides directly on the expose directive (starred + bold in the picker).
	if event_function.featured:
		lines.append("## @ace_featured")
	var display_name: String = event_function.ace_display_name.strip_edges()
	if not display_name.is_empty():
		lines.append("## @ace_name(\"%s\")" % display_name)
	var category: String = event_function.ace_category.strip_edges()
	if not category.is_empty() and not (leave_out_repeats and category == class_category):
		lines.append("## @ace_category(\"%s\")" % category)
	if not event_function.description.strip_edges().is_empty():
		lines.append("## @ace_description(\"%s\")" % event_function.description.strip_edges())
	# Where the newer spelling of this verb lives, when it has been superseded - said right after what
	# it does, because "and this is what to write now" is the next thing a reader wants. Keys are
	# sorted so the line is the same on every machine.
	var forwarding: String = _successor_annotation(event_function)
	if not forwarding.is_empty():
		lines.append(forwarding)
	# A readable sentence for the row (and the picker), with {param} slots - emitted right after the
	# description so the block round-trips in a stable order.
	if not event_function.display_template.strip_edges().is_empty():
		lines.append("## @ace_display_template(\"%s\")" % event_function.display_template.strip_edges())
	# The spellings this verb is written as by hand, in the order the author wrote them - right after
	# the sentence, because both are about how the verb READS rather than what it emits.
	for lift_example: String in event_function.lift_examples:
		if not lift_example.strip_edges().is_empty():
			lines.append("## @ace_lift_example(\"%s\")" % lift_example.strip_edges())
	# Param dropdowns, widget hints, starting values and help text ship as annotations the provider
	# scanner reads back - without these the picker loses the combos a builder declared.
	for annotated_param in event_function.params:
		if annotated_param is ACEParam:
			lines.append_array(_param_annotation_lines(annotated_param as ACEParam))
	# The sheet's icon flows to the published ACE (one icon, set once, shown everywhere).
	if not sheet.custom_class_icon.strip_edges().is_empty():
		if not (leave_out_repeats and class_has_icon):
			lines.append("## @ace_icon(\"%s\")" % sheet.custom_class_icon.strip_edges())
	elif not event_function.ace_icon.is_empty():
		lines.append("## @ace_icon(\"%s\")" % event_function.ace_icon)
	# The opened file wrote no call line (its pack builder derives one), so none is written back.
	if event_function.no_codegen_annotation:
		return
	# Default codegen template so consumer sheets compile a direct call: behaviors are
	# child nodes (default node name = class name) → `$Class.fn({args})`; custom-node /
	# plain sheets expose self methods → `fn({args})`. Authors can refine via re-annotation.
	var argument_tokens: PackedStringArray = PackedStringArray()
	for param in event_function.params:
		if param is ACEParam and not (param as ACEParam).id.strip_edges().is_empty():
			argument_tokens.append("{%s}" % (param as ACEParam).id)
	# A template that is not of the prefix + call shape (kept verbatim from an opened file) wins outright.
	if not event_function.codegen_template_override.strip_edges().is_empty():
		lines.append("## @ace_codegen_template(\"%s\")" % event_function.codegen_template_override)
		return
	var call_prefix: String = ""
	if event_function.codegen_prefix_known:
		# The opened file's own prefix (`Quests.`, `BigNumber.`, `$FPSController.`): a pack read outside
		# its project cannot re-derive an autoload or static address, so the source's is authoritative.
		call_prefix = event_function.codegen_call_prefix
	elif sheet.behavior_mode and not sheet.custom_class_name.strip_edges().is_empty():
		call_prefix = "$%s." % sheet.custom_class_name.strip_edges()
	elif not sheet.autoload_singleton_name().is_empty():
		# Singletons are addressed by their autoload name - works from every scene,
		# no node paths (the whole point of an autoload).
		call_prefix = "%s." % sheet.autoload_singleton_name()
	lines.append("## @ace_codegen_template(\"%s%s(%s)\")" % [call_prefix, event_function.function_name, ", ".join(argument_tokens)])


## One published verb's forwarding address as the single line the file carries, or "" when the verb
## has not been superseded:
##   ## @ace_succeeded_by(Core::GoToState, renames: next=state, defaults: seconds=1.0)
## The two lists are |-separated so commas keep separating the sections, and both are written in
## sorted key order - emission is deterministic, so two machines compiling the same sheet write the
## same byte. A section with nothing in it is left off entirely rather than written empty.
static func _successor_annotation(event_function: EventFunction) -> String:
	var successor_id: String = event_function.successor_ace_id.strip_edges()
	if successor_id.is_empty():
		return ""
	var parts: PackedStringArray = PackedStringArray([successor_id])
	var renames: String = _successor_pairs(event_function.successor_param_renames)
	if not renames.is_empty():
		parts.append("renames: %s" % renames)
	var defaults: String = _successor_pairs(event_function.successor_param_defaults)
	if not defaults.is_empty():
		parts.append("defaults: %s" % defaults)
	return "## @ace_succeeded_by(%s)" % ", ".join(parts)


## One half of that line - `a=b|c=d`, keys sorted - or "" for an empty map.
static func _successor_pairs(pairs: Dictionary) -> String:
	var names: PackedStringArray = PackedStringArray()
	for name: Variant in pairs.keys():
		names.append(str(name))
	names.sort()
	var written: PackedStringArray = PackedStringArray()
	for name: String in names:
		written.append("%s=%s" % [name, str(pairs[name])])
	return "|".join(written)


## The annotation line(s) ONE ACE parameter ships as.
##
## TWO SPELLINGS, and which one a parameter gets is decided by whether it has anything to say that
## the older pair of lines cannot carry. `@ace_param_options` and `@ace_param_hint` hold exactly a
## dropdown and a widget hint, so a parameter that has only those goes on writing them - which is
## what keeps every pack that never described a parameter emitting byte-identically.
##
## A parameter carrying its own HELP TEXT is written as the one-line combined form instead, because
## that is the only spelling either reader has for a per-parameter description - and, once it is
## being written, for the STARTING VALUE the picker shows the moment a row is dropped. Without it a
## builder's default was authoring-time metadata that never reached the emitted pack, so a dropped
## row opened at type-zero: an empty name, a strength of nothing, a transition with no shape.
##
## The key order is fixed - hint, options, autocomplete, default, desc - so the same parameter always
## renders the same line, which is what a pack's byte-exact reopen rests on.
static func _param_annotation_lines(ace_param: ACEParam) -> PackedStringArray:
	var written: PackedStringArray = PackedStringArray()
	var option_texts: PackedStringArray = PackedStringArray()
	for option_value in ace_param.options:
		option_texts.append(_param_option_text(option_value))
	var help: String = ace_param.description.strip_edges()
	if help.is_empty():
		help = ace_param.desc.strip_edges()
	var hint: String = ace_param.hint.strip_edges()
	if help.is_empty():
		if not option_texts.is_empty():
			written.append("## @ace_param_options(%s %s)" % [ace_param.id, ", ".join(option_texts)])
		if not hint.is_empty():
			written.append("## @ace_param_hint(%s %s)" % [ace_param.id, hint])
		return written
	var parts: PackedStringArray = PackedStringArray()
	if not hint.is_empty():
		parts.append("hint: %s" % hint)
	if not option_texts.is_empty():
		parts.append("options: %s" % "|".join(option_texts))
	if not ace_param.autocomplete.is_empty():
		parts.append("autocomplete: %s" % "|".join(ace_param.autocomplete))
	var starting_value: String = str(ace_param.default_value).strip_edges()
	var desc_part: String = "desc: \"%s\"" % help
	var default_part: String = _param_default_part(ace_param.id, parts, desc_part,
		starting_value, ace_param.default_spelling)
	if not default_part.is_empty():
		parts.append(default_part)
	parts.append(desc_part)
	written.append("## @ace_param(%s, %s)" % [ace_param.id, ", ".join(parts)])
	return written


## The starting-value half of an `@ace_param` line - the one key that has to say WHICH KIND of
## value it carries, because the two kinds reach the emitted call by different routes.
##
## A row's starting value is text a field holds; whether that text needs quotes is decided by the
## verb's own template, and only the author knows which way round it is. `moment({moment_name})`
## inserts the value AS CODE, so the value has to be `"impact"`, quotes and all. `add_post_effect(
## "{called}", ...)` quotes the slot itself, so the value is the bare word `vignette`. The plain
## `default:` key cannot tell those apart - both annotation readers trim one surrounding quote pair
## off it, so a quoted value arrives bare, and an empty one is never written at all. That is one
## defect wearing two faces: a row that emitted `moment(impact, 1)` - an undefined identifier - and
## a row that emitted four quote characters where a name belonged.
##
## So the kind is SPELLED, in one of three keys, and the param remembers which key it was read from
## (`ACEParam.default_spelling`) so the line is written back exactly as it was found:
##   `default: <text>`      the shorthand every shipped line uses, unchanged in both directions. Read
##                          as a word, one surrounding quote pair trimmed; an empty one writes
##                          nothing, which leaves the method's own GDScript default in charge.
##   `default_word: <text>` a word, said out loud. Quoted here only when bare would be misread - when
##                          it is EMPTY (which `default:` drops), when it holds the comma the spec
##                          splits on, or when it wears quotes of its own that the trim would eat.
##   `default_code: <expr>` GDScript, taken verbatim by both readers. `"impact"` keeps its quotes;
##                          `Vector2(1, 1)` and `""` mean themselves.
##
## NO SHAPE IS ASSUMED TO READ BACK. Those rules are a PREFERENCE, not a proof, and two shapes proved
## them wrong: a word ending in one unbalanced quote (`abc"`) and a word hiding a comma between a
## balanced inner pair (`say "hi, there"`) each wrote a line that came back as something else and took
## the help text beside it with them. So the emitter reads its OWN line back before shipping it - see
## `_param_default_part`, which tries the preferred form, then the other form of the same key, and
## drops the default with a warning if neither reads back. A word that both begins with a quote AND
## holds a comma is usually the one that lands there.
static func _param_default_text(starting_value: String, spelling: String) -> String:
	if spelling == "code":
		return "default_code: %s" % starting_value
	if spelling == "word":
		return "default_word: %s" % _param_word_text(starting_value)
	if starting_value.is_empty():
		return ""
	return "default: %s" % starting_value


## One word in the form both annotation readers USUALLY give straight back: quoted when bare would be
## misread - empty, holding a comma, or wearing its own quotes - and bare otherwise, which is what
## every word a pack ships today already is. It is the first thing tried, never the last word on it:
## `_param_default_part` proves the line this produces and falls back to the other form when it fails.
static func _param_word_text(word: String) -> String:
	if word.is_empty() or word.contains(",") or word.begins_with("\""):
		return "\"%s\"" % word
	return word


## The starting-value part of an `@ace_param` line, PROVED against the readers' own split before it
## is written - or dropped, loudly, when no spelling of it reads back.
##
## Writing a line is only half of the promise. The other half is that the line comes back: the two
## readers split it on commas outside quotes and brackets, so a value carrying an unbalanced quote
## rewrites where every later segment begins. `default_word: abc"` opens the quote and never closes
## it, so the `, desc: "..."` after it is read as more of the value and the parameter's help text
## stops existing; `default_word: "say "hi, there""` - the protective pair the rules above add -
## closes before the comma and splits the line in half, while the same word written BARE reads back
## perfectly. Which way round it goes cannot be worked out by looking at the word, so it is not
## guessed: both forms are written out, read back through `SpecText`, and the first one that
## reproduces the value is the one shipped.
##
## When neither does, the default is DROPPED and a warning names the parameter. That is the smaller
## loss by a long way: a line that does not read back is a line the compiler cannot reproduce, and a
## verb whose annotation block fails the byte gate degrades to a block of raw code in every sheet
## that opens it. One starting value goes missing instead of a whole verb.
##
## A line that does not read back even with NO default is left exactly as it was: the fault is
## somewhere else on it (an odd quote in the help text, say), dropping the default would not fix it,
## and quietly changing an unrelated line is not this function's business.
static func _param_default_part(param_id: String, leading_parts: PackedStringArray, desc_part: String,
		starting_value: String, spelling: String) -> String:
	var candidates: PackedStringArray = _param_default_candidates(starting_value, spelling)
	if candidates.is_empty():
		return ""
	for candidate: String in candidates:
		if _spec_reads_default_back(param_id, leading_parts, candidate, desc_part,
				starting_value, spelling):
			return candidate
	if not _spec_segments_align(param_id, leading_parts, "", desc_part):
		return candidates[0]
	push_warning(("EventSheets: the starting value for parameter '%s' cannot be written as an " +
		"@ace_param line that reads back (it is \"%s\"), so the parameter ships without one. " +
		"A word that both begins with a quote and holds a comma is the usual cause.")
		% [param_id, starting_value])
	return ""


## The forms one starting value may be written as, most preferred first. Code has exactly one - the
## value IS GDScript, and quoting it would change what it means - so a `default_code:` that does not
## read back has nowhere else to go. A word and the shorthand each have two, because both readers
## take one surrounding pair of quotes off either of them: bare and quoted mean the same value, and
## only the line around them decides which one survives the split.
static func _param_default_candidates(starting_value: String, spelling: String) -> PackedStringArray:
	if spelling == "code" and starting_value.is_empty():
		# `default_code:` with nothing after it is not an empty value, it is a slot that inserts
		# NOTHING - a row dropped at its defaults would emit `moment(, 1)`, which does not parse. The
		# empty things an author can actually mean each have a spelling: `default_code: ""` is the
		# empty string literal, and `default_word: ""` is the cleared box on a slot the template
		# quotes itself.
		push_warning(("EventSheets: a parameter asks for `default_code:` with no code in it, which " +
			"would write a slot that inserts nothing, so it ships without a starting value. Write " +
			"`default_code: \"\"` for the empty string, or `default_word: \"\"` for an empty word."))
		return PackedStringArray()
	var preferred: String = _param_default_text(starting_value, spelling)
	if preferred.is_empty():
		return PackedStringArray()
	if spelling == "code":
		return PackedStringArray([preferred])
	var key: String = "default_word" if spelling == "word" else "default"
	var bare: String = "%s: %s" % [key, starting_value]
	var quoted: String = "%s: \"%s\"" % [key, starting_value]
	return PackedStringArray([preferred, quoted if preferred == bare else bare])


## True when the line these parts make splits back into exactly these parts AND hands the default
## segment back as the value it was written from - the reader's own split, and the reader's own rule
## for the key that was used, so this can never be a second opinion about either.
static func _spec_reads_default_back(param_id: String, leading_parts: PackedStringArray,
		default_part: String, desc_part: String, starting_value: String, spelling: String) -> bool:
	if not _spec_segments_align(param_id, leading_parts, default_part, desc_part):
		return false
	var value: String = default_part.substr(default_part.find(":") + 1).strip_edges()
	# `default_code:` is taken verbatim by both readers; the other two keys lose one quote pair.
	if spelling != "code":
		value = SpecText.unquoted_once(value)
	return value == starting_value


## True when the `@ace_param` line these parts make splits back into exactly these parts. A part that
## rewrites where the next one begins - an unbalanced quote, a comma outside every quote and bracket -
## fails here, which is the whole question being asked.
static func _spec_segments_align(param_id: String, leading_parts: PackedStringArray,
		default_part: String, desc_part: String) -> bool:
	var parts: PackedStringArray = PackedStringArray()
	parts.append_array(leading_parts)
	if not default_part.is_empty():
		parts.append(default_part)
	# The stub writer reaches this with no desc part at all - it writes a line for a parameter whose
	# help cannot ride one - and an empty segment is not a part of the line being proved.
	if not desc_part.is_empty():
		parts.append(desc_part)
	var segments: PackedStringArray = SpecText.split_outside_quotes(
		"%s, %s" % [param_id, ", ".join(parts)], ",")
	if segments.size() != parts.size() + 1 or segments[0].strip_edges() != param_id:
		return false
	for index: int in range(parts.size()):
		if segments[index + 1].strip_edges() != parts[index]:
			return false
	return true


## One dropdown option, in the form the provider scanner reads back out of the emitted pack.
##
## A `{"key", "label"}` option becomes `key=Label`, so the dropdown READS as English while
## INSERTING the real token. Plain string options stay bare, which is what keeps every pack that
## never labeled its options emitting byte-identically. str()-ing the dict instead baked raw
## GDScript into the annotation, and since the scanner splits that list on commas, one labeled
## option came back as several broken ones.
##
## A key that contains a separator ships QUOTED - `"<="=<= (at most)` - so the scanner can tell
## where it ends. Every comparison operator needs this: the split is on the first `=`, so a bare
## `>==>= (at least)` would come back as key `>`.
##
## Labels have no such escape (the entry itself is comma delimited), so a label containing a comma
## degrades to its bare key rather than emitting an annotation that parses into garbage: the
## dropdown still offers the right value, it just loses the prettier wording.
##
## An EMPTY key ships quoted for the same reason: written bare it is nothing at all, so
## `options: |audio|camera` came back from the scanner as the six words after the gap and the
## "or leave it empty" entry the list was offering silently stopped existing. `""|audio|camera`
## is the same list with its first entry still in it.
static func _param_option_text(option_value: Variant) -> String:
	if not option_value is Dictionary:
		var plain: String = str(option_value)
		return "\"\"" if plain.is_empty() else plain
	var pair: Dictionary = option_value as Dictionary
	var key: String = str(pair.get("key", ""))
	var label: String = str(pair.get("label", key))
	var key_text: String = key
	if key.is_empty() or key.contains("=") or key.contains(",") or key.contains("|") or key.begins_with("\""):
		key_text = "\"%s\"" % key
	if label == key or label.is_empty() or label.contains(","):
		return key_text
	return "%s=%s" % [key_text, label]


## True when the lines from `from_index` on carry at least one real STATEMENT, not just comments and
## blanks. GDScript needs a statement after a `:` - a body of nothing but comment rows is a parse
## error, so "did this body emit anything" has to be asked of the statements, never of the line
## count. An imported sheet is exactly where this bites: a row nobody could spell keeps its original
## words as a comment, and an event whose every action was such a row would otherwise write a
## headed block with no body at all.
static func _has_statement(lines: PackedStringArray, from_index: int) -> bool:
	for index: int in range(max(from_index, 0), lines.size()):
		var stripped: String = lines[index].strip_edges()
		if not stripped.is_empty() and not stripped.begins_with("#"):
			return true
	return false


## A handler head the lift kept from the file it read. One the lift found spelled the compiler's way -
## every parameter its body did not read already underscored - is spelled again against the body it
## has now, so an event that starts reading `body` gets `body` back; any other is the author's own
## spelling and is written exactly as it was read.
static func _source_trigger_header(event: EventRow, source_header: String) -> String:
	if event != null and bool(event.get_meta(UNUSED_PARAMS_SPELLED_META, false)):
		return UnusedParams.mark(source_header)
	return source_header


## The stub emitted for a function whose body has no rows yet ("published before implemented").
## `pass` only parses for void - a bool/typed function needs a type-correct `return <default>` or the
## whole generated script fails to load, taking every OTHER verb on the sheet down with it.
static func _empty_function_stub(event_function: EventFunction) -> String:
	# No return annotation at all: the function may return anything or nothing, so `pass` is the
	# only stub that is both correct and what the source would have written.
	if event_function.no_return_annotation:
		return "\tpass"
	# A named (custom/engine class) return can't be defaulted structurally - null parses for any
	# object/collection type, so a bodiless helper with a named return still loads.
	# `void` spelled as a name is still void, and a void function that returns a value does not parse.
	var named_return: String = event_function.return_type_name.strip_edges()
	if named_return == "void":
		return "\tpass"
	if not named_return.is_empty():
		return "\treturn null"
	match event_function.return_type:
		TYPE_NIL:
			return "\tpass"
		TYPE_BOOL:
			return "\treturn false"
		TYPE_INT:
			return "\treturn 0"
		TYPE_FLOAT:
			return "\treturn 0.0"
		TYPE_STRING:
			return "\treturn \"\""
		TYPE_VECTOR2:
			return "\treturn Vector2.ZERO"
		TYPE_VECTOR3:
			return "\treturn Vector3.ZERO"
		_:
			# Variant (TYPE_MAX sentinel) and any other typed return: null is assignable everywhere
			# it parses; exotic value types can refine this case as they join the dialog's list.
			return "\treturn null"


## The meta a block header written over several lines is remembered under on its row:
## {"one_line": the header as the row writes it, "written": the lines as the file has them}.
const SOURCE_HEADER_META: String = "__source_header"


## The lines of a block header: the lines the file had it written over while the row still writes the very
## header they were joined into, and the one line otherwise (an edit of the condition or the loop). The
## guard of an event that is off is no part of the layout: it stands in front of the first condition.
static func _header_as_written(event_row: EventRow, header: String, indent: String) -> PackedStringArray:
	var layout: Variant = event_row.get_meta(SOURCE_HEADER_META) if event_row != null and event_row.has_meta(SOURCE_HEADER_META) else null
	var guard_at: int = header.find("if %s and " % OFF_GROUP_GUARD) + 3
	var guard: String = OFF_GROUP_GUARD + " and " if event_row != null and not event_row.enabled and guard_at > 2 else ""
	if not (layout is Dictionary) or header.erase(guard_at, guard.length()).substr(indent.length()) != str((layout as Dictionary).get("one_line", "")):
		return PackedStringArray([header])
	var out: PackedStringArray = PackedStringArray()
	var open_text: String = ""
	for written_line: String in str((layout as Dictionary).get("written", "")).insert(maxi(guard_at - indent.length(), 0), guard).split("\n"):
		out.append((indent if open_text.is_empty() else "") + written_line)
		open_text = EventForgeValueLines.open_quote_after(written_line, open_text)
	return out


## The whole `func` line: the one place a function head is spelled, so the trailing functions
## section, the in-place anchor slots and the lifter's per-function byte gate can never spell it
## three slightly different ways.
##
## A function lifted from a source that wrote NO return annotation keeps that head exactly - adding
## `-> void` would be a correction, and a correction to somebody else's file is the one thing the
## round-trip promise forbids.
static func _function_header_line(event_function: EventFunction) -> String:
	var head: String = "%sfunc %s(%s)" % ["static " if event_function.is_static else "",
		event_function.function_name, _emit_function_params(event_function)]
	var line: String = "%s:" % head if event_function.no_return_annotation else "%s -> %s:" % [head, _function_return_type_name(event_function)]
	line = EventForgeValueLines.written(line, event_function.head_layout)
	if not event_function.head_note.is_empty():
		line += (ACTION_NOTE_MARKER if event_function.head_note_marker.is_empty() else event_function.head_note_marker) + event_function.head_note
	return line


## Builds the typed parameter list for a sheet function (e.g. "amount: int, label: String").
## "-> void" unless the function declares a Variant.Type return (TYPE_NIL = void).
static func _function_return_type_name(event_function: EventFunction) -> String:
	return Spellings.function_return_type_name(event_function)


static func _emit_function_params(event_function: EventFunction) -> String:
	if not event_function.params.is_empty():
		return load(PARAM_SPELLING).text_of(event_function.params)
	var parts: PackedStringArray = PackedStringArray()
	for param_name: Variant in event_function.parameters:
		var clean_name: String = str(param_name).strip_edges()
		if not clean_name.is_empty():
			parts.append(clean_name)
	return ", ".join(parts)


## The three Inspector section levels, outermost first - the order the headers are written in, and
## the order a variable's section path is built in.
const VARIABLE_SECTION_LEVELS: PackedStringArray = ["category", "group", "subgroup"]


## The order the declarations are emitted in: the order they were WRITTEN, bucketed only as
## far as the Inspector forces. `@export_group` applies to every property after it and no line
## closes one, so a section's variables must emit CONTIGUOUSLY and the sectionless ones must come
## first, or a plain variable written after a grouped one is swallowed into that group's fold. So a
## variable sorts by WHERE ITS SECTION FIRST APPEARED (category, then group, then subgroup; "in no
## section at this level" always ranks first) and, inside one section, by the order it was written
## in. A sheet with no Inspector sections therefore emits exactly as authored, which is what lets a
## drag-reorder and Sort A-Z reach the file instead of stopping at the canvas.
##
## Public because it is the ONE answer to "which variable comes first": the Inspector Designer
## previews the properties in this order too, and a preview in a different order is a lie.
static func variable_emit_order(variables: Dictionary) -> Array:
	var ranks: Dictionary = {}
	var sort_keys: Dictionary = {}
	var author_index: int = 0
	for key: Variant in variables.keys():
		var descriptor: Variant = variables[key]
		var exported: bool = descriptor is Dictionary and bool(descriptor.get("exported", true))
		var attributes: Dictionary = descriptor.get("attributes") if (descriptor is Dictionary and descriptor.get("attributes") is Dictionary) else {}
		var path: String = ""
		var section_key: String = ""
		for level: String in VARIABLE_SECTION_LEVELS:
			var part: String = str(attributes.get(level, "")).strip_edges() if exported else ""
			path += "%s" % part
			section_key += "%04d" % _section_rank(ranks, path, part)
		sort_keys[key] = "%s%06d" % [section_key, author_index]
		author_index += 1
	var order: Array = variables.keys()
	order.sort_custom(func(a: Variant, b: Variant) -> bool:
		return str(sort_keys[a]) < str(sort_keys[b]))
	return order


## Where one section level ranks: 0 for "in none at this level", which must emit before the sections
## themselves, and otherwise the position that section was first written at. `path` is the whole
## nesting path, so the same group name under two categories ranks as two sections.
static func _section_rank(ranks: Dictionary, path: String, leaf: String) -> int:
	if leaf.is_empty():
		return 0
	if not ranks.has(path):
		ranks[path] = ranks.size() + 1
	return int(ranks[path])


## Emits `@export var` lines from the sheet variables dictionary. `controllers` is the set of names a
## Show if / Lock unless reads (see inspector_condition_controllers); each of those declares a setter
## that refreshes the Inspector. Left null it is worked out from `variables` alone. The generated
## _validate_property itself is the caller's to place (inspector_conditions_function), after every
## variable the sheet declares, tree rows included.
static func _emit_variables(variables: Dictionary, warnings: Array = [], function_names: Dictionary = {}, controllers: Variant = null) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	# Author order, with each Inspector section kept contiguous - the @export_group /
	# @export_subgroup / @export_category header is then written ONCE per section (deduped below
	# on change) instead of before every variable, which is what makes the Inspector collapse into
	# clean folds rather than one section per var.
	var keys: Array = variable_emit_order(variables)
	var last_category: String = ""
	var last_group: String = ""
	var last_subgroup: String = ""
	if not (controllers is Dictionary):
		controllers = inspector_condition_controllers(inspector_conditions(variables, []))

	for key: Variant in keys:
		var var_name: String = str(key)
		var descriptor: Variant = variables[key]
		if descriptor is Dictionary:
			var type_name: String = str(descriptor.get("type", "Variant"))
			var default_value: Variant = descriptor.get("default", "null")
			var exported: bool = bool(descriptor.get("exported", true))
			var combo_options: PackedStringArray = PackedStringArray(descriptor.get("options", []))
			# A value the dialog took as code (`Kind.ROUND`, `&"jump"`, `_bake`) is written as it stands.
			var default_code: String = str(default_value) if bool(descriptor.get("expression", false)) else _to_code_literal(default_value)
			# An exported packed list starts as its constructor: the editor opens a bare `[]` one empty.
			if exported and not bool(descriptor.get("expression", false)):
				var packed_default: String = load(PACKED_LISTS).default_for(type_name, default_value)
				if not packed_default.is_empty():
					default_code = packed_default
			# Inspector attributes (Tier 1):
			# canonical order is tooltip doc-comment, group, then the export line. The
			# doc comment is Godot's native Inspector tooltip.
			var attributes: Dictionary = descriptor.get("attributes") if descriptor.get("attributes") is Dictionary else {}
			if exported:
				for decor_line: String in _decor_prefix_lines(attributes, str(var_name), type_name):
					lines.append(decor_line)
			# The variable's description doubles as its Inspector tooltip (Godot's `##` doc-comment
			# convention): an explicit "tooltip" attribute wins, else the plain description field is
			# used - so a comment typed on a variable becomes the property's Inspector description
			# automatically. Newlines collapse to spaces (a bare second line would break the `##` block).
			var tooltip_text: String = str(attributes.get("tooltip", "")).strip_edges()
			if tooltip_text.is_empty():
				tooltip_text = str(descriptor.get("description", "")).strip_edges()
			# A variable that is not exported has no Inspector line, but its description is still its `##`
			# line, so it reads in the script and comes back on its row (the tree path writes it the same
			# way). Only the plain description counts there: a tooltip attribute is an Inspector setting.
			if not exported:
				tooltip_text = str(descriptor.get("description", "")).strip_edges()
			if not tooltip_text.is_empty():
				lines.append("## %s" % tooltip_text.replace("\n", " "))
			# Section headers, emitted only when they CHANGE from the previous exported variable
			# (the sort clustered same-section vars together), so each header lands ONCE and the
			# Inspector shows one fold per group instead of a header per var. A category is the
			# heaviest divider (its own band); it precedes the group exactly as Godot applies them.
			# Entering a new category or group resets the nested trackers so a repeated subgroup
			# name under a different parent still re-emits.
			if exported:
				var this_category: String = str(attributes.get("category", "")).strip_edges()
				var this_group: String = str(attributes.get("group", "")).strip_edges()
				var this_subgroup: String = str(attributes.get("subgroup", "")).strip_edges()
				if this_category != last_category:
					if not this_category.is_empty():
						lines.append("@export_category(\"%s\")" % this_category)
					last_category = this_category
					last_group = ""
					last_subgroup = ""
				# An explicit end (`@export_group("")`) closes whatever folder is open before this
				# variable; it stands in the group's place, so a variable has one or the other.
				if this_group.is_empty() and bool(attributes.get("group_end", false)):
					lines.append(export_section_line("group", ""))
					last_group = ""
					last_subgroup = ""
				if this_group != last_group:
					if not this_group.is_empty():
						# A show-if that scopes the WHOLE group rides as a plain `#` comment directly
						# above the group line - the one place a per-member annotation cannot reach,
						# since @export_group takes no hint string. It is the round-trip carrier: the
						# hiding itself is the ordinary _validate_property below, emitted once per
						# member, so the generated code's shape is exactly the field form's.
						var group_predicate: String = str(attributes.get("group_show_if", "")).strip_edges()
						if not group_predicate.is_empty():
							lines.append("# @inspector_show_if %s" % group_predicate)
						lines.append(export_section_line("group", this_group, str(attributes.get("group_prefix", "")).strip_edges()))
					last_group = this_group
					last_subgroup = ""
				# Nested Inspector grouping: @export_subgroup follows the group and nests under it, and
				# an empty one (`@export_subgroup("")`) ends only the subgroup before this variable.
				if this_subgroup.is_empty() and bool(attributes.get("subgroup_end", false)):
					lines.append(export_section_line("subgroup", ""))
					last_subgroup = ""
				if this_subgroup != last_subgroup:
					if not this_subgroup.is_empty():
						lines.append(export_section_line("subgroup", this_subgroup, str(attributes.get("subgroup_prefix", "")).strip_edges()))
					last_subgroup = this_subgroup
			if exported and type_name == "String" and not combo_options.is_empty():
				for unsupported_key: String in ["clamp", "on_changed", "read_only", "show_if", "lock_unless", "drawer"]:
					if attributes.has(unsupported_key):
						warnings.append("Variable \"%s\": combo variables don't support the %s attribute yet - ignored." % [var_name, unsupported_key])
				lines.append("%s var %s: String = %s" % [_export_enum_prefix(combo_options), var_name, default_code])
				_append_inspector_refresh_setter(lines, var_name, controllers)
				continue
			# An Inspector button: Godot's own spelling annotates no type, the value is the function it runs.
			if exported and attributes.get("tool_button") is Dictionary:
				var button_type: String = ": Callable" if bool((attributes["tool_button"] as Dictionary).get("typed", false)) else ""
				lines.append("@export_tool_button(%s) var %s%s = %s" % [str((attributes["tool_button"] as Dictionary).get("args", "")), var_name, button_type, default_code])
				continue
			var export_prefix: String = "@export " if exported else ""
			# Structured hint families (range + its modifier tail / flags / layers / file /
			# node path / int-enum / storage): one canonical builder shared with the
			# tree-variable path, so both emit byte-identical shapes.
			var structured_prefix: String = _structured_hint_prefix(attributes, type_name) if exported else ""
			if not structured_prefix.is_empty():
				export_prefix = structured_prefix
			elif exported and bool(attributes.get("multiline", false)) and type_name == "String":
				export_prefix = "@export_multiline "
			elif exported and bool(attributes.get("no_alpha", false)) and type_name == "Color":
				export_prefix = "@export_color_no_alpha "
			elif exported and bool(attributes.get("exp_easing", false)) and type_name == "float":
				export_prefix = "@export_exp_easing "
			elif exported and type_name == "String" and not str(attributes.get("placeholder", "")).strip_edges().is_empty() and not str(attributes.get("placeholder", "")).contains("\""):
				export_prefix = "@export_placeholder(\"%s\") " % str(attributes.get("placeholder")).strip_edges()
			# Tier 3 drawers: a marker rides an @export_custom hint string; without the editor plugin the
			# property degrades to a plain field (parity preserved). One helper drives both var paths.
			if exported:
				var drawer_prefix: String = _drawer_export_prefix(attributes, type_name)
				if not drawer_prefix.is_empty():
					export_prefix = drawer_prefix
			# Read-only wins over range/multiline/drawers (a locked field needs no slider).
			if exported and bool(attributes.get("read_only", false)):
				export_prefix = "@export_custom(PROPERTY_HINT_NONE, \"\", PROPERTY_USAGE_DEFAULT | PROPERTY_USAGE_READ_ONLY) "
			# Tier 2 setters: Clamp (needs Range + numeric) and/or On Changed (a sheet
			# function called after assignment). Canonical multi-line shape.
			var on_changed: String = str(attributes.get("on_changed", "")).strip_edges() if exported else ""
			var clamp_enabled: bool = exported and bool(attributes.get("clamp", false)) and attributes.get("range") is Dictionary and (type_name == "int" or type_name == "float")
			# Warn on typos even when the sheet has no functions at all (the empty-dict
			# guard used to silently skip exactly the case most likely to be a mistake).
			if not on_changed.is_empty() and not function_names.has(on_changed):
				warnings.append("Variable \"%s\": On Changed targets unknown function \"%s\" - check the spelling." % [var_name, on_changed])
			if not on_changed.is_empty() or clamp_enabled:
				lines.append("%svar %s: %s = %s:" % [export_prefix, var_name, type_name, default_code])
				var assignment: String = "%s = value" % var_name
				if clamp_enabled:
					var clamp_range: Dictionary = attributes.get("range")
					var clamp_call: String = "clampi" if type_name == "int" else "clampf"
					assignment = "%s = %s(value, %s, %s)" % [var_name, clamp_call, str(clamp_range.get("min", "0")), str(clamp_range.get("max", "100"))]
				lines.append_array(_reaction_setter_lines(assignment, attributes, controllers.has(var_name)))
			else:
				lines.append("%svar %s: %s = %s" % [export_prefix, var_name, type_name, default_code])
				_append_inspector_refresh_setter(lines, var_name, controllers)
		else:
			lines.append("@export var %s: Variant = %s" % [var_name, _to_code_literal(descriptor)])
			_append_inspector_refresh_setter(lines, var_name, controllers)
	return lines


## Every Show if / Lock unless the sheet's variables ask for, as {name, predicate, kind} entries in
## emission order: the dictionary variables first, then the tree rows. One rule set for both stores, so
## a `.gd` sheet (whose variables are rows) gets the same Inspector conditions a `.tres` sheet does:
## only an exported member counts, a combo String ignores its conditions, and "group_show_if" (the
## group-scoped form, the member hiding with its whole group) needs a group to scope. A predicate that
## names no variable still compiles - it is the author's to fix - and gets a warning.
static func inspector_conditions(variables: Dictionary, tree_variables: Array, warnings: Array = []) -> Array:
	var known: Dictionary = {}
	for key: Variant in variables:
		known[str(key)] = true
	for entry: Variant in tree_variables:
		if entry is LocalVariable:
			known[(entry as LocalVariable).name] = true
	var entries: Array = []
	for key: Variant in variable_emit_order(variables):
		var descriptor: Variant = variables[key]
		if descriptor is Dictionary:
			var attributes: Dictionary = descriptor.get("attributes") if descriptor.get("attributes") is Dictionary else {}
			var is_combo: bool = str(descriptor.get("type", "Variant")) == "String" and not PackedStringArray(descriptor.get("options", [])).is_empty()
			if bool(descriptor.get("exported", true)) and not is_combo:
				_append_condition_entries(entries, str(key), attributes, known, warnings)
	for entry: Variant in tree_variables:
		var row: LocalVariable = entry as LocalVariable
		if row != null and row.exported and not row.is_constant and row.attributes is Dictionary \
				and not (row.type_name == "String" and not row.options.is_empty()):
			_append_condition_entries(entries, row.name, row.attributes, known, warnings)
	return entries


static func _append_condition_entries(entries: Array, var_name: String, attributes: Dictionary, known: Dictionary, warnings: Array) -> void:
	for condition_key: String in ["group_show_if", "show_if", "lock_unless"]:
		var predicate: String = str(attributes.get(condition_key, "")).strip_edges()
		if predicate.is_empty() or (condition_key == "group_show_if" and str(attributes.get("group", "")).strip_edges().is_empty()):
			continue
		if not known.has(predicate):
			warnings.append("Variable \"%s\": %s targets unknown variable \"%s\" - check the spelling." % [var_name, condition_key, predicate])
		entries.append({"name": var_name, "predicate": predicate, "known": known.has(predicate), "key": condition_key,
			"kind": "lock_unless" if condition_key == "lock_unless" else "show_if"})


## The names the generated _validate_property reads, as a set. _validate_property only runs when the
## Inspector rebuilds its list, so each of these declares a setter that asks for that rebuild -
## otherwise ticking the controlling box changes nothing on screen until the node is selected again.
static func inspector_condition_controllers(conditions: Array) -> Dictionary:
	var controllers: Dictionary = {}
	for condition: Dictionary in conditions:
		if bool(condition.get("known", false)):
			controllers[str(condition.get("predicate"))] = true
	return controllers


## The generated _validate_property for `conditions`, with the blank line and the doc line above it;
## empty when there is nothing to hide or lock.
static func inspector_conditions_function(conditions: Array) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if conditions.is_empty():
		return lines
	lines.append("")
	lines.append(INSPECTOR_CONDITIONS_DOC)
	lines.append("func _validate_property(property: Dictionary) -> void:")
	for condition: Dictionary in conditions:
		lines.append("\tif str(property.name) == \"%s\" and not bool(%s):" % [str(condition.get("name")), str(condition.get("predicate"))])
		if str(condition.get("kind")) == "show_if":
			lines.append("\t\tproperty.usage &= ~PROPERTY_USAGE_EDITOR")
		else:
			lines.append("\t\tproperty.usage |= PROPERTY_USAGE_READ_ONLY")
	return lines


## The sentence a behavior says when it has no usable host, in the words a person uses: "Platformer
## Movement needs a CharacterBody2D: put it under one." The packs print it at run time and the Doctor
## says the same thing about a scene before the game runs.
static func host_warning_sentence(behavior_label: String, host_type: String) -> String:
	return "%s needs %s: put it under one, or set Acts on." % [spaced_class_name(behavior_label), host_phrase(host_type)]


## "a CharacterBody2D", "an Area2D", and "a parent node" for the plain Node host.
static func host_phrase(host_type: String) -> String:
	if host_type == "Node":
		return "a parent node"
	return ("an " if host_type.substr(0, 1) in ["A", "E", "I", "O", "U"] else "a ") + host_type


## A class name as the words a person says it in: "PlatformerMovement" is "Platformer Movement",
## "FPSController" is "FPS Controller", "Camera3D" stays "Camera3D".
static func spaced_class_name(class_label: String) -> String:
	var spaced: String = ""
	for index: int in range(class_label.length()):
		var letter: String = class_label.substr(index, 1)
		if index > 0 and letter != letter.to_lower():
			var before: String = class_label.substr(index - 1, 1)
			var after: String = class_label.substr(index + 1, 1)
			var before_is_lower: bool = before != before.to_upper()
			var before_is_upper: bool = before != before.to_lower()
			var after_is_lower: bool = after != "" and after != after.to_upper()
			if before_is_lower or (before_is_upper and after_is_lower):
				spaced += " "
		spaced += letter
	return spaced


## The properties a behavior writes on its host, found in the text the compile produced: every
## `host.<property> = ...` (and `+=`, `-=`, `*=`, `/=`, through `.x`-style parts too), in the order they
## first appear, then `move_and_slide()` when it calls it.
static func _host_writes(lines: PackedStringArray) -> PackedStringArray:
	var writes: PackedStringArray = PackedStringArray()
	var assignment: RegEx = RegEx.create_from_string("\\bhost\\.([a-z_][a-z0-9_]*)(?:\\.[a-z_][a-z0-9_]*|\\[[^\\]]*\\])*\\s*(?:=|\\+=|-=|\\*=|/=)(?!=)")
	var calls_slide: bool = false
	for line: String in lines:
		if line.strip_edges().begins_with("#"):
			continue
		for found: RegExMatch in assignment.search_all(line):
			if not writes.has(found.get_string(1)):
				writes.append(found.get_string(1))
		if line.contains("host.move_and_slide("):
			calls_slide = true
	if calls_slide:
		writes.append("move_and_slide()")
	return writes


## Says what a behavior does to its host, on the line a reader finds first: "Changes on its parent:
## velocity, up_direction, move_and_slide()." It is read off the compiled text, so it can never drift
## from what the behavior writes, and it is skipped when the description already carries the line.
static func _add_host_contract_line(lines: PackedStringArray, source_map: Array) -> void:
	var writes: PackedStringArray = _host_writes(lines)
	if writes.is_empty():
		return
	var extends_at: int = lines.find("extends Node")
	if extends_at < 0:
		return
	var last_description: int = extends_at
	while last_description + 1 < lines.size() and lines[last_description + 1].begins_with("##") \
			and not lines[last_description + 1].begins_with("## @ace_"):
		last_description += 1
		if lines[last_description].contains("Changes on its parent:"):
			return
	var added: PackedStringArray = PackedStringArray()
	if last_description > extends_at:
		added.append("##")
	added.append("## Changes on its parent: %s." % ", ".join(writes))
	for index: int in range(added.size()):
		lines.insert(last_description + 1 + index, added[index])
	for entry: Variant in source_map:
		if not (entry is Dictionary):
			continue
		var span: Dictionary = entry as Dictionary
		if int(span.get("start", 0)) > last_description + 1:
			span["start"] = int(span["start"]) + added.size()
		if int(span.get("end", 0)) > last_description + 1:
			span["end"] = int(span["end"]) + added.size()


## True when the sheet writes `func <function_name>(` itself, in a function or a code block. The
## generated _validate_property then stands aside (two would not parse), and so do the refresh setters
## that only exist to serve it: the author's own function decides what the Inspector shows.
static func _sheet_writes_function(raw_rows: Array, functions: Array, function_name: String) -> bool:
	for function_entry: Variant in functions:
		if function_entry is EventFunction and (function_entry as EventFunction).function_name == function_name:
			return true
	for raw_entry: Variant in raw_rows:
		if raw_entry is RawCodeRow and (raw_entry as RawCodeRow).code.contains("func %s(" % function_name):
			return true
	return false


## Godot asks _validate_property only of a @tool script while editing, so on any other sheet the
## written Show if / Lock unless would hide and grey nothing. Said once, with the way to fix it.
static func _warn_conditions_need_tool(conditions: Array, tool_sheet: bool, warnings: Array) -> void:
	if not tool_sheet and not conditions.is_empty():
		warnings.append("Show if / Lock unless need a @tool sheet to work in the Inspector - enable Tool in the Sheet Type dialog.")


## The conditions a compile writes, after the stand-aside rule above: none when the sheet has its own
## _validate_property, with a warning naming the variables whose Show if / Lock unless it leaves to it.
## A group show-if is not named: in a file with its own function that comment is the author's note to
## the editor, which reads it from the file whatever the function does.
static func _conditions_to_write(conditions: Array, sheet_owns_hook: bool, warnings: Array) -> Array:
	if not sheet_owns_hook or conditions.is_empty():
		return conditions
	var names: PackedStringArray = PackedStringArray()
	for condition: Dictionary in conditions:
		if str(condition.get("key")) != "group_show_if" and not names.has(str(condition.get("name"))):
			names.append(str(condition.get("name")))
	if not names.is_empty():
		warnings.append("The sheet writes its own _validate_property, so the Show if / Lock unless on %s are left to it." % ", ".join(names))
	return []


## A setter that reacts to a change: the assignment, then the sheet function the variable's On changed
## names, then the Inspector refresh when a Show if / Lock unless reads it. "wait_for_ready" guards the
## call with is_node_ready(), because a @tool script's setters also run while the scene LOADS, before
## the children that function reaches exist - the guard is what keeps dragging a slider in the
## Inspector from crashing the editor on the next scene open.
static func _reaction_setter_lines(assignment: String, attributes: Dictionary, refresh_inspector: bool) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["\tset(value):", "\t\t%s" % assignment])
	var on_changed: String = str(attributes.get("on_changed", "")).strip_edges()
	if not on_changed.is_empty():
		if bool(attributes.get("wait_for_ready", false)):
			lines.append("\t\tif is_node_ready():")
			lines.append("\t\t\t%s()" % on_changed)
		else:
			lines.append("\t\t%s()" % on_changed)
	if refresh_inspector:
		lines.append("\t\tnotify_property_list_changed()")
	return lines


## True when a tree variable gets a written-for-it setter: it is read by a Show if / Lock unless, or it
## is an exported variable with an On changed. A constant or a static has no setter to give.
static func _reacts_to_changes(local_var: LocalVariable, refresh_inspector: bool) -> bool:
	if local_var.is_constant or local_var.is_static or local_var.static_local:
		return false
	var on_changed: String = str((local_var.attributes as Dictionary).get("on_changed", "")).strip_edges() \
		if local_var.attributes is Dictionary else ""
	return refresh_inspector or (local_var.exported and not on_changed.is_empty())


## The warnings a tree variable's On changed earns: it names no function the sheet has, or the variable
## has a setter of its own (which wins, so the On changed is not written).
static func _warn_unread_reactions(tree_variables: Array, function_names: Dictionary, raw_rows: Array, warnings: Array) -> void:
	for entry: Variant in tree_variables:
		var row: LocalVariable = entry as LocalVariable
		if row == null or not (row.attributes is Dictionary):
			continue
		var on_changed: String = str((row.attributes as Dictionary).get("on_changed", "")).strip_edges()
		if on_changed.is_empty():
			continue
		if row.has_property_accessors():
			warnings.append("Variable \"%s\" has a setter of its own, so its On changed (%s) is not written - call it from the setter." % [row.name, on_changed])
		elif not function_names.has(on_changed) and not _sheet_writes_function(raw_rows, [], on_changed):
			warnings.append("Variable \"%s\": On Changed targets unknown function \"%s\" - check the spelling." % [row.name, on_changed])


## Turns the declaration just appended into one with a setter that refreshes the Inspector, when
## `var_name` controls a Show If / Lock Unless. The canonical Godot shape: assign, then
## notify_property_list_changed(), so the condition is asked again the moment the value changes.
static func _append_inspector_refresh_setter(lines: PackedStringArray, var_name: String, controllers: Dictionary) -> void:
	if not controllers.has(var_name) or lines.is_empty():
		return
	lines[lines.size() - 1] = lines[lines.size() - 1] + ":"
	lines.append_array(_reaction_setter_lines("%s = value" % var_name, {}, true))


## Recursively gathers tree-placed GDScript blocks from the top level and groups (sub-event
## raw blocks stay deferred until sub-events compile).
## Canonical single-line enum emission ("" when unnamed/empty/disabled). The importer's
## verify-lift depends on this exact form - change it only with a lifter update.
## The throttled live-values SEND block (shared by both _process emission sites): builds the
## frame from the sheet's baked variable pairs, then asks each CHILD node implementing
## `debugger_properties() -> Dictionary` for its live section - the behavior-debugger seam
## (the live debugger-properties idea other event-sheet editors expose). Keys arrive namespaced
## "ChildName.key" and the Live Values panel groups them per behavior. Plain duck-typed GDScript: a
## pack opts in by defining the method, with zero plugin coupling (parity covenant intact).
## True when the script being emitted already defines `_unhandled_input`, so the replay recorder's
## receiver must stand aside rather than define it a second time.
static func _handles_unhandled_input(lines: PackedStringArray) -> bool:
	for line: String in lines:
		if line.begins_with("func _unhandled_input("):
			return true
	return false


static func _emit_live_values_send(lines: PackedStringArray) -> void:
	lines.append("\t\tvar __live_frame: Array = [%s]" % _live_values_payload)
	lines.append("\t\tfor __live_child in get_children():")
	lines.append("\t\t\tif __live_child.has_method(\"debugger_properties\"):")
	lines.append("\t\t\t\tvar __live_props: Dictionary = __live_child.debugger_properties()")
	lines.append("\t\t\t\tfor __live_key in __live_props:")
	lines.append("\t\t\t\t\t__live_frame.append(str(__live_child.name) + \".\" + str(__live_key))")
	lines.append("\t\t\t\t\t__live_frame.append(__live_props[__live_key])")
	lines.append("\t\tEngineDebugger.send_message(\"eventsheets:live_values\", __live_frame)")


## Any of the sheet-debug switches arms the runtime-error reporter: an error matters to the
## strip whenever the reader is debugging, whichever switch they reached for first.
static func _wants_error_reporter(sheet: EventSheetResource) -> bool:
	return sheet.emit_live_values or sheet.emit_event_trace or sheet.emit_breakpoints


## The _ready arming for the runtime-error reporter. The static `armed` guard keeps a scene with
## several instances of the same debug sheet from registering several loggers (every logger hears
## every error, so duplicates would say each failure that many times).
static func _emit_error_reporter_arming(lines: PackedStringArray) -> void:
	lines.append("\tif EngineDebugger.is_active() and not __EventSheetsErrorReporter.armed:")
	lines.append("\t\t__EventSheetsErrorReporter.armed = true")
	lines.append("\t\tOS.add_logger(__EventSheetsErrorReporter.new())")


## The lines that put the shipped reporter on the engine's error channel. No debugger test: this one
## is for the build, and a build has no debugger.
##
## ONE logger, whatever the scene holds. Every logger hears every error, so a scene with four
## instances of the same sheet used to register four and say each failure four times - and none of
## them was ever taken off again, so a level loaded and freed twenty times left twenty dead loggers
## on the engine for the rest of the process. The first instance to be ready arms it and gives it
## back when it leaves the tree, and the next instance arms it afresh.
static func _emit_trouble_reporter_arming(lines: PackedStringArray) -> void:
	lines.append("\tif __EventSheetsTroubleReporter.armed == null:")
	lines.append("\t\tvar __trouble := __EventSheetsTroubleReporter.new()")
	lines.append("\t\t__trouble.sheet = self")
	lines.append("\t\t__EventSheetsTroubleReporter.armed = __trouble")
	lines.append("\t\tOS.add_logger(__trouble)")
	lines.append("\t\ttree_exiting.connect(func() -> void:")
	lines.append("\t\t\tif __EventSheetsTroubleReporter.armed == __trouble:")
	lines.append("\t\t\t\tOS.remove_logger(__trouble)")
	lines.append("\t\t\t\t__EventSheetsTroubleReporter.armed = null)")


## True when this sheet declares the game's modes: the `Mode` enum and both the members the mode
## vocabulary leans on. All three, because streaming one of them without the others would emit a
## line naming something the file does not have.
static func _declares_modes(events: Array) -> bool:
	var has_enum: bool = false
	var declared: Dictionary = {}
	for entry: Variant in events:
		if entry is EnumRow and (entry as EnumRow).enum_name.strip_edges() == "Mode":
			has_enum = (entry as EnumRow).enabled
		elif entry is LocalVariable:
			declared[(entry as LocalVariable).name.strip_edges()] = true
	return has_enum and declared.has("mode") and declared.has("mode_stack")


## True when this sheet declares an OBJECT's own states - the State enum plus the two members every
## reading of them leans on: the variable itself, and the moment the current one began. Read the same
## way the modes above are read, from the sheet's own declarations, so an object that hand-wrote
## those lines streams its state for free and an object that has no states streams nothing.
static func _declares_states(events: Array) -> bool:
	var has_enum: bool = false
	var declared: Dictionary = {}
	for entry: Variant in events:
		if entry is EnumRow and (entry as EnumRow).enum_name.strip_edges() == "State":
			has_enum = (entry as EnumRow).enabled
		elif entry is LocalVariable:
			declared[(entry as LocalVariable).name.strip_edges()] = true
	return has_enum and declared.has("state") and declared.has("state_entered_msec")


## True when any event of this sheet asks to hear about trouble. Walked once, before anything is
## emitted, because the answer decides a declaration at the top of the file and a line in _ready.
static func _wants_trouble_reporter(events: Array) -> bool:
	for entry: Variant in events:
		if entry is EventGroup:
			if _wants_trouble_reporter((entry as EventGroup).child_rows()):
				return true
			continue
		var event_row: EventRow = entry as EventRow
		if event_row == null:
			continue
		if event_row.enabled and event_row.trigger_id.strip_edges() == TROUBLE_TRIGGER_ID:
			return true
		if _wants_trouble_reporter(event_row.sub_events):
			return true
	return false


static func _emit_enum_line(enum_row: EnumRow) -> String:
	# Single-line convenience (lint scaffolds, tests); multi-line rows join with newlines.
	return "
".join(_emit_enum_lines(enum_row))


static func _emit_enum_lines(enum_row: EnumRow) -> PackedStringArray:
	# EnumRow is a registered RESOURCE kind on the Custom Block API - the compiler actively
	# dispatches the built-in through the same emit contract pack kinds use. One line for the
	# classic form, a whole block for a multiline enum (one member per line).
	var kind: EventSheetBlockKind = EventSheetBlockRegistry.kind_for(enum_row)
	if kind == null:
		return PackedStringArray()
	return kind.emit_lines(enum_row)


## Canonical single-line signal emission ("" when unnamed/disabled). The importer's
## verify-lift depends on this exact form.
## Class description as `## …` doc lines (one per source line; a blank line emits a bare `##`),
## or empty when unset. Recovered by the importer right after `extends`, so it round-trips.
static func _class_description_lines(sheet: EventSheetResource) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if sheet == null or sheet.class_description.strip_edges().is_empty():
		return out
	for line: String in sheet.class_description.split("\n"):
		out.append("##" if line.is_empty() else "## %s" % line)
	return out


## An opened file's class description, in step with the sheet's: the `##` block right under `extends`
## (the one the lift reads it from, ended by a blank line, a comment or the end, and stopped by a
## `## @ace_` annotation) is rewritten only when it no longer reads as the sheet's description, so an
## untouched file keeps its own spelling byte for byte. A file with no block gets one under `extends`,
## with a blank line after it when a member follows, so it can never read as that member's doc.
static func _keep_class_description(lines: PackedStringArray, sheet: EventSheetResource, source_map: Array) -> PackedStringArray:
	if sheet == null:
		return lines
	var block: Vector2i = _block_under_extends(lines)
	var extends_at: int = block.x
	var block_end: int = block.y
	# Compared as the lift reads it: trailing blank lines dropped and nothing else, so a block that
	# opens on a bare `##` compares equal to the description it was read into.
	if extends_at < 0 or description_under_extends(lines) == _without_trailing_blanks(sheet.class_description):
		return lines
	var wanted: PackedStringArray = _class_description_lines(sheet)
	var removed: Dictionary = {}
	for index: int in range(extends_at + 1, block_end + 1):
		removed[index] = true
	# A block that is already there already ends the way the lift needs it to (a blank line, a comment
	# or the end), so it is replaced in place. Only a new block gains a blank line, and only when a
	# member follows it that it would otherwise read as the doc of.
	var next_line: int = block_end + 1
	if block_end == extends_at and not wanted.is_empty() and next_line < lines.size() \
			and not lines[next_line].strip_edges().is_empty():
		wanted.append("")
	return GroupHeaders._rebuilt(lines, {}, removed, {extends_at: wanted}, source_map)


## The `extends` line at the left edge and the last line of the `##` block right under it (the line itself when
## there is none), (-1, -1) for a file with no such line.
static func _block_under_extends(lines: PackedStringArray) -> Vector2i:
	var extends_at: int = -1
	for index: int in range(lines.size()):
		if lines[index].begins_with("extends "):
			extends_at = index
			break
	var block_end: int = extends_at
	while extends_at >= 0 and block_end + 1 < lines.size() and lines[block_end + 1].begins_with("##") \
			and not lines[block_end + 1].begins_with("## @ace_"):
		block_end += 1
	var after: int = block_end + 1
	var ends_cleanly: bool = after >= lines.size() or lines[after].strip_edges().is_empty() or lines[after].begins_with("#")
	return Vector2i(extends_at, block_end if ends_cleanly else extends_at)


## The words of that block, which is what a sheet's class_description holds for an opened file.
static func description_under_extends(lines: PackedStringArray) -> String:
	var block: Vector2i = _block_under_extends(lines)
	var read: PackedStringArray = PackedStringArray()
	for doc_line: String in lines.slice(block.x + 1, block.y + 1):
		read.append(doc_line.substr(3 if doc_line.begins_with("## ") else 2))
	return _without_trailing_blanks("\n".join(read))


## A class description without the empty lines it ends on ("" when it holds nothing but blanks):
## the same trim the lift makes when it reads the `##` block back.
static func _without_trailing_blanks(description: String) -> String:
	if description.strip_edges().is_empty():
		return ""
	var description_lines: PackedStringArray = description.split("\n")
	while not description_lines.is_empty() and description_lines[description_lines.size() - 1].is_empty():
		description_lines.remove_at(description_lines.size() - 1)
	return "\n".join(description_lines)


static func _emit_signal_line(signal_row: SignalRow) -> String:
	# SignalRow is a registered RESOURCE kind on the Custom Block API - like enums, the
	# built-in's declaration contract dispatches through the registry.
	var kind: EventSheetBlockKind = EventSheetBlockRegistry.kind_for(signal_row)
	if kind == null:
		return ""
	var emitted: PackedStringArray = kind.emit_lines(signal_row)
	return "" if emitted.is_empty() else "\n".join(emitted)


## Trigger-ACE annotation lines emitted ABOVE a trigger SignalRow's `signal` declaration, so the
## signal publishes as a trigger ACE (a code-free alternative to a hand-written @ace_trigger block).
## Empty for a plain signal - byte-identical to before, so existing signals never change.
static func _emit_signal_annotations(signal_row: SignalRow, description_last: bool = false) -> PackedStringArray:
	var annotations: PackedStringArray = PackedStringArray()
	if signal_row == null or not signal_row.enabled:
		return annotations
	if not signal_row.trigger:
		# A plain signal writes only what the file kept right above it (`@warning_ignore("unused_signal")`).
		annotations.append_array(signal_row.leading_lines)
		return annotations
	# The prose leads, because a `##` doc comment above a member IS its description to the
	# analyzer - so the picker shows a sentence under the trigger's name instead of nothing.
	# Emitted one `##` line per stored line, which is exactly what the importer absorbed.
	# In a one-hash file the description goes last, directly above the declaration, where Godot reads it.
	if not signal_row.description.is_empty() and not description_last:
		for doc_line: String in signal_row.description.split("\n"):
			annotations.append("##" if doc_line.is_empty() else "## %s" % doc_line)
	annotations.append("## @ace_trigger")
	if not signal_row.ace_name.strip_edges().is_empty():
		annotations.append("## @ace_name(\"%s\")" % signal_row.ace_name.strip_edges())
	if not signal_row.ace_category.strip_edges().is_empty():
		annotations.append("## @ace_category(\"%s\")" % signal_row.ace_category.strip_edges())
	if not signal_row.description.is_empty() and description_last:
		for doc_line: String in signal_row.description.split("\n"):
			annotations.append("##" if doc_line.is_empty() else "## %s" % doc_line)
	return annotations


## Recursively gathers SignalRow rows (top level and inside groups).
static func _collect_signal_rows(entries: Array, into: Array) -> void:
	for entry: Variant in entries:
		if entry is SignalRow:
			into.append(entry)
		elif entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_collect_signal_rows(group.child_rows(), into)


## True when the sheet already declares a signal by this name as a first-class row, so a
## compiler-supplied declaration (a Test sheet's test_started) can stand down instead of
## emitting a duplicate `signal` line, which would not parse.
## Only an ENABLED row declares anything: a disabled SignalRow emits no `signal` line, so treating
## it as the declaration would suppress the compiler's own and leave a Test sheet connecting to a
## signal that exists nowhere.
static func _declares_signal_named(signal_rows: Array, wanted: String) -> bool:
	for entry: Variant in signal_rows:
		if entry is SignalRow and (entry as SignalRow).enabled and (entry as SignalRow).signal_name.strip_edges() == wanted:
			return true
	return false


## Recursively gathers EnumRow rows (top level and inside groups).
static func _collect_enum_rows(entries: Array, into: Array) -> void:
	for entry: Variant in entries:
		if entry is EnumRow:
			into.append(entry)
		elif entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_collect_enum_rows(group.child_rows(), into)


## Gathers Moment blocks from the event tree, group-recursive like enums/signals so a moment
## written inside a group still compiles to its coroutine.
static func _collect_moment_blocks(entries: Array, into: Array) -> void:
	for entry: Variant in entries:
		if entry is MomentBlockRow:
			into.append(entry)
		elif entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_collect_moment_blocks(group.child_rows(), into)


## One Moment block as GDScript. The SCHEDULE and the skeleton live on the row itself (the block
## kind's byte gate goes through the same build_lines), and this supplies the one thing the row
## cannot know: how to turn its steps' action rows into statements, which is the ordinary action
## compiler. So a moment step can hold any action the sheet has.
static func _moment_block_lines(block: MomentBlockRow) -> PackedStringArray:
	if block == null:
		return PackedStringArray()
	return block.build_lines(_moment_step_statements)


## Every statement one Moment step runs, with no indent of its own - build_lines puts each where
## the schedule says it goes.
static func _moment_step_statements(step: MomentStepRow) -> PackedStringArray:
	if step == null:
		return PackedStringArray()
	return _emit_match_case_body(step.actions, "", "", null)


## The lines one Custom Block row writes; a row that cannot be written is reported, not dropped.
static func _custom_block_lines(block: CustomBlockRow, result: Dictionary) -> PackedStringArray:
	var kind: EventSheetBlockKind = EventSheetBlockRegistry.get_kind(block.kind_id)
	var lines: PackedStringArray = kind.emit(block) if kind != null else PackedStringArray()
	return load("res://addons/eventforge/compiler/custom_block_gap.gd").checked(block, kind, lines, result)


## Gathers Custom Block API rows (registered non-ACE kinds) from the event tree, group-recursive
## like enums/signals so a block inside a group still emits. A region fence inside a group is left
## out: it is written beside the group's events instead (_flatten_trigger_rows), because at the top
## of the class it would wrap nothing.
static func _collect_custom_blocks(entries: Array, into: Array, in_group: bool = false) -> void:
	for entry: Variant in entries:
		if entry is CustomBlockRow:
			if not (in_group and EventSheetRegionFacts.is_fence(entry)):
				into.append(entry)
		elif entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_collect_custom_blocks(group.child_rows(), into, true)


## Gathers stateful-condition member declarations (deduped) from the event tree.
## Gathers group-local variables: [{group: name, locals: [LocalVariable…]}] in order.
static func _collect_group_locals(entries: Array, into: Array) -> void:
	for entry: Variant in entries:
		if entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			var locals: Array = []
			for local_entry: Variant in group.local_variables:
				if local_entry is LocalVariable:
					locals.append(local_entry)
			if not locals.is_empty():
				into.append({"group": group.group_name if not group.group_name.is_empty() else group.name, "locals": locals})
			_collect_group_locals(group.child_rows(), into)


## The rows one function's body is made of, across the `events` / `rows` alias pair. Every pass that
## walks function bodies asks here, so a pass cannot walk one spelling and miss the other.
static func _function_body_rows(event_function: EventFunction) -> Array:
	if event_function == null:
		return []
	return event_function.events if not event_function.events.is_empty() else event_function.rows


## Every Static local a sheet declares: the ones under its own events AND the ones under events
## inside its functions - a function body is ordinary selectable rows, so a local can be written on
## one. Both hoisting paths ask here: _rewrite_static_local_uses runs over function bodies too, so a
## sheet collected from `events` alone rewrote uses onto a member nothing declared, and the emitted
## file did not parse. One `seen` set across both, because both hoist into the same class.
static func _collect_sheet_static_locals(events: Array, functions: Array, warnings: Array = []) -> Array:
	var static_locals: Array = []
	var seen: Dictionary = {}
	_collect_static_locals(events, static_locals, warnings, seen)
	for function_entry: Variant in functions:
		if function_entry is EventFunction:
			_collect_static_locals(_function_body_rows(function_entry as EventFunction), static_locals, warnings, seen)
	return static_locals


## Gathers every Static local declared under an event, in reading order (nested events included),
## de-duplicated by the member each would write: two events cannot both declare `hits_taken`, because
## both hoist to `var _hits_taken`. The second one is a warning, not an error - it still compiles, it
## just shares the first one's member, which is what the reader has to be told.
static func _collect_static_locals(entries: Array, into: Array, warnings: Array = [], seen: Dictionary = {}) -> void:
	for entry: Variant in entries:
		if entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_collect_static_locals(group.child_rows(), into, warnings, seen)
		elif entry is EventRow:
			var event_row: EventRow = entry as EventRow
			for local_entry: Variant in event_row.local_variables:
				if not (local_entry is LocalVariable) or not (local_entry as LocalVariable).static_local:
					continue
				var local_var: LocalVariable = local_entry as LocalVariable
				if local_var.name.strip_edges().is_empty():
					continue
				var member: String = LocalVariable.static_local_member(local_var.name)
				if seen.has(member):
					warnings.append("Static local '%s' is declared on more than one event - they share the one %s member." % [local_var.name, member])
					continue
				seen[member] = true
				into.append(local_var)
			_collect_static_locals(event_row.sub_events, into, warnings, seen)


## Early pass for the flag members of runtime-toggleable groups (nested included).
static func _collect_runtime_group_members(rows: Array) -> void:
	for row: Variant in rows:
		if row is EventGroup:
			var group: EventGroup = row as EventGroup
			if group.runtime_toggleable:
				# Must mirror _flatten_trigger_rows' guard exactly (same guard_token) or the
				# declared member and the guard reads drift apart. Its value is Active on start.
				var guard_name: String = "__group_%s_active" % guard_token(group.group_name)
				var already_known: bool = false
				for member_pair: Array in _runtime_group_members:
					if str(member_pair[0]) == guard_name:
						already_known = true
				if not already_known:
					_runtime_group_members.append([guard_name, group.enabled])
			if group.enabled or group.runtime_toggleable:
				_collect_runtime_group_members(group.child_rows())


static func _collect_stateful_members(entries: Array, into: Array) -> void:
	for entry: Variant in entries:
		if entry is EventRow:
			var event_row: EventRow = entry as EventRow
			for condition: Variant in event_row.conditions:
				if condition is ACECondition and (condition as ACECondition).enabled and not (condition as ACECondition).member_declaration.is_empty():
					if not into.has((condition as ACECondition).member_declaration):
						into.append((condition as ACECondition).member_declaration)
			# Each Budgeted For Each pick needs a persistent cursor + snapshot so it can resume next frame.
			# The eligibility test MUST mirror _emit_pick_filters' final is_budgeted (after its fallbacks),
			# and the uid (event_uid + raw pick index) must match, or the loop and its members won't line up.
			var pick_idx: int = -1
			for filter_entry: Variant in event_row.pick_filters:
				pick_idx += 1
				if not (filter_entry is PickFilter) or not (filter_entry as PickFilter).enabled:
					continue
				var pick: PickFilter = filter_entry as PickFilter
				if (pick.frame_spread_count > 0 or pick.frame_spread_budget_ms > 0.0) \
						and pick.collection_kind != PickFilter.CollectionKind.WHILE \
						and pick.collection_kind != PickFilter.CollectionKind.REPEAT \
						and pick.order_by_expression.strip_edges().is_empty() \
						and pick.pick_first_n == 0 \
						and not _pick_collection_expression(pick).is_empty():
					var uid: String = "%s_%d" % [event_row.event_uid, pick_idx]
					for decl: String in ["var __loop_cursor_%s: int = 0" % uid, "var __loop_items_%s: Array = []" % uid]:
						if not into.has(decl):
							into.append(decl)
			_collect_stateful_members(event_row.sub_events, into)
		elif entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_collect_stateful_members(group.child_rows(), into)


## Substitutes {param} tokens with the row's param values (plain str(), like codegen).
static func _substitute_params(template: String, params: Dictionary) -> String:
	var output: String = template
	for key: Variant in params.keys():
		var name_text: String = str(key)
		# THE OPTIONAL PREFIX, spelled here as it is in a codegen template: `{target.}` is the node a
		# row acts on, and it writes `$Anim.` when one is named and NOTHING when the field is blank.
		# A stateful condition's prelude and its main template are two halves of one row - the prelude
		# clears the memory the term reads - so the two have to address the same node, which means
		# both have to understand the same slot. Without this the prelude wrote the braces out
		# verbatim and the emitted file did not parse.
		var value: String = str(params[key])
		var prefixed: String = "" if value.strip_edges().is_empty() else value.strip_edges() + "."
		output = output.replace("{%s.}" % name_text, prefixed)
		# The `&` a template writes before a name (`&{action}`) is a typed name's mark; a variable or an
		# expression takes the plain value (see EventSheetActionCodegen._drops_name_mark).
		if EventSheetActionCodegen.is_plain_value(value):
			output = output.replace("&{%s}" % name_text, value)
		output = output.replace("{%s}" % name_text, value)
	return output


static func _collect_class_level_raw_rows(entries: Array, into: Array) -> void:
	for entry: Variant in entries:
		if entry is RawCodeRow:
			into.append(entry)
		elif entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_collect_class_level_raw_rows(group.child_rows(), into)


## Recursively gathers tree-placed LocalVariable rows from the event tree (top level, groups
## and sub-events) so they can be emitted as class-level declarations.
static func _collect_tree_variables(entries: Array, into: Array) -> void:
	for entry: Variant in entries:
		if entry is LocalVariable:
			into.append(entry)
		elif entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_collect_tree_variables(group.child_rows(), into)
		elif entry is EventRow:
			_collect_tree_variables((entry as EventRow).sub_events, into)


## Walks every trigger / condition / action and adds ONE compile warning per distinct deprecated ACE.
## Deprecated ACEs still compile byte-for-byte (the covenant), so this is a nudge toward the replacement,
## not a build break. `seen` dedupes so a deprecated ACE used ten times warns once.
static func _collect_deprecated_aces(entries: Array, warnings: Array, seen: Dictionary) -> void:
	for entry: Variant in entries:
		if entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_collect_deprecated_aces(group.child_rows(), warnings, seen)
		elif entry is EventRow:
			var row: EventRow = entry as EventRow
			_warn_if_deprecated(row.trigger_provider_id, row.trigger_id, warnings, seen)
			for condition: Variant in row.conditions:
				if condition is ACECondition:
					_warn_if_deprecated((condition as ACECondition).provider_id, (condition as ACECondition).ace_id, warnings, seen)
			for action: Variant in row.actions:
				if action is ACEAction:
					_warn_if_deprecated((action as ACEAction).provider_id, (action as ACEAction).ace_id, warnings, seen)
			_collect_deprecated_aces(row.sub_events, warnings, seen)


## Appends a deprecation warning for one ACE if its descriptor is marked deprecated (and not already seen).
static func _warn_if_deprecated(provider_id: String, ace_id: String, warnings: Array, seen: Dictionary) -> void:
	if provider_id.strip_edges().is_empty() or ace_id.strip_edges().is_empty():
		return
	var key: String = "%s::%s" % [provider_id, ace_id]
	if seen.has(key):
		return
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor(provider_id, ace_id)
	if descriptor == null or not descriptor.is_deprecated:
		return
	seen[key] = true
	var detail: String = descriptor.deprecation_message.strip_edges()
	if not descriptor.replacement_ace_id.strip_edges().is_empty():
		detail += (" " if not detail.is_empty() else "") + "Use %s instead." % descriptor.replacement_ace_id.strip_edges()
	var message: String = "%s (%s) is deprecated." % [descriptor.get_list_name(), key]
	if not detail.is_empty():
		message += " " + detail
	warnings.append(message)


## The canonical @export prefix for the structured inspector attributes beyond the original
## tier set: range WITH its modifier tail, checkbox flags, the seven layer-mask grids,
## file/folder pickers, node-path type filters, int-backed enums, and storage. One builder
## drives the dict-variable path and the tree-variable path, so both emit byte-identical
## shapes and the importer's verify-gated extraction recognizes exactly one spelling.
## Returns "" when none of these attributes apply (callers fall through to the older tiers).
static func _structured_hint_prefix(attributes: Dictionary, type_name: String) -> String:
	if bool(attributes.get("storage", false)):
		return "@export_storage "
	# PropertyHints with no dedicated annotation ride @export_custom as named presets - the
	# dialog says "Password field", the file says exactly this.
	match str(attributes.get("custom_preset", "")):
		"password":
			if type_name == "String":
				return "@export_custom(PROPERTY_HINT_PASSWORD, \"\") "
		"expression":
			if type_name == "String":
				return "@export_custom(PROPERTY_HINT_EXPRESSION, \"\") "
		"link":
			if type_name in ["Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i"]:
				return "@export_custom(PROPERTY_HINT_LINK, \"\") "
	# A String that OFFERS choices but accepts free text: the suggestion dropdown. Choices ride the
	# hint string; anything typed still sticks (unlike @export_enum, which locks the set). Values
	# with quotes/commas are skipped - they cannot survive the comma-joined hint.
	if type_name == "String" and attributes.get("suggestions") is Array and not (attributes.get("suggestions") as Array).is_empty():
		var suggestion_values: PackedStringArray = PackedStringArray()
		for suggestion: Variant in attributes.get("suggestions"):
			var cleaned: String = str(suggestion).strip_edges()
			if not cleaned.is_empty() and not cleaned.contains("\"") and not cleaned.contains(","):
				suggestion_values.append(cleaned)
		if not suggestion_values.is_empty():
			return "@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, \"%s\") " % ",".join(suggestion_values)
	# Exp-easing WITH flags (plain exp_easing keeps its original branch, byte-unchanged).
	if type_name == "float" and bool(attributes.get("exp_easing", false)) and attributes.get("exp_easing_flags") is Array and not (attributes.get("exp_easing_flags") as Array).is_empty():
		var easing_flags: PackedStringArray = PackedStringArray()
		for easing_flag: Variant in attributes.get("exp_easing_flags"):
			if str(easing_flag) in ["attenuation", "positive_only"]:
				easing_flags.append("\"%s\"" % str(easing_flag))
		if not easing_flags.is_empty():
			return "@export_exp_easing(%s) " % ", ".join(easing_flags)
	var numeric: bool = type_name == "int" or type_name == "float"
	if attributes.get("range") is Dictionary and numeric:
		var range_spec: Dictionary = attributes.get("range")
		var arguments: PackedStringArray = PackedStringArray([
			str(range_spec.get("min", "0")), str(range_spec.get("max", "100")), LocalVariable.range_step(range_spec),
		])
		# A step the source left to Godot (`@export_range(1, 3)`) stays unwritten, unless a modifier
		# follows, which needs the step written in front of it (Godot's default).
		var unwritten_step: bool = LocalVariable.range_step_unwritten(range_spec)
		# Fixed modifier order keeps the byte gate deterministic; hand-written other orders
		# stay verbatim hints (graceful degradation, never corruption).
		if bool(range_spec.get("or_greater", false)):
			arguments.append("\"or_greater\"")
		if bool(range_spec.get("or_less", false)):
			arguments.append("\"or_less\"")
		if bool(range_spec.get("exp", false)):
			arguments.append("\"exp\"")
		if bool(range_spec.get("hide_slider", false)):
			arguments.append("\"hide_slider\"")
		var angle: String = str(range_spec.get("angle", "")).strip_edges()
		if angle == "radians_as_degrees" or angle == "degrees":
			arguments.append("\"%s\"" % angle)
		var suffix: String = str(range_spec.get("suffix", "")).strip_edges()
		if not suffix.is_empty() and not suffix.contains("\""):
			arguments.append("\"suffix:%s\"" % suffix)
		if unwritten_step and arguments.size() == 3:
			arguments.remove_at(2)
		return "@export_range(%s) " % ", ".join(arguments)
	if type_name == "int" and attributes.get("flags") is Array and not (attributes.get("flags") as Array).is_empty():
		return "@export_flags(%s) " % ", ".join(_labeled_value_arguments(attributes.get("flags")))
	if type_name == "int" and attributes.get("enum_values") is Array and not (attributes.get("enum_values") as Array).is_empty():
		return "@export_enum(%s) " % ", ".join(_labeled_value_arguments(attributes.get("enum_values")))
	if type_name == "int" and not str(attributes.get("layers", "")).strip_edges().is_empty():
		var layer_kind: String = str(attributes.get("layers")).strip_edges()
		if layer_kind in ["2d_physics", "2d_render", "2d_navigation", "3d_physics", "3d_render", "3d_navigation", "avoidance"]:
			return "@export_flags_%s " % layer_kind
	if type_name == "String" and attributes.get("file") is Dictionary:
		var file_spec: Dictionary = attributes.get("file")
		var global_scope: String = "global_" if bool(file_spec.get("global", false)) else ""
		if str(file_spec.get("mode", "file")) == "dir":
			return "@export_%sdir " % global_scope
		# `@export_file_path` keeps the path as typed; it has no global form, so global wins.
		var file_word: String = "file_path" if bool(file_spec.get("plain_path", false)) and global_scope.is_empty() else "file"
		var filters: PackedStringArray = PackedStringArray()
		for filter_entry: Variant in file_spec.get("filters", []):
			var filter_text: String = str(filter_entry).strip_edges()
			if not filter_text.is_empty() and not filter_text.contains("\""):
				filters.append("\"%s\"" % filter_text)
		if filters.is_empty():
			return "@export_%s%s " % [global_scope, file_word]
		return "@export_%s%s(%s) " % [global_scope, file_word, ", ".join(filters)]
	if type_name == "NodePath" and attributes.get("node_path_types") is Array and not (attributes.get("node_path_types") as Array).is_empty():
		var type_filters: PackedStringArray = PackedStringArray()
		for filter_type: Variant in attributes.get("node_path_types"):
			var type_text: String = str(filter_type).strip_edges()
			if not type_text.is_empty() and not type_text.contains("\""):
				type_filters.append("\"%s\"" % type_text)
		if not type_filters.is_empty():
			return "@export_node_path(%s) " % ", ".join(type_filters)
	# Your own hint: any PROPERTY_HINT_* with its hint string and, when written, the usage flags -
	# the way in for every hint without an annotation of its own. The hint must be a bare constant
	# name and the text must carry no quote or backslash, or there is no single spelling to write.
	if attributes.get("custom_hint") is Dictionary:
		var custom: Dictionary = attributes.get("custom_hint")
		var hint_name: String = str(custom.get("hint", "")).strip_edges()
		var hint_text: String = str(custom.get("text", ""))
		var usage: String = str(custom.get("usage", "")).strip_edges()
		if hint_name.is_valid_identifier() and not hint_text.contains("\"") and not hint_text.contains("\\"):
			if usage.is_empty():
				return "@export_custom(%s, \"%s\") " % [hint_name, hint_text]
			return "@export_custom(%s, \"%s\", %s) " % [hint_name, hint_text, usage]
	return ""


## Formats [{label, value}] entries for @export_flags / @export_enum: "Fire" or "Fire:1".
## Values are stored as STRINGS and re-emitted verbatim, never re-derived integers, so the
## exact source spelling round-trips.
static func _labeled_value_arguments(entries: Array) -> PackedStringArray:
	var arguments: PackedStringArray = PackedStringArray()
	for entry: Variant in entries:
		if not (entry is Dictionary):
			continue
		var label: String = str((entry as Dictionary).get("label", "")).strip_edges()
		if label.is_empty() or label.contains("\""):
			continue
		var value: String = str((entry as Dictionary).get("value", "")).strip_edges()
		arguments.append("\"%s\"" % label if value.is_empty() else "\"%s:%s\"" % [label, value])
	return arguments


## Emits the class-level declaration for one tree-placed variable (const / @export var / var).
## `refresh_inspector` is true when a Show if / Lock unless reads this variable: with no setter of its
## own it then declares one that refreshes the Inspector (see inspector_condition_controllers).
static func _emit_tree_variable_line(local_var: LocalVariable, refresh_inspector: bool = false) -> String:
	var declaration: String = _emit_tree_variable_declaration(local_var, refresh_inspector)
	# The note at the end of the line, behind the spacing the file used. A property's accessors end the
	# declaration on lines of their own, so a note there is not carried.
	if local_var != null and not local_var.trailing_comment.strip_edges().is_empty() and not declaration.is_empty() \
			and not local_var.has_property_accessors() and local_var.written_value.is_empty():
		declaration += (ACTION_NOTE_MARKER if local_var.trailing_marker.is_empty() else local_var.trailing_marker) \
			+ local_var.trailing_comment.replace("\n", " ").strip_edges()
	elif local_var != null and not local_var.trailing_comment.strip_edges().is_empty() and local_var.has_property_accessors() \
			and local_var.written_value.is_empty() and declaration.contains(":\n"):
		# A property's note stands at the end of its first line, behind the `:` that opens the accessors.
		var first_break: int = declaration.find(":\n") + 1
		declaration = declaration.left(first_break) + (ACTION_NOTE_MARKER if local_var.trailing_marker.is_empty() else local_var.trailing_marker) \
			+ local_var.trailing_comment.replace("\n", " ").strip_edges() + declaration.substr(first_break)
	# A value the file wrote over several lines goes back on those lines while it reads as it did. It
	# ends the declaration, so the one line it was joined into is the declaration's own ending.
	if local_var == null or local_var.written_value.is_empty():
		return declaration
	var one_line: String = str(local_var.written_value.get("one_line", ""))
	# A property's accessors follow the declaration on lines of their own; the value ends the first line,
	# behind the `:` that opens them.
	var accessors: String = ""
	if local_var.has_property_accessors() and declaration.contains(":\n"):
		accessors = declaration.substr(declaration.find(":\n") + 1)
		declaration = declaration.left(declaration.find(":\n") + 1)
	var closer: String = ":" if not accessors.is_empty() else ""
	if one_line.is_empty() or not declaration.ends_with(one_line + closer):
		return declaration + accessors
	return declaration.left(declaration.length() - one_line.length() - closer.length()) \
		+ EventForgeValueLines.written(str(local_var.default_value), local_var.written_value) + closer + accessors


## The declaration itself, every value on one line; _emit_tree_variable_line puts back the lines a
## value was written over.
static func _emit_tree_variable_declaration(local_var: LocalVariable, refresh_inspector: bool = false) -> String:
	if local_var == null or local_var.name.strip_edges().is_empty():
		return ""
	# A Static local is written as a local and lives as a member: two lines, the marker that says
	# which row the member belongs to and the member itself. Every other branch below is about how a
	# declaration is spelled; this one is about WHERE the declaration ended up, so it answers first.
	if local_var.static_local:
		return "%s\n%s" % [STATIC_LOCAL_MARKER % local_var.name, static_local_declaration(local_var)]
	# An exported packed list starts as its constructor, because the editor opens a bare `[]` one empty and the
	# next save drops what was saved in it. A line a script already had with the bare list keeps it (the flag the
	# importer sets) until the variable is edited or the row's own fix clears it.
	if local_var.exported and not local_var.kept_list_spelling and not local_var.is_constant and not local_var.onready \
			and not local_var.inferred_type:
		var packed_default: String = ""
		if local_var.expression_default:
			if local_var.default_value is String:
				var written: String = str(local_var.default_value)
				packed_default = load(PACKED_LISTS).expression_for(local_var.type_name, written)
				if packed_default == written:
					packed_default = ""
		else:
			packed_default = load(PACKED_LISTS).default_for(local_var.type_name, local_var.default_value)
		if not packed_default.is_empty():
			local_var = local_var.duplicate()
			local_var.default_value = packed_default
			local_var.expression_default = true
	# Tier 3 custom-drawer prefix (if any): a structured @export_custom marker, computed once so it can both
	# gate its branch and fill it. Empty for non-drawer vars, so their emission stays byte-unchanged.
	var drawer_prefix: String = ""
	if local_var.exported and local_var.attributes is Dictionary:
		drawer_prefix = _drawer_export_prefix(local_var.attributes, local_var.type_name)
	var var_line: String
	# The inferred-type walrus spelling (`var hp := 100`) re-emits exactly as written - the
	# default is verbatim source text. Wins over every hint branch: a `:=` declaration carries
	# no type to hang a hint on, and the byte gate rejects any other rendering of it.
	if local_var.inferred_type:
		var walrus_prefix: String = ""
		if local_var.onready:
			walrus_prefix = "@onready "
		elif local_var.is_static:
			walrus_prefix = "static "
		elif local_var.exported:
			# A hinted export keeps its annotation as written (`@export_range(1, 1000) var row_size := 100`).
			walrus_prefix = "@export " if local_var.export_hint.strip_edges().is_empty() \
				else local_var.export_hint.strip_edges() + " "
		var_line = "%s%s %s := %s" % [walrus_prefix, "const" if local_var.is_constant else "var", local_var.name, str(local_var.default_value)]
	elif local_var.is_constant:
		# A constant whose value is an expression (`preload("res://a.tscn")`, `tan(deg_to_rad(30))`, a
		# value written over several lines) keeps that value as the text it was written as (see
		# _emit_tree_variable_line); every other constant's value is a literal.
		var constant_value: String = str(local_var.default_value) \
			if local_var.expression_default \
			else _to_code_literal(local_var.default_value)
		var_line = "const %s: %s = %s" % [local_var.name, local_var.type_name, constant_value]
	# @onready: deferred init (node refs like $Path). The default is a raw EXPRESSION, emitted
	# verbatim (not a quoted literal) so `$Sprite2D` / `get_node(...)` stay code, not strings.
	elif local_var.onready:
		var_line = "@onready var %s: %s = %s" % [local_var.name, local_var.type_name, str(local_var.default_value)]
	# Combo: exported String with options -> @export_enum dropdown in the Inspector.
	elif local_var.exported and local_var.type_name == "String" and not local_var.options.is_empty():
		var_line = "%s var %s: String = %s" % [_export_enum_prefix(local_var.options), local_var.name, _to_code_literal(local_var.default_value)]
	# Tier 3 drawer: a structured @export_custom marker (progress_bar / vector_dial / swatch_row / …), emitted
	# from attributes so it round-trips identically to the dict-var path instead of staying a verbatim hint.
	elif not drawer_prefix.is_empty():
		# Expression defaults re-emit verbatim like the structured branch - this includes the
		# setter-suffixed form ("= 120:" on a clamped var), whose drawer otherwise failed the
		# extraction verify and stranded as a verbatim hint.
		var drawer_default: String = str(local_var.default_value) if local_var.expression_default else _to_code_literal(local_var.default_value)
		var_line = "%svar %s: %s = %s" % [drawer_prefix, local_var.name, local_var.type_name, drawer_default]
	# Structured hint families (range + modifiers / flags / layers / file / node path /
	# int-enum / storage): the shared canonical builder, so tree variables round-trip these
	# as editable attributes instead of verbatim hints.
	elif local_var.exported and local_var.attributes is Dictionary and not _structured_hint_prefix(local_var.attributes, local_var.type_name).is_empty():
		# Expression defaults (NodePath(""), Vector2.ZERO) re-emit verbatim, exactly like the
		# plain-var branch below - a quoted literal would fail the round-trip byte gate.
		var structured_default: String = str(local_var.default_value) if local_var.expression_default else _to_code_literal(local_var.default_value)
		var_line = "%svar %s: %s = %s" % [_structured_hint_prefix(local_var.attributes, local_var.type_name), local_var.name, local_var.type_name, structured_default]
	# Color with the "no alpha" attribute → @export_color_no_alpha (a solid RGB-only swatch in the Inspector).
	# Structured (from attributes) so it round-trips into the dialog tick, not a verbatim hint.
	elif local_var.exported and local_var.attributes is Dictionary and bool((local_var.attributes as Dictionary).get("no_alpha", false)) and local_var.type_name == "Color":
		var_line = "@export_color_no_alpha var %s: %s = %s" % [local_var.name, local_var.type_name, _to_code_literal(local_var.default_value)]
	# String "multiline" → @export_multiline (a tall text box in the Inspector).
	elif local_var.exported and local_var.attributes is Dictionary and bool((local_var.attributes as Dictionary).get("multiline", false)) and local_var.type_name == "String":
		var_line = "@export_multiline var %s: %s = %s" % [local_var.name, local_var.type_name, _to_code_literal(local_var.default_value)]
	# float "exponential easing" → @export_exp_easing (a curve handle in the Inspector for attenuation values).
	elif local_var.exported and local_var.attributes is Dictionary and bool((local_var.attributes as Dictionary).get("exp_easing", false)) and local_var.type_name == "float":
		var_line = "@export_exp_easing var %s: %s = %s" % [local_var.name, local_var.type_name, _to_code_literal(local_var.default_value)]
	# String "placeholder" → @export_placeholder("hint") (grey hint text shown in the empty field).
	elif local_var.exported and local_var.type_name == "String" and local_var.attributes is Dictionary and not str((local_var.attributes as Dictionary).get("placeholder", "")).strip_edges().is_empty() and not str((local_var.attributes as Dictionary).get("placeholder", "")).contains("\""):
		var_line = "@export_placeholder(\"%s\") var %s: %s = %s" % [str((local_var.attributes as Dictionary).get("placeholder")).strip_edges(), local_var.name, local_var.type_name, _to_code_literal(local_var.default_value)]
	# An Inspector button: `@export_tool_button("Bake", "Bake") var bake = _bake`. The one export
	# family emitted WITHOUT a `: Type`, because the value is the function the button calls and Godot's
	# own spelling annotates nothing. The arguments are the author's own, kept verbatim on the
	# attribute, so a one-argument and a two-argument button both re-emit as they were written.
	elif local_var.exported and local_var.attributes is Dictionary \
			and (local_var.attributes as Dictionary).get("tool_button") is Dictionary:
		var button: Dictionary = (local_var.attributes as Dictionary)["tool_button"] as Dictionary
		var_line = "@export_tool_button(%s) var %s%s = %s" % [
			str(button.get("args", "")), local_var.name, ": Callable" if bool(button.get("typed", false)) else "", str(local_var.default_value)]
	# Hinted export (@export_range / @export_file / @export_flags / …): the annotation is kept verbatim.
	elif not local_var.export_hint.strip_edges().is_empty():
		var hinted_default: String = str(local_var.default_value) if local_var.expression_default else _to_code_literal(local_var.default_value)
		var_line = "%s var %s: %s = %s" % [local_var.export_hint, local_var.name, local_var.type_name, hinted_default]
	else:
		var export_prefix: String = "static " if local_var.is_static else ("@export " if local_var.exported else "")
		# A bare-expression default (Vector2.ZERO, Color.RED, Type.CONST) emits VERBATIM; a literal
		# goes through _to_code_literal (which quotes strings). This keeps a `= Vector2.ZERO` var a
		# first-class row instead of stranding it as a GDScript block over a quoted `"Vector2.ZERO"`.
		var default_code: String = str(local_var.default_value) if local_var.expression_default else _to_code_literal(local_var.default_value)
		var_line = "%svar %s: %s = %s" % [export_prefix, local_var.name, local_var.type_name, default_code]
	# A declaration written with no type (`@export var damage = 3`) leaves the `: int` out; every
	# branch above spells the declaration `var name: Type` (or `const`), so that one cut is the change.
	if local_var.untyped and not local_var.inferred_type:
		for keyword: String in ["var ", "const "]:
			var typed_head: String = "%s%s: %s" % [keyword, local_var.name, local_var.type_name]
			if var_line.contains(typed_head):
				var_line = var_line.replace(typed_head, keyword + local_var.name)
				break
	# A declaration written with no initial value (`@export var spark: PackedScene`) keeps that
	# spelling for as long as its default is still empty. Every branch above renders an empty default
	# as `null` (a literal) or `<null>` (an expression), so dropping that one tail is the whole change;
	# a const always has a value and the walrus has nothing to infer from, so neither is touched.
	if local_var.no_default and typeof(local_var.default_value) == TYPE_NIL \
			and not local_var.is_constant and not local_var.inferred_type:
		for empty_tail: String in [" = null", " = <null>"]:
			if var_line.ends_with(empty_tail):
				var_line = var_line.substr(0, var_line.length() - empty_tail.length())
				break
	# A property (setter and/or getter body set): suffix the declaration with `:` and emit the accessor
	# blocks beneath it. The bodies are stored verbatim + dedented, so re-indenting them one/two tabs
	# reproduces the source exactly (the lift byte-gate below refuses anything that does not).
	if local_var.has_property_accessors():
		var_line = _append_property_accessors(local_var, var_line)
	elif _reacts_to_changes(local_var, refresh_inspector):
		# The setter the variable's options write (On changed, the Inspector refresh). A setter the author
		# wrote wins above: their body says what happens on a change, and On changed stands aside for it.
		var reaction: PackedStringArray = PackedStringArray([var_line + ":"])
		reaction.append_array(_reaction_setter_lines("%s = value" % local_var.name, local_var.attributes, refresh_inspector))
		var_line = "\n".join(reaction)
	# Inspector grouping rides in front, matching the dict-var path (_emit_variables) byte-for-byte so the
	# round-trip lift can absorb it back onto the variable instead of stranding it as a GDScript block.
	# A type written with a space before its colon keeps it (`var tween : Tween`).
	if local_var.spaced_colon:
		var spaced_head: String = "%s: " % local_var.name
		var spaced_at: int = var_line.find(spaced_head)
		if spaced_at > 0:
			var_line = var_line.left(spaced_at) + local_var.name + " : " + var_line.substr(spaced_at + spaced_head.length())
	var leading_text: String = "" if local_var.leading_lines.is_empty() or _words_lead_the_doc(local_var) else "\n".join(local_var.leading_lines) + "\n"
	return _tree_variable_group_prefix(local_var) + leading_text + var_line


## Whether the variable's own leading lines (its annotation words) are written above its `##` description
## rather than under it: the spelling a built pack has, where Godot keeps the description because nothing
## but the description sits directly above the member. The importer sets the attribute `words_first` when it
## finds the words written that way, so the file writes back as it was.
static func _words_lead_the_doc(local_var: LocalVariable) -> bool:
	return local_var.attributes is Dictionary and bool((local_var.attributes as Dictionary).get("words_first", false))


## The member line a Static local compiles to: `var _hits_taken := 0`. Private (the row is a
## local, so nothing outside its event should reach it) and inferred, because the row already says
## the type in words and the literal carries it. A float whose literal reads as a whole number spells
## the fraction out, or `:=` would infer int and refuse the first fractional assignment.
static func static_local_declaration(local_var: LocalVariable) -> String:
	if local_var == null or local_var.name.strip_edges().is_empty():
		return ""
	var literal: String = str(local_var.default_value) if local_var.expression_default \
		else _to_code_literal(local_var.default_value)
	if local_var.type_name.strip_edges() == "float" and literal.is_valid_int():
		literal = "%s.0" % literal
	# `:=` has nothing to infer from `null` - the resource types (Texture2D, Curve, Gradient) parse
	# their empty default to exactly that, and so does any type left with no initial value. Godot
	# refuses such a script with "Cannot infer the type of 'variable'", which is a silent fault: the
	# compile reports success and the emitted file simply does not parse. So a null spells its type.
	if literal == "null":
		var declared_type: String = local_var.type_name.strip_edges()
		return "var %s: %s = null" % [LocalVariable.static_local_member(local_var.name),
			declared_type if not declared_type.is_empty() else "Variant"]
	return "var %s := %s" % [LocalVariable.static_local_member(local_var.name), literal]


## Appends `set(param):` / `get:` accessor blocks under a property declaration. The declaration gains a
## trailing `:`; each accessor body line is re-indented one tab under its header (two tabs total from the
## var). Canonical order is setter then getter, matching what the property dialog authors and what the lift
## re-emits, so a hand-written variant that differs fails the byte-gate and stays a verbatim block.
static func _append_property_accessors(local_var: LocalVariable, declaration_line: String) -> String:
	var out: PackedStringArray = PackedStringArray([declaration_line + ":"])
	# The NAMED spelling (`set = _set_health,` / `get = _get_health`) is the whole property when it is
	# used: the functions live elsewhere in the file as ordinary functions, and this is only the
	# declaration pointing at them. The comma belongs to the FIRST of the two lines and only when a
	# second follows, which is Godot's own grammar and the one place this shape can go wrong.
	if local_var.has_named_accessors():
		var named: PackedStringArray = PackedStringArray()
		if not local_var.setter_name.strip_edges().is_empty():
			named.append("\tset = %s" % local_var.setter_name.strip_edges())
		if not local_var.getter_name.strip_edges().is_empty():
			named.append("\tget = %s" % local_var.getter_name.strip_edges())
		for index: int in range(named.size()):
			out.append(named[index] + ("," if index < named.size() - 1 else ""))
		return "\n".join(out)
	# The order and the one-line spelling a hand-written property was opened with (`get: return x`
	# above `set(value): x = value`), when it was; the canonical setter-then-getter blocks otherwise.
	# An accessor whose body has grown past one line writes the block form, whatever it was before.
	var layout: PackedStringArray = PackedStringArray(local_var.get_meta(ACCESSOR_LAYOUT_META, PackedStringArray(["set", "get"])))
	for accessor: String in ["set", "get"]:
		if not layout.has(accessor) and not layout.has(accessor + INLINE_ACCESSOR):
			layout.append(accessor)
	for accessor: String in layout:
		var body: String = local_var.setter_body if accessor.begins_with("set") else local_var.getter_body
		if body.strip_edges().is_empty():
			continue
		var accessor_header: String = "\tget:"
		if accessor.begins_with("set"):
			accessor_header = "\tset(%s):" % (local_var.setter_param.strip_edges()
				if not local_var.setter_param.strip_edges().is_empty() else "value")
		if accessor.ends_with(INLINE_ACCESSOR) and not body.contains("\n"):
			out.append("%s %s" % [accessor_header, body])
			continue
		out.append(accessor_header)
		for body_line: String in body.split("\n"):
			out.append("\t\t%s" % body_line)
	return "\n".join(out)


## The meta a property opened from a file carries when its accessors were not the canonical
## setter-then-getter blocks: the accessors in written order, `set` / `get`, each with INLINE_ACCESSOR
## on the end when it was written on its header's own line. Set by the importer, read above.
const ACCESSOR_LAYOUT_META := "__accessor_layout"
const INLINE_ACCESSOR := "_inline"


## Decodes a table-column enum type token: "enum(circle|ring|rect)" -> ["circle", "ring", "rect"];
## returns [] for any non-enum token (String/int/float/bool or malformed), so callers fall back to
## their plain-type path. The `|` option delimiter is chosen because it avoids every reserved marker
## char ( , = : " ), so the option list survives the column/name/type/marker splits verbatim. Shared by
## the compiler emit, the importer lift, the editor drawer parse, and the variable dialog so all four
## agree on the encoding (a mismatch would silently downgrade an enum column to free text).
## Returns {key, label} pairs - the same shape an ACE param's options use, so one convention covers
## both. A bare entry is its own label, which is what every option shipped before labels existed is.
static func table_enum_options(type_token: String) -> Array:
	var token: String = type_token.strip_edges()
	if not token.begins_with("enum(") or not token.ends_with(")"):
		return []
	var options: Array = []
	for entry: String in token.substr(5, token.length() - 6).split("|"):
		var pair: Dictionary = table_enum_pair(entry)
		if not pair.is_empty():
			options.append(pair)
	return options


## One marker entry -> {key, label}, or {} when it is unusable.
##
## `gte=>= (at least)` labels a choice, so the designer reads ">= (at least)" while the cell stores
## `gte`. The separator is `=` for a reason that makes the whole scheme safe: a bare `=` has ALWAYS
## been rejected inside an option (see _valid_enum_option), so no marker written before labels
## existed can contain one. The pair form is therefore unambiguous against every file already on
## disk, and needs no escape character - which matters, because the obvious escape lead-ins are all
## either legal in options today or fatal inside the double-quoted GDScript literal the marker rides.
## An `=` is a pair separator ONLY when both sides stand on their own. That one condition is what
## lets a comparison operator still be a plain stored value: `<=` tries to split into key `<` and an
## empty label, fails, and falls through to being the bare key `<=`. Without it, declaring
## `enum(==|!=|<|<=|>|>=)` silently kept only `<` and `>`.
static func table_enum_pair(entry: String) -> Dictionary:
	var text: String = entry.strip_edges()
	if text.is_empty():
		return {}
	var split_at: int = text.find("=")
	if split_at > 0:
		var key: String = text.substr(0, split_at).strip_edges()
		var label: String = text.substr(split_at + 1).strip_edges()
		if _valid_enum_option(key) and _valid_enum_label(label):
			return {"key": key, "label": _unescape_marker_label(label)}
	# Not a pair, so the whole entry is the key. It may carry `=` - that is exactly what makes
	# `==`, `<=`, `>=` and `!=` storable - but nothing that would break one of the splits.
	return {"key": text, "label": text} if _valid_enum_key(text) else {}


## The plain cell kinds a table column can declare. "texture" holds a picture's res:// path as text,
## so the rows stay plain data the game reads with load().
const TABLE_CELL_TYPES: Array[String] = ["String", "key", "int", "float", "bool", "color", "texture"]
## The two notes a table column can carry of its own, in the order they ride the marker.
const TABLE_COLUMN_NOTES: Array[String] = ["default", "about"]


## A table column's own Default (what a new row starts with) and Description (what the column
## holds) ride the marker after its columns: `:default=<one per column, | between>` and
## `:about=<...>`, each value escaped like a choice label. A part is written only when some column
## has one, so every grid without notes is byte-for-byte what it was. A note carrying a backslash
## or a line break is left out: the marker is a quoted GDScript string, and it would change there.
static func table_column_notes(columns: Array) -> String:
	var tail: String = ""
	for note: String in TABLE_COLUMN_NOTES:
		var values: PackedStringArray = PackedStringArray()
		var any: bool = false
		for column: Variant in columns:
			var value: String = str((column as Dictionary).get(note, "")).strip_edges() if column is Dictionary else ""
			if value.contains("\\") or value.contains("\n"):
				value = ""
			any = any or not value.is_empty()
			values.append(_escape_marker_label(value))
		if any:
			tail += ":%s=%s" % [note, "|".join(values)]
	return tail


## The part that names a table's weight column, always the LAST part of the marker: `:weight=<column>`.
## It turns on the share column, the odds bar and the roll button in the Inspector. A plugin that
## does not know the part reads the line as it always read it and keeps the rest of the marker.
const TABLE_WEIGHT_KEY: String = "weight"


## The marker's weight part for a table whose attributes name a weight column, or "" when they name
## none or name a column that is not a written int or float one (a part nothing could read back).
static func table_weight_tail(attributes: Dictionary, written_columns: Array) -> String:
	var wanted: String = str(attributes.get("table_weight_column", "")).strip_edges()
	if wanted.is_empty():
		return ""
	for column: Variant in written_columns:
		if column is Dictionary and str((column as Dictionary).get("name", "")).strip_edges() == wanted 				and str((column as Dictionary).get("type", "")) in ["int", "float"]:
			return ":%s=%s" % [TABLE_WEIGHT_KEY, wanted]
	return ""


## Splits a marker's parts after the columns into the column notes and the weight column's name: the
## trailing `weight=<name>` part comes off, everything else is returned untouched.
static func peel_table_weight(parts: Array) -> Dictionary:
	if not parts.is_empty() and str(parts[parts.size() - 1]).begins_with(TABLE_WEIGHT_KEY + "="):
		return {"parts": parts.slice(0, parts.size() - 1), "weight": str(parts[parts.size() - 1]).substr(TABLE_WEIGHT_KEY.length() + 1)}
	return {"parts": parts, "weight": ""}


## The inverse of table_column_notes: folds the marker's `default=` / `about=` parts into the
## columns read from it. False when a part is not one of them or does not name every column, so
## the reader leaves the line as it was written rather than guess.
static func read_table_column_notes(columns: Array, parts: Array) -> bool:
	for part: Variant in parts:
		var text: String = str(part)
		var note: String = text.get_slice("=", 0)
		if not note in TABLE_COLUMN_NOTES or not text.contains("="):
			return false
		var values: PackedStringArray = text.substr(note.length() + 1).split("|")
		if values.size() != columns.size():
			return false
		for index: int in columns.size():
			if not values[index].is_empty():
				(columns[index] as Dictionary)[note] = _unescape_marker_label(values[index])
	return true


## The value an option stores in the user's data. Accepts either shape, so an extension that builds
## table_columns by hand with plain strings keeps working.
static func table_enum_key(option: Variant) -> String:
	if option is Dictionary:
		return str((option as Dictionary).get("key", ""))
	return str(option)


## The text an option shows in the dropdown.
static func table_enum_label(option: Variant) -> String:
	if option is Dictionary:
		var pair: Dictionary = option as Dictionary
		return str(pair.get("label", pair.get("key", "")))
	return str(option)


## Encodes an option list into the marker type token: ["circle", "ring"] -> "enum(circle|ring)".
## Accepts plain strings or {key, label} pairs. A label that just repeats its key emits BARE, which
## is what keeps every option shipped today byte-identical (and the pack drift gate at zero).
## Returns "" when no option survives, so the column falls back to a plain String cell.
static func table_enum_type(options: Array) -> String:
	var clean: PackedStringArray = PackedStringArray()
	for option: Variant in options:
		var entry: String = table_enum_entry(option)
		if not entry.is_empty():
			clean.append(entry)
	if clean.is_empty():
		return ""
	return "enum(%s)" % "|".join(clean)


## One option -> its marker entry, or "" when the key cannot be written at all.
##
## The last guard is the load-bearing one: an entry is only emitted if reading it back yields the
## key we started from. That makes the round-trip self-checking rather than something to reason
## about case by case - a key like `a=b` would read back as the pair {a, b}, so it is refused
## instead of being written as something that means something else on the way in.
static func table_enum_entry(option: Variant) -> String:
	var key: String = table_enum_key(option).strip_edges()
	if not _valid_enum_key(key):
		return ""
	var label: String = table_enum_label(option).strip_edges()
	# A key carrying `=` cannot also carry a label (the split would land in the wrong place), so it
	# keeps its value and loses the prettier wording rather than losing the choice entirely.
	var bare: bool = label.is_empty() or label == key or key.contains("=") or not _valid_enum_label(label)
	if bare:
		return key if str(table_enum_pair(key).get("key", "")) == key else ""
	return "%s=%s" % [key, _escape_marker_label(label)]


## A bare KEY may carry `=`, because table_enum_pair only treats one as a separator when both sides
## stand on their own - so `<=` and `==` read back whole. Everything else that would break a split
## is still refused, and table_enum_entry re-reads what it is about to write, so a key that WOULD be
## mistaken for a pair is dropped rather than written.
static func _valid_enum_key(key: String) -> bool:
	var cleaned: String = key.strip_edges()
	if cleaned.is_empty():
		return false
	return not (cleaned.contains(",") or cleaned.contains(":") or cleaned.contains("\"") or cleaned.contains("|") or cleaned.contains("(") or cleaned.contains(")"))


## The stricter rule for the LEFT side of a labeled pair: a key that carries `=` cannot also carry a
## label, because the split would land in the wrong place. Also the historical rule for an option,
## which is what makes the pair form unambiguous against every marker written before labels existed.
static func _valid_enum_option(option: String) -> bool:
	var cleaned: String = option.strip_edges()
	if cleaned.is_empty():
		return false
	return not (cleaned.contains(",") or cleaned.contains("=") or cleaned.contains(":") or cleaned.contains("\"") or cleaned.contains("|") or cleaned.contains("(") or cleaned.contains(")"))


## The four characters a LABEL cannot carry literally, and the sequence each becomes. Every one is a
## split the marker depends on: `,` splits columns, `|` splits options, `:` splits the marker
## segments, and `"` would terminate the GDScript string literal the whole marker lives inside.
##
## `=` and parentheses are absent on purpose. A label needs both - ">= (at least)" is the motivating
## case - and both are already safe: the pair splits on the FIRST `=`, and the enum wrapper is
## stripped by index arithmetic that only ever consumes the final `)`.
##
## Escaping is applied to LABELS ONLY. A key is left exactly as it was, which is what keeps `<=` and
## `==` emitting as themselves - escaping `=` in keys would rewrite every operator column on disk.
const MARKER_ESCAPES: Dictionary = {",": "~2C", "|": "~7C", ":": "~3A", "\"": "~22"}


## The tilde is never itself escaped, so `~` stays an ordinary character and the sequence list is
## closed: exactly four spellings decode, everything else is literal text. That is what makes
## decode(encode(x)) == x AND encode(decode(t)) == t hold together - if the lead-in were escapable,
## two spellings would collapse to one value and the importer's byte gate would turn a working grid
## into a verbatim block on the next open.
static func _escape_marker_label(label: String) -> String:
	var output: String = label
	for literal: String in MARKER_ESCAPES:
		output = output.replace(literal, str(MARKER_ESCAPES[literal]))
	return output


static func _unescape_marker_label(label: String) -> String:
	var output: String = label
	for literal: String in MARKER_ESCAPES:
		output = output.replace(str(MARKER_ESCAPES[literal]), literal)
	return output


## With escaping in place a label only has to be non-empty - anything it carries is representable.
static func _valid_enum_label(label: String) -> bool:
	return not label.strip_edges().is_empty()


## The looks that keep Godot's own export line (see look_lines.gd), loaded by path so naming them does not
## widen what the first open of the editor compiles. The flag is checked first, so a variable with no such
## look never loads the file.
const LOOK_LINES_PATH: String = "res://addons/eventforge/look_lines.gd"


static func _look_lines() -> GDScript:
	return load(LOOK_LINES_PATH)


static func _looks_written_on_a_comment(attributes: Dictionary) -> bool:
	return bool(attributes.get("look_line", false)) and _look_lines().uses_comment(attributes)


## Tier 3 custom-drawer @export_custom prefix. The `eventsheet:<drawer>`
## marker rides an @export_custom hint string; the editor's EventSheetAttributeDrawers plugin recognises it
## and swaps in a richer control, while WITHOUT the plugin (or in an exported game) the property degrades to
## a plain field - the parity covenant is untouched. Returns "" when there's no drawer or the var type can't
## host it (so emission is unchanged). One helper drives BOTH _emit_variables (dict) and _emit_tree_variable_
## line (tree) so a drawer round-trips identically on either path. progress_bar/vector_dial read their numeric
## bounds from attributes.range; the other drawers carry no config.
static func _drawer_export_prefix(attributes: Dictionary, type_name: String) -> String:
	var drawer: String = str(attributes.get("drawer", "")).strip_edges()
	if drawer.is_empty():
		return _look_export_prefix(attributes)
	# A look that keeps Godot's own export line (EventForgeLookLines): the line is Godot's, the look rides
	# a comment line written by _decor_prefix_lines.
	if _looks_written_on_a_comment(attributes):
		return str(_look_lines().parts(attributes, type_name).get("prefix", ""))
	var bounds: Dictionary = attributes.get("range") if attributes.get("range") is Dictionary else {}
	var marker: String = ""
	match drawer:
		"progress_bar":
			if type_name != "int" and type_name != "float":
				return ""
			marker = "eventsheet:progress_bar:%s:%s" % [str(bounds.get("min", "0")), str(bounds.get("max", "100"))]
		"min_max":
			# Vector2 as a range: x = low end, y = high end; the bounds are the slider's track.
			if type_name != "Vector2":
				return ""
			marker = "eventsheet:min_max:%s:%s" % [str(bounds.get("min", "0")), str(bounds.get("max", "100"))]
		"toggle_row":
			# Fixed choices as one row of toggle buttons - the choices ride the marker (INSTEAD of
			# @export_enum: one annotation slot). A String stores the chosen word; an int stores its
			# index, the way a plain enum int already reads. Without the plugin the field degrades to
			# a plain field; the compiled game never depended on the buttons either way.
			if not (type_name in ["String", "int"]) or not (attributes.get("toggle_options") is Array):
				return ""
			var toggle_values: PackedStringArray = PackedStringArray()
			for toggle_option: Variant in attributes.get("toggle_options"):
				var cleaned_option: String = str(toggle_option).strip_edges()
				if not cleaned_option.is_empty() and not cleaned_option.contains(",") and not cleaned_option.contains(":") and not cleaned_option.contains("\""):
					toggle_values.append(cleaned_option)
			if toggle_values.is_empty():
				return ""
			marker = "eventsheet:toggle_row:%s" % ",".join(toggle_values)
			# Optional tails in a FIXED order (the reader walks them positionally, and the icon source
			# is last because a res:// path carries colons of its own).
			if bool(attributes.get("toggle_segmented", false)):
				marker += ":segmented"
			var icon_source: String = str(attributes.get("toggle_icons", "")).strip_edges()
			if not icon_source.is_empty() and not icon_source.contains("\"") and not icon_source.contains(","):
				marker += ":icons=%s" % icon_source
		"table":
			# Array of Dictionary rows edited as a grid; the column schema (name=type pairs) rides
			# the marker. Names that can't survive the joined form (separators, quotes) are skipped.
			# Both the untyped list and its typed form (Array[Dictionary]) host the grid - a typed row
			# list is the same data with a compile-time guarantee, and reaches the drawer as TYPE_ARRAY
			# either way. A list typed to a NON-Dictionary element (Array[int]) cannot hold rows, so it
			# still degrades to a plain field rather than emitting a grid it could never fill.
			if not (type_name in ["Array", "Array[Dictionary]"]) or not (attributes.get("table_columns") is Array):
				return ""
			var column_pairs: PackedStringArray = PackedStringArray()
			var written_columns: Array = []
			for column: Variant in attributes.get("table_columns"):
				if not (column is Dictionary):
					continue
				var column_name: String = str((column as Dictionary).get("name", "")).strip_edges()
				var column_type: String = str((column as Dictionary).get("type", "String")).strip_edges()
				if column_name.is_empty() or column_name.contains(",") or column_name.contains("=") or column_name.contains(":") or column_name.contains("\""):
					continue
				if column_type == "enum":
					# A fixed-choice String column: re-encode the option list as enum(a|b|c). An empty /
					# fully-invalid option list degrades to a plain String cell (never a broken marker).
					var enum_token: String = table_enum_type((column as Dictionary).get("options", []))
					column_type = enum_token if not enum_token.is_empty() else "String"
				elif column_type.begins_with("enum("):
					# A PRE-FORMED token, which is what EventSheets.resource_grid hands over. It used to
					# fall through to the catch-all below and be coerced to "String", so an API-built
					# dropdown silently shipped as a plain text column - and the suite never saw it,
					# because the wizard test stops at the descriptor and never reads the emitted marker.
					# Round-tripping it through the codec validates and canonicalises it instead.
					var formed_token: String = table_enum_type(table_enum_options(column_type))
					column_type = formed_token if not formed_token.is_empty() else "String"
				elif not column_type in TABLE_CELL_TYPES:
					column_type = "String"
				column_pairs.append("%s=%s" % [column_name, column_type])
				written_columns.append(column)
			if column_pairs.is_empty():
				return ""
			marker = "eventsheet:table:%s%s%s" % [",".join(column_pairs), table_column_notes(written_columns), table_weight_tail(attributes, written_columns)]
		"table_row":
			# An int that names a row of a table property on the same object, picked in the Inspector
			# by the row's name column. Both names ride the marker; the stored value stays the row's
			# number, so `drops[drop_row]` reads it in the game with or without the plugin.
			var row_table: String = str(attributes.get("table_row_table", "")).strip_edges()
			var row_column: String = str(attributes.get("table_row_column", "")).strip_edges()
			if type_name != "int" or not row_table.is_valid_identifier() or not row_column.is_valid_identifier():
				return ""
			marker = "eventsheet:table_row:%s:%s" % [row_table, row_column]
		"cards":
			# A list of Dictionaries, each of a KIND, edited as a reorderable list of cards. Three
			# words ride the marker and nothing else: which key holds the kind, which SCHEMA (a name
			# registered through the public API) says what the kinds are, and which key colours the
			# card's stripe. The rows themselves stay plain data - without the editor plugin the
			# property is an ordinary Array and the running game reads what it always read.
			if not (type_name in ["Array", "Array[Dictionary]"]):
				return ""
			var cards_schema: String = _cards_marker_word(attributes.get("cards_schema", ""), "")
			if cards_schema.is_empty():
				return ""
			marker = "eventsheet:cards:kind=%s,schema=%s,stripes=%s" % [
				_cards_marker_word(attributes.get("cards_kind_key", ""), "kind"),
				cards_schema,
				_cards_marker_word(attributes.get("cards_stripe_key", ""), "category")]
		"unit":
			# A float and the unit it is READ in. The unit list and the STORED unit ride the marker;
			# the stored unit is what the number in this file (and in the running game) means, so the
			# dropdown can never move it. Without the plugin the field degrades to a plain float.
			if type_name != "float" or not (attributes.get("unit_kinds") is Array):
				return ""
			var unit_values: PackedStringArray = PackedStringArray()
			for unit_kind: Variant in attributes.get("unit_kinds"):
				var cleaned_unit: String = str(unit_kind).strip_edges()
				if not cleaned_unit.is_empty() and not cleaned_unit.contains(",") and not cleaned_unit.contains(":") and not cleaned_unit.contains("|") and not cleaned_unit.contains("\"") and not unit_values.has(cleaned_unit):
					unit_values.append(cleaned_unit)
			if unit_values.is_empty():
				return ""
			var store_unit: String = str(attributes.get("unit_store", "")).strip_edges()
			if store_unit.is_empty() or not unit_values.has(store_unit):
				store_unit = unit_values[0]
			marker = "eventsheet:unit:kinds=%s,store=%s" % ["|".join(unit_values), store_unit]
		"corners":
			# Four numbers that are usually one number: a Vector4 read clockwise from the top-left
			# (x top-left, y top-right, z bottom-right, w bottom-left). The same shape serves corner
			# radii, margins and padding, so the marker says "corners" and nothing about what for.
			if type_name != "Vector4":
				return ""
			marker = "eventsheet:corners"
		"vector_dial":
			if type_name != "Vector2":
				return ""
			marker = "eventsheet:vector_dial:%s" % str(bounds.get("max", "100"))
		"swatch_row":
			if type_name != "Color":
				return ""
			marker = "eventsheet:swatch_row"
		"texture_preview":
			# Texture2D only - matches the dialog's per-type picker (a String-path variant was an inconsistency:
			# the picker never offered it, so editing such a var would silently drop the drawer).
			if type_name != "Texture2D":
				return ""
			marker = "eventsheet:texture_preview"
		"curve_editor":
			if type_name != "Curve":
				return ""
			marker = "eventsheet:curve_editor"
		_:
			return ""
	return "@export_custom(PROPERTY_HINT_NONE, \"%s\") " % marker


## The marker of a look that is a FILE, written from the two attributes any such look has: `look` (the
## file's name, which is the marker word) and `look_args` (one text per question, in file order). The
## compiler never reads the file, so nothing here knows what the look draws or which types it works on:
## the editor decides that when it draws the property. A value holding a quote, a colon or a line break
## cannot ride the marker, so the look writes nothing and the variable stays a plain field.
static func _look_export_prefix(attributes: Dictionary) -> String:
	var word: String = str(attributes.get("look", "")).strip_edges()
	if word.is_empty() or not word.is_valid_identifier():
		return ""
	var marker: String = "eventsheet:%s" % word
	var args: Variant = attributes.get("look_args")
	for arg: Variant in (args if args is Array else []):
		var text: String = str(arg)
		if text.contains("\"") or text.contains(":") or text.contains("\n") or text.contains("\\"):
			return ""
		marker += ":" + text
	return "@export_custom(PROPERTY_HINT_NONE, \"%s\") " % marker


## One word of the cards marker, or the fallback when the attribute is empty or carries a character
## the joined marker could not survive (a separator, an equals sign, a quote).
static func _cards_marker_word(value: Variant, fallback: String) -> String:
	var word: String = str(value).strip_edges()
	if word.is_empty():
		return fallback
	for forbidden: String in [",", ":", "=", "\"", "|"]:
		if word.contains(forbidden):
			return fallback
	return word


## One Inspector section line, as Godot spells it: `@export_group("Gun")`, or with the name prefix
## as the second argument when there is one (`@export_group("Bullet", "bullet")`). `level` is
## "category", "group" or "subgroup"; an empty title is the explicit end (`@export_group("")`).
## Public because the row's code echo and the variable dialog's preview write the same line.
static func export_section_line(level: String, title: String, prefix: String = "") -> String:
	if prefix.is_empty():
		return "@export_%s(\"%s\")" % [level, title]
	return "@export_%s(\"%s\", \"%s\")" % [level, title, prefix]


## A variable's description as its `##` lines, one a line of the text, each ending in a line break
## ("" for no description). A line left empty in the middle is written as a bare `##`, which keeps the
## block one block.
static func _doc_comment_lines(description: String) -> String:
	if description.strip_edges().is_empty():
		return ""
	var out: String = ""
	for doc_line: String in description.strip_edges().split("\n"):
		out += ("## %s" % doc_line.strip_edges() if not doc_line.strip_edges().is_empty() else "##") + "\n"
	return out


## @export_group/@export_subgroup lines emitted before an EXPORTED tree variable that carries Inspector
## grouping. Empty for non-exported or un-grouped vars (the common case - existing emission stays
## byte-identical). Must match _emit_variables' format exactly (the verify-lift compares against it).
static func _tree_variable_group_prefix(local_var: LocalVariable) -> String:
	var attributes: Dictionary = local_var.attributes if local_var.attributes is Dictionary else {}
	# A variable that is not exported has no Inspector lines to write, but its description is still its
	# `##` lines - every one of them - so it reads in the script and comes back on its row.
	if not local_var.exported:
		var plain_doc: String = str(attributes.get("tooltip", "")).strip_edges()
		if plain_doc.is_empty():
			plain_doc = local_var.description.strip_edges()
		return _doc_comment_lines(plain_doc)
	var prefix: String = ""
	# Decor first, then tooltip, then category/group/subgroup - same canonical order as the
	# dict-var path (_emit_variables), so the importer's absorb can verify-lift the whole block.
	# The ## doc attaches to the following @export var.
	for decor_line: String in _decor_prefix_lines(attributes, local_var.name, local_var.type_name):
		prefix += decor_line + "\n"
	# The description doubles as the Inspector tooltip: an explicit "tooltip" attribute wins, else the
	# plain description field is used (so a comment on a variable becomes its Inspector description).
	# Newlines collapse to spaces - a bare second line would break Godot's `##` doc-comment block.
	var tooltip: String = str(attributes.get("tooltip", "")).strip_edges()
	if tooltip.is_empty():
		tooltip = local_var.description.strip_edges()
	var doc_line: String = _doc_comment_lines(tooltip)
	# Both orders are ordinary Godot: this plugin writes the doc above the section lines, while
	# Godot's own convention writes `@export_group("…")` first and the doc directly above the variable
	# it documents. A variable opened from a file that used the second order carries that fact
	# (doc_after_group), so saving it back reproduces the file it came from byte for byte.
	var doc_after_group: bool = bool(attributes.get("doc_after_group", false))
	var words_above_doc: String = "\n".join(local_var.leading_lines) + "\n" if _words_lead_the_doc(local_var) and not local_var.leading_lines.is_empty() else ""
	if not doc_after_group:
		prefix += words_above_doc + doc_line
	var category: String = str(attributes.get("category", "")).strip_edges()
	if not category.is_empty():
		prefix += "@export_category(\"%s\")\n" % category
	var group: String = str(attributes.get("group", "")).strip_edges()
	if not group.is_empty():
		# The group-scoped show-if, as the plain `#` comment directly above the group line
		# (@export_group takes no hint string, so the comment is the only place it can ride).
		var group_predicate: String = str(attributes.get("group_show_if", "")).strip_edges()
		if not group_predicate.is_empty():
			prefix += "# @inspector_show_if %s\n" % group_predicate
		prefix += export_section_line("group", group, str(attributes.get("group_prefix", "")).strip_edges()) + "\n"
	elif bool(attributes.get("group_end", false)):
		prefix += export_section_line("group", "") + "\n"
	var subgroup: String = str(attributes.get("subgroup", "")).strip_edges()
	if not subgroup.is_empty():
		prefix += export_section_line("subgroup", subgroup, str(attributes.get("subgroup_prefix", "")).strip_edges()) + "\n"
	elif bool(attributes.get("subgroup_end", false)):
		prefix += export_section_line("subgroup", "") + "\n"
	if doc_after_group:
		prefix += words_above_doc + doc_line
	return prefix


## Inspector decor comment lines emitted before an exported variable's tooltip: a section header
## (`# @inspector_header Title` with an optional trailing `#rrggbb` accent) and an info note
## (`# @inspector_info text`). Plain `#` comments, never `##` - consecutive doc-comment lines merge
## into the Inspector's hover tooltip and decor must not. Editor-only: the drawers plugin reads them
## from the script source and renders a header label / info panel above the property; without the
## plugin (or in an exported game) they are inert comments - the parity covenant is untouched.
## The order is frozen and read back bottom-up by the importer: tabs, header, info, required,
## validate, action, link, choices, side by side. A new line extends it at an end, never in between;
## the texture size line is at the top end, above tabs.
static func _decor_prefix_lines(attributes: Dictionary, var_name: String = "", type_name: String = "") -> PackedStringArray:
	var decor: PackedStringArray = PackedStringArray()
	# Texture size: this field and the one beside it are a texture's width and height in pixels. The
	# optional words after it are the common sizes the Inspector offers as one click each.
	if attributes.has("texture_size"):
		var sizes: String = str(attributes.get("texture_size", "")).strip_edges()
		decor.append("# @inspector_texture_size %s" % sizes if not sizes.is_empty() else "# @inspector_texture_size")
	# Tabs: every @export_group of the object becomes a tab. It belongs to the whole object, so it
	# heads the block; without the plugin the groups stay the headings Godot draws.
	if bool(attributes.get("tabs", false)):
		decor.append("# @inspector_tabs")
	var header: String = str(attributes.get("header", "")).strip_edges()
	if not header.is_empty():
		var accent: String = str(attributes.get("header_color", "")).strip_edges()
		decor.append("# @inspector_header %s" % (header + " " + accent if not accent.is_empty() else header))
	var info: String = str(attributes.get("info", "")).strip_edges()
	if not info.is_empty():
		decor.append("# @inspector_info %s" % info)
	# Required: the editor shows a warning badge above the property while it is unset/empty
	# (a Resource slot left null, a String left ""). Editor-only, like all decor.
	if bool(attributes.get("required", false)):
		decor.append("# @inspector_required")
	# Validate: a sheet function returning a warning String ("" = valid); the editor calls it
	# while the property is edited and shows the returned message above the field. Needs a
	# @tool sheet to run in-editor (silent otherwise). Function names only - no arguments.
	var validate_function: String = str(attributes.get("validate", "")).strip_edges()
	if not validate_function.is_empty() and validate_function.is_valid_identifier():
		decor.append("# @inspector_validate %s" % validate_function)
	# Field button: a small button rendered WITH the property, calling a sheet function on click
	# (reroll_stats, refresh_preview). The optional label rides after the function name.
	var action_function: String = str(attributes.get("action", "")).strip_edges()
	if not action_function.is_empty() and action_function.is_valid_identifier():
		var action_label: String = str(attributes.get("action_label", "")).strip_edges()
		decor.append(("# @inspector_action %s %s" % [action_function, action_label]) if not action_label.is_empty() else "# @inspector_action %s" % action_function)
	# Link: two neighbouring numbers tied by an equals button. The line names BOTH fields (this one
	# first), because the pair is the point - a reader of the file sees the relation without opening
	# the editor. Editor-only like every decor: it emits no code, the drawers plugin draws the button
	# and keeps the ratio, and a project without the plugin simply has two ordinary numbers.
	var link_partner: String = str(attributes.get("link_with", "")).strip_edges()
	if not var_name.is_empty() and link_partner.is_valid_identifier() and link_partner != var_name:
		decor.append("# @inspector_link %s %s" % [var_name, link_partner])
	# Choices: a dropdown filled by a function of the script. The field still stores the plain word,
	# and the function only runs in the editor when the script is a @tool script, like Validate.
	var choices_function: String = str(attributes.get("choices_function", "")).strip_edges()
	if not choices_function.is_empty() and choices_function.is_valid_identifier():
		decor.append("# @inspector_choices %s" % choices_function)
	# Side by side: this field and the one declared after it share one line. Without the plugin they
	# are two ordinary lines.
	if bool(attributes.get("side_by_side", false)):
		decor.append("# @inspector_side_by_side")
	# Look: a look that keeps Godot's own export line names itself here, at the end nearest the variable.
	# Written only when the Godot line is, so a variable whose look cannot be written stays a plain field.
	if _looks_written_on_a_comment(attributes):
		var look_body: String = str(_look_lines().parts(attributes, type_name).get("body", ""))
		if not look_body.is_empty():
			decor.append(_look_lines().COMMENT_HEAD + look_body)
	return decor


## Canonical @export_enum prefix ("@export_enum(\"a\", \"b\")") - verify-lift relies on
## this exact form.
static func _export_enum_prefix(options: PackedStringArray) -> String:
	var quoted: PackedStringArray = PackedStringArray()
	for option: String in options:
		if not option.strip_edges().is_empty():
			quoted.append("\"%s\"" % option.strip_edges())
	return "@export_enum(%s)" % ", ".join(quoted)


## Converts a Variant to a deterministic code literal.
static func _to_code_literal(value: Variant) -> String:
	match typeof(value):
		TYPE_STRING:
			var text: String = str(value)
			if text.begins_with("\"") and text.ends_with("\""):
				return text
			return "\"%s\"" % text.replace("\\", "\\\\").replace("\"", "\\\"")
		TYPE_BOOL:
			return "true" if bool(value) else "false"
		TYPE_FLOAT:
			var float_text: String = str(float(value))
			var normalized_float_text: String = float_text.to_lower()
			if float_text.find(".") == -1 and normalized_float_text.find("e") == -1:
				float_text += ".0"
			return float_text
		TYPE_NIL:
			return "null"
		TYPE_ARRAY:
			# Canonical container literals (recursive, deterministic, str_to_var-parseable):
			# verify-lift depends on this exact spacing - change only with a lifter update.
			var parts: PackedStringArray = PackedStringArray()
			for item: Variant in (value as Array):
				parts.append(_to_code_literal(item))
			return "[%s]" % ", ".join(parts)
		TYPE_DICTIONARY:
			var entries: PackedStringArray = PackedStringArray()
			var dictionary_value: Dictionary = value as Dictionary
			for key: Variant in dictionary_value.keys():
				entries.append("%s: %s" % [_to_code_literal(key), _to_code_literal(dictionary_value[key])])
			return "{%s}" % ", ".join(entries)
		# Emit constructor literals for the common game-value types (so Vector/Color variables emit valid,
		# str_to_var-parseable GDScript that the importer round-trips - str(Vector2) would give "(0, 0)").
		# Components reuse the float rule, whose str() form is shortest-round-trippable, keeping re-emission
		# byte-stable.
		#
		# The WHOLE vector family is listed, not just the types someone happened to need: anything that
		# falls through to str() below emits a bare "(0, 0, 0)", which is not GDScript. That is a silent
		# fault - the compile reports success and the emitted file simply does not parse - so a missing
		# entry here costs a 3D user their whole sheet.
		TYPE_VECTOR2:
			var v2: Vector2 = value
			return "Vector2(%s, %s)" % [_to_code_literal(v2.x), _to_code_literal(v2.y)]
		TYPE_VECTOR2I:
			var v2i: Vector2i = value
			return "Vector2i(%s, %s)" % [_to_code_literal(v2i.x), _to_code_literal(v2i.y)]
		TYPE_VECTOR3:
			var v3: Vector3 = value
			return "Vector3(%s, %s, %s)" % [_to_code_literal(v3.x), _to_code_literal(v3.y), _to_code_literal(v3.z)]
		TYPE_VECTOR3I:
			var v3i: Vector3i = value
			return "Vector3i(%s, %s, %s)" % [_to_code_literal(v3i.x), _to_code_literal(v3i.y), _to_code_literal(v3i.z)]
		TYPE_VECTOR4:
			var v4: Vector4 = value
			return "Vector4(%s, %s, %s, %s)" % [_to_code_literal(v4.x), _to_code_literal(v4.y), _to_code_literal(v4.z), _to_code_literal(v4.w)]
		TYPE_VECTOR4I:
			var v4i: Vector4i = value
			return "Vector4i(%s, %s, %s, %s)" % [_to_code_literal(v4i.x), _to_code_literal(v4i.y), _to_code_literal(v4i.z), _to_code_literal(v4i.w)]
		TYPE_RECT2:
			var r2: Rect2 = value
			return "Rect2(%s, %s, %s, %s)" % [_to_code_literal(r2.position.x), _to_code_literal(r2.position.y), _to_code_literal(r2.size.x), _to_code_literal(r2.size.y)]
		TYPE_RECT2I:
			var r2i: Rect2i = value
			return "Rect2i(%s, %s, %s, %s)" % [_to_code_literal(r2i.position.x), _to_code_literal(r2i.position.y), _to_code_literal(r2i.size.x), _to_code_literal(r2i.size.y)]
		TYPE_QUATERNION:
			var quat: Quaternion = value
			return "Quaternion(%s, %s, %s, %s)" % [_to_code_literal(quat.x), _to_code_literal(quat.y), _to_code_literal(quat.z), _to_code_literal(quat.w)]
		TYPE_COLOR:
			var col: Color = value
			return "Color(%s, %s, %s, %s)" % [_to_code_literal(col.r), _to_code_literal(col.g), _to_code_literal(col.b), _to_code_literal(col.a)]
		# A packed list is written as its constructor: a bare `[...]` is an Array to GDScript, and an exported
		# packed variable that starts as one is opened EMPTY by the editor (see packed_lists.gd).
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, \
		TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, \
		TYPE_PACKED_VECTOR4_ARRAY, TYPE_PACKED_COLOR_ARRAY:
			return load(PACKED_LISTS).value_literal(value)
		_:
			return str(value)


## Resolves output path from explicit input or sheet resource path. With no explicit
## path the sheet's EXISTING pair wins: the conventional <name>_generated.gd when
## present, else a sibling <name>.gd - but only when its header proves the compiler
## wrote it for THIS sheet (the pack builder's take_over_path convention); a
## hand-written same-name script is never adopted as an output target. This keeps
## compile-on-save and the export-integrity pass refreshing the committed pair
## instead of inventing a parallel *_generated.gd next to it.
static func _resolve_output_path(sheet: EventSheetResource, output_path: String) -> String:
	if not output_path.is_empty():
		return output_path
	if not sheet.resource_path.is_empty():
		# get_basename() (full path minus extension) - building from get_base_dir()
		# yields user:///… triple slashes for root-level paths.
		var base: String = sheet.resource_path.get_basename()
		var generated: String = base + "_generated.gd"
		if FileAccess.file_exists(generated):
			return generated
		var sibling: String = base + ".gd"
		if FileAccess.file_exists(sibling) and FileAccess.get_file_as_string(sibling).left(400).contains("# Source: %s" % sheet.resource_path):
			return sibling
		return generated
	return "res://event_sheet_generated.gd"


## How many times `needle` appears in `line` OUTSIDE every string literal. A file that merely TALKS
## about the helper - a pattern table, a doc string, a test's expected text - must never be handed
## the helper's definition: injecting it breaks the byte-exact reopen of a file that was only opened.
##
## It COUNTS rather than answering yes or no because the emitted text holds two kinds of call: the
## ones the rows wrote, and the ones that rode through inside a verbatim block. Subtracting the
## second from the first is what tells them apart (see _verbatim_code_lines).
static func _count_calls_outside_strings(line: String, needle: String) -> int:
	# Most lines do not hold the needle at all, and the walk below reads every character of the ones it is given.
	if not line.contains(needle):
		return 0
	var found: int = 0
	var in_string: bool = false
	var quote: String = ""
	var index: int = 0
	while index < line.length():
		var character: String = line[index]
		if in_string:
			if character == "\\":
				index += 2
				continue
			if character == quote:
				in_string = false
		elif character == "\"" or character == "'":
			in_string = true
			quote = character
		elif line.substr(index, needle.length()) == needle:
			found += 1
			index += needle.length()
			continue
		index += 1
	return found


## The one function every aimed-floor word calls, written into the file the first time any of
## them appears in it. All three answers - the floor point, the floor object and the floor's slope -
## and both cursor questions share this ONE definition, so a project that asks for the point AND the
## slope gains the plumbing once rather than twice.
##
## APPENDED, never inserted: nothing follows it, so no source-map line ever moves. Skipped outright
## when the file already defines it, which is what makes reopening an emitted file and saving it
## again byte-identical - the definition read back as an ordinary function is the same definition
## this would have written.
static func _append_aimed_cursor_helper(lines: PackedStringArray,
		verbatim_lines: PackedStringArray = PackedStringArray()) -> void:
	_append_shared_helper(lines, AIMED_CURSOR_HELPER,
		"func %s(canvas_point: Vector2, layer_mask: int, reach: float) -> Dictionary:" % AIMED_CURSOR_HELPER,
		["	var camera: Camera3D = get_viewport().get_camera_3d()",
		"	if camera == null:",
		"		return {}",
		"	var from: Vector3 = camera.project_ray_origin(canvas_point)",
		"	var to: Vector3 = from + camera.project_ray_normal(canvas_point) * reach",
		"	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)",
		"	query.collision_mask = layer_mask",
		"	return get_viewport().find_world_3d().direct_space_state.intersect_ray(query)"], verbatim_lines)
	_append_shared_helper(lines, POINT_CURSOR_HELPER,
		"func %s(canvas_point: Vector2, layer_mask: int) -> Dictionary:" % POINT_CURSOR_HELPER,
		["	var world: World2D = get_viewport().find_world_2d()",
		"	if world == null:",
		"		return {}",
		"	var query: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()",
		"	query.position = canvas_point",
		"	query.collision_mask = layer_mask",
		"	query.collide_with_areas = true",
		"	var hits: Array[Dictionary] = world.direct_space_state.intersect_point(query, 1)",
		"	if hits.is_empty():",
		"		return {}",
		"	return hits[0]"], verbatim_lines)
	# The map is deliberately UNTYPED: a tile lookup is asked of whatever node the row names, and a
	# `Node`-typed parameter would refuse `local_to_map` at parse time in every project that uses it.
	_append_shared_helper(lines, TILE_CURSOR_HELPER,
		"func %s(map) -> Vector2i:" % TILE_CURSOR_HELPER,
		["	if map == null:",
		"		return Vector2i.ZERO",
		"	return map.local_to_map(map.get_local_mouse_position())"], verbatim_lines)


## The one function Scene File Is Data-Only asks, written into the file the first time any row asks
## it. Every rule the aimed-floor helper above states holds here word for word: appended last so no
## source-map line moves, skipped outright when the file already defines it (which is what makes
## reopening an emitted file and saving it again byte-identical), and a mere mention of the name
## inside a string literal never counts as a call.
##
## The question itself lives beside the row that asks it, so the condition's template, this
## definition and the Doctor's reading of a guarded line can only ever be one spelling.
static func _append_scene_trust_helper(lines: PackedStringArray,
		verbatim_lines: PackedStringArray = PackedStringArray()) -> void:
	_append_shared_helper(lines, SceneTrust.HELPER_NAME, SceneTrust.helper_head(),
		SceneTrust.helper_body(), verbatim_lines)


## The eleven functions the level-query rows call - what a tile carries, whether a cell is solid,
## the first solid cell along a line, the cells carrying a value, the cells around a place, and the
## five that CHANGE a level: the circle erase, the rectangle fill, the flood fill, and the two that
## move a layer's own bytes to and from a file. Plus the one the GridMap box words share.
##
## Every rule the aimed-floor helper documents above holds for each of them, word for word:
## appended last so no source-map line moves, skipped outright when the file already defines it
## (which is what makes reopening an emitted file and saving it again byte-identical), and a mere
## mention of the name inside a string literal never counts as a call.
##
## THE MAP IS DELIBERATELY UNTYPED in every one of them, for the reason the tile-cursor helper above
## gives: the layer is whatever node the row named, and a `Node`-typed parameter would refuse
## `local_to_map` at parse time in every project that used it.
##
## `where` is a CELL or a POSITION, and each helper decides which: a Vector2i is already a cell, and
## anything else is a global position turned into the cell holding it through the layer's own
## transform. That is what lets one row read "tile data at Player.position" and another read "tile
## data at Vector2i(4, 2)" without the sheet holding two rows for the one question.
static func _append_level_query_helpers(lines: PackedStringArray,
		verbatim_lines: PackedStringArray = PackedStringArray()) -> void:
	_append_shared_helper(lines, TILE_DATA_HELPER,
		"func %s(map, where, key: String) -> Variant:" % TILE_DATA_HELPER,
		["	if map == null:",
		"		return null",
		"	var cell: Vector2i = where if where is Vector2i else map.local_to_map(map.to_local(where))",
		"	var data: TileData = map.get_cell_tile_data(cell)",
		"	return data.get_custom_data(key) if data != null else null"], verbatim_lines)
	_append_shared_helper(lines, TILE_SOLID_HELPER,
		"func %s(map, cell: Vector2i, layer: int) -> bool:" % TILE_SOLID_HELPER,
		["	if map == null:",
		"		return false",
		"	var data: TileData = map.get_cell_tile_data(cell)",
		"	return data != null and data.get_collision_polygons_count(layer) > 0"], verbatim_lines)
	# The tile raycast walks the cells of the line itself rather than calling the solid test above,
	# so the two helpers stay independent: a file that asks only for the ray gets only the ray, and
	# neither definition can be appended for the sake of the other's body.
	_append_shared_helper(lines, TILE_RAY_HELPER,
		"func %s(map, from, to, layer: int) -> Vector2i:" % TILE_RAY_HELPER,
		["	if map == null:",
		"		return Vector2i.MAX",
		"	var start: Vector2i = from if from is Vector2i else map.local_to_map(map.to_local(from))",
		"	var finish: Vector2i = to if to is Vector2i else map.local_to_map(map.to_local(to))",
		"	var steps: int = maxi(absi(finish.x - start.x), absi(finish.y - start.y))",
		"	for step: int in range(steps + 1):",
		"		var along: float = float(step) / float(maxi(steps, 1))",
		"		var cell: Vector2i = Vector2i(roundi(lerpf(start.x, finish.x, along)), roundi(lerpf(start.y, finish.y, along)))",
		"		var data: TileData = map.get_cell_tile_data(cell)",
		"		if data != null and data.get_collision_polygons_count(layer) > 0:",
		"			return cell",
		"	return Vector2i.MAX"], verbatim_lines)
	_append_shared_helper(lines, TILE_DATA_CELLS_HELPER,
		"func %s(map, key: String, value: Variant) -> Array[Vector2i]:" % TILE_DATA_CELLS_HELPER,
		["	var found: Array[Vector2i] = []",
		"	if map == null:",
		"		return found",
		"	for cell: Vector2i in map.get_used_cells():",
		"		var data: TileData = map.get_cell_tile_data(cell)",
		"		if data != null and data.get_custom_data(key) == value:",
		"			found.append(cell)",
		"	return found"], verbatim_lines)
	_append_shared_helper(lines, TILE_CELLS_AROUND_HELPER,
		"func %s(map, where, radius: int) -> Array[Vector2i]:" % TILE_CELLS_AROUND_HELPER,
		["	var cells: Array[Vector2i] = []",
		"	if map == null:",
		"		return cells",
		"	var centre: Vector2i = where if where is Vector2i else map.local_to_map(map.to_local(where))",
		"	for x: int in range(centre.x - radius, centre.x + radius + 1):",
		"		for y: int in range(centre.y - radius, centre.y + radius + 1):",
		"			if Vector2(x - centre.x, y - centre.y).length() <= float(radius) + 0.5:",
		"				cells.append(Vector2i(x, y))",
		"	return cells"], verbatim_lines)
	_append_shared_helper(lines, TILE_ERASE_CIRCLE_HELPER,
		"func %s(map, where, radius: int) -> void:" % TILE_ERASE_CIRCLE_HELPER,
		["	if map == null:",
		"		return",
		"	var centre: Vector2i = where if where is Vector2i else map.local_to_map(map.to_local(where))",
		"	for x: int in range(centre.x - radius, centre.x + radius + 1):",
		"		for y: int in range(centre.y - radius, centre.y + radius + 1):",
		"			if Vector2(x - centre.x, y - centre.y).length() <= float(radius) + 0.5:",
		"				map.erase_cell(Vector2i(x, y))"], verbatim_lines)
	_append_shared_helper(lines, TILE_FILL_RECT_HELPER,
		"func %s(map, rect: Rect2i, source_id: int, atlas_coords: Vector2i) -> void:" % TILE_FILL_RECT_HELPER,
		["	if map == null:",
		"		return",
		"	for x: int in range(rect.position.x, rect.end.x):",
		"		for y: int in range(rect.position.y, rect.end.y):",
		"			map.set_cell(Vector2i(x, y), source_id, atlas_coords)"], verbatim_lines)
	# The flood fill is BOUNDED, and the bound is the row's own field rather than a number chosen
	# here: started on an empty cell of an unbounded layer it would otherwise spread for as long as
	# the machine let it. It also refuses to start when the cell already holds what it would paint,
	# which is the other way the same walk never ends.
	_append_shared_helper(lines, TILE_FLOOD_FILL_HELPER,
		"func %s(map, from: Vector2i, source_id: int, atlas_coords: Vector2i, limit: int) -> void:" % TILE_FLOOD_FILL_HELPER,
		["	if map == null:",
		"		return",
		"	var was_source: int = map.get_cell_source_id(from)",
		"	var was_atlas: Vector2i = map.get_cell_atlas_coords(from)",
		"	if was_source == source_id and was_atlas == atlas_coords:",
		"		return",
		"	var queue: Array[Vector2i] = [from]",
		"	var seen: Dictionary = {from: true}",
		"	while not queue.is_empty() and seen.size() <= limit:",
		"		var cell: Vector2i = queue.pop_back()",
		"		map.set_cell(cell, source_id, atlas_coords)",
		"		for around: Vector2i in map.get_surrounding_cells(cell):",
		"			if seen.has(around) or map.get_cell_source_id(around) != was_source or map.get_cell_atlas_coords(around) != was_atlas:",
		"				continue",
		"			seen[around] = true",
		"			queue.append(around)"], verbatim_lines)
	# The two file words answer whether they worked, so a sheet that cares can ask - and a save to a
	# folder that is not there, or a load of a file that was never written, leaves the layer exactly
	# as it was instead of clearing it.
	_append_shared_helper(lines, TILE_SAVE_HELPER,
		"func %s(map, path: String) -> bool:" % TILE_SAVE_HELPER,
		["	if map == null:",
		"		return false",
		"	DirAccess.make_dir_recursive_absolute(path.get_base_dir())",
		"	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)",
		"	if file == null:",
		"		return false",
		"	file.store_buffer(map.tile_map_data)",
		"	return true"], verbatim_lines)
	_append_shared_helper(lines, TILE_LOAD_HELPER,
		"func %s(map, path: String) -> bool:" % TILE_LOAD_HELPER,
		["	if map == null or not FileAccess.file_exists(path):",
		"		return false",
		"	var file: FileAccess = FileAccess.open(path, FileAccess.READ)",
		"	if file == null:",
		"		return false",
		"	map.tile_map_data = file.get_buffer(file.get_length())",
		"	return true"], verbatim_lines)
	# Erasing a GridMap cell IS filling it with the invalid item, so Fill Box and Erase Box are one
	# function called with a different last argument, and the emitted code says as much.
	_append_shared_helper(lines, GRIDMAP_FILL_BOX_HELPER,
		"func %s(grid, from: Vector3i, to: Vector3i, item: int) -> void:" % GRIDMAP_FILL_BOX_HELPER,
		["	if grid == null:",
		"		return",
		"	for x: int in range(mini(from.x, to.x), maxi(from.x, to.x) + 1):",
		"		for y: int in range(mini(from.y, to.y), maxi(from.y, to.y) + 1):",
		"			for z: int in range(mini(from.z, to.z), maxi(from.z, to.z) + 1):",
		"				grid.set_cell_item(Vector3i(x, y, z), item)"], verbatim_lines)
	# The grid pathfinding rows call theirs from a file of its own, read only when a line names one.
	if "\n".join(lines).contains("__eventsheets_grid_"):
		for helper: Array in load("res://addons/eventforge/compiler/grid_path_helpers.gd").all():
			_append_shared_helper(lines, helper[0], helper[1], helper[2], verbatim_lines)


## The walk up the tree that First Parent Of Type calls, written into the file the first time a
## row asks for it. Every rule the aimed-floor helper documents above holds here word for word.
##
## The type is matched the way find_children matches it, so this row and First Child Of Type agree
## about what "of type Room" means: an engine class through is_class, or a class_name anywhere up the
## node's own script chain. The walk starts at the PARENT, so a node is never its own ancestor.
static func _append_hierarchy_helpers(lines: PackedStringArray,
		verbatim_lines: PackedStringArray = PackedStringArray()) -> void:
	_append_shared_helper(lines, FIRST_PARENT_HELPER,
		"func %s(from: Node, type: String) -> Node:" % FIRST_PARENT_HELPER,
		["	var node: Node = from.get_parent() if from != null else null",
		"	while node != null:",
		"		if node.is_class(type):",
		"			return node",
		"		var script: Script = node.get_script() as Script",
		"		while script != null:",
		"			if script.get_global_name() == type:",
		"				return node",
		"			script = script.get_base_script()",
		"		node = node.get_parent()",
		"	return null"], verbatim_lines)


## The one shared set the pause-request rows count into, made the first time any script asks and
## kept on the Engine singleton so every script that asks reads the same Dictionary. Appended under
## the same rules as every shared helper: last, once, and only for a call a row wrote.
static func _append_pause_requests_helper(lines: PackedStringArray,
		verbatim_lines: PackedStringArray = PackedStringArray()) -> void:
	_append_shared_helper(lines, PAUSE_REQUESTS_HELPER,
		"static func %s() -> Dictionary:" % PAUSE_REQUESTS_HELPER,
		["	if not Engine.has_meta(&\"%s\"):" % PAUSE_REQUESTS_META,
		"		Engine.set_meta(&\"%s\", {})" % PAUSE_REQUESTS_META,
		"	return Engine.get_meta(&\"%s\")" % PAUSE_REQUESTS_META], verbatim_lines)


## What every variable this sheet declares starts on, as the Reset rows write it:
## {name: {"value": the code its declaration starts it on, "every": whether Reset Variables puts it
## back}}. Read off the declarations themselves - the sheet's own variables, the variable rows at its
## top level, and a plain `var name: Type = value` line kept verbatim - so the starting value is only
## ever typed once.
##
## A constant is left out, because it cannot be assigned, and so is an @onready variable, because its
## starting value is a node the tree finds rather than a value. An exported variable can be reset by
## name but is left out of "every": its real starting value is whatever the Inspector set, which the
## file does not hold. A declaration with no value starts on its type's own default.
static func declared_starting_values(sheet: EventSheetResource) -> Dictionary:
	var declared: Dictionary = {}
	if sheet == null:
		return declared
	for key: Variant in variable_emit_order(sheet.variables):
		var descriptor: Variant = sheet.variables[key]
		if descriptor is Dictionary:
			declared[str(key)] = {"value": _to_code_literal((descriptor as Dictionary).get("default", null)),
				"every": not bool((descriptor as Dictionary).get("exported", true))}
	_collect_starting_values(sheet.events, declared)
	return declared


static func _collect_starting_values(rows: Array, declared: Dictionary) -> void:
	for entry: Variant in rows:
		if entry is EventGroup:
			_collect_starting_values((entry as EventGroup).events, declared)
		elif entry is LocalVariable:
			var variable: LocalVariable = entry as LocalVariable
			if variable.name.strip_edges().is_empty() or variable.is_constant or variable.onready or variable.static_local:
				continue
			var verbatim_default: bool = variable.expression_default or variable.inferred_type
			var value: String = str(variable.default_value) if verbatim_default else _to_code_literal(variable.default_value)
			if typeof(variable.default_value) == TYPE_NIL and not verbatim_default:
				value = _type_starting_value(variable.type_name)
			declared[variable.name] = {"value": value, "every": not variable.exported and not variable.is_static}
		elif entry is RawCodeRow:
			for code_line: String in (entry as RawCodeRow).code.split("\n"):
				_collect_verbatim_starting_value(code_line, declared)


## One `var name[: Type][ = value]` line a file kept verbatim, at the class's own level. Anything with
## an annotation, an accessor or a second statement on it is not read - a value this cannot be sure of
## is better left unreset, with the compiler saying so, than reset to a guess.
static var _verbatim_declaration_re: RegEx = null


static func _collect_verbatim_starting_value(code_line: String, declared: Dictionary) -> void:
	if not code_line.begins_with("var "):
		return
	if _verbatim_declaration_re == null:
		_verbatim_declaration_re = RegEx.new()
		_verbatim_declaration_re.compile("^var ([A-Za-z_][A-Za-z0-9_]*)\\s*(?::\\s*([A-Za-z_][A-Za-z0-9_\\[\\], ]*?))?\\s*(?:(?::=|=)\\s*(.+?))?\\s*$")
	var found: RegExMatch = _verbatim_declaration_re.search(code_line)
	if found == null or found.get_string(3).ends_with(":") or found.get_string(3).contains(";"):
		return
	var value: String = found.get_string(3).strip_edges()
	if value.is_empty():
		value = _type_starting_value(found.get_string(2).strip_edges())
	declared[found.get_string(1)] = {"value": value, "every": true}


## The value a declaration with no `= value` starts on, by its type: what GDScript itself gives it.
static func _type_starting_value(type_name: String) -> String:
	if type_name.begins_with("Array"):
		return "[]"
	match type_name:
		"int":
			return "0"
		"float":
			return "0.0"
		"bool":
			return "false"
		"String":
			return "\"\""
		"StringName":
			return "&\"\""
		"Dictionary":
			return "{}"
		"Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i":
			return "%s.ZERO" % type_name
		"Color":
			return "Color()"
	return "null"


## Keeps the running total Distance Travelled reads, when - and only when - a row reads it: the
## member that holds it, and the one line that adds to it every physics frame from the body's REAL
## velocity, so a body pressed against a wall travels nothing.
##
## THE FILE ALREADY DECLARING THE MEMBER MEANS THERE IS NOTHING TO DO. That is what makes the
## round trip hold: reopened, the member is a variable row and the adding line is a row under On
## physics process, and both re-emit as themselves - this pass then finds the member declared and
## stands down, so the file comes back byte for byte. A read that rode through a verbatim block is not
## a row asking, for the reason _append_shared_helper gives.
##
## The adding line goes FIRST in a `_physics_process` the file already has, or into one of its own
## appended at the end. The velocity is the host's own word for it - get_real_velocity() on a
## character body, linear_velocity on a rigid body, through `host.` on a behaviour - and a host that is
## neither is told so rather than given a total that silently stays at nothing.
static func _keep_distance_travelled(lines: PackedStringArray, sheet: EventSheetResource, result: Dictionary) -> void:
	var reads: int = 0
	for line: String in lines:
		if _declares_member(line, TRAVELLED_MEMBER):
			return
		reads += _member_reads(line, TRAVELLED_MEMBER)
	for line: String in _verbatim_code_lines(sheet):
		reads -= _member_reads(line, TRAVELLED_MEMBER)
	if reads <= 0:
		return
	var velocity: String = _travelled_velocity(sheet)
	if velocity.is_empty():
		(result["warnings"] as Array).append(load("res://addons/eventforge/article_agreement.gd").agree_article("Distance Travelled: a %s has no velocity of its own, so the total stays at 0 - put this sheet on a CharacterBody or a RigidBody." % sheet.host_class, sheet.host_class))
	var source_map: Array = result.get("source_map", [])
	var insert_index: int = lines.size()
	for index: int in range(lines.size()):
		if lines[index].begins_with("func ") or lines[index].begins_with("## @ace"):
			insert_index = index
			break
	lines.insert(insert_index, "var %s: float = 0.0" % TRAVELLED_MEMBER)
	lines.insert(insert_index + 1, "")
	_shift_source_map(source_map, insert_index + 1, 2)
	if velocity.is_empty():
		return
	for index: int in range(lines.size()):
		if not lines[index].begins_with("func _physics_process("):
			continue
		var delta_name: String = lines[index].trim_prefix("func _physics_process(").get_slice(")", 0).get_slice(":", 0).strip_edges()
		if delta_name.is_empty():
			break
		lines.insert(index + 1, "\t%s += %s.length() * %s" % [TRAVELLED_MEMBER, velocity, delta_name])
		_shift_source_map(source_map, index + 2, 1)
		return
	lines.append("")
	lines.append("func _physics_process(delta: float) -> void:")
	lines.append("\t%s += %s.length() * delta" % [TRAVELLED_MEMBER, velocity])


## Declares the set the pause-request rows read, when - and only when - a row reads it:
##
##     static var _pause_requests: Dictionary = __eventsheets_pause_requests()
##
## STATIC, AND ONE SET FOR THE WHOLE GAME. A static member is one per script, and a game that asks to
## pause from its inventory sheet and from its dialogue sheet needs both to count into the SAME set,
## or the inventory closing would unpause a game the dialogue box still has paused. So the member's
## starting value is not a fresh Dictionary: it is the one Dictionary kept on the Engine singleton,
## made by whichever script asks first (_append_pause_requests_helper writes that function). A
## Dictionary is shared by reference, so every script's member is the same set. No autoload, nothing
## from this plugin, and a hand-written script can read the same set off the Engine by its name.
##
## The round trip holds the same way Distance Travelled's does: reopened, the declaration is a
## variable row that re-emits as itself, this pass finds the member declared and stands down, and the
## helper's head line is already in the file. A read inside a verbatim block is not a row asking.
static func _keep_pause_requests(lines: PackedStringArray, sheet: EventSheetResource, result: Dictionary) -> void:
	var reads: int = 0
	for line: String in lines:
		if _declares_member(line, PAUSE_REQUESTS_MEMBER):
			return
		reads += _member_reads(line, PAUSE_REQUESTS_MEMBER)
	for line: String in _verbatim_code_lines(sheet):
		reads -= _member_reads(line, PAUSE_REQUESTS_MEMBER)
	if reads <= 0:
		return
	var insert_index: int = lines.size()
	for index: int in range(lines.size()):
		if lines[index].begins_with("func ") or lines[index].begins_with("static func ") or lines[index].begins_with("## @ace"):
			insert_index = index
			break
	lines.insert(insert_index, "static var %s: Dictionary = %s()" % [PAUSE_REQUESTS_MEMBER, PAUSE_REQUESTS_HELPER])
	lines.insert(insert_index + 1, "")
	_shift_source_map(result.get("source_map", []), insert_index + 1, 2)


## The body's real velocity, spelled the way the host class spells it, or "" for a host that has none.
## A class_name host is followed down to the engine class it extends.
static func _travelled_velocity(sheet: EventSheetResource) -> String:
	var prefix: String = "host." if sheet.behavior_mode else ""
	var engine_class: String = _engine_class_of(sheet.host_class)
	if engine_class.is_empty():
		return ""
	for character: String in ["CharacterBody2D", "CharacterBody3D"]:
		if engine_class == character or ClassDB.is_parent_class(engine_class, character):
			return prefix + "get_real_velocity()"
	for rigid: String in ["RigidBody2D", "RigidBody3D"]:
		if engine_class == rigid or ClassDB.is_parent_class(engine_class, rigid):
			return prefix + "linear_velocity"
	return ""


static func _engine_class_of(class_text: String) -> String:
	var current: String = class_text.strip_edges()
	for _step: int in range(32):
		if current.is_empty() or ClassDB.class_exists(current):
			return current
		var base: String = ""
		for entry: Dictionary in ProjectSettings.get_global_class_list():
			if str(entry.get("class", "")) == current:
				base = str(entry.get("base", ""))
				break
		current = base
	return ""


## True for a line that declares `member` at the class's own level, however it is typed or annotated.
static func _declares_member(line: String, member: String) -> bool:
	var stripped: String = line
	while stripped.begins_with("@"):
		var space: int = stripped.find(" ")
		if space < 0:
			return false
		stripped = stripped.substr(space + 1)
	if stripped.begins_with("static "):
		stripped = stripped.substr(7)
	if not stripped.begins_with("var %s" % member):
		return false
	var after: String = stripped.substr(4 + member.length())
	return after.is_empty() or not (after[0] == "_" or after[0].is_valid_identifier())


## How many times `line` reads `member` as a name of its own - not inside a string, not in a comment,
## and not as the tail of a longer name (`distance_travelled`) or a property of something else.
static func _member_reads(line: String, member: String) -> int:
	if line.strip_edges().begins_with("#"):
		return 0
	var found: int = 0
	var scanned: String = _without_string_literals(line)
	var at: int = scanned.find(member)
	while at >= 0:
		var before: String = scanned.substr(at - 1, 1) if at > 0 else ""
		var end: int = at + member.length()
		var after: String = scanned.substr(end, 1) if end < scanned.length() else ""
		var joined_before: bool = not before.is_empty() and (before == "." or before == "_" or before.is_valid_identifier() or before.is_valid_int())
		var joined_after: bool = not after.is_empty() and (after == "_" or after.is_valid_identifier() or after.is_valid_int())
		if not joined_before and not joined_after:
			found += 1
		at = scanned.find(member, end)
	return found


## One shared helper's definition, appended when a ROW of the sheet calls it and the file does not
## already define it. Every rule the aimed-floor helper documents above holds for each of them:
## appended last so no source-map line moves, skipped when the head line is already present so a
## reopened file re-emits byte-identically, and a mere mention inside a string literal never counts
## as a call.
##
## AND A CALL THAT RODE THROUGH A VERBATIM BLOCK IS NOT A ROW ASKING. Opening somebody's hand-written
## file as a sheet leaves whatever the vocabulary cannot read as a verbatim block, and those lines
## are written back out character for character - so a file that CALLS one of these helpers without
## defining it (a test driving them, a script sharing another node's plumbing) would otherwise grow a
## definition it never had the moment it was opened and saved, which is the lossless contract broken
## by the compiler rather than by any lift. The emitted text is the rows' lines plus the verbatim
## ones, so the verbatim calls are counted the same way and subtracted: what is left is what the rows
## asked for, and only that is worth a definition. Both counts come from the one scanner, so a
## spelling one of them is blind to (a call inside a multi-line string) is invisible to both and
## cancels exactly.
static func _append_shared_helper(lines: PackedStringArray, helper_name: String, head: String,
		body: Array, verbatim_lines: PackedStringArray = PackedStringArray()) -> void:
	var needle: String = "%s(" % helper_name
	var called: int = 0
	for line: String in lines:
		if line == head:
			return
		if line.strip_edges().begins_with("#"):
			continue
		called += _count_calls_outside_strings(line, needle)
	for line: String in verbatim_lines:
		if line.strip_edges().begins_with("#"):
			continue
		called -= _count_calls_outside_strings(line, needle)
	if called <= 0:
		return
	lines.append("")
	lines.append(head)
	for body_line: String in body:
		lines.append(body_line)


## The lines of every VERBATIM block the sheet holds - the code the compiler passes through
## untouched rather than writes. Walked over the row containers a block can sit in (a sheet's own
## events, a function's body, an event's actions and sub-events, a match case's rows), by property
## name so a row kind added later is reached without a list to maintain here. A block this walk does
## not reach simply counts as nothing, which leaves the helper appended exactly as it always was.
##
## Only ENABLED, non-empty blocks count, because those are the only ones emission writes out - a
## disabled block counted here would subtract a call the output never made.
static func _verbatim_code_lines(sheet: EventSheetResource) -> PackedStringArray:
	var collected: PackedStringArray = PackedStringArray()
	if sheet == null:
		return collected
	var seen: Dictionary = {}
	for property: String in ["events", "functions"]:
		_collect_verbatim_code(sheet.get(property), collected, seen)
	return collected


## The row containers a verbatim block can be reached through. Names rather than types, so the walk
## above stays one function whatever holds the rows.
const _VERBATIM_ROW_CONTAINERS: Array[String] = ["events", "rows", "actions", "sub_events", "cases"]


static func _collect_verbatim_code(entry: Variant, collected: PackedStringArray,
		seen: Dictionary) -> void:
	if entry is Array:
		for item: Variant in entry as Array:
			_collect_verbatim_code(item, collected, seen)
		return
	if not (entry is Resource):
		return
	var resource: Resource = entry as Resource
	if seen.has(resource.get_instance_id()):
		return
	seen[resource.get_instance_id()] = true
	# A disabled row, function or block is not emitted at all, so counting it here would subtract a
	# call the output never made and leave a helper the rows really did ask for unwritten.
	var enabled: Variant = resource.get("enabled")
	if enabled is bool and not bool(enabled):
		return
	if resource is RawCodeRow:
		var raw: RawCodeRow = resource as RawCodeRow
		if not raw.code.strip_edges().is_empty():
			collected.append_array(raw.code.split("\n"))
		return
	for property: String in _VERBATIM_ROW_CONTAINERS:
		# `rows` is the backwards-compatible alias for `events`, and emission reads whichever of the
		# two is filled rather than both - so walking both here would count one block twice.
		if property == "rows" and (resource.get("events") is Array) \
				and not (resource.get("events") as Array).is_empty():
			continue
		_collect_verbatim_code(resource.get(property), collected, seen)

# EventForge - EventSheet resource
# Top-level event sheet resource attached to one host node.
# The @icon makes sheets recognizable at a glance in the FileSystem dock and the
# Create Resource dialog instead of reading as generic .tres files.
@tool
@icon("res://addons/eventsheet/icons/eventsheet.svg")
class_name EventSheetResource
extends Resource

@export var host_class: String = "Node"
@export var host_node_path: NodePath = NodePath(".")
## Behavior sheets compile to attachable Node component scripts (node-attached behaviors,
## Godot-style): the script extends Node, acts on its PARENT via the generated `host`
## accessor, and host_class becomes the declared/required host type (typed accessor +
## attach-time warning + lint/completion context).
@export var behavior_mode: bool = false
## Autoload (Singleton) sheets: compiles to an `extends Node` class meant to be
## registered as a project autoload under autoload_name - Game State, Event Bus,
## Save System and friends, project-wide. Exposed functions publish ACEs that call
## through the autoload name (`GameState.add_score(...)`), usable from every sheet.
@export var autoload_mode: bool = false
@export var autoload_name: String = ""
## EXPERIMENTAL (editor-version-coupled): emits `@tool` so the generated script runs
## inside the editor. Combine with host_class "EditorScript" + the On Editor Run trigger
## to build editor tooling from events (File > Run / Ctrl+Shift+X). Runtime ACEs stay on
## stable APIs only - editor APIs are Godot's most volatile surface.
@export var tool_mode: bool = false
## Behaviour sheets only: this behaviour can be watched in the editor without playing. The compiled
## script carries `@tool`, a Preview button in the Inspector (Stop preview while it plays) and one
## guarded line at the top of every per-frame callback, so in the editor it does nothing until the
## button is pressed. The host's stored properties are written down when Preview starts and put back
## on Stop, on leaving the scene and before every save, so the scene file never changes. The list of
## previewing behaviours is these builder flags and nothing else.
@export var previews: bool = false
## GDScript lines run when Preview starts (and again every `preview_repeat_seconds` while it plays):
## the call that sets the behaviour going, for a behaviour that waits to be told. Empty: the
## behaviour's own per-frame code is already the whole show.
@export var preview_begin_code: String = ""
## GDScript expression (seconds) for how often `preview_begin_code` runs again while previewing, for
## a behaviour that plays once and stops. Empty: it runs once.
@export var preview_repeat_seconds: String = ""
## GDScript lines run by a second Nudge button, for a behaviour that only moves when something sets
## it off (Preview is pressed first when it is not already playing). Empty: no Nudge button.
@export var preview_nudge_code: String = ""
## Test sheets: the sheet's whole job is to make claims and report pass/fail. Compiles to an
## `extends Node` script that declares `signal test_started(test_name: String)` - the signal a test
## runner emits to start it - so the On Test Start trigger has something real behind it. Discovered
## by the marker line `## @ace_test_sheet` in the emitted script, which is what
## tools/run_test_sheets.gd scans for; the report itself lives in the node's own metadata.
@export var test_mode: bool = false
## How the file spells the plugin's annotation comments: "#" for `# @ace_category(...)`, "##" for
## `## @ace_category(...)`, "" when nothing was said (a sheet built from rows writes one hash; a file read
## from disk always says which it keeps). One hash keeps the words out of Godot's Help pages and Inspector
## tooltips, which show every two-hash line as documentation.
@export var annotation_spelling: String = ""
## True once Tidy has moved a file's annotation words to one hash: its verbatim lines (the class head, a code
## block) are then written with the words above the `##` description, the order Godot needs to keep the
## description. A file read from disk never sets it, because its lines already stand in the order it was
## written in.
@export var annotation_words_first: bool = false
## How the opened file's lines are written where a sheet writes them otherwise: Windows endings, spaces for
## indentation, no last newline and so on (file_layout.gd says what each key is). Empty for a file written
## the usual way and for a sheet built from rows.
@export var file_layout: Dictionary = {}
## True only while the importer reads a one-hash file: the sheet is then asked what it writes in the two-hash
## form every reader is written for, so the byte gates compare like with like. Never saved.
var annotation_gate_canonical: bool = false
## True when the script this sheet writes declares one typed variable for each node it calls a behaviour on
## (`@onready var hud_kit: HudKitBehavior = $HudKit`) and calls through it, rather than writing `$HudKit`
## every time. A file read from disk says it by carrying those declarations; a file that does not stays as
## it is written, so a script made before this existed opens and saves byte for byte.
@export var typed_node_variables: bool = false
## The class each node path wears, `{"$Skater/Skateboard": "SkateboardBehavior"}`, for the paths a row does
## not name the class of (a plain "call method" row on a child node). Read from the declarations a file
## carries and written back from them; a row that is a pack's own verb needs no entry here.
@export var node_variable_types: Dictionary = {}
## Debug compile: emit `breakpoint` statements for rows flagged via the gutter (F9).
@export var emit_breakpoints: bool = false
## Debug compile: stream this sheet's variables to the editor's Live Values window
## (throttled EngineDebugger messages from _process - plain core-Godot API, debug
## compiles only; normal compiles never carry it).
@export var emit_live_values: bool = false
## Live event trace (debugging rung 3): with Live Values on, each event appends its UID to a
## buffer as it fires, streamed each tick over the same channel so the editor can HIGHLIGHT the
## firing rows in real time. Debug compiles only; plain core-Godot API (EngineDebugger); off in
## normal compiles. Piggybacks on the Live Values _process, so it needs Live Values + variables.
@export var emit_event_trace: bool = false
## Replay recording (debugging rung 4): the compiled script reports every CONTROL the player presses
## or releases to the editor, with the frame it happened on, so the replay recorder can write the
## play back as a Test sheet. Debug compiles only; plain core-Godot API (EngineDebugger + InputMap),
## and never emitted when the sheet already handles unhandled input itself.
@export var emit_input_recording: bool = false
## When set, the generated script declares `class_name <this>` - the sheet then defines a
## custom node type that appears in Godot's Create Node dialog, exactly like a hand-written
## GDScript class. Must be unique across the project (Godot enforces this).
@export var custom_class_name: String = ""
## Addon tags (event-sheet-style: organize/filter your addon library): emitted as a class-level
## `@ace_tags(...)` annotation, searchable in the picker and over MCP.
@export var addon_tags: PackedStringArray = PackedStringArray()
## Class-level picker category default: emitted as a class-level `## @ace_category("...")`
## annotation, so every member without its own category lands in ONE tidy picker group
## (an event-sheet behavior-style ACE group). Per-member @ace_category still wins.
@export var addon_category: String = ""
## Publish every own public method and signal as ACEs with zero per-member annotations:
## "" = off (only annotated members surface), "all" = owned-instance calls, "node" =
## node-targeted calls ({target} defaulting to $<class_name>). Emitted as the class-level
## `## @ace_expose_all` / `## @ace_expose_all(node)` annotation.
@export var ace_expose_all_mode: String = ""
## Optional icon for the custom node type (emitted as `@icon("path")`; shown in the Create
## Node dialog and scene tree). 16×16 SVG recommended, like engine icons.
@export_file("*.svg", "*.png") var custom_class_icon: String = ""
## Optional behaviour/class description. Emitted as a `##` documentation comment right after the
## `extends` line, so Godot shows it for the custom node type (Create Node dialog tooltip + the
## script doc). Multi-line is supported; round-trips through the importer. Plain prose, no @tags.
@export_multiline var class_description: String = ""
## When true, this sheet's class is an event-sheet FAMILY: every instance is collected
## into the group `family_<snake_class_name>`, so OTHER sheets can write ONE rule that applies to all of
## them - "for each Enemy where health < 20: flash" compiles to a loop over
## get_tree().get_nodes_in_group("family_enemy"). The family's `variables` are its per-instance variables
## and its exposed `functions` are its per-object ACEs. Emitted ONLY as a `## @ace_family(<name>)`
## annotation (metadata, exactly like @ace_tags - no code, so it round-trips byte-exact). Membership is an
## explicit "Add To Family" action (compiles to add_to_group) the family authors, NEVER auto-emitted code
## (which would double on re-import). Requires a custom_class_name.
@export var is_family: bool = false
## What this pack NEEDS to work: class names ("StatSheetResource"), "autoload:Name" entries,
## or "pack:folder_name" entries. Emitted ONLY as a class-level `## @ace_requires(a, b)`
## annotation (metadata, exactly like @ace_tags - no code, byte-exact round-trip; empty =
## no line). The Project Doctor warns when an in-use pack's requirement is missing.
@export var addon_requires: PackedStringArray = PackedStringArray()
## Pack identity metadata, all optional and all emitted ONLY as class-level annotations
## (`## @ace_version(1.0.0)` / `## @ace_author("Name")` / `## @ace_help("https://...")`) -
## the @ace_tags family: no code, byte-exact round-trip, empty = no line. Version is a
## plain semver-ish string shown on the Addon Pack banner chip; help is a URL readers of
## the pack can follow.
@export var addon_version: String = ""
@export var addon_author: String = ""
@export var addon_help_url: String = ""
## The provider id the published rows keep when the class is renamed: rows saved under the old class name keep finding their vocabulary. Written as `## @ace_provider_id(OldName)` in the script header.
@export var addon_provider_id: String = ""
@export var events: Array[Resource] = []
@export var variables: Dictionary = {}
## Compile-time includes (event-sheet-style): paths to other event sheets (res://….tres) whose
## variables, class-level blocks, events, and functions merge into this sheet's generated
## script. The root sheet wins name collisions (warnings emitted); cycles are detected and
## skipped. Edited via the Inspector; ignored for GDScript-backed sheets.
@export var includes: Array[String] = []
## Lane B composition (has-a): addon CLASS NAMES this sheet uses as owned helper
## instances - each emits `var __uses_<snake> := <Class>.new()` so ƒx/blocks can call
## them (suits RefCounted provider/helper addons; Node-behavior auto-attach is the
## planned Lane B.2).
@export var uses_addons: Array[String] = []
## Lane B.2 composition: behavior CLASS NAMES this pack expects as SIBLING nodes -
## compiles to _get_configuration_warnings(), so Godot shows the ⚠ badge when a
## dependency is missing (the Unity RequireComponent idiom, warning-only by design).
@export var requires_behaviors: Array[String] = []
@export var functions: Array[Resource] = []
@export var editor_style: EventSheetEditorStyle = null
## Paths to GDScript files registered as custom-ACE providers. Each script is
## instantiated and reflected so its annotated methods/signals/exported properties
## appear in the ACE picker as conditions/actions/triggers/expressions.
@export var ace_provider_scripts: Array[String] = []
## Non-empty when this sheet was opened FROM a GDScript file (GDScript-backed sheet): the
## .gd file is the single source of truth - saving compiles back to it (order-preserving,
## no generated header), and no .tres exists unless the user saves-as. This is what
## lets you open any GDScript as a sheet.
@export var external_source_path: String = ""
## When true this sheet is a read-only PREVIEW (e.g. a .gd opened just to look at it): the
## editor blocks all mutations and refuses to save back over the source file. Clearing it
## (the banner's "Edit Events" button) re-enables normal editing. Preview is the safe default
## when opening a .gd, so a casual look can never overwrite a hand-written script.
@export var read_only: bool = false

## The 1-based line numbers of the merge conflict markers the source file still holds, and empty for
## every ordinary sheet. Non-empty means this sheet is a FILE-LEVEL BLOCKING STATE: the file is not
## GDScript, nothing was lifted into rows, the read-only flag above cannot be cleared, and Save is
## refused. It is what the head banner names.
##
## DELIBERATELY NOT EXPORTED. It is a fact about the FILE, read fresh every time the file is opened,
## so storing it would be storing an answer that can go stale - and a `.tres` on disk must not gain a
## field because a `.gd` somewhere else was mid-merge.
var conflict_marker_lines: PackedInt32Array = PackedInt32Array()

## The file this sheet was read from or saved to before that file was deleted behind its open tab with
## unsaved edits, and empty for every other sheet. The tab and the head band keep reading the name the
## work had while its file is gone, instead of "Untitled". DELIBERATELY NOT EXPORTED: it is a fact about
## this session, never part of the saved sheet.
var gone_file_path: String = ""


## True for a sheet read from a script that is not UTF-8 text: saving it would change lines nobody edited,
## so it stays read-only until the file is converted. Like the gone path above, never saved with a sheet.
var foreign_text: bool = false


## True while this sheet is blocked by unfinished merge markers - the one question every write path
## asks before it writes. A method rather than a bare read of the array, so the reason a sheet is
## blocked can grow without every caller learning about it.
func blocked_by_conflict() -> bool:
	return not conflict_marker_lines.is_empty()


## The singleton name every other sheet writes to reach this one - `Game` in `Game.Score` - and "" when
## this sheet is not a project autoload. Two fields carry the fact (the kind, and the name the project
## grants it) and a sheet configured through the API can be given one without the other, so this is the
## ONE question: the catalog that scopes a variable Global, the row that says Instance and the head band
## that echoes the `project.godot` entry all ask it, and cannot answer differently.
func autoload_singleton_name() -> String:
	return autoload_name.strip_edges() if autoload_mode else ""


## The runtime group a Family's instances live in, derived from the class name (e.g. class "Enemy" →
## "family_enemy"). One rule over the family iterates this group. Empty when the sheet has no class name
## (a family needs a custom_class_name - the type instances share). The "Add To Family" action and any
## family-scoped For-Each both reference this single source of truth.
func family_group() -> String:
	var class_id: String = custom_class_name.strip_edges()
	if class_id.is_empty():
		return ""
	return "family_" + class_id.to_snake_case()


## instance-id -> 1-based event number, walking the sheet the way an event sheet counts down its
## left margin: every EventRow in order, descending into groups and sub-events. Groups, comments and
## variable rows are not events, so they are not numbered. A function IS drawn as an event, so when
## `functions` (the sheet's own) is passed, each one is numbered where the sheet draws it - at its
## anchor in the file, or after the last event - then its body; the step it draws as its own actions
## shares its number. This is the ONE walk - the editor's margin, "Go to event", bookmarks, Find
## results and the Doctor all name a row through it, so two people looking at the same sheet always
## mean the same row by "event 4". Pure and static.
static func event_numbers(entries: Array, functions: Array = []) -> Dictionary:
	var numbers: Dictionary = {}
	var counter: Dictionary = {"next": 1}
	var by_name: Dictionary = {}
	for entry: Variant in functions:
		if entry is EventFunction:
			by_name[(entry as EventFunction).function_name] = entry
	_number_events(entries, numbers, counter, by_name)
	for entry: Variant in functions:
		if entry is EventFunction and not numbers.has((entry as EventFunction).get_instance_id()):
			_number_function(entry as EventFunction, numbers, counter)
	return numbers


## instance-id -> the number the sheet's MARGIN draws for it, in the look the sheet is drawn in. The
## same as event_numbers unless that look numbers more than the events (the look that nests by lines
## numbers the branches of a pair and the groups), and then the number the gutter shows: the events
## after those move down. Doctor findings and Find results name an event through THIS, so "event 6"
## means the same row there as in the margin. Pure over the sheet; the editor's reading answers it.
static func margin_numbers(sheet: EventSheetResource) -> Dictionary:
	if sheet == null:
		return {}
	var reading: Script = load("res://addons/eventsheet/editor/interaction/margin_numbering.gd") as Script \
		if ResourceLoader.exists("res://addons/eventsheet/editor/interaction/margin_numbering.gd") else null
	if reading == null:
		return event_numbers(sheet.events, sheet.functions)
	return reading.call("numbers", sheet)


## How many events the margin numbers: the highest number event_numbers hands out. A function and the
## step it draws as its own actions share one number, so this is NOT the size of that map - counting its
## keys would count each function twice. The sheet head, the status bar and "event N of M" all say this.
static func event_count(entries: Array, functions: Array = []) -> int:
	var most: int = 0
	for number: Variant in event_numbers(entries, functions).values():
		most = maxi(most, int(number))
	return most


static func _number_events(entries: Array, numbers: Dictionary, counter: Dictionary, by_name: Dictionary = {}) -> void:
	for entry: Variant in entries:
		if entry is EventRow:
			numbers[(entry as EventRow).get_instance_id()] = int(counter["next"])
			counter["next"] = int(counter["next"]) + 1
			_number_events((entry as EventRow).sub_events, numbers, counter)
		elif entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_number_events(group.events if not group.events.is_empty() else group.rows, numbers, counter)
		elif entry is FunctionAnchorRow and by_name.has((entry as FunctionAnchorRow).function_name):
			_number_function(by_name[(entry as FunctionAnchorRow).function_name] as EventFunction, numbers, counter)


static func _number_function(event_function: EventFunction, numbers: Dictionary, counter: Dictionary) -> void:
	var number: int = int(counter["next"])
	numbers[event_function.get_instance_id()] = number
	counter["next"] = number + 1
	var body: Array = event_function.events if not event_function.events.is_empty() else event_function.rows
	var own: EventRow = event_function.lane_event()
	if own != null:
		numbers[own.get_instance_id()] = number
		_number_events(own.sub_events, numbers, counter)
		body = body.slice(1)
	_number_events(body, numbers, counter)

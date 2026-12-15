# EventForge - EventFunction resource
# Callable event-sheet function compiled to a GDScript function.
@tool
class_name EventFunction
extends Resource

@export var enabled: bool = true
@export var function_name: String = ""
@export var description: String = ""
## When true, the generated function carries `@ace_*` annotations, so dropping the compiled
## script into res://eventsheet_addons/ publishes this function as an ACE in every sheet -
## the sheet → script → addon loop that makes behaviors/custom nodes extend the vocabulary.
@export var expose_as_ace: bool = false
## Set when this function was reverse-lifted from a hand-written body that had NO `## @ace_*`
## annotation block (a plain helper in an opened .gd). Suppresses the `## @ace_hidden` emission the
## un-exposed path would otherwise add, so the source round-trips byte-identically. `expose_as_ace`
## stays false - re-exposing it (editing the function) clears this and restores normal annotations.
@export var lifted_unannotated: bool = false
## A Godot documentation comment (the plain `##` block directly above the function - brief + description,
## BBCode allowed per Godot's doc conventions). Stored WITHOUT the `## ` prefix (one entry per line); emitted
## as `## <line>` above the function and byte-gated on lift. Distinct from `description` (the `@ace_*`
## exposure blurb for a published verb) - this is the ordinary GDScript doc comment a plain helper carries.
@export_multiline var doc_comment: String = ""
## GDScript annotation lines kept VERBATIM (`@rpc(...)`, `@warning_ignore(...)`, `@abstract`, stacked), each
## emitted on its own line between the `## @ace_*` block and the `func` header - the GDScript convention.
## Set on lift from the leading annotation lines above a function and byte-gated, so a `@rpc` function opens as
## an editable function instead of a raw block. Empty = none.
@export var annotation_lines: PackedStringArray = PackedStringArray()
## How the published verb is CALLED from another sheet, as the opened file declared it. The compiler
## normally derives `## @ace_codegen_template` from the sheet's mode (`$Class.fn(...)` for a behaviour,
## `Autoload.fn(...)` for a singleton, bare `fn(...)` otherwise) - but a pack opened from another
## project cannot know it was an autoload, or that its class is addressed statically, so the source's
## own call prefix (`Quests.`, `BigNumber.`, `$FPSController.`) is kept here and re-emitted; a rename or a
## parameter edit still tracks because only the PREFIX is stored. Empty with `codegen_prefix_known` false
## = derive as before (every generated pack, byte-unchanged).
@export var codegen_call_prefix: String = ""
@export var codegen_prefix_known: bool = false
## A template that is NOT of the `<prefix>name({args})` shape (an `await ...` wrapper, a reordered call):
## kept verbatim and re-emitted as-is, so the file round-trips; the picker still reads it from the file.
@export var codegen_template_override: String = ""
## The opened file wrote NO `## @ace_codegen_template` line for this published verb - a pack source
## whose builder derives the call when it assembles the pack. Emission leaves the line off, so the file
## comes back byte for byte. Default false: every verb authored on a sheet keeps the line it always had.
@export var no_codegen_annotation: bool = false

## The opened file did not repeat the class's own icon and category above this verb, and the reader gives a
## verb those two when it has none of its own. Emission then leaves them off as the file did, so it comes back
## byte for byte; a verb whose file did repeat them keeps writing them. Default false.
@export var lean_annotations: bool = false
## The iterator a LOOPING published verb names (`## @ace_looping(entry)`): applying it runs the
## event's actions once per item the function returns. Written in place of the action / condition /
## expression line the return type would pick. Empty = not a looping verb.
@export var looping_iterator: String = ""
## The icon this verb's own `## @ace_icon(...)` line names, kept when the sheet has no class icon to
## regenerate it from (a pack source marks each verb rather than the class). The sheet's icon, when it
## has one, still wins - one icon set once. Empty = none of its own.
@export var ace_icon: String = ""
## Inspector button: a non-empty label emits
## `@export_tool_button("Label") var _btn_<name>: Callable = <name>` so the Inspector
## shows a clickable button running this function. Needs a @tool sheet to act in-editor
## (the compiler warns otherwise). Godot 4.4+.
@export var tool_button_label: String = ""
## Optional ACE presentation when exposed (fall back to a humanized function name).
@export var ace_display_name: String = ""
@export var ace_category: String = ""
## Optional readable sentence for the published-verb row, with {param_id} slots that show each
## parameter's label (e.g. "Draw line from ({from_x}, {from_y}) to ({to_x}, {to_y})"). Emitted as
## `## @ace_display_template("...")` and lifted back, so it round-trips. Empty = the row auto-derives
## a slot line from the name plus the humanized parameter ids.
@export var display_template: String = ""
## Featured verbs lead their picker section starred + bold (the pack's heroes). Emitted as
## `## @ace_featured` and lifted back, so it round-trips.
@export var featured: bool = false
## THE FORWARDING ADDRESS of a published verb that has been superseded: the "<provider>::<ace_id>"
## of the newer spelling, what this verb's parameters are called over there ({old: new}), and a value
## for each parameter the old row never had ({new: value}). Emitted as one
## `## @ace_succeeded_by(<id>, renames: a=b, defaults: c=1)` line and lifted back, so it round-trips.
##
## The verb itself is untouched by this - same id, same template, same place in the picker - and
## every sheet already calling it compiles byte for byte as before. The address is read by the
## editor and the Doctor; following it is always an edit somebody approved.
@export var successor_ace_id: String = ""
@export var successor_param_renames: Dictionary = {}
@export var successor_param_defaults: Dictionary = {}
## The lines this verb is written as BY HAND, as marked examples (the value spans wrapped in
## `[[name|fragment: text]]`), one per entry. A file somebody wrote before the sheet existed reads its
## calls as the generic "call a method" row; a spelling here upgrades those rows to this verb without
## moving a byte of their file. Emitted as `## @ace_lift_example("...")` and lifted back, so it
## round-trips; read by the importer, never by the emitter, so it can only change WORDS.
@export var lift_examples: PackedStringArray = PackedStringArray()
@export var params: Array[ACEParam] = []
@export var parameters: Array[String] = [] # Backwards-compatible alias.
@export var return_type: int = TYPE_NIL
## A return type `return_type` (a Variant.Type) can't name: a custom class (`HealthPool`), an engine
## class (`Camera2D`), or a typed collection. When set, the emitter uses it VERBATIM and ignores
## return_type - so a helper returning `-> HealthPool` lifts into a real, editable function instead
## of staying a raw block. Empty = use return_type as before.
@export var return_type_name: String = ""
## The source wrote NO return annotation at all (`func hurt(amount):`, not `-> void:`). GDScript
## allows it and a great deal of hand-written code is written that way, so the head is remembered
## rather than corrected: emission leaves the `-> ...` off entirely and the file comes back byte for
## byte. Default false, so every function authored on a sheet keeps the typed head it always had.
@export var no_return_annotation: bool = false
## A head written over several lines, kept as {"one_line": the head read on one line, "written": the lines
## as the file has them}. The lines are written back for as long as the head still reads as that one line,
## and the head is written on one line again the moment a parameter, the name or the return changes.
@export var head_layout: Dictionary = {}
## A note written at the end of the head line (`func f() -> void:  # why`), and the spacing before its `#` when it
## is not the ordinary two spaces. Written back behind the head exactly as it was read.
@export var head_note: String = ""
@export var head_note_marker: String = ""
@export var is_async: bool = false
## When true, the generated function is emitted as `static func` (a class-level helper with no `self`).
## Set on lift from a `static func` header and re-emitted verbatim, so a static utility helper opens as a
## real editable function instead of a raw block. Default false keeps every existing function byte-identical.
@export var is_static: bool = false
@export var events: Array[Resource] = []
@export var rows: Array[Resource] = [] # Backwards-compatible alias.
@export var local_variables: Dictionary = {}


## The step a sheet draws as this function's OWN actions, beside its head: the first of its body,
## when that is an enabled event with no trigger, condition, else, comment, scope or match of its own
## and at least one action. Null otherwise. Read from the data alone, so every surface that addresses
## those actions - a click, Add action, an edit, the event numbers - finds the same step.
func lane_event() -> EventRow:
	var body: Array = events if not events.is_empty() else rows
	if body.is_empty() or not (body[0] is EventRow):
		return null
	var step: EventRow = body[0] as EventRow
	if not step.enabled or step.trigger != null or not step.trigger_id.is_empty() \
			or not step.conditions.is_empty() or step.else_mode != EventRow.ElseMode.NONE \
			or not step.comment.strip_edges().is_empty() or not step.pick_filters.is_empty() \
			or not step.with_node_target.is_empty() or not step.local_variables.is_empty() \
			or step.actions.is_empty():
		return null
	for action: Variant in step.actions:
		if action is MatchRow:
			return null
	return step

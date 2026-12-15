@tool
class_name EventRowData
extends Resource

enum RowType {
	EVENT,
	GROUP,
	COMMENT,
	SECTION,
	## A `#region` fence. It is NOT a group: it holds no locals, it cannot be switched off, and
	## it is two plain lines of the file rather than a resource. So it reads as what it is in the
	## script editor - a fold mark: a dashed `#` badge, a dashed rule down its body, and a slim
	## closing tick whose only text is the `#endregion` the file really has.
	REGION
}

var indent: int = 0
## True when the row is a child of an EVENT (a local declared in its body, a sub-event, a comment above
## one), clear under a group or at the top. Stamped by the canvas as it flattens the tree.
var inside_event: bool = false
## True on a row that declares a local of an EVENT (the event's own Local Variable, or a `var` line
## promoted out of its actions). The canvas draws it as a line of the event's own level, at the step
## of the code that declares it, so it keeps the event-local look wherever it stands. View-only.
var event_local: bool = false
## Where an `event_local` row's declaration sits in its event: the index of the action that carries
## the `var` line, or -1 for a local the event owns outright (read at the top of the event).
var local_step: int = -1
## True once the canvas has set an `event_local` row down at its step, so a second pass over the same
## tree leaves it where it stands.
var local_placed: bool = false
## True on a slice of an event split at a branching line (the head before a branch, the run after
## it) as opposed to a branch row. A declared local is placed before the slice that holds its step.
var event_slice: bool = false
var row_type: int = RowType.EVENT
var folded: bool = false
var selected: bool = false
## True while this row is drawn inside a selection RUN of two or more statements (a parent and its
## subtree, neighbouring variables): the row takes the run's one fill, and the run's one frame is
## drawn round all of it, so the row draws no frame of its own. Stamped by the canvas each frame
## for the rows it draws; nothing else reads it.
var in_selection_run: bool = false
## True when that run is an event's branch (the run starts with an event), so a local line inside it
## fills the number margin the way the events round it do; a run of variables leaves the margin alone.
var in_selection_branch: bool = false
var hovered: bool = false
var spans: Array[EventSheetSemanticSpan] = []
## Number of stacked text lines this row occupies. Precomputed cheaply so row
## heights/metrics can be resolved for EVENT rows without building their (lazy) spans.
var line_count: int = 1
var children: Array[EventRowData] = []
var source_resource: Resource = null
## The resource a row READS from once it has given up its editing identity. A published verb's body
## renders for reading but must not be addressable - every mutation path guards on
## `source_resource`, so an inert row nulls it. Its spans are still built from the row's own event,
## though, and building them all up front to beat the null defeated the whole point of building
## spans lazily: a two-thousand-line script paid for the words of every row it had, on screen or
## not, on the open and again on every edit. So the pointer the SPAN BUILDER needs lives here, where
## nothing that writes ever looks.
var reading_resource: Resource = null
## The published verb whose body this row sits in, or null on a row that belongs to the sheet
## itself. Carried on the row for the same reason `verb_kind` is: the words are built long after the
## walk that knew which verb owns them, and a `return` inside one of the editor's own callbacks
## reads as the ANSWER to that callback's question rather than as a plain return.
var verb_function: Resource = null
var row_uid: String = ""
var debug_state: String = ""
# Set by the viewport from EventSheetDiagnostics: a non-empty message paints a red error
# marker on the row and shows in its tooltip (the "error → row" deep-link). "" = no error.
var error_message: String = ""
# The QUIET AMBER STATE. Set by the row builder when a finding is about this row and its words belong
# somewhere else: a faint amber tint and a thin inset, and that is the whole of the sheet's signal.
# The SENTENCE is read in the Doctor's triage inbox and in the help strip once the row is selected -
# not inside the sheet, and not in a tooltip either. Nothing is drawn INSIDE the row - no note, no
# icon, no inline text - so a sheet with nothing wrong looks exactly as it always did. The text is
# held here because the strip is built from it; "" = nothing wrong.
var attention_note: String = ""
# The findings behind that state, each tagged with the family that said it ("family"). Held so the
# help strip under the selected row can read the sentence and offer the finding's one door without
# deriving anything of its own - the join happened once, when the sheet was built. Empty = nothing
# wrong. View-only and recomputed per rebuild, never serialized.
var attention_findings: Array[Dictionary] = []
# True when a finding behind the amber state says the line CANNOT run (a node of the wrong type, a
# path that is not there, a signal sent the wrong number of values, a division of whole numbers by
# zero). The state is then red rather than amber: the same quiet look as an error mark, with the words
# in the help strip and the Doctor. View-only, recomputed per rebuild, never serialized.
var attention_severe: bool = false
# The muted "newer spelling: …" hintline for a row whose verb has been superseded. Deliberately NOT
# the amber state and deliberately nothing in the sheet: a row written in the older spelling is not
# wrong, it still compiles byte for byte, and the only place it is mentioned is the help strip once
# the row is selected - where it reads muted, beside nothing. "" = this row's verb is the current one
# (which is nearly every row of nearly every sheet). View-only, recomputed per rebuild.
var successor_hint: String = ""
# Another muted sentence of the same kind, about where the row SITS rather than what it says: an
# exported variable written under a prefix group it does not match is outside that group, and this
# says so ("Not in Bullet: ...") - in the strip, never inside the row. View-only, recomputed per rebuild.
var help_note: String = ""
# Live event trace: true while this event is in the latest streamed "fired" frame - a transient
# highlight so you can watch which events fire in real time during a debug run.
var firing: bool = false
# The pulse: 1.0 the moment a fired frame lands, decaying to 0 over ~half a second so a
# fire reads as a fading flash instead of a hard blink (an event still firing re-bumps it
# every streamed batch and holds near full glow).
var firing_intensity: float = 0.0
# True on a row that arrived as a worked example rather than being typed: the values in it are the
# example's, and the reader is meant to replace them. The renderer dashes each literal in such a row
# with the same stroke rhythm a fold mark's badge is dashed with. View-only and session-only - it is
# never serialized, so an example the reader keeps is an ordinary row the moment the editor reopens.
var tunable: bool = false
var line_number: int = 0
# The event-sheet stable event number (1-based, sheet order through groups and sub-events);
# 0 for non-event rows. View-only, recomputed per rebuild - never serialized.
var event_number: int = 0
# True when an EARLIER row of the canvas already wears this row's event number: a function's head and the
# step it leads with are one event, as are an event and the Local rows it reads as, so the margin says the
# number once, on the first of them. event_number itself stays (the status line, Go to event and the findings
# still name the event from any of its rows); only the margin goes quiet. View-only, never serialized.
var number_worn_above: bool = false
# The number a BRANCH or a run after one wears in the margin of the look that nests by lines: a branch
# of a pair is an event of its own there, so it counts in the sequence (the event it branches from keeps
# its place, the events after it move down). 0 on every other row; view-only, never serialized.
var branch_number: int = 0
var breakpoint_enabled: bool = false
var bookmark_enabled: bool = false
var disabled: bool = false
# Per-row custom tint (event-sheet-style colored comments); alpha 0 = use the theme color.
var custom_color: Color = Color(0, 0, 0, 0)
# An edge drawn just inside the row, in this colour, over its fill (the Include line's border). Alpha
# 0 = no edge. Paint only: it reserves no room and is never hit-tested. View-only, never serialized.
var outline_color: Color = Color(0, 0, 0, 0)
# The corner radius of that edge. Above 0 the row is drawn as a rounded bar: its fill (custom_color)
# and its edge inside one rounded box, with the canvas showing at the corners (the Include bar).
var outline_radius: float = 0.0
# The width of that rounded edge; 0 = the Include bar's own two pixels.
var outline_width: float = 0.0
# True draws the edge dashed instead of solid (an included sheet's variable, read-only here).
var outline_dashed: bool = false
# One BLOCK drawn across several rows (an inner class and its fields): the block's fill over the
# row's lanes, its side edges in frame_color, and a top or bottom edge on the first and last row of
# the block. Alpha 0 = no block. Paint only, like the outline above.
var frame_color: Color = Color(0, 0, 0, 0)
var frame_fill: Color = Color(0, 0, 0, 0)
var frame_top: bool = false
var frame_bottom: bool = false
# The nesting level the block's left edge is drawn at - the head row's own, so the rows inside it
# line up under one edge however deep they are indented.
var frame_indent: int = 0
# True on a row that renders a LANGUAGE construct (a data-class holder, a methods-class, a host binding,
# a lifted switch case, a collapsed function...) rather than a regular ACE event. The renderer marks such
# rows with a quiet indigo left stripe + faint wash so the distinction is visible at a glance without
# dimming the row. Stamp via EventSheets.mark_language_block so custom blocks get the same cue for free.
var language_block: bool = false
## On a branch of a switch (a MatchRow case row): the MatchCase whose actions this row shows, so its
## Add action lands the picked action in that branch rather than in the event above.
var match_case: Resource = null
# True on a row that DECLARES a variable (a sheet member, a tree variable, an event local, an
# Inspector-group strip over a run of them). The renderer washes those rows in the theme's flat
# variable tint and rules their left edge, so a declaration never reads as an event. View-only,
# never serialized.
var variable_row: bool = false
# True on a variable row the theme draws as its own small card (variable_row_cards): a rounded fill
# one step above the sheet, a one-pixel edge and a gap to the next card, in place of the flat wash
# and its left rule. View-only, never serialized.
var variable_card: bool = false
# True on the LAST row of a block that a hairline closes - the globals this sheet only uses,
# separated from the variables it declares. A rule, not a row: it costs no height, so a block break
# never pushes the sheet down a line. View-only, never serialized.
var rule_below: bool = false
# The condition LINE INDICES an "or" divider is drawn above - every line after the first when the
# event's conditions are OR'd. The word is drawn BETWEEN the two conditions rather than stamped on
# either of them, because "or" is what sits between two questions, not a property of one. View-only,
# never serialized; empty on an AND event, which is every event by default.
var or_condition_lines: PackedInt32Array = PackedInt32Array()

## Vertical presence multiplier (1.0 = normal). Header-like rows (state headers, the Class
## setup bar) reserve extra height so they read as BARS, the way an event sheet's
## Includes strip does; content re-centers inside the taller rect at layout time.
var height_scale: float = 1.0
## A bar that is one exact height in every look, at 1x (0 = measured like any other row): the sheet's
## head bar is 30 px whether the look's rows are 24 or 32. Never shorter than the font's own line, so
## a large editor font still fits; content centres inside it. View-only, never serialized.
var fixed_height: float = 0.0
# True when the row DIRECTLY BELOW belongs to this one and must not be pushed away by the inter-block
# gap - a published verb's description caption and the verb row it describes read as one block. It also
# marks this row as STARTING that block, so the gap lands above the caption instead of between the
# caption and its verb. View-only, never serialized.
var attached_below: bool = false
# True on a row rendered INSIDE a published verb's body. A sheet's own events run every frame, so a
# condition-less event reads as "Every Tick" there - but a verb's body runs when the verb is CALLED, so
# the same row must read "Always" instead. View-only, never serialized.
var in_verb_body: bool = false
# Which KIND of published verb this row's body belongs to (an EventSheetSentence.VerbKind). A `return`
# inside a published condition or expression reads "Set return value to x", and inside an
# action "Stop event" - and spans are built lazily, long after the walk that knew which verb this was,
# so the answer is carried on the row. View-only, never serialized.
var verb_kind: int = 0
# The half-open range of the source event's ACTIONS this row draws. A statement carrying a
# ternary reads as a sub-event pair, which splits the event it lives in into the actions BEFORE the
# branch (this row), the branch rows, and the actions after (a continuation row) - so each of those
# rows renders its own slice of the one unchanged EventRow. -1 means "to the end". View-only, never
# serialized: the resource, the emitted GDScript and the byte round-trip are untouched.
var action_slice_from: int = 0
var action_slice_to: int = -1
# True on the slice that carries the EVENT's own trailing furniture - its comment and the
# "+ Add condition" / "+ Add action" affordances. Normally that is the continuation after the last
# branch; when the branch IS the final action it is the head, so the scaffolding stays exactly where
# it sat before the pair existed instead of growing an empty row under every ternary. View-only.
var action_slice_tail: bool = false
# True on the continuation row of such a split - its conditions were already drawn by the row
# the split began at, and an event sheet never repeats them. View-only, never serialized.
var conditions_hidden: bool = false
# True on a row the ternary reading itself produced (a head slice, a branch row, a continuation),
# so a second pass over the same tree leaves it alone instead of branching it again. View-only.
var ternary_view: bool = false
# Editable sheets: the row_uid of the ONE statement row every row of a pair stands for. The pair
# is a reading of a single statement, so selection, drag, delete and the gutter must all address it as
# one - and this is the single field they key on. "" on every row that is not part of such a reading.
# View-only, never serialized.
var ternary_anchor_uid: String = ""
# True on the row a pair LEADS with (the head slice, or the first branch row when the head drew
# nothing). Exactly one row per pair carries it, which is the row the event number, the breakpoint dot,
# the bookmark pennant and the trace hit chip belong to - the others must draw no gutter marks at all.
var ternary_lead: bool = false
# The index into the source event's `actions` of the statement a branch row reads, or -1. It is
# what routes a double-click anywhere on the pair (the condition cell and the Else row included) to
# that ONE line's existing editor. View-only, never serialized.
var ternary_action_index: int = -1
# The object a For-each PICKS, and the muted note saying where they came from ("(group
# \"enemies\")"). Set on the row a loop-plus-one-`if` merged into, so its first condition line reads as
# a condition ON that object - which is what event-sheet picking looks like. Spans are built lazily,
# long after the walk that saw the loop, so the answer is carried on the row. View-only, never
# serialized: the loop and the `if` are two untouched rows in the sheet.
var picking_object: String = ""
var picking_note: String = ""


## The uid of the STATEMENT this row belongs to - its own, unless it is one row of a ternary pair, in
## which case every row of that pair answers with the same uid. Selection sets, drag payloads and the
## row->resource lookups are all keyed on this, so a pair counts once wherever rows are counted.
func statement_uid() -> String:
	return ternary_anchor_uid if not ternary_anchor_uid.is_empty() else row_uid


## The number the margin DRAWS beside this row: the event's number on the first row that wears it, 0 on
## any later row of the same event, and the branch number is a separate thing the renderer falls back to.
func margin_number() -> int:
	return 0 if number_worn_above else event_number

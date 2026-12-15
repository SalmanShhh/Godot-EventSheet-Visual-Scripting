# Godot EventSheets - SignalRow resource
# A class-level signal declared as a sheet row (the enum-row pattern): compiles to the
# canonical `signal name` / `signal name(damage: int)` line, verify-lifts back, renders
# as a keyword-badged row, and feeds the signal pickers (On Signal / Emit Signal) and
# trigger connection validation.
@tool
class_name SignalRow
extends Resource

@export var enabled: bool = true
@export var signal_name: String = "my_signal"
## Parameter declarations in order ("damage" or "damage: int").
@export var params: PackedStringArray = PackedStringArray()
## True when the file wrote the signal with empty brackets (`signal done()`). Emission writes them back
## for as long as the signal has no values; a signal made in the sheet has none, as `signal done`.
@export var empty_brackets: bool = false
## A declaration written over several lines, kept as {"one_line": the declaration read on one line, "written": the
## lines as the file has them}; written back for as long as the row still reads as that one line.
@export var head_layout: Dictionary = {}
## Lines the file kept directly above this signal that belong to it (`@warning_ignore("unused_signal")`),
## written back above the declaration.
@export var leading_lines: PackedStringArray = PackedStringArray()

## When true the signal also publishes as a TRIGGER ACE: the compiler prefixes the declaration with
## `## @ace_trigger` (+ optional @ace_name / @ace_category), so a behaviour can declare a code-free
## trigger signal as a row instead of a hand-written GDScript block. Off = a plain `signal` line.
@export var trigger: bool = false
## Optional display name for the trigger ACE (`## @ace_name`); defaults to the signal name.
@export var ace_name: String = ""
## Optional picker category for the trigger ACE (`## @ace_category`).
@export var ace_category: String = ""
## The trigger's picker description: the plain `##` prose that sits ABOVE the annotation block.
## A doc comment over a member IS its description to the analyzer, so this is the text a user
## reads under the trigger's name in the picker. Newline-separated, one emitted `##` line each;
## empty means the block emits exactly as it always did.
@export_multiline var description: String = ""


## Returns the stable row kind identifier.
func get_row_kind() -> String:
	return "signal"

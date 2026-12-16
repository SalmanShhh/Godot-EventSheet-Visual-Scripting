# EventForge - the questions the Input Gestures rows write, read back as the rows they are.
#
# Each gesture row keeps a small float of its own and asks one question of it, and four of the
# questions are two terms joined by `and` (or `or`): a press AND a gap, a time reached AND not reached
# a frame ago. To the condition splitter those are two unrelated half-questions, and a file written by
# these rows would reopen as "Action just pressed" beside "Compare variable" - correct to the byte and
# saying nothing about a double press. Claimed whole, before the splitter, each reads as the sentence
# it was written as.
#
# WHAT IS CLAIMED. Only the exact spellings the rows write: the member names (`__gap_<id>`,
# `__held_<id>`, `__before_<id>`, `__first_<id>` and `__second_<id>`) are part of the pattern, so
# someone's own `if pressed and last_gap <= 0.25:` is not read as a double press. A hand-written
# double press stays the code its author wrote.
#
# THE ROW'S OWN CLOCK IS ITS `uid`, read off the member name, so editing the row keeps the member
# the file already holds instead of declaring a second one. The line that feeds the member is an
# ordinary statement above the `if` and reads back as its own row, as the clock of Every X Seconds
# does.
#
# Is Held For is a single term and is claimed by the general index, which reads its `{uid}` slot the
# same way. On Pressed In Order is a single call to the helper the row declares, claimed here so its
# list of controls reads as one value.
@tool
class_name EventForgeInputGestureLift
extends RefCounted

const StateLift := preload("res://addons/eventforge/importer/state_lift.gd")

## One word of an id the compiler baked, as a capture.
const UID: String = "[A-Za-z0-9_]+"

## A control as the question spells it: a typed name (`&"jump"` or `"jump"`, the quotes kept as the
## value) or a variable or call that already holds one. Two branches, one capture, so the row's
## value is the same whichever way it was written.
const CONTROL: String = "(?|&?(?<%s>\"[^\"]*\")|(?<%s>[A-Za-z_][A-Za-z0-9_.]*(?:\\([^()]*\\))?))"

static var _conditions: Array[Dictionary] = []


## The row a whole `if` expression is, when it is one of the four gesture questions.
static func match_whole_condition(line: String) -> Dictionary:
	var text: String = line.strip_edges()
	if not (text.contains("__gap_") or text.contains("__held_") or text.contains("__before_") or text.contains("__second_") or text.contains("__order_")):
		return {}
	return EventForgeLiftTable.match_line(condition_entries(), text)


## Every entry, for the harness and the validator.
static func lift_entries() -> Array[Dictionary]:
	return condition_entries()


static func condition_entries() -> Array[Dictionary]:
	if not _conditions.is_empty():
		return _conditions
	var lone_seconds: Callable = func(captured: Dictionary) -> bool:
		return not StateLift.joins_another_term(str(captured.get("seconds", "")))
	_conditions = [
		{
			"id": "double_press_asked_then_gap",
			"ace_id": "OnDoublePress",
			"pattern": "^Input\\.is_action_just_pressed\\(%s\\) and __gap_(?<uid>%s) <= (?<seconds>.+)$" % [_control("action"), UID],
			"params": ["action", "uid", "seconds"],
			"guard": lone_seconds,
			"shape": "Input.is_action_just_pressed(&{action}) and __gap_{uid} <= {seconds}",
			"slots": {"action": "\"move_right\"", "uid": "a1c2", "seconds": "0.25"}
		},
		{
			"id": "tap_released_then_held_before",
			"ace_id": "OnTap",
			"pattern": "^Input\\.is_action_just_released\\(%s\\) and __before_(?<uid>%s) < (?<seconds>.+)$" % [_control("action"), UID],
			"params": ["action", "uid", "seconds"],
			"guard": lone_seconds,
			"shape": "Input.is_action_just_released(&{action}) and __before_{uid} < {seconds}",
			"slots": {"action": "\"shoot\"", "uid": "c3d4", "seconds": "0.6"}
		},
		{
			"id": "held_for_reached_this_frame",
			"ace_id": "OnHeldFor",
			"pattern": "^__held_(?<uid>%s) >= (?<seconds>.+?) and __held_\\k<uid> - delta < \\k<seconds>$" % UID,
			"params": ["uid", "seconds"],
			"shape": "__held_{uid} >= {seconds} and __held_{uid} - delta < {seconds}",
			"slots": {"uid": "b7e4", "seconds": "0.6"}
		},
		{
			"id": "pressed_together_either_order",
			"ace_id": "OnPressedTogether",
			"pattern": "^\\(Input\\.is_action_just_pressed\\(%s\\) and __second_(?<uid>%s) <= (?<seconds>.+?)\\) or \\(Input\\.is_action_just_pressed\\(%s\\) and __first_\\k<uid> <= \\k<seconds>\\)$" % [_control("first"), UID, _control("second")],
			"params": ["first", "uid", "seconds", "second"],
			"shape": "(Input.is_action_just_pressed(&{first}) and __second_{uid} <= {seconds}) or (Input.is_action_just_pressed(&{second}) and __first_{uid} <= {seconds})",
			"slots": {"first": "\"block\"", "uid": "e5f6", "seconds": "0.08", "second": "\"attack\""}
		},
		{
			"id": "pressed_in_order_helper_call",
			"ace_id": "OnPressedInOrder",
			"pattern": "^__order_(?<uid>%s)\\((?<controls>\\[[^\\]]*\\]|[A-Za-z_][A-Za-z0-9_.]*), (?<seconds>.+)\\)$" % UID,
			"params": ["uid", "controls", "seconds"],
			"guard": lone_seconds,
			"shape": "__order_{uid}({controls}, {seconds})",
			"slots": {"uid": "9a8b", "controls": "[\"down\", \"right\", \"punch\"]", "seconds": "0.3"}
		}
	]
	return _conditions


## One control capture, under the name the row calls it.
static func _control(name: String) -> String:
	return CONTROL % [name, name]

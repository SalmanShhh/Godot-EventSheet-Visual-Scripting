@tool
class_name EveryClockLiftTest
extends RefCounted

# A file written by an Every X Seconds row reopens as that one row: the clock line above the `if` and
# the restart inside it are the row's own, so there is no event of its own for the clock and no Set
# variable row for the restart. Whatever else the file holds is left as it was, and every case here
# is also a byte-exact round trip.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "every_clock_lift_test"

const FOLDED := "extends Node\n\nvar fired: int = 0\nvar __every_tick: float = 0.0\n\nfunc _process(delta: float) -> void:\n\t__every_tick += delta\n\tif __every_tick >= 0.5:\n\t\t__every_tick = fmod(__every_tick, 0.5)\n\t\tfired += 1\n"
const GUARDED := "extends Node\n\nvar fired: int = 0\nvar __every_tick: float = 0.0\n\nfunc _process(delta: float) -> void:\n\t__every_tick += delta\n\tif fired < 9 and __every_tick >= maxf(0.5, 0.001):\n\t\t__every_tick = fmod(__every_tick, maxf(0.5, 0.001))\n\t\tfired += 1\n"
const TWO := "extends Node\n\nvar fired: int = 0\nvar __every_a: float = 0.0\nvar __every_b: float = 0.0\n\nfunc _process(delta: float) -> void:\n\t__every_a += delta\n\tif __every_a >= 1.0:\n\t\t__every_a = fmod(__every_a, 1.0)\n\t\tfired += 1\n\t__every_b += delta\n\tif __every_b >= 2.0:\n\t\t__every_b = fmod(__every_b, 2.0)\n\t\tfired += 2\n"
## Somebody's own timer: the member is not the row's, so it stays the three statements it is.
const OWN := "extends Node\n\nvar fired: int = 0\nvar elapsed: float = 0.0\n\nfunc _process(delta: float) -> void:\n\telapsed += delta\n\tif elapsed >= 0.5:\n\t\telapsed = fmod(elapsed, 0.5)\n\t\tfired += 1\n"
## The question written short and the restart written long (a file somebody tidied by half): the row cannot write
## that mix back, so it stays the three statements it is.
const HALF_SHORT := "extends Node\n\nvar fired: int = 0\nvar __every_tick: float = 0.0\n\nfunc _process(delta: float) -> void:\n\t__every_tick += delta\n\tif __every_tick >= 2.0:\n\t\t__every_tick = fmod(__every_tick, maxf(2.0, 0.001))\n\t\tfired += 1\n"
## A clock that asks one timer and restarts another is not the row's shape.
const CROSSED := "extends Node\n\nvar fired: int = 0\nvar __every_a: float = 0.0\nvar __every_b: float = 0.0\n\nfunc _process(delta: float) -> void:\n\t__every_a += delta\n\tif __every_b >= 0.5:\n\t\t__every_b = fmod(__every_b, 0.5)\n\t\tfired += 1\n"


static func run() -> bool:
	var ok: bool = true
	ok = _one_row("a plain clock", FOLDED, 1, "0.5") and ok
	ok = _one_row("a clock beside another question", GUARDED, 1, "0.5") and ok
	ok = _one_row("two clocks", TWO, 2, "1.0") and ok
	ok = _stays("a timer of the author's own", OWN) and ok
	ok = _stays("a clock that asks another timer", CROSSED) and ok
	ok = _stays("a question written short over a restart written long", HALF_SHORT) and ok
	return ok


## The ids of the actions and the number of events that hold the member's name, after reopening.
static func _shape(sheet: EventSheetResource) -> Dictionary:
	var events: int = 0
	var every_rows: int = 0
	var clock_rows: int = 0
	var restart_rows: int = 0
	for entry: Variant in sheet.events:
		if not (entry is EventRow):
			continue
		events += 1
		var row: EventRow = entry as EventRow
		for condition: ACECondition in row.conditions:
			if condition.ace_id == "EveryXSeconds":
				every_rows += 1
		for action: Variant in row.actions:
			var params: Dictionary = (action as ACEAction).params
			if (action as ACEAction).ace_id == "AddVar" and str(params.get("amount", "")) == "delta":
				clock_rows += 1
			if (action as ACEAction).ace_id == "SetVar" and str(params.get("value", "")).begins_with("fmod("):
				restart_rows += 1
	return {"events": events, "every": every_rows, "clock": clock_rows, "restart": restart_rows}


static func _one_row(what: String, source: String, count: int, first_seconds: String) -> bool:
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	var shape: Dictionary = _shape(sheet)
	var first: ACECondition = null
	for entry: Variant in sheet.events:
		if entry is EventRow:
			for condition: ACECondition in (entry as EventRow).conditions:
				if condition.ace_id == "EveryXSeconds" and first == null:
					first = condition
	var path: String = SUPPORT.own_path("every_clock_lift.gd")
	return SUPPORT.pins(NAME, [
		["%s: one event per Every row, none for the clock" % what, shape["events"], count],
		["%s: the Every rows are there" % what, shape["every"], count],
		["%s: no Add to variable row for the clock" % what, shape["clock"], 0],
		["%s: no Set variable row for the restart" % what, shape["restart"], 0],
		["%s: the row keeps its seconds" % what, str(first.params.get("seconds", "")) if first != null else "", first_seconds],
		["%s: the clock line rides on the row" % what, first.codegen_prelude.begins_with("__every_") if first != null else false, true],
		["%s: saved untouched it is the file" % what, SUPPORT.reemit(source, path), source],
	])


static func _stays(what: String, source: String) -> bool:
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	var shape: Dictionary = _shape(sheet)
	var folded: bool = false
	for entry: Variant in sheet.events:
		if entry is EventRow:
			for condition: ACECondition in (entry as EventRow).conditions:
				if condition.ace_id == "EveryXSeconds" and not condition.codegen_prelude.is_empty():
					folded = true
	return SUPPORT.pins(NAME, [
		["%s: nothing is folded into a row" % what, folded, false],
		["%s: saved untouched it is the file" % what, SUPPORT.reemit(source, SUPPORT.own_path("every_clock_lift_stays.gd")), source],
	])

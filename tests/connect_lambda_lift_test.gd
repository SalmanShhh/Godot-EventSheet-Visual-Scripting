# `signal.connect(func(): …)` opens as the event it is.
#
# A handler written as a named function already lifts: `_ready` wires it, the connect line names it,
# and the function becomes the event's rows. A handler written as a LAMBDA inside the connect call
# had no name to find, so the whole `_ready` stayed code - and with it every reading of what that
# script actually does when the button is pressed.
#
# The signal, the emitter and the lambda's parameters are read, because they are what the row says.
# Everything else is kept verbatim, so writing it back is substituting the body in between the two
# halves of the author's own spelling. What cannot be re-spelled stays the statement it was.
@tool
class_name ConnectLambdaLiftTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var ok: bool = true

	# ── The single-line form: one connect, one statement, one event ──
	var inline_source: String = "extends Control\n\n\nfunc _ready():\n\t$Play.pressed.connect(func(): start_game())\n\n\nfunc start_game():\n\tpass\n"
	var inline_sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(inline_source)
	var inline_events: Array = _events(inline_sheet)
	ok = _check("the inline lambda lifts to one event", inline_events.size(), 1) and ok
	if inline_events.size() == 1:
		var wired: EventRow = inline_events[0]
		ok = _check("on the signal it names", wired.trigger_id, "signal:pressed") and ok
		ok = _check("off the node it names", wired.trigger_source_path, "Play") and ok
		ok = _check("with the body as its one action", wired.actions.size(), 1) and ok
	ok = _check("and `_ready` is left with nothing of its own",
		_has_trigger(inline_sheet, "OnReady"), false) and ok
	ok = _check("the inline form round-trips byte-identically",
		_roundtrip(inline_sheet, "user://_lambda_inline.gd"), inline_source) and ok

	# ── The block form: a body of several statements, and a signal with a known trigger ──
	var block_source: String = "extends Node\n\n\nfunc _ready():\n\t$Timer.timeout.connect(func():\n\t\thide_banner()\n\t\tshown += 1\n\t)\n\n\nfunc hide_banner():\n\tpass\n"
	var block_sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(block_source)
	var block_events: Array = _events(block_sheet)
	ok = _check("the block lambda lifts to one event", block_events.size(), 1) and ok
	if block_events.size() == 1:
		ok = _check("on the trigger the signal maps to", (block_events[0] as EventRow).trigger_id, "OnTimeout") and ok
		ok = _check("with both statements as its actions", (block_events[0] as EventRow).actions.size(), 2) and ok
	ok = _check("the block form round-trips byte-identically",
		_roundtrip(block_sheet, "user://_lambda_block.gd"), block_source) and ok

	# ── The lambda's own parameters are the event's payload ──
	var arg_source: String = "extends Area2D\n\n\nfunc _ready():\n\tbody_entered.connect(func(body): collect(body))\n\n\nfunc collect(body):\n\tpass\n"
	var arg_sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(arg_source)
	var arg_events: Array = _events(arg_sheet)
	ok = _check("a lambda parameter arrives as the trigger's argument",
		(arg_events[0] as EventRow).trigger_args if arg_events.size() == 1 else "", "body") and ok
	ok = _check("the parameter form round-trips byte-identically",
		_roundtrip(arg_sheet, "user://_lambda_args.gd"), arg_source) and ok

	# ── Two lambdas on the SAME signal are two wirings, and stay two ──
	var pair_source: String = "extends Control\n\n\nfunc _ready():\n\t$Play.pressed.connect(func(): start_game())\n\t$Quit.pressed.connect(func(): get_tree().quit())\n\n\nfunc start_game():\n\tpass\n"
	var pair_sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(pair_source)
	ok = _check("two lambdas on one signal stay two events", _events(pair_sheet).size(), 2) and ok
	ok = _check("and both come back where they were",
		_roundtrip(pair_sheet, "user://_lambda_pair.gd"), pair_source) and ok

	# ── Below other setup it is the same event, read where it sits: under the statements before it,
	# so it is written back exactly there and the file keeps its order ──
	var late_source: String = "extends Node\n\n\nfunc _ready():\n\tadd_to_group(\"ui\")\n\t$Play.pressed.connect(func(): start_game())\n\n\nfunc start_game():\n\tpass\n"
	var late_sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(late_source)
	ok = _check("a lambda below other setup is not moved to the top of the sheet",
		_has_trigger(late_sheet, "signal:pressed"), false) and ok
	ok = _check("it reads in place, under the setup before it", _wired_under(late_sheet, "OnReady"),
		["signal:pressed", "Play", 1]) and ok
	ok = _check("`_ready` keeps it there, and the file round-trips",
		_roundtrip(late_sheet, "user://_lambda_late.gd"), late_source) and ok

	# ── The typed spelling nearly every script uses, with the paren glued to the last body line ──
	var typed_source: String = "extends Control\n\n\nfunc _ready() -> void:\n\t$Play.pressed.connect(func() -> void:\n\t\thide()\n\t\tstart_game())\n\n\nfunc start_game() -> void:\n\tpass\n"
	var typed_sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(typed_source)
	var typed_events: Array = _events(typed_sheet)
	ok = _check("a typed lambda with a glued paren lifts to one event",
		[typed_events.size(), (typed_events[0] as EventRow).trigger_id if typed_events.size() == 1 else "",
			(typed_events[0] as EventRow).actions.size() if typed_events.size() == 1 else 0],
		[1, "signal:pressed", 2]) and ok
	ok = _check("and it round-trips byte-identically",
		_roundtrip(typed_sheet, "user://_lambda_typed.gd"), typed_source) and ok

	# ── The same glued paren on a ONE-statement body. The close sits on the line after the open,
	# which the empty-body guard used to take for `connect(func():` with nothing in it ──
	var glued_one_source: String = "extends Control\n\n\nfunc _ready() -> void:\n\t$Play.pressed.connect(func() -> void:\n\t\tstart_game())\n\n\nfunc start_game() -> void:\n\tpass\n"
	var glued_one_sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(glued_one_source)
	var glued_one_events: Array = _events(glued_one_sheet)
	ok = _check("a one-statement lambda with a glued paren lifts to one event",
		[glued_one_events.size(), (glued_one_events[0] as EventRow).trigger_id if glued_one_events.size() == 1 else "",
			(glued_one_events[0] as EventRow).actions.size() if glued_one_events.size() == 1 else 0],
		[1, "signal:pressed", 1]) and ok
	ok = _check("and it round-trips byte-identically too",
		_roundtrip(glued_one_sheet, "user://_lambda_glued_one.gd"), glued_one_source) and ok
	ok = _check("an aligned close straight after the open is still an empty body, left as code",
		EventForgeConnectLambdaLift.match_statement(PackedStringArray(["\tb.pressed.connect(func():", "\t)"]), 0), {}) and ok

	# ── In any other function, and inside a branch, wherever the connect sits ──
	var anywhere_source: String = "extends Control\n\nvar score: int = 0\n\n\nfunc build_row(button: Button) -> void:\n\tbutton.text = \"Play\"\n\tbutton.pressed.connect(func() -> void:\n\t\tscore += 1\n\t\tif score > 3:\n\t\t\tbutton.disabled = true\n\t)\n\tif score == 0:\n\t\tbutton.focus_entered.connect(func() -> void: score = 1)\n\tprint(score)\n"
	var anywhere_sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(anywhere_source)
	ok = _check("the connect in a function reads as an event in that function, and so does the one in its branch",
		_wired_triggers(anywhere_sheet), ["signal:pressed button", "signal:focus_entered button"]) and ok
	ok = _check("both come back where they were, byte for byte",
		_roundtrip(anywhere_sheet, "user://_lambda_anywhere.gd"), anywhere_source) and ok

	# ── As the FIRST line of another function. That body is read under a borrowed `_ready` header, and
	# the connect must not be taken for `_ready`'s own (an event beside the function, its trigger then
	# stripped), which made the whole function fail its byte check and fall back to one code block ──
	var first_source: String = "extends Control\n\nvar score: int = 0\n\n\nfunc wire(button: Button) -> void:\n\tbutton.pressed.connect(func() -> void:\n\t\tscore += 1\n\t)\n\tbutton.text = \"Play\"\n"
	var first_sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(first_source)
	ok = _check("a connect opening another function reads as an event in that function",
		[first_sheet.functions.size(), _wired_triggers(first_sheet)], [1, ["signal:pressed button"]]) and ok
	ok = _check("and the function comes back byte for byte",
		_roundtrip(first_sheet, "user://_lambda_first.gd"), first_source) and ok

	# ── Editing the row writes code: a second action no longer fits on one line, so the statement
	# is written in the shape that holds it. Nothing is dropped, which is the point ──
	var grown_sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(inline_source)
	var grown_events: Array = _events(grown_sheet)
	if grown_events.size() == 1:
		var added: RawCodeRow = RawCodeRow.new()
		added.code = "print(\"here\")"
		(grown_events[0] as EventRow).actions.append(added)
	var grown: String = _roundtrip(grown_sheet, "user://_lambda_grown.gd")
	ok = _check("the grown lambda is written as a block",
		grown.contains("$Play.pressed.connect(func():\n\t\tstart_game()\n\t\tprint(\"here\")\n\t)"), true) and ok

	# ── A condition added to a connect read IN PLACE is written, inside the lambda, the way a
	# trigger's conditions guard its handler. The row looks like every other event, so the reader
	# will add one - and the compiler used to rebuild it from the actions alone and drop it ──
	var guarded_sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(first_source)
	var guarded: Array = _in_place_rows(guarded_sheet)
	if guarded.size() == 1:
		var gate: ACECondition = ACECondition.new()
		gate.provider_id = "Core"
		gate.ace_id = "ExpressionIsTrue"
		gate.codegen_template = "{expression}"
		gate.params = {"expression": "score < 3"}
		(guarded[0] as EventRow).conditions.append(gate)
	ok = _check("the added condition guards the lambda's body",
		_roundtrip(guarded_sheet, "user://_lambda_guarded.gd").contains(
			"\tbutton.pressed.connect(func() -> void:\n\t\tif score < 3:\n\t\t\tscore += 1\n\t)\n"), true) and ok
	var else_sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(first_source)
	var else_rows: Array = _in_place_rows(else_sheet)
	if else_rows.size() == 1:
		(else_rows[0] as EventRow).else_mode = EventRow.ElseMode.ELSE
	else_sheet.external_source_path = "user://_lambda_else.gd"
	ok = _check("an else, which has no place on a connect, is named in the warnings instead of vanishing",
		Array(EventSheetCompiler.compile(else_sheet, "user://_lambda_else.gd").get("warnings", [])).has(
			"A signal connected where it sits cannot be an else - the else was not written."), true) and ok

	var in_place_ok: bool = _off_in_place()
	var top_ok: bool = _off_at_top()
	var notes_ok: bool = _notes_in_the_body()
	var chain_ok: bool = _off_before_an_else()
	var inside_ok: bool = _stays_inside()
	return in_place_ok and top_ok and notes_ok and chain_ok and inside_ok and ok


## A connect event switched off stays in the file, behind the guard round the whole connect, and comes
## back as the same event, off. Each case: label, the lines of one function body, which connect (by
## file order) is switched off, and the lines the save must hold.
static func _off_in_place() -> bool:
	var one: String = "\tb.pressed.connect(func() -> void: score += 1)\n"
	var block: String = "\tb.pressed.connect(func() -> void:\n\t\tscore += 1\n\t\tprint(score)\n\t)\n"
	var glued: String = "\tb.pressed.connect(func() -> void:\n\t\tscore += 1\n\t\tprint(score))\n"
	var nested: String = "\tb.pressed.connect(func() -> void:\n\t\tscore += 1\n\t\tb.focus_entered.connect(func() -> void:\n\t\t\tscore = 0\n\t\t)\n\t)\n"
	var cases: Array = [
		["one line", one, 0, "\t# @off\n\tif false:\n\t\tb.pressed.connect(func() -> void: score += 1)\n"],
		["block", block, 0, "\t# @off\n\tif false:\n\t\tb.pressed.connect(func() -> void:\n\t\t\tscore += 1\n\t\t\tprint(score)\n\t\t)\n"],
		["glued", glued, 0, "\t# @off\n\tif false:\n\t\tb.pressed.connect(func() -> void:\n\t\t\tscore += 1\n\t\t\tprint(score))\n"],
		["with parameters", "\tb.gui_input.connect(func(event: InputEvent) -> void: print(event))\n", 0,
			"\tif false:\n\t\tb.gui_input.connect(func(event: InputEvent) -> void: print(event))\n"],
		["inside an if", "\tif score > 0:\n\t\tb.pressed.connect(func() -> void: score += 1)\n", 0,
			"\tif score > 0:\n\t\t# @off\n\t\tif false:\n\t\t\tb.pressed.connect("],
		["comment and blank above", "\t# wire the button\n\tprint(score)\n\n" + block, 0, "\n\n\t# @off\n\tif false:\n\t\tb.pressed.connect("],
		["statements after it", block + "\tprint(score)\n\tscore += 2\n", 0, "\t# @off\n\tif false:\n\t\tb.pressed.connect("],
		["the second of two", one + block, 1, one + "\t# @off\n\tif false:\n\t\tb.pressed.connect("],
		["the outer of two nested", nested, 0, "\t# @off\n\tif false:\n\t\tb.pressed.connect("],
		["the inner of two nested", nested, 1, "\t\tscore += 1\n\t\t# @off\n\t\tif false:\n\t\t\tb.focus_entered.connect("],
	]
	var ok: bool = true
	for case: Array in cases:
		var head: String = "extends Control\n\nvar score: int = 0\n\n\n"
		# Lower in `_ready`, then in a function of the sheet's own.
		for where: String in ["func _ready() -> void:\n\tvar b: Button = Button.new()\n",
				"func wire(b: Button) -> void:\n\tb.text = \"Play\"\n"]:
			ok = _off_round("%s, %s" % [case[0], where.get_slice("(", 0)], head + where + str(case[1]), int(case[2]), str(case[3])) and ok
	# Under an event of a group.
	ok = _off_round("in a group", "extends Control\n\n## @ace_group(uid=\"calm\", name=\"Calm\")\n\nvar score: int = 0\nvar b: Button = null\n\n\nfunc _process(delta: float) -> void:\n\t# @group:calm\n\tif score > 0:\n\t\tb.pressed.connect(func() -> void: score += 1)\n",
		0, "\t\t# @off\n\t\tif false:\n\t\t\tb.pressed.connect(") and ok
	# A kept variable of the event's own, used by the lambda's body.
	var kept_source: String = "extends Control\n\nvar score: int = 0\n\n\nfunc wire(b: Button) -> void:\n\tb.pressed.connect(func() -> void: score += hits)\n"
	var keep: Callable = func(sheet: EventSheetResource) -> void:
		var hits: LocalVariable = LocalVariable.new()
		hits.name = "hits"
		hits.type_name = "int"
		hits.default_value = 0
		hits.static_local = true
		(_connects(sheet)[0] as EventRow).local_variables.append(hits)
	ok = _off_round("a static local", kept_source, 0, "\tif false:\n\t\tb.pressed.connect(", keep) and ok
	# A condition on the row guards the body inside the lambda, and the off guard goes round both.
	var gated: Callable = func(sheet: EventSheetResource) -> void:
		var gate: ACECondition = ACECondition.new()
		gate.provider_id = "Core"
		gate.ace_id = "ExpressionIsTrue"
		gate.codegen_template = "{expression}"
		gate.params = {"expression": "score < 3"}
		(_connects(sheet)[0] as EventRow).conditions.append(gate)
	ok = _off_round("with a condition", "extends Control\n\nvar score: int = 0\n\n\nfunc wire(b: Button) -> void:\n" + block, 0,
		"\t# @off\n\tif false:\n\t\tb.pressed.connect(func() -> void:\n\t\t\tif score < 3:\n", gated) and ok
	# Two in a row, each off, the first statement of a function and all there is in it.
	var two_off: String = "extends Control\n\nvar score: int = 0\n\n\nfunc wire(b: Button) -> void:\n" \
		+ "\t# @off\n\tif false:\n\t\tb.pressed.connect(func() -> void: score += 1)\n" \
		+ "\t# @off\n\tif false:\n\t\tb.focus_entered.connect(func() -> void: score = 0)\n"
	var path: String = SUPPORT.own_path("_lambda_off.gd")
	var sheet: EventSheetResource = _open(path, two_off)
	ok = _check("two connects in a row open as two events, both off",
		_connects(sheet).map(func(row: EventRow) -> bool: return row.enabled), [false, false]) and ok
	EventSheetCompiler.compile(sheet, path)
	ok = _check("and save unchanged", FileAccess.get_file_as_string(path), two_off) and ok
	# A .tres sheet's generated companion still leaves them out; the rows stay in the .tres.
	sheet.external_source_path = ""
	ok = _check("a .tres companion leaves a connect that is off out",
		str(EventSheetCompiler.echo(sheet).get("output", "")).contains(".connect("), false) and ok
	return ok


## An off event with no condition writes the same lines as a connect that is off when one connect is all
## it holds. With an else or elif after it, it is read as the event, so the chain keeps its first row.
## Each case: label, the lines after that first block, and which of the two rows are switched off.
static func _off_before_an_else() -> bool:
	var ok: bool = true
	var head: String = "extends Control\n\nvar score: int = 0\n\n\nfunc wire(b: Button) -> void:\n\tif score > 1:\n\t\tb.pressed.connect(func() -> void: score += 1)\n"
	var cases: Array = [
		["both off, else", "\telse:\n\t\tprint(1)\n", true],
		["both off, elif", "\telif score > 0:\n\t\tprint(1)\n", true],
		["both off, a blank and a note before the else", "\n\t# otherwise\n\telse:\n\t\tprint(1)\n", true],
		["first off, else", "\telse:\n\t\tprint(1)\n", false],
		["first off, else on one line", "\telse: print(1)\n", false],
		["first off, elif on one line", "\telif score > 0: print(1)\n", false],
		["first off, a note before the else", "\t# otherwise\n\telse:\n\t\tprint(1)\n", false],
		["first off, a note before the elif", "\t# otherwise\n\telif score > 0:\n\t\tprint(1)\n", false],
	]
	var path: String = SUPPORT.own_path("_lambda_chain.gd")
	for case: Array in cases:
		var label: String = str(case[0])
		var sheet: EventSheetResource = _open(path, head + str(case[1]))
		var rows: Array = _function_events(sheet)
		if rows.size() != 2:
			ok = _check("%s: it opens as two events" % label, rows.size(), 2) and ok
			continue
		(rows[0] as EventRow).conditions.clear()
		(rows[0] as EventRow).enabled = false
		(rows[1] as EventRow).enabled = not bool(case[2])
		EventSheetCompiler.compile(sheet, path)
		var saved: String = FileAccess.get_file_as_string(path)
		ok = _check("%s: the saved script loads" % label, _loads(saved), OK) and ok
		var reopened: EventSheetResource = _open(path, saved)
		rows = _function_events(reopened)
		ok = _check("%s: it reopens as the two events" % label,
			rows.map(func(row: EventRow) -> Array: return [row.enabled, row.else_mode != EventRow.ElseMode.NONE, row.has_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META)]),
			[[false, false, false], [not bool(case[2]), true, false]]) and ok
		EventSheetCompiler.compile(reopened, path)
		ok = _check("%s: saved again untouched it is unchanged" % label, FileAccess.get_file_as_string(path), saved) and ok
		for row: EventRow in rows + _connects(reopened):
			row.enabled = true
		EventSheetCompiler.compile(reopened, path)
		var on_again: String = FileAccess.get_file_as_string(path)
		ok = _check("%s: switched on again it loads" % label, _loads(on_again), OK) and ok
		ok = _check("%s: and holds both rows' lines" % label, [on_again.contains("b.pressed.connect("), on_again.contains("print(1)")], [true, true]) and ok
	# The word before a tab is an else as well, even one the sheet keeps as code.
	for tabbed: String in ["\telif\tscore > 0:\n\t\tprint(1)\n", "\telse\t:\n\t\tprint(1)\n"]:
		var source: String = head.replace("\tif score > 1:\n", "\t# @off\n\tif false:\n") + tabbed
		var kept: EventSheetResource = _open(path, source)
		ok = _check("%s goes on with the off event above it" % tabbed.strip_edges().c_escape().get_slice(":", 0),
			_function_events(kept).slice(0, 1).map(func(row: EventRow) -> Array: return [row.enabled, row.has_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META)]), [[false, false]]) and ok
		EventSheetCompiler.compile(kept, path)
		ok = _check("and it is saved as it was", FileAccess.get_file_as_string(path), source) and ok
	# A line that has left the loop or the event the connect sits in is no else of it, however its name ends.
	for shallow: String in ["_else = 1", "orelse(1)", "xelif(1)"]:
		for lead: String in ["for i in 3:", "if score > 2:"]:
			var source: String = "extends Control\n\nvar score: int = 0\nvar _else: int = 0\n\n\nfunc wire(b: Button) -> void:\n\t%s\n\t\t# @off\n\t\tif false:\n\t\t\tb.pressed.connect(func() -> void: score += 1)\n\t%s\n" % [lead, shallow]
			var inside: EventSheetResource = _open(path, source)
			ok = _check("an off connect in %s stays that connect before %s" % [lead, shallow],
				_connects(inside).map(func(row: EventRow) -> bool: return row.enabled), [false]) and ok
			EventSheetCompiler.compile(inside, path)
			ok = _check("and is saved as it was", FileAccess.get_file_as_string(path), source) and ok
	# A row named like the word, or the marker of a row that is no else, leaves the connect the event it was.
	var off: String = head.replace("\tif score > 1:\n", "\t# @off\n\tif false:\n")
	for after: String in ["\telse_count += 1\n", "\t# a note\n\tprint(1)\n", "\t# @off\n\tif false:\n\t\tprint(1)\n"]:
		var alone: EventSheetResource = _open(path, off.replace("var score", "var else_count: int = 0\nvar score") + after)
		ok = _check("a connect that is off before %s is that connect" % after.strip_edges().get_slice("\n", 0),
			_connects(alone).map(func(row: EventRow) -> bool: return row.enabled), [false]) and ok
	return ok


## An action of the lambda switched off, or given a note, is written so that the close never lands in the
## comment: the script loads, nothing is lost, and the first bytes come back when the action is on again.
static func _notes_in_the_body() -> bool:
	var ok: bool = true
	var open: String = "\tb.pressed.connect(func() -> void:"
	# Label, the connect as written, which actions go off, and the lines then saved.
	var cases: Array = [
		["one line", open + " score += 1)\n", [0], open + " pass)  # @off: score += 1\n"],
		["glued", open + "\n\t\tscore += 1)\n", [0], open + "\n\t\t# @off: score += 1\n\t\tpass)\n"],
		["glued, the last of two", open + "\n\t\tscore += 1\n\t\tprint(score))\n", [1], open + "\n\t\tscore += 1\n\t\t# @off: print(score)\n\t\tpass)\n"],
		["glued, the first of two", open + "\n\t\tscore += 1\n\t\tprint(score))\n", [0], open + "\n\t\t# @off: score += 1\n\t\tprint(score))\n"],
		["glued, both", open + "\n\t\tscore += 1\n\t\tprint(score))\n", [0, 1], open + "\n\t\t# @off: score += 1\n\t\t# @off: print(score)\n\t\tpass)\n"],
		["block", open + "\n\t\tscore += 1\n\t)\n", [0], open + "\n\t\t# @off: score += 1\n\t\tpass\n\t)\n"],
		["block, both, a note between", open + "\n\t\tscore += 1\n\t\t# words\n\t\tprint(score)\n\t)\n", [0, 1], open + "\n\t\t# @off: score += 1\n\t\t# words\n\t\t# @off: print(score)\n\t\tpass\n\t)\n"],
		["block, a note under it", open + "\n\t\tscore += 1\n\t\t# words\n\t)\n", [0], open + "\n\t\t# @off: score += 1\n\t\t# words\n\t\tpass\n\t)\n"],
		["glued, a note after it", open + "\n\t\tscore += 1  # words\n\t\tprint(score))\n", [0], open + "\n\t\t# @off: score += 1  # words\n\t\tprint(score))\n"],
		["block, the last of two", open + "\n\t\tscore += 1\n\t\tprint(score)\n\t)\n", [1], open + "\n\t\tscore += 1\n\t\t# @off: print(score)\n\t)\n"],
	]
	var path: String = SUPPORT.own_path("_lambda_notes.gd")
	for where: String in ["func _ready() -> void:\n", "func _ready() -> void:\n\tprint(\"first\")\n", "func wire() -> void:\n"]:
		var head: String = "extends Control\n\nvar score: int = 0\nvar b: Button = Button.new()\n\n\n" + where
		for case: Array in cases:
			var label: String = "an action off, %s, %s" % [case[0], where.strip_edges().get_slice("\n", 0) + (" lower" if where.contains("print") else "")]
			var sheet: EventSheetResource = _open(path, head + str(case[1]))
			var acts: Array = (_connects(sheet)[0] as EventRow).actions.filter(func(action: Resource) -> bool: return action is ACEAction)
			for nth: int in case[2]:
				acts[nth].set("enabled", false)
			var states: Array = acts.map(func(action: Resource) -> bool: return bool(action.get("enabled")))
			EventSheetCompiler.compile(sheet, path)
			var saved: String = FileAccess.get_file_as_string(path)
			ok = _check("%s: it is saved in place" % label, saved, head + str(case[3])) and ok
			ok = _check("%s: the saved script loads" % label, _loads(saved), OK) and ok
			sheet = _open(path, saved)
			ok = _check("%s: it reopens as the same event and actions" % label, _connects(sheet).map(func(row: EventRow) -> Array:
				return [row.enabled, row.actions.filter(func(action: Resource) -> bool: return action is ACEAction).map(func(action: Resource) -> bool: return bool(action.get("enabled")))]), [[true, states]]) and ok
			EventSheetCompiler.compile(sheet, path)
			ok = _check("%s: saved again untouched it is unchanged" % label, FileAccess.get_file_as_string(path), saved) and ok
			for action: Resource in (_connects(sheet)[0] as EventRow).actions if not _connects(sheet).is_empty() else []:
				action.set("enabled", true)
			EventSheetCompiler.compile(sheet, path)
			ok = _check("%s: on again gives the first bytes" % label, FileAccess.get_file_as_string(path), head + str(case[1])) and ok
		# A note after the last action, and a body that is a note and nothing else. One line becomes a block.
		for case: Array in [cases[0], cases[1], cases[5]]:
			for only: bool in [false, true]:
				var label: String = "%s, %s, %s" % ["only a note" if only else "a note after the action", case[0], where.strip_edges().get_slice("\n", 0)]
				var sheet: EventSheetResource = _open(path, head + str(case[1]))
				var wired: EventRow = _connects(sheet)[0]
				if only:
					var note: CommentRow = CommentRow.new()
					note.text = "words"
					wired.actions.assign([note])
				else:
					(wired.actions[0] as ACEAction).comment = "words"
				EventSheetCompiler.compile(sheet, path)
				var saved: String = FileAccess.get_file_as_string(path)
				ok = _check("%s: the note is kept and the script loads" % label, [saved.contains("# words\n"), _loads(saved)], [true, OK]) and ok
				sheet = _open(path, saved)
				ok = _check("%s: it reopens as one connect event" % label, _connects(sheet).size(), 1) and ok
				EventSheetCompiler.compile(sheet, path)
				ok = _check("%s: saved again untouched it is unchanged" % label, FileAccess.get_file_as_string(path), saved) and ok
	# A bracket that ends a note after the call closes nothing: the line is no connect event, the function still opens.
	var after_call: String = "extends Control\n\nvar b: Button = Button.new()\n\n\nfunc wire() -> void:\n" + open + " print(1))  # words (more)\n"
	var noted: EventSheetResource = _open(path, after_call)
	ok = _check("a note in brackets after the call leaves the function open", [noted.functions.size(), _connects(noted).size()], [1, 0]) and ok
	EventSheetCompiler.compile(noted, path)
	ok = _check("and it is saved as it was", FileAccess.get_file_as_string(path), after_call) and ok
	# A hash inside a text is no note.
	var hashed: String = "extends Control\n\nvar b: Button = Button.new()\n\n\nfunc wire() -> void:\n" + open + " print(\"# 1\"))\n" + open + "\n\t\tprint(\"it's # 2\"))\n"
	ok = _check("a hash inside a text leaves the line as it was", SUPPORT.reemit(hashed, path), hashed) and ok
	return ok


## The events of the sheet's first function, its other rows left out.
static func _function_events(sheet: EventSheetResource) -> Array:
	return [] if sheet.functions.is_empty() else (sheet.functions[0] as EventFunction).events.filter(func(row: Variant) -> bool: return row is EventRow)


## The connects at the top of `_ready` were already written with the guard round their body, so the
## signal stays connected and nothing runs. No statement is lost, the file loads, and it is stable. A
## one-line lambda has no room for the guard: it is written as a block, and stays one when on again.
static func _off_at_top() -> bool:
	var ok: bool = true
	var head: String = "extends Control\n\nvar score: int = 0\n\n\nfunc _ready() -> void:\n"
	var one: String = "\t$Play.pressed.connect(func() -> void: score += 1)\n"
	var one_as_block: String = "\t$Play.pressed.connect(func() -> void:\n\t\tscore += 1\n\t)\n"
	var one_off: String = "\t$Play.pressed.connect(func() -> void:\n\t\t# @off\n\t\tif false:\n\t\t\tscore += 1\n\t)\n"
	var quit: String = "\t$Quit.pressed.connect(func() -> void: score = 0)\n"
	ok = _off_round("top, one line", head + one, 0, one_off, Callable(), head + one_as_block) and ok
	ok = _off_round("top, the first of two", head + one + quit, 0, one_off + quit, Callable(), head + one_as_block + quit) and ok
	var cases: Array = [
		["top, block", "\t$Play.pressed.connect(func() -> void:\n\t\tscore += 1\n\t\tprint(score)\n\t)\n"],
		["top, glued", "\t$Play.pressed.connect(func() -> void:\n\t\tscore += 1\n\t\tprint(score))\n"],
		["top, several rows in one lambda", "\t$Play.pressed.connect(func() -> void:\n\t\tscore += 1\n\t\tif score > 3:\n\t\t\tprint(score)\n\t\tprint(\"done\")\n\t)\n"],
	]
	for case: Array in cases:
		ok = _off_round(str(case[0]), head + str(case[1]), 0, "\t\t# @off\n\t\tif false:\n\t\t\tscore += 1\n") and ok
	return ok


## Open, switch the `nth` connect event off, save, reopen, save untouched, switch it on, save.
static func _off_round(label: String, source: String, nth: int, held: String, prepare: Callable = Callable(),
		reshaped: String = "") -> bool:
	var path: String = SUPPORT.own_path("_lambda_off.gd")
	var opened: EventSheetResource = _open(path, source)
	if _connects(opened).size() <= nth:
		return _check("%s: it opens as a connect event" % label, _connects(opened).size(), nth + 1)
	if prepare.is_valid():
		prepare.call(opened)
	EventSheetCompiler.compile(opened, path)
	var on_bytes: String = FileAccess.get_file_as_string(path)
	var count: int = _connects(opened).size()
	(_connects(opened)[nth] as EventRow).enabled = false
	EventSheetCompiler.compile(opened, path)
	var saved: String = FileAccess.get_file_as_string(path)
	var lost: Array = [] if not reshaped.is_empty() else Array(on_bytes.split("\n")).filter(func(line: String) -> bool:
		var words: String = line.strip_edges().trim_suffix(")")
		return not words.is_empty() and not saved.contains(words))
	var ok: bool = _check("%s: no line is lost" % label, lost, [])
	ok = _check("%s: it is held behind the guard" % label, saved.contains(held), true) and ok
	ok = _check("%s: the saved script loads" % label, _loads(saved), OK) and ok
	var reopened: EventSheetResource = _open(path, saved)
	var states: Array = _connects(reopened).map(func(row: EventRow) -> bool: return row.enabled)
	var expected: Array = range(count).map(func(index: int) -> bool: return index != nth)
	ok = _check("%s: it reopens as the same events, that one off" % label, states, expected) and ok
	EventSheetCompiler.compile(reopened, path)
	ok = _check("%s: saved again untouched it is unchanged" % label, FileAccess.get_file_as_string(path), saved) and ok
	if _connects(reopened).size() > nth:
		(_connects(reopened)[nth] as EventRow).enabled = true
		EventSheetCompiler.compile(reopened, path)
		ok = _check("%s: on again gives the first bytes" % label, FileAccess.get_file_as_string(path),
			on_bytes if reshaped.is_empty() else reshaped) and ok
	return ok


## A connect event inside a function is a line of that function: taken to the top of the sheet by the indent
## keys, a drag or a paste it is refused, the sheet, the file and the undo steps staying as they were.
static func _stays_inside() -> bool:
	var source: String = "extends Control\n\nvar score: int = 0\n\n\nfunc _ready() -> void:\n\tvar b := Button.new()\n\tb.pressed.connect(func() -> void: score += 1)\n\tadd_child(b)\n\n\nfunc _process(delta: float) -> void:\n\tscore += 1\n"
	var path: String = SUPPORT.own_path("_lambda_moved.gd")
	_open(path, source)
	var dock: EventSheetEditor = EventSheetEditor.new()
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	dock._load_sheet_from_path(path)
	dock._preview_glue._on_preview_edit_requested()
	var view: EventSheetViewport = dock._active_view()
	view.expand_all()
	var words: String = "A connect event runs as a line of a function, so it has to stay inside a function or another event."
	var row_of: Callable = func(wanted: Resource) -> int:
		return view.get_flat_rows().find_custom(func(entry: Dictionary) -> bool: return entry["row"].source_resource == wanted)
	var connect_at: Callable = func() -> int: return row_of.call(_connects(dock._current_sheet)[0])
	var text: Callable = func() -> String: return str(EventSheetCompiler.echo(dock._current_sheet).get("output", ""))
	var moves: Dictionary = {
		"the indent keys": func() -> void: dock._row_edit_ops._outdent_selected_event(),
		"a drag": func() -> void:
			dock._on_row_drop_requested(view._row_at(connect_at.call()), view._row_at(row_of.call(_events(dock._current_sheet)[1])), "before"),
		"a drag into a group": func() -> void:
			dock._on_row_drop_requested(view._row_at(connect_at.call()), view._row_at(row_of.call(dock._current_sheet.events.back())), "inside"),
	}
	var ok: bool = _check("moved: the connect opens inside On ready", _wired_under(dock._current_sheet, "OnReady"), ["signal:pressed", "b", 1])
	dock._perform_undoable_sheet_edit("Add Group", func() -> bool:
		dock._current_sheet.events.append(EventGroup.new())
		return true)
	var kept: String = text.call()
	for way: String in moves:
		view._select_row(connect_at.call(), -1)
		moves[way].call()
		ok = _check("moved by %s: refused in one sentence, the sheet as it was" % way,
			[dock._status_label.tooltip_text, _wired_under(dock._current_sheet, "OnReady"), text.call()], [words, ["signal:pressed", "b", 1], kept]) and ok
	# Copied, it travels as the connect it is: refused at the top, whole again inside an event.
	var snippet: String = EventSheetSnippet.serialize_rows([_connects(dock._current_sheet)[0]], dock._current_sheet)
	view._select_row(row_of.call(_events(dock._current_sheet)[1]), -1)
	dock._clipboard_glue._paste_snippet_text(snippet)
	ok = _check("pasted at the top: refused", [dock._status_label.tooltip_text, text.call()], [words, kept]) and ok
	view._select_row(connect_at.call(), -1)
	dock._clipboard_glue._paste_snippet_text(snippet)
	var line: String = "\tb.pressed.connect(func() -> void: score += 1)\n"
	ok = _check("pasted under itself: the same connect line a second time", text.call(), kept.replace(line, line + line)) and ok
	# The refused moves left no step of their own: two undos take back the paste and the group.
	dock._on_undo_requested()
	ok = _check("undo takes the paste back", text.call(), kept) and ok
	dock._on_undo_requested()
	ok = _check("the next undo takes back the edit before the refused moves", dock._current_sheet.events.any(func(row: Variant) -> bool: return row is EventGroup), false) and ok
	dock._sheet_io._on_save_requested()
	ok = _check("and the file is the one opened", FileAccess.get_file_as_string(path), source) and ok
	dock.free()
	return ok


static func _open(path: String, text: String) -> EventSheetResource:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return EventSheetGDScriptImporter.new().import_external(path)


static func _loads(source: String) -> Error:
	var script: GDScript = GDScript.new()
	script.source_code = source
	return script.reload()


## Every connect event of the sheet, at the top of `_ready` or read in place, in the order met:
## the sheet's rows, its groups, then its functions, each row before the rows under it.
static func _connects(sheet: EventSheetResource) -> Array:
	var found: Array = []
	var pending: Array = sheet.events.duplicate()
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction:
			pending.append_array((function_entry as EventFunction).events)
	while not pending.is_empty():
		var row: Variant = pending.pop_front()
		if row is EventGroup:
			pending = (row as EventGroup).child_rows().duplicate() + pending
			continue
		if not (row is EventRow):
			continue
		if (row as EventRow).has_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META) \
				or (row as EventRow).has_meta(EventSheetCompiler.LAMBDA_CONNECT_META):
			found.append(row)
		pending = (row as EventRow).sub_events.duplicate() + pending
	return found


## Every event read in place anywhere in the sheet's functions, the rows themselves, in file order.
static func _in_place_rows(sheet: EventSheetResource) -> Array:
	var found: Array = []
	var pending: Array = []
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction:
			pending.append_array((function_entry as EventFunction).events)
	while not pending.is_empty():
		var row: Variant = pending.pop_front()
		if not (row is EventRow):
			continue
		if (row as EventRow).has_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META):
			found.append(row)
		pending = (row as EventRow).sub_events.duplicate() + pending
	return found


static func _events(sheet: EventSheetResource) -> Array:
	var found: Array = []
	for item: Variant in sheet.events:
		if item is EventRow:
			found.append(item)
	return found


## The connect event read in place under the first `trigger_id` event: [its trigger, its emitter, how
## many actions it holds], or [] when there is none.
static func _wired_under(sheet: EventSheetResource, trigger_id: String) -> Array:
	for item: Variant in sheet.events:
		if not (item is EventRow) or (item as EventRow).trigger_id != trigger_id:
			continue
		for sub: Variant in (item as EventRow).sub_events:
			if sub is EventRow and (sub as EventRow).has_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META):
				var wired: EventRow = sub as EventRow
				return [wired.trigger_id, wired.trigger_source_path, wired.actions.size()]
	return []


## Every event read in place anywhere in the sheet's functions, as "<trigger> <emitter>", in file order.
static func _wired_triggers(sheet: EventSheetResource) -> Array:
	var found: Array = []
	var pending: Array = []
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction:
			pending.append_array((function_entry as EventFunction).events)
	while not pending.is_empty():
		var row: Variant = pending.pop_front()
		if not (row is EventRow):
			continue
		if (row as EventRow).has_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META):
			found.append("%s %s" % [(row as EventRow).trigger_id, (row as EventRow).trigger_source_path])
		pending = (row as EventRow).sub_events.duplicate() + pending
	return found


static func _has_trigger(sheet: EventSheetResource, trigger_id: String) -> bool:
	for item: Variant in sheet.events:
		if item is EventRow and (item as EventRow).trigger_id == trigger_id:
			return true
	return false


static func _roundtrip(sheet: EventSheetResource, path: String) -> String:
	sheet.external_source_path = path
	return str(EventSheetCompiler.compile(sheet, path).get("output", ""))


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("connect_lambda_lift_test", label, actual, expected)

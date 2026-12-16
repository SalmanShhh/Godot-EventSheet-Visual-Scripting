# Godot EventSheets - the Input Gestures rows: holds, double presses and two controls at once.
#
# What this gate holds, in the order the mistakes happen:
#   1. THE VOCABULARY. Seven rows in one section, the six questions stateful (they own a member, a
#      line that keeps it up to date and a line that settles it) and the one action not.
#   2. THE CODE. The two rows the design shows are pinned line for line, and every row's output parses
#      in its host.
#   3. THE BEHAVIOUR. The emitted script is run with a stand-in for the Input singleton and frames fed
#      by hand: a dash on a double press and not on a slow one or a third press, a hold that fires
#      once and a hold that stays true, a tap that is not a hold, two controls in either order, a run
#      of controls with a wrong one in it. The clock is the frame's delta, so a pause is no frames at
#      all and a time scale is a smaller delta - both are fed here, and the code is asserted to read
#      no wall clock.
#   4. REOPENING. A file with every row opens as the same rows and saves back byte for byte.
#   5. FED FROM ANYWHERE. A variable or a Settings value stands wherever a time or a control does, in
#      these rows and in every shipped row whose template writes `&{slot}`; a typed name still writes
#      `&"jump"` exactly as it did.
#
# Values are pinned, never counts.
@tool
class_name InputGesturesTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "input_gestures_test"

const ROWS: PackedStringArray = ["OnDoublePress", "OnHeldFor", "IsHeldFor", "OnTap", "OnPressedTogether", "OnPressedInOrder"]


static func run() -> bool:
	var ok: bool = true
	ok = _test_the_vocabulary() and ok
	ok = _test_the_code_the_design_shows() and ok
	ok = _test_every_row_parses() and ok
	ok = _test_a_double_press() and ok
	ok = _test_holds_and_taps() and ok
	ok = _test_two_at_once_and_in_order() and ok
	ok = _test_the_clock_is_the_frames_delta() and ok
	ok = _test_the_rows_reopen_as_themselves() and ok
	ok = _test_the_name_mark_goes_with_a_typed_name() and ok
	ok = _test_a_variable_and_a_setting_feed_the_rows() and ok
	ok = _test_not_is_refused() and ok
	ok = _test_the_live_check_reads_the_line_the_compiler_writes() and ok
	return ok


# ── helpers ──


## A condition baked the way the dock bakes it: the descriptor's own params, a fresh id in every
## member, prelude and settle line, and the template.
static func baked(ace_id: String, overrides: Dictionary, uid: String) -> ACECondition:
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor("Core", ace_id)
	var condition: ACECondition = ACECondition.new()
	condition.provider_id = "Core"
	condition.ace_id = ace_id
	var values: Dictionary = {}
	for param: ACEParam in descriptor.params:
		values[param.id] = param.default_value
	for key: Variant in overrides:
		values[key] = overrides[key]
	condition.params = values
	condition.codegen_template = descriptor.codegen_template.replace("{uid}", uid)
	condition.member_declaration = descriptor.member_template.replace("{uid}", uid)
	condition.codegen_prelude = descriptor.codegen_prelude.replace("{uid}", uid)
	condition.codegen_on_true = descriptor.codegen_on_true.replace("{uid}", uid)
	condition.codegen_on_exit = descriptor.codegen_on_exit.replace("{uid}", uid)
	condition.folds_literals = true
	return condition


## One event in a tick handler asking one row and counting how often it said yes.
static func event_for(condition: ACECondition, trigger: String = "OnProcess") -> EventRow:
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = trigger
	event.conditions.append(condition)
	var counted: RawCodeRow = RawCodeRow.new()
	counted.code = "fired += 1"
	event.actions.append(counted)
	return event


static func source_of(events: Array) -> String:
	var sheet: EventSheetResource = EventSheetResource.new()
	for event: Variant in events:
		sheet.events.append(event)
	sheet.external_source_path = SUPPORT.own_path("input_gestures_test.gd")
	return SUPPORT.compile_output(sheet, sheet.external_source_path)


static func parse_error(source: String) -> int:
	var script: GDScript = GDScript.new()
	script.source_code = source
	return script.reload(true)


## A stand-in for the Input singleton: which controls are down, and which went down or up this frame.
class FakeInput:
	extends RefCounted
	var down: Dictionary = {}
	var went_down: Dictionary = {}
	var went_up: Dictionary = {}

	func is_action_pressed(name: Variant) -> bool:
		return down.has(str(name))

	func is_action_just_pressed(name: Variant) -> bool:
		return went_down.has(str(name))

	func is_action_just_released(name: Variant) -> bool:
		return went_up.has(str(name))

	## Starts a frame: what changed this frame is `pressed` and `released`, the rest carries on.
	func frame(pressed: Array, released: Array) -> void:
		went_down.clear()
		went_up.clear()
		for name: Variant in pressed:
			down[str(name)] = true
			went_down[str(name)] = true
		for name: Variant in released:
			down.erase(str(name))
			went_up[str(name)] = true


## The emitted script with its Input calls pointed at a stand-in, as a live node.
static func live(source: String) -> Object:
	var text: String = source.replace("Input.", "fake_input.") + "\nvar fake_input: RefCounted\nvar fired: int = 0\n"
	var script: GDScript = GDScript.new()
	script.source_code = text
	if script.reload() != OK:
		return null
	var node: Object = script.new()
	node.set("fake_input", FakeInput.new())
	return node


## Runs `frames` ([pressed, released, delta] each) through the node and returns how many frames said yes.
static func play(node: Object, frames: Array) -> Array:
	var fake: FakeInput = node.get("fake_input")
	var said: Array = []
	for frame: Array in frames:
		var before: int = int(node.get("fired"))
		fake.frame(frame[0], frame[1])
		node.call("_process", float(frame[2]))
		said.append(int(node.get("fired")) - before)
	return said


static func a_row(ace_id: String, overrides: Dictionary = {}) -> Object:
	return live(source_of([event_for(baked(ace_id, overrides, "t1"))]))


## `count` empty frames of `delta` seconds each.
static func idle(count: int, delta: float) -> Array:
	var frames: Array = []
	for index: int in count:
		frames.append([[], [], delta])
	return frames


# ── 1. the vocabulary ──


static func _test_the_vocabulary() -> bool:
	var rows: Array = []
	for ace_id: String in ROWS:
		var descriptor: ACEDescriptor = ACERegistry.find_descriptor("Core", ace_id)
		rows.append(["%s is a condition in Input Gestures that keeps its own state" % ace_id,
			[descriptor != null and descriptor.ace_type == ACEDescriptor.ACEType.CONDITION,
				descriptor.category if descriptor != null else "", descriptor != null and not descriptor.member_template.is_empty()],
			[true, "Input Gestures", true]])
	var count_hold: ACEDescriptor = ACERegistry.find_descriptor("Core", "CountHoldTime")
	rows.append(["Count Hold Time is an action in the same section with nothing of its own",
		[count_hold != null and count_hold.ace_type == ACEDescriptor.ACEType.ACTION,
			count_hold.category if count_hold != null else "", count_hold != null and count_hold.member_template.is_empty()],
		[true, "Input Gestures", true]])
	var control_kinds: Array = []
	for ace_id: String in ["OnDoublePress", "OnHeldFor", "IsHeldFor", "OnTap", "CountHoldTime"]:
		var descriptor: ACEDescriptor = ACERegistry.find_descriptor("Core", ace_id)
		control_kinds.append(_hint_of(descriptor, "action"))
	rows.append(["a control is picked from the Input Map like Is Action Pressed",
		control_kinds, ["input_action", "input_action", "input_action", "input_action", "input_action"]])
	return SUPPORT.pins(P, rows)


# ── 2. the code the design shows ──


static func _test_the_code_the_design_shows() -> bool:
	var double: String = source_of([event_for(baked("OnDoublePress", {"action": "\"move_right\""}, "a1c2"))])
	var held: String = source_of([event_for(baked("OnHeldFor", {"action": "\"shoot\""}, "b7e4"))])
	return SUPPORT.pins(P, [
		["a double press keeps the gap, then the time since, and settles when it fires",
			double.contains("var __since_a1c2: float = INF\nvar __gap_a1c2: float = INF\n")
			and double.contains("\t__gap_a1c2 = __since_a1c2\n\t__since_a1c2 = 0.0 if Input.is_action_just_pressed(&\"move_right\") else __since_a1c2 + delta\n\tif Input.is_action_just_pressed(&\"move_right\") and __gap_a1c2 <= 0.25:\n\t\t__since_a1c2 = INF\n\t\tfired += 1\n"), true],
		["a hold counts with delta and fires on the one frame it crosses the time",
			held.contains("var __held_b7e4: float = 0.0\n") and held.contains("\t__held_b7e4 = __held_b7e4 + delta if Input.is_action_pressed(&\"shoot\") else 0.0\n\tif __held_b7e4 >= 0.6 and __held_b7e4 - delta < 0.6:\n\t\tfired += 1\n"), true],
		["no row reads the wall clock",
			double.contains("get_ticks") or held.contains("get_ticks") or double.contains("Time."), false],
	])


static func _test_every_row_parses() -> bool:
	var rows: Array = []
	var number: int = 0
	for ace_id: String in ROWS:
		number += 1
		var source: String = source_of([event_for(baked(ace_id, {}, "p%d" % number))]) + "\nvar fired: int = 0\n"
		rows.append(["%s compiles in its host and parses" % ace_id, parse_error(source), OK])
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = "CountHoldTime"
	action.params = {"action": "\"shoot\"", "variable": "charge"}
	action.codegen_template = ACERegistry.find_descriptor("Core", "CountHoldTime").codegen_template
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnProcess"
	event.actions.append(action)
	var counting: String = source_of([event]) + "\nvar charge: float = 0.0\n"
	rows.append(["Count Hold Time writes the frame's seconds into the variable and puts it to 0 on release",
		counting.contains("\tcharge = charge + delta if Input.is_action_pressed(&\"shoot\") else 0.0\n"), true])
	rows.append(["Count Hold Time compiles in its host and parses", parse_error(counting), OK])
	return SUPPORT.pins(P, rows)


# ── 3. the behaviour ──


static func _test_a_double_press() -> bool:
	var node: Object = a_row("OnDoublePress", {"action": "\"dash\"", "seconds": "0.25"})
	if node == null:
		return SUPPORT.check(P, "the double press script loads", false, true)
	var press: Array = [["dash"], [], 0.05]
	var tick: Array = [[], [], 0.05]
	# press, three quiet frames, press again: 0.15 s apart is a dash.
	var quick: Array = play(node, [press, tick, tick, tick, press])
	var slow_node: Object = a_row("OnDoublePress", {"action": "\"dash\"", "seconds": "0.25"})
	var slow: Array = play(slow_node, [press, tick, tick, tick, tick, tick, tick, press])
	var third_node: Object = a_row("OnDoublePress", {"action": "\"dash\"", "seconds": "0.25"})
	var third: Array = play(third_node, [press, tick, press, tick, press])
	var other_node: Object = a_row("OnDoublePress", {"action": "\"dash\"", "seconds": "0.25"})
	var other: Array = play(other_node, [[["jump"], [], 0.05], tick, [["jump"], [], 0.05]])
	return SUPPORT.pins(P, [
		["two presses 0.15 s apart fire on the second only", quick, [0, 0, 0, 0, 1]],
		["two presses 0.35 s apart do not fire", slow, [0, 0, 0, 0, 0, 0, 0, 0]],
		["a third quick press starts a new double press instead of firing twice", third, [0, 0, 1, 0, 0]],
		["another control pressed twice does not count", other, [0, 0, 0]],
	])


static func _test_holds_and_taps() -> bool:
	var held_for: Object = a_row("OnHeldFor", {"action": "\"shoot\"", "seconds": "0.6"})
	var down: Array = [["shoot"], [], 0.1]
	var carry: Array = [[], [], 0.1]
	var held_frames: Array = play(held_for, [down, carry, carry, carry, carry, carry, carry, carry, [[], ["shoot"], 0.1], down, carry])
	var is_held: Object = a_row("IsHeldFor", {"action": "\"shoot\"", "seconds": "0.3"})
	var staying: Array = play(is_held, [down, carry, carry, carry, carry, [[], ["shoot"], 0.1], carry])
	var tap: Object = a_row("OnTap", {"action": "\"shoot\"", "seconds": "0.6"})
	var tapped: Array = play(tap, [down, carry, [[], ["shoot"], 0.1]])
	var long_tap: Object = a_row("OnTap", {"action": "\"shoot\"", "seconds": "0.6"})
	var not_a_tap: Array = play(long_tap, [down, carry, carry, carry, carry, carry, carry, [[], ["shoot"], 0.1]])
	return SUPPORT.pins(P, [
		["a hold fires on the one frame it reaches 0.6 s, then not again, and not after a release", held_frames, [0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0]],
		["Is Held For stays true on every frame after the time, until the control comes up", staying, [0, 0, 1, 1, 1, 0, 0]],
		["a release before the time is a tap", tapped, [0, 0, 1]],
		["a release after the time is not a tap", not_a_tap, [0, 0, 0, 0, 0, 0, 0, 0]],
	])


static func _test_two_at_once_and_in_order() -> bool:
	var together: Object = a_row("OnPressedTogether", {"first": "\"block\"", "second": "\"attack\"", "seconds": "0.08"})
	var tick: Array = [[], [], 0.03]
	var either: Array = play(together, [[["block"], [], 0.03], [["attack"], [], 0.03]])
	var reversed_node: Object = a_row("OnPressedTogether", {"first": "\"block\"", "second": "\"attack\"", "seconds": "0.08"})
	var other_way: Array = play(reversed_node, [[["attack"], [], 0.03], [["block"], [], 0.03]])
	var apart_node: Object = a_row("OnPressedTogether", {"first": "\"block\"", "second": "\"attack\"", "seconds": "0.08"})
	var apart: Array = play(apart_node, [[["block"], [], 0.03], tick, tick, tick, [["attack"], [], 0.03]])
	var same_node: Object = a_row("OnPressedTogether", {"first": "\"block\"", "second": "\"attack\"", "seconds": "0.08"})
	var same_frame: Array = play(same_node, [[["block", "attack"], [], 0.03]])
	var order: Object = a_row("OnPressedInOrder", {"controls": "[\"down\", \"right\", \"punch\"]", "seconds": "0.3"})
	var step: Array = [[], [], 0.1]
	var ordered: Array = play(order, [[["down"], [], 0.1], [["right"], [], 0.1], [["punch"], [], 0.1], step])
	var wrong_node: Object = a_row("OnPressedInOrder", {"controls": "[\"down\", \"right\", \"punch\"]", "seconds": "0.3"})
	var wrong: Array = play(wrong_node, [[["down"], [], 0.1], [["punch"], [], 0.1], [["right"], [], 0.1]])
	var slow_node: Object = a_row("OnPressedInOrder", {"controls": "[\"down\", \"right\", \"punch\"]", "seconds": "0.3"})
	var slow: Array = play(slow_node, [[["down"], [], 0.1], step, step, step, [["right"], [], 0.1], [["punch"], [], 0.1]])
	var again_node: Object = a_row("OnPressedInOrder", {"controls": "[\"down\", \"right\", \"punch\"]", "seconds": "0.3"})
	var restarted: Array = play(again_node, [[["down"], [], 0.1], [["down"], [], 0.1], [["right"], [], 0.1], [["punch"], [], 0.1]])
	return SUPPORT.pins(P, [
		["two controls 0.03 s apart fire on the second", either, [0, 1]],
		["in the other order too", other_way, [0, 1]],
		["0.12 s apart is not together", apart, [0, 0, 0, 0, 0]],
		["the same frame counts", same_frame, [1]],
		["a run pressed in order fires on its last control", ordered, [0, 0, 1, 0]],
		["a wrong control starts the run again", wrong, [0, 0, 0]],
		["a gap longer than the time starts the run again", slow, [0, 0, 0, 0, 0, 0]],
		["the first control pressed twice keeps the run going from its first step", restarted, [0, 0, 0, 1]],
	])


## The clock is the frame's delta. A pause is the engine not calling the tick at all, so nothing
## advances however long it lasts; a time scale of 0.5 hands the tick half the seconds a frame lasted.
static func _test_the_clock_is_the_frames_delta() -> bool:
	var node: Object = a_row("OnHeldFor", {"action": "\"shoot\"", "seconds": "0.6"})
	var down: Array = [["shoot"], [], 0.2]
	var carry: Array = [[], [], 0.2]
	# 0.4 s of hold, then a pause of any length (no frames at all), then 0.2 s more.
	var before_pause: Array = play(node, [down, carry])
	var after_pause: Array = play(node, [carry])
	var scaled: Object = a_row("OnHeldFor", {"action": "\"shoot\"", "seconds": "0.6"})
	# Four 0.2 s frames at a time scale of 0.5 hand the tick 0.1 each: 0.4 s, not yet 0.6.
	var slowed: Array = play(scaled, [[["shoot"], [], 0.1], [[], [], 0.1], [[], [], 0.1], [[], [], 0.1]])
	var slowed_on: Array = play(scaled, [[[], [], 0.1], [[], [], 0.1]])
	return SUPPORT.pins(P, [
		["before the pause the hold is 0.4 s and has not fired", before_pause, [0, 0]],
		["after a pause of any length it fires when the held seconds reach 0.6, not before", after_pause, [1]],
		["at half the time scale the same frames reach only 0.4 s", slowed, [0, 0, 0, 0]],
		["and fire two frames later, when 0.6 s of game time has passed", slowed_on, [0, 1]],
	])


# ── 4. reopening ──


static func _test_the_rows_reopen_as_themselves() -> bool:
	var events: Array = []
	var number: int = 0
	for ace_id: String in ROWS:
		number += 1
		events.append(event_for(baked(ace_id, {}, "r%d" % number)))
	var source: String = source_of(events)
	var path: String = SUPPORT.own_path("input_gestures_reopen.gd")
	var reopened: EventSheetResource = SUPPORT.reopen(source)
	var seen: PackedStringArray = PackedStringArray()
	for entry: Variant in reopened.events:
		if entry is EventRow:
			for condition: Variant in (entry as EventRow).conditions:
				if condition is ACECondition:
					seen.append((condition as ACECondition).ace_id)
	reopened.external_source_path = path
	var again: String = SUPPORT.compile_output(reopened, path)
	return SUPPORT.pins(P, [
		["every question reopens as the row that wrote it", ",".join(seen), ",".join(ROWS)],
		["the file saves back byte for byte", again, source],
	])


# ── 5. fed from anywhere ──


## Every shipped row whose template writes `&{slot}`: a typed name keeps writing `&"jump"`, a variable
## or a call writes the plain value. The templates are untouched - only the slot's own text decides.
static func _test_the_name_mark_goes_with_a_typed_name() -> bool:
	var typed: Array = []
	var variable: Array = []
	var setting: Array = []
	var seen: PackedStringArray = PackedStringArray()
	for descriptor: ACEDescriptor in ACERegistry.get_all_descriptors():
		if not descriptor.codegen_template.contains("&{"):
			continue
		var slots: PackedStringArray = _name_slots(descriptor.codegen_template)
		if slots.is_empty():
			continue
		seen.append(descriptor.ace_id)
		var with_typed: Dictionary = {}
		var with_variable: Dictionary = {}
		var with_setting: Dictionary = {}
		for slot: String in slots:
			with_typed[slot] = "\"jump\""
			with_variable[slot] = "fire_control"
			with_setting[slot] = "Settings.setting_value(\"jump_key\")"
		var bare: String = descriptor.codegen_template.replace("{target.}", "")
		var wanted_typed: String = bare
		var wanted_variable: String = bare
		var wanted_setting: String = bare
		for slot: String in slots:
			wanted_typed = wanted_typed.replace("{%s}" % slot, "\"jump\"")
			wanted_variable = wanted_variable.replace("&{%s}" % slot, "fire_control").replace("{%s}" % slot, "fire_control")
			wanted_setting = wanted_setting.replace("&{%s}" % slot, "Settings.setting_value(\"jump_key\")").replace("{%s}" % slot, "Settings.setting_value(\"jump_key\")")
		typed.append([descriptor.ace_id, EventSheetActionCodegen._apply_template(descriptor.codegen_template, with_typed), wanted_typed])
		variable.append([descriptor.ace_id, EventSheetActionCodegen._apply_template(descriptor.codegen_template, with_variable), wanted_variable])
		setting.append([descriptor.ace_id, EventSheetActionCodegen._apply_template(descriptor.codegen_template, with_setting), wanted_setting])
	var rows: Array = []
	for row: Array in typed:
		rows.append(["%s: a typed name writes its mark as it always did" % row[0], row[1], row[2]])
	for row: Array in variable:
		rows.append(["%s: a variable writes the plain value" % row[0], row[1], row[2]])
	for row: Array in setting:
		rows.append(["%s: a Setting Value writes the plain value" % row[0], row[1], row[2]])
	for ace_id: String in ["IsActionPressed", "IsActionJustPressed", "IsActionJustReleased", "EventIsActionPressed", "EventIsActionReleased", "EventIsAction", "GetActionStrength"]:
		rows.append(["%s is among the rows the rule covers" % ace_id, seen.has(ace_id), true])
	return SUPPORT.pins(P, rows)


## The picker hint of one param of a descriptor, or "" when there is none.
static func _hint_of(descriptor: ACEDescriptor, param_id: String) -> String:
	if descriptor != null:
		for param: ACEParam in descriptor.params:
			if param.id == param_id:
				return param.hint
	return ""


static func _name_slots(template: String) -> PackedStringArray:
	var slots: PackedStringArray = PackedStringArray()
	for hit: RegExMatch in RegEx.create_from_string("&\\{([A-Za-z_][A-Za-z0-9_]*)\\}").search_all(template):
		if not slots.has(hit.get_string(1)):
			slots.append(hit.get_string(1))
	return slots


static func _test_a_variable_and_a_setting_feed_the_rows() -> bool:
	var rows: Array = []
	# Every row of the section, a control from a variable and a time from a Setting Value.
	var number: int = 0
	for ace_id: String in ROWS:
		number += 1
		var overrides: Dictionary = {"seconds": "Settings.setting_value(\"dash_window\")"}
		if ace_id == "OnPressedTogether":
			overrides["first"] = "fire_control"
			overrides["second"] = "guard_control"
		elif ace_id != "OnPressedInOrder":
			overrides["action"] = "fire_control"
		else:
			overrides["controls"] = "combo_controls"
		var source: String = source_of([event_for(baked(ace_id, overrides, "f%d" % number))])
		rows.append(["%s: the time is the setting, with no stray mark" % ace_id, source.contains("Settings.setting_value(\"dash_window\")") and not source.contains("&Settings"), true])
		if ace_id != "OnPressedInOrder":
			rows.append(["%s: the control is the variable, plain" % ace_id, source.contains("(fire_control)") or source.contains("(guard_control)"), true])
			rows.append(["%s: no mark in front of a variable" % ace_id, source.contains("&fire_control") or source.contains("&guard_control"), false])
	# One row whose time and control are variables of the sheet really parses and runs.
	var node: Object = live("var fire_control := \"dash\"\nvar window := 0.25\n" + source_of([event_for(baked("OnDoublePress", {"action": "fire_control", "seconds": "window"}, "v1"))]))
	var press: Array = [["dash"], [], 0.05]
	var tick: Array = [[], [], 0.05]
	var ran: Array = play(node, [press, tick, press]) if node != null else []
	rows.append(["a variable control and a variable time run as a double press", ran, [0, 0, 1]])
	# A rebound control (Save Bindings) and a saved option are both read at the moment the row asks:
	# the variable is a different control on the next frame and the row follows it.
	var follow: Object = live("var fire_control := \"dash\"\n" + source_of([event_for(baked("OnDoublePress", {"action": "fire_control", "seconds": "0.25"}, "v2"))]))
	var before: Array = play(follow, [press, tick, press]) if follow != null else []
	follow.set("fire_control", "slide")
	var after: Array = play(follow, [[["slide"], [], 0.05], tick, [["slide"], [], 0.05]])
	rows.append(["the row follows a control that was rebound while the game ran", [before, after], [[0, 0, 1], [0, 0, 1]]])
	return SUPPORT.pins(P, rows)


## A row that remembers must count on every frame, so `not` on it is refused with the message the other
## stateful rows give, and the row is written as if it were not inverted.
static func _test_not_is_refused() -> bool:
	var condition: ACECondition = baked("OnHeldFor", {"action": "\"shoot\""}, "n1")
	condition.negated = true
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.events.append(event_for(condition))
	sheet.external_source_path = SUPPORT.own_path("input_gestures_not.gd")
	var result: Dictionary = EventSheetCompiler.compile(sheet, sheet.external_source_path)
	var warnings: String = "\n".join(PackedStringArray(result.get("warnings", [])))
	var output: String = str(result.get("output", ""))
	return SUPPORT.pins(P, [
		["not on a gesture is refused with a message", warnings.contains("can not be inverted"), true],
		["and the row is written as it was asked, not inverted", output.contains("\tif __held_n1 >= 0.6 and __held_n1 - delta < 0.6:\n"), true],
	])


## The live check of a field probes the line the row will write. A variable typed into a Control field is
## written without the `&` by the compiler, so the probe leaves it off too - and the other fields of the
## row, which the probe stands in for, never put an `&` in front of a stand-in.
static func _test_the_live_check_reads_the_line_the_compiler_writes() -> bool:
	var pressed: Dictionary = EventSheetTypeCheck.assemble("Input.is_action_pressed(&{action})", "action", "fire_control", {})
	var typed: Dictionary = EventSheetTypeCheck.assemble("Input.is_action_pressed(&{action})", "action", "\"jump\"", {})
	var gesture: Dictionary = EventSheetTypeCheck.assemble(ACERegistry.find_descriptor("Core", "OnDoublePress").codegen_template, "seconds", "0.25", {"action": "\"jump\""})
	var stood_in: Dictionary = EventSheetTypeCheck.assemble(ACERegistry.find_descriptor("Core", "OnDoublePress").codegen_template, "seconds", "0.25", {})
	return SUPPORT.pins(P, [
		["a variable in the Control field is probed without the mark", str(pressed.get("code", "")), "Input.is_action_pressed(fire_control)"],
		["a typed name is probed with it", str(typed.get("code", "")), "Input.is_action_pressed(&\"jump\")"],
		["a control the probe stands in for is written without the mark", str(gesture.get("code", "")).contains("&"), false],
		["a control the probe stands in for is not marked", str(stood_in.get("code", "")).contains("&"), false],
	])

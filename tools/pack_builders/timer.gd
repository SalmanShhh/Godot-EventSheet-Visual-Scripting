# Pack builder - timer (one pack per file; run via tools/build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## "Timer" behavior: attach under any node; Start/Stop ACEs; "On Timer" trigger.
## Authored entirely as ACE rows; the only RawCode is the unpublished save-state seam.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.behavior_mode = true
	sheet.host_class = "Node"
	sheet.custom_class_name = "TimerBehavior"
	sheet.class_description = "A private countdown clock on any node: set the seconds, start it, and On Timer fires when it reaches zero. Turn on repeating for a fixed metronome beat, or leave it off to fire once and stop."
	sheet.addon_category = "Timer"
	sheet.ace_expose_all_mode = "node"
	sheet.variables = {
		"duration": {"type": "float", "default": 1.0, "exported": true, "description": "Length of the countdown in seconds; the timer resets to this each time it repeats."},
		"repeating": {"type": "bool", "default": false, "exported": true, "description": "When on, the timer restarts after firing On Timer instead of stopping."}
	}
	var about: CommentRow = CommentRow.new()
	about.text = "Timer behavior (event-sheet-style): Start Timer / Stop Timer from any sheet; the On Timer trigger fires when it elapses (repeats when 'repeating'). The counting is done by a Timer node the behavior keeps as its own hidden child."
	sheet.events.append(about)

	var finished_signal: SignalRow = SignalRow.new()
	finished_signal.signal_name = "timer_finished"
	finished_signal.trigger = true
	finished_signal.ace_name = "On Timer"
	finished_signal.ace_category = "Timer"
	sheet.events.append(finished_signal)

	# The countdown is kept by a real Timer node (a hidden child), so it follows pause, time scale
	# and the tree the way every other Timer does and costs no per-frame script. `remaining` and
	# `running` stay readable AND writable variables: their accessors speak to that node, which is
	# code a property needs (a row cannot hold an accessor), so it is one block of real GDScript.
	var clock: RawCodeRow = RawCodeRow.new()
	clock.code = "\n".join(PackedStringArray([
		"# --- Designer knobs (tune in the Inspector) ---",
		"## On: the countdown runs at real speed, ignoring Engine.time_scale (slow motion does not slow it).",
		"@export var ignore_time_scale: bool = false:",
		"\tset(value):",
		"\t\tignore_time_scale = value",
		"\t\tif _clock != null:",
		"\t\t\t_clock.ignore_time_scale = value",
		"## On: the countdown is counted on physics frames instead of drawn frames.",
		"@export var run_on_physics: bool = false:",
		"\tset(value):",
		"\t\trun_on_physics = value",
		"\t\tif _clock != null:",
		"\t\t\t_clock.process_callback = Timer.TIMER_PROCESS_PHYSICS if value else Timer.TIMER_PROCESS_IDLE",
		"",
		"# --- The countdown ---",
		"## Seconds left on the timer. Reads the clock while it runs; writing it while it runs changes the time left.",
		"var remaining: float = 0.0:",
		"\tget:",
		"\t\tif _running and _clock != null and not _clock.is_stopped():",
		"\t\t\treturn _clock.time_left",
		"\t\treturn _left",
		"\tset(value):",
		"\t\t_left = value",
		"\t\tif _running:",
		"\t\t\t_arm(value)",
		"## True while the timer is counting down. Writing true starts it from `remaining`; writing false stops it and keeps what was left.",
		"var running: bool = false:",
		"\tget:",
		"\t\treturn _running",
		"\tset(value):",
		"\t\tif value == _running:",
		"\t\t\treturn",
		"\t\tif value:",
		"\t\t\t_running = true",
		"\t\t\t_arm(_left)",
		"\t\telse:",
		"\t\t\t_left = remaining",
		"\t\t\t_running = false",
		"\t\t\tif _clock != null:",
		"\t\t\t\t_clock.stop()",
		"",
		"## The Timer node that counts, made the first time it is needed and kept as a hidden child.",
		"var _clock: Timer = null",
		"## The seconds left while the clock is not counting (stopped, or started while out of the tree).",
		"var _left: float = 0.0",
		"## Backs `running`: true while the countdown is counting.",
		"var _running: bool = false",
		"## Goes up on every (re)start, so On Timer's own handlers can be told apart from the end of a lap.",
		"var _starts: int = 0",
		"",
		"## @ace_hidden",
		"func _arm(seconds: float) -> void:",
		"\t_starts += 1",
		"\t_left = seconds",
		"\tif _clock == null:",
		"\t\t_clock = Timer.new()",
		"\t\t_clock.one_shot = true",
		"\t\t_clock.ignore_time_scale = ignore_time_scale",
		"\t\t_clock.process_callback = Timer.TIMER_PROCESS_PHYSICS if run_on_physics else Timer.TIMER_PROCESS_IDLE",
		"\t\t_clock.timeout.connect(_on_clock_timeout)",
		"\t\tadd_child(_clock, false, Node.INTERNAL_MODE_FRONT)",
		"\t# A Timer waits at least a millisecond, so zero or less ends on the next frame, as it always did.",
		"\t_clock.wait_time = maxf(seconds, 0.001)",
		"\tif _clock.is_inside_tree():",
		"\t\t_clock.start()",
		"\telse:",
		"\t\t# Out of the tree a Timer cannot start, so it starts by itself when it comes in. Autostart is read",
		"\t\t# only when a node gets ready, which happens once unless it is asked for again.",
		"\t\t_clock.stop()",
		"\t\t_clock.autostart = true",
		"\t\t_clock.request_ready()",
		"",
		"## @ace_hidden",
		"func _on_clock_timeout() -> void:",
		"\tif not _running:",
		"\t\treturn",
		"\t_left = 0.0",
		"\tvar starts_before: int = _starts",
		"\ttimer_finished.emit()",
		"\t# A handler that started or stopped the timer has already said what happens next.",
		"\tif starts_before != _starts or not _running:",
		"\t\treturn",
		"\tif repeating:",
		"\t\t_arm(duration)",
		"\telse:",
		"\t\t_running = false"
	]))
	sheet.events.append(clock)

	# The clock needs nothing here. A script that extends the behavior may call super() in its own
	# _ready, and Godot refuses that script when there is no _ready to call.
	var ready_row: EventRow = EventRow.new()
	ready_row.trigger_provider_id = "Core"
	ready_row.trigger_id = "OnReady"
	var ready_body: RawCodeRow = RawCodeRow.new()
	ready_body.code = "# Nothing to set up. It is here so that a script which extends this one can call super().\npass"
	ready_row.actions.append(ready_body)
	sheet.events.append(ready_row)

	# start_timer(seconds): start / restart the countdown.
	var start_timer: EventFunction = EventFunction.new()
	start_timer.function_name = "start_timer"
	start_timer.expose_as_ace = true
	start_timer.ace_display_name = "Start Timer"
	start_timer.ace_category = "Timer"
	start_timer.description = "Starts (or restarts) the countdown with the given duration."
	start_timer.params.append(_param("seconds", "float"))
	var start_body: EventRow = EventRow.new()
	start_body.actions.append(_action("SetVar", {"var_name": "duration", "value": "seconds"}))
	start_body.actions.append(_action("SetVar", {"var_name": "remaining", "value": "seconds"}))
	start_body.actions.append(_action("SetVar", {"var_name": "running", "value": "true"}))
	start_timer.events.append(start_body)
	sheet.functions.append(start_timer)

	# stop_timer(): cancel without firing On Timer.
	var stop_timer: EventFunction = EventFunction.new()
	stop_timer.function_name = "stop_timer"
	stop_timer.expose_as_ace = true
	stop_timer.ace_display_name = "Stop Timer"
	stop_timer.ace_category = "Timer"
	stop_timer.description = "Stops the countdown without firing On Timer."
	var stop_body: EventRow = EventRow.new()
	stop_body.actions.append(_action("SetVar", {"var_name": "running", "value": "false"}))
	stop_timer.events.append(stop_body)
	sheet.functions.append(stop_timer)

	var persistence: RawCodeRow = RawCodeRow.new()
	persistence.code = "\n".join(PackedStringArray([
		"# Save-state seam: the Save System walks any node in its persist group (or targeted",
		"# by Save/Load Node State) and duck-types these two methods. Plain data only.",
		"## @ace_hidden",
		"func save_state() -> Dictionary:",
		"\treturn {",
		"\t\t\"remaining\": remaining,",
		"\t\t\"running\": running,",
		"\t\t\"duration\": duration,",
		"\t\t\"repeating\": repeating",
		"\t}",
		"",
		"## @ace_hidden",
		"func load_state(state: Dictionary) -> void:",
		"\tif state.is_empty():",
		"\t\treturn",
		"\tremaining = float(state.get(\"remaining\", 0.0))",
		"\trunning = bool(state.get(\"running\", false))",
		"\tduration = float(state.get(\"duration\", 1.0))",
		"\trepeating = bool(state.get(\"repeating\", false))",
		"\t# A loaded save can restore a timer that was mid-countdown: the running write starts the clock\n\t# again from the time that came back, and a timer outside the tree begins when it enters."
	]))
	sheet.events.append(persistence)

	return Lib.save_pack(sheet, "res://eventsheet_addons/timer/timer_behavior")


## Built-in Core ACE rows; templates resolve from the registry at compile time (no baked template).
static func _action(ace_id: String, params: Dictionary) -> ACEAction:
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = ace_id
	action.params = params
	return action


static func _cond(ace_id: String, params: Dictionary) -> ACECondition:
	var condition: ACECondition = ACECondition.new()
	condition.provider_id = "Core"
	condition.ace_id = ace_id
	condition.params = params
	return condition


static func _param(id: String, type_name: String) -> ACEParam:
	var param: ACEParam = ACEParam.new()
	param.id = id
	param.type_name = type_name
	return param

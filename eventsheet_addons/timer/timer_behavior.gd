# @ace_category("Timer")
# @ace_expose_all(node)
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/timer/icon.svg")
class_name TimerBehavior
extends Node
## A private countdown clock on any node: set the seconds, start it, and On Timer fires when it reaches zero. Turn on repeating for a fixed metronome beat, or leave it off to fire once and stop.

# @ace_hidden
## The node this behavior acts on. Empty: its parent.
@export var acts_on: Node = null

## The node this behavior acts on (Acts on, or else its parent). Required host: Node.
var host: Node = null

func _enter_tree() -> void:
	host = acts_on if acts_on != null else get_parent() as Node
	if host == null:
		push_warning("Timer Behavior needs a parent node: put it under one, or set Acts on. This one is at " + str(get_path()) + ".")

# @ace_trigger
# @ace_name("On Timer")
# @ace_category("Timer")
signal timer_finished

## Length of the countdown in seconds; the timer resets to this each time it repeats.
@export var duration: float = 1.0
## When on, the timer restarts after firing On Timer instead of stopping.
@export var repeating: bool = false

# --- Designer knobs (tune in the Inspector) ---
## On: the countdown runs at real speed, ignoring Engine.time_scale (slow motion does not slow it).
@export var ignore_time_scale: bool = false:
	set(value):
		ignore_time_scale = value
		if _clock != null:
			_clock.ignore_time_scale = value
## On: the countdown is counted on physics frames instead of drawn frames.
@export var run_on_physics: bool = false:
	set(value):
		run_on_physics = value
		if _clock != null:
			_clock.process_callback = Timer.TIMER_PROCESS_PHYSICS if value else Timer.TIMER_PROCESS_IDLE

# --- The countdown ---
## Seconds left on the timer. Reads the clock while it runs; writing it while it runs changes the time left.
var remaining: float = 0.0:
	get:
		if _running and _clock != null and not _clock.is_stopped():
			return _clock.time_left
		return _left
	set(value):
		_left = value
		if _running:
			_arm(value)
## True while the timer is counting down. Writing true starts it from `remaining`; writing false stops it and keeps what was left.
var running: bool = false:
	get:
		return _running
	set(value):
		if value == _running:
			return
		if value:
			_running = true
			_arm(_left)
		else:
			_left = remaining
			_running = false
			if _clock != null:
				_clock.stop()

## The Timer node that counts, made the first time it is needed and kept as a hidden child.
var _clock: Timer = null
## The seconds left while the clock is not counting (stopped, or started while out of the tree).
var _left: float = 0.0
## Backs `running`: true while the countdown is counting.
var _running: bool = false
## Goes up on every (re)start, so On Timer's own handlers can be told apart from the end of a lap.
var _starts: int = 0

func _ready() -> void:
	# Nothing to set up. It is here so that a script which extends this one can call super().
	pass

# @ace_action
# @ace_name("Start Timer")
# @ace_description("Starts (or restarts) the countdown with the given duration.")
# @ace_codegen_template("$TimerBehavior.start_timer({seconds})")
func start_timer(seconds: float) -> void:
	duration = seconds
	remaining = seconds
	running = true

# @ace_action
# @ace_name("Stop Timer")
# @ace_description("Stops the countdown without firing On Timer.")
# @ace_codegen_template("$TimerBehavior.stop_timer()")
func stop_timer() -> void:
	running = false

# @ace_hidden
func _arm(seconds: float) -> void:
	_starts += 1
	_left = seconds
	if _clock == null:
		_clock = Timer.new()
		_clock.one_shot = true
		_clock.ignore_time_scale = ignore_time_scale
		_clock.process_callback = Timer.TIMER_PROCESS_PHYSICS if run_on_physics else Timer.TIMER_PROCESS_IDLE
		_clock.timeout.connect(_on_clock_timeout)
		add_child(_clock, false, Node.INTERNAL_MODE_FRONT)
	# A Timer waits at least a millisecond, so zero or less ends on the next frame, as it always did.
	_clock.wait_time = maxf(seconds, 0.001)
	if _clock.is_inside_tree():
		_clock.start()
	else:
		# Out of the tree a Timer cannot start, so it starts by itself when it comes in. Autostart is read
		# only when a node gets ready, which happens once unless it is asked for again.
		_clock.stop()
		_clock.autostart = true
		_clock.request_ready()

# @ace_hidden
func _on_clock_timeout() -> void:
	if not _running:
		return
	_left = 0.0
	var starts_before: int = _starts
	timer_finished.emit()
	# A handler that started or stopped the timer has already said what happens next.
	if starts_before != _starts or not _running:
		return
	if repeating:
		_arm(duration)
	else:
		_running = false

# @ace_hidden
func save_state() -> Dictionary:
	# Save-state seam: the Save System walks any node in its persist group (or targeted
	# by Save/Load Node State) and duck-types these two methods. Plain data only.
	return {
		"remaining": remaining,
		"running": running,
		"duration": duration,
		"repeating": repeating
	}

# @ace_hidden
func load_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	remaining = float(state.get("remaining", 0.0))
	running = bool(state.get("running", false))
	duration = float(state.get("duration", 1.0))
	repeating = bool(state.get("repeating", false))
	# A loaded save can restore a timer that was mid-countdown: the running write starts the clock
	# again from the time that came back, and a timer outside the tree begins when it enters.

# Timer behavior (event-sheet-style): Start Timer / Stop Timer from any sheet; the On Timer trigger fires when it elapses (repeats when 'repeating'). The counting is done by a Timer node the behavior keeps as its own hidden child.

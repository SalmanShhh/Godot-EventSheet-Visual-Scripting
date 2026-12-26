@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceTiming
extends Resource
## When and how often one juice card plays: how long it waits, how many times it is felt, the gap between those times, which clock it counts and how often the dice let it through.

## Which clock the card counts its seconds on.
enum JuiceTimeSource {
	## The game's own time: it slows with a Slow Motion card and stops when the game is paused.
	GAME,
	## Real time: a hitstop or a pause does not slow it.
	REAL,
}

## The words a saved list keeps for each clock.
const CLOCK_WORDS: PackedStringArray = ["game", "real"]
## The keys a card's timing is written under in a list kept as plain steps.
const KEYS: PackedStringArray = ["delay", "repeat", "interval", "clock", "chance", "min_strength", "max_strength"]

## How long the card waits, once the list reaches it, before it is felt.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var delay: float = 0.0:
	set(value):
		delay = value
		emit_changed()
## How many times the card is felt each time the list reaches it.
@export_range(1, 100, 1, "or_greater") var repeat: int = 1:
	set(value):
		repeat = value
		emit_changed()
## The gap between one time the card is felt and the next, when it is felt more than once.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var interval: float = 0.0:
	set(value):
		interval = value
		emit_changed()
## Which clock the delay and the gap count on.
@export var clock: JuiceTimeSource = JuiceTimeSource.GAME:
	set(value):
		clock = value
		emit_changed()
## How often the card is felt at all: 100 is every time, 50 is every other time on average.
@export_range(0.0, 100.0, 0.1, "suffix:%") var chance: float = 100.0:
	set(value):
		chance = value
		emit_changed()
## The card is felt only when the play's strength is at least this. 0 means no lower limit.
@export var min_strength: float = 0.0:
	set(value):
		min_strength = value
		emit_changed()
## The card is felt only when the play's strength is at most this. 0 means no upper limit.
@export var max_strength: float = 0.0:
	set(value):
		max_strength = value
		emit_changed()
## The timing a step holds, or null when it holds none that differs from the plain one.
static func from_step(step: Dictionary) -> JuiceTiming:
	var made: JuiceTiming = JuiceTiming.new()
	made.delay = float(step.get("delay", 0.0))
	made.repeat = int(step.get("repeat", 1))
	made.interval = float(step.get("interval", 0.0))
	made.clock = JuiceTimeSource.REAL if str(step.get("clock", "")) == "real" else JuiceTimeSource.GAME
	made.chance = float(step.get("chance", 100.0))
	made.min_strength = float(step.get("min_strength", 0.0))
	made.max_strength = float(step.get("max_strength", 0.0))
	var plain: Dictionary = {}
	made.write_into(plain)
	return made if not plain.is_empty() else null

## Writes the timing into a step, only the words that differ from what a step with none of them does.
func write_into(step: Dictionary) -> void:
	if delay > 0.0:
		step["delay"] = delay
	if repeat > 1:
		step["repeat"] = repeat
	if interval > 0.0:
		step["interval"] = interval
	if clock == JuiceTimeSource.REAL:
		step["clock"] = CLOCK_WORDS[clock]
	if chance < 100.0:
		step["chance"] = chance
	if min_strength > 0.0:
		step["min_strength"] = min_strength
	if max_strength > 0.0:
		step["max_strength"] = max_strength

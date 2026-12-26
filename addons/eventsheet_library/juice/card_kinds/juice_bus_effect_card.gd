@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceBusEffectCard
extends JuiceCard
## Holds an effect of an audio bus for a time and puts it back: a low-pass that muffles the world when you are hurt. An effect the bus lacks is added at its end for the card and taken off again when the card is done, so the bus is left as it was. Never shown in the editor.

## The choices of how.
enum JuiceBusEffectHow { MUFFLE, DIVE, WASH, SWITCH_AN_EFFECT_ON, THIN, CRUNCH, ECHO, PAN_SWEEP, WOBBLE, PITCH }
const _HOW_WORDS: PackedStringArray = ["muffle", "dive", "wash", "switch", "thin", "crunch", "echo", "pan_sweep", "wobble", "pitch"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["bus", "how", "to", "delay_ms", "slot", "seconds", "back_seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"bus": "Master", "how": "muffle", "to": 400.0, "delay_ms": 250.0, "slot": 0, "seconds": 0.0, "back_seconds": 0.2}

## The audio bus that changes.
@export var bus: String = "Master":
	set(value):
		bus = value
		emit_changed()
## What happens to the bus: one setting of one audio effect moves, or one of its effects is switched on.
@export var how: JuiceBusEffectHow = JuiceBusEffectHow.MUFFLE:
	set(value):
		how = value
		emit_changed()
## The value it moves to.
@export var to: float = 400.0:
	set(value):
		to = value
		emit_changed()
## The time between echoes.
@export_custom(PROPERTY_HINT_NONE, "suffix:ms") var delay_ms: float = 250.0:
	set(value):
		delay_ms = value
		emit_changed()
## Which effect on the bus, counting from 0.
@export var slot: int = 0:
	set(value):
		slot = value
		emit_changed()
## How long the change is held.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.5:
	set(value):
		seconds = value
		emit_changed()
## How long it takes to go back.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var back_seconds: float = 0.2:
	set(value):
		back_seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceBusEffectCard:
	var card: JuiceBusEffectCard = JuiceBusEffectCard.new()
	card.bus = str(step.get("bus", "Master"))
	card.how = maxi(_HOW_WORDS.find(str(step.get("how", "muffle"))), 0) as JuiceBusEffectHow
	card.to = float(step.get("to", 400.0))
	card.delay_ms = float(step.get("delay_ms", 250.0))
	card.slot = int(step.get("slot", 0))
	card.seconds = float(step.get("seconds", 0.0))
	card.back_seconds = float(step.get("back_seconds", 0.2))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "bus_effect"}
	step["bus"] = bus
	step["how"] = _HOW_WORDS[how]
	step["to"] = to
	step["delay_ms"] = delay_ms
	step["slot"] = slot
	step["seconds"] = seconds
	step["back_seconds"] = back_seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceLoopBackCard
extends JuiceCard
## Moves the head back to the last Hold or Loop Start above, a number of times, pausing each time it lands.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["seconds", "to_hold", "to_loop_start", "loops"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"seconds": 0.0, "to_hold": true, "to_loop_start": true, "loops": 1}

## How long the head waits each time it lands back.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.25:
	set(value):
		seconds = value
		emit_changed()
## On: the head may land on the last Hold above.
@export var to_hold: bool = true:
	set(value):
		to_hold = value
		emit_changed()
## On: the head may land on the last Loop Start above.
@export var to_loop_start: bool = true:
	set(value):
		to_loop_start = value
		emit_changed()
## How many times the head goes back before the list moves on.
@export var loops: int = 2:
	set(value):
		loops = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceLoopBackCard:
	var card: JuiceLoopBackCard = JuiceLoopBackCard.new()
	card.seconds = float(step.get("seconds", 0.0))
	card.to_hold = bool(step.get("to_hold", true))
	card.to_loop_start = bool(step.get("to_loop_start", true))
	card.loops = int(step.get("loops", 1))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "loop_back"}
	step["seconds"] = seconds
	step["to_hold"] = to_hold
	step["to_loop_start"] = to_loop_start
	step["loops"] = loops
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

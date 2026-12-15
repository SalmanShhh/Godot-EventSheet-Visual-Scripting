@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuicePunchPositionCard
extends JuiceCard
## Kicks the position of the object this player is under and springs it back, through the Juice node beside it.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["x", "y", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"x": 0.0, "y": -10.0, "seconds": 0.0}

## How far the object is knocked sideways, in pixels.
@export_custom(PROPERTY_HINT_NONE, "suffix:px") var x: float = 0.0:
	set(value):
		x = value
		emit_changed()
## How far the object is knocked down, in pixels. Negative is up.
@export_custom(PROPERTY_HINT_NONE, "suffix:px") var y: float = -10.0:
	set(value):
		y = value
		emit_changed()
## How long it takes to settle back.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.2:
	set(value):
		seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuicePunchPositionCard:
	var card: JuicePunchPositionCard = JuicePunchPositionCard.new()
	card.x = float(step.get("x", 0.0))
	card.y = float(step.get("y", -10.0))
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "punch_position"}
	step["x"] = x
	step["y"] = y
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

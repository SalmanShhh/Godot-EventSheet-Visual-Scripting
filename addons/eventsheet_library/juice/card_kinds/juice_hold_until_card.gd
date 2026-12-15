@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceHoldUntilCard
extends JuiceCard
## Waits for the slowest card above to finish, or for the one card you pick, then this long. What is under a hold is what happens AFTER the hit rather than during it.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["waits_for", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"waits_for": "", "seconds": 0.0}

## The card above to wait for. Left empty, it waits for the slowest card above.
@export var waits_for: String = "":
	set(value):
		waits_for = value
		emit_changed()
## How long to wait after the cards above have finished.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.0:
	set(value):
		seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceHoldUntilCard:
	var card: JuiceHoldUntilCard = JuiceHoldUntilCard.new()
	card.waits_for = str(step.get("waits_for", ""))
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "hold_until"}
	step["waits_for"] = waits_for
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

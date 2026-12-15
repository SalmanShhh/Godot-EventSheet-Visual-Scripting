@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceFadeBusCard
extends JuiceCard
## Moves a bus volume to a value over a time: duck the music under a big hit. Restore puts the volume back.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["effect", "amount", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"effect": "", "amount": 1.0, "seconds": 0.0}

## The audio bus to fade.
@export var effect: String = "Master":
	set(value):
		effect = value
		emit_changed()
## The volume the bus fades to, in decibels. 0 is full, negative is quieter.
@export_custom(PROPERTY_HINT_NONE, "suffix:dB") var amount: float = -12.0:
	set(value):
		amount = value
		emit_changed()
## How long the fade takes.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.3:
	set(value):
		seconds = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceFadeBusCard:
	var card: JuiceFadeBusCard = JuiceFadeBusCard.new()
	card.effect = str(step.get("effect", ""))
	card.amount = float(step.get("amount", 1.0))
	card.seconds = float(step.get("seconds", 0.0))
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "fade_bus"}
	step["effect"] = effect
	step["amount"] = amount
	step["seconds"] = seconds
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

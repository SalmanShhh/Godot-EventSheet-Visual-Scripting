@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuicePunchCard
extends JuiceCard
## Kicks the host's scale up (or down, negative) and springs it back elastically - button pops, pickups, flinches, beat pulses. Composes with Flash + Hitstop for melee hits. Emits On Punch Finished.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["amount", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"amount": 1.0, "seconds": 0.0}

## How much of it: a shake's amplitude, a flash's distance towards the colour, a zoom's percentage, for a hitstop the time scale it freezes to (0 is a full stop, 1 changes nothing), and for a slowmo the time scale it slows to.
@export var amount: float = 1.0:
	set(value):
		amount = value
		emit_changed()
## How long it lasts. 0 lets the step use its own natural length.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.0:
	set(value):
		seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuicePunchCard:
	var card: JuicePunchCard = JuicePunchCard.new()
	card.amount = float(step.get("amount", 1.0))
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "punch"}
	step["amount"] = amount
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

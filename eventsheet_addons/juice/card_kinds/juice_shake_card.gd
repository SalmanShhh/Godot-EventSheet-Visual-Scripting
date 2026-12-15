@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceShakeCard
extends JuiceCard
## Adds screenshake to the active camera (0 = none, 1 = max). Stacks and decays automatically - fire it on every hit.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["amount", "seconds", "fade_in", "fade_out", "curve"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"amount": 1.0, "seconds": 0.0, "fade_in": false, "fade_out": false, "curve": ""}

## How much of it: a shake's amplitude, a flash's distance towards the colour, a zoom's percentage, for a hitstop the time scale it freezes to (0 is a full stop, 1 changes nothing), and for a slowmo the time scale it slows to.
@export var amount: float = 0.4:
	set(value):
		amount = value
		emit_changed()
## How long it lasts. 0 lets the step use its own natural length.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.6:
	set(value):
		seconds = value
		emit_changed()
## On: the shake rises from nothing to its amount over the seconds it lasts.
@export var fade_in: bool = false:
	set(value):
		fade_in = value
		emit_changed()
## On: the shake dies away to nothing by the end of its seconds.
@export var fade_out: bool = true:
	set(value):
		fade_out = value
		emit_changed()
## A Curve file that is the shape of the shake over its seconds, in place of the two fade ticks. Its height is the share of the amount.
@export var curve: Curve = null:
	set(value):
		curve = value
		emit_changed()
## Words an older list may hold on this card that it does not read (effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceShakeCard:
	var card: JuiceShakeCard = JuiceShakeCard.new()
	card.amount = float(step.get("amount", 1.0))
	card.seconds = float(step.get("seconds", 0.0))
	card.fade_in = bool(step.get("fade_in", false))
	card.fade_out = bool(step.get("fade_out", false))
	card.curve = (step.get("curve") as Curve) if step.get("curve") is Curve else (load(str(step.get("curve", ""))) as Curve if ResourceLoader.exists(str(step.get("curve", ""))) else null)
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "shake"}
	step["amount"] = amount
	step["seconds"] = seconds
	if fade_in != false or fade_out != false or curve != null or seconds > 0.0:
		step["fade_in"] = fade_in
		step["fade_out"] = fade_out
		if curve != null:
			if not curve.resource_path.is_empty() and not curve.resource_path.contains("::"):
				step["curve"] = curve.resource_path
			else:
				step["curve"] = curve
		else:
			step["curve"] = ""
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

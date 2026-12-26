@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceLightCard
extends JuiceCard
## Flares a light to a brightness and a colour and lets it go back by itself: a muzzle flash. It works on the 2D and 3D lights, and a light that was off is switched on for the flare.

## The choices of ease.
enum JuiceLightEase { EASE_OUT, EASE_IN, EASE_IN_AND_OUT, LINEAR }
const _EASE_WORDS: PackedStringArray = ["out", "in", "in_out", "linear"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "energy_from", "energy_to", "colour_from", "colour_to", "seconds", "back", "back_seconds", "ease"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "energy_to": 3.0, "colour_to": Color(1.0, 0.6, 0.2, 1.0), "seconds": 0.0, "back": true, "back_seconds": 0.2, "ease": "out"}

## The light that flares. Left empty, the object this player is under.
@export_node_path("Light2D", "Light3D") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## How bright it starts. Left empty, it starts from where it is.
@export var energy_from: Variant = null:
	set(value):
		energy_from = value
		emit_changed()
## How bright the flare gets.
@export var energy_to: float = 3.0:
	set(value):
		energy_to = value
		emit_changed()
## The colour it starts. Left empty, it starts from where it is.
@export var colour_from: Variant = null:
	set(value):
		colour_from = value
		emit_changed()
## The colour the flare turns to.
@export var colour_to: Color = Color(1.0, 0.6, 0.2, 1.0):
	set(value):
		colour_to = value
		emit_changed()
## How long the flare takes to arrive.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.08:
	set(value):
		seconds = value
		emit_changed()
## On: the light fades back to how it was.
@export var back: bool = true:
	set(value):
		back = value
		emit_changed()
## How long it takes to fade back.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var back_seconds: float = 0.2:
	set(value):
		back_seconds = value
		emit_changed()
## The shape of the flare.
@export var easing: JuiceLightEase = JuiceLightEase.EASE_OUT:
	set(value):
		easing = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceLightCard:
	var card: JuiceLightCard = JuiceLightCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.energy_from = step.get("energy_from")
	card.energy_to = float(step.get("energy_to", 3.0))
	card.colour_from = step.get("colour_from")
	card.colour_to = (step.get("colour_to", Color(1.0, 0.6, 0.2, 1.0)) as Color) if step.get("colour_to", Color(1.0, 0.6, 0.2, 1.0)) is Color else Color(str(step.get("colour_to", Color(1.0, 0.6, 0.2, 1.0))))
	card.seconds = float(step.get("seconds", 0.0))
	card.back = bool(step.get("back", true))
	card.back_seconds = float(step.get("back_seconds", 0.2))
	card.easing = maxi(_EASE_WORDS.find(str(step.get("ease", "out"))), 0) as JuiceLightEase
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "light"}
	step["node"] = node
	if energy_from != null:
		step["energy_from"] = energy_from
	step["energy_to"] = energy_to
	if colour_from != null:
		step["colour_from"] = colour_from
	step["colour_to"] = colour_to
	step["seconds"] = seconds
	step["back"] = back
	step["back_seconds"] = back_seconds
	step["ease"] = _EASE_WORDS[easing]
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

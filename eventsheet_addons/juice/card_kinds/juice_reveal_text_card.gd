@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceRevealTextCard
extends JuiceCard
## The letters of a label appear one after another at a speed. The card's length is the label's text divided by the speed.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "speed"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "speed": 0.0}

## The label whose letters appear one by one.
@export_node_path("Label", "RichTextLabel") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## How many letters appear each second. 0 spreads them over the card's own seconds.
@export_custom(PROPERTY_HINT_NONE, "suffix:letters/s") var speed: float = 40.0:
	set(value):
		speed = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect, seconds), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceRevealTextCard:
	var card: JuiceRevealTextCard = JuiceRevealTextCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.speed = float(step.get("speed", 0.0))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	if step.has("seconds"):
		card.unread["seconds"] = step["seconds"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "reveal_text"}
	step["node"] = node
	step["speed"] = speed
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

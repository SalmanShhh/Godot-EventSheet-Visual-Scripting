@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceFadeCard
extends JuiceCard
## Fades a node in or out through its modulate.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "amount", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "amount": 0.0, "seconds": 0.0}

## The node to fade. Left empty, the object this player is under.
@export_node_path("CanvasItem") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## How see-through it ends, from 0 (gone) to 1 (as it is).
@export var amount: float = 0.0:
	set(value):
		amount = value
		emit_changed()
## How long the fade takes.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.3:
	set(value):
		seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceFadeCard:
	var card: JuiceFadeCard = JuiceFadeCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.amount = float(step.get("amount", 0.0))
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "fade"}
	step["node"] = node
	step["amount"] = amount
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

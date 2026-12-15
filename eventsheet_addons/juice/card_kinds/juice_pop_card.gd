@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuicePopCard
extends JuiceCard
## Scales a node up from its middle and lets it settle back. The pivot is set for you.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "amount", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "amount": 1.3, "seconds": 0.0}

## The node to pop. Left empty, the object this player is under.
@export_node_path("CanvasItem", "Node3D") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## The size it grows to, as a share of its own. 1.3 is a third bigger.
@export var amount: float = 1.3:
	set(value):
		amount = value
		emit_changed()
## How long it takes.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.15:
	set(value):
		seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuicePopCard:
	var card: JuicePopCard = JuicePopCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.amount = float(step.get("amount", 1.3))
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "pop"}
	step["node"] = node
	step["amount"] = amount
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

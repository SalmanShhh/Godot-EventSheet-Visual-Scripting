@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceCallMethodCard
extends JuiceCard
## Tells a node to act: calls a function of its script with the values below. For whatever no card covers: pop a score label, open a door, start your own effect.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "method", "args"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "method": "", "args": []}

## The node whose method is called.
@export_node_path("Node") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## The method to call.
@export var method: String = "":
	set(value):
		method = value
		emit_changed()
## The values handed to the method, in order.
@export var args: Array = []:
	set(value):
		args = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect, seconds), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceCallMethodCard:
	var card: JuiceCallMethodCard = JuiceCallMethodCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.method = str(step.get("method", ""))
	card.args = (step.get("args", []) as Array).duplicate() if step.get("args", []) is Array else []
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	if step.has("seconds"):
		card.unread["seconds"] = step["seconds"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "call_method"}
	step["node"] = node
	step["method"] = method
	step["args"] = args.duplicate()
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

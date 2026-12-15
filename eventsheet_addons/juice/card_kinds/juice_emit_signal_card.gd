@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceEmitSignalCard
extends JuiceCard
## Fires a signal when the list reaches this card. Left on this player it says one word out of the player's On Juice Signal trigger; pick a node and a signal its script declares to fire that instead.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "effect", "signal", "args"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "effect": "", "signal": "", "args": []}

## The node whose signal is fired. Left empty, this player.
@export_node_path("Node") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## The word sent out through On Juice Signal when no node signal is picked.
@export var effect: String = "":
	set(value):
		effect = value
		emit_changed()
## The signal of the node to fire.
@export var signal_name: String = "":
	set(value):
		signal_name = value
		emit_changed()
## The values handed to the signal, in order.
@export var args: Array = []:
	set(value):
		args = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, seconds), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceEmitSignalCard:
	var card: JuiceEmitSignalCard = JuiceEmitSignalCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.effect = str(step.get("effect", ""))
	card.signal_name = str(step.get("signal", ""))
	card.args = (step.get("args", []) as Array).duplicate() if step.get("args", []) is Array else []
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("seconds"):
		card.unread["seconds"] = step["seconds"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "emit_signal"}
	step["node"] = node
	step["effect"] = effect
	step["signal"] = signal_name
	step["args"] = args.duplicate()
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

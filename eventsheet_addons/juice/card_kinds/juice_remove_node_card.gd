@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceRemoveNodeCard
extends JuiceCard
## Removes a node: handed back to its pool when it came from one, freed when it did not. After this list ends is ticked to begin with, so the sound and the particles of a death are not cut off.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "after_list"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "after_list": true}

## The node to remove. Left empty, the object this player is under.
@export_node_path("Node") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## On: the node goes when the whole list has finished. Off: at once.
@export var after_list: bool = true:
	set(value):
		after_list = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect, seconds), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceRemoveNodeCard:
	var card: JuiceRemoveNodeCard = JuiceRemoveNodeCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.after_list = bool(step.get("after_list", true))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	if step.has("seconds"):
		card.unread["seconds"] = step["seconds"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "remove_node"}
	step["node"] = node
	step["after_list"] = after_list
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

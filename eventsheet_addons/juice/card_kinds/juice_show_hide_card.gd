@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceShowHideCard
extends JuiceCard
## Shows a node, hides it, or shows it for a time and hides it again: a hit spark, a muzzle flash, a warning icon. A card that picks no node acts on the object this player is under.

## The choices of do.
enum JuiceShowHideDo { SHOW, HIDE, SHOW_FOR_A_TIME }
const _DO_WORDS: PackedStringArray = ["show", "hide", "flash"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "do", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "do": "flash", "seconds": 0.0}

## The node to show or hide. Left empty, the object this player is under.
@export_node_path("CanvasItem", "Node3D") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## Show it, hide it, or show it for a time and then hide it again.
@export var do: JuiceShowHideDo = JuiceShowHideDo.SHOW_FOR_A_TIME:
	set(value):
		do = value
		emit_changed()
## How long it stays shown.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.2:
	set(value):
		seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceShowHideCard:
	var card: JuiceShowHideCard = JuiceShowHideCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.do = maxi(_DO_WORDS.find(str(step.get("do", "flash"))), 0) as JuiceShowHideDo
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "show_hide"}
	step["node"] = node
	step["do"] = _DO_WORDS[do]
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

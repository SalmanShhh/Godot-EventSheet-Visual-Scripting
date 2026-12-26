@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceAnimationParameterCard
extends JuiceCard
## Moves one parameter of an AnimationTree to a value and brings it back: a blend amount, a speed, a condition. It lists only the parameters the tree really has and lets you set. The play buttons move it in the editor, and an active tree moves the scene with it.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "parameter", "to", "seconds", "back", "back_seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "parameter": "", "seconds": 0.0, "back": true, "back_seconds": 0.2}

## The animation tree to change.
@export_node_path("AnimationTree") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## The parameter to change.
@export var parameter: String = "":
	set(value):
		parameter = value
		emit_changed()
## The value it moves to.
@export var to: Variant = null:
	set(value):
		to = value
		emit_changed()
## How long the change takes.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.2:
	set(value):
		seconds = value
		emit_changed()
## On: the parameter goes back to where it was.
@export var back: bool = true:
	set(value):
		back = value
		emit_changed()
## How long it takes to go back.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var back_seconds: float = 0.2:
	set(value):
		back_seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceAnimationParameterCard:
	var card: JuiceAnimationParameterCard = JuiceAnimationParameterCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.parameter = str(step.get("parameter", ""))
	card.to = step.get("to")
	card.seconds = float(step.get("seconds", 0.0))
	card.back = bool(step.get("back", true))
	card.back_seconds = float(step.get("back_seconds", 0.2))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "animation_parameter"}
	step["node"] = node
	step["parameter"] = parameter
	if to != null:
		step["to"] = to
	step["seconds"] = seconds
	step["back"] = back
	step["back_seconds"] = back_seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

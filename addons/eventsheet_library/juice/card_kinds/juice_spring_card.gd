@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceSpringCard
extends JuiceCard
## Kicks a value of a 2D node and lets its Spring node bounce it back to rest: a button that squashes when pressed, a sign that swings. It needs a Spring node under the node. The kick is in the value's own units, a second each: for a scale 3 stretches it a fifth of the way. The play buttons swing it in the editor as the Spring node would.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "property", "kick", "damping", "frequency"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "property": "scale"}

## The node that springs. Left empty, the object this player is under.
@export_node_path("Node2D") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## The property that is kicked and swings back, such as scale.
@export var property: String = "scale":
	set(value):
		property = value
		emit_changed()
## How far the property is kicked.
@export var kick: Variant = null:
	set(value):
		kick = value
		emit_changed()
## How quickly the swinging dies away. Higher settles sooner.
@export var damping: Variant = null:
	set(value):
		damping = value
		emit_changed()
## How many swings each second.
@export var frequency: Variant = null:
	set(value):
		frequency = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect, seconds), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceSpringCard:
	var card: JuiceSpringCard = JuiceSpringCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.property = str(step.get("property", "scale"))
	card.kick = step.get("kick")
	card.damping = step.get("damping")
	card.frequency = step.get("frequency")
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	if step.has("seconds"):
		card.unread["seconds"] = step["seconds"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "spring"}
	step["node"] = node
	step["property"] = property
	if kick != null:
		step["kick"] = kick
	if damping != null:
		step["damping"] = damping
	if frequency != null:
		step["frequency"] = frequency
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

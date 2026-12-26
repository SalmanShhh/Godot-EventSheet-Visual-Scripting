@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceCollisionLayerForCard
extends JuiceCard
## Takes a body or an area off a collision layer, or stops it seeing one, for a time: a ghost that walks through walls, a platform you drop through. It is changed at the safe moment, so it is fine to play from a collision.

## The choices of part.
enum JuiceCollisionLayerForPart { WHAT_IT_SEES_MASK, WHAT_IT_IS_ON_LAYER }
const _PART_WORDS: PackedStringArray = ["mask", "layer"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "part", "layer", "on", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "part": "mask", "layer": 1, "on": false, "seconds": 0.0}

## The body whose layers change.
@export_node_path("CollisionObject2D", "CollisionObject3D") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## Change what it sees (its mask) or what it is on (its layer).
@export var part: JuiceCollisionLayerForPart = JuiceCollisionLayerForPart.WHAT_IT_SEES_MASK:
	set(value):
		part = value
		emit_changed()
## Which layer number changes, from 1 to 32.
@export_range(1, 32, 1) var layer: int = 1:
	set(value):
		layer = value
		emit_changed()
## On: the layer is switched on. Off: it is switched off.
@export var on: bool = false:
	set(value):
		on = value
		emit_changed()
## How long the layer stays changed.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.5:
	set(value):
		seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceCollisionLayerForCard:
	var card: JuiceCollisionLayerForCard = JuiceCollisionLayerForCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.part = maxi(_PART_WORDS.find(str(step.get("part", "mask"))), 0) as JuiceCollisionLayerForPart
	card.layer = int(step.get("layer", 1))
	card.on = bool(step.get("on", false))
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "collision_layer_for"}
	step["node"] = node
	step["part"] = _PART_WORDS[part]
	step["layer"] = layer
	step["on"] = on
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

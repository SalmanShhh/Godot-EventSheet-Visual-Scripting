@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuicePushCard
extends JuiceCard
## Gives a body a shove when the list reaches this card. A RigidBody takes it as an impulse; a CharacterBody has it added to its velocity once and carries on moving itself, so a script that sets its velocity every frame will overwrite it.

## The choices of direction.
enum JuicePushDirection { AWAY_FROM_A_NODE, THE_WAY_IT_IS_MOVING, A_FIXED_DIRECTION }
const _DIRECTION_WORDS: PackedStringArray = ["away", "along", "fixed"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["body", "direction", "from", "x", "y", "z", "speed", "scaled"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"body": "", "direction": "away", "from": "", "x": 0.0, "y": -1.0, "z": 0.0, "speed": 300.0, "scaled": true}

## The body to push. Left empty, the object this player is under.
@export_node_path("RigidBody2D", "RigidBody3D", "CharacterBody2D", "CharacterBody3D") var body: NodePath = NodePath():
	set(value):
		body = value
		emit_changed()
## Away from a node, the way it is already moving, or a fixed direction.
@export var direction: JuicePushDirection = JuicePushDirection.AWAY_FROM_A_NODE:
	set(value):
		direction = value
		emit_changed()
## The node the body is pushed away from.
@export_node_path("Node2D", "Node3D") var from: NodePath = NodePath():
	set(value):
		from = value
		emit_changed()
## The fixed direction, sideways.
@export var x: float = 0.0:
	set(value):
		x = value
		emit_changed()
## The fixed direction, up and down. Negative is up.
@export var y: float = -1.0:
	set(value):
		y = value
		emit_changed()
## The fixed direction, in depth.
@export var z: float = 0.0:
	set(value):
		z = value
		emit_changed()
## How hard the push is.
@export_custom(PROPERTY_HINT_NONE, "suffix:px/s") var speed: float = 300.0:
	set(value):
		speed = value
		emit_changed()
## On: a softer play of the list pushes less.
@export var scaled: bool = true:
	set(value):
		scaled = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect, seconds), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuicePushCard:
	var card: JuicePushCard = JuicePushCard.new()
	card.body = NodePath(str(step.get("body", "")))
	card.direction = maxi(_DIRECTION_WORDS.find(str(step.get("direction", "away"))), 0) as JuicePushDirection
	card.from = NodePath(str(step.get("from", "")))
	card.x = float(step.get("x", 0.0))
	card.y = float(step.get("y", -1.0))
	card.z = float(step.get("z", 0.0))
	card.speed = float(step.get("speed", 300.0))
	card.scaled = bool(step.get("scaled", true))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	if step.has("seconds"):
		card.unread["seconds"] = step["seconds"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "push"}
	step["body"] = body
	step["direction"] = _DIRECTION_WORDS[direction]
	step["from"] = from
	step["x"] = x
	step["y"] = y
	step["z"] = z
	step["speed"] = speed
	step["scaled"] = scaled
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceGravityForATimeCard
extends JuiceCard
## Changes the gravity scale of a RigidBody for a time, then puts it back: a floaty moment at the top of a hit.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["body", "amount", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"body": "", "amount": 0.2, "seconds": 0.0}

## The body whose gravity changes. Left empty, the object this player is under.
@export_node_path("RigidBody2D", "RigidBody3D") var body: NodePath = NodePath():
	set(value):
		body = value
		emit_changed()
## How much gravity the body feels. 1 is normal, 0 floats.
@export var amount: float = 0.2:
	set(value):
		amount = value
		emit_changed()
## How long the change lasts.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.5:
	set(value):
		seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceGravityForATimeCard:
	var card: JuiceGravityForATimeCard = JuiceGravityForATimeCard.new()
	card.body = NodePath(str(step.get("body", "")))
	card.amount = float(step.get("amount", 0.2))
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "gravity_for_a_time"}
	step["body"] = body
	step["amount"] = amount
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

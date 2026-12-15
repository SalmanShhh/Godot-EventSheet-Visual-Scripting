@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceForceForATimeCard
extends JuiceCard
## A steady force on a RigidBody for a time: wind, a tractor beam, a rocket kick. It is taken away again when the time is up or on Restore.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["body", "x", "y", "z", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"body": "", "x": 0.0, "y": -400.0, "z": 0.0, "seconds": 0.0}

## The body to push. Left empty, the object this player is under.
@export_node_path("RigidBody2D", "RigidBody3D") var body: NodePath = NodePath():
	set(value):
		body = value
		emit_changed()
## The force, sideways.
@export var x: float = 0.0:
	set(value):
		x = value
		emit_changed()
## The force, up and down. Negative is up.
@export var y: float = -400.0:
	set(value):
		y = value
		emit_changed()
## The force, in depth.
@export var z: float = 0.0:
	set(value):
		z = value
		emit_changed()
## How long the force is held.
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
static func from_step(step: Dictionary) -> JuiceForceForATimeCard:
	var card: JuiceForceForATimeCard = JuiceForceForATimeCard.new()
	card.body = NodePath(str(step.get("body", "")))
	card.x = float(step.get("x", 0.0))
	card.y = float(step.get("y", -400.0))
	card.z = float(step.get("z", 0.0))
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "force_for_a_time"}
	step["body"] = body
	step["x"] = x
	step["y"] = y
	step["z"] = z
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

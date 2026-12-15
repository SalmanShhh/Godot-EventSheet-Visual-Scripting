@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuicePositionShakeCard
extends JuiceCard
## Shakes ONLY the position of a node - never the camera, its angle or its size - for a time, and puts it back exactly where it was, so a node that is moving meanwhile keeps its own motion. Jitter a crate, tremble a door, rattle a button. The amount is in pixels for a 2D node or a Control and in metres for a 3D node. For the camera, use Shake; in a 3D game put a Juice 3D node beside the Juice Player and Shake shakes the 3D camera.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "amount", "seconds", "fade_in", "fade_out", "curve", "weight_x", "weight_y", "weight_z", "jumps"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "amount": 8.0, "seconds": 0.0, "fade_in": false, "fade_out": true, "curve": "", "weight_x": 1.0, "weight_y": 1.0, "weight_z": 1.0, "jumps": 30.0}

## The node that shakes. Left empty, the object this player is under.
@export_node_path("Node2D", "Node3D", "Control") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## How far it moves either way, in pixels (metres in 3D).
@export var amount: float = 8.0:
	set(value):
		amount = value
		emit_changed()
## How long the shake lasts.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.4:
	set(value):
		seconds = value
		emit_changed()
## On: the shake rises from nothing to its amount over the seconds it lasts.
@export var fade_in: bool = false:
	set(value):
		fade_in = value
		emit_changed()
## On: the shake dies away to nothing by the end of its seconds.
@export var fade_out: bool = true:
	set(value):
		fade_out = value
		emit_changed()
## A Curve file that is the shape of the shake over its seconds, in place of the two fade ticks. Its height is the share of the amount.
@export var curve: Curve = null:
	set(value):
		curve = value
		emit_changed()
## How much of the amount goes sideways.
@export var weight_x: float = 1.0:
	set(value):
		weight_x = value
		emit_changed()
## How much of the amount goes up and down.
@export var weight_y: float = 1.0:
	set(value):
		weight_y = value
		emit_changed()
## How much of the amount goes in depth, for a 3D node.
@export var weight_z: float = 1.0:
	set(value):
		weight_z = value
		emit_changed()
## How many times a second it jumps to a new place.
@export var jumps: float = 30.0:
	set(value):
		jumps = value
		emit_changed()
## Words an older list may hold on this card that it does not read (effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuicePositionShakeCard:
	var card: JuicePositionShakeCard = JuicePositionShakeCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.amount = float(step.get("amount", 8.0))
	card.seconds = float(step.get("seconds", 0.0))
	card.fade_in = bool(step.get("fade_in", false))
	card.fade_out = bool(step.get("fade_out", true))
	card.curve = (step.get("curve") as Curve) if step.get("curve") is Curve else (load(str(step.get("curve", ""))) as Curve if ResourceLoader.exists(str(step.get("curve", ""))) else null)
	card.weight_x = float(step.get("weight_x", 1.0))
	card.weight_y = float(step.get("weight_y", 1.0))
	card.weight_z = float(step.get("weight_z", 1.0))
	card.jumps = float(step.get("jumps", 30.0))
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "position_shake"}
	step["node"] = node
	step["amount"] = amount
	step["seconds"] = seconds
	step["fade_in"] = fade_in
	step["fade_out"] = fade_out
	if curve != null:
		if not curve.resource_path.is_empty() and not curve.resource_path.contains("::"):
			step["curve"] = curve.resource_path
		else:
			step["curve"] = curve
	else:
		step["curve"] = ""
	step["weight_x"] = weight_x
	step["weight_y"] = weight_y
	step["weight_z"] = weight_z
	step["jumps"] = jumps
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

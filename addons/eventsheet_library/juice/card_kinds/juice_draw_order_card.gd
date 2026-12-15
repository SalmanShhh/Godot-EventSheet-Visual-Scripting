@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceDrawOrderCard
extends JuiceCard
## Brings a 2D node in front of the rest for a time, or sends it behind. 2D only: a 3D node is drawn by its distance from the camera.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "z_index", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "z_index": 10, "seconds": 0.0}

## The node that is drawn in front. Left empty, the object this player is under.
@export_node_path("CanvasItem") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## The draw order it takes. Higher is in front.
@export_range(-4096, 4096, 1) var z_index: int = 10:
	set(value):
		z_index = value
		emit_changed()
## How long it stays in front.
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
static func from_step(step: Dictionary) -> JuiceDrawOrderCard:
	var card: JuiceDrawOrderCard = JuiceDrawOrderCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.z_index = int(step.get("z_index", 10))
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "draw_order"}
	step["node"] = node
	step["z_index"] = z_index
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

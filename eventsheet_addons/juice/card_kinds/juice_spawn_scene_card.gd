@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceSpawnSceneCard
extends JuiceCard
## Adds a copy of a scene to the running game, at this object or at a node: a damage number, a decal, a dust puff. It takes the copy from the object pool when that scene has one.

## The choices of at.
enum JuiceSpawnSceneAt { THIS_OBJECT, A_NODE }
const _AT_WORDS: PackedStringArray = ["here", "node"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["scene", "at", "node"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"scene": "", "at": "here", "node": ""}

## The scene to add to the game.
@export var scene: PackedScene = null:
	set(value):
		scene = value
		emit_changed()
## Where the scene appears: at this object, or at a node you pick.
@export var at: JuiceSpawnSceneAt = JuiceSpawnSceneAt.THIS_OBJECT:
	set(value):
		at = value
		emit_changed()
## The node the scene appears at.
@export_node_path("Node") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect, seconds), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceSpawnSceneCard:
	var card: JuiceSpawnSceneCard = JuiceSpawnSceneCard.new()
	card.scene = (step.get("scene") as PackedScene) if step.get("scene") is PackedScene else (load(str(step.get("scene", ""))) as PackedScene if ResourceLoader.exists(str(step.get("scene", ""))) else null)
	card.at = maxi(_AT_WORDS.find(str(step.get("at", "here"))), 0) as JuiceSpawnSceneAt
	card.node = NodePath(str(step.get("node", "")))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	if step.has("seconds"):
		card.unread["seconds"] = step["seconds"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "spawn_scene"}
	if scene != null:
		if not scene.resource_path.is_empty() and not scene.resource_path.contains("::"):
			step["scene"] = scene.resource_path
		else:
			step["scene"] = scene
	else:
		step["scene"] = ""
	step["at"] = _AT_WORDS[at]
	step["node"] = node
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

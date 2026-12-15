@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceSpriteAnimationCard
extends JuiceCard
## Plays an animation of an animated sprite you pick, stretched to this card's length.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "animation", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "animation": "", "seconds": 0.0}

## The animated sprite to play.
@export_node_path("AnimatedSprite2D", "AnimatedSprite3D") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## The animation to play.
@export var animation: String = "":
	set(value):
		animation = value
		emit_changed()
## How long the animation is stretched to. 0 plays it at its own speed.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.4:
	set(value):
		seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceSpriteAnimationCard:
	var card: JuiceSpriteAnimationCard = JuiceSpriteAnimationCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.animation = str(step.get("animation", ""))
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "sprite_animation"}
	step["node"] = node
	step["animation"] = animation
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

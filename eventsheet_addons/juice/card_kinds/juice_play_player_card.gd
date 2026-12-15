@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuicePlayPlayerCard
extends JuiceCard
## Plays another Juice Player from inside this one, at a share of this play's strength - which is how a whole object's beat is built out of the beats of its parts.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["player", "effect", "amount"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"player": "", "effect": "", "amount": 1.0}

## The Juice Player to play along with this one.
@export_node_path("JuicePlayer") var other_player: NodePath = NodePath():
	set(value):
		other_player = value
		emit_changed()
## The name of a player to play, typed, when none is picked.
@export var effect: String = "":
	set(value):
		effect = value
		emit_changed()
## How strong the other player's play is, as a share of this one's.
@export var amount: float = 1.0:
	set(value):
		amount = value
		emit_changed()
## Words an older list may hold on this card that it does not read (seconds), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuicePlayPlayerCard:
	var card: JuicePlayPlayerCard = JuicePlayPlayerCard.new()
	card.other_player = NodePath(str(step.get("player", "")))
	card.effect = str(step.get("effect", ""))
	card.amount = float(step.get("amount", 1.0))
	if step.has("seconds"):
		card.unread["seconds"] = step["seconds"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "play_player"}
	step["player"] = other_player
	step["effect"] = effect
	step["amount"] = amount
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuicePausePlayerCard
extends JuiceCard
## Pauses, resumes or flips another Juice Player, or this one: a looping alarm that holds while a door is open. A paused list holds at the card it is on until it is resumed.

## The choices of mode.
enum JuicePausePlayerMode { PAUSE, RESUME, FLIP }
const _MODE_WORDS: PackedStringArray = ["pause", "resume", "toggle"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["player", "mode"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"player": "", "mode": "pause"}

## The Juice Player to pause or resume. Left empty, this player.
@export_node_path("JuicePlayer") var other_player: NodePath = NodePath():
	set(value):
		other_player = value
		emit_changed()
## Pause it, resume it, or flip whichever it is now.
@export var mode: JuicePausePlayerMode = JuicePausePlayerMode.PAUSE:
	set(value):
		mode = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect, seconds), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuicePausePlayerCard:
	var card: JuicePausePlayerCard = JuicePausePlayerCard.new()
	card.other_player = NodePath(str(step.get("player", "")))
	card.mode = maxi(_MODE_WORDS.find(str(step.get("mode", "pause"))), 0) as JuicePausePlayerMode
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	if step.has("seconds"):
		card.unread["seconds"] = step["seconds"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "pause_player"}
	step["player"] = other_player
	step["mode"] = _MODE_WORDS[mode]
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceSoundSpeedCard
extends JuiceCard
## Plays every sound of the game slower or faster for a time, music too, then gives back the speed the game had: the tape stop under a slow motion moment. To slow the effects and leave the music, use Bus Effect with Pitch on the effects bus. Never shown in the editor.

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["speed", "seconds", "back_seconds", "follow_time"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"speed": 0.5, "seconds": 0.0, "back_seconds": 0.3, "follow_time": false}

## How fast every sound of the game plays. 1 is unchanged, 0.5 half as fast and an octave lower.
@export var speed: float = 0.5:
	set(value):
		speed = value
		emit_changed()
## How long it holds that speed.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.5:
	set(value):
		seconds = value
		emit_changed()
## How long it takes to walk back to the speed the game had.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var back_seconds: float = 0.3:
	set(value):
		back_seconds = value
		emit_changed()
## On: the sound keeps to the game's time scale, so a Slowmo or a Hitstop is heard. Speed is not read.
@export var follow_time: bool = false:
	set(value):
		follow_time = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceSoundSpeedCard:
	var card: JuiceSoundSpeedCard = JuiceSoundSpeedCard.new()
	card.speed = float(step.get("speed", 0.5))
	card.seconds = float(step.get("seconds", 0.0))
	card.back_seconds = float(step.get("back_seconds", 0.3))
	card.follow_time = bool(step.get("follow_time", false))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "sound_speed"}
	step["speed"] = speed
	step["seconds"] = seconds
	step["back_seconds"] = back_seconds
	step["follow_time"] = follow_time
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

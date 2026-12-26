@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceChromaticShakeCard
extends JuiceCard
## Splits the red, green and blue of the screen apart along a direction for a moment, then lets them close again: the colour fringe of a hit, a dash or a landing. It plays through the Juice node beside the player, with the same no-flashing and reduced-effects choices as its Chromatic Shake row. The play buttons draw the split over the editor's view.

## The choices of mode.
enum JuiceChromaticShakeMode { CLOSES_STEADILY, HOLDS_THEN_SNAPS_SHUT }
const _MODE_WORDS: PackedStringArray = ["reducing", "constant"]

## The choices of direction.
enum JuiceChromaticShakeDirection { WANDERS, ALONG_AN_ANGLE }
const _DIRECTION_WORDS: PackedStringArray = ["wander", "angle"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["amount", "seconds", "mode", "direction", "angle"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"amount": 12.0, "seconds": 0.0, "mode": "reducing", "direction": "wander", "angle": 0.0}

## How far the colours split apart, in pixels.
@export_custom(PROPERTY_HINT_NONE, "suffix:px") var amount: float = 12.0:
	set(value):
		amount = value
		emit_changed()
## How long the shake lasts.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.3:
	set(value):
		seconds = value
		emit_changed()
## Close steadily, or hold and then snap shut.
@export var mode: JuiceChromaticShakeMode = JuiceChromaticShakeMode.CLOSES_STEADILY:
	set(value):
		mode = value
		emit_changed()
## Wander in every direction, or split along one angle.
@export var direction: JuiceChromaticShakeDirection = JuiceChromaticShakeDirection.WANDERS:
	set(value):
		direction = value
		emit_changed()
## The angle the colours split along, in degrees.
@export_custom(PROPERTY_HINT_NONE, "suffix:degrees") var angle: float = 0.0:
	set(value):
		angle = value
		emit_changed()
## Words an older list may hold on this card that it does not read (effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceChromaticShakeCard:
	var card: JuiceChromaticShakeCard = JuiceChromaticShakeCard.new()
	card.amount = float(step.get("amount", 12.0))
	card.seconds = float(step.get("seconds", 0.0))
	card.mode = maxi(_MODE_WORDS.find(str(step.get("mode", "reducing"))), 0) as JuiceChromaticShakeMode
	card.direction = maxi(_DIRECTION_WORDS.find(str(step.get("direction", "wander"))), 0) as JuiceChromaticShakeDirection
	card.angle = float(step.get("angle", 0.0))
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "chromatic_shake"}
	step["amount"] = amount
	step["seconds"] = seconds
	step["mode"] = _MODE_WORDS[mode]
	step["direction"] = _DIRECTION_WORDS[direction]
	step["angle"] = angle
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

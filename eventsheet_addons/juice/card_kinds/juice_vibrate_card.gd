@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceVibrateCard
extends JuiceCard
## Rumbles a controller, the weak motor and the strong one, and buzzes a phone, for a time. Does nothing on the web. Scaled by the strength of the play. For a pulse pattern, open the card's Timing foldout and set Repeat and Every: it buzzes that many times, one start every so many seconds. Stop ends the pattern and quiets the motors.

## The choices of controller.
enum JuiceVibrateController { EVERY_CONTROLLER, THE_ONE_USED_LAST, CONTROLLER_1, CONTROLLER_2, CONTROLLER_3, CONTROLLER_4 }
const _CONTROLLER_WORDS: PackedStringArray = ["all", "last", "0", "1", "2", "3"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["controller", "weak", "strong", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"controller": "all", "weak": 0.5, "strong": 0.5, "seconds": 0.0}

## Which controller buzzes: every one, the one used last, or one by number.
@export var controller: JuiceVibrateController = JuiceVibrateController.EVERY_CONTROLLER:
	set(value):
		controller = value
		emit_changed()
## How hard the weak motor turns, from 0 to 1.
@export var weak: float = 0.5:
	set(value):
		weak = value
		emit_changed()
## How hard the strong motor turns, from 0 to 1.
@export var strong: float = 0.5:
	set(value):
		strong = value
		emit_changed()
## How long the controller buzzes.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.2:
	set(value):
		seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceVibrateCard:
	var card: JuiceVibrateCard = JuiceVibrateCard.new()
	card.controller = maxi(_CONTROLLER_WORDS.find(str(step.get("controller", "all"))), 0) as JuiceVibrateController
	card.weak = float(step.get("weak", 0.5))
	card.strong = float(step.get("strong", 0.5))
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "vibrate"}
	step["controller"] = _CONTROLLER_WORDS[controller]
	step["weak"] = weak
	step["strong"] = strong
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

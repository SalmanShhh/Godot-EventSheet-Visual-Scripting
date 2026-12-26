@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuicePulseCard
extends JuiceCard
## Flashes one screen effect and lets it go: a vignette, a blur, a smear the way the camera moves, an invert and more. It plays through the Screen FX layer of the scene, so its effect-strength dial and its no-flashing choice hold it.

## The choices of from.
enum From { THIS_OBJECT, MIDDLE_OF_THE_SCREEN }
const _FROM_WORDS: PackedStringArray = ["here", "middle"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["effect", "amount", "angle", "longest", "from", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"effect": "", "amount": 1.0, "angle": 30.0, "longest": 24.0, "from": "here", "seconds": 0.0}

## Which screen effect to flash up. Each shows only the settings it takes.
@export var effect: String = "":
	set(value):
		effect = value
		emit_changed()
## How strong. Blur 0 to 6, directional blur in pixels, motion blur and invert 1 for full, radial blur about 0.1, the others 0 to 1.
@export var amount: float = 1.0:
	set(value):
		amount = value
		emit_changed()
## The way the smear runs. 0 is level, 90 is straight down.
@export_custom(PROPERTY_HINT_NONE, "suffix:degrees") var angle: float = 30.0:
	set(value):
		angle = value
		emit_changed()
## The longest the smear gets, however fast the camera moves.
@export_custom(PROPERTY_HINT_NONE, "suffix:px") var longest: float = 24.0:
	set(value):
		longest = value
		emit_changed()
## The point the blur rushes out from.
@export var from: From = From.THIS_OBJECT:
	set(value):
		from = value
		emit_changed()
## How long it lasts. 0 lets the step use its own natural length.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.0:
	set(value):
		seconds = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuicePulseCard:
	var card: JuicePulseCard = JuicePulseCard.new()
	card.effect = str(step.get("effect", ""))
	card.amount = float(step.get("amount", 1.0))
	card.angle = float(step.get("angle", 30.0))
	card.longest = float(step.get("longest", 24.0))
	card.from = maxi(_FROM_WORDS.find(str(step.get("from", "here"))), 0) as From
	card.seconds = float(step.get("seconds", 0.0))
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "pulse"}
	step["effect"] = effect
	step["amount"] = amount
	step["seconds"] = seconds
	if not is_equal_approx(angle, 30.0) or not is_equal_approx(longest, 24.0) or _FROM_WORDS[from] != "here":
		step["angle"] = angle
		step["longest"] = longest
		step["from"] = _FROM_WORDS[from]
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

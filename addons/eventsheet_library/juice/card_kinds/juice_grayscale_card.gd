@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceGrayscaleCard
extends JuiceCard
## Puts the colour out of the screen: all of it, or a circle of grey that grows from this object or from a place on the screen (or the other way round, a circle of colour in a grey world). It can stay grey until told, for a death or a flashback, and Stop brings the colour back. It plays through the scene's Screen FX layer, so the no-flashing and reduced-effects choices hold it. To grey one object, use the Grayscale behaviour instead.

## The choices of shape.
enum JuiceGrayscaleShape { WHOLE_SCREEN, CIRCLE_FROM_THIS_OBJECT, CIRCLE_FROM_A_PLACE_ON_THE_SCREEN }
const _SHAPE_WORDS: PackedStringArray = ["screen", "circle", "circle_screen"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["amount", "shape", "seconds", "fade_in", "fade_out", "stay", "screen_x", "screen_y", "reach", "softness", "colour_inside"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"amount": 1.0, "shape": "screen", "seconds": 0.0, "fade_in": 0.2, "fade_out": 0.4, "stay": false, "screen_x": 0.5, "screen_y": 0.5, "reach": 800.0, "softness": 0.2, "colour_inside": false}

## How grey it gets, from 0 to 1.
@export var amount: float = 1.0:
	set(value):
		amount = value
		emit_changed()
## Grey the whole screen, or a circle that grows from this object or from a place on the screen.
@export var shape: JuiceGrayscaleShape = JuiceGrayscaleShape.WHOLE_SCREEN:
	set(value):
		shape = value
		emit_changed()
## How long it stays grey.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 1.0:
	set(value):
		seconds = value
		emit_changed()
## How long the colour takes to drain.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var fade_in: float = 0.2:
	set(value):
		fade_in = value
		emit_changed()
## How long the colour takes to return.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var fade_out: float = 0.4:
	set(value):
		fade_out = value
		emit_changed()
## On: it stays grey until another card brings the colour back.
@export var stay: bool = false:
	set(value):
		stay = value
		emit_changed()
## Where the circle starts, across the screen: 0 left, 1 right.
@export var screen_x: float = 0.5:
	set(value):
		screen_x = value
		emit_changed()
## Where the circle starts, down the screen: 0 top, 1 bottom.
@export var screen_y: float = 0.5:
	set(value):
		screen_y = value
		emit_changed()
## How wide the circle grows, in pixels.
@export_custom(PROPERTY_HINT_NONE, "suffix:pixels") var reach: float = 800.0:
	set(value):
		reach = value
		emit_changed()
## How soft the circle's edge is: 0 sharp, 1 soft.
@export var softness: float = 0.2:
	set(value):
		softness = value
		emit_changed()
## On: the colour stays inside the circle and the outside goes grey.
@export var colour_inside: bool = false:
	set(value):
		colour_inside = value
		emit_changed()
## Words an older list may hold on this card that it does not read (effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceGrayscaleCard:
	var card: JuiceGrayscaleCard = JuiceGrayscaleCard.new()
	card.amount = float(step.get("amount", 1.0))
	card.shape = maxi(_SHAPE_WORDS.find(str(step.get("shape", "screen"))), 0) as JuiceGrayscaleShape
	card.seconds = float(step.get("seconds", 0.0))
	card.fade_in = float(step.get("fade_in", 0.2))
	card.fade_out = float(step.get("fade_out", 0.4))
	card.stay = bool(step.get("stay", false))
	card.screen_x = float(step.get("screen_x", 0.5))
	card.screen_y = float(step.get("screen_y", 0.5))
	card.reach = float(step.get("reach", 800.0))
	card.softness = float(step.get("softness", 0.2))
	card.colour_inside = bool(step.get("colour_inside", false))
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "grayscale"}
	step["amount"] = amount
	step["shape"] = _SHAPE_WORDS[shape]
	step["seconds"] = seconds
	step["fade_in"] = fade_in
	step["fade_out"] = fade_out
	step["stay"] = stay
	step["screen_x"] = screen_x
	step["screen_y"] = screen_y
	step["reach"] = reach
	step["softness"] = softness
	step["colour_inside"] = colour_inside
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceSceneLookCard
extends JuiceCard
## Moves one value of the look of the scene to a number and back: glow, brightness, contrast, saturation, exposure, fog. It changes the scene's own copy, so no other scene changes. In a 2D game the glow needs a WorldEnvironment whose background is set to Canvas.

## The choices of property.
enum JuiceSceneLookProperty { GLOW_STRENGTH, SATURATION, CONTRAST, PICTURE_BRIGHTNESS, EXPOSURE, GLOW_BLOOM, FOG_FLOOR_THICKNESS, AERIAL_PERSPECTIVE, FOG_SUN_GLOW, VOLUMETRIC_THICKNESS, VOLUMETRIC_REACH, CAMERA_EXPOSURE }
const _PROPERTY_WORDS: PackedStringArray = ["glow_intensity", "adjustment_saturation", "adjustment_contrast", "adjustment_brightness", "tonemap_exposure", "glow_bloom", "fog_height_density", "fog_aerial_perspective", "fog_sun_scatter", "volumetric_fog_density", "volumetric_fog_length", "exposure_multiplier"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "property", "to", "seconds", "back_seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "property": "glow_intensity", "seconds": 0.0, "back_seconds": 0.3}

## The world environment or camera that changes. Left empty, the scene's own.
@export_node_path("WorldEnvironment", "Camera3D") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## Which part of the look changes.
@export var property: JuiceSceneLookProperty = JuiceSceneLookProperty.GLOW_STRENGTH:
	set(value):
		property = value
		emit_changed()
## The value it moves to.
@export var to: Variant = null:
	set(value):
		to = value
		emit_changed()
## How long the change takes.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.1:
	set(value):
		seconds = value
		emit_changed()
## How long it takes to go back.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var back_seconds: float = 0.3:
	set(value):
		back_seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceSceneLookCard:
	var card: JuiceSceneLookCard = JuiceSceneLookCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.property = maxi(_PROPERTY_WORDS.find(str(step.get("property", "glow_intensity"))), 0) as JuiceSceneLookProperty
	card.to = step.get("to")
	card.seconds = float(step.get("seconds", 0.0))
	card.back_seconds = float(step.get("back_seconds", 0.3))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "scene_look"}
	step["node"] = node
	step["property"] = _PROPERTY_WORDS[property]
	if to != null:
		step["to"] = to
	step["seconds"] = seconds
	step["back_seconds"] = back_seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

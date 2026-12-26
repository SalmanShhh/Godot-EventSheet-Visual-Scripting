@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceTweenPropertyCard
extends JuiceCard
## Moves a property of a node to a value over a time. Restore Initial Values puts it back.

## The choices of trans.
enum JuiceTweenPropertyTrans { LINEAR, SINE, QUAD, CUBIC, QUART, QUINT, EXPO, CIRC, BACK, ELASTIC, BOUNCE, SPRING }
const _TRANS_WORDS: PackedStringArray = ["linear", "sine", "quad", "cubic", "quart", "quint", "expo", "circ", "back", "elastic", "bounce", "spring"]

## The choices of ease.
enum JuiceTweenPropertyEase { IN, OUT, IN_AND_OUT, OUT_AND_IN }
const _EASE_WORDS: PackedStringArray = ["in", "out", "in_out", "out_in"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "effect", "from", "to", "seconds", "trans", "ease", "back", "relative"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "effect": "", "seconds": 0.0, "trans": "linear", "ease": "in_out", "back": false, "relative": false}

## The node whose property changes. Left empty, the object this player is under.
@export_node_path("Node") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## The property to change, such as rotation or modulate.
@export var effect: String = "":
	set(value):
		effect = value
		emit_changed()
## Where the property starts. Left empty, it starts from where it is now.
@export var from: Variant = null:
	set(value):
		from = value
		emit_changed()
## The value the property ends at.
@export var to: Variant = null:
	set(value):
		to = value
		emit_changed()
## How long the change takes.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.2:
	set(value):
		seconds = value
		emit_changed()
## The shape of the movement between the two values.
@export var trans: JuiceTweenPropertyTrans = JuiceTweenPropertyTrans.LINEAR:
	set(value):
		trans = value
		emit_changed()
## Which end of the movement is slow.
@export var easing: JuiceTweenPropertyEase = JuiceTweenPropertyEase.IN_AND_OUT:
	set(value):
		easing = value
		emit_changed()
## On: the property goes back to where it started once it arrives.
@export var back: bool = false:
	set(value):
		back = value
		emit_changed()
## On: the value is added to what the property holds, instead of replacing it.
@export var relative: bool = false:
	set(value):
		relative = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceTweenPropertyCard:
	var card: JuiceTweenPropertyCard = JuiceTweenPropertyCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.effect = str(step.get("effect", ""))
	card.from = step.get("from")
	card.to = step.get("to")
	card.seconds = float(step.get("seconds", 0.0))
	card.trans = maxi(_TRANS_WORDS.find(str(step.get("trans", "linear"))), 0) as JuiceTweenPropertyTrans
	card.easing = maxi(_EASE_WORDS.find(str(step.get("ease", "in_out"))), 0) as JuiceTweenPropertyEase
	card.back = bool(step.get("back", false))
	card.relative = bool(step.get("relative", false))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "tween_property"}
	step["effect"] = effect
	step["seconds"] = seconds
	if not node.is_empty() or from != null or to != null or _TRANS_WORDS[trans] != "linear" or _EASE_WORDS[easing] != "in_out" or back != false or relative != false:
		step["node"] = node
		if from != null:
			step["from"] = from
		if to != null:
			step["to"] = to
		step["trans"] = _TRANS_WORDS[trans]
		step["ease"] = _EASE_WORDS[easing]
		step["back"] = back
		step["relative"] = relative
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

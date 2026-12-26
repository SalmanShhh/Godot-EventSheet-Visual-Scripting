@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceShaderValueCard
extends JuiceCard
## Moves one value of the shader on a node to a number, a colour or a vector, over a time, and back again. Restore puts it back.

## The choices of trans.
enum JuiceShaderValueTrans { LINEAR, SINE, QUAD, CUBIC, EXPO, BACK, ELASTIC, BOUNCE }
const _TRANS_WORDS: PackedStringArray = ["linear", "sine", "quad", "cubic", "expo", "back", "elastic", "bounce"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "parameter", "to", "seconds", "trans", "back", "only_this"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "parameter": "", "seconds": 0.0, "trans": "sine", "back": false, "only_this": true}

## The node whose shader value changes. Left empty, the object this player is under.
@export_node_path("CanvasItem", "GeometryInstance3D") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## The shader value to change.
@export var parameter: String = "":
	set(value):
		parameter = value
		emit_changed()
## The value it moves to.
@export var to: Variant = null:
	set(value):
		to = value
		emit_changed()
## How long the change takes.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.12:
	set(value):
		seconds = value
		emit_changed()
## The shape of the movement.
@export var trans: JuiceShaderValueTrans = JuiceShaderValueTrans.QUAD:
	set(value):
		trans = value
		emit_changed()
## On: the value goes back to where it started.
@export var back: bool = true:
	set(value):
		back = value
		emit_changed()
## On: this object gets a copy of the material, so others using it do not change.
@export var only_this: bool = true:
	set(value):
		only_this = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceShaderValueCard:
	var card: JuiceShaderValueCard = JuiceShaderValueCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.parameter = str(step.get("parameter", ""))
	card.to = step.get("to")
	card.seconds = float(step.get("seconds", 0.0))
	card.trans = maxi(_TRANS_WORDS.find(str(step.get("trans", "sine"))), 0) as JuiceShaderValueTrans
	card.back = bool(step.get("back", false))
	card.only_this = bool(step.get("only_this", true))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "shader_value"}
	step["node"] = node
	step["parameter"] = parameter
	if to != null:
		step["to"] = to
	step["seconds"] = seconds
	step["trans"] = _TRANS_WORDS[trans]
	step["back"] = back
	step["only_this"] = only_this
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

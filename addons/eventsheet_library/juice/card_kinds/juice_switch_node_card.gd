@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceSwitchNodeCard
extends JuiceCard
## Godot has no active tick, so this does the three things it means, each with its own tick: hide it, stop its scripts, disable its collision. Off for a time, off for good, or back on.

## The choices of do.
enum JuiceSwitchNodeDo { SWITCH_OFF_FOR_A_TIME, SWITCH_OFF, SWITCH_BACK_ON }
const _DO_WORDS: PackedStringArray = ["for_a_time", "off", "on"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "do", "visible", "process", "collision", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "do": "for_a_time", "visible": true, "process": true, "collision": false, "seconds": 0.0}

## The node to switch. Left empty, the object this player is under.
@export_node_path("Node") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## Switch it off for a time, switch it off, or switch it back on.
@export var do: JuiceSwitchNodeDo = JuiceSwitchNodeDo.SWITCH_OFF_FOR_A_TIME:
	set(value):
		do = value
		emit_changed()
## On: it is hidden while off.
@export var visible: bool = true:
	set(value):
		visible = value
		emit_changed()
## On: its scripts stop running while off.
@export var stops_scripts: bool = true:
	set(value):
		stops_scripts = value
		emit_changed()
## On: its collision is disabled while off.
@export var collision: bool = false:
	set(value):
		collision = value
		emit_changed()
## How long it stays off.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.5:
	set(value):
		seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceSwitchNodeCard:
	var card: JuiceSwitchNodeCard = JuiceSwitchNodeCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.do = maxi(_DO_WORDS.find(str(step.get("do", "for_a_time"))), 0) as JuiceSwitchNodeDo
	card.visible = bool(step.get("visible", true))
	card.stops_scripts = bool(step.get("process", true))
	card.collision = bool(step.get("collision", false))
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "switch_node"}
	step["node"] = node
	step["do"] = _DO_WORDS[do]
	step["visible"] = visible
	step["process"] = stops_scripts
	step["collision"] = collision
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

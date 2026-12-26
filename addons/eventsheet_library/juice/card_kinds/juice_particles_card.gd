@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceParticlesCard
extends JuiceCard
## Restarts, starts or stops a particles node you pick. Its length is the node's lifetime when it is one shot.

## The choices of do.
enum JuiceParticlesDo { RESTART, START, STOP }
const _DO_WORDS: PackedStringArray = ["restart", "start", "stop"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["node", "do", "seconds"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"node": "", "do": "restart", "seconds": 0.0}

## The particles node to act on.
@export_node_path("GPUParticles2D", "GPUParticles3D", "CPUParticles2D", "CPUParticles3D") var node: NodePath = NodePath():
	set(value):
		node = value
		emit_changed()
## Play the burst again from the start, start it going, or stop it.
@export var do: JuiceParticlesDo = JuiceParticlesDo.RESTART:
	set(value):
		do = value
		emit_changed()
## How long the particles are counted as lasting, so a Hold can wait for them.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds: float = 0.4:
	set(value):
		seconds = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceParticlesCard:
	var card: JuiceParticlesCard = JuiceParticlesCard.new()
	card.node = NodePath(str(step.get("node", "")))
	card.do = maxi(_DO_WORDS.find(str(step.get("do", "restart"))), 0) as JuiceParticlesDo
	card.seconds = float(step.get("seconds", 0.0))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "particles"}
	step["node"] = node
	step["do"] = _DO_WORDS[do]
	step["seconds"] = seconds
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

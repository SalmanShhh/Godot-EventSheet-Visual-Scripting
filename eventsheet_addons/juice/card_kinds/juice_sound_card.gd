@tool
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/juice/icon.svg")
class_name JuiceSoundCard
extends JuiceCard
## Plays a sound when the list reaches this card. Muted with the Sound family, retimed with the rest, and scaled by the play strength when you tick Follows strength.

## The choices of heard from.
enum JuiceSoundHeardFrom { THIS_OBJECT, EVERYWHERE }
const _HEARD_FROM_WORDS: PackedStringArray = ["here", "everywhere"]

## The words this card keeps in a list saved as plain steps, besides its name and its timing.
const KEYS: PackedStringArray = ["stream", "volume_db", "volume_spread_db", "pitch", "pitch_spread", "bus", "heard_from", "follows_strength"]
## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.
const ABSENT: Dictionary = {"stream": "", "volume_db": 0.0, "volume_spread_db": 0.0, "pitch": 1.0, "pitch_spread": 0.0, "bus": "Master", "heard_from": "here", "follows_strength": false}

## The sound file to play.
@export var stream: AudioStream = null:
	set(value):
		stream = value
		emit_changed()
## How loud the sound is, in decibels. 0 is the file as it is; negative is quieter.
@export_custom(PROPERTY_HINT_NONE, "suffix:dB") var volume_db: float = 0.0:
	set(value):
		volume_db = value
		emit_changed()
## How far the volume may wander either side each time, so one file does not sound like a machine gun.
@export_custom(PROPERTY_HINT_NONE, "suffix:dB") var volume_spread_db: float = 2.0:
	set(value):
		volume_spread_db = value
		emit_changed()
## How high the sound plays. 1 is the file as it is, 2 is an octave up and also half as long.
@export var pitch: float = 1.0:
	set(value):
		pitch = value
		emit_changed()
## How far the pitch may wander either side each time.
@export var pitch_spread: float = 0.1:
	set(value):
		pitch_spread = value
		emit_changed()
## The audio bus the sound plays on.
@export var bus: String = "Master":
	set(value):
		bus = value
		emit_changed()
## Where the sound is placed: at this object, so it is louder up close, or the same everywhere.
@export var heard_from: JuiceSoundHeardFrom = JuiceSoundHeardFrom.THIS_OBJECT:
	set(value):
		heard_from = value
		emit_changed()
## On: a softer play of the list makes the sound quieter too.
@export var follows_strength: bool = false:
	set(value):
		follows_strength = value
		emit_changed()
## Words an older list may hold on this card that it does not read (amount, effect, seconds), kept as they were so nothing is lost.
@export_storage var unread: Dictionary = {}:
	set(value):
		unread = value
		emit_changed()
## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.
static func from_step(step: Dictionary) -> JuiceSoundCard:
	var card: JuiceSoundCard = JuiceSoundCard.new()
	card.stream = (step.get("stream") as AudioStream) if step.get("stream") is AudioStream else (load(str(step.get("stream", ""))) as AudioStream if ResourceLoader.exists(str(step.get("stream", ""))) else null)
	card.volume_db = float(step.get("volume_db", 0.0))
	card.volume_spread_db = float(step.get("volume_spread_db", 0.0))
	card.pitch = float(step.get("pitch", 1.0))
	card.pitch_spread = float(step.get("pitch_spread", 0.0))
	card.bus = str(step.get("bus", "Master"))
	card.heard_from = maxi(_HEARD_FROM_WORDS.find(str(step.get("heard_from", "here"))), 0) as JuiceSoundHeardFrom
	card.follows_strength = bool(step.get("follows_strength", false))
	if step.has("amount"):
		card.unread["amount"] = step["amount"]
	if step.has("effect"):
		card.unread["effect"] = step["effect"]
	if step.has("seconds"):
		card.unread["seconds"] = step["seconds"]
	return card

## The plain step this card stands for, the form every list can hold and the Juice Player plays.
func to_step() -> Dictionary:
	var step: Dictionary = {"verb": "sound"}
	if stream != null:
		if not stream.resource_path.is_empty() and not stream.resource_path.contains("::"):
			step["stream"] = stream.resource_path
		else:
			step["stream"] = stream
	else:
		step["stream"] = ""
	step["volume_db"] = volume_db
	step["volume_spread_db"] = volume_spread_db
	step["pitch"] = pitch
	step["pitch_spread"] = pitch_spread
	step["bus"] = bus
	step["heard_from"] = _HEARD_FROM_WORDS[heard_from]
	step["follows_strength"] = follows_strength
	step.merge(unread)
	return step

## Plays the card through the Juice Player it is set on, the same way the list does.
func play(_target: Node, strength: float) -> void:
	if player != null and player.has_method("play_card"):
		player.call("play_card", self, strength)

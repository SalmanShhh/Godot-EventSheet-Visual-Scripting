# Godot EventSheets - the Sound Speed card.
#
# THE ONE THING THIS FILE IS ABOUT: the card gives the game's own sound speed back, whatever the game had set before
# it, with two cards at once, and while it keeps to the game's time scale.
#
# It runs on the real audio server (it works with no sound device). There is no scene tree here, so every hold and every
# way back is immediate.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")

const TEST_NAME: String = "juice_sound_speed"

const PACK: String = "res://eventsheet_addons/juice/juice_player.gd"
const CARD: String = "res://eventsheet_addons/juice/card_kinds/juice_sound_speed_card.gd"
const SCENE_KINDS: String = "res://addons/eventsheet/editor/inspector/juice_scene_kinds.gd"


static func run() -> bool:
	var speed_before: float = AudioServer.playback_speed_scale
	var time_before: float = Engine.time_scale
	var ok: bool = _hold_pins()
	ok = _follow_pins() and ok
	ok = _card_pins() and ok
	AudioServer.playback_speed_scale = speed_before
	Engine.time_scale = time_before
	return ok


static func _now() -> float:
	return snappedf(AudioServer.playback_speed_scale, 0.0001)


## Two cards at once on a game that set a speed of its own: the last card is heard, and the game's value comes back.
static func _hold_pins() -> bool:
	var script: GDScript = load(PACK)
	AudioServer.playback_speed_scale = 0.8
	var first: int = script.call("_speed_hold", 0.5, false)
	var one: float = _now()
	var second: int = script.call("_speed_hold", 0.25, false)
	var two: float = _now()
	script.call("_speed_let_go", second, 0.0)
	var back_to_first: float = _now()
	script.call("_speed_let_go", second, 0.0)
	var twice: float = _now()
	script.call("_speed_let_go", first, 0.0)
	var home: float = _now()
	var newer: int = script.call("_speed_hold", 0.5, false)
	var older: int = script.call("_speed_hold", 2.0, false)
	script.call("_speed_let_go", newer, 0.0)
	var other_order: float = _now()
	script.call("_speed_let_go", older, 0.0)
	return SUPPORT.pins(TEST_NAME, [
		["one card, then two, the last heard", [one, two], [0.5, 0.25]],
		["the first is heard again, and letting go twice does nothing", [back_to_first, twice], [0.5, 0.5]],
		["the game's own speed comes back", home, 0.8],
		["whichever card ends first", [other_order, _now(), (script.get("_speed_holds") as Array).size()], [2.0, 0.8, 0]],
	])


## Following the game's time: a freeze is held above nothing, and the card's own speed is not read.
static func _follow_pins() -> bool:
	var script: GDScript = load(PACK)
	AudioServer.playback_speed_scale = 1.25
	Engine.time_scale = 0.3
	var card: int = script.call("_speed_hold", 5.0, true)
	var slowed: float = _now()
	Engine.time_scale = 0.0
	script.call("_speed_apply")
	var frozen: float = _now()
	Engine.time_scale = 1.0
	script.call("_speed_apply")
	var running: float = _now()
	script.call("_speed_let_go", card, 0.0)
	return SUPPORT.pins(TEST_NAME, [
		["it keeps to the time scale", [slowed, frozen, running], [0.3, 0.01, 1.0]],
		["and the game's own speed comes back", _now(), 1.25],
	])


## The typed card, what the list reads of it, and what a card shows.
static func _card_pins() -> bool:
	var card: Resource = (load(CARD) as GDScript).call("from_step", {"verb": "sound_speed", "follow_time": true})
	var step: Dictionary = card.call("to_step")
	var script: GDScript = load(PACK)
	var kinds: GDScript = load(SCENE_KINDS)
	return SUPPORT.pins(TEST_NAME, [
		["a step that says only its way plays as half speed", [step["speed"], step["back_seconds"], step["follow_time"]], [0.5, 0.3, true]],
		["it lasts its hold and its way back", script.call("card_length", {"verb": "sound_speed", "seconds": 0.5, "back_seconds": 0.3}), 0.8],
		["the editor leaves the sound alone", str(script.call("editor_kind", "sound_speed")).begins_with("skipped:"), true],
		["its own speed shows only when it is read", [kinds.call("sound_has_own_speed", {}), kinds.call("sound_has_own_speed", {"follow_time": true})], [true, false]],
	])

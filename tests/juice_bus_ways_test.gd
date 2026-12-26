# Godot EventSheets - the ways of the Bus Effect card that move one setting of one of Godot's audio effects.
#
# THE ONE THING THIS FILE IS ABOUT: a card leaves a bus as it found it. Each way adds the effect its bus lacks at
# the end and takes it off again, moves one the project already has and puts it back exactly, and two cards on one
# bus never leave the first card's number behind.
#
# The bus part runs on the real audio server (it works with no sound device) on a bus of its own made for the test
# and removed at the end. There is no scene tree here, so every hold and every way back is immediate; a player that
# stops, is freed, overlaps another or loops is proven by juice_bus_probe.gd on a running tree of its own.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")

const TEST_NAME: String = "juice_bus_ways"

const PACK: String = "res://eventsheet_addons/juice/juice_player.gd"
const CARD: String = "res://eventsheet_addons/juice/card_kinds/juice_bus_effect_card.gd"
const SCENE_KINDS: String = "res://addons/eventsheet/editor/inspector/juice_scene_kinds.gd"
const BUS_NAME: String = "JuiceWaysTestBus"
const PROBE: String = "res://tests/juice_bus_probe.gd"

## How many things the probe looks at.
const CHECKS: int = 546
## Each way: its word, the effect it uses, the property it moves, the number asked for, and the value that writes.
const WAYS: Array = [
	["muffle", "AudioEffectLowPassFilter", "cutoff_hz", 400.0, 400.0],
	["dive", "AudioEffectAmplify", "volume_db", -12.0, -12.0],
	["wash", "AudioEffectReverb", "wet", 0.5, 0.5],
	["thin", "AudioEffectHighPassFilter", "cutoff_hz", 2000.0, 2000.0],
	["crunch", "AudioEffectDistortion", "drive", 0.6, 0.6],
	["echo", "AudioEffectDelay", "tap1_level_db", 0.5, -6.0206],
	["pan_sweep", "AudioEffectPanner", "pan", 1.0, 1.0],
	["wobble", "AudioEffectChorus", "wet", 0.6, 0.6],
	["pitch", "AudioEffectPitchShift", "pitch_scale", 0.7, 0.7],
]


static func run() -> bool:
	var homes_before: bool = Engine.has_meta(&"eventforge_bus_resting")
	AudioServer.add_bus()
	var index: int = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(index, BUS_NAME)
	var ok: bool = _order_pins()
	for way: Array in WAYS:
		ok = _way_pins(index, way) and ok
	ok = _delay_pins(index) and ok
	ok = _rest_pins(index) and ok
	ok = _switch_pins(index) and ok
	ok = _running_pins() and ok
	ok = _card_pins() and ok
	AudioServer.remove_bus(index)
	if not homes_before:
		Engine.remove_meta(&"eventforge_bus_resting")
	return ok


## The ways are numbers in saved scenes and typed cards, so the new ones come after the four there were.
static func _order_pins() -> bool:
	var script: GDScript = load(PACK)
	var ways: Dictionary = script.get_script_constant_map()["JuiceBusWay"]
	return SUPPORT.pins(TEST_NAME, [
		["the four old ways keep their numbers", [ways["MUFFLE"], ways["DIVE"], ways["WASH"], ways["SWITCH"]], [0, 1, 2, 3]],
		["the six new ones follow", [ways["THIN"], ways["CRUNCH"], ways["ECHO"], ways["PAN_SWEEP"], ways["WOBBLE"], ways["PITCH"]], [4, 5, 6, 7, 8, 9]],
		["the card words are in the same order", ",".join(script.get_script_constant_map()["BUS_WAY_WORDS"]), "muffle,dive,wash,switch,thin,crunch,echo,pan_sweep,wobble,pitch"],
		["each number is held to what its effect takes", [script.call("bus_value_for", "thin", 5.0), script.call("bus_value_for", "crunch", 2.0), script.call("bus_value_for", "echo", -1.0),
			script.call("bus_value_for", "pan_sweep", -4.0), script.call("bus_value_for", "wobble", 2.0), script.call("bus_value_for", "pitch", 0.0)], [20.0, 1.0, 0.0, -1.0, 1.0, 0.01]],
	])


static func _way_pins(index: int, way: Array) -> bool:
	var script: GDScript = load(PACK)
	var word: String = way[0]
	var property: String = way[2]
	# A bus without the effect: one is added at the end for the card, and two cards share it.
	var other: AudioEffectCompressor = AudioEffectCompressor.new()
	AudioServer.add_bus_effect(index, other)
	var first: Dictionary = script.call("_turn_hold", BUS_NAME, word, way[3], 250.0, 0.0, null)
	var added: AudioEffect = AudioServer.get_bus_effect(index, AudioServer.get_bus_effect_count(index) - 1)
	var at_end: Array = [AudioServer.get_bus_effect_count(index), added.get_class(), snappedf(float(added.get(property)), 0.0001), AudioServer.get_bus_effect(index, 0) == other]
	var second: Dictionary = script.call("_turn_hold", BUS_NAME, word, way[3], 250.0, 0.0, null)
	script.call("_turn_let_go", first, 0.0, null)
	var one_left: int = AudioServer.get_bus_effect_count(index)
	script.call("_turn_let_go", second, 0.0, null)
	var none_left: Array = [AudioServer.get_bus_effect_count(index), AudioServer.get_bus_effect(index, 0) == other]
	# An effect of that kind the project has, switched off: moved, then put back exactly.
	var own: AudioEffect = ClassDB.instantiate(way[1])
	AudioServer.add_bus_effect(index, own, 0)
	AudioServer.set_bus_effect_enabled(index, 0, false)
	var before: Array = _stored(own)
	first = script.call("_turn_hold", BUS_NAME, word, way[3], 100.0, 0.0, null)
	second = script.call("_turn_hold", BUS_NAME, word, way[3], 100.0, 0.0, null)
	var moved: Array = [AudioServer.get_bus_effect_count(index), snappedf(float(own.get(property)), 0.0001), AudioServer.is_bus_effect_enabled(index, 0)]
	script.call("_turn_let_go", first, 0.0, null)
	script.call("_turn_let_go", second, 0.0, null)
	var put_back: Array = [AudioServer.get_bus_effect_count(index), _stored(own) == before, AudioServer.is_bus_effect_enabled(index, 0), (script.get("_turned_effects") as Array).size() + (script.get("_lit_effects") as Array).size()]
	AudioServer.remove_bus_effect(index, 1)
	AudioServer.remove_bus_effect(index, 0)
	return SUPPORT.pins(TEST_NAME, [
		["%s adds its effect at the end of a bus that lacks it" % word, at_end, [2, way[1], snappedf(way[4], 0.0001), true]],
		["%s stays while a second card holds it" % word, one_left, 2],
		["%s is taken off by the last card, and nothing else moved" % word, none_left, [1, true]],
		["%s moves the effect the project has and switches it on" % word, moved, [2, snappedf(way[4], 0.0001), true]],
		["%s puts that effect back exactly, still switched off" % word, put_back, [2, true, false, 0]],
	])


## Every stored value of an effect.
static func _stored(effect: AudioEffect) -> Array:
	var values: Array = []
	for entry: Dictionary in effect.get_property_list():
		if int(entry["usage"]) & PROPERTY_USAGE_STORAGE:
			values.append(effect.get(entry["name"]))
	return values


static func _delay_pins(index: int) -> bool:
	var script: GDScript = load(PACK)
	var echo: Dictionary = script.call("_turn_hold", BUS_NAME, "echo", 0.5, 400.0, 0.0, null)
	var delay: AudioEffectDelay = AudioServer.get_bus_effect(index, 0) as AudioEffectDelay
	var set_to: Array = [delay.tap1_active, delay.tap1_delay_ms, delay.tap2_active, delay.feedback_active, delay.feedback_delay_ms]
	script.call("_turn_let_go", echo, 0.0, null)
	return SUPPORT.pins(TEST_NAME, [["an echo of its own rings on at the card's delay", set_to, [true, 400.0, false, true, 400.0]]])


## The ways that share an effect with the bus rows move the first of its kind, as the rows do; the others move the last.
## The Restore Bus row learns where the first one rested, and forgets an effect a card took off again.
static func _rest_pins(index: int) -> bool:
	var script: GDScript = load(PACK)
	var mix: GDScript = load("res://eventsheet_addons/bus_mix.gd")
	var homes: Dictionary = mix.call("_resting")
	homes.erase(BUS_NAME)
	var moved: Array = []
	for kind: Array in [["muffle", "AudioEffectLowPassFilter"], ["thin", "AudioEffectHighPassFilter"]]:
		for slot: int in range(2):
			var effect: AudioEffectFilter = ClassDB.instantiate(kind[1])
			effect.cutoff_hz = 5000.0
			AudioServer.add_bus_effect(index, effect)
		var turn: Dictionary = script.call("_turn_hold", BUS_NAME, kind[0], 700.0, 250.0, 0.0, null)
		moved.append([(AudioServer.get_bus_effect(index, 0) as AudioEffectFilter).cutoff_hz, (AudioServer.get_bus_effect(index, 1) as AudioEffectFilter).cutoff_hz])
		if kind[0] == "muffle":
			moved.append(homes.get(BUS_NAME, {}).get("muffle"))
		script.call("_turn_let_go", turn, 0.0, null)
		AudioServer.remove_bus_effect(index, 1)
		AudioServer.remove_bus_effect(index, 0)
	homes.erase(BUS_NAME)
	var added: Dictionary = script.call("_turn_hold", BUS_NAME, "muffle", 700.0, 250.0, 0.0, null)
	script.call("_turn_let_go", added, 0.0, null)
	return SUPPORT.pins(TEST_NAME, [
		["a muffle moves the first low-pass, and its resting value is noted for Restore Bus", moved.slice(0, 2), [[700.0, 5000.0], 5000.0]],
		["a thin moves the last high-pass", moved[2], [5000.0, 700.0]],
		["the note goes with an effect a card takes off", homes.has(BUS_NAME), false],
	])


## Two cards on one switch, in the order that used to leave the effect on, and a way that moves the same effect.
static func _switch_pins(index: int) -> bool:
	var script: GDScript = load(PACK)
	var own: AudioEffectHighPassFilter = AudioEffectHighPassFilter.new()
	AudioServer.add_bus_effect(index, own)
	AudioServer.set_bus_effect_enabled(index, 0, false)
	var first: Dictionary = script.call("_light_effect", index, 0)
	var second: Dictionary = script.call("_light_effect", index, 0)
	script.call("_put_out_effect", first)
	var thin: Dictionary = script.call("_turn_hold", BUS_NAME, "thin", 2000.0, 250.0, 0.0, null)
	script.call("_put_out_effect", second)
	# Another effect put in front moves this one's place on the bus.
	AudioServer.add_bus_effect(index, AudioEffectLimiter.new(), 0)
	var held: Array = [AudioServer.is_bus_effect_enabled(index, 0), AudioServer.is_bus_effect_enabled(index, 1)]
	script.call("_turn_let_go", thin, 0.0, null)
	var after: Array = [AudioServer.is_bus_effect_enabled(index, 0), AudioServer.is_bus_effect_enabled(index, 1)]
	AudioServer.remove_bus_effect(index, 1)
	AudioServer.remove_bus_effect(index, 0)
	return SUPPORT.pins(TEST_NAME, [
		["an effect stays on until the last card lets go", held, [true, true]],
		["and then its own switch goes back, wherever it is on the bus by then", after, [true, false]],
	])


## The same card on a running tree, in a process of its own: every way against every way a card can end or overlap.
static func _running_pins() -> bool:
	var output: Array = []
	OS.execute(OS.get_executable_path(), PackedStringArray(["--headless", "--audio-driver", "Dummy", "--fixed-fps", "60", "--path",
		ProjectSettings.globalize_path("res://"), "--script", PROBE]), output, true)
	var result: String = ""
	var wrong: PackedStringArray = PackedStringArray()
	for line: String in "\n".join(output).split("\n"):
		if line.begins_with("juice_bus_probe checks="):
			result = line.strip_edges()
		elif line.begins_with("juice_bus_probe failed: ") or line.contains("SCRIPT ERROR") or line.contains("Bus mix:"):
			wrong.append(line.strip_edges())
	return SUPPORT.pins(TEST_NAME, [
		["every bus is left as it was, however the card ends", "\n".join(wrong), ""],
		["and every case was looked at", result, "juice_bus_probe checks=%d fails=0" % CHECKS],
	])


## The typed card and the plain card say the same, and picking a way starts its number afresh.
static func _card_pins() -> bool:
	var card: Resource = (load(CARD) as GDScript).call("from_step", {"verb": "bus_effect", "how": "echo", "to": 0.5, "delay_ms": 120.0})
	var step: Dictionary = card.call("to_step")
	var old: Dictionary = (load(CARD) as GDScript).call("from_step", {"verb": "bus_effect", "how": "wash", "to": 0.5}).call("to_step")
	var kinds: GDScript = load(SCENE_KINDS)
	return SUPPORT.pins(TEST_NAME, [
		["an echo card keeps its way and its delay", [step["how"], step["delay_ms"], card.get("how")], ["echo", 120.0, 6]],
		["a card saved before reads as it did", [old["how"], old["to"], old["delay_ms"]], ["wash", 0.5, 250.0]],
		["picking a way writes its own starting number", [kinds.call("bus_way_picked", {}, null, "thin"), kinds.call("bus_way_picked", {}, null, "pitch"), kinds.call("bus_way_picked", {}, null, "switch")], [{"to": 2000.0}, {"to": 0.7}, {}]],
		["a number outside its way is pointed at", [kinds.call("bus_value_off", {"how": "pan_sweep", "to": 400.0}), kinds.call("bus_value_off", {"how": "thin", "to": 2000.0})], [true, false]],
	])

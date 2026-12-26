# Godot EventSheets - the Bus Effect card on a running scene tree, which the suite does not have.
#
# juice_bus_ways_test starts this file in a process of its own. Every way of the card meets every way a card can end
# early or overlap another, each on a bus of its own so they all run at once. The game's calls come from
# process_frame, where input and _process code runs: a call after awaiting a timer hides an end that happens in the
# wrong order. It is started with --fixed-fps, so a slow machine sees the same steps in the same order.
extends SceneTree

const RESULT_PREFIX: String = "juice_bus_probe"
const PACK: String = "res://eventsheet_addons/juice/juice_player.gd"
## Each way: the effect it uses, what it moves, the number asked for, and what that writes. SWITCH moves nothing.
const WAYS: Dictionary = {
	"muffle": ["AudioEffectLowPassFilter", "cutoff_hz", 400.0, 400.0],
	"dive": ["AudioEffectAmplify", "volume_db", -12.0, -12.0],
	"wash": ["AudioEffectReverb", "wet", 0.7, 0.7],
	"switch": ["AudioEffectCompressor", "", 0.0, 0.0],
	"thin": ["AudioEffectHighPassFilter", "cutoff_hz", 3000.0, 3000.0],
	"crunch": ["AudioEffectDistortion", "drive", 0.6, 0.6],
	"echo": ["AudioEffectDelay", "tap1_level_db", 0.5, -6.0206],
	"pan_sweep": ["AudioEffectPanner", "pan", 1.0, 1.0],
	"wobble": ["AudioEffectChorus", "wet", 0.8, 0.8],
	"pitch": ["AudioEffectPitchShift", "pitch_scale", 0.7, 0.7],
}
## How a card ends, or what else happens to its bus while it plays.
const CASES: PackedStringArray = ["by_itself", "stop", "restore", "free", "queue_free", "new_scene", "two_players", "again", "loop", "renamed", "stop_play", "two_lengths"]
const HOLD: float = 0.4
const BACK: float = 0.2

var _checks: int = 0
var _fails: int = 0
## What happens at which second, in order: [seconds, Callable].
var _timeline: Array = []
var _elapsed: float = 0.0
var _scene: Node = null


func _initialize() -> void:
	_scene = Node.new()
	root.add_child(_scene)
	current_scene = _scene
	for case: String in CASES:
		for own: bool in [true, false]:
			for way: String in WAYS:
				if own or way != "switch":
					_plan(case, way, own)
	for way: String in WAYS:
		_plan_pause(way)
	_plan_sound_speed()
	_timeline.append([0.2, _change_scene])
	_timeline.append([1.95, _set_paused.bind(true)])
	_timeline.append([2.6, _set_paused.bind(false)])
	_timeline.append([3.4, _finish])
	_timeline.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	process_frame.connect(_step)


func _step() -> void:
	_elapsed += root.get_process_delta_time()
	while not _timeline.is_empty() and float(_timeline[0][0]) <= _elapsed:
		var step: Array = _timeline.pop_front()
		(step[1] as Callable).call()


## A bus for one case, with the way's effect already on it and switched off, or with none.
func _make_bus(bus: String, way: String, own: bool) -> void:
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus)
	AudioServer.add_bus_effect(index, AudioEffectLimiter.new())
	if not own:
		return
	var effect: AudioEffect = ClassDB.instantiate(WAYS[way][0])
	if way == "muffle":
		effect.set("cutoff_hz", 7000.0)
	AudioServer.add_bus_effect(index, effect)
	AudioServer.set_bus_effect_enabled(index, 1, false)


func _make_player(bus: String, way: String, parent: Node, looping: bool = false, short_bus: String = "") -> Node:
	var player: Node = (load(PACK) as GDScript).new()
	parent.add_child(player)
	var cards: Array[Dictionary] = [{"verb": "bus_effect", "bus": bus, "how": way, "to": WAYS[way][2], "slot": 1, "seconds": HOLD, "back_seconds": BACK}]
	if not short_bus.is_empty():
		cards.append({"verb": "bus_effect", "bus": short_bus, "how": way, "to": WAYS[way][2], "slot": 1, "seconds": 0.1, "back_seconds": BACK})
	if looping:
		cards.append({"verb": "pause", "seconds": 0.15})
	player.set("steps", cards)
	player.set("loop", looping)
	return player


## Everything a bus is, but its name.
func _state(bus: String) -> Array:
	var index: int = AudioServer.get_bus_index(bus)
	var state: Array = [AudioServer.get_bus_volume_db(index)]
	for slot: int in range(AudioServer.get_bus_effect_count(index)):
		var effect: AudioEffect = AudioServer.get_bus_effect(index, slot)
		var values: Array = [effect.get_class(), AudioServer.is_bus_effect_enabled(index, slot)]
		for entry: Dictionary in effect.get_property_list():
			if int(entry["usage"]) & PROPERTY_USAGE_STORAGE and typeof(effect.get(entry["name"])) != TYPE_OBJECT:
				values.append(effect.get(entry["name"]))
		state.append(values)
	return state


func _plan(case: String, way: String, own: bool) -> void:
	var bus: String = "%s_%s_%s" % [case, way, "own" if own else "bare"]
	_make_bus(bus, way, own)
	var before: Array = _state(bus)
	var short_bus: String = bus + "_short" if case == "two_lengths" else ""
	if not short_bus.is_empty():
		_make_bus(short_bus, way, own)
	var player: Node = _make_player(bus, way, _scene if case == "new_scene" else root, case == "loop", short_bus)
	var after: String = bus
	_timeline.append([0.02, player.play.bind(1.0)])
	_timeline.append([0.1, _expect_changed.bind(bus, before)])
	match case:
		"stop", "restore", "free", "queue_free":
			_timeline.append([0.2, Callable(player, case)])
		"two_players":
			var other: Node = _make_player(bus, way, root)
			_timeline.append([0.25, other.play.bind(1.0)])
			_timeline.append([0.55, _expect_held.bind(bus, way, before)])
		"again":
			# The second play lands in the first one's way back.
			_timeline.append([0.52, player.play.bind(1.0)])
			_timeline.append([0.75, _expect_held.bind(bus, way, before)])
		"loop":
			_timeline.append([0.7, player.stop])
		"stop_play":
			# The first play's time is up at 0.42, in the middle of the second play's.
			_timeline.append([0.2, player.stop])
			_timeline.append([0.3, player.play.bind(1.0)])
			_timeline.append([0.55, _expect_held.bind(bus, way, before)])
		"two_lengths":
			# One card is done and the other still holds when the player stops.
			_timeline.append([0.25, player.stop])
			_timeline.append([1.7, _expect_same.bind(short_bus, before)])
		"renamed":
			after = bus + "_new"
			_timeline.append([0.2, _rename.bind(bus, after)])
	_timeline.append([1.7, _expect_same.bind(after, before)])


## The game is paused while a stopped card is on its way back, for longer than that way takes.
func _plan_pause(way: String) -> void:
	var bus: String = "paused_%s" % way
	_make_bus(bus, way, true)
	var before: Array = _state(bus)
	var player: Node = _make_player(bus, way, root)
	_timeline.append([1.75, player.play.bind(1.0)])
	_timeline.append([1.9, player.stop])
	_timeline.append([3.3, _expect_same.bind(bus, before)])


## Two cards on the speed of the sound, one done and one still holding when the player stops.
func _plan_sound_speed() -> void:
	var player: Node = (load(PACK) as GDScript).new()
	root.add_child(player)
	var cards: Array[Dictionary] = [{"verb": "sound_speed", "speed": 0.5, "seconds": HOLD, "back_seconds": BACK}, {"verb": "sound_speed", "speed": 0.25, "seconds": 0.1, "back_seconds": BACK}]
	player.set("steps", cards)
	AudioServer.playback_speed_scale = 0.8
	_timeline.append([0.02, player.play.bind(1.0)])
	_timeline.append([0.05, _expect_speed.bind(0.25)])
	_timeline.append([0.2, _expect_speed.bind(0.5)])
	_timeline.append([0.25, player.stop])
	_timeline.append([1.7, _expect_speed.bind(0.8)])


func _expect_speed(speed: float) -> void:
	_check("the sound plays at %s" % speed, is_equal_approx(AudioServer.playback_speed_scale, speed))


func _set_paused(on: bool) -> void:
	paused = on


func _rename(bus: String, to: String) -> void:
	AudioServer.set_bus_name(AudioServer.get_bus_index(bus), to)


func _change_scene() -> void:
	var next: PackedScene = PackedScene.new()
	var empty: Node = Node.new()
	next.pack(empty)
	empty.free()
	change_scene_to_packed(next)


func _expect_changed(bus: String, before: Array) -> void:
	_check("%s changes its bus" % bus, _state(bus) != before)


## The card still holding is the one heard: its number is on the bus, and the effect is on.
func _expect_held(bus: String, way: String, before: Array) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	var held: bool = _state(bus) != before and AudioServer.get_bus_effect_count(index) == 2 and AudioServer.is_bus_effect_enabled(index, 1)
	if held and way != "switch" and way != "pan_sweep":
		held = absf(float(AudioServer.get_bus_effect(index, 1).get(WAYS[way][1])) - float(WAYS[way][3])) < 0.001
	_check("%s is still held by the card that came last" % bus, held)


func _expect_same(bus: String, before: Array) -> void:
	_check("%s is as it was" % bus, _state(bus) == before)


func _check(label: String, passed: bool) -> void:
	_checks += 1
	if not passed:
		_fails += 1
		print("%s failed: %s" % [RESULT_PREFIX, label])


func _finish() -> void:
	# Asked for first, so an error in the lines below cannot leave the process running.
	quit(0)
	var script: GDScript = load(PACK)
	_check("no card is remembered", (script.get("_turned_effects") as Array).is_empty() and (script.get("_lit_effects") as Array).is_empty())
	print("%s checks=%d fails=%d" % [RESULT_PREFIX, _checks, _fails])

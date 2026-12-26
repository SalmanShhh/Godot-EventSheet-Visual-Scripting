# Godot EventSheets - the Pulse card's screen effects with settings of their own, and the editor previews of the
# Spring, Slow One Object, Animation Parameter and Chromatic Shake cards.
#
# The card side: each word shows only its own settings, picking a word puts its numbers on the card, the Add box
# finds the card by each word, and a list saved before the words existed is written as it was. The player side: each
# word reaches its function of the Screen FX layer with the card's settings, the card's strength on the amount only.
# The previews: each step writes what `watched` named, and nothing else is left behind.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME: String = "juice_pulse_words"
const PLAYER: String = "res://eventsheet_addons/juice/juice_player.gd"
const JUICE: String = "res://eventsheet_addons/juice/juice_behavior.gd"
const WORDS_PATH: String = "res://addons/eventsheet/editor/inspector/juice_pulse_words.gd"
const WORLD_PATH: String = "res://addons/eventsheet/editor/inspector/juice_world_preview.gd"


static func run() -> bool:
	var ok: bool = true
	ok = _field_pins() and ok
	ok = _line_pins() and ok
	ok = _play_pins() and ok
	ok = _preview_pins() and ok
	return ok


static func _pulse_kind() -> Dictionary:
	for entry: Variant in EventSheetFeedbackCardSchema.schema().get("kinds", []):
		if str((entry as Dictionary).get("kind", "")) == "pulse":
			return entry as Dictionary
	return {}


static func _shown(effect: String) -> PackedStringArray:
	var made: PackedStringArray = PackedStringArray()
	for field: Variant in _pulse_kind().get("fields", []):
		if str((field as Dictionary).get("fold", "")).is_empty() and EventSheetCardSchemas.field_visible(field as Dictionary, {"verb": "pulse", "effect": effect}):
			made.append(str((field as Dictionary).get("key", "")))
	return made


static func _field_pins() -> bool:
	var words: GDScript = load(WORDS_PATH)
	var rows: Array = [
		["no word picked", _shown(""), PackedStringArray(["effect", "amount", "seconds"])],
		["a vignette", _shown("vignette"), PackedStringArray(["effect", "amount", "seconds"])],
		["blur", _shown("blur"), PackedStringArray(["effect", "amount", "seconds"])],
		["directional blur", _shown("directional blur"), PackedStringArray(["effect", "amount", "angle", "seconds"])],
		["motion blur", _shown("motion blur"), PackedStringArray(["effect", "amount", "longest", "seconds"])],
		["radial blur", _shown("radial blur"), PackedStringArray(["effect", "amount", "from", "seconds"])],
		["invert", _shown("invert"), PackedStringArray(["effect", "amount", "seconds"])],
		["ghosting", _shown("ghosting"), PackedStringArray(["effect", "amount", "linger", "echo_gap", "seconds"])],
		["double vision", _shown("double vision"), PackedStringArray(["effect", "amount", "apart", "seconds"])],
		["picking Ghosting puts its numbers on the card", words.call("picked", {"verb": "pulse"}, null, "ghosting"),
			{"amount": 0.6, "linger": 0.45, "echo_gap": 0.1, "seconds": 3.0}],
		["and Double Vision its own", words.call("picked", {"verb": "pulse"}, null, "double vision"), {"amount": 0.6, "apart": 3.0, "seconds": 3.0}],
		["picking a word puts its numbers on the card", words.call("picked", {"verb": "pulse"}, null, "directional blur"),
			{"amount": 12.0, "angle": 30.0, "seconds": 0.25}],
		["going back to the stack puts the shared numbers back", words.call("picked", {"amount": 12.0, "angle": 30.0, "seconds": 0.25}, null, "vignette"),
			{"amount": 1.0, "seconds": 0.0}],
		["a tuned vignette keeps its numbers", words.call("picked", {"amount": 0.5, "seconds": 0.4}, null, "glitch"), {}]
	]
	for word: String in words.call("names").values():
		rows.append(["the Add box finds the Pulse card by " + word, EventSheetCardSchemas.kind_matches(_pulse_kind(), word), true])
	var conversion: GDScript = load("res://addons/eventforge/juice_cards_conversion.gd")
	var runner: GDScript = load("res://eventsheet_addons/juice/moment_runner.gd")
	for step: Dictionary in [{"verb": "pulse", "amount": 0.45, "effect": "vignette", "seconds": 0.35},
			{"verb": "pulse", "amount": 12.0, "effect": "directional blur", "seconds": 0.25, "angle": 90.0, "longest": 24.0, "from": "here"},
			{"verb": "pulse", "amount": 0.6, "effect": "ghosting", "seconds": 3.0},
			{"verb": "pulse", "amount": 0.6, "effect": "ghosting", "seconds": 3.0, "linger": 1.0, "echo_gap": 0.1},
			{"verb": "pulse", "amount": 0.6, "effect": "double vision", "seconds": 3.0, "apart": 6.0}]:
		rows.append(["a typed %s card writes the step it came from" % step["effect"], runner.call("step_of_card", conversion.call("card_for", step)), step])
	return SUPPORT.pins(TEST_NAME, rows)


## The line of a folded card: the title stays, and the effect is named in front of the time without asking for more room.
static func _line_pins() -> bool:
	var cards: Array = [{"verb": "pulse", "seconds": 3.0}, {"verb": "pulse", "effect": "ghosting", "seconds": 3.0},
		{"verb": "pulse", "effect": " Double Vision ", "seconds": 3.0}, {"verb": "pulse", "effect": "vignette", "seconds": 0.35, "label": "Drunk"},
		{"verb": "hold", "effect": "letterbox", "seconds": 0.5}, {"verb": "hold", "seconds": 0.5},
		{"verb": "hold", "effect": "my own", "seconds": 0.5}, {"verb": "zoom", "effect": "ghosting", "seconds": 0.2}]
	var drawer: EventSheetCardListDrawer = EventSheetCardListDrawer.new({"kind_key": "verb", "schema_dict": EventSheetFeedbackCardSchema.schema()})
	drawer.set_value(cards)
	var lines: PackedStringArray = PackedStringArray()
	for index: int in range(cards.size()):
		lines.append("%s | %s" % [(drawer._titles[index] as Label).text, drawer.head_summary_of(index)])
	var bare: Label = drawer._badges[0]
	var named: Label = drawer._badges[2]
	var labelled: Label = drawer._badges[3]
	labelled.size.x = labelled.custom_minimum_size.x
	load(WORDS_PATH).call("_fit_badge", labelled)
	var room: Callable = func(wide: float) -> String:
		named.size.x = wide
		load(WORDS_PATH).call("_fit_badge", named)
		return named.text
	var font: Font = named.get_theme_font("font")
	var time_alone: float = ceilf(font.get_string_size("3.00 s", HORIZONTAL_ALIGNMENT_LEFT, -1, named.get_theme_font_size("font_size")).x)
	var half: String = room.call(time_alone + 60.0)
	var rows: Array = [
		["each line names its effect", lines, PackedStringArray(["Pulse | 3.00 s", "Pulse | Ghosting - 3.00 s", "Pulse | Double Vision - 3.00 s",
			"Drunk | Vignette - 0.35 s", "Hold Effect | Letterbox - 0.50 s", "Hold Effect | 0.50 s", "Hold Effect | my own - 0.50 s", "Zoom By Percent | 0.20 s"])],
		["a named one asks for no more room", named.get_combined_minimum_size(), bare.get_combined_minimum_size()],
		["on a narrow line the name is cut and the time is not", [half.begins_with("Do"), half.ends_with("… 3.00 s")], [true, true]],
		["with room for one of them it is the name", room.call(time_alone + 1.0), "Double Vision"],
		["or the time, on a card with a label of its own", labelled.text, "0.35 s"],
		["and both are back on a wide line", room.call(400.0), "Double Vision - 3.00 s"]
	]
	drawer.free()
	return SUPPORT.pins(TEST_NAME, rows)


## A Screen FX layer that writes down what it is asked.
static func _recorder() -> Node:
	var script: GDScript = GDScript.new()
	var lines: PackedStringArray = PackedStringArray(["extends CanvasLayer", "var asked: Array = []"])
	for named: String in ["pulse_blur(a, s, r = false)", "pulse_directional_blur(a, b, s, r = false)", "pulse_motion_blur(a, b, s, r = false)",
			"pulse_radial_blur(a, b, s, r = false)", "pulse_invert(a, s, r = false)", "pulse_post_effect(a, b, s)", "pulse_dizzy_effect(a, b, s, d, r = false)"]:
		var name: String = named.get_slice("(", 0)
		var params: PackedStringArray = named.get_slice("(", 1).trim_suffix(")").replace(" = false", "").split(", ")
		lines.append("func %s:\n\tasked.append([\"%s\", %s])" % [named, name, ", ".join(params)])
	script.source_code = "\n".join(lines) + "\n"
	script.reload()
	var made: CanvasLayer = CanvasLayer.new()
	made.set_script(script)
	return made


static func _play_pins() -> bool:
	var script: GDScript = GDScript.new()
	script.source_code = "extends \"%s\"\nvar fake: Node = null\n\n\nfunc _screen_fx() -> Node:\n\treturn fake\n" % PLAYER
	script.reload()
	var screen: Node = _recorder()
	var player: Node = script.new() as Node
	var host: Node2D = Node2D.new()
	host.add_child(player)
	player.set("host", host)
	player.set("fake", screen)
	var rows: Array = []
	for row: Array in [
			[{"effect": "blur", "amount": 2.0}, ["pulse_blur", 1.0, 0.3, false]],
			[{"effect": "directional blur", "amount": 12.0, "angle": 90.0, "seconds": 0.5}, ["pulse_directional_blur", 6.0, 90.0, 0.5, false]],
			[{"effect": "motion blur", "amount": 1.0, "longest": 40.0, "clock": "real"}, ["pulse_motion_blur", 0.5, 40.0, 0.6, true]],
			[{"effect": "radial blur", "amount": 0.08}, ["pulse_radial_blur", 0.04, host, 0.3, false]],
			[{"effect": "radial blur", "amount": 0.08, "from": "middle"}, ["pulse_radial_blur", 0.04, null, 0.3, false]],
			[{"effect": "Invert", "amount": 1.0, "seconds": 0.08}, ["pulse_invert", 0.5, 0.08, false]],
			[{"effect": "ghosting", "amount": 0.6, "linger": 0.8}, ["pulse_dizzy_effect", "ghosting", 0.3, 3.0, {"linger": 0.8, "echo_gap": 0.1}, false]],
			[{"effect": "Double Vision", "amount": 0.6, "apart": 5.0, "seconds": 1.0, "clock": "real"},
				["pulse_dizzy_effect", "double vision", 0.3, 1.0, {"apart": 5.0}, true]]]:
		(screen.get("asked") as Array).clear()
		var card: Dictionary = (row[0] as Dictionary).duplicate()
		card["verb"] = "pulse"
		player.call("_play_card", card, 0.5)
		rows.append(["a card of %s at half strength" % card["effect"], (screen.get("asked") as Array).duplicate(), [row[1]]])
	(screen.get("asked") as Array).clear()
	player.call("post_effect_for", "vignette", 0.6, 0.35)
	rows.append(["the typed function plays a stack effect too", (screen.get("asked") as Array).duplicate(), [["pulse_post_effect", "vignette", 0.6, 0.35]]])
	(screen.get("asked") as Array).clear()
	var juice: Node = (load(JUICE) as GDScript).new() as Node
	juice.set("host", host)
	juice.call("_moment_screen_dial", screen, "directional blur", 12.0, 0.0)
	juice.call("_moment_screen_dial", screen, "ghosting", 0.6, 0.0)
	rows.append(["a moment's step plays it with the usual settings", screen.get("asked"),
		[["pulse_directional_blur", 12.0, 30.0, 0.25, false], ["pulse_post_effect", "ghosting", 0.6, 3.0]]])
	var passed: bool = SUPPORT.pins(TEST_NAME, rows)
	juice.free()
	screen.free()
	host.free()
	return passed


## One card stepped the way the strip does it: written down, stepped `elapsed` seconds in, read, put back.
static func _at(world: GDScript, card: Dictionary, node: Node, through: float, elapsed: float, state: Dictionary) -> void:
	for pair: Variant in world.call("watched", card, node) as Array:
		world.call("remember", state, (pair as Array)[0], (pair as Array)[1])
	state["elapsed"] = elapsed
	world.call("step", card, node, through, 1.0, state, 0)


static func _preview_pins() -> bool:
	var world: GDScript = load(WORLD_PATH)
	var more: GDScript = load("res://addons/eventsheet/editor/inspector/juice_more_preview.gd")
	var rows: Array = []
	for card: Dictionary in [{"verb": "spring"}, {"verb": "slow_object"}, {"verb": "animation_parameter"}, {"verb": "chromatic_shake"}]:
		rows.append(["the play buttons take a %s card" % card["verb"], world.call("handles", card), true])

	var host: Node2D = Node2D.new()
	var spring_script: GDScript = GDScript.new()
	spring_script.source_code = "extends Node\n@export var default_stiffness: float = 170.0\n@export var default_damping: float = 0.85\n@export var default_precision: float = 0.01\n\n\nfunc bump_property(_path: String, _amount: Variant) -> void:\n\tpass\n"
	spring_script.reload()
	var spring: Node = Node.new()
	spring.set_script(spring_script)
	var spring_card: Dictionary = {"verb": "spring", "property": "scale", "kick": Vector2(3.0, 3.0)}
	rows.append(["without a Spring node nothing is kicked", world.call("watched", spring_card, host), []])
	host.add_child(spring)
	var state: Dictionary = {}
	_at(world, spring_card, host, 1.0, 0.05, state)
	rows.append(["the spring is kicked", host.scale.x > 1.05, true])
	var settles: float = float(more.call("lasts", spring_card, host))
	rows.append(["it is seen until it rests", settles > 0.5, true])
	_at(world, spring_card, host, 1.0, 4.0, state)
	rows.append(["and ends where it was", host.scale, Vector2.ONE])

	var sparks: CPUParticles2D = CPUParticles2D.new()
	host.add_child(sparks)
	var slow_card: Dictionary = {"verb": "slow_object", "speed": 0.25, "seconds": 0.5}
	state = {}
	_at(world, slow_card, host, 0.5, 0.25, state)
	rows.append(["the particles under the node are slowed", sparks.speed_scale, 0.25])
	_at(world, slow_card, host, 1.0, 0.6, state)
	rows.append(["and have their speed back at the end", sparks.speed_scale, 1.0])

	var tree: AnimationTree = AnimationTree.new()
	var blend: AnimationNodeBlendTree = AnimationNodeBlendTree.new()
	blend.add_node("Speed", AnimationNodeTimeScale.new())
	tree.tree_root = blend
	var parameter: String = "parameters/Speed/scale"
	tree.set(parameter, 1.0)
	var move: Dictionary = {"verb": "animation_parameter", "parameter": parameter, "to": 3.0, "seconds": 0.2, "back": true, "back_seconds": 0.2}
	state = {}
	_at(world, move, tree, 0.25, 0.1, state)
	rows.append(["the parameter is half way", tree.get(parameter), 2.0])
	_at(world, move, tree, 0.75, 0.3, state)
	rows.append(["and half way back", tree.get(parameter), 2.0])
	_at(world, move, tree, 1.0, 0.4, state)
	rows.append(["and back", tree.get(parameter), 1.0])

	var player: Node = Node.new()
	host.add_child(player)
	var view: Node = Node.new()
	var shake: Dictionary = {"verb": "chromatic_shake", "amount": 12.0, "seconds": 0.3, "mode": "constant", "direction": "angle", "angle": 0.0}
	state = {"player": player, "views": [view]}
	world.call("step", shake, host, 0.5, 1.0, state, 0)
	rows.append(["without a Juice node nothing is drawn", view.get_child_count(), 0])
	var juice: Node = (load(JUICE) as GDScript).new() as Node
	host.add_child(juice)
	world.call("step", shake, host, 0.5, 1.0, state, 0)
	rows.append(["the split is drawn on the view", view.get_child_count(), 1])
	rows.append(["and nothing goes into the scene", host.get_child_count(), 4])
	world.call("finish", state)
	rows.append(["and is taken away", view.get_child_count(), 0])
	rows.append(["a split along an angle points that way", (more.call("shift", [12.0, 0.3, "constant", 0.0], 0.1) as Vector2).x > 7.0, true])
	rows.append(["and is over after its seconds", more.call("shift", [12.0, 0.3, "constant", 0.0], 0.3), Vector2.ZERO])
	view.free()
	tree.free()
	host.free()
	return SUPPORT.pins(TEST_NAME, rows)

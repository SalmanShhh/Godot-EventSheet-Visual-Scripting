# Screen FX - the pulsed effects on the layer's one shader: blur, directional, motion, radial, invert.
#
# The layer is built from its own scene and never added to a tree, so every pulse lands on its peak
# and stays there, which is the value a test can read. What needs a frame clock (a pulse started from any
# stage of a frame, a scene changed in the middle of one, a Stop) is asked by screen_fx_probe.gd on a
# running tree of its own.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "screen_fx_dials_test"

const SCENE := "res://eventsheet_addons/screen_fx/screen_fx.tscn"
const SCRIPT := "res://eventsheet_addons/screen_fx/screen_fx.gd"
const SHADER := "res://eventsheet_addons/screen_fx/screen_fx.gdshader"

const PROBE := "res://tests/screen_fx_probe.gd"
## How many things the probe looks at.
const PROBE_CHECKS := 1117

## Every dial a pulse turns.
const PULSED: PackedStringArray = ["blur_pulse", "streak", "motion_amount", "zoom_streak", "invert", "dim"]


static func run() -> bool:
	var was_strength: Variant = Engine.get_meta("effect_strength") if Engine.has_meta("effect_strength") else null
	var was_flashing: Variant = Engine.get_meta("no_flashing") if Engine.has_meta("no_flashing") else null
	Engine.set_meta("effect_strength", 1.0)
	Engine.set_meta("no_flashing", false)
	var passed: bool = _each_turns_its_own_dial()
	passed = _effect_strength_scales_every_one() and passed
	passed = _no_flashing_never_flips() and passed
	passed = _the_shader_and_the_rows() and passed
	passed = _which_screen_fx_is_a_node_picked_in_the_inspector() and passed
	passed = _kept_effects() and passed
	passed = _both_new_rows_round_trip() and passed
	passed = _the_window_keeps_a_variable() and passed
	passed = _on_a_running_tree() and passed
	_put_back("effect_strength", was_strength)
	_put_back("no_flashing", was_flashing)
	return passed


static func _each_turns_its_own_dial() -> bool:
	var layer: Node = _a_layer()
	var rows: Array = [["a fresh layer rests", _running(layer), "false false"]]
	layer.blur(3.0, 0.0)
	layer.pulse_blur(2.0, 0.3)
	rows.append(["a pulsed blur has its own dial", _dial(layer, "blur_pulse"), 2.0])
	rows.append(["and leaves a held Blur alone", _dial(layer, "blur"), 3.0])
	layer.pulse_directional_blur(12.0, 90.0, 0.25)
	rows.append(["directional blur takes pixels", _dial(layer, "streak"), 12.0])
	var way: Vector2 = layer._screen.get_shader_parameter("streak_way")
	rows.append(["and an angle in degrees", "%.3f %.3f" % [absf(way.x), way.y], "0.000 1.000"])
	layer.pulse_motion_blur(1.5, 20.0, 0.6)
	rows.append(["motion blur takes an amount", _dial(layer, "motion_amount"), 1.5])
	rows.append(["and the longest it may get", _dial(layer, "motion_longest"), 20.0])
	layer.pulse_radial_blur(0.08, null, 0.3)
	rows.append(["radial blur takes a reach", _dial(layer, "zoom_streak"), 0.08])
	rows.append(["from the middle when no node is given",
		layer._screen.get_shader_parameter("zoom_centre"), Vector2(0.5, 0.5)])
	layer.pulse_invert(1.0, 0.08)
	rows.append(["invert flips", _dial(layer, "invert"), 1.0])
	rows.append(["without dimming", _dial(layer, "dim"), 0.0])
	rows.append(["all of it is drawn", _running(layer), "true true"])
	layer.clear_screen_effects()
	rows.append(["and Clear Screen Effects puts every dial back", _pulsed(layer), "0 0 0 0 0 0"])
	rows.append(["with nothing left to draw", _running(layer), "false false"])
	layer.free()
	return SUPPORT.pins(P, rows)


static func _effect_strength_scales_every_one() -> bool:
	var layer: Node = _a_layer()
	Engine.set_meta("effect_strength", 0.5)
	_pulse_all(layer)
	var rows: Array = [["half strength halves every dial", _pulsed(layer), "1 6 0.5 0.04 0.5 0"]]
	rows.append(["and the longest motion smear with it", _dial(layer, "motion_longest"), 12.0])
	layer.clear_screen_effects()
	Engine.set_meta("effect_strength", 0.0)
	_pulse_all(layer)
	rows.append(["no strength turns nothing", _pulsed(layer), "0 0 0 0 0 0"])
	rows.append(["and draws nothing", _running(layer), "false false"])
	Engine.set_meta("effect_strength", 1.0)
	layer.free()
	return SUPPORT.pins(P, rows)


static func _no_flashing_never_flips() -> bool:
	var layer: Node = _a_layer()
	Engine.set_meta("no_flashing", true)
	layer.pulse_invert(1.0, 0.08)
	var rows: Array = [["no flashing never inverts", _dial(layer, "invert"), 0.0]]
	rows.append(["it dims, at most half way", _dial(layer, "dim"), 0.5])
	layer.pulse_invert(0.2, 0.08)
	rows.append(["a smaller flip is a smaller dim", _dial(layer, "dim"), 0.1])
	Engine.set_meta("no_flashing", false)
	layer.free()
	return SUPPORT.pins(P, rows)


## The dials a kept effect turns, after PULSED's own the one a Chromatic Pulse turns.
static func _kept(layer: Node) -> String:
	return "%s %s" % [_pulsed(layer), str(_dial(layer, "chromatic")).trim_suffix(".0")]


static func _kept_effects() -> bool:
	var layer: Node = _a_layer()
	if not SUPPORT.check(P, "the layer has Set Screen Effect", layer.has_method("set_screen_effect"), true):
		layer.free()
		return false
	var words: PackedStringArray = ["chromatic", "directional blur", "motion blur", "radial blur", "invert"]
	var rows: Array = [["nothing is kept on a fresh layer", layer.screen_effect_is_on("motion blur"), false]]
	var alone: Array = ["0 0 0 0 0 0 0.6", "0 12 0 0 0 0 0", "0 0 1 0 0 0 0", "0 0 0 0.08 0 0 0", "0 0 0 0 1 0 0"]
	for at: int in words.size():
		layer.set_screen_effect(words[at])
		rows.append(["%s is kept on at its pulse's usual amount" % words[at], _kept(layer), alone[at]])
		rows.append(["%s reads as on, running and drawn" % words[at], "%s %s" % [layer.screen_effect_is_on(words[at]), _running(layer)], "true true true"])
		layer.set_screen_effect(words[at], false)
		rows.append(["%s off again rests" % words[at], "%s %s %s" % [_kept(layer), layer.screen_effect_is_on(words[at]), _running(layer)], "0 0 0 0 0 0 0 false false false"])
	layer.set_screen_effect("directional blur", true, 0.5, 90.0)
	var way: Vector2 = layer._screen.get_shader_parameter("streak_way")
	rows.append(["half is half, at the angle given", "%s %.0f %.0f" % [_dial(layer, "streak"), absf(way.x), way.y], "6.0 0 1"])
	layer.set_screen_effect("directional blur", true, 2.0)
	rows.append(["on twice with other numbers changes it", _dial(layer, "streak"), 24.0])
	layer.set_screen_effect("radial blur", true, 100.0)
	layer.set_screen_effect("chromatic", true, 100.0)
	layer.set_screen_effect("invert", true, 100.0)
	rows.append(["radial, chromatic and invert stop at the shader's limit", [_dial(layer, "zoom_streak"), _dial(layer, "chromatic"), _dial(layer, "invert")], [1.0, 1.0, 1.0]])
	layer.set_screen_effect("motion blur")
	rows.append(["kept motion blur has the usual longest smear", _dial(layer, "motion_longest"), 24.0])
	layer.clear_screen_effects()
	rows.append(["Clear Screen Effects turns kept ones off", "%s %s %s" % [_kept(layer), _running(layer), layer.screen_effect_is_on("invert")], "0 0 0 0 0 0 0 false false false"])
	layer.pulse_directional_blur(12.0, 30.0, 0.25)
	layer.set_screen_effect("directional blur", false)
	rows.append(["off for one that is not kept does nothing", _dial(layer, "streak"), 12.0])
	layer.set_screen_effect("sparkle")
	rows.append(["an unknown word turns nothing", "%s %s" % [_kept(layer), layer.screen_effect_is_on("sparkle")], "0 12 0 0 0 0 0 false"])
	layer.clear_screen_effects()
	Engine.set_meta("effect_strength", 0.5)
	for word: String in words:
		layer.set_screen_effect(word)
	rows.append(["the effect-strength dial scales kept ones", _kept(layer), "0 6 0.5 0.04 0.5 0 0.3"])
	rows.append(["and the longest smear", _dial(layer, "motion_longest"), 12.0])
	Engine.set_meta("effect_strength", 1.0)
	rows.append(["a dial turned later waits for the next write, as Add Post Effect does", _dial(layer, "streak"), 6.0])
	layer.clear_screen_effects()
	Engine.set_meta("no_flashing", true)
	layer.set_screen_effect("invert")
	rows.append(["no flashing keeps a half dim and never the flip", [_dial(layer, "invert"), _dial(layer, "dim")], [0.0, 0.5]])
	layer.pulse_invert(0.2, 0.08)
	rows.append(["a smaller pulse does not lower it", [_dial(layer, "invert"), _dial(layer, "dim")], [0.0, 0.5]])
	layer.set_screen_effect("invert", false)
	rows.append(["and off takes the dim away", [_dial(layer, "invert"), _dial(layer, "dim")], [0.0, 0.0]])
	Engine.set_meta("no_flashing", false)
	layer.clear_screen_effects()
	# A pulse that does not move in time (no tree) takes the larger of the two.
	layer.set_screen_effect("directional blur")
	layer.pulse_directional_blur(2.0, 30.0, 0.25)
	rows.append(["a smaller pulse never goes below the kept amount", _dial(layer, "streak"), 12.0])
	layer.pulse_directional_blur(30.0, 30.0, 0.25)
	layer.end_pulse("directional blur", layer.pulse_number("directional blur"))
	rows.append(["end_pulse gives back the kept amount", _dial(layer, "streak"), 12.0])
	layer.set_screen_effect("chromatic", true, 0.5)
	layer.chromatic_pulse(0.9, 0.0)
	rows.append(["a Chromatic Pulse comes back to the kept amount", _dial(layer, "chromatic"), 0.3])
	layer.free()
	return SUPPORT.pins(P, rows)


static func _both_new_rows_round_trip() -> bool:
	var published: Dictionary = {}
	for definition: ACEDefinition in EventSheetPackReadingCheck.definitions_for_script(SCRIPT):
		published[definition.display_name] = definition
	if not SUPPORT.check(P, "both rows are published", [published.has("Set Screen Effect"), published.has("Screen Effect Is On")], [true, true]):
		return false
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	var asked: ACECondition = ACECondition.new()
	var set_it: ACEAction = ACEAction.new()
	for pair: Array in [[asked, "Screen Effect Is On"], [set_it, "Set Screen Effect"]]:
		var definition: ACEDefinition = published[pair[1]]
		pair[0].provider_id = definition.provider_id
		pair[0].ace_id = definition.id
		pair[0].codegen_template = str(definition.metadata.get("codegen_template", ""))
	asked.params = {"target": "$ScreenFx", "effect": "invert"}
	set_it.params = {"target": "$ScreenFx", "effect": "motion blur", "on": "true", "strength": "1.0", "angle": "30.0"}
	event.conditions.append(asked)
	event.actions.append(set_it)
	sheet.events.append(event)
	var output: String = SUPPORT.compile_output(sheet, SUPPORT.own_path("kept_rows.gd"))
	return SUPPORT.pins(P, [
		["the rows are plain calls", [output.contains("if $ScreenFx.screen_effect_is_on(\"invert\"):"),
			output.contains("$ScreenFx.set_screen_effect(\"motion blur\", true, 1.0, 30.0)")], [true, true]],
		["and the script opened again is saved byte for byte", SUPPORT.reemit(output, SUPPORT.own_path("kept_rows_again.gd")), output],
	])


## A checkbox's own word or a variable in On, Strength or Angle is still there after the parameters window's Done.
static func _the_window_keeps_a_variable() -> bool:
	var set_it: ACEDefinition = null
	for definition: ACEDefinition in EventSheetPackReadingCheck.definitions_for_script(SCRIPT):
		if definition.display_name == "Set Screen Effect":
			set_it = definition
	var parent: Node = Node.new()
	var dialog: ACEParamsDialog = ACEParamsDialog.new()
	dialog.init_dialog(parent)
	var given: Array[Dictionary] = []
	dialog.params_confirmed.connect(func(_definition: ACEDefinition, params: Dictionary, _context: Dictionary) -> void: given.append(params))
	var written: Dictionary = {"target": "$ScreenFx", "effect": "directional blur", "on": "toggled_on", "strength": "smear", "angle": "aim * 2.0"}
	for values: Dictionary in [{}, written]:
		dialog.open_with_values(set_it, {}, values)
		dialog._on_confirmed()
	ACEParamsDialog._remembered_values.erase(set_it.id)
	parent.free()
	var texts: Array = given.map(func(params: Dictionary) -> String:
		return ", ".join(["effect", "on", "strength", "angle"].map(func(key: String) -> String: return str(params.get(key)))))
	return SUPPORT.pins(P, [["the window gives a new row its defaults, and gives a variable back", texts,
		["motion blur, true, 1.0, 30.0", "directional blur, toggled_on, smear, aim * 2.0"]]])


## The property of a Juice Player and of Juice: empty, a node, and Godot's node window offers those of the pack only.
static func _which_screen_fx_is_a_node_picked_in_the_inspector() -> bool:
	var rows: Array = []
	for path: String in ["res://eventsheet_addons/juice/juice_player.gd", "res://eventsheet_addons/juice/juice_behavior.gd"]:
		var node: Node = (load(path) as GDScript).new()
		var told: Dictionary = {}
		for property: Dictionary in node.get_property_list():
			if property["name"] == "screen_fx":
				told = property
		rows.append(["%s has it, empty" % path.get_file(), [told.is_empty(), node.screen_fx], [false, null]])
		rows.append(["as a node of the Screen FX pack", [told.get("type"), told.get("hint"), told.get("hint_string")], [TYPE_OBJECT, PROPERTY_HINT_NODE_TYPE, "ScreenFx"]])
		rows.append(["shown and saved", int(told.get("usage", 0)) & PROPERTY_USAGE_DEFAULT, PROPERTY_USAGE_DEFAULT])
		node.free()
	return SUPPORT.pins(P, rows)


static func _the_shader_and_the_rows() -> bool:
	var declared: PackedStringArray = PackedStringArray()
	for uniform: Dictionary in (load(SHADER) as Shader).get_shader_uniform_list():
		declared.append(str(uniform.get("name", "")))
	var missing: PackedStringArray = PackedStringArray()
	for dial: String in PULSED:
		if not declared.has(dial):
			missing.append(dial)
	var source: String = FileAccess.get_file_as_string(SCRIPT)
	var rows: Array = [["the one shader declares every pulsed dial", ",".join(missing), ""]]
	for template: String in ["pulse_blur({amount}, {seconds}, {real_time})",
			"pulse_directional_blur({amount}, {angle}, {seconds}, {real_time})",
			"pulse_motion_blur({amount}, {longest}, {seconds}, {real_time})",
			"pulse_radial_blur({amount}, {from}, {seconds}, {real_time})",
			"pulse_invert({amount}, {seconds}, {real_time})"]:
		rows.append(["the row for " + template.get_slice("(", 0),
			source.contains("@ace_codegen_template(\"$ScreenFx.%s\")" % template), true])
	return SUPPORT.pins(P, rows)


static func _on_a_running_tree() -> bool:
	var output: Array = []
	OS.execute(OS.get_executable_path(), PackedStringArray(["--headless", "--audio-driver", "Dummy", "--fixed-fps", "144", "--path",
		ProjectSettings.globalize_path("res://"), "--script", PROBE]), output, true)
	var result: String = ""
	var wrong: PackedStringArray = PackedStringArray()
	for line: String in "\n".join(output).split("\n"):
		if line.begins_with("screen_fx_probe checks="):
			result = line.strip_edges()
		elif line.begins_with("screen_fx_probe failed: ") or line.contains("SCRIPT ERROR") or line.contains("is already connected"):
			wrong.append(line.strip_edges())
	return SUPPORT.pins(P, [
		["the effects play, follow and end on a running tree", "\n".join(wrong), ""],
		["and every case was looked at", result, "screen_fx_probe checks=%d fails=0" % PROBE_CHECKS],
	])


static func _a_layer() -> Node:
	var layer: Node = (load(SCENE) as PackedScene).instantiate()
	layer._rect = layer.get_node("Screen") as ColorRect
	layer._screen = (layer._rect.material as ShaderMaterial).duplicate() as ShaderMaterial
	layer._rect.material = layer._screen
	for dial: String in layer.AT_REST:
		layer._screen.set_shader_parameter(dial, 0.0)
	return layer


static func _pulse_all(layer: Node) -> void:
	layer.pulse_blur(2.0, 0.3)
	layer.pulse_directional_blur(12.0, 30.0, 0.25)
	layer.pulse_motion_blur(1.0, 24.0, 0.6)
	layer.pulse_radial_blur(0.08, null, 0.3)
	layer.pulse_invert(1.0, 0.08)


static func _dial(layer: Node, dial: String) -> float:
	return snappedf(float(layer._screen.get_shader_parameter(dial)), 0.001)


static func _pulsed(layer: Node) -> String:
	var held: PackedStringArray = PackedStringArray()
	for dial: String in PULSED:
		held.append(str(_dial(layer, dial)).trim_suffix(".0"))
	return " ".join(held)


## What the condition says and whether the rectangle is shown.
static func _running(layer: Node) -> String:
	return "%s %s" % [layer.screen_effect_is_running(), layer._rect.visible]


static func _put_back(key: String, was: Variant) -> void:
	if was == null:
		Engine.remove_meta(key)
	else:
		Engine.set_meta(key, was)

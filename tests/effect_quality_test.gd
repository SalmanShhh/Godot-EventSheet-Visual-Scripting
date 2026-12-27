# Godot EventSheets - lighter screen effects as a graphics setting: the row, the setting it goes with and what follows it.
#
# What needs a running tree (a change in the middle of an effect, a layer that was away) is asked by screen_fx_probe.gd,
# which screen_fx_dials_test starts. What the effects look like is asked by screen_fx_pictures_probe.gd, by hand.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "effect_quality_test"

const SCREEN_FX := "res://eventsheet_addons/screen_fx/screen_fx.gd"
const SCENE := "res://eventsheet_addons/screen_fx/screen_fx.tscn"
const JUICE: PackedStringArray = ["res://eventsheet_addons/juice/juice_behavior.gd", "res://eventsheet_addons/juice_3d/juice_3d_behavior.gd"]
const SETTINGS := "res://eventsheet_addons/game_settings/game_settings_addon.gd"
const META := &"effect_quality"


static func run() -> bool:
	var was: Variant = Engine.get_meta(META) if Engine.has_meta(META) else null
	Engine.remove_meta(META)
	var passed: bool = _the_row()
	passed = _the_layer_follows() and passed
	passed = _juice_follows_without_screen_fx() and passed
	passed = _it_is_an_ordinary_setting() and passed
	passed = _new_presets_only() and passed
	Engine.remove_meta(META)
	if was != null:
		Engine.set_meta(META, was)
	return passed


static func _the_row() -> bool:
	var row: ACEDefinition = null
	for definition: ACEDefinition in EventSheetACEGenerator.new().generate_from_script(load(SCREEN_FX)):
		if definition.id == "method:set_effect_quality":
			row = definition
	if row == null:
		return SUPPORT.check(P, "the row is there", false, true)
	var ids: Array = row.parameters.map(func(entry: Dictionary) -> String: return str(entry.get("id", "")))
	var line: String = "ScreenFx.set_effect_quality(ScreenFx.EffectQuality.LIGHTER)"
	var source: String = "extends Node\n\n\nfunc _ready() -> void:\n\t%s\n" % line
	var action: Resource = null
	for event: Variant in SUPPORT.reopen(source).events:
		if event is EventRow:
			action = (event as EventRow).actions[0]
	return SUPPORT.pins(P, [
		["the row asks for the quality and for no node", ids, ["quality"]],
		["and says the choice in a word", ACEDefinition.display_value_for(row.parameters[0], "ScreenFx.EffectQuality.LIGHTER"), "Lighter"],
		["and is one plain typed line", str(row.metadata.get("codegen_template", "")), "ScreenFx.set_effect_quality({quality})"],
		["that line reopens as the row", "no row" if action == null else str(action.get("ace_id")), "method:set_effect_quality"],
		["and is written back as it was", SUPPORT.reemit(source, SUPPORT.own_path("effect_quality_reemit.gd")), source],
	])


static func _the_layer_follows() -> bool:
	var layer: Node = _a_layer()
	var own: Shader = layer._screen.shader
	layer.add_post_effect("bloom", "", 0.5)
	layer.chromatic_pulse(0.5, 0.0)
	layer._set_dial("chromatic", 0.5)
	var rows: Array = [["with nothing chosen the layer keeps its shader", [layer._screen.shader == own, _bloom(layer)], [true, false]]]
	Engine.set_meta(META, 0)
	layer.follow_effect_quality()
	rows.append(["and with Full too", [layer._screen.shader == own, layer._lighter_shader, _bloom(layer)], [true, null, false]])
	Engine.set_meta(META, 1)
	layer.follow_effect_quality()
	rows.append(["Lighter changes both", [_softens(layer._screen.shader), _bloom(layer)], [false, true]])
	rows.append(["and no dial", layer._screen.get_shader_parameter("chromatic"), 0.5])
	layer.blur(2.0, 0.0)
	rows.append(["a held Blur keeps the full shader", layer._screen.shader == own, true])
	layer.clear_screen_effects()
	rows.append(["until it is cleared", _softens(layer._screen.shader), false])
	# A shader of the project's own on the rectangle is the one that is worn, in both qualities.
	var theirs: Shader = Shader.new()
	theirs.code = own.code.replace("0.05;", "0.06;")
	layer._screen.shader = theirs
	layer.follow_effect_quality()
	rows.append(["a shader of the project's own is made lighter itself", layer._screen.shader.code.contains("0.06;") and not _softens(layer._screen.shader), true])
	Engine.set_meta(META, 0)
	layer.follow_effect_quality()
	rows.append(["and is the one that comes back", layer._screen.shader == theirs, true])
	for word: String in ["ghosting", "glitch", "see as", "correct colours", "vignette"]:
		Engine.set_meta(META, 0)
		layer.clear_look()
		layer.add_post_effect(word, "", 0.7)
		var before: Array = _wears(layer)
		Engine.set_meta(META, 1)
		layer.follow_effect_quality()
		rows.append(["%s is the same in both" % word, _wears(layer), before])
	layer.free()
	Engine.remove_meta(META)
	return SUPPORT.pins(P, rows)


static func _juice_follows_without_screen_fx() -> bool:
	var rows: Array = []
	for path: String in JUICE:
		var juice: Node = (load(path) as GDScript).new()
		juice.follow_effect_quality()
		juice._fx_material = ShaderMaterial.new()
		juice._fx_material.shader = Shader.new()
		juice.follow_effect_quality()
		rows.append(["%s is full when nobody chose" % path.get_file(), juice._fx_material.shader.code, juice._FX_SHADER])
		Engine.set_meta(META, 1)
		juice.follow_effect_quality()
		rows.append(["and lighter when the game did", _softens(juice._fx_material.shader), false])
		Engine.remove_meta(META)
		juice.free()
	return SUPPORT.pins(P, rows)


## Declared, changed by a preset, saved and loaded like msaa beside it.
static func _it_is_an_ordinary_setting() -> bool:
	var file: String = SUPPORT.own_path("effect_quality_settings.cfg")
	var settings: Node = _declared(file)
	var announced: Array = []
	settings.setting_changed.connect(func(named: String, value: Variant) -> void: announced.append([named, value]))
	var low: Resource = (load("res://eventsheet_addons/quality_preset_resource/quality_preset.gd") as GDScript).new()
	low.values = {"effect_quality": "Lighter"}
	settings.apply_quality(low)
	settings.save_all_settings()
	var later: Node = _declared(file)
	later.load_all_settings()
	var page: VBoxContainer = VBoxContainer.new()
	later.build_settings_page(page, "Video")
	var picker: OptionButton = page.find_child("effect_quality", true, false) as OptionButton
	var rows: Array = [
		["a preset changes it like any other setting", announced, [["effect_quality", "Lighter"]]],
		["it is there after a restart", later.setting_value("effect_quality"), "Lighter"],
		["and shown in the options menu", [picker.item_count, picker.get_item_text(picker.selected)], [2, "Lighter"]],
	]
	# The default a phone gets, which is declared before the file is read.
	var on_a_phone: Node = _declared(SUPPORT.own_path("effect_quality_nothing_saved.cfg"))
	on_a_phone.declare_setting("effect_quality", "Lighter", "choice", "Full|Lighter", "Video")
	rows.append(["a phone can start lighter", on_a_phone.setting_value("effect_quality"), "Lighter"])
	on_a_phone.settings_file = _full_was_saved()
	on_a_phone.load_all_settings()
	rows.append(["and what the player saved wins", on_a_phone.setting_value("effect_quality"), "Full"])
	on_a_phone.free()
	page.free()
	settings.free()
	later.free()
	return SUPPORT.pins(P, rows)


static func _full_was_saved() -> String:
	var file: String = SUPPORT.own_path("effect_quality_full_saved.cfg")
	var settings: Node = _declared(file)
	settings.set_setting("effect_quality", "Lighter")
	settings.set_setting("effect_quality", "Full")
	settings.save_all_settings()
	settings.free()
	return file


static func _declared(file: String) -> Node:
	var settings: Node = (load(SETTINGS) as GDScript).new()
	settings.settings_file = file
	settings.declare_setting("effect_quality", "Full", "choice", "Full|Lighter", "Video")
	return settings


## The three presets a new project starts with answer for it, and the files a project has stay as they are.
static func _new_presets_only() -> bool:
	var starters: Dictionary = {}
	for starter: Dictionary in EventSheetQualityPresets.STARTER_PRESETS:
		starters[starter["word"]] = starter["values"].get("effect_quality")
	var before: PackedStringArray = _preset_bytes()
	var problem: String = EventSheetQualityPresets.write_starter_presets()
	return SUPPORT.pins(P, [
		["Low is lighter, the others are full", starters, {"Low": "Lighter", "Medium": "Full", "High": "Full"}],
		["presets that are there are not written again", [problem, _preset_bytes()], ["", before]],
	])


static func _preset_bytes() -> PackedStringArray:
	var held: PackedStringArray = PackedStringArray()
	for path: String in EventSheetQualityPresets.preset_paths():
		held.append(path + FileAccess.get_md5(path))
	return held


static func _softens(shader: Shader) -> bool:
	return shader.code.contains("filter_linear_mipmap")


static func _bloom(layer: Node) -> bool:
	return layer._stack[0].rect.material.get_shader_parameter("lighter")


## The shader and every dial of the first entry.
static func _wears(layer: Node) -> Array:
	var worn: ShaderMaterial = layer._stack[0].rect.material
	var held: Array = [worn.shader.resource_path]
	for uniform: Dictionary in worn.shader.get_shader_uniform_list():
		held.append(worn.get_shader_parameter(str(uniform["name"])))
	return held


static func _a_layer() -> Node:
	var layer: Node = (load(SCENE) as PackedScene).instantiate()
	layer._rect = layer.get_node("Screen") as ColorRect
	layer._screen = (layer._rect.material as ShaderMaterial).duplicate() as ShaderMaterial
	layer._rect.material = layer._screen
	for dial: String in layer.AT_REST:
		layer._screen.set_shader_parameter(dial, layer.AT_REST[dial])
	return layer

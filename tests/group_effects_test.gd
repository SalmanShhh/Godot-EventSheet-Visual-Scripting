# Godot EventSheets - the ready-made materials for some 2D objects only: what each file says about itself.
#
# A Godot user, the Inspector, the effect rows and the Doctor all read these files, so what is asked here is what they
# are told: a material that shows its effect as soon as it is put on a CanvasGroup, dials with words, and no warning
# about a node that is doing its work. That the picture is right is asked by group_effects_pictures_probe.gd, which
# needs a window.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "group_effects_test"
const BUILDER := preload("res://tools/pack_builders/screen_fx.gd")
const FILES := "res://eventsheet_addons/screen_fx/group_%s"
## Each effect with the dials it has besides strength.
const EFFECTS: Dictionary = {"blur": ["blur_size"], "pixelate": ["pixel_size"], "desaturate": [], "dither": ["levels", "dot_size"]}


static func run() -> bool:
	var passed: bool = _what_each_file_is()
	passed = _the_rows_and_the_doctor_read_them() and passed
	passed = _the_guide_starts_every_level_plain() and passed
	return passed


static func _what_each_file_is() -> bool:
	var rows: Array = []
	for effect: String in EFFECTS:
		var worn: ShaderMaterial = load(FILES % effect + ".tres") as ShaderMaterial
		var shader_path: String = FILES % effect + ".gdshader"
		rows.append(["%s is a material with its own shader" % effect, worn.shader.resource_path, shader_path])
		# Godot's Quick Load in the Inspector lists no resource without a uid.
		rows.append(["%s is found by Quick Load" % effect,
			FileAccess.get_file_as_string(FILES % effect + ".tres").get_slice("\n", 0).get_slice("uid=\"", 1).get_slice("\"", 0),
			BUILDER.GROUP_MATERIAL_UIDS["group_%s.tres" % effect]])
		var dials: Array = []
		var silent: Array = []
		for dial: Dictionary in EventForgeShaderUniforms.for_shader(shader_path):
			if str(dial["name"]) == "group_picture":
				continue
			dials.append(str(dial["name"]))
			if str(dial.get("about", "")).is_empty():
				silent.append(str(dial["name"]))
		rows.append(["%s has a strength first, then its own dials" % effect, dials, ["strength"] + EFFECTS[effect]])
		rows.append(["%s has words for every dial" % effect, silent, []])
		rows.append(["%s shows as soon as it is put on" % effect,
			str(EventForgeShaderUniforms.find(shader_path, "strength").get("default", "")), "1.0"])
	return SUPPORT.pins(P, rows)


## A scene with a group and a full-screen rectangle that wear the same file, both as they come.
static func _the_rows_and_the_doctor_read_them() -> bool:
	var path: String = SUPPORT.own_path("group_effects_scene.tscn")
	var scene: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	scene.store_string("\n".join(["[gd_scene load_steps=2 format=3]", "",
		"[ext_resource type=\"Material\" path=\"res://eventsheet_addons/screen_fx/group_blur.tres\" id=\"1\"]", "",
		"[node name=\"Level\" type=\"Node2D\"]", "",
		"[node name=\"FarAway\" type=\"CanvasGroup\" parent=\".\"]", "material = ExtResource(\"1\")", "",
		"[node name=\"Full\" type=\"ColorRect\" parent=\".\"]", "material = ExtResource(\"1\")", ""]))
	scene.close()
	EventSheetSceneEffects.clear_cache()
	var shaders: Array = EventSheetSceneEffects.for_scene(path).map(func(worn: Dictionary) -> String:
		return "%s %s" % [worn["name"], str(worn["shader_path"]).get_file()])
	var said: Array = EventSheetEffectFindings.idle_screen_effects(path).map(func(worn: Dictionary) -> String: return str(worn["name"]))
	EventSheetSceneEffects.clear_cache()
	DirAccess.remove_absolute(path)
	return SUPPORT.pins(P, [
		["the effect rows find the shader of the group", shaders, ["FarAway group_blur.gdshader", "Full group_blur.gdshader"]],
		["a CanvasGroup reads its own picture, so only the rectangle covers the screen for nothing", said, ["Full"]]
	])


## The material file starts at 1 and keeps the last value of the level before, so the guide's example has to put it to 0
## itself. A level with the guide's own lines is started here after one that ended with the effect on.
static func _the_guide_starts_every_level_plain() -> bool:
	var guide: String = FileAccess.get_file_as_string("res://docs/Addons/Screen-FX.md").replace("\r", "")
	var part: String = guide.get_slice("\n## Put an effect on some objects only\n", 1).get_slice("\n## ", 0)
	var written: GDScript = GDScript.new()
	written.source_code = "extends Node2D\n\n\n" + part.get_slice("```gdscript\n", 1).get_slice("```", 0)
	var compiles: bool = part.contains("func _ready()") and written.reload() == OK
	var file: ShaderMaterial = load(FILES % "blur" + ".tres")
	file.set_shader_parameter(&"strength", 1.0)
	if compiles:
		var level: Node = written.new()
		var group: CanvasGroup = CanvasGroup.new()
		group.name = "FarAway"
		group.material = file
		level.add_child(group)
		level.call("_ready")
		level.free()
	var starts_at: Variant = file.get_shader_parameter(&"strength")
	file.set_shader_parameter(&"strength", null)
	return SUPPORT.pins(P, [
		["the guide's example compiles", compiles, true],
		["and starts a level with the effect off", starts_at, 0.0],
		["Make Unique comes before the first dial is turned, or the pack's own file changes",
			part.find("**Make Unique**") in range(0, part.find("**Turn it from a sheet**")) and not part.contains("in the material first"), true],
		["and Y Sort on the group is named with the limits", part.contains("Y Sort Enabled on the CanvasGroup itself"), true],
		["its rows do the same first", part.find("FarAway: Set effect.strength to 0") in range(0, part.find("FarAway: Fade effect.strength")), true],
	])

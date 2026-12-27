# Pack builder - retro_3d (one pack per file; run via tools/build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## Retro 3D: the look of the first 3D consoles on a model somebody already has.
##
## The look is four small shaders over one shared include. They are four because what sets them apart
## (both sides drawn, seen through) is a render mode, which no uniform can switch. The behaviour picks
## one for every surface of the model, hands it the texture and colour of the material it stands in
## for, and gives the old materials back when it is switched off.
##
## Two look files ship beside them: a screen look (32 levels of dither, scanlines at strength 0) for the Use
## Look row of Screen FX, and an Environment with near fog, which any WorldEnvironment can wear.
static func build() -> bool:
	var src: Lib.PackSource = Lib.pack_from_source("retro_3d", "Node3D", "Retro3DBehavior",
		"Gives a model the look of the first 3D consoles: its corners wobble as it moves, its textures bend and show their pixels, and light falls on corners instead of pixels. Put it under a model, or under the root of a level. The model keeps its textures and colours, its files are not changed, and Retro Enabled off gives it its own materials back.",
		Lib.manifest().behavior().category("Retro 3D").tags(["3d", "effects", "shader", "visual"]).expose_all_verbs_on_a_node())
	# The screen look beside the shaders is a Screen Look Resource, so adding the pack brings that class along.
	src.sheet.addon_requires = PackedStringArray(["ScreenLookResource"])
	src.note("Retro 3D: put this under a 3D model, or under the root of a level, and everything in it wears the look of the first 3D consoles while the game runs. Wobble, Grid Height and Warp are the dials, and Pulse Wobble shakes the corners for a moment. The four shaders beside this pack also work alone, as the shader of a ShaderMaterial. Two look files go with them: retro_3d_screen_look.tres for Use Look and retro_3d_world_look.tres for the environment of a WorldEnvironment. This pack is an event sheet - extend it by editing it.")
	src.block("block_1")
	src.on_ready()
	# The shaders first: the pack loads them by path. The two look files are plain data nothing here loads.
	return Lib.ship_files("retro_3d", "res://eventsheet_addons/retro_3d/retro_3d_behavior", ["gdshader", "gdshaderinc", "tres"]) \
		and Lib.publish(src, "res://eventsheet_addons/retro_3d/retro_3d_behavior")

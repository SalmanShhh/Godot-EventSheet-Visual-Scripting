# Godot EventSheets - the Retro 3D pack: what it puts on a model, and that it gives everything back.
#
# The pictures need a graphics card and are not pinned here. What is pinned is what decides them: which
# of the four shaders a surface gets, the texture and colour it carries over, that the mesh the surface
# came from is never written to, and that two copies of one model share no material.
@tool
class_name Retro3DPackTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "retro_3d_pack_test"
const PACK := "res://eventsheet_addons/retro_3d/retro_3d_behavior.gd"


static func run() -> bool:
	var ok: bool = true
	ok = _a_model_wears_the_look_and_gets_its_own_back() and ok
	ok = _what_it_cannot_stand_in_for_is_left_alone() and ok
	ok = _many_meshes_and_grids() and ok
	ok = _two_copies_share_nothing() and ok
	ok = _the_two_look_files() and ok
	return ok


## A box surface wearing `material`, added to `mesh`.
static func _add_surface(mesh: ArrayMesh, material: Material) -> void:
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


static func _material(colour: Color, transparency: BaseMaterial3D.Transparency, cull: BaseMaterial3D.CullMode) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.transparency = transparency
	material.cull_mode = cull
	return material


## The behaviour with `model` as its host. The runner has no scene tree, so it is dressed by hand.
static func _behaviour_on(model: Node3D) -> Node:
	var behaviour: Node = (load(PACK) as GDScript).new()
	behaviour.set("host", model)
	behaviour.call("_dress")
	return behaviour


static func _shader_of(material: Material) -> String:
	return (material as ShaderMaterial).shader.resource_path.get_file() if material is ShaderMaterial else str(material)


static func _dial(material: Material, dial: String) -> Variant:
	return (material as ShaderMaterial).get_shader_parameter(dial) if material is ShaderMaterial else null


static func _a_model_wears_the_look_and_gets_its_own_back() -> bool:
	var picture: PlaceholderTexture2D = PlaceholderTexture2D.new()
	var solid: StandardMaterial3D = _material(Color.CORAL, BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.CULL_BACK)
	solid.albedo_texture = picture
	solid.uv1_scale = Vector3(2.0, 3.0, 1.0)
	var leaf: StandardMaterial3D = _material(Color.GREEN, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.CULL_DISABLED)
	leaf.alpha_scissor_threshold = 0.4
	var glass: StandardMaterial3D = _material(Color(0.0, 1.0, 1.0, 0.5), BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.CULL_BACK)
	var hair: StandardMaterial3D = _material(Color.BROWN, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, BaseMaterial3D.CULL_DISABLED)
	hair.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh: ArrayMesh = ArrayMesh.new()
	for material: Material in [solid, leaf, glass, hair, null]:
		_add_surface(mesh, material)
	var model: Node3D = Node3D.new()
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = mesh
	model.add_child(body)
	var before: StandardMaterial3D = StandardMaterial3D.new()
	body.set_surface_override_material(1, leaf)
	var behaviour: Node = _behaviour_on(model)
	var worn: Array[Material] = []
	for surface: int in mesh.get_surface_count():
		worn.append(body.get_surface_override_material(surface))
	var ok: bool = SUPPORT.pins(P, [
		["an ordinary surface", _shader_of(worn[0]), "retro_3d.gdshader"],
		["a leaf", _shader_of(worn[1]), "retro_3d_double_sided.gdshader"],
		["glass", _shader_of(worn[2]), "retro_3d_see_through.gdshader"],
		["hair", _shader_of(worn[3]), "retro_3d_see_through_double_sided.gdshader"],
		["a surface with no material", _shader_of(worn[4]), "retro_3d.gdshader"],
		["the texture comes along", _dial(worn[0], "albedo_texture"), picture],
		["the colour comes along", _dial(worn[0], "albedo_color"), Color.CORAL],
		["how often the texture repeats comes along", _dial(worn[0], "uv1_scale"), Vector3(2.0, 3.0, 1.0)],
		["the holes of a leaf stay as big", snappedf(float(_dial(worn[1], "alpha_scissor_threshold")), 0.01), 0.4],
		["a surface without light stays without", _dial(worn[3], "unshaded"), true],
		["and one with light keeps it", _dial(worn[0], "unshaded"), false],
		["the mesh keeps its own material", mesh.surface_get_material(0), solid],
	])
	behaviour.set("wobble", 0.5)
	ok = SUPPORT.check(P, "a dial reaches every surface",
		[_dial(worn[0], "wobble"), _dial(worn[4], "wobble")], [0.5, 0.5]) and ok
	behaviour.set("_pulse", 6.0)
	behaviour.set("wobble", 0.25)
	ok = SUPPORT.check(P, "a pulse is added to the dial", _dial(worn[0], "wobble"), 6.25) and ok
	behaviour.set("_pulse", 0.0)
	ok = SUPPORT.check(P, "and ends on the dial as it is by then", _dial(worn[0], "wobble"), 0.25) and ok
	body.set_surface_override_material(2, before)
	behaviour.call("_undress")
	ok = SUPPORT.pins(P, [
		["off: the surface has no material of its own again", body.get_surface_override_material(0), null],
		["off: the one that had its own has it back", body.get_surface_override_material(1), leaf],
		["off: what the game put there meanwhile stays", body.get_surface_override_material(2), before],
	]) and ok
	behaviour.free()
	model.free()
	return ok


## Materials that do what the four shaders do not: replaced, they would look wrong, so they stay.
static func _what_it_cannot_stand_in_for_is_left_alone() -> bool:
	var own_shader: ShaderMaterial = ShaderMaterial.new()
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var outline: StandardMaterial3D = StandardMaterial3D.new()
	outline.cull_mode = BaseMaterial3D.CULL_FRONT
	var facing: StandardMaterial3D = StandardMaterial3D.new()
	facing.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var projected: StandardMaterial3D = StandardMaterial3D.new()
	projected.uv1_triplanar = true
	var ok: bool = true
	for row: Array in [["a shader of the game", own_shader], ["glow", glow], ["an outline hull", outline],
			["a billboard", facing], ["a texture projected from the sides", projected]]:
		var body: MeshInstance3D = MeshInstance3D.new()
		body.mesh = BoxMesh.new()
		body.material_override = row[1] as Material
		var behaviour: Node = _behaviour_on(body)
		ok = SUPPORT.check(P, "%s stays" % row[0], body.material_override, row[1]) and ok
		behaviour.free()
		body.free()
	return ok


## A MultiMesh and a GridMap take their materials from the mesh, so they get a copy of it.
static func _many_meshes_and_grids() -> bool:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.material = _material(Color.RED, BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.CULL_BACK)
	var level: Node3D = Node3D.new()
	var many: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.instance_count = 3
	multimesh.mesh = mesh
	many.multimesh = multimesh
	level.add_child(many)
	var grid: GridMap = GridMap.new()
	var library: MeshLibrary = MeshLibrary.new()
	library.create_item(4)
	library.set_item_mesh(4, mesh)
	library.create_item(5)
	grid.mesh_library = library
	level.add_child(grid)
	var behaviour: Node = _behaviour_on(level)
	var ok: bool = SUPPORT.pins(P, [
		["the MultiMesh wears it", _shader_of(many.multimesh.mesh.surface_get_material(0)), "retro_3d.gdshader"],
		["with as many instances", many.multimesh.instance_count, 3],
		["the GridMap wears it", _shader_of(grid.mesh_library.get_item_mesh(4).surface_get_material(0)), "retro_3d.gdshader"],
		["both share one material, as they did", many.multimesh.mesh.surface_get_material(0) == grid.mesh_library.get_item_mesh(4).surface_get_material(0), true],
		["the mesh they came from is untouched", mesh.material is StandardMaterial3D, true],
	])
	behaviour.call("_undress")
	ok = SUPPORT.pins(P, [
		["the MultiMesh is back", many.multimesh, multimesh],
		["the mesh library is back", grid.mesh_library, library],
	]) and ok
	behaviour.free()
	level.free()
	return ok


## Two copies of one model: a pulse on the first must not move the second.
static func _two_copies_share_nothing() -> bool:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.material = StandardMaterial3D.new()
	var first: MeshInstance3D = MeshInstance3D.new()
	var second: MeshInstance3D = MeshInstance3D.new()
	first.mesh = mesh
	second.mesh = mesh
	var on_first: Node = _behaviour_on(first)
	var on_second: Node = _behaviour_on(second)
	on_first.set("_pulse", 6.0)
	var ok: bool = SUPPORT.pins(P, [
		["the pulsed copy", _dial(first.get_surface_override_material(0), "wobble"), 7.0],
		["the other one", _dial(second.get_surface_override_material(0), "wobble"), 1.0],
	])
	for node: Node in [on_first, on_second, first, second]:
		node.free()
	return ok


## The screen look names effects and dials the post stack has, and the world look fades into its background.
static func _the_two_look_files() -> bool:
	var folder: String = PACK.get_base_dir()
	var rows: Array = (load(folder + "/retro_3d_screen_look.tres") as Resource).get("rows")
	var ok: bool = SUPPORT.check(P, "the screen look: dither on, scanlines waiting",
		rows.map(func(row: Dictionary) -> Array: return [row["effect"], row["strength"]]), [["dither", 1.0], ["scanlines", 0.0]])
	var unknown: PackedStringArray = PackedStringArray()
	for row: Dictionary in rows:
		var shader: Shader = load("res://eventsheet_addons/screen_fx/post_%s.gdshader" % row["effect"]) as Shader
		var dials: Array = shader.get_shader_uniform_list().map(func(uniform: Dictionary) -> String: return uniform["name"])
		for dial: String in row["params"]:
			if not dials.has(dial):
				unknown.append("%s %s" % [row["effect"], dial])
	ok = SUPPORT.check(P, "every dial of it is one its shader has", unknown, PackedStringArray()) and ok
	# A line of one pixel falls between the pixels of a picture 240 high and is not seen. Three pixels a line are.
	ok = SUPPORT.check(P, "a scanline has three pixels at 240 lines", 240.0 / float(rows[1]["params"]["line_count"]), 3.0) and ok
	var world: Environment = load(folder + "/retro_3d_world_look.tres") as Environment
	return SUPPORT.pins(P, [
		["the world look has fog", world.fog_enabled, true],
		["that begins close by", [world.fog_mode, world.fog_depth_begin, world.fog_depth_end], [Environment.FOG_MODE_DEPTH, 4.0, 18.0]],
		["and ends in the background", world.fog_light_color, world.background_color],
		["without glow", world.glow_enabled, false],
		["adding the pack brings the class the screen look is made of", EventSheetPackLibrary.needs("retro_3d"), PackedStringArray(["screen_look_resource"])],
	]) and ok

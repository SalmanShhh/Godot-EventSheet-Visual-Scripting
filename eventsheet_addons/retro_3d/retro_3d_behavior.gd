# @ace_tags(3d, effects, shader, visual)
# @ace_category("Retro 3D")
# @ace_expose_all(node)
# @ace_requires(ScreenLookResource)
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/retro_3d/icon.svg")
class_name Retro3DBehavior
extends Node
## Gives a model the look of the first 3D consoles: its corners wobble as it moves, its textures bend and show their pixels, and light falls on corners instead of pixels. Put it under a model, or under the root of a level. The model keeps its textures and colours, its files are not changed, and Retro Enabled off gives it its own materials back.

# @ace_hidden
## The node this behavior acts on. Empty: its parent.
@export var acts_on: Node3D = null

## The node this behavior acts on (Acts on, or else its parent). Required host: Node3D.
var host: Node3D = null

func _enter_tree() -> void:
	host = acts_on if acts_on != null else get_parent() as Node3D
	if host == null:
		push_warning("Retro3D Behavior needs a Node3D: put it under one, or set Acts on. This one is at " + str(get_path()) + ".")

## The shader of an ordinary surface, with holes cut out where its texture has them.
const SOLID: Shader = preload("res://eventsheet_addons/retro_3d/retro_3d.gdshader")
## The same for a surface drawn from both sides, such as a leaf.
const SOLID_DOUBLE_SIDED: Shader = preload("res://eventsheet_addons/retro_3d/retro_3d_double_sided.gdshader")
## The shader of glass, water and other surfaces you see through.
const SEE_THROUGH: Shader = preload("res://eventsheet_addons/retro_3d/retro_3d_see_through.gdshader")
## The same for a surface drawn from both sides.
const SEE_THROUGH_DOUBLE_SIDED: Shader = preload("res://eventsheet_addons/retro_3d/retro_3d_see_through_double_sided.gdshader")
## The properties of a StandardMaterial3D the shaders have under the same name.
const COPIED_PROPERTIES: PackedStringArray = [
	"albedo_color", "albedo_texture", "uv1_scale", "uv1_offset", "vertex_color_use_as_albedo", "vertex_color_is_srgb"
]
## Metadata of a node that wears the look: who put it on and what it wore before. duplicate() copies it, so a copy knows its own materials.
const WORN: StringName = &"retro_3d"

## Off gives the model its own materials back. Off and on again also takes in meshes that were added since.
@export var retro_enabled: bool = true:
	set(value):
		retro_enabled = value
		if is_node_ready():
			_dress()
## How far the corners of the model jump onto the screen grid as it moves. 0 is off, 1 is right on the grid.
@export_range(0.0, 1.0, 0.01) var wobble: float = 1.0:
	set(value):
		wobble = value
		_set_dial("wobble", wobble + _pulse)
## Lines of the screen grid from top to bottom. Fewer lines wobble more.
@export_range(60, 1080, 1) var grid_height: int = 240:
	set(value):
		grid_height = value
		_set_dial("grid_height", grid_height)
## How much textures bend on surfaces seen at an angle. 0 is off.
@export_range(0.0, 1.0, 0.01) var warp: float = 1.0:
	set(value):
		warp = value
		_set_dial("warp", warp)

## The retro material made for each material of the model. This model's own, so its dials move no other model.
var _retro_materials: Dictionary = {}
## The nodes this behavior has put the look on.
var _dressed: Array = []
## What a pulse adds to the wobble right now.
var _pulse: float = 0.0:
	set(value):
		_pulse = value
		_set_dial("wobble", wobble + _pulse)
## The pulse that is running, or null.
var _pulse_tween: Tween = null
## The node the behavior acts on and every node below it.
func _model_nodes() -> Array[Node]:
	var nodes: Array[Node] = []
	if is_instance_valid(host):
		nodes.append(host)
		nodes.append_array(host.find_children("*", "", true, false))
	return nodes
## A copy of a mesh that wears the retro materials, for the nodes that take their materials from the mesh alone.
func _retro_mesh(mesh: Mesh) -> Mesh:
	var copy: Mesh = mesh.duplicate()
	for surface: int in copy.get_surface_count():
		copy.surface_set_material(surface, _retro_material(copy.surface_get_material(surface)))
	return copy
## The retro material for a material of the model. One it cannot stand in for is handed back as it is.
func _retro_material(material: Material) -> Material:
	if _retro_materials.has(material):
		return _retro_materials[material]
	var base: BaseMaterial3D = StandardMaterial3D.new() if material == null else material as BaseMaterial3D
	if base == null or base.cull_mode == BaseMaterial3D.CULL_FRONT or base.blend_mode != BaseMaterial3D.BLEND_MODE_MIX \
			or base.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or base.uv1_triplanar or base.grow:
		return material
	var retro: ShaderMaterial = ShaderMaterial.new()
	var double_sided: bool = base.cull_mode == BaseMaterial3D.CULL_DISABLED
	if base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
		retro.shader = SEE_THROUGH_DOUBLE_SIDED if double_sided else SEE_THROUGH
	else:
		retro.shader = SOLID_DOUBLE_SIDED if double_sided else SOLID
	for property: String in COPIED_PROPERTIES:
		retro.set_shader_parameter(property, base.get(property))
	retro.set_shader_parameter("unshaded", base.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)
	if base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		retro.set_shader_parameter("alpha_scissor_threshold", base.alpha_scissor_threshold)
	elif base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
		retro.set_shader_parameter("alpha_scissor_threshold", 0.5)
	# A layer drawn over the surface wobbles with it. An outline is handed back as it is, and stays around it.
	if base.next_pass != null:
		retro.next_pass = _retro_material(base.next_pass)
	retro.render_priority = base.render_priority
	retro.set_shader_parameter("wobble", wobble + _pulse)
	retro.set_shader_parameter("grid_height", grid_height)
	retro.set_shader_parameter("warp", warp)
	_retro_materials[material] = retro
	return retro

func _ready() -> void:
	_dress()

func _exit_tree() -> void:
	_undress()
	# A model that is only taken out of the scene for a while is dressed again when it comes back.
	request_ready()

## Puts the retro materials on the model, or only gives it its own back when Retro Enabled is off.
func _dress() -> void:
	# A copy of a dressed model still wears the look of the model it was copied from. That comes off first.
	_undress()
	if not retro_enabled:
		return
	for node: Node in _model_nodes():
		_dress_node(node)

## Gives the model its own materials back.
func _undress() -> void:
	# Those it dressed, wherever they are now, and the copies the game has made of them in the model since.
	for node: Variant in _dressed + _model_nodes():
		if is_instance_valid(node):
			_undress_node(node)
	_dressed.clear()
	_retro_materials.clear()

## Gives one node its own materials back, unless it wears the look of another behavior that covers it.
func _undress_node(node: Node) -> void:
	if not node.has_meta(WORN):
		return
	var worn: Dictionary = node.get_meta(WORN)
	var wearer: Retro3DBehavior = instance_from_id(worn["by"]) as Retro3DBehavior
	if wearer != null and wearer != self and is_instance_valid(wearer.host) \
			and (wearer.host == node or wearer.host.is_ancestor_of(node)):
		return
	for change: Array in worn["changes"]:
		# Left alone when the game has put something else there since.
		if node.get(change[0]) == change[2]:
			node.set(change[0], change[1])
	node.remove_meta(WORN)

## Puts the retro materials on one node. A mesh file is shared, so the node gets them, never the file.
func _dress_node(node: Node) -> void:
	# A model inside this one with a behavior of its own keeps that one's look.
	if node.has_meta(WORN):
		return
	if node is GeometryInstance3D and node.material_override != null:
		_change(node, "material_override", _retro_material(node.material_override))
	elif node is MeshInstance3D and node.mesh != null:
		for surface: int in node.mesh.get_surface_count():
			_change(node, "surface_material_override/%d" % surface, _retro_material(node.get_active_material(surface)))
	elif node is MultiMeshInstance3D and node.multimesh != null and node.multimesh.mesh != null:
		var multimesh: MultiMesh = node.multimesh.duplicate()
		multimesh.mesh = _retro_mesh(multimesh.mesh)
		_change(node, "multimesh", multimesh)
	elif node is GridMap and node.mesh_library != null:
		var library: MeshLibrary = node.mesh_library.duplicate()
		for item: int in library.get_item_list():
			if library.get_item_mesh(item) != null:
				library.set_item_mesh(item, _retro_mesh(library.get_item_mesh(item)))
		_change(node, "mesh_library", library)

## Sets a property of the model and remembers what it was, on the node itself, as [property, value before, value now].
func _change(node: Node, property: String, value: Variant) -> void:
	if not node.has_meta(WORN):
		node.set_meta(WORN, {"by": get_instance_id(), "changes": []})
		_dressed.append(node)
	node.get_meta(WORN)["changes"].append([property, node.get(property), value])
	node.set(property, value)

## Turns one dial on every retro material of the model.
func _set_dial(dial: String, value: float) -> void:
	for retro: ShaderMaterial in _retro_materials.values():
		retro.set_shader_parameter(dial, value)

# @ace_action
# @ace_featured
# @ace_name("Pulse Wobble")
# @ace_display_template("Pulse wobble by [b]{amount}[/b] for [b]{seconds}[/b] s")
# @ace_codegen_template("$Retro3DBehavior.pulse_wobble({amount}, {seconds})")
## Shakes the corners of the model off their places for a moment and lets them settle: a hit, a landing, an
## explosion near by. The amount is added to Wobble, so it shows on a model whose Wobble is 0 too.
func pulse_wobble(amount: float = 6.0, seconds: float = 0.4) -> void:
	if _pulse_tween != null:
		_pulse_tween.kill()
	_pulse = amount
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(self, "_pulse", 0.0, seconds)

# Retro 3D: put this under a 3D model, or under the root of a level, and everything in it wears the look of the first 3D consoles while the game runs. Wobble, Grid Height and Warp are the dials, and Pulse Wobble shakes the corners for a moment. The four shaders beside this pack also work alone, as the shader of a ShaderMaterial. Two look files go with them: retro_3d_screen_look.tres for Use Look and retro_3d_world_look.tres for the environment of a WorldEnvironment. This pack is an event sheet - extend it by editing it.

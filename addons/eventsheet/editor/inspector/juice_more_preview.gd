# Godot EventSheets - what the play buttons show for a Spring, a Slow One Object, an Animation Parameter and a
# Chromatic Shake card (editor-only, loaded by path from the world preview).
#
# Each of the four does in the editor what it does in the game, with the game's own numbers:
#
#   Spring               the value of the node is kicked and swings back the way the Spring node under it moves it.
#                        The Spring pack's script does not run in the editor, so its step is worked here from the
#                        Spring node's own settings. Without a Spring node nothing moves, as in the game.
#   Slow One Object      the animations and particles under the node play at the card's speed: what is moving in
#                        the editor slows.
#   Animation Parameter  the tree's parameter walks to the value and back, and the tree moves the scene.
#   Chromatic Shake      the split is drawn over the editor's own view by the Juice pack's own screen shader. It
#                        goes on the view, never into the scene. Without a Juice node beside the player nothing
#                        shows, as in the game.
#
# What a step writes is named by `watched` first, so the strip puts it back the way it puts every preview back.
#
# No class_name on purpose: Create Node lists every named class, and an editor-only helper has no business there.
@tool
extends RefCounted

const PREVIEW_PATH: String = "res://addons/eventsheet/editor/inspector/juice_preview.gd"

## The step a spring is worked in, in seconds.
const SPRING_STEP: float = 1.0 / 60.0
## The longest a preview waits for a spring to come to rest.
const SPRING_MOST_SECONDS: float = 4.0
## The values a spring can move.
const SPRING_TYPES: Array = [TYPE_FLOAT, TYPE_INT, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_COLOR]

## How fast the split's direction wanders, when the Juice node does not say.
const WANDER_RATE: float = 25.0
## How much of its amount a split along one angle loses to the wander, as the Juice node does it.
const ANGLE_WANDER: float = 0.35


static func _pack() -> Script:
	return load(PREVIEW_PATH).call("pack_script") as Script


## Every [object, property] a preview of this card may move.
static func watched(card: Dictionary, node: Node) -> Array:
	var made: Array = []
	var pack: Script = _pack()
	if node == null or pack == null:
		return made
	match str(card.get("verb", "")):
		"spring":
			var property: String = str(card.get("property", "scale"))
			if node is Node2D and pack.call("spring_of", node) != null and SPRING_TYPES.has(typeof(node.get_indexed(NodePath(property)))):
				made.append([node, property])
		"slow_object":
			for slowed: Node in pack.call("speed_nodes_under", node) as Array:
				made.append([slowed, "speed_scale"])
		"animation_parameter":
			var parameter: String = str(card.get("parameter", ""))
			if node is AnimationTree and (pack.call("writable_parameters", node) as PackedStringArray).has(parameter):
				made.append([node, parameter])
	return made


## How long a preview of the card lasts when that is longer than the card says it is: a spring swings until it
## comes to rest, though the list does not wait for it. 0 for every other card.
static func lasts(card: Dictionary, node: Node) -> float:
	if str(card.get("verb", "")) != "spring":
		return 0.0
	var spring: Dictionary = _spring_of_card(card, node)
	if spring.is_empty():
		return 0.0
	return float(_swing(spring, SPRING_MOST_SECONDS)["settled"])


## One frame: `elapsed` seconds into the card, and `through` of the way into the length the list gives it.
## `rest` answers the value a property had before the pass.
static func step(card: Dictionary, node: Node, through: float, elapsed: float, at: float, state: Dictionary, rest: Callable) -> void:
	match str(card.get("verb", "")):
		"spring":
			_spring(card, node, elapsed, at, state, rest)
		"slow_object":
			var speed: float = maxf(float(card.get("speed", 0.3)), 0.0)
			for pair: Variant in watched(card, node):
				var slowed: Object = (pair as Array)[0] as Object
				var before: Variant = rest.call(state, slowed, "speed_scale")
				slowed.set("speed_scale", speed if through < 1.0 else before)
		"animation_parameter":
			_parameter(card, node, elapsed, state, rest)
		"chromatic_shake":
			_split(card, elapsed, at, state)


## Takes away what a step added beyond a value: the split drawn over the view.
static func finish(state: Dictionary) -> void:
	for made: Variant in state.get("layers", []):
		if made != null and is_instance_valid(made):
			var layer: Node = made as Node
			if layer.is_inside_tree():
				layer.get_parent().remove_child(layer)
			layer.free()
	state.erase("layers")


## The spring a card kicks, as {target, spring, property, stiffness, damping, precision}, or {} when the game
## would kick nothing either.
static func _spring_of_card(card: Dictionary, node: Node) -> Dictionary:
	var pack: Script = _pack()
	if not (node is Node2D) or pack == null:
		return {}
	var spring: Node = pack.call("spring_of", node) as Node
	var property: String = str(card.get("property", "scale"))
	var current: Variant = node.get_indexed(NodePath(property))
	if spring == null or not SPRING_TYPES.has(typeof(current)):
		return {}
	var stiffness: float = _number(spring, "default_stiffness", 170.0)
	if card.has("frequency"):
		stiffness = pow(float(card["frequency"]) * TAU, 2.0)
	return {"target": current, "kick": pack.call("spring_kick", card.get("kick"), current, 1.0), "stiffness": stiffness,
		"damping": float(card["damping"]) if card.has("damping") else _number(spring, "default_damping", 0.85),
		"precision": _number(spring, "default_precision", 0.01)}


static func _number(object: Object, property: String, otherwise: float) -> float:
	var held: Variant = object.get(property)
	return float(held) if held is float or held is int else otherwise


static func _size_of(value: Variant) -> float:
	if value is Vector2:
		return (value as Vector2).length()
	if value is Vector3:
		return (value as Vector3).length()
	if value is Color:
		var colour: Color = value as Color
		return Vector4(colour.r, colour.g, colour.b, colour.a).length()
	return absf(float(value))


## The spring worked from its kick for `seconds`: {value, settled}, where `settled` is when it came to rest
## (or `seconds` when it had not).
static func _swing(spring: Dictionary, seconds: float) -> Dictionary:
	var target: Variant = spring["target"]
	if target is int:
		target = float(target)
	var value: Variant = target
	var velocity: Variant = spring["kick"]
	var stiffness: float = float(spring["stiffness"])
	var kept: float = pow(1.0 - clampf(float(spring["damping"]), 0.0, 0.999), SPRING_STEP)
	var precision: float = float(spring["precision"])
	for index: int in range(int(minf(seconds, SPRING_MOST_SECONDS) / SPRING_STEP)):
		velocity = (velocity + (target - value) * (stiffness * SPRING_STEP)) * kept
		value = value + velocity * SPRING_STEP
		if _size_of(target - value) < precision and _size_of(velocity) < precision:
			return {"value": spring["target"], "settled": float(index + 1) * SPRING_STEP}
	return {"value": value, "settled": seconds}


static func _spring(card: Dictionary, node: Node, elapsed: float, at: float, state: Dictionary, rest: Callable) -> void:
	var property: String = str(card.get("property", "scale"))
	if watched(card, node).is_empty():
		return
	var before: Variant = rest.call(state, node, property)
	var spring: Dictionary = _spring_of_card(card, node)
	spring["target"] = before
	spring["kick"] = _pack().call("spring_kick", card.get("kick"), before, at)
	var value: Variant = _swing(spring, elapsed)["value"]
	if elapsed >= SPRING_MOST_SECONDS:
		value = before
	node.set_indexed(NodePath(property), roundi(value) if before is int else value)


## The walk a tree's parameter takes, the game's own: to the value over Seconds, and back when the card says so.
## A tick or a whole number is set, and put back once the time is up.
static func _parameter(card: Dictionary, node: Node, elapsed: float, state: Dictionary, rest: Callable) -> void:
	if watched(card, node).is_empty():
		return
	var parameter: String = str(card.get("parameter", ""))
	var before: Variant = rest.call(state, node, parameter)
	var wanted: Variant = card.get("to") if card.get("to") != null else before
	var comes_back: bool = bool(card.get("back", true))
	var seconds: float = maxf(float(card.get("seconds", 0.0)), 0.0)
	var back_seconds: float = maxf(float(card.get("back_seconds", 0.2)), 0.0)
	if before is bool or before is int:
		var held: Variant = bool(wanted) if before is bool else int(wanted)
		node.set(parameter, before if comes_back and elapsed >= seconds else held)
		return
	if before is Vector2:
		wanted = wanted if wanted is Vector2 else Vector2(float(wanted), float(wanted))
	else:
		wanted = float(wanted)
	if elapsed < seconds:
		node.set(parameter, lerp(before, wanted, elapsed / seconds))
	elif comes_back:
		node.set(parameter, lerp(wanted, before, clampf((elapsed - seconds) / maxf(back_seconds, 0.001), 0.0, 1.0)))
	else:
		node.set(parameter, wanted)


## The split's shift this frame, in pixels, from what the card asks of the Juice node: [amount, seconds, mode, angle].
static func shift(asked: Array, elapsed: float, rate: float = WANDER_RATE) -> Vector2:
	var seconds: float = float(asked[1])
	if elapsed >= seconds:
		return Vector2.ZERO
	var amount: float = float(asked[0])
	if str(asked[2]) != "constant":
		amount *= clampf(1.0 - elapsed / maxf(seconds, 0.0001), 0.0, 1.0)
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.0
	var wander: float = noise.get_noise_2d(elapsed * rate, 0.0)
	var angle: float = float(asked[3])
	if angle >= 0.0:
		return Vector2.from_angle(deg_to_rad(angle)) * amount * (1.0 - ANGLE_WANDER * absf(wander))
	return Vector2.from_angle(wander * TAU) * amount


## The editor's views the split is drawn over. A test hands in its own.
static func _views(state: Dictionary) -> Array:
	if state.has("views"):
		return state["views"] as Array
	if not Engine.is_editor_hint():
		return []
	var editor: Object = Engine.get_singleton("EditorInterface")
	return [editor.call("get_editor_viewport_2d"), editor.call("get_editor_viewport_3d", 0)]


static func _split(card: Dictionary, elapsed: float, at: float, state: Dictionary) -> void:
	var pack: Script = _pack()
	var player: Node = state.get("player") as Node
	var juice: Node = pack.call("juice_beside", player) as Node if pack != null else null
	if juice == null:
		return
	var juice_script: Script = juice.get_script() as Script
	var code: String = str(juice_script.get_script_constant_map().get("_FX_SHADER", "")) if juice_script != null else ""
	if code.is_empty():
		return
	if not state.has("layers"):
		var shader: Shader = Shader.new()
		shader.code = code
		var layers: Array = []
		for view: Variant in _views(state):
			var layer: CanvasLayer = CanvasLayer.new()
			layer.layer = 100
			var rect: ColorRect = ColorRect.new()
			rect.set_anchors_preset(Control.PRESET_FULL_RECT)
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var material: ShaderMaterial = ShaderMaterial.new()
			material.shader = shader
			rect.material = material
			layer.add_child(rect)
			(view as Node).add_child(layer)
			layers.append(layer)
		state["layers"] = layers
	var rate: float = _number(juice, "shake_frequency", WANDER_RATE)
	var moved: Vector2 = shift(pack.call("chromatic_shake_asked", card, at, maxf(float(card.get("seconds", 0.0)), 0.0)) as Array, elapsed, rate)
	for made: Variant in state["layers"]:
		var drawn: ColorRect = (made as Node).get_child(0) as ColorRect
		var view: Viewport = (made as Node).get_parent() as Viewport
		var span: Vector2 = view.get_visible_rect().size if view != null else Vector2.ONE
		drawn.visible = moved != Vector2.ZERO
		(drawn.material as ShaderMaterial).set_shader_parameter("chroma_shift", moved / span.max(Vector2.ONE))
		(drawn.material as ShaderMaterial).set_shader_parameter("chroma_intensity", 1.0)

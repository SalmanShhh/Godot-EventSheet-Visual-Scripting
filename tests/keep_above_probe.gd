# Headless child process of keep_above_test: the HUD Kit pack's Keep Above and the UI position expressions,
# played in a real scene tree with a 2D camera, a 3D camera and moved CanvasLayers. Prints one line per moment.
extends SceneTree

const PACK: String = "res://eventsheet_addons/hud_kit/hud_kit_behavior.gd"
const PREFIX: String = "keep_above_probe "

var _frames: int = 0
var _hud: Node
var _layer: CanvasLayer
var _camera_3d: Camera3D
## Whether each control's drawing was last turned on or off, for the kits _watched_kit() makes.
var _drawing: Dictionary = {}


func _initialize() -> void:
	root.size = Vector2i(640, 360)
	var camera: Camera2D = Camera2D.new()
	camera.position = Vector2(40, 30)
	camera.zoom = Vector2(2, 2)
	root.add_child(camera)
	_camera_3d = Camera3D.new()
	_camera_3d.position = Vector3(0, 0, 10)
	root.add_child(_camera_3d)
	_layer = CanvasLayer.new()
	_layer.offset = Vector2(10, 20)
	_layer.scale = Vector2(2, 2)
	_layer.rotation = 0.3
	root.add_child(_layer)
	_hud = (load(PACK) as GDScript).new()
	_layer.add_child(_hud)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	_play_2d()
	_play_3d()
	_play_endings()
	_play_kit_freed()
	_play_expressions()
	print(PREFIX, "finished")
	return true


func _bar() -> Control:
	var bar: Control = Control.new()
	_layer.add_child(bar)
	bar.size = Vector2(40, 8)
	bar.scale = Vector2(1.5, 1.5)
	bar.rotation = 0.2
	return bar


## Where the bottom middle of a control is on screen.
func _bottom(bar: Control) -> Vector2:
	return bar.get_global_transform_with_canvas() * Vector2(bar.size.x * 0.5, bar.size.y)


func _drawn() -> String:
	return "kept=%d connected=%s" % [(_hud.get("_kept_above") as Dictionary).size(), RenderingServer.frame_pre_draw.is_connected(Callable(_hud, "_place_kept"))]


func _on(bar: Control, spot: Vector2) -> bool:
	return _bottom(bar).distance_to(spot) < 0.01


func _play_2d() -> void:
	print(PREFIX, "nothing kept: ", _drawn())
	var enemy: Node2D = Node2D.new()
	enemy.position = Vector2(100, 50)
	root.add_child(enemy)
	var bar: Control = _bar()
	_hud.call("keep_above", bar, enemy, Vector2(0, -40))
	_hud.call("_place_kept")
	var screen: Vector2 = root.get_canvas_transform() * enemy.position
	print(PREFIX, "2D on the spot: ", _on(bar, screen + Vector2(0, -40)), " ", _drawn())
	enemy.position = Vector2(-20, 90)
	_hud.call("keep_above", bar, enemy, Vector2(5, 10))
	_hud.call("_place_kept")
	screen = root.get_canvas_transform() * enemy.position
	print(PREFIX, "2D moved, new offset: ", _on(bar, screen + Vector2(5, 10)), " ", _drawn())
	var box: HBoxContainer = HBoxContainer.new()
	_layer.add_child(box)
	bar.reparent(box)
	box.queue_sort()
	_hud.call("_place_kept")
	print(PREFIX, "inside a container: ", _on(bar, screen + Vector2(5, 10)))
	bar.reparent(_layer)
	var label: Label = Label.new()
	root.add_child(label)
	label.size = Vector2(60, 20)
	label.position = Vector2(30, 40)
	_hud.call("keep_above", bar, label, Vector2.ZERO)
	_hud.call("_place_kept")
	print(PREFIX, "above a control: ", _on(bar, label.get_global_transform_with_canvas() * Vector2(30, 0)))
	_hud.call("keep_above", bar, enemy, Vector2.ZERO)
	root.remove_child(enemy)
	_hud.call("_place_kept")
	print(PREFIX, "object out of the tree: visible=", bar.visible, " ", _drawn())
	root.add_child(enemy)
	_hud.call("_place_kept")
	print(PREFIX, "object back: ", _on(bar, root.get_canvas_transform() * enemy.position))
	enemy.hide()
	_hud.call("_place_kept")
	bar.hide()
	_hud.call("stop_keeping_above", bar)
	print(PREFIX, "stopped while hidden by both: visible=", bar.visible, " ", _drawn())


func _play_3d() -> void:
	var enemy: Node3D = Node3D.new()
	enemy.position = Vector3(2, 1, 0)
	root.add_child(enemy)
	var bar: Control = _bar()
	_hud.call("keep_above", bar, enemy, Vector2(0, -40))
	_hud.call("_place_kept")
	var spot: Vector2 = _camera_3d.unproject_position(enemy.position) + Vector2(0, -40)
	print(PREFIX, "3D on the spot: ", _on(bar, spot))
	enemy.position = Vector3(2, 1, 30)
	_hud.call("_place_kept")
	print(PREFIX, "3D behind the camera: visible=", bar.visible, " stayed=", _on(bar, spot))
	enemy.position = Vector3(-2, 0, 0)
	_hud.call("_place_kept")
	print(PREFIX, "3D back: ", _on(bar, _camera_3d.unproject_position(enemy.position) + Vector2(0, -40)))
	_hud.call("stop_keeping_above", bar)


func _play_endings() -> void:
	var enemy: Node2D = Node2D.new()
	root.add_child(enemy)
	var bar: Control = _bar()
	var other: Control = _bar()
	_hud.call("keep_above", bar, enemy, Vector2.ZERO)
	_hud.call("keep_above", other, enemy, Vector2.ZERO)
	other.free()
	_hud.call("_place_kept")
	print(PREFIX, "a control freed: ", _drawn())
	enemy.free()
	_hud.call("_place_kept")
	print(PREFIX, "the object freed: visible=", bar.visible, " ", _drawn())



## The kit goes while it keeps a control: alone, or with the enemy that carries it.
func _play_kit_freed() -> void:
	var enemy: Node2D = _enemy()
	var bar: Control = _bar()
	# show() and hide() turn the drawing on and off as well.
	bar.visibility_changed.connect(func() -> void: _drawing[bar.get_canvas_item()] = bar.visible)
	var kit: Node = _watched_kit(_layer)
	kit.call("keep_above", bar, enemy, Vector2.ZERO)
	kit.free()
	print(PREFIX, "the kit freed alone: ", _shown(bar))
	kit = _watched_kit(_layer)
	kit.call("keep_above", bar, enemy, Vector2.ZERO)
	enemy.hide()
	kit.call("_place_kept")
	print(PREFIX, "its object hidden: ", _shown(bar))
	kit.free()
	print(PREFIX, "the kit freed while its object is hidden: ", _shown(bar))
	enemy.show()
	kit = _watched_kit(enemy)
	kit.call("keep_above", bar, enemy, Vector2.ZERO)
	enemy.free()
	print(PREFIX, "an enemy freed with its own kit: ", _shown(bar))
	bar.show()
	enemy = _enemy()
	kit = _watched_kit(enemy)
	kit.call("keep_above", bar, enemy, Vector2.ZERO)
	enemy.hide()
	kit.call("_place_kept")
	enemy.free()
	enemy = _enemy()
	kit = _watched_kit(enemy)
	bar.show()
	kit.call("keep_above", bar, enemy, Vector2.ZERO)
	kit.call("_place_kept")
	print(PREFIX, "the bar over the next enemy: ", _shown(bar))
	var level: Node2D = Node2D.new()
	root.add_child(level)
	enemy.reparent(level)
	_watched_kit(level).call("keep_above", bar, enemy, Vector2.ZERO)
	kit.call("stop_keeping_above", bar)
	level.free()
	print(PREFIX, "a level freed with its kit and enemy: ", _shown(bar))
	bar.show()
	enemy = _enemy()
	kit = _watched_kit(_layer)
	kit.call("keep_above", bar, enemy, Vector2.ZERO)
	kit.call("keep_above", _bar(), enemy, Vector2.ZERO)
	enemy.queue_free()
	kit.free()
	print(PREFIX, "the kit freed just before its object: ", _shown(bar))
	kit = _watched_kit(bar)
	enemy = _enemy()
	kit.call("keep_above", bar, enemy, Vector2.ZERO)
	bar.free()
	print(PREFIX, "a bar freed with its own kit: still connected=", _connections())


func _enemy() -> Node2D:
	var enemy: Node2D = Node2D.new()
	root.add_child(enemy)
	return enemy


## The shipped pack, with its calls that turn a control's drawing on and off passing through drawing_set().
## The rendering server has no way to ask for that state back.
func _watched_kit(parent: Node) -> Node:
	var script: GDScript = GDScript.new()
	script.source_code = FileAccess.get_file_as_string(PACK).replace("class_name HudKitBehavior\n", "") \
		.replace("RenderingServer.canvas_item_set_visible(", "Engine.get_main_loop().drawing_set(")
	script.reload()
	var kit: Node = script.new()
	parent.add_child(kit)
	return kit


func drawing_set(item: RID, on: bool) -> void:
	_drawing[item] = on
	RenderingServer.canvas_item_set_visible(item, on)


## What the game asked for, and whether the drawing agrees with it.
func _shown(bar: Control) -> String:
	return "visible=%s drawing=%s" % [bar.visible, _drawing.get(bar.get_canvas_item(), true)]


func _connections() -> int:
	return RenderingServer.frame_pre_draw.get_connections().size()


func _play_expressions() -> void:
	var world: Vector2 = Vector2(123, 45)
	var screen: Vector2 = root.get_canvas_transform() * world
	var follow: CanvasLayer = CanvasLayer.new()
	follow.follow_viewport_enabled = true
	# At any other Follow Viewport Scale the layer is drawn scaled around the middle of the view, which
	# get_canvas_transform() leaves out, so agreeing with that getter would prove nothing.
	follow.follow_viewport_scale = 1.0
	follow.scale = Vector2(2, 2)
	root.add_child(follow)
	for holder: Node in [_layer, follow, root]:
		var target: Control = Control.new()
		holder.add_child(target)
		target.size = Vector2(40, 10)
		target.global_position = _value("WorldPointForUI", {"target": "given", "world_point": "Vector2(123, 45)"}, target)
		var for_ui: bool = (target.get_global_transform_with_canvas().origin).distance_to(screen) < 0.01
		var under: Vector2 = _value("WorldPointUnderUI", {"target": "given"}, target)
		var middle: Vector2 = target.get_global_transform_with_canvas() * Vector2(20, 5)
		var back: bool = (root.get_canvas_transform() * under).distance_to(middle) < 0.01
		target.global_position = _value("WorldPointForUI3D", {"target": "given", "world_point": "Vector3(2, 1, 0)"}, target)
		var for_3d: bool = target.get_global_transform_with_canvas().origin.distance_to(_camera_3d.unproject_position(Vector3(2, 1, 0))) < 0.01
		print(PREFIX, "expressions: for_ui=", for_ui, " under=", back, " for_ui_3d=", for_3d)
	var deep: Vector3 = _value("ScreenPointToWorld3D", {"screen_point": "get_viewport().get_visible_rect().size / 2.0", "distance": "4.0"}, null)
	print(PREFIX, "screen point in 3D: ", deep.is_equal_approx(Vector3(0, 0, 6)))
	_camera_3d.current = false
	root.remove_child(_camera_3d)
	print(PREFIX, "no camera: ", _value("ScreenPointToWorld3D", {"screen_point": "Vector2(320, 180)", "distance": "4.0"}, null), " ", _value("WorldPointForUI3D", {"target": "given", "world_point": "Vector3(2, 1, 0)"}, _layer))
	_camera_3d.free()


## The shipped template of one expression, filled and run on a node that stands in the scene.
func _value(ace_id: String, values: Dictionary, target: Node) -> Variant:
	var template: String = ""
	for descriptor: ACEDescriptor in EventForgeSpatialACEs.get_descriptors():
		if descriptor.ace_id == ace_id:
			template = descriptor.codegen_template
	for key: String in values:
		template = template.replace("{%s}" % key, str(values[key]))
	var script: GDScript = GDScript.new()
	script.source_code = "extends Node\n\n\nfunc value(given: Variant) -> Variant:\n\treturn %s\n" % template
	script.reload()
	var node: Node = script.new()
	root.add_child(node)
	var result: Variant = node.call("value", target)
	node.free()
	return result

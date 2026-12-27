extends Node3D
## [b]Retro Room[/b] - a courtyard with the look of the first 3D consoles, on ordinary Godot models. One Retro3DBehavior under Level gives everything in it wobbling corners and bending textures, the fog is an Environment file on the World node, and Use Look adds the dither. The picture is 320 by 240 while this scene runs; in a game of your own that is a project setting. Walk with WASD, look with the mouse, touch the red ball for the hit, and press Tab to see the models without the look.

# Nodes this sheet calls, declared once with their type.
@onready var screen_fx: ScreenFx = $ScreenFx
@onready var retro_3d_behavior: Retro3DBehavior = $Level/Retro3DBehavior

func _ready() -> void:
	$Level/Ball/Touch.body_entered.connect(_on_level_ball_touch_body_entered)
	get_window().content_scale_size = Vector2i(320, 240)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	screen_fx.use_look(preload("res://eventsheet_addons/retro_3d/retro_3d_screen_look.tres"))
	screen_fx.draw_post_effects_below($Hud)

func _on_level_ball_touch_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		retro_3d_behavior.pulse_wobble(8.0, 0.6)

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"ui_focus_next"):
		retro_3d_behavior.retro_enabled = not retro_3d_behavior.retro_enabled

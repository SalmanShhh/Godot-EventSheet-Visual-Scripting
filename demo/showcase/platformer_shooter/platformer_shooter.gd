class_name PlatformerShooter
extends Node2D
## [b]Platformer-Shooter[/b] - the new Platformer + Weapon Kit packs working together. Run with A/D, jump with Up (double jump + coyote time + variable height from the Platformer pack), and hold Space to shoot (fire-rate, ammo and auto-reload from the Weapon Kit). Shots destroy the red targets drifting in from the right.

# Nodes this sheet calls, declared once with their type.
@onready var platformer_movement: PlatformerMovement = $Player/PlatformerMovement
@onready var weapon_kit: WeaponKit = $Player/WeaponKit

## Targets destroyed.
@export var score: int = 0
## The scene a shot is made from.
@export var shot_scene: PackedScene = preload("res://demo/showcase/platformer_shooter/shot.tscn")
## The scene a target is made from.
@export var target_scene: PackedScene = preload("res://demo/showcase/platformer_shooter/target.tscn")

func _ready() -> void:
	$SpawnTimer.timeout.connect(_on_spawntimer_timeout)

func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"ui_up"):
		platformer_movement.jump()
	if Input.is_action_just_released(&"ui_up"):
		platformer_movement.jump_released()
	if Input.is_action_pressed(&"ui_accept") and weapon_kit.can_fire():
		weapon_kit.fire()
		var new_shot = shot_scene.instantiate()
		new_shot.position = $Player.position + Vector2(32.0 * platformer_movement.facing_direction(), -6.0)
		new_shot.rotation_degrees = 0.0 if platformer_movement.facing_direction() >= 0 else 180.0
		add_child(new_shot)
		new_shot.add_to_group("shots")
	$Player.position.x = clampf($Player.position.x, 40.0, 1112.0)
	for __shot in get_tree().get_nodes_in_group("shots"):
		for __target in get_tree().get_nodes_in_group("targets"):
			if is_instance_valid(__shot) and is_instance_valid(__target) and __shot.global_position.distance_to(__target.global_position) < 42.0:
				__shot.queue_free()
				__target.queue_free()
				score += 1
				break
	for __node in get_tree().get_nodes_in_group("shots") + get_tree().get_nodes_in_group("targets"):
		if __node.global_position.x < -60.0 or __node.global_position.x > 1300.0:
			__node.queue_free()

func _on_spawntimer_timeout() -> void:
	var new_target = target_scene.instantiate()
	new_target.position = Vector2(1240.0, randf_range(120.0, 540.0))
	new_target.rotation_degrees = 180.0
	add_child(new_target)
	new_target.add_to_group("targets")

func _process(_delta: float) -> void:
	$Hud.text = "Score %d    Ammo %d/%d    %s" % [score, weapon_kit.current_ammo, weapon_kit.max_ammo, ("RELOADING..." if weapon_kit.is_reloading() else "A/D move   Up jump   hold Space fire")]

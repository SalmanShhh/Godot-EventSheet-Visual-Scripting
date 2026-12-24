class_name TopDownShooter
extends Node2D
## [b]Top-Down Shooter[/b] - the first game most event-sheet users make, built here in four small sheets: the player faces the mouse and fires where it points, monsters walk in from the edges, and one picking row - For each Monster where health <= 0 - blows up every monster that has run out of health.

## Monsters blown up.
@export var score: int = 0
## The scene a bullet is made from.
@export var bullet_scene: PackedScene = preload("res://demo/showcase/top_down_shooter/bullet.tscn")
## The scene a monster is made from.
@export var monster_scene: PackedScene = preload("res://demo/showcase/top_down_shooter/monster.tscn")
## The scene an explosion is made from.
@export var explosion_scene: PackedScene = preload("res://demo/showcase/top_down_shooter/explosion.tscn")
var __every_monster_arrives: float = 0.0

func _process(delta: float) -> void:
	$Player.rotation = $Player.global_position.direction_to(get_global_mouse_position()).angle()
	__every_monster_arrives += delta
	if __every_monster_arrives >= 1.2:
		__every_monster_arrives = fmod(__every_monster_arrives, 1.2)
		var monster = monster_scene.instantiate()
		monster.position = [Vector2(randf_range(0.0, 1152.0), -30.0), Vector2(randf_range(0.0, 1152.0), 680.0)].pick_random()
		add_child(monster)
	for shooter_monster in get_tree().get_nodes_in_group("family_shooter_monster"):
		if shooter_monster.health > 0:
			continue
		var explosion = explosion_scene.instantiate()
		explosion.position = shooter_monster.position
		add_child(explosion)
		score += 1
		shooter_monster.queue_free()
		$Hud.text = "Score %d    arrows move, click to fire" % [score]

func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		var bullet = bullet_scene.instantiate()
		bullet.position = $Player.position
		add_child(bullet)

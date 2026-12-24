class_name Starfall
extends Node2D
## [b]Starfall[/b] - a complete restartable arcade game authored as events: move the ship (ui_left/ui_right) to catch falling stars. Shows an enum+match state machine (PLAYING/GAME_OVER), a group pick-filter that scores & culls stars, a Timer node that spawns a star every 2s, and if/elif input branches. Miss 3 and it's GAME OVER - press ui_accept to restart.

## Whether the round is still running or the player has run out of lives.
enum State {
	## Stars fall, the ship moves and every catch scores.
	PLAYING,
	## Play has stopped after the third miss; ui_accept starts a fresh round.
	GAME_OVER,
}

## Stars caught.
@export_range(0, 999, 1) var score: int = 0
## Misses remaining.
@export var lives: int = 3
## Whether the round is running or over.
@export var state: State = State.PLAYING
## Ship move speed (px/s).
@export var ship_speed: float = 320.0
## The scene a falling star is made from.
@export var star_scene: PackedScene = preload("res://demo/showcase/starfall/star.tscn")

func _ready() -> void:
	$SpawnTimer.timeout.connect(_on_spawntimer_timeout)
	$Ship.position = Vector2(576, 590)
	update_hud()

func _physics_process(delta: float) -> void:
	match state:
		State.PLAYING:
			pass
		State.GAME_OVER:
			if Input.is_action_just_pressed(&"ui_accept"):
				score = 0
				lives = 3
				state = State.PLAYING
				for s: Node in get_tree().get_nodes_in_group("stars"):
					s.queue_free()
				update_hud()
		_:
			pass
	if state == State.PLAYING and Input.is_action_pressed(&"ui_left"):
		$Ship.position += Vector2(-ship_speed * delta, 0.0)
	elif state == State.PLAYING and Input.is_action_pressed(&"ui_right"):
		$Ship.position += Vector2(ship_speed * delta, 0.0)
	$Ship.position = Vector2(clampf($Ship.position.x, 40.0, 1112.0), $Ship.position.y)
	if state == State.PLAYING:
		for star in get_tree().get_nodes_in_group("stars"):
			if star.position.y <= 560.0:
				continue
			if absf(star.position.x - $Ship.position.x) < 64.0:
				score += 1
			else:
				lives -= 1
			star.queue_free()
			update_hud()
	if lives <= 0 and state == State.PLAYING:
		state = State.GAME_OVER
		update_hud()

func _on_spawntimer_timeout() -> void:
	if state == State.PLAYING:
		var new_star = star_scene.instantiate()
		new_star.position = Vector2(randf_range(60.0, 1100.0), -20.0)
		new_star.rotation_degrees = 90.0
		add_child(new_star)

# @ace_hidden
func update_hud() -> void:
	$ScoreLabel.text = "Score %d    Lives %d    %s" % [score, lives, ("GAME OVER - press Enter" if state == State.GAME_OVER else "PLAYING")]

extends CharacterBody2D

var hits: int = 0


func _on_coin_body_entered(body: Node2D) -> void:
	hits += 1


func _on_area_area_entered(area: Area2D) -> void:
	hits += 2


func _on_bell_pressed() -> void:
	hits += 3


func _on_level_ready() -> void:
	hits += 4


func _on_own_tree_exited() -> void:
	hits += 5


func _on_pot_body_entered(body: Node2D) -> void:
	hits += 6


func _on_either_pressed() -> void:
	hits += 7


func _on_first_timeout() -> void:
	hits += 8


func _on_second_timeout() -> void:
	hits += 9


## @ace_action
## @ace_name("Ring")
func ring() -> void:
	hits += 10


func untyped(body):
	hits += 11

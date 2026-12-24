extends Node2D

var hits: int = 0


func _on_coin_body_entered(_body: Node2D) -> void:
	hits += 1


var later: int = 0

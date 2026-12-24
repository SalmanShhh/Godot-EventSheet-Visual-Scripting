extends Node2D

var hits: int = 0


func _on_coin_touched(_body: Node2D) -> void:
	hits += 1

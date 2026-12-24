extends Area2D

var score: int = 0


func _on_body_entered(body: Node2D) -> void:
	if score < 10:
		score += 1

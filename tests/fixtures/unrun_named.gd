extends CharacterBody2D


func _on_area_entered(_body: Node2D) -> void:
	queue_free()

extends Node


func join(hit: Area2D, player: Node) -> void:
	hit.area_entered.connect(Callable(player, "_on_area_entered"))

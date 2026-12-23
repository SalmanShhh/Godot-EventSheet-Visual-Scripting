extends Node2D


func _ready() -> void:
	$"../Torch".energy = 1.2
	$"../My Torch".energy = 0.5
	%Lamp.color = Color("ffd9a1")

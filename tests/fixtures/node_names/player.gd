extends Node2D


func _ready() -> void:
	$"../Coin".queue_free()
	$UI/Panel/Score.text = "1"
	$Left/Gun.hide()
	$Right/Gun.show()
	$"../Door".hide()
	$Spare.hide()
	%Bar.value = 2
	$Enemy/Eye.hide()
	$"..".hide()

extends Node2D

var hits: int = 0


func _ready() -> void:
	$"../Coin".body_entered.connect(_on_coin_body_entered)
	%Bell.pressed.connect(_on_bell_pressed)
	%"My Bell".pressed.connect(_on_my_bell_pressed)


func _on_coin_body_entered(body: Node2D) -> void:
	hits += 1


func _on_bell_pressed() -> void:
	hits += 2


func _on_my_bell_pressed() -> void:
	hits += 3

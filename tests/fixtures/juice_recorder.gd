# A stand-in for the Juice node beside a Juice Player, for the tests that record what a card asks of it: every call is
# written into the log of the player that owns it, and nothing else happens.
extends Node

var owner_player: Node = null


func _say(what: String, words: Array) -> void:
	if owner_player != null:
		owner_player.call("_rec", "juice." + what, words)


func moment_step(word: String, amount: float, effect: String, seconds: float, at: float) -> void:
	_say("moment_step", [word, amount, effect, seconds, at])


func shake_from_card(card: Dictionary, strength: float) -> void:
	# What the real function reads from the card: a word the card leaves out reads as what it plays as.
	var held: Variant = card.get("curve", "")
	_say("shake_from_card", [float(card.get("amount", 1.0)), float(card.get("seconds", 0.0)), bool(card.get("fade_in", false)),
		bool(card.get("fade_out", false)), held if held is Curve else str(held), strength])


func squash_and_stretch(amount: float, seconds: float) -> void:
	_say("squash_and_stretch", [amount, seconds])


func punch_position(offset: Vector2, seconds: float) -> void:
	_say("punch_position", [offset, seconds])


func punch_rotation(amount: float, seconds: float) -> void:
	_say("punch_rotation", [amount, seconds])


func chromatic_shake(amount: float, seconds: float, mode: String, angle: float) -> void:
	_say("chromatic_shake", [amount, seconds, mode, angle])


func stop_chromatic_shake() -> void:
	_say("stop_chromatic_shake", [])


func juice_player_began(_player: Node) -> void:
	_say("juice_player_began", [])


func juice_player_ended(_player: Node) -> void:
	_say("juice_player_ended", [])

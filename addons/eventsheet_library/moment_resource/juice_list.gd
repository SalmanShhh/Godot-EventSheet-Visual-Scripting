# @ace_requires(JuiceCard)
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/moment_resource/icon.svg")
class_name JuiceList
extends Resource
## A list of juice cards as a file: the same cards a Juice Player holds, with every kind and every key, edited with the same card editor. Drop it on a Juice Player's Moment File slot to play it; edit it once and every player using it changes.

## The juice cards this file holds, in order, each one a small resource of its own kind. A list kept the older way, in Steps, is played after these.
@export var cards: Array[JuiceCard] = []:
	set(value):
		cards = value
		_cards_replaced()
# @inspector_header Juice list #8a6fd4
# @inspector_info One juice card per effect, the same cards a Juice Player holds. Drop this file on a Juice Player's Moment File slot to play it there. Every player using the file changes when you edit it; to give one object its own tweaks, use Make Unique in the slot's menu.
## The juice cards this file holds, in order. Each one is a card: what it does, how much, how long, and the timing words between them.
@export_custom(PROPERTY_HINT_NONE, "eventsheet:cards:kind=verb,schema=feedback_steps,stripes=category") var steps: Array[Dictionary] = []

## The cards were assigned: read them now and listen to them, so playing finds them read. The runner is loaded here and
## not named above, so a file that holds only older steps never has to load it.
func _cards_replaced() -> void:
	(load("res://eventsheet_addons/juice/moment_runner.gd") as GDScript).call("watch", self)

## A card of this list changed: what was read of the cards is read again at the next look.
func _cards_changed() -> void:
	(load("res://eventsheet_addons/juice/moment_runner.gd") as GDScript).call("stale", self)

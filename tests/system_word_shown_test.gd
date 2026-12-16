@tool
extends RefCounted

# One word for the built-in rows everywhere a reader sees it. "System" stays the key; the Words page
# decides what is shown, and the saved bytes never move.

const SUPPORT := preload("res://tests/support.gd")
const P := "system_word_shown_test"


static func run() -> bool:
	EventSheetWords.reset()
	var by_default: String = EventSheetSystemWord.shown_object("System")
	var other_object: String = EventSheetSystemWord.shown_object("Sprite2D")
	EventSheetWords.set_word("system_card", EventSheetWords.familiar_words_enabled(), "Godot")
	var chosen: String = EventSheetSystemWord.shown_object("System")
	var card: String = EventSheetSystemWord.shown()
	var other_after: String = EventSheetSystemWord.shown_object("Sprite2D")
	var choices: Array = EventSheetWords.WORDS["system_card"][3]
	EventSheetWords.reset()
	return SUPPORT.pins(P, [
		["by default the word is System", by_default, "System"],
		["another object is shown as it is", other_object, "Sprite2D"],
		["a chosen word replaces System on a row", chosen, "Godot"],
		["the picker card says the same word", card, "Godot"],
		["another object is untouched by the choice", other_after, "Sprite2D"],
		["Godot is offered as a ready choice", choices.has("Godot"), true],
	])

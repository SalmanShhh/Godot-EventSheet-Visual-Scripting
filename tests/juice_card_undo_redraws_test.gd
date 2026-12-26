# Godot EventSheets - a Juice Player's list and the line under it always tell the same story.
#
# The list is the Inspector field of Steps, and an edit is written to the typed Cards beside it. The Inspector asks a
# field again only when that field's own value changed, so after Ctrl+Z the list kept a card the player no longer held
# and the line under it, which read the player, said "0 juice cards" beneath it. The field now hears the undo history
# itself. It must not hear too much either: the echo of an edit made in the list leaves the open card as it is.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const STRIP := preload("res://addons/eventsheet/editor/inspector/feedback_player_strip.gd")
const PLAYER := preload("res://eventsheet_addons/juice/juice_player.gd")
const LIST_SCRIPT := preload("res://eventsheet_addons/moment_resource/juice_list.gd")
const CONVERSION := preload("res://addons/eventforge/juice_cards_conversion.gd")
const SCHEMA := preload("res://addons/eventsheet/editor/inspector/feedback_card_schema.gd")
const READER := preload("res://addons/eventsheet/editor/inspector/juice_list_steps.gd")
const P := "juice_card_undo_redraws_test"

const BUS: Dictionary = {"verb": "bus_effect", "seconds": 0.5, "back_seconds": 0.2}
const LONGER: Dictionary = {"verb": "bus_effect", "seconds": 1.0, "back_seconds": 0.2}


static func run() -> bool:
	var ok: bool = _undo_redo_and_a_card_turned_off()
	ok = _the_field_hears_the_history() and ok
	return _a_file_is_named() and ok


## Writes the player's cards the way an undo step does: the cards alone, then the history says it moved.
static func _write(list: Control, player: Node, steps: Array) -> void:
	player.set("cards", EventSheetCardListDrawer.typed_like(player.get("cards"), CONVERSION.cards_for_edit(player, steps)["cards"]))
	READER.follow(list)


## [cards the list draws, the line under it] - what a person compares.
static func _seen(list: Control) -> Array:
	var strip: Control = list.call("footer") as Control
	strip.call("refresh")
	return [(list.call("card_labels") as PackedStringArray).size(), str((strip.get("_head") as Label).text)]


static func _undo_redo_and_a_card_turned_off() -> bool:
	var player: Node = PLAYER.new()
	var list: EventSheetCardListDrawer = EventSheetCardListDrawer.new({"kind_key": "verb", "schema_dict": SCHEMA.schema()})
	list.set_edited_object(player)
	READER.show_in(list, player)
	var rows: Array = [["a new player", _seen(list), [0, "0 juice cards - 0.00 s once through"]]]
	_write(list, player, [BUS])
	rows.append(["one card", _seen(list), [1, "1 juice card - 0.70 s once through"]])
	_write(list, player, [])
	rows.append(["undone", _seen(list), [0, "0 juice cards - 0.00 s once through"]])
	_write(list, player, [BUS])
	rows.append(["redone", _seen(list), [1, "1 juice card - 0.70 s once through"]])
	_write(list, player, [BUS, LONGER])
	_write(list, player, [LONGER])
	rows.append(["the first of two deleted", _seen(list), [1, "1 juice card - 1.20 s once through"]])
	var off: Dictionary = LONGER.duplicate()
	off["active"] = false
	_write(list, player, [off])
	rows.append(["a card turned off is still in the list and takes no time", _seen(list), [1, "1 juice card - 0.00 s once through"]])
	# An edit made in the list is written and noted, and hearing about it draws nothing again: the open card stays.
	list.add_card("bus_effect")
	player.set("cards", EventSheetCardListDrawer.typed_like(player.get("cards"), CONVERSION.cards_for_edit(player, list.get_value())["cards"]))
	var drawn: Node = (list.get("_lines") as Dictionary).get(1) as Node
	READER.remember(list, player)
	READER.follow(list)
	rows.append(["the list's own edit is not drawn again", is_same((list.get("_lines") as Dictionary).get(1), drawn), true])
	rows.append(["and is counted", _seen(list), [2, "2 juice cards - %.2f s once through" % float(STRIP.duration_of(READER.steps_of(player)))]])
	list.free()
	player.free()
	return SUPPORT.pins(P, rows)


## An Inspector field can be built only inside the editor, so its one wire is read in the source: the undo history, both
## what it says of an edit and what it says of an undo or a redo.
static func _the_field_hears_the_history() -> bool:
	var source: String = FileAccess.get_file_as_string("res://addons/eventsheet/editor/attribute_drawers.gd")
	var field: String = source.get_slice("class TypedCardListProperty:", 1).get_slice("\nclass ", 0)
	return SUPPORT.pins(P, [
		["an edit", field.contains("history_changed.connect(_look_again"), true],
		["an undo and a redo", field.contains("version_changed.connect(_look_again"), true],
		["and it asks the list to follow", field.contains("call(\"follow\", _list)"), true],
	])


## With a file in the slot the player plays the file, so the line counts the file's cards and says whose they are.
static func _a_file_is_named() -> bool:
	var player: Node = PLAYER.new()
	player.set("steps", [BUS] as Array[Dictionary])
	var file: Resource = LIST_SCRIPT.new()
	var strip: Control = STRIP.new(player)
	var own: String = str((strip.get("_head") as Label).text)
	player.set("moment_file", file)
	strip.call("refresh")
	var unsaved: String = str((strip.get("_head") as Label).text)
	file.take_over_path("res://hit_list_of_the_test.tres")
	strip.call("refresh")
	var named: String = str((strip.get("_head") as Label).text)
	strip.free()
	player.free()
	return SUPPORT.pins(P, [
		["its own list", own, "1 juice card - 0.70 s once through"],
		["a file never saved", unsaved, "0 juice cards - 0.00 s once through - Moment File"],
		["a saved file", named, "0 juice cards - 0.00 s once through - hit_list_of_the_test.tres"],
	])

# Godot EventSheets - an older list of juice cards becoming a list of typed cards.
#
# A Juice Player, a Juice list or a moment file saved before its cards had classes keeps them in `steps`, a list of
# Dictionaries whose words say what the card is. A list of today keeps them in `cards`, a typed list holding one small
# Resource of its own kind for each (a JuiceShakeCard with an amount, seconds and fades), and keeps `steps` only as hidden
# storage so an old file still loads and plays. This file moves the steps across, following `shapes_conversion.gd`.
#
# THE MOVE IS IN PLACE: the loaded list keeps its object, its path and its uid and only has its steps moved, so every
# scene and script pointing at the file keeps working. An untouched file is never rewritten, and a running game never
# converts anything: the player reads both lists.
#
# A MOVE LEAVES NOTHING BEHIND AND CHANGES NOTHING THAT PLAYS. A list moves only when EVERY card in it becomes a card
# that writes back the very step it came from, word for word, as the player reads it: a word a step leaves out is given
# what it plays as (a Shake with no amount is 1.0 strong, not the 0.4 a new Shake starts with), never the new-card default.
# A list with one card that cannot move whole (a kind that has no class yet, a word the kind has no field for, a file
# that is not there, a shake that would stop shaking and settling by itself) stays as it is, still plays, and is named
# with the row and the reason.
#
# Loaded BY PATH from the doors that use it and given no class_name.
@tool
extends RefCounted

const KINDS_FOLDER: String = "res://eventsheet_addons/juice/card_kinds/"
const RUNNER_PATH: String = "res://eventsheet_addons/juice/moment_runner.gd"
const TIMING_PATH: String = "res://eventsheet_addons/juice/juice_timing.gd"
const PLAYER_PATH: String = "res://eventsheet_addons/juice/juice_player.gd"
## What a word every card may hold plays as when it is missing.
const COMMON_ABSENT: Dictionary = {"effect": "", "label": "", "active": true, "delay": 0.0, "repeat": 1, "interval": 0.0,
	"clock": "game", "chance": 100.0, "min_strength": 0.0, "max_strength": 0.0}
const COMMON_KEYS: PackedStringArray = ["verb", "amount", "effect", "seconds", "label", "active", "delay", "repeat", "interval", "clock",
	"chance", "min_strength", "max_strength"]


## Whether an object holds juice cards in both forms: a player, a Juice list or a moment file.
static func is_holder(object: Variant) -> bool:
	return object is Object and (object as Object).get("cards") is Array and (object as Object).get("steps") is Array


static func _list(holder: Object, field: String) -> Array:
	var held: Variant = holder.get(field)
	return held as Array if held is Array else []


## Whether a holder still keeps its cards the older way: steps in the older list and none in the cards.
static func is_old(holder: Variant) -> bool:
	return is_holder(holder) and not _list(holder as Object, "steps").is_empty() and _list(holder as Object, "cards").is_empty()


## The script of the card class for a verb, or null while that kind has none.
static func kind_script(verb: String) -> GDScript:
	var path: String = KINDS_FOLDER + "juice_%s_card.gd" % verb
	return load(path) as GDScript if not verb.is_empty() and ResourceLoader.exists(path) else null


## The card a step makes, or null when it makes none (the reason is `why_not`'s).
static func card_for(step: Dictionary) -> Resource:
	var made: Resource = null
	if step.has("card_script"):
		made = load(PLAYER_PATH).call("own_card_of", step) as Resource
	else:
		var script: GDScript = kind_script(str(step.get("verb", "")).strip_edges().to_lower())
		if script != null:
			made = script.call("from_step", step) as Resource
	if made == null:
		return null
	made.resource_name = str(step.get("label", ""))
	made.set("turned_off", not bool(step.get("active", true)))
	made.set("timing", load(TIMING_PATH).call("from_step", step))
	return made


## "" when this step moves whole into `card`, else the reason it cannot, in words that name the row.
static func why_not(step: Variant, card: Resource, number: int) -> String:
	if not (step is Dictionary):
		return "Row %d is not a card." % number
	var entry: Dictionary = step as Dictionary
	var verb: String = str(entry.get("verb", "")).strip_edges().to_lower()
	if card == null:
		if entry.has("card_script"):
			return "Row %d is a card of your own (%s) whose script is not in the project, so it cannot be turned into a card." % [number, str(entry["card_script"])]
		return "Row %d is a %s card, which has no card of its own kind yet." % [number, verb if not verb.is_empty() else "nameless"]
	var table: Dictionary = {}
	var allowed: PackedStringArray = COMMON_KEYS.duplicate()
	if entry.has("card_script"):
		allowed.append("card_script")
		for key: Variant in entry.keys():
			allowed.append(str(key))
		table = own_defaults(card)
	else:
		table = (card.get_script() as GDScript).get_script_constant_map().get("ABSENT", {}) as Dictionary
		allowed.append_array((card.get_script() as GDScript).get_script_constant_map().get("KEYS", PackedStringArray()))
		for key: Variant in entry.keys():
			if not allowed.has(str(key)):
				return "Row %d has a \"%s\" word that a %s card has no field for." % [number, str(key), verb]
	var rebuilt: Dictionary = load(RUNNER_PATH).call("step_of_card", card) as Dictionary
	var before: Dictionary = _filled(entry, table)
	var after: Dictionary = _filled(rebuilt, table)
	for key: Variant in before.keys():
		if not same_value(before[key], after.get(key)):
			return "Row %d: the %s of this %s card (%s) would not be kept: it would play as %s." % [number, str(key), verb, str(before[key]), str(after.get(key))]
	for key: Variant in after.keys():
		if not before.has(key):
			return "Row %d: the %s of this %s card would gain a word it did not have." % [number, str(key), verb]
	if verb == "shake" and bool(load(RUNNER_PATH).call("is_timed_shake", entry)) != bool(load(RUNNER_PATH).call("is_timed_shake", rebuilt)):
		return "Row %d is a shake with seconds and no fade or curve, which shakes and settles by itself whatever its seconds say; a shake card with seconds is a timed one, so it would play differently." % number
	return ""


## What each export of a card of your own plays as when a saved step leaves it out: the value a fresh copy of its script has.
static func own_defaults(card: Resource) -> Dictionary:
	var script: Script = card.get_script() as Script
	var fresh: Variant = script.call("new") if script != null and script.can_instantiate() else null
	var found: Dictionary = {}
	if fresh is Resource:
		for property: Dictionary in script.get_script_property_list():
			var export_name: String = str(property.get("name", ""))
			if int(property.get("usage", 0)) & PROPERTY_USAGE_STORAGE and export_name != "turned_off" and export_name != "timing":
				var held: Variant = (fresh as Resource).get(export_name)
				found[export_name] = (held as Resource).resource_path if held is Resource else held
	return found


## A step with every word it leaves out given what it plays as.
static func _filled(step: Dictionary, table: Dictionary) -> Dictionary:
	var made: Dictionary = COMMON_ABSENT.duplicate()
	made.merge(table, true)
	for key: Variant in step.keys():
		made[key] = step[key]
	if str(made.get("clock", "")).is_empty():
		made["clock"] = "game"
	if made.has("card_script"):
		made["card_script"] = _path_of(str(made["card_script"]))
	return made


## The file an address names: a uid text is read to the path it stands for, a path is itself.
static func _path_of(address: String) -> String:
	if address.begins_with("uid://"):
		var id: int = ResourceUID.text_to_id(address)
		return ResourceUID.get_id_path(id) if id != ResourceUID.INVALID_ID and ResourceUID.has_id(id) else address
	return address


## Whether two values of a step read the same: numbers within what a float keeps, everything else as it is.
static func same_value(left: Variant, right: Variant) -> bool:
	if left == null or right == null:
		return left == right
	if left is NodePath or right is NodePath:
		return str(left) == str(right)
	if (left is float or left is int) and (right is float or right is int):
		return is_equal_approx(float(left), float(right))
	return left == right


## {cards: the cards the steps make (a typed list), reason: "" or the first row that cannot move whole}.
static func analyse(holder: Object) -> Dictionary:
	var steps: Array = _list(holder, "steps")
	var made: Array = []
	var typed: Variant = holder.get("cards")
	var reason: String = ""
	for index: int in steps.size():
		var card: Resource = card_for(steps[index] as Dictionary) if steps[index] is Dictionary else null
		reason = why_not(steps[index], card, index + 1)
		if not reason.is_empty():
			break
		made.append(card)
	var shaped: Array = (typed as Array).duplicate() if typed is Array else []
	shaped.clear()
	shaped.append_array(made if reason.is_empty() else [])
	return {"cards": shaped, "reason": reason}


## Moves the steps of a holder across, in place. False (and nothing changed) when the holder is not an older list or a
## card cannot move whole; the reason is in `analyse`.
static func turn_over(holder: Object) -> bool:
	if not is_old(holder):
		return false
	var found: Dictionary = analyse(holder)
	if not str(found["reason"]).is_empty():
		return false
	holder.set("cards", found["cards"])
	# A new empty list of the same type: a list a copy of the scene shares is never cleared in place.
	var emptied: Array = (holder.get("steps") as Array).duplicate()
	emptied.clear()
	holder.set("steps", emptied)
	if holder is Resource:
		(holder as Resource).emit_changed()
	return true


## Whether two steps read the same: the same words, each holding the same value.
static func same_step(left: Dictionary, right: Dictionary) -> bool:
	if left.size() != right.size():
		return false
	for key: Variant in left.keys():
		if not right.has(key) or not same_value(left[key], right[key]):
			return false
	return true


## Whether two lists of steps read the same: the same cards in the same order, each word a card leaves out counted as what it plays
## as. The card editor asks it to tell the echo of its own edit (nothing to redraw) from a change made elsewhere (undo).
static func same_rows(left: Array, right: Array) -> bool:
	if left.size() != right.size():
		return false
	for index: int in left.size():
		if not (left[index] is Dictionary and right[index] is Dictionary):
			return false
		var one: Dictionary = left[index] as Dictionary
		var two: Dictionary = right[index] as Dictionary
		var table: Dictionary = {}
		if not one.has("card_script"):
			var script: GDScript = kind_script(str(one.get("verb", "")).strip_edges().to_lower())
			table = script.get_script_constant_map().get("ABSENT", {}) as Dictionary if script != null else {}
		var filled_one: Dictionary = _filled(one, table)
		var filled_two: Dictionary = _filled(two, table)
		if not same_step(filled_one, filled_two):
			return false
	return true


## What a holder ends with after an edit made in the card editor, which hands back plain steps. A row that reads exactly as
## one of the holder's own cards gives that very card back (so a card kept in a file of its own, or shared, stays that
## card); any other row makes a new card of its kind. {cards: the cards, in the order of the rows, reason: "" or why a row
## cannot be a card}. A holder that gets a reason keeps the rows as plain steps.
static func cards_for_edit(holder: Object, rows: Array) -> Dictionary:
	var held: Array = _list(holder, "cards")
	var held_steps: Array = []
	for card: Variant in held:
		held_steps.append(load(RUNNER_PATH).call("step_of_card", card) as Dictionary if card is Resource else {})
	var taken: Dictionary = {}
	var made: Array = []
	for index: int in rows.size():
		var row: Variant = rows[index]
		var reused: int = -1
		if row is Dictionary:
			for at: int in held.size():
				if not taken.has(at) and same_step(held_steps[at] as Dictionary, row as Dictionary):
					reused = at
					break
		if reused >= 0:
			taken[reused] = true
			made.append(held[reused])
			continue
		var card: Resource = card_for(row as Dictionary) if row is Dictionary else null
		var why: String = why_not(row, card, index + 1)
		if not why.is_empty():
			return {"cards": [], "reason": why}
		made.append(card)
	return {"cards": made, "reason": ""}


## "" when every card of an older list moves whole, else the first reason one cannot.
static func unkept_reason(holder: Object) -> String:
	if not is_old(holder):
		return ""
	return str(analyse(holder)["reason"])


## One move of a list between the two forms, done and undone. The same object throughout. It answers the same calls as
## the swaps of `table_conversion.gd`: apply() and revert().
class Swap extends RefCounted:
	var file: Resource = null
	var old_cards: Array = []
	var old_steps: Array = []
	var new_cards: Array = []

	func apply() -> void:
		var emptied: Array = old_steps.duplicate()
		emptied.clear()
		file.set("cards", new_cards)
		file.set("steps", emptied)
		file.emit_changed()

	func revert() -> void:
		file.set("cards", old_cards)
		file.set("steps", old_steps.duplicate(true))
		file.emit_changed()


## The move for `file`, or null when it is not an older list or cannot be moved whole. `rows` (when given) are the steps the
## list ends with after an edit in the cards, so the edit and the move are ONE undo step.
static func swap_for(file: Resource, rows: Variant = null) -> RefCounted:
	if not is_old(file):
		return null
	var wanted: Object = file
	if rows is Array:
		wanted = file.duplicate()
		var edited: Array = (file.get("steps") as Array).duplicate()
		edited.clear()
		edited.append_array(rows as Array)
		wanted.set("steps", edited)
	var found: Dictionary = analyse(wanted)
	if not str(found["reason"]).is_empty():
		return null
	var swap: Swap = Swap.new()
	swap.file = file
	swap.old_cards = _list(file, "cards").duplicate()
	swap.old_steps = _list(file, "steps").duplicate(true)
	swap.new_cards = found["cards"] as Array
	return swap

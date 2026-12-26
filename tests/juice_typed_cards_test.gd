# Godot EventSheets - juice cards as small resources of their own kind.
#
# What this pins: a card of each kind written by the builder says the step the player has always read (so the walk, the
# plan and the sounds are the same by construction), a word a saved card leaves out is given what it plays as and never the
# number a new card starts with, a list turns over only when every card moves whole, a player reads typed cards and plain
# steps in one list, two players sharing one list do not change each other's cards, and the base card gains only two words
# (a card of your own that exports `delay` still loads, one that exports `turned_off` is a parse error).
@tool
class_name JuiceTypedCardsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "juice_typed_cards_test"
const CONVERSION := "res://addons/eventforge/juice_cards_conversion.gd"
const PLAYER := "res://eventsheet_addons/juice/juice_player.gd"
const RUNNER := "res://eventsheet_addons/juice/moment_runner.gd"


static func run() -> bool:
	var passed: bool = true
	passed = _test_every_word_missing() and passed
	passed = _test_the_step_a_card_writes() and passed
	passed = _test_turning_over() and passed
	passed = _test_a_card_of_your_own() and passed
	passed = _test_a_player_reads_both() and passed
	passed = _test_sharing() and passed
	passed = _test_the_base() and passed
	passed = _test_the_clock_choice() and passed
	passed = _test_every_kind_has_a_class() and passed
	passed = _test_every_field_is_described() and passed
	passed = _test_a_list_is_read_once() and passed
	passed = _test_an_embedded_resource_is_kept() and passed
	passed = _test_a_missing_word_comes_from_the_descriptions() and passed
	passed = _test_an_edit_in_the_card_editor() and passed
	return passed


## A typed list of steps, the kind a holder keeps (set() refuses an untyped one without a word).
static func _typed(list: Array) -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	for step: Variant in list:
		made.append(step as Dictionary)
	return made


## The plain step a card stands for, in the form the walk reads it.
static func _step(card: Resource) -> Dictionary:
	return load(RUNNER).call("step_of_card", card) as Dictionary


static func _test_every_word_missing() -> bool:
	var conversion: GDScript = load(CONVERSION)
	var rows: Array = []
	for step: Dictionary in [{"verb": "shake"}, {"verb": "sound"}, {"verb": "hold_until"}, {"verb": "loop_back"}]:
		var card: Resource = conversion.call("card_for", step) as Resource
		var written: Dictionary = _step(card)
		var absent: Dictionary = (card.get_script() as GDScript).get_script_constant_map().get("ABSENT", {}) as Dictionary
		for key: Variant in absent.keys():
			var value: Variant = written.get(key, absent[key])
			rows.append(["%s: a missing %s plays as %s" % [step["verb"], key, str(absent[key])], conversion.call("same_value", value, absent[key]), true])
	# The words that matter most: a missing amount is full strength, a missing loop count is one, a missing tick is on.
	rows.append(["a shake with no amount is 1.0 strong, not the 0.4 of a new one", conversion.call("card_for", {"verb": "shake"}).get("amount"), 1.0])
	rows.append(["a new shake starts at 0.4", load("res://eventsheet_addons/juice/card_kinds/juice_shake_card.gd").new().get("amount"), 0.4])
	rows.append(["a loop back with no count loops once", conversion.call("card_for", {"verb": "loop_back"}).get("loops"), 1])
	rows.append(["a loop back with no ticks goes to a hold and a loop start", [conversion.call("card_for", {"verb": "loop_back"}).get("to_hold"), conversion.call("card_for", {"verb": "loop_back"}).get("to_loop_start")], [true, true]])
	rows.append(["a sound with no spread has none", conversion.call("card_for", {"verb": "sound"}).get("volume_spread_db"), 0.0])
	return SUPPORT.pins(NAME, rows)


static func _test_the_step_a_card_writes() -> bool:
	var conversion: GDScript = load(CONVERSION)
	var impact: Dictionary = {"verb": "shake", "amount": 0.45, "effect": "", "seconds": 0.0}
	var shake: Resource = conversion.call("card_for", impact) as Resource
	var timed: Resource = conversion.call("card_for", {"verb": "shake", "amount": 0.4, "seconds": 0.6, "fade_in": false, "fade_out": true}) as Resource
	var plain: Dictionary = _step(shake)
	var strong: Dictionary = _step(timed)
	var named: Resource = conversion.call("card_for", {"verb": "hold_until", "seconds": 0.2, "label": "Wait", "active": false, "delay": 0.1, "chance": 50.0}) as Resource
	var holds: Dictionary = _step(named)
	return SUPPORT.pins(NAME, [
		["the shipped impact shake writes the step it came from", [plain["verb"], plain["amount"], plain["seconds"]], ["shake", 0.45, 0.0]],
		["it stays the shake that settles by itself: no fade word", [plain.has("fade_in"), plain.has("fade_out"), bool(load(RUNNER).call("is_timed_shake", plain))], [false, false, false]],
		["a timed shake keeps both ticks", [strong["fade_in"], strong["fade_out"], bool(load(RUNNER).call("is_timed_shake", strong))], [false, true, true]],
		["the card's name is the resource's name", named.resource_name, "Wait"],
		["a switched off card says so", holds["active"], false],
		["its timing is written only where it differs", [holds["delay"], holds["chance"], holds.has("repeat"), holds.has("clock")], [0.1, 50.0, false, false]],
		["a card with no timing holds no timing", shake.get("timing"), null],
		["the step is the same dictionary the list has always held", (shake.call("to_step") as Dictionary).keys().size() > 0, true],
	])


static func _test_turning_over() -> bool:
	var conversion: GDScript = load(CONVERSION)
	var impact: Resource = load("res://eventsheet_addons/juice/impact.tres").duplicate(true)
	var shipped: Array = (impact.get("steps") as Array).duplicate(true)
	var found: Dictionary = conversion.call("analyse", impact) as Dictionary
	var holder: Resource = load("res://eventsheet_addons/moment_resource/juice_list.gd").new()
	holder.set("steps", _typed([{"verb": "shake", "amount": 0.45, "effect": "", "seconds": 0.0}, {"verb": "hold_until", "seconds": 0.0}, {"verb": "loop_back", "seconds": 0.25, "loops": 2}]))
	var before: Array = (holder.get("steps") as Array).duplicate(true)
	var moved: bool = bool(conversion.call("turn_over", holder))
	var played: Array = load(RUNNER).call("steps_of", holder) as Array
	var stays: Resource = load("res://eventsheet_addons/moment_resource/juice_list.gd").new()
	stays.set("steps", _typed([{"verb": "shake", "amount": 0.45, "seconds": 0.0}, {"verb": "shake", "amount": 0.3, "seconds": 0.4}]))
	var stays_found: Dictionary = conversion.call("analyse", stays) as Dictionary
	var unknown: Resource = load("res://eventsheet_addons/moment_resource/juice_list.gd").new()
	unknown.set("steps", _typed([{"verb": "sound", "amuont": 0.2}]))
	var unknown_found: Dictionary = conversion.call("analyse", unknown) as Dictionary
	var lost: Resource = load("res://eventsheet_addons/moment_resource/juice_list.gd").new()
	lost.set("steps", _typed([{"verb": "sound", "stream": "res://not_there.ogg"}]))
	var lost_found: Dictionary = conversion.call("analyse", lost) as Dictionary
	return SUPPORT.pins(NAME, [
		["the shipped Impact turns over whole, every one of its kinds having a class", [str(found["reason"]), (found["cards"] as Array).size(), (impact.get("steps") as Array) == shipped], ["", 4, true]],
		["a list whose kinds all have classes turns over", [moved, (holder.get("cards") as Array).size(), (holder.get("steps") as Array).size()], [true, 3, 0]],
		["the player plays the same steps from the cards as from the steps", _same_steps(before, played), true],
		["a shake with seconds and no fade is named and kept", [str(stays_found["reason"]).contains("Row 2"), (stays_found["cards"] as Array).size()], [true, 0]],
		["a word the kind has no field for is named", str(unknown_found["reason"]).contains("amuont"), true],
		["a sound file that is not there is named", str(lost_found["reason"]).contains("stream"), true],
	])


static func _test_a_card_of_your_own() -> bool:
	var conversion: GDScript = load(CONVERSION)
	var step: Dictionary = {"card_script": "res://eventsheet_addons/juice/screen_flash_card.gd", "colour": Color(1.0, 0.0, 0.0, 1.0), "seconds": 0.2, "label": "Red flash", "delay": 0.05}
	var card: Resource = conversion.call("card_for", step) as Resource
	var back: Dictionary = _step(card)
	var holder: Resource = load("res://eventsheet_addons/moment_resource/juice_list.gd").new()
	holder.set("steps", _typed([step]))
	var moved: bool = bool(conversion.call("turn_over", holder))
	return SUPPORT.pins(NAME, [
		["a card of your own is the card itself in the list", [str(card.get_script().get_global_name()), card.get("seconds"), card.resource_name], ["ScreenFlashCard", 0.2, "Red flash"]],
		["it writes the address of its script and its exports back", [load(CONVERSION).call("_path_of", str(back["card_script"])), back["colour"], back["seconds"], back["delay"]], [step["card_script"], Color(1.0, 0.0, 0.0, 1.0), 0.2, 0.05]],
		["a list of your own cards turns over", [moved, (holder.get("cards") as Array).size()], [true, 1]],
		["its length is its seconds, as the base says", card.call("length"), 0.2],
	])


static func _same_steps(left: Array, right: Array) -> bool:
	var conversion: GDScript = load(CONVERSION)
	if left.size() != right.size():
		return false
	for index: int in left.size():
		var verb: String = str((left[index] as Dictionary).get("verb", ""))
		var table: Dictionary = (conversion.call("kind_script", verb) as GDScript).get_script_constant_map().get("ABSENT", {}) as Dictionary
		var one: Dictionary = conversion.call("_filled", left[index], table) as Dictionary
		var two: Dictionary = conversion.call("_filled", right[index], table) as Dictionary
		for key: Variant in one.keys():
			if not bool(conversion.call("same_value", one[key], two.get(key))):
				return false
		if one.size() != two.size():
			return false
	return true


static func _test_a_player_reads_both() -> bool:
	var conversion: GDScript = load(CONVERSION)
	var player: Node = load(PLAYER).new() as Node
	var shake: Resource = conversion.call("card_for", {"verb": "shake", "amount": 0.45, "seconds": 0.0}) as Resource
	player.set("cards", [shake] as Array[JuiceCard])
	player.set("steps", [{"verb": "hitstop", "amount": 0.0, "seconds": 0.06}] as Array[Dictionary])
	var read: Array = player.call("_steps_now") as Array
	var length: float = float(player.call("duration_of", read)) if player.has_method("duration_of") else -1.0
	var old_player: Node = load(PLAYER).new() as Node
	old_player.set("steps", [{"verb": "shake", "amount": 0.45, "seconds": 0.0}, {"verb": "hitstop", "amount": 0.0, "seconds": 0.06}] as Array[Dictionary])
	var old_read: Array = old_player.call("_steps_now") as Array
	var old_length: float = float(old_player.call("duration_of", old_read)) if old_player.has_method("duration_of") else -1.0
	var plain: Node = load(PLAYER).new() as Node
	plain.set("steps", [{"verb": "shake", "amount": 0.45, "seconds": 0.0}] as Array[Dictionary])
	var same_array: bool = is_same(plain.call("_steps_now"), plain.get("steps"))
	var rows: Array = [
		["typed cards are read first, then the plain steps", [read.size(), (read[0] as Dictionary)["verb"], (read[1] as Dictionary)["verb"]], [2, "shake", "hitstop"]],
		["the list is as long as the same list kept the older way", length, old_length],
		["a list with no typed cards is answered with its own array", same_array, true],
	]
	player.free()
	old_player.free()
	plain.free()
	return SUPPORT.pins(NAME, rows)


static func _test_sharing() -> bool:
	var conversion: GDScript = load(CONVERSION)
	var shared: Array[JuiceCard] = [conversion.call("card_for", {"verb": "shake", "amount": 0.45, "seconds": 0.0}) as JuiceCard]
	var first: Node = load(PLAYER).new() as Node
	var second: Node = load(PLAYER).new() as Node
	first.set("cards", shared)
	second.set("cards", shared)
	var own: Array = first.call("_own_list") as Array
	own[0]["amount"] = 9.0
	var rows: Array = [
		["an edit by name turns this player's cards into its own steps", [(first.get("cards") as Array).size(), (first.get("steps") as Array).size(), own[0]["amount"]], [0, 1, 9.0]],
		["the other player and the shared card are not changed", [(second.get("cards") as Array).size(), (shared[0] as Resource).get("amount"), (second.call("_steps_now") as Array)[0]["amount"]], [1, 0.45, 0.45]],
	]
	first.free()
	second.free()
	return SUPPORT.pins(NAME, rows)


## A script's own enum loses to an autoload of the same name: Godot reads the word as the autoload and refuses the
## script. `Clock` is a likely name for a game's day and night, so the choice of clock goes by a rarer one. The two
## numbers are what a saved scene keeps.
static func _test_the_clock_choice() -> bool:
	var timing: GDScript = load("res://eventsheet_addons/juice/juice_timing.gd")
	var constants: Dictionary = timing.get_script_constant_map()
	var saved: Resource = timing.new()
	saved.set("clock", 1)
	var step: Dictionary = {}
	saved.call("write_into", step)
	return SUPPORT.pins(NAME, [
		["no enum here is named Clock, a likely autoload", constants.has("Clock"), false],
		["the choice of clock keeps its two numbers", constants.get("JuiceTimeSource"), {"GAME": 0, "REAL": 1}],
		["a clock saved as 1 is still real time", step, {"clock": "real"}],
	])


static func _test_the_base() -> bool:
	var own_ok: GDScript = GDScript.new()
	own_ok.source_code = "extends JuiceCard\n\n@export var delay: float = 2.0\n@export var chance: float = 0.5\n"
	var own_clash: GDScript = GDScript.new()
	own_clash.source_code = "extends JuiceCard\n\n@export var turned_off: bool = true\n"
	var members: PackedStringArray = PackedStringArray()
	for property: Dictionary in (load("res://eventsheet_addons/juice/juice_card.gd") as GDScript).get_script_property_list():
		if int(property.get("usage", 0)) & PROPERTY_USAGE_EDITOR:
			members.append(str(property["name"]))
	return SUPPORT.pins(NAME, [
		["the base gains only turned_off and timing as settings", members, PackedStringArray(["turned_off", "timing"])],
		["a card of your own that exports delay and chance still loads", own_ok.reload(), OK],
		["a card that exports turned_off is a parse error", own_clash.reload() != OK, true],
	])


static func _kinds() -> Array:
	return EventSheetFeedbackCardSchema.schema().get("kinds", []) as Array


static func _test_every_kind_has_a_class() -> bool:
	var rows: Array = []
	var missing: PackedStringArray = PackedStringArray()
	var not_juice: PackedStringArray = PackedStringArray()
	for entry: Variant in _kinds():
		var word: String = str((entry as Dictionary).get("kind", ""))
		var script: GDScript = load(CONVERSION).call("kind_script", word) as GDScript
		if script == null:
			missing.append(word)
			continue
		if not str(script.get_global_name()).begins_with("Juice") or not str(script.get_global_name()).ends_with("Card"):
			not_juice.append(word)
	rows.append(["every kind of card has a class of its own", missing, PackedStringArray()])
	rows.append(["every class name begins with Juice and ends with Card", not_juice, PackedStringArray()])
	rows.append(["Emit Signal's word is not a variable called signal", (load("res://eventsheet_addons/juice/card_kinds/juice_emit_signal_card.gd").new() as Resource).get("signal_name"), ""])
	return SUPPORT.pins(NAME, rows)


## Every field a card draws says what it is, in a brief sentence (the card editor shows it as a tooltip, and the written
## classes carry it as their doc comment).
static func _test_every_field_is_described() -> bool:
	var bare: PackedStringArray = PackedStringArray()
	for entry: Variant in _kinds():
		for field: Variant in (entry as Dictionary).get("fields", []):
			var drawer: String = str((field as Dictionary).get("drawer", "")).get_slice(":", 0)
			if drawer == "note" or drawer == "custom":
				continue
			if str((field as Dictionary).get("help", "")).strip_edges().is_empty():
				bare.append("%s.%s" % [(entry as Dictionary).get("kind", ""), (field as Dictionary).get("key", "")])
	return SUPPORT.pins(NAME, [["every field has a description", bare, PackedStringArray()]])


static func _test_a_list_is_read_once() -> bool:
	var conversion: GDScript = load(CONVERSION)
	var runner: GDScript = load(RUNNER)
	var first: Resource = conversion.call("card_for", {"verb": "shake", "amount": 0.45, "seconds": 0.0}) as Resource
	var second: Resource = conversion.call("card_for", {"verb": "hitstop", "amount": 0.0, "seconds": 0.06}) as Resource
	var holder: Resource = load("res://eventsheet_addons/moment_resource/juice_list.gd").new()
	holder.set("cards", [first] as Array[JuiceCard])
	var read_one: Array = runner.call("steps_of", holder) as Array
	var read_two: Array = runner.call("steps_of", holder) as Array
	first.set("amount", 0.9)
	var after_change: Array = runner.call("steps_of", holder) as Array
	var cards: Array = holder.get("cards") as Array
	cards.append(second)
	var after_append: Array = runner.call("steps_of", holder) as Array
	holder.set("cards", [] as Array[JuiceCard])
	var emptied: Array = runner.call("steps_of", holder) as Array
	first.set("amount", 0.1)
	return SUPPORT.pins(NAME, [
		["reading a typed list twice gives the very same steps (read once)", is_same(read_one, read_two), true],
		["the list was read when its cards were assigned", read_one.size(), 1],
		["a card that changes is read again", after_change[0]["amount"], 0.9],
		["a card appended by a script is seen", after_append.size(), 2],
		["a list emptied reads as nothing", emptied.size(), 0],
		["a card that is no longer in the list does not wake it", (first.get_signal_connection_list("changed") as Array).size(), 0],
	])


static func _test_an_embedded_resource_is_kept() -> bool:
	var conversion: GDScript = load(CONVERSION)
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	var curve: Curve = Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var sound: Resource = conversion.call("card_for", {"verb": "sound", "stream": stream}) as Resource
	var shake: Resource = conversion.call("card_for", {"verb": "shake", "amount": 0.3, "seconds": 0.5, "fade_in": false, "fade_out": false, "curve": curve}) as Resource
	var sound_step: Dictionary = _step(sound)
	var shake_step: Dictionary = _step(shake)
	var holder: Resource = load("res://eventsheet_addons/moment_resource/juice_list.gd").new()
	holder.set("steps", _typed([{"verb": "sound", "stream": stream}, {"verb": "shake", "amount": 0.3, "seconds": 0.5, "fade_in": false, "fade_out": false, "curve": curve}]))
	var moved: bool = bool(conversion.call("turn_over", holder))
	var back: Array = load(RUNNER).call("steps_of", holder) as Array
	var path: String = "user://juice_embedded_%d.tres" % OS.get_process_id()
	var saved: Error = ResourceSaver.save(holder, path)
	var reopened: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Resource
	var again: Array = load(RUNNER).call("steps_of", reopened) as Array
	DirAccess.remove_absolute(path)
	return SUPPORT.pins(NAME, [
		["a sound made inside the card is written as itself, not as nothing", is_same(sound_step["stream"], stream), true],
		["a curve made inside the card is written as itself", is_same(shake_step["curve"], curve), true],
		["a list holding them turns over", moved, true],
		["the steps after turning over still hold both", [is_same((back[0] as Dictionary)["stream"], stream), is_same((back[1] as Dictionary)["curve"], curve)], [true, true]],
		["saved and opened again they are still there", [saved, (again[0] as Dictionary)["stream"] is AudioStreamWAV, (again[1] as Dictionary)["curve"] is Curve, ((again[1] as Dictionary)["curve"] as Curve).point_count], [OK, true, true, 2]],
		["the player reads an embedded sound", load(PLAYER).call("_stream_at", stream) is AudioStreamWAV, true],
		["and an embedded curve", load(RUNNER).call("curve_of", {"curve": curve}) == curve, true],
	])


## What a missing word plays as is written in the card descriptions, and the written classes carry exactly that.
static func _test_a_missing_word_comes_from_the_descriptions() -> bool:
	var wrong: PackedStringArray = PackedStringArray()
	for entry: Variant in _kinds():
		var kind: Dictionary = entry as Dictionary
		var script: GDScript = load(CONVERSION).call("kind_script", str(kind.get("kind", ""))) as GDScript
		if script == null:
			continue
		var absent: Dictionary = script.get_script_constant_map().get("ABSENT", {}) as Dictionary
		for field: Variant in kind.get("fields", []):
			var entry_field: Dictionary = field as Dictionary
			var key: String = str(entry_field.get("key", ""))
			if entry_field.has("unset") and absent.has(key) and not bool(load(CONVERSION).call("same_value", entry_field["unset"], absent[key])):
				wrong.append("%s.%s" % [kind.get("kind", ""), key])
	return SUPPORT.pins(NAME, [["each class says a missing word plays as the description says", wrong, PackedStringArray()]])


## The card editor hands back plain steps; the cards that did not change come back as themselves, the edited one is made anew.
static func _test_an_edit_in_the_card_editor() -> bool:
	var conversion: GDScript = load(CONVERSION)
	var first: Resource = conversion.call("card_for", {"verb": "shake", "amount": 0.45, "seconds": 0.0}) as Resource
	var second: Resource = conversion.call("card_for", {"verb": "hitstop", "amount": 0.0, "seconds": 0.06}) as Resource
	var holder: Resource = load("res://eventsheet_addons/moment_resource/juice_list.gd").new()
	holder.set("cards", [first, second] as Array[JuiceCard])
	var rows: Array = (load(RUNNER).call("steps_of", holder) as Array).duplicate(true)
	var same: Dictionary = conversion.call("cards_for_edit", holder, rows) as Dictionary
	(rows[1] as Dictionary)["seconds"] = 0.5
	var edited: Dictionary = conversion.call("cards_for_edit", holder, rows) as Dictionary
	var echo_rows: Array = [{"verb": "shake", "amount": 0.45}, {"verb": "hitstop", "amount": 0.0, "seconds": 0.06}]
	var unknown: Dictionary = conversion.call("cards_for_edit", holder, [{"verb": "shake", "amuont": 1.0}]) as Dictionary
	return SUPPORT.pins(NAME, [
		["rows that read as the cards give those very cards back", [(same["cards"] as Array)[0] == first, (same["cards"] as Array)[1] == second, str(same["reason"])], [true, true, ""]],
		["an edited row makes a new card and the rest stay", [(edited["cards"] as Array)[0] == first, (edited["cards"] as Array)[1] == second, (edited["cards"] as Array)[1].get("seconds")], [true, false, 0.5]],
		["a row that cannot be a card is named", [(unknown["cards"] as Array).size(), str(unknown["reason"]).contains("amuont")], [0, true]],
		["the echo of an edit (fewer words) reads as the cards it made", [conversion.call("same_rows", echo_rows, load(RUNNER).call("steps_of", holder)), conversion.call("same_rows", echo_rows, rows)], [true, false]],
	])

@tool
class_name SearchDirectionsTest
extends RefCounted

# Godot EventSheets - a typed sentence never gets a row that says the opposite, or one its node cannot run.
#
# Typed into the real add window and the quick add box over the scene of the phrases test: comparisons said
# with every word for more and for less, switching words over every row whose name has one, the everyday
# phrases on a sheet of a plain Node2D and of an Area2D, and a scene that has an enemy and two labels.

const SUPPORT := preload("res://tests/support.gd")
const PHRASES := preload("res://tests/search_phrases_test.gd")
const RowSearch := preload("res://addons/eventsheet/editor/row_search.gd")
const Directions := preload("res://addons/eventsheet/editor/search_directions.gd")
const Words := preload("res://addons/eventsheet/editor/search_words.gd")
const NAME := "search_directions_test"

const DISTANCE := "global_position.distance_to(get_parent().global_position) <= maxf(100, 0.0)"

## Add event, and quick add with an event selected: [typed, the test it writes].
const COMPARED: Array = [
	["score no more than 5", "score <= 5"], ["no more than 5 score", "score <= 5"], ["score no less than 5", "score >= 5"],
	["score over 5", "score > 5"], ["score under 5", "score < 5"], ["score is over 5", "score > 5"],
	["score 5 or more", "score >= 5"], ["score 5 or less", "score <= 5"], ["score fewer than 5", "score < 5"],
	["speed is slower than 50", "speed < 50"], ["speed is faster than 50", "speed > 50"],
	["score above 5 and below 10", ""], ["score never above 5", ""],
	["distance less than 100", DISTANCE], ["distance under 100", DISTANCE], ["distance no more than 100", DISTANCE],
	["distance greater than 100", "not (%s)" % DISTANCE], ["distance over 100", "not (%s)" % DISTANCE],
	["distance to player more than 100", "not (%s)" % DISTANCE],
	["distance at least 100", ""], ["distance is 100", ""], ["distance is not 100", ""],
	["fps above 30", ""], ["fps over 60", ""], ["fps at least 30", ""], ["fps is 30", ""],
	["shop is enabled", "not ($\"../Shop\".disabled)"], ["shop is not enabled", "$\"../Shop\".disabled"],
	["coin is not hidden", "$\"../Coin\".visible"], ["off floor", "not is_on_floor()"], ["off screen", ""],
]

## Add action, and quick add with an event selected: [typed, the line it writes].
const SWITCHED: Array = [
	["enable shop", "$\"../Shop\".disabled = false"], ["disable shop", "$\"../Shop\".disabled = true"],
	["show shop", "$\"../Shop\".show()"], ["hide shop", "$\"../Shop\".hide()"],
	["enable coin", ""], ["disable coin", ""], ["enable", ""], ["disable", ""], ["disable collision", ""],
	["turn shop off", ""], ["subtract 5 score", "score -= 5"], ["remove 5 score", "score -= 5"], ["add 5 score", "score += 5"],
	["stop timer", "$\"../Cooldown\".stop()"], ["stop animator", "$\"../Animator\".stop(false)"],
	["set text", "$\"../Score\".text = str(\"Hello\")"], ["show text", "$\"../Score\".text = str(\"Hello\")"],
	["play animation", "$\"../Animator\".play(&\"idle\")"], ["fps over 60", ""],
	["disable vsync", "DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if false else DisplayServer.VSYNC_DISABLED)"],
]

## The everyday phrases whose row needs a body that moves, on a node that is none: [mode, typed].
const NEEDS_A_BODY: Array = [
	["append_action", "move right"], ["append_action", "move left"], ["append_action", "knockback"],
	["new_event", "is on floor"], ["new_event", "is moving"],
]

## In a scene with an enemy and a score label, Godot's own row leads: [mode, typed, the highlighted row].
const WITH_AN_ENEMY: Array = [
	["append_action", "spawn enemy", "Core::SpawnNewCopy"], ["append_action", "spawn coin", "Core::SpawnNewCopy"],
	["append_action", "instantiate enemy", "Core::SpawnNewCopy"], ["append_action", "create enemy", "Core::SpawnNewCopy"],
	["append_action", "show score", "Core::ShowNode @ ../Score"],
	["append_action", "destroy enemy", "Core::QueueFreeNode @ ../Enemy"],
	["append_action", "set text", "Core::SetLabelText"],
	["append_action", "save game", "library Save System · Save Game"],
	["append_action", "take damage", "library Health · Take Damage"],
	["append_action", "fade out", "library Fade · Fade Out"],
]

const MORE: PackedStringArray = ["above", "over", "more than", "greater than", "at least", "no less than", "exceeds"]
const LESS: PackedStringArray = ["below", "under", "less than", "fewer than", "at most", "no more than"]


static func run() -> bool:
	EventSheetPackLibrary.warm_search()
	EventSheetPackLibrary.finish_warm()
	var ok: bool = _in_the_scene("CharacterBody2D", false, func(picker: ACEPickerDialog, root: Node, path: String) -> bool:
		var held: bool = _what_is_written(picker, root, path)
		held = _no_comparison_is_turned_round(picker) and held
		return _no_switch_is_turned_round(picker) and held)
	for host: String in ["Node2D", "Area2D"]:
		ok = _in_the_scene(host, false, _no_row_the_node_cannot_run.bind(host)) and ok
	ok = _in_the_scene("CharacterBody2D", true, _godots_own_row_leads) and ok
	return _the_window_asks_which_node() and ok


## Runs `asked(picker, root, script path)` over the scene of the phrases test, its player a `host`.
static func _in_the_scene(host: String, more: bool, asked: Callable) -> bool:
	var path: String = SUPPORT.own_path("search_directions/%s.gd" % host.to_lower())
	var source: String = PHRASES.SOURCE.replace("CharacterBody2D", host)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(source)
	file.close()
	var root: Node = PHRASES._level(load(path) as Script, host, more)
	var sheet: EventSheetResource = SUPPORT.reopen(source, true, path)
	sheet.external_source_path = path
	var made: Dictionary = PHRASES._picker(sheet, root)
	var ok: bool = asked.call(made["picker"], root, path)
	(made["host"] as Node).free()
	root.free()
	return ok


static func _what_is_written(picker: ACEPickerDialog, root: Node, path: String) -> bool:
	var pins: Array = []
	for row: Array in COMPARED:
		pins.append(["the window: %s" % row[0], PHRASES._added_from_the_window(picker, root, path, row[0]), row[1]])
		pins.append(["quick add: %s" % row[0],
			PHRASES._written(picker, root, path, true, row[0]).trim_prefix("func _process(_delta: float) -> void: / "),
			"" if str(row[1]).is_empty() else "if %s: / pass" % row[1]])
	for row: Array in SWITCHED:
		pins.append(["quick add: %s" % row[0], PHRASES._written(picker, root, path, true, row[0]), row[1]])
	picker.open("append_action", false, null)
	for row: Array in [["enable shop", "Core::SetButtonDisabled @ ../Shop disabled=false"], ["enable coin", ""],
			["disable coin", ""], ["enable", ""], ["fog off", "Core::SetFog on=false"], ["unmute bus", "Core::SetBusMute muted=false"],
			["fps over 60", ""], ["score over 5", ""]]:
		pins.append(["Add action: %s" % row[0], PHRASES._highlighted(picker, row[0]), row[1]])
	return SUPPORT.pins(NAME, pins)


## Every row that compares a number, asked for with a word for more and one for less, the words taken in turn:
## what is highlighted asks the way that was typed. The rows are the vocabulary's, so a new one is asked too.
static func _no_comparison_is_turned_round(picker: ACEPickerDialog) -> bool:
	picker.open("new_event", false, null)
	var turned: PackedStringArray = PackedStringArray()
	var asked: int = 0
	for thing: String in _things_compared(picker._registry):
		for word: String in [MORE[asked / 2 % MORE.size()], LESS[asked / 2 % LESS.size()]]:
			var typed: String = "%s %s 5" % [thing, word]
			var way: String = _way_of(_lead(picker, typed))
			asked += 1
			if not way.is_empty() and way != (">" if MORE.has(word) else "<"):
				turned.append(typed)
	return SUPPORT.pins(NAME, [
		["the comparing rows were asked (%d sentences)" % asked, asked > 40, true],
		["no comparison is answered the other way", turned, PackedStringArray()],
	])


## What the comparing rows measure: their names without the words that say which way.
static func _things_compared(registry: EventSheetACERegistry) -> Dictionary:
	var things: Dictionary = {"score": true, "speed": true, "distance to player": true}
	for definition: ACEDefinition in registry.get_all_definitions():
		if not Directions.operator_of(definition).left(1) in ["<", ">"] or bool(definition.metadata.get("hidden", false)):
			continue
		var kept: PackedStringArray = PackedStringArray()
		for word: String in Words.words_of(definition.display_name.get_slice("(", 0)):
			if Directions.sides_of([Words.stem(word)]).is_empty() and not word in ["is", "than", "for"]:
				kept.append(word)
		if not kept.is_empty():
			things[" ".join(kept)] = true
	return things


## "<" or ">" for a row that asks for less or more, "" for no row, and "?" for one that compares nothing.
static func _way_of(lead: ACEDefinition) -> String:
	if lead == null:
		return ""
	if lead.id == "CompareVar":
		return str((lead.metadata.get(ACEPickerDialog.SCENE_PREFILL_META, {}) as Dictionary).get("op", "?")).left(1)
	var op: String = Directions.operator_of(lead)
	if lead.metadata.has(RowSearch.INVERTED_META):
		op = Directions.OPPOSITES.get(op, "")
	return "?" if op.is_empty() else op.left(1)


static func _lead(picker: ACEPickerDialog, typed: String) -> ACEDefinition:
	return RowSearch.find(typed, picker._registry.get_all_definitions(),
		picker._search_context(typed, str(picker._context["mode"]), false)).get("lead")


## Every row whose name says one side of a pair ("Turn Fog On", "Stop Timer", "Is Visible"), asked for with
## a word of each side in its place, the words taken in turn: what is highlighted never says or does the other side.
static func _no_switch_is_turned_round(picker: ACEPickerDialog) -> bool:
	picker.open("new_event", false, null)
	var turned: PackedStringArray = PackedStringArray()
	var asked: int = 0
	var seen: Dictionary = {}
	for definition: ACEDefinition in picker._registry.get_all_definitions():
		if definition.ace_type == ACEDefinition.ACEType.EXPRESSION or bool(definition.metadata.get("hidden", false)):
			continue
		var words: PackedStringArray = Words.words_of(definition.display_name.get_slice("(", 0))
		for pair: int in Directions.sides_of(Array(Words.stems_of(" ".join(words))), true) if words.size() < 5 else {}:
			if pair == Directions.MORE_OR_LESS or words[0] == "on":
				continue
			for at: int in words.size():
				if not Directions.sides_of([Words.stem(words[at])]).has(pair):
					continue
				for side: int in 2:
					var words_for_it: Array = Directions.SIDES["en"][pair][side]
					for word: String in [words_for_it[asked / 2 % words_for_it.size()]]:
						var said: PackedStringArray = words.duplicate()
						said[at] = word
						var typed: String = " ".join(said)
						if seen.has(typed) or typed.begins_with("on "):
							continue
						seen[typed] = true
						picker._context["mode"] = "append_action" if definition.ace_type == ACEDefinition.ACEType.ACTION else "new_event"
						asked += 1
						if _side_of(_lead(picker, typed), pair, side) != side:
							turned.append(typed)
				break
	return SUPPORT.pins(NAME, [
		["the switching rows were asked (%d sentences)" % asked, asked > 100, true],
		["no switch is answered the other way", turned, PackedStringArray()],
	])


## Which side of a pair a highlighted row stands for as it would be added, `typed` when it says neither.
static func _side_of(lead: ACEDefinition, pair: int, typed: int) -> int:
	if lead == null:
		return typed
	var held: Dictionary = Directions.switch_of(lead, pair)
	if not held.is_empty():
		var value: String = str((lead.metadata.get(ACEPickerDialog.SCENE_PREFILL_META, {}) as Dictionary).get(
			held["id"], str(held["opens"])))
		return held["side"] if value == "true" else 1 - int(held["side"])
	var side: int = int(Directions.sides_of(Array(Words.stems_of(lead.display_name.trim_prefix("On "))), true).get(pair, typed))
	return 1 - side if lead.metadata.has(RowSearch.INVERTED_META) and side != typed else side


## On a sheet whose node is a `host`, nothing highlighted is for another class unless it names a node, or has
## the field that asks for one.
static func _no_row_the_node_cannot_run(picker: ACEPickerDialog, root: Node, path: String, host: String) -> bool:
	var pins: Array = []
	var cannot: PackedStringArray = PackedStringArray()
	for table: Array in [["new_event", PHRASES.EVENTS], ["append_action", PHRASES.ACTIONS]]:
		picker.open(table[0], false, null)
		for row: Array in table[1]:
			PHRASES._highlighted(picker, row[0])
			var lead: ACEDefinition = picker._selected_definition if picker._tree.get_selected() != null else null
			if lead != null and RowSearch.is_for_another_class(lead, host) \
					and not lead.metadata.has(ACEPickerDialog.SCENE_TARGET_META) and not RowSearch._takes(lead, "target"):
				cannot.append(row[0])
	pins.append(["%s: every row highlighted can run here" % host, cannot, PackedStringArray()])
	for row: Array in NEEDS_A_BODY:
		picker.open(row[0], false, null)
		var said: String = PHRASES._highlighted(picker, row[1])
		pins.append(["%s: %s highlights no row of a moving body" % [host, row[1]], said if said.begins_with("Core::") else "", ""])
		pins.append(["%s: quick add writes nothing for %s" % [host, row[1]],
			PHRASES._written(picker, root, path, row[0] == "append_action", row[1]), ""])
	picker.open("append_action", false, null)
	pins.append(["%s: the one label is the one written on" % host,
		PHRASES._written(picker, root, path, true, "set text"), "$\"../Score\".text = str(\"Hello\")"])
	return SUPPORT.pins(NAME, pins)


static func _godots_own_row_leads(picker: ACEPickerDialog, root: Node, path: String) -> bool:
	var pins: Array = []
	for row: Array in WITH_AN_ENEMY:
		picker.open(row[0], false, null)
		pins.append(["with an enemy in the scene: %s" % row[1], PHRASES._highlighted(picker, row[1]), row[2]])
	pins.append(["quick add picks neither of two labels", PHRASES._written(picker, root, path, true, "set text"), ""])
	picker.open("new_event", false, null)
	PHRASES._highlighted(picker, "enemy dies")
	pins.append(["enemy dies deletes nothing", picker._selected_definition != null
		and picker._selected_definition.ace_type == ACEDefinition.ACEType.ACTION, false])
	return SUPPORT.pins(NAME, pins)


## The parameters window says which class of node to choose while "On node" is empty, and Done stays off.
static func _the_window_asks_which_node() -> bool:
	var pins: Array = []
	var registry := EventSheetACERegistry.new()
	registry.refresh_from_sources([], true)
	var sheet := EventSheetResource.new()
	for row: Array in [["Area2D", "append_action", "", true], ["Area2D", "append_action", "$Score", false],
			["Label", "append_action", "", false], ["Area2D", "replace_action", "", false]]:
		sheet.host_class = row[0]
		var host := Node.new()
		var dialog := ACEParamsDialog.new()
		dialog.init_dialog(host)
		dialog._lint_context_provider = func() -> EventSheetResource: return sheet
		dialog.open_with_values(registry.find_definition("Core", "SetLabelText"), {"mode": row[1]},
			{"value": "\"Hi\"", "target": row[2]})
		dialog._refresh_live_reading()
		pins.append(["%s, %s, On node \"%s\": Done is off" % row.slice(0, 3), dialog._dialog.get_ok_button().disabled, row[3]])
		pins.append(["%s, %s, On node \"%s\": what is said" % row.slice(0, 3), str(dialog._note_for("target").get("body", "")),
			"This sheet's node is an Area2D. Choose a Label." if row[3] else ""])
		host.free()
	return SUPPORT.pins(NAME, pins)

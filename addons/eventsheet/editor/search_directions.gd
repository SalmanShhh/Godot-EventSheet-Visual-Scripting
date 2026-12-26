# Godot EventSheets - which way a sentence points, held against which way a row points.
#
# "distance greater than 100" and "distance less than 100" say the same words but one, and the row for either
# answers one of them only. So a row the search would highlight is asked here first: a row that says or does
# the other direction is taken the other way round where that is exact (a condition added inverted, a field
# that is true or false given the other answer), and is not highlighted where it is not.
#
# Directions are read from general words and from what a row writes, never from a list of rows.
@tool
extends RefCounted

const Words := preload("res://addons/eventsheet/editor/search_words.gd")

const FITS := 0
const INVERTED := 1
const OTHER_WAY := 2

const OPPOSITES: Dictionary = {"==": "!=", "!=": "==", ">": "<=", "<=": ">", "<": ">=", ">=": "<"}

## Pairs of sides: [words one way, words the other way, whether a thing is always one of the two]. Of the
## pairs that are, a row for one side answers the other when it is turned round.
const SIDES: Dictionary = {
	"en": [
		[["enable", "activate", "on"], ["disable", "deactivate", "off"], true],
		[["show", "visible", "appear"], ["hide", "hidden", "invisible", "disappear"], true],
		[["mute"], ["unmute"], true],
		[["lock"], ["unlock"], true],
		[["start", "begin", "play", "resume", "continue"], ["stop", "end", "halt", "pause"], false],
		[["open"], ["close"], false],
		[["add", "increase"], ["subtract", "decrease"], false],
		[["above", "over", "more", "greater", "higher", "farther", "longer", "steeper", "older"],
			["below", "under", "less", "fewer", "lower", "nearer", "closer", "within", "shorter", "younger"], false],
		[["press"], ["release"], false],
		[["play"], ["finish", "complete"], false],
		[["sleep"], ["wake", "awake"], true],
		[["freeze"], ["unfreeze"], true],
	],
}

## Words for what is stood on, and the words for leaving it. A sentence that names one and says nothing of
## leaving is about being on it: "on ground" is not Just Left The Ground.
const STOOD_ON: Dictionary = {"en": ["ground", "floor", "wall", "ceiling"]}
const LEAVING: Dictionary = {"en": ["left", "leave", "off"]}

## The words of the last pair, by the operator a row named with one of them asks.
const MORE_OR_LESS := 7
const PRESS_OR_RELEASE := 8

static var _sides: Array = []
static var _operator: RegEx = null


## The words for a whole scene, and the shape of a sentence that asks to be taken to another one: the next or
## previous one, or a numbered one gone to by name.
const SCENE_NOUNS := "(level|scene|layout|stage)"
const ANOTHER_SCENE := "^\\s*((go|change|switch)( to)? |goto |load )?(the )?(next|previous|another) %s\\s*$"
const NUMBERED_SCENE := "^\\s*((go|change|switch) to |goto |load )(the )?%s ?\\d+\\s*$"


## "next level" and "load level2" ask for another scene: they are read as "change scene". A variable of the
## same word ("level") leaves the sentence as typed, since it may be what is meant.
static func scene_asked(typed: String, context: Dictionary) -> String:
	for shape: String in [ANOTHER_SCENE, NUMBERED_SCENE]:
		var found: RegExMatch = RegEx.create_from_string(shape % SCENE_NOUNS).search(typed.to_lower())
		if found == null:
			continue
		var noun: String = found.get_string(found.get_group_count())
		for variable: Dictionary in context.get("variables", []):
			if str(variable.get("name", "")).to_lower() == noun:
				return typed
		return "change scene"
	return typed


## The typed sentence as it is read: another scene asked for, "score - 5" as taking away, and "no longer" as
## "not", unless it compares ("no longer than").
static func as_read(typed: String, context: Dictionary) -> String:
	# Something that "stops touching" or "leaves" a thing exits it: that is the trigger for leaving, not a row
	# that switches touching off.
	typed = RegEx.create_from_string(
		"(?i)(?<=\\w )(stops|no longer) (touching|overlapping|colliding with|hitting)\\b(?! (the )?(layer|group))") \
		.sub(typed, "exits", true)
	typed = left_by(typed, context)
	# "did player touch coin" asks what "does player touch coin" asks.
	typed = RegEx.create_from_string("(?i)^\\s*did\\b").sub(typed, "does")
	# "player got hit" says that the player was hit.
	typed = RegEx.create_from_string("(?i)(?<=\\w )(got|gets) (?=(hit|\\w+ed)\\b)").sub(typed, "")
	# The question mark is no part of the last word.
	typed = RegEx.create_from_string("\\s*\\?+\\s*$").sub(typed, "")
	typed = RegEx.create_from_string("(?i)\\bno longer\\b(?! than\\b)").sub(typed, "not", true)
	return scene_asked(taken_away(typed), context)


## "player leaves coin" is read as "player exits coin", and only where "leaves" is what a subject does: "hide
## leaves" and "add 1 to leaves" speak of leaves. Beside a node or a variable called that, what leaves and what
## is left have to be things of the reader's, and "coin leaves" no name of one.
static func left_by(typed: String, context: Dictionary) -> String:
	var found: RegExMatch = RegEx.create_from_string(
		"(?i)([\\w']+) (leaves)\\b(?! (?:the )?(?:layer|group))(?: (?:(?:the|a|an|my) )?([\\w']+))?").search(typed)
	if found == null:
		return typed
	var before: String = found.get_string(1).to_lower()
	if (Words.SMALL_WORDS["en"] as Array).has(before) or _is_done_to_a_thing(before):
		return typed
	var yours: Dictionary = {}
	var is_a_name: bool = false
	for key: String in ["variables", "entries"]:
		for thing: Dictionary in context.get(key, []):
			var words: PackedStringArray = Words.words_of(str(thing.get("name", "")))
			is_a_name = is_a_name or (" %s " % " ".join(words)).contains(" %s leaves " % before)
			for word: String in words:
				yours[word] = true
	var is_yours: Callable = func(word: String) -> bool: return yours.has(word) or (Words.THINGS["en"] as Array).has(word)
	var after: String = found.get_string(3).to_lower()
	if is_a_name or (yours.has("leaves") or after.is_empty()) and not is_yours.call(before) \
			or yours.has("leaves") and not after.is_empty() and not is_yours.call(after):
		return typed
	return typed.left(found.get_start(2)) + "exits" + typed.substr(found.get_end(2))


## True for a verb whose object follows it: "hide", "destroy", "add", "play".
static func _is_done_to_a_thing(word: String) -> bool:
	var cut: String = Words.stem(word)
	for verbs: Array in [Words.CHANGING_WORDS["en"], Words.OBJECT_TAKING["en"], (Words.LEADS_TO_NAMES["en"] as Dictionary).keys()]:
		if verbs.any(func(verb: String) -> bool: return Words.stem(verb) == cut):
			return true
	return _all_sides().any(func(side: Dictionary) -> bool: return side.has(cut))


## "score - 5" says to take five away: it is read as "subtract 5 score". "score -5" is a number below zero.
static func taken_away(typed: String) -> String:
	var found: RegExMatch = RegEx.create_from_string("^\\s*([A-Za-z_][\\w.]*)(?: - ?|-)(\\d+(?:\\.\\d+)?)\\s*$").search(typed)
	return typed if found == null else "subtract %s %s" % [found.get_string(2), found.get_string(1)]


## The fields of a row that do not hold a file. The 2 of "go to level 2" is no file, so the window opens that
## field as it always does, with the button that browses.
static func without_files(parameters: Array) -> Array:
	return parameters.filter(func(parameter: Variant) -> bool:
		return parameter is Dictionary and not str((parameter as Dictionary).get("default_value", "")).contains("res://"))


## The word of a sentence that says a thing is not to happen ("never delete coin", "hide all but coin"), "" when
## there is none.
static func refusal_in(text: String) -> String:
	var padded: String = " %s " % " ".join(Words.words_of(text))
	for phrase: String in Words.REFUSING["en"]:
		if padded.contains(" %s " % phrase):
			return phrase
	return ""


## True when a row's name says the refusing word itself: "No Flashing" for "no flashing".
static func refuses_too(name: Dictionary, phrase: String) -> bool:
	return Array(Words.stems_of(phrase)).all(func(part: String) -> bool: return name.has(part))


## True when a sentence is about being on the ground and the row is about leaving it.
static func leaves_the_ground(definition: ACEDefinition, reading: Dictionary) -> bool:
	if not bool(reading.get("stands", false)):
		return false
	var name: Array = _name_stems(definition)
	return _says_one_of(name, STOOD_ON) and _says_one_of(name, LEAVING)


static func _says_one_of(stems: Array, words: Dictionary) -> bool:
	return (words["en"] as Array).any(func(word: String) -> bool: return stems.has(Words.stem(word)))


## Whether a sentence names what is stood on and says nothing of leaving it.
static func stands(stems: Array) -> bool:
	return _says_one_of(stems, STOOD_ON) and not _says_one_of(stems, LEAVING)


## True when a sentence speaks of a key or a button let go.
static func lets_go(reading: Dictionary) -> bool:
	var sides: Dictionary = reading["sides"]
	return sides.has(PRESS_OR_RELEASE) and sides[PRESS_OR_RELEASE] == _all_sides()[PRESS_OR_RELEASE][Words.stem("release")]


## True when a row's name says the other side of what was typed: On Animation Finished for "animation playing".
static func says_the_other_side(definition: ACEDefinition, typed: String) -> bool:
	var asked: Dictionary = sides_of(Words.stems_of(typed))
	var own: Dictionary = sides_of(_name_stems(definition), true)
	return asked.keys().any(func(pair: int) -> bool: return own.has(pair) and own[pair] != asked[pair])


## True when any side a sentence takes can be answered by turning the other side's row round.
static func can_turn(sides: Dictionary) -> bool:
	return sides.keys().any(func(pair: int) -> bool: return _is_exact(pair))


## Every pair of sides as {stem: side}, read once.
static func _all_sides() -> Array:
	if _sides.is_empty():
		for pair: Array in SIDES["en"]:
			var stems: Dictionary = {}
			for side: int in 2:
				for word: String in pair[side]:
					stems[Words.stem(word)] = side
			_sides.append(stems)
	return _sides


## Which side of each pair some words take: {pair: side}. The first word of a pair decides, and a pair said
## both ways at once ("On/Off") is left out unless one word governs the other ("Stop Playing").
static func sides_of(stems: Array, both_ways: bool = false) -> Dictionary:
	var out: Dictionary = {}
	for pair: int in _all_sides().size():
		var said: Dictionary = {}
		for cut: String in stems:
			if (_sides[pair] as Dictionary).has(cut):
				said[_sides[pair][cut]] = true
				if not out.has(pair):
					out[pair] = _sides[pair][cut]
		if both_ways and said.size() == 2 and bool(SIDES["en"][pair][2]):
			out.erase(pair)
	return out


static func _is_exact(pair: int) -> bool:
	return bool(SIDES["en"][pair][2])


## A row's name as stems. "On" at the front of a trigger only says that it is one.
static func _name_stems(definition: ACEDefinition) -> Array:
	var stems: Array = Array(Words.stems_of(definition.display_name))
	if definition.ace_type == ACEDefinition.ACEType.TRIGGER and not stems.is_empty() and stems[0] == "on":
		stems.remove_at(0)
	return stems


## {op, value, rest} when the sentence compares something, {} otherwise. Comparing needs something to compare
## with: a number, "zero", or a variable of yours. "speed is 0" and "if speed 0" compare a variable of yours.
## A "no" before the words turns them round ("no more than"), and a sentence that compares twice, or has a word
## for more or less left over, is read as no comparison: half of it would be left out.
static func comparison_in(text: String, typed: String, values: PackedStringArray, context: Dictionary) -> Dictionary:
	var padded: String = " %s " % text
	var first: String = text.get_slice(" ", 0)
	if (Words.CHANGING_WORDS["en"] as Array).has(first):
		return {}
	var named: bool = false
	for variable: Dictionary in context.get("variables", []):
		named = named or padded.contains(" %s " % str(variable.get("name", "")).to_lower())
	var pairs: Array = Words.COMPARISONS["en"]
	if named:
		pairs = pairs + Words.COMPARISONS_OF_YOURS["en"]
	for pair: Array in pairs:
		var phrase: String = str(pair[0])
		if not padded.contains(" %s " % phrase):
			continue
		var op: String = str(pair[1])
		var value: String = values[0] if not values.is_empty() else ""
		if op.ends_with(" 0"):
			op = op.get_slice(" ", 0)
			value = "0"
		if value.is_empty() and not named:
			continue
		return _compared(op, value, padded, phrase)
	# "over" is also where or how long, so it compares only right before a number or a variable of yours, and
	# never in a window that adds actions. "is" there still asks.
	var tokens: PackedStringArray = PackedStringArray()
	for word: String in EventSheetQuickAdd.tokenize(typed.to_lower()):
		var kept: String = str((Words.NOT_WORDS["en"] as Dictionary).get(word.replace("'", "").replace("\u2019", ""), word))
		if not kept.is_empty():
			tokens.append(kept)
	for index: int in tokens.size() - 1:
		var op: String = str((Words.COMPARE_BEFORE_A_VALUE["en"] as Dictionary).get(tokens[index], ""))
		var number: bool = tokens[index + 1].is_valid_float()
		if op.is_empty() or tokens[index] != "is" and str(context.get("mode", "new_event")) == "append_action" or number and (Words.TIME_UNITS["en"] as Array).has(tokens[mini(index + 2, tokens.size() - 1)]) \
				or not number and not (context.get("variables", []) as Array).any(func(variable: Dictionary) -> bool:
					return str(variable.get("name", "")).to_lower() == tokens[index + 1]):
			continue
		return _compared(op, tokens[index + 1] if number else "", padded, tokens[index])
	for variable: Dictionary in context.get("variables", []):
		var name: String = str(variable.get("name", "")).to_lower()
		if values.is_empty() or not padded.contains(" %s " % name):
			continue
		if padded.contains(" %s is " % name) or (Words.ASKING_WORDS["en"] as Array).has(first):
			return _compared("==", values[0], padded, "is")
	return {}


static func _compared(op: String, value: String, padded: String, phrase: String) -> Dictionary:
	if padded.contains(" no %s " % phrase):
		phrase = "no " + phrase
		op = OPPOSITES[op]
	var rest: String = padded.replace(" %s " % phrase, " ").strip_edges()
	for word: String in rest.split(" ", false):
		if (Words.LEFT_OF_A_COMPARISON["en"] as Array).has(word):
			return {}
	return {"op": op, "value": value, "rest": rest}


## The operator a condition compares its number with, "" when it compares none or more than one. Read from
## the line it writes, and from its name when the line is a call to a helper of its own.
static func operator_of(definition: ACEDefinition) -> String:
	if _operator == null:
		_operator = RegEx.create_from_string("(<=|>=|==|!=|(?<![-<])>|<)(?=\\s*(?:[a-z_]+\\()?\\{)")
	if definition.ace_type != ACEDefinition.ACEType.CONDITION:
		return ""
	var template: String = str(definition.metadata.get("codegen_template", ""))
	var found: Array[RegExMatch] = _operator.search_all(template)
	if found.size() == 1:
		return found[0].get_string()
	if not found.is_empty() or str(definition.metadata.get("member_template", "")).is_empty():
		return ""
	return ["", ">", "<"][int(sides_of(_name_stems(definition)).get(MORE_OR_LESS, -1)) + 1]


static func _same_way(first: String, second: String) -> bool:
	return first == second or not first.is_empty() and first.left(1) in ["<", ">"] and second.left(1) == first.left(1)


## True for a condition whose opposite is the same row added inverted: a loop has none, and a row that keeps
## a clock of its own is written the same either way.
static func can_invert(definition: ACEDefinition) -> bool:
	return definition.ace_type == ACEDefinition.ACEType.CONDITION and not bool(definition.metadata.get("looping", false)) \
		and str(definition.metadata.get("member_template", "")).is_empty()


## Whether a row says what the sentence says: FITS, INVERTED (its opposite does), or OTHER_WAY.
static func fit(definition: ACEDefinition, reading: Dictionary) -> int:
	var comparison: Dictionary = reading["comparison"]
	if not comparison.is_empty():
		var asks: String = operator_of(definition)
		var op: String = comparison["op"]
		if asks.is_empty():
			return OTHER_WAY
		if _same_way(op, asks):
			return FITS
		if can_invert(definition) and (OPPOSITES[op] == asks
				or bool(reading["negated"]) and _same_way(str(comparison["typed_op"]), asks)):
			return INVERTED
		return OTHER_WAY
	if leaves_the_ground(definition, reading):
		return OTHER_WAY
	var typed: Dictionary = reading["sides"]
	if typed.is_empty() or (reading.get("turned", {}) as Dictionary).has(definition.get_instance_id()):
		return FITS
	var own: Dictionary = sides_of(_name_stems(definition), true)
	for pair: int in typed:
		if own.has(pair) and own[pair] != typed[pair] and switch_of(definition, pair).is_empty():
			return OTHER_WAY
	return FITS


## The one true-or-false field of an action, the side `true` stands for and whether it opens on true:
## {id, side, opens}, {} when it has none or its words do not say which side that is.
static func switch_of(definition: ACEDefinition, pair: int) -> Dictionary:
	if definition.ace_type != ACEDefinition.ACEType.ACTION or not _is_exact(pair):
		return {}
	var only: Dictionary = {}
	for parameter: Variant in definition.parameters:
		if parameter is Dictionary and (str((parameter as Dictionary).get("default_value", "")) in ["true", "false"]
				or int((parameter as Dictionary).get("type", TYPE_NIL)) == TYPE_BOOL):
			if not only.is_empty():
				return {}
			only = parameter
	if only.is_empty():
		return {}
	for words: String in [str(only.get("id", "")), str(only.get("display_name", "")), definition.display_name]:
		var side: Dictionary = sides_of(Array(Words.stems_of(words)))
		if side.has(pair):
			return {"id": str(only["id"]), "side": side[pair], "opens": str(only.get("default_value", "")) == "true"}
	return {}


## The true or false an action opens on for this sentence, {} when it has no such field: "fog off" is
## Set Fog On/Off with off in it.
static func values_for(definition: ACEDefinition, reading: Dictionary) -> Dictionary:
	for pair: int in reading["sides"]:
		var held: Dictionary = switch_of(definition, pair)
		if not held.is_empty() and held["opens"] != (held["side"] == reading["sides"][pair]):
			return {held["id"]: "true" if held["side"] == reading["sides"][pair] else "false"}
	return {}


## The rows that answer a sentence once they are turned round: "enable shop" is Set Button Disabled with
## false, and "shop is enabled" is Is Button Disabled inverted. `names` gives a row's name as {stem: true},
## `invert` and `with_values` make the copy.
##
## Notes on the reading, by instance id, the word each stands for ("turned") and the conditions that say the
## opposite and cannot be inverted ("stuck"): one of those keeps its place, so that a weaker row is not
## highlighted for what only it asks.
static func turned_rows(rows: Array, reading: Dictionary, names: Callable, invert: Callable,
		with_values: Callable) -> Array:
	var out: Array = []
	reading["turned"] = {}
	reading["stuck"] = {}
	if not (reading["comparison"] as Dictionary).is_empty():
		return out
	for idea: Dictionary in reading["ideas"]:
		if str(idea["kind"]) != "word":
			continue
		var side: Dictionary = sides_of(Array(Words.stems_of(str(idea["typed"]))))
		for pair: int in side:
			if not _is_exact(pair) or reading["sides"].get(pair, -1) != side[pair]:
				continue
			for definition: ACEDefinition in rows:
				if not says_the_other(names.call(definition), pair, side[pair]) \
						or sides_of(_name_stems(definition), true).get(pair, side[pair]) == side[pair]:
					continue
				var row: ACEDefinition = null
				if can_invert(definition):
					# "is not enabled" is said by "is disabled" as it stands.
					row = definition.copy() if bool(reading["negated"]) else invert.call(definition)
				elif definition.ace_type == ACEDefinition.ACEType.CONDITION:
					row = definition
					reading["stuck"][definition.get_instance_id()] = true
				elif not bool(reading["negated"]):
					var held: Dictionary = switch_of(definition, pair)
					if not held.is_empty():
						row = with_values.call(definition, {held["id"]: "true" if held["side"] == side[pair] else "false"})
				if row != null:
					reading["turned"][row.get_instance_id()] = str(idea["typed"])
					out.append(row)
			return out
	return out


static func says_the_other(name: Dictionary, pair: int, side: int) -> bool:
	for word: String in SIDES["en"][pair][1 - side]:
		if name.has(Words.stem(word)):
			return true
	return false


## True when a sentence says only which way ("enable") of a thing, and the row's name says something more
## that nobody typed: "enable shop" is not Set Offset Transform Enabled. The name of the class it is for is
## nothing more, when the row `has_its_node`.
static func says_more(definition: ACEDefinition, has_its_node: bool, reading: Dictionary) -> bool:
	if (reading["sides"] as Dictionary).is_empty():
		return false
	var said: Array = Array(Words.stems_of(str(definition.metadata.get("node_type", "")))) if has_its_node else []
	for idea: Dictionary in reading["ideas"]:
		# "turn shop off" says no more than "shop off".
		if str(idea["kind"]) in ["word", "class"] and not bool(idea["optional"]) \
				and not (str(idea["typed"]) in ["turn", "switch"] and (reading["sides"] as Dictionary).has(0)) \
				and sides_of(Array(Words.stems_of(str(idea["typed"])))).is_empty():
			return false
		for run: PackedStringArray in idea["alts"]:
			said.append_array(Array(run))
	for word: String in Words.words_of(definition.display_name.get_slice("(", 0)):
		if not word in ["set", "on", "not", "turn", "from"] and not (Words.SMALL_WORDS["en"] as Array).has(word) \
				and not said.has(Words.stem(word)) and sides_of([Words.stem(word)]).is_empty():
			return true
	return false


## True when a row of the behaviour library, of which only the name is known, says the sentence's direction.
## "disable" alone names nothing to switch off, so no behaviour is offered for it.
static func name_fits(said: String, reading: Dictionary) -> bool:
	if (reading["sides"] as Dictionary).has(0) and not (reading["ideas"] as Array).any(func(idea: Dictionary) -> bool:
			return not bool(idea["optional"]) and not idea.has("things") \
				and sides_of(Array(Words.stems_of(str(idea["typed"])))).is_empty()):
		return false
	var own: Dictionary = sides_of(Array(Words.stems_of(said.trim_prefix("On "))))
	var comparison: Dictionary = reading["comparison"]
	if not comparison.is_empty():
		return own.has(MORE_OR_LESS) and [">", "<"][own[MORE_OR_LESS]] == str(comparison["op"]).left(1)
	for pair: int in reading["sides"]:
		if own.has(pair) and own[pair] != reading["sides"][pair]:
			return false
	return true

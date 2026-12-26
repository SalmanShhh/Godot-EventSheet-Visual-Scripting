# Godot EventSheets - the one search the add window and quick add use.
#
# A typed sentence is read as ideas: a thing of yours (a node of the scene, a variable, a key), a verb said in
# any of its words, a value. Every row is then put in order, best first:
#   the exact name, or the whole phrase somebody calls the row by;
#   a row whose name, class or category says every idea before one only the help text mentions;
#   a row that fits the window;
#   a row about the thing named, then about this sheet's node, then anything, then other classes;
#   the word in the row's name before its search words before its class;
#   not greyed before greyed, 2D before 3D in a 2D scene, and the plainer name before the longer one.
# The first row is highlighted only when its name or search words say what was typed. Help text can list a
# row and never put it first, so a wrong row is not added by one Enter.
#
# Every row that names a thing of yours is a COPY with the thing already filled in: definitions are shared.
@tool
extends RefCounted

const Words := preload("res://addons/eventsheet/editor/search_words.gd")
const NodeRows := preload("res://addons/eventsheet/editor/dock/scene_object_rows.gd")
const NodeNames := preload("res://addons/eventsheet/editor/interaction/node_names.gd")
const SceneObjects := preload("res://addons/eventsheet/editor/dock/scene_objects.gd")
## Reached by path at the first search, so opening a sheet does not compile it.
const DIRECTIONS_PATH := "res://addons/eventsheet/editor/search_directions.gd"

## The section a row about a node of the scene is filed under in a search.
const GROUP_META := "eventsheet_search_group"
## What an aimed copy is called in the list, when its own name does not say what it is about.
const LABEL_META := "eventsheet_search_label"
## On the copy of a condition that is added inverted, because the sentence said it with "not".
const INVERTED_META := "eventsheet_inverted"
## On the row that asks which node to remove: what was typed, which is no node of the scene.
const NO_NODE_META := "eventsheet_no_such_node"
## The most rows of the behaviour library listed beside the project's own.
const LIBRARY_LIMIT := 3

## How squarely an idea is said by a row: in its name, its search words, its class or category, its help text.
const IN_NAME := 0
const IN_SEARCH_WORDS := 1
const IN_CLASS := 2
const IN_HELP := 3
const NOWHERE := 9

const EXACT := 0
const PHRASE := 1
const WORDS := 2

const VARIABLE_VERBS: PackedStringArray = ["SetVar", "AddVar", "SubtractVar", "CompareVar"]
## The variable rows that change one: a sentence that asks never leads with them.
const VARIABLE_CHANGES: PackedStringArray = ["SetVar", "AddVar", "SubtractVar"]
## A row that reads the input event -> the row that asks the same of the device, for a place with no event.
const POLLED_TWINS: Dictionary = {"KeyEventPressed": "KeyIsDown", "MouseButtonEventPressed": "MouseButtonDown"}
const MOUSE_PLACE := "get_global_mouse_position()"
const GROUP_TRIGGERS: PackedStringArray = ["OnOverlapWithGroup", "OnCollisionWithGroup"]
const EVENT_MODES: PackedStringArray = ["new_event", "new_condition_event", "new_sub_condition_event"]

## What each row says, read once: {definition instance id: {name, search, class, help, exact, extra, phrases}}.
## A rescan of the vocabulary makes new definitions, so what was read of the old ones is never asked again.
static var _index: Dictionary = {}
static var _index_locale: String = ""
## Past this many rows the index is started again, so copies of rows cannot pile up over a long session.
const INDEX_LIMIT := 20000
## A word of a row's name as it was written -> the stem of its parts run together, "" when it is one part.
## The same few hundred words are asked of thousands of rows while the index is filled.
static var _run_together: Dictionary = {}
## A class and category -> their words.
static var _classes: Dictionary = {}
## The words that say one thing touches another.
const TOUCH_WORDS: PackedStringArray = ["touch", "touches", "touching", "collides", "collide", "hits", "hit", "overlaps"]

static var _directions: GDScript = null
static var _paren: RegEx = null
static var _bbcode: RegEx = null
static var _node_path: RegEx = null
## A stem -> the pattern that finds a word which could be cut to it.
static var _starts: Dictionary = {}


# --- reading what was typed ---------------------------------------------------------------------------


## The typed text as ideas. `context` gives the things of yours: "entries" (the scene's nodes), "variables"
## and "host_class". Returns {ideas, key, residue, values, percents, comparison, negated, unclear}: a "not" is
## taken out of the sentence, and a comparison said with one is the opposite comparison.
static func read(typed: String, context: Dictionary) -> Dictionary:
	typed = directions().as_read(typed, context)
	var split: Dictionary = EventSheetQuickAdd.split(typed)
	var values: PackedStringArray = split["values"]
	var written: PackedStringArray = split["words"]
	# "remove 10 health" takes ten away and deletes nothing: it is read as "subtract 10 health".
	var counted: int = written.find(counted_verb(typed, "delete"))
	if counted >= 0:
		written[counted] = "subtract"
	var denied: Dictionary = without_not(" ".join(written).to_lower())
	var negated: bool = int(denied["count"]) > 0
	var text: String = denied["text"]
	var comparison: Dictionary = directions().comparison_in(text, typed, values, context)
	if not comparison.is_empty():
		text = str(comparison["rest"])
		comparison["typed_op"] = comparison["op"]
		if negated:
			comparison["op"] = directions().OPPOSITES[comparison["op"]]
	# "never delete coin" asks for nothing to be deleted.
	var refused: String = directions().refusal_in(text) if comparison.is_empty() else ""
	negated = negated or not refused.is_empty()
	var raw: PackedStringArray = Words.words_of(text)
	var tokens: PackedStringArray = PackedStringArray()
	for word: String in raw:
		tokens.append(Words.stem(word))
	var taken: Array[bool] = []
	taken.resize(tokens.size())
	var ideas: Array[Dictionary] = []
	var named: Dictionary = {}
	for thing: Dictionary in _things_of_yours(context):
		var said: PackedStringArray = thing["stems"]
		var joined: String = " ".join(said)
		# A variable and a node of one name are one word typed: which is meant is told by what a row takes.
		if named.has(joined):
			((named[joined] as Dictionary)["things"] as Array).append(thing)
			continue
		var at: int = _find_run(tokens, said, taken)
		if at < 0:
			continue
		for index: int in said.size():
			taken[at + index] = true
		var idea: Dictionary = {"at": at, "typed": joined, "alts": _alts(said, joined), "kind": thing["kind"],
			"things": [thing] as Array, "optional": bool(thing.get("is_host", false))}
		named[joined] = idea
		ideas.append(idea)
	# A key by its name, when the sentence speaks of pressing one and not of the mouse or a button.
	var presses: bool = false
	var mouse: bool = false
	var held: bool = false
	for word: String in raw:
		presses = presses or (Words.KEY_WORDS["en"] as Array).has(word)
		mouse = mouse or (Words.MOUSE_WORDS["en"] as Array).has(word)
		held = held or (Words.HELD_WORDS["en"] as Array).has(word)
	if mouse:
		var buttons: Dictionary = Words.MOUSE_BUTTONS["en"]
		for index: int in raw.size():
			if not taken[index] and buttons.has(raw[index]):
				taken[index] = true
				ideas.append({"at": index, "typed": raw[index], "alts": [] as Array, "kind": "button",
					"value": str(buttons[raw[index]]), "optional": true})
				break
	if presses and not mouse:
		var keys: Dictionary = EventSheetForeignACEMap.KEY_NAMES
		for index: int in raw.size():
			if not taken[index] and raw[index].length() > 1 and raw[index] != "key":
				for key_name: String in keys:
					if key_name.to_lower() == raw[index]:
						taken[index] = true
						ideas.append({"at": index, "typed": raw[index], "alts": [] as Array, "kind": "key",
							"value": str(keys[key_name]), "optional": true})
						break
	var colours: Dictionary = Words.COLOURS["en"]
	for index: int in raw.size():
		if not taken[index] and colours.has(raw[index]):
			taken[index] = true
			ideas.append({"at": index, "typed": raw[index], "alts": [PackedStringArray([tokens[index]])] as Array,
				"kind": "colour", "value": str(colours[raw[index]]), "optional": true})
	# Phrases of two words or more that mean one thing, longest first.
	for family: Array in Words.FAMILIES["en"]:
		for member: String in family:
			var run: PackedStringArray = Words.stems_of(member)
			if run.size() < 2:
				continue
			var at: int = _find_run(tokens, run, taken)
			if at >= 0:
				for index: int in run.size():
					taken[at + index] = true
				ideas.append({"at": at, "typed": member, "alts": _alts(run, member), "kind": "word", "optional": false})
	var small: Array = Words.SMALL_WORDS["en"]
	for index: int in tokens.size():
		if taken[index]:
			continue
		var word: String = raw[index]
		var idea: Dictionary = {"at": index, "typed": word, "alts": _alts(PackedStringArray([tokens[index]]), word),
			"kind": "word", "optional": small.has(word)}
		if (Words.THINGS["en"] as Array).has(word):
			idea["kind"] = "thing"
		elif _names_a_class(word):
			idea["kind"] = "class"
		# The unit of a number typed with it: "wait 1 second".
		if not values.is_empty() and word in ["second", "seconds", "sec", "secs"]:
			idea["optional"] = true
		ideas.append(idea)
	_game_as_when(ideas)
	_bodies_that_arrive(ideas, str(context.get("host_class", "")))
	ideas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["at"]) < int(b["at"]))
	# The last word may still be on its way, unless a space or a number is typed after it.
	var last: PackedStringArray = EventSheetQuickAdd.tokenize(typed).slice(-1)
	if not ideas.is_empty() and not typed.ends_with(" ") and not (last.is_empty() or EventSheetQuickAdd.is_value(last[0])):
		ideas[-1]["partial"] = true
	var key: PackedStringArray = PackedStringArray()
	var residue: PackedStringArray = PackedStringArray()
	var unsaid: Array = Words.UNSAID_IN_A_NAME["en"]
	for index: int in tokens.size():
		if not unsaid.has(raw[index]):
			key.append(tokens[index])
	# The sentence without the things of yours and the values: what is left is what to do.
	for idea: Dictionary in ideas:
		if str(idea["kind"]) in ["word", "class", "thing"] and not unsaid.has(str(idea["typed"])) \
				and not bool(idea.get("when", false)):
			for part: String in Words.stems_of(str(idea["typed"])):
				residue.append(part)
	# "on" at the start only introduces what happens, as it does in a trigger's name.
	var ways: Array = Array(tokens)
	if not ways.is_empty() and ways[0] == "on":
		ways.remove_at(0)
	return {"sides": directions().sides_of(ways), "stands": directions().stands(ways), "refused": refused, "ideas": ideas, "key": " ".join(key), "residue": " ".join(residue), "values": values,
		"percents": split["percents"], "comparison": comparison, "typed": typed, "mouse": mouse, "presses": presses, "held": held,
		"negated": negated, "said_with_not": denied["said"], "unclear": negated and (int(denied["count"]) > 1
			or Array(raw).any(func(word: String) -> bool: return (Words.JOINING_WORDS["en"] as Array).has(word))
			or comparison.is_empty() and ideas.all(func(idea: Dictionary) -> bool:
				return idea.has("things") or small.has(str(idea["typed"])))),
		"is": raw.has("is") or raw.has("are"), "asks": not raw.is_empty() and (Words.ASKING_WORDS["en"] as Array).has(raw[0])}


## The reading of which way a sentence and a row point.
static func directions() -> GDScript:
	if _directions == null:
		_directions = load(DIRECTIONS_PATH)
	return _directions


## A sentence with its "not" taken out: {text, count, said}. `said` is the stems of the whole of it, "isn't"
## as "is not", to hold against a row whose own name says not. "not" alone is only a word.
static func without_not(text: String) -> Dictionary:
	var left: PackedStringArray = PackedStringArray()
	var said: PackedStringArray = PackedStringArray()
	var count: int = 0
	for word: String in text.split(" ", false):
		var bare: String = word.to_lower().replace("'", "").replace("\u2019", "")
		var says_not: bool = (Words.NOT_WORDS["en"] as Dictionary).has(bare)
		var kept: String = str(Words.NOT_WORDS["en"][bare]) if says_not else word
		count += int(says_not)
		if not kept.is_empty():
			left.append(kept)
			said.append(kept)
		if says_not:
			said.append("not")
	if left.is_empty():
		return {"text": text, "count": 0, "said": ""}
	var unsaid: Array = Words.UNSAID_IN_A_NAME["en"]
	return {"text": " ".join(left), "count": count, "said": " ".join(Words.stems_of(" ".join(
		Array(said).filter(func(word: String) -> bool: return not unsaid.has(word)))))}


## The row a sentence said with "not" adds: itself when its own name says not or its comparison was turned
## round, a copy added inverted for any other condition, and null when it can only be added as it stands.
static func with_not(definition: ACEDefinition, reading: Dictionary) -> ACEDefinition:
	if not str(reading.get("refused", "")).is_empty():
		return definition if directions().refuses_too(_entry_of(definition)["name"], reading.get("refused", "")) else null
	if bool(reading["unclear"]):
		return null
	if (_entry_of(definition)["name"] as Dictionary).has("not"):
		return definition
	var comparison: Dictionary = reading["comparison"]
	if definition.id == "CompareVar":
		return definition if not comparison.is_empty() else null
	# A copy made for the opposite word already says the whole of it.
	if (reading.get("turned", {}) as Dictionary).has(definition.get_instance_id()):
		return definition
	return inverted(definition) if directions().can_invert(definition) else null


## A copy of a condition that is added inverted.
static func inverted(definition: ACEDefinition) -> ACEDefinition:
	var copy: ACEDefinition = definition.copy()
	copy.metadata[INVERTED_META] = true
	# The list and the window's title say it; the sheet draws its own mark, so the row's words stay as they are.
	if str(copy.metadata.get("display_template", "")).is_empty():
		copy.metadata["display_template"] = copy.display_name
	copy.display_name = "%s %s" % [EventSheetL10n.translate("not"), EventSheetL10n.translate(copy.display_name)]
	return copy


## The first verb meaning `meaning` with a number right after it, as it was typed: "remove 10 health",
## "spawn the 5 enemies". "" when there is none.
static func counted_verb(typed: String, meaning: String) -> String:
	var said: PackedStringArray = EventSheetQuickAdd.tokenize(typed)
	for index: int in said.size():
		var next: int = index + 1
		while next < said.size() and (Words.SMALL_WORDS["en"] as Array).has(said[next].to_lower()):
			next += 1
		if next < said.size() and said[next].trim_suffix("%").is_valid_float() and _means(said[index], meaning):
			return said[index]
	return ""


## True when a word is `meaning`, another word for it, or leads to it: "kill" means "delete".
static func _means(word: String, meaning: String) -> bool:
	var run: PackedStringArray = Words.stems_of(word)
	return run.size() == 1 and _alts(run, word.to_lower()).has(Words.stems_of(meaning))


## The values of a sentence in the fields of a row. The number in "spawn 5 enemies" is no scene and no
## place, so for a verb that makes something only a field that holds a number takes one.
static func values_for(typed: String, parameters: Array, already: Dictionary) -> Dictionary:
	typed = directions().taken_away(typed)
	var split: Dictionary = EventSheetQuickAdd.split(typed)
	if Array(split["values"]).all(func(value: String) -> bool: return value.is_valid_float()) \
			and Array(split["words"]).any(func(word: String) -> bool: return _means(word, "spawn")):
		parameters = parameters.filter(func(parameter: Variant) -> bool:
			return parameter is Dictionary and str((parameter as Dictionary).get("default_value", "")).is_valid_float())
	# A number goes to a field that holds one: the 100 of "distance less than 100" is not what is measured to.
	var held: Array = parameters.filter(func(parameter: Variant) -> bool:
		return parameter is Dictionary and str((parameter as Dictionary).get("default_value", "")).is_valid_float())
	var numbers: int = Array(split["values"]).filter(func(value: String) -> bool: return value.is_valid_float()).size()
	if numbers > 0 and numbers == (split["values"] as PackedStringArray).size() and held.size() >= numbers \
			and (split["percents"] as PackedStringArray).is_empty():
		parameters = held
	return EventSheetQuickAdd.prefill(typed, parameters, already)


## True when a verb that may be done to anything is said as something that has happened or happens: "coin
## destroyed", "enemy dies".
static func says_it_happened(typed: String) -> bool:
	for word: String in Words.words_of(typed):
		if not word.ends_with("ed") and not word.ends_with("s"):
			continue
		var cut: String = Words.stem(word)
		for verb: String in Words.OBJECT_TAKING["en"]:
			if verb != word and Words.stem(verb) == cut and not _is_touch(cut):
				return true
	return false


## "the game starts" is about starting: beside a word for starting, "game" says when and no row need say it.
static func _game_as_when(ideas: Array[Dictionary]) -> void:
	var starts: bool = ideas.any(func(idea: Dictionary) -> bool:
		return (Words.START_WORDS["en"] as Array).any(
			func(word: String) -> bool: return Words.stem(word) == Words.stem(str(idea["typed"]))))
	for idea: Dictionary in ideas:
		if starts and str(idea["typed"]) == "game":
			idea["optional"] = true
			idea["when"] = true


static func _is_area(host_class: String) -> bool:
	return ClassDB.is_parent_class(host_class, "Area2D") or ClassDB.is_parent_class(host_class, "Area3D")


## "player touches coin" on the coin's own sheet: a physics body of the scene that touches the area the sheet is
## on is not asked for by its own rows. It arrives there, and is told apart by its group, as any other word for
## a kind of thing is.
static func _bodies_that_arrive(ideas: Array[Dictionary], host_class: String) -> void:
	if not _is_area(host_class) \
			or not ideas.any(func(idea: Dictionary) -> bool: return str(idea["typed"]) in TOUCH_WORDS):
		return
	for idea: Dictionary in ideas:
		var things: Array = idea.get("things", [])
		if things.size() != 1 or str(idea["kind"]) != "node" or bool((things[0] as Dictionary)["is_host"]):
			continue
		var engine_class: String = str(((things[0] as Dictionary)["entry"] as Dictionary).get("engine_class", ""))
		if ClassDB.is_parent_class(engine_class, "PhysicsBody2D") or ClassDB.is_parent_class(engine_class, "PhysicsBody3D"):
			idea["kind"] = "thing"
			idea.erase("things")


## The stems a typed run stands for: itself first, then every word that means the same, then where it leads.
static func _alts(run: PackedStringArray, written: String) -> Array:
	var out: Array = [run]
	var joined: String = " ".join(run)
	for family: Array in Words.FAMILIES["en"]:
		var holds: bool = false
		for member: String in family:
			holds = holds or " ".join(Words.stems_of(member)) == joined
		if holds:
			for member: String in family:
				var other: PackedStringArray = Words.stems_of(member)
				if not out.has(other):
					out.append(other)
	for leads: String in Words.LEADS_TO["en"]:
		if Words.stem(leads) == joined or leads == written:
			for member: String in (Words.LEADS_TO["en"] as Dictionary)[leads]:
				out.append(Words.stems_of(member))
	for member: String in (Words.LEADS_TO_NAMES["en"] as Dictionary).get(written, []):
		out.append(Words.stems_of(member))
	return out


## The things of yours a sentence can name, longest name first so `max_speed` wins over `speed`.
static func _things_of_yours(context: Dictionary) -> Array:
	var out: Array = []
	# A global answers to its bare name only while no variable of this sheet, and no global before it, has the
	# name. "globals score" always asks for it.
	var theirs: Array = []
	var bare: Dictionary = {}
	for variable: Dictionary in context.get("variables", []):
		var name: String = str(variable.get("name", ""))
		var thing: Dictionary = {"is_host": false, "kind": "variable", "name": name,
			"insert": str(variable.get("insert_text", name)), "stems": Words.stems_of(name)}
		if not str(variable.get("autoload", "")).is_empty():
			theirs.append(thing)
			continue
		bare[" ".join(thing["stems"])] = true
		out.append(thing)
		# "MyScore" is typed as one word too.
		if Words.stems_of(name.to_lower()) != thing["stems"]:
			out.append(thing.merged({"stems": Words.stems_of(name.to_lower())}, true))
	for thing: Dictionary in theirs:
		# "GameState score" is typed in one case or another.
		for spelt: String in [str(thing["insert"]), str(thing["insert"]).to_lower()]:
			if out.is_empty() or out[-1]["stems"] != Words.stems_of(spelt):
				out.append(thing.merged({"stems": Words.stems_of(spelt)}, true))
		var said: String = " ".join(thing["stems"])
		if not bare.has(said):
			bare[said] = true
			out.append(thing)
	for entry: Dictionary in context.get("entries", []):
		out.append({"kind": "node", "name": str(entry.get("name", "")), "entry": entry,
			"is_host": bool(entry.get("is_host", false)), "stems": Words.stems_of(str(entry.get("name", "")))})
	out = out.filter(func(thing: Dictionary) -> bool: return not (thing["stems"] as PackedStringArray).is_empty())
	for index: int in out.size():
		out[index]["order"] = index
	# The sort is not stable, so two things of one name keep the order they were given in.
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var first: PackedStringArray = a["stems"]
		var second: PackedStringArray = b["stems"]
		if first.size() != second.size():
			return first.size() > second.size()
		if str(a["name"]) != str(b["name"]):
			return str(a["name"]) < str(b["name"])
		return int(a["order"]) < int(b["order"]))
	return out


static func _find_run(tokens: PackedStringArray, run: PackedStringArray, taken: Array[bool]) -> int:
	for at: int in tokens.size() - run.size() + 1:
		var holds: bool = true
		for index: int in run.size():
			holds = holds and not taken[at + index] and tokens[at + index] == run[index]
		if holds:
			return at
	return -1


static func _names_a_class(word: String) -> bool:
	for candidate: String in [word.capitalize(), word.capitalize() + "2D", word.capitalize() + "3D"]:
		if ClassDB.class_exists(candidate) and ClassDB.is_parent_class(candidate, "Node"):
			return true
	return false


# --- what a row says ----------------------------------------------------------------------------------


## Forgets what was read when the language changes, or when too much has piled up.
static func _stamp_index() -> void:
	var locale: String = TranslationServer.get_tool_locale()
	if locale != _index_locale or _index.size() > INDEX_LIMIT:
		_index_locale = locale
		_index = {}


## Reads rows from `from` on until `budget_msec` is spent, so the first key pressed does not pay for all of
## them. Returns where to carry on, or -1 when every row is read.
static func warm(definitions: Array[ACEDefinition], from: int, budget_msec: int) -> int:
	_stamp_index()
	var deadline: int = Time.get_ticks_msec() + budget_msec
	for index: int in range(from, definitions.size()):
		_entry_of(definitions[index])
		if Time.get_ticks_msec() >= deadline:
			return index + 1
	return -1


static func row_key(definition: ACEDefinition) -> String:
	return "%s::%s" % [definition.provider_id, definition.id]


static func _entry_of(definition: ACEDefinition) -> Dictionary:
	var key: int = definition.get_instance_id()
	var known: Variant = _index.get(key)
	if known != null:
		return known
	if _paren == null:
		_paren = RegEx.create_from_string("\\([^)]*\\)")
		_bbcode = RegEx.create_from_string("\\[[^\\]]*\\]")
	var shown: String = definition.display_name
	# "(event)" and "(of a node)" say which kind of row; any other bracket is part of what tells it apart.
	var bare: String = _paren.sub(shown, " ", true)
	var plain: String = shown.replace("(event)", "")
	var name_words: Dictionary = {}
	var small: Array = Words.SMALL_WORDS["en"]
	var exact: PackedStringArray = PackedStringArray()
	var extra: int = 0
	var bare_words: PackedStringArray = Words.words_of(bare)
	# "In A Free Spot" frees nothing: after "in" or "at", a word before the name's last one only describes.
	var describes: Dictionary = {}
	var where: bool = false
	for index: int in bare_words.size():
		var cut: String = Words.stem(bare_words[index])
		if where and index < bare_words.size() - 1 and not small.has(bare_words[index + 1]) and not name_words.has(cut):
			describes[cut] = true
		where = where or index > 0 and bare_words[index] in ["in", "into", "at"]
		name_words[cut] = true
	# A word written as one is also said as one: "RayCast" answers "raycast" as well as "ray cast".
	# So is a whole name run together: "queuefree" is Queue Free.
	var run_together: PackedStringArray = bare.split(" ", false)
	run_together.append(bare)
	for written: String in run_together:
		var joined_stem: Variant = _run_together.get(written)
		if joined_stem == null:
			var parts: PackedStringArray = Words.words_of(written)
			joined_stem = Words.stem("".join(parts)) if parts.size() > 1 else ""
			_run_together[written] = joined_stem
		if not (joined_stem as String).is_empty():
			name_words[joined_stem] = true
	var plain_words: PackedStringArray = bare_words if plain == bare else Words.words_of(plain)
	for word: String in plain_words:
		# "This" may be left out of a sentence, and still makes a name longer: "Only Once This Scene Load".
		if (not small.has(word) or word == "this") and word != "x" and word != "on":
			extra += 1
	for word: String in plain_words:
		if not (Words.UNSAID_IN_A_NAME["en"] as Array).has(word) \
				and not (exact.is_empty() and word == "on" and definition.ace_type == ACEDefinition.ACEType.TRIGGER):
			exact.append(Words.stem(word))
	var translated: String = EventSheetL10n.translate(shown)
	if translated != shown:
		for cut: String in Words.stems_of(translated):
			name_words[cut] = true
	var search: Dictionary = {}
	var search_text: String = definition.id.replace(":", " ")
	for found: RegExMatch in _paren.search_all(shown):
		search_text += " " + found.get_string()
	var tags: Variant = definition.metadata.get("tags", [])
	if tags is Array or tags is PackedStringArray:
		search_text += " " + " ".join(PackedStringArray(tags))
	var called: Array = (Words.ALSO_CALLED["en"] as Dictionary).get(row_key(definition), [])
	search_text += " " + " ".join(PackedStringArray(called))
	search_text += " " + EventSheetWords.verb_alias_word(row_key(definition))
	for cut: String in Words.stems_of(search_text):
		search[cut] = true
	var classes: Dictionary = _class_words(str(definition.metadata.get("node_type", "")), definition.category)
	# The help text is long and most rows are never asked about it: it is cut into words only when a word typed
	# appears in it at all.
	var help_text: String = definition.get_search_text().to_lower()
	var phrases: PackedStringArray = PackedStringArray()
	for phrase: String in called:
		phrases.append(" ".join(Words.stems_of(phrase)))
	var made: Dictionary = {"name": name_words, "search": search, "class": classes, "help_text": help_text, "help": null,
		"exact": " ".join(exact), "extra": extra, "describes": describes, "phrases": phrases, "key": row_key(definition),
		"blob": "%s %s %s %s" % [" ".join(PackedStringArray(name_words.keys())), " ".join(PackedStringArray(search.keys())),
			" ".join(PackedStringArray(classes.keys())), help_text]}
	_index[key] = made
	return made


## The words of a row's class and category. Thousands of rows share a few hundred, so each is read once.
static func _class_words(node_type: String, category: String) -> Dictionary:
	var key: String = "%s\n%s" % [node_type, category]
	var known: Variant = _classes.get(key)
	if known != null:
		return known
	var classes: Dictionary = {}
	for cut: String in Words.stems_of("%s %s" % [node_type, category]):
		classes[cut] = true
	if not node_type.is_empty():
		classes[Words.stem(node_type.to_lower().trim_suffix("2d").trim_suffix("3d"))] = true
	_classes[key] = classes
	return classes


static func _help_says(entry: Dictionary, stemmed: String) -> bool:
	# "carried" is cut to "carry", which the text does not hold as written.
	if not (entry["help_text"] as String).contains(stemmed.trim_suffix("y")):
		return false
	if entry["help"] == null:
		# One or two letters are inside nearly every help text, and cutting them all is a second's work on the
		# first key. Only a text holding a word that could be cut to this one is cut.
		if _word_that_could_be(stemmed).search(entry["help_text"]) == null:
			return false
		var help: Dictionary = {}
		for cut: String in Words.stems_of(_bbcode.sub(entry["help_text"], " ", true)):
			help[cut] = true
		entry["help"] = help
	return (entry["help"] as Dictionary).has(stemmed)


## Finds a word `stem()` could cut to `stemmed`: it starts that way and has at most five letters more (an "ee",
## then "s", "es", "ed" or "ing", or a doubled letter before "ing"; "ied" for a stem ending in "y").
static func _word_that_could_be(stemmed: String) -> RegEx:
	var known: RegEx = _starts.get(stemmed)
	if known == null:
		# A number's word may follow a letter ("x3d" is "x" and "3d"), so only a letter's word asks what is before.
		var before: String = "(?<!\\p{Ll})" if stemmed.unicode_at(0) > 57 else ""
		# A number's word may be followed by letters ("8direction", "atan2value"), so only a letter's word asks after.
		var after: String = "(?!\\p{Ll})" if stemmed.unicode_at(stemmed.length() - 1) > 57 else ""
		known = RegEx.create_from_string("%s\\Q%s\\E\\p{Ll}{0,5}%s" % [before, stemmed.trim_suffix("y"), after])
		_starts[stemmed] = known
	return known


## Where a row says an idea: {level, family} - family is 0 for the typed word, 1 when another word said it,
## and 2 when the typed word is only the start of the row's: "text" says Set Text before it says Texture.
static func _level(idea: Dictionary, entry: Dictionary) -> Dictionary:
	var best: int = NOWHERE
	var family: int = 1
	var alts: Array = idea["alts"]
	for index: int in alts.size():
		var run: PackedStringArray = alts[index]
		var level: int = IN_NAME
		for stemmed: String in run:
			if (entry["name"] as Dictionary).has(stemmed):
				continue
			if (entry["search"] as Dictionary).has(stemmed):
				level = maxi(level, IN_SEARCH_WORDS)
			elif (entry["class"] as Dictionary).has(stemmed):
				level = maxi(level, IN_CLASS)
			elif _help_says(entry, stemmed):
				level = maxi(level, IN_HELP)
			else:
				level = NOWHERE
				break
		if level > IN_NAME and (Words.LEADS_TO_NAMES["en"] as Dictionary).get(str(idea["typed"]), []).has(" ".join(run)):
			continue
		if level < best:
			best = level
			family = 0 if index == 0 else 1
	# A word still being typed is the start of one.
	if best > IN_SEARCH_WORDS and bool(idea.get("partial", false)) and str(idea["typed"]).length() >= 3:
		for said: String in (entry["name"] as Dictionary):
			if said.begins_with(str(idea["typed"])):
				return {"level": IN_NAME, "family": 2}
	return {"level": best, "family": family}


# --- the search ---------------------------------------------------------------------------------------


## The rows for what was typed, best first.
##
## `context`: "registry", "mode" (an add window's mode, or "quick"), "prefer_action" (quick add with an event
## selected), "host_class", "entries" (the scene's nodes, each with "reference" and "source"), "variables",
## "gate_context", "allowed" (Callable(definition) -> bool), "named_by_code" ({row key: true}, rows a line of
## code or another engine's name found) and "cache" (kept by the caller while the window is open).
##
## Returns {rows, lead, read_as, reading, lead_rank, said, withheld}. `lead` is null when no row says what was
## typed, and `said` holds the instance ids of the rows that do say it. `withheld` is true when the best row
## would delete something and leave out a number that was typed: then nothing else is taken for it.
static func find(typed: String, candidates: Array[ACEDefinition], context: Dictionary) -> Dictionary:
	var registry: EventSheetACERegistry = context.get("registry")
	if registry == null:
		return {"rows": candidates, "lead": null, "read_as": PackedStringArray()}
	var cache: Dictionary = context.get("cache", {})
	var every: Array[ACEDefinition] = cache.get("every", [] as Array[ACEDefinition])
	if every.is_empty():
		every = registry.get_all_definitions()
		cache["every"] = every
		cache["shipped"] = {}
		for definition: ACEDefinition in every:
			(cache["shipped"] as Dictionary)[definition.get_instance_id()] = true
	_stamp_index()
	var shipped: Dictionary = cache["shipped"]
	var reading: Dictionary = read(typed, context)
	var ideas: Array = reading["ideas"]
	# A list narrowed to one object holds that object's rows and no others.
	var narrowed: bool = bool(context.get("narrowed", false))
	reading["entries"] = context.get("entries", [])
	reading["said_ideas"] = ideas.duplicate()
	# The nodes named are the ones to act on. What is made or shot at is a kind of thing, not that node.
	reading["named_nodes"] = [] if ideas.any(func(idea: Dictionary) -> bool:
		return _means(str(idea["typed"]), "spawn") or _means(str(idea["typed"]), "shoot")) \
		else _named_things(ideas).filter(func(thing: Dictionary) -> bool: return str(thing["kind"]) == "node")
	_mark_objects(reading, candidates, every, context, cache)
	reading["other_nodes"] = _named_things(ideas).filter(func(thing: Dictionary) -> bool:
		return str(thing["kind"]) == "node" and not bool(thing["is_host"]))
	var pool: Array = []
	var seen: Dictionary = {}
	for definition: ACEDefinition in candidates:
		pool.append(definition)
		seen[definition.get_instance_id()] = true
	if not narrowed:
		_add_rows_saying_all(pool, seen, every, ideas, cache)
	if not narrowed:
		_add_rows_of_things(pool, reading, context, cache)
	var named_classes: PackedStringArray = PackedStringArray()
	var partner: Dictionary = {}
	var node_named: bool = false
	for idea: Dictionary in ideas:
		if str(idea["kind"]) == "class":
			named_classes.append(str(idea["typed"]))
	for thing: Dictionary in _named_things(ideas):
		if str(thing["kind"]) == "node":
			node_named = node_named or not bool(thing["is_host"])
			# The second thing in a sentence says what kind of row is meant: "player touches coin" is about a body.
			if bool(thing["is_host"]):
				for part: String in Words.words_of(str((thing["entry"] as Dictionary).get("engine_class", ""))):
					partner[Words.stem(part)] = true
	# "space not pressed" asks how the key is, which the device answers and an input event does not.
	if bool(reading["negated"]):
		context = context.merged({"no_event": true}, true)
	_read_what_is_deleted(reading, pool)
	if not narrowed:
		_aim_signals_the_sheet_lacks(pool, context)
		if bool(context.get("no_event", false)):
			for id: String in POLLED_TWINS.values():
				var polled: ACEDefinition = registry.find_definition("Core", id)
				if polled != null and not pool.any(func(row: ACEDefinition) -> bool: return row.id == id):
					pool.append(polled)
	_add_turned_rows(pool, reading, context, cache, narrowed)
	var takes_object: bool = _takes_an_object(ideas)
	var unknown: Dictionary = _unknown_ideas(ideas, pool) if takes_object else {}
	if takes_object and _leave_the_object_out(reading, unknown, context):
		unknown = {}
	reading["compare_leads"] = _compare_leads(reading, pool)
	# Asked of the sentence once, not of every row.
	reading["flips"] = _flips_left_to_right(ideas)
	var happened: bool = mode_of(context) in EVENT_MODES and says_it_happened(typed)
	reading["happened"] = happened
	var said_as: Dictionary = {}
	var residue_words: PackedStringArray = str(reading["residue"]).split(" ", false)
	# One word that carries the sentence may be said any of its ways: "make invisible" is "hide".
	var carrying: Array = ideas.filter(func(idea: Dictionary) -> bool:
		return str(idea["kind"]) in ["word", "class", "thing"] and not bool(idea["optional"]))
	if carrying.size() == 1 and residue_words.size() > 0:
		for run: PackedStringArray in (carrying[0] as Dictionary)["alts"]:
			said_as[" ".join(run)] = true
	said_as[str(reading["residue"])] = true
	if bool(reading["negated"]):
		said_as[str(reading["said_with_not"])] = true
	# So may one word of a longer one: "show text" is the name "Set Text", and "restart level" "Reload Scene".
	for idea: Dictionary in carrying:
		var typed_word: String = " %s " % " ".join(Words.stems_of(str(idea["typed"])))
		for run: PackedStringArray in idea["alts"]:
			said_as[(" %s " % reading["residue"]).replace(typed_word, " %s " % " ".join(run)).strip_edges()] = true
	reading["said_as"] = said_as
	# The add window's whole phrases ("go to layout"), typed as they are or in another word of one family: the
	# phrase for "overlaps" is also the one for "touching".
	var phrase_keys: Dictionary = {}
	var phrases: Dictionary = context.get("phrases", {})
	for phrase: String in phrases:
		var taught: String = " ".join(Words.stems_of(phrase))
		# "destroyed" in Add event is the phrase "on destroyed", in any word for it.
		if taught == str(reading["key"]) or said_as.has(taught) \
				or happened and taught.begins_with("on ") and said_as.has(taught.trim_prefix("on ")):
			phrase_keys[str(phrases[phrase])] = true
	reading["phrase_keys"] = phrase_keys
	# One whole number a row, so the order is the engine's own sort: the row's place in the pool is its last part.
	var ranked: Dictionary = {}
	var order: PackedInt64Array = PackedInt64Array()
	order.resize(pool.size())
	var class_ranks: Dictionary = {}
	for index: int in pool.size():
		var item: Dictionary = _rank(pool[index], index, reading, context, shipped, named_classes,
			partner if node_named else {}, unknown, class_ranks)
		var packed: int = _packed(item["rank"])
		order[index] = packed
		ranked[packed] = item
	order.sort()
	if context.has("explain"):
		(context["explain"] as Array).assign(Array(order).map(func(packed: int) -> Dictionary: return ranked[packed]))
	var rows: Array[ACEDefinition] = []
	rows.resize(pool.size())
	var allowed: Callable = context.get("allowed", Callable())
	var lead: ACEDefinition = null
	var lead_item: Dictionary = {}
	var decided: bool = false
	var withheld: bool = false
	var said: Dictionary = {}
	for index: int in order.size():
		var item: Dictionary = ranked[order[index]]
		var definition: ACEDefinition = item["definition"]
		if bool(item["says_it"]):
			var meant: ACEDefinition = _the_way_it_was_said(definition, reading)
			item["says_it"] = meant != null
			definition = meant if meant != null else definition
		rows[index] = definition
		if bool(item["says_it"]):
			said[definition.get_instance_id()] = true
		if not decided and (not allowed.is_valid() or bool(allowed.call(definition))):
			decided = true
			withheld = bool(item["withheld"])
			if bool(item["says_it"]):
				lead = _aimed_at_the_only_one(definition, context, reading)
				rows[index] = lead
				said[lead.get_instance_id()] = true
				lead_item = item
	var which: ACEDefinition = registry.find_definition("Core", "QueueFreeNode")
	if reading.has("asks_which") and not happened and which != null \
			and (not allowed.is_valid() or bool(allowed.call(which))):
		rows.erase(which)
		lead = which.copy()
		lead.metadata[NO_NODE_META] = reading["asks_which"]
		# Its field opens empty: with this node in it, a second Enter would remove what nobody named.
		lead.metadata[ACEPickerDialog.SCENE_PREFILL_META] = {"target": ""}
		lead_item = {"rank": [EXACT]}
		rows.push_front(lead)
		said[lead.get_instance_id()] = true
	var read_as: PackedStringArray = PackedStringArray()
	if lead != null:
		for idea: Dictionary in ideas:
			if idea.has("things"):
				var meant: Array = (idea["things"] as Array).filter(
					func(thing: Dictionary) -> bool: return _is_about(lead, thing) or bool(thing["is_host"]))
				if not meant.is_empty():
					read_as.append(str((meant[0] as Dictionary)["name"]))
			elif str(idea["kind"]) == "word" and not bool(idea["optional"]) \
					and int(_level(idea, _entry_of(lead))["family"]) == 1:
				read_as.append(str(idea["typed"]))
	return {"rows": rows, "lead": lead, "lead_rank": lead_item.get("rank", []), "read_as": read_as,
		"said": said if not withheld else {}, "withheld": withheld, "reading": reading}


## A row that says the sentence, as the sentence has it: inverted for a "not" or for the opposite comparison,
## and with its true-or-false field the way it was typed. Null when it can only be added the other way.
static func _the_way_it_was_said(definition: ACEDefinition, reading: Dictionary) -> ACEDefinition:
	if (reading["stuck"] as Dictionary).has(definition.get_instance_id()):
		return null
	if definition.id != "CompareVar" and not (reading["comparison"] as Dictionary).is_empty():
		if bool(reading["unclear"]):
			return null
		return inverted(definition) if directions().fit(definition, reading) == directions().INVERTED else definition
	if bool(reading["negated"]):
		return with_not(definition, reading)
	if definition.ace_type != ACEDefinition.ACEType.ACTION or (reading["sides"] as Dictionary).is_empty():
		return definition
	var values: Dictionary = directions().values_for(definition, reading)
	return definition if values.is_empty() or (reading["turned"] as Dictionary).has(definition.get_instance_id()) \
		else _with_values(definition, values, "")


## Adds the rows that say the opposite of a word typed, turned round so that they say it. A sentence about a
## node of the scene asks that node's rows, and any other asks the rows of the sheet's own node.
static func _add_turned_rows(pool: Array, reading: Dictionary, context: Dictionary, cache: Dictionary,
		narrowed: bool) -> void:
	reading["turned"] = {}
	reading["stuck"] = {}
	if not directions().can_turn(reading["sides"]):
		return
	var rows: Array = []
	for thing: Dictionary in _named_things(reading["ideas"]):
		if str(thing["kind"]) == "node" and not bool(thing["is_host"]) and not narrowed:
			rows.append_array(node_rows(thing["entry"], context["registry"], cache))
	if rows.is_empty():
		rows = pool.duplicate()
		for thing: Dictionary in reading["named_nodes"]:
			if bool(thing["is_host"]) and not narrowed:
				rows.append_array(node_rows(thing["entry"], context["registry"], cache))
		if not narrowed:
			for definition: ACEDefinition in (cache["every"] as Array):
				if not pool.has(definition):
					rows.append(definition)
	var turned: Array = directions().turned_rows(rows, reading,
		func(definition: ACEDefinition) -> Dictionary: return _entry_of(definition)["name"],
		inverted, func(definition: ACEDefinition, values: Dictionary) -> ACEDefinition:
			_drop(pool, definition)
			return _with_values(definition, values, ""))
	for definition: ACEDefinition in turned:
		if not (reading["stuck"] as Dictionary).has(definition.get_instance_id()) or not pool.has(definition):
			pool.append(definition)
	reading["turned_ours"] = turned.any(func(row: ACEDefinition) -> bool:
		return not row.id.contains(":") and row.ace_type == ACEDefinition.ACEType.ACTION \
			and cannot_act_on(reading, row).is_empty())


## "destroy zombie" names a thing to remove. When it is no node of the scene, no row that frees a node is right
## as it stands and the row that asks which node leads ("asks_which", what was typed), unless a row that
## removes something says it in its own name ("delete file"), or says where from ("remove enemy from group").
static func _read_what_is_deleted(reading: Dictionary, pool: Array) -> void:
	if bool(reading["negated"]) or not (reading["comparison"] as Dictionary).is_empty():
		return
	var verb: Dictionary = {}
	var named: Array = []
	var where: Array = []
	var after: bool = false
	for idea: Dictionary in reading["ideas"]:
		if verb.is_empty() and (idea["alts"] as Array).has(Words.stems_of("delete")):
			verb = idea
		elif not verb.is_empty() and (Words.AFTER_THE_OBJECT["en"] as Array).has(str(idea["typed"])):
			after = true
		elif after:
			if not bool(idea["optional"]):
				where.append(idea)
		elif idea.has("things") and not bool(idea["optional"]):
			return
		elif not idea.has("things") and not (Words.SMALL_WORDS["en"] as Array).has(str(idea["typed"])) \
				and not (Words.ANY_NODE["en"] as Array).has(str(idea["typed"])):
			named.append(idea)
	if verb.is_empty() or named.is_empty():
		return
	for row: ACEDefinition in pool:
		var entry: Dictionary = _entry_of(row)
		var in_name: Callable = func(idea: Dictionary) -> bool: return int(_level(idea, entry)["level"]) == IN_NAME
		if int(_level(verb, entry)["level"]) <= IN_SEARCH_WORDS \
				and (named.all(in_name) or not where.is_empty() and where.all(in_name)):
			return
	reading["asks_which"] = " ".join(named.map(func(idea: Dictionary) -> String: return str(idea["typed"])))


## The words of a sentence no row's name, search words or category says at all.
static func _unknown_ideas(ideas: Array, pool: Array) -> Dictionary:
	var out: Dictionary = {}
	for idea: Dictionary in ideas:
		if not str(idea["kind"]) in ["word", "thing"] or bool(idea["optional"]):
			continue
		var known: bool = false
		for definition: ACEDefinition in pool:
			if int(_level(idea, _entry_of(definition))["level"]) <= IN_SEARCH_WORDS:
				known = true
				break
		if not known:
			out[str(idea["typed"])] = true
	return out


## Where the first verb stands whose object may be anything, -1 when there is none. What is touched says
## which row is meant, so a touch counts only when asked for.
static func _verb_at(ideas: Array, touching: bool = false) -> int:
	for idea: Dictionary in ideas:
		var said: String = Words.stem(str(idea["typed"]))
		for verb: String in Words.OBJECT_TAKING["en"]:
			if said == Words.stem(verb) and (touching or not _is_touch(said)):
				return int(idea["at"])
	return -1


static func _is_touch(stemmed: String) -> bool:
	return (Words.TOUCHING["en"] as Array).any(func(word: String) -> bool: return Words.stem(word) == stemmed)


## What a verb is done to, told apart from the words of a row before any row is gathered. A word no row
## says in its NAME is a thing, whatever it is called. A node of the scene none of whose rows says the verb
## ("spawn a coin") is taken out of the sentence: it names a kind of thing to make, not that node.
static func _mark_objects(reading: Dictionary, candidates: Array[ACEDefinition], every: Array[ACEDefinition],
		context: Dictionary, cache: Dictionary) -> void:
	var ideas: Array = reading["ideas"]
	var verb_at: int = _verb_at(ideas, true)
	if verb_at < 0:
		return
	var verbs: Array = ideas.filter(func(idea: Dictionary) -> bool: return int(idea["at"]) == verb_at)
	var touch: bool = _is_touch(Words.stem(str((verbs[0] as Dictionary)["typed"])))
	# What is made need not be in the project: the words after such a verb are a thing unless a row says both.
	var made: bool = _means(str((verbs[0] as Dictionary)["typed"]), "spawn")
	for idea: Dictionary in ideas.duplicate():
		if int(idea["at"]) <= verb_at:
			continue
		made = made and not (Words.AFTER_THE_OBJECT["en"] as Array).has(str(idea["typed"]))
		if made and str(idea["kind"]) in ["word", "class"] and not bool(idea["optional"]) \
				and not _a_row_says_both(verbs[0], idea, candidates, every, cache):
			idea["kind"] = "thing"
			continue
		if str(idea["kind"]) == "word" and not bool(idea["optional"]):
			if not _a_name_says(idea, candidates, every, cache):
				idea["kind"] = "thing"
		elif not touch and idea.has("things") and (reading["comparison"] as Dictionary).is_empty() \
				and directions().sides_of(Array(Words.stems_of(str((verbs[0] as Dictionary)["typed"])))).is_empty() \
				and (idea["things"] as Array).all(func(thing: Dictionary) -> bool:
					return str(thing["kind"]) == "node" and not bool(thing["is_host"])) \
				and not (idea["things"] as Array).any(func(thing: Dictionary) -> bool:
					return node_rows(thing["entry"], context["registry"], cache).any(
						func(row: ACEDefinition) -> bool:
							return int(_level(verbs[0], _entry_of(row))["level"]) <= IN_SEARCH_WORDS)):
			ideas.erase(idea)
			reading["not_this_one"] = true
			reading["key"] = (" %s " % reading["key"]).replace(" %s " % idea["typed"], " ").strip_edges()


## True when one row says the verb and the word in its name or its search words.
static func _a_row_says_both(verb: Dictionary, idea: Dictionary, candidates: Array[ACEDefinition],
		every: Array[ACEDefinition], cache: Dictionary) -> bool:
	var saying: Dictionary = cache.get_or_add("saying", {})
	if not saying.has(verb["typed"]):
		saying[verb["typed"]] = every.filter(func(row: ACEDefinition) -> bool:
			return int(_level(verb, _entry_of(row))["level"]) <= IN_SEARCH_WORDS)
	for definition: ACEDefinition in saying[verb["typed"]]:
		if int(_level(idea, _entry_of(definition))["level"]) <= IN_SEARCH_WORDS:
			return true
	return candidates.any(func(row: ACEDefinition) -> bool:
		return not (cache["shipped"] as Dictionary).has(row.get_instance_id()) \
			and int(_level(verb, _entry_of(row))["level"]) <= IN_SEARCH_WORDS \
			and int(_level(idea, _entry_of(row))["level"]) <= IN_SEARCH_WORDS)


## True when some row's own name says the word, in any of its words; a word still being typed, when it is
## the start of one.
static func _a_name_says(idea: Dictionary, candidates: Array[ACEDefinition], every: Array[ACEDefinition],
		cache: Dictionary) -> bool:
	if not cache.has("names"):
		var every_name: Dictionary = {}
		for definition: ACEDefinition in every:
			every_name.merge(_entry_of(definition)["name"])
		cache["names"] = every_name
	var names: Dictionary = cache["names"]
	var sets: Array = [names]
	for definition: ACEDefinition in candidates:
		if not (cache["shipped"] as Dictionary).has(definition.get_instance_id()):
			sets.append(_entry_of(definition)["name"])
	var partial: bool = bool(idea.get("partial", false))
	for said: Dictionary in sets:
		for run: PackedStringArray in idea["alts"]:
			if Array(run).all(func(part: String) -> bool: return said.has(part)):
				return true
		if partial and said.keys().any(func(word: String) -> bool: return word.begins_with(str(idea["typed"]))):
			return true
	return false


## "destroy enemy" with no node of that name is "destroy": what the verb is done to is taken out of the
## sentence, so the row taught for the verb leads. A touch keeps its object (it names the group), and a
## phrase somebody calls a row by is left whole. True when something was taken out.
static func _leave_the_object_out(reading: Dictionary, unknown: Dictionary, context: Dictionary) -> bool:
	var ideas: Array = reading["ideas"]
	for phrase: String in context.get("phrases", {}):
		if " ".join(Words.stems_of(phrase)) == str(reading["key"]):
			return false
	var verb_at: int = _verb_at(ideas)
	if verb_at < 0:
		return false
	var left_out: Array = ideas.filter(func(idea: Dictionary) -> bool:
		return int(idea["at"]) > verb_at and not idea.has("things") \
			and (str(idea["kind"]) == "thing" and str(idea["typed"]) != "mouse" or unknown.has(str(idea["typed"]))))
	for idea: Dictionary in left_out:
		ideas.erase(idea)
		for part: String in ["key", "residue"]:
			reading[part] = (" %s " % reading[part]).replace(" %s " % " ".join(Words.stems_of(str(idea["typed"]))), " ") \
				.strip_edges()
	# The library may have a row named for the verb and the thing together.
	reading["left_out"] = left_out
	return not left_out.is_empty()


## Whether a comparison is answered by Compare variable: the sentence names a variable, or no other row says
## what is left of it ("distance less than 100" is a question about distance, which has its own row).
static func _compare_leads(reading: Dictionary, pool: Array) -> bool:
	if (reading["comparison"] as Dictionary).is_empty():
		return false
	var ideas: Array = reading["ideas"]
	if _named_things(ideas).any(func(thing: Dictionary) -> bool: return str(thing["kind"]) == "variable"):
		return true
	var words: Array = ideas.filter(func(idea: Dictionary) -> bool:
		return str(idea["kind"]) in ["word", "class"] and not bool(idea["optional"]))
	if words.is_empty():
		return true
	for definition: ACEDefinition in pool:
		if definition.id == "CompareVar" or definition.ace_type == ACEDefinition.ACEType.ACTION:
			continue
		var entry: Dictionary = _entry_of(definition)
		if words.all(func(idea: Dictionary) -> bool: return int(_level(idea, entry)["level"]) <= IN_SEARCH_WORDS):
			return false
	return true


## The engine signal a trigger hangs off that the sheet's own class does not have, "" for any other row.
static func _signal_lacked(definition: ACEDefinition, host_class: String) -> String:
	if definition.ace_type != ACEDefinition.ACEType.TRIGGER:
		return ""
	var probe: EventRow = EventRow.new()
	probe.trigger_provider_id = definition.provider_id
	probe.trigger_id = definition.id
	var resolved: Dictionary = EventSheetTriggerResolver.resolve_trigger(probe)
	var signal_name: String = str(resolved.get("signal_name", ""))
	var node_type: String = str(definition.metadata.get("node_type", ""))
	# A touch from a group names no class of its own: its signal is an area's or a body's.
	if node_type.is_empty() and signal_name.begins_with("body_"):
		node_type = "Area2D"
	if signal_name.is_empty() or not str(resolved.get("source_path", "")).is_empty() \
			or not ClassDB.class_exists(node_type) or not ClassDB.class_has_signal(node_type, signal_name) \
			or not ClassDB.class_exists(host_class) or ClassDB.class_has_signal(host_class, signal_name):
		return ""
	return signal_name


## True for a trigger that would be written and never run: its signal is another class's and it is aimed at
## no node.
static func never_heard(definition: ACEDefinition, host_class: String) -> bool:
	return not definition.metadata.has(ACEPickerDialog.SIGNAL_SOURCE_META) \
		and not _signal_lacked(definition, host_class).is_empty()


## True for a condition or an action written for a class the sheet's node is not one of.
static func is_for_another_class(definition: ACEDefinition, host_class: String) -> bool:
	var node_type: String = str(definition.metadata.get("node_type", "")).strip_edges()
	return definition.ace_type != ACEDefinition.ACEType.TRIGGER and not node_type.is_empty() \
		and ClassDB.class_exists(node_type) and ClassDB.class_exists(host_class) \
		and not ClassDB.is_parent_class(host_class, node_type)


## True for a row of a 3D node on a 2D sheet, or the other way round.
static func _is_of_the_other_dimension(definition: ACEDefinition, host_class: String) -> bool:
	var node_type: String = str(definition.metadata.get("node_type", ""))
	return ClassDB.is_parent_class(host_class, "CanvasItem") and ClassDB.is_parent_class(node_type, "Node3D") \
		or ClassDB.is_parent_class(host_class, "Node3D") and ClassDB.is_parent_class(node_type, "Node2D")


## The first node named that this row cannot act on, "" when it can act on one of them or none is named.
static func cannot_act_on(reading: Dictionary, definition: ACEDefinition) -> String:
	var named: Array = reading.get("named_nodes", [])
	var node_type: String = str(definition.metadata.get("node_type", "")).strip_edges()
	# A question or a moment may be asked of a part of the node named: what its hit area touched.
	if named.is_empty() or definition.ace_type != ACEDefinition.ACEType.ACTION:
		return ""
	var of_a_node: bool = ClassDB.class_exists(node_type) and ClassDB.is_parent_class(node_type, "Node")
	# A row of no node with a field for a word has somewhere to name one ("print coin"), and a row whose own name
	# says the word means it that way: the "level" of "restart level" is the scene.
	if not of_a_node and _takes_a_word(definition):
		return ""
	var entry: Dictionary = _entry_of(definition)
	for idea: Dictionary in reading.get("said_ideas", []):
		if idea.has("things") and int(_level(idea, entry)["level"]) <= IN_SEARCH_WORDS:
			return ""
	for thing: Dictionary in named:
		if _is_about(definition, thing):
			return ""
		if of_a_node and ClassDB.is_parent_class(str((thing["entry"] as Dictionary).get("engine_class", "")), node_type):
			return ""
		# A row that can be aimed, left as it is, acts on this node.
		if not of_a_node and bool(thing["is_host"]) and (only_deletes(definition)
				or str(definition.metadata.get("codegen_template", "")).contains("{target")):
			return ""
	return str((named[0] as Dictionary)["name"])


## The node a row would be written with that the scene does not have, "" when there is none. Only what the row
## brings itself is asked about: what was typed or picked is the reader's own. With no scene nothing is known.
static func missing_node(definition: ACEDefinition, params: Dictionary, entries: Array) -> String:
	if entries.is_empty():
		return ""
	var paths: Dictionary = {}
	for entry: Dictionary in entries:
		paths[str(entry.get("reference", "")).trim_prefix("$").replace("\"", "")] = true
	if _node_path == null:
		_node_path = RegEx.create_from_string("\\$(?:\"([^\"]+)\"|([A-Za-z_][\\w/]*))")
	var written: PackedStringArray = PackedStringArray()
	for parameter: Variant in definition.parameters:
		if parameter is Dictionary and not params.has(str((parameter as Dictionary).get("id", ""))) \
				and not _prefilled(definition).has(str((parameter as Dictionary).get("id", ""))):
			written.append(str((parameter as Dictionary).get("default_value", "")))
	for text: String in written:
		for found: RegExMatch in _node_path.search_all(text):
			var path: String = found.get_string(1) + found.get_string(2)
			if not paths.has(path):
				return path.trim_prefix("../")
	return ""


## The object of an order that nothing answers: "box" of "hide the box" with no such node, when the row has
## no field for a word and says it nowhere in its name, search words or class. "" for any other sentence.
static func object_not_found(reading: Dictionary, definition: ACEDefinition) -> String:
	if definition.ace_type != ACEDefinition.ACEType.ACTION or not (reading["comparison"] as Dictionary).is_empty():
		return ""
	var verb: Dictionary = {}
	var object: Dictionary = {}
	for idea: Dictionary in reading.get("said_ideas", []):
		if bool(idea["optional"]):
			continue
		if verb.is_empty():
			verb = idea
		else:
			object = idea
			break
	if object.is_empty() or verb.has("things") or object.has("things") or not str(object["kind"]) in ["word", "class", "thing"]:
		return ""
	var action: String = str(verb["typed"])
	# What is made need not exist, what is touched names a group, and what is deleted is asked for elsewhere.
	if _means(action, "spawn") or _means(action, "shoot") or _is_touch(Words.stem(action)) \
			or (verb["alts"] as Array).has(Words.stems_of("delete")):
		return ""
	var word: String = str(object["typed"])
	if word in ["game", "mouse", "all", "everything"] or (Words.ANY_NODE["en"] as Array).has(word) \
			or (Words.AFTER_THE_OBJECT["en"] as Array).has(word) or (Words.TIME_UNITS["en"] as Array).has(word) \
			or not directions().sides_of(Array(Words.stems_of(word))).is_empty():
		return ""
	if _takes_a_word(definition) or int(_level(object, _entry_of(definition))["level"]) <= IN_CLASS:
		return ""
	# A name still being typed.
	if bool(object.get("partial", false)):
		for entry: Dictionary in reading.get("entries", []):
			if str(entry.get("name", "")).to_lower().begins_with(word):
				return ""
	return word


## True for a row with a field other than its node that a word can be written into.
static func _takes_a_word(definition: ACEDefinition) -> bool:
	for parameter: Variant in definition.parameters:
		if not parameter is Dictionary or str((parameter as Dictionary).get("id", "")) == "target":
			continue
		var held: String = str((parameter as Dictionary).get("default_value", ""))
		if not held in ["true", "false"] and not held.is_valid_float() and not held.begins_with("Vector") \
				and not held.begins_with("$"):
			return true
	return false


## A row for another class, aimed at the one node of the scene that is of it. With none, with several to
## choose from, or when another node was named, it stays as it is and its window asks which.
static func _aimed_at_the_only_one(definition: ACEDefinition, context: Dictionary, reading: Dictionary) -> ACEDefinition:
	if definition.metadata.has(ACEPickerDialog.SCENE_TARGET_META) \
			or not is_for_another_class(definition, str(context.get("host_class", "Node"))):
		return definition
	var node_type: String = str(definition.metadata["node_type"])
	var fitting: Array = (context.get("entries", []) as Array).filter(func(entry: Dictionary) -> bool:
		return not bool(entry.get("is_host", false)) and ClassDB.is_parent_class(str(entry.get("engine_class", "")), node_type))
	var named: Array = reading.get("named_nodes", [])
	if fitting.size() == 1 and definition.ace_type == ACEDefinition.ACEType.ACTION and not named.is_empty() and not named.any(func(thing: Dictionary) -> bool:
			return str((thing["entry"] as Dictionary).get("path", "")) == str((fitting[0] as Dictionary).get("path", ""))):
		return definition
	var aimed: ACEDefinition = NodeRows._aimed(definition, fitting[0]) if fitting.size() == 1 else null
	if aimed == null:
		return definition
	aimed.metadata[LABEL_META] = str((fitting[0] as Dictionary).get("name", ""))
	return aimed


## A signal row this sheet's class cannot hear is offered again aimed at a node of the scene that can, the
## sheet's own children first. A touch from a group is only aimed at a child: another node's area says
## nothing about this one.
static func _aim_signals_the_sheet_lacks(pool: Array, context: Dictionary) -> void:
	var host_class: String = str(context.get("host_class", "Node"))
	var entries: Array = context.get("entries", [])
	var host_path: String = ""
	for entry: Dictionary in entries:
		if bool(entry.get("is_host", false)):
			host_path = str(entry.get("path", ""))
	for definition: ACEDefinition in pool.duplicate():
		if definition.metadata.has(ACEPickerDialog.SIGNAL_SOURCE_META) or _signal_lacked(definition, host_class).is_empty():
			continue
		var children: Array = []
		var others: Array = []
		for entry: Dictionary in entries:
			if bool(entry.get("is_host", false)):
				continue
			var path: String = str(entry.get("path", ""))
			var child: bool = not host_path.is_empty() and (host_path == "." or path.begins_with(host_path + "/"))
			(children if child else others).append(entry)
		if not GROUP_TRIGGERS.has(definition.id):
			children.append_array(others)
		for entry: Dictionary in children:
			var aimed: ACEDefinition = NodeRows._aimed(definition, entry)
			if aimed != null:
				aimed.metadata[LABEL_META] = str(entry.get("name", ""))
				pool.append(aimed)
				break


static func _takes_an_object(ideas: Array) -> bool:
	for verb: String in Words.OBJECT_TAKING["en"]:
		for idea: Dictionary in ideas:
			if Words.stem(str(idea["typed"])) == Words.stem(verb):
				return true
	return false


## A rank as one number, its parts in order of weight; each is held to the width it is given here.
const RANK_BITS: PackedInt32Array = [2, 1, 2, 1, 3, 1, 1, 1, 2, 1, 4, 3, 1, 1, 1, 3, 4, 1, 16]


static func _packed(rank: Array) -> int:
	var out: int = 0
	for index: int in RANK_BITS.size():
		var widest: int = (1 << RANK_BITS[index]) - 1
		# The partner count is kept as a negative number, so more of it comes first.
		var part: int = widest + int(rank[index]) if index == 15 else int(rank[index])
		out = (out << RANK_BITS[index]) | clampi(part, 0, widest)
	return out


static func _before(first: Array, second: Array) -> bool:
	for index: int in first.size():
		if first[index] != second[index]:
			return first[index] < second[index]
	return false


## One row's place: {definition, rank, says_it}.
static func _rank(definition: ACEDefinition, index: int, reading: Dictionary, context: Dictionary,
		shipped: Dictionary, named_classes: PackedStringArray, partner: Dictionary, unknown: Dictionary,
		class_ranks: Dictionary) -> Dictionary:
	var entry: Dictionary = _entry_of(definition)
	var ideas: Array = reading["ideas"]
	var worst: int = IN_NAME
	var missing: int = 0
	var family: int = 0
	var required: int = 0
	var said: int = 0
	var about_named: bool = false
	var said_all: bool = true
	var named_all: bool = true
	var case_hit: int = 1
	var turned_for: String = str((reading["turned"] as Dictionary).get(definition.get_instance_id(), ""))
	var measures: bool = true
	for idea: Dictionary in ideas:
		var kind: String = str(idea["kind"])
		var level: int = NOWHERE
		if idea.has("things") and _holds_the_variable(definition, idea["things"]):
			level = IN_NAME
			about_named = true
			case_hit = 0
		elif idea.has("things"):
			var about: bool = false
			for thing: Dictionary in idea["things"]:
				if _is_about(definition, thing):
					about = true
					# "Score" is the label and "score" the variable: the way it was typed settles a tie.
					if str(reading["typed"]).contains(str(thing["name"])):
						case_hit = 0
			if about:
				level = IN_NAME
				about_named = true
			elif bool(idea["optional"]):
				level = IN_CLASS
			else:
				level = int(_level(idea, entry)["level"])
				named_all = named_all and level <= IN_CLASS
		elif kind == "key" or kind == "button":
			level = IN_NAME if _prefilled(definition).has(kind) else NOWHERE
		elif str(idea["typed"]) == "mouse" and str(_prefilled(definition).get("target", "")) == MOUSE_PLACE:
			level = IN_NAME
		elif kind == "thing" and str(_prefilled(definition).get("group", "")).to_lower() == "\"%s\"" % str(idea["typed"]):
			# The row asks for the group of this very thing, whatever else in the project says its word.
			level = IN_NAME
		elif turned_for == str(idea["typed"]):
			level = IN_NAME
			family += 1
		else:
			var found: Dictionary = _level(idea, entry)
			level = int(found["level"])
			# A search word says what a row is about, not what its number is: "fps over 60" is not a row
			# about slow frames that takes milliseconds.
			measures = measures and (bool(idea["optional"]) or level == IN_NAME)
			if level < NOWHERE:
				family += int(found["family"])
		if level < IN_HELP:
			worst = maxi(worst, level)
		# A small word a row does not happen to say ("to", "the") is not missed by it.
		elif not (bool(idea["optional"]) and kind in ["word", "class", "thing"]):
			missing += 1
		if bool(idea["optional"]):
			continue
		required += 1
		if level <= IN_SEARCH_WORDS:
			said += 1
		if level >= IN_HELP and not unknown.has(str(idea["typed"])):
			said_all = false
	var key: String = entry["key"]
	# A row a taught phrase leads to ("vignette" for the screen's effect row) is said by it.
	if (context.get("taught", {}) as Dictionary).has(key) and level_is_weak(worst, missing):
		missing = 0
		worst = IN_SEARCH_WORDS
		said_all = true
		said = maxi(said, 1)
	var phrase: int = WORDS
	var residue: String = str(reading["residue"])
	var without_unknown: String = residue
	for word: String in unknown:
		without_unknown = (" %s " % without_unknown).replace(" %s " % " ".join(Words.stems_of(word)), " ").strip_edges()
	# What people call a row puts it with the exact names, and ahead of them: "delete" is Queue Free.
	var called: int = 1
	for said_phrase: String in entry["phrases"]:
		if said_phrase == without_unknown or (reading["said_as"] as Dictionary).has(said_phrase):
			called = 0
	var exact: String = str(entry["exact"])
	if called == 0 or not exact.is_empty() and not _speaks_of_a_key(ideas) \
			and (exact == str(reading["key"]) or (reading["said_as"] as Dictionary).has(exact)):
		phrase = EXACT
	elif (reading["phrase_keys"] as Dictionary).has(key) \
			or (context.get("named_by_code", {}) as Dictionary).has(key):
		phrase = PHRASE
	# "overlaps" is the question a 2D area answers, and its moment. A 3D area has the moment only.
	elif key == "Core::OnBodyEntered" and str(definition.metadata.get("node_type", "")) == "Area3D" \
			and (reading["phrase_keys"] as Dictionary).has("Core::OverlapsBody") and not bool(reading["negated"]):
		phrase = PHRASE
	var comparison: Dictionary = reading["comparison"]
	if not comparison.is_empty() and definition.id == "CompareVar" and bool(reading.get("compare_leads", true)):
		phrase = PHRASE
		said_all = true
		said = maxi(said, 1)
		required = maxi(required, 1)
		missing = 0
	var moment: String = "Released" if directions().lets_go(reading) else "Pressed"
	for idea: Dictionary in ideas:
		if str(idea["kind"]) == "key" and _prefilled(definition).has("key") \
				and definition.id == "KeyEvent" + moment:
			phrase = EXACT
			said_all = true
			missing = 0
	# A mouse button that was just pressed or let go, by name: the input event's row, as a key by name is above.
	if definition.id == "MouseButtonEvent" + moment and _prefilled(definition).has("button") \
			and not bool(reading.get("held", false)):
		phrase = EXACT
		said_all = true
		missing = 0
	# Where no input event reaches, a row that reads one is not offered: the row that asks the device is.
	var no_event: bool = bool(context.get("no_event", false))
	if no_event and _asks_the_device(definition, reading):
		phrase = EXACT
		said_all = true
		said = maxi(said, 1)
		named_all = true
		missing = 0
	var says_it: bool = named_all and (phrase != WORDS or said_all and (said > 0 or about_named and required == 0) \
		or required == 0 and about_named)
	var host_class: String = str(context.get("host_class", "Node"))
	var has_its_node: bool = definition.metadata.has(ACEPickerDialog.SCENE_TARGET_META) \
		or not is_for_another_class(definition, host_class)
	# Not highlighted, so one Enter never adds it: a row that reads an event that is not there, a signal
	# this sheet's class does not have, a change where the sentence asks or compares, and any action for what
	# "is": "is moving" is a question.
	var unfit: bool = no_event and reads_the_event(definition) \
		or not comparison.is_empty() and definition.ace_type == ACEDefinition.ACEType.ACTION \
		or bool(reading.get("asks", false)) and VARIABLE_CHANGES.has(definition.id) \
		or bool(reading["is"]) and definition.ace_type == ACEDefinition.ACEType.ACTION
	# Nor an action where Add event is told what has happened ("coin destroyed"), nor a row that would drop
	# the percentage that was typed.
	unfit = unfit or bool(reading.get("happened", false)) and definition.ace_type == ACEDefinition.ACEType.ACTION \
		or not (reading["percents"] as PackedStringArray).is_empty() and not definition.parameters.any(
			func(parameter: Variant) -> bool: return parameter is Dictionary and EventSheetQuickAdd.is_percentage(parameter))
	unfit = unfit or reading.has("asks_which") and only_deletes(definition) or frees_another(definition, reading)
	# "score" typed as the variable is written is not the label "Score": its bare engine members stay down.
	unfit = unfit or definition.id.contains(":") and _named_things(ideas).any(func(thing: Dictionary) -> bool:
		return str(thing["kind"]) == "variable" and str(reading["typed"]).contains(str(thing["name"])))
	# Nor a touch from a group nobody named, for a sentence about a node: it would wait for a made up one.
	unfit = unfit or not (reading["other_nodes"] as Array).is_empty() and _waits_for_a_group(definition, reading)
	# Nor a row the sheet's node cannot run and that has no field to name another in.
	unfit = unfit or says_it and not has_its_node and (not _takes(definition, "target")
		or _is_of_the_other_dimension(definition, host_class))
	# Nor, beside a row that says the opposite word, a moment that no "not" can turn round.
	unfit = unfit or bool(reading["negated"]) and definition.ace_type == ACEDefinition.ACEType.TRIGGER \
		and not (reading["turned"] as Dictionary).is_empty()
	# Nor a row that says or does the other direction, or compares nothing where the sentence does.
	if says_it and not unfit and definition.id != "CompareVar":
		unfit = not comparison.is_empty() and not measures \
			or directions().fit(definition, reading) == directions().OTHER_WAY \
			or (about_named or definition.id.contains(":") or (reading["sides"] as Dictionary).has(0)) \
				and directions().says_more(definition, has_its_node, reading)
	unfit = unfit or not cannot_act_on(reading, definition).is_empty() \
		or not (reading["named_nodes"] as Array).is_empty() \
		and not missing_node(definition, {}, reading["entries"]).is_empty()
	if unfit:
		phrase = WORDS
		says_it = false
	# A signal nothing here sends keeps its place, so no weaker row is highlighted instead of it.
	# Unless the window's own button adds the node that sends it first: then it says what it needs.
	if never_heard(definition, host_class) and str(EventSheetPickerGates.gate_for(definition,
			context.get("gate_context", {})).get("fix_id", "")) != "add_node":
		says_it = false
	var node_type: String = str(definition.metadata.get("node_type", "")).strip_edges()
	# A thing's name alone, in Add event, asks what happens to it: the class's own trigger says it.
	if mode_of(context) in EVENT_MODES and definition.ace_type == ACEDefinition.ACEType.TRIGGER \
			and ideas.size() == 1 and str(ideas[0]["kind"]) == "class" \
			and node_type.to_lower() == str(ideas[0]["typed"]):
		says_it = true
		phrase = mini(phrase, PHRASE)
	var object_rank: int = 3
	if about_named:
		object_rank = 0
	else:
		# Thousands of rows name a few dozen classes, and nothing else here differs between two of one class.
		var known: Variant = class_ranks.get(node_type)
		if known == null:
			if _is_named_class(node_type, named_classes):
				known = 0
			elif node_type.is_empty():
				known = 2
			elif node_type == host_class or ClassDB.class_exists(node_type) and ClassDB.class_exists(host_class) \
					and ClassDB.is_parent_class(host_class, node_type):
				known = 1
			else:
				known = 3
			class_ranks[node_type] = known
		object_rank = known
	var mode: String = mode_of(context)
	var is_action: bool = definition.ace_type == ACEDefinition.ACEType.ACTION
	var out_of_window: int = 0
	if mode in EVENT_MODES:
		out_of_window = 1 if is_action else 0
	elif mode == "quick":
		# The quick add box takes either kind; with an event selected, what it does comes first.
		out_of_window = 1 if not is_action and bool(context.get("prefer_action", false)) else 0
	var greyed: int = 0 if EventSheetPickerGates.gate_for(definition, context.get("gate_context", {})).is_empty() else 1
	if no_event and reads_the_event(definition):
		greyed = 1
	var other_dimension: int = 1 if node_type.ends_with("3D") or definition.display_name.ends_with("3D)") \
		or definition.category.begins_with("3D") else 0
	if host_class.ends_with("3D"):
		other_dimension = 1 if node_type.ends_with("2D") or definition.display_name.ends_with("2D)") else 0
	var partner_words: int = 0
	for part: String in partner:
		if (entry["name"] as Dictionary).has(part):
			partner_words += 1
	var reflected: int = 0 if shipped.has(definition.get_instance_id()) or definition.metadata.has(LABEL_META) \
		or definition.metadata.has(GROUP_META) else 1
	# A bare member of the engine ("reset_physics_interpolation") stands after the vocabulary's own rows.
	# One turned round to say the word counts as ours when no row of ours could be turned.
	var engine_member: int = 1 if definition.id.contains(":") \
		and (turned_for.is_empty() or bool(reading.get("turned_ours", false))) else 0
	var group_word: int = 0
	if not unknown.is_empty():
		group_word = 0 if _prefilled(definition).has("group") else 1
	# "flip" with no direction is left to right: a row that turns the picture upside down stands after. So
	# does a row that says the one word typed only to describe where it acts: "free" is not "In A Free Spot".
	var beside: int = 1 if bool(reading["flips"]) \
		and str(definition.metadata.get("codegen_template", "")).contains("flip_v =") \
		or (entry["describes"] as Dictionary).has(residue) else 0
	var featured: int = 0 if bool(definition.metadata.get("featured", false)) \
		or ACEPickerDialog.FEATURED.has("%s/%s" % [definition.provider_id, definition.id]) else 1
	# A row that deletes is not highlighted when a number was typed that it has no field for ("free 3 coins",
	# "destroy coin 5"). It keeps its place, so no weaker row is highlighted instead of it.
	var withheld: bool = says_it and not (reading["values"] as PackedStringArray).is_empty() and only_deletes(definition)
	return {"definition": definition, "says_it": says_it and not withheld, "withheld": withheld, "rank": [phrase, 0 if says_it else 1, out_of_window,
		engine_member, missing, beside, group_word, called, object_rank, case_hit, worst, family, greyed, other_dimension,
		reflected, -partner_words,
		maxi(int(entry["extra"]) - ideas.size(), 0), featured, index]}


## True for a touch row that is about one group, when the sentence names no group.
static func _waits_for_a_group(definition: ACEDefinition, reading: Dictionary) -> bool:
	if definition.ace_type == ACEDefinition.ACEType.ACTION or not _takes(definition, "group") \
			or _prefilled(definition).has("group") or not (reading["values"] as PackedStringArray).is_empty():
		return false
	var ideas: Array = reading["ideas"]
	return not ideas.any(func(idea: Dictionary) -> bool: return str(idea["typed"]) == "group") \
		and (definition.ace_type == ACEDefinition.ACEType.TRIGGER
			or ideas.any(func(idea: Dictionary) -> bool: return Array(TOUCH_WORDS).any(
				func(word: String) -> bool: return Words.stem(word) == Words.stem(str(idea["typed"])))))


## True for a row that frees a node when the sentence names another node of the scene: "kill enemy" never
## removes this one.
static func frees_another(definition: ACEDefinition, reading: Dictionary) -> bool:
	var nodes: Array = reading.get("other_nodes", [])
	var left_out: bool = bool(reading.get("not_this_one", false))
	if nodes.is_empty() and not left_out or not only_deletes(definition):
		return false
	return left_out or not nodes.any(func(thing: Dictionary) -> bool: return _is_about(definition, thing))


## True when a row says every one of these words somewhere, the small ones aside: "game" of "close the game".
static func says_words(definition: ACEDefinition, text: String) -> bool:
	var entry: Dictionary = _entry_of(definition)
	for word: String in Words.words_of(text):
		var cut: String = Words.stem(word)
		if not (Words.SMALL_WORDS["en"] as Array).has(word) and not (entry["name"] as Dictionary).has(cut) \
				and not (entry["search"] as Dictionary).has(cut) and not _help_says(entry, cut):
			return false
	return true


## True for a row that frees a node and has no field a number goes in.
static func only_deletes(definition: ACEDefinition) -> bool:
	var template: String = str(definition.metadata.get("codegen_template", ""))
	return (template.contains("queue_free(") or template.contains(".free(")) and not definition.parameters.any(
		func(parameter: Variant) -> bool:
			return parameter is Dictionary and str((parameter as Dictionary).get("default_value", "")).is_valid_float())


static func _flips_left_to_right(ideas: Array) -> bool:
	var flips: bool = false
	for idea: Dictionary in ideas:
		var typed: String = str(idea["typed"])
		if (Words.UPWARD_WORDS["en"] as Array).has(typed):
			return false
		flips = flips or Words.stem(typed) == "flip"
	return flips


static func mode_of(context: Dictionary) -> String:
	return str(context.get("mode", "new_event"))


static func _speaks_of_a_key(ideas: Array) -> bool:
	return ideas.any(func(idea: Dictionary) -> bool: return str(idea["kind"]) == "key")


static func level_is_weak(worst: int, missing: int) -> bool:
	return missing > 0 or worst > IN_SEARCH_WORDS


## True when a row is for a class the sentence names: "camera" is Camera2D, and "button" also the BaseButton it
## is a kind of. The classes everything is a kind of name nothing.
static func _is_named_class(node_type: String, named_classes: PackedStringArray) -> bool:
	if node_type.is_empty() or node_type in ["Node", "Node2D", "Node3D", "Control", "CanvasItem"]:
		return false
	for word: String in named_classes:
		for candidate: String in [word.capitalize(), word.capitalize() + "2D", word.capitalize() + "3D"]:
			if ClassDB.class_exists(candidate) and ClassDB.class_exists(node_type) \
					and ClassDB.is_parent_class(candidate, node_type):
				return true
	return false


static func _prefilled(definition: ACEDefinition) -> Dictionary:
	return definition.metadata.get(ACEPickerDialog.SCENE_PREFILL_META, {})


static func _is_about(definition: ACEDefinition, thing: Dictionary) -> bool:
	if str(thing["kind"]) == "variable":
		return str(_prefilled(definition).get("var_name", "")) == str(thing["insert"])
	if bool(thing.get("is_host", false)):
		return false
	var entry: Dictionary = thing["entry"]
	var target: String = str(definition.metadata.get(ACEPickerDialog.SCENE_TARGET_META, ""))
	var source: String = str(definition.metadata.get(ACEPickerDialog.SIGNAL_SOURCE_META, ""))
	return not target.is_empty() and target == str(entry.get("reference", "")) \
		or not source.is_empty() and source == str(entry.get("source", ""))


## The row that asks the device what the sentence asks of an input event: a key by name or "key pressed",
## the mouse's button.
static func _asks_the_device(definition: ACEDefinition, reading: Dictionary) -> bool:
	if not POLLED_TWINS.values().has(definition.id) or not bool(reading.get("presses", false)) \
			and not bool(reading.get("mouse", false)):
		return false
	if definition.id == "MouseButtonDown":
		return bool(reading.get("mouse", false))
	return (reading["ideas"] as Array).any(func(idea: Dictionary) -> bool:
		return str(idea["kind"]) == "key" or str(idea["typed"]) == "key")


## Whether a condition put here would have the input event to read. `as_child` asks for a sub-event of
## `row`, which is never given a trigger of its own; a top event with none is given On Input with the row.
static func has_the_event(sheet: EventSheetResource, row: EventRow, as_child: bool) -> bool:
	if sheet == null or row == null:
		return true
	var found: Array = _root_of(sheet.events, row, null)
	if found.is_empty():
		for function: Variant in sheet.functions:
			if function is EventFunction and not _root_of((function as EventFunction).events, row, null).is_empty():
				return (function as EventFunction).params.any(
					func(param: Variant) -> bool: return param != null and str(param.get("id")) == "event")
		return true
	var root: EventRow = found[0]
	if root.trigger == null and root.trigger_id.is_empty():
		return root == row and not as_child
	return str(EventSheetTriggerResolver.resolve_trigger(root, true).get("args", "")).contains("event: ")


## [the outermost event `row` stands in], [] when it is not in `rows`.
static func _root_of(rows: Array, row: EventRow, root: EventRow) -> Array:
	for entry: Variant in rows:
		if entry is EventGroup:
			for list: Array in [(entry as EventGroup).events, (entry as EventGroup).rows]:
				var in_group: Array = _root_of(list, row, root)
				if not in_group.is_empty():
					return in_group
		elif entry is EventRow:
			var top: EventRow = root if root != null else entry as EventRow
			if entry == row:
				return [top]
			var below: Array = _root_of((entry as EventRow).sub_events, row, top)
			if not below.is_empty():
				return below
	return []


## True for a condition that reads the input event, which only an input event has.
static func reads_the_event(definition: ACEDefinition) -> bool:
	if definition == null or definition.ace_type != ACEDefinition.ACEType.CONDITION:
		return false
	var template: String = str(definition.metadata.get("codegen_template", ""))
	return template.begins_with("(event is ") or template.begins_with("event.")


# --- rows about the things named ----------------------------------------------------------------------


## Two nodes of one name are filed under as much of their path as tells them apart, as rows name them.
static func tell_apart(entries: Array) -> void:
	var paths_of: Dictionary = {}
	for entry: Dictionary in entries:
		var name: String = str(entry.get("name", ""))
		var paths: Array = paths_of.get(name, [])
		paths.append(str(entry.get("path", "")))
		paths_of[name] = paths
	for entry: Dictionary in entries:
		var name: String = str(entry.get("name", ""))
		if (paths_of[name] as Array).size() > 1:
			entry["shown"] = NodeNames._telling_apart(str(entry.get("path", "")), name, paths_of[name])


## The rows of one node of the scene aimed at it, made once while the window is open and read for searching.
static func node_rows(node: Dictionary, registry: EventSheetACERegistry, cache: Dictionary) -> Array:
	var cache_key: String = "node:" + str(node.get("path", ""))
	if not cache.has(cache_key):
		var made: Array[ACEDefinition] = _touches_of_a_3d_area(node, registry)
		made.append_array(NodeRows.for_entry(node, registry))
		# The rows are this search's own copies, so what they are filed under is written once.
		for row: ACEDefinition in made:
			row.metadata[GROUP_META] = "%s  ·  %s" % [str(node.get("shown", node.get("name", ""))), str(node.get("class", ""))]
			_entry_of(row)
		cache[cache_key] = made
	return cache[cache_key]


## The plain "something arrived" rows are filed under the 2D area and are written the same for a 3D one, whose
## own rows all wait for a group.
static func _touches_of_a_3d_area(node: Dictionary, registry: EventSheetACERegistry) -> Array[ACEDefinition]:
	var out: Array[ACEDefinition] = []
	if not ClassDB.is_parent_class(str(node.get("engine_class", "")), "Area3D"):
		return out
	for id: String in ["OnBodyEntered", "OnBodyExited"]:
		var plain: ACEDefinition = registry.find_definition("Core", id)
		var row: ACEDefinition = NodeRows._aimed(plain, node) if plain != null else null
		if row != null:
			row.metadata["node_type"] = "Area3D"
			out.append(row)
	return out


## Adds to `pool` the copies of rows that are about what the sentence names, each with it filled in.
static func _add_rows_of_things(pool: Array, reading: Dictionary, context: Dictionary, cache: Dictionary) -> void:
	var registry: EventSheetACERegistry = context["registry"]
	var ideas: Array = reading["ideas"]
	var verbs: Array = ideas.filter(func(idea: Dictionary) -> bool:
		return str(idea["kind"]) in ["word", "class", "thing"] and not bool(idea["optional"]))
	var variables: Array = []
	for thing: Dictionary in _named_things(ideas):
		if str(thing["kind"]) == "variable":
			variables.append(thing)
		elif not bool(thing["is_host"]) and (reading["comparison"] as Dictionary).is_empty():
			for row: ACEDefinition in node_rows(thing["entry"], registry, cache):
				if verbs.is_empty() or _says_any(row, verbs):
					pool.append(row)
	var comparison: Dictionary = reading["comparison"]
	var compare_values: Dictionary = {}
	if not comparison.is_empty():
		compare_values = {"op": str(comparison["op"])}
		if not str(comparison["value"]).is_empty():
			compare_values["value"] = str(comparison["value"])
		var compare: ACEDefinition = registry.find_definition("Core", "CompareVar")
		if compare != null and variables.is_empty():
			pool.append(_with_values(compare, compare_values, ""))
	for thing: Dictionary in variables:
		for id: String in VARIABLE_VERBS:
			var verb: ACEDefinition = registry.find_definition("Core", id)
			if verb == null:
				continue
			var entries: Array[Dictionary] = []
			entries.assign(context.get("variables", []))
			if not EventSheetVariableOwners.variables_for_verb(entries, verb.id).any(
					func(offered: Dictionary) -> bool:
						return str(offered.get("insert_text", offered.get("name", ""))) == str(thing["insert"])):
				continue
			var fill: Dictionary = {"var_name": str(thing["insert"])}
			if id == "CompareVar":
				fill.merge(compare_values)
			pool.append(_with_values(verb, fill, str(thing["insert"])))
	_add_rows_taking_a_variable(pool, reading, variables, cache)
	for idea: Dictionary in ideas:
		if str(idea["kind"]) == "key":
			for definition: ACEDefinition in (cache["every"] as Array):
				if definition.ace_type != ACEDefinition.ACEType.ACTION and _takes(definition, "key"):
					pool.append(_with_values(definition, {"key": str(idea["value"])}, ""))
					_drop(pool, definition)
		elif str(idea["kind"]) == "button":
			for definition: ACEDefinition in (cache["every"] as Array):
				if definition.ace_type != ACEDefinition.ACEType.ACTION and _takes_a_mouse_button(definition):
					pool.append(_with_values(definition, {"button": str(idea["value"])}, ""))
					_drop(pool, definition)
		elif str(idea["kind"]) == "colour":
			for definition: ACEDefinition in pool.duplicate():
				for parameter: Variant in definition.parameters:
					if parameter is Dictionary and str((parameter as Dictionary).get("hint", "")) == "color":
						pool[pool.find(definition)] = _with_values(definition,
							{str((parameter as Dictionary)["id"]): str(idea["value"])}, "")
						break
		elif str(idea["typed"]) == "mouse":
			var face: ACEDefinition = registry.find_definition("Core", "FaceTargetAtSpeed")
			if face != null:
				pool.append(_with_values(face, {"target": MOUSE_PLACE}, ""))
				_drop(pool, face)
	# "collides with enemy": a thing that is no node of the scene is a group.
	var touches: bool = false
	for idea: Dictionary in ideas:
		touches = touches or str(idea["typed"]) in TOUCH_WORDS
	if touches:
		for idea: Dictionary in ideas:
			# A "player" that is a body of the scene is a group; the word alone names no group.
			if str(idea["kind"]) != "thing" or str(idea["typed"]) in ["object", "node", "game", "mouse"] \
					or str(idea["typed"]) == "player" and not _is_area(str(context.get("host_class", ""))):
				continue
			for id: String in GROUP_TRIGGERS:
				var trigger: ACEDefinition = registry.find_definition("Core", id)
				if trigger != null:
					pool.append(_with_values(trigger, {"group": "\"%s\"" % _as_typed(str(idea["typed"]), str(reading["typed"]))}, ""))
					_drop(pool, trigger)


## A word of the sentence with the letters it was typed with: a group's name is told apart by them.
static func _as_typed(word: String, typed: String) -> String:
	var at: int = typed.findn(word)
	return word if at < 0 else typed.substr(at, word.length())


## Adds the rows that say every idea somewhere. A thing of yours and a word that names no row are not asked
## of them: "spawn goblin" lists the rows that spawn.
##
## Which rows say a word is kept while the box or the window is open: a word already typed is not asked of
## thousands of rows again on every later key.
static func _add_rows_saying_all(pool: Array, seen: Dictionary, every: Array, ideas: Array,
		cache: Dictionary) -> void:
	var asked: Array = ideas.filter(func(idea: Dictionary) -> bool:
		return not bool(idea["optional"]) and not str(idea["kind"]) in ["thing", "key", "button"])
	if asked.is_empty():
		return
	var rows: Array = every
	for idea: Dictionary in asked:
		var said: Dictionary = cache.get_or_add("said", {})
		var key: String = "%s|%s" % [idea["typed"], bool(idea.get("partial", false))]
		if said.has(key):
			var known: Dictionary = said[key]
			rows = rows.filter(func(definition: ACEDefinition) -> bool: return known.has(definition.get_instance_id()))
			continue
		var made: Dictionary = {}
		for definition: ACEDefinition in every:
			var entry: Dictionary = _entry_of(definition)
			# Every row is asked on every new word, so a plain look through its text comes before the closer one.
			if _may_say(idea, entry) and int(_level(idea, entry)["level"]) < NOWHERE:
				made[definition.get_instance_id()] = true
		said[key] = made
		rows = rows.filter(func(definition: ACEDefinition) -> bool: return made.has(definition.get_instance_id()))
	for definition: ACEDefinition in rows:
		if not seen.has(definition.get_instance_id()):
			pool.append(definition)


static func _may_say(idea: Dictionary, entry: Dictionary) -> bool:
	var blob: String = entry["blob"]
	for run: PackedStringArray in idea["alts"]:
		var holds: bool = true
		for stemmed: String in run:
			# "carried" is cut to "carry", which a help text does not hold as written.
			if not blob.contains(stemmed.trim_suffix("y")):
				holds = false
				break
		if holds:
			return true
	return bool(idea.get("partial", false)) and blob.contains(str(idea["typed"]))


static func _named_things(ideas: Array) -> Array:
	var out: Array = []
	for idea: Dictionary in ideas:
		out.append_array(idea.get("things", []))
	return out


static func _says_any(definition: ACEDefinition, ideas: Array) -> bool:
	var entry: Dictionary = _entry_of(definition)
	for idea: Dictionary in ideas:
		if int(_level(idea, entry)["level"]) < NOWHERE:
			return true
	return false


## "print score": an action whose name says every verb typed, with one field that takes a value, is offered
## with the variable in it.
static func _add_rows_taking_a_variable(pool: Array, reading: Dictionary, variables: Array, cache: Dictionary) -> void:
	if variables.size() != 1 or not (reading["values"] as PackedStringArray).is_empty() \
			or not (reading["comparison"] as Dictionary).is_empty():
		return
	var verbs: Array = (reading["ideas"] as Array).filter(func(idea: Dictionary) -> bool:
		return not idea.has("things") and not bool(idea["optional"]))
	if verbs.is_empty() or verbs.any(func(idea: Dictionary) -> bool:
			return (Words.CHANGING_WORDS["en"] as Array).has(str(idea["typed"]))):
		return
	for definition: ACEDefinition in (cache["every"] as Array):
		if definition.ace_type != ACEDefinition.ACEType.ACTION or definition.provider_id != "Core" \
				or definition.id.contains(":") or VARIABLE_VERBS.has(definition.id):
			continue
		var fields: Array = definition.parameters.filter(func(parameter: Variant) -> bool:
			return parameter is Dictionary and str((parameter as Dictionary).get("id", "")) != "target")
		if fields.size() != 1 or str((fields[0] as Dictionary).get("hint", "")) != "expression":
			continue
		var typed_verbs: Array = verbs.map(
			func(idea: Dictionary) -> String: return str(((idea["alts"] as Array)[0] as PackedStringArray)[0]))
		# The whole name is what was typed: "Print", not "Reset Style" for "reset score".
		if Array(Words.stems_of(definition.display_name)).all(func(part: String) -> bool: return typed_verbs.has(part)):
			_drop(pool, definition)
			pool.append(_with_values(definition,
				{str((fields[0] as Dictionary)["id"]): str((variables[0] as Dictionary)["insert"])}, ""))


## True for a row that takes the named variable as its value without being a variable row about it.
static func _holds_the_variable(definition: ACEDefinition, things: Array) -> bool:
	if things.any(func(thing: Dictionary) -> bool: return _is_about(definition, thing)):
		return false
	return things.any(func(thing: Dictionary) -> bool:
		return str(thing["kind"]) == "variable" and str(thing["insert"]) in _prefilled(definition).values())


static func _takes_a_mouse_button(definition: ACEDefinition) -> bool:
	for parameter: Variant in definition.parameters:
		if parameter is Dictionary and str((parameter as Dictionary).get("id", "")) == "button":
			return str((parameter as Dictionary).get("default_value", "")).begins_with("MOUSE_BUTTON")
	return false


static func _takes(definition: ACEDefinition, param_id: String) -> bool:
	for parameter: Variant in definition.parameters:
		if parameter is Dictionary and str((parameter as Dictionary).get("id", "")) == param_id:
			return true
	return false


static func _drop(pool: Array, definition: ACEDefinition) -> void:
	var at: int = pool.find(definition)
	if at >= 0:
		pool.remove_at(at)


## A copy of `definition` that opens with `fill` in its fields.
static func _with_values(definition: ACEDefinition, fill: Dictionary, about: String) -> ACEDefinition:
	var copy: ACEDefinition = definition.copy()
	var values: Dictionary = (copy.metadata.get(ACEPickerDialog.SCENE_PREFILL_META, {}) as Dictionary).duplicate()
	values.merge(fill, true)
	copy.metadata[ACEPickerDialog.SCENE_PREFILL_META] = values
	if not about.is_empty():
		copy.metadata[LABEL_META] = about
	return copy


# --- the behaviour library ----------------------------------------------------------------------------


## The library's rows that say what was typed, best first, at most LIBRARY_LIMIT: {dir, name, said, exact}.
## Only rows of a kind the window takes. `index` is EventSheetPackLibrary.search_members().
static func library_hits(reading: Dictionary, index: Array, context: Dictionary) -> Array[Dictionary]:
	var ideas: Array = (reading["ideas"] as Array).filter(func(idea: Dictionary) -> bool:
		return str(idea["kind"]) in ["word", "class", "thing"] and not bool(idea["optional"]))
	var out: Array[Dictionary] = []
	if ideas.is_empty():
		return out
	var mode: String = str(context.get("mode", "new_event"))
	var takes_object: bool = _takes_an_object(ideas)
	var particular: Array = (reading.get("left_out", []) as Array).filter(func(idea: Dictionary) -> bool:
		return not (Words.ANY_NODE["en"] as Array).has(str(idea["typed"])))
	var residue: String = str(reading["residue"])
	var residue_words: PackedStringArray = residue.split(" ", false)
	residue_words.sort()
	var scored: Array = []
	var order: int = 0
	for pack: Dictionary in index:
		# A pack's and a member's words are read once: the list is asked again on every key.
		if not pack.has("words"):
			var read_words: Dictionary = {}
			for cut: String in Words.stems_of(str(pack.get("name", ""))):
				read_words[cut] = true
			pack["words"] = read_words
		var pack_words: Dictionary = pack["words"]
		for member: Array in pack.get("members", []):
			var kind: String = str(member[1])
			if kind == "expression" or mode == "append_action" and kind != "action" \
					or mode in ["append_condition", "new_condition_event", "new_sub_condition_event"] and kind == "action":
				continue
			if member.size() < 3:
				var cuts: PackedStringArray = Words.stems_of(str(member[0]))
				var own: Dictionary = {}
				for cut: String in cuts:
					own[cut] = true
				member.append(cuts)
				member.append({"name": own, "search": pack_words, "class": {}, "help_text": "", "help": null,
					"blob": "%s %s" % [" ".join(cuts), " ".join(PackedStringArray(pack_words.keys()))]})
			var name_words: PackedStringArray = member[2]
			var entry: Dictionary = member[3]
			var said: int = 0
			var missed: int = 0
			var worst: int = IN_NAME
			for idea: Dictionary in ideas:
				var level: int = int(_level(idea, entry)["level"]) if _may_say(idea, entry) else NOWHERE
				if level <= IN_SEARCH_WORDS:
					worst = maxi(worst, level)
					said += 1 if level == IN_NAME else 0
				elif not (takes_object and str(idea["kind"]) == "thing"):
					missed += 1
			if missed > 0 or said == 0 and not pack_words.has(str((ideas[0]["alts"] as Array)[0][0])):
				continue
			var plain: PackedStringArray = name_words.duplicate()
			if not plain.is_empty() and plain[0] == "on":
				plain.remove_at(0)
			# Named exactly: the row's own name, the pack's name with it, or the pack's whole name.
			var with_pack: PackedStringArray = PackedStringArray(pack_words.keys())
			var whole_pack: PackedStringArray = with_pack.duplicate()
			whole_pack.sort()
			with_pack.append_array(plain)
			with_pack.sort()
			var by_member: bool = " ".join(plain) == residue or " ".join(name_words) == residue \
				or with_pack == residue_words
			var exact: int = 0 if by_member or whole_pack == residue_words else 1
			# Add event asks what happens: a trigger before a condition, and both before an action.
			var out_of_window: int = 0
			if mode in EVENT_MODES:
				out_of_window = 0 if kind == "trigger" else (1 if kind == "condition" else 2)
			var names_object: bool = not particular.is_empty() and particular.all(func(idea: Dictionary) -> bool:
				return Array(Words.stems_of(str(idea["typed"]))).all(
					func(part: String) -> bool: return name_words.has(part)))
			order += 1
			var other_dimension: int = int(bool(pack.get("is_3d", false)) != str(context.get("host_class", "")).ends_with("3D"))
			scored.append([0 if names_object else 1, exact, out_of_window, worst, other_dimension, maxi(plain.size() - said, 0), order,
				str(member[0]), str(pack.get("dir", "")), str(pack.get("name", "")), not by_member])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return _before(a, b))
	for item: Array in scored.slice(0, LIBRARY_LIMIT):
		out.append({"dir": item[8], "name": item[9], "said": item[7], "exact": item[1] == 0, "by_pack_alone": item[10],
			"names_object": item[0] == 0, "is_action": item[2] == 2})
	return out


## "no flashing" is a row whose own name says no.
static func _library_refuses_too(said: String, reading: Dictionary) -> bool:
	return not str(reading.get("refused", "")).is_empty() and directions().refuses_too(
		_stem_set(said), reading.get("refused", ""))


static func _stem_set(text: String) -> Dictionary:
	var out: Dictionary = {}
	for cut: String in Words.stems_of(text):
		out[cut] = true
	return out


## True when the library's best row names what was typed better than any row of the project.
static func library_leads(hits: Array[Dictionary], found: Dictionary) -> bool:
	if hits.is_empty() or bool(found.get("withheld", false)) \
			or bool((found.get("reading", {}) as Dictionary).get("negated", false)) \
				and not _library_refuses_too(str(hits[0]["said"]), found["reading"]) \
			or not directions().name_fits(str(hits[0]["said"]), found["reading"]):
		return false
	# "is moving" asks, so no action answers it, and "On Arrived" of a pack called Move To is a moment of
	# something else.
	if bool((found["reading"] as Dictionary)["is"]) and (bool(hits[0].get("is_action", false))
			or bool(hits[0].get("by_pack_alone", false)) and str(hits[0]["said"]).begins_with("On ")):
		return false
	# A variable or a node the sentence names, that the library's row says nothing about, is this project's.
	var said_there: PackedStringArray = Words.stems_of("%s %s" % [hits[0]["name"], hits[0]["said"]])
	for idea: Dictionary in (found.get("reading", {}) as Dictionary).get("ideas", []):
		if (idea.get("things", []) as Array).any(func(thing: Dictionary) -> bool: return not bool(thing.get("is_host", false))) \
				and Array(Words.stems_of(str(idea["typed"]))).any(func(part: String) -> bool: return not said_there.has(part)):
			return false
	if found.get("lead") == null or bool(hits[0].get("names_object", false)):
		return true
	# "bounce" is what the project's Bounce row does; the library's "On Bounce" is another moment of it.
	var typed_residue: String = str((found["reading"] as Dictionary)["residue"])
	var lead_words: PackedStringArray = Words.stems_of((found["lead"] as ACEDefinition).display_name)
	if str(hits[0]["said"]).begins_with("On ") and not typed_residue.begins_with("on ") \
			and not lead_words.is_empty() and lead_words[0] == typed_residue:
		return false
	# The library names it exactly and the project's own row only holds the words.
	if not bool(hits[0]["exact"]) or int((found.get("lead_rank", [0]) as Array)[0]) != WORDS:
		return false
	if not bool(hits[0].get("by_pack_alone", false)):
		return true
	var reading: Dictionary = found["reading"]
	var own: PackedStringArray = Words.stems_of((found["lead"] as ACEDefinition).display_name)
	return own.is_empty() or own[0] != str(reading["residue"]).get_slice(" ", 0)

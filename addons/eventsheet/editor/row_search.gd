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

## The section a row about a node of the scene is filed under in a search.
const GROUP_META := "eventsheet_search_group"
## What an aimed copy is called in the list, when its own name does not say what it is about.
const LABEL_META := "eventsheet_search_label"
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
static var _paren: RegEx = null
static var _bbcode: RegEx = null
## A stem -> the pattern that finds a word which could be cut to it.
static var _starts: Dictionary = {}


# --- reading what was typed ---------------------------------------------------------------------------


## The typed text as ideas. `context` gives the things of yours: "entries" (the scene's nodes), "variables"
## and "host_class". Returns {ideas, key, residue, values, comparison, read_as}.
static func read(typed: String, context: Dictionary) -> Dictionary:
	var split: Dictionary = EventSheetQuickAdd.split(typed)
	var values: PackedStringArray = split["values"]
	var text: String = " ".join(split["words"] as PackedStringArray).to_lower()
	var comparison: Dictionary = _comparison_in(text, values, context)
	if not comparison.is_empty():
		text = str(comparison["rest"])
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
	# A key by its name, when the sentence speaks of pressing one.
	var presses: bool = false
	for word: String in raw:
		presses = presses or (Words.KEY_WORDS["en"] as Array).has(word)
	if presses:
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
		# The unit of a number typed with it: "wait 1 second".
		if not values.is_empty() and word in ["second", "seconds", "sec", "secs"]:
			idea["optional"] = true
		if _names_a_class(word):
			idea["kind"] = "class"
		ideas.append(idea)
	_game_as_when(ideas)
	ideas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["at"]) < int(b["at"]))
	if not ideas.is_empty() and not typed.ends_with(" "):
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
	return {"ideas": ideas, "key": " ".join(key), "residue": " ".join(residue), "values": values,
		"comparison": comparison, "typed": typed}


## "the game starts" is about starting: beside a word for starting, "game" says when and no row need say it.
static func _game_as_when(ideas: Array[Dictionary]) -> void:
	var starts: bool = ideas.any(func(idea: Dictionary) -> bool:
		return (Words.START_WORDS["en"] as Array).any(
			func(word: String) -> bool: return Words.stem(word) == Words.stem(str(idea["typed"]))))
	for idea: Dictionary in ideas:
		if starts and str(idea["typed"]) == "game":
			idea["optional"] = true
			idea["when"] = true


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
	for variable: Dictionary in context.get("variables", []):
		out.append({"is_host": false, "kind": "variable", "name": str(variable.get("name", "")),
			"insert": str(variable.get("insert_text", variable.get("name", ""))),
			"stems": Words.stems_of(str(variable.get("name", "")))})
	for entry: Dictionary in context.get("entries", []):
		out.append({"kind": "node", "name": str(entry.get("name", "")), "entry": entry,
			"is_host": bool(entry.get("is_host", false)), "stems": Words.stems_of(str(entry.get("name", "")))})
	out = out.filter(func(thing: Dictionary) -> bool: return not (thing["stems"] as PackedStringArray).is_empty())
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var first: PackedStringArray = a["stems"]
		var second: PackedStringArray = b["stems"]
		if first.size() != second.size():
			return first.size() > second.size()
		return str(a["name"]) < str(b["name"]))
	return out


static func _find_run(tokens: PackedStringArray, run: PackedStringArray, taken: Array[bool]) -> int:
	for at: int in tokens.size() - run.size() + 1:
		var holds: bool = true
		for index: int in run.size():
			holds = holds and not taken[at + index] and tokens[at + index] == run[index]
		if holds:
			return at
	return -1


## {op, value, rest} when the sentence compares something, {} otherwise. Comparing needs something to compare
## with: a number, "zero", or a variable of yours.
static func _comparison_in(text: String, values: PackedStringArray, context: Dictionary) -> Dictionary:
	var padded: String = " %s " % text
	for pair: Array in Words.COMPARISONS["en"]:
		var phrase: String = str(pair[0])
		if not padded.contains(" %s " % phrase):
			continue
		var op: String = str(pair[1])
		var value: String = values[0] if not values.is_empty() else ""
		if op.ends_with(" 0"):
			op = op.get_slice(" ", 0)
			value = "0"
		var named: bool = false
		for variable: Dictionary in context.get("variables", []):
			named = named or padded.contains(" %s " % str(variable.get("name", "")).to_lower())
		if value.is_empty() and not named:
			continue
		return {"op": op, "value": value, "rest": padded.replace(" %s " % phrase, " ").strip_edges()}
	return {}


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
	for word: String in bare_words:
		var cut: String = Words.stem(word)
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
		if not small.has(word) and word != "x" and word != "on":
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
		"exact": " ".join(exact), "extra": extra, "phrases": phrases, "key": row_key(definition),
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
## Returns {rows, lead, read_as, ideas, lead_rank, said}. `lead` is null when no row says what was typed, and
## `said` holds the instance ids of the rows that do say it.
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
	var pool: Array = []
	var seen: Dictionary = {}
	for definition: ACEDefinition in candidates:
		pool.append(definition)
		seen[definition.get_instance_id()] = true
	for definition: ACEDefinition in every:
		if narrowed or seen.has(definition.get_instance_id()):
			continue
		if _says_all(definition, ideas):
			pool.append(definition)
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
	var takes_object: bool = _takes_an_object(ideas)
	var unknown: Dictionary = _unknown_ideas(ideas, pool) if takes_object else {}
	var said_as: Dictionary = {}
	var residue_words: PackedStringArray = str(reading["residue"]).split(" ", false)
	# One word that carries the sentence may be said any of its ways: "make invisible" is "hide".
	var carrying: Array = ideas.filter(func(idea: Dictionary) -> bool:
		return str(idea["kind"]) in ["word", "class", "thing"] and not bool(idea["optional"]))
	if carrying.size() == 1 and residue_words.size() > 0:
		for run: PackedStringArray in (carrying[0] as Dictionary)["alts"]:
			said_as[" ".join(run)] = true
	said_as[str(reading["residue"])] = true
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
		if taught == str(reading["key"]) or said_as.has(taught):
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
	var said: Dictionary = {}
	for index: int in order.size():
		var item: Dictionary = ranked[order[index]]
		var definition: ACEDefinition = item["definition"]
		rows[index] = definition
		if bool(item["says_it"]):
			said[definition.get_instance_id()] = true
		if not decided and (not allowed.is_valid() or bool(allowed.call(definition))):
			decided = true
			if bool(item["says_it"]):
				lead = definition
				lead_item = item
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
		"said": said, "reading": reading}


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


static func _takes_an_object(ideas: Array) -> bool:
	for verb: String in Words.OBJECT_TAKING["en"]:
		for idea: Dictionary in ideas:
			if Words.stem(str(idea["typed"])) == Words.stem(verb):
				return true
	return false


## A rank as one number, its parts in order of weight; each is held to the width it is given here.
const RANK_BITS: PackedInt32Array = [2, 1, 2, 3, 1, 1, 1, 2, 1, 4, 3, 1, 1, 1, 3, 4, 1, 16]


static func _packed(rank: Array) -> int:
	var out: int = 0
	for index: int in RANK_BITS.size():
		var widest: int = (1 << RANK_BITS[index]) - 1
		# The partner count is kept as a negative number, so more of it comes first.
		var part: int = widest + int(rank[index]) if index == 14 else int(rank[index])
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
	for idea: Dictionary in ideas:
		var kind: String = str(idea["kind"])
		var level: int = NOWHERE
		if idea.has("things"):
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
		elif kind == "key":
			level = IN_NAME if _prefilled(definition).has("key") else NOWHERE
		elif str(idea["typed"]) == "mouse" and str(_prefilled(definition).get("target", "")) == MOUSE_PLACE:
			level = IN_NAME
		else:
			var found: Dictionary = _level(idea, entry)
			level = int(found["level"])
			if level < NOWHERE:
				family += int(found["family"])
		if level >= IN_HELP:
			missing += 1
		else:
			worst = maxi(worst, level)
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
	var comparison: Dictionary = reading["comparison"]
	if not comparison.is_empty() and definition.id == "CompareVar":
		phrase = PHRASE
		said_all = true
		said = maxi(said, 1)
		required = maxi(required, 1)
		missing = 0
	for idea: Dictionary in ideas:
		if str(idea["kind"]) == "key" and _prefilled(definition).has("key") \
				and definition.id == "KeyEventPressed":
			phrase = EXACT
			said_all = true
			missing = 0
	var says_it: bool = named_all and (phrase != WORDS or said_all and (said > 0 or about_named and required == 0) \
		or required == 0 and about_named)
	var node_type: String = str(definition.metadata.get("node_type", "")).strip_edges()
	# A thing's name alone, in Add event, asks what happens to it: the class's own trigger says it.
	if mode_of(context) in EVENT_MODES and definition.ace_type == ACEDefinition.ACEType.TRIGGER \
			and ideas.size() == 1 and str(ideas[0]["kind"]) == "class" \
			and node_type.to_lower() == str(ideas[0]["typed"]):
		says_it = true
		phrase = mini(phrase, PHRASE)
	var object_rank: int = 3
	var host_class: String = str(context.get("host_class", "Node"))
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
	# A condition that asks the input event cannot stand under another trigger.
	if mode == "append_condition" and bool(context.get("other_trigger", false)) and reads_the_event(definition):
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
	var engine_member: int = 1 if definition.id.contains(":") else 0
	var group_word: int = 0
	if not unknown.is_empty():
		group_word = 0 if _prefilled(definition).has("group") else 1
	var featured: int = 0 if bool(definition.metadata.get("featured", false)) \
		or ACEPickerDialog.FEATURED.has("%s/%s" % [definition.provider_id, definition.id]) else 1
	return {"definition": definition, "says_it": says_it, "rank": [phrase, 0 if says_it else 1, out_of_window,
		missing, group_word, called, engine_member, object_rank, case_hit, worst, family, greyed, other_dimension,
		reflected, -partner_words,
		maxi(int(entry["extra"]) - ideas.size(), 0), featured, index]}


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
		var made: Array[ACEDefinition] = NodeRows.for_entry(node, registry)
		# The rows are this search's own copies, so what they are filed under is written once.
		for row: ACEDefinition in made:
			row.metadata[GROUP_META] = "%s  ·  %s" % [str(node.get("shown", node.get("name", ""))), str(node.get("class", ""))]
			_entry_of(row)
		cache[cache_key] = made
	return cache[cache_key]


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
					func(offered: Dictionary) -> bool: return str(offered.get("name", "")) == str(thing["name"])):
				continue
			var fill: Dictionary = {"var_name": str(thing["insert"])}
			if id == "CompareVar":
				fill.merge(compare_values)
			pool.append(_with_values(verb, fill, str(thing["name"])))
	for idea: Dictionary in ideas:
		if str(idea["kind"]) == "key":
			for definition: ACEDefinition in (cache["every"] as Array):
				if definition.ace_type != ACEDefinition.ACEType.ACTION and _takes(definition, "key"):
					pool.append(_with_values(definition, {"key": str(idea["value"])}, ""))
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
		touches = touches or str(idea["typed"]) in ["touch", "touches", "touching", "collides", "collide", "hits", "hit", "overlaps"]
	if touches:
		for idea: Dictionary in ideas:
			if str(idea["kind"]) != "thing" or str(idea["typed"]) in ["player", "object", "node", "game", "mouse"]:
				continue
			for id: String in GROUP_TRIGGERS:
				var trigger: ACEDefinition = registry.find_definition("Core", id)
				if trigger != null:
					pool.append(_with_values(trigger, {"group": "\"%s\"" % str(idea["typed"])}, ""))
					_drop(pool, trigger)


## True when a row says every idea somewhere. A thing of yours and a word that names no row are not asked of
## it: "spawn goblin" lists the rows that spawn.
static func _says_all(definition: ACEDefinition, ideas: Array) -> bool:
	var entry: Dictionary = _entry_of(definition)
	var asked: bool = false
	for idea: Dictionary in ideas:
		if bool(idea["optional"]) or str(idea["kind"]) in ["thing", "key"]:
			continue
		asked = true
		# Every row is asked on every key, so a plain look through its text comes before the closer one.
		if not _may_say(idea, entry) or int(_level(idea, entry)["level"]) >= NOWHERE:
			return false
	return asked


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
			order += 1
			var other_dimension: int = int(bool(pack.get("is_3d", false)) != str(context.get("host_class", "")).ends_with("3D"))
			scored.append([exact, out_of_window, worst, other_dimension, maxi(plain.size() - said, 0), order,
				str(member[0]), str(pack.get("dir", "")), str(pack.get("name", "")), not by_member])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return _before(a, b))
	for item: Array in scored.slice(0, LIBRARY_LIMIT):
		out.append({"dir": item[7], "name": item[8], "said": item[6], "exact": item[0] == 0, "by_pack_alone": item[9]})
	return out


## True when the library's best row names what was typed better than any row of the project.
static func library_leads(hits: Array[Dictionary], found: Dictionary) -> bool:
	if hits.is_empty():
		return false
	if found.get("lead") == null:
		return true
	# The library names it exactly and the project's own row only holds the words.
	if not bool(hits[0]["exact"]) or int((found.get("lead_rank", [0]) as Array)[0]) != WORDS:
		return false
	if not bool(hits[0].get("by_pack_alone", false)):
		return true
	var reading: Dictionary = found["reading"]
	var own: PackedStringArray = Words.stems_of((found["lead"] as ACEDefinition).display_name)
	return own.is_empty() or own[0] != str(reading["residue"]).get_slice(" ", 0)

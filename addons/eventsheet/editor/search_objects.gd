# Godot EventSheets - what an order is done to, and why nothing is added when it cannot be done.
#
# "hide the big coin" is done to the coin, "move the player to the door" to the player, with the door as the
# place to go. It is worked out from the verb, the small words between, and the things the sheet and the scene
# have, never from a list of sentences. Loaded by path when a sentence is searched.
@tool
extends RefCounted

const RowSearch := preload("res://addons/eventsheet/editor/row_search.gd")
const Words := preload("res://addons/eventsheet/editor/search_words.gd")

## Where a word of the sentence stands.
const OBJECT := 0
const ON_IT := 1
const AFTER := 2
const GOAL := 3

## What a row's code holds when it moves or turns the node it acts on.
const MOVES: PackedStringArray = ["position", "rotat", "translate(", "look_at(", "velocity", "move_", "reparent("]


## Fills "object" ({verb, words, things, goals, goal_said}) and "named_nodes", the nodes a row may act on. `words` are the
## ideas of the object that are nothing of the reader's, `things` what it names, and `goals` the nodes something
## goes to or turns to, with `goal_said` as it was typed: "to Door".
static func read_into(reading: Dictionary) -> void:
	var ideas: Array = reading["said_ideas"]
	var verb: Dictionary = {}
	var words: Array = []
	var things: Array[Array] = [[], [], [], []]
	var role: int = OBJECT
	var before_goal: String = ""
	for index: int in ideas.size():
		var idea: Dictionary = ideas[index]
		var typed: String = str(idea["typed"])
		if verb.is_empty() and not bool(idea["optional"]) and not idea.has("things"):
			verb = idea
			continue
		if idea.has("things"):
			(things[role] as Array).append_array(idea["things"])
			continue
		if verb.is_empty():
			continue
		# "turn off the lamp": the word right after the verb belongs to it.
		if int(idea["at"]) == int(verb["at"]) + 1 and typed in ["on", "off", "up", "down", "out"]:
			continue
		if typed in ["each", "every"] and words.is_empty() and (things[OBJECT] as Array).is_empty() \
				and index + 1 < ideas.size() and not (Words.TIME_UNITS["en"] as Array).has(str((ideas[index + 1] as Dictionary)["typed"])):
			words.append(idea)
			continue
		if (Words.BEFORE_A_GOAL["en"] as Array).has(typed):
			role = GOAL
			before_goal = typed
		elif typed == "on":
			role = ON_IT
		elif (Words.AFTER_THE_OBJECT["en"] as Array).has(typed):
			role = AFTER
		elif role == OBJECT and not (Words.SMALL_WORDS["en"] as Array).has(typed):
			words.append(idea)
	var is_node: Callable = func(thing: Dictionary) -> bool: return str(thing["kind"]) == "node"
	var goals: Array = (things[GOAL] as Array).filter(is_node)
	reading["object"] = {"verb": verb, "words": words, "things": things[OBJECT], "goals": goals,
		"goal_said": "" if goals.is_empty() else "%s %s" % [before_goal, (goals[0] as Dictionary)["name"]]}
	reading["named_nodes"] = []
	# What is made or shot at is a kind of thing, not that node. A node called Spawn makes nothing.
	if ideas.any(func(idea: Dictionary) -> bool:
			return not idea.has("things") and (RowSearch._means(str(idea["typed"]), "spawn")
				or RowSearch._means(str(idea["typed"]), "shoot"))):
		return
	for named: Array in things:
		reading["named_nodes"] = named.filter(is_node)
		if not (reading["named_nodes"] as Array).is_empty():
			return


## True for a row that does something else than was asked: it moves the node something is to go to, or changes
## a variable where the verb is no word for changing one ("hide coin" adds nothing to `coin`).
static func is_not_what_is_done(definition: ACEDefinition, reading: Dictionary) -> bool:
	var object: Dictionary = reading["object"]
	if RowSearch.VARIABLE_VERBS.has(definition.id):
		var verb: Dictionary = object["verb"]
		if verb.is_empty() or not (reading["comparison"] as Dictionary).is_empty():
			return false
		return done_to_no_variable(reading) or RowSearch.VARIABLE_CHANGES.has(definition.id) \
			and int(RowSearch._level(verb, RowSearch._entry_of(definition))["level"]) > RowSearch.IN_SEARCH_WORDS
	if definition.ace_type != ACEDefinition.ACEType.ACTION:
		return false
	return (object["goals"] as Array).any(func(goal: Dictionary) -> bool: return RowSearch._is_about(definition, goal)) \
		and (_moves(definition) or not _is_a_goal_only(reading))


## True beside a verb that has an opposite and changes no value: "hide", "show", "start", "close".
static func done_to_no_variable(reading: Dictionary) -> bool:
	var verb: Dictionary = (reading["object"] as Dictionary)["verb"]
	if verb.is_empty() or (Words.CHANGING_WORDS["en"] as Array).has(str(verb["typed"])) \
			or not (reading["comparison"] as Dictionary).is_empty():
		return false
	return not RowSearch.directions().sides_of(Array(Words.stems_of(str(verb["typed"])))).is_empty()


## Takes the words out of the sentence that only describe a thing named after them: "show that old coin" is
## "show coin". `said_by_a_row` answers whether some row's name says a word, which then is no description.
static func leave_descriptions_out(reading: Dictionary, said_by_a_row: Callable) -> void:
	var object: Dictionary = reading["object"]
	var things: Array = object["things"]
	if (object["verb"] as Dictionary).is_empty() or things.is_empty():
		return
	var named_at: int = int(((reading["said_ideas"] as Array).filter(
		func(idea: Dictionary) -> bool: return idea.has("things") and (idea["things"] as Array).has(things[0]))[0] as Dictionary)["at"])
	for idea: Dictionary in object["words"]:
		var typed: String = str(idea["typed"])
		if not (Words.POINTING["en"] as Array).has(typed) \
				and (str(idea["kind"]) != "word" or int(idea["at"]) > named_at or said_by_a_row.call(idea)):
			continue
		(reading["ideas"] as Array).erase(idea)
		for part: String in ["key", "residue"]:
			reading[part] = (" %s " % reading[part]).replace(" %s " % Words.stem(typed), " ").strip_edges()


static func _moves(definition: ACEDefinition) -> bool:
	var code: String = str(definition.metadata.get("codegen_template", ""))
	return Array(MOVES).any(func(part: String) -> bool: return code.contains(part))


## True when no other node is named than the one after "to": "give focus to shop".
static func _is_a_goal_only(reading: Dictionary) -> bool:
	return (reading["named_nodes"] as Array).all(func(thing: Dictionary) -> bool:
		return ((reading["object"] as Dictionary)["goals"] as Array).has(thing))


## The object of an order that nothing here is called: "old box" of "hide that old box" with no such node. ""
## when a thing of the reader's is named, when the row says the word itself, or for any other sentence.
static func missing(reading: Dictionary, definition: ACEDefinition) -> String:
	var object: Dictionary = reading.get("object", {})
	if object.is_empty() or (object["verb"] as Dictionary).is_empty() or not (object["things"] as Array).is_empty() \
			or not (reading["comparison"] as Dictionary).is_empty():
		return ""
	var verb: Dictionary = object["verb"]
	var action: String = str(verb["typed"])
	# What is made need not exist, what is touched names a group, and what is deleted is asked for elsewhere.
	if RowSearch._means(action, "spawn") or RowSearch._means(action, "shoot") or RowSearch._is_touch(Words.stem(action)) \
			or (verb["alts"] as Array).has(Words.stems_of("delete")):
		return ""
	var called: PackedStringArray = PackedStringArray()
	for idea: Dictionary in object["words"]:
		var word: String = str(idea["typed"])
		if (Words.POINTING["en"] as Array).has(word):
			continue
		if not str(idea["kind"]) in ["word", "class", "thing", "colour"] or word in ["game", "mouse", "everything"] \
				or (Words.ANY_NODE["en"] as Array).has(word) or (Words.TIME_UNITS["en"] as Array).has(word) \
				or (Words.LEADS_TO["en"] as Dictionary).has(word) or not RowSearch.directions().sides_of(Array(Words.stems_of(word))).is_empty():
			return ""
		if definition != null and (str(idea["kind"]) == "colour" and _takes_a_colour(definition) \
				or int(RowSearch._level(idea, RowSearch._entry_of(definition))["level"]) <= RowSearch.IN_CLASS):
			return ""
		called.append(word)
	return " ".join(called)


static func _takes_a_colour(definition: ACEDefinition) -> bool:
	return definition.parameters.any(func(parameter: Variant) -> bool:
		return parameter is Dictionary and str((parameter as Dictionary).get("hint", "")) == "color")


## Why the best row for an order is not added, "" when it may be. `row` is empty when none was found, which is
## only explained for a sentence that `tells`.
static func why_none(reading: Dictionary, row: Dictionary, tells: bool) -> String:
	var definition: ACEDefinition = row.get("definition")
	var object: Dictionary = reading.get("object", {})
	if object.is_empty() or (object["verb"] as Dictionary).is_empty() or definition == null and not tells \
			or int(row.get("form", 0)) >= 100:
		return ""
	if definition != null and definition.ace_type != ACEDefinition.ACEType.ACTION:
		return ""
	if definition == null or not RowSearch._takes_a_word(definition):
		var not_here: String = missing(reading, definition)
		if not not_here.is_empty():
			return not_here_said(not_here)
	var goals: Array = object["goals"]
	if definition != null and not goals.is_empty() and (_moves(definition) or not _is_a_goal_only(reading)) \
			and not goals.any(func(goal: Dictionary) -> bool:
				return not RowSearch._is_about(definition, goal) and _goes_to(definition, row["params"], goal)):
		return EventSheetL10n.translate("Nothing added: the row found has no field for \"%s\". Use Add action to pick another.") \
			% object["goal_said"]
	var unfit_for: String = _variable_it_leaves_out(reading, row)
	if unfit_for.is_empty() and definition != null and not bool(row["lead"]):
		unfit_for = RowSearch.cannot_act_on(reading, definition)
	if not unfit_for.is_empty():
		return EventSheetL10n.translate("Nothing added: that cannot be done to %s. Use Add action to pick a row for it.") % unfit_for
	return ""


## True when a field other than the node acted on holds the node something goes to.
static func _goes_to(definition: ACEDefinition, params: Dictionary, goal: Dictionary) -> bool:
	var reference: String = str((goal["entry"] as Dictionary).get("reference", ""))
	return not bool(goal["is_host"]) and not reference.is_empty() and definition.parameters.any(func(parameter: Variant) -> bool:
		if not parameter is Dictionary or str((parameter as Dictionary).get("id", "")) == "target":
			return false
		return str(params.get(str((parameter as Dictionary)["id"]), (parameter as Dictionary).get("default_value", ""))).contains(reference))


static func not_here_said(called: String) -> String:
	return EventSheetL10n.translate("Nothing added: nothing here is called %s.") % called


## The variable an order is about when the row neither takes it nor says its name: "hide score" never hides the
## sheet's own node.
static func _variable_it_leaves_out(reading: Dictionary, row: Dictionary) -> String:
	var things: Array = (reading["object"] as Dictionary)["things"]
	if things.is_empty() or not (reading["comparison"] as Dictionary).is_empty() \
			or things.any(func(thing: Dictionary) -> bool: return str(thing["kind"]) != "variable"):
		return ""
	var definition: ACEDefinition = row.get("definition")
	if definition != null:
		if definition.parameters.any(func(parameter: Variant) -> bool:
				return parameter is Dictionary and str((parameter as Dictionary).get("id", "")) != "target"):
			return ""
		var entry: Dictionary = RowSearch._entry_of(definition)
		for idea: Dictionary in reading["said_ideas"]:
			if idea.has("things") and int(RowSearch._level(idea, entry)["level"]) <= RowSearch.IN_SEARCH_WORDS:
				return ""
	return str((things[0] as Dictionary)["name"])

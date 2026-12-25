# Godot EventSheets - whether a typed sentence tells something to happen or states or asks something.
#
# "play animation walk" tells: it is an action. "player touches coin" and "animation playing" state
# something: they are a condition or an event, also while an event is selected. It is read from the words the
# search already has and from how the rows are named, never from a list of sentences. Loaded by path when a
# sentence is typed.
@tool
extends RefCounted

const Words := preload("res://addons/eventsheet/editor/search_words.gd")

const TELLS := "tells"
const SAYS := "says"
const UNCLEAR := "unclear"

## A sentence that starts with one of these asks, beside the words the search counts as asking.
const ASKING: PackedStringArray = ["while", "whenever", "once", "every", "on", "is", "are"]
## Words that only a statement or a question has.
const STATING: PackedStringArray = ["is", "are", "isn't", "aren't", "isnt", "arent", "not"]


## The verbs rows do, as stems: the first word of every action's name, filled into `into`.
static func add_verb(definition: ACEDefinition, into: Dictionary) -> void:
	if definition.ace_type == ACEDefinition.ACEType.ACTION:
		var words: PackedStringArray = Words.words_of(definition.display_name)
		if not words.is_empty():
			into[Words.stem(words[0])] = true


## The stems of the words a trigger's name says: what can happen ("timeout", "end", "enter").
static func add_happening(definition: ACEDefinition, into: Dictionary) -> void:
	if definition.ace_type == ACEDefinition.ACEType.TRIGGER:
		for cut: String in Words.stems_of(definition.display_name):
			into[cut] = true


## TELLS, SAYS or UNCLEAR. `verbs` and `happenings` are filled by the two above; `things` are the names of
## the reader's own variables and nodes, lower case, which are never read as verbs.
static func of(typed: String, verbs: Dictionary, happenings: Dictionary, things: PackedStringArray,
		comparison: bool) -> String:
	var words: PackedStringArray = PackedStringArray()
	for token: String in EventSheetQuickAdd.tokenize(typed):
		if not EventSheetQuickAdd.is_value(token):
			words.append(token.to_lower())
	if words.is_empty():
		return UNCLEAR
	var first: String = words[0]
	if ASKING.has(first) or (Words.ASKING_WORDS["en"] as Array).has(first) \
			or (Words.TEST_FIRST_WORDS["en"] as Array).has(first):
		return SAYS
	for word: String in words:
		if STATING.has(word) or (Words.TEST_WORDS["en"] as Array).has(word):
			return SAYS
	if _is_a_command(first, verbs, things):
		return TELLS
	if comparison:
		return SAYS
	for index: int in words.size():
		if _is_said_of_something(words[index], index, verbs, happenings, things):
			return SAYS
	return UNCLEAR


## True for a verb written bare at the front: "play", "destroy", "kill". A thing of yours and the things a
## sentence is usually about are a subject, and nobody can tell a thing to touch another.
static func _is_a_command(word: String, verbs: Dictionary, things: PackedStringArray) -> bool:
	if things.has(word) or (Words.THINGS["en"] as Array).has(word) or (Words.TOUCHING["en"] as Array).has(word) \
			or word.ends_with("ed") or word.ends_with("ing") and word.length() > 4 \
			or word.ends_with("s") and not word.ends_with("ss"):
		return false
	# "kill" leads to deleting, which rows do; "right" leads to "x", which they do not.
	return verbs.has(Words.stem(word)) or (Words.OBJECT_TAKING["en"] as Array).has(word) \
		or ((Words.LEADS_TO["en"] as Dictionary).get(word, []) as Array).any(
			func(target: String) -> bool: return verbs.has(Words.stem(target)))


## True for a word in the form a statement gives a verb: "playing", "entered", and after a subject "touches".
static func _is_said_of_something(word: String, index: int, verbs: Dictionary, happenings: Dictionary,
		things: PackedStringArray) -> bool:
	if things.has(word) or word in ["thing", "something", "nothing", "ceiling", "string", "spring"]:
		return false
	if word.length() > 4 and (word.ends_with("ing") or word.ends_with("ed")):
		return true
	if index == 0 and not (Words.TOUCHING["en"] as Array).any(func(verb: String) -> bool:
			return Words.stem(verb) == Words.stem(word)):
		return false
	if not word.ends_with("s") or word.ends_with("ss"):
		return false
	var cut: String = Words.stem(word)
	if verbs.has(cut) or happenings.has(cut) or (Words.OBJECT_TAKING["en"] as Array).has(word):
		return true
	return (Words.FAMILIES["en"] as Array).any(func(family: Array) -> bool:
		return family.any(func(member: String) -> bool: return Words.stem(member) == cut) \
			and family.any(func(member: String) -> bool:
				return verbs.has(Words.stem(member)) or happenings.has(Words.stem(member))))

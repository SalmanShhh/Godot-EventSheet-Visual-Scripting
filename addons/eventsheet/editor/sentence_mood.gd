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
const ASKING: PackedStringArray = ["while", "whenever", "once", "every", "on", "is", "are", "does", "did", "has", "have",
	"had", "was", "were", "can", "could", "will", "would", "should"]
## Words that only a statement or a question has.
const STATING: PackedStringArray = ["is", "are", "isn't", "aren't", "isnt", "arent", "not", "got", "gets"]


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
## the reader's own variables and `nodes` those of the scene's nodes, lower case, which are never read as what
## a sentence states. A bare verb is still an order when a node has its name.
static func of(typed: String, verbs: Dictionary, happenings: Dictionary, things: PackedStringArray,
		nodes: PackedStringArray, comparison: bool) -> String:
	var words: PackedStringArray = PackedStringArray()
	for token: String in EventSheetQuickAdd.tokenize(typed):
		if not EventSheetQuickAdd.is_value(token):
			words.append(token.to_lower())
	if words.is_empty():
		return UNCLEAR
	var first: String = words[0]
	if typed.strip_edges().ends_with("?") or first == "do" and _is_a_subject(words.slice(1), things + nodes):
		return SAYS
	if ASKING.has(first) or (Words.ASKING_WORDS["en"] as Array).has(first) \
			or (Words.TEST_FIRST_WORDS["en"] as Array).has(first):
		return SAYS
	for word: String in words:
		if STATING.has(word) or (Words.TEST_WORDS["en"] as Array).has(word):
			return SAYS
	if _says_after_a_name(typed, things + nodes):
		return SAYS
	if _is_a_command(first, verbs, things):
		return TELLS
	if comparison:
		return SAYS
	for index: int in words.size():
		if _is_said_of_something(words[index], index, verbs, happenings, things + nodes) \
				or index > 0 and _says_of_yours(words[index - 1], words[index], things + nodes):
			return SAYS
	return UNCLEAR


## True for a name of two words or more followed by a verb as a statement gives it: "start button hides" starts
## nothing. `named` holds such a name with its words apart too.
static func _says_after_a_name(typed: String, named: PackedStringArray) -> bool:
	var left: PackedStringArray = Words.words_of(typed)
	while not left.is_empty() and (Words.SMALL_WORDS["en"] as Array).has(left[0]):
		left = left.slice(1)
	var longest: int = 0
	for name: String in named:
		var size: int = name.split(" ", false).size()
		if size > longest and size > 1 and " ".join(left.slice(0, size)) == name:
			longest = size
	if longest == 0 or longest >= left.size():
		return false
	var next: String = left[longest]
	return next.length() > 3 and (_ends_as_a_statement(next) or next.ends_with("ed") or next.ends_with("ing"))


## True for a thing of the reader followed by a verb as a statement gives it: "coin disappears", whatever the verb.
static func _says_of_yours(before: String, word: String, named: PackedStringArray) -> bool:
	return word.length() > 3 and _ends_as_a_statement(word) and not named.has(word) \
		and (named.has(before) or (Words.THINGS["en"] as Array).has(before))


## True when what follows "do" is who does it: "do enemies hide" asks, and "do a flip" and "do damage" do not.
static func _is_a_subject(words: PackedStringArray, named: PackedStringArray) -> bool:
	if not words.is_empty() and (Words.SMALL_WORDS["en"] as Array).has(words[0]):
		words = words.slice(1)
	if words.size() < 2:
		return false
	for one: String in [words[0], words[0].trim_suffix("s"), words[0].trim_suffix("ies") + "y"]:
		if named.has(one) or (Words.THINGS["en"] as Array).has(one):
			return true
	return false


## True for a verb written bare at the front: "play", "destroy", "kill". A thing of yours and the things a
## sentence is usually about are a subject, and nobody can tell a thing to touch another.
static func _is_a_command(word: String, verbs: Dictionary, things: PackedStringArray) -> bool:
	if things.has(word) or (Words.THINGS["en"] as Array).has(word) or (Words.TOUCHING["en"] as Array).has(word) \
			or word.ends_with("ed") or word.ends_with("ing") and word.length() > 4 \
			or _ends_as_a_statement(word):
		return false
	# "kill" leads to deleting, which rows do; "right" leads to "x", which they do not.
	return verbs.has(Words.stem(word)) or (Words.OBJECT_TAKING["en"] as Array).has(word) \
		or _leads_to_a_verb(Words.stem(word), verbs)


## True for the stem of a word that rows say another way: "increase" is said "add".
static func _leads_to_a_verb(cut: String, verbs: Dictionary) -> bool:
	var leads: Dictionary = Words.LEADS_TO["en"]
	return leads.keys().any(func(word: String) -> bool:
		return Words.stem(word) == cut and (leads[word] as Array).any(
			func(target: String) -> bool: return verbs.has(Words.stem(target))))


## True for a word that ends as a verb does after a subject ("touches", "stops"). No verb ends like "focus",
## "canvas", "axis" or "press" there.
static func _ends_as_a_statement(word: String) -> bool:
	return word.ends_with("s") and not (word.ends_with("ss") or word.ends_with("us") or word.ends_with("as") \
		or word.ends_with("is"))


## True for a word in the form a statement gives a verb: "playing", "entered", and after a subject "touches".
static func _is_said_of_something(word: String, index: int, verbs: Dictionary, happenings: Dictionary,
		things: PackedStringArray) -> bool:
	if things.has(word) or word in ["thing", "something", "nothing", "ceiling", "string", "spring", "ghosting"]:
		return false
	if word.length() > 4 and (word.ends_with("ing") or word.ends_with("ed")):
		return true
	if index == 0 and not ((Words.TOUCHING["en"] as Array) + ["overlap"]).any(func(verb: String) -> bool:
			return Words.stem(verb) == Words.stem(word)):
		return false
	if not _ends_as_a_statement(word):
		return false
	var cut: String = Words.stem(word)
	if verbs.has(cut) or happenings.has(cut) or _leads_to_a_verb(cut, verbs) or (Words.OBJECT_TAKING["en"] as Array).has(word):
		return true
	return (Words.FAMILIES["en"] as Array).any(func(family: Array) -> bool:
		return family.any(func(member: String) -> bool: return Words.stem(member) == cut) \
			and family.any(func(member: String) -> bool:
				return verbs.has(Words.stem(member)) or happenings.has(Words.stem(member))))


## True for an order that is one word, or one word and "game": "start", "begin game". With no event selected
## it may as well be the moment that happens.
static func is_one_word(typed: String) -> bool:
	var left: Array = Array(EventSheetQuickAdd.tokenize(typed)).filter(func(token: String) -> bool:
		return token.to_lower() != "game" and not (Words.SMALL_WORDS["en"] as Array).has(token.to_lower()))
	return left.size() == 1

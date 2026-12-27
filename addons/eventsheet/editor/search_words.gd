# Godot EventSheets - the one table of words the search reads.
#
# What people type and what the rows are called are different words. Everything that joins the two is data in
# this file: words that mean the same thing (read both ways), words that only lead one way, whole phrases, what
# people call a particular row, the small words a sentence carries, and the words for comparing, colouring and pressing.
# English only for now; a language is one more entry of the tables keyed by language.
@tool
extends RefCounted

## Words a row need not have. Never "on": every trigger's name starts with it.
const SMALL_WORDS: Dictionary = {
	"en": ["the", "a", "an", "to", "my", "when", "if", "is", "are", "with", "of", "it", "its", "this", "be", "make", "then", "i", "me",
		"self", "myself", "itself", "do", "does"],
}

## The words an exact name is compared without. "to" and "of" stay: "Jump To" is not "jump".
const UNSAID_IN_A_NAME: Dictionary = {"en": ["the", "a", "an", "is", "are", "my", "x", "it", "this", "if", "when"]}

## Words and short phrases that mean the same thing, so each finds the rows of all the others. Only true
## synonyms belong here: a word that merely leads somewhere is in LEADS_TO.
const FAMILIES: Dictionary = {
	"en": [
		["delete", "destroy", "remove", "queue free"],
		["hide", "invisible"],
		["show", "visible", "appear"],
		["spawn", "instantiate", "create"],
		["touch", "hit", "collide", "collision", "overlap", "contact", "bump", "enter"],
		["die", "dies", "death", "dead", "dying"],
		["click", "press", "tap"],
		["start", "begin", "ready"],
		["restart", "reload", "reset"],
		["level", "scene", "layout"],
		["sound", "audio", "sfx"],
		["music", "song"],
		["color", "colour", "tint", "modulate"],
		["change", "set"],
		["rotate", "turn", "spin", "rotation"],
		["scale", "size", "resize"],
		["position", "location"],
		["wait", "delay"],
		["quit", "exit"],
		["follow", "chase"],
		["shoot", "fire"],
		["damage", "hurt", "harm"],
		["second", "sec"],
		["flash", "blink"],
		["print", "log"],
		["stop", "halt"],
		["floor", "ground"],
	],
}

## A word that also finds rows saying another word, and not the other way round.
const LEADS_TO: Dictionary = {
	"en": {
		"left": ["x"], "right": ["x"], "up": ["y"], "down": ["y"],
		"move": ["velocity"], "walk": ["move"],
		"increase": ["add"], "raise": ["add"], "gain": ["add"],
		"decrease": ["subtract"], "reduce": ["subtract"], "lose": ["subtract"], "lower": ["subtract"],
		"collect": ["touch"], "kill": ["delete", "destroy", "remove", "queue free"],
	},
}

## A word that also finds a row whose NAME says another word: what is shown, displayed or written is what a
## "Set" row sets. Only in the name, or every row whose id starts that way would be offered.
const LEADS_TO_NAMES: Dictionary = {"en": {"show": ["set"], "display": ["set"], "write": ["set"], "update": ["set"]}}

## Verbs whose object may be anything at all, so a word the project does not know after one of them is taken
## as what the verb is done to ("spawn goblin", "hit by a rock") and does not stop a row being offered.
const OBJECT_TAKING: Dictionary = {
	"en": ["spawn", "create", "instantiate", "delete", "destroy", "remove", "touch", "hit", "collide", "shoot", "kill", "die", "dies", "hide"],
}

## The object-taking words whose object says which row is meant: what is touched is the group a touch is from.
const TOUCHING: Dictionary = {"en": ["touch", "hit", "collide"]}

## Words that end what a verb is done to: what follows says where, when or how often.
const AFTER_THE_OBJECT: Dictionary = {
	"en": ["in", "into", "at", "on", "onto", "from", "near", "around", "behind", "above", "below", "under", "by", "for",
		"every", "each", "after", "before", "until", "while", "where"],
}

## Words before where something goes or what it turns to: "move the coin to the door".
const BEFORE_A_GOAL: Dictionary = {"en": ["to", "toward", "towards", "at", "into", "onto"]}

## Words beside a thing that only point at it or say when, and are no part of what it is called.
const POINTING: Dictionary = {
	"en": ["that", "those", "these", "all", "both", "every", "each", "our", "your", "his", "her", "their", "some", "any",
		"other", "another", "current", "now", "again", "please"],
}

## Words for any node at all: a row that says one is not about a particular thing.
const ANY_NODE: Dictionary = {"en": ["object", "node"]}

## Words that say the mouse, or a button, is meant: a key's name beside one of these is not a key, and left,
## right and middle are the mouse's buttons.
const MOUSE_WORDS: Dictionary = {"en": ["mouse", "button", "click", "clicked", "clicks", "clicking"]}

const MOUSE_BUTTONS: Dictionary = {
	"en": {"left": "MOUSE_BUTTON_LEFT", "right": "MOUSE_BUTTON_RIGHT", "middle": "MOUSE_BUTTON_MIDDLE"},
}

## Words that say a key or a button is being held, not that it was just pressed.
const HELD_WORDS: Dictionary = {"en": ["down", "held", "hold", "holding"]}

## A sentence starting with one of these asks something: it never sets a variable.
const ASKING_WORDS: Dictionary = {"en": ["if", "when"]}

## Words that make a sentence a test of something, so a box with an event selected asks for a condition
## rather than an action. "press" counts only as the first word, and "is"
## anywhere: "shop is enabled".
const TEST_WORDS: Dictionary = {"en": ["pressed", "released", "clicked", "held"]}
const TEST_FIRST_WORDS: Dictionary = {"en": ["if", "when", "is", "press"]}

## A sentence starting with one of these changes something: "=" or "is" after it compares nothing.
const CHANGING_WORDS: Dictionary = {
	"en": ["set", "add", "subtract", "change", "increase", "decrease", "raise", "reduce", "lower", "gain", "lose"],
}

## What people call one row, best name first: the words are matched like the row's own name and, typed on
## their own, put that row first. {"<provider>::<ace id>": [words]}.
const ALSO_CALLED: Dictionary = {
	"en": {
		"Core::OnProcess": ["each frame", "update"],
		"Core::LoadLayoutInBackground": ["load scene in the background", "load juice early", "load early", "preload"],
		"ScreenFx::method:add_post_effect": ["ghosting", "double vision", "drunk", "dizzy", "dazed"],
		"ScreenFx::method:pulse_post_effect": ["pulse ghosting", "pulse double vision", "ghosting", "double vision", "drunk", "dizzy", "dazed"],
	},
}

## Choices of a row's list that the row is found by: typed, the choice is made too, so "ghosting" does not add a vignette.
const FOUND_BY_CHOICE: Dictionary = {"en": ["ghosting", "double vision"]}

## Words for starting: beside one of these, "game" says when and not what.
const START_WORDS: Dictionary = {"en": ["start", "begin", "ready"]}

## Words that say which way a flip goes when it is not left to right.
const UPWARD_WORDS: Dictionary = {"en": ["vertical", "vertically", "upside", "down", "up"]}

## Things a sentence can mention that are not rows and not nodes of the scene.
const THINGS: Dictionary = {"en": ["mouse", "player", "enemy", "object", "node", "game"]}

## Words that say not, and what is left of each without it: "isn't" is "is not". Written without the apostrophe.
const NOT_WORDS: Dictionary = {
	"en": {
		"not": "", "isnt": "is", "arent": "are", "wasnt": "was", "werent": "were", "doesnt": "does", "dont": "do",
		"didnt": "did", "hasnt": "has", "havent": "have", "cant": "can", "cannot": "can", "wont": "will",
	},
}

## Words and phrases that say a thing is not to happen, or not to this one. Beside one of them no row is the
## one meant, unless its own name says it too ("No Flashing"). Comparing takes its own "no" ("no more than").
const REFUSING: Dictionary = {
	"en": ["no", "never", "avoid", "avoiding", "avoids", "prevent", "preventing", "prevents", "without", "neither", "except",
		"excluding", "all but", "everything but", "everyone but", "anything but", "other than", "apart from"],
}

## Words that join two questions: with one of them left over, a "not" may belong to either.
const JOINING_WORDS: Dictionary = {"en": ["and", "or", "but"]}

## Words that compare, by the operator they mean. Longer phrases are read first.
const COMPARISONS: Dictionary = {
	"en": [
		["or more", ">="], ["or greater", ">="], ["or higher", ">="], ["or above", ">="], ["or over", ">="],
		["or less", "<="], ["or fewer", "<="], ["or lower", "<="], ["or below", "<="], ["or under", "<="],
		["greater than or equal to", ">="], ["less than or equal to", "<="], ["at least", ">="], ["at most", "<="],
		["greater than", ">"], ["more than", ">"], ["bigger than", ">"],
		["higher than", ">"], ["less than", "<"], ["fewer than", "<"], ["lower than", "<"], ["smaller than", "<"],
		["equal to", "=="], ["equals", "=="], ["above", ">"], ["below", "<"],
		[">=", ">="], ["<=", "<="], ["!=", "!="], ["==", "=="], [">", ">"], ["<", "<"], ["=", "=="],
		["is zero", "== 0"], ["reaches zero", "== 0"],
	],
}

## Words that compare when the sentence names a variable of yours, and are otherwise a row's own words.
const COMPARISONS_OF_YOURS: Dictionary = {
	"en": [
		["faster than", ">"], ["longer than", ">"], ["older than", ">"], ["farther than", ">"], ["further than", ">"],
		["slower than", "<"], ["shorter than", "<"], ["younger than", "<"], ["closer than", "<"], ["nearer than", "<"],
	],
}

## Words that compare only right before a number or a variable: "score over 5", but "fade over 2 seconds".
const COMPARE_BEFORE_A_VALUE: Dictionary = {
	"en": {"is": "==", "over": ">", "exceeds": ">", "greater": ">", "higher": ">", "bigger": ">", "more": ">",
		"under": "<", "less": "<", "lower": "<", "smaller": "<", "fewer": "<"},
}

## Left over beside a comparison, one of these means the sentence says more than one comparison can.
const LEFT_OF_A_COMPARISON: Dictionary = {
	"en": ["no", "never", "than", "above", "below", "over", "under", "more", "less", "greater", "fewer", "higher", "lower",
		"bigger", "smaller", "least", "most"],
}

const TIME_UNITS: Dictionary = {
	"en": ["second", "seconds", "sec", "secs", "s", "ms", "millisecond", "milliseconds", "minute", "minutes", "frame", "frames"],
}

const COLOURS: Dictionary = {
	"en": {
		"red": "Color.RED", "green": "Color.GREEN", "blue": "Color.BLUE", "white": "Color.WHITE",
		"black": "Color.BLACK", "yellow": "Color.YELLOW", "orange": "Color.ORANGE", "purple": "Color.PURPLE",
	},
}

## Words that say a key is meant by the key's name beside them.
const KEY_WORDS: Dictionary = {"en": ["press", "pressed", "presses", "key", "tap"]}


const SEARCH_SYNONYMS := {
	"on start of layout": "ready",
	"start of layout": "ready",
	"start of scene": "ready",
	"every tick": "process",
	"every frame": "process",
	"every physics tick": "physics process",
	"on end of layout": "exit tree",
	"end of layout": "exit tree",
	"on destroyed": "exit tree",
	"change scene": "scene",
	"reload scene": "reload",
	# Familiar Self.* property names whose Godot spelling genuinely differs (the Self expression
	# section's alias table carries the full list; these bridge the MAIN picker's search too).
	"angle": "rotation",
	"opacity": "modulate",
	"on created": "enter tree",
	"pick": "for each",
	"for each": "pick",
	"spawn": "instantiate",
	"spawner": "instantiate",
	"create object": "instantiate",
	# The sheet's own spelling of a copy of a node already in the scene, which Godot calls Duplicate.
	"clone object": "duplicate",
	# The board words for making and keeping nodes at run time, which land on Godot's own rows. A prefab
	# is a PackedScene: made with Keep As Prefab, made into a copy with Instantiate, written with Save
	# Data Asset. Changing a node's behaviour is adding one and taking one away.
	"spawn from a prefab": "instantiate",
	"save a prefab": "save data asset",
	"has behavior": "child of type",
	"has behaviour": "child of type",
	# Several rows are called Turn Off (a light, a glow), so the phrase keeps them and also reaches the one
	# that switches a node or a behaviour off.
	"turn off": "pause node",
	"turn on": "unpause node",
	"disable behavior": "pause node",
	"disable behaviour": "pause node",
	"enable behavior": "unpause node",
	"enable behaviour": "unpause node",
	"change behavior": "behaviour",
	"change behaviour": "behaviour",
	"switch behavior": "behaviour",
	"give behavior": "behaviour",
	"destroy": "queue_free",
	"on collision": "body_entered",
	"is overlapping": "overlap",
	"set position": "position",
	"compare variable": "variable",
	# The two alias names, so the quick-add bar finds the descriptor they stand for even
	# though neither is a descriptor of its own.
	"set boolean": "set value",
	"boolean is true": "compare variable",
	"boolean is false": "compare variable",
	"wait": "timer",
	"go to layout": "scene",
	"goto layout": "scene",
	"restart layout": "reload",
	"queue free": "queue_free",
	"choose": "choose",
	"pick random": "random",
	"set text": "text",
	"play sound": "play",
	"play audio": "play",
	"flash": "flash",
	"fade": "tween",
	"animate": "tween",
	"pathfinding": "path",
	"find path": "path",
	"set invisible": "hide",
	"set visible": "show",
	"set opacity": "tint",
	"time scale": "time scale",
	"tokenat": "token",
	"zeropad": "zero pad",
	"fullscreen": "fullscreen",
	"compare two values": "compare values",
	"is between": "between",
	"key is down": "key",
	"on key pressed": "key pressed",
	"mouse button is down": "mouse button",
	"cursor": "mouse",
	"gamepad": "gamepad",
	"is in touch": "touch",
	"on any touch start": "on touch",
	"vibrate": "vibrate",
	"play music": "play file",
	"set master volume": "bus volume",
	"audio": "audio",
	"playback time": "playback position",
	# HOW TWO PICTURES MEET. Almost nobody searches for "blend mode": they search for the look they
	# want (a glow, a stain, a tint) or for the word the drawing tool they already use calls it
	# (additive, screen, multiply). All of those land on Blend As, and the strip in its own field
	# then shows what each one does - so the search only has to get the reader to the row.
	"blend mode": "blend",
	"additive": "blend",
	"glow": "blend",
	"screen": "blend",
	"multiply": "blend",
	"overlay": "blend",
	"darken": "blend",
	"lighten": "blend",
	"stain": "blend",
	# A mask is the other half of the same question, and the two words people reach for first are
	# neither of them "mask".
	"cut out": "mask",
	"cutout": "mask",
	"stencil": "mask",
	# And clipping is the one that needs no shader at all, which is why it is worth finding.
	"crop": "clip",
	"clip to shape": "clip",
	# WHAT HAPPENS TO THE WHOLE SCREEN. Nobody searches for "post effect" either: they search for the
	# thing they saw somewhere and want - a vignette, grain, scanlines, a glitch, a letterbox - and
	# every one of those is one row on the same stack. The row's own field then shows the rest of the
	# list, so the search only has to get the reader there.
	"vignette": "post effect",
	"grain": "post effect",
	"film grain": "post effect",
	"scanlines": "post effect",
	"crt": "post effect",
	"pixelate": "post effect",
	"pixellate": "post effect",
	"dither": "post effect",
	"fisheye": "post effect",
	"glitch": "post effect",
	"letterbox": "post effect",
	"colour grade": "post effect",
	"color grade": "post effect",
	"post processing": "post effect",
	"screen effect": "post effect",
	"pulse": "pulse post effect",
	# SEEING SOMETHING THROUGH A WALL. Nobody searches for "compositor" and almost nobody for
	# "outline": they search for the thing they want to happen, which is being able to see the enemy
	# behind the crate. All of these land on the rows that draw a marked group over the frame.
	"through walls": "through walls",
	"x ray": "through walls",
	"xray": "through walls",
	"see through": "through walls",
	"highlight": "outline",
	"occluded": "hidden from view",
	# A whole screen saved as one file, which people call a look, a filter or a grade.
	"looks": "look",
	"screen look": "look",
	"filter": "look",
	# The two accessibility questions, which have shipped rows already: the flashing one is the
	# built-in No Flashing pair, and the colour one is the pack's own correction.
	"reduce flashing": "no flashing",
	"photosensitive": "no flashing",
	"strobe": "no flashing",
	"colour blind": "correct colours",
	"color blind": "correct colours",
	"colourblind": "correct colours",
	"colorblind": "correct colours",
	"daltonism": "correct colours",
	# A WHOLE BEAT OF FEEDBACK. Nobody searches for "moment" either - they search for the thing that
	# just happened in their game. Each of these lands on the Moment row, whose own field then offers
	# the moments the project holds, so the search only has to get the reader there.
	"hit": "moment",
	"impact": "moment",
	"boom": "moment",
	"win": "moment",
	"danger": "moment",
	"calm": "moment",
	# AND THE SCENE CHANGE WITH SOMETHING OVER IT. People name one by the shape it makes rather than
	# by the word "transition", and all of them are the same two rows - Go To Scene With and Reload
	# Scene With - whose own field then shows the whole list of shapes.
	"transition": "scene with",
	"wipe": "scene with",
	"dissolve": "scene with",
	"iris": "scene with",
	"blinds": "scene with",
	"page curl": "scene with",
	"crossfade": "scene with",
}

## The row a WHOLE typed phrase names, "<provider>::<ace id>", for the phrases a reader brings from
## another event-sheet editor or types as Godot's own name. A whole-phrase hit outranks every row that
## only shares a word with the query: without it "go to layout" listed Change scene behind every row
## that merely held "to". Data, so the pin in the vocabulary test and the ranking read one table.
const PHRASE_FIRST := {
	"on ready": "Core::OnReady", "on start of layout": "Core::OnReady", "start of scene": "Core::OnReady",
	"on process": "Core::OnProcess", "every tick": "Core::OnProcess", "every frame": "Core::OnProcess",
	"on physics process": "Core::OnPhysicsProcess", "every physics tick": "Core::OnPhysicsProcess",
	"on enter tree": "Core::OnEnterTree", "on created": "Core::OnEnterTree",
	"on exit tree": "Core::OnExitTree", "on destroyed": "Core::OnExitTree", "on end of layout": "Core::OnExitTree",
	"change scene": "Core::ChangeScene", "go to layout": "Core::ChangeScene", "goto layout": "Core::ChangeScene",
	"reload scene": "Core::ReloadScene", "restart layout": "Core::ReloadScene",
	"queue free": "Core::QueueFree", "destroy": "Core::QueueFree",
	"instantiate": "Core::SpawnNewCopy", "spawn": "Core::SpawnNewCopy", "create object": "Core::SpawnNewCopy",
	"spawn a copy": "Core::SpawnNewCopy",
	"clone object": "Core::CloneInto",
	"set rotation": "Core::SetRotationDeg", "set angle": "Core::SetRotationDeg",
	"overlaps": "Core::OverlapsBody", "is overlapping": "Core::OverlapsBody",
	"on body entered": "Core::OnBodyEntered", "on collision with": "Core::OnCollisionWithGroup",
	"on collision": "Core::OnCollisionWithGroup",
	"pick": "Core::PickWhere",
	# Making a node from a type, and the behaviour rows: Godot's own words for it are the row names,
	# these are the other ways a reader says the same thing.
	"add node": "Core::AddNewNodeInto", "new node": "Core::AddNewNodeInto", "create node": "Core::AddNewNodeInto",
	"add object": "Core::AddNewNodeInto",
	"add behaviour": "Core::AddBehaviourInto", "add behavior": "Core::AddBehaviourInto",
	"give behavior": "Core::AddBehaviourInto", "attach behavior": "Core::AddBehaviourInto",
	"remove behaviour": "Core::RemoveBehaviour", "remove behavior": "Core::RemoveBehaviour",
	"detach behavior": "Core::RemoveBehaviour",
	"prefab": "Core::KeepAsPrefab", "make prefab": "Core::KeepAsPrefab",
	# Switching a behaviour off and on is Pause Node and Unpause Node: the process mode.
	"disable behavior": "Core::NodePause", "disable behaviour": "Core::NodePause",
	"enable behavior": "Core::NodeResume", "enable behaviour": "Core::NodeResume",
}

## A run of letters and digits, split where `CamelCase` turns: capitals before a lower-case letter start a word.
const WORD_PATTERN := "\\p{N}+[dD](?![\\p{Ll}])|\\p{Lu}*\\p{Ll}+(?:\\p{N}+(?![dD\\p{N}]))?|\\p{Lu}+\\p{N}*|\\p{Lo}+|\\p{N}+"

static var _word_pattern: RegEx = null
## Every word cut so far: the vocabulary's words are few and said by many rows.
static var _stems: Dictionary = {}
## A run of text between spaces -> its words.
static var _cuts: Dictionary = {}


## `word` cut to the part its endings share, so "touches", "touched" and "touching" are one word. The same cut
## is made on what is typed and on what a row says.
static func stem(word: String) -> String:
	var known: Variant = _stems.get(word)
	if known != null:
		return known
	var out: String = word
	if out.length() > 5 and out.ends_with("ing"):
		out = out.left(-3)
		if out.length() > 3 and out[-1] == out[-2] and not out[-1] in ["l", "s"]:
			out = out.left(-1)
	elif out.length() > 4 and out.ends_with("ied"):
		out = out.left(-3) + "y"
	elif out.length() > 4 and out.ends_with("ed"):
		out = out.left(-2)
	elif out.length() > 4 and (out.ends_with("ches") or out.ends_with("shes") or out.ends_with("sses") or out.ends_with("xes")):
		out = out.left(-2)
	elif out.length() > 3 and out.ends_with("s") and not out.ends_with("ss"):
		out = out.left(-1)
	if out.length() > 3 and out.ends_with("e"):
		out = out.left(-1)
	_stems[word] = out
	return out


## The words of a piece of text, lower case: letters and digits, with `CamelCase` and `snake_case` apart.
static func words_of(text: String) -> PackedStringArray:
	if _word_pattern == null:
		_word_pattern = RegEx.create_from_string(WORD_PATTERN)
	var out: PackedStringArray = PackedStringArray()
	# No word crosses a space, so each run between spaces is cut once and remembered.
	for chunk: String in text.split(" ", false):
		var cut: Variant = _cuts.get(chunk)
		if cut == null:
			var words: PackedStringArray = PackedStringArray()
			for found: RegExMatch in _word_pattern.search_all(chunk):
				words.append(found.get_string().to_lower())
			_cuts[chunk] = words
			cut = words
		out.append_array(cut)
	return out


static func stems_of(text: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for word: String in words_of(text):
		out.append(stem(word))
	return out

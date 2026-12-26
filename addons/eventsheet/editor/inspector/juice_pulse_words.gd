# Godot EventSheets - the words of the Pulse card that have settings of their own (editor-only, UI-free).
#
# ONE TABLE, and everything the card does about a word is read off it: the name the word is shown by, the
# settings it takes (the keys of `starts`), the numbers a card is given when the word is picked, and the words
# the Add box finds the card by. A word that joins later is one more row here (and one more field in the card
# schema if it takes a setting no word has yet); nothing below the table changes.
#
# Every other word of the card (a vignette, pixelate and the rest of the effect stack) takes an amount and a
# length, as it always has.
#
# Loaded BY PATH from the card schema, so the first open of the editor does not compile it.
@tool
extends RefCounted

const WORDS: Dictionary = {
	"blur": {"name": "Blur", "starts": {"amount": 2.0, "seconds": 0.3}},
	"directional blur": {"name": "Directional Blur", "starts": {"amount": 12.0, "angle": 30.0, "seconds": 0.25}},
	"motion blur": {"name": "Motion Blur", "starts": {"amount": 1.0, "longest": 24.0, "seconds": 0.6}},
	"radial blur": {"name": "Radial Blur", "starts": {"amount": 0.08, "from": "here", "seconds": 0.3}},
	"invert": {"name": "Invert", "starts": {"amount": 1.0, "seconds": 0.08}},
	"ghosting": {"name": "Ghosting", "starts": {"amount": 0.6, "linger": 0.45, "echo_gap": 0.1, "seconds": 3.0}},
	"double vision": {"name": "Double Vision", "starts": {"amount": 0.6, "apart": 3.0, "seconds": 3.0}}
}

## The settings that belong to one word or two and not to every word.
const OWN_SETTINGS: PackedStringArray = ["angle", "longest", "from", "linger", "echo_gap", "apart"]

## The effects of the stack the card has always reached, by the word it keeps and the name it shows.
const STACK_WORDS: Dictionary = {
	"vignette": "Vignette", "film grain": "Film grain", "scanlines": "Scanlines", "pixelate": "Pixelate",
	"colour grade": "Colour grade", "dither": "Dither", "fisheye": "Fisheye", "glitch": "Glitch",
	"letterbox": "Letterbox", "bloom": "Bloom", "saturate": "Saturate", "desaturate": "Desaturate"
}

## What the card says it does, on the Add box and over its fields.
const HELP: String = "Turns one screen effect up and lets it fall back. Needs a Screen FX layer in the scene."

## The fewest letters of an effect's name a card's line shows beside the time.
const LEAST_LETTERS: int = 3

## The settings a word of the stack takes.
const STACK_SETTINGS: PackedStringArray = ["amount", "seconds"]


## A card's word as the game reads it.
static func word_of(card: Dictionary) -> String:
	return str(card.get("effect", "")).strip_edges().to_lower()


## Whether the card's word reads the setting.
static func takes(card: Dictionary, key: String) -> bool:
	var row: Dictionary = WORDS.get(word_of(card), {}) as Dictionary
	return (row["starts"] as Dictionary).has(key) if not row.is_empty() else STACK_SETTINGS.has(key)


## The words the card's list offers: those with settings of their own first, then the stack's.
static func offered(_card: Dictionary = {}, _edited: Object = null) -> PackedStringArray:
	var made: PackedStringArray = PackedStringArray(WORDS.keys())
	made.append_array(PackedStringArray(STACK_WORDS.keys()))
	return made


## The name each offered word is shown by.
static func names() -> Dictionary:
	var made: Dictionary = STACK_WORDS.duplicate()
	for word: String in WORDS:
		made[word] = WORDS[word]["name"]
	return made


## The effect a Pulse or Hold Effect card plays, as its line names it: "" while none is picked, and a word the lists do
## not have as it was typed.
static func shown_name(card: Dictionary) -> String:
	var word: String = word_of(card)
	return EventSheetL10n.translate(str(names()[word])) if names().has(word) else str(card.get("effect", "")).strip_edges()


## Puts the effect in front of the time on a card's line: "Ghosting - 3.00 s". It asks for no more room than the time alone.
static func name_badge(badge: Label, card: Dictionary) -> void:
	var fit: Callable = _fit_badge.bind(badge)
	badge.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	badge.set_meta("effect", shown_name(card))
	badge.set_meta("time", badge.text)
	badge.set_meta("alone", shown_name(card) if str(card.get("label", "")).strip_edges().is_empty() else badge.text)
	if not badge.resized.is_connected(fit):
		badge.resized.connect(fit)
	_fit_badge(badge)


## Writes both for the room the line has now. With too little for both the name is cut and the time stays whole, and where
## not even a few letters fit beside the time only one of them is left: the name, which tells two cards apart, or the time
## on a card with a label of its own.
static func _fit_badge(badge: Label) -> void:
	var named: String = badge.get_meta("effect")
	var time: String = badge.get_meta("time")
	var font: Font = badge.get_theme_font("font")
	var font_size: int = badge.get_theme_font_size("font_size")
	var margins: float = badge.get_theme_stylebox("normal").get_minimum_size().x
	var room_for: Callable = func(words: String) -> float:
		return ceilf(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + margins
	# A Label that may cut its text asks for no room by itself, so the time's own is asked for here.
	badge.custom_minimum_size.x = maxf(badge.custom_minimum_size.x, room_for.call(time))
	var text: String = "%s - %s" % [named, time] if not named.is_empty() else time
	var kept: int = named.length()
	while kept >= LEAST_LETTERS and badge.size.x > 0.0 and room_for.call(text) > badge.size.x:
		kept -= 1
		text = "%s… %s" % [named.left(kept).strip_edges(), time] if kept >= LEAST_LETTERS else str(badge.get_meta("alone"))
	badge.text = text


## What else changes when a word is picked: a word with settings starts on its own numbers, and going back from
## one to a word of the stack puts the two shared numbers back, since 12 pixels is not an amount of vignette.
static func picked(card: Dictionary, _edited: Object, chosen: String) -> Dictionary:
	if WORDS.has(chosen):
		return (WORDS[chosen]["starts"] as Dictionary).duplicate()
	for key: String in OWN_SETTINGS:
		if card.has(key):
			return {"amount": 1.0, "seconds": 0.0}
	for word: String in WORDS:
		if is_equal_approx(float(card.get("amount", 1.0)), float(WORDS[word]["starts"]["amount"])) \
				and is_equal_approx(float(card.get("seconds", 0.0)), float(WORDS[word]["starts"]["seconds"])):
			return {"amount": 1.0, "seconds": 0.0}
	return {}


## The words the Add box finds the card by, in English and as the editor's language shows them.
static func search_words() -> PackedStringArray:
	var made: PackedStringArray = PackedStringArray()
	var shown_by: Dictionary = names()
	for word: String in offered():
		made.append(word)
		var shown: String = EventSheetL10n.translate(str(shown_by[word]))
		if shown.to_lower() != word:
			made.append(shown)
	return made


## The card's own fields, in the order they are drawn, around the amount and seconds fields it already had.
## `amount` and `seconds` are those two, as the pack's step verb describes them.
static func fields(amount: Dictionary, seconds: Dictionary) -> Array:
	var made: Array = [
		{"key": "effect", "label": "Effect", "drawer": "choices", "choices": offered, "names": names(), "also": picked,
			"empty": "Pick an effect", "help": "Which screen effect to flash up. Each shows only the settings it takes."},
		amount,
		{"key": "angle", "label": "Angle", "drawer": "num", "unset": 30.0, "suffix": "degrees",
			"help": "The way the smear runs. 0 is level, 90 is straight down."},
		{"key": "longest", "label": "Longest", "drawer": "num", "unset": 24.0, "suffix": "px",
			"help": "The longest the smear gets, however fast the camera moves."},
		{"key": "from", "label": "From", "drawer": "options:here=This object,middle=Middle of the screen", "unset": "here",
			"help": "The point the blur rushes out from."},
		{"key": "linger", "label": "Linger", "drawer": "num", "unset": 0.45, "suffix": "s",
			"help": "Seconds until an old picture is nearly gone."},
		{"key": "echo_gap", "label": "Echo gap", "drawer": "num", "unset": 0.1, "suffix": "s",
			"help": "Seconds between two old pictures, 0.05 to 0.2. Longer leaves fewer and clearer copies."},
		{"key": "apart", "label": "Apart", "drawer": "num", "unset": 3.0, "suffix": "%",
			"help": "How far apart the two copies are, in percent of the screen width."},
		seconds
	]
	amount["help"] = "How strong. Blur 0 to 6, directional blur in pixels, motion blur and invert 1 for full, radial blur about 0.1, the others 0 to 1."
	for field: Dictionary in made:
		var key: String = str(field["key"])
		if key != "effect":
			field["visible_when"] = func(card: Dictionary) -> bool: return takes(card, key)
	return made

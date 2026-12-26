# Pack builder - juice_card_kinds (one typed card class for each kind of juice card; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")

## Where the classes land: a folder of their own inside the Juice pack.
const FOLDER: String = "res://eventsheet_addons/juice/card_kinds/"

## What a word a card class cannot be named by is called in the class instead (a GDScript keyword, a word the base card
## already holds, a name of one of GDScript's own functions, or a name the sheet's picker already uses for another thing). The
## step keeps its own word.
const VAR_NAMES: Dictionary = {"signal": "signal_name", "player": "other_player", "ease": "easing", "process": "stops_scripts"}

## The words of the older step shape that every card may carry, whether or not its kind reads them.
const LEGACY_WORDS: PackedStringArray = ["amount", "effect", "seconds"]

## The drawers that hold nothing: a sentence under a field, or a button.
const NOT_DATA: PackedStringArray = ["note", "custom"]

## The words about the fields that the kinds do not carry: what a missing word plays as, a brief sentence for each, the
## words written together. The card editor reads the same file, so nothing here is kept twice.
const NOTES_PATH: String = "res://addons/eventsheet/editor/inspector/juice_card_notes.gd"


static func build() -> bool:
	var built: bool = true
	for entry: Variant in EventSheetFeedbackCardSchema.schema().get("kinds", []):
		built = _build_kind(str((entry as Dictionary).get("kind", "")), entry as Dictionary) and built
	return built


static func class_of(kind: String) -> String:
	var name: String = "Juice"
	for word: String in kind.split("_"):
		name += word.capitalize()
	return name + "Card"


static func _build_kind(kind: String, entry: Dictionary) -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "JuiceCard"
	sheet.custom_class_name = class_of(kind)
	sheet.class_description = _one_line(str(entry.get("help", "")))
	sheet.custom_class_icon = "res://eventsheet_addons/juice/icon.svg"
	# The editor reads a card (to draw its fields and to turn a list over), and a script that has not been told it may run in
	# the editor is only a placeholder there.
	sheet.tool_mode = true
	var body: RawCodeRow = RawCodeRow.new()
	body.code = "\n".join(_lines(kind, entry))
	sheet.events.append(body)
	var file_name: String = "juice_%s_card" % kind
	return Lib.save_pack(sheet, FOLDER + file_name)


static func _one_line(text: String) -> String:
	return text.replace("\n", " ").strip_edges()


static func _fields_of(entry: Dictionary) -> Array:
	var kept: Array = []
	for field: Variant in entry.get("fields", []):
		var drawer: String = str((field as Dictionary).get("drawer", ""))
		if not NOT_DATA.has(drawer.get_slice(":", 0)):
			kept.append(field)
	return kept


static func _var_of(key: String) -> String:
	return str(VAR_NAMES.get(key, key))


static func _lines(kind: String, entry: Dictionary) -> PackedStringArray:
	var notes: GDScript = load(NOTES_PATH)
	var together: Variant = (notes.get_script_constant_map().get("TOGETHER", {}) as Dictionary).get(kind, [])
	var groups: Array = together if together is Array else [together]
	var defaults: Dictionary = entry.get("defaults", {}) as Dictionary
	var out: PackedStringArray = PackedStringArray()
	var keys: PackedStringArray = PackedStringArray()
	var absent: PackedStringArray = PackedStringArray()
	var to_lines: Dictionary = {}
	var from_lines: PackedStringArray = PackedStringArray()
	var header: PackedStringArray = PackedStringArray()
	var fields: PackedStringArray = PackedStringArray()
	var differs: Dictionary = {}
	for field: Variant in _fields_of(entry):
		var spec: Dictionary = _spec(kind, field as Dictionary, defaults)
		if spec.is_empty():
			continue
		var key: String = str(spec["key"])
		keys.append(key)
		header.append_array(spec.get("header", PackedStringArray()))
		fields.append_array(spec["export"])
		to_lines[key] = str(spec["to"])
		from_lines.append(str(spec["from"]))
		if spec.has("absent"):
			absent.append("\"%s\": %s" % [key, spec["absent"]])
		differs[key] = str(spec.get("differs", ""))
	# The three words every plain step of the older shape carries (amount, effect, seconds) even where the kind reads none of them
	# (a Pause written with an amount). Each one this kind has no field for is kept, unread, so turning a list over loses nothing.
	var carried: PackedStringArray = PackedStringArray()
	for word: String in LEGACY_WORDS:
		if not keys.has(word):
			carried.append(word)
	out.append_array(header)
	out.append("## The words this card keeps in a list saved as plain steps, besides its name and its timing.")
	out.append("const KEYS: PackedStringArray = [%s]" % ", ".join(_quoted(keys)))
	out.append("## What each word plays as when a saved step leaves it out. Not the numbers a new card starts with.")
	out.append("const ABSENT: Dictionary = {%s}" % ", ".join(absent))
	out.append("")
	out.append_array(fields)
	if not carried.is_empty():
		out.append("## Words an older list may hold on this card that it does not read (%s), kept as they were so nothing is lost." % ", ".join(carried))
		out.append("@export_storage var unread: Dictionary = {}:")
		out.append("\tset(value):")
		out.append("\t\tunread = value")
		out.append("\t\temit_changed()")
	out.append("")
	out.append("## The plain step this card stands for, the form every list can hold and the Juice Player plays.")
	out.append("func to_step() -> Dictionary:")
	out.append("\tvar step: Dictionary = {\"verb\": \"%s\"}" % kind)
	for key: String in keys:
		if not groups.any(func(group: Dictionary) -> bool: return (group["keys"] as Array).has(key)):
			out.append("\t" + str(to_lines[key]).replace("\n", "\n\t"))
	for group: Dictionary in groups:
		# The player reads a card that holds any of these words differently from one that holds none, so they are written
		# only when the card says something the plain form does not.
		var tests: PackedStringArray = PackedStringArray()
		for key: String in keys:
			if (group["keys"] as Array).has(key):
				tests.append(str(differs[key]))
		if not str(group.get("also", "")).is_empty():
			tests.append(str(group["also"]))
		out.append("\tif %s:" % " or ".join(tests))
		for key: String in keys:
			if (group["keys"] as Array).has(key):
				out.append("\t\t" + str(to_lines[key]).replace("\n", "\n\t\t"))
	if not carried.is_empty():
		out.append("\tstep.merge(unread)")
	out.append("\treturn step")
	out.append("")
	out.append("## The card a plain step stands for. A word the step leaves out is given what it plays as, not what a new card starts with.")
	out.append("static func from_step(step: Dictionary) -> %s:" % class_of(kind))
	out.append("\tvar card: %s = %s.new()" % [class_of(kind), class_of(kind)])
	for line: String in from_lines:
		out.append("\t" + line)
	for word: String in carried:
		out.append("\tif step.has(\"%s\"):" % word)
		out.append("\t\tcard.unread[\"%s\"] = step[\"%s\"]" % [word, word])
	out.append("\treturn card")
	out.append("")
	out.append("## Plays the card through the Juice Player it is set on, the same way the list does.")
	out.append("func play(_target: Node, strength: float) -> void:")
	out.append("\tif player != null and player.has_method(\"play_card\"):")
	out.append("\t\tplayer.call(\"play_card\", self, strength)")
	return out


## The export block, the step line each way, the enum above it, what a missing word plays as, and the test "this word is not
## what a missing word plays as", for one field. {} for a drawer this builder does not write yet.
static func _spec(kind: String, field: Dictionary, defaults: Dictionary) -> Dictionary:
	var key: String = str(field.get("key", ""))
	var name: String = _var_of(key)
	var drawer: String = str(field.get("drawer", ""))
	var base: String = drawer.get_slice(":", 0)
	var optional: bool = bool(field.get("optional", false))
	var plain: Variant = field.get("unset")
	var start: Variant = defaults.get(key, field.get("default", plain))
	var doc: String = _one_line(str(field.get("help", ""))) if not str(field.get("help", "")).is_empty() else _sentence(field)
	var out: Dictionary = {"key": key, "header": PackedStringArray()}
	var line: String = ""
	var set_by: String = ":\n\tset(value):\n\t\t%s = value\n\t\temit_changed()" % name
	var export: PackedStringArray = PackedStringArray(["## " + doc])
	var step_get: String = "step.get(\"%s\"" % key
	match base:
		"num", "spread", "unit":
			var number: float = float(start if start != null else 0.0)
			var zero: float = float(plain if plain != null else 0.0)
			if base == "unit":
				line = "@export_range(0.0, 10.0, 0.01, \"or_greater\", \"suffix:s\") var %s: float = %s" % [name, _number(number)]
			elif str(field.get("suffix", "")).is_empty() or str(field.get("suffix", "")).contains(" "):
				line = "@export var %s: float = %s" % [name, _number(number)]
			else:
				line = "@export_custom(PROPERTY_HINT_NONE, \"suffix:%s\") var %s: float = %s" % [str(field.get("suffix", "")), name, _number(number)]
			if optional:
				line = "@export var %s: Variant = null" % name
				out["to"] = "if %s != null:\n\tstep[\"%s\"] = %s" % [name, key, name]
				out["from"] = "card.%s = step.get(\"%s\")" % [name, key]
				out["differs"] = "%s != null" % name
			else:
				out["to"] = "step[\"%s\"] = %s" % [key, name]
				out["from"] = "card.%s = float(%s, %s))" % [name, step_get, _number(zero)]
				out["absent"] = _number(zero)
				out["differs"] = "not is_equal_approx(%s, %s)" % [name, _number(zero)]
		"int", "layer_pick":
			var whole: int = int(start if start != null else 0)
			var zero_int: int = int(plain if plain != null else 0)
			if base == "layer_pick":
				line = "@export_range(1, 32, 1) var %s: int = %d" % [name, whole]
			elif str(field.get("range", "")).contains(","):
				var bounds: PackedStringArray = str(field.get("range", "")).split(",")
				line = "@export_range(%d, %d, 1) var %s: int = %d" % [int(bounds[0]), int(bounds[1]), name, whole]
			else:
				line = "@export var %s: int = %d" % [name, whole]
			out["to"] = "step[\"%s\"] = %s" % [key, name]
			out["from"] = "card.%s = int(%s, %d))" % [name, step_get, zero_int]
			out["absent"] = str(zero_int)
			out["differs"] = "%s != %d" % [name, zero_int]
		"bool":
			var on: bool = bool(start if start != null else false)
			line = "@export var %s: bool = %s" % [name, str(on).to_lower()]
			var zero_bool: bool = bool(plain if plain != null else false)
			out["to"] = "step[\"%s\"] = %s" % [key, name]
			out["from"] = "card.%s = bool(%s, %s))" % [name, step_get, str(zero_bool).to_lower()]
			out["absent"] = str(zero_bool).to_lower()
			out["differs"] = "%s != %s" % [name, str(zero_bool).to_lower()]
		"text", "bus", "above", "choices", "property", "arguments_text":
			line = "@export var %s: String = \"%s\"" % [name, str(start if start != null else "")]
			var zero_text: String = str(plain if plain != null else "")
			out["to"] = "step[\"%s\"] = %s" % [key, name]
			out["from"] = "card.%s = str(%s, \"%s\"))" % [name, step_get, zero_text]
			out["absent"] = "\"%s\"" % zero_text
			out["differs"] = "%s != \"%s\"" % [name, zero_text]
		"node":
			var types: PackedStringArray = PackedStringArray()
			for type_name: Variant in field.get("types", []):
				types.append("\"%s\"" % str(type_name))
			line = "@export_node_path(%s) var %s: NodePath = NodePath()" % [", ".join(types), name]
			out["to"] = "step[\"%s\"] = %s" % [key, name]
			out["from"] = "card.%s = NodePath(str(%s, \"\")))" % [name, step_get]
			out["absent"] = "\"\""
			out["differs"] = "not %s.is_empty()" % name
		"typed", "from":
			line = "@export var %s: Variant = null" % name
			out["to"] = "if %s != null:\n\tstep[\"%s\"] = %s" % [name, key, name]
			out["from"] = "card.%s = step.get(\"%s\")" % [name, key]
			out["differs"] = "%s != null" % name
		"optional", "optional_color":
			line = "@export var %s: Variant = null" % name
			out["to"] = "if %s != null:\n\tstep[\"%s\"] = %s" % [name, key, name]
			out["from"] = "card.%s = step.get(\"%s\")" % [name, key]
			out["differs"] = "%s != null" % name
		"color_button":
			var colour: Color = start as Color if start is Color else Color(1, 1, 1, 1)
			line = "@export var %s: Color = %s" % [name, _colour(colour)]
			var zero_colour: Color = plain as Color if plain is Color else colour
			out["to"] = "step[\"%s\"] = %s" % [key, name]
			out["from"] = "card.%s = (step.get(\"%s\", %s) as Color) if step.get(\"%s\", %s) is Color else Color(str(step.get(\"%s\", %s)))" % [name, key, _colour(zero_colour), key, _colour(zero_colour), key, _colour(zero_colour)]
			out["absent"] = _colour(zero_colour)
			out["differs"] = "%s != %s" % [name, _colour(zero_colour)]
		"arguments":
			line = "@export var %s: Array = []" % name
			out["to"] = "step[\"%s\"] = %s.duplicate()" % [key, name]
			out["from"] = "card.%s = (step.get(\"%s\", []) as Array).duplicate() if step.get(\"%s\", []) is Array else []" % [name, key, key]
			out["absent"] = "[]"
			out["differs"] = "not %s.is_empty()" % name
		"resource":
			var type_name: String = drawer.get_slice(":", 1)
			line = "@export var %s: %s = null" % [name, type_name]
			# A file the card points at is written as its path; one made inside the card (or inside the file the card sits in) has no
			# file of its own, so it is written as itself.
			out["to"] = "if %s != null:\n\tif not %s.resource_path.is_empty() and not %s.resource_path.contains(\"::\"):\n\t\tstep[\"%s\"] = %s.resource_path\n\telse:\n\t\tstep[\"%s\"] = %s\nelse:\n\tstep[\"%s\"] = \"\"" % [name, name, name, key, name, key, name, key]
			out["from"] = "card.%s = (step.get(\"%s\") as %s) if step.get(\"%s\") is %s else (load(str(step.get(\"%s\", \"\"))) as %s if ResourceLoader.exists(str(step.get(\"%s\", \"\"))) else null)" % [name, key, type_name, key, type_name, key, type_name, key]
			out["absent"] = "\"\""
			out["differs"] = "%s != null" % name
		"options":
			var words: PackedStringArray = PackedStringArray()
			var members: PackedStringArray = PackedStringArray()
			for pair: String in drawer.trim_prefix("options:").split(","):
				words.append(pair.get_slice("=", 0))
				members.append(_member_of(pair.get_slice("=", 1) if pair.contains("=") else pair.get_slice("=", 0), members))
			# Named after the card (JuiceTweenPropertyEase): Godot reads a type as a game's autoload before it looks for the
			# enum of the script, so an enum called plain Ease would stop the card from loading beside an autoload called Ease.
			var enum_name: String = class_of(kind).trim_suffix("Card") + key.capitalize().replace(" ", "")
			var header: PackedStringArray = PackedStringArray(["## The choices of %s." % key.replace("_", " "), "enum %s { %s }" % [enum_name, ", ".join(members)],
				"const _%s_WORDS: PackedStringArray = [%s]" % [key.to_upper(), ", ".join(_quoted(words))], ""])
			out["header"] = header
			var at: int = maxi(words.find(str(start)), 0)
			line = "@export var %s: %s = %s.%s" % [name, enum_name, enum_name, members[at]]
			var zero_word: String = str(plain if plain != null else words[0])
			out["to"] = "step[\"%s\"] = _%s_WORDS[%s]" % [key, key.to_upper(), name]
			out["from"] = "card.%s = maxi(_%s_WORDS.find(str(%s, \"%s\"))), 0) as %s" % [name, key.to_upper(), step_get, zero_word, enum_name]
			out["absent"] = "\"%s\"" % zero_word
			out["differs"] = "_%s_WORDS[%s] != \"%s\"" % [key.to_upper(), name, zero_word]
		_:
			push_error("juice_card_kinds: the %s card has a field (%s) with a drawer (%s) this builder does not write yet" % [kind, key, drawer])
			return {}
	export.append(line + set_by)
	out["export"] = export
	return out


## The name of an enum member for a choice: its words in capitals, joined by underscores, and never repeating one.
static func _member_of(label: String, taken: PackedStringArray) -> String:
	var made: String = ""
	for character: String in label.to_upper():
		made += character if (character >= "A" and character <= "Z") or (character >= "0" and character <= "9") else "_"
	while made.contains("__"):
		made = made.replace("__", "_")
	made = made.strip_edges().trim_prefix("_").trim_suffix("_")
	if made.is_empty() or (made[0] >= "0" and made[0] <= "9"):
		made = "N" + made
	var unique: String = made
	var count: int = 2
	while taken.has(unique):
		unique = "%s_%d" % [made, count]
		count += 1
	return unique


static func _colour(value: Color) -> String:
	return "Color(%s, %s, %s, %s)" % [_number(value.r), _number(value.g), _number(value.b), _number(value.a)]


static func _sentence(field: Dictionary) -> String:
	var label: String = str(field.get("label", field.get("key", ""))).strip_edges()
	return "%s." % label.capitalize() if not label.is_empty() else "The setting."


static func _number(value: float) -> String:
	var text: String = str(snappedf(value, 0.0001))
	return text if text.contains(".") or text.contains("e") else text + ".0"


static func _quoted(words: PackedStringArray) -> PackedStringArray:
	var made: PackedStringArray = PackedStringArray()
	for word: String in words:
		made.append("\"%s\"" % word)
	return made

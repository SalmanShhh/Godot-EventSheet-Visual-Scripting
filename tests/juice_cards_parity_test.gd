# Godot EventSheets - a juice card turned into a typed card plays exactly as the step it came from.
#
# For each of the sixty-one kinds, a step with every word missing, a step with every word set and a step with each single word
# missing in turn is played two ways by a Juice Player whose every effect is a recording: as the plain step (the way a list kept
# the older way plays) and as the step its typed card writes back (the way a typed list plays). The two recordings have to be
# the same text, call for call and number for number, with the same random seed. A word a card leaves out plays as something,
# and this is the test that says it plays as the same thing in both forms.
@tool
class_name JuiceCardsParityTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "juice_cards_parity_test"
const CONVERSION := "res://addons/eventforge/juice_cards_conversion.gd"
const PLAYER := "res://eventsheet_addons/juice/juice_player.gd"
const RUNNER := "res://eventsheet_addons/juice/moment_runner.gd"
## The functions that are Godot's own hooks: they stay as they are.
const HOOKS: PackedStringArray = ["_ready", "_process", "_physics_process", "_input", "_unhandled_input", "_exit_tree",
	"_enter_tree", "_notification", "_init", "_validate_property", "_get_configuration_warnings", "_get", "_set", "_get_property_list",
	"_to_string", "_draw", "_cards_replaced", "_cards_changed"]
## The answers a recording gives where an empty one would stop the reader that asked.
const SPECIAL_RETURNS: Dictionary = {"_screen_origin": "[Vector2(0.5, 0.5), true]"}


static func run() -> bool:
	var script: GDScript = _recording_script()
	if script == null:
		return SUPPORT.check(NAME, "the recording player compiles", false, true)
	var passed: bool = true
	var rows: Array = []
	var kinds: Array = EventSheetFeedbackCardSchema.schema().get("kinds", []) as Array
	rows.append(["all sixty-one kinds are written", kinds.size(), 61])
	var failures: PackedStringArray = PackedStringArray()
	var plays: int = 0
	for entry: Variant in kinds:
		var kind: Dictionary = entry as Dictionary
		var word: String = str(kind.get("kind", ""))
		for step: Dictionary in _variants(kind):
			plays += 1
			var made: Resource = load(CONVERSION).call("card_for", step) as Resource
			var why: String = str(load(CONVERSION).call("why_not", step, made, 1))
			if not why.is_empty():
				# The one list a card cannot hold whole, and says so: a shake with seconds and no fade or curve shakes and settles by
				# itself whatever its seconds say, and a shake card with seconds is a timed one.
				var known: bool = word == "shake" and why.contains("settles by itself") and float(step.get("seconds", 0.0)) > 0.0 and not step.has("fade_in") and not step.has("fade_out") and not step.has("curve")
				if not known:
					failures.append("%s %s: %s" % [word, str(step.keys()), why])
				continue
			var before: String = _record(script, step)
			var after: String = _record(script, load(RUNNER).call("step_of_card", made) as Dictionary)
			if before != after:
				failures.append("%s %s plays differently:\n  plain: %s\n  typed: %s" % [word, str(step.keys()), before.left(400), after.left(400)])
	rows.append(["every variant plays the same in both forms (%d plays)" % plays, failures, PackedStringArray()])
	passed = SUPPORT.pins(NAME, rows) and passed
	return passed


## The steps tried for one kind: nothing but the verb, every word set, and every word missing in turn.
static func _variants(kind: Dictionary) -> Array[Dictionary]:
	var word: String = str(kind.get("kind", ""))
	var full: Dictionary = {"verb": word}
	for field: Variant in kind.get("fields", []):
		var entry: Dictionary = field as Dictionary
		var drawer: String = str(entry.get("drawer", ""))
		if drawer.begins_with("note") or drawer.begins_with("custom") or str(entry.get("key", "")).is_empty():
			continue
		var sample: Variant = _sample(entry)
		if sample != null:
			full[str(entry["key"])] = sample
	# The older step shape: amount, effect and seconds on every card, read by the kind or not.
	var made: Array[Dictionary] = [{"verb": word}, full, {"verb": word, "amount": 0.5, "effect": "legacy", "seconds": 0.25}]
	for key: Variant in full.keys():
		if str(key) != "verb":
			var minus: Dictionary = full.duplicate()
			minus.erase(key)
			made.append(minus)
	return made


## A value for a field that is not what a missing word plays as, so a card that left it out plays differently from one that
## says it.
static func _sample(field: Dictionary) -> Variant:
	var drawer: String = str(field.get("drawer", ""))
	var base: String = drawer.get_slice(":", 0)
	var plain: Variant = field.get("unset", field.get("default"))
	match base:
		"num", "spread", "unit":
			return 0.37 if not (plain is float and is_equal_approx(plain, 0.37)) else 0.41
		"int":
			return 3
		"layer_pick":
			return 3
		"bool":
			return not bool(plain if plain != null else false)
		"options":
			var words: PackedStringArray = PackedStringArray()
			for pair: String in drawer.trim_prefix("options:").split(","):
				words.append(pair.get_slice("=", 0))
			return words[1] if words.size() > 1 and str(plain) == words[0] else words[0]
		"node":
			return NodePath("Sample/Path")
		"text", "bus", "above", "choices", "property":
			return "sample_text"
		"typed", "from", "optional":
			return 1.5
		"optional_color", "color_button":
			return Color(0.1, 0.2, 0.3, 1.0)
		"arguments":
			return [1, "a"]
	return null


## One play of one step by the recording player, as the text of everything it did.
static func _record(script: GDScript, step: Dictionary) -> String:
	var player: Node = script.new() as Node
	var log: Array = []
	player.set_meta("log", log)
	var scene: Node2D = Node2D.new()
	scene.add_child(player)
	player.set("host", scene)
	seed(7)
	player.call("_do_step", step.duplicate(true), 0.8, false)
	scene.free()
	return "\n".join(PackedStringArray(log))


## A Juice Player that records every call that would reach the world instead of making it: each method that takes no card is
## replaced by one that writes its name and its words to a log and answers with an empty value; the readers that take a card
## stay as they are, so what they read from the card is what the recording shows.
static func _recording_script() -> GDScript:
	var base: GDScript = load(PLAYER) as GDScript
	var source: PackedStringArray = PackedStringArray(["extends \"%s\"" % PLAYER, ""])
	source.append_array(PackedStringArray([
		"func _rec(what: String, words: Array) -> void:",
		"\tif has_meta(\"log\"):",
		"\t\t(get_meta(\"log\") as Array).append(what + \" \" + _fmt(words))",
		"",
		"func _fmt(value: Variant) -> String:",
		"\tif value is float:",
		"\t\treturn str(snappedf(value, 0.00001))",
		"\tif value is Array:",
		"\t\tvar parts: PackedStringArray = PackedStringArray()",
		"\t\tfor item: Variant in value as Array:",
		"\t\t\tparts.append(_fmt(item))",
		"\t\treturn \"[\" + \", \".join(parts) + \"]\"",
		"\tif value is Dictionary:",
		"\t\tvar keys: Array = (value as Dictionary).keys()",
		"\t\tkeys.sort()",
		"\t\tvar pairs: PackedStringArray = PackedStringArray()",
		"\t\tfor key: Variant in keys:",
		"\t\t\t# A word that holds nothing reads as a word that is missing, everywhere the player reads a card.",
		"\t\t\tvar held: Variant = (value as Dictionary)[key]",
		"\t\t\tif (held is String and (held as String).is_empty()) or (held is NodePath and (held as NodePath).is_empty()):",
		"\t\t\t\tcontinue",
		"\t\t\tpairs.append(str(key) + \": \" + _fmt(held))",
		"\t\treturn \"{\" + \", \".join(pairs) + \"}\"",
		"\tif value is Object and value != null:",
		"\t\treturn \"<%s>\" % (value as Object).get_class()",
		"\treturn str(value)",
		"",
		"var _recorder: Node = null",
		"func _juice() -> Node:",
		"\treturn _juice_quiet()",
		"func _juice_quiet() -> Node:",
		"\tif _recorder == null:",
		"\t\t_recorder = load(\"%s\").new() as Node" % "res://tests/fixtures/juice_recorder.gd",
		"\t\t_recorder.set(\"owner_player\", self)",
		"\treturn _recorder",
		""]))
	for method: Dictionary in base.get_script_method_list():
		var name: String = str(method.get("name", ""))
		if name.begins_with("@") or HOOKS.has(name) or int(method.get("flags", 0)) & METHOD_FLAG_STATIC or name == "_juice" or name == "_juice_quiet":
			continue
		var takes_card: bool = false
		var signature: PackedStringArray = PackedStringArray()
		var words: PackedStringArray = PackedStringArray()
		var defaults: Array = method.get("default_args", []) as Array
		var args: Array = method.get("args", []) as Array
		var first_default: int = args.size() - defaults.size()
		for index: int in args.size():
			var arg: Dictionary = args[index] as Dictionary
			if str(arg.get("name", "")) == "card":
				takes_card = true
			var text: String = str(arg.get("name", "")) + _type_text(arg, true)
			if index >= first_default:
				text += " = " + _literal(defaults[index - first_default], int(arg.get("type", TYPE_NIL)))
			signature.append(text)
			# A card handed on and never read (the one-number tween's `_card`) is not part of what the play did.
			if str(arg.get("name", "")) != "_card":
				words.append(str(arg.get("name", "")))
		if takes_card:
			continue
		var returned: Dictionary = method.get("return", {}) as Dictionary
		var return_text: String = _type_text(returned, false)
		source.append("func %s(%s)%s:" % [name, ", ".join(signature), " -> " + return_text.trim_prefix(": ") if not return_text.is_empty() else " -> void"])
		source.append("\t_rec(\"%s\", [%s])" % [name, ", ".join(words)])
		var zero: String = _zero(returned, name)
		if zero == "" and return_text == "Variant":
			zero = "null"
		if zero != "":
			source.append("\treturn " + zero)
		else:
			source.append("\tpass")
		source.append("")
	var script: GDScript = GDScript.new()
	script.source_code = "\n".join(source)
	if script.reload() != OK:
		var lines: PackedStringArray = script.source_code.split("\n")
		printerr("recording player source near the error:\n" + "\n".join(lines.slice(maxi(0, 30), mini(lines.size(), 40))))
		return null
	return script


static func _type_text(info: Dictionary, as_argument: bool) -> String:
	var type: int = int(info.get("type", TYPE_NIL))
	if type == TYPE_NIL:
		return "" if as_argument else ("Variant" if int(info.get("usage", 0)) & PROPERTY_USAGE_NIL_IS_VARIANT else "")
	if type == TYPE_OBJECT:
		var named: String = str(info.get("class_name", ""))
		return (": " + named if as_argument else named) if not named.is_empty() else (": Object" if as_argument else "Object")
	return (": " if as_argument else "") + type_string(type)


static func _literal(value: Variant, type: int) -> String:
	if value == null:
		return "[]" if type == TYPE_ARRAY else ("{}" if type == TYPE_DICTIONARY else "null")
	if value is float and is_nan(value):
		return "NAN"
	return var_to_str(value)


static func _zero(returned: Dictionary, name: String) -> String:
	if SPECIAL_RETURNS.has(name):
		return str(SPECIAL_RETURNS[name])
	match int(returned.get("type", TYPE_NIL)):
		TYPE_NIL:
			return ""
		TYPE_BOOL:
			return "false"
		TYPE_INT:
			return "0"
		TYPE_FLOAT:
			return "0.0"
		TYPE_STRING:
			return "\"\""
		TYPE_STRING_NAME:
			return "&\"\""
		TYPE_ARRAY:
			return "[]"
		TYPE_DICTIONARY:
			return "{}"
		TYPE_VECTOR2:
			return "Vector2.ZERO"
		TYPE_VECTOR3:
			return "Vector3.ZERO"
		TYPE_COLOR:
			return "Color.WHITE"
		TYPE_OBJECT:
			return "null"
	return type_string(int(returned.get("type", TYPE_NIL))) + "()"

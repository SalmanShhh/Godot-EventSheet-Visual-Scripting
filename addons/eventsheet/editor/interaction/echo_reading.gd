@tool
class_name EventSheetEchoReading
extends RefCounted

# THE LAST READING: a line that only repeats its own code gets the object it is about and the
# words of what is done to it.
#
# Every other reading (the curated sentences, the derived call and property layers, the generic
# call chips) is asked first. A line they all decline used to be drawn as `System` and the line
# itself - "_is_shipped(scene_path)" read as "_is_shipped(scene_path)" - which says nothing the
# code does not already say. This reading runs only for those lines, so no row that has words
# today changes.
#
# One rule for every kind: the object column names WHAT is asked or told, and the words say what
# is done to it. Variable names, arguments and values stay exactly as written.
#
#   a function the script wrote       EventSheetEffectsDoctor | is shipped  scene_path
#   a call on a Godot class           Engine | has singleton  "EditorInterface"
#   a call on a value the script holds directory | current is dir
#   a true or false property          button | pressed is on   (is off under not)
#   a change written as code          add_color | Multiply a by 0.55
#   a cast, then a call               source_object | as Node  free
#
# The words are the method or property name with its underscores as spaces and a leading
# underscore dropped. A line this cannot place (a call on the answer of another call, an index, a
# comparison, an `and`) is declined and keeps whatever it had.
#
# PURE + STATIC: a line and the sentence context in, `{object, segments}` out, the shape the shared
# grammar's sentences have, so the row builder draws it like any of them.

const OBJECT_TONE: String = "name"
const VALUE_TONE: String = "value"
const PLAIN_TONE: String = "plain"
const CAST_TONE: String = "muted"

## `(source as Node)` -> the value, and the type it is cast to.
static var _cast_regex: RegEx = null
## A dotted run of names: `button`, `sheet.behavior_mode`, `EventSheetFoo`.
static var _chain_regex: RegEx = null


## The method or property name as words: underscores as spaces, the leading ones dropped.
static func words_of(name: String) -> String:
	return name.lstrip("_").replace("_", " ").strip_edges()


## The reading of one CONDITION's expression, or {} when this cannot place it. `class_map` and
## `autoloads` are the maps the row builder already hoists; they let a property say whether it is a
## true / false one.
static func condition(expression: String, context: Dictionary, class_map: Dictionary = {},
		autoloads: Dictionary = {}) -> Dictionary:
	var text: String = expression.strip_edges()
	var negated: bool = false
	if text.begins_with("not "):
		negated = true
		text = text.substr(4).strip_edges()
	if text.is_empty():
		return {}
	# `bool(held.call())` asks the call inside it: the wrapper only makes the answer true or false.
	if text.begins_with("bool(") and text.ends_with(")") and EventSheetSentence.closing_paren(text, 4) == text.length() - 1:
		text = text.substr(5, text.length() - 6).strip_edges()
	var called: Dictionary = call_sentence(text, context)
	if not called.is_empty():
		if negated:
			(called["segments"] as Array).insert(0, {"text": EventSheetSentence.translate("not") + " ", "tone": PLAIN_TONE})
		return called
	return _flag_sentence(text, negated, context, class_map, autoloads)


## The reading of one STATEMENT (a call, or a change written as `thing.member op= value`), or {}.
static func statement(code: String, context: Dictionary) -> Dictionary:
	var text: String = code.strip_edges()
	if text.is_empty() or text.begins_with("#"):
		return {}
	var called: Dictionary = call_sentence(text, context)
	if not called.is_empty():
		return called
	return _change_sentence(text, context)


## `name(args)`, `Class.name(args)`, `held.name(args)` and `(held as Type).name(args)` as the object
## and the words. {} for any other shape.
static func call_sentence(text: String, context: Dictionary) -> Dictionary:
	var call: Dictionary = EventSheetSentence.call_parts(text)
	if call.is_empty() and text.begins_with("("):
		# `(held as Type).method(args)`: the grammar's call splitter stops at a leading bracket, so
		# the cast group is set aside, the rest is split as a call on a stand-in, and the group goes back.
		var close: int = EventSheetSentence.closing_paren(text, 0)
		if close > 0 and text.substr(close + 1, 1) == ".":
			call = EventSheetSentence.call_parts("x" + text.substr(close + 1))
			if not call.is_empty():
				call["target"] = text.substr(0, close + 1)
	if call.is_empty():
		return {}
	var method: String = str(call.get("method", ""))
	var words: String = words_of(method)
	if words.is_empty():
		return {}
	var receiver: Dictionary = _receiver_of(str(call.get("target", "")), method, context)
	if receiver.is_empty():
		return {}
	var segments: Array = []
	var cast: String = str(receiver.get("cast", ""))
	if not cast.is_empty():
		segments.append({"text": cast, "tone": CAST_TONE})
		segments.append({"text": "   ", "tone": PLAIN_TONE})
	segments.append({"text": words, "tone": OBJECT_TONE})
	for argument: String in (call.get("args", PackedStringArray()) as PackedStringArray):
		segments.append({"text": "   ", "tone": PLAIN_TONE})
		segments.append({"text": EventSheetSentence.expression_text(argument, context), "tone": VALUE_TONE})
	var read: Dictionary = {"object": str(receiver["object"]), "segments": segments}
	if bool(receiver.get("own", false)):
		read["own_method"] = method
	return read


## Who a call is made on: {object, cast} - {} when the receiver is none of the four shapes.
static func _receiver_of(target: String, method: String, context: Dictionary) -> Dictionary:
	var receiver: String = target.strip_edges()
	if receiver.is_empty() or receiver == "self":
		# A call with no receiver is the script's own - unless it is one of GDScript's global
		# functions or a constructor, which the grammar already words.
		var first: String = method.substr(0, 1)
		if EventSheetSentence.GLOBAL_FUNCTIONS.has(method) or (first != "_" and first.to_upper() == first):
			return {}
		var own: String = EventSheetSentence.script_object(context)
		return {} if own.is_empty() else {"object": own, "cast": "", "own": true}
	var cast: RegExMatch = _cast().search(receiver)
	if cast != null:
		return {"object": cast.get_string(1), "cast": "%s %s" % [EventSheetSentence.translate("as"), cast.get_string(2)]}
	if _chain().search(receiver) == null:
		return {}
	return {"object": receiver, "cast": ""}


## `button.pressed` (or `not button.pressed`) as "pressed is on" / "is off" - only where the
## property is known to be a true / false one.
static func _flag_sentence(text: String, negated: bool, context: Dictionary, class_map: Dictionary,
		autoloads: Dictionary) -> Dictionary:
	var subject: String = text
	var cast_note: String = ""
	var open: int = text.find(" as ")
	if text.begins_with("(") and open > 0:
		var close: int = text.find(")", open)
		if close > 0 and text.substr(close + 1, 1) == ".":
			cast_note = "%s %s" % [EventSheetSentence.translate("as"), text.substr(open + 4, close - open - 4)]
			subject = text.substr(1, open - 1) + text.substr(close + 1)
	if _chain().search(subject) == null or not subject.contains("."):
		return {}
	var split: PackedStringArray = EventSheetSentence.owner_and_member(subject)
	if split.size() < 2 or split[0].is_empty() or split[1].is_empty() or words_of(split[1]).is_empty():
		return {}
	if not _is_flag(subject, split[1], context, class_map, autoloads):
		return {}
	var segments: Array = []
	if not cast_note.is_empty():
		segments.append({"text": cast_note, "tone": CAST_TONE})
		segments.append({"text": "   ", "tone": PLAIN_TONE})
	segments.append({"text": words_of(split[1]), "tone": OBJECT_TONE})
	segments.append({"text": " " + EventSheetSentence.translate("is off" if negated else "is on"), "tone": PLAIN_TONE})
	return {"object": split[0], "segments": segments}


## True when the member is one of Godot's or the file's own true / false properties.
static func _is_flag(subject: String, member: String, context: Dictionary, class_map: Dictionary,
		autoloads: Dictionary) -> bool:
	var facts: Dictionary = EventSheetDerivedProperties.read_facts(subject, context, class_map, autoloads)
	if not facts.is_empty():
		return str(facts.get("type", "")) == "bool"
	if _bool_member_names().has(member):
		return true
	# A name that is a question by Godot's own convention.
	for prefix: String in ["is_", "has_", "can_", "was_", "should_"]:
		if member.begins_with(prefix):
			return true
	return false


## `thing.member op= value` as the sheet's own Set / Add to / Subtract from / Multiply / Divide
## words, on the receiver as the object.
static func _change_sentence(text: String, context: Dictionary) -> Dictionary:
	for operator: String in [" += ", " -= ", " *= ", " /= ", " = "]:
		var at: int = EventSheetSentence.top_level_index(text, operator)
		if at < 0:
			continue
		var target: String = text.substr(0, at).strip_edges()
		var amount: String = text.substr(at + operator.length()).strip_edges()
		if amount.is_empty():
			return {}
		var cast_note: String = ""
		var cast: RegExMatch = _cast_member().search(target)
		if cast != null:
			cast_note = "%s %s" % [EventSheetSentence.translate("as"), cast.get_string(2)]
			target = "%s.%s" % [cast.get_string(1), cast.get_string(3)]
		if _chain().search(target) == null or not target.contains("."):
			return {}
		var split: PackedStringArray = EventSheetSentence.owner_and_member(target)
		if split.size() < 2 or split[0].is_empty() or split[1].is_empty():
			return {}
		var values: Dictionary = {
			"name": [split[1], "name"],
			"value": [EventSheetSentence.expression_text(amount, context), VALUE_TONE],
		}
		var template: String = {
			" += ": "Add {value} to {name}", " -= ": "Subtract {value} from {name}",
			" *= ": "Multiply {name} by {value}", " /= ": "Divide {name} by {value}",
			" = ": "Set {name} to {value}"}[operator]
		var read: Dictionary = EventSheetSentence._sentence(split[0], template, values)
		if not cast_note.is_empty():
			(read["segments"] as Array).insert(0, {"text": "   ", "tone": PLAIN_TONE})
			(read["segments"] as Array).insert(0, {"text": cast_note, "tone": CAST_TONE})
		return read
	return {}


static func _cast() -> RegEx:
	if _cast_regex == null:
		_cast_regex = RegEx.create_from_string("^\\(\\s*([A-Za-z_][A-Za-z0-9_]*(?:\\.[A-Za-z_][A-Za-z0-9_]*)*)\\s+as\\s+([A-Za-z_][A-Za-z0-9_\\.]*)\\s*\\)$")
	return _cast_regex


## `(source as Node).member` as the value, the type and the member.
static var _cast_member_regex: RegEx = null


static func _cast_member() -> RegEx:
	if _cast_member_regex == null:
		_cast_member_regex = RegEx.create_from_string("^\\(\\s*([A-Za-z_][A-Za-z0-9_]*(?:\\.[A-Za-z_][A-Za-z0-9_]*)*)\\s+as\\s+([A-Za-z_][A-Za-z0-9_\\.]*)\\s*\\)\\.([A-Za-z_][A-Za-z0-9_]*)$")
	return _cast_member_regex


static func _chain() -> RegEx:
	if _chain_regex == null:
		_chain_regex = RegEx.create_from_string("^[A-Za-z_][A-Za-z0-9_]*(?:\\.[A-Za-z_][A-Za-z0-9_]*)*$")
	return _chain_regex


## Every property name that is a true / false one wherever it is declared: on an engine class, or on a
## class the project names. A name that is true / false in one class and something else in another is
## left out, because the receiver's class is not always known (a local, a parameter) and a wrong "is on"
## is worse than the line it replaces. Built once per set of project classes.
static var _flag_names: Dictionary = {}
static var _flag_names_for: int = -1


static func _bool_member_names() -> Dictionary:
	var classes: Array[Dictionary] = ProjectSettings.get_global_class_list()
	if _flag_names_for == classes.size() and not _flag_names.is_empty():
		return _flag_names
	var bools: Dictionary = {}
	var others: Dictionary = {}
	for engine_class: String in ClassDB.get_class_list():
		for property: Dictionary in ClassDB.class_get_property_list(engine_class, true):
			if (int(property["usage"]) & (PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_SCRIPT_VARIABLE)) == 0:
				continue
			(bools if int(property["type"]) == TYPE_BOOL else others)[str(property["name"])] = true
	for entry: Dictionary in classes:
		var declared: Dictionary = load("res://addons/eventsheet/ace/script_members.gd").of_script(str(entry.get("path", "")))
		for member: Dictionary in (declared.get("properties", []) as Array):
			(bools if str(member.get("args", "")) == "bool" else others)[str(member.get("name", ""))] = true
	_flag_names = {}
	for name: String in bools:
		if not others.has(name):
			_flag_names[name] = true
	_flag_names_for = classes.size()
	return _flag_names

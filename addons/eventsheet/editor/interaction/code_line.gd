# Godot EventSheets - one typed line of GDScript, read as the row it means
#
# Typing code where a row is added (the picker's search box) and typing in the Parameters window's
# In code line both ask the same question: which row writes this line? The answer is the importer's
# own one-line reading (the reverse grammar that opens a .gd file as rows), so what a typed line
# turns into is exactly what the same line would turn into in a file, and a line the importer would
# keep as code is a line this offers to keep as code.
#
#   read(line, registry, as_condition)  ->  {kind, ...}
#     kind "row"   the line is a row: {definition, params, resource, line}
#     kind "none"  the line is code with no row of its own: {line}
#     kind "words" the text is not code at all (plain words, a number): {}  - the caller does nothing
#
# `params` is complete (every parameter the row has, the line's value or the row's own default), so
# the Parameters window can open on it or fill its boxes from it without asking anything else.
#
# Static and pure over a registry, so a test pins every answer without a dialog.
@tool
class_name EventSheetCodeLine
extends RefCounted

const ReadingDoors := preload("res://addons/eventsheet/editor/interaction/reading_doors.gd")

const KIND_ROW := "row"
const KIND_NONE := "none"
const KIND_WORDS := "words"


## Whether a text reads as a line of code rather than as words to search for: an assignment (`x = 1`,
## `hp -= 5`) or a call with its brackets (`queue_free()`, `play("jump")`). Plain words ("heal 5"), a
## number and a bare name stay words, so a search is never turned into code by accident.
static func looks_like_code(text: String) -> bool:
	var trimmed: String = text.strip_edges()
	if trimmed.length() < 3 or trimmed.contains("\n"):
		return false
	var assignment: RegEx = RegEx.create_from_string("^[A-Za-z_@$%][A-Za-z0-9_\\.\\[\\]\"'@$%/ ]*\\s*(\\+|-|\\*|/|%|\\||&|\\^)?=[^=]")
	if assignment.search(trimmed) != null:
		return true
	var call: RegEx = RegEx.create_from_string("^[A-Za-z_$%@][A-Za-z0-9_\\./$%@]*\\(.*\\)\\s*$")
	if call.search(trimmed) != null:
		return true
	# A wait written the way Godot's own examples write it: `await get_tree().create_timer(0.2).timeout`
	# or `await $Tween.finished`. It has no `=` and does not end in a bracket, so the two shapes above
	# passed it over and it was searched for as words. A call or a member after `await` makes it code;
	# `await` followed by a single bare word stays a search.
	var waiting: RegEx = RegEx.create_from_string("^await\\s+[A-Za-z_$%@][A-Za-z0-9_$%@]*(\\(.*\\))?\\s*\\.[A-Za-z_][A-Za-z0-9_\\.\\(\\)\"'$%@, ]*$|^await\\s+[A-Za-z_$%@][A-Za-z0-9_\\.$%@]*\\(.*\\)\\s*$")
	return waiting.search(trimmed) != null


## The line as the importer wants it: no `if ...:` dressing, no outer spaces. A condition is typed as
## its test (`is_on_floor()`) or as the whole `if` line the window shows.
static func bare(line: String, as_condition: bool) -> String:
	var text: String = line.strip_edges()
	if as_condition and text.begins_with("if ") and text.ends_with(":"):
		text = text.substr(3, text.length() - 4).strip_edges()
	return text


## Reads one line. `registry` names the verbs a line can turn into; with none, a row cannot be named
## and the answer is "none". An action is read as a statement and a condition as the test of an if.
static func read(line: String, registry: EventSheetACERegistry, as_condition: bool = false) -> Dictionary:
	var text: String = bare(line, as_condition)
	if not looks_like_code(text) and not (as_condition and _is_test(text)):
		return {"kind": KIND_WORDS}
	var lifted: Resource = ReadingDoors.lifter().lift_one_line(text, as_condition)
	if lifted == null or registry == null:
		return {"kind": KIND_NONE, "line": text}
	# A row that is not a plain one (a negated test) is not a row the Parameters window can write; it
	# stays code rather than being offered as something it is not.
	if lifted is ACECondition and (lifted as ACECondition).negated:
		return {"kind": KIND_NONE, "line": text}
	var definition: ACEDefinition = registry.find_definition(str(lifted.get("provider_id")), str(lifted.get("ace_id")))
	if definition == null:
		return {"kind": KIND_NONE, "line": text}
	var written: Dictionary = lifted.get("params") if not (lifted.get("params") as Dictionary).is_empty() else lifted.get("parameters")
	return {
		"kind": KIND_ROW, "definition": definition, "params": complete_params(definition, written),
		"resource": lifted, "line": text,
	}


## A condition typed as a bare test is a call or a comparison, which has no `=` to give it away.
static func _is_test(text: String) -> bool:
	return text.length() >= 3 and not text.contains("\n") \
		and (text.contains("(") or text.contains("<") or text.contains(">") or text.contains("=="))


## `written` over the definition's own defaults, one entry per parameter the row has.
static func complete_params(definition: ACEDefinition, written: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for parameter: Variant in definition.parameters:
		if parameter is Dictionary:
			var key: String = str((parameter as Dictionary).get("id", ""))
			if key.is_empty():
				continue
			out[key] = str(written[key]) if written.has(key) else str((parameter as Dictionary).get("default_value", ""))
	for key: Variant in written.keys():
		if not out.has(key):
			out[key] = written[key]
	return out


## Does the line write THIS row: the same verb, whatever its values.
static func is_same_row(answer: Dictionary, definition: ACEDefinition) -> bool:
	if str(answer.get("kind", "")) != KIND_ROW or definition == null:
		return false
	var found: ACEDefinition = answer.get("definition") as ACEDefinition
	return found != null and found.provider_id == definition.provider_id and found.id == definition.id


## The row's own sentence with the line's values in it ("Set velocity Y to -jump_speed"), the way the
## sheet reads it.
static func words_for(definition: ACEDefinition, params: Dictionary) -> String:
	var words: String = str(definition.metadata.get("display_template", ""))
	if words.is_empty():
		return EventSheetL10n.translate(definition.display_name)
	for key: Variant in params.keys():
		words = words.replace("{%s}" % str(key), str(params[key]))
	return words

# EventSheet - "what will this script publish?" preview for the ACE provider wizard.
#
# Pointing the picker at one of your own scripts used to be an act of faith: you registered it and found
# out afterwards what joined the vocabulary. This answers the question BEFORE anything is registered, and
# it answers it with the SAME call the registry makes (EventSheetACEGenerator.reflect_script), so
# the preview can never drift from what actually ships.
#
# Pure and headless-testable: scan() takes a path and returns a Dictionary. It reads the file, never
# writes it, and never touches the sheet or the registry - registration stays the caller's decision.
@tool
class_name EventSheetProviderPreview
extends RefCounted

## More verbs than this from one script and the picker starts to feel crowded, so the scan says so.
const BUSY_VERB_COUNT: int = 25
const FINDINGS_PATH: String = "res://addons/eventsheet/ace/annotation_findings.gd"


## Everything the wizard needs to render a decision, from one script path:
##   ok            - true when the script could be read and it compiled
##   reason        - why not, when ok is false (shown instead of the table)
##   provider_id   - the id its verbs will publish under
##   class_name    - the declared class_name, or "" when it falls back to the file name
##   entries       - one Dictionary per generated ACE: kind, kind_label, label, params, emits, source
##   counts        - per-kind totals, for the summary line
##   warnings      - plain-language notes about what will disappoint (see _warnings_for)
static func scan(script_path: String) -> Dictionary:
	var result: Dictionary = {
		"ok": false, "reason": "", "provider_id": "", "class_name": "",
		"entries": [], "counts": {}, "warnings": []
	}
	var clean_path: String = script_path.strip_edges()
	if clean_path.is_empty() or not ResourceLoader.exists(clean_path):
		result["reason"] = "No such script: %s" % clean_path
		return result
	var resource: Resource = load(clean_path)
	if not (resource is Script):
		result["reason"] = "%s is not a script." % clean_path.get_file()
		return result
	var script: Script = resource as Script
	var definitions: Array[ACEDefinition] = EventSheetACEGenerator.new().reflect_script(script)
	# A script that did not compile has no engine class under it; one that compiled and publishes
	# nothing yet is the wizard's commonest input and gets the "what becomes a verb" warning below.
	# Asked this way rather than through can_instantiate(), which the editor answers false for every
	# script that is not @tool - a healthy first draft would read as broken there.
	if definitions.is_empty() and str(script.get_instance_base_type()).is_empty():
		result["reason"] = "%s did not compile (it has a script error)." % clean_path.get_file()
		return result
	var source: String = FileAccess.get_file_as_string(clean_path)
	result["ok"] = true
	result["class_name"] = str(script.get_global_name())
	for definition: ACEDefinition in definitions:
		# Adding to a choice is for the sheets that already do it: no row joins the picker for it.
		if definition.metadata.has("sum_of_choice"):
			continue
		var kind: int = definition.ace_type
		result["counts"][kind] = int(result["counts"].get(kind, 0)) + 1
		if str(result["provider_id"]).is_empty():
			result["provider_id"] = definition.provider_id
		(result["entries"] as Array).append({
			"kind": kind,
			"kind_label": kind_label(kind),
			"label": definition.display_name,
			# The picker section this verb lands in - the BEFORE side of the wizard's Category column.
			"category": str(definition.category),
			"ace_id": definition.id,
			"params": _param_names(definition),
			# The literal code this row will emit. A method's template is baked at apply time, so it can
			# be empty here - say so rather than showing a blank cell that reads like a bug.
			"emits": str(definition.metadata.get("codegen_template", "")),
			"source": str(definition.metadata.get("source_kind", "")),
			"member": str(definition.metadata.get("source_name", "")),
			# The sentence the row reads as (what the script wrote, or the one made for it) and the line
			# of its declaration, one-based, so "Go to the line" lands on it.
			"sentence": _sentence_of(definition),
			"line": _line_of(source, definition),
			"left_out": false,
		})
	# The members the script hides: listed, marked left out, so unticking is never a one-way door.
	for definition: ACEDefinition in EventSheetACEGenerator.new().generate_from_script(script, true):
		if not bool(definition.metadata.get("hidden_member", false)):
			continue
		(result["entries"] as Array).append({
			"kind": definition.ace_type, "kind_label": kind_label(definition.ace_type),
			"label": definition.display_name, "category": str(definition.category), "ace_id": definition.id,
			"params": _param_names(definition), "emits": "", "source": str(definition.metadata.get("source_kind", "")),
			"member": str(definition.metadata.get("source_name", "")), "sentence": _sentence_of(definition),
			"line": _line_of(source, definition), "left_out": true,
		})
	result["warnings"] = _warnings_for(result, source, script)
	# A note is said in plain words, never with the markdown a script comment would use.
	for note: Variant in result["warnings"] as Array:
		(note as Dictionary)["text"] = str((note as Dictionary)["text"]).replace("`", "")
	# The lines of the script that read as nothing - a misspelt word, a slot with no such key, a plain
	# comment between the words and their function. Loaded by path: this scan is the only door that asks.
	var findings_reader: GDScript = load(FINDINGS_PATH)
	for finding: Dictionary in findings_reader.read(source):
		# A function with no return type already has its own, fuller warning above.
		if str(finding.get("kind", "")) == findings_reader.KIND_UNTYPED:
			continue
		(result["warnings"] as Array).append({"kind": str(finding["kind"]), "line": int(finding["line"]),
			"text": findings_reader.sentence(finding).replace("`", "")})
	return result


## Human name for an ACEDefinition.ACEType, for the preview's kind column.
static func kind_label(kind: int) -> String:
	match kind:
		ACEDefinition.ACEType.CONDITION:
			return "Condition"
		ACEDefinition.ACEType.ACTION:
			return "Action"
		ACEDefinition.ACEType.EXPRESSION:
			return "Expression"
		ACEDefinition.ACEType.TRIGGER:
			return "Trigger"
	return "?"


## A one-line summary: "12 verbs - 5 actions, 3 conditions, 3 expressions, 1 trigger".
static func summary_line(scan_result: Dictionary) -> String:
	if not bool(scan_result.get("ok", false)):
		return str(scan_result.get("reason", ""))
	var entries: Array = scan_result.get("entries", [])
	if entries.is_empty():
		return "No rows - this script has no signals, exported properties or public methods to publish."
	var counts: Dictionary = scan_result.get("counts", {})
	var parts: PackedStringArray = PackedStringArray()
	for kind: int in [ACEDefinition.ACEType.ACTION, ACEDefinition.ACEType.CONDITION, ACEDefinition.ACEType.EXPRESSION, ACEDefinition.ACEType.TRIGGER]:
		var count: int = int(counts.get(kind, 0))
		if count > 0:
			parts.append("%d %s%s" % [count, kind_label(kind).to_lower(), "s" if count != 1 else ""])
	return "%d row%s - %s" % [entries.size(), "s" if entries.size() != 1 else "", ", ".join(parts)]


static func _param_names(definition: ACEDefinition) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for parameter: Variant in definition.parameters:
		if parameter is Dictionary:
			names.append(str((parameter as Dictionary).get("id", "")))
	return names


## The plain-language notes that stop a registration from disappointing. Each is something the author can
## act on in their own script, phrased as the fix rather than the complaint.
static func _warnings_for(scan_result: Dictionary, source: String, script: Script) -> Array:
	var warnings: Array = []
	var entries: Array = scan_result.get("entries", [])

	# An untyped `func foo():` cannot be classified: no return type means the generator can only assume
	# ACTION, so a boolean check silently lands in the wrong lane and its parameters lose their types.
	# Only the functions the list above shows: the note and the table must name the same ones.
	var shown_methods: PackedStringArray = PackedStringArray()
	for entry: Variant in entries:
		if str((entry as Dictionary).get("source", "")) == "method" and not bool((entry as Dictionary).get("left_out", false)):
			shown_methods.append(str((entry as Dictionary).get("member", "")))
	var untyped: PackedStringArray = PackedStringArray()
	for method_name: String in _untyped_methods(source):
		if shown_methods.has(method_name):
			untyped.append(method_name)
	if not untyped.is_empty():
		warnings.append({
			"kind": "untyped",
			"names": ", ".join(untyped),
			"text": "%s %s not say what %s gives back, so sheets read %s as an action. To make a function a condition, say so on its first line, for example func is_alive() -⁠> bool. Write float or String there instead and it reads as a value." % [
				" and ".join(untyped) if untyped.size() <= 2 else ", ".join(untyped), "does" if untyped.size() == 1 else "do",
				"it" if untyped.size() == 1 else "each", "it" if untyped.size() == 1 else "them"],
		})

	# Without a class_name the provider id falls back to the file name. That is legal, but it is the name
	# the author will see all over the picker, so it should not be a surprise.
	if str(scan_result.get("class_name", "")).is_empty():
		warnings.append({
			"kind": "no_class_name",
			"text": "This script has no class_name line, so its rows are listed under \"%s\" (taken from the file name). Put class_name and a name at the top of the script to choose it yourself." % scan_result.get("provider_id", ""),
		})

	if entries.size() > BUSY_VERB_COUNT:
		warnings.append({
			"kind": "busy",
			"text": "%d rows will join the picker from this one script. Consider marking the internal ones `## @ace_hidden`." % entries.size(),
		})

	if entries.is_empty():
		warnings.append({
			"kind": "empty",
			"text": "Nothing to publish: only signals, `@export` properties and public methods declared in THIS script become rows (inherited members and `_`-prefixed methods do not).",
		})

	# A Node provider is targeted as $NodeName in the scene, so the
	# author needs to know a node of this type has to exist.
	if script.get_instance_base_type() == "Node" or ClassDB.is_parent_class(script.get_instance_base_type(), "Node"):
		warnings.append({
			"kind": "node_target",
			"text": "This is a Node script, so its rows act on a node in the scene: the row's On node field names it, and starts as $%s. The scene needs a node that wears this script for the rows to run." % str(script.get_global_name() if not str(script.get_global_name()).is_empty() else scan_result.get("provider_id", "")),
		})
	return warnings


## Every `func name(...)` in the source with no `-> Type`, which is what forces the ACTION fallback.
static func _untyped_methods(source: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	var regex: RegEx = RegEx.new()
	# Top-level funcs only (no leading whitespace), skipping `_`-prefixed ones - they are never published.
	if regex.compile("(?m)^func\\s+([a-zA-Z][A-Za-z0-9_]*)\\s*\\([^)]*\\)\\s*:") != OK:
		return names
	for match_result: RegExMatch in regex.search_all(source):
		names.append(match_result.get_string(1))
	return names


## What a row reads as, with its slots still in braces: the sentence the script wrote when it wrote
## one, otherwise the row's own name.
static func _sentence_of(definition: ACEDefinition) -> String:
	var sentence: String = str(definition.metadata.get("display_template", ""))
	return sentence if not sentence.is_empty() else definition.display_name


## The one-based line a row's member is declared on, or -1 when the source does not show it.
static func _line_of(source: String, definition: ACEDefinition) -> int:
	var lines: PackedStringArray = source.replace("\r\n", "\n").split("\n")
	var found: int = EventSheetACEAnnotationWriter.find_declaration(lines,
		str(definition.metadata.get("source_kind", "method")), str(definition.metadata.get("source_name", "")))
	return found + 1 if found >= 0 else -1

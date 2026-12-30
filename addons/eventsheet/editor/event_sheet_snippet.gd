# EventSheet - Shareable snippet serialization (event-sheet-style)
# Serializes sheet rows to a portable, versioned TEXT form for the system clipboard, so
# events paste across projects, editor instances, and forum/Discord posts. Pure data via
# Godot's var_to_str (no JSON, no script paths): every stored field of a row travels
# (row_text.gd). Deserialization rebuilds only the sheet's own row classes, and a text
# that names anything else is refused.
@tool
class_name EventSheetSnippet
extends RefCounted

const HEADER := "[eventsheet-snippet v1]"
const FOOTER := "[/eventsheet-snippet]"
const ROW_TEXT_PATH := "res://addons/eventsheet/editor/row_text.gd"
const FIRST_FORM_PATH := "res://addons/eventsheet/editor/snippet_first_form.gd"


## The system clipboard's text, or "" where the display server has no clipboard at all (a headless
## run). Menus and dialogs ask "is there a snippet to paste?" while being BUILT, and an unguarded
## read makes the engine log an error every time the suite builds one.
static func clipboard_text() -> String:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		return ""
	return DisplayServer.clipboard_get()


# ── Blanks: the fill-in-the-parameters half of a snippet ─────────────────────
#
# Snippets are strictly literal, so every reuse is insert-then-fix-the-five-values. A snippet may
# instead mark a value as a BLANK by writing {{blank:Label}} (or {{blank:Label|default}}) into any
# parameter, raw code line or comment before saving it. Insert Snippet… then shows one small form,
# one field per label, and what lands on the sheet is plain rows with the answers substituted -
# no placeholder is left behind anywhere.
#
# The token rides inside the ordinary serialized text, so a snippet with blanks is still a v1
# snippet: an older editor pastes it verbatim (visibly wrong, never corrupt) rather than failing,
# and nothing about the format version or the whitelist deserializer changes.

## The blank grammar: {{blank:Label}} with an optional |default after the label.
const BLANK_PATTERN := "\\{\\{blank:([^}|]+)(?:\\|([^}]*))?\\}\\}"


## Every blank a snippet carries, in first-appearance order and deduped by label, as
## [{label, default}]. The dialog builds one field per entry, in this order.
static func blanks_in(text: String) -> Array:
	var blanks: Array = []
	var seen: Dictionary = {}
	var regex: RegEx = RegEx.create_from_string(BLANK_PATTERN)
	if regex == null:
		return blanks
	for found: RegExMatch in regex.search_all(text):
		var label: String = found.get_string(1).strip_edges()
		if label.is_empty() or seen.has(label):
			continue
		seen[label] = true
		blanks.append({"label": label, "default": _unescaped(found.get_string(2).strip_edges())})
	return blanks


static func has_blanks(text: String) -> bool:
	return not blanks_in(text).is_empty()


## The labels still unanswered by `values` (blank or missing). Inserting with any of these left
## would land a row with a placeholder in it, so the dialog refuses and names them.
static func missing_blanks(text: String, values: Dictionary) -> PackedStringArray:
	var missing: PackedStringArray = PackedStringArray()
	for blank: Dictionary in blanks_in(text):
		var label: String = str(blank.get("label", ""))
		if str(values.get(label, "")).strip_edges().is_empty():
			missing.append(label)
	return missing


## The snippet text with every blank replaced by its answer (`values` is label -> text). A label
## with no answer falls back to the blank's own default, so a form left untouched still produces
## the rows the snippet's author demonstrated. Every occurrence of a label is filled, which is why
## one label can stand for a node used on five rows.
static func fill_blanks(text: String, values: Dictionary) -> String:
	var regex: RegEx = RegEx.create_from_string(BLANK_PATTERN)
	if regex == null:
		return text
	var matches: Array[RegExMatch] = regex.search_all(text)
	var filled: String = text
	# Back to front, so each splice leaves the offsets of the matches before it valid.
	for index: int in range(matches.size() - 1, -1, -1):
		var found: RegExMatch = matches[index]
		var answer: String = str(values.get(found.get_string(1).strip_edges(), "")).strip_edges()
		# A blank always sits INSIDE one of the payload's quoted strings, so the answer is written
		# back escaped exactly as var_to_str would have written it. Without this an answer holding a
		# quote (a sound name, a printed line) would end the string early and the whole snippet would
		# stop parsing - deserialize returns nothing and the insert silently lands no rows.
		filled = filled.left(found.get_start()) + _escaped(answer if not answer.is_empty() else _unescaped(found.get_string(2).strip_edges())) + filled.substr(found.get_end())
	return filled


## The text as it reads OUTSIDE the payload (a form field, a status line): the escapes var_to_str
## put in are taken back out, so a default of \"coin.ogg\" is shown as "coin.ogg".
static func _unescaped(text: String) -> String:
	return text.replace("\\\"", "\"").replace("\\\\", "\\")


## The inverse: what a plain answer must look like inside the payload's quoted string.
static func _escaped(text: String) -> String:
	return text.replace("\\", "\\\\").replace("\"", "\\\"")


static func is_snippet_text(text: String) -> bool:
	var stripped: String = text.strip_edges()
	return stripped.begins_with(HEADER) and stripped.ends_with(FOOTER)


## Serializes top-level row resources (events/groups/comments/raw blocks/tree variables)
## plus the sheet variables they reference, into shareable text.
static func serialize_rows(resources: Array, sheet: EventSheetResource) -> String:
	var row_text: GDScript = load(ROW_TEXT_PATH)
	return text_of("rows", resources.filter(row_text.is_whole).map(func(resource: Resource) -> Dictionary: return row_text.write(resource)), sheet)


## The text of written rows, or of single conditions and actions under a key of their own. Its version is 2: a
## version of the plugin that reads only the first form refuses it, where it would have pasted a part of it.
static func text_of(key: String, datas: Array, sheet: EventSheetResource) -> String:
	var payload: Dictionary = {
		"version": 2,
		key: datas,
		"required_variables": _collect_required_variables(datas, sheet),
		"providers": _collect_provider_ids(datas)
	}
	return "%s\n%s\n%s" % [HEADER, var_to_str(payload), FOOTER]


## What a snippet's text holds between its marks, {} when it is no snippet or not plain data.
static func payload_of(text: String) -> Dictionary:
	if not is_snippet_text(text):
		return {}
	return load(ROW_TEXT_PATH).payload(text.strip_edges().trim_prefix(HEADER).trim_suffix(FOOTER).strip_edges())


## Parses snippet text back into {rows: Array[Resource], required_variables: Dictionary,
## providers: Array}. Returns an empty Dictionary when the text is not a valid snippet, or holds
## something this version cannot make: a part of it is never given for the whole.
static func deserialize(text: String) -> Dictionary:
	var payload: Dictionary = payload_of(text)
	if payload.is_empty():
		return {}
	var row_text: GDScript = load(ROW_TEXT_PATH)
	var rows: Array = []
	var faults: Array = []
	for row_data: Variant in payload.get("rows", []):
		var resource: Variant = row_text.read(row_data, faults) if payload["version"] == 2 else load(FIRST_FORM_PATH).row(row_data) if row_data is Dictionary else null
		if row_text.is_whole(resource):
			rows.append(resource)
		elif payload["version"] == 2:
			return {}
	if not faults.is_empty():
		return {}
	row_text.give_ids(rows)
	return {
		"rows": rows,
		"required_variables": payload.get("required_variables", {}),
		"providers": payload.get("providers", [])
	}

# ── Dependencies ─────────────────────────────────────────────────────────────


## Sheet variables the snippet's params/templates/code reference (whole-word match), so
## paste can auto-create the missing ones in the target sheet. A sheet opened from a `.gd` file keeps
## its class-level `var` lines as variable ROWS rather than in `variables`; those count here the same
## way, so a row naming `hp` finds `hp` whichever way the sheet stores it.
static func _collect_required_variables(rows: Array, sheet: EventSheetResource) -> Dictionary:
	var required: Dictionary = {}
	if sheet == null:
		return required
	var candidates: Dictionary = {}
	for variable_name: Variant in sheet.variables.keys():
		candidates[str(variable_name)] = sheet.variables[variable_name]
	for variable_row: LocalVariable in _class_level_variable_rows(sheet.events):
		var descriptor_of_row: Dictionary = variable_row_descriptor(variable_row)
		if not descriptor_of_row.is_empty() and not candidates.has(variable_row.name):
			candidates[variable_row.name] = descriptor_of_row
	if candidates.is_empty():
		return required
	var haystack: String = var_to_str(rows)
	for name_text: String in candidates.keys():
		if name_text.is_empty():
			continue
		var regex: RegEx = RegEx.new()
		# Not the keys: a variable called `text` or `events` is not used because a row has a field of that name.
		regex.compile("\\b%s\\b(?!\": )" % name_text)
		if regex.search(haystack) != null:
			var descriptor: Variant = candidates[name_text]
			required[name_text] = descriptor.duplicate(true) if descriptor is Dictionary else descriptor
	return required


## The class-level variable rows of a sheet opened from a `.gd` (top level, or inside a group).
static func _class_level_variable_rows(rows: Array) -> Array[LocalVariable]:
	var found: Array[LocalVariable] = []
	for row: Variant in rows:
		if row is LocalVariable:
			found.append(row as LocalVariable)
		elif row is EventGroup:
			var group: EventGroup = row as EventGroup
			found.append_array(_class_level_variable_rows(group.events if not group.events.is_empty() else group.rows))
	return found


## The `variables` entry that makes the same declaration as a plain variable row, or {} when the row says
## more than an entry can (`@onready`, `static`, a setter or getter, an expression for a default, a
## hinted export, a default left out): such a row is never copied as an entry, because the copy would
## declare something else.
static func variable_row_descriptor(variable: LocalVariable) -> Dictionary:
	if variable == null or variable.name.is_empty() or variable.onready or variable.is_static or variable.static_local:
		return {}
	if variable.expression_default or variable.no_default or variable.untyped:
		return {}
	if not variable.setter_body.is_empty() or not variable.getter_body.is_empty() or not variable.export_hint.is_empty():
		return {}
	return {"type": variable.type_name, "default": variable.default_value, "const": variable.is_constant,
		"exported": variable.exported, "exposed": false, "options": Array(variable.options),
		"attributes": variable.attributes.duplicate(true)}


## True when the sheet already declares `variable_name`, as a `variables` entry or as a variable row. The
## paste paths create a missing variable and never a second declaration of one that is there.
static func sheet_declares(sheet: EventSheetResource, variable_name: String) -> bool:
	if sheet == null:
		return false
	if sheet.variables.has(variable_name):
		return true
	for variable_row: LocalVariable in _class_level_variable_rows(sheet.events):
		if variable_row.name == variable_name:
			return true
	return false


static func _collect_provider_ids(rows: Array) -> Array:
	var providers: Dictionary = {}
	var stack: Array = rows.duplicate()
	while not stack.is_empty():
		var entry: Variant = stack.pop_back()
		if entry is Array:
			stack.append_array(entry)
		elif entry is Dictionary:
			var provider_id: String = str((entry as Dictionary).get("provider_id", ""))
			if not provider_id.is_empty() and provider_id != "Core":
				providers[provider_id] = true
			for value in (entry as Dictionary).values():
				if value is Dictionary or value is Array:
					stack.append(value)
	var output: Array = providers.keys()
	output.sort()
	return output

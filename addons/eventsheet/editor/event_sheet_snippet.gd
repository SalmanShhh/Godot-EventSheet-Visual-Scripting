# EventSheet - Shareable snippet serialization (event-sheet-style)
# Serializes sheet rows to a portable, versioned TEXT form for the system clipboard, so
# events paste across projects, editor instances, and forum/Discord posts. Pure data via
# Godot's var_to_str (no JSON, no script paths, no UIDs): provider ids, params, baked
# codegen templates, and code travel; nothing project-specific does. Deserialization
# rebuilds only whitelisted row kinds, so unexpected content in pasted text is ignored.
@tool
class_name EventSheetSnippet
extends RefCounted

const HEADER := "[eventsheet-snippet v1]"
const FOOTER := "[/eventsheet-snippet]"

## The keys of an event's "connect" entry that hold what the file it was read from said: the meta each is, and its type.
const CONNECT_METAS: Dictionary = {
	"spelling": ["__source_lambda_in_place", TYPE_DICTIONARY], "lambda": ["__source_lambda_connect", TYPE_DICTIONARY],
	"lambda_id": ["__lambda_connect_id", TYPE_STRING], "line": ["__source_connect_line", TYPE_STRING],
	"head": ["__source_trigger_header", TYPE_STRING], "head_respelled": ["__source_trigger_header_spelled", TYPE_BOOL],
	"filter": ["__source_guard_lines", TYPE_PACKED_STRING_ARRAY],
}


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
	var rows: Array = []
	for resource in resources:
		var row_data: Dictionary = _row_to_dict(resource)
		if not row_data.is_empty():
			rows.append(row_data)
	var payload: Dictionary = {
		"version": 1,
		"rows": rows,
		"required_variables": _collect_required_variables(rows, sheet),
		"providers": _collect_provider_ids(rows)
	}
	return "%s\n%s\n%s" % [HEADER, var_to_str(payload), FOOTER]


## Parses snippet text back into {rows: Array[Resource], required_variables: Dictionary,
## providers: Array}. Returns an empty Dictionary when the text is not a valid snippet.
static func deserialize(text: String) -> Dictionary:
	if not is_snippet_text(text):
		return {}
	var stripped: String = text.strip_edges()
	var body: String = stripped.substr(HEADER.length(), stripped.length() - HEADER.length() - FOOTER.length())
	var payload: Variant = str_to_var(body.strip_edges())
	if not (payload is Dictionary) or int((payload as Dictionary).get("version", 0)) != 1:
		return {}
	var rows: Array = []
	for row_data in (payload as Dictionary).get("rows", []):
		if row_data is Dictionary:
			var resource: Resource = _dict_to_row(row_data as Dictionary)
			if resource != null:
				rows.append(resource)
	return {
		"rows": rows,
		"required_variables": (payload as Dictionary).get("required_variables", {}),
		"providers": (payload as Dictionary).get("providers", [])
	}

# ── Serialization ────────────────────────────────────────────────────────────


static func _row_to_dict(resource: Variant) -> Dictionary:
	if resource is EventRow:
		var event: EventRow = resource as EventRow
		var event_data: Dictionary = {
			"kind": "event",
			"trigger_provider_id": event.trigger_provider_id,
			"trigger_id": event.trigger_id,
			"condition_mode": int(event.condition_mode),
			"else_mode": int(event.else_mode),
			"comment": event.comment,
			"enabled": event.enabled,
			"trigger": _ace_to_dict(event.trigger) if event.trigger != null else {},
			"conditions": [],
			"actions": [],
			"sub_events": [],
			"local_variables": []
		}
		# What starts a signal event travels with it: without its node and its connect line nothing would run the rows.
		var connect_data: Dictionary = _connect_to_dict(event)
		if not connect_data.is_empty():
			event_data["connect"] = connect_data
		for condition in event.conditions:
			if condition is ACECondition:
				(event_data["conditions"] as Array).append(_ace_to_dict(condition))
		for action_item in event.actions:
			if action_item is ACEAction:
				(event_data["actions"] as Array).append(_action_to_dict(action_item as ACEAction))
			elif action_item is RawCodeRow:
				(event_data["actions"] as Array).append({"kind": "raw", "code": (action_item as RawCodeRow).code, "enabled": (action_item as RawCodeRow).enabled})
		for sub_event in event.sub_events:
			var sub_data: Dictionary = _row_to_dict(sub_event)
			if not sub_data.is_empty():
				(event_data["sub_events"] as Array).append(sub_data)
		for local_variable in event.local_variables:
			if local_variable is LocalVariable:
				(event_data["local_variables"] as Array).append(_variable_to_dict(local_variable as LocalVariable))
		return event_data
	if resource is EventGroup:
		var group: EventGroup = resource as EventGroup
		var group_data: Dictionary = {"kind": "group", "name": group.group_name, "description": group.description, "enabled": group.enabled, "children": []}
		var children: Array = group.events if not group.events.is_empty() else group.rows
		for child in children:
			var child_data: Dictionary = _row_to_dict(child)
			if not child_data.is_empty():
				(group_data["children"] as Array).append(child_data)
		return group_data
	if resource is CommentRow:
		return {"kind": "comment", "text": (resource as CommentRow).text, "enabled": (resource as CommentRow).enabled}
	if resource is RawCodeRow:
		return {"kind": "raw", "code": (resource as RawCodeRow).code, "enabled": (resource as RawCodeRow).enabled}
	if resource is LocalVariable:
		return _variable_to_dict(resource as LocalVariable).merged({"kind": "variable"}, true)
	if resource is EnumRow:
		return {"kind": "enum", "name": (resource as EnumRow).enum_name, "members": Array((resource as EnumRow).members), "enabled": (resource as EnumRow).enabled}
	if resource is SignalRow:
		return {"kind": "signal", "name": (resource as SignalRow).signal_name, "params": Array((resource as SignalRow).params), "enabled": (resource as SignalRow).enabled}
	return {}


## What connects a signal event, {} for an event no signal starts: its node, the values its handler takes, and how
## the file it was read from wrote the connect line and the handler's head. A connection made in the scene is left
## out, since the compiler asks the scene the pasted event ends up in.
static func _connect_to_dict(event: EventRow) -> Dictionary:
	if str(EventSheetTriggerResolver.resolve_trigger(event).get("signal_name", "")).is_empty() \
			and not event.has_meta(EventSheetCompiler.LAMBDA_IN_PLACE_META):
		return {}
	var data: Dictionary = {"source": event.trigger_source_path, "args": event.trigger_args}
	if not event.trigger_params.is_empty():
		data["params"] = event.trigger_params.duplicate(true)
	for flag: String in ["connect_short", "readable_handler_name"]:
		if event.get(flag):
			data[flag] = true
	for key: String in CONNECT_METAS:
		if event.has_meta(CONNECT_METAS[key][0]):
			data[key] = event.get_meta(CONNECT_METAS[key][0])
	return data


static func _ace_to_dict(condition: ACECondition) -> Dictionary:
	return {
		"provider_id": condition.provider_id,
		"ace_id": condition.ace_id,
		"params": condition.params.duplicate(true) if not condition.params.is_empty() else condition.parameters.duplicate(true),
		"negated": condition.negated,
		"enabled": condition.enabled,
		"codegen_template": condition.codegen_template
	}


static func _action_to_dict(action: ACEAction) -> Dictionary:
	return {
		"kind": "action",
		"provider_id": action.provider_id,
		"ace_id": action.ace_id,
		"params": action.params.duplicate(true) if not action.params.is_empty() else action.parameters.duplicate(true),
		"is_awaited": action.is_awaited or action.await_call,
		"comment": action.comment,
		"note_above": action.note_above,
		"note_above_marker": action.note_above_marker,
		"enabled": action.enabled,
		"codegen_template": action.codegen_template
	}


static func _variable_to_dict(local_variable: LocalVariable) -> Dictionary:
	# A starting value written as code travels with the mark that says so, else it is pasted as a text.
	var as_code: Dictionary = {"default_is_code": true} if local_variable.expression_default else {}
	return as_code.merged({
		"name": local_variable.name,
		"type_name": local_variable.type_name,
		"default_value": local_variable.default_value,
		"is_constant": local_variable.is_constant,
		"exported": local_variable.exported,
		"description": local_variable.description
	})

# ── Deserialization (whitelisted kinds only) ─────────────────────────────────


static func _dict_to_row(row_data: Dictionary) -> Resource:
	match str(row_data.get("kind", "")):
		"event":
			var event: EventRow = EventRow.new()
			event.trigger_provider_id = str(row_data.get("trigger_provider_id", ""))
			event.trigger_id = str(row_data.get("trigger_id", ""))
			event.condition_mode = int(row_data.get("condition_mode", 0))
			event.else_mode = int(row_data.get("else_mode", 0))
			event.comment = str(row_data.get("comment", ""))
			event.enabled = bool(row_data.get("enabled", true))
			var connect_data: Variant = row_data.get("connect")
			if connect_data is Dictionary:
				_dict_to_connect(connect_data as Dictionary, event)
			var trigger_data: Dictionary = row_data.get("trigger", {})
			if not trigger_data.is_empty():
				event.trigger = _dict_to_condition(trigger_data)
			for condition_data in row_data.get("conditions", []):
				if condition_data is Dictionary:
					event.conditions.append(_dict_to_condition(condition_data as Dictionary))
			for action_data in row_data.get("actions", []):
				if not (action_data is Dictionary):
					continue
				if str((action_data as Dictionary).get("kind", "action")) == "raw":
					var inline_raw: RawCodeRow = RawCodeRow.new()
					inline_raw.code = str((action_data as Dictionary).get("code", ""))
					inline_raw.enabled = bool((action_data as Dictionary).get("enabled", true))
					event.actions.append(inline_raw)
				else:
					event.actions.append(_dict_to_action(action_data as Dictionary))
			for sub_data in row_data.get("sub_events", []):
				if sub_data is Dictionary:
					var sub_row: Resource = _dict_to_row(sub_data as Dictionary)
					if sub_row != null:
						event.sub_events.append(sub_row)
			for variable_data in row_data.get("local_variables", []):
				if variable_data is Dictionary:
					event.local_variables.append(_dict_to_variable(variable_data as Dictionary))
			return event
		"group":
			var group: EventGroup = EventGroup.new()
			group.group_name = str(row_data.get("name", "Group"))
			group.name = group.group_name
			group.description = str(row_data.get("description", ""))
			group.enabled = bool(row_data.get("enabled", true))
			for child_data in row_data.get("children", []):
				if child_data is Dictionary:
					var child_row: Resource = _dict_to_row(child_data as Dictionary)
					if child_row != null:
						group.events.append(child_row)
			return group
		"comment":
			var comment: CommentRow = CommentRow.new()
			comment.text = str(row_data.get("text", ""))
			comment.enabled = bool(row_data.get("enabled", true))
			return comment
		"raw":
			var raw_block: RawCodeRow = RawCodeRow.new()
			raw_block.code = str(row_data.get("code", ""))
			raw_block.enabled = bool(row_data.get("enabled", true))
			return raw_block
		"signal":
			var signal_row: SignalRow = SignalRow.new()
			signal_row.signal_name = str(row_data.get("name", "my_signal"))
			signal_row.params = PackedStringArray(row_data.get("params", []))
			signal_row.enabled = bool(row_data.get("enabled", true))
			return signal_row
		"enum":
			var enum_row: EnumRow = EnumRow.new()
			enum_row.enum_name = str(row_data.get("name", "State"))
			enum_row.members = PackedStringArray(row_data.get("members", []))
			enum_row.enabled = bool(row_data.get("enabled", true))
			return enum_row
		"variable":
			return _dict_to_variable(row_data)
	return null


## The other way round: what _connect_to_dict wrote, put on a pasted event. A key of another type is passed over.
static func _dict_to_connect(data: Dictionary, event: EventRow) -> void:
	event.trigger_source_path = str(data.get("source", ""))
	event.trigger_args = str(data.get("args", ""))
	if data.get("params") is Dictionary:
		event.trigger_params = data["params"]
	event.connect_short = bool(data.get("connect_short", false))
	event.readable_handler_name = bool(data.get("readable_handler_name", false))
	for key: String in CONNECT_METAS:
		if typeof(data.get(key)) == CONNECT_METAS[key][1]:
			event.set_meta(CONNECT_METAS[key][0], data[key])


static func _dict_to_condition(data: Dictionary) -> ACECondition:
	var condition: ACECondition = ACECondition.new()
	condition.provider_id = str(data.get("provider_id", "Core"))
	condition.ace_id = str(data.get("ace_id", ""))
	condition.params = data.get("params", {}) if data.get("params", {}) is Dictionary else {}
	condition.negated = bool(data.get("negated", false))
	condition.enabled = bool(data.get("enabled", true))
	condition.codegen_template = str(data.get("codegen_template", ""))
	return condition


static func _dict_to_action(data: Dictionary) -> ACEAction:
	var action: ACEAction = ACEAction.new()
	action.provider_id = str(data.get("provider_id", "Core"))
	action.ace_id = str(data.get("ace_id", ""))
	action.params = data.get("params", {}) if data.get("params", {}) is Dictionary else {}
	action.is_awaited = bool(data.get("is_awaited", false))
	action.comment = str(data.get("comment", ""))
	action.note_above = str(data.get("note_above", ""))
	action.note_above_marker = str(data.get("note_above_marker", ""))
	action.enabled = bool(data.get("enabled", true))
	action.codegen_template = str(data.get("codegen_template", ""))
	return action


static func _dict_to_variable(data: Dictionary) -> LocalVariable:
	var variable: LocalVariable = LocalVariable.new()
	variable.name = str(data.get("name", ""))
	variable.type_name = str(data.get("type_name", "Variant"))
	variable.default_value = data.get("default_value", null)
	variable.expression_default = bool(data.get("default_is_code", false))
	variable.is_constant = bool(data.get("is_constant", false))
	variable.exported = bool(data.get("exported", false))
	variable.description = str(data.get("description", ""))
	return variable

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
		regex.compile("\\b%s\\b" % name_text)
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

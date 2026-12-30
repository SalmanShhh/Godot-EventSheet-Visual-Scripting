# Godot EventSheets - reads the rows of a snippet written in the first form, version 1 of its text.
#
# That form listed the fields it carried by hand. Nothing writes it now (row_text.gd does), but texts of it
# are in chats, posts and saved snippet files, and they paste as they always did. Loaded by path.
@tool
extends RefCounted

## The keys of an event's "connect" entry that hold what the file it was read from said: the meta each is, and its type.
const CONNECT_METAS: Dictionary = {
	"spelling": ["__source_lambda_in_place", TYPE_DICTIONARY], "lambda": ["__source_lambda_connect", TYPE_DICTIONARY],
	"lambda_id": ["__lambda_connect_id", TYPE_STRING], "line": ["__source_connect_line", TYPE_STRING],
	"head": ["__source_trigger_header", TYPE_STRING], "head_respelled": ["__source_trigger_header_spelled", TYPE_BOOL],
	"filter": ["__source_guard_lines", TYPE_PACKED_STRING_ARRAY],
}


static func row(row_data: Dictionary) -> Resource:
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
				_connect_event(connect_data as Dictionary, event)
			var trigger_data: Variant = row_data.get("trigger")
			if trigger_data is Dictionary and not (trigger_data as Dictionary).is_empty():
				event.trigger = condition(trigger_data)
			for condition_data in _list(row_data, "conditions"):
				if condition_data is Dictionary:
					event.conditions.append(condition(condition_data as Dictionary))
			for action_data in _list(row_data, "actions"):
				if not (action_data is Dictionary):
					continue
				if str((action_data as Dictionary).get("kind", "action")) == "raw":
					var inline_raw: RawCodeRow = RawCodeRow.new()
					inline_raw.code = str((action_data as Dictionary).get("code", ""))
					inline_raw.enabled = bool((action_data as Dictionary).get("enabled", true))
					event.actions.append(inline_raw)
				else:
					event.actions.append(action(action_data as Dictionary))
			for sub_data in _list(row_data, "sub_events"):
				if sub_data is Dictionary:
					var sub_row: Resource = row(sub_data as Dictionary)
					if sub_row != null:
						event.sub_events.append(sub_row)
			for variable_data in _list(row_data, "local_variables"):
				if variable_data is Dictionary:
					event.local_variables.append(_variable(variable_data as Dictionary))
			return event
		"group":
			var group: EventGroup = EventGroup.new()
			group.group_name = str(row_data.get("name", "Group"))
			group.name = group.group_name
			group.description = str(row_data.get("description", ""))
			group.enabled = bool(row_data.get("enabled", true))
			for child_data in _list(row_data, "children"):
				if child_data is Dictionary:
					var child_row: Resource = row(child_data as Dictionary)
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
			signal_row.params = PackedStringArray(_list(row_data, "params"))
			signal_row.enabled = bool(row_data.get("enabled", true))
			return signal_row
		"enum":
			var enum_row: EnumRow = EnumRow.new()
			enum_row.enum_name = str(row_data.get("name", "State"))
			enum_row.members = PackedStringArray(_list(row_data, "members"))
			enum_row.enabled = bool(row_data.get("enabled", true))
			return enum_row
		"variable":
			return _variable(row_data)
	return null


## The list under `key`, empty when a damaged text has something else there.
static func _list(data: Dictionary, key: String) -> Array:
	return Array(data[key]) if data.get(key) is Array or data.get(key) is PackedStringArray else []


## What the entry holds, put on a pasted event. A key of another type is passed over.
static func _connect_event(data: Dictionary, event: EventRow) -> void:
	event.trigger_source_path = str(data.get("source", ""))
	event.trigger_args = str(data.get("args", ""))
	if data.get("params") is Dictionary:
		event.trigger_params = data["params"]
	event.connect_short = bool(data.get("connect_short", false))
	event.readable_handler_name = bool(data.get("readable_handler_name", false))
	for key: String in CONNECT_METAS:
		if typeof(data.get(key)) == CONNECT_METAS[key][1]:
			event.set_meta(CONNECT_METAS[key][0], data[key])


static func condition(data: Dictionary) -> ACECondition:
	var made: ACECondition = ACECondition.new()
	made.provider_id = str(data.get("provider_id", "Core"))
	made.ace_id = str(data.get("ace_id", ""))
	made.params = data.get("params", {}) if data.get("params", {}) is Dictionary else {}
	made.negated = bool(data.get("negated", false))
	made.enabled = bool(data.get("enabled", true))
	made.codegen_template = str(data.get("codegen_template", ""))
	return made


static func action(data: Dictionary) -> ACEAction:
	var made: ACEAction = ACEAction.new()
	made.provider_id = str(data.get("provider_id", "Core"))
	made.ace_id = str(data.get("ace_id", ""))
	made.params = data.get("params", {}) if data.get("params", {}) is Dictionary else {}
	made.is_awaited = bool(data.get("is_awaited", false))
	made.comment = str(data.get("comment", ""))
	made.note_above = str(data.get("note_above", ""))
	made.note_above_marker = str(data.get("note_above_marker", ""))
	made.enabled = bool(data.get("enabled", true))
	made.codegen_template = str(data.get("codegen_template", ""))
	return made


static func _variable(data: Dictionary) -> LocalVariable:
	var variable: LocalVariable = LocalVariable.new()
	variable.name = str(data.get("name", ""))
	variable.type_name = str(data.get("type_name", "Variant"))
	variable.default_value = data.get("default_value", null)
	variable.expression_default = bool(data.get("default_is_code", false))
	variable.is_constant = bool(data.get("is_constant", false))
	variable.exported = bool(data.get("exported", false))
	variable.description = str(data.get("description", ""))
	return variable

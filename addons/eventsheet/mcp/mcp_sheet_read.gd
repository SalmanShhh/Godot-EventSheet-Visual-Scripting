# Godot EventSheets - MCP server: what read_sheet says about a row.
#
# A row is answered under the names read_sheet has always used, and then EVERY OTHER stored property of
# its resource that is not at its default is answered under its own name. So a property added to a row
# tomorrow is answered without a line here; only what says nothing about what the row does (how the file
# was laid out, what the canvas has folded) is left out, by name, below.
#
# Works on the resources it is handed and nothing else - no file, no editor.
@tool
extends RefCounted

const ROW_EDITS := preload("res://addons/eventsheet/mcp/mcp_row_edits.gd")

## Stored properties left out on purpose, per resource class: the file's spelling and layout, canvas
## state, internal ids, and older aliases another answered key already covers.
const LEFT_OUT: Dictionary = {
	"EventRow": ["event_uid", "connect_short", "readable_handler_name"],
	"ACECondition": ["negation_wrapped", "plain_negation", "folds_literals", "comment_marker"],
	"ACEAction": ["folds_literals", "comment_marker", "note_above_marker", "written_params"],
	"EventGroup": ["group_uid", "collapsed", "expanded", "color_tag", "custom_color"],
	"CommentRow": ["source_marker", "written_in_place", "blank_lines_before", "blank_lines_after", "color_tag", "custom_color"],
	"LocalVariable": ["type", "kept_list_spelling", "spaced_colon", "leading_lines", "written_value", "trailing_marker"],
	"RawCodeRow": ["source_line", "lift_note"],
	"SignalRow": ["head_layout", "leading_lines", "empty_brackets"],
	"EventFunction": ["lifted_unannotated", "annotation_lines", "codegen_prefix_known", "lean_annotations",
		"no_codegen_annotation", "head_layout", "head_note_marker", "no_return_annotation", "return_type"],
}


## The file lines of each row, the words the canvas shows for it (by address), and the script the sheet
## writes (for a row kind whose content is the code it writes).
static func new_context() -> Dictionary:
	return {"lines": {}, "words": {}, "written": PackedStringArray()}


static func rows(list: Array, prefix: String, context: Dictionary) -> Array:
	var serialized: Array = []
	for index: int in range(list.size()):
		var entry: Dictionary = row(list[index], ROW_EDITS.child_address(prefix, index), context)
		if not entry.is_empty():
			serialized.append(entry)
	return serialized


static func functions(list: Array, context: Dictionary) -> Array:
	var serialized: Array = []
	for event_function: Variant in list:
		if event_function is EventFunction:
			serialized.append(row(event_function, ROW_EDITS.FUNCTION_PREFIX + (event_function as EventFunction).function_name, context))
	return serialized


## One row, event function, condition, action or other resource of a sheet. `address` is "" for what has
## no address of its own.
static func row(resource: Variant, address: String, context: Dictionary) -> Dictionary:
	if not (resource is Resource):
		return {}
	var here: Resource = resource as Resource
	var entry: Dictionary = {}
	var said: PackedStringArray = PackedStringArray()
	if here is EventRow:
		var event: EventRow = here as EventRow
		var trigger: Dictionary = {"provider": event.trigger_provider_id, "id": event.trigger_id}
		if not event.trigger_params.is_empty():
			trigger["params"] = _plain(event.trigger_params, context)
		if not event.trigger_source_path.is_empty():
			trigger["source"] = event.trigger_source_path
		if not event.trigger_args.is_empty():
			trigger["args"] = event.trigger_args
		if event.trigger != null:
			trigger["condition"] = row(event.trigger, "", context)
		entry = {
			"kind": "event",
			"trigger": trigger,
			"conditions": _list(event.conditions, context),
			"actions": _list(event.actions, context),
			"pick_filters": event.pick_filters.size(),
			"sub_events": [] if address.is_empty() else rows(event.sub_events, address, context),
			"enabled": event.enabled
		}
		if address.is_empty():
			entry["sub_events"] = _list(event.sub_events, context)
		if not event.pick_filters.is_empty():
			entry["picks"] = _list(event.pick_filters, context)
		said = ["trigger_provider_id", "trigger_id", "trigger_params", "trigger_source_path", "trigger_args",
			"trigger", "conditions", "actions", "pick_filters", "sub_events", "enabled"]
	elif here is EventFunction:
		var event_function: EventFunction = here as EventFunction
		var params: Array = []
		for param: Variant in event_function.params:
			if param is ACEParam:
				var named: Dictionary = {"id": (param as ACEParam).id, "type": (param as ACEParam).type_name}
				_add_rest(named, param as Resource, ["id", "type_name"], context)
				params.append(named)
		var body: Array = event_function.events if not event_function.events.is_empty() else event_function.rows
		entry = {"kind": "function", "name": event_function.function_name, "params": params,
			"exposed": event_function.expose_as_ace, "rows": rows(body, address, context)}
		if not event_function.return_type_name.is_empty():
			entry["returns"] = event_function.return_type_name
		elif event_function.return_type != TYPE_NIL:
			entry["returns"] = type_string(event_function.return_type)
		said = ["function_name", "params", "expose_as_ace", "events", "rows", "return_type_name"]
	elif here is ACECondition or here is ACEAction:
		var params: Variant = here.get("params")
		if (params as Dictionary).is_empty():
			params = here.get("parameters")
		entry = {"kind": "ace", "provider": str(here.get("provider_id")), "id": str(here.get("ace_id")),
			"params": _plain(params, context), "codegen_template": str(here.get("codegen_template"))}
		said = ["provider_id", "ace_id", "params", "parameters", "codegen_template"]
	elif here is EventGroup:
		var group: EventGroup = here as EventGroup
		entry = {"kind": "group", "name": group.display_name(), "description": group.description,
			"enabled": group.enabled, "children": rows(ROW_EDITS.children_of(group) as Array, address, context)}
		said = ["name", "group_name", "description", "enabled", "events", "rows"]
	elif here is CommentRow:
		entry = {"kind": "comment", "text": (here as CommentRow).text}
		said = ["text"]
	elif here is LocalVariable:
		var variable: LocalVariable = here as LocalVariable
		entry = {"kind": "variable", "name": variable.name, "type": variable.type_name, "default": variable.default_value}
		said = ["name", "type_name", "default_value"]
	elif here is MatchCase:
		# The pattern is what the branch is, `_` included.
		entry = {"kind": "match_case", "pattern": (here as MatchCase).pattern}
		said = ["pattern"]
	elif here is EnumRow:
		entry = {"kind": "enum", "name": (here as EnumRow).enum_name, "members": Array((here as EnumRow).members)}
		said = ["enum_name", "members"]
	elif here is RawCodeRow:
		entry = {"kind": "gdscript", "code": (here as RawCodeRow).code}
		said = ["code"]
	elif here is SignalRow:
		var declared: SignalRow = here as SignalRow
		entry = {"kind": "signal", "name": declared.signal_name, "params": Array(declared.params)}
		said = ["signal_name", "params"]
	else:
		entry = {"kind": ROW_EDITS.kinds_of([here])[0]}
		var script: Script = here.get_script() as Script
		# A row kind that has no name of its own says which one it is; a part of a row is named by its class.
		if script != null:
			if address.is_empty() and str(entry["kind"]) == "Resource":
				entry["kind"] = str(script.get_global_name()).to_snake_case()
			else:
				entry["row_class"] = str(script.get_global_name())
	_add_rest(entry, here, said, context)
	if here is EventRow and entry.get("else") == "else" and not (here as EventRow).conditions.is_empty():
		entry["else"] = "else_if"
	if not address.is_empty():
		entry["address"] = address
		var span: Array = (context["lines"] as Dictionary).get(str(here.get_instance_id()), [])
		if not span.is_empty():
			entry["lines"] = span
			# A row kind with no answer of its own says what it writes.
			if said.is_empty() or here is SignalRow:
				entry["code"] = "\n".join((context["written"] as PackedStringArray).slice(int(span[0]) - 1, int(span[1])))
		if (context["words"] as Dictionary).has(address):
			entry["words"] = context["words"][address]
	return entry


static func _list(list: Array, context: Dictionary) -> Array:
	var serialized: Array = []
	for element: Variant in list:
		serialized.append(_plain(element, context))
	return serialized


## Every stored property of `resource` that is not in `said`, not left out, and not at its default.
static func _add_rest(entry: Dictionary, resource: Resource, said: PackedStringArray, context: Dictionary) -> void:
	var script: Script = resource.get_script() as Script
	if script == null:
		return
	var left_out: Array = LEFT_OUT.get(str(script.get_global_name()), [])
	var fresh: Resource = script.new() as Resource
	for property: Dictionary in resource.get_property_list():
		var usage: int = int(property["usage"])
		if usage & PROPERTY_USAGE_STORAGE == 0 or usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var name: String = str(property["name"])
		if said.has(name) or left_out.has(name):
			continue
		var value: Variant = resource.get(name)
		var usual: Variant = fresh.get(name)
		if typeof(value) == typeof(usual) and value == usual:
			continue
		match name:
			"else_mode":
				entry["else"] = "else" if int(value) == EventRow.ElseMode.ELSE else "else_if"
			"condition_mode", "filter_mode":
				entry[name] = "or" if int(value) == EventRow.ConditionMode.OR else "and"
			"collection_kind":
				entry[name] = str(PickFilter.CollectionKind.find_key(int(value))).to_lower()
			"style" when resource is CommentRow:
				entry[name] = str(CommentRow.CommentStyle.find_key(int(value))).to_lower()
			_:
				entry[name] = _plain(value, context)


## A value as JSON can carry it; a resource inside one is answered like any other.
static func _plain(value: Variant, context: Dictionary) -> Variant:
	if value is Resource:
		return row(value, "", context)
	if value is Array:
		return _list(value as Array, context)
	if value is Dictionary:
		var copy: Dictionary = {}
		for key: Variant in value as Dictionary:
			copy[str(key)] = _plain((value as Dictionary)[key], context)
		return copy
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return value
		TYPE_STRING_NAME, TYPE_NODE_PATH:
			return str(value)
		TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY:
			return Array(value)
	return var_to_str(value)

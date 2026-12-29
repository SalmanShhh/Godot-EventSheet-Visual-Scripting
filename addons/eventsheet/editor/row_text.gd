# Godot EventSheets - the rows of a sheet as data that a snippet's text can hold, and back.
#
# A row is written as {"@row": its class} and every stored property that is not at its default, whatever the
# class declares, so a property added to a row class later travels without a word here. Only the classes in KINDS
# are made when a text is read: the text names one of them, never a script or a path. A class or a property this
# version does not have, or a value of another type, refuses the text whole rather than pasting part of it.
# Loaded by path, at the first copy or paste.
@tool
extends RefCounted

const ROW_KEY := "@row"
const META := "metadata/"

## Every class a sheet's rows are made of, and its file in the folder of those classes.
const KINDS: Dictionary = {
	"EventRow": "event_row", "ACECondition": "ace_condition", "ACEAction": "ace_action", "ACEParam": "ace_param",
	"PickFilter": "pick_filter", "MatchRow": "match_row", "MatchCase": "match_case", "CommentRow": "comment_row",
	"RawCodeRow": "raw_code_row", "LocalVariable": "local_variable", "EnumRow": "enum_row", "SignalRow": "signal_row",
	"CustomBlockRow": "custom_block_row", "CollectionDeclRow": "collection_decl_row", "InnerClassRow": "inner_class_row",
	"EventGroup": "event_group", "EventSheetResource": "event_sheet", "EventFunction": "event_function",
	"EventAnchorRow": "event_anchor_row", "FunctionAnchorRow": "function_anchor_row",
	"MomentBlockRow": "moment_block_row", "MomentStepRow": "moment_step_row",
	"TimelineRow": "timeline_row", "TimelineStep": "timeline_step",
}

## The classes that stand in a sheet by themselves. The others are a part of one of these.
const WHOLE_ROWS: Array[String] = ["EventRow", "EventGroup", "CommentRow", "RawCodeRow", "LocalVariable", "EnumRow",
	"SignalRow", "CustomBlockRow", "CollectionDeclRow", "InnerClassRow", "MomentBlockRow", "TimelineRow"]

## What a row knows of the scene or the file it stands in, which is not so where it is pasted: the compiler asks
## the scene the pasted event ends up in, and a group's uid in its file is that group's.
const STAYS_BEHIND: Array[String] = ["metadata/__scene_connected", "metadata/__scene_source_class", "metadata/__source_group_slug"]


## The class of `value` as KINDS names it, "" for anything that is no row.
static func kind_of(value: Variant) -> String:
	var script: Script = (value as Object).get_script() if value is Object else null
	var kind: String = str(script.get_global_name()) if script != null else ""
	return kind if KINDS.has(kind) else ""


## True for a row that stands in a sheet by itself.
static func is_whole(value: Variant) -> bool:
	return WHOLE_ROWS.has(kind_of(value))


## The selected rows without those that go with another of them, such as the branches of a selected event's match.
static func without_parts(resources: Array) -> Array:
	var inside: Array[Resource] = every_row(resources.filter(is_whole))
	return resources.filter(func(resource: Resource) -> bool: return is_whole(resource) or not inside.has(resource))


static func _new(kind: String) -> Resource:
	return load("res://addons/eventforge/resources/%s.gd" % KINDS[kind]).new()


## The stored properties of a row, the notes kept on it as metadata among them: name -> what Godot says of it.
static func stored(row: Resource) -> Dictionary:
	var found: Dictionary = {}
	for property: Dictionary in row.get_property_list():
		var name: String = property["name"]
		if int(property["usage"]) & PROPERTY_USAGE_STORAGE and name != "script" and not name.begins_with("resource_"):
			found[name] = property
	return found


## `value` as data. What no text can carry is left out and named in `lost`.
static func write(value: Variant, lost: Array = [], holder: String = "") -> Variant:
	if value is Array and _may_hold_rows(value):
		return Array((value as Array).map(func(item: Variant) -> Variant: return write(item, lost, holder)))
	if value is Dictionary and _may_hold_rows(value):
		var entries: Dictionary = {}
		for key: Variant in value:
			if key is Object or key is String and key == ROW_KEY:
				lost.append(holder)
			else:
				entries[key] = write(value[key], lost, holder)
		return entries
	if typeof(value) in [TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID] and value != null:
		var kind: String = kind_of(value)
		if kind.is_empty():
			lost.append(holder)
			return null
		var row: Resource = value
		var data: Dictionary = {ROW_KEY: kind}
		var plain: Resource = _new(kind)
		for name: String in stored(row):
			var held: Variant = row.get(name)
			var usual: Variant = plain.get(name)
			if not STAYS_BEHIND.has(name) and (typeof(held) != typeof(usual) or held != usual):
				data[name] = write(held, lost, _called(row, name))
		return data
	return value


## `data` back as what it was written from. `faults` is filled when it holds something this version cannot make.
static func read(data: Variant, faults: Array) -> Variant:
	if data is Array and _may_hold_rows(data):
		return Array((data as Array).map(func(item: Variant) -> Variant: return read(item, faults)))
	if not (data is Dictionary and _may_hold_rows(data)):
		return data
	if not (data as Dictionary).has(ROW_KEY):
		var entries: Dictionary = {}
		for key: Variant in data:
			entries[key] = read(data[key], faults)
		return entries
	var kind: String = str(data[ROW_KEY])
	if not KINDS.has(kind):
		faults.append(kind)
		return null
	var row: Resource = _new(kind)
	var properties: Dictionary = stored(row)
	for name: Variant in data:
		if not (name is String and name == ROW_KEY) and not _put(row, str(name), properties, read(data[name], faults)):
			faults.append("%s.%s" % [kind, name])
	return row


## Gives `row` one value read from a text, false when it has no such property or the value is of another type.
static func _put(row: Resource, name: String, properties: Dictionary, value: Variant) -> bool:
	if name.begins_with(META) and name.trim_prefix(META).is_valid_ascii_identifier():
		row.set_meta(name.trim_prefix(META), value)
		return true
	if not properties.has(name):
		return false
	var property: Dictionary = properties[name]
	var type: int = property["type"]
	if type == TYPE_NIL:
		row.set(name, value)
		return true
	if typeof(value) != type:
		return false
	if type == TYPE_OBJECT and not str(property["class_name"]) in ["Resource", kind_of(value)]:
		return false
	if type == TYPE_ARRAY and (row.get(name) as Array).is_typed():
		var held: Array = row.get(name)
		for item: Variant in value:
			if typeof(item) != held.get_typed_builtin() or held.get_typed_script() != null and item.get_script() != held.get_typed_script():
				return false
		held.assign(value)
		return true
	row.set(name, value)
	return true


## False for a list or dictionary typed to hold plain values: it goes into the text as it is, type and all.
static func _may_hold_rows(value: Variant) -> bool:
	if value is Array:
		return not (value as Array).is_typed() or (value as Array).get_typed_builtin() == TYPE_OBJECT
	return not (value as Dictionary).is_typed_value() or (value as Dictionary).get_typed_value_builtin() == TYPE_OBJECT


## Every row in `value`, itself and all it holds at any depth.
static func every_row(value: Variant, found: Array[Resource] = []) -> Array[Resource]:
	if value is Array or value is Dictionary:
		if _may_hold_rows(value):
			for item: Variant in (value if value is Array else (value as Dictionary).values()):
				every_row(item, found)
	elif not kind_of(value).is_empty():
		found.append(value)
		for name: String in stored(value):
			every_row((value as Resource).get(name), found)
	return found


## Names in `lost` each variable of `sheet` that the written rows use and whose value no text can carry.
static func write_variables(datas: Array, sheet: EventSheetResource, lost: Array) -> void:
	var needed: Dictionary = EventSheetSnippet._collect_required_variables(datas, sheet)
	for name: String in needed:
		write(needed[name], lost, EventSheetL10n.translate("the value of %s") % name)


## The one line that says why `resources` are not copied, "" when a text carries all of them.
static func refusal(resources: Array, sheet: EventSheetResource) -> String:
	for resource: Variant in resources:
		var lost: Array = []
		if resource is EventFunction:
			lost.append(EventSheetL10n.translate("the function %s") % (resource as EventFunction).function_name)
		elif not is_whole(resource):
			lost.append(EventSheetL10n.translate("a branch or a step without its event"))
		else:
			write_variables([write(resource, lost)], sheet, lost)
		if not lost.is_empty():
			return refused(lost[0])
	return ""


static func refused(thing: String) -> String:
	return EventSheetL10n.translate("Nothing copied: %s cannot be copied. Take it out of the selection, then try again.") % thing


## A value in the words of the refusal: by the name of the row that holds it, else by the field it is in.
static func _called(row: Resource, field: String) -> String:
	for name: String in ["name", "function_name", "ace_id", "kind_id"]:
		if name in row and not str(row.get(name)).is_empty():
			return EventSheetL10n.translate("the value of %s") % row.get(name)
	return EventSheetL10n.translate("the value of %s") % field


## Gives copied rows ids of their own, at any depth: the events and groups, and with `token` (a new one at each
## call) the names that conditions and actions declare. Two copies sharing one would be one timer, or a variable
## declared twice.
static func give_ids(rows: Variant, token: Callable = Callable()) -> void:
	var given: Dictionary = {}
	var found: Array[Resource] = every_row(rows)
	for row: Resource in found:
		if row is EventRow:
			var id: String = EventRow._generate_short_uid()
			given[(row as EventRow).event_uid] = id
			(row as EventRow).event_uid = id
		elif row is EventGroup:
			(row as EventGroup).group_uid = EventGroup.new().group_uid
		elif token.is_valid() and row is ACECondition and not (row as ACECondition).member_declaration.is_empty():
			_give_names(row, "member_declaration", ["member_declaration", "codegen_template", "codegen_prelude", "codegen_on_true", "codegen_on_exit"], token)
		elif token.is_valid() and row is ACEAction and (row as ACEAction).codegen_template.contains("__"):
			_give_names(row, "codegen_template", ["codegen_template"], token)
	for row: Resource in found:
		if row is EventAnchorRow:
			var uids: PackedStringArray = (row as EventAnchorRow).event_uids
			(row as EventAnchorRow).event_uids = PackedStringArray(Array(uids).map(func(uid: String) -> String: return given.get(uid, uid)))


## The ids baked into the names that `read_from` declares, new in each of `fields`.
static func _give_names(row: Resource, read_from: String, fields: Array[String], token: Callable) -> void:
	var stale: Dictionary = {}
	for found: RegExMatch in RegEx.create_from_string("__[a-z_]+_([0-9a-f]{8})\\b").search_all(row.get(read_from)):
		stale[found.get_string(1)] = true
	for id: String in stale:
		var id_now: String = token.call()
		for field: String in fields:
			row.set(field, str(row.get(field)).replace(id, id_now))


## What a snippet's text holds, null when it is not plain values. Godot runs the scripts and makes the objects a
## text names while it reads it, so one that names any is not read. Outside its quotes a text written here has no
## such word, and no semicolon, which would start a comment and hide one.
static func parse(text: String) -> Variant:
	var outside: String = RegEx.create_from_string("(?s)\"(?:[^\"\\\\]++|\\\\.)*+\"").sub(text, "\"\"", true)
	if RegEx.create_from_string("\\b(?:Object|\\w*Resource)\\b|;").search(outside) != null:
		return null
	return str_to_var(text)

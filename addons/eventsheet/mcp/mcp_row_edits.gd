# Godot EventSheets - MCP server: where a row is, and the edits that move rows.
#
# A row is named by its ADDRESS: the indices from the top of the sheet down to it, joined with "/".
# "3" is the fourth top-level row; "3/0" is the first row inside it (an event's first sub-event, or a
# group's first child). The empty address is the sheet itself, which is what "insert at the top level"
# names. A function's body is addressed from its name: "fn:take_damage" is the function and
# "fn:take_damage/0" its first row. read_sheet hands every row its address, so an assistant reads one and passes it straight
# back. An address is a place, not a handle: an insert or a delete above a row moves it, so a client
# reads the sheet again after a structural edit rather than reusing addresses it held from before.
#
# Every function here works on the sheet it is handed and nothing else - no file, no editor. The
# server decides where that sheet comes from (the open tab, through the undo funnel, or the file on
# disk) and what happens to it afterwards.
@tool
extends RefCounted

## What opens an address inside a function's body. No index can be read as it.
const FUNCTION_PREFIX := "fn:"


## The rows directly under `container`: a sheet's top level, an event's sub-events, or a group's
## children. A group written before `events` existed keeps them in `rows`, and is read from there
## while `events` is empty, exactly as the compiler reads it. Null for a row that holds no rows.
static func children_of(container: Object) -> Variant:
	if container is EventSheetResource:
		return (container as EventSheetResource).events
	if container is EventRow:
		return (container as EventRow).sub_events
	if container is EventGroup:
		var group: EventGroup = container as EventGroup
		return group.rows if group.events.is_empty() and not group.rows.is_empty() else group.events
	if container is EventFunction:
		var event_function: EventFunction = container as EventFunction
		return event_function.rows if event_function.events.is_empty() and not event_function.rows.is_empty() else event_function.events
	return null


static func child_address(prefix: String, index: int) -> String:
	return str(index) if prefix.is_empty() else "%s/%d" % [prefix, index]


## The function an address opens in, or null when it names none.
static func function_of(sheet: EventSheetResource, address: String) -> EventFunction:
	var trimmed: String = address.strip_edges()
	if not trimmed.begins_with(FUNCTION_PREFIX):
		return null
	var name: String = trimmed.trim_prefix(FUNCTION_PREFIX).get_slice("/", 0)
	for entry: Variant in sheet.functions:
		if entry is EventFunction and (entry as EventFunction).function_name == name:
			return entry as EventFunction
	return null


## The indices an address spells, or null when it is not one ("2/x", "-1", "3//1").
static func parse_address(address: String) -> Variant:
	var indices: Array[int] = []
	var trimmed: String = address.strip_edges()
	if trimmed.begins_with(FUNCTION_PREFIX):
		# The steps under the function; the function itself is named, not counted.
		var cut: int = trimmed.find("/")
		if cut < 0:
			return indices
		trimmed = trimmed.substr(cut + 1)
		if trimmed.is_empty():
			return null
	if trimmed.is_empty():
		return indices
	for part: String in trimmed.split("/"):
		if not part.is_valid_int() or part.to_int() < 0:
			return null
		indices.append(part.to_int())
	return indices


## What an address points at: {"row": Resource, "list": Array, "index": int, "parent": Object}, or
## {"error": String}. The empty address is the sheet itself, with no list around it.
static func resolve(sheet: EventSheetResource, address: String) -> Dictionary:
	var indices: Variant = parse_address(address)
	if indices == null:
		return {"error": "\"%s\" is not a row address (indices joined with /, e.g. \"3\" or \"3/0\")." % address}
	var current: Object = sheet
	var list: Variant = null
	var index: int = -1
	var parent: Object = null
	if address.strip_edges().begins_with(FUNCTION_PREFIX):
		current = function_of(sheet, address)
		if current == null:
			return {"error": "There is no function %s on this sheet." % address.strip_edges().get_slice("/", 0).trim_prefix(FUNCTION_PREFIX)}
		parent = sheet
	for step: int in indices as Array[int]:
		var children: Variant = children_of(current)
		if children == null:
			return {"error": "Row %s holds no rows, so there is nothing at %s." % [_address_before(address), address]}
		if step >= (children as Array).size():
			return {"error": "There is no row %s (that level has %d)." % [address, (children as Array).size()]}
		parent = current
		list = children
		index = step
		current = (children as Array)[step]
	return {"row": current, "list": list, "index": index, "parent": parent}


static func _address_before(address: String) -> String:
	var cut: int = address.rfind("/")
	return "the sheet" if cut < 0 else address.left(cut)


## The address of `row` in `sheet`, or "" when the sheet does not hold it. Found by identity, so it is
## the row object itself. A function is "fn:name" and its body rows go on from there.
static func address_of(sheet: EventSheetResource, row: Object) -> String:
	if sheet == null or row == null:
		return ""
	return str(places(sheet).get(row, ""))


## {row: address} for every row of the sheet and of its functions, the functions themselves included.
static func places(sheet: EventSheetResource) -> Dictionary:
	var found: Dictionary = {}
	_collect_places(sheet.events, "", found)
	for entry: Variant in sheet.functions:
		if entry is EventFunction:
			var address: String = FUNCTION_PREFIX + (entry as EventFunction).function_name
			found[entry] = address
			_collect_places(children_of(entry as EventFunction) as Array, address, found)
	return found


static func _collect_places(rows: Array, prefix: String, into: Dictionary) -> void:
	for index: int in range(rows.size()):
		var row: Variant = rows[index]
		if not (row is Object):
			continue
		var here: String = child_address(prefix, index)
		into[row] = here
		var children: Variant = children_of(row as Object)
		if children != null:
			_collect_places(children as Array, here, into)


## Puts `rows` under the row at `parent_address` (empty = the top level), starting at `position`.
## A negative position, or one past the end, appends. Returns "" or the reason nothing was inserted.
static func insert(sheet: EventSheetResource, parent_address: String, position: int, rows: Array) -> String:
	var target: Dictionary = resolve(sheet, parent_address)
	if target.has("error"):
		return str(target.get("error"))
	var children: Variant = children_of(target.get("row") as Object)
	if children == null:
		return "Row %s is not an event or a group, so rows cannot go inside it." % parent_address
	var list: Array = children as Array
	var at: int = list.size() if position < 0 or position > list.size() else position
	for row: Variant in rows:
		list.insert(at, row)
		at += 1
	return ""


## Takes the row at `address` out of the sheet, with everything under it. "" or the reason.
static func delete(sheet: EventSheetResource, address: String) -> String:
	if address.strip_edges().is_empty():
		return "Name the row to delete - the empty address is the whole sheet."
	var target: Dictionary = resolve(sheet, address)
	if target.has("error"):
		return str(target.get("error"))
	if target.get("row") is EventFunction:
		return _whole_function(address)
	(target.get("list") as Array).remove_at(int(target.get("index")))
	return ""


## Puts `rows` where the row at `address` is, in its place and in their order. "" or the reason.
static func replace(sheet: EventSheetResource, address: String, rows: Array) -> String:
	if address.strip_edges().is_empty():
		return "Name the row to edit - the empty address is the whole sheet."
	if rows.is_empty():
		return "Nothing to put in its place - to remove a row, use delete_row."
	var target: Dictionary = resolve(sheet, address)
	if target.has("error"):
		return str(target.get("error"))
	if target.get("row") is EventFunction:
		return _whole_function(address)
	var list: Array = target.get("list") as Array
	var at: int = int(target.get("index"))
	list.remove_at(at)
	for row: Variant in rows:
		list.insert(at, row)
		at += 1
	return ""


static func _whole_function(address: String) -> String:
	return "%s is the function itself. Name one of its rows (%s/0), or add to it with apply_snippet and parent %s. Nothing was changed." % [address, address, address]


## The rows `text` stands for: EventSheet snippet text read as a snippet, anything else read as
## GDScript through the same lossless lift the editor's paste uses (a line it cannot lift stays a
## GDScript block row, so nothing is lost). The `extends` line a bare paste is given is dropped.
static func rows_from_text(text: String) -> Array:
	var rows: Array = []
	if EventSheetSnippet.is_snippet_text(text):
		return EventSheetSnippet.deserialize(text).get("rows", []) as Array
	if text.strip_edges().is_empty():
		return rows
	var converted: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(text)
	if converted == null:
		return rows
	for row: Variant in converted.events:
		if row is RawCodeRow and (row as RawCodeRow).code.strip_edges().begins_with("extends "):
			continue
		rows.append(row)
	return rows


## Every top-level event, the ones inside groups included, in the sheet's order.
static func top_events(sheet: EventSheetResource) -> Array[EventRow]:
	var found: Array[EventRow] = []
	_collect_top_events(sheet.events, found)
	return found


static func _collect_top_events(rows: Array, into: Array[EventRow]) -> void:
	for row: Variant in rows:
		if row is EventRow:
			into.append(row as EventRow)
		elif row is EventGroup:
			_collect_top_events(children_of(row as EventGroup) as Array, into)


## Which If each Else and Else If continues: {the else row: its If, or null when it has none}. Read the
## way the compiler writes a chain - top-level events by the function they share, a nested list as it
## stands, comments looked through, anything else ending the chain, and an Else ending it for good.
static func else_owners(sheet: EventSheetResource) -> Dictionary:
	var owners: Dictionary = {}
	var by_function: Dictionary = {}
	for event: EventRow in top_events(sheet):
		(by_function.get_or_add(EventSheetTriggerResolver.get_trigger_key(event), []) as Array).append(event)
	for key: Variant in by_function:
		_read_chains(by_function[key] as Array, owners)
	for function: Variant in sheet.functions:
		if function is EventFunction:
			_read_chains((function as EventFunction).events, owners)
	return owners


static func _read_chains(rows: Array, owners: Dictionary) -> void:
	var open: EventRow = null
	for row: Variant in rows:
		if row is CommentRow:
			continue
		var event: EventRow = row as EventRow
		if event == null:
			open = null
			continue
		if event.else_mode == EventRow.ElseMode.NONE:
			open = event if event.conditions.any(func(condition: ACECondition) -> bool: return condition != null and condition.enabled) else null
		else:
			owners[event] = open
			if event.conditions.is_empty():
				open = null
		_read_chains(event.sub_events, owners)


## Why an edit is refused for what it does to an Else, or "". An Else left without its If compiles - it
## just runs every time, or joins the If above - so neither the compiler nor Godot would say a word.
## `before` is else_owners from before the edit, with `places` naming those rows' addresses then.
static func else_refusal(before: Dictionary, places: Dictionary, sheet: EventSheetResource) -> String:
	var after: Dictionary = else_owners(sheet)
	for row: EventRow in after:
		var word: String = "Else" if row.conditions.is_empty() else "Else If"
		if not before.has(row):
			if after[row] == null:
				return "An %s needs an If right above it, and there is none there. Nothing was changed." % word
			continue
		if before[row] == null or after[row] == before[row]:
			continue
		var replaced: bool = after[row] != null and address_of(sheet, before[row]).is_empty() and not places.has(after[row])
		if not replaced:
			return "Row %s is the %s of row %s, and this edit would take it away from that If. Edit or delete the %s first (from the last branch up), or replace row %s with edit_row. Nothing was changed." \
				% [str(places.get(row, "")), word, str(places.get(before[row], "")), word, str(places.get(before[row], ""))]
	return ""


## Each row's kind, the way read_sheet names it.
static func kinds_of(rows: Array) -> Array:
	var kinds: Array = []
	for row: Variant in rows:
		if row is EventFunction:
			kinds.append("function")
		elif row is Object and (row as Object).has_method("get_row_kind"):
			kinds.append(str((row as Object).call("get_row_kind")))
		elif row is Object:
			kinds.append(str((row as Object).get_class()))
	return kinds


## Every variable row in the event tree, plus nothing else. A `.gd` sheet declares its members as
## these rows; a stored sheet keeps most of its variables in `sheet.variables` instead.
static func variable_rows(sheet: EventSheetResource) -> Array[LocalVariable]:
	var found: Array[LocalVariable] = []
	_collect_variables(sheet.events, found)
	return found


static func _collect_variables(rows: Array, into: Array[LocalVariable]) -> void:
	for row: Variant in rows:
		if row is LocalVariable:
			into.append(row as LocalVariable)
		elif row is Object:
			var children: Variant = children_of(row as Object)
			if children != null:
				_collect_variables(children as Array, into)

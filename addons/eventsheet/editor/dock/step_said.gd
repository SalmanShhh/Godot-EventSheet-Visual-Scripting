# What the status line says after an undo or a redo, and the showing of the row it changed: the step's
# own name, the number the margin shows for the first changed event, the row brought on screen and
# pulsed once. Loaded by path when a step is first taken back.
extends RefCounted

const ROW_CENTRE: GDScript = preload("res://addons/eventsheet/editor/interaction/row_centre.gd")

## The comparing function of each row class, written once.
static var _comparers: Dictionary = {}


## snapshot instance id -> [the step's name, whether restoring it is the redo]. Kept here rather than
## handed to the step's methods, whose arguments stay the snapshot and the files.
static var _steps: Dictionary = {}


static func remember(before: Resource, after: Resource, step: String) -> void:
	_steps[before.get_instance_id()] = [step, false]
	_steps[after.get_instance_id()] = [step, true]
	# Capped like the tab tags beside it, oldest first.
	while _steps.size() > 1024:
		_steps.erase(_steps.keys()[0])


## `was` is the sheet the step replaced; the dock's current sheet is the one `snapshot` brought back. A
## snapshot with no step behind it (an edit that was refused and taken back) says what it always said.
static func say(dock: Control, was: EventSheetResource, snapshot: Resource, elsewhere: bool) -> String:
	var known: Array = _steps.get(snapshot.get_instance_id(), [])
	if known.is_empty():
		return "Applied undo/redo."
	var step: String = known[0]
	var redone: bool = known[1]
	var name: String = EventSheetL10n.translate(step)
	# The editor runs a new step's own "do" as it commits it: that is the edit, not a redo.
	var manager: Variant = dock._undo_redo_adapter.get_manager()
	if manager != null and manager.has_method("is_committing_action") and manager.is_committing_action():
		return name
	var line: String = EventSheetL10n.translate("Redid: %s" if redone else "Undid: %s") % name
	var found: Dictionary = compare(was, dock._current_sheet)
	if not found.is_empty():
		var number: int = _show(dock, found)
		if number > 0:
			line = EventSheetL10n.translate("%s, event %d") % [line, number]
		if int(found["count"]) > 1:
			line = EventSheetL10n.translate("%s (%d rows changed)") % [line, found["count"]]
	if elsewhere:
		var sheet_name: String = dock._current_sheet_path.get_file()
		line = EventSheetL10n.translate("%s, in %s") % [line,
			sheet_name if not sheet_name.is_empty() else EventSheetL10n.translate("(unsaved EventSheet)")]
	return line


## Brings the found row on screen in the view being read and pulses it in every view. Returns the
## number its margin shows, 0 for a row with none.
static func _show(dock: Control, found: Dictionary) -> int:
	var view: EventSheetViewport = dock._active_view()
	var resource: Resource = found["row"]
	if view == null or resource == null:
		return 0
	var row: EventRowData = ROW_CENTRE.show(view, resource)
	# A function's first step is drawn on the function's own row.
	if row == null:
		row = ROW_CENTRE.show(view, found["owner"])
	if resource is EventRow and not EventSheetAccessibility.reduced_motion():
		for pane: EventSheetViewport in [dock._viewport, dock._multi_view._split_viewport, dock._detached_viewport]:
			if pane != null:
				# Lit, then let go at once: what is left is the fade.
				pane.set_fired_events(PackedStringArray([(resource as EventRow).event_uid]))
				pane.set_fired_events(PackedStringArray())
	return row.event_number if row != null else 0


## The first row of `now` that differs from `was`, as {row, owner, count}; {} when the step changed no
## row. For a deleted row it is the row that now stands in its place. Rows are compared in step and a
## comparison stops at the first field that differs, so the cost stays low on a large sheet.
static func compare(was: EventSheetResource, now: EventSheetResource) -> Dictionary:
	if was == null or now == null:
		return {}
	var old: Array = _rows_of(was)
	var new: Array = _rows_of(now)
	var shortest: int = mini(old.size(), new.size())
	var head: int = 0
	while head < shortest and _same_row(old[head], new[head]):
		head += 1
	if head == old.size() and head == new.size():
		return {}
	var tail: int = 0
	while tail < shortest - head and _same_row(old[old.size() - 1 - tail], new[new.size() - 1 - tail]):
		tail += 1
	var removed: Array = old.slice(head, old.size() - tail)
	var added: Array = new.slice(head, new.size() - tail)
	var at: int = head
	var count: int = maxi(removed.size(), added.size())
	if added.is_empty():
		if at >= new.size() or new[at][1] != removed[0][1]:
			at -= 1
	elif added.size() > 1 and removed.size() == added.size():
		# One row dragged elsewhere leaves the rows it passed one place over.
		if _same_row(added[0], removed[1]) and _same_row(added[-1], removed[0]):
			at = head + added.size() - 1
			count = 1
		elif _same_row(added[0], removed[-1]) and _same_row(added[-1], removed[-2]):
			count = 1
		else:
			count = 0
			for index: int in added.size():
				count += int(not _same_row(removed[index], added[index]))
	if at < 0 or at >= new.size():
		return {"row": null, "owner": null, "count": count}
	return {"row": new[at][0], "owner": new[at][2], "count": count}


## Every row of a sheet in reading order, as [resource, depth, the row it sits under].
static func _rows_of(sheet: EventSheetResource) -> Array:
	var out: Array = []
	_walk(sheet.events, 0, null, out)
	_walk(sheet.functions, 0, null, out)
	return out


static func _walk(rows: Array, depth: int, owner: Resource, out: Array) -> void:
	for entry: Variant in rows:
		var row: Resource = entry as Resource
		if row == null:
			continue
		out.append([row, depth, owner])
		if row is EventRow:
			_walk((row as EventRow).sub_events, depth + 1, row, out)
		elif row is EventGroup or row is EventFunction:
			_walk(row.events if not row.events.is_empty() else row.rows, depth + 1, row, out)


static func _same_row(first: Array, second: Array) -> bool:
	return _same(first[0], second[0])


## Whether two copies of a value hold the same: a resource by its script variables (the lists of rows
## under a row left out), a list entry by entry.
static func _same(first: Variant, second: Variant) -> bool:
	if typeof(first) != typeof(second):
		return false
	if first is Array:
		if first.size() != second.size():
			return false
		for index: int in first.size():
			if not _same(first[index], second[index]):
				return false
		return true
	if not (first is Resource):
		return first == second
	var script: Script = first.get_script()
	if script == null:
		return first.resource_path == second.resource_path
	if second.get_script() != script:
		return false
	var comparer: Variant = _comparers.get(script)
	if comparer == null:
		comparer = _comparer_of(script)
	return comparer.call("same", first, second, _same)


## One function per row class, written from the class's own saved variables: reading them by name one
## after another in a loop costs several times as much on a sheet with thousands of rows.
static func _comparer_of(script: Script) -> Script:
	var lines: PackedStringArray = ["static func same(a: Resource, b: Resource, deeper: Callable) -> bool:"]
	var rows_under: PackedStringArray = []
	if script == EventRow:
		rows_under = ["sub_events"]
	elif script == EventGroup or script == EventFunction:
		rows_under = ["events", "rows"]
	for property: Dictionary in script.get_script_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_STORAGE == 0 or rows_under.has(property["name"]):
			continue
		# A plain value compares as it is. A list or a resource that differs by reference is read through,
		# and so is a Variant, whose two sides may not be of one type.
		var test: String = "a.{0} != b.{0}"
		if property["type"] == TYPE_NIL:
			test = "not deeper.call(a.{0}, b.{0})"
		elif property["type"] in [TYPE_OBJECT, TYPE_ARRAY]:
			test += " and not deeper.call(a.{0}, b.{0})"
		var line: String = "\tif %s: return false" % test.format([property["name"]])
		# The uid first, so two different events part at once.
		if property["name"] == "event_uid":
			lines.insert(1, line)
		else:
			lines.append(line)
	lines.append("\treturn true")
	var written := GDScript.new()
	written.source_code = "\n".join(lines) + "\n"
	written.reload()
	_comparers[script] = written
	return written

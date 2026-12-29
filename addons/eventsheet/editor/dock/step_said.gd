# What the status line says after an undo or a redo, and the showing of the row it changed: the step's
# own name, the number the margin shows for the first changed event, the row brought on screen and
# pulsed once. Loaded by path when a step is first taken back.
extends RefCounted

const ROW_CENTRE: GDScript = preload("res://addons/eventsheet/editor/interaction/row_centre.gd")

## The comparing function of each row class, written once.
static var _comparers: Dictionary = {}


## The plain saved variables of each row class, listed once.
static var _plain_names: Dictionary = {}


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
	var beside: Array = found["beside"]
	# Of the rows a move swapped, the selected one is the one the reader moved. Any selected row shows the place.
	var selected: Array = ROW_CENTRE.selected(view)
	var moved: Array = selected.filter(found.get("swapped", []).has)
	if not moved.is_empty():
		resource = moved[0]
		beside = selected
	var row: EventRowData = ROW_CENTRE.show(view, resource, beside)
	# A function's first step is drawn on the function's own row.
	if row == null:
		row = ROW_CENTRE.show(view, found["owner"], beside)
	if resource is EventRow and not EventSheetAccessibility.reduced_motion():
		for pane: EventSheetViewport in [dock._viewport, dock._multi_view._split_viewport, dock._detached_viewport]:
			if pane != null:
				# Lit, then let go at once: what is left is the fade.
				pane.set_fired_events(PackedStringArray([(resource as EventRow).event_uid]))
				pane.set_fired_events(PackedStringArray())
	return row.event_number if row != null else 0


## The first row of `now` that differs from `was`, as {row, owner, count, beside}; {} when the step changed no
## row. For a deleted row it is the row that now stands in its place. `beside` are the rows that show the place of
## the step as well: those a move swapped and the rows around them, the rows around those that came or went. A move
## also has `swapped`, the rows that changed sides. A row differs when it holds
## something else, sits at another level or has moved; the rows that only shifted past it do not count.
## The unchanged rows at both ends are set aside first, so a small edit stays cheap on a large sheet.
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
	# A drag and rows edited where they stand are told without reading every row's key.
	var block: Vector2i = _moved_block(removed, added)
	if block.y > 0:
		var move: Dictionary = _found(new, head + block.x, block.y, range(head - 1, head + added.size() + 1))
		move["swapped"] = _resources(added)
		return move
	var partner: PackedInt32Array = _same_places(removed, added)
	if partner.is_empty():
		partner = _partners(removed, added)
	var stayed: Dictionary = _in_order(partner)
	var paired: Dictionary = {}
	var touched: int = 0
	var first: int = -1
	for index: int in added.size():
		var from: int = partner[index]
		if from >= 0:
			paired[from] = true
		if stayed.has(index) and _same(removed[from][0], added[index][0]):
			continue
		touched += 1
		if first < 0:
			first = index
	var gone: int = removed.size() - paired.size()
	var first_gone: int = 0
	while first_gone < removed.size() and paired.has(first_gone):
		first_gone += 1
	var at: int = head + first
	if gone > 0 and (first < 0 or first_gone < first):
		at = head + first_gone
		if at >= new.size() or new[at][1] != removed[first_gone][1]:
			at -= 1
	elif first < 0:
		return {}
	var stands: bool = first >= 0 and at == head + first and partner[first] >= 0
	return _found(new, at, maxi(touched, gone), [] if stands else range(at - 1, at + touched + 1))


static func _found(rows: Array, at: int, count: int, places: Array) -> Dictionary:
	if at < 0 or at >= rows.size():
		return {"row": null, "owner": null, "count": count, "beside": []}
	var beside: Array = places.filter(func(place: int) -> bool: return place >= 0 and place < rows.size())
	return {"row": rows[at][0], "owner": rows[at][2], "count": count, "beside": _resources(beside.map(func(place: int) -> Array: return rows[place]))}


static func _resources(entries: Array) -> Array:
	return entries.map(func(entry: Array) -> Resource: return entry[0])


## The partners of a step that left every row where it was: each row its own place. Empty when a row was
## added, removed, moved or put at another level.
static func _same_places(removed: Array, added: Array) -> PackedInt32Array:
	var partner := PackedInt32Array()
	if removed.size() != added.size():
		return partner
	for index: int in added.size():
		var old: Resource = removed[index][0]
		var new: Resource = added[index][0]
		if removed[index][1] != added[index][1] or old.get_script() != new.get_script() \
				or (old is EventRow and (old as EventRow).event_uid != (new as EventRow).event_uid):
			return PackedInt32Array()
		partner.append(index)
	return partner


## For each row of `added`, the index in `removed` of the same row, or -1. An event is the same row by
## its uid, any other by its class and plain values; either way only at the same level.
static func _partners(removed: Array, added: Array) -> PackedInt32Array:
	var waiting: Dictionary = {}
	for index: int in range(removed.size() - 1, -1, -1):
		waiting.get_or_add(_key(removed[index]), []).append(index)
	var partner := PackedInt32Array()
	for entry: Array in added:
		var queue: Array = waiting.get(_key(entry), [])
		partner.append(-1 if queue.is_empty() else int(queue.pop_back()))
	return partner


static func _key(entry: Array) -> String:
	var row: Resource = entry[0]
	if row is EventRow and not (row as EventRow).event_uid.is_empty():
		return "%d %s" % [entry[1], (row as EventRow).event_uid]
	var script: Script = row.get_script()
	if script == null:
		return "%d %s" % [entry[1], row.resource_path]
	var names: Variant = _plain_names.get(script)
	if names == null:
		names = PackedStringArray()
		for property: Dictionary in script.get_script_property_list():
			if int(property["usage"]) & PROPERTY_USAGE_STORAGE != 0 and not property["type"] in [TYPE_OBJECT, TYPE_ARRAY]:
				names.append(property["name"])
		_plain_names[script] = names
	var words: Array = [entry[1], script.resource_path]
	for name: String in names:
		words.append(row.get(name))
	return str(words)


## The added indices whose partners kept their order (the longest such run): those rows did not move.
static func _in_order(partner: PackedInt32Array) -> Dictionary:
	var ends := PackedInt32Array()
	var end_at := PackedInt32Array()
	var before: Dictionary = {}
	for index: int in partner.size():
		if partner[index] < 0:
			continue
		var length: int = ends.bsearch(partner[index])
		before[index] = end_at[length - 1] if length > 0 else -1
		if length == ends.size():
			ends.append(partner[index])
			end_at.append(index)
		else:
			ends[length] = partner[index]
			end_at[length] = index
	var stayed: Dictionary = {}
	var walk: int = -1 if end_at.is_empty() else end_at[-1]
	while walk >= 0:
		stayed[walk] = true
		walk = before[walk]
	return stayed


## (start, size) within `added` of the rows that were moved, when the step did nothing but swap two
## neighbouring stretches of rows; size 0 otherwise. The one that moved is the stretch that is a single
## row with what it holds. Two such are told apart by size (the larger), two that are not by the smaller.
static func _moved_block(removed: Array, added: Array) -> Vector2i:
	var size: int = added.size()
	if size < 2 or removed.size() != size:
		return Vector2i.ZERO
	var lead: String = _key(added[0])
	if _key(removed[0]) == lead:
		return Vector2i.ZERO
	var shift: int = 1
	while shift < size and (removed[shift][1] != added[0][1] or _key(removed[shift]) != lead):
		shift += 1
	if shift == size:
		return Vector2i.ZERO
	for index: int in size:
		if not _same_row(removed[(index + shift) % size], added[index]):
			return Vector2i.ZERO
	var cut: int = size - shift
	var first_is_one: bool = _is_one_row(added, 0, cut)
	var take_first: bool = first_is_one
	if first_is_one == _is_one_row(added, cut, size):
		take_first = cut > shift if first_is_one else cut < shift
	return Vector2i(0, cut) if take_first else Vector2i(cut, shift)


## Whether rows[from:to] is one row and what sits under it.
static func _is_one_row(rows: Array, from: int, to: int) -> bool:
	for index: int in range(from + 1, to):
		if rows[index][1] <= rows[from][1]:
			return false
	return true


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


## Whether two entries of _rows_of are one unchanged row at one level.
static func _same_row(first: Array, second: Array) -> bool:
	return first[1] == second[1] and _same(first[0], second[0])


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

@tool
extends RefCounted

## Regions drawn around events of an opened .gd. The two fences sit among the sheet's own rows, but their
## lines belong inside the function the events compile into, so each pair is carried by the events it
## holds. A fence says it is one of these by the meta below, put on it when it is drawn and when it is
## read back out of a function's body.

const IN_BODY_META: StringName = &"__region_in_body"


## Fills `before`, `after` and `above` ({EventRow: [rows]}) for the body regions of `rows`, and returns the
## rows that are written that way, which the caller writes nowhere else. A pair holding no event of a
## function, and a fence with no partner, are not written: an empty region is never saved.
static func ride(rows: Array, before: Dictionary, after: Dictionary, above: Dictionary) -> Dictionary:
	var carried: Dictionary = {}
	var open: Array[int] = []
	var pairs: Array = []
	for index: int in range(rows.size()):
		var entry: Variant = rows[index]
		if not EventSheetRegionFacts.is_fence(entry) or not (entry as CustomBlockRow).has_meta(IN_BODY_META):
			continue
		carried[entry] = true
		if not EventSheetRegionFacts.is_closing_fence(entry):
			open.append(index)
		elif not open.is_empty():
			pairs.append([open.pop_back(), index])
	# Outer pairs first, so a nested opener lands after the one around it and its closer before it.
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	for pair: Array in pairs:
		var opener: CustomBlockRow = rows[pair[0]]
		var closer: CustomBlockRow = rows[pair[1]]
		# One run for each function the events between the fences belong to.
		var runs: Dictionary = {}
		for event: EventRow in _events_in(rows.slice(int(pair[0]) + 1, int(pair[1]))):
			var key: String = function_of(event)
			if not runs.has(key):
				runs[key] = [event, event]
			runs[key][1] = event
		var notes: Array = []
		var above_index: int = int(pair[0]) - 1
		while above_index >= 0 and rows[above_index] is CommentRow:
			notes.push_front(rows[above_index])
			above_index -= 1
		for run: Array in runs.values():
			_list(before, run[0]).append(opener)
			_list(after, run[1]).push_front(closer)
		# The comments right above the opener stay above it.
		if not runs.is_empty() and not notes.is_empty():
			_list(above, (runs.values()[0] as Array)[0]).append_array(notes)
			for note: Variant in notes:
				carried[note] = true
	return carried


## Which function an event compiles into, as a key.
static func function_of(event: EventRow) -> String:
	return "%s|%s|%s" % [event.trigger_provider_id, event.trigger_id, event.trigger_source_path]


static func _events_in(rows: Array) -> Array[EventRow]:
	var found: Array[EventRow] = []
	for row: Variant in rows:
		if row is EventRow:
			found.append(row)
		elif row is EventGroup:
			found.append_array(_events_in((row as EventGroup).child_rows()))
	return found


static func _list(table: Dictionary, key: Variant) -> Array:
	if not table.has(key):
		table[key] = []
	return table[key]

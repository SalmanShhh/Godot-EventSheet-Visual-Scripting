@tool
extends RefCounted

## Regions drawn around events of an opened .gd. The two fences sit among the sheet's own rows, but their
## lines belong inside the function the events compile into, so each pair is carried by the events it
## holds. A fence says it is one of these by the meta below, put on it when it is drawn and when it is
## read back out of a function's body.

const IN_BODY_META: StringName = &"__region_in_body"


## Set on the two fences "+ Group" makes, so a pair that nothing was put into is not written.
const NEW_META: StringName = &"__region_new"


## Fills `before` and `after` ({EventRow: [rows]}) for the body regions of `rows`, fences and the comments
## between them in the sheet's order, and returns the rows that are written that way or not at all, which
## the caller writes nowhere else. A pair drawn in the editor and left empty is never written. A fence
## with no partner is not written either when it was read from a function's body.
static func ride(rows: Array, before: Dictionary, after: Dictionary) -> Dictionary:
	var carried: Dictionary = {}
	var open: Array[int] = []
	var pairs: Array = []
	for index: int in range(rows.size()):
		var entry: Variant = rows[index]
		if not EventSheetRegionFacts.is_fence(entry):
			continue
		if (entry as CustomBlockRow).has_meta(IN_BODY_META):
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
		var between: Array = rows.slice(int(pair[0]) + 1, int(pair[1]))
		var events: Array[EventRow] = _events_in(between)
		# A pair made in the editor and then filled with events goes inside their function too.
		if not opener.has_meta(IN_BODY_META) and not (not events.is_empty() and between.all(_fits_a_function)):
			if (opener.has_meta(NEW_META) or closer.has_meta(NEW_META)) and between.all(_holds_nothing):
				carried[opener] = true
				carried[closer] = true
			continue
		carried[opener] = true
		carried[closer] = true
		# One run for each function the events between the fences belong to.
		var runs: Dictionary = {}
		for event: EventRow in events:
			var key: String = function_of(event)
			if not runs.has(key):
				runs[key] = [event, event]
			runs[key][1] = event
		if runs.is_empty():
			continue
		var first: Array = runs.values()[0]
		var last: Array = runs.values()[runs.size() - 1]
		# The comments right above each fence stay above it.
		var opener_notes: Array = _notes_above(rows, int(pair[0]), carried)
		var closer_notes: Array = _notes_above(rows, int(pair[1]), carried)
		for run: Array in runs.values():
			if run == first:
				_list(before, run[0]).append_array(opener_notes)
			_list(before, run[0]).append(opener)
			_list(after, run[1]).push_front(closer)
			if run == last:
				for index: int in range(closer_notes.size() - 1, -1, -1):
					_list(after, run[1]).push_front(closer_notes[index])
	return carried


## The comments right above rows[at], marked as written with the events.
static func _notes_above(rows: Array, at: int, carried: Dictionary) -> Array:
	var notes: Array = []
	var index: int = at - 1
	while index >= 0 and rows[index] is CommentRow and not carried.has(rows[index]) \
			and not (rows[index] as CommentRow).written_in_place \
			and not (rows[index] as CommentRow).has_meta(EventForgeRowPlace.CLOSES_FILE_META):
		notes.push_front(rows[index])
		carried[rows[index]] = true
		index -= 1
	return notes


static func _holds_nothing(row: Variant) -> bool:
	return EventSheetRegionFacts.is_fence(row) or (row is RawCodeRow and (row as RawCodeRow).code.strip_edges().is_empty())


static func _fits_a_function(row: Variant) -> bool:
	return row is EventRow or row is EventGroup or row is CommentRow or _holds_nothing(row)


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

# A rebuild of the rows states the sheet's patterns ONCE, and keeps what it stated.
#
# The registry of pattern claims lives exactly as long as one row build. The build used to walk the
# whole file for its claims, clear the registry a few lines later (which threw those claims away),
# and walk the file again the first time anything asked - so every rebuild paid for the walk twice,
# and the nearest-in-family (turret) claim, made only by that first walk, never survived a build at
# all. This pins both halves:
#   1. a built view holds the turret claim its file writes;
#   2. building the rows and drawing every one of them runs the file-level walk once.
# And the row the view starts in is found again among the new rows, whatever gave it a new name.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const P := "rebuild_claims_test"


static func run() -> bool:
	BehaviorShapeReadingTest._write_source()
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external(BehaviorShapeReadingTest.SOURCE_PATH)
	var view: EventSheetViewport = EventSheetViewport.new()
	view.set_ace_registry(EventSheetACERegistry.new())
	view.size = Vector2(1900.0, 1100.0)
	var walks_before: int = EventSheetViewportReadingRows.claim_walks
	view.set_sheet(sheet)
	view.settle_all_row_heights()
	var walks: int = EventSheetViewportReadingRows.claim_walks - walks_before
	var patterns: PackedStringArray = PackedStringArray()
	for claim: Variant in EventSheetPatternFacts.claims(view._sheet):
		patterns.append(str((claim as Dictionary).get("pattern", "")))
	var ok: bool = SUPPORT.pins(P, [
		["a built view holds the turret claim its file writes", patterns.has("turret"), true],
		["a build and a full draw run the file-level claim walk once", walks, 1],
	])
	view.free()
	ok = _rows_above_the_view_are_all_counted() and ok
	return _a_row_is_found_again_in_new_rows() and ok


# Rows are measured from their line count until their words are built, and measuring them all again moves
# the view by what the rows above it gained. A row is counted by where it stood BEFORE the rows above it
# moved it, and the row the view starts in by the share of it that is above the view, so the same row is at
# the same share of its height afterwards.
static func _rows_above_the_view_are_all_counted() -> bool:
	var long_words: String = "a long line of words that wraps over and over in a narrow lane ".repeat(4)
	var script: String = "extends Node\n\nvar health: int = 3\n"
	for index: int in 60:
		script += "\n\nfunc step_%d() -> void:\n\t# %s\n\tprint(\"%s\")\n\tif health > 1:\n\t\tprint(\"%s\")\n" % [index, long_words, long_words, long_words]
	var view: EventSheetViewport = EventSheetViewport.new()
	view.set_ace_registry(EventSheetACERegistry.new())
	view.size = Vector2(900.0, 500.0)
	view.set_sheet(EventSheetGDScriptImporter.new().import_external_source(script))
	var metrics: RefCounted = view._row_metrics_helper
	var last: int = view.get_flat_rows().size() - 1
	var row: int = int(last * 0.8)
	var anchor: float = metrics.row_top(row) + metrics.row_height(row) * 0.4
	var settled: Dictionary = metrics.settle_built_rows(0, last, anchor)
	var moved: float = anchor + float(settled["shift_above"])
	var ok: bool = SUPPORT.pins(P, [
		["the rows were measured before their words were built", settled["changed"], true],
		["the same row is at the top of the view", metrics.row_index_at_y(moved), row],
		["at the same share of its height",
			snappedf((moved - float(metrics.row_top(row))) / float(metrics.row_height(row)), 0.01), 0.4],
	])
	view.free()
	return ok


# An edit copies every row, so a comment has another name after it, and a file read again names its events
# anew too. A row is found by its name or by what it says between the rows that kept theirs; one that is gone
# leaves the view with the nearest one above it.
static func _a_row_is_found_again_in_new_rows() -> bool:
	const CENTRE := preload("res://addons/eventsheet/editor/interaction/row_centre.gd")
	var script: String = "extends Node\n\nvar health: int = 3\n\n\nfunc _process(delta: float) -> void:\n\t# a tick\n\tif health > 90:\n\t\tprint(90)\n"
	for index: int in 20:
		script += "\n\nfunc step_%d() -> void:\n\t# about %d\n\tprint(%d)\n\tif health > %d:\n\t\tprint(1)\n" % [index, index, index, index]
	var added: String = script.replace("func step_3()", "func more() -> void:\n\tprint(9)\n\n\nfunc step_3()")
	var was: EventSheetViewport = _view_of(EventSheetGDScriptImporter.new().import_external_source(script))
	var now: EventSheetViewport = _view_of(EventSheetGDScriptImporter.new().import_external_source(added))
	var at: int = _row_saying(was, '"value": "12"')
	var read_again: Dictionary = CENTRE.followed(now, {"row": at, "into": 4.0, "height": 20.0}, was._flat_rows)
	var gone: Dictionary = CENTRE.followed(was, {"row": _row_saying(now, "func more"), "into": 4.0, "height": 20.0}, now._flat_rows)
	var code: EventSheetViewport = _view_of(EventSheetGDScriptImporter.new().import_external_source(script, false))
	var tick_code: Dictionary = CENTRE.followed(code, {"row": _row_saying(was, '"value": "90"')}, was._flat_rows)
	var step_code: Dictionary = CENTRE.followed(code, {"row": at}, was._flat_rows)
	var events_again: Dictionary = CENTRE.followed(was, {"row": step_code["row"]}, code._flat_rows)
	# Gap rows all say the same and cannot be told from each other. The function under the one at the top holds the place.
	var gaps: String = "extends Node\n\n\n# A comment and a description are one block of code,\n# and two rows as events.\n## Hits left.\n@export var health: int = 3\n\n\nvar speed: int = 3\n\n\nvar power: int = 3\n"
	for index: int in 6:
		gaps += "\n\nfunc gap_%d() -> void:\n\tif health > %d:\n\t\tprint(1)\n" % [index, index]
	var gap_code: EventSheetViewport = _view_of(EventSheetGDScriptImporter.new().import_external_source(gaps, false))
	var gap_events: EventSheetViewport = _view_of(EventSheetGDScriptImporter.new().import_external_source(gaps))
	var head: int = range(gap_code._flat_rows.size()).filter(func(index: int) -> bool: return _code_at(gap_code, index).contains("func gap_4("))[0]
	var held: Dictionary = CENTRE._stayed({"rows": gap_code._flat_rows, "row": head - 1, "starts": PackedFloat32Array([-3.0, 7.0])}, gap_events._flat_rows)
	var gap_again: Vector2i = CENTRE._row_now(gap_code._flat_rows, head - 1, gap_events._flat_rows)
	# A row that asks which of several values matches has no name of its own.
	var asks: String = "extends Node\n\nvar health: int = 3\n"
	for index: int in 3:
		asks += "\n\nfunc ask_%d() -> void:\n\tmatch health:\n\t\t1:\n\t\t\tprint(%d)\n\t\t_:\n\t\t\tprint(0)\n" % [index, index]
	var asked: EventSheetViewport = _view_of(EventSheetGDScriptImporter.new().import_external_source(asks))
	var one_more: EventSheetResource = asked._sheet.duplicate(true)
	one_more.events.push_front(CommentRow.new())
	var asked_now: EventSheetViewport = _view_of(one_more)
	var unnamed: Array[int] = []
	var unnamed_now: Array[int] = []
	for index: int in asked._flat_rows.size():
		if asked._row_at(index).row_uid.is_empty():
			unnamed.append(index + asked_now._flat_rows.size() - asked._flat_rows.size())
			unnamed_now.append(CENTRE.followed(asked_now, {"row": index}, asked._flat_rows)["row"])
	var notes: EventSheetResource = EventSheetResource.new()
	for index: int in 40:
		var comment: CommentRow = CommentRow.new()
		comment.text = "note %d" % index
		notes.events.append(comment)
	var before: EventSheetViewport = _view_of(notes)
	var copy: EventSheetResource = notes.duplicate(true)
	copy.events.remove_at(4)
	copy.events.insert(2, (copy.events[0] as Resource).duplicate())
	copy.events.insert(2, (copy.events[1] as Resource).duplicate())
	copy.events.remove_at(35)
	var after: EventSheetViewport = _view_of(copy)
	var ok: bool = SUPPORT.pins(P, [
		["an event of a file read again, with a function more above it", read_again["row"], _row_saying(now, '"value": "12"')],
		["at the same place in it", read_again["into"], 4.0],
		["a function that is gone leaves the last row of the one above it", gone["row"], _row_saying(was, "func step_3") - 1],
		["and says so", gone.has("gone"), true],
		["an event of a callback, while the file still shows as code", _code_at(code, tick_code["row"]).contains("func _process("), true],
		["an event of a function, the same", _code_at(code, step_code["row"]).contains("func step_12("), true],
		["both wait for the events", [tick_code.has("as_code"), step_code.has("as_code")], [true, true]],
		["a function read as code, once its events are there", events_again["row"], _row_saying(was, "func step_12")],
		["the row above that function is a gap", _code_at(gap_code, head - 1).strip_edges(), ""],
		["there are gaps to take it for", gap_events._flat_rows.map(CENTRE._says).count(CENTRE._says(gap_code._flat_rows[head - 1])) > 0, true],
		["a gap is not taken for another one", gap_again, Vector2i(_row_saying(gap_events, "func gap_3"), 0)],
		["the function under it holds the place", held, {"row": _row_saying(gap_events, "func gap_4"), "into": -7.0}],
		["the rows with no name are there", unnamed.size() >= 3, true],
		["and found again under a new row above", unnamed_now, unnamed],
		["a comment among comments, after rows came and went at both sides",
			CENTRE.followed(after, {"row": _row_saying(before, "note 20")}, before._flat_rows)["row"], _row_saying(after, "note 20")],
	])
	for view: EventSheetViewport in [was, now, code, gap_code, gap_events, asked, asked_now, before, after]:
		view.free()
	return ok


static func _view_of(sheet: EventSheetResource) -> EventSheetViewport:
	var view: EventSheetViewport = EventSheetViewport.new()
	view.set_ace_registry(EventSheetACERegistry.new())
	view.size = Vector2(900.0, 500.0)
	view.set_sheet(sheet)
	return view


static func _code_at(view: EventSheetViewport, index: int) -> String:
	var source: RawCodeRow = view._row_at(index).source_resource as RawCodeRow
	return source.code if source != null else ""


# The first row whose source says `words`: a comment by its text, a function by its name, an event by its values.
static func _row_saying(view: EventSheetViewport, words: String) -> int:
	for index: int in view._flat_rows.size():
		var source: Resource = view._row_at(index).source_resource
		var said: String = ""
		if source is CommentRow:
			said = (source as CommentRow).text
		elif source is EventFunction:
			said = "func " + (source as EventFunction).function_name
		elif source is EventRow:
			for condition: ACECondition in (source as EventRow).conditions:
				said += str(condition.params) + condition.codegen_template
		if said == words or (source is EventRow and said.contains(words)):
			return index
	return -1

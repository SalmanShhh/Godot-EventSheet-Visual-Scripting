@tool
extends RefCounted

# What a row sweep asks over and over of a sheet that does not change under it - which function a
# synchronizer asks about, which events sit under another event, what a local declaration reads as -
# is answered once per sweep and kept for it. That is a speed change and must move no reading, so this
# pins every kept answer against the plain walk it replaces, on a sheet built to have every shape and
# on two real files (the Juice pack, and a showcase), and pins that a second sweep reads exactly the
# rows the first one did.

const SUPPORT := preload("res://tests/support.gd")

const FILES: Array[String] = [
	"res://eventsheet_addons/juice/juice_behavior.gd",
	"res://demo/showcase/combo_fighter/combo_fighter.gd",
]


static func run() -> bool:
	var all_passed: bool = true
	all_passed = _nested_shapes() and all_passed
	for path: String in FILES:
		all_passed = _real_file(path) and all_passed
	return all_passed


static func _view_of(sheet: EventSheetResource) -> EventSheetViewport:
	var view: EventSheetViewport = EventSheetViewport.new()
	view.set_ace_registry(EventSheetACERegistry.new())
	view.size = Vector2(1900.0, 1100.0)
	view.set_sheet(sheet)
	return view


## The walk the kept answer replaced, written out again here: is `target` held in some event's
## sub-events, groups walked through.
static func _naive_is_sub_event(target: EventRow, search: Array, depth: int) -> bool:
	if depth > 64:
		return false
	for entry: Variant in search:
		if entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			if _naive_is_sub_event(target, group.events if not group.events.is_empty() else group.rows, depth + 1):
				return true
			continue
		if not (entry is EventRow):
			continue
		var parent: EventRow = entry as EventRow
		for child: Variant in parent.sub_events:
			if child == target:
				return true
		if _naive_is_sub_event(target, parent.sub_events, depth + 1):
			return true
	return false


static func _every_event(search: Array, found: Array[EventRow]) -> void:
	for entry: Variant in search:
		if entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			_every_event(group.events if not group.events.is_empty() else group.rows, found)
		elif entry is EventRow:
			found.append(entry as EventRow)
			_every_event((entry as EventRow).sub_events, found)


static func _nested_shapes() -> bool:
	var top := EventRow.new()
	var child := EventRow.new()
	var grandchild := EventRow.new()
	child.sub_events.append(grandchild)
	top.sub_events.append(child)
	var group := EventGroup.new()
	var inside := EventRow.new()
	var inside_child := EventRow.new()
	inside.sub_events.append(inside_child)
	group.events.append(inside)
	var lone := EventRow.new()
	var sheet := EventSheetResource.new()
	sheet.events.append(top)
	sheet.events.append(group)
	sheet.events.append(lone)
	var view: EventSheetViewport = _view_of(sheet)
	var builder: Variant = view._row_builder
	var rows: Array = [
		["top is not a sub-event", builder._is_sub_event(top), false],
		["child is", builder._is_sub_event(child), true],
		["grandchild is", builder._is_sub_event(grandchild), true],
		["a group member is not", builder._is_sub_event(inside), false],
		["a group member's child is", builder._is_sub_event(inside_child), true],
		["a lone event is not", builder._is_sub_event(lone), false],
		["a row held by no sheet is not", builder._is_sub_event(EventRow.new()), false],
	]
	view.free()
	return SUPPORT.pins("sweep_answers_test nested", rows)


static func _real_file(path: String) -> bool:
	var sheet: EventSheetResource = SUPPORT.reopen(FileAccess.get_file_as_string(path), true, path)
	if sheet == null:
		return SUPPORT.check("sweep_answers_test", path + " opens", false, true)
	var view: EventSheetViewport = _view_of(sheet)
	var builder: Variant = view._row_builder
	var passed: bool = true
	# Which events sit under another, against the plain walk.
	var events: Array[EventRow] = []
	_every_event(sheet.events, events)
	for entry: Variant in sheet.functions:
		if entry is EventFunction:
			_every_event((entry as EventFunction).events, events)
	var search: Array = sheet.events.duplicate()
	for entry: Variant in sheet.functions:
		if entry is EventFunction:
			search.append_array((entry as EventFunction).events)
	var sub_mismatches: PackedStringArray = PackedStringArray()
	for event_row: EventRow in events:
		if bool(builder._is_sub_event(event_row)) != _naive_is_sub_event(event_row, search, 0):
			sub_mismatches.append(event_row.event_uid)
	passed = SUPPORT.check("sweep_answers_test", path + " sub-events agree with the walk", sub_mismatches, PackedStringArray()) and passed
	# The visibility-filter entry of every function, against the lookup it replaced.
	var filter_mismatches: PackedStringArray = PackedStringArray()
	for entry: Variant in sheet.functions:
		if entry is EventFunction:
			var function_entry: EventFunction = entry as EventFunction
			var plain: Dictionary = EventSheetSceneVerbs.filter_of(sheet, function_entry.function_name)
			if builder._visibility_filter_entry(function_entry) != plain:
				filter_mismatches.append(function_entry.function_name)
	passed = SUPPORT.check("sweep_answers_test", path + " filter entries agree", filter_mismatches, PackedStringArray()) and passed
	# A second sweep reads exactly what the first one did, row for row and word for word.
	var first: PackedStringArray = _dump(view, builder)
	view.set_sheet(sheet)
	var second: PackedStringArray = _dump(view, builder)
	passed = SUPPORT.check("sweep_answers_test", path + " rows are not empty", first.is_empty(), false) and passed
	passed = SUPPORT.check("sweep_answers_test", path + " a second sweep reads the same rows", second == first, true) and passed
	view.free()
	return passed


static func _dump(view: EventSheetViewport, builder: Variant) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for row_data: EventRowData in view._root_rows:
		_dump_row(row_data, builder, lines)
	return lines


static func _dump_row(row_data: EventRowData, builder: Variant, lines: PackedStringArray) -> void:
	builder._ensure_event_spans(row_data)
	var words: PackedStringArray = PackedStringArray()
	for span: EventSheetSemanticSpan in row_data.spans:
		words.append("%d:%s" % [int(span.type), span.text])
	lines.append("%s|%d|%d|%s|%s|%s" % [row_data.row_uid, row_data.indent, row_data.row_type,
		row_data.error_message, row_data.attention_note, " ~ ".join(words)])
	for child: EventRowData in row_data.children:
		_dump_row(child, builder, lines)

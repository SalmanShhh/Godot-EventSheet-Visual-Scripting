# Copy, cut and paste of conditions and actions: a paste gives what was copied last, a cut takes only
# what it copied, and several cells travel at once.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "cell_clipboard_test"
const CELLS_PATH := "res://addons/eventsheet/editor/dock/cell_clipboard.gd"


static func run() -> bool:
	var editor := EventSheetEditor.new()
	editor.setup(_sheet())
	var view: EventSheetViewport = editor._active_view()
	var checks: Array = []

	# A row, then an action: the paste gives the action, not the row copied before it.
	_pick(view, [[0, "row", -1]])
	editor._on_copy_requested()
	_pick(view, [[1, "action", 0]])
	editor._on_copy_requested()
	# The system clipboard is what another window, and the next paste, read: the action is on it.
	checks.append(["a copied action is written where a paste looks",
		str(editor._clipboard_glue._clipboard.get("text", "")).contains("\"parts\""), true])
	_pick(view, [[0, "row", -1]])
	editor._on_paste_requested()
	checks.append(["a row then an action copied: no row is pasted", _events(editor).size(), 2])
	checks.append(["a row then an action copied: the action is pasted", _words(editor, 0), "c=a0 a=b0,b1,c0"])

	# Cut with one action selected takes that action and leaves its event, in one undo step.
	editor.setup(_sheet())
	view = editor._active_view()
	_pick(view, [[0, "action", 0]])
	editor._cut_selected_rows()
	checks.append(["cut of one action keeps the event", _events(editor).size(), 2])
	checks.append(["cut of one action removes it", _words(editor, 0), "c=a0 a=b1"])
	editor._on_undo_requested()
	checks.append(["one undo brings the cut action back", _words(editor, 0), "c=a0 a=b0,b1"])

	# Cells of two events, a condition among them, paste into their lanes in the order of the sheet.
	editor.setup(_sheet())
	view = editor._active_view()
	_pick(view, [[1, "action", 0], [0, "action", 1], [0, "condition", 0]])
	editor._on_copy_requested()
	var kept: Dictionary = editor._clipboard_glue._clipboard
	var words: PackedStringArray = PackedStringArray()
	for cell: Dictionary in kept.get("cells", []):
		words.append("%s %s" % [cell["lane"], cell["resource"].ace_id])
	checks.append(["several cells are copied in sheet order", ", ".join(words), "condition a0, action b1, action c0"])
	_pick(view, [[1, "row", -1]])
	editor._on_paste_requested()
	checks.append(["they paste into their lanes", _words(editor, 1), "c=d0,a0 a=c0,b1,c0"])
	editor._on_undo_requested()
	checks.append(["one undo takes the paste back", _words(editor, 1), "c=d0 a=c0"])

	# The text alone, as another window reads it, gives the same cells.
	var cell_clipboard: GDScript = load(CELLS_PATH)
	_pick(view, [[1, "row", -1]])
	cell_clipboard.paste(editor, str(kept.get("text", "")), {})
	checks.append(["the clipboard text alone pastes them", _words(editor, 1), "c=d0,a0 a=c0,b1,c0"])
	checks.append(["an older reader sees no rows in it",
		(EventSheetSnippet.deserialize(str(kept.get("text", ""))).get("rows", []) as Array).size(), 0])

	# A damaged text is refused whole, a class that is no action too.
	for data: String in ["{}", "{\"@row\": \"EventSheetResource\"}"]:
		var before: String = _words(editor, 1)
		editor._paste_snippet_text("%s\n{\"version\": 2, \"parts\": [{\"lane\": \"action\", \"data\": %s}]}\n%s" % [EventSheetSnippet.HEADER, data, EventSheetSnippet.FOOTER])
		checks.append(["not pasted: %s" % data, [_words(editor, 1), editor._status_label.tooltip_text], [before, "Clipboard snippet is empty or invalid."]])

	# Cutting cells of two events takes exactly those.
	editor.setup(_sheet())
	view = editor._active_view()
	_pick(view, [[0, "action", 1], [1, "condition", 0]])
	editor._cut_selected_rows()
	checks.append(["cut across two events, first", _words(editor, 0), "c=a0 a=b0"])
	checks.append(["cut across two events, second", _words(editor, 1), "c= a=c0"])
	# A cut trigger leaves nothing behind that would still fire.
	editor.setup(_sheet())
	view = editor._active_view()
	var trigger: ACECondition = ACECondition.new()
	trigger.ace_id = "OnReady"
	trigger.codegen_template = "true"
	_events(editor)[0].trigger = trigger
	_events(editor)[0].trigger_id = "OnReady"
	_events(editor)[0].trigger_provider_id = "Core"
	view.rebuild_rows()
	_pick(view, [[0, "trigger", -1]])
	editor._cut_selected_rows()
	checks.append(["a cut trigger is gone", [_events(editor).size(), _events(editor)[0].trigger_id], [2, ""]])
	editor.free()
	return SUPPORT.pins(TEST_NAME, checks)


static func _sheet() -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.events.append(_event("a0", ["b0", "b1"]))
	sheet.events.append(_event("d0", ["c0"]))
	return sheet


static func _event(condition_id: String, action_ids: Array) -> EventRow:
	var event: EventRow = EventRow.new()
	var condition: ACECondition = ACECondition.new()
	condition.ace_id = condition_id
	condition.codegen_template = "true"
	event.conditions.append(condition)
	for action_id: String in action_ids:
		var action: ACEAction = ACEAction.new()
		action.ace_id = action_id
		action.codegen_template = "pass"
		event.actions.append(action)
	return event


static func _events(editor: EventSheetEditor) -> Array:
	return editor._current_sheet.events.filter(func(row: Resource) -> bool: return row is EventRow)


static func _words(editor: EventSheetEditor, index: int) -> String:
	var event: EventRow = _events(editor)[index]
	return "c=%s a=%s" % [",".join(PackedStringArray(event.conditions.map(func(c: ACECondition) -> String: return c.ace_id))),
		",".join(PackedStringArray(event.actions.map(func(a: ACEAction) -> String: return a.ace_id)))]


## Selects cells (or a whole event) the way a click and then Ctrl+clicks do.
static func _pick(view: EventSheetViewport, picks: Array) -> void:
	var events: Array = view._sheet.events.filter(func(row: Resource) -> bool: return row is EventRow)
	var first: bool = true
	for pick: Array in picks:
		for row_index: int in range(view._flat_rows.size()):
			var row_data: EventRowData = view._row_at(row_index)
			if row_data == null or row_data.source_resource != events[int(pick[0])]:
				continue
			view._row_builder._ensure_event_spans(row_data)
			var span_index: int = -1
			for index: int in range(row_data.spans.size()):
				var metadata: Variant = row_data.spans[index].metadata
				if metadata is Dictionary and str(metadata.get("kind", "")) == str(pick[1]) \
						and (str(pick[1]) == "trigger" or int(metadata.get("ace_index", -1)) == int(pick[2])):
					span_index = index
					break
			view._select_from_click(row_index, span_index, not first)
			first = false
			break

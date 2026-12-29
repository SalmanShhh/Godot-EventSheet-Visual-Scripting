# EventForge - Shareable snippets (system-clipboard text, cross-project paste)
#
# Rows serialize to portable versioned text (no script paths/UIDs) and paste back into a
# different sheet/editor: structure and params survive, pasted events get fresh UIDs, and
# sheet variables the snippet references are auto-created (never overwritten). Tests drive
# serialize/deserialize and the dock's _paste_snippet_text directly so no OS clipboard is
# needed (headless-safe).
@tool
class_name SnippetShareTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")


class NoopUndoManager:
	extends RefCounted
	func create_action(_a = null) -> void: pass
	func add_do_method(_a = null, _b = null, _c = null, _d = null, _e = null) -> void: pass
	func add_undo_method(_a = null, _b = null, _c = null, _d = null, _e = null) -> void: pass
	func commit_action() -> void: pass
	func has_undo() -> bool: return false
	func has_redo() -> bool: return false
	func undo() -> void: pass
	func redo() -> void: pass
	func clear_history() -> void: pass


static func run() -> bool:
	var all_passed: bool = true

	# Source sheet: a group holding an event (trigger + condition + addon-style action with
	# a baked codegen template + in-flow GDScript), plus a standalone comment.
	var source_sheet: EventSheetResource = EventSheetResource.new()
	source_sheet.variables = {"health": {"type": "int", "default": 100, "exported": true}}
	var group: EventGroup = EventGroup.new()
	group.group_name = "Combat"
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnProcess"
	var condition: ACECondition = ACECondition.new()
	condition.provider_id = "Core"
	condition.ace_id = "Always"
	event.conditions.append(condition)
	var action: ACEAction = ACEAction.new()
	action.provider_id = "DemoHealthAddon"
	action.ace_id = "method:heal"
	action.params = {"amount": 5}
	action.codegen_template = "health += {amount}"
	event.actions.append(action)
	var inline_block: RawCodeRow = RawCodeRow.new()
	inline_block.code = "print(health)"
	event.actions.append(inline_block)
	group.events.append(event)
	source_sheet.events.append(group)
	var comment: CommentRow = CommentRow.new()
	comment.text = "shared wisdom"
	source_sheet.events.append(comment)
	var original_uid: String = event.event_uid

	# Serialize → portable text with markers; addon provider listed as a dependency.
	var snippet_text: String = EventSheetSnippet.serialize_rows([group, comment], source_sheet)
	all_passed = _check("snippet text carries the v1 marker", EventSheetSnippet.is_snippet_text(snippet_text), true) and all_passed
	all_passed = _check("plain text is not mistaken for a snippet", EventSheetSnippet.is_snippet_text("hello"), false) and all_passed
	var parsed: Dictionary = EventSheetSnippet.deserialize(snippet_text)
	all_passed = _check("snippet lists its addon providers", (parsed.get("providers", []) as Array).has("DemoHealthAddon"), true) and all_passed
	all_passed = _check("snippet carries the referenced variable", (parsed.get("required_variables", {}) as Dictionary).has("health"), true) and all_passed

	# Paste into a DIFFERENT, empty sheet via the dock path.
	var editor: EventSheetEditor = EventSheetEditor.new()
	var target_sheet: EventSheetResource = EventSheetResource.new()
	editor.setup(target_sheet)
	editor.set_undo_redo_manager(NoopUndoManager.new())
	all_passed = _check("garbage text falls through to the internal clipboard", editor._paste_snippet_text("not a snippet"), false) and all_passed
	all_passed = _check("snippet text pastes", editor._paste_snippet_text(snippet_text), true) and all_passed
	all_passed = _check("both rows arrived", target_sheet.events.size(), 2) and all_passed
	var pasted_group: EventGroup = target_sheet.events[0] as EventGroup
	all_passed = _check("group structure survives", pasted_group != null and pasted_group.group_name == "Combat", true) and all_passed
	var pasted_event: EventRow = (pasted_group.events[0] if pasted_group != null and not pasted_group.events.is_empty() else null) as EventRow
	all_passed = _check("event structure survives", pasted_event != null and pasted_event.trigger_id == "OnProcess" and pasted_event.conditions.size() == 1, true) and all_passed
	if pasted_event != null:
		all_passed = _check("pasted event gets a fresh UID",
			not pasted_event.event_uid.is_empty() and pasted_event.event_uid != original_uid, true) and all_passed
		var pasted_action: ACEAction = pasted_event.actions[0] as ACEAction
		all_passed = _check("params survive the round-trip", pasted_action != null and int(pasted_action.params.get("amount", 0)) == 5, true) and all_passed
		all_passed = _check("baked codegen template survives (compiles without the addon)",
			EventSheetActionCodegen.generate_action(pasted_action) if pasted_action != null else "", "health += 5") and all_passed
		all_passed = _check("in-flow GDScript survives",
			pasted_event.actions.size() == 2 and pasted_event.actions[1] is RawCodeRow and (pasted_event.actions[1] as RawCodeRow).code == "print(health)", true) and all_passed
	all_passed = _check("missing referenced variable was auto-created",
		target_sheet.variables.has("health") and int((target_sheet.variables["health"] as Dictionary).get("default", 0)) == 100, true) and all_passed

	# Existing variables are never overwritten by a paste.
	var second_editor: EventSheetEditor = EventSheetEditor.new()
	var guarded_sheet: EventSheetResource = EventSheetResource.new()
	guarded_sheet.variables = {"health": {"type": "int", "default": 1, "exported": false}}
	second_editor.setup(guarded_sheet)
	second_editor.set_undo_redo_manager(NoopUndoManager.new())
	second_editor._paste_snippet_text(snippet_text)
	all_passed = _check("existing variable is not overwritten",
		int((guarded_sheet.variables["health"] as Dictionary).get("default", 0)), 1) and all_passed
	second_editor.free()

	# Copy collector: selecting a group (which cascades to its children) serializes only the
	# top-most row - children travel inside the parent. (Refresh first: the Noop undo manager
	# used in tests skips the snapshot-restore that refreshes the viewport in the editor.)
	editor._refresh_after_edit()
	var viewport: EventSheetViewport = editor.get_viewport_control()
	var group_index: int = -1
	var flat: Array[Dictionary] = viewport.get_flat_rows()
	for i in range(flat.size()):
		var row_data: EventRowData = flat[i].get("row")
		if row_data != null and row_data.source_resource == pasted_group:
			group_index = i
	viewport._select_from_click(group_index, -1, false)
	var top_level: Array = editor._top_level_selected_resources()
	all_passed = _check("cascade selection serializes only the top-most row",
		top_level.size() == 1 and top_level[0] == pasted_group, true) and all_passed
	editor.free()
	all_passed = _signal_events_keep_their_signal() and all_passed
	return all_passed


## A signal event copied, or cut, and pasted runs on the same signal of the same node, written the way its file
## wrote it. Put where no signal would run it, or beside a handler of the same name, it is refused with no undo step.
static func _signal_events_keep_their_signal() -> bool:
	const WIRED := "extends Control\n\nsignal hit(amount: int)\n\nvar button := Button.new()\nvar score: int = 0\n\n\nfunc _ready() -> void:\n\t%s\n\n\n%s\n\tscore += 1\n\n\nfunc _process(delta: float) -> void:\n\tif score > 4:\n\t\tscore = 2\n"
	const LAMBDA := "extends Control\n\nvar score: int = 0\n\n\nfunc _ready() -> void:\n\t$Play.pressed.connect(func() -> void: score += 1)\n\n\nfunc _process(delta: float) -> void:\n\tif score > 4:\n\t\tscore = 2\n"
	var rows: Array = []
	var sources: Dictionary = {
		"a node's signal": WIRED % ["$Play.pressed.connect(_on_play_pressed)", "func _on_play_pressed() -> void:"],
		"a handler with a name and a value of its own": WIRED % ["$Area.body_entered.connect(_hit_by)", "func _hit_by(who: Node2D) -> void:"],
		"a connect that runs once": WIRED % ["$Play.pressed.connect(_on_play_pressed, CONNECT_ONE_SHOT)", "func _on_play_pressed() -> void:"],
		"a variable's signal": WIRED % ["button.pressed.connect(_on_button_pressed)", "func _on_button_pressed() -> void:"],
		"the script's own signal": WIRED % ["hit.connect(_on_hit)", "func _on_hit(amount: int) -> void:"],
		"a connect holding its rows": LAMBDA,
	}
	for label: String in sources:
		var source: String = sources[label]
		var editor: EventSheetEditor = _editor_on(source)
		_select_event(editor, true)
		editor._clipboard_glue._on_copy_requested()
		editor._on_paste_requested()
		var pasted: String = _text(editor)
		rows.append(["%s: the copy runs beside the first, in one handler" % label,
			[pasted.count(".connect("), pasted.count("\nfunc "), pasted.count("score += 1")], [1, source.count("\nfunc "), 2]])
		editor.free()
		editor = _editor_on(source)
		_select_event(editor, true)
		editor._cut_selected_rows()
		_select_event(editor, false)
		editor._on_paste_requested()
		editor._sheet_io._on_save_requested()
		var saved: String = FileAccess.get_file_as_string(editor._current_sheet.external_source_path)
		rows.append(["%s: cut, pasted and saved it writes the functions it wrote" % label,
			saved.substr(saved.find("func _ready")), source.substr(source.find("func _ready"))])
		var cut: Dictionary = editor._clipboard_glue._clipboard.duplicate()
		editor.free()
		if label.begins_with("a node"):
			# Another sheet connects it to the node of that name; one whose handler has the name already refuses it.
			editor = _editor_on("extends Control\n\n\nfunc _process(delta: float) -> void:\n\tprint(delta)\n")
			editor._clipboard_glue._clipboard = cut
			editor._on_paste_requested()
			rows.append(["pasted into another sheet it is connected there", _text(editor).contains("\t$Play.pressed.connect(_on_play_pressed)\n"), true])
			editor.free()
			var taken: String = source.replace("$Play", "$Stop")
			editor = _editor_on(taken)
			editor._clipboard_glue._clipboard = cut
			editor._on_paste_requested()
			rows.append(["beside a handler of that name for another node: refused", [_text(editor), editor._status_label.tooltip_text.begins_with("_on_play_pressed is already")], [taken, true]])
			editor.free()
	# A connect line names a variable, or a signal the script declares: a sheet without it would not load.
	for label: String in ["a variable's signal", "the script's own signal"]:
		var name: String = "button" if label.begins_with("a variable") else "hit"
		var from: EventSheetEditor = _editor_on(sources[label])
		_select_event(from, true)
		from._clipboard_glue._on_copy_requested()
		var bare: String = "extends Control\n\nvar score: int = 0\n\n\nfunc _process(delta: float) -> void:\n\tprint(delta)\n"
		var into: EventSheetEditor = _editor_on(bare)
		into._clipboard_glue._clipboard = from._clipboard_glue._clipboard
		into._on_paste_requested()
		rows.append(["%s: a sheet without it refuses the paste" % label, [_text(into), into._status_label.tooltip_text],
			[bare, "Nothing pasted: the event listens to %s, which this sheet does not have. Add it first, then paste again." % name]])
		from.free()
		into.free()
	var words: String = "An event that runs on a signal cannot go under another event or into a function: the signal would no longer run it."
	var two: String = sources["a node's signal"].replace("\tscore += 1\n", "\tif score > 1:\n\t\tscore += 1\n\tif score > 2:\n\t\tscore += 2\n")
	var dock: EventSheetEditor = _editor_on(two)
	var view: EventSheetViewport = dock._active_view()
	_select_event(dock, true)
	dock._on_row_drop_requested(view.get_selected_row_data(), view._row_at(_event_row(dock, false)), "inside")
	rows.append(["dragged under another event: refused", [dock._status_label.tooltip_text, _text(dock)], [words, two]])
	_select_event(dock, false)
	dock._row_edit_ops._indent_selected_event()
	rows.append(["an event of every frame goes under a signal event as before", _text(dock).contains("\t\tif score > 4:"), true])
	dock._on_undo_requested()
	rows.append(["one undo takes that back, the refused move left no step", _text(dock), two])
	_select_event(dock, true, 1)
	dock._row_edit_ops._indent_selected_event()
	rows.append(["an event of the same signal goes under the first", _text(dock).contains("\t\tif score > 2:\n\t\t\tscore += 2"), true])
	dock.free()
	return SUPPORT.pins("snippet_share_test", rows)


static func _editor_on(source: String) -> EventSheetEditor:
	var path: String = SUPPORT.own_path("signal_copies.gd")
	FileAccess.open(path, FileAccess.WRITE).store_string(source)
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	editor._load_sheet_from_path(path)
	editor._preview_glue._on_preview_edit_requested()
	return editor


static func _text(editor: EventSheetEditor) -> String:
	return str(EventSheetCompiler.echo(editor._current_sheet).get("output", ""))


static func _select_event(editor: EventSheetEditor, on_a_signal: bool, nth: int = 0) -> void:
	editor._active_view()._select_row(_event_row(editor, on_a_signal, nth), -1)


## The row of the `nth` event that a signal runs, or that none does.
static func _event_row(editor: EventSheetEditor, on_a_signal: bool, nth: int = 0) -> int:
	var flat: Array[Dictionary] = editor._active_view().get_flat_rows()
	for index: int in flat.size():
		var event: EventRow = (flat[index]["row"] as EventRowData).source_resource as EventRow
		if event == null or str(EventSheetTriggerResolver.resolve_trigger(event).get("signal_name", "")).is_empty() == on_a_signal:
			continue
		if nth == 0:
			return index
		nth -= 1
	return -1


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("snippet_share_test", label, actual, expected)

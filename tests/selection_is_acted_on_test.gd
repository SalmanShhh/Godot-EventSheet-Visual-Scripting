# Copy, delete, paste and the quick add act on what is selected and on what was just added: not on the
# row right-clicked earlier, not writing one local twice, not opening an older row's value, and not
# emptying the clipboard when nothing can be copied.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const CELLS := preload("res://tests/cell_clipboard_test.gd")
const TEST_NAME := "selection_is_acted_on_test"
const SOUND := "var __sfx_ac7b1e9c = AudioStreamPlayer.new()\nadd_child(__sfx_ac7b1e9c)"
const MATCH_SOURCE := "extends Node\n\nvar mode: int = 0\n\n\nfunc _process(_delta: float) -> void:\n\tmatch mode:\n\t\t0:\n\t\t\tprint(\"arm0\")\n\t\t_:\n\t\t\tprint(\"other\")\n"


static func run() -> bool:
	var checks: Array = []
	_right_clicked_row_is_forgotten(checks)
	_pasted_local_gets_its_own_name(checks)
	_quick_added_event_opens_its_own_value(checks)
	_nothing_to_copy_leaves_the_clipboard(checks)
	return SUPPORT.pins(TEST_NAME, checks)


static func _right_clicked_row_is_forgotten(checks: Array) -> void:
	var editor := EventSheetEditor.new()
	editor.setup(CELLS._sheet())
	var view: EventSheetViewport = editor._active_view()
	CELLS._pick(view, [[0, "row", -1]])
	editor._context_row = view.get_selected_row_data()
	CELLS._pick(view, [[1, "row", -1]])
	editor._on_copy_requested()
	checks.append(["copy takes the selected event", str(editor._clipboard_glue._clipboard.get("text", "")).contains("\"d0\""), true])
	checks.append(["and not the right-clicked one", str(editor._clipboard_glue._clipboard.get("text", "")).contains("\"a0\""), false])
	editor._row_edit_ops._delete_selected_rows()
	checks.append(["delete takes the selected event", [CELLS._events(editor).size(), CELLS._words(editor, 0)], [1, "c=a0 a=b0,b1"]])
	view = editor._active_view()
	editor._context_row = view.get_flat_rows()[0].get("row")
	view.clear_selection()
	editor._row_edit_ops._delete_selected_rows()
	checks.append(["with nothing selected, delete takes nothing", CELLS._events(editor).size(), 1])
	editor.free()


static func _pasted_local_gets_its_own_name(checks: Array) -> void:
	var sheet: EventSheetResource = CELLS._sheet()
	(sheet.events[0].actions[0] as ACEAction).codegen_template = SOUND
	var editor := EventSheetEditor.new()
	editor.setup(sheet)
	var view: EventSheetViewport = editor._active_view()
	CELLS._pick(view, [[0, "action", 0]])
	editor._on_copy_requested()
	editor._on_paste_requested()
	var actions: Array = CELLS._events(editor)[0].actions
	checks.append(["the pasted action is there", actions.size(), 3])
	checks.append(["the copied action keeps its local", (actions[0] as ACEAction).codegen_template, SOUND])
	var pasted: String = (actions[1] as ACEAction).codegen_template
	checks.append(["the pasted one declares another", pasted.contains("__sfx_ac7b1e9c"), false])
	checks.append(["and uses the name it declares", pasted.get_slice("add_child(", 1).trim_suffix(")"),
		pasted.get_slice("var ", 1).get_slice(" =", 0)])
	editor.free()


static func _quick_added_event_opens_its_own_value(checks: Array) -> void:
	var editor := EventSheetEditor.new()
	# A real editor has an undo history, and its commit is what builds the new event's row.
	editor.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	var sheet: EventSheetResource = CELLS._sheet()
	sheet.host_class = "Node2D"
	var later: EventRow = EventRow.new()
	later.event_uid = "later"
	editor.setup(sheet)
	var definition: ACEDefinition = editor._quick_match("is visible").get("definition")
	later.conditions.append(editor._ace_apply._create_condition_from_definition(definition, {}))
	sheet.events.append(later)
	editor.setup(sheet)
	var view: EventSheetViewport = editor._active_view()
	CELLS._pick(view, [[0, "action", 0]])
	editor._ghost_row.open("event")
	editor._ghost_row._refresh("is visible")
	editor._ghost_row._apply_selected()
	var added: EventRow = CELLS._events(editor)[1]
	var opened: Resource = editor._ghost_row._last_follow_up.get("ace", null)
	checks.append(["the value box belongs to the new event", opened != null and added.conditions.size() == 1 and opened == added.conditions[0], true])
	checks.append(["the new event is the selected one", view.get_selected_context().get("source_resource", null) == added, true])
	editor.free()


static func _nothing_to_copy_leaves_the_clipboard(checks: Array) -> void:
	var editor := EventSheetEditor.new()
	editor.setup(SUPPORT.reopen(MATCH_SOURCE))
	var view: EventSheetViewport = editor._active_view()
	for by_cell: bool in [true, false]:
		var found: bool = false
		for row_index: int in range(view.get_flat_rows().size()):
			var row_data: EventRowData = view.get_flat_rows()[row_index].get("row")
			if row_data == null or not (row_data.source_resource is MatchRow):
				continue
			view._row_builder._ensure_event_spans(row_data)
			for span_index: int in range(row_data.spans.size()):
				var metadata: Variant = row_data.spans[span_index].metadata
				if metadata is Dictionary and str(metadata.get("kind", "")) == "match_case":
					view._select_from_click(row_index, span_index if by_cell else -1, false)
					found = true
					break
			if found:
				break
		var how: String = "a branch step" if by_cell else "a branch"
		checks.append(["%s is selected" % how, found, true])
		editor._clipboard_glue._clipboard = {}
		var source: String = SUPPORT.compile_output(editor.get_current_sheet(), SUPPORT.own_path("branch.gd"))
		for cutting: bool in [false, true]:
			if cutting:
				editor._cut_selected_rows()
			else:
				editor._on_copy_requested()
			checks.append(["%s: the clipboard is not written (cut %s)" % [how, cutting], editor._clipboard_glue._clipboard.is_empty(), true])
			checks.append(["%s: the words say so (cut %s)" % [how, cutting], editor._status_label.text.contains("Nothing in this selection"), true])
		checks.append(["%s: cut removes nothing" % how, SUPPORT.compile_output(editor.get_current_sheet(), SUPPORT.own_path("branch.gd")), source])
	editor.free()

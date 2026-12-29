# Godot EventSheets - a block row cannot be switched off.
#
# A block writes its line into the file whether or not a flag says otherwise: the compiler never
# looked at that flag for blocks. So the keys that toggle a row (Ctrl+/ and the row's own menu) refuse
# a block, leave it and the sheet's undo history alone, and say why in one plain line. A sheet that
# already holds a block marked off keeps compiling to the same bytes, and the row says in the quiet
# amber note that it still runs.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const P := "block_cannot_be_disabled_test"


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
	var ok: bool = true
	var note: CustomBlockRow = CustomBlockRow.new()
	note.kind_id = "demo.note"
	note.fields = {"text": "tune this after the jam"}
	var comment: CommentRow = CommentRow.new()
	comment.text = "after the block"
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	sheet.events.append(note)
	sheet.events.append(comment)
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.setup(sheet)
	editor.set_undo_redo_manager(NoopUndoManager.new())
	var viewport: EventSheetViewport = editor._viewport
	var block_index: int = _index_of(viewport, "demo.note")
	ok = SUPPORT.check(P, "the block row is on the canvas", block_index >= 0, true) and ok
	if block_index < 0:
		editor.free()
		return false

	# Ctrl+/ on the block: nothing changes, nothing is dirty, and the status line says why.
	var dirty_before: bool = editor._dirty
	viewport._select_row(block_index, -1)
	editor._toggle_selected_rows_enabled()
	ok = SUPPORT.check(P, "Ctrl+/ leaves the block switched on", note.enabled, true) and ok
	ok = SUPPORT.check(P, "and makes no edit", editor._dirty, dirty_before) and ok
	ok = SUPPORT.check(P, "and says in one plain line why",
		editor._status_label.text.contains("A block cannot be disabled"), true) and ok

	# The row's own menu: the same refusal instead of silence.
	editor._set_status("")
	editor._context_row = viewport.get_flat_rows()[block_index].get("row")
	editor._row_edit_ops._toggle_context_row_enabled()
	ok = SUPPORT.check(P, "the row menu leaves it switched on too", note.enabled, true) and ok
	ok = SUPPORT.check(P, "and says the same line",
		editor._status_label.text.contains("A block cannot be disabled"), true) and ok

	# The refusal is reachable: a right-click on a block row opens the row's own menu (the same one every
	# plain row of the sheet gets), and its Disable Row item is the door that ends in that line.
	editor._context_menus._build_row_context_menu(editor._context_row)
	var menu: PopupMenu = editor._row_context_menu
	var items: PackedStringArray = PackedStringArray()
	for item_index: int in menu.item_count:
		items.append(menu.get_item_text(item_index))
	ok = SUPPORT.check(P, "a block row's menu offers Disable Row", items.has("Disable Row"), true) and ok
	ok = SUPPORT.check(P, "and the clipboard items beside it", [items.has("Cut"), items.has("Copy"), items.has("Delete")], [true, true, true]) and ok

	# A row that can be switched off still can.
	var comment_index: int = _index_of_source(viewport, comment)
	viewport._select_row(comment_index, -1)
	editor._toggle_selected_rows_enabled()
	ok = SUPPORT.check(P, "a comment still toggles", comment.enabled, false) and ok
	editor.free()
	ok = _rows_a_script_leaves_out() and ok
	ok = _rows_under_a_refused_one() and ok
	ok = _a_row_with_no_switch() and ok

	# A sheet that already holds a block marked off keeps compiling the same bytes, and the row says so.
	var enabled_text: String = SUPPORT.compile_output(_sheet_with_block(true))
	var disabled_text: String = SUPPORT.compile_output(_sheet_with_block(false))
	ok = SUPPORT.check(P, "a block already marked off writes the same bytes", disabled_text, enabled_text) and ok
	ok = SUPPORT.check(P, "and still writes its line", disabled_text.contains("NOTE: tune this after the jam"), true) and ok
	var old_sheet: EventSheetResource = _sheet_with_block(false)
	var viewer: EventSheetEditor = EventSheetEditor.new()
	viewer.setup(old_sheet)
	var old_row: EventRowData = _row_of(viewer._viewport, "demo.note")
	ok = SUPPORT.check(P, "its row wears the quiet amber note", old_row != null and not old_row.attention_note.is_empty(), true) and ok
	ok = SUPPORT.check(P, "that is not the red state", old_row != null and old_row.attention_severe, false) and ok
	ok = SUPPORT.check(P, "that says it still runs",
		old_row != null and old_row.attention_note.contains("still runs"), true) and ok
	var live_row: EventRowData = _row_of(_viewer_for(_sheet_with_block(true)), "demo.note")
	ok = SUPPORT.check(P, "a block that is on wears no note", live_row != null and live_row.attention_note.is_empty(), true) and ok
	viewer.free()
	return ok


# A signal, an enum, a code block and a function that are off have no place in a .gd, so Ctrl+/ does not
# switch one off there: saving would drop it. One that is off already can be switched on, and a .tres
# sheet, which keeps the row itself, switches them both ways.
static func _rows_a_script_leaves_out() -> bool:
	var ok: bool = true
	var signal_row: SignalRow = SignalRow.new()
	signal_row.signal_name = "landed"
	var enum_row: EnumRow = EnumRow.new()
	enum_row.enum_name = "Mood"
	enum_row.members = PackedStringArray(["CALM", "ANGRY"])
	var code: RawCodeRow = RawCodeRow.new()
	code.code = "func by_hand() -> int:\n\treturn 4"
	var function: EventFunction = EventFunction.new()
	function.function_name = "jump"
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	sheet.events.assign([signal_row, enum_row, code])
	sheet.functions.append(function)
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.setup(sheet)
	editor.set_undo_redo_manager(NoopUndoManager.new())
	for source: Resource in [signal_row, enum_row, code, function]:
		var kind: String = source.get_script().get_global_name()
		editor._set_status("")
		_press_toggle(editor, source)
		ok = SUPPORT.check(P, "%s: Ctrl+/ leaves it on" % kind, source.get("enabled"), true) and ok
		ok = SUPPORT.check(P, "%s: and says why" % kind,
			editor._status_label.text.contains("Only events, groups and comments can be disabled"), true) and ok
		source.set("enabled", false)
		_press_toggle(editor, source)
		ok = SUPPORT.check(P, "%s: one that is off is switched on" % kind, source.get("enabled"), true) and ok
		editor._current_sheet_path = "res://kept.tres"
		_press_toggle(editor, source)
		ok = SUPPORT.check(P, "%s: a .tres sheet switches it off" % kind, source.get("enabled"), false) and ok
		source.set("enabled", true)
		editor._current_sheet_path = ""
	editor.free()
	return ok


# A click on a function or a region selects the rows under it too. Those stay as they are when the row above
# them does, and rows that did change are counted beside the reason for the others.
static func _rows_under_a_refused_one() -> bool:
	var ok: bool = true
	var script: String = "extends Node\n\n\nvar health: int = 3\n\n\nfunc _ready() -> void:\n\tmatch health:\n\t\t1:\n\t\t\tprint(1)\n\t\t_:\n\t\t\tprint(2)\n\n\n" \
		+ "func score_for(kills: int) -> int:\n\tif kills > 10:\n\t\treturn 100\n\tif kills > 5:\n\t\treturn 50\n\treturn kills\n\n\n" \
		+ "#region Moves\nfunc _process(_delta: float) -> void:\n\tprint(health)\n#endregion\n"
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.setup(EventSheetGDScriptImporter.new().import_external_source(script))
	editor.set_undo_redo_manager(NoopUndoManager.new())
	var words: String = "Only events, groups and comments can be disabled"
	for wanted: Array in [["EventFunction", 4, words], ["CustomBlockRow", 2, "A block cannot be disabled"]]:
		var index: int = _index_of_kind(editor._viewport, wanted[0])
		editor._viewport._select_row(index, -1)
		ok = SUPPORT.check(P, "%s: a click selects the rows under it" % wanted[0],
			editor._viewport.get_selected_rows().size() >= int(wanted[1]), true) and ok
		editor._set_status("")
		editor._toggle_selected_rows_enabled()
		ok = SUPPORT.check(P, "%s: Ctrl+/ leaves the rows under it as they are" % wanted[0], _rows_off(editor._viewport), 0) and ok
		ok = SUPPORT.check(P, "%s: and says only why" % wanted[0], [editor._status_label.text.contains("Toggled"),
			editor._status_label.text.contains(wanted[2])], [false, true]) and ok
	editor._viewport._selection_anchor_index = 0
	editor._viewport._select_range(editor._viewport.get_flat_rows().size() - 1)
	editor._toggle_selected_rows_enabled()
	ok = SUPPORT.check(P, "every row selected: the one event outside switches off", _rows_off(editor._viewport), 1) and ok
	ok = SUPPORT.check(P, "and the status line counts it beside the reason", editor._status_label.text.contains("Toggled 1 row(s). "), true) and ok
	editor.free()
	return ok


# A variable row has no on and off at all, so it is left alone like the others in every kind of sheet, and
# the rows selected beside it switch as one step with their count.
static func _a_row_with_no_switch() -> bool:
	var ok: bool = true
	for path: String in ["", "res://kept.tres"]:
		var variable: LocalVariable = LocalVariable.new()
		variable.name = "speed"
		var before: CommentRow = CommentRow.new()
		before.text = "before"
		var after: CommentRow = CommentRow.new()
		after.text = "after"
		var sheet: EventSheetResource = EventSheetResource.new()
		sheet.host_class = "Node"
		sheet.events.assign([before, variable, after])
		var editor: EventSheetEditor = EventSheetEditor.new()
		editor.setup(sheet)
		editor.set_undo_redo_manager(NoopUndoManager.new())
		editor._current_sheet_path = path
		var kind: String = "a .tres sheet" if not path.is_empty() else "a script"
		editor._viewport._selection_anchor_index = _index_of_source(editor._viewport, before)
		editor._viewport._select_range(_index_of_source(editor._viewport, after))
		editor._toggle_selected_rows_enabled()
		ok = SUPPORT.check(P, "%s: the rows on both sides of a variable switch off" % kind, [before.enabled, after.enabled], [false, false]) and ok
		ok = SUPPORT.check(P, "%s: the sheet is marked unsaved" % kind, editor._dirty, true) and ok
		ok = SUPPORT.check(P, "%s: and the status line counts them beside the reason" % kind,
			[editor._status_label.text.contains("Toggled 2 row(s). "),
			editor._status_label.text.contains("Only events, groups and comments can be disabled")], [true, true]) and ok
		editor.free()
	return ok


static func _rows_off(viewport: EventSheetViewport) -> int:
	var off: Dictionary = {}
	for flat: Dictionary in viewport.get_flat_rows():
		var source: Resource = (flat.get("row") as EventRowData).source_resource
		if source != null and source.get("enabled") == false:
			off[source] = true
	return off.size()


static func _index_of_kind(viewport: EventSheetViewport, kind: String) -> int:
	var rows: Array = viewport.get_flat_rows()
	for index: int in rows.size():
		var source: Resource = (rows[index].get("row") as EventRowData).source_resource
		if source != null and source.get_script().get_global_name() == kind:
			return index
	return -1


static func _press_toggle(editor: EventSheetEditor, source: Resource) -> void:
	editor._viewport._select_row(_index_of_source(editor._viewport, source), -1)
	editor._toggle_selected_rows_enabled()


static func _sheet_with_block(enabled: bool) -> EventSheetResource:
	var block: CustomBlockRow = CustomBlockRow.new()
	block.kind_id = "demo.note"
	block.fields = {"text": "tune this after the jam"}
	block.enabled = enabled
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node"
	sheet.events.append(block)
	return sheet


static func _viewer_for(sheet: EventSheetResource) -> EventSheetViewport:
	var viewer: EventSheetEditor = EventSheetEditor.new()
	viewer.setup(sheet)
	return viewer._viewport


static func _index_of(viewport: EventSheetViewport, kind_id: String) -> int:
	var rows: Array = viewport.get_flat_rows()
	for index: int in range(rows.size()):
		var row: EventRowData = rows[index].get("row")
		if row != null and row.source_resource is CustomBlockRow and (row.source_resource as CustomBlockRow).kind_id == kind_id:
			return index
	return -1


static func _index_of_source(viewport: EventSheetViewport, source: Resource) -> int:
	var rows: Array = viewport.get_flat_rows()
	for index: int in range(rows.size()):
		var row: EventRowData = rows[index].get("row")
		if row != null and row.source_resource == source:
			return index
	return -1


static func _row_of(viewport: EventSheetViewport, kind_id: String) -> EventRowData:
	var index: int = _index_of(viewport, kind_id)
	if index < 0:
		return null
	return viewport.get_flat_rows()[index].get("row")

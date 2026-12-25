# EventForge - "What changed since save", in event language. Pins the prefix/suffix changed-region
# core (identical, retune, pure insertion), and the summarize path over a REAL pack: opening
# health.gd untouched diffs as identical; retuning one param names exactly the touched event (with a
# live resource to jump to); saved_path_for resolves external sheets to their own .gd and unsaved
# sheets to "". A save must never happen as a side effect - the diff compiles to a temporary path only.
@tool
class_name SheetDiffTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var ok: bool = true

	# ── The changed-region core ──
	var same: PackedStringArray = PackedStringArray(["a", "b", "c"])
	ok = _check("identical → empty region", EventSheetSheetDiff.changed_region(same, same).is_empty(), true) and ok
	var retuned: Dictionary = EventSheetSheetDiff.changed_region(
		PackedStringArray(["a", "b", "c", "d"]), PackedStringArray(["a", "B!", "c", "d"]))
	ok = _check("a one-line retune isolates that line",
		Vector2i(int(retuned.get("new_start")), int(retuned.get("new_end"))), Vector2i(2, 2)) and ok
	var inserted: Dictionary = EventSheetSheetDiff.changed_region(
		PackedStringArray(["a", "b"]), PackedStringArray(["a", "x", "b"]))
	ok = _check("a pure insertion has an empty old side",
		int(inserted.get("old_end")) < int(inserted.get("old_start")), true) and ok
	ok = _check("…and the inserted line on the new side",
		Vector2i(int(inserted.get("new_start")), int(inserted.get("new_end"))), Vector2i(2, 2)) and ok

	# ── A real comparison: lines far apart are told apart, and nothing between them is a change ──
	var disk: PackedStringArray = PackedStringArray()
	for number: int in range(20):
		disk.append("line %d" % number)
	var mine: PackedStringArray = disk.duplicate()
	mine[2] = "mine a"
	mine[9] = "mine b"
	mine[17] = "mine c"
	var changes: Array[Dictionary] = EventSheetSheetDiff.changed_lines(disk, mine)
	ok = _check("three changed lines show as three", changes.map(func(change: Dictionary) -> Array:
		return [change["line"], change["yours"], change["disk"]]),
		[[3, "mine a", "line 2"], [10, "mine b", "line 9"], [18, "mine c", "line 17"]]) and ok
	ok = _check("each names both sides", EventSheetSheetDiff.change_text(changes[0]), "Line 3, yours: mine a | on disk: line 2") and ok
	mine = disk.duplicate()
	mine.remove_at(4)
	mine.insert(12, "added")
	ok = _check("a line only one side has says which", EventSheetSheetDiff.changed_lines(disk, mine).map(EventSheetSheetDiff.change_text),
		["Line 5, only on disk: line 4", "Line 13, only in yours: added"]) and ok
	ok = _check("two sides with nothing in common are one block",
		EventSheetSheetDiff.line_hunks(PackedStringArray(["a", "b"]), PackedStringArray(["c"])),
		[{"old_start": 0, "old_count": 2, "new_start": 0, "new_count": 1}]) and ok

	ok = _check("a line that only moved out of a block says so, not two equal texts",
		EventSheetSheetDiff.changed_lines(PackedStringArray(["\tscore = 0"]), PackedStringArray(["\t\tscore = 0"]))
			.map(EventSheetSheetDiff.change_text),
		["Line 1 is indented differently, yours: 2 tab(s) | on disk: 1 tab(s) | the line: score = 0"]) and ok
	ok = _check("and one that differs after its last word says that",
		EventSheetSheetDiff.changed_lines(PackedStringArray(["score = 0"]), PackedStringArray(["score = 0 "]))
			.map(EventSheetSheetDiff.change_text), ["Line 1 differs only in the spaces at its end: score = 0"]) and ok

	# ── saved_path_for ──
	ok = _check("an unsaved sheet has no saved file", EventSheetSheetDiff.saved_path_for(EventSheetResource.new()), "") and ok

	# ── The full summary over a real opened pack ──
	var pack_path: String = "res://eventsheet_addons/health/health_behavior.gd"
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	dock.setup(EventSheetResource.new())
	dock._load_sheet_from_path(pack_path)
	var sheet: EventSheetResource = dock.get_current_sheet()
	ok = _check("an external sheet's saved file is its own .gd", EventSheetSheetDiff.saved_path_for(sheet), pack_path) and ok

	var disk_before: String = FileAccess.get_file_as_string(pack_path)
	var untouched: Dictionary = EventSheetCompiler.compile(sheet, "user://eventforge_diff_test.gd")
	var clean_summary: Dictionary = EventSheetSheetDiff.summarize(
		str(untouched.get("output", "")), untouched.get("source_map", []), disk_before)
	ok = _check("an untouched open diffs as identical (drift=0 in diff form)", bool(clean_summary.get("identical")), true) and ok

	# Retune one line in a block that STAYS raw (_get_pool anchors as a real EventFunction now,
	# so the probe edits the host-binding _enter_tree - an engine virtual the lift always keeps
	# raw) and diff again, WITHOUT saving. The opened-pack diff attributes the change to EXACTLY
	# the edited row.
	var edited: RawCodeRow = null
	for row: Variant in sheet.events:
		if row is RawCodeRow and (row as RawCodeRow).code.contains("func _enter_tree()"):
			edited = row as RawCodeRow
	ok = _check("a raw block remains to edit (engine virtuals stay raw)", edited != null, true) and ok
	if edited == null:
		dock.free()
		return ok
	edited.code = edited.code.replace("if host == null:", "if host == null and is_inside_tree():")
	var after: Dictionary = EventSheetCompiler.compile(sheet, "user://eventforge_diff_test.gd")
	var summary: Dictionary = EventSheetSheetDiff.summarize(
		str(after.get("output", "")), after.get("source_map", []), disk_before)
	ok = _check("the edit is seen", bool(summary.get("identical")), false) and ok
	var rows: Array = summary.get("rows", [])
	ok = _check("exactly one row changes on save", rows.size(), 1) and ok
	ok = _check("it is EXACTLY the edited heal block (offset fix)", (rows[0] as Dictionary).get("resource") == edited, true) and ok
	ok = _check("the changed row is labelled from its emitted code",
		str((rows[0] as Dictionary).get("label", "")).length() > 0, true) and ok
	ok = _check("the replaced disk line is listed as removed",
		Array(summary.get("removed_lines", PackedStringArray())).any(
			func(line: Variant) -> bool: return str(line) == "if host == null:"), true) and ok
	ok = _check("the diff NEVER wrote the real file", FileAccess.get_file_as_string(pack_path), disk_before) and ok
	# The window: the count above the list, Go to Row the blue answer while a row is picked, and the
	# foot saying what the picked line is - a removed line has no row to go to.
	var window: RefCounted = dock._sheet_diff
	window.open()
	var row_read: Array = [window._dialog.title, window._summary_label.text, window._list.item_count,
		window._dialog.ok_button_text, window._dialog.get_ok_button().disabled, window._strip.body_label.text,
		window._strip.in_code_value.text == str((rows[0] as Dictionary).get("label", ""))]
	window._list.item_selected.emit(window._list.item_count - 1)
	ok = _check("What Changed lists the rows, goes to a row, and says what a removed line is",
		[row_read, [window._dialog.get_ok_button().disabled, window._strip.body_label.text]],
		[["What changed since you saved health_behavior.gd",
			EventSheetSheetDiff.summary_text(1, summary.get("removed_lines", PackedStringArray()).size()),
			1 + summary.get("removed_lines", PackedStringArray()).size(), "Go to Row", false,
			"Changed: this event writes different lines from the saved file.", true],
		[true, "Removed: the saved file has this line, and saving takes it out."]]) and ok
	ok = _check("the summary sentence counts rows and removed lines",
		[EventSheetSheetDiff.summary_text(3, 0), EventSheetSheetDiff.summary_text(3, 1)],
		["3 row(s) change on save.", "3 row(s) change on save · 1 line(s) removed."]) and ok
	dock.free()

	# ── Exact row attribution on the EDITOR-AUTHORED (main) compile path, where the source map is
	# sound. Build a sheet, retune one action's param, and the diff names exactly that action's row. ──
	var authored: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	authored.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	var authored_sheet: EventSheetResource = EventSheetResource.new()
	authored_sheet.host_class = "Node2D"
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnProcess"
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = "print"
	action.params = {"text": "\"before\""}
	action.codegen_template = "print({text})"
	event.actions.append(action)
	authored_sheet.events.append(event)
	authored.setup(authored_sheet)
	var baseline: String = str(EventSheetCompiler.compile(authored_sheet, "user://eventforge_diff_authored.gd").get("output", ""))
	action.params = {"text": "\"after\""}
	var changed: Dictionary = EventSheetCompiler.compile(authored_sheet, "user://eventforge_diff_authored.gd")
	var authored_summary: Dictionary = EventSheetSheetDiff.summarize(
		str(changed.get("output", "")), changed.get("source_map", []), baseline)
	var authored_rows: Array = authored_summary.get("rows", [])
	ok = _check("editor-authored: exactly one row changes", authored_rows.size(), 1) and ok
	ok = _check("editor-authored: it is EXACTLY the retuned event's row",
		(authored_rows[0] as Dictionary).get("resource") == event, true) and ok
	authored.free()

	return ok


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("sheet_diff_test", label, actual, expected)

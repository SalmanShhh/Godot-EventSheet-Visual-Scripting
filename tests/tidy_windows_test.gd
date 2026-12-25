@tool
extends RefCounted

## A script's comment window offers only what the file keeps, and the code panel says one true thing about
## itself.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "tidy_windows"


static func run() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var manager: EventSheetEditorTest.FakeEditorUndoRedoManager = EventSheetEditorTest.FakeEditorUndoRedoManager.new()
	dock.set_undo_redo_manager(manager)
	dock.setup(EventSheetResource.new())
	var ok: bool = true

	var comment: CommentRow = CommentRow.new()
	comment.text = "[b]Kept[/b]"
	comment.color_tag = "red"
	for script: bool in [false, true, false]:
		var sheet: EventSheetResource = EventSheetResource.new()
		if script:
			sheet.external_source_path = "user://tidy_windows.gd"
		sheet.events.append(comment)
		dock.setup(sheet)
		dock._comments.open_comment_dialog(dock._current_sheet.events[0])
		var window: Window = dock._comments._comment_dialog
		var kind: String = "script" if script else "resource"
		var colour: Control = window.find_child("CommentColourRow", true, false) as Control
		ok = SUPPORT.check(NAME, "%s: colour offered" % kind, colour.visible, not script) and ok
		ok = SUPPORT.check(NAME, "%s: bold offered" % kind,
			dock._comments._comment_text_edit.get_children(true).any(func(child: Node) -> bool: return child is EventSheetBBCodeSelectionBar), not script) and ok
		dock._comments._on_comment_dialog_confirmed()
		var kept: CommentRow = dock._current_sheet.events[0]
		ok = SUPPORT.check(NAME, "%s: marks left as they were" % kind, [kept.text, kept.color_tag], ["[b]Kept[/b]", "red"]) and ok

	dock._code_panel_glue.toggle_code_panel()
	var hint: Label = dock._side_panel.get_node("EventSheetPanelHint") as Label
	ok = SUPPORT.check(NAME, "panel at rest", hint.text.contains("read-only") or hint.text.contains("editable"), false) and ok
	dock._panel_edit._show_hint(true)
	ok = SUPPORT.check(NAME, "panel while editing", hint.text.contains("lines are editable"), true) and ok
	var sentences: int = dock._side_panel.get_children().filter(func(child: Node) -> bool:
		return child is Label and ((child as Label).text.contains("editable") or (child as Label).text.contains("read only"))).size()
	ok = SUPPORT.check(NAME, "one sentence about it", sentences, 1) and ok
	dock.free()
	return ok

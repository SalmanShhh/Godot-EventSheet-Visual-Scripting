@tool
extends RefCounted

## The line under the sheet that says what is selected never widens the editor: it ends in an ellipsis,
## keeps a share of the strip while it has words, and says the rest on hover.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "status_line_fits"


static func run() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var manager: EventSheetEditorTest.FakeEditorUndoRedoManager = EventSheetEditorTest.FakeEditorUndoRedoManager.new()
	dock.set_undo_redo_manager(manager)
	dock.setup(EventSheetResource.new())
	var address: Label = dock._row_address_label
	var ok: bool = SUPPORT.check(NAME, "a long line is clipped", address.clip_text, true)
	ok = SUPPORT.check(NAME, "with an ellipsis", address.text_overrun_behavior, TextServer.OVERRUN_TRIM_ELLIPSIS) and ok
	ok = SUPPORT.check(NAME, "and hovers", address.mouse_filter, Control.MOUSE_FILTER_PASS) and ok
	address.text = "long ".repeat(200)
	ok = SUPPORT.check(NAME, "asks for no width of its own", address.get_combined_minimum_size().x < 40.0, true) and ok
	dock._update_row_address_status()
	ok = SUPPORT.check(NAME, "takes a share only while it has words",
		address.size_flags_horizontal == Control.SIZE_EXPAND_FILL, not address.text.is_empty()) and ok
	dock.free()
	return ok

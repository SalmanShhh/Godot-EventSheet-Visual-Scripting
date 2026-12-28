# A new condition or action lands under the selected one: from the add window, from a typed line and
# from a paste, one after another; with no cell of that list selected, at the end.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const CELLS := preload("res://tests/cell_clipboard_test.gd")
const TEST_NAME := "insert_place_test"


static func run() -> bool:
	var editor := EventSheetEditor.new()
	editor.setup(CELLS._sheet())
	var view: EventSheetViewport = editor._active_view()
	var apply: RefCounted = editor._ace_apply
	var action: ACEDefinition = editor._find_definition("Core", "SetProperty")
	var params: Dictionary = {"target": "self", "property": "visible", "value": "true"}
	var checks: Array = []

	CELLS._pick(view, [[0, "action", 0]])
	apply._apply_ace_definition(action, params, _context(editor, "append_action", 0))
	checks.append(["an action lands under the selected one", CELLS._words(editor, 0), "c=a0 a=b0,SetProperty,b1"])
	checks.append(["the follow-up editor opens on that one", apply.last_landed.get("index", -1), 1])
	checks.append(["it is the selected cell", view.get_selected_ace_resource() == CELLS._events(editor)[0].actions[1], true])
	apply._on_gdscript_line_kept("print(1)", _context(editor, "append_action", 0))
	checks.append(["a typed line follows it", CELLS._events(editor)[0].actions[2] is RawCodeRow, true])
	editor._on_undo_requested()
	editor._on_undo_requested()
	checks.append(["two undos take both back", CELLS._words(editor, 0), "c=a0 a=b0,b1"])

	CELLS._pick(view, [[0, "condition", 0]])
	apply._apply_ace_definition(action, params, _context(editor, "append_action", 0))
	checks.append(["a condition selected, an action added: the end", CELLS._words(editor, 0), "c=a0 a=b0,b1,SetProperty"])
	CELLS._pick(view, [[0, "action", 0]])
	var linked: Dictionary = _context(editor, "append_action", 0)
	linked["at_end"] = true
	apply._apply_ace_definition(action, params, linked)
	checks.append(["the + Add link adds at the end", CELLS._words(editor, 0), "c=a0 a=b0,b1,SetProperty,SetProperty"])
	CELLS._pick(view, [[0, "action", 0]])
	apply._apply_ace_definition(action, params, _context(editor, "append_action", 1))
	checks.append(["a cell selected in another event does not move it", CELLS._words(editor, 1), "c=d0 a=c0,SetProperty"])

	# A cell's right-click menu adds under that cell, whatever is selected.
	editor.setup(CELLS._sheet())
	view = editor._active_view()
	var clicked: Dictionary = _context(editor, "append_action", 0)
	clicked["cell"] = {"kind": "action", "ace_index": 0}
	apply._apply_ace_definition(action, params, clicked)
	checks.append(["the right-clicked action's menu adds under it", CELLS._words(editor, 0), "c=a0 a=b0,SetProperty,b1"])

	# A paste of two goes under the selected cell, in order, and the next paste follows it.
	editor.setup(CELLS._sheet())
	view = editor._active_view()
	CELLS._pick(view, [[0, "action", 0], [0, "action", 1]])
	editor._on_copy_requested()
	CELLS._pick(view, [[1, "row", -1]])
	editor._on_paste_requested()
	CELLS._pick(view, [[1, "action", 0]])
	editor._on_paste_requested()
	checks.append(["a paste lands under the selected action", CELLS._words(editor, 1), "c=d0 a=c0,b0,b1,b0,b1"])
	editor._on_paste_requested()
	checks.append(["the next paste follows the last one", CELLS._words(editor, 1), "c=d0 a=c0,b0,b1,b0,b1,b0,b1"])
	editor.free()
	return SUPPORT.pins(TEST_NAME, checks)


static func _context(editor: EventSheetEditor, mode: String, event_index: int) -> Dictionary:
	return {"mode": mode, "selected_resource": CELLS._events(editor)[event_index]}

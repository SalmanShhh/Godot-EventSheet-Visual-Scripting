# Godot EventSheets - one typed line of GDScript, read as the row it means.
#
# What this pins: which texts count as code (and which stay words), the row a line reads as and the
# values it carries, a line that is another row, a line no row writes, the add box saying a typed
# line came from the reader's code, and a line no row writes offering to stay a line of code.
@tool
class_name CodeLineTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "code_line_test"

## A cached registry: building one costs more than any test here.
static var _registry: EventSheetACERegistry = null


static func run() -> bool:
	var all_passed: bool = true
	all_passed = _test_what_counts_as_code() and all_passed
	all_passed = _test_reading_a_line() and all_passed
	all_passed = _test_the_add_box() and all_passed
	all_passed = _test_ghost_row_and_quick_add() and all_passed
	return all_passed


static func _registry_of() -> EventSheetACERegistry:
	if _registry == null:
		_registry = EventSheetACERegistry.new()
		_registry.refresh_from_sources([], true)
	return _registry


static func _test_what_counts_as_code() -> bool:
	return SUPPORT.pins(NAME, [
		["an assignment", EventSheetCodeLine.looks_like_code("velocity.y = -jump_speed"), true],
		["an add-to", EventSheetCodeLine.looks_like_code("hp -= 5"), true],
		["a call with its brackets", EventSheetCodeLine.looks_like_code("queue_free()"), true],
		["a call on a node path", EventSheetCodeLine.looks_like_code("$Sprite.play(\"jump\")"), true],
		["two words are not code", EventSheetCodeLine.looks_like_code("heal 5"), false],
		["a bare name is not code", EventSheetCodeLine.looks_like_code("queue_free"), false],
		["a comparison is not an assignment", EventSheetCodeLine.looks_like_code("hp == 3"), false],
		["a number is not code", EventSheetCodeLine.looks_like_code("0.4"), false],
		["a block of lines is not one line", EventSheetCodeLine.looks_like_code("a = 1\nb = 2"), false],
		["the if line of a condition loses its dressing", EventSheetCodeLine.bare("if is_on_floor():", true), "is_on_floor()"],
		["an action keeps its line as typed", EventSheetCodeLine.bare("  hp = 1  ", false), "hp = 1"],
	])


static func _test_reading_a_line() -> bool:
	var registry: EventSheetACERegistry = _registry_of()
	var set_y: Dictionary = EventSheetCodeLine.read("velocity.y = -jump_speed * 1.5", registry)
	var move_by: Dictionary = EventSheetCodeLine.read("position.y -= 40", registry)
	var definition: ACEDefinition = set_y.get("definition") as ACEDefinition
	var floor_test: Dictionary = EventSheetCodeLine.read("if is_on_floor():", registry, true)
	return SUPPORT.pins(NAME, [
		["a typed assignment is a row", str(set_y.get("kind", "")), "row"],
		["the row is Set velocity Y", definition.id if definition != null else "", "SetVelocityY"],
		["the value is carried as written", str((set_y.get("params", {}) as Dictionary).get("y", "")), "-jump_speed * 1.5"],
		["a line that is another row is that row", (move_by.get("definition") as ACEDefinition).id, "SubtractFromProperty"],
		["and is not the first row", EventSheetCodeLine.is_same_row(move_by, definition), false],
		["the same line is the same row", EventSheetCodeLine.is_same_row(set_y, definition), true],
		["words are words", str(EventSheetCodeLine.read("heal 5", registry).get("kind", "")), "words"],
		["a line no row writes is code", str(EventSheetCodeLine.read("print(1) ; print(2)", registry).get("kind", "")), "none"],
		["an unfinished line is code", str(EventSheetCodeLine.read("x = [1, 2", registry).get("kind", "")), "none"],
		["a condition is read as a test", (floor_test.get("definition") as ACEDefinition).id, "IsOnFloor"],
		["a negated test is not a plain row", str(EventSheetCodeLine.read("not is_on_floor()", registry, true).get("definition", null) != null), "true"],
		["no registry cannot name a row", str(EventSheetCodeLine.read("hp = 1", null).get("kind", "")), "none"],
	])


static func _test_the_add_box() -> bool:
	var host: Node = Node.new()
	var picker: ACEPickerDialog = ACEPickerDialog.new()
	picker.init_dialog(host, _registry_of())
	picker.open("append_action", false, null, {})
	picker._fill_after_popup(picker._fill_token)
	var rows: Array = []
	# A typed line: the row it reads as leads, tagged as from the reader's code.
	picker._search.text = "velocity.y = -jump_speed"
	picker._refresh_tree()
	var first: TreeItem = picker._tree.get_root().get_first_child()
	rows.append(["the typed line's row leads the list", first != null and first.get_metadata(0) is ACEDefinition, true])
	rows.append(["and says it came from the reader's code", first.get_text(0).ends_with("from your code") if first != null else false, true])
	rows.append(["and is the row Set velocity Y", (first.get_metadata(0) as ACEDefinition).id if first != null else "", "SetVelocityY"])
	picker._search.text = "play sound"
	picker._refresh_tree()
	var plain: TreeItem = picker._tree.get_root().get_first_child()
	rows.append(["words get no from-your-code row", plain != null and plain.get_text(0).ends_with("from your code"), false])
	# A line no row writes, in a lane that takes actions, offers to stay a line of code.
	picker._search.text = "print(1) ; print(2)"
	picker._refresh_tree()
	var keep: TreeItem = picker._tree.get_root().get_first_child()
	var keep_meta: Variant = keep.get_metadata(0) if keep != null else null
	rows.append(["a line with no row offers Keep as a GDScript line", keep != null and keep.get_text(0) == "Keep as a GDScript line", true])
	rows.append(["and carries the line", (keep_meta as Dictionary).get("keep_line", "") if keep_meta is Dictionary else "", "print(1) ; print(2)"])
	var kept: Array[String] = []
	picker.gdscript_line_kept.connect(func(line: String, _context: Dictionary) -> void: kept.append(line))
	picker._commit_keep_line("print(1) ; print(2)")
	rows.append(["choosing it says which line to keep", ",".join(kept), "print(1) ; print(2)"])
	# In a condition lane the same line is not offered as code.
	picker.open("append_condition", false, null, {})
	picker._fill_after_popup(picker._fill_token)
	picker._search.text = "print(1) ; print(2)"
	picker._refresh_tree()
	var none_there: TreeItem = picker._tree.get_root().get_first_child()
	rows.append(["a condition lane offers no code line", none_there != null and none_there.get_metadata(0) is Dictionary \
		and (none_there.get_metadata(0) as Dictionary).has("keep_line"), false])
	picker.close()
	host.free()
	return SUPPORT.pins(NAME, rows)




## The Ghost Row and Quick add take a typed line too: the row it reads as leads the list and lands on
## the selected event (with the receipt waiting for the strip), a line no row writes stays a line of
## code in that event.
static func _test_ghost_row_and_quick_add() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "CharacterBody2D"
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnPhysicsProcess"
	event.event_uid = "ev_code_line_test"
	sheet.events.append(event)
	dock.setup(sheet)
	var view: EventSheetViewport = dock._active_view()
	for index: int in range(view.get_flat_rows().size()):
		var row_data: EventRowData = view.get_flat_rows()[index].get("row")
		if row_data != null and row_data.source_resource == event:
			view._selected_row_index = index
	dock._ghost_row.open("action")
	dock._ghost_row._refresh("velocity.y = -jump_speed")
	var lead: Dictionary = dock._ghost_row._candidates[0] if dock._ghost_row._candidates.size() > 0 else {}
	var rows: Array = [
		["the ghost row leads with the typed line's row", lead.has("code_row"), true],
		["and it is Set velocity Y", ((lead.get("code_row", {}) as Dictionary).get("definition") as ACEDefinition).id if lead.has("code_row") else "", "SetVelocityY"],
		["the list says it came from the reader's code", dock._ghost_row._list.get_item_text(0).ends_with("from your code"), true],
	]
	dock._ghost_row._apply_selected()
	var live: EventRow = dock.get_current_sheet().events[0] as EventRow
	rows.append(["Enter lands the row on the selected event", live.actions.size(), 1])
	rows.append(["with the line's value", str((live.actions[0] as ACEAction).params.get("y", "")) if live.actions.size() > 0 else "", "-jump_speed"])
	rows.append(["and the strip says once that it came from the typed line", dock._row_help_label.text.begins_with("Added to event 1: Set Velocity Y. The row writes the line you typed."), true])
	dock._ghost_row._refresh("print(1) ; print(2)")
	var keep: Dictionary = dock._ghost_row._candidates[0] if dock._ghost_row._candidates.size() > 0 else {}
	rows.append(["a line no row writes offers to stay code", keep.has("keep_line"), true])
	dock._ghost_row._apply_selected()
	live = dock.get_current_sheet().events[0] as EventRow
	rows.append(["and stays a GDScript block in the event", live.actions.size() > 1 and live.actions[live.actions.size() - 1] is RawCodeRow, true])
	rows.append(["exactly as typed", (live.actions[live.actions.size() - 1] as RawCodeRow).code if live.actions.size() > 1 and live.actions[live.actions.size() - 1] is RawCodeRow else "", "print(1) ; print(2)"])
	dock._ghost_row.open("condition")
	dock._ghost_row._refresh("heal 5")
	rows.append(["words offer no line in a condition lane", dock._ghost_row._candidates.size() == 0 or not (dock._ghost_row._candidates[0] as Dictionary).has("code_row"), true])
	var before: int = live.actions.size()
	dock._quick_add("hp -= 5")
	live = dock.get_current_sheet().events[0] as EventRow
	rows.append(["Quick add lands a typed line as its row", live.actions.size(), before + 1])
	rows.append(["and it is Subtract from variable", (live.actions[live.actions.size() - 1] as ACEAction).ace_id if live.actions[live.actions.size() - 1] is ACEAction else "", "SubtractVar"])
	dock.free()
	return SUPPORT.pins(NAME, rows)

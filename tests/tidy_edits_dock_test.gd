# The small edits of an opened .gd that go through the editor itself: an event added to a function shown
# as code, a group made empty and then filled, and a deleted signal handler.
@tool
class_name TidyEditsDockTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const Edits := preload("res://tools/edit_footprint_edits.gd")
const NAME := "tidy_edits_dock"

const TEMPLATE := """extends Node2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
"""

const IFS := """extends Node2D

var a := 1


func _ready() -> void:
	if a == 1:
		print("one")
	if a == 2:
		print("two")


func _process(delta: float) -> void:
	if a == 1:
		position.x += delta
"""

const WIRED := """extends Control

@onready var start: Button = $Start
@onready var quit: Button = $Quit


func _ready() -> void:
	start.pressed.connect(_on_start_pressed)
	quit.pressed.connect(func(): get_tree().quit())
	if visible:
		start.grab_focus()
	if is_inside_tree():
		quit.pressed.connect(_on_start_pressed)


func _on_start_pressed() -> void:
	get_tree().change_scene_to_file("res://main.tscn")
"""


static func run() -> bool:
	var ok: bool = true
	for source: String in [TEMPLATE, TEMPLATE.replace("\n", "\r\n")]:
		for trigger: String in ["OnProcess", "OnReady"]:
			var dock: EventSheetDock = _dock(source)
			var added: bool = dock._perform_undoable_sheet_edit("Add event", func() -> bool:
				EventForgeRowPlace.append(dock._current_sheet, _event(trigger))
				return true)
			ok = SUPPORT.check(NAME, "%s joins the function shown as code" % trigger, added, true) and ok
			var out: String = Edits.saved(dock._current_sheet, source).replace("\r\n", "\n")
			ok = SUPPORT.check(NAME, "%s: loads" % trigger, _loads(out), true) and ok
			ok = SUPPORT.check(NAME, "%s: written once" % trigger, out.count("print(\"tidy_edit\")"), 1) and ok
			dock.free()
	# A function written on one line cannot take it: refused, and the tab is no more unsaved than it was.
	var one_line: String = "extends Node2D\n\n\nfunc _ready() -> void: pass\n"
	var refusing: EventSheetDock = _dock(one_line)
	var refused: bool = not refusing._perform_undoable_sheet_edit("Add event", func() -> bool:
		EventForgeRowPlace.append(refusing._current_sheet, _event("OnReady"))
		return true)
	ok = SUPPORT.check(NAME, "one line function refuses", refused, true) and ok
	ok = SUPPORT.check(NAME, "a refusal leaves the tab saved", refusing._dirty, false) and ok
	refusing.free()

	# "+ Group" with nothing selected, then an event dragged into it.
	var grouping: EventSheetDock = _dock(IFS)
	grouping._add_rows._add_region_group()
	var empty_out: String = Edits.saved(grouping._current_sheet, IFS)
	ok = SUPPORT.check(NAME, "an empty group is not written", empty_out, IFS) and ok
	var regions: GDScript = load("res://addons/eventsheet/editor/dock/region_in_function.gd")
	ok = SUPPORT.check(NAME, "and the save can say so", regions.unwritten(grouping._current_sheet), 1) and ok
	var rows: Array = grouping._current_sheet.events
	var closer_at: int = rows.size() - 1
	while not EventSheetRegionFacts.is_closing_fence(rows[closer_at]):
		closer_at -= 1
	var moved: EventRow = rows.filter(func(row: Variant) -> bool: return row is EventRow)[0]
	rows.erase(moved)
	rows.insert(closer_at - 1, moved)
	var filled: String = Edits.saved(grouping._current_sheet, IFS)
	ok = SUPPORT.check(NAME, "the filled group is inside the function", filled.contains("\t#region "), true) and ok
	ok = SUPPORT.check(NAME, "with no empty region outside", filled.contains("\n#region "), false) and ok
	ok = SUPPORT.check(NAME, "filled, nothing is left out", regions.unwritten(grouping._current_sheet), 0) and ok
	var back: String = Edits.saved(Edits.opened(filled), filled)
	ok = SUPPORT.check(NAME, "and reopens to the same bytes", back, filled) and ok
	grouping.free()

	# Deleting the only event a connect line names.
	var wired: EventSheetDock = _dock(WIRED)
	var row_data: EventRowData = EventRowData.new()
	row_data.source_resource = wired._current_sheet.events.filter(func(row: Variant) -> bool:
		return row is EventRow and (row as EventRow).trigger_id != "OnReady")[0]
	wired._context_row = row_data
	wired._row_edit_ops._delete_context_row()
	var left: String = Edits.saved(wired._current_sheet, WIRED)
	ok = SUPPORT.check(NAME, "the handler is gone", left.contains("_on_start_pressed"), false) and ok
	ok = SUPPORT.check(NAME, "an emptied block says pass", left.contains("\tif is_inside_tree():\n\t\tpass\n"), true) and ok
	ok = SUPPORT.check(NAME, "the script loads", _loads(left), true) and ok
	ok = SUPPORT.check(NAME, "and the status says what else went",
		wired._status_label.text.contains("_on_start_pressed"), true) and ok
	wired.free()
	return ok


static func _dock(source: String) -> EventSheetDock:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	var sheet: EventSheetResource = Edits.opened(source)
	sheet.external_source_path = SUPPORT.own_path("tidy_edits_dock.gd")
	dock.setup(sheet)
	return dock


static func _event(trigger: String) -> EventRow:
	var added: EventRow = EventRow.new()
	added.trigger_provider_id = "Core"
	added.trigger_id = trigger
	var line: RawCodeRow = RawCodeRow.new()
	line.code = "print(\"tidy_edit\")"
	added.actions.append(line)
	return added


static func _loads(source: String) -> bool:
	var script: GDScript = GDScript.new()
	script.source_code = source
	return script.reload() == OK

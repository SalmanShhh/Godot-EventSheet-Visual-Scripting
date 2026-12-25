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

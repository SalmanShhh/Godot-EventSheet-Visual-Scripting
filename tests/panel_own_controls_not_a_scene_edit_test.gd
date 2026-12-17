@tool
extends RefCounted

# A panel's sheet that reads the open scene and sets the text of its OWN label is not editing the scene
# the editor has open: `$CountLabel` is a control of the panel's own scene. The not-undoable finding leaves
# it alone, and still names a line that changes the open scene itself.

const SUPPORT := preload("res://tests/support.gd")
const P := "panel_own_controls_not_a_scene_edit_test"

const OWN_LABEL := """@tool
extends VBoxContainer


func _on_count_pressed() -> void:
	$CountLabel.text = "Open a scene first." if EditorInterface.get_edited_scene_root() == null else "Counted."
"""

const EDITS_THE_SCENE := """@tool
extends VBoxContainer


func _on_rename_pressed() -> void:
	EditorInterface.get_edited_scene_root().name = "Renamed"
"""


static func _findings(source: String, file_name: String) -> int:
	var sheet: EventSheetResource = SUPPORT.reopen(source, true, SUPPORT.own_path(file_name))
	return EventSheetUndoableFindings.findings(sheet, SUPPORT.own_path(file_name)).size()


static func run() -> bool:
	return SUPPORT.pins(P, [
		["a panel setting its own label's text is not a scene edit", _findings(OWN_LABEL, "own_label.gd"), 0],
		["a line that renames the open scene still is", _findings(EDITS_THE_SCENE, "edits_scene.gd"), 1],
	])

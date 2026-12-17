@tool
extends VBoxContainer
## [b]Level Checklist[/b] - your sheet for a panel that says what the open level is missing: a player start, an exit, a camera. It works on the scene panel.tscn (a label and a button); plugin.gd beside it hangs the panel as a dock. Press the button and the label tells you.

# @ace_hidden
func _on_check_pressed() -> void:
	$ChecklistLabel.text = "Open a scene first." if EditorInterface.get_edited_scene_root() == null else "Player: %s   Exit: %s   Camera: %s" % [EditorInterface.get_edited_scene_root().has_node("Player"), EditorInterface.get_edited_scene_root().has_node("Exit"), EditorInterface.get_edited_scene_root().has_node("Camera")]

@tool
extends EditorPlugin

var dock: EditorDock = null

func _enter_tree() -> void:
	dock = EditorDock.new()
	dock.title = "Level Checklist"
	dock.default_slot = EditorDock.DOCK_SLOT_LEFT_BL
	dock.add_child(preload("res://demo/showcase/editor_tools/level_checklist/panel.tscn").instantiate())
	add_dock(dock)

func _exit_tree() -> void:
	remove_dock(dock)
	dock.queue_free()

# The switch for panel.gd. It is already written: it hangs what your sheet makes when the plugin is switched on, and takes it away when it is switched off. Enable plugin works from here or from your sheet.

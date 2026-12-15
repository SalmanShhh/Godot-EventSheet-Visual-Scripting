@tool
extends EditorPlugin

const NOTES_PATH: String = "res://notes.txt"

var dock: EditorDock
var text_edit: TextEdit
var save_button: Button


func _enter_tree() -> void:
	text_edit = TextEdit.new()
	text_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_edit.placeholder_text = "Write a note..."
	if FileAccess.file_exists(NOTES_PATH):
		text_edit.text = FileAccess.get_file_as_string(NOTES_PATH)
	save_button = Button.new()
	save_button.text = "Save"
	save_button.icon = EditorInterface.get_editor_theme().get_icon("Save", "EditorIcons")
	save_button.pressed.connect(_on_save_pressed)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_child(text_edit)
	box.add_child(save_button)
	dock = EditorDock.new()
	dock.title = "Notes"
	dock.default_slot = EditorDock.DOCK_SLOT_LEFT_BL
	dock.add_child(box)
	add_dock(dock)


func _exit_tree() -> void:
	remove_dock(dock)
	dock.queue_free()
	dock = null


func _on_save_pressed() -> void:
	var file: FileAccess = FileAccess.open(NOTES_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(text_edit.text)
	file.close()
	EditorInterface.get_editor_toaster().push_toast("Notes saved")

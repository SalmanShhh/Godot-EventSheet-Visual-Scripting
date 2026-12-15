@tool
extends EditorScript


func _run() -> void:
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = "Delete empty folders?"
	dialog.dialog_text = "This cannot be undone."
	dialog.confirmed.connect(_delete_empty)
	dialog.canceled.connect(dialog.queue_free)
	EditorInterface.popup_dialog_centered(dialog, Vector2i(320, 120))
	var picker: EditorFileDialog = EditorFileDialog.new()
	picker.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	picker.add_filter("*.csv", "Tables")
	picker.file_selected.connect(func(path: String) -> void: print(path))
	EditorInterface.get_base_control().add_child(picker)
	picker.popup_centered_ratio(0.5)


func _delete_empty() -> void:
	var removed: Array = []
	for folder: String in DirAccess.get_directories_at("res://"):
		if DirAccess.get_files_at("res://" + folder).is_empty():
			DirAccess.remove_absolute("res://" + folder)
			removed.append(folder)
	print("Removed: ", ", ".join(removed))
	await EditorInterface.get_base_control().get_tree().create_timer(0.5).timeout
	EditorInterface.restart_editor(true)

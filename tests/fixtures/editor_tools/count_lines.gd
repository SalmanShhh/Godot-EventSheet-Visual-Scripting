extends SceneTree


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var root_path: String = args[0] if args.size() > 0 else "res://"
	var total: int = count_folder(root_path)
	print("%d lines" % total)
	if total == 0:
		printerr("No scripts found.")
		quit(1)
		return
	quit()


func count_folder(path: String) -> int:
	var total: int = 0
	for file_name: String in DirAccess.get_files_at(path):
		if file_name.get_extension() != "gd":
			continue
		total += FileAccess.get_file_as_string(path.path_join(file_name)).split("\n").size()
	for folder: String in DirAccess.get_directories_at(path):
		total += count_folder(path.path_join(folder))
	return total

# Godot EventSheets - the project's globals (autoloads), and the file each one loads.
#
# Godot's own Project Settings saves a global as "*uid://..." rather than "*res://...", so anything that
# compares or reads a global's file asks here. It names no plugin class: a boot-path script may call it.
@tool
class_name EventSheetAutoloads
extends RefCounted


## Every global as {name: file}, in the order project.godot lists them.
static func all() -> Dictionary:
	var found: Dictionary = {}
	for property: Dictionary in ProjectSettings.get_property_list():
		var setting: String = str(property.get("name", ""))
		if setting.begins_with("autoload/"):
			found[setting.trim_prefix("autoload/")] = file_of(setting.trim_prefix("autoload/"))
	return found


## The file the global `autoload_name` loads, "" when there is no such global.
static func file_of(autoload_name: String) -> String:
	return file(str(ProjectSettings.get_setting("autoload/" + autoload_name, "")))


## The file a stored value loads, without the "*". A uid the project no longer knows stays as written.
static func file(value: String) -> String:
	var target: String = value.trim_prefix("*").strip_edges()
	if not target.begins_with("uid://"):
		return target
	var id: int = ResourceUID.text_to_id(target)
	return ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else target

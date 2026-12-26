# Godot EventSheets - Export integrity hook
# Recompiles every event sheet in the project when an export starts, so an exported game
# can never ship a stale generated script (the architecture guarantee this protects:
# exports contain only plain generated GDScript - no plugin dependency, no interpreter).
# Failures are loud push_errors naming the sheet; GDScript-backed sheets are skipped
# (their .gd already IS the source of truth on disk).
@tool
class_name EventSheetExportIntegrityPlugin
extends EditorExportPlugin

## Decides which files of the plugin the exported game can do without. Loaded when an export starts.
const LEAVE_OUT_PATH: String = "res://addons/eventforge/editor/export_leave_out.gd"

var _leave_out: RefCounted = null


# Godot asks its export plugins about each file in the order of their names, and stops at the first that
# deals with it. This one has to come before Godot's own "GDScript", which takes every script.
func _get_name() -> String:
	return "EventSheetsExportIntegrity"


func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	var report: Dictionary = recompile_all_sheets()
	print("[Godot EventSheets] export integrity: %d sheet(s) recompiled, %d failed." % [int(report.get("compiled", 0)), int(report.get("failed", 0))])
	_leave_out = load(LEAVE_OUT_PATH).new(get_export_preset())


func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if _leave_out != null and _leave_out.leaves_out(path):
		skip()


func _export_end() -> void:
	if _leave_out != null and not _leave_out.summary().is_empty():
		print(_leave_out.summary())
	_leave_out = null


## Walks res:// for EventSheetResource .tres files and recompiles each to its existing
## pair (the compiler's resolution - never a parallel duplicate next to a builder-shipped
## sibling). Returns {compiled: int, failed: int, failures: Array[String]}.
## Static + headless-safe so tests (and CI) can run the exact export-time pass.
static func recompile_all_sheets(root: String = "res://") -> Dictionary:
	# The templates helper and THE COMPILER load by path, not by class name: this export plugin
	# registers at editor boot, and naming EventSheetCompiler would compile its whole subtree right
	# there. An export run absorbs the one-time load instead (it compiles sheets anyway).
	var templates: Script = load("res://addons/eventforge/sheet_templates.gd")
	var compiler: Script = load("res://addons/eventforge/compiler/sheet_compiler.gd")
	var report: Dictionary = {"compiled": 0, "failed": 0, "failures": []}
	for sheet_path: String in _find_sheet_paths(root):
		# Templates are blueprints, not game code: compiling them at export would
		# strew *_generated.gd siblings through the templates dir (sweep catch).
		if templates.is_template_path(sheet_path):
			continue
		var sheet: EventSheetResource = load(sheet_path) as EventSheetResource
		if sheet == null or not sheet.external_source_path.is_empty():
			continue
		var result: Dictionary = compiler.compile(sheet, "")
		if bool(result.get("success", false)):
			report["compiled"] = int(report["compiled"]) + 1
		else:
			report["failed"] = int(report["failed"]) + 1
			(report["failures"] as Array).append(sheet_path)
			if str(result.get("refused_path", "")).is_empty():
				push_error("[Godot EventSheets] sheet failed to compile at export: %s - %s" % [sheet_path, str(result.get("errors", []))])
			else:
				# Nothing is wrong with the sheet: a script of the same name is not its own, so it was left alone.
				push_error("[Godot EventSheets] at export, %s" % str((result.get("errors", []) as Array)[0]))
	return report


static func _find_sheet_paths(root: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var directories: Array[String] = [root]
	while not directories.is_empty():
		var current: String = directories.pop_back()
		# The addon folders and .godot never contain user sheets; skipping keeps this fast.
		if current.begins_with("res://.godot") or current.begins_with("res://addons"):
			continue
		var dir: DirAccess = DirAccess.open(current)
		if dir == null:
			continue
		dir.list_dir_begin()
		var entry: String = dir.get_next()
		while not entry.is_empty():
			var entry_path: String = current.path_join(entry)
			if dir.current_is_dir():
				if not entry.begins_with("."):
					directories.append(entry_path)
			elif entry.get_extension() == "tres":
				# Cheap pre-filter: only load .tres files that reference the sheet class.
				var header: String = FileAccess.get_file_as_string(entry_path).left(400)
				if header.contains("EventSheetResource") or header.contains("event_sheet.gd"):
					found.append(entry_path)
			entry = dir.get_next()
		dir.list_dir_end()
	# Path order, always - the directory walk hands files back in filesystem order (near-alphabetical
	# on NTFS, hash order on ext4), and this order is the export report's failure order.
	found.sort()
	return found

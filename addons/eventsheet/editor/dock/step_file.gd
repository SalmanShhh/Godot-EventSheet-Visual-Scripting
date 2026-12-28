# The sheet an undo or a redo brings back, set on the file its tab stands on now. A step made before the first
# save of a new sheet, or before a Save As, still names the file of that time (or none), and saving it as it was
# would write the wrong file or no script at all. Loaded by path when a step is first taken back.
extends RefCounted


## A copy of `snapshot` for the tab on screen. For a sheet now saved as a script, a step from before it had one
## is read back from what saving it would have written, as the first save itself reads the sheet back.
static func onto(dock: Control, snapshot: EventSheetResource) -> EventSheetResource:
	var step: EventSheetResource = snapshot.duplicate(true)
	var now: EventSheetResource = dock._current_sheet
	if now == null or step.external_source_path == now.external_source_path:
		return step
	var path: String = now.external_source_path
	if path.is_empty():
		# Saved as a .tres since: the sheet writes its own header again and leaves the script alone.
		if dock._current_sheet_path.get_extension() == "tres":
			step.external_source_path = ""
			dock._sheet_io._drop_script_header(step)
		return step
	if not step.external_source_path.is_empty():
		step.external_source_path = path
		return step
	var compiler: GDScript = load("res://addons/eventforge/compiler/sheet_compiler.gd")
	var text: String = str(compiler.echo(step, true, true, true).get("output", ""))
	var importer: GDScript = load("res://addons/eventforge/importer/gdscript_importer.gd")
	var backed: EventSheetResource = null if text.is_empty() else importer.new().import_external_source(text, true, path)
	if backed == null:
		return now.duplicate(true)
	backed.external_source_path = path
	return backed

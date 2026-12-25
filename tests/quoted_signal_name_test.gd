# A sheet saved when Emit Signal kept its signal's name in quotes still writes a line Godot loads.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	# Kept as text in the tree, so nothing that lists the project's sheets takes the fixture for one.
	var path: String = SUPPORT.own_path("quoted_signal_name_sheet.tres")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string("res://tests/fixtures/quoted_signal_name_sheet.tres.txt"))
	file.close()
	var sheet: EventSheetResource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as EventSheetResource
	if not SUPPORT.check("quoted_signal_name", "the old sheet loads", sheet != null, true):
		return false
	var output: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	var ok := SUPPORT.check("quoted_signal_name", "the row writes the line it used to",
		output.contains("emit_signal(&\"damage_taken\", 10)"), true)
	var script := GDScript.new()
	script.source_code = output
	ok = SUPPORT.check("quoted_signal_name", "and the script loads", script.reload(), OK) and ok
	var action := ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = "EmitSignal"
	for row: Array in [["died", "", "died.emit()"], ["\"died\"", "", "emit_signal(&\"died\")"],
			["&\"died\"", "1, 2", "emit_signal(&\"died\", 1, 2)"]]:
		action.parameters = {"signal_name": row[0], "args": row[1]}
		ok = SUPPORT.check("quoted_signal_name", "a name written %s" % row[0],
			EventSheetActionCodegen.generate_action(action), row[2]) and ok
	return ok

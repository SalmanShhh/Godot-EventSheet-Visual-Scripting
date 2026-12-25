# Godot EventSheets - what renaming a variable or a class reaches: never the words inside quotes, the
# other scripts that use it through a variable typed as this class, and the types other sheets write.
# A class rename answers the files it writes, so one undo can put them back.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const OTHER := preload("res://addons/eventsheet/editor/dock/rename_other_files.gd")
const CLASS_EDITS := preload("res://addons/eventsheet/editor/dock/class_rename_edits.gd")


static func run() -> bool:
	var hud: String = "extends Control\n@export var player: Player\nfunc _ready() -> void:\n\tprint(\"health \", player.health)\n\tvar box := health_box.health\n\t# health\n"
	var lines: Array[Dictionary] = OTHER.uses(hud, "health", "Player")
	var found: Array = lines.map(func(line: Dictionary) -> Array: return [line["line"], line["certain"]])
	var after: String = OTHER.rewritten(hud, "health", "hit_points", [3])
	var path: String = SUPPORT.own_path("save_hero.gd")
	var before: String = "extends Node\nvar hero: Hero\n"
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(before)
	file.close()
	var edits: Dictionary = CLASS_EDITS.of([{"path": path, "count": 1, "open": false}], "Hero", "Champion")
	var sheet: EventSheetResource = EventSheetResource.new()
	var event: EventRow = EventRow.new()
	var local: LocalVariable = LocalVariable.new()
	local.name = "found"
	local.type_name = "Hero"
	event.local_variables.append(local)
	sheet.events.append(event)
	EventSheetRefactor.rename_symbol(sheet, "Hero", "Champion", true)
	return SUPPORT.pins("rename_windows_fixes_test", [
		["a use on a typed variable is certain, another is offered, a comment is not", found, [[3, true], [4, false]]],
		["only the ticked line changes, and not its quoted words", after.split("\n")[3], "\tprint(\"health \", player.hit_points)"],
		["a class rename answers the file's before and after", edits.get(path, {}), {"before": before, "after": "extends Node\nvar hero: Champion\n"}],
		["and writes nothing by itself", FileAccess.get_file_as_string(path), before],
		["the type of a variable kept by an event is renamed", local.type_name, "Champion"],
	])

# Godot EventSheets - changing a line of a signal event as code keeps the signal connected
#
# The rows made from typed lines take everything that names the trigger from the event they replace:
# the signal's source, the handler's name and header, and how the file wired it. A connection made in the
# script, one made in the scene and two events sharing one handler each change by one line.
@tool
class_name PanelEditKeepsSignalTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "panel_edit_keeps_signal_test"
## A script whose handler is connected by the scene beside it.
const SCENE_SCRIPT := "res://tests/fixtures/scene_wired_coin.gd"
const IN_CODE := "extends Node2D\n\nvar score: int = 0\n\n\nfunc _ready() -> void:\n\t$Coin.body_entered.connect(_on_coin_taken)\n\n\nfunc _on_coin_taken(body: Node2D) -> void:\n\tif score < 10:\n\t\tscore += 1\n\n\nfunc _process(_delta: float) -> void:\n\tscore += 0\n"
const SHARED := "extends Node2D\n\nvar score: int = 0\n\n\nfunc _ready() -> void:\n\t$Coin.body_entered.connect(_on_coin_taken)\n\n\nfunc _on_coin_taken(body: Node2D) -> void:\n\tif score < 10:\n\t\tscore += 1\n\tif score > 5:\n\t\tscore += 2\n"


static func run() -> bool:
	var rows: Array = []
	rows.append(["a signal connected in the script", _changed(IN_CODE, "score += 1", "score += 5"),
		IN_CODE.replace("score += 1", "score += 5")])
	rows.append(["two events sharing a handler", _changed(SHARED, "score += 2", "score += 7"),
		SHARED.replace("score += 2", "score += 7")])
	rows.append(["the first of two events sharing a handler", _changed(SHARED, "score += 1", "score += 4"),
		SHARED.replace("score += 1", "score += 4")])

	# Wired by the scene file: the script holds no connect line, and must not gain one.
	var written: String = FileAccess.get_file_as_string(SCENE_SCRIPT)
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external(SCENE_SCRIPT)
	rows.append(["a signal connected in the scene", _edit(sheet, "score += 1", "score += 5"), written.replace("score += 1", "score += 5")])

	# The same edit through the practice window's door, which takes rows that do not read back exactly.
	sheet = EventSheetGDScriptImporter.new().import_external_source(IN_CODE, true, "")
	sheet.external_source_path = "res://keeps_signal_practice.gd"
	var event: EventRow = _event_holding(sheet, "score += 1")
	var made: Array = EventSheetPracticeCheck.rows_for_text(sheet, event, "while score < 3:\n\tscore += 1") if event != null else []
	if not made.is_empty():
		EventSheetPracticeCheck.replace_event(sheet.events, event.event_uid, made)
	rows.append(["lines kept as code stay in the same handler", str(EventSheetCompiler.echo(sheet).get("output", "")),
		IN_CODE.replace("\tif score < 10:\n\t\tscore += 1\n", "\twhile score < 3:\n\t\tscore += 1\n")])
	return SUPPORT.pins(P, rows)


static func _changed(source: String, from: String, to: String) -> String:
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(source, true, "")
	sheet.external_source_path = "res://keeps_signal_probe.gd"
	return _edit(sheet, from, to)


static func _edit(sheet: EventSheetResource, from: String, to: String) -> String:
	var event: EventRow = _event_holding(sheet, from)
	if event == null:
		return "no event holds %s" % from
	var lines: String = "\n".join(EventSheetPracticeCheck.event_code(sheet, event)["lines"])
	var made: Array = EventSheetPracticeCheck.rows_for_edit(sheet, event, lines.replace(from, to))
	if made.is_empty():
		return "refused"
	EventSheetPracticeCheck.replace_event(sheet.events, event.event_uid, made)
	return str(EventSheetCompiler.echo(sheet).get("output", ""))


static func _event_holding(sheet: EventSheetResource, line: String) -> EventRow:
	for entry: Variant in sheet.events:
		if entry is EventRow:
			var code: Dictionary = EventSheetPracticeCheck.event_code(sheet, entry)
			if bool(code.get("ok", false)) and "\n".join(code["lines"]).contains(line):
				return entry
	return null

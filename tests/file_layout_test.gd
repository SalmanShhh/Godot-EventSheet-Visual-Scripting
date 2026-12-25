# A script whose lines are written another way (Windows endings, no last newline, spaces, a tab on a
# blank line, a byte order mark) opens with the same events as the plain file, saves untouched to the
# same bytes, and stays a script Godot loads once On Ready is added.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")

const BASE := "extends Node2D\n\n@export var speed: float = 200.0\nvar score: int = 0\n\n\nfunc _ready() -> void:\n\tprint(\"hello\")\n\tscore = 0\n\n\tprint(\"\"\"two\n\tlines\"\"\")\n\n\nfunc _process(delta: float) -> void:\n\tposition.x += speed * delta\n\tif score > 3:\n\t\tscore = 0\n"


static func run() -> bool:
	var ok := true
	var kinds: Dictionary = {
		"windows endings": BASE.replace("\n", "\r\n"),
		"no last newline": BASE.trim_suffix("\n"),
		"four spaces": BASE.replace("\n\t\t", "\n        ").replace("\n\t", "\n    "),
		"two spaces": BASE.replace("\n\t\t", "\n    ").replace("\n\t", "\n  "),
		"tab on a blank line": BASE.replace("score = 0\n\n\tprint", "score = 0\n\t\n\tprint").replace("\n\n\nfunc _process", "\n\t\n\nfunc _process"),
		"byte order mark": BASE,
		"all at once": BASE.trim_suffix("\n").replace("\n", "\r\n"),
		"mixed endings": BASE.replace("print(\"hello\")\n\tscore = 0\n", "print(\"hello\")\r\n\tscore = 0\r\n").replace("func _ready() -> void:\n", "func _ready() -> void:\r\n"),
	}
	var plain_events: int = -1
	var plain_path: String = SUPPORT.own_path("layout_plain.gd")
	_write(plain_path, BASE.to_utf8_buffer())
	plain_events = _events(_open(plain_path))
	ok = SUPPORT.check("file_layout", "the plain file reads as events", plain_events > 0, true) and ok
	for kind: String in kinds:
		var bytes: PackedByteArray = str(kinds[kind]).to_utf8_buffer()
		if kind == "byte order mark":
			bytes = PackedByteArray([0xEF, 0xBB, 0xBF]) + bytes
		var path: String = SUPPORT.own_path("layout_%s.gd" % kind.replace(" ", "_"))
		_write(path, bytes)
		var sheet: EventSheetResource = _open(path)
		if kind != "mixed endings":
			ok = SUPPORT.check("file_layout", "%s: the same events as the plain file" % kind, _events(sheet), plain_events) and ok
		EventSheetCompiler.compile(sheet, path)
		ok = SUPPORT.check("file_layout", "%s: an untouched save keeps every byte" % kind, FileAccess.get_file_as_bytes(path), bytes) and ok
		var ready := EventRow.new()
		ready.trigger_provider_id = "Core"
		ready.trigger_id = "OnReady"
		var action := RawCodeRow.new()
		action.code = "score += 1"
		ready.actions.append(action)
		sheet.events.append(ready)
		if kind == "mixed endings":
			ok = SUPPORT.check("file_layout", "%s: the title bar says why it is code" % kind,
				EventSheetReadingCoverage.layout_reason(sheet).size(), 2) and ok
			# The event goes into the function held as code, so it is not a second `_ready`.
			ok = SUPPORT.check("file_layout", "%s: a function held as code takes the event" % kind,
				Array(EventSheetCompiler.handler_name_clashes(sheet)), []) and ok
			var joined: String = str(EventSheetCompiler.echo(sheet, true).get("output", ""))
			var loaded := GDScript.new()
			loaded.source_code = joined
			ok = SUPPORT.check("file_layout", "%s: written once, inside it" % kind,
				[joined.count("func _ready("), joined.count("score += 1"), loaded.reload()],
				[1, str(kinds[kind]).count("score += 1") + 1, OK]) and ok
			continue
		var output: String = str(EventSheetCompiler.echo(sheet, true).get("output", ""))
		var script := GDScript.new()
		script.source_code = output
		ok = SUPPORT.check("file_layout", "%s: loads with On Ready added" % kind, script.reload(), OK) and ok
		ok = SUPPORT.check("file_layout", "%s: one _ready" % kind, output.count("func _ready("), 1) and ok
		if kind == "windows endings":
			ok = SUPPORT.check("file_layout", "every line ends the file's way", output.count("\n"), output.count("\r\n")) and ok
		if kind == "four spaces":
			ok = SUPPORT.check("file_layout", "a new line is indented with spaces", output.contains("    score += 1"), true) and ok
			ok = SUPPORT.check("file_layout", "and no tab outside the text", output.count("\t"), 0) and ok
	return ok


static func _write(path: String, bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


static func _open(path: String) -> EventSheetResource:
	return EventSheetGDScriptImporter.new().import_external(path)


static func _events(sheet: EventSheetResource) -> int:
	var found: int = 0
	for row: Variant in sheet.events:
		if row is EventRow:
			found += 1
	return found

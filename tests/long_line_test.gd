# One very long line of data opens in moments, and dropping an open to start another does not wait.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
## Writing the line back, and dropping one open to start another.
const WRITE_BUDGET_MS: int = 2000
const DROP_BUDGET_MS: int = 500


static func run() -> bool:
	var values := PackedStringArray()
	for number: int in range(16000):
		values.append(str(number))
	var source: String = "extends Node\n\nvar data: Array = [%s]\nvar score: int = 0\n\n\nfunc _ready() -> void:\n\tprint(\"hello\")\n" % ", ".join(values)
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(source)
	sheet.external_source_path = SUPPORT.own_path("long_line.gd")
	var started: int = Time.get_ticks_msec()
	var written: String = str(EventSheetCompiler.echo(sheet, true).get("output", ""))
	var taken: int = Time.get_ticks_msec() - started
	print("[measure] writing a 100 KB line: %d ms" % taken)
	var ok := SUPPORT.check("long_line", "the line is written back unchanged", written == source, true)
	ok = SUPPORT.check("long_line", "and in under two seconds", taken < WRITE_BUDGET_MS, true) and ok
	ok = SUPPORT.check("long_line", "a scan sets string contents aside as before",
		EventSheetCompiler._without_string_literals("a(\"x\\\"y\", 'z') + b"), "a(\"\", '') + b") and ok
	ok = SUPPORT.check("long_line", "and keeps a quote left open",
		EventSheetCompiler._without_string_literals("say(\"never closed"), "say(\"") and ok
	var path: String = SUPPORT.own_path("long_line.gd")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(source)
	file.close()
	var first := EventSheetOpenJob.new()
	first.start(path)
	started = Time.get_ticks_msec()
	first.drop()
	var second := EventSheetOpenJob.new()
	second.start(path)
	ok = SUPPORT.check("long_line", "dropping an open and starting another returns at once",
		Time.get_ticks_msec() - started < DROP_BUDGET_MS, true) and ok
	ok = SUPPORT.check("long_line", "and the second still opens", second.finish() != null, true) and ok
	return ok

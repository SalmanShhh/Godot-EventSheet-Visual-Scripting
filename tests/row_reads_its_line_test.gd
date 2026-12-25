# A row read from a line says what the line does: a factor written in front of `delta` shows in the
# rate, and a comparison never takes an `and` or an `or` into one of its sides.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")

const SOURCE := "extends CharacterBody2D\n\nvar speed: float = 8.0\nvar health: int = 5\n\n\nfunc _physics_process(delta: float) -> void:\n\tvelocity.x = move_toward(velocity.x, 0.0, speed * 10.0 * delta)\n\tvelocity.y = move_toward(velocity.y, 98.0, 98.0 * 0.25 * delta)\n\tposition = position.move_toward(Vector2.ZERO, speed * 3.0 * delta)\n\tvelocity.y += speed + 2.0 * delta\n\tif not (health > 3 and speed < 5.0):\n\t\thealth = 0\n"


static func run() -> bool:
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(SOURCE)
	var rows: Array = []
	_collect(sheet.events, rows)
	var ok := SUPPORT.check("row_reads_its_line", "the lines read as rows", rows.size() > 3, true)
	var rates: Array = []
	for row: Resource in rows:
		var values: Dictionary = row.get("params")
		if values.has("delta_t"):
			ok = SUPPORT.check("row_reads_its_line", "the frame time is delta alone", values["delta_t"], "delta") and ok
		if values.has("rate"):
			rates.append(values["rate"])
		if row is ACECondition and values.has("op"):
			ok = SUPPORT.check("row_reads_its_line", "no side of a comparison holds an and",
				str(values).contains(" and "), false) and ok
		if values.has("gravity"):
			ok = SUPPORT.check("row_reads_its_line", "a sum is not read as a thing per second",
				str(values["gravity"]).contains("+"), false) and ok
	ok = SUPPORT.check("row_reads_its_line", "each factor is in its rate", rates,
		["speed * 10.0", "98.0 * 0.25"]) and ok
	var called: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(
		SOURCE.replace("speed * 3.0 * delta", "speed * get_process_delta_time()"))
	var called_rows: Array = []
	_collect(called.events, called_rows)
	ok = SUPPORT.check("row_reads_its_line", "the call that answers the frame time is the frame time",
		called_rows.any(func(row: Resource) -> bool:
			return (row.get("params") as Dictionary).get("delta_t", "") == "get_process_delta_time()"), true) and ok
	sheet.external_source_path = "user://row_reads_its_line.gd"
	ok = SUPPORT.check("row_reads_its_line", "and the file is written back unchanged",
		str(EventSheetCompiler.echo(sheet, true).get("output", "")), SOURCE) and ok
	return ok


static func _collect(items: Array, found: Array) -> void:
	for item: Variant in items:
		if item is EventRow:
			for entry: Variant in (item as EventRow).conditions + (item as EventRow).actions:
				if entry is ACEAction or entry is ACECondition:
					found.append(entry)
			_collect((item as EventRow).sub_events, found)

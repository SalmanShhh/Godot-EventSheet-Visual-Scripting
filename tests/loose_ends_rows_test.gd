# Godot EventSheets - two loose ends of the rows, pinned: the sheet head and the status bar count the same events,
# an event with a trigger and no condition shows its trigger, and a group header the file spells with one hash is
# never drawn as a row of code.
@tool
class_name LooseEndsRowsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const LINES := preload("res://tools/reading_lines.gd")
const P := "loose_ends_rows_test"
const BOOMER := "res://demo/showcase/boomer_level/boomer_level.gd"
const CAROUSEL := "res://demo/showcase/carousel/showcase_carousel.gd"


static func _sheet_of(path: String) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(
		FileAccess.get_file_as_string(path), true, path)
	if sheet != null:
		sheet.external_source_path = path
	return sheet


static func run() -> bool:
	var ok: bool = true
	var boomer: EventSheetResource = _sheet_of(BOOMER)
	var counted: int = EventSheetResource.event_count(boomer.events, boomer.functions)
	var head_words: String = ""
	var trigger_words: PackedStringArray = PackedStringArray()
	for reading: Variant in LINES.readings_of_sheet(boomer, BOOMER):
		var text: String = " ".join(reading.plain)
		if text.contains(" events") and str(reading.lane) == "-":
			head_words += text
		if str(reading.lane) == "condition" and text == "On process":
			trigger_words.append(text)
	ok = SUPPORT.check(P, "the sheet head and the status bar say the same number of events",
		head_words.contains(EventSheetDock.event_count_text(counted)), true) and ok
	# The level's one process-tick event (the weapon's feel and the HUD line, which follow each other in
	# `_process`) has no condition, and draws its trigger. The rocket runs on the physics step.
	ok = SUPPORT.check(P, "an on-process event with no condition draws its trigger", trigger_words.size(), 1) and ok
	var carousel: EventSheetResource = _sheet_of(CAROUSEL)
	var drawn_as_code: int = 0
	for reading: Variant in LINES.readings_of_sheet(carousel, CAROUSEL):
		if " ".join(reading.plain).contains("@ace_group"):
			drawn_as_code += 1
	ok = SUPPORT.check(P, "no row of the carousel draws the header as code", drawn_as_code, 0) and ok
	return ok

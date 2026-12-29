# A rebuild of the rows states the sheet's patterns ONCE, and keeps what it stated.
#
# The registry of pattern claims lives exactly as long as one row build. The build used to walk the
# whole file for its claims, clear the registry a few lines later (which threw those claims away),
# and walk the file again the first time anything asked - so every rebuild paid for the walk twice,
# and the nearest-in-family (turret) claim, made only by that first walk, never survived a build at
# all. This pins both halves:
#   1. a built view holds the turret claim its file writes;
#   2. building the rows and drawing every one of them runs the file-level walk once.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const P := "rebuild_claims_test"


static func run() -> bool:
	BehaviorShapeReadingTest._write_source()
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external(BehaviorShapeReadingTest.SOURCE_PATH)
	var view: EventSheetViewport = EventSheetViewport.new()
	view.set_ace_registry(EventSheetACERegistry.new())
	view.size = Vector2(1900.0, 1100.0)
	var walks_before: int = EventSheetViewportReadingRows.claim_walks
	view.set_sheet(sheet)
	view.settle_all_row_heights()
	var walks: int = EventSheetViewportReadingRows.claim_walks - walks_before
	var patterns: PackedStringArray = PackedStringArray()
	for claim: Variant in EventSheetPatternFacts.claims(view._sheet):
		patterns.append(str((claim as Dictionary).get("pattern", "")))
	var ok: bool = SUPPORT.pins(P, [
		["a built view holds the turret claim its file writes", patterns.has("turret"), true],
		["a build and a full draw run the file-level claim walk once", walks, 1],
	])
	view.free()
	return _rows_above_the_view_are_all_counted() and ok


# Rows are measured from their line count until their words are built, and measuring them all again moves
# the view by what the rows above it gained. A row is counted by where it stood BEFORE the rows above it
# moved it, and the row the view starts in by the share of it that is above the view, so the same row is at
# the same share of its height afterwards.
static func _rows_above_the_view_are_all_counted() -> bool:
	var long_words: String = "a long line of words that wraps over and over in a narrow lane ".repeat(4)
	var script: String = "extends Node\n\nvar health: int = 3\n"
	for index: int in 60:
		script += "\n\nfunc step_%d() -> void:\n\t# %s\n\tprint(\"%s\")\n\tif health > 1:\n\t\tprint(\"%s\")\n" % [index, long_words, long_words, long_words]
	var view: EventSheetViewport = EventSheetViewport.new()
	view.set_ace_registry(EventSheetACERegistry.new())
	view.size = Vector2(900.0, 500.0)
	view.set_sheet(EventSheetGDScriptImporter.new().import_external_source(script))
	var metrics: RefCounted = view._row_metrics_helper
	var last: int = view.get_flat_rows().size() - 1
	var row: int = int(last * 0.8)
	var anchor: float = metrics.row_top(row) + metrics.row_height(row) * 0.4
	var settled: Dictionary = metrics.settle_built_rows(0, last, anchor)
	var moved: float = anchor + float(settled["shift_above"])
	var ok: bool = SUPPORT.pins(P, [
		["the rows were measured before their words were built", settled["changed"], true],
		["the same row is at the top of the view", metrics.row_index_at_y(moved), row],
		["at the same share of its height",
			snappedf((moved - float(metrics.row_top(row))) / float(metrics.row_height(row)), 0.01), 0.4],
	])
	view.free()
	return ok

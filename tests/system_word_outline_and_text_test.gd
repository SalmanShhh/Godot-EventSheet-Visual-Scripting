@tool
extends RefCounted

# The word chosen for the built-in rows reaches the two places that used to say "System" regardless:
# the Outline under an Arranged-By-object view (the header and the trigger line), and the text a
# sheet is exported as, which must read the same whatever word is chosen because it carries no
# object word at all.

const SUPPORT := preload("res://tests/support.gd")
const P := "system_word_outline_and_text_test"


static func run() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	sheet.events.append(event)
	var by_default: Array = _outline_labels(sheet, EventSheetArrangement.MODE_OBJECT)
	var trigger_default: Array = _outline_labels(sheet, EventSheetArrangement.MODE_TRIGGER)
	var listing_default: String = _listing(sheet)
	EventSheetWords.set_word("system_card", EventSheetWords.familiar_words_enabled(), "Godot")
	var chosen: Array = _outline_labels(sheet, EventSheetArrangement.MODE_OBJECT)
	var trigger_chosen: Array = _outline_labels(sheet, EventSheetArrangement.MODE_TRIGGER)
	var listing_chosen: String = _listing(sheet)
	EventSheetWords.reset()
	return SUPPORT.pins(P, [
		["by default the object header says System", by_default[0], "System"],
		["a chosen word replaces it in the Outline header", chosen[0], "Godot"],
		["the trigger header is the trigger's own words either way", trigger_chosen[0], trigger_default[0]],
		["the text export is the same under either word", listing_chosen, listing_default],
		["and it carries neither word", listing_chosen.contains("Godot") or listing_chosen.contains("System"), false],
	])


static func _outline_labels(sheet: EventSheetResource, mode: int) -> Array:
	var viewport: EventSheetViewport = EventSheetViewport.new()
	viewport.set_sheet(sheet)
	var rows: Array = []
	rows.assign(viewport.get_row_tree())
	viewport.free()
	var labels: Array = []
	for entry: Variant in EventSheetOutlinePanel.arranged_entries(sheet, rows, mode):
		labels.append(str((entry as Dictionary).get("label", "")))
	return labels


static func _listing(sheet: EventSheetResource) -> String:
	var viewport: EventSheetViewport = EventSheetViewport.new()
	viewport.set_sheet(sheet)
	var rows: Array = []
	rows.assign(viewport.get_row_tree())
	viewport.ensure_words_in(rows)
	var text: String = EventSheetTextListing.markdown_for_rows(rows, "sheet")
	viewport.free()
	return text

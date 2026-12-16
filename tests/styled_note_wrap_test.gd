@tool
extends RefCounted

# A note with markup in it (`[b]Name[/b] - words`) is drawn from its styled segments, so the wrapping
# and the variable colouring have to count on the words as DRAWN. Counted on the typed text, every
# tag before a word moved the break and the colour a few letters late: a note split inside "in" and
# painted "pan|el" in a different colour.

const SUPPORT := preload("res://tests/support.gd")
const P := "styled_note_wrap_test"
const TYPED := "# [b]Editor Tool[/b] - these events run inside the EDITOR when you run the compiled script, never in the game."


static func run() -> bool:
	var segments: Array[Dictionary] = EventSheetBBCodeLite.parse(TYPED, Color.WHITE, true)
	var metadata: Dictionary = {"bbcode_segments": segments}
	var plain: String = EventSheetViewportRowMetrics.segments_plain_text(metadata, TYPED)
	var font: Font = ThemeDB.fallback_font
	var starts: PackedInt32Array = EventSheetViewportRowMetrics.wrap_break_points(plain, 300.0, font, 14)
	var splits_a_word: bool = false
	for start: int in starts:
		if start > 0 and start < plain.length() and plain[start - 1] != " ":
			splits_a_word = true
	return SUPPORT.pins(P, [
		["the drawn words have no tags", plain.contains("["), false],
		["the drawn words lead with the note mark", plain.begins_with("# Editor Tool - these"), true],
		["a cell with no segments falls back to its text", EventSheetViewportRowMetrics.segments_plain_text({}, "abc"), "abc"],
		["the note wraps onto more than one line at this width", starts.size() > 1, true],
		["no break falls inside a word", splits_a_word, false],
	])

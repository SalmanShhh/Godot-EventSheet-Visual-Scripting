# EventSheets - an editor add-on's opening note stays a row on the canvas.
#
# A file's closing paragraph is claimed by the name card as the file's description and its row is left
# off the canvas, which suits a game script. An editor add-on's card already says what the file is in its
# own words, and the note is what a person making one reads first, so the four add-on starters (the
# Inspector add-on, the context menu item, the thumbnail maker and the debugger panel) keep it as a row
# after they are saved and opened again.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "editor_add_on_note_stays_row_test"


static func run() -> bool:
	var claimed: PackedStringArray = PackedStringArray()
	for template_id: int in [18, 19, 21, 22]:
		var path: String = SUPPORT.own_path("add_on_%d.gd" % template_id)
		EventSheetCompiler.compile(EventSheetStarterTemplates.build_starter(template_id), path, true, true, true)
		var reopened: EventSheetResource = EventSheetGDScriptImporter.new().import_external(path)
		var note_rows: int = 0
		for entry: Variant in reopened.events:
			if entry is CommentRow and (entry as CommentRow).text.length() >= 60:
				note_rows += 1
		if note_rows == 0 or EventSheetViewportRowBuilder.new().closing_description_note(reopened, "") != null:
			claimed.append(str(template_id))
	# A game script's closing paragraph is still the card's description.
	var game: EventSheetResource = EventSheetResource.new()
	game.host_class = "Node"
	var closing: CommentRow = CommentRow.new()
	closing.text = "A closing paragraph that is long enough to be the description of this script, said once."
	game.events.append(closing)
	return SUPPORT.pins(P, [
		["no add-on starter has its note claimed by the card", claimed, PackedStringArray()],
		["a game script's closing paragraph is still claimed", EventSheetViewportRowBuilder.new().closing_description_note(game, "") == closing, true],
	])

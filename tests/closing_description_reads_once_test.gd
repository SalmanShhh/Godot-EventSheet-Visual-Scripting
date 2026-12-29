# EventForge - the `#` paragraph a script closes on reads once: as the comment row it is, the sheet's last
# row. The head bar's name card does not say it as the file's description, so Edit description… writes the
# description and never that note, and a marked-up comment row never echoes its raw markup.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "closing_description_reads_once_test"

const CAROUSEL := "res://demo/showcase/carousel/showcase_carousel.gd"

## A file that closes on a paragraph and has no `##` prose of its own: the showcase's description moved out of
## its class description into a `#` note at the end of the file, written to this process's folder.
const CLOSING_NOTE_FILE := "closing_note_carousel.gd"


static func run() -> bool:
	var path: String = _file_with_closing_note()
	var sheet: EventSheetResource = _open(path)
	sheet.read_only = false
	var view: EventSheetViewport = _view(sheet)
	var card: Dictionary = _name_card(view)
	var closing: CommentRow = _last_note(sheet)
	var ok: bool = SUPPORT.pins(P, [
		["the file keeps its closing paragraph", closing != null, true],
		["the name card does not say it as the description", card.get("lines", PackedStringArray()), PackedStringArray()],
		["one row of the canvas draws it", _rows_drawing(view, closing), 1],
		["and the canvas ends on it", _last_root_row(view).source_resource == closing, true],
		["no span puts raw markup on the sheet", _raw_markup_spans(view), PackedStringArray()],
		["Edit description… edits the description", _door_action(card, "Edit description…"), EventSheetHeadBands.BAND_DESCRIPTION],
		["the file still re-emits byte for byte", str(EventSheetCompiler.compile(sheet).get("output", "")),
			FileAccess.get_file_as_string(path)],
	])
	view.free()
	# A marked-up note in the middle of a sheet keeps its row, and wears no echo.
	var marked: EventSheetResource = EventSheetResource.new()
	var note := CommentRow.new()
	note.text = "A [b]short[/b] note."
	var after := EventRow.new()
	marked.events = [note, after]
	var marked_style: EventSheetEditorStyle = EventSheetEditorStyle.new()
	marked_style.ensure_defaults()
	marked.editor_style = marked_style
	var marked_view: EventSheetViewport = _view(marked)
	ok = SUPPORT.pins(P, [
		["a mid-file note keeps its row", _rows_drawing(marked_view, _first_note(marked)), 1],
		["a marked-up note echoes no raw markup", _raw_markup_spans(marked_view), PackedStringArray()],
	]) and ok
	marked_view.free()
	return ok


## Opens the carousel showcase, moves its class description to a closing `#` note and writes the result.
static func _file_with_closing_note() -> String:
	var source: EventSheetResource = EventSheetGDScriptImporter.new().import_external(CAROUSEL)
	var note: CommentRow = CommentRow.new()
	note.text = source.class_description
	source.class_description = ""
	source.events.append(note)
	var path: String = SUPPORT.own_path(CLOSING_NOTE_FILE)
	source.external_source_path = path
	EventSheetCompiler.compile(source, path)
	return path


static func _open(path: String) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external(path)
	var style: EventSheetEditorStyle = EventSheetEditorStyle.new()
	style.ensure_defaults()
	sheet.editor_style = style
	return sheet


static func _view(sheet: EventSheetResource) -> EventSheetViewport:
	var view := EventSheetViewport.new()
	view.set_ace_registry(EventSheetACERegistry.new())
	view.set_sheet(sheet)
	return view


static func _name_card(view: EventSheetViewport) -> Dictionary:
	for row_data: EventRowData in view._root_rows:
		if not row_data.row_uid.begins_with(EventSheetViewportRowBuilder.SHEET_HEAD_BAR_UID_PREFIX):
			continue
		for span: EventSheetSemanticSpan in row_data.spans:
			if span.metadata is Dictionary and (span.metadata as Dictionary).get("head_card") is Dictionary:
				var card: Dictionary = (span.metadata as Dictionary)["head_card"]
				if str(card.get("id", "")) == "name":
					return card
	return {}


static func _last_note(sheet: EventSheetResource) -> CommentRow:
	for index: int in range(sheet.events.size() - 1, -1, -1):
		if sheet.events[index] is CommentRow:
			return sheet.events[index] as CommentRow
	return null


static func _first_note(sheet: EventSheetResource) -> CommentRow:
	for entry: Variant in sheet.events:
		if entry is CommentRow:
			return entry as CommentRow
	return null


static func _rows_drawing(view: EventSheetViewport, note: CommentRow) -> int:
	var found: int = 0
	for row_data: EventRowData in view._root_rows:
		if note != null and row_data.source_resource == note:
			found += 1
	return found


static func _last_root_row(view: EventSheetViewport) -> EventRowData:
	var rows: Array[EventRowData] = view._root_rows
	for index: int in range(rows.size() - 1, -1, -1):
		# The "+ Add event…" footer is the sheet's own last line, not a row of the file.
		if rows[index].indent == 0 and not rows[index].row_uid.begins_with("add_event_footer_"):
			return rows[index]
	return null


## Every span whose DRAWN text carries `[b]`: a span drawn through BBCode segments draws the
## segments, any other span its text.
static func _raw_markup_spans(view: EventSheetViewport) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for row_data: EventRowData in view._root_rows:
		for span: EventSheetSemanticSpan in row_data.spans:
			var drawn: String = span.text
			if span.metadata is Dictionary and (span.metadata as Dictionary).has("bbcode_segments"):
				drawn = ""
				for segment: Variant in (span.metadata as Dictionary)["bbcode_segments"]:
					drawn += str((segment as Dictionary).get("text", ""))
			if drawn.contains("[b]"):
				found.append(drawn.left(40))
	return found


static func _door_action(card: Dictionary, label: String) -> String:
	for door: Variant in card.get("doors", []):
		if door is Array and str((door as Array)[0]) == label:
			return str((door as Array)[1])
	return ""

# Godot EventSheets - MCP server: the words the sheet shows for each event.
#
# The rows are built by the same builder the canvas draws with, over a copy of the sheet, and each
# cell's words are kept under the address of the event or function it belongs to.
@tool
extends RefCounted

const ROW_EDITS := preload("res://addons/eventsheet/mcp/mcp_row_edits.gd")
## Cells that offer something or point somewhere else rather than saying what the row does.
const NOT_WORDS: PackedStringArray = ["include_open"]


## {address: {"when": [..], "do": [..]}} for every event and function of `sheet`.
static func of(sheet: EventSheetResource, registry: EventSheetACERegistry) -> Dictionary:
	var copy: EventSheetResource = sheet.duplicate(true)
	if copy.editor_style == null:
		var style: EventSheetEditorStyle = EventSheetEditorStyle.new()
		style.ensure_defaults()
		copy.editor_style = style
	var viewport: EventSheetViewport = EventSheetViewport.new()
	viewport.set_ace_registry(registry)
	viewport.set_reading_mode(true)
	viewport.set_sheet(copy)
	var words: Dictionary = {}
	_walk(viewport, viewport._root_rows, ROW_EDITS.places(copy), "", words)
	viewport.free()
	return words


static func _walk(viewport: EventSheetViewport, rows: Array, places: Dictionary, around: String, words: Dictionary) -> void:
	for row_data: EventRowData in rows:
		viewport._row_builder._ensure_event_spans(row_data)
		var source: Resource = row_data.source_resource if row_data.source_resource != null else row_data.reading_resource
		var address: String = str(places.get(source, ""))
		if not address.is_empty():
			# A branch the canvas unfolds from a one-line `a if b else c` keeps its question beside what it does.
			_take(row_data, words, address, row_data.ternary_view and row_data.ternary_action_index >= 0)
			# A function whose body is one plain event is drawn as its head alone: those words are the event's.
			if source is EventFunction and (source as EventFunction).lane_event() != null:
				_take(row_data, words, str(places.get((source as EventFunction).lane_event(), address)), false)
		elif source is MatchRow and not around.is_empty():
			_take(row_data, words, around, true)
		_walk(viewport, row_data.children, places, around if address.is_empty() else address, words)


## The cells of one drawn row, added to `address`. A match case is one line: its pattern, then what it does.
static func _take(row_data: EventRowData, words: Dictionary, address: String, one_line: bool) -> void:
	var lanes: Dictionary = {"condition": [], "action": []}
	var key: String = ""
	for span: EventSheetSemanticSpan in row_data.spans:
		var about: Dictionary = span.metadata if span.metadata is Dictionary else {}
		var lane: String = str(about.get("lane", ""))
		var kind: String = str(about.get("kind", ""))
		if not lanes.has(lane) or NOT_WORDS.has(kind) or kind.begins_with("add_") or span.text.strip_edges().is_empty() or span.text.begins_with("+ "):
			continue
		var cell: String = "%s#%s#%s#%s" % [lane, str(about.get("ace_index", "")), kind, str(about.get("object_label", ""))]
		var cells: Array = lanes[lane]
		if cell != key or cells.is_empty():
			var object: String = str(about.get("object_label", ""))
			cells.append(span.text if object.is_empty() else "%s: %s" % [object, span.text])
			key = cell
		else:
			cells[cells.size() - 1] += " " + span.text
	# A lone mark (the trigger arrow, the loop sign) says nothing in words.
	var when: Array = (lanes["condition"] as Array).filter(func(text: String) -> bool: return text.length() > 1)
	var done: Array = lanes["action"]
	if when.is_empty() and done.is_empty():
		return
	var entry: Dictionary = words.get_or_add(address, {"when": [], "do": []})
	if one_line:
		(entry["do"] as Array).append("%s -> %s" % ["; ".join(PackedStringArray(when)), "; ".join(PackedStringArray(done))])
		return
	(entry["when"] as Array).append_array(when)
	(entry["do"] as Array).append_array(done)

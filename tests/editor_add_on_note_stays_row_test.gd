# EventSheets - a script's closing paragraph stays a row on the canvas.
#
# A comment as long as a paragraph that ends a file is a comment like any other: the canvas draws it, in a
# game script and in the four editor add-on starters (the Inspector add-on, the context menu item, the
# thumbnail maker and the debugger panel), whose note is what a person making one reads first. Written `#`
# or `##`, over nothing, under a variable or under an event.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "editor_add_on_note_stays_row_test"
const LONG := "A closing paragraph that is long enough to be the description of this script, said once."


static func run() -> bool:
	var undrawn: PackedStringArray = PackedStringArray()
	for template_id: int in [18, 19, 21, 22]:
		var path: String = SUPPORT.own_path("add_on_%d.gd" % template_id)
		EventSheetCompiler.compile(EventSheetStarterTemplates.build_starter(template_id), path, true, true, true)
		if not _long_notes_drawn(EventSheetGDScriptImporter.new().import_external(path)):
			undrawn.append(str(template_id))
	var rows: Array = [["every add-on starter draws its note", undrawn, PackedStringArray()]]
	for marker: String in ["#", "##"]:
		for above: String in ["extends Node", "extends Node\n\nvar speed: int = 1", "extends Node\n\n\nfunc _ready() -> void:\n\tprint(1)"]:
			var source: String = "%s\n\n%s %s\n" % [above, marker, LONG]
			rows.append(["a closing %s paragraph is drawn under %s" % [marker, above.c_escape()],
				_long_notes_drawn(SUPPORT.reopen(source, true, SUPPORT.own_path("closing.gd"))), true])
	return SUPPORT.pins(P, rows)


## True when `sheet` holds a comment as long as a paragraph and the canvas draws each of them once.
static func _long_notes_drawn(sheet: EventSheetResource) -> bool:
	var view: EventSheetViewport = EventSheetViewport.new()
	view.set_ace_registry(EventSheetACERegistry.new())
	view.set_sheet(sheet)
	var notes: Array = sheet.events.filter(func(entry: Variant) -> bool:
		return entry is CommentRow and (entry as CommentRow).text.length() >= 60)
	var drawn: Array = view.get_flat_rows().map(func(entry: Dictionary) -> Variant:
		return (entry.get("row") as EventRowData).source_resource)
	view.free()
	return not notes.is_empty() and notes.all(func(note: Variant) -> bool: return drawn.count(note) == 1)

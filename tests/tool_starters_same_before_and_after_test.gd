# EventSheets - a new editor tool opens as the events it will be once saved.
#
# A tool started from the New editor tool list used to open as one thing and turn into another the
# moment it was saved: a declaration stood apart from its event, a loop was a block of code until the
# file was read back, a chore's two branches were one block and became an event and its Else. Every
# starter is held here to three things: the file it writes reads back and writes the same bytes, no
# row of it is drawn as code, and the rows a person sees before the first save are the rows after it.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const ROWS := preload("res://tests/code_rows_support.gd")
const LINES := preload("res://tools/reading_lines.gd")
const P := "tool_starters_same_before_and_after_test"


static func run() -> bool:
	var ok: bool = true
	var unchanged: PackedStringArray = PackedStringArray()
	var moved: PackedStringArray = PackedStringArray()
	var blocks: PackedStringArray = PackedStringArray()
	var codes: PackedStringArray = PackedStringArray()
	var made: int = 0
	for shape: Dictionary in EventSheetStarterTemplates.EDITOR_TOOL_SHAPES:
		var id: int = int(shape["id"])
		var path: String = SUPPORT.own_path("same_%d.gd" % id)
		var sheet: EventSheetResource = EventSheetStarterTemplates.build_starter(id)
		made += 1
		EventSheetCompiler.compile(sheet, path, true, true, true)
		var first: String = FileAccess.get_file_as_string(path)
		var reread: EventSheetResource = EventSheetGDScriptImporter.new().import_external(path)
		EventSheetCompiler.compile(reread, path, true, true, true)
		if FileAccess.get_file_as_string(path) != first:
			unchanged.append(str(shape["label"]))
		codes.append_array(ROWS.problems_of_source(first, path))
		var before: PackedStringArray = _body_lines(sheet, path)
		var after: PackedStringArray = _body_lines(reread, path)
		for line: String in before:
			if line.contains("Script block"):
				blocks.append("%s: %s" % [shape["label"], line.left(60)])
		# The editor plugin, the command tool and the test sheet are held to the file and to no code
		# rows; the rest are held to reading the same before and after.
		if not EventSheetStarterTemplates.AS_SAVED_STARTERS.has(id):
			continue
		if before != after:
			moved.append(str(shape["label"]))
	ok = SUPPORT.check(P, "every tool starter was built", made, 15) and ok
	ok = SUPPORT.check(P, "each starter's file reads back and writes the same bytes", unchanged, PackedStringArray()) and ok
	ok = SUPPORT.check(P, "no starter row is drawn as code", codes, PackedStringArray()) and ok
	ok = SUPPORT.check(P, "no starter shows a script block before it is saved", blocks, PackedStringArray()) and ok
	ok = SUPPORT.check(P, "the starters that open as their file read the same after saving", moved, PackedStringArray()) and ok
	var chore: EventSheetResource = EventSheetStarterTemplates.build_starter(10)
	var events: int = 0
	var first_note: bool = false
	for entry: Variant in chore.events:
		if entry is EventRow:
			events += 1
		elif entry is CommentRow and events == 0:
			first_note = true
	ok = SUPPORT.check(P, "the one-click chore is two events: the missing scene and its Else", events, 2) and ok
	ok = SUPPORT.check(P, "the chore's note is above its events", first_note, true) and ok
	return ok


## What a person reads of a sheet, one line a cell, without the head bar's own cells (which only an opened
## file has) and without the opening note, which an opened file folds into its head card.
static func _body_lines(sheet: EventSheetResource, path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for reading: Variant in LINES.readings_of_sheet(sheet, path):
		var line: String = "%s | %s" % [str(reading.get("lane")), " ".join(reading.plain)]
		if line.begins_with("- | [b]") or line.begins_with("- | ◆") or line.begins_with("- | ▶ Run") or line.begins_with("- | ↻") \
				or line.begins_with("- | Output") or line.begins_with("- | Enable plugin") \
				or line.ends_with(" events") or line.ends_with(" event") or line.contains(" variable · "):
			continue
		out.append(line)
	return out

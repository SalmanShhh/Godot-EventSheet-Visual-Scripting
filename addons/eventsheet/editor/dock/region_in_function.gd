@tool
extends RefCounted

## A region drawn around events of an opened script: its two lines go inside the function the events
## belong to. Where they cannot, the reader is told at once and no region is made, so a save never holds
## an empty one.


## Why these runs ([first, last] in `container`) cannot be surrounded, or "" when they can be tried.
static func problem(sheet: EventSheetResource, container: Array, runs: Array) -> String:
	for run: Array in runs:
		if _in_function(sheet, container, run) == null:
			return EventSheetL10n.translate("Not grouped: select neighbouring events of one function.")
	return ""


## Puts a fence pair around each run. False, with `container` as it was, when a pair inside a function
## would not be read back from the saved file.
static func surround(sheet: EventSheetResource, container: Array, runs: Array, name: String) -> bool:
	var before: Array = container.duplicate()
	var plain: Array = []
	for run: Array in runs:
		plain.append(bool(_in_function(sheet, container, run)))
	var written_before: String = str(EventSheetCompiler.echo(sheet).get("output", "")) if plain.has(true) else ""
	var inside: int = 0
	# Back to front, so each pair's indices are still true when it lands.
	for index: int in range(runs.size() - 1, -1, -1):
		var opener: CustomBlockRow = EventSheetRegionFacts.make_fence(name)
		var closer: CustomBlockRow = EventSheetRegionFacts.make_fence("", true)
		if plain[index]:
			inside += 1
			opener.set_meta(EventSheetCompiler.BodyRegions.IN_BODY_META, true)
			closer.set_meta(EventSheetCompiler.BodyRegions.IN_BODY_META, true)
		container.insert(int(runs[index][1]) + 1, closer)
		container.insert(int(runs[index][0]), opener)
	if inside == 0 or _reads_back(sheet, written_before, inside):
		return true
	container.assign(before)
	return false


## How many groups made in the editor hold nothing, so the file does not have them.
static func unwritten(sheet: EventSheetResource) -> int:
	var rows: Array = sheet.events
	var count: int = 0
	var carried: Dictionary = EventSheetCompiler.BodyRegions.ride(rows, {}, {})
	for row: Variant in carried:
		if EventSheetRegionFacts.is_opening_fence(row) and (row as CustomBlockRow).has_meta(EventSheetCompiler.BodyRegions.NEW_META):
			var at: int = rows.find(row) + 1
			while at < rows.size() and rows[at] is RawCodeRow:
				at += 1
			if at < rows.size() and EventSheetRegionFacts.is_closing_fence(rows[at]):
				count += 1
	return count


## True when the run goes inside a function, false when it goes around rows of the sheet, and null when
## it can do neither. Only an opened script's own rows are asked: a group's rows carry their own fences.
static func _in_function(sheet: EventSheetResource, container: Array, run: Array) -> Variant:
	if sheet.external_source_path.is_empty() or not is_same(container, sheet.events):
		return false
	var functions: Dictionary = {}
	var others: int = 0
	for index: int in range(int(run[0]), int(run[1]) + 1):
		var row: Variant = container[index]
		if row is EventRow and not (row as EventRow).trigger_id.is_empty():
			functions[EventSheetCompiler.BodyRegions.function_of(row)] = true
		elif row is EventRow or row is EventGroup:
			return null
		elif not (row is CommentRow or EventSheetRegionFacts.is_fence(row)):
			others += 1
	if functions.is_empty():
		return false
	return true if functions.size() == 1 and others == 0 else null


## Writes the sheet as its file would be and opens that again: the new regions have to come back inside
## functions, the file has to save the same, and nothing that was there may have moved.
static func _reads_back(sheet: EventSheetResource, written_before: String, inside: int) -> bool:
	var written: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	if not _only_region_lines_added(written_before, written):
		return false
	var again: EventSheetResource = _opened(sheet, written)
	return _body_regions(again) >= _body_regions(_opened(sheet, written_before)) + inside \
		and str(EventSheetCompiler.echo(again).get("output", "")) == written


static func _opened(sheet: EventSheetResource, source: String) -> EventSheetResource:
	var opened: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(source, true)
	opened.external_source_path = sheet.external_source_path
	return opened


static func _body_regions(sheet: EventSheetResource) -> int:
	var found: int = 0
	for row: Variant in sheet.events:
		if EventSheetRegionFacts.is_opening_fence(row) and (row as CustomBlockRow).has_meta(EventSheetCompiler.BodyRegions.IN_BODY_META):
			found += 1
	return found


static func _only_region_lines_added(before: String, after: String) -> bool:
	var old_lines: PackedStringArray = before.split("\n")
	var at: int = 0
	for line: String in after.split("\n"):
		if at < old_lines.size() and line == old_lines[at]:
			at += 1
		elif not (line.strip_edges().begins_with("#region") or line.strip_edges() == "#endregion"):
			return false
	return at == old_lines.size()

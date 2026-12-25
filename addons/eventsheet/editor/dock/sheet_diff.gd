@tool
class_name EventSheetSheetDiff
extends RefCounted
# "What changed since the last save?" - in EVENT language, not text lines.
#
# Compiles the CURRENT sheet to a temporary path (never the real file - compile writes its output, and
# a diff must not save behind the user's back), diffs that against the SAVED .gd on disk, and maps
# the changed lines back to sheet rows through the line↔row mapper - so the answer is "these events
# change when you save", each clickable to jump to its row, with any disk-only lines listed as what
# a save would remove. The diff core is static + pure (testable headless); the dialog is the shell.
#
# The line diff is a real comparison (Myers, over what is left after the equal ends are trimmed), so
# three changed lines read as three, however far apart they are. When the file was changed outside the
# editor the window lines the two sides up as "yours" and "on disk".

var _dock: Control = null
var _dialog: AcceptDialog = null
var _list: ItemList = null
var _summary_label: Label = null
## The foot: what the picked line is, and the line itself as the file will hold it.
var _strip: EventSheetPopupUI.HelpStrip = null
var _entries: Array = []
## The window shows a file changed outside, line against line, rather than what a save would change.
var _outside: bool = false
var _card_title: Label = null

## Past this many differing lines the middle is reported as one block: the comparison's memory grows
## with the square of the number of differences.
const MAX_DIFFERENCES := 3000


func init(dock: Control) -> void:
	_dock = dock


## The changed region between two line arrays after common prefix/suffix trimming:
## {old_start, old_end, new_start, new_end} - 1-based inclusive; {} when identical.
## A pure insertion/removal yields an empty side (end < start).
static func changed_region(old_lines: PackedStringArray, new_lines: PackedStringArray) -> Dictionary:
	var prefix: int = 0
	var max_prefix: int = mini(old_lines.size(), new_lines.size())
	while prefix < max_prefix and old_lines[prefix] == new_lines[prefix]:
		prefix += 1
	if prefix == old_lines.size() and prefix == new_lines.size():
		return {}
	var suffix: int = 0
	while suffix < mini(old_lines.size(), new_lines.size()) - prefix \
			and old_lines[old_lines.size() - 1 - suffix] == new_lines[new_lines.size() - 1 - suffix]:
		suffix += 1
	return {
		"old_start": prefix + 1,
		"old_end": old_lines.size() - suffix,
		"new_start": prefix + 1,
		"new_end": new_lines.size() - suffix,
	}


## Where two line arrays differ, as blocks in file order: {old_start, old_count, new_start, new_count},
## 0-based. A block with one side empty is lines only the other side has.
static func line_hunks(old_lines: PackedStringArray, new_lines: PackedStringArray) -> Array[Dictionary]:
	var hunks: Array[Dictionary] = []
	var region: Dictionary = changed_region(old_lines, new_lines)
	if region.is_empty():
		return hunks
	var first: int = int(region["old_start"]) - 1
	var old_size: int = int(region["old_end"]) - first
	var new_size: int = int(region["new_end"]) - first
	var whole: Dictionary = {"old_start": first, "old_count": old_size, "new_start": first, "new_count": new_size}
	if old_size == 0 or new_size == 0:
		hunks.append(whole)
		return hunks
	# Myers: the furthest point reached on each diagonal, kept per step so the path can be walked back.
	var limit: int = mini(old_size + new_size, MAX_DIFFERENCES)
	var reached: PackedInt32Array = PackedInt32Array()
	reached.resize(2 * limit + 3)
	var offset: int = limit + 1
	var steps: Array[PackedInt32Array] = []
	var found: bool = false
	for differences: int in range(limit + 1):
		steps.append(reached.slice(offset - differences - 1, offset + differences + 2))
		for diagonal: int in range(-differences, differences + 1, 2):
			var down: bool = diagonal == -differences or (diagonal != differences and reached[offset + diagonal - 1] < reached[offset + diagonal + 1])
			var old_at: int = reached[offset + diagonal + 1] if down else reached[offset + diagonal - 1] + 1
			var new_at: int = old_at - diagonal
			while old_at < old_size and new_at < new_size and old_lines[first + old_at] == new_lines[first + new_at]:
				old_at += 1
				new_at += 1
			reached[offset + diagonal] = old_at
			if old_at >= old_size and new_at >= new_size:
				found = true
				break
		if found:
			break
	if not found:
		hunks.append(whole)
		return hunks
	var matched: Array[Vector2i] = []
	var old_end: int = old_size
	var new_end: int = new_size
	for differences: int in range(steps.size() - 1, -1, -1):
		var kept: PackedInt32Array = steps[differences]
		var diagonal: int = old_end - new_end
		var centre: int = differences + 1
		var down: bool = diagonal == -differences or (diagonal != differences and kept[centre + diagonal - 1] < kept[centre + diagonal + 1])
		var before_diagonal: int = diagonal + 1 if down else diagonal - 1
		var before_old: int = 0 if differences == 0 else kept[centre + before_diagonal]
		var before_new: int = 0 if differences == 0 else before_old - before_diagonal
		var run_old: int = 0 if differences == 0 else (before_old if down else before_old + 1)
		while old_end > run_old and new_end > run_old - diagonal:
			old_end -= 1
			new_end -= 1
			matched.append(Vector2i(old_end, new_end))
		old_end = before_old
		new_end = before_new
	matched.reverse()
	matched.append(Vector2i(old_size, new_size))
	var old_from: int = 0
	var new_from: int = 0
	for pair: Vector2i in matched:
		if pair.x > old_from or pair.y > new_from:
			hunks.append({"old_start": first + old_from, "old_count": pair.x - old_from,
				"new_start": first + new_from, "new_count": pair.y - new_from})
		old_from = pair.x + 1
		new_from = pair.y + 1
	return hunks


## The lines of two sides that differ, paired block by block: [{yours, disk, line, disk_line}], line
## numbers 1-based and 0 for a side that has no such line. Empty lines alone are not a difference to read.
static func changed_lines(disk_lines: PackedStringArray, your_lines: PackedStringArray) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for hunk: Dictionary in line_hunks(disk_lines, your_lines):
		var old_count: int = int(hunk["old_count"])
		var new_count: int = int(hunk["new_count"])
		for at: int in range(maxi(old_count, new_count)):
			var disk: String = disk_lines[int(hunk["old_start"]) + at] if at < old_count else ""
			var yours: String = your_lines[int(hunk["new_start"]) + at] if at < new_count else ""
			if disk.strip_edges().is_empty() and yours.strip_edges().is_empty():
				continue
			var change: Dictionary = {"yours": yours.strip_edges(), "disk": disk.strip_edges(),
				"line": int(hunk["new_start"]) + at + 1 if at < new_count else 0,
				"disk_line": int(hunk["old_start"]) + at + 1 if at < old_count else 0}
			# The same words on both sides: the difference is in the spaces around them, which decide
			# what a line belongs to, so it is said.
			if at < old_count and at < new_count and change["yours"] == change["disk"]:
				change["indent"] = [_indent_words(yours), _indent_words(disk)]
			found.append(change)
	return found


## The indentation in front of a line, in words.
static func _indent_words(line: String) -> String:
	var lead: String = line.left(line.length() - line.lstrip(" \t").length())
	if lead.is_empty():
		return EventSheetL10n.translate("none")
	var parts: PackedStringArray = PackedStringArray()
	if lead.count("\t") > 0:
		parts.append(EventSheetL10n.translate("%d tab(s)") % lead.count("\t"))
	if lead.count(" ") > 0:
		parts.append(EventSheetL10n.translate("%d space(s)") % lead.count(" "))
	return ", ".join(parts)


## The event-language summary: which rows the changed region touches (deduped, in order, each with a
## label from its first emitted line) plus the disk-only lines a save would remove. Static + pure over
## the compile artifacts. {identical: true} when a save would be byte-identical.
static func summarize(output: String, source_map: Array, disk_text: String) -> Dictionary:
	var new_lines: PackedStringArray = output.replace("\r\n", "\n").split("\n")
	var old_lines: PackedStringArray = disk_text.replace("\r\n", "\n").split("\n")
	var hunks: Array[Dictionary] = line_hunks(old_lines, new_lines)
	if hunks.is_empty():
		return {"identical": true, "rows": [], "removed_lines": PackedStringArray()}
	var rows: Array = []
	var seen_uids: Dictionary = {}
	var touched: PackedInt32Array = PackedInt32Array()
	var gone: PackedInt32Array = PackedInt32Array()
	for hunk: Dictionary in hunks:
		for at: int in range(int(hunk["new_count"])):
			touched.append(int(hunk["new_start"]) + at + 1)
		for at: int in range(int(hunk["old_count"])):
			gone.append(int(hunk["old_start"]) + at)
	for line: int in touched:
		var entries: Array = EventSheetLineRowMapper.entries_for_line(source_map, line)
		if entries.is_empty():
			continue
		var entry: Dictionary = entries[0]
		var uid: String = str(entry.get("uid", ""))
		if seen_uids.has(uid):
			continue
		seen_uids[uid] = true
		var start_line: int = int(entry.get("start", line))
		var label: String = new_lines[start_line - 1].strip_edges() if start_line - 1 < new_lines.size() else ""
		rows.append({
			"uid": uid,
			"kind": str(entry.get("kind", "")),
			"label": label,
			"resource": instance_from_id(int(uid)) as Resource,
		})
	var removed: PackedStringArray = PackedStringArray()
	for line: int in gone:
		var text: String = old_lines[line].strip_edges()
		if not text.is_empty() and not output.contains(old_lines[line]):
			removed.append(text)
	return {"identical": false, "rows": rows, "removed_lines": removed}


## The saved file this sheet's compile targets - the diff's "old" side. "" when never saved.
static func saved_path_for(sheet: EventSheetResource) -> String:
	if sheet == null:
		return ""
	if not sheet.external_source_path.is_empty():
		return sheet.external_source_path
	if sheet.resource_path.is_empty():
		return ""
	return EventSheetCompiler._resolve_output_path(sheet, "")


## Sheet ▸ What Changed…: compute + show. The current sheet compiles to a TEMPORARY path (a diff must
## never write the real file); the real file is only read. `host` is the window it opens over - the
## file-changed question opens it over itself, so the answer can be read before the choice is made.
func open(host: Node = null) -> void:
	var sheet: EventSheetResource = _dock._current_sheet
	var saved_path: String = saved_path_for(sheet)
	if saved_path.is_empty() or not FileAccess.file_exists(saved_path):
		_dock._set_status(EventSheetL10n.translate("What Changed: this sheet has no saved file yet - everything is new."))
		return
	var result: Dictionary = EventSheetCompiler.compile(sheet, "user://eventforge_diff_preview.gd")
	var summary: Dictionary = summarize(
		str(result.get("output", "")),
		result.get("source_map", []),
		FileAccess.get_file_as_string(saved_path))
	if bool(summary.get("identical", false)):
		_dock._set_status(EventSheetL10n.translate("What Changed: nothing - saving would be byte-identical to %s.") % saved_path.get_file())
		return
	_ensure_dialog(host if host != null else _dock)
	_outside = _dock._external_watcher.differs(_dock._active_tab_index)
	if _outside:
		_show_outside(str(result.get("output", "")), result.get("source_map", []), saved_path)
		return
	_card_title.text = EventSheetL10n.translate("Changes on save")
	_dialog.title = EventSheetL10n.translate("What changed since you saved %s") % saved_path.get_file()
	_entries = summary.get("rows", [])
	var removed: PackedStringArray = summary.get("removed_lines", PackedStringArray())
	_list.clear()
	for entry: Dictionary in _entries:
		_list.add_item("± %s" % str(entry.get("label", "")))
	for removed_line: String in removed:
		_list.add_item("− %s" % removed_line)
	_summary_label.text = summary_text(_entries.size(), removed.size())
	_show()


## A file changed outside: every differing line once, with what each side holds.
func _show_outside(output: String, source_map: Array, saved_path: String) -> void:
	_dialog.title = EventSheetL10n.translate("%s changed outside the editor: yours and on disk") % saved_path.get_file()
	_card_title.text = EventSheetL10n.translate("Lines that differ")
	_entries = []
	_list.clear()
	var disk_lines: PackedStringArray = FileAccess.get_file_as_string(saved_path).replace("\r\n", "\n").split("\n")
	for change: Dictionary in changed_lines(disk_lines, output.replace("\r\n", "\n").split("\n")):
		var at: int = int(change["line"])
		var rows: Array = EventSheetLineRowMapper.entries_for_line(source_map, at) if at > 0 else []
		change["resource"] = instance_from_id(int((rows[0] as Dictionary).get("uid", ""))) as Resource if not rows.is_empty() else null
		_entries.append(change)
		_list.add_item(change_text(change))
	_summary_label.text = EventSheetL10n.translate("%d line(s) differ between yours and the file on disk.") % _entries.size()
	_show()


## One differing line, both sides named.
static func change_text(change: Dictionary) -> String:
	if change.has("indent"):
		var indent: Array = change["indent"]
		if indent[0] == indent[1]:
			return EventSheetL10n.translate("Line %d differs only in the spaces at its end: %s") % [int(change["line"]), str(change["yours"])]
		return EventSheetL10n.translate("Line %d is indented differently, yours: %s | on disk: %s | the line: %s") % [int(change["line"]), indent[0], indent[1], str(change["yours"])]
	if int(change.get("disk_line", 0)) == 0:
		return EventSheetL10n.translate("Line %d, only in yours: %s") % [int(change["line"]), str(change["yours"])]
	if int(change.get("line", 0)) == 0:
		return EventSheetL10n.translate("Line %d, only on disk: %s") % [int(change["disk_line"]), str(change["disk"])]
	return EventSheetL10n.translate("Line %d, yours: %s | on disk: %s") % [int(change["line"]), str(change["yours"]), str(change["disk"])]


func _show() -> void:
	if _list.item_count > 0:
		_list.select(0)
		_describe(0)
	if _dialog.is_inside_tree():
		EventSheetWindowPlacement.popup_centered(_dialog, Vector2i(int(EventSheetPalette.scaled_f(560.0)), int(EventSheetPalette.scaled_f(400.0))))


## The sentence above the list: how many rows a save changes, and how many saved lines it removes.
static func summary_text(rows: int, removed: int) -> String:
	if removed == 0:
		return EventSheetL10n.translate("%d row(s) change on save.") % rows
	return EventSheetL10n.translate("%d row(s) change on save · %d line(s) removed.") % [rows, removed]


## Says what the line at `index` is at the foot: a row a save rewrites, or a saved line it removes.
func _describe(index: int) -> void:
	if _outside:
		var text: String = _list.get_item_text(index)
		_strip.show_note(EventSheetL10n.translate("This line"), text)
		_strip.set_reading("", str(_entries[index].get("yours", "")))
		_dialog.get_ok_button().disabled = _entries[index].get("resource") == null
		return
	var is_row: bool = index < _entries.size()
	_strip.show_note(EventSheetL10n.translate("This row") if is_row else EventSheetL10n.translate("This line"),
		EventSheetL10n.translate("Changed: this event writes different lines from the saved file.") if is_row
		else EventSheetL10n.translate("Removed: the saved file has this line, and saving takes it out."))
	_strip.set_reading("", _list.get_item_text(index).substr(2) if index < _list.item_count else "")
	_dialog.get_ok_button().disabled = not is_row


## Go to Row: shows the picked row on the sheet and closes. A removed line has no row to go to.
func _go_to_row() -> void:
	var picked: PackedInt32Array = _list.get_selected_items()
	if picked.is_empty() or picked[0] >= _entries.size():
		return
	var view: EventSheetViewport = _dock._active_view()
	if view != null and (_entries[picked[0]] as Dictionary).get("resource") is Resource:
		view.reveal_resource((_entries[picked[0]] as Dictionary).get("resource"))
	_dialog.hide()


# ── Compare With… - the same row-language diff against ANY other side ─────────────────────────
#
# open() answers exactly one question: this sheet against its own last save. The core underneath it
# was never that narrow - summarize() takes the compared side as a plain string - so the target is
# the only thing that has to move. compare_sides() runs summarize BOTH ways over two compiled sides,
# which is what turns a one-way report into a two-column comparison: rows that differ HERE, and rows
# that exist THERE and are missing or different here (each carrying its live resource, so a row can
# be brought over as ordinary rows). Everything below is static + pure over its arguments except
# load_side(), which reads one file and compiles to a TEMPORARY path - a comparison never writes
# either real file.

## Where a compared side compiles to. Never a real path: comparing must not save behind anyone's back.
const COMPARE_TEMP_PATH := "user://eventforge_compare_side.gd"
## Where the CURRENT sheet compiles to while comparing. Same rule, separate file so one side's
## output can never overwrite the other's mid-compare.
const COMPARE_HERE_PATH := "user://eventforge_compare_here.gd"


## Loads one comparison side from disk and compiles it, so both sides of a comparison are
## {output, source_map} in the same shape open() already uses. A `.gd` opens through the lossless
## lifter (the same path Open… uses), anything else loads as an EventSheetResource. The loaded
## sheet is returned as well and MUST be kept alive by the caller: the row entries reference its
## resources by instance id, and a freed sheet turns every entry into a dead link.
## Returns {sheet, output, source_map} or {error: String}.
static func load_side(path: String) -> Dictionary:
	if path.strip_edges().is_empty() or not FileAccess.file_exists(path):
		return {"error": "There is no file at %s." % path}
	var sheet: EventSheetResource = null
	if path.get_extension() == "gd":
		sheet = EventSheetGDScriptImporter.new().import_external_source(FileAccess.get_file_as_string(path))
		if sheet != null:
			# The lifted sheet must know it CAME FROM that file, or it recompiles down the authored
			# path and grows a second generated banner - which would then read as a difference the
			# user never made. With the source path set, an untouched file recompiles to its own
			# bytes, which is the whole basis of comparing compiled sides.
			sheet.external_source_path = path
	else:
		sheet = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as EventSheetResource
	if sheet == null:
		return {"error": "%s could not be read as an event sheet." % path.get_file()}
	var compiled: Dictionary = EventSheetCompiler.compile(sheet, COMPARE_TEMP_PATH)
	return {
		"sheet": sheet,
		"output": str(compiled.get("output", "")),
		"source_map": compiled.get("source_map", []),
	}


## The two-sided comparison: summarize() run in both directions over two compiled sides.
## `here_*` is the open sheet, `there_*` the compared one. Returns
## {identical, here_rows, there_rows} where each row list is summarize()'s own
## [{uid, kind, label, resource}] - here_rows are rows of the OPEN sheet that differ, there_rows
## are rows of the COMPARED sheet that are missing or different here (the "Bring This Row Over"
## candidates). Pure: the caller owns both sides.
static func compare_sides(here_output: String, here_map: Array, there_output: String, there_map: Array) -> Dictionary:
	var here_side: Dictionary = strip_generated_banner(here_output, here_map)
	var there_side: Dictionary = strip_generated_banner(there_output, there_map)
	here_output = str(here_side.get("output"))
	here_map = here_side.get("source_map", [])
	there_output = str(there_side.get("output"))
	there_map = there_side.get("source_map", [])
	var here: Dictionary = summarize(here_output, here_map, there_output)
	var there: Dictionary = summarize(there_output, there_map, here_output)
	return {
		"identical": bool(here.get("identical", false)) and bool(there.get("identical", false)),
		"here_rows": here.get("rows", []),
		"there_rows": there.get("rows", []),
	}


## The comparison targets offered for `sheet`: its own last save, every backup in the shipped ring
## for `sheet_path`, then every other project sheet. [{label, path, kind}] in that order, so the
## most-asked question ("what did I change since I saved?") is the first entry. Browse… is added by
## the dialog, since it is a file picker rather than a known path.
static func compare_targets(sheet: EventSheetResource, sheet_path: String) -> Array:
	var targets: Array = []
	var saved: String = saved_path_for(sheet)
	if not saved.is_empty() and FileAccess.file_exists(saved):
		targets.append({"label": EventSheetL10n.translate("Last save - %s") % saved.get_file(), "path": saved, "kind": "save"})
	if not sheet_path.strip_edges().is_empty():
		for backup_path: String in EventSheetBackups.list_backups(sheet_path):
			var stamp: String = Time.get_datetime_string_from_unix_time(
				int(FileAccess.get_modified_time(backup_path))).replace("T", " ")
			targets.append({"label": EventSheetL10n.translate("Backup - %s") % stamp, "path": backup_path, "kind": "backup"})
	# Both formats: load_side reads a `.gd` as readily as a `.tres`, so a project of `.gd` sheets
	# (the default kind) has other sheets to compare against too.
	for other_path: String in EventSheetProjectFind.list_all_project_sheets():
		if other_path == sheet_path or other_path == saved:
			continue
		targets.append({"label": "Sheet - %s" % other_path.get_file(), "path": other_path, "kind": "sheet"})
	return targets


## The first line of the header every authored compile writes. A sheet opened FROM a .gd carries
## that header as ordinary comment ROWS instead, so two sides of the same file can disagree about
## whether the banner is content - and the banner names a version and a source path, which differ
## between any two files anyway. Neither is a difference the author made, so a comparison drops it.
const GENERATED_BANNER_PREFIX := "# AUTO-GENERATED by EventForge"


## `output` with a leading generated banner removed and `source_map` shifted to match, as
## {output, source_map}. Entries that emitted only banner lines drop out; one that straddles the
## cut keeps its remaining lines. A file that does not start with the banner is returned untouched.
## Pure, so the normalisation is pinned by a test rather than inferred from a screenshot.
static func strip_generated_banner(output: String, source_map: Array) -> Dictionary:
	var lines: PackedStringArray = output.split("\n")
	if lines.is_empty() or not lines[0].begins_with(GENERATED_BANNER_PREFIX):
		return {"output": output, "source_map": source_map}
	var cut: int = 0
	while cut < lines.size() and (lines[cut].begins_with("#") or lines[cut].strip_edges().is_empty()):
		cut += 1
	var shifted: Array = []
	for entry: Variant in source_map:
		if not (entry is Dictionary):
			continue
		var moved: Dictionary = (entry as Dictionary).duplicate()
		moved["start"] = maxi(int(moved.get("start", 0)) - cut, 1)
		moved["end"] = int(moved.get("end", 0)) - cut
		if int(moved["end"]) >= 1:
			shifted.append(moved)
	return {"output": "\n".join(lines.slice(cut)), "source_map": shifted}


## The row a "Bring This Row Over" writes: the TOP-LEVEL row of `sheet` that owns `resource`
## (an event that emitted the changed lines is normally itself top-level, but one nested in a
## group must arrive as its own row rather than as a fragment). Returns `resource` itself when it
## is already top level, or null when it belongs to no row of this sheet. Pure.
static func top_level_owner(sheet: EventSheetResource, resource: Resource) -> Resource:
	if sheet == null or resource == null:
		return null
	for row: Variant in sheet.events:
		if row is Resource and _row_contains(row as Resource, resource):
			return row as Resource
	return null


static func _row_contains(row: Resource, candidate: Resource) -> bool:
	if row == candidate:
		return true
	if row is EventRow:
		var event: EventRow = row as EventRow
		for child: Variant in event.sub_events:
			if child is Resource and _row_contains(child as Resource, candidate):
				return true
		for action: Variant in event.actions:
			if action is Resource and (action as Resource) == candidate:
				return true
		# Conditions and the trigger belong to the row every bit as much as its actions do. Leaving
		# them out made a difference that lives in a condition report as "not a row that can be
		# copied over", which is a false statement about an ordinary event.
		for condition: Variant in event.conditions:
			if condition is Resource and (condition as Resource) == candidate:
				return true
		for filter: Variant in event.pick_filters:
			if filter is Resource and (filter as Resource) == candidate:
				return true
		if event.trigger != null and event.trigger == candidate:
			return true
	elif row is EventGroup:
		var group: EventGroup = row as EventGroup
		for child: Variant in (group.events if not group.events.is_empty() else group.rows):
			if child is Resource and _row_contains(child as Resource, candidate):
				return true
	return false


## Built under `host`, and built again when it is asked for over a different window - a window that
## opens over the file-changed question goes when that question does.
func _ensure_dialog(host: Node) -> void:
	if is_instance_valid(_dialog) and _dialog.get_parent() == host:
		return
	if is_instance_valid(_dialog):
		_dialog.queue_free()
	var parts: Dictionary = EventSheetPopupUI.panel_window("", Vector2i.ZERO, host,
		EventSheetL10n.translate("Go to Row"), _go_to_row, true)
	_dialog = parts["window"]
	_dialog.cancel_button_text = EventSheetL10n.translate("Close")
	var content: VBoxContainer = parts["box"]
	_summary_label = EventSheetPopupUI.hint_label("")
	content.add_child(_summary_label)
	_list = EventSheetPopupUI.sized_list(200.0)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(_describe)
	_list.item_activated.connect(func(_index: int) -> void: _go_to_row())
	var card: Control = EventSheetPopupUI.titled_card(EventSheetL10n.translate("Changes on save"), _list)
	_card_title = card.find_children("*", "Label", true, false)[0] as Label
	content.add_child(card)
	_strip = EventSheetPopupUI.help_strip()
	content.add_child(_strip)

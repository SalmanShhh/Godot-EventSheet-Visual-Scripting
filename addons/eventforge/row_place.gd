@tool
class_name EventForgeRowPlace
extends RefCounted

## Where a row made in the editor goes in a sheet that is its own .gd, so the saved file reads as a person
## would have written it and nothing that was already there moves.

## Set on the comments that close an opened file, under its last function.
const CLOSES_FILE_META := "__closes_file"

const NodeVariables := preload("res://addons/eventforge/compiler/node_variables.gd")
const CODE_SCAN_PATH := "res://addons/eventforge/code_scan.gd"


## The line a new member variable goes on, among a file's lines: {line, blank_above, blank_below}.
## An exported one goes after the last exported one outside a group or category, or in its own group after
## that group's last one; a plain one after the last plain one. With neither, the style guide's order: after
## signals, enums, constants and static variables, before the first variable, `@onready` or function.
static func slot(lines: PackedStringArray, exported: bool, group: String = "") -> Dictionary:
	var head_end: int = 0
	var free_export_end: int = -1
	var any_export_end: int = -1
	var group_export_end: int = -1
	var plain_end: int = -1
	var group_open: String = ""
	var members_seen: bool = false
	var annotated: bool = false
	var node_block: int = -1
	var index: int = 0
	while index < lines.size():
		var line: String = lines[index]
		# The typed node variables the plugin keeps under the class head are not where the file's own go.
		if line == NodeVariables.MARKER:
			node_block = index
			index += 1
			while index < lines.size() and lines[index].begins_with("@onready "):
				index += 1
			continue
		if line.begins_with("func ") or line.begins_with("static func ") or line.begins_with("class ") \
				or line.begins_with("@onready") or line.begins_with("@rpc"):
			break
		var end: int = load(CODE_SCAN_PATH).statement_end(lines, index)
		if line.begins_with("@export_group(") or line.begins_with("@export_category("):
			group_open = line.get_slice("\"", 1)
			members_seen = true
		elif line.begins_with("@export_subgroup("):
			members_seen = true
		elif line.begins_with("@export") and not _declares(line):
			annotated = true
		elif line.begins_with("@export") or (annotated and line.begins_with("var ")):
			annotated = false
			members_seen = true
			any_export_end = end
			if group_open.is_empty():
				free_export_end = end
			if group_open == group:
				group_export_end = end
		elif line.begins_with("var "):
			members_seen = true
			plain_end = end
		elif not members_seen and (line.begins_with("class_name ") or line.begins_with("extends ") \
				or line.begins_with("signal ") or line.begins_with("enum ") or line.begins_with("const ") \
				or line.begins_with("static var ") or line.begins_with("@tool") or line.begins_with("@icon")):
			# A `##` block stuck under `extends` is the class's own description.
			if line.begins_with("extends "):
				while end < lines.size() and lines[end].begins_with("##"):
					end += 1
			head_end = end
		index = end
	var at: int = head_end
	if exported:
		if not group.is_empty() and group_export_end >= 0:
			at = group_export_end
		elif not group.is_empty() and any_export_end >= 0:
			at = any_export_end
		elif free_export_end >= 0:
			at = free_export_end
	elif plain_end >= 0:
		at = plain_end
	elif any_export_end >= 0:
		at = any_export_end
	# A first exported variable goes above the typed node variables, never under an `@onready` line.
	if exported and any_export_end < 0 and node_block >= 0 and at >= node_block:
		at = node_block
		while at > 0 and lines[at - 1].is_empty():
			at -= 1
	var above: String = lines[at - 1] if at > 0 else ""
	var below: String = lines[at] if at < lines.size() else ""
	return {
		"line": at,
		"blank_above": not above.strip_edges().is_empty() and not _is_variable_end(above),
		"blank_below": not below.strip_edges().is_empty() and not below.begins_with("@export") and not below.begins_with("var "),
	}


## Puts a new member variable into an opened file's rows where slot() says. A sheet built from rows orders
## its own variables, so there it is added at the end.
static func add(sheet: EventSheetResource, declared: LocalVariable) -> void:
	if sheet.external_source_path.is_empty():
		sheet.events.append(declared)
		return
	var lines: PackedStringArray = PackedStringArray()
	var starts: PackedInt32Array = PackedInt32Array()
	for entry: Variant in sheet.events:
		var written: PackedStringArray = _row_lines(entry)
		if (written.is_empty() and not (entry is CommentRow)) \
				or (entry is CommentRow and (entry as CommentRow).has_meta(CLOSES_FILE_META)):
			break
		starts.append(lines.size())
		lines.append_array(written)
	var rows_read: int = starts.size()
	starts.append(lines.size())
	if rows_read < sheet.events.size():
		lines.append("func _rows_below() -> void:")
	var place: Dictionary = slot(lines, declared.exported, str(declared.attributes.get("group", "")))
	# The typed node variables are written under the class head after this: they go below a first export.
	if declared.exported and not Array(lines).any(func(line: String) -> bool: return line.begins_with("@export")):
		sheet.set_meta(NodeVariables.BELOW_EXPORTS_META, true)
	var at: int = int(place["line"])
	var row: int = 0
	while row < rows_read and starts[row + 1] <= at:
		row += 1
	# Part way through a block of code: the block becomes two, which write the same lines.
	if row < rows_read and starts[row] < at:
		var block: RawCodeRow = sheet.events[row] as RawCodeRow
		if block != null:
			var block_lines: PackedStringArray = block.code.split("\n")
			var rest: RawCodeRow = block.duplicate() as RawCodeRow
			rest.code = "\n".join(block_lines.slice(at - starts[row]))
			block.code = "\n".join(block_lines.slice(0, at - starts[row]))
			sheet.events.insert(row + 1, rest)
		row += 1
	var made: Array[Resource] = []
	if place["blank_above"]:
		made.append(_blank())
	made.append(declared)
	if place["blank_below"]:
		made.append(_blank())
	for offset: int in made.size():
		sheet.events.insert(row + offset, made[offset])


## Adds a row at the end of the sheet, above the comments that close the opened file.
static func append(sheet: EventSheetResource, row: Resource) -> void:
	var at: int = sheet.events.size()
	while at > 0 and sheet.events[at - 1] is CommentRow and (sheet.events[at - 1] as CommentRow).has_meta(CLOSES_FILE_META):
		at -= 1
	sheet.events.insert(at, row)


## The rows a delete takes: those asked for, plus the comments that were a deleted event's own. A comment
## right above an event goes with it unless the row left under it is an event of the same handler, so a
## comment is never carried into another function.
static func with_own_comments(rows: Array, doomed: Array[Resource]) -> Array[Resource]:
	var widened: Array[Resource] = doomed.duplicate()
	for index: int in rows.size():
		var event: EventRow = rows[index] as EventRow
		if event == null or not doomed.has(event):
			continue
		var next: int = index + 1
		while next < rows.size() and (rows[next] is CommentRow or doomed.has(rows[next])):
			next += 1
		var heir: EventRow = rows[next] as EventRow if next < rows.size() else null
		if heir != null and EventSheetTriggerResolver.get_trigger_key(heir) == EventSheetTriggerResolver.get_trigger_key(event):
			continue
		var above: int = index - 1
		while above >= 0 and rows[above] is CommentRow and not (rows[above] as CommentRow).written_in_place:
			widened.append(rows[above])
			above -= 1
	return widened


static func _blank() -> RawCodeRow:
	var row: RawCodeRow = RawCodeRow.new()
	row.code = ""
	return row


## The lines a row above the file's functions writes; none for a row that is or starts a function.
static func _row_lines(entry: Variant) -> PackedStringArray:
	if entry is LocalVariable:
		return EventSheetCompiler._emit_tree_variable_line(entry as LocalVariable).split("\n")
	if entry is RawCodeRow:
		return (entry as RawCodeRow).code.split("\n")
	if entry is SignalRow:
		var signal_lines: PackedStringArray = EventSheetCompiler._emit_signal_annotations(entry as SignalRow)
		signal_lines.append_array(EventSheetCompiler._emit_signal_line(entry as SignalRow).split("\n"))
		return signal_lines
	if entry is EnumRow:
		return EventSheetCompiler._emit_enum_lines(entry as EnumRow)
	if entry is CollectionDeclRow:
		return (entry as CollectionDeclRow).emit_lines()
	if entry is CommentRow and (entry as CommentRow).written_in_place:
		var comment: CommentRow = entry as CommentRow
		var lines: PackedStringArray = PackedStringArray()
		for _above: int in comment.blank_lines_before:
			lines.append("")
		lines.append_array(EventSheetCompiler._comment_written_lines(comment))
		for _below: int in comment.blank_lines_after:
			lines.append("")
		return lines
	if entry is CustomBlockRow:
		# An Inspector heading is a block of its own, and it decides where a variable may go.
		var written: PackedStringArray = EventSheetCompiler._custom_block_lines(entry as CustomBlockRow, {"warnings": [], "errors": []})
		return written if not written.is_empty() else PackedStringArray(["# block"])
	return PackedStringArray()


static func _declares(line: String) -> bool:
	return line.contains(" var ") or line.contains("\tvar ")


static func _is_variable_end(line: String) -> bool:
	return line.begins_with("var ") or line.begins_with("@export") or line.begins_with("\t") or line.begins_with("]") \
		or line.begins_with("}")

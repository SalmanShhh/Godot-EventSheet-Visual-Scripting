@tool
class_name EventSheetClipboard
extends RefCounted
# The CLIPBOARD / COPY-PASTE cluster. This helper owns:
#   • Copy - the selected conditions and actions (dock/cell_clipboard.gd) or the selected row(s), both
#     written to the system clipboard as a portable text snippet,
#   • Paste - what the clipboard holds: a snippet, or raw GDScript copied from anywhere (auto-converted
#     to events/rows through the .gd-import pipeline),
#   • the two shareable/GDScript paste paths (`_paste_snippet_text`, `_paste_gdscript_text`) and the
#     "Add GDScript action" context action.
#
# Extracted from event_sheet_dock.gd to keep that file maintainable.
#
# WHAT STAYS ON THE DOCK (reached here through `_dock`):
#   • the mutation funnel (`_perform_undoable_sheet_edit` / `_mark_dirty` / `_refresh_after_edit` /
#     `_set_status`), plus `_current_sheet` / `_active_view` / `_context_row`,
#   • `_ensure_sheet_for_editing` / `_ensure_selected_event` - the pre-edit guards that sit INTERLEAVED
#     right after the copy/paste block on the dock (they stay put),
#   • `_insert_row_below_selection` (a dock delegate into ace_apply), `_assign_fresh_event_uids`,
#     `_resource_contains_descendant`, `_get_selected_rows_from_context`.
# Globals (EventSheetSnippet, EventSheetGDScriptImporter, DisplayServer) are unchanged.
#
# The dock keeps thin one-line delegates (original names + signatures + returns) for every method
# reached from outside this helper - menu_bar (`_dock._on_copy_requested` / `_dock._on_paste_requested`),
# author_actions (`_dock._top_level_selected_resources` / `_dock._paste_snippet_text`),
# event_sheet_editor_test + snippet_share_test (copy/paste), gdscript_paste_test
# (`editor._paste_gdscript_text`) and inflow_gdscript_test (`editor._add_gdscript_action_to_context_row`)
# - so those callers resolve unchanged. `_looks_like_gdscript` is internal-only (called only from
# `_paste_gdscript_text`, both here) so it needs no delegate; it stays STATIC.
#
# CLOSURE NOTES - the undoable lambdas capture locals by value, so a running total goes back out
# through a Dictionary (`counters`), and dock state inside them is reached as `_dock.`.

const CELL_CLIPBOARD_PATH := "res://addons/eventsheet/editor/dock/cell_clipboard.gd"

var _dock: Control = null


func init(dock: Control) -> void:
	_dock = dock

## The last copy made here ({text, cells}): what keeps a cell whole on its way back, and what a
## paste reads where the display has no clipboard.
var _clipboard: Dictionary = {}


## Returns false when nothing was copied.
func _on_copy_requested() -> bool:
	var context: Dictionary = _dock._active_view().get_selected_context()
	var selected_resource: Resource = context.get("source_resource", null)
	if selected_resource == null:
		_dock._set_status("Nothing selected to copy.", true)
		return false
	var cell_clipboard: GDScript = load(CELL_CLIPBOARD_PATH)
	var cells: Array = cell_clipboard.selected(_dock)
	if not cells.is_empty():
		var lost: String = cell_clipboard.refusal(cells, _dock._current_sheet)
		if not lost.is_empty():
			_dock._set_status(lost, true)
			return false
		var kept: Dictionary = cell_clipboard.copy(_dock, cells)
		if kept.is_empty():
			return _say_nothing_to_copy()
		_clipboard = kept
		_dock._set_status(cell_clipboard.said("Copied", kept["cells"]))
		return true
	# Rows go out as a portable snippet, so they can be shared across projects, editor instances
	# and forum posts (see EventSheetSnippet).
	var top_level: Array = _top_level_selected_resources()
	if top_level.is_empty():
		top_level = [selected_resource]
	var row_text: GDScript = load(EventSheetSnippet.ROW_TEXT_PATH)
	top_level = row_text.without_parts(top_level)
	# Refused before anything is written or, by a cut, removed. A branch of a match alone has a line of its own below.
	var datas: Array = []
	var why: String = row_text.refusal(top_level, _dock._current_sheet, datas)
	if not why.is_empty() and top_level.any(func(row: Resource) -> bool: return row is EventFunction or row_text.is_whole(row)):
		_dock._set_status(why, true)
		return false
	var text: String = EventSheetSnippet.text_of("rows", datas, _dock._current_sheet)
	# A branch of a match travels with its match only: an empty snippet would replace what was copied.
	if (EventSheetSnippet.deserialize(text).get("rows", []) as Array).is_empty():
		return _say_nothing_to_copy()
	cell_clipboard.write(text)
	_clipboard = {"text": text}
	_dock._set_status("Copied %d row(s) - shareable snippet placed on the clipboard." % top_level.size())
	return true


func _say_nothing_to_copy() -> bool:
	_dock._set_status(EventSheetL10n.translate("Nothing in this selection can be copied. Select conditions, actions or whole events."), true)
	return false


## "Copy as text" (Ctrl+Shift+C): the selection as the PLAIN LISTING every event-sheet community
## pastes into a forum post, an issue or a chat message - "+ " in front of a condition, "-> " in
## front of an action, one extra indent per sub-event, in exactly the words the canvas is showing
## under the current lenses. Read-only output; the round trip already lives in the .gd, so nothing
## reads back in from here. (Plain Copy writes the machine-shareable snippet; this one is for
## people.) A selected variable declaration keeps its canonical GDScript line, because a
## declaration IS its own reading and stays pasteable.
func _copy_selection_as_text() -> void:
	var targets: Array = _top_level_selected_resources()
	if targets.is_empty():
		_dock._set_status("Nothing selected to copy as text.", true)
		return
	DisplayServer.clipboard_set(selection_listing(targets))
	_dock._set_status("Copied %d row(s) as text." % targets.size())


## The listing for a set of selected resources - separated from the clipboard so it is testable.
func selection_listing(targets: Array) -> String:
	var declarations: Array = []
	var rows: Array = []
	for target: Variant in targets:
		if target is LocalVariable:
			declarations.append(target)
		elif target is Resource:
			rows.append(target)
	var lines: PackedStringArray = PackedStringArray()
	for declaration: Variant in declarations:
		_append_resource_text(declaration as Resource, lines, 0)
	var view: EventSheetViewport = _dock._active_view()
	if view != null and not rows.is_empty():
		var found: Dictionary = view.rows_for_resources(rows)
		view.ensure_words_in(found.get("rows", []))
		lines.append_array(EventSheetTextListing.lines_for_rows(found.get("rows", []), false, int(found.get("indent", 0))))
	return "\n".join(lines)


func _append_resource_text(resource_entry: Resource, lines: PackedStringArray, depth: int) -> void:
	var indent: String = "\t".repeat(depth)
	if resource_entry is EventRow:
		var event_row: EventRow = resource_entry as EventRow
		lines.append(indent + _dock._viewport._row_builder.row_sentence(event_row))
		for sub_entry: Variant in event_row.sub_events:
			if sub_entry is Resource:
				_append_resource_text(sub_entry as Resource, lines, depth + 1)
	elif resource_entry is EventGroup:
		var group: EventGroup = resource_entry as EventGroup
		lines.append(indent + "Group: %s" % group.group_name)
		for child_entry: Variant in (group.events if not group.events.is_empty() else group.rows):
			if child_entry is Resource:
				_append_resource_text(child_entry as Resource, lines, depth + 1)
	elif resource_entry is CommentRow:
		lines.append(indent + "# %s" % (resource_entry as CommentRow).text)
	elif resource_entry is RawCodeRow:
		for code_line: String in (resource_entry as RawCodeRow).code.split("\n"):
			lines.append(indent + code_line)
	elif resource_entry is LocalVariable:
		# The canonical declaration (const / @export var / @onready var / drawer prefixes), so copy-as-text is
		# real pasteable GDScript that re-imports losslessly - a plain `var` would drop onready/const/@export.
		# A declaration can be more than one line (a doc comment above it, a Static local's marker), so each
		# line takes the indent - one indented head over a flush tail would paste as broken code.
		for declaration_line: String in EventSheetCompiler._emit_tree_variable_line(resource_entry as LocalVariable).split("\n"):
			lines.append(indent + declaration_line)
	else:
		lines.append(indent + resource_entry.get_class())


## Top-most selected row resources: children of a selected ancestor are skipped because
## they already travel inside their parent's serialized form.
func _top_level_selected_resources() -> Array:
	var resources: Array = []
	for row_data in _dock._queries.get_selected_rows_from_context():
		if row_data == null or row_data.source_resource == null:
			continue
		# The state row stands for the whole machine: the enum and every line it hides travel together.
		var machine: Array[Resource] = EventSheetStateFacts.machine_parts(_dock._current_sheet, row_data.source_resource)
		if machine.is_empty():
			machine.append(row_data.source_resource)
		for part: Resource in machine:
			if not resources.has(part):
				resources.append(part)
	var top_level: Array = []
	for resource in resources:
		var has_selected_ancestor: bool = false
		for other in resources:
			if other != resource and _dock._resource_contains_descendant(other, resource):
				has_selected_ancestor = true
				break
		if not has_selected_ancestor:
			top_level.append(resource)
	return top_level


func _on_paste_requested() -> void:
	var _here: RefCounted = load("res://addons/eventsheet/editor/said_here.gd").here(_dock, "row")
	# The clipboard is the one truth, so a paste gives what was copied last: conditions and actions,
	# rows, or raw GDScript copied from anywhere (converted to events and rows).
	var cell_clipboard: GDScript = load(CELL_CLIPBOARD_PATH)
	var text: String = cell_clipboard.clipboard(_clipboard)
	if cell_clipboard.paste(_dock, text, _clipboard) or _paste_snippet_text(text) or _paste_gdscript_text(text):
		return
	_dock._set_status("Clipboard is empty." if text.strip_edges().is_empty()
		else EventSheetL10n.translate("The clipboard holds no events, conditions, actions or GDScript."), true)


## Pastes a shareable snippet from text (see EventSheetSnippet). Returns false when the
## text is not a snippet so the caller falls back to the internal clipboard. Pasted events
## get fresh UIDs; sheet variables the snippet references are created when missing (never
## overwritten), so the pasted rows compile immediately. `action_name` names the undo step, so a
## caller that is not the Paste command (EventSheets.insert_snippet, a doc figure's Insert) reads
## as itself in the undo history without growing a second insertion path.
func _paste_snippet_text(text: String, action_name: String = "Paste Snippet") -> bool:
	if not EventSheetSnippet.is_snippet_text(text):
		return false
	if not _dock._ensure_sheet_for_editing():
		return true
	paste_snippet(EventSheetSnippet.deserialize(text), action_name)
	return true


## Inserts an already-parsed snippet: fresh event UIDs, missing sheet variables created (never
## overwritten), rows kept in their original order below the selection. THE one paste path - plain
## Paste comes through _paste_snippet_text above, and Paste Special (dock/paste_special_dialog.gd)
## hands it a REMAPPED snippet, so retargeting never grew a second insertion of its own.
## `action_name` names the undo step; `extra_note` is appended to the status line (Paste Special
## uses it to report what it retargeted). Returns true when rows landed.
func paste_snippet(snippet: Dictionary, action_name: String = "Paste Snippet", extra_note: String = "") -> bool:
	var rows: Array = snippet.get("rows", [])
	if rows.is_empty():
		_dock._set_status("Clipboard snippet is empty or invalid.", true)
		return false
	# Dictionary so the undoable lambda can mutate it (GDScript lambdas capture by value).
	var counters: Dictionary = {"variables_created": 0}
	var required_variables: Dictionary = snippet.get("required_variables", {})
	_dock._check_copies(rows)
	var copies_check: Callable = _dock._next_edit_check
	_dock._next_edit_check = func(before: EventSheetResource) -> String:
		var clash: String = copies_check.call(before)  # first: a name declared twice would read as one the sheet lacks
		return clash if not clash.is_empty() else load("res://addons/eventsheet/editor/dock/parse_guard.gd").unheard(before, _dock._current_sheet, rows)
	var changed: bool = _dock._perform_undoable_sheet_edit(action_name, func() -> bool:
		var anchor: Resource = _dock._active_view().get_selected_context().get("source_resource", null)
		for row in rows:
			_dock._add_rows.assign_fresh_event_uids(row)
			_dock._ace_apply._insert_row_below_selection(row, anchor)
			anchor = row  # keeps pasted rows in their original order, each after the last
		# After the rows: one of them may be the variable itself.
		for variable_name in required_variables.keys():
			if not EventSheetSnippet.sheet_declares(_dock._current_sheet, str(variable_name)):
				_dock._current_sheet.variables[variable_name] = required_variables[variable_name]
				counters["variables_created"] = int(counters["variables_created"]) + 1
		return true
	)
	if changed:
		var provider_names: PackedStringArray = PackedStringArray()
		for provider in snippet.get("providers", []):
			provider_names.append(str(provider))
		var provider_note: String = "" if provider_names.is_empty() else " Uses providers: %s." % ", ".join(provider_names)
		var retarget_note: String = "" if extra_note.strip_edges().is_empty() else " %s" % extra_note.strip_edges()
		_dock._mark_dirty("Pasted snippet: %d row(s), %d variable(s) created.%s%s" % [rows.size(), int(counters["variables_created"]), provider_note, retarget_note])
		_landed_event_uids = landed_event_uids(rows)
	return changed


## The event uids the last snippet insert put into the sheet, and the reason they are recorded here:
## this is the one function that knows which rows just landed, and the mutation funnel replaces every
## resource with a snapshot duplicate on commit, so a caller holding the ROWS afterwards is holding
## objects the sheet no longer contains. A uid survives that, because the duplicate carries it.
##
## Read once and cleared by the reader, so nothing accumulates: it answers "what did the insert I
## just asked for land", never "what has ever been pasted".
var _landed_event_uids: PackedStringArray = PackedStringArray()


## The uids of the insert that just happened, emptied by the read.
func take_landed_event_uids() -> PackedStringArray:
	var uids: PackedStringArray = _landed_event_uids
	_landed_event_uids = PackedStringArray()
	return uids


## Every event uid in a run of inserted rows, nested rows included. Static and pure, so the walk is
## pinned without a dock around it.
static func landed_event_uids(rows: Array) -> PackedStringArray:
	var uids: PackedStringArray = PackedStringArray()
	for row: Variant in rows:
		_collect_event_uids(row as Resource, uids)
	return uids


static func _collect_event_uids(row: Resource, into: PackedStringArray) -> void:
	if row is EventRow:
		var event: EventRow = row as EventRow
		if not event.event_uid.strip_edges().is_empty():
			into.append(event.event_uid)
		for sub_event: Variant in event.sub_events:
			_collect_event_uids(sub_event as Resource, into)
		return
	if row is EventGroup:
		var group: EventGroup = row as EventGroup
		for child: Variant in (group.events if not group.events.is_empty() else group.rows):
			_collect_event_uids(child as Resource, into)


## Appends an in-flow GDScript block to the right-clicked event's actions (event-sheet-style inline
## scripting: statements emitted inside the event body).
func _add_gdscript_action_to_context_row() -> void:
	_add_gdscript_action_to_event(_dock._context_row.source_resource if _dock._context_row != null else null)


## The event-sheet "drop to code here": appends an in-flow GDScript block to the event's actions
## and opens the code editor on it straight away (an event sheet opens its script block for editing
## on add). The block runs right after the event's conditions pass, with the sheet's variables +
## host in scope - a deliberate, visually-distinct escape hatch (it renders as a merged "GDScript"
## code cell), not un-lifted residue.
## `target` may be an EventRow directly (context menu) or null (toolbar/menu → uses the selected event).
func _add_gdscript_action_to_event(target: Variant) -> void:
	var target_event: EventRow = target if target is EventRow else _dock._selected_event_for_action()
	if target_event == null:
		_dock._set_status("Select an event first - a GDScript action runs inside it.", true)
		return
	var target_uid: String = target_event.event_uid
	var changed: bool = _dock._perform_undoable_sheet_edit("Add GDScript Action", func() -> bool:
		var inline_raw: RawCodeRow = RawCodeRow.new()
		inline_raw.code = "# GDScript - runs after this event's conditions pass"
		target_event.actions.append(inline_raw)
		return true
	)
	if not changed:
		return
	_dock._mark_dirty("Added GDScript action.")
	# The undo funnel replaced the sheet on commit; find the block we just appended on the LIVE event
	# (by its stable uid) and open the editor on it - like an event sheet opening the script block.
	var added: RawCodeRow = null
	for live_event: Variant in _dock._current_sheet.events:
		added = _find_appended_raw(live_event, target_uid)
		if added != null:
			break
	# Open the editor on it immediately (event-sheet style). Headless tests can't pop a window, so guard -
	# the block was still appended, which is what those tests assert.
	if added != null and _dock.is_inside_tree():
		_dock._code_panel_glue.on_viewport_raw_code_edit_requested(added, true)


## The last in-flow RawCodeRow action on the event whose stable uid matches - the block just appended
## (the append put it last). Recurses sub-events + groups so a nested event's block is found too.
static func _find_appended_raw(row: Variant, event_uid: String) -> RawCodeRow:
	if row is EventGroup:
		var group: EventGroup = row as EventGroup
		for child: Variant in (group.events if not group.events.is_empty() else group.rows):
			var found: RawCodeRow = _find_appended_raw(child, event_uid)
			if found != null:
				return found
		return null
	if not (row is EventRow):
		return null
	var event_row: EventRow = row as EventRow
	if event_row.event_uid == event_uid:
		for index: int in range(event_row.actions.size() - 1, -1, -1):
			if event_row.actions[index] is RawCodeRow:
				return event_row.actions[index]
	for sub: Variant in event_row.sub_events:
		var sub_found: RawCodeRow = _find_appended_raw(sub, event_uid)
		if sub_found != null:
			return sub_found
	return null


## Returns true when the clipboard text reads like GDScript (conservative: a paste that is
## not code must fall through to the internal clipboard untouched).
static func _looks_like_gdscript(text: String) -> bool:
	var code_line: RegEx = RegEx.new()
	if code_line.compile("(?m)^(func |var |const |enum |@export|@onready|signal |extends |class_name |if .*:|for .*:|while .*:|match .*:)") != OK:
		return false
	return code_line.search(text) != null


## Pastes raw GDScript copied from anywhere, converted through the same pipeline that
## opens .gd files as sheets: the lossless rule keeps every line (unrecognized code stays
## verbatim GDScript block rows), declarations verify-lift to variable rows, and trigger
## functions ACE-lift into real events when the round-trip verifies. Returns false for
## non-code clipboards so the regular paste paths continue.
func _paste_gdscript_text(text: String) -> bool:
	if text.strip_edges().is_empty() or EventSheetSnippet.is_snippet_text(text):
		return false
	if not _looks_like_gdscript(text):
		return false
	if not _dock._ensure_sheet_for_editing():
		return false
	var imported: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(text)
	if imported.events.is_empty():
		return false
	var rows: Array = imported.events.duplicate()
	var lifted_events: int = 0
	var context: Dictionary = _dock._active_view().get_selected_context()
	var anchor: Resource = context.get("source_resource", null)
	_dock._check_copies(rows)
	var changed: bool = _dock._perform_undoable_sheet_edit("Paste GDScript", func() -> bool:
		var insert_after: Resource = anchor
		for row: Variant in rows:
			if row is EventRow:
				_dock._add_rows.assign_fresh_event_uids(row)
			_dock._ace_apply._insert_row_below_selection(row, insert_after)
			insert_after = row
		return true
	)
	if not changed:
		return _dock._last_edit_refused  # refused, and the status line says why
	for row: Variant in rows:
		if row is EventRow:
			lifted_events += 1
	_dock._refresh_after_edit()
	if lifted_events > 0:
		_dock._mark_dirty("Pasted GDScript: %d row(s), %d event(s) auto-converted." % [rows.size(), lifted_events])
	else:
		_dock._mark_dirty("Pasted GDScript as %d block row(s) - no trigger functions to convert." % rows.size())
	return true

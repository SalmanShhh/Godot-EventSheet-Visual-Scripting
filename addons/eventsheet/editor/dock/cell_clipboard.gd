# Copy, cut and paste of selected conditions and actions, and the one question a paste asks first: what
# was copied last. Loaded by path the first time a copy or a paste is asked for.
#
# Copied cells go to the system clipboard as a snippet, the same text shape copied rows use, with a
# "parts" list in place of "rows". So a paste here, in another project or in another editor
# window gets what was copied last, and a copy made in any other program replaces it. The snippets of
# copied rows are written and read as before.
@tool
extends RefCounted


## The selected condition, action and trigger cells in the order of the sheet, one entry each, as
## {target, resource}. Empty when a whole row is selected: the selection is then copied as rows.
## A cell nothing can carry has a null resource.
static func selected(dock: Control) -> Array:
	var view: EventSheetViewport = dock._active_view()
	if view == null:
		return []
	var targets: Array = view.get_selected_span_targets()
	var with_cells: Dictionary = {}
	for row_data: EventRowData in view.get_selected_rows():
		if not (view._selected_span_indices.get(row_data.row_uid, []) as Array).is_empty():
			with_cells[row_data.statement_uid()] = true
	for row_data: EventRowData in view.get_selected_rows():
		if not with_cells.has(row_data.statement_uid()):
			return []
	var cells: Array = []
	var seen: Dictionary = {}
	for target: Dictionary in targets:
		var source: Resource = target.get("source_resource", null)
		if not (source is EventRow or source is EventFunction):
			continue
		var kind: String = str(target.get("kind", ""))
		var index: int = int(target.get("ace_index", -1))
		var key: String = "%d/%s/%d" % [source.get_instance_id(), kind, index]
		if seen.has(key):
			continue
		seen[key] = true
		var owner: EventRow = view.ace_owner(source)
		var found: Resource = null
		if owner != null:
			if kind == "trigger":
				found = owner.trigger
			elif kind == "condition" and index >= 0 and index < owner.conditions.size():
				found = owner.conditions[index]
			elif kind == "action" and index >= 0 and index < owner.actions.size():
				found = owner.actions[index]
		cells.append({"target": target, "lane": kind, "resource": found})
	return cells


## The line that says which of the cells cannot be copied, "" when all can or when none can.
static func refusal(cells: Array, sheet: EventSheetResource) -> String:
	var row_text: GDScript = load(EventSheetSnippet.ROW_TEXT_PATH)
	var lost: Array = []
	var datas: Array = []
	for cell: Dictionary in cells:
		if cell["resource"] != null:
			datas.append(row_text.write(cell["resource"], lost))
		elif cells.any(func(other: Dictionary) -> bool: return other["resource"] != null):
			return row_text.refusal([(cell["target"] as Dictionary).get("source_resource")], sheet)
	row_text.write_variables(datas, sheet, lost)
	return row_text.refused(lost[0]) if not lost.is_empty() else ""


## Puts the cells on the clipboard. Returns what to remember ({text, cells}), or {} when none of them
## can be copied.
static func copy(dock: Control, cells: Array) -> Dictionary:
	var kept: Array = []
	var datas: Array = []
	for cell: Dictionary in cells:
		var resource: Resource = cell.get("resource", null)
		if resource == null:
			continue
		var lane: String = str(cell.get("lane", ""))
		datas.append({"lane": lane, "data": load(EventSheetSnippet.ROW_TEXT_PATH).write(resource)})
		kept.append({"lane": lane, "resource": resource.duplicate(true)})
	if kept.is_empty():
		return {}
	var text: String = EventSheetSnippet.text_of("parts", datas, dock._current_sheet)
	write(text)
	return {"text": text, "cells": kept}


static func write(text: String) -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(text)


## What a paste works from: the system clipboard, or the last copy where there is no system clipboard.
static func clipboard(kept: Dictionary) -> String:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		return str(kept.get("text", ""))
	return DisplayServer.clipboard_get()


## Pastes the cells `text` holds into the selected event. Returns false when the text holds no cells.
## The cells copied in this window keep everything about them; text from elsewhere is read back.
static func paste(dock: Control, text: String, kept: Dictionary) -> bool:
	var payload: Dictionary = EventSheetSnippet.payload_of(text)
	# The first form held them under "cells". The new key makes a version that reads only that one refuse them.
	var written: Variant = payload.get("parts", payload.get("cells"))
	if not (written is Array):
		return false
	var row_text: GDScript = load(EventSheetSnippet.ROW_TEXT_PATH)
	var first_form: GDScript = load(EventSheetSnippet.FIRST_FORM_PATH)
	var faults: Array = []
	var cells: Array = []
	if _same(text, str(kept.get("text", ""))):
		cells = kept.get("cells", [])
	else:
		for entry: Variant in written:
			if not (entry is Dictionary and (entry as Dictionary).get("data") is Dictionary):
				continue
			var lane: String = str((entry as Dictionary).get("lane", ""))
			var data: Dictionary = (entry as Dictionary)["data"]
			var resource: Variant = null
			if payload.has("parts"):
				resource = row_text.read(data, faults)
				if not resource is Resource or lane == "action" and not row_text.may_stand_in("actions", resource):
					faults.append(lane)
			elif lane == "condition" or lane == "trigger":
				resource = first_form.condition(data)
			elif lane == "action":
				resource = first_form.action(data) if str(data.get("kind", "action")) == "action" else first_form.row(data)
			if resource != null and (resource is ACECondition) == (lane != "action"):
				cells.append({"lane": lane, "resource": resource})
	if not faults.is_empty() or cells.is_empty():
		dock._set_status("Clipboard snippet is empty or invalid.", true)
		return true
	if not dock._ensure_sheet_for_editing():
		return true
	var context: Dictionary = dock._active_view().get_selected_context()
	var event: EventRow = context.get("source_resource", null) as EventRow
	if event == null:
		dock._set_status(EventSheetL10n.translate("Select an event to paste them into."), true)
		return true
	var required: Dictionary = payload.get("required_variables", {})
	# Each lane's cells go under the selected one and follow one another.
	var places: GDScript = load(dock._ace_apply.INSERT_PLACE_PATH)
	var under: Dictionary = {}
	for lane: String in ["condition", "action"]:
		under[lane] = places.under_selected(dock, event, lane)
	var next: Dictionary = under.duplicate()
	var last: Dictionary = {}
	var changed: bool = dock._perform_undoable_sheet_edit("Paste", func() -> bool:
		for variable_name: Variant in required.keys():
			if not EventSheetSnippet.sheet_declares(dock._current_sheet, str(variable_name)):
				dock._current_sheet.variables[variable_name] = required[variable_name]
		for cell: Dictionary in cells:
			var copied: Resource = (cell["resource"] as Resource).duplicate(true)
			var lane: String = str(cell["lane"])
			# Its own locals and members, as a pasted event gets them: the same one declared twice
			# does not parse.
			dock._add_rows.assign_fresh_event_uids(copied)
			match lane:
				"condition", "action":
					last[lane] = places.put(event.conditions if lane == "condition" else event.actions, copied, next[lane])
					if int(next[lane]) >= 0:
						next[lane] = int(last[lane]) + 1
				"trigger":
					event.trigger = copied
					# Bake the identity the compiler keys on, or the event compiles to nothing.
					dock._ace_apply.bake_trigger_from_condition(event)
		return true
	)
	if changed:
		for lane: String in last:
			if int(under[lane]) >= 0:
				places.select(dock, places.landed(dock, event.event_uid, lane, int(last[lane])))
		dock._mark_dirty(said("Pasted", cells))
	return true


## Cut takes what Copy takes and nothing else: the cells by the road Delete takes for them, or the rows.
static func cut(clipboard_glue: RefCounted) -> void:
	var dock: Control = clipboard_glue._dock
	var cells: Array = selected(dock)
	if cells.is_empty():
		if clipboard_glue._on_copy_requested():
			dock._row_edit_ops._delete_selected_rows(false)
		return
	var view: EventSheetViewport = dock._active_view()
	for row_data: EventRowData in view.get_selected_rows():
		var locked: String = view.locked_function_for_row(row_data, {"kind": "action"})
		if not locked.is_empty():
			dock._ace_apply._on_viewport_locked_body_gesture(locked)
			return
	var targets: Array = []
	var taken: Array = []
	for cell: Dictionary in cells:
		if cell["resource"] != null:
			targets.append(cell["target"])
			taken.append(cell)
	if not clipboard_glue._on_copy_requested():
		return
	if not targets.is_empty() and dock._row_edit_ops._delete_selected_spans(targets):
		dock._mark_dirty(said("Cut", taken))


## "Copied 2 condition(s) and 1 action(s)." in the editor's language.
static func said(verb: String, cells: Array) -> String:
	var actions: int = 0
	for cell: Dictionary in cells:
		if str(cell["lane"]) == "action":
			actions += 1
	var sentence: String = EventSheetL10n.translate("Copied %d condition(s) and %d action(s).")
	if verb == "Cut":
		sentence = EventSheetL10n.translate("Cut %d condition(s) and %d action(s).")
	elif verb == "Pasted":
		sentence = EventSheetL10n.translate("Pasted %d condition(s) and %d action(s).")
	return sentence % [cells.size() - actions, actions]


static func _same(first: String, second: String) -> bool:
	return first.replace("\r\n", "\n").strip_edges() == second.replace("\r\n", "\n").strip_edges()

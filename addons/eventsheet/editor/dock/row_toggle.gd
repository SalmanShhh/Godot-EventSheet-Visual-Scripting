# Ctrl+/ on the selected rows: which of them switch, and what the status line says about the others.
# A script has no place for a row other than an event, a group or a comment while it is off, so outside a
# .tres sheet such a row is only ever switched on. The rows under one that is left on, which a click on it
# selects too, stay as they are: switched off by themselves they would leave a function without its body.
# Loaded by path when first needed.
extends RefCounted


## Toggles the enabled state of the rows selected in `dock`'s (an EventSheetDock) active view, as one undo step.
static func toggle_selected(dock: Control) -> void:
	if dock.get("_viewport") == null or dock.get("_current_sheet") == null:
		return
	var view: Control = dock.call("_active_view")
	var keeps_rows: bool = str(dock.get("_current_sheet_path")).get_extension() == "tres"
	var targets: Array[Resource] = []
	var refuse: Callable = Callable()
	var under_refused: Dictionary = {}
	for row_data: EventRowData in view.call("get_selected_rows"):
		var source: Resource = row_data.source_resource
		if source == null or under_refused.has(row_data.statement_uid()):
			continue
		if source is CustomBlockRow:
			refuse = Callable(dock, "_refuse_block_disable")
		elif source.get("enabled") != null and (keeps_rows or source.get("enabled") == false or source is EventRow or source is EventGroup or source is CommentRow):
			targets.append(source)
			continue
		else:
			refuse = _refuse.bind(dock)
		for uid: String in view.call("_collect_descendant_row_uids", row_data):
			under_refused[uid] = true
	if targets.is_empty():
		if refuse.is_valid():
			refuse.call("")
		return
	var toggle: Callable = func() -> bool:
		for target: Resource in targets:
			target.set("enabled", not bool(target.get("enabled")))
		return true
	if not dock.call("_perform_undoable_sheet_edit", "Toggle Row Enabled", toggle):
		return
	var toggled: String = "Toggled %d row(s)." % targets.size()
	dock.call("_refresh_after_edit")
	dock.call("_mark_dirty", toggled)
	if refuse.is_valid():
		refuse.call(toggled + " ")


## Says why a row stays on, after `toggled`, which counts the rows that did change.
static func _refuse(toggled: String, dock: Control) -> void:
	dock.call("_set_status", toggled + EventSheetL10n.translate("Only events, groups and comments can be disabled. Delete this row to leave it out of the script."), true)

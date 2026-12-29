@tool
class_name EventSheetAddRowRequests
extends RefCounted
# The dock's ADD-ROW request handlers, extracted from event_sheet_dock.gd: the
# toolbar/menu entry points that append events, signal events, conditions,
# actions, comments, and groups, plus duplicate-selection (with fresh event
# uids) and the group rename/edit prompts. Each is thin glue into the undo
# funnel; bodies moved verbatim behind the `_dock.` back-reference.

## What Add Event, Add Condition and Add Action ask the picker for: the objects first, the sheet's own
## node and the open scene's nodes among them.
const ADD_EVENT_CONTEXT: Dictionary = {"object_first": true}

var _dock: Control = null
## The small menu the "+ Add..." doors open, built once and refilled for every press.
var _door_menu: PopupMenu = null
## What each entry of the open door menu does, by id.
var _door_actions: Dictionary = {}


func init(dock: Control) -> void:
	_dock = dock


func on_add_event_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	_dock._ace_picker.open("new_event", false, _dock._active_view().get_selected_context().get("source_resource", null), ADD_EVENT_CONTEXT)


func on_add_signal_event_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	_dock._ace_picker.open("new_event", true, _dock._active_view().get_selected_context().get("source_resource", null))


func on_add_condition_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	var selected_resource: Resource = _dock._active_view().get_selected_context().get("source_resource", null)
	if selected_resource is EventRow:
		_dock._ace_picker.open("append_condition", false, selected_resource, ADD_EVENT_CONTEXT)
		return
	_dock._ace_picker.open("new_condition_event", false, selected_resource, ADD_EVENT_CONTEXT)


func on_add_action_requested() -> void:
	if not _dock._ensure_selected_event():
		return
	_dock._ace_picker.open("append_action", false, _dock._active_view().get_selected_context().get("source_resource", null), ADD_EVENT_CONTEXT)


# ── The Declare group (Add ▸ Declare) ────────────────────────────────────────────────────────
# Each entry below opens the SAME dialog its scattered sibling opens, pre-set to the shape the
# entry names - a constant is the variable dialog with Constant already ticked, a node reference
# is it with @onready already ticked, a collection is it opened on the List type. One dialog per
# shape keeps every declaration's undo, validation and code echo identical however it was reached.


## Declare ▸ Constant…: the variable dialog with "never changes" pre-ticked, so the row that
## lands reads as a const from the first keystroke.
func on_declare_constant_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	_dock._variable_dlg.open_for_edit(EventSheetVariableSentence.SCOPE_INSTANCE, {}, "", "int", "",
		false, "Create Variable", true, false)


## Declare ▸ Node reference…: the variable dialog in @onready mode - free-text type, an
## expression default ($Player, %HealthBar) - the shape a handle on a scene node compiles to.
func on_declare_node_reference_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	_dock._variable_dlg.open_for_edit(EventSheetVariableSentence.SCOPE_INSTANCE, {}, "", "Variant", "",
		false, "Create Variable", false, false, true)


## Declare ▸ Collection…: the variable dialog opened on the List type, whose Items editor is the
## grid a dict/array literal is edited with.
func on_declare_collection_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	_dock._variable_dlg.open_for_edit(EventSheetVariableSentence.SCOPE_INSTANCE, {}, "", "Array", "[]",
		false, "Create Variable", false, false)


## Declare ▸ Enum…: a fresh enum row below the selection, straight into its editor - the same
## insert-then-name beat Add Group uses, so cancelling still leaves only an empty (non-emitting) row.
func on_declare_enum_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	var new_enum: EnumRow = EnumRow.new()
	var changed: bool = _dock._perform_undoable_sheet_edit("Add Enum", func() -> bool:
		_dock._ace_apply._insert_row_below_selection(new_enum)
		return true
	)
	if changed:
		_dock._mark_dirty("Added enum.")
		_dock._open_enum_dialog(new_enum)


## Declare ▸ Signal…: a fresh signal row below the selection, straight into its editor.
func on_declare_signal_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	var new_signal: SignalRow = _dock._struct_rows.new_signal_for(_dock._current_sheet)
	var changed: bool = _dock._perform_undoable_sheet_edit("Add Signal", func() -> bool:
		_dock._ace_apply._insert_row_below_selection(new_signal)
		return true
	)
	if changed:
		_dock._mark_dirty("Added signal.")
		_dock._open_signal_dialog(new_signal)


func on_add_comment_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	var comment: CommentRow = CommentRow.new()
	comment.text = "Comment"
	# With an action selected the comment goes into that action list, right under the action: a `#`
	# line between two statements. Anywhere else it is a comment row under the selected row.
	var under_action: Dictionary = selected_action_slot()
	var changed: bool = _dock._perform_undoable_sheet_edit("Add Comment", func() -> bool:
		if not under_action.is_empty():
			(under_action["event"] as EventRow).actions.insert(int(under_action["index"]) + 1, comment)
		else:
			_dock._ace_apply._insert_row_below_selection(comment)
		return true
	)
	if changed:
		_dock._mark_dirty("Added comment.")


## The action the selection is on, as {event, index} - the event whose action list holds it and its
## place there - or {} when the selection is not on an action.
func selected_action_slot() -> Dictionary:
	var view: Variant = _dock._active_view()
	if view == null:
		return {}
	var context: Dictionary = view.get_selected_context()
	var metadata: Dictionary = context.get("span_metadata", {})
	var event: EventRow = context.get("source_resource", null) as EventRow
	var index: int = int(metadata.get("ace_index", -1))
	if event == null or str(metadata.get("kind", "")) != "action" or index < 0 or index >= event.actions.size():
		return {}
	return {"event": event, "index": index}


func on_add_group_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	# G is one key with one meaning: "make these a group". With rows selected it wraps THEM (the
	# existing Group Selection command) and drops straight into naming it; with nothing selected there
	# is nothing to wrap, so it adds an empty group at the cursor instead.
	var selected: Array = _dock._top_level_selected_resources()
	var edited: EventSheetResource = _dock._current_sheet
	if not selected.is_empty():
		var wrap_problem: String = _dock._row_edit_ops._bulk_group_rows(selected)
		if not wrap_problem.is_empty():
			_dock._set_status(wrap_problem, true)
			return
		if _dock._row_edit_ops.last_group_created != null:
			load("res://addons/eventsheet/editor/dock/new_group_naming.gd").call("name_after", _dock, edited, _dock._row_edit_ops.last_group_created)
		return
	# Authoring symmetry - on a .gd sheet the file is the truth, and the file's own way of
	# grouping is `#region Name` / `#endregion`, which Godot folds in the script editor. So a Group
	# added here is written as that fence pair; it reads back as the same bar, so a group made on the
	# sheet arrives in Godot as a fold instead of as a marker comment nobody else understands.
	if _dock._current_sheet != null and not str(_dock._current_sheet.external_source_path).is_empty():
		_add_region_group()
		return
	var group: EventGroup = EventGroup.new()
	group.name = EventSheetWords.new_section_name()
	group.group_name = group.name
	var changed: bool = _dock._perform_undoable_sheet_edit("Add Group", func() -> bool:
		_dock._ace_apply._insert_row_below_selection(group)
		return true
	)
	if changed:
		_dock._mark_dirty("Added group.")
		# Drop straight into renaming the new group so naming it is obvious and immediate -
		# the same inline title edit you'd reach by double-clicking it or pressing Enter,
		# just triggered for you. Deferred so it runs after the viewport rebuilds.
		load("res://addons/eventsheet/editor/dock/new_group_naming.gd").call("name_after", _dock, edited, group)


## Add Group on a GDScript-backed sheet: an empty `#region Group` / `#endregion` pair inserted below
## the selection as ONE undo step, then the fence editor so the region gets its name straight away -
## the same "name it now" beat the EventGroup path has.
func _add_region_group() -> void:
	var opener: CustomBlockRow = CustomBlockRow.new()
	opener.kind_id = "region"
	var opener_name: String = EventSheetWords.new_section_name()
	opener.fields = {"label": opener_name, "is_end": false}
	var closer: CustomBlockRow = CustomBlockRow.new()
	closer.kind_id = "region"
	closer.fields = {"label": "", "is_end": true}
	opener.set_meta(&"__region_new", true)
	closer.set_meta(&"__region_new", true)
	var changed: bool = _dock._perform_undoable_sheet_edit("Add Group", func() -> bool:
		_dock._ace_apply._insert_row_below_selection(opener)
		var opener_index: int = _dock._current_sheet.events.find(opener)
		if opener_index == -1:
			_dock._current_sheet.events.append(closer)
		else:
			_dock._current_sheet.events.insert(opener_index + 1, closer)
		return true
	)
	if not changed:
		return
	_dock._mark_dirty("Added group.")
	# The undo funnel replaces resources with snapshot duplicates on commit, so the live opener is
	# re-fetched from the sheet rather than trusting the instance built above.
	for entry: Variant in _dock._current_sheet.events:
		if entry is CustomBlockRow and (entry as CustomBlockRow).kind_id == "region" \
				and str((entry as CustomBlockRow).fields.get("label", "")) == opener_name:
			_dock.call_deferred("_open_block_editor", entry)
			return


## Selects a group and opens its editor popup (used right after Add Group so the user can name it
## immediately, and on double-click / slow-click / Enter of an existing group header).
func begin_group_rename(group: EventGroup) -> void:
	var view: EventSheetViewport = _dock._active_view()
	if view != null:
		view.select_resource(group, true)
	_dock._add_rows.on_group_edit_requested(group)


# Group editor popup → dock/quick_prompt_dialogs.gd; delegates keep signal wiring + tests stable.
func on_group_edit_requested(group: EventGroup) -> void:
	_dock._quick_prompts.on_group_edit_requested(group)


func apply_group_edit(group: EventGroup, new_name: String, new_desc: String, extras: Dictionary = {}) -> bool:
	return _dock._quick_prompts.apply_group_edit(group, new_name, new_desc, extras)


func on_duplicate_requested() -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	var selected_resource: Resource = _dock._active_view().get_selected_context().get("source_resource", null)
	# Ctrl+D on a GROUP head duplicates the group and everything in it, which is what the menu's
	# own Duplicate already does; the key routes to the same writer rather than refusing.
	if selected_resource is EventGroup:
		_dock._row_edit_ops._bulk_duplicate_rows([selected_resource])
		return
	if not (selected_resource is EventRow):
		_dock._set_status("Select an event row to duplicate.", true)
		return
	var clone: EventRow = (selected_resource as EventRow).duplicate(true)
	_dock._add_rows.assign_fresh_event_uids(clone)
	_dock._check_copies([clone])
	var changed: bool = _dock._perform_undoable_sheet_edit("Duplicate Event", func() -> bool:
		_dock._ace_apply._insert_row_below_selection(clone, selected_resource)
		return true
	)
	if changed:
		_dock._mark_dirty("Duplicated event.")


## Recursively assigns fresh event UIDs to a cloned event row and its sub-events so the
## duplicate does not share selection/fold identity with the source.
func assign_fresh_event_uids(row: EventRow) -> void:
	row.event_uid = EventRow._generate_short_uid()
	# Stateful conditions (Every X Seconds…): the COPY must own its own accumulator -
	# re-bake the member uid across all four baked fields, or both timers silently
	# share one member (copies are independent timers).
	for condition: Variant in row.conditions:
		if condition is ACECondition and not (condition as ACECondition).member_declaration.is_empty():
			var stateful: ACECondition = condition as ACECondition
			var uid_regex: RegEx = RegEx.new()
			uid_regex.compile("__[a-z_]+_([0-9a-f]{8})\\b")
			var uid_match: RegExMatch = uid_regex.search(stateful.member_declaration)
			if uid_match == null:
				continue
			var old_uid: String = uid_match.get_string(1)
			var new_uid: String = _dock._fresh_uid_token()
			stateful.member_declaration = stateful.member_declaration.replace(old_uid, new_uid)
			stateful.codegen_template = stateful.codegen_template.replace(old_uid, new_uid)
			stateful.codegen_prelude = stateful.codegen_prelude.replace(old_uid, new_uid)
			stateful.codegen_on_true = stateful.codegen_on_true.replace(old_uid, new_uid)
	# Multi-line action templates bake `__spawn_<uid>`/`__sfx_<uid>` locals - pasting the
	# same event twice into one trigger would declare the same local twice in one
	# function body. Re-bake every baked uid the template carries.
	for action: Variant in row.actions:
		if action is ACEAction and (action as ACEAction).codegen_template.contains("__"):
			var baked: ACEAction = action as ACEAction
			var action_uid_regex: RegEx = RegEx.new()
			action_uid_regex.compile("__[a-z_]+_([0-9a-f]{8})\\b")
			var seen_uids: Dictionary = {}
			for action_match: RegExMatch in action_uid_regex.search_all(baked.codegen_template):
				seen_uids[action_match.get_string(1)] = true
			for stale_uid: Variant in seen_uids.keys():
				baked.codegen_template = baked.codegen_template.replace(str(stale_uid), _dock._fresh_uid_token())
	for sub_event in row.sub_events:
		if sub_event is EventRow:
			_dock._add_rows.assign_fresh_event_uids(sub_event as EventRow)


# ── The "+ Add..." doors ─────────────────────────────────────────────────────────────────────
# The look that closes every event with an add line puts "+ Add..." at the right of that line, and
# "+ Add to 'name'..." at the right of a block's foot. Neither is a power of its own: each entry
# below runs the add path the toolbar, the keys and the picker already run, aimed at the event (or
# the block) the door belongs to, which the viewport has just selected.


## Opens the door menu for `row_data` at `screen_position`. `owner_resource` is the block a foot
## closes (a group, a function) and null for an event's own door.
func open_add_door_menu(row_data: EventRowData, owner_resource: Resource, screen_position: Vector2) -> void:
	if row_data == null or not _dock._ensure_sheet_for_editing():
		return
	_dock._context_row = row_data
	_door_actions.clear()
	var entries: Array = []
	if owner_resource == null:
		entries = [
			["Add action…", on_add_action_requested],
			["Add condition…", on_add_condition_requested],
			["Add sub-event", _dock._on_add_sub_condition_key],
			["Add comment", on_add_comment_requested],
		]
	else:
		entries = [["Add event…", _dock._on_viewport_add_event_requested.bind(owner_resource)]]
		if owner_resource is EventGroup:
			entries.append(["Add local variable…", _dock._add_group_local_variable_for.bind(owner_resource)])
	if _door_menu == null:
		_door_menu = PopupMenu.new()
		_door_menu.name = "AddDoorMenu"
		_door_menu.id_pressed.connect(_on_door_menu_pressed)
		_dock.add_child(_door_menu)
	_door_menu.clear()
	for index: int in range(entries.size()):
		var entry: Array = entries[index]
		_door_menu.add_item(EventSheetL10n.translate(str(entry[0])), index)
		_door_actions[index] = entry[1]
	_door_menu.reset_size()
	EventSheetWindowPlacement.popup_at(_door_menu, Vector2i(screen_position))


func _on_door_menu_pressed(index: int) -> void:
	var action: Variant = _door_actions.get(index, null)
	if action is Callable and (action as Callable).is_valid():
		(action as Callable).call()

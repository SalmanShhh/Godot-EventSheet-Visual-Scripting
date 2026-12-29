@tool
class_name EventSheetACEApply
extends RefCounted
# The ACE-APPLICATION + row/ACE DRAG-DROP subsystem. This helper owns turning a picked
# ACEDefinition + its params + a picker/edit context into concrete sheet mutations -
# condition/action/trigger baking and insertion - plus the row and ACE drag-and-drop
# reorder logic. Extracted from event_sheet_dock.gd to keep that file maintainable.
#
# WHAT STAYS ON THE DOCK (reached here through `_dock`): the mutation funnel
# (`_perform_undoable_sheet_edit`, `_mark_dirty`, `_set_status`, `_refresh_after_edit`),
# the active-view/state accessors (`_current_sheet`, `_active_view`, `_active_viewport_ref`),
# the shared registry/definition lookups (`_find_definition`, `_build_ace_edit_context`,
# `_resource_contains_descendant`, `_ensure_sheet_for_editing`), the STATIC uid minter
# (`_fresh_uid_token`, called as `_dock._fresh_uid_token()`), the picker/params/preview widgets
# (`_ace_picker`/`_ace_params`/`_preview_window`/`_preview_list`/`_preview_title`/`_status_label`),
# and the reflection helpers (`_autoload_provider_names`, `_param_resolver`).
#
# The dock keeps thin one-line delegates (original names + signatures) for every method that is
# reached from outside this helper - the connect() sites in _build_ui, the tests, the sibling
# dock/ helpers (variables_manager / comment_and_scope_dialogs reach `_dock._ace_apply._find_resource_location`
# and `_dock._ace_apply._group_children_array`), and multi_view_manager (which connects
# `_dock._ace_apply._on_viewport_ace_picker_requested` / `_dock._ace_apply._on_viewport_ace_edit_requested` by name).
# So those callers do not change.
#
# CLOSURE NOTE: `_apply_ace_definition`, `_move_rows`, and `_on_viewport_ace_drop_requested`
# hand lambdas to `_dock._perform_undoable_sheet_edit(...)`. Those lambdas capture `self`, which
# is now THIS helper - so every dock STATE/STAY reference inside them is written `_dock.` while
# calls to methods that live here (e.g. `_group_children_array`, `_find_resource_location`,
# `_create_condition_from_definition`) stay bare helper calls.

## The crowd vocabulary, for the gate condition On The Last One Destroyed carries. Loaded by PATH
## rather than named by class so the dock still builds before the editor's class cache has caught up
## with a newly added module, and read from rather than re-spelled so the trigger, the condition and
## the line they compile to can only ever be written in one place.
const CROWD_ACES := preload("res://addons/eventforge/registration/modules/crowd_aces.gd")
const GROUP_ARRIVAL_ACES := preload("res://addons/eventforge/registration/modules/group_arrival_aces.gd")

## The eight EDGE triggers and the gate each one puts under itself, read through the one file every
## reader of them shares.
const COLLISION_EDGES := preload("res://addons/eventforge/registration/collision_edges.gd")
## A guarded plain number written as the number, for the rebase line an edited Every row rewrites.
const LiteralFold := preload("res://addons/eventforge/compiler/literal_fold.gd")
## The Building module, by path: it is read only when a row is dropped into a tool sheet, and the first open of a
## sheet must not compile it (and the Files module it shares a walk with) for nothing.
const BUILDING_ACES_PATH := "res://addons/eventforge/registration/modules/building_aces.gd"
## The class facts "Also run the parent's version" is answered from, reached by path and only when that row
## is picked, so nothing about classes loads with the dock.
const CLASS_KINDS_PATH := "res://addons/eventsheet/editor/dock/class_kinds.gd"
## The start of the owned-instance call every template-less function of a script used to bake to.
const RowSearch := preload("res://addons/eventsheet/editor/row_search.gd")
const NODE_REFERENCE_PATH := "res://addons/eventsheet/editor/node_reference.gd"
const PARSE_GUARD_PATH := "res://addons/eventsheet/editor/dock/parse_guard.gd"
## Where a new condition or action goes, under the selected one.
const INSERT_PLACE_PATH := "res://addons/eventsheet/editor/dock/insert_place.gd"
const LIVE_ROWS_PATH := "res://addons/eventsheet/editor/dock/live_rows.gd"
const TRIGGER_VALUES_PATH := "res://addons/eventsheet/editor/trigger_values.gd"
const LEGACY_INSTANCE_PREFIX: String = "__eventsheet_provider_"

var _dock: Control = null
## The condition or action the last apply put into an event that was already there, as {row, ace, lane,
## index} on the live sheet, or {}.
var last_landed: Dictionary = {}


func init(dock: Control) -> void:
	_dock = dock

# ── ACE picker signal handler ────────────────────────────────────────────────


## The line said after the row just written, about what its trigger hands over or asks.
var _trigger_note: String = ""


func _on_ace_picker_selected(definition: ACEDefinition, context: Dictionary) -> void:
	if not context.has("existing_params") and Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		definition = aimed_at_scene(definition, Engine.get_singleton("EditorInterface").call("get_edited_scene_root") as Node, _dock._current_sheet)
	# "Also run the parent's version" is answered by where it is added: the holding function's own
	# parameters, and the return form when the parent's function answers. Nothing is left to ask.
	if definition.id == "CallParentFunction" and str(definition.provider_id) == "Core" \
			and not str(context.get("mode", "")).begins_with("replace") and not context.has("existing_params"):
		var answered: Dictionary = load(CLASS_KINDS_PATH).also_run_action(_dock._current_sheet, context.get("selected_resource") as Resource)
		var chosen: ACEDefinition = null if answered.is_empty() else _dock._ace_registry.find_definition("Core", str(answered["ace_id"]))
		if chosen != null:
			_apply_ace_definition(chosen, answered["params"], context)
			return
	if definition.parameters.is_empty():
		context["must_parse"] = true
		_apply_ace_definition(definition, {}, context)
		return
	var initial_values: Dictionary = context.get("existing_params", {})
	# A trigger whose values all arrive with it has nothing to ask, so it opens no window.
	if not context.has("existing_params") and load(TRIGGER_VALUES_PATH).asks_nothing(definition):
		context["said_after"] = load(TRIGGER_VALUES_PATH).added_note(definition)
		_apply_ace_definition(definition, load(TRIGGER_VALUES_PATH).untouched(definition), context)
		return
	# Every comparison goes to the ONE Compare dialog, whichever of the five the picker offered:
	# what an author decides is what to compare, how, and to what, and the ACE that gets written is a
	# consequence of the middle answer rather than a choice of its own.
	if _opens_compare(definition):
		_dock._compare.open(context, definition.id, initial_values, definition.metadata.has(RowSearch.INVERTED_META))
		return
	# And every Send goes to the ONE Send dialog, whichever of the three the picker offered: what
	# an author decides is which message, with what, and to whom, and the ACE that gets written is a
	# consequence of the last answer rather than a choice of its own.
	if _opens_send(definition):
		_dock._messages.open_send(context, definition.id, initial_values)
		return
	context["from_picker"] = true
	# The row that asks which node to remove opens with none: confirmed like that, it is not written.
	if definition.metadata.has(RowSearch.NO_NODE_META):
		context["must_parse"] = true
	_dock._ace_params.open_with_values(definition, context, initial_values)


## A row from a Node script of the reader's starts on the node of the open scene that wears the script,
## when exactly one does - the node they would have picked - and on `$ClassName` when none or several do.
## Answered with a copy: a definition is shared by every tab for the session and never written to.
static func aimed_at_scene(definition: ACEDefinition, scene_root: Node,
		sheet: EventSheetResource = null) -> ACEDefinition:
	var script_path: String = str(definition.metadata.get("script_path", ""))
	if script_path.is_empty() or scene_root == null:
		return definition
	var wearers: Array[Node] = []
	_collect_wearers(scene_root, script_path, wearers)
	if wearers.size() != 1 or wearers[0] == scene_root:
		return definition
	var aimed: ACEDefinition = definition.copy()
	aimed.parameters = aimed.parameters.duplicate(true)
	for entry: Variant in aimed.parameters:
		if entry is Dictionary and str((entry as Dictionary).get("id", "")) == "target":
			var path: String = str(scene_root.get_path_to(wearers[0]))
			(entry as Dictionary)["default_value"] = EventSheetNodeReference.dollar(path)
			var away: String = EventSheetNodeReference.reference_from_script(scene_root, sheet, wearers[0])
			if not away.is_empty():
				(entry as Dictionary)["default_value"] = away
			return aimed
	return definition


static func _collect_wearers(node: Node, script_path: String, into: Array[Node]) -> void:
	var script: Script = node.get_script() as Script
	while script != null:
		if script.resource_path == script_path:
			into.append(node)
			break
		script = script.get_base_script()
	for child: Node in node.get_children():
		_collect_wearers(child, script_path, into)


## True when this ACE is one of the comparisons the Compare dialog owns. One list (the dialog's own),
## so the picker route and the row-edit route can never disagree about which rows open where.
static func _opens_compare(definition: ACEDefinition) -> bool:
	if definition == null or definition.provider_id != EventSheetCompareConditionDialog.PROVIDER:
		return false
	return EventSheetCompareConditionDialog.COMPARE_ACE_IDS.has(definition.id)


## True when this ACE is one of the three Send actions the Send dialog owns. One list (the
## dialog's own), so the picker route and the row-edit route can never disagree about which rows open
## where.
static func _opens_send(definition: ACEDefinition) -> bool:
	if definition == null or definition.provider_id != EventSheetMessageFacts.PROVIDER:
		return false
	return EventSheetMessageFacts.SEND_ACE_IDS.has(definition.id)


## The Send dialog's answer, applied through the ordinary route. The dialog names an ACE ID
## because choosing WHO runs the message IS choosing the action; everything downstream (undo,
## replace-in-place, the `{uid}` bake) behaves exactly as for a row applied from the picker.
func _on_send_message_confirmed(ace_id: String, params: Dictionary, context: Dictionary) -> void:
	var definition: ACEDefinition = _dock._ace_registry.find_definition(
		EventSheetMessageFacts.PROVIDER, ace_id)
	if definition == null:
		_dock._set_status("Couldn't find the %s action to send this message with." % ace_id, true)
		return
	_apply_ace_definition(definition, params, context)


## The Compare dialog's answer, applied through the ordinary route. The dialog names an ACE ID
## because choosing the operator IS choosing the condition; the definition is resolved here so
## everything downstream (undo, replace-in-place, the {uid} bake) behaves exactly as it does for a
## row applied from the picker.
func _on_compare_confirmed(ace_id: String, params: Dictionary, negated: bool, context: Dictionary) -> void:
	var definition: ACEDefinition = _dock._ace_registry.find_definition(
		EventSheetCompareConditionDialog.PROVIDER, ace_id)
	if definition == null:
		_dock._set_status("Couldn't find the %s condition to write this comparison with." % ace_id, true)
		return
	var applied: Dictionary = context.duplicate(true)
	applied["negated"] = negated
	_apply_ace_definition(definition, params, applied)


## Re-opens the ACE picker when the params dialog requests Back.
func _on_ace_params_back_requested(definition: ACEDefinition, context: Dictionary) -> void:
	var mode: String = str(context.get("mode", "new_event"))
	var signals_only: bool = bool(context.get("signals_only", false))
	var selected_resource: Resource = context.get("selected_resource", null)
	# Preselect the ACE you were editing so Back lands on it in the picker (swap it, or re-pick the
	# same one to tweak params) - matching the edit-and-swap.
	if definition != null:
		context["preselect_ace_id"] = definition.id
	# The values of a row not yet added belong to the pick being undone, not to the next one.
	if not mode.begins_with("replace"):
		context.erase("existing_params")
	_dock._ace_picker.open(mode, signals_only, selected_resource, context)


## A .gd opens as a read-only preview, but the FIRST intentional edit unlocks it automatically - no
## "click Edit Events" wall (that extra click is the friction now that .gd is the default format).
## Pure viewing stays protected: Save keeps its own read-only guard, so a casual look + Ctrl+S can
## still never overwrite a file you only opened to look at.
func _unlock_preview_for_edit() -> void:
	if _dock._current_sheet != null and _dock._current_sheet.read_only:
		_dock._preview_glue._on_preview_edit_requested()


## A gesture that would edit a locked function body was made: the strip says why, and for a shipped pack
## file it offers the one door that unlocks the file. The gesture itself is not performed.
func _on_viewport_locked_body_gesture(function_name: String) -> void:
	_dock._show_locked_body(function_name)


func _on_viewport_ace_picker_requested(row_data: EventRowData, lane: String) -> void:
	_unlock_preview_for_edit()
	var locked_function: String = _dock._active_view().locked_function_for_row(row_data, {"kind": "action"})
	if not locked_function.is_empty():
		_on_viewport_locked_body_gesture(locked_function)
		return
	# A branch of a switch: its Add action fills that branch, the way any event's does.
	if row_data != null and row_data.match_case is MatchCase and lane == "action":
		_dock._ace_picker.open("append_action", false, row_data.match_case, {"object_first": true})
		return
	# A function's head draws its own actions, so its Add action fills the step they belong to.
	var event_row: EventRow = _dock._active_view().ace_owner(row_data.source_resource) if row_data != null else null
	if event_row == null and lane == "action" and row_data != null and row_data.source_resource is EventFunction:
		# No step to show beside the head yet: the picker lands on the function, and the action it picks
		# arrives in a blank step put first in the body, in the same edit (see head_step_for_action).
		var head_function: EventFunction = row_data.source_resource as EventFunction
		var view: EventSheetViewport = _dock._active_view()
		if view != null and view._row_builder._function_body_editable(head_function):
			_dock._ace_picker.open("append_action", false, head_function,
				{"head_function": head_function.function_name, "object_first": true})
		return
	if event_row == null:
		return
	match lane:
		"action":
			_dock._ace_picker.open("append_action", false, event_row, {"object_first": true, "at_end": true})
		_:
			_dock._ace_picker.open("append_condition", false, event_row, {"object_first": true, "at_end": true})


## The step a function head's "+ Add action" fills when the function has no step of its own to show
## beside its head yet: a blank event put first in its body (a blank event runs whenever the function
## does), which the picked action makes the head's own action lane. Called inside the undo funnel by
## the action's own edit, so the step and its action are one undo step and a picker closed without a
## pick leaves the body untouched. The function is found by name on the live sheet, because the undo
## funnel replaces resources. Null when the function is gone.
func head_step_for_action(function_name: String) -> EventRow:
	var live: EventFunction = _live_function_named(function_name)
	if live == null:
		return null
	var body: Array = live.events if not live.events.is_empty() or live.rows.is_empty() else live.rows
	var step: EventRow = EventRow.new()
	body.insert(0, step)
	return step


func _live_function_named(function_name: String) -> EventFunction:
	if _dock._current_sheet == null:
		return null
	for candidate: Variant in _dock._current_sheet.functions:
		if candidate is EventFunction and (candidate as EventFunction).function_name == function_name:
			return candidate as EventFunction
	return null


func _on_viewport_ace_edit_requested(row_data: EventRowData, span_index: int, metadata: Dictionary) -> void:
	if row_data == null:
		return
	# A published verb's parameter cell: a parameter belongs to the verb's DEFINITION, so it opens the
	# focused Edit Parameter dialog (that one parameter, or a fresh one) instead of the ACE params editor,
	# which edits a CALL SITE. Checked before the EventRow gate - a verb row carries an EventFunction.
	var verb_kind: String = str(metadata.get("kind", ""))
	if verb_kind in ["verb_param", "verb_param_add"] and row_data.source_resource is EventFunction:
		if verb_kind == "verb_param_add":
			_dock._function_dialog_glue._open_function_dialog_add_param(row_data.source_resource)
		else:
			_dock._function_dialog_glue._open_function_dialog_for_param(
				row_data.source_resource, int(metadata.get("param_index", -1))
			)
		return
	var event_row: EventRow = _dock._active_view().ace_owner(row_data.source_resource)
	if event_row == null:
		return
	# Action-cell comments edit in the comment dialog, not the ACE editor.
	if bool(metadata.get("action_comment", false)):
		var comment_index: int = int(metadata.get("ace_index", -1))
		if comment_index >= 0 and comment_index < event_row.actions.size() and event_row.actions[comment_index] is CommentRow:
			_dock._open_comment_dialog(event_row.actions[comment_index])
			return
	var edit_context: Dictionary = _dock._queries.build_ace_edit_context(event_row, span_index, metadata)
	if edit_context.is_empty():
		return
	var definition: ACEDefinition = edit_context.get("definition", null)
	if definition == null:
		_dock._set_status("Couldn't load this row for editing (its action or condition definition is missing).", true)
		return
	# Triggers always go to the picker (clicking a trigger means "change what fires this event"), as does
	# any ACE with no params to edit - both land in the picker preselected on the current ACE, so the
	# obvious move is to swap it (or re-pick the same one). An ACE WITH params (action/condition) opens
	# the params editor instead, which carries its own "Back" button to this same preselected picker.
	if definition.parameters.is_empty() or str(edit_context.get("mode", "")) == "replace_trigger":
		edit_context["preselect_ace_id"] = definition.id
		_dock._ace_picker.open(str(edit_context.get("mode", "")), false, event_row, edit_context)
		return
	# A comparison row opens in the Compare dialog it was written in, inversion and all, so
	# changing `hp <= 0` into `hp between 1 and 50` is one edit rather than a delete and a re-pick.
	# And a Send row opens in the Send dialog it was written in, so changing "to everyone" into
	# "to the host" is one edit rather than a delete and a re-pick.
	if _opens_send(definition):
		_dock._messages.open_send(edit_context, definition.id, edit_context.get("existing_params", {}))
		return
	if _opens_compare(definition):
		var condition_index: int = int(edit_context.get("ace_index", -1))
		var edited: Variant = event_row.conditions[condition_index] if condition_index >= 0 \
			and condition_index < event_row.conditions.size() else null
		var inverted: bool = edited is ACECondition and (edited as ACECondition).negated
		_dock._compare.open(edit_context, definition.id, edit_context.get("existing_params", {}), inverted)
		return
	_dock._ace_params.open_with_values(definition, edit_context, edit_context.get("existing_params", {}))

# ── ACE params dialog signal handler ────────────────────────────────────────


func _on_ace_params_confirmed(definition: ACEDefinition, values: Dictionary, context: Dictionary) -> void:
	var _here: RefCounted = load("res://addons/eventsheet/editor/said_here.gd").here(_dock, "row")
	_apply_ace_definition(definition, values, context)
	_list_spawn_scene_if_needed(definition, values)
	_add_notifier_if_needed(definition, values)
	# The source string IS the key: editing a globe-marked value orphans every translation of it
	# silently, so offer to move the key in the catalogs the way Rename Everywhere… moves a variable.
	# Nothing pops up in a project with no catalogs - the offer answers false and the edit is done.
	var moved: Dictionary = EventSheetTranslationKeyDialog.renamed_key_in(
		context.get("existing_params", {}) if context.get("existing_params") is Dictionary else {}, values)
	if not moved.is_empty():
		_dock._translation_key_dialog.offer(str(moved.get("old", "")), str(moved.get("new", "")))
	# Shift with Done: reopen the picker in the same append mode so the next
	# condition/action can be added without re-summoning the picker by hand.
	if bool(context.get("chain_add", false)):
		var mode: String = str(context.get("mode", ""))
		var selected_resource: Resource = context.get("selected_resource", null)
		if mode in ["append_condition", "append_action"] and (selected_resource is EventRow or selected_resource is MatchCase):
			_dock._ace_picker.open(mode, false, selected_resource,
				{"object_first": true, "at_end": context.get("at_end", false)})


## An Is On Screen row asks a VisibleOnScreenNotifier2D, so adding the row adds one under the node it asks
## about (when the open scene runs this sheet and the node has none), as one step of the scene's own undo.
## Silent for every other row, and when the scene is not open or does not run the sheet.
func _add_notifier_if_needed(definition: ACEDefinition, values: Dictionary) -> void:
	var notifier_script: GDScript = load("res://addons/eventsheet/editor/dock/on_screen_notifier.gd") as GDScript
	if definition == null or definition.id != notifier_script.ACE_ID:
		return
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return
	var scene_root: Node = EditorInterface.get_edited_scene_root()
	var host: Node = EventSheetTypeCheck.host_in_scene(scene_root, _dock._current_sheet)
	var target: Node = notifier_script.needs_notifier(host, str(values.get(notifier_script.NODE_PARAM, "")))
	if target == null:
		return
	var notifier: Node = notifier_script.add_under(target, scene_root)
	if notifier != null:
		_dock._set_status(EventSheetL10n.translate("Added a VisibleOnScreenNotifier2D under %s for Is On Screen to ask - Ctrl+Z takes it back.") % str(target.name), false)


## A Spawn row naming a scene its spawner does not list yet makes the SCENE say so too: a
## spawner only replicates a copy of a scene it knows, so the row would otherwise compile to a copy
## that appears on this peer and nowhere else. One step of the scene's own undo, beside the row's,
## because the Inspector's *Auto spawn list* is the other editor of that fact - and the dialog's help
## strip said this was coming while the field had focus.
##
## Silent for every other row, and for a Spawn row whose spawner or scene cannot be resolved: the
## decision belongs to EventSheetSceneVerbs, which is what the warning was read from.
func _list_spawn_scene_if_needed(definition: ACEDefinition, values: Dictionary) -> void:
	if definition == null or definition.id != EventSheetSceneVerbs.SPAWN_ACE_ID:
		return
	var pending: Dictionary = EventSheetSceneVerbs.unlisted_spawn_scene(_dock._current_sheet, values)
	if pending.is_empty():
		return
	var written: Dictionary = EventSheetSceneReplication.add_spawnable_scene(
		str(pending.get("scene_path", "")), str(pending.get("spawner_path", "")), str(pending.get("scene", "")))
	if not bool(written.get("ok", false)):
		_dock._set_status(str(written.get("reason", "")), true)
		return
	_dock._set_status(EventSheetL10n.translate("%s may now spawn %s.")
		% [str(pending.get("spawner", "")), str(pending.get("scene", "")).get_file()])


## Batch param edit: every condition/action that appears MORE THAN ONCE across the given
## rows (same provider + ace id + lane) is a batch group - edit its params once, apply to
## every instance. Walks sub-events and group children so "across the selection" means the
## whole selected subtree. Triggers are excluded (they edit through the picker) and so are
## action-cell comments. Static and pure so tests pin the enumeration headless.
static func batch_edit_groups(targets: Array) -> Array:
	var groups: Dictionary = {}
	_collect_batch_targets(targets, groups)
	var result: Array = []
	for key: Variant in groups.keys():
		var group: Dictionary = groups[key]
		if (group.get("targets", []) as Array).size() >= 2:
			result.append(group)
	return result


static func _collect_batch_targets(rows: Array, groups: Dictionary) -> void:
	for entry: Variant in rows:
		if entry is EventGroup:
			_collect_batch_targets((entry as EventGroup).events if not (entry as EventGroup).events.is_empty() else (entry as EventGroup).rows, groups)
			continue
		if not (entry is EventRow):
			continue
		var event_row: EventRow = entry as EventRow
		for condition_index: int in range(event_row.conditions.size()):
			if event_row.conditions[condition_index] is ACECondition:
				_record_batch_target(groups, "condition", event_row.conditions[condition_index], event_row, condition_index)
		for action_index: int in range(event_row.actions.size()):
			if event_row.actions[action_index] is ACEAction:
				_record_batch_target(groups, "action", event_row.actions[action_index], event_row, action_index)
		_collect_batch_targets(event_row.sub_events, groups)


static func _record_batch_target(groups: Dictionary, kind: String, ace: Resource, event_row: EventRow, index: int) -> void:
	var provider_id: String = str(ace.get("provider_id"))
	var ace_id: String = str(ace.get("ace_id"))
	if provider_id.is_empty() or ace_id.is_empty():
		return
	var key: String = "%s|%s|%s" % [kind, provider_id, ace_id]
	if not groups.has(key):
		groups[key] = {"kind": kind, "provider_id": provider_id, "ace_id": ace_id, "targets": []}
	(groups[key].get("targets") as Array).append({"event": event_row, "index": index})


## Select All Matching: every EventRow (walking groups and sub-events) that USES the given
## ACE - as its trigger (resource or baked ids), a condition, or an action. Static and pure
## so tests pin the walk; feeds the multi-select that Replace Object and batch edit act on.
static func matching_event_rows(rows: Array, provider_id: String, ace_id: String) -> Array:
	var matches: Array = []
	for entry: Variant in rows:
		if entry is EventGroup:
			var group: EventGroup = entry as EventGroup
			matches.append_array(matching_event_rows(group.events if not group.events.is_empty() else group.rows, provider_id, ace_id))
			continue
		if not (entry is EventRow):
			continue
		var event_row: EventRow = entry as EventRow
		if _event_uses_ace(event_row, provider_id, ace_id):
			matches.append(event_row)
		matches.append_array(matching_event_rows(event_row.sub_events, provider_id, ace_id))
	return matches


static func _event_uses_ace(event_row: EventRow, provider_id: String, ace_id: String) -> bool:
	if event_row.trigger_provider_id == provider_id and event_row.trigger_id == ace_id:
		return true
	if event_row.trigger is ACECondition and (event_row.trigger as ACECondition).provider_id == provider_id and (event_row.trigger as ACECondition).ace_id == ace_id:
		return true
	for condition: Variant in event_row.conditions:
		if condition is ACECondition and (condition as ACECondition).provider_id == provider_id and (condition as ACECondition).ace_id == ace_id:
			return true
	for action: Variant in event_row.actions:
		if action is ACEAction and (action as ACEAction).provider_id == provider_id and (action as ACEAction).ace_id == ace_id:
			return true
	return false


## Copy by VALUE: params are Strings today, but a container-valued param copied by
## reference would alias the old instance (alive in undo snapshots) with the new one.
static func _duplicated_if_container(value: Variant) -> Variant:
	if value is Array:
		return (value as Array).duplicate(true)
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	return value


## A row whose code calls one of the loose runtime scripts (a free-spot spawn, a retire, a bus mix)
## brings that script into the project the moment the row is applied, the way a pack's
## `@ace_requires` brings its helpers: a project made from addons/ alone holds none of them, and the
## emitted call would name a class that does not exist. Outside the editor (a test) nothing is copied
## unless the project folder is writable, and a script the project already has is never touched.
func _bring_runtime_helpers(definition: ACEDefinition, params: Dictionary) -> void:
	var helpers: GDScript = load("res://addons/eventforge/runtime_helpers.gd")
	var text: String = var_to_str(definition.metadata) + var_to_str(params)
	# A class name the project already uses for a script of its own: copy nothing and leave that script
	# alone. The row is still applied - the sheet is the person's, the emitted call goes to whichever class
	# holds the name and Godot names the line if a function is missing there - and the one sentence says
	# which name is taken, by which file, and what to do.
	var taken: Array[Dictionary] = helpers.clashes(helpers.files_named_in(text))
	if not taken.is_empty():
		_dock._set_status(helpers.clash_message(taken), true)
		return
	var copied: PackedStringArray = helpers.ensure_for_text(text)
	if copied.is_empty():
		return
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		load("res://addons/eventsheet/editor/project_reading.gd").scan_when_over()
	_dock._set_status(EventSheetL10n.translate("Added %s to eventsheet_addons/ - this row calls it.") % ", ".join(copied), false)


## True for an event at the sheet's top, in a group or out of one: not a sub-event and not a function's row.
static func _runs_on_its_own(event_row: EventRow, rows: Array) -> bool:
	for row: Variant in rows:
		if row == event_row:
			return true
		if row is EventGroup:
			var group: EventGroup = row as EventGroup
			if _runs_on_its_own(event_row, group.events) or _runs_on_its_own(event_row, group.rows):
				return true
	return false


## A condition that asks the input event only compiles where there is one: an event with no trigger runs
## every tick, so it is given On Input with the condition, in the same undo step. A sub-event and a
## function's row keep what they stand under.
func _give_input_trigger(event_row: EventRow, definition: ACEDefinition) -> void:
	if event_row.trigger != null or not event_row.trigger_id.is_empty() or not RowSearch.reads_the_event(definition) \
			or not _runs_on_its_own(event_row, _dock._current_sheet.events):
		return
	var on_input: ACEDefinition = _dock._ace_registry.find_definition("Core", "OnInput")
	if on_input == null:
		return
	event_row.trigger = _create_condition_from_definition(on_input, {})
	_bake_trigger_signature(event_row, on_input)


func _apply_ace_definition(definition: ACEDefinition, params: Dictionary, context: Dictionary) -> void:
	if definition == null:
		return
	# A row that may still be taken back brings its scripts once it is kept.
	var must_parse: bool = bool(context.get("must_parse", false))
	if not must_parse:
		_bring_runtime_helpers(definition, params)
	var mode: String = str(context.get("mode", "new_event"))
	context = load(LIVE_ROWS_PATH).live_context(_dock._current_sheet, context)
	if context.is_empty():
		_dock._last_edit_refused = true
		_dock._set_status(EventSheetL10n.translate("Nothing added: the event this was for is no longer in the sheet."), true)
		return
	var selected_resource: Resource = context.get("selected_resource", null)
	var message := {"text": ""}
	# A new condition or action goes under the selected one; `at_end` is a "+ Add" link's or a drop's.
	var places: GDScript = load(INSERT_PLACE_PATH)
	var lane: String = "condition" if mode == "append_condition" else "action" if mode == "append_action" else ""
	var under: int = -1
	if not lane.is_empty() and selected_resource is EventRow and not bool(context.get("at_end", false)):
		under = places.under_selected(_dock, selected_resource as EventRow, lane, context.get("cell", {}))
	var place := {"at": -1}
	last_landed = {}
	_trigger_note = str(context.get("said_after", ""))
	# This lambda runs inside the dock's undo funnel and captures `self` (this helper), so every
	# dock state reference below is written `_dock.` while calls into helper methods stay bare.
	var write: Callable = func() -> bool:
		# A condition that reads the input event is not written where there is no event to read: the script
		# would stop parsing.
		if mode in ["append_condition", "new_sub_condition_event", "replace_condition"] \
				and RowSearch.reads_the_event(definition) and selected_resource is EventRow \
				and not RowSearch.has_the_event(_dock._current_sheet, selected_resource as EventRow,
					mode == "new_sub_condition_event"):
			message["text"] = EventSheetL10n.translate("%s reads the input event, which only an On Input event has. Use Key Is Down or Mouse Button Is Down here, or add it as a new event.") % definition.display_name
			return false
		match mode:
			"new_condition_event":
				var condition_event: EventRow = EventRow.new()
				if definition.ace_type == ACEDefinition.ACEType.TRIGGER:
					condition_event.trigger = _create_condition_from_definition(definition, params)
					_bake_trigger_signature(condition_event, definition)
				else:
					_append_condition_entry(condition_event, definition, params, _context_negated(context))
				var insert_into: Variant = context.get("insert_into", null)
				if insert_into is EventGroup:
					_group_children_array(insert_into as EventGroup).append(condition_event)
				elif insert_into is EventFunction:
					# A published verb's own body. This is the route a "run only when" guard takes: the
					# guard is a CONDITION on an event inside the verb, authored like every other one.
					(insert_into as EventFunction).events.append(condition_event)
				elif insert_into is EventSheetResource:
					EventForgeRowPlace.append(insert_into as EventSheetResource, condition_event)
				else:
					_insert_row_below_selection(condition_event)
				_give_input_trigger(condition_event, definition)
				place["new"] = condition_event
				message["text"] = "Added event."
				return true
			"new_sub_condition_event":
				if selected_resource is EventRow:
					# ── Wrap in Condition… refuses a TRIGGER ──────────────────────────────────
					# This arm also serves the wrap gesture, and the picker lists triggers here
					# because an ordinary sub-event may have one. A wrap may not: the compiler
					# builds a sub-event's `if` out of its CONDITIONS only, so a trigger-headed
					# guard emits no guard at all and the wrapped actions would run unconditionally
					# while the sheet showed them guarded.
					var wrap_targets: Array = context.get("wrap_actions", []) if context.get("wrap_actions") is Array else []
					if not wrap_targets.is_empty() and definition.ace_type == ACEDefinition.ACEType.TRIGGER:
						message["text"] = "Wrap needs a CONDITION - a trigger says when an event starts, not whether these actions run. Pick a condition instead."
						return false
					var child_condition_event: EventRow = EventRow.new()
					if definition.ace_type == ACEDefinition.ACEType.TRIGGER:
						child_condition_event.trigger = _create_condition_from_definition(definition, params)
						_bake_trigger_signature(child_condition_event, definition)
					else:
						_append_condition_entry(child_condition_event, definition, params, _context_negated(context))
					(selected_resource as EventRow).sub_events.append(child_condition_event)
					message["text"] = "Added sub-condition."
					# ── Wrap in Condition… (editor/wrap_unwrap.gd) ────────────────────────────
					# The wrap gesture reuses this arm so the picker filters and titles itself
					# correctly, then re-parents the chosen actions under the fresh guard INSIDE
					# this same undoable edit - which is what makes the whole wrap one undo step.
					if not wrap_targets.is_empty():
						var wrapped: int = EventSheetWrapUnwrap.wrap_actions_into(selected_resource as EventRow, wrap_targets, child_condition_event)
						if wrapped == 0:
							return false
						message["text"] = "Wrapped %d action(s) in a condition." % wrapped
					return true
			"append_condition":
				if selected_resource is EventRow:
					var target_event: EventRow = selected_resource as EventRow
					if _is_looping_condition(definition):
						target_event.pick_filters.append(_create_pick_filter_from_definition(definition, params))
						message["text"] = "Added loop."
						return true
					var condition_entry: ACECondition = _create_condition_from_definition(definition, params, _context_negated(context))
					# Only use the trigger slot when the event has no trigger yet; otherwise
					# append as a normal condition so an existing trigger (e.g. "Every tick")
					# is never overwritten by adding a condition.
					if definition.ace_type == ACEDefinition.ACEType.TRIGGER and target_event.trigger == null and target_event.trigger_id.is_empty():
						target_event.trigger = condition_entry
						_bake_trigger_signature(target_event, definition)
					else:
						place["at"] = places.put(target_event.conditions, condition_entry, under)
					_give_input_trigger(target_event, definition)
					message["text"] = "Added condition."
					return true
			"append_action":
				if selected_resource is EventFunction and context.has("head_function"):
					var head_step: EventRow = head_step_for_action(str(context["head_function"]))
					if head_step == null:
						return false
					head_step.actions.append(_create_action_from_definition(definition, params))
					message["text"] = "Added action."
					return true
				if selected_resource is EventRow:
					var action_entry: ACEAction = _create_action_from_definition(definition, params)
					place["at"] = places.put((selected_resource as EventRow).actions, action_entry, under)
					message["text"] = "Added action."
					return true
				if selected_resource is MatchCase:
					EventSheetStructRowDialogs.append_case_action(selected_resource as MatchCase,
						_create_action_from_definition(definition, params))
					message["text"] = "Added action."
					return true
			"replace_trigger":
				if selected_resource is EventRow:
					(selected_resource as EventRow).trigger = _create_condition_from_definition(definition, params)
					_bake_trigger_signature(selected_resource as EventRow, definition)
					message["text"] = "Updated trigger."
					return true
			"replace_condition":
				if selected_resource is EventRow:
					var replace_row: EventRow = selected_resource as EventRow
					var condition_index: int = int(context.get("ace_index", -1))
					if condition_index >= 0 and condition_index < replace_row.conditions.size():
						# A LOOPING condition returns a collection, not a bool, so it can never stand
						# in an if-term: replacing a condition cell with one drops the old condition
						# and lands a pick filter instead, exactly as the append route does. Without
						# this the collection compiled into the `if` and the sheet stopped parsing
						# ("Identifier \"line\" not declared"), while the row still LOOKED right.
						if _is_looping_condition(definition):
							replace_row.conditions.remove_at(condition_index)
							replace_row.pick_filters.append(_create_pick_filter_from_definition(definition, params))
							message["text"] = "Replaced condition with a loop."
							return true
						var edited_condition: ACECondition = _create_condition_from_definition(definition, params, _context_negated(context))
						_carry_notes(replace_row.conditions[condition_index], edited_condition)
						_keep_legacy_template(replace_row.conditions[condition_index], edited_condition)
						keep_lifted_clock(replace_row.conditions[condition_index], edited_condition, replace_row)
						replace_row.conditions[condition_index] = edited_condition
						message["text"] = "Updated condition."
						return true
			"replace_action":
				if selected_resource is EventRow:
					var action_index: int = int(context.get("ace_index", -1))
					if action_index >= 0 and action_index < (selected_resource as EventRow).actions.size():
						var edited_action: ACEAction = _create_action_from_definition(definition, params)
						var replaced_action: Variant = (selected_resource as EventRow).actions[action_index]
						_carry_notes(replaced_action, edited_action)
						_keep_legacy_template(replaced_action, edited_action)
						_keep_value_layouts(replaced_action, edited_action)
						(selected_resource as EventRow).actions[action_index] = edited_action
						message["text"] = "Updated action."
						return true
			"batch_edit_params":
				# One dialog, every matching instance: each target slot is re-verified at apply
				# time (same lane, index still in range, same provider + ace id) so a slot that
				# changed since the menu opened is skipped, never corrupted. Fresh resources per
				# slot: stateful conditions each bake their own {uid}. All inside THIS one funnel
				# call, so the whole sweep is a single undo step.
				var kind: String = str(context.get("batch_kind", "action"))
				# A looping condition lives in the pick lane, never in `conditions`, so there is no
				# matching slot to sweep - and building one here would put a collection where an
				# if-term belongs. Refuse the whole batch rather than write a row that cannot compile.
				if kind == "condition" and _is_looping_condition(definition):
					return false
				var applied: int = 0
				for target: Variant in context.get("batch_targets", []):
					if not (target is Dictionary):
						continue
					var target_event: EventRow = (target as Dictionary).get("event", null) as EventRow
					var slot_index: int = int((target as Dictionary).get("index", -1))
					if target_event == null or slot_index < 0:
						continue
					var lane_array: Array = target_event.conditions if kind == "condition" else target_event.actions
					if slot_index >= lane_array.size():
						continue
					var existing: Resource = lane_array[slot_index]
					if existing == null or str(existing.get("provider_id")) != definition.provider_id or str(existing.get("ace_id")) != definition.id:
						continue
					var fresh: Resource
					if kind == "condition":
						fresh = _create_condition_from_definition(definition, params)
					else:
						fresh = _create_action_from_definition(definition, params)
					# Per-param apply: keys left unchecked in the dialog keep each instance's
					# OWN value - only the checked ones take the dialog's value. An absent
					# list means apply everything (the original whole-dialog behavior).
					if context.has("batch_apply_params"):
						var apply_keys: Array = context.get("batch_apply_params", [])
						var existing_params: Dictionary = existing.get("params")
						var fresh_params: Dictionary = fresh.get("params")
						for param_key: Variant in fresh_params.keys():
							if not apply_keys.has(str(param_key)) and existing_params.has(param_key):
								fresh_params[param_key] = _duplicated_if_container(existing_params[param_key])
					_keep_legacy_template(existing, fresh)
					if fresh is ACECondition:
						keep_lifted_clock(existing, fresh as ACECondition, target_event)
					lane_array[slot_index] = fresh
					applied += 1
				if applied > 0:
					var noun: String = "condition" if kind == "condition" else "action"
					message["text"] = "Updated %d matching %s%s." % [applied, noun, "" if applied == 1 else "s"]
					return true
			_:
				var event_row: EventRow = EventRow.new()
				if definition.ace_type == ACEDefinition.ACEType.TRIGGER:
					event_row.trigger = _create_condition_from_definition(definition, params)
					_bake_trigger_signature(event_row, definition)
				elif definition.ace_type == ACEDefinition.ACEType.CONDITION:
					_append_condition_entry(event_row, definition, params, _context_negated(context))
				elif definition.ace_type == ACEDefinition.ACEType.ACTION:
					event_row.actions.append(_create_action_from_definition(definition, params))
				_insert_row_below_selection(event_row)
				_give_input_trigger(event_row, definition)
				place["new"] = event_row
				message["text"] = "Added event."
				return true
		return false
	if must_parse:
		_dock._next_edit_check = func(before: EventSheetResource) -> String:
			return load(PARSE_GUARD_PATH).refusal(before, _dock._current_sheet, definition, params)
	var changed: bool = _dock._perform_undoable_sheet_edit("Apply Cell Edit", func() -> bool:
		if not bool(write.call()):
			return false
		# A Set/Is Group Active row naming a group that cannot be switched yet turns its switch on
		# here, inside the same edit, so the row works the moment it is written and one Ctrl+Z
		# takes back both.
		var switched: EventGroup = EventSheetGroupFacts.switch_on_picked(_dock._current_sheet,
			str(definition.metadata.get("codegen_template", "")), params)
		if switched != null:
			message["text"] = "%s %s" % [str(message["text"]),
				EventSheetL10n.translate("%s can now be switched at runtime.") % switched.display_name()]
		return true
	)
	if not changed and not _dock._last_edit_refused and not str(message.get("text", "")).strip_edges().is_empty():
		# A refusal that set a reason says it out loud: an apply that quietly does nothing is the
		# one outcome the author cannot act on.
		_dock._set_status(str(message["text"]), true)
	if changed:
		if int(place["at"]) >= 0:
			last_landed = places.landed(_dock, (selected_resource as EventRow).event_uid, lane, int(place["at"]))
			if under >= 0:
				places.select(_dock, last_landed)
		elif place.has("new"):
			last_landed = places.first_of(_dock, place["new"])
		_dock._mark_dirty(("%s %s" % [message.get("text", "Applied."), _trigger_note]).strip_edges())
		if must_parse:
			_bring_runtime_helpers(definition, params)
		# Every successful apply is the user choosing this verb - the counter feeds the ghost
		# row's suggestion chips and the quick-add ranking's learned tie-break.
		EventSheetAceUsageStats.record(definition.provider_id, definition.id)
		# A line the reader TYPED landed as this row: the help strip says so once, for the event it landed on.
		if not str(context.get("from_code", "")).is_empty() and selected_resource is EventRow:
			_dock._idea_strip.note_receipt((selected_resource as EventRow).event_uid, definition, str(context["from_code"]))


## "Keep as a GDScript line": a typed line no row writes lands as the block a pasted line becomes -
## an in-flow GDScript line in the event it was typed for - or replaces the action it was typed over.
## One undo step. Only an event takes it; anywhere else the picker never offers it.
func _on_gdscript_line_kept(line: String, context: Dictionary) -> void:
	var target: Variant = load(LIVE_ROWS_PATH).live_context(_dock._current_sheet, context).get("selected_resource", null)
	if not (target is EventRow) or line.strip_edges().is_empty():
		_dock._set_status(EventSheetL10n.translate("Select an event first - a GDScript line runs inside it."), true)
		return
	var replace_index: int = int(context.get("ace_index", -1)) if str(context.get("mode", "")) == "replace_action" else -1
	if bool(context.get("must_parse", false)):
		_dock._next_edit_check = func(before: EventSheetResource) -> String:
			return load(PARSE_GUARD_PATH).refusal(before, _dock._current_sheet, null, {"line": line.strip_edges()})
	var places: GDScript = load(INSERT_PLACE_PATH)
	var under: int = places.under_selected(_dock, target as EventRow, "action") if replace_index < 0 else -1
	var place := {"at": -1}
	var changed: bool = _dock._perform_undoable_sheet_edit("Keep as GDScript", func() -> bool:
		var live: EventRow = target as EventRow
		var kept: RawCodeRow = RawCodeRow.new()
		kept.code = line.strip_edges()
		if replace_index >= 0 and replace_index < live.actions.size():
			live.actions[replace_index] = kept
		else:
			place["at"] = places.put(live.actions, kept, under)
		return true)
	if changed:
		if under >= 0:
			places.select(_dock, places.landed(_dock, (target as EventRow).event_uid, "action", int(place["at"])))
		_dock._mark_dirty(EventSheetL10n.translate("Kept the line as GDScript."))


## A BLANK event, made where the Add event dialog was opened. A blank event is a real event
## with no condition of its own, which in an event sheet means it runs every tick - so nothing is
## stamped onto the row (no trigger, no conditions) and the compiler reads the blank for what it is.
## Inserted by the same routes a conditioned new event takes, so undo and placement are identical.
func add_blank_event(context: Dictionary) -> void:
	var insert_into: Variant = context.get("insert_into", null)
	var changed: bool = _dock._perform_undoable_sheet_edit("Add Blank Event", func() -> bool:
		var blank_event: EventRow = EventRow.new()
		if insert_into is EventGroup:
			_group_children_array(insert_into as EventGroup).append(blank_event)
		elif insert_into is EventFunction:
			(insert_into as EventFunction).events.append(blank_event)
		elif insert_into is EventSheetResource:
			EventForgeRowPlace.append(insert_into as EventSheetResource, blank_event)
		else:
			_insert_row_below_selection(blank_event)
		return true)
	if changed:
		_dock._mark_dirty("Added an event that runs every frame.")


## Bakes a trigger definition's identity + argument signature onto the event row, so the
## compiler can group it, generate a connectable handler (`func _on_<signal>(args)`), and
## emit the `_ready` connection - all without registry access at compile time. Fixes the
## gap where picker-created trigger events never set trigger_id and silently skipped
## compilation. Mirrors codegen_template baking on conditions/actions.
func _bake_trigger_signature(event_row: EventRow, definition: ACEDefinition) -> void:
	if event_row == null or definition == null or definition.ace_type != ACEDefinition.ACEType.TRIGGER:
		return
	var was: String = EventSheetTriggerResolver.get_trigger_key(event_row)
	event_row.trigger_provider_id = definition.provider_id
	event_row.trigger_id = definition.id
	# A handler placed now connects the way a person types it ($Name) when its source is a plain node path.
	event_row.connect_short = true
	event_row.readable_handler_name = true
	# Bus triggers: autoload providers connect by singleton name (project-wide signals).
	if _dock._autoload_provider_names.has(definition.provider_id):
		event_row.trigger_source_path = "autoload:%s" % str(_dock._autoload_provider_names[definition.provider_id])
	# A signal picked off one of the project's OWN scripts carries the object that emits it - a node
	# of the open scene, or an Autoload - so the connection written in `_ready` names that object
	# rather than the sheet itself. The same field a lifted trigger fills, filled the same way.
	var emitter: String = str(definition.metadata.get(ACEPickerDialog.SIGNAL_SOURCE_META, ""))
	if not emitter.is_empty():
		event_row.trigger_source_path = emitter
	# trigger_args is the handler's ARGUMENT LIST - what the engine hands the function, which the row
	# shows as payload chips beside the trigger. A slot the trigger's own SENTENCE fills is not one of
	# those: "On collision with {group}" asks the author for a group, and baking it in here made a
	# picked "On overlap with enemies" row draw `group` as though the engine handed it over. So a
	# parameter the sentence names is left out, derived from the descriptor rather than listed - a
	# trigger that grows a field tomorrow is right the day it ships.
	var sentence: String = ""
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor(definition.provider_id, definition.id)
	if descriptor != null:
		sentence = descriptor.get_display_text()
	var parts: PackedStringArray = PackedStringArray()
	for parameter in definition.parameters:
		if not (parameter is Dictionary):
			continue
		var param_id: String = str((parameter as Dictionary).get("id", ""))
		if param_id.is_empty() or sentence.contains("{%s}" % param_id):
			continue
		var param_type: int = int((parameter as Dictionary).get("type", TYPE_NIL))
		parts.append(param_id if param_type == TYPE_NIL else "%s: %s" % [param_id, type_string(param_type)])
	event_row.trigger_args = ", ".join(parts)
	# Another trigger than the one the row was read with: what the file said about that one goes with it.
	if was != EventSheetTriggerResolver.get_trigger_key(event_row):
		(load(EventSheetCompiler.SCENE_WIRING_PATH) as GDScript).forget(event_row)
	# A touch heard on a node beside this one says whether what arrived is this one.
	var only_self: String = load(TRIGGER_VALUES_PATH).ask_for_this_node(event_row, definition, _dock._current_sheet,
		_dock._find_definition("Core", "CompareVar"), _create_condition_from_definition)
	if not only_self.is_empty():
		_trigger_note = only_self
	# The trigger's VALUES must reach the compiler too: the resolver's On Signal arm reads
	# event.trigger_params (signal_name / args), not the trigger condition resource - without
	# this copy a picker-authored On Signal connected to a dummy "eventforge_signal" and the
	# user's handler never fired. Baked for every trigger; non-signal arms simply ignore it.
	event_row.trigger_params = event_row.trigger.params.duplicate(true) if event_row.trigger != null else {}
	# On Language Changed compiles to the _notification virtual, which the engine
	# calls for EVERY notification - so applying the trigger auto-adds its gate
	# condition (visible in the sheet, deletable, round-trips as a plain condition).
	if definition.id == "OnLocaleChanged" and event_row.conditions.is_empty():
		var gate: ACECondition = ACECondition.new()
		gate.provider_id = "Core"
		gate.ace_id = "IsLocaleChangeNotification"
		gate.codegen_template = "what == NOTIFICATION_TRANSLATION_CHANGED"
		event_row.conditions.append(gate)
	# On The Last One Destroyed is the scene tree's node_removed signal, which fires for every node
	# anywhere in the game - so which crowd the event is about, and the fact that this was its LAST
	# member, are a condition under it, added here for the same reason the language gate is: visible
	# in the sheet, editable, deletable, and a plain condition on disk. The crowd rides across from
	# the trigger's own field rather than being asked for twice.
	if definition.id == CROWD_ACES.LAST_REMOVED_TRIGGER_ID and event_row.conditions.is_empty():
		var crowd_gate: ACECondition = ACECondition.new()
		crowd_gate.provider_id = "Core"
		crowd_gate.ace_id = CROWD_ACES.LAST_REMOVED_GATE_ID
		crowd_gate.codegen_template = CROWD_ACES.LAST_REMOVED_GATE_TEMPLATE
		crowd_gate.params = {
			"crowd": str(event_row.trigger_params.get("crowd", "\"enemies\"")),
			CROWD_ACES.REMOVED_NODE_ARGUMENT: CROWD_ACES.REMOVED_NODE_ARGUMENT
		}
		event_row.conditions.append(crowd_gate)
	# On Node Joins Group / On Node Leaves Group are the scene tree's own node-added and node-removed
	# signals, which fire for every node anywhere in the game - so WHICH group the event is about is a
	# condition under it, added here for the same reason the crowd gate is: visible in the sheet,
	# editable, deletable, and a plain `if` on disk. The condition is the SHIPPED Is In Group row, not
	# a new one: `{target}.is_in_group({group})` is a question this vocabulary already had, and the
	# group rides across from the trigger's own field rather than being asked for twice.
	#
	# AND THE FIREHOSE GETS NO GATE. A trigger set to Any group means every node entering or leaving
	# the world, which is a body with nothing in front of it - so nothing is added, and the event says
	# exactly what it does.
	if GROUP_ARRIVAL_ACES.is_arrival_trigger(definition.id) and event_row.conditions.is_empty():
		var watched_group: String = str(event_row.trigger_params.get(GROUP_ARRIVAL_ACES.GROUP_PARAM, ""))
		if not GROUP_ARRIVAL_ACES.is_any_group(watched_group):
			var arrival_gate: ACECondition = ACECondition.new()
			arrival_gate.provider_id = "Core"
			arrival_gate.ace_id = GROUP_ARRIVAL_ACES.GATE_ACE_ID
			arrival_gate.codegen_template = GROUP_ARRIVAL_ACES.GATE_TEMPLATE
			arrival_gate.params = {
				"target": GROUP_ARRIVAL_ACES.ARRIVING_NODE_ARGUMENT,
				GROUP_ARRIVAL_ACES.GROUP_PARAM: watched_group
			}
			event_row.conditions.append(arrival_gate)
	# An EDGE trigger is a moment of a callback something else already owns - landing is a moment of
	# the physics step, a first overlap a moment of the arrival signal - so the trigger says which
	# callback the event lives in and the gate under it says which moment it answers. Added here for
	# the same reason the language gate is: visible in the sheet, editable, deletable, and a plain
	# condition on disk. Built through the ordinary create-from-definition step, so the floor gates'
	# memory is baked with a fresh uid exactly as any other stateful condition's is.
	#
	# AND IT GOES FIRST, wherever the event already had questions. The floor gates read a memory of
	# last step's footing and update it in the same call, so the call has to happen on EVERY step -
	# and a sheet's conditions compile to the terms of one `and` chain, which GDScript short-circuits.
	# Behind a question that is false the gate is simply not evaluated, the memory is not brought up
	# to date, and the first step the question in front of it goes true reports a landing that never
	# happened. Leading the chain, nothing can skip it. (Moving it back down the row by hand puts that
	# back: it is an ordinary condition, and the order of a row's questions is the author's.)
	var edge_gate_id: String = COLLISION_EDGES.gate_for(definition.id)
	if not edge_gate_id.is_empty() and not _has_condition(event_row, edge_gate_id):
		var edge_gate_definition: ACEDefinition = _dock._find_definition(definition.provider_id, edge_gate_id)
		if edge_gate_definition != null:
			event_row.conditions.insert(0, _create_condition_from_definition(edge_gate_definition, {}))
	# On Animation Frame is the SPRITE's frame_changed signal, which fires for every frame of
	# every clip - so which frame the event answers is a condition under it, added here for the same
	# reason the language gate is: visible in the sheet, editable, deletable, and a plain condition on
	# disk. The sprite the trigger listens to is the sprite the question is asked of, so the target
	# rides across from the trigger's own source rather than being asked for twice.
	if definition.id == "OnAnimationFrame" and event_row.conditions.is_empty():
		var frame_gate: ACECondition = ACECondition.new()
		frame_gate.provider_id = "Core"
		frame_gate.ace_id = "SpriteAnimationFrameIs"
		frame_gate.codegen_template = "{target.}animation == {animation} and {target.}frame == {frame}"
		frame_gate.params = {
			"animation": str(event_row.trigger_params.get("animation", "\"attack\"")),
			"frame": str(event_row.trigger_params.get("frame", "0")),
			"target": _emitter_reference(event_row)
		}
		event_row.conditions.append(frame_gate)
	# On Animation Reached Marker is the PLAYER's mixer_updated signal, which fires on every frame
	# the player is stepped - so which crossing the event answers is a condition under it, for the
	# same reasons as above. The crossing question is the edge one (true on the one frame the play
	# head passes the moment), because a trigger is a moment and the shipped Reached Marker row
	# stays true for the rest of the clip.
	if definition.id == "OnAnimationReachedMarker" and event_row.conditions.is_empty():
		var marker_definition: ACEDefinition = _dock._find_definition("Core", "AnimationJustPastMarker")
		if marker_definition != null:
			var marker_gate: ACECondition = _create_condition_from_definition(marker_definition, {})
			marker_gate.params["animation"] = str(event_row.trigger_params.get("animation", "\"attack\""))
			marker_gate.params["marker"] = str(event_row.trigger_params.get("marker", "\"impact\""))
			marker_gate.params["target"] = _emitter_reference(event_row)
			event_row.conditions.append(marker_gate)


## The node a trigger is heard on, as a gate under it writes it: `$"../Sprite"`, `%Name`, "" for the
## sheet's own node. A bare path in a target field is a script Godot cannot load.
func _emitter_reference(event_row: EventRow) -> String:
	return load(NODE_REFERENCE_PATH).of_source(event_row.trigger_source_path)


## True when this event already asks one particular question. What keeps an auto-added gate from
## being added twice to a row that has one, whichever route the trigger arrived by.
func _has_condition(event_row: EventRow, ace_id: String) -> bool:
	for entry: Variant in event_row.conditions:
		if entry is ACECondition and (entry as ACECondition).ace_id == ace_id:
			return true
	return false


## Bakes the trigger signature onto event_row FROM its already-built trigger condition -
## the drag-drop and paste paths hand an ACECondition around WITHOUT its definition, and
## the compiler keys emission on the BAKED trigger_id (an unbaked trigger made the whole
## event silently vanish from generated code). Looks the definition back up by identity
## and runs the same bake as picker authoring; with no definition (an uninstalled pack)
## it bakes identity + params directly so the event still compiles.
func bake_trigger_from_condition(event_row: EventRow) -> void:
	if event_row == null or not (event_row.trigger is ACECondition):
		return
	var trigger_condition: ACECondition = event_row.trigger as ACECondition
	var definition: ACEDefinition = _dock._find_definition(trigger_condition.provider_id, trigger_condition.ace_id)
	if definition != null and definition.ace_type == ACEDefinition.ACEType.TRIGGER:
		_bake_trigger_signature(event_row, definition)
		return
	event_row.trigger_provider_id = trigger_condition.provider_id
	event_row.trigger_id = trigger_condition.ace_id
	event_row.trigger_params = trigger_condition.params.duplicate(true)


## The mirror: a trigger REMOVED from an event (dragged away) must clear the baked fields
## too, or the compiler keeps firing the phantom trigger the editor no longer shows.
func clear_baked_trigger(event_row: EventRow) -> void:
	if event_row == null:
		return
	event_row.trigger_provider_id = ""
	event_row.trigger_id = ""
	event_row.trigger_args = ""
	event_row.trigger_params = {}
	event_row.trigger_source_path = ""
	(load(EventSheetCompiler.SCENE_WIRING_PATH) as GDScript).forget(event_row)


## Routes a picked condition into the event: a LOOPING condition (@ace_looping) lands as a
## pick filter (the event's actions run once per returned item), a plain one as an if-condition.
func _append_condition_entry(event_row: EventRow, definition: ACEDefinition, params: Dictionary,
		negated: bool = false) -> void:
	if _is_looping_condition(definition):
		event_row.pick_filters.append(_create_pick_filter_from_definition(definition, params))
	else:
		event_row.conditions.append(_create_condition_from_definition(definition, params, negated))


## The Invert tick a Compare dialog confirmed with. Absent for every other route, and absent means
## uninverted - never "keep whatever was there", because a params dialog that cannot show the tick
## must not silently carry one.
static func _context_negated(context: Dictionary) -> bool:
	return bool(context.get("negated", false))


func _is_looping_condition(definition: ACEDefinition) -> bool:
	return definition != null and definition.ace_type == ACEDefinition.ACEType.CONDITION and bool(definition.metadata.get("looping", false))


## A looping condition compiles through the existing pick machinery: the definition's call
## template with the dialog's params baked in becomes the loop's collection expression, and
## the annotation's iterator name scopes the loop variable. Everything downstream (the for
## emission, the pick lane UI, frame-spreading, round-trip lift) comes for free.
func _create_pick_filter_from_definition(definition: ACEDefinition, params: Dictionary) -> PickFilter:
	var pick: PickFilter = PickFilter.for_new_row()
	var resolved: Dictionary = _resolve_definition_params(definition, params)
	# A drain loop: the row's list field is the collection, its name field the local each item arrives
	# in, and a typed array gives that local its element type (`var scene: PackedScene = queue.pop_front()`).
	var drain: String = str(definition.metadata.get("looping_drain", ""))
	if not drain.is_empty():
		pick.collection_kind = PickFilter.CollectionKind.DRAIN_FRONT if drain == "front" else PickFilter.CollectionKind.DRAIN_BACK
		pick.collection_value = str(resolved.get("var_name", "")).strip_edges()
		var drained_name: String = str(resolved.get("name", "")).strip_edges()
		pick.iterator_name = drained_name if drained_name.is_valid_identifier() else "item"
		pick.iterator_type = EventSheetArrayTypes.list_element_type(_dock._current_sheet, pick.collection_value)
		return pick
	pick.collection_kind = PickFilter.CollectionKind.EXPRESSION
	pick.collection_value = build_looping_collection(definition, resolved)
	pick.iterator_name = str(definition.metadata.get("looping_iterator", "item"))
	return pick


## The final collection expression for a looping condition: the baked call template with
## every {param} token substituted. Static and pure, so tests pin it headless.
static func build_looping_collection(definition: ACEDefinition, resolved_params: Dictionary) -> String:
	var explicit: String = str(definition.metadata.get("codegen_template", ""))
	var template: String = explicit if not explicit.strip_edges().is_empty() else definition.instance_backed_template()
	for key: Variant in resolved_params.keys():
		template = template.replace("{%s}" % str(key), str(resolved_params[key]))
	return template


## Inverted by the Compare dialog's Invert tick (`negated`), or by a search that said the row with "not".
func _create_condition_from_definition(definition: ACEDefinition, params: Dictionary, negated: bool = false) -> ACECondition:
	var condition: ACECondition = ACECondition.new()
	condition.provider_id = definition.provider_id
	condition.ace_id = definition.id
	condition.negated = negated or definition.metadata.has(RowSearch.INVERTED_META)
	condition.params = _resolve_definition_params(definition, params)
	# A row placed now writes a plain number where the template only guards it (`>= 2.0`, not
	# `>= maxf(2.0, 0.001)`). The compiler decides from the value each time it writes the line. A row read
	# from a file keeps writing the line the file had until it is edited here and this builds its replacement.
	condition.folds_literals = true
	# A denial placed now is written `not level_over` when it can be, not `not (level_over)`.
	condition.plain_negation = true
	# Bake the custom/addon codegen template so the ACE compiles standalone.
	condition.codegen_template = _baked_template_for(definition)
	# And the reading beside it, for the same reason: a row must still say what it was written as
	# when the vocabulary it came from is no longer installed.
	condition.display_text = baked_reading_for(definition)
	# Stateful conditions (Every X Seconds…): bake a fresh uid into the member/prelude/
	# on-true/template so every applied instance owns its own state.
	var member_template: String = str(definition.metadata.get("member_template", ""))
	if not member_template.is_empty():
		var stateful_uid: String = _dock._fresh_uid_token()
		condition.member_declaration = member_template.replace("{uid}", stateful_uid)
		condition.codegen_prelude = str(definition.metadata.get("codegen_prelude", "")).replace("{uid}", stateful_uid)
		condition.codegen_on_true = str(definition.metadata.get("codegen_on_true", "")).replace("{uid}", stateful_uid)
		condition.codegen_on_exit = str(definition.metadata.get("codegen_on_exit", "")).replace("{uid}", stateful_uid)
		condition.codegen_template = condition.codegen_template.replace("{uid}", stateful_uid)
	# Edge gates (Trigger Once style, descriptor .evaluated_last()): the compiler hoists the term to the
	# end of the chain so any condition-cell position works. Baked so the flag rides the saved sheet.
	condition.evaluate_last = bool(definition.metadata.get("evaluate_last", false))
	return condition


func _create_action_from_definition(definition: ACEDefinition, params: Dictionary) -> ACEAction:
	var action: ACEAction = ACEAction.new()
	action.provider_id = definition.provider_id
	action.ace_id = definition.id
	action.params = _resolve_definition_params(definition, params)
	action.folds_literals = true
	# Bake the custom/addon codegen template so the ACE compiles standalone.
	action.codegen_template = _baked_template_for(definition)
	# A pop into a local over a typed list (`Array[Vector2i]`) types the local, so the type check and
	# autocomplete know what it is. Only a row made on the sheet gets the type; a hand-written untyped pop
	# keeps its own spelling when it is opened.
	if definition.provider_id == "Core" and EventForgeStackLift.POP_ACE_IDS.values().has(definition.id):
		action.codegen_template = EventForgeStackLift.typed_template(action.codegen_template,
			EventSheetArrayTypes.list_element_type(_dock._current_sheet, str(action.params.get("var_name", ""))))
	# And the reading beside it, for the same reason: a row must still say what it was written as
	# when the vocabulary it came from is no longer installed.
	action.display_text = baked_reading_for(definition)
	# A Building row dropped into a TOOL sheet owns what it builds: the lines that give the node the scene
	# being edited as its owner, and the mark a rebuild finds it by, become part of the row, and a node it
	# builds goes under that scene in the editor and under the running scene in the game. In a game sheet
	# the row is untouched and writes only what it always did. This comes before the uid is baked because
	# the tool form adds a local named with it.
	var sheet: EventSheetResource = _dock._current_sheet
	if sheet != null and sheet.tool_mode and _building().is_tool_aware(action.ace_id, action.codegen_template):
		action.codegen_template = _building().tool_form(action.codegen_template)
		action.params = _building().tool_params(action.params)
	# Multi-statement action templates declare locals - bake a fresh uid per instance.
	if action.codegen_template.contains("{uid}"):
		action.codegen_template = action.codegen_template.replace("{uid}", _dock._fresh_uid_token())
	return action


## The Building module, loaded by path so the first open does not compile it.
static func _building() -> GDScript:
	return load(BUILDING_ACES_PATH)


## The codegen template baked onto applied ACEs. Explicit @ace_codegen_template wins; addon
## METHODS without one become **instance-backed**: the call targets a per-provider member
## (`__eventsheet_provider_<Class>.method({args})`) that the compiler declares as a plain
## owned instance of the addon class - so template-less addon ACEs compile and run in
## exported games with zero EventForge dependency (the addon script ships like any class).
func _baked_template_for(definition: ACEDefinition) -> String:
	var explicit: String = str(definition.metadata.get("codegen_template", ""))
	if not explicit.strip_edges().is_empty():
		return explicit
	# The owned-instance synthesis lives ON the definition so the picker and expression
	# previews show exactly what this bake produces.
	return definition.instance_backed_template()


## The reading baked onto an applied ACE: the definition's display TEMPLATE, slots and all, or its
## display name when it has no template. Never the filled-in sentence - a stored sentence would stop
## following the row the first time a parameter was edited, and the whole point of storing it is that
## it stays true. Static and pure, so the canvas and the tests read it the same way.
static func baked_reading_for(definition: ACEDefinition) -> String:
	if definition == null:
		return ""
	var template: String = str(definition.metadata.get("display_template", "")).strip_edges()
	return template if not template.is_empty() else definition.display_name


## The note a row wears (and the spacing the file wrote it with) goes on to the row that replaces it, so
## editing a condition's or an action's values does not drop what was written beside it.
static func _carry_notes(previous: Variant, replacement: Resource) -> void:
	if previous == null or replacement == null or not (previous is ACEAction or previous is ACECondition):
		return
	replacement.set("comment", (previous as Resource).get("comment"))
	replacement.set("comment_marker", (previous as Resource).get("comment_marker"))
	if previous is ACEAction and replacement is ACEAction:
		(replacement as ACEAction).note_above = (previous as ACEAction).note_above
		(replacement as ACEAction).note_above_marker = (previous as ACEAction).note_above_marker


## A row placed while a script's functions were called on a hidden copy of it keeps that call when it is
## edited. Its template is baked on the row and compiles as it always did; re-baking it from today's
## definition would swap the hidden copy for the instance the row now names, which is a different
## object holding different state - nothing a user placed may change meaning under an edit. The
## parameter that names the node or instance has no place in the old call, so it is left off the row.
static func _keep_legacy_template(previous: Variant, replacement: Resource) -> void:
	if previous == null or replacement == null or not (previous is ACEAction or previous is ACECondition):
		return
	var old_template: String = str((previous as Resource).get("codegen_template"))
	var new_template: String = str(replacement.get("codegen_template"))
	# The two shapes a script's rows used to bake to: a call on a hidden copy, and `{target.}`, the optional
	# target a "Your classes" row wrote, which with no node named called the sheet's own node.
	var legacy: bool = false
	for marker: String in [LEGACY_INSTANCE_PREFIX, "{target.}"]:
		if old_template.contains(marker) and not new_template.contains(marker):
			legacy = true
	if not legacy:
		return
	replacement.set("codegen_template", old_template)
	var edited: Dictionary = replacement.get("params")
	for aim: String in ["target", "resource", "object"]:
		if not old_template.contains("{%s}" % aim) and not old_template.contains("{%s.}" % aim):
			edited.erase(aim)


## The lines a value was written over go on to the row that replaces its action: a value the window
## handed back with line breaks inside its brackets is read as the one line it says plus the layout it was
## typed with, and a value left as it was keeps the layout the file had.
static func _keep_value_layouts(previous: Variant, replacement: ACEAction) -> void:
	if replacement == null:
		return
	# The lines a whole call was written over go on with it; they are written only while the row still writes
	# the statement they were kept for.
	if previous is ACEAction and (previous as ACEAction).written_params.has(EventForgeValueLines.STATEMENT):
		replacement.written_params[EventForgeValueLines.STATEMENT] = (previous as ACEAction).written_params[EventForgeValueLines.STATEMENT]
	for param_id: Variant in replacement.params.keys():
		var value: Variant = replacement.params[param_id]
		if not (value is String):
			continue
		var layout: Dictionary = {}
		if previous is ACEAction and (previous as ACEAction).written_params.has(param_id):
			layout = (previous as ACEAction).written_params[param_id]
		if not layout.is_empty() and (value == str(layout.get("written", "")) or value == str(layout.get("one_line", ""))):
			# Left as it was: the value reads on one line again and the file's layout goes on with it.
			replacement.params[param_id] = layout["one_line"]
			replacement.written_params[param_id] = layout
		elif (value as String).strip_edges().contains("\n"):
			# Edited with its line breaks: the text is the layout, written as typed. The line breaks that
			# the old layout kept right inside a bracket stay only when the value sat inside one.
			var typed: String = str(value) if not layout.is_empty() and str(layout.get("written", "")) != str(layout.get("written", "")).strip_edges() \
				else str(value).strip_edges()
			var settled: Dictionary = EventForgeValueLines.settle(typed)
			if not settled.is_empty():
				replacement.params[param_id] = settled["one_line"]
				replacement.written_params[param_id] = settled["layout"]


func _resolve_definition_params(definition: ACEDefinition, row_params: Dictionary) -> Dictionary:
	return _dock._param_resolver.resolve_all(definition, row_params if row_params != null else {})


func _insert_row_below_selection(row_resource: Resource, explicit_selected_resource: Resource = null) -> void:
	_insert_row_at_selection(row_resource, explicit_selected_resource, 1)


func _insert_row_above_selection(row_resource: Resource, explicit_selected_resource: Resource = null) -> void:
	_insert_row_at_selection(row_resource, explicit_selected_resource, 0)


## Shared placement for Insert Above / Below: same anchor resolution, only the offset differs
## (0 = the anchor's own slot, pushing it down; 1 = right after it).
func _insert_row_at_selection(row_resource: Resource, explicit_selected_resource: Resource, offset: int) -> void:
	if _dock._current_sheet == null or row_resource == null:
		return
	var selected_resource: Resource = explicit_selected_resource if explicit_selected_resource != null else _dock._active_view().get_selected_context().get("source_resource", null)
	if selected_resource == null:
		EventForgeRowPlace.append(_dock._current_sheet, row_resource)
		return
	# Anchoring on a published-verb header (its source_resource is the EventFunction) targets that verb's own
	# body on an AUTHORED sheet, so adding an event with the header selected grows the function - including
	# its FIRST row when the body is empty - instead of leaking into the main event loop. On an opened pack
	# the body stays read-only (bodies are inert), so the header anchor keeps its prior main-loop fallback.
	if selected_resource is EventFunction:
		if _sheet_is_authored():
			(selected_resource as EventFunction).events.append(row_resource)
		else:
			EventForgeRowPlace.append(_dock._current_sheet, row_resource)
		return
	var location: Dictionary = _find_resource_location(selected_resource)
	var container: Array = location.get("container", _dock._current_sheet.events)
	var index: int = int(location.get("index", container.size() - 1))
	container.insert(index + offset, row_resource)


func _find_resource_location(target: Resource) -> Dictionary:
	var in_events: Dictionary = _find_resource_location_in_array(target, _dock._current_sheet.events)
	if not in_events.is_empty():
		return in_events
	# An editable function's body lives in sheet.functions[].events - a SEPARATE array from sheet.events - so
	# resolve a body row's container there, letting add / delete / drag reach the right array. The model
	# never aliases a resource across both, so searching events first is safe. Only LIVE body rows reach this
	# search (an authored sheet's bodies, or an opened pack's per-function opted-in body); every still-inert
	# opened-pack body has a null source_resource, so it is never located and its .gd round-trip is untouched.
	for function_entry: Variant in _dock._current_sheet.functions:
		if function_entry is EventFunction:
			var event_function: EventFunction = function_entry as EventFunction
			var body: Array = event_function.events if not event_function.events.is_empty() else event_function.rows
			var in_body: Dictionary = _find_resource_location_in_array(target, body)
			if not in_body.is_empty():
				return in_body
	return {}


## Which top-level tree a row lives in: the sheet itself (its main event list, including groups and
## sub-events) or a specific EventFunction (its editable body). A drag may reorder rows within ONE tree but
## must never move one across trees, so _move_rows refuses a source and target whose owners differ. Returns
## null when the resource is in neither tree (e.g. an inert opened-pack body row, whose source is nulled).
## True when the current sheet is AUTHORED - a .tres / new sheet with no opened .gd behind it (empty
## external_source_path) and not a read-only preview - so its function bodies are freely editable. An opened
## behaviour pack has verbatim source to protect, so its verb bodies stay read-only until per-function opt-in.
func _sheet_is_authored() -> bool:
	var sheet: EventSheetResource = _dock._current_sheet
	return sheet != null and sheet.external_source_path.strip_edges().is_empty() and not sheet.read_only


func _row_tree_owner(target: Resource) -> Object:
	if not _find_resource_location_in_array(target, _dock._current_sheet.events).is_empty():
		return _dock._current_sheet
	for function_entry: Variant in _dock._current_sheet.functions:
		if function_entry is EventFunction:
			var event_function: EventFunction = function_entry as EventFunction
			var body: Array = event_function.events if not event_function.events.is_empty() else event_function.rows
			if not _find_resource_location_in_array(target, body).is_empty():
				return event_function
	return null


func _find_resource_location_in_array(target: Resource, container: Array) -> Dictionary:
	for index in range(container.size()):
		var entry: Resource = container[index]
		if entry == target:
			return {"container": container, "index": index}
		if entry is EventGroup:
			var group_children: Array = _group_children_array(entry as EventGroup)
			var nested_group: Dictionary = _find_resource_location_in_array(target, group_children)
			if not nested_group.is_empty():
				return nested_group
		elif entry is EventRow:
			var nested_event: Dictionary = _find_resource_location_in_array(target, (entry as EventRow).sub_events)
			if not nested_event.is_empty():
				return nested_event
	return {}


func _group_children_array(group: EventGroup) -> Array:
	if not group.events.is_empty():
		return group.events
	return group.rows


## One sheet-level variable dropped onto another: the declaration order in the sheet's own
## dictionary is rewritten, in one undo step. False when either row is not such a variable, which is
## the caller's cue to fall through to the ordinary resource move.
func _move_sheet_variable(source_row: EventRowData, target_row: EventRowData, drop_mode: String) -> bool:
	var moved_name: String = _sheet_variable_name(source_row)
	var anchor_name: String = _sheet_variable_name(target_row)
	if moved_name.is_empty() or anchor_name.is_empty() or moved_name == anchor_name:
		return false
	# "group" is the drag-into-folder gesture, which the variable-grouping helper owns.
	if drop_mode == "group":
		return false
	var reordered: bool = _dock._perform_undoable_sheet_edit("Reorder Variable", func() -> bool:
		var sheet: EventSheetResource = _dock._current_sheet
		if sheet == null or not sheet.variables.has(moved_name) or not sheet.variables.has(anchor_name):
			return false
		var order: Array = sheet.variables.keys()
		order.erase(moved_name)
		var anchor_index: int = order.find(anchor_name)
		if anchor_index < 0:
			return false
		order.insert(anchor_index + (1 if drop_mode == "after" else 0), moved_name)
		var rebuilt: Dictionary = {}
		for var_name: Variant in order:
			rebuilt[var_name] = sheet.variables[var_name]
		if rebuilt.keys() == sheet.variables.keys():
			return false
		sheet.variables = rebuilt
		return true
	)
	if reordered:
		_dock._mark_dirty(EventSheetL10n.translate("Moved %s.") % moved_name)
	return true


## One event's Local dropped somewhere else. Onto a row of another event it re-scopes: the
## declaration moves to that event, which is the only thing "where a local lives" means. Onto the
## sheet head it is promoted through the Add variable dialog, so what the reader confirms is the new
## sentence rather than a silent move. True whenever the dragged row IS a local, move or not - a drop
## that lands back inside its own event changes nothing, and must still not move the event instead.
func _move_local_variable(source_row: EventRowData, target_row: EventRowData) -> bool:
	var moved: LocalVariable = _row_local_variable(source_row)
	if moved == null:
		return false
	var owner_event: EventRow = source_row.source_resource as EventRow
	if str(target_row.row_uid).begins_with(EventSheetViewportRowBuilder.HEAD_BAND_UID_PREFIX):
		_dock._variables.promote_local_to_instance(owner_event, moved)
		return true
	# Every row of an event - its head, its own locals - is drawn from that event, so the drop target
	# is simply whichever event the row under the pointer belongs to.
	var target_event: EventRow = target_row.source_resource as EventRow
	if target_event == null or target_event == owner_event:
		return true
	var rescoped: bool = _dock._perform_undoable_sheet_edit("Re-scope Local Variable", func() -> bool:
		var source_index: int = owner_event.local_variables.find(moved)
		if source_index < 0:
			return false
		for existing: Variant in target_event.local_variables:
			if existing is LocalVariable and (existing as LocalVariable).name == moved.name:
				_dock._set_status("That event already has a local named %s." % moved.name, true)
				return false
		owner_event.local_variables.remove_at(source_index)
		target_event.local_variables.append(moved)
		return true
	)
	if rescoped:
		_dock._mark_dirty(EventSheetL10n.translate("Moved %s.") % moved.name)
	return true


## The LocalVariable a row declares, null for every other row. A local's row is drawn from its owning
## event, so the resource alone cannot answer - the row's own metadata says which of that event's
## locals it is.
func _row_local_variable(row_data: EventRowData) -> LocalVariable:
	if row_data == null or row_data.spans.is_empty() or not (row_data.source_resource is EventRow):
		return null
	var metadata: Dictionary = row_data.spans[0].metadata if row_data.spans[0].metadata is Dictionary else {}
	if str(metadata.get("kind", "")) != "variable" or str(metadata.get("variable_scope", "")) != "local":
		return null
	var owner_event: EventRow = row_data.source_resource as EventRow
	var index: int = int(metadata.get("variable_index", -1))
	if index < 0 or index >= owner_event.local_variables.size():
		return null
	return owner_event.local_variables[index]


## The sheet-level variable a row declares, "" when the row declares no such variable (a tree
## variable, whose declaration is a resource in the events array, answers "" too).
func _sheet_variable_name(row_data: EventRowData) -> String:
	if row_data == null or row_data.spans.is_empty() or row_data.source_resource is LocalVariable:
		return ""
	var metadata: Dictionary = row_data.spans[0].metadata if row_data.spans[0].metadata is Dictionary else {}
	if str(metadata.get("kind", "")) != "variable" or str(metadata.get("variable_scope", "")) != "global":
		return ""
	return str(metadata.get("variable_name", "")).strip_edges()


func _on_row_drop_requested(source_row: EventRowData, target_row: EventRowData, drop_mode: String = "before", copy_mode: bool = false) -> void:
	if source_row == null:
		return
	if drop_mode.begins_with(EventSheetViewport.ACTION_LIST_DROP_PREFIX):
		_drop_comment_into_actions(source_row, target_row,
			int(drop_mode.trim_prefix(EventSheetViewport.ACTION_LIST_DROP_PREFIX)), copy_mode)
		return
	_move_rows([source_row], target_row, drop_mode, copy_mode)


## A comment row let go on an event's action column joins that action list at `at`: moved there, or
## copied with Ctrl held. One undo step.
func _drop_comment_into_actions(source_row: EventRowData, target_row: EventRowData, at: int, copy_mode: bool) -> void:
	var comment: CommentRow = source_row.source_resource as CommentRow
	var event: EventRow = target_row.source_resource as EventRow if target_row != null else null
	if comment == null or event == null or _dock._current_sheet == null:
		return
	var location: Dictionary = _dock._comments._locate_row_container(_dock._current_sheet.events, comment)
	if location.is_empty() and not copy_mode:
		return
	var changed: bool = _dock._perform_undoable_sheet_edit("Move Comment Into Actions", func() -> bool:
		var moving: CommentRow = comment.duplicate(true) as CommentRow if copy_mode else comment
		if not copy_mode:
			(location["container"] as Array).erase(comment)
		event.actions.insert(clampi(at, 0, event.actions.size()), moving)
		return true
	)
	if changed:
		_dock._refresh_after_edit()
		_dock._mark_dirty("Comment joined the actions.")


func _on_rows_drop_requested(
	source_rows: Array,
	target_row: EventRowData,
	drop_mode: String = "before",
	copy_mode: bool = false
) -> void:
	_move_rows(source_rows, target_row, drop_mode, copy_mode)


func _move_rows(source_rows: Array, target_row: EventRowData, drop_mode: String, copy_mode: bool = false) -> void:
	if target_row == null or _dock._current_sheet == null or source_rows.is_empty():
		return
	# A Local row is a declaration INSIDE an event, not a row of the events array: dropped on
	# another event it re-scopes there, dropped on the sheet head it is promoted to a variable of the
	# object. Neither move is one the resource walk below could make - and left to that walk, dragging
	# a local would move its whole event - so a local answers here and never falls through.
	if not copy_mode and source_rows.size() == 1 \
			and _move_local_variable(source_rows[0] as EventRowData, target_row):
		return
	var target_resource: Resource = target_row.source_resource
	if target_resource == null:
		return
	# Dragging a SHEET-LEVEL variable reorders the declarations. Those live in the sheet's own
	# dictionary rather than in an events array, so they cannot go through the resource-location walk
	# below (every one of them answers with the sheet itself); the dictionary is re-laid instead.
	if not copy_mode and source_rows.size() == 1 \
			and _move_sheet_variable(source_rows[0] as EventRowData, target_row, drop_mode):
		return
	# A published verb's row is a READ view of sheet.functions, whose array order IS the order the
	# compiler emits the file in - so a verb is never a drop target and never a dragged payload. This is
	# stated rather than left to the fact that _find_resource_location does not search sheet.functions.
	if target_resource is EventFunction:
		return
	# A drag may reorder rows WITHIN one tree - the sheet's main event list (with its groups and
	# sub-events) or a single editable function's body - but must never cross between them. Moving a main
	# event into a verb body (or the reverse) would emit unintended code, e.g. a trigger row inside a plain
	# function, so a cross-tree drop is refused. Both trees resolve to the same owner for an in-tree move.
	var target_owner: Object = _row_tree_owner(target_resource)
	var source_resources: Array[Resource] = []
	for source_row in source_rows:
		if not (source_row is EventRowData):
			continue
		var source_resource: Resource = (source_row as EventRowData).source_resource
		if source_resource == null or source_resource == target_resource or source_resources.has(source_resource):
			continue
		if source_resource is EventFunction:
			continue
		if _row_tree_owner(source_resource) != target_owner:
			_dock._set_status("Cannot move a row between the sheet and a function's body.", true)
			return
		if not copy_mode and _dock._resource_contains_descendant(source_resource, target_resource):
			_dock._set_status("Cannot move a row into one of its descendants.", true)
			return
		source_resources.append(source_resource)
	if source_resources.is_empty():
		return
	# Undo-funnel lambda captures `self` (this helper): helper calls stay bare, dock state is `_dock.`.
	var copies: Array = []
	if copy_mode:
		_dock._check_copies(copies)
	var moved: bool = _dock._perform_undoable_sheet_edit("Drag Row", func() -> bool:
		var inserted_resources: Array[Resource] = []
		if copy_mode:
			for source_resource in source_resources:
				var copy: Resource = source_resource.duplicate(true)
				_dock._refresh_clone_uids(copy)
				inserted_resources.append(copy)
				copies.append(copy)
		else:
			# Only rows actually removed get re-inserted. A source we cannot locate in the live sheet - e.g.
			# an inert function-body row, whose resource lives in event_function.events and NOT sheet.events -
			# is left untouched (never removed, never inserted), so it can't be aliased into two arrays and
			# emitted twice. Aliasing there would corrupt an opened .gd's byte round-trip.
			for source_resource in source_resources:
				var source_location: Dictionary = _find_resource_location(source_resource)
				if source_location.is_empty():
					continue
				var source_container: Array = source_location.get("container", [])
				var source_index: int = int(source_location.get("index", -1))
				if source_index >= 0 and source_index < source_container.size():
					source_container.remove_at(source_index)
					inserted_resources.append(source_resource)
			if inserted_resources.is_empty():
				return false  # nothing locatable to move - no spurious snapshot / dirty
		var target_container: Array = []
		var insertion_index: int = 0
		if drop_mode == "inside":
			if target_resource is EventGroup:
				target_container = _group_children_array(target_resource as EventGroup)
				insertion_index = target_container.size()
			elif target_resource is EventRow:
				target_container = (target_resource as EventRow).sub_events
				insertion_index = target_container.size()
		else:
			var target_location: Dictionary = _find_resource_location(target_resource)
			if target_location.is_empty():
				return false
			target_container = target_location.get("container", [])
			insertion_index = int(target_location.get("index", 0))
			if drop_mode == "after":
				insertion_index += 1
		for offset in range(inserted_resources.size()):
			target_container.insert(insertion_index + offset, inserted_resources[offset])
		return true
	)
	if moved:
		load("res://addons/eventsheet/editor/interaction/row_centre.gd").keep_selected(_dock._active_view())
		_dock._mark_dirty("Copied row via drag and drop." if copy_mode else "Moved row via drag and drop.")


func _on_viewport_ace_drop_requested(
	source_entries: Array,
	target_row: EventRowData,
	target_lane: String,
	target_ace_index: int,
	insert_mode: String,
	copy_mode: bool = false
) -> void:
	if target_row == null or not ["condition", "action"].has(target_lane):
		return
	var target_event: EventRow = _dock._active_view().ace_owner(target_row.source_resource)
	if target_event == null:
		# A function whose body is still read-only takes no drop: say so, never do nothing.
		if target_row.source_resource is EventFunction:
			_on_viewport_locked_body_gesture((target_row.source_resource as EventFunction).function_name)
		return
	var normalized_entries: Array = _normalize_ace_drag_entries(source_entries, target_lane)
	if normalized_entries.is_empty():
		# Carried out of a function whose body is still read-only: say so, never do nothing.
		for entry in source_entries:
			if entry is Dictionary and (entry as Dictionary).get("source_resource", null) is EventFunction:
				_on_viewport_locked_body_gesture(((entry as Dictionary).get("source_resource", null) as EventFunction).function_name)
				break
		return
	var trigger_entries: Array = []
	var excluded_trigger_resources: Array = []
	for entry in normalized_entries:
		if _drag_entry_is_trigger_like(entry):
			trigger_entries.append(entry)
			if not copy_mode:
				var trigger_resource: Resource = entry.get("resource", null) as Resource
				if trigger_resource != null:
					excluded_trigger_resources.append(trigger_resource)
	if target_lane == "condition":
		if trigger_entries.size() > 1:
			_dock._set_status("Events can only have one trigger.", true)
			return
		if not trigger_entries.is_empty() and _event_has_trigger_like(target_event, excluded_trigger_resources):
			_dock._set_status("This event already has a trigger.", true)
			return
	var target_anchor: Resource = _resolve_event_ace_resource(target_event, target_lane, target_ace_index)
	if not copy_mode and target_anchor != null:
		for entry in normalized_entries:
			if entry.get("resource", null) == target_anchor:
				target_anchor = null
				break
	# Undo-funnel lambda captures `self` (this helper): helper calls stay bare, dock state is `_dock.`.
	var moved: bool = _dock._perform_undoable_sheet_edit("Drag Cell", func() -> bool:
		var moving_resources: Array = []
		var moved_trigger: ACECondition = null
		for entry in normalized_entries:
			var source_resource: Resource = entry.get("resource", null) as Resource
			if source_resource == null:
				continue
			var inserted_resource: Resource = source_resource.duplicate(true) if copy_mode else source_resource
			if _drag_entry_is_trigger_like(entry):
				moved_trigger = inserted_resource as ACECondition
			else:
				moving_resources.append(inserted_resource)
		if not copy_mode:
			var removal_groups: Dictionary = {}
			for entry in normalized_entries:
				var source_event: EventRow = entry.get("event_row")
				var removal_entries: Array = removal_groups.get(source_event, []).duplicate()
				removal_entries.append(entry)
				removal_groups[source_event] = removal_entries
			for source_event in removal_groups.keys():
				var entries_to_remove: Array = removal_groups.get(source_event, []).duplicate()
				entries_to_remove.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
					return int(a.get("ace_index", -1)) > int(b.get("ace_index", -1))
				)
				for removal_entry in entries_to_remove:
					_remove_drag_entry_from_source(removal_entry)
		if moved_trigger != null:
			target_event.trigger = moved_trigger
			# The compiler keys emission on the BAKED trigger_id - without this bake a
			# dropped trigger left trigger_id empty and the whole event vanished from
			# generated code while the editor rendered it as complete.
			bake_trigger_from_condition(target_event)
		var target_array: Array = _event_ace_array(target_event, target_lane)
		var insertion_index: int = target_array.size()
		if target_anchor != null:
			var anchor_index: int = target_array.find(target_anchor)
			if anchor_index >= 0:
				insertion_index = anchor_index + (1 if insert_mode == "after" else 0)
		for offset in range(moving_resources.size()):
			target_array.insert(insertion_index + offset, moving_resources[offset])
		return moved_trigger != null or not moving_resources.is_empty()
	)
	if moved:
		_dock._mark_dirty("Copied the cell via drag and drop." if copy_mode else "Moved the cell via drag and drop.")


func _normalize_ace_drag_entries(source_entries: Array, lane: String) -> Array:
	var normalized: Array = []
	for entry in source_entries:
		if not (entry is Dictionary):
			continue
		var entry_dict: Dictionary = entry
		var source_event: EventRow = _dock._active_view().ace_owner(entry_dict.get("source_resource", null) as Resource)
		var kind: String = str(entry_dict.get("kind", ""))
		var ace_index: int = int(entry_dict.get("ace_index", -1))
		var lane_matches: bool = (
			kind == "action" if lane == "action" else kind in ["condition", "trigger"]
		)
		if source_event == null or not lane_matches or ace_index < 0:
			continue
		var ace_resource: Resource = _resolve_event_ace_resource(source_event, kind, ace_index)
		if ace_resource == null:
			continue
		normalized.append({
			"event_row": source_event,
			"kind": kind,
			"ace_index": ace_index,
			"resource": ace_resource
		})
	return normalized


func _remove_drag_entry_from_source(entry: Dictionary) -> void:
	var source_event: EventRow = entry.get("event_row", null) as EventRow
	if source_event == null:
		return
	var kind: String = str(entry.get("kind", ""))
	var ace_index: int = int(entry.get("ace_index", -1))
	match kind:
		"trigger":
			if source_event.trigger == entry.get("resource", null):
				source_event.trigger = null
				# Clear the baked identity too, or the compiler keeps firing the phantom
				# trigger the editor no longer shows on this event.
				clear_baked_trigger(source_event)
		"condition":
			if ace_index >= 0 and ace_index < source_event.conditions.size():
				source_event.conditions.remove_at(ace_index)
		"action":
			if ace_index >= 0 and ace_index < source_event.actions.size():
				source_event.actions.remove_at(ace_index)


func _drag_entry_is_trigger_like(entry: Dictionary) -> bool:
	if str(entry.get("kind", "")) == "trigger":
		return true
	var resource: Resource = entry.get("resource", null) as Resource
	return resource is ACECondition and _is_trigger_condition(resource as ACECondition)


func _event_has_trigger_like(event_row: EventRow, excluded_resources: Array = []) -> bool:
	if event_row == null:
		return false
	if event_row.trigger != null and not excluded_resources.has(event_row.trigger):
		return true
	if not event_row.trigger_id.is_empty():
		return true
	for condition in event_row.conditions:
		if not (condition is ACECondition):
			continue
		if excluded_resources.has(condition):
			continue
		if _is_trigger_condition(condition as ACECondition):
			return true
	return false


func _is_trigger_condition(condition: ACECondition) -> bool:
	if condition == null:
		return false
	var definition: ACEDefinition = _dock._find_definition(condition.provider_id, condition.ace_id)
	if definition != null:
		return definition.ace_type == ACEDefinition.ACEType.TRIGGER
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor(condition.provider_id, condition.ace_id)
	return descriptor != null and descriptor.ace_type == ACEDescriptor.ACEType.TRIGGER


func _event_ace_array(event_row: EventRow, lane: String) -> Array:
	if lane == "condition":
		return event_row.conditions
	return event_row.actions


func _resolve_event_ace_resource(event_row: EventRow, lane: String, ace_index: int) -> Resource:
	if event_row == null or ace_index < 0:
		return null
	if lane == "trigger":
		return event_row.trigger
	var ace_array: Array = _event_ace_array(event_row, lane)
	if ace_index < ace_array.size() and ace_array[ace_index] is Resource:
		return ace_array[ace_index]
	return null


func _on_ace_preview_requested(source_label: String, definitions: Array[ACEDefinition]) -> void:
	if _dock._preview_window == null or _dock._preview_list == null:
		return
	_dock._preview_window.title = "Dropped Node Preview - %s (%d)" % [source_label, definitions.size()]
	_dock._preview_title.text = "Dropped Node Preview - %s (%d)" % [source_label, definitions.size()]
	_dock._preview_list.clear()
	for definition in definitions:
		_dock._preview_list.add_item("[%s] %s" % [_ace_type_label(definition.ace_type), definition.format_display()])
	if definitions.is_empty():
		_dock._preview_list.add_item("No actions or conditions were found on the dropped node.")
	EventSheetWindowPlacement.popup_centered(_dock._preview_window, Vector2i(560, 320))


func _ace_type_label(ace_type: int) -> String:
	match ace_type:
		ACEDefinition.ACEType.CONDITION:
			return "Condition"
		ACEDefinition.ACEType.TRIGGER:
			return "Trigger"
		ACEDefinition.ACEType.EXPRESSION:
			return "Expression"
		_:
			return "Action"


func _on_viewport_drag_status_requested(message: String, is_error: bool) -> void:
	_dock._set_status(message, is_error)


## A row read from a file that keeps state (a clock, a seen flag, a deadline) keeps that state when it is edited.
## For Every X Seconds the state is a clock. The file already holds that clock - the `+= delta` line that feeds it and the rebase line that restarts
## it - as two rows beside this one, so a replacement built from the picker would add a second clock of its
## own (a new member, a second accumulating line, a rebase still naming the old seconds) and leave the first
## one running for nothing. The replacement takes the file's clock instead, writes no member, and the
## rebase row follows the new seconds. A row with no clock of its own (one placed from the picker) is left
## as built. Every other verb that owns a member is handled the same way up to the rebase: the file already
## holds its member and helper, so the edit keeps the uid and writes neither again.
static func keep_lifted_clock(previous: Variant, edited: ACECondition, event_row: EventRow) -> void:
	if not (previous is ACECondition) or edited == null or event_row == null:
		return
	var old: ACECondition = previous as ACECondition
	if old.ace_id != edited.ace_id or edited.member_declaration.is_empty():
		return
	if not old.member_declaration.is_empty() or not old.params.has("uid"):
		return
	var clock: String = "__every_%s" % str(old.params["uid"])
	var old_seconds: String = str(old.params.get("seconds", ""))
	edited.params["uid"] = old.params["uid"]
	edited.codegen_template = ""
	edited.member_declaration = ""
	edited.codegen_prelude = ""
	edited.codegen_on_true = ""
	edited.codegen_on_exit = ""
	if edited.ace_id != "EveryXSeconds":
		return
	# A file read with the clock folded into the row (see EventForgeEveryClockLift) holds no rows
	# beside it: the edited row takes the same clock line and writes its restart with the new seconds.
	if not old.codegen_prelude.is_empty():
		edited.codegen_prelude = old.codegen_prelude
		edited.codegen_on_true = "%s = fmod(%s, maxf({seconds}, 0.001))" % [clock, clock]
		return
	var rebase_template: String = "fmod(%s, maxf({seconds}, 0.001))" % clock
	var new_rebase: String = rebase_template
	if edited.folds_literals:
		new_rebase = LiteralFold.fold_template(rebase_template, edited.params)
	new_rebase = new_rebase.replace("{seconds}", str(edited.params.get("seconds", "")))
	var old_rebases: PackedStringArray = [
		"fmod(%s, maxf(%s, 0.001))" % [clock, old_seconds],
		"fmod(%s, %s)" % [clock, old_seconds],
	]
	for action: Variant in event_row.actions:
		if not (action is ACEAction) or (action as ACEAction).ace_id != "SetVar":
			continue
		var rebase_row: ACEAction = action as ACEAction
		if str(rebase_row.params.get("var_name", clock)) == clock and old_rebases.has(str(rebase_row.params.get("value", ""))):
			rebase_row.params["value"] = new_rebase

@tool
class_name EventSheetGhostRow
extends RefCounted
# The zero-dialog add: pressing E / C / A materialises a small type-a-sentence popup at the selected
# row instead of the full picker window. Type "heal 5" or "every tick" - the quick-add brain scores it
# live and the list shows the top matches with their filled parameters; Enter applies the highlighted
# one straight onto the sheet, ↑/↓ choose, Esc cancels, and Ctrl+Enter opens the full picker for
# browsing (the picker stays one keystroke away - it doubles as the illustrated catalog a beginner
# learns the vocabulary from).
#
# ONE transient PopupPanel parented on the dock - never a per-row control, so the virtualized canvas
# stays widget-free - anchored just under the selected row (or at the mouse when nothing is selected).
# While its LineEdit has focus the dock's single-key reflexes suppress themselves exactly as they do
# for any focused text field, so typing "e" into the query never re-triggers Add Event.

const TRIGGER_VALUES_PATH := "res://addons/eventsheet/editor/trigger_values.gd"
## The several-rows answers to a few typed words, read by path so the boot path names no new class.
const GhostRecipes := preload("res://addons/eventsheet/editor/dock/ghost_recipes.gd")

## How long the typing has to pause before the list is made again.
const SETTLE_SECONDS := 0.15

var _dock: Control = null
var _popup: PopupPanel = null
var _edit: LineEdit = null
var _settle: Timer = null
var _list: ItemList = null
var _chips: HBoxContainer = null
var _candidates: Array = []      # the ranked {definition, params, score} entries backing the list
var _chip_definitions: Array = []  # the suggestion chips' ACEDefinitions (kept for headless tests)
var _origin: String = "action"   # which add key opened it: "event" / "condition" / "action"


func init(dock: Control) -> void:
	_dock = dock


## Opens the ghost row for the add-kind that summoned it. In a headless run the popup can't show, so
## this only resets the query state - the match/apply flow stays fully drivable by tests.
func open(origin: String) -> void:
	if not _dock._ensure_sheet_for_editing():
		return
	_origin = origin
	_ensure_popup()
	_edit.text = ""
	_dock._quick_reset()
	_rebuild_chips()
	_refresh("")
	if not Engine.is_editor_hint() and DisplayServer.get_name() == "headless":
		return
	EventSheetWindowPlacement.popup_below(_popup, Rect2i(_anchor_position(), Vector2i.ZERO))
	_edit.grab_focus()


func _ensure_popup() -> void:
	if _popup != null:
		return
	_popup = PopupPanel.new()
	# Built with the shared popup helpers (form_box spacing + margined body + hint_label), so the
	# ghost row reads like every other themed popup instead of raw flat controls - kept card-less
	# on purpose: it's a transient type-and-go strip, not a dialog.
	var box: VBoxContainer = EventSheetPopupUI.form_box()
	_edit = LineEdit.new()
	_edit.placeholder_text = "Type what to add…  e.g. heal 5  ·  play sound \"jump\""
	_edit.custom_minimum_size = Vector2(420.0, 0.0)
	_edit.text_changed.connect(_typed)
	_edit.text_submitted.connect(func(_text: String) -> void: _apply_selected())
	_edit.gui_input.connect(_on_edit_input)
	box.add_child(_edit)
	# The suggestion chips: the user's most-used verbs of the summoning kind (featured verbs
	# until habits exist), one click before any typing. Shown only while the query is empty -
	# once a sentence starts, the ranked list below takes over.
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", EventSheetPalette.scaled(6))
	box.add_child(_chips)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(420.0, 118.0)
	_list.item_activated.connect(func(index: int) -> void:
		_list.select(index)
		_apply_selected())
	box.add_child(_list)
	var hint: Label = EventSheetPopupUI.hint_label("⏎ add  ·  ↑/↓ choose  ·  Ctrl+⏎ browse the full picker  ·  Esc cancel", 420.0)
	hint.add_theme_font_size_override("font_size", EventSheetPalette.scaled(11))
	box.add_child(hint)
	_popup.add_child(EventSheetPopupUI.margined(box))
	_settle = Timer.new()
	_settle.one_shot = true
	_settle.wait_time = SETTLE_SECONDS
	_settle.timeout.connect(func() -> void: _refresh(_edit.text))
	_popup.add_child(_settle)
	_dock.add_child(_popup)


## The list is made again once the typing pauses: a search reads thousands of rows, and made on every key it
## would make the letters arrive late. Enter and the arrows make it first, so they never act on old words.
func _typed(query: String) -> void:
	if query.strip_edges().is_empty() or not _settle.is_inside_tree():
		_settle.stop()
		_refresh(query)
		return
	_settle.start()


func _catch_up() -> void:
	if _settle != null and not _settle.is_stopped():
		_settle.stop()
		_refresh(_edit.text)


## Keyboard on the query field: ↑/↓ steer the suggestion list without leaving the text, Ctrl+Enter
## opens the full picker (Esc already closes any PopupPanel).
func _on_edit_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not (event as InputEventKey).pressed:
		return
	var key: InputEventKey = event as InputEventKey
	if key.keycode in [KEY_ENTER, KEY_KP_ENTER] and (key.ctrl_pressed or key.meta_pressed):
		_open_full_picker()
		_edit.accept_event()
	elif key.keycode == KEY_DOWN:
		_move_selection(1)
		_edit.accept_event()
	elif key.keycode == KEY_UP:
		_move_selection(-1)
		_edit.accept_event()


func _move_selection(delta: int) -> void:
	_catch_up()
	if _list == null or _list.item_count == 0:
		return
	var selected: PackedInt32Array = _list.get_selected_items()
	var current: int = selected[0] if selected.size() > 0 else 0
	_list.select(clampi(current + delta, 0, _list.item_count - 1))


## Rebuilds the suggestion list from the ranked quick-add candidates for the current query text.
## The add key that summoned the ghost row nudges the ranking toward its own kind (A prefers
## actions), and each item names the first parameter the sentence has not filled yet - so
## "heal" reads "⚡ Heal · amount…" and the user knows what the next word will fill.
func _refresh(query: String) -> void:
	var typing: bool = not query.strip_edges().is_empty()
	_candidates = _dock._quick_match_ranked(query, 5, _prefer_type()) if typing else []
	# A condition on a FAMILY the sheet is not: the picking form leads, because the words a reader
	# from another event-sheet editor types there mean "every one that passes", and a Godot script
	# only says that as a loop.
	var offer: Dictionary = picking_offer(query) if typing else {}
	if not offer.is_empty():
		_candidates.push_front({"picking": offer})
	# A job that is two shipped rows in Godot's spelling ("move children"): the recipe leads, and
	# writes both rows filled in, rather than a third row doing what the two already do.
	var recipe: Dictionary = GhostRecipes.offer_for(query) if typing else {}
	if not recipe.is_empty():
		_candidates.push_front({"recipe": recipe})
	# "max_jumps is a whole number from 1 to 3, in the Inspector" declares the variable it describes.
	var declared: Dictionary = GhostRecipes.variable_offer_for(query) if typing else {}
	if not declared.is_empty():
		_candidates.push_front({"variable": declared})
	# A line of GDScript typed instead of words: the row it reads as leads the list, tagged as from the
	# reader's code; a line no row writes offers to stay a line of code (an action only).
	var from_code: Dictionary = code_offer(query) if typing else {}
	if not from_code.is_empty():
		_candidates.push_front(from_code)
	if _chips != null:
		_chips.visible = not typing and _chips.get_child_count() > 0
	if _list == null:
		return
	_list.clear()
	for candidate: Dictionary in _candidates:
		if candidate.has("picking"):
			_list.add_item(EventSheetPickingOffer.label_for(candidate["picking"] as Dictionary))
			continue
		if candidate.has("recipe"):
			_list.add_item(GhostRecipes.label_for(candidate["recipe"] as Dictionary))
			continue
		if candidate.has("variable"):
			_list.add_item(GhostRecipes.variable_label_for(candidate["variable"] as Dictionary))
			continue
		if candidate.has("code_row"):
			var read: Dictionary = candidate["code_row"] as Dictionary
			_list.add_item("%s  ·  %s" % [EventSheetCodeLine.words_for(read["definition"] as ACEDefinition, read["params"] as Dictionary), EventSheetL10n.translate("from your code")])
			continue
		if candidate.has("keep_line"):
			_list.add_item(EventSheetL10n.translate("Keep as a GDScript line"))
			continue
		var definition: ACEDefinition = candidate.get("definition")
		var summary: String = ""
		var params: Dictionary = candidate.get("params", {})
		for key: Variant in params:
			summary += "  %s" % str(params[key])
		var needs: String = ""
		for parameter: Variant in definition.parameters:
			if parameter is Dictionary:
				var param_id: String = str((parameter as Dictionary).get("id", ""))
				if not param_id.is_empty() and not params.has(param_id) \
						and not load(TRIGGER_VALUES_PATH).is_handed_over(definition, parameter as Dictionary):
					var param_name: String = str((parameter as Dictionary).get("name", "")).strip_edges()
					needs = "  · %s…" % (param_name if not param_name.is_empty() else param_id)
					break
		_list.add_item("%s  %s%s%s" % [_glyph_for(definition), definition.display_name, summary, needs])
	if _list.item_count > 0:
		_list.select(0)


## The ACEType the summoning add key means, for the ranking's kind nudge (-1 = no preference).
func _prefer_type() -> int:
	match _origin:
		"event":
			return ACEDefinition.ACEType.TRIGGER
		"condition":
			return ACEDefinition.ACEType.CONDITION
	return ACEDefinition.ACEType.ACTION


static func _glyph_for(definition: ACEDefinition) -> String:
	if definition.ace_type == ACEDefinition.ACEType.TRIGGER:
		return "➜"
	if definition.ace_type == ACEDefinition.ACEType.CONDITION:
		return "?"
	return "⚡"


## Rebuilds the before-you-type suggestion chips for the current origin: most-used first,
## featured verbs as the cold-start fallback. One click applies the verb with its defaults and
## the post-insert continuation opens its first parameter - the zero-typing add.
func _rebuild_chips() -> void:
	_chip_definitions = _dock._quick_suggestions(_origin, 4)
	if _chips == null:
		return
	for child: Node in _chips.get_children():
		_chips.remove_child(child)
		child.queue_free()
	for definition: ACEDefinition in _chip_definitions:
		var chip: Button = Button.new()
		chip.text = "%s %s" % [_glyph_for(definition), definition.display_name]
		chip.tooltip_text = definition.description if not definition.description.is_empty() else definition.display_name
		chip.add_theme_font_size_override("font_size", EventSheetPalette.scaled(11))
		chip.pressed.connect(func() -> void: _apply_definition(definition, {}))
		_chips.add_child(chip)
	_chips.visible = _chips.get_child_count() > 0


## Applies the highlighted candidate straight onto the sheet: a trigger/condition becomes a new
## conditioned event, an action appends to the selected event - the same apply flow the quick-add bar
## and the picker use, so undo/refresh/params-dialog behavior is identical.
func _apply_selected() -> void:
	_catch_up()
	if _candidates.is_empty():
		if not _edit.text.strip_edges().is_empty():
			_dock._set_status("Nothing matches \"%s\" - Ctrl+Enter browses the full picker." % _edit.text.strip_edges(), true)
		return
	var selected: PackedInt32Array = _list.get_selected_items() if _list != null else PackedInt32Array()
	var index: int = selected[0] if selected.size() > 0 else 0
	if index < 0 or index >= _candidates.size():
		index = 0
	var candidate: Dictionary = _candidates[index]
	if candidate.has("picking"):
		_apply_picking(candidate["picking"] as Dictionary)
		return
	if candidate.has("recipe"):
		_apply_recipe(candidate["recipe"] as Dictionary)
		return
	if candidate.has("variable"):
		apply_variable(candidate["variable"] as Dictionary)
		return
	if candidate.has("code_row"):
		var read: Dictionary = candidate["code_row"] as Dictionary
		_apply_definition(read["definition"] as ACEDefinition, read["params"] as Dictionary, str(read.get("line", "")))
		return
	if candidate.has("keep_line"):
		_keep_line(str(candidate["keep_line"]))
		return
	var refused: String = _dock._author_actions.why_not_added(candidate.get("definition"),
		candidate.get("params", {}), _edit.text if _edit != null else "")
	if not refused.is_empty():
		_dock._set_status(refused, true)
		return
	_apply_definition(candidate.get("definition"), candidate.get("params", {}))


## The picking offer for what was typed, or {} - read against the project's families and the open
## sheet's own class. Public so a test can ask it without a popup.
func picking_offer(query: String) -> Dictionary:
	var sheet: EventSheetResource = _dock._current_sheet if _dock != null else null
	var own_class: String = sheet.custom_class_name if sheet != null else ""
	return EventSheetPickingOffer.offer_for(query, EventSheetPickingOffer.families(), own_class)


## Lands the picking form in one undo step. Summoned with C on a selected event, the loop joins THAT
## event - its conditions and actions then apply to each one picked; otherwise it is a new event.
func _apply_picking(offer: Dictionary) -> void:
	if _popup != null:
		_popup.hide()
	var selected_resource: Resource = _dock._active_view().get_selected_context().get("source_resource", null)
	var joins: bool = _origin == "condition" and selected_resource is EventRow
	_dock._perform_undoable_sheet_edit("For each %s" % str(offer["family"]), func() -> bool:
		if joins:
			(selected_resource as EventRow).pick_filters.append(EventSheetPickingOffer.pick_filter_for(offer))
		else:
			EventForgeRowPlace.append(_dock._current_sheet, EventSheetPickingOffer.event_for(offer, _dock._fresh_uid_token()))
		return true)


## Declares the variable a sentence described, in one undo step, below the sheet's other members -
## refused, with the reason, when the sheet already has one of that name.
func apply_variable(offer: Dictionary) -> bool:
	if _popup != null:
		_popup.hide()
	var made: LocalVariable = GhostRecipes.variable_for(offer)
	if _dock._variable_gestures.member(_dock._current_sheet, made.name) != null:
		_dock._set_status(EventSheetL10n.translate("This sheet already has a variable called %s.") % made.name, true)
		return false
	var added: bool = _dock._perform_undoable_sheet_edit(EventSheetL10n.translate("Add variable %s") % made.name, func() -> bool:
		var events: Array = _dock._current_sheet.events
		var last_member: int = -1
		for index: int in events.size():
			if events[index] is LocalVariable:
				last_member = index
		events.insert(last_member + 1, made)
		return true)
	if added:
		_dock._refresh_after_edit()
		_dock._mark_dirty(EventSheetL10n.translate("Added variable %s.") % made.name)
	return added


## Lands a recipe's rows in one undo step. With an event selected the rows go UNDER it, so the move
## happens when that event does (On Opened, On Body Entered...); otherwise they are a new event.
func _apply_recipe(offer: Dictionary) -> void:
	if _popup != null:
		_popup.hide()
	var built: EventRow = GhostRecipes.event_for(offer,
		_dock._find_definition("Core", GhostRecipes.LOOP_ID),
		_dock._find_definition("Core", GhostRecipes.MOVE_ID),
		_dock._fresh_uid_token(),
		func(definition: ACEDefinition, params: Dictionary) -> ACEAction:
			return _dock._ace_apply._create_action_from_definition(definition, params))
	if built == null:
		return
	var selected_resource: Resource = _dock._active_view().get_selected_context().get("source_resource", null)
	_dock._perform_undoable_sheet_edit(EventSheetL10n.translate("Move children"), func() -> bool:
		if selected_resource is EventRow:
			(selected_resource as EventRow).sub_events.append(built)
		else:
			EventForgeRowPlace.append(_dock._current_sheet, built)
		return true)


## Lands a definition on the sheet - the shared tail of a list Enter and a suggestion-chip
## click. Mode mirrors the classic picker flows: an action APPENDS to the selected event (mode
## "" would fall into the apply's default branch and wrap it in a NEW event - only right with
## no selection); a condition summoned by the C key also appends; triggers and the E key start
## a new event. Ends in the post-insert continuation, so an unfilled param opens its editor.
func _apply_definition(definition: ACEDefinition, params: Dictionary, from_code: String = "") -> void:
	if definition == null:
		return
	var selected_resource: Resource = _dock._active_view().get_selected_context().get("source_resource", null)
	var mode: String = "new_condition_event"
	if definition.ace_type == ACEDefinition.ACEType.ACTION:
		mode = "append_action" if selected_resource is EventRow else ""
	elif definition.ace_type == ACEDefinition.ACEType.CONDITION and _origin == "condition" and selected_resource is EventRow:
		mode = "append_condition"
	var context: Dictionary = {
		"mode": mode,
		"selected_resource": selected_resource
	}
	# What a trigger hands over is not asked for, and the line under the sheet says what it is.
	if load(TRIGGER_VALUES_PATH).asks_nothing(definition):
		context["said_after"] = load(TRIGGER_VALUES_PATH).added_note(definition)
		params = load(TRIGGER_VALUES_PATH).untouched(definition)
	if not from_code.is_empty():
		context["from_code"] = from_code
	if _popup != null:
		_popup.hide()
	_dock._ace_apply._apply_ace_definition(definition, params, context)
	_continue_into_params(definition, params)

# The just-applied ACE's first param the sentence did NOT fill, staged for the follow-up editor.
# Kept as a member so tests can assert the continuation target without a window.
var _last_follow_up: Dictionary = {}


## Post-insert continuation: when the sentence left parameters unfilled ("heal" with no amount), the
## one-field param editor opens straight onto the first of them - pre-filled with the resolved default
## and select-all'd - so `A → heal ⏎ → 5 ⏎` completes with zero dialogs. A fully-specified sentence
## ("heal 5") applies silently. Either way the affected row is revealed, so pressing an add key again
## continues the stream right below it.
func _continue_into_params(definition: ACEDefinition, filled: Dictionary) -> void:
	_last_follow_up = {}
	# The cell the apply just put in the selected event; a new event is searched for.
	var found: Dictionary = _dock._ace_apply.last_landed
	if found.is_empty() or str(found["ace"].get("ace_id")) != definition.id:
		found = _find_applied_ace(definition)
	if found.is_empty():
		return
	var view: EventSheetViewport = _dock._active_view()
	var ace: Resource = found.get("ace")
	# A cell added under the selected one is selected already, and stays so for the next.
	if view != null and view.get_selected_ace_resource() != ace:
		view.reveal_resource(found.get("row"), true)
	for parameter: Variant in definition.parameters:
		if not (parameter is Dictionary):
			continue
		var param_id: String = str((parameter as Dictionary).get("id", ""))
		if param_id.is_empty() or filled.has(param_id) \
				or load(TRIGGER_VALUES_PATH).is_handed_over(definition, parameter as Dictionary):
			continue
		_last_follow_up = {"ace": ace, "param_id": param_id}
		if not Engine.is_editor_hint() and DisplayServer.get_name() == "headless":
			return
		_dock._inline_params.on_param_value_edit_requested(ace, param_id, str((ace.get("params") as Dictionary).get(param_id, "")))
		return


## Locates the LIVE just-applied ACE. The apply runs through the undo funnel, whose commit restores a
## duplicated snapshot - the resources it created are replaced - so the only reliable handle is a
## reverse walk of the live sheet for the newest ACE with this definition's id. {row, ace} or {}.
func _find_applied_ace(definition: ACEDefinition) -> Dictionary:
	var sheet: EventSheetResource = _dock.get_current_sheet()
	if sheet == null:
		return {}
	for index: int in range(sheet.events.size() - 1, -1, -1):
		var found: Dictionary = _find_in_row(sheet.events[index], definition.id)
		if not found.is_empty():
			return found
	return {}


func _find_in_row(row: Variant, ace_id: String) -> Dictionary:
	if row is EventGroup:
		var group_rows: Array = (row as EventGroup).events if not (row as EventGroup).events.is_empty() else (row as EventGroup).rows
		for index: int in range(group_rows.size() - 1, -1, -1):
			var found: Dictionary = _find_in_row(group_rows[index], ace_id)
			if not found.is_empty():
				return found
		return {}
	if not (row is EventRow):
		return {}
	var event_row: EventRow = row as EventRow
	for index: int in range(event_row.sub_events.size() - 1, -1, -1):
		var found: Dictionary = _find_in_row(event_row.sub_events[index], ace_id)
		if not found.is_empty():
			return found
	for index: int in range(event_row.actions.size() - 1, -1, -1):
		if event_row.actions[index] is ACEAction and (event_row.actions[index] as ACEAction).ace_id == ace_id:
			return {"row": event_row, "ace": event_row.actions[index]}
	for index: int in range(event_row.conditions.size() - 1, -1, -1):
		if event_row.conditions[index].ace_id == ace_id:
			return {"row": event_row, "ace": event_row.conditions[index]}
	if event_row.trigger != null and event_row.trigger.ace_id == ace_id:
		return {"row": event_row, "ace": event_row.trigger}
	return {}


## Ctrl+Enter - the browsable catalog is one keystroke away; which picker opens follows the add-kind
## that summoned the ghost row.
func _open_full_picker() -> void:
	if _popup != null:
		_popup.hide()
	match _origin:
		"event":
			_dock._add_rows.on_add_event_requested()
		"condition":
			_dock._add_rows.on_add_condition_requested()
		_:
			_dock._add_rows.on_add_action_requested()


## Just under the selected row (zoom-aware), so the suggestions appear where the new row will land;
## falls back to the mouse when nothing is selected.
func _anchor_position() -> Vector2i:
	var view: EventSheetViewport = _dock._active_view()
	if view != null and view.get_selected_row_index() >= 0:
		var row_index: int = view.get_selected_row_index()
		var zoom: float = view.get_zoom_factor()
		var local_y: float = (view._row_metrics_helper.row_top(row_index) + view._row_metrics_helper.row_height(row_index)) * zoom
		return Vector2i(view.get_screen_position() + Vector2(60.0, local_y))
	return EventSheetWindowPlacement.pointer_over(_dock)


## What a typed line of GDScript offers: {"code_row": read} when it reads as a row of the lane this
## add key means, {"keep_line": line} when no row writes it and an action was asked for, else {}.
## Public so a test can ask it without a popup.
func code_offer(query: String) -> Dictionary:
	if not EventSheetCodeLine.looks_like_code(query) and _origin == "action":
		return {}
	var as_condition: bool = _origin != "action"
	var read: Dictionary = EventSheetCodeLine.read(query, _dock._ace_registry, as_condition)
	match str(read.get("kind", "")):
		EventSheetCodeLine.KIND_ROW:
			return {"code_row": read}
		EventSheetCodeLine.KIND_NONE:
			return {"keep_line": str(read.get("line", query))} if _origin == "action" else {}
	return {}


## "Keep as a GDScript line" from the ghost row: the line stays code in the selected event.
func _keep_line(line: String) -> void:
	if _popup != null:
		_popup.hide()
	var selected: Resource = _dock._active_view().get_selected_context().get("source_resource", null)
	_dock._ace_apply._on_gdscript_line_kept(line, {"mode": "append_action", "selected_resource": selected})

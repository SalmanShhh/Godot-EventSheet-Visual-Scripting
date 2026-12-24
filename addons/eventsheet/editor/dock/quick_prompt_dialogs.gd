@tool
class_name EventSheetQuickPromptDialogs
extends RefCounted

# The dock's small prompts: Extract-to-Function name, Conditional Breakpoint expression, a Timeline
# step, a collection entry, and the Group editor (name + description and the rest of a group's facts).
#
# The first four are quick questions in the one shape every quick question takes (small_prompt.gd,
# loaded when asked): "type one thing, apply undoably". The Group editor is a window of its own.
# Extracted from event_sheet_dock.gd so the dock stays focused; the dock keeps
# thin delegates (_prompt_extract_function_name / _set_breakpoint_condition_requested /
# _on_group_edit_requested / apply_group_edit / set_group_fields) so viewport signal connections,
# context menus, and tests keep calling the dock unchanged. This class reaches back through the
# dock reference for the active sheet, the undoable-edit wrapper, and dirty/status feedback.

var _dock: Control = null


func init(dock: Control) -> void:
	_dock = dock


## Asks for the new function's name, then calls callback(name). Pre-filled with a unique default (so
## Enter just works) but selected - the user is nudged to type a real, meaningful name, because naming
## the concept ("Apply Physics") is the whole point of extracting.
func prompt_extract_function_name(callback: Callable) -> void:
	var edit: LineEdit = LineEdit.new()
	edit.placeholder_text = "apply_physics"
	edit.text = _dock._unique_extracted_function_name(_dock._current_sheet, "do_something") \
		if _dock._current_sheet != null else "do_something"
	load(_dock.SMALL_PROMPT_PATH).open(_dock, {
		"title": EventSheetL10n.translate("Extract these actions to a function?"),
		"say": EventSheetL10n.translate("These actions become one reusable function: call it anywhere, and it appears in the picker."),
		"body": EventSheetPopupUI.form_row(EventSheetL10n.translate("Name this action"), edit),
		"main": EventSheetL10n.translate("Extract"),
		"on_main": func() -> void:
			if not edit.text.strip_edges().is_empty():
				callback.call(edit.text.strip_edges()),
	})
	edit.grab_focus()
	edit.select_all()


## Visual debugging: a conditional breakpoint. Asks for a GDScript boolean expression; the breakpoint
## then fires only when it is true (compiled as `if <cond>: breakpoint`). Sets and enables the row
## breakpoint; a blank expression clears the guard (break every pass).
func set_breakpoint_condition_requested() -> void:
	if _dock._context_row == null or not (_dock._context_row.source_resource is EventRow):
		_dock._set_status("Right-click an event to set a breakpoint condition.", true)
		return
	var event: EventRow = _dock._context_row.source_resource as EventRow
	var edit: LineEdit = LineEdit.new()
	edit.placeholder_text = "health <= 0"
	edit.text = event.debug_break_condition
	load(_dock.SMALL_PROMPT_PATH).open(_dock, {
		"title": EventSheetL10n.translate("Break only when?"),
		"say": EventSheetL10n.translate("Break only when this GDScript expression is true. Leave blank to break every pass - either way, this enables the event's breakpoint."),
		"body": EventSheetPopupUI.form_row(EventSheetL10n.translate("Condition"), edit),
		"note": EventSheetL10n.translate("Ctrl+Z undoes it."),
		"main": EventSheetL10n.translate("Set"),
		"on_main": func() -> void: _apply_breakpoint_condition(event, edit.text.strip_edges()),
	})
	edit.grab_focus()


func _apply_breakpoint_condition(event: EventRow, condition: String) -> void:
	var changed: bool = _dock._perform_undoable_sheet_edit("Set Breakpoint Condition", func() -> bool:
		event.debug_break = true
		event.debug_break_condition = condition
		return true
	)
	if changed:
		var note: String = ("Breakpoint will pause when: %s" % condition) if not condition.is_empty() else "Breakpoint will pause every pass."
		if _dock._current_sheet != null and not _dock._current_sheet.emit_breakpoints:
			note += "  (enable Tools ▸ Debug Breakpoints to emit.)"
		_dock._mark_dirty(note)

# ── Group editor popup (name + optional description) ──
var _group_edit_dialog: ConfirmationDialog = null
var _group_name_edit: LineEdit = null
var _group_desc_edit: LineEdit = null
var _group_enabled_check: CheckBox = null
var _group_runtime_check: CheckBox = null
var _group_runs_on: OptionButton = null
var _group_runs_in: OptionButton = null
## The modes this project declares, read ONCE when the dialog opens rather than on every keystroke:
## the list comes from the autoload scripts, and a keystroke may not go to disk.
var _group_runs_in_choices: Array[Dictionary] = []
var _group_color_button: ColorPickerButton = null
var _group_help_strip: EventSheetPopupUI.HelpStrip = null
## The strip's warning line, filled only while the group is off and cannot be switched.
var _group_off_line: Label = null
var _group_edit_target: EventGroup = null
## The colour the swatch opened on. Apply writes a colour only when the swatch moved off it, so a
## group that deliberately carries none does not come back tinted just for having been edited.
var _group_color_seed: Color = Color(0, 0, 0, 0)

## The facts a group HAS, in the order the dialog asks for them. One table, so the dialog, its help
## strip and the tests all read the same list.
const GROUP_FIELD_ORDER: PackedStringArray = ["Name", "Description", "Runs on", "Active on start", "Can be switched at runtime", "Colour", "Runs in"]

## What the description field shows when nothing is offered in its place - an example, not a default.
const GROUP_DESCRIPTION_PLACEHOLDER := "Damage, hits and death."


## The ONE group dialog: name, description, active on start, switchable at runtime, colour.
## Everything a group IS, in one place, instead of a name field plus three separate menu items.
## Reached by double-click / slow-click / Enter on a group head, from Edit group..., and right
## after Add Group.
func on_group_edit_requested(group: EventGroup) -> void:
	if group == null:
		return
	if _group_edit_dialog == null:
		_build_group_edit_dialog()
	_group_edit_target = group
	_group_name_edit.text = group.display_name()
	_group_desc_edit.text = group.description
	_offer_group_draft(group)
	_group_enabled_check.button_pressed = group.enabled
	_group_runtime_check.button_pressed = group.runtime_toggleable
	_group_runs_on.select(EventSheetGroupFacts.runs_on_index(group.runs_on))
	# The mode list is rebuilt on every open: a mode declared a minute ago has to be pickable now.
	_group_runs_in_choices = EventSheetGroupFacts.runs_in_choices(_dock._current_sheet)
	_group_runs_in.clear()
	for choice: Dictionary in _group_runs_in_choices:
		_group_runs_in.add_item(str(choice.get("label", "")))
	_group_runs_in.select(EventSheetGroupFacts.runs_in_index(_dock._current_sheet, group.runs_in))
	_group_color_seed = group.custom_color if group.custom_color.a > 0.0 else _dock.DEFAULT_STRUCTURE_COLOR
	_group_color_button.color = _group_color_seed
	_refresh_group_reading()
	if _group_edit_dialog.is_inside_tree():
		EventSheetPopupUI.popup_fitted(_group_edit_dialog)
		_group_name_edit.grab_focus()
		_group_name_edit.select_all()


## Shows what this group's rows would say about it, as the description field's own placeholder - an
## offer that cannot overwrite anything, because a placeholder is not text. Only for a group with no
## description, only when its rows compose something, and only once per group per session: the shared
## offer budget decides, so a person who ignored the suggestion is not shown it again on every open.
func _offer_group_draft(group: EventGroup) -> void:
	_group_desc_edit.placeholder_text = GROUP_DESCRIPTION_PLACEHOLDER
	var draft: String = EventSheetDescriptionDrafts.for_group(group)
	var described: bool = not EventSheetDescriptions.for_group(group).is_empty()
	if EventSheetDescriptionDrafts.may_offer("group", EventSheetDescriptions.group_name_of(group), described, draft):
		_group_desc_edit.placeholder_text = draft


func _build_group_edit_dialog() -> void:
	var parts: Dictionary = EventSheetPopupUI.panel_window("Edit group", Vector2i(460, 0), _dock, "Apply",
		_apply_group_edit, true)
	_group_edit_dialog = parts["window"]
	var box: VBoxContainer = parts["box"]
	_group_help_strip = EventSheetPopupUI.help_strip(
		GROUP_FIELD_ORDER[0], _group_field_help(GROUP_FIELD_ORDER[0]))
	_group_name_edit = LineEdit.new()
	_group_name_edit.placeholder_text = "Combat"
	# Enter in the name field applies + closes (the LineEdit consumes Enter, so the dialog's
	# own OK does not also fire); _apply_group_edit is one-shot-guarded regardless.
	_group_name_edit.text_submitted.connect(func(_submitted: String) -> void:
		_apply_group_edit()
		_group_edit_dialog.hide()
	)
	_group_name_edit.text_changed.connect(func(_text: String) -> void: _refresh_group_reading())
	box.add_child(EventSheetPopupUI.form_row("Name", _group_name_edit))
	_group_desc_edit = LineEdit.new()
	_group_desc_edit.placeholder_text = GROUP_DESCRIPTION_PLACEHOLDER
	_group_desc_edit.text_changed.connect(func(_text: String) -> void: _refresh_group_reading())
	box.add_child(EventSheetPopupUI.form_row("Description", _group_desc_edit))
	# Who runs this group's events over a network. A dropdown, described choice by choice, and
	# the answer is stored on the group rather than repeated as a condition on every event inside it.
	_group_runs_on = OptionButton.new()
	for choice: Dictionary in EventSheetGroupFacts.runs_on_choices():
		_group_runs_on.add_item(str(choice.get("label", "")))
	_group_runs_on.item_selected.connect(func(_index: int) -> void: _refresh_group_reading())
	box.add_child(EventSheetPopupUI.form_row(GROUP_FIELD_ORDER[2], _group_runs_on))
	# And which MODE of the game these events run in - the same shape, and the same reason: asked
	# once of the group rather than repeated as an In mode condition on every event inside it. The
	# list is empty for a project that declares no modes, so it reads as one choice: every mode.
	_group_runs_in = OptionButton.new()
	_group_runs_in.item_selected.connect(func(_index: int) -> void: _refresh_group_reading())
	box.add_child(EventSheetPopupUI.form_row(GROUP_FIELD_ORDER[6], _group_runs_in))
	_group_enabled_check = CheckBox.new()
	_group_enabled_check.text = GROUP_FIELD_ORDER[3]
	_group_enabled_check.toggled.connect(func(_on: bool) -> void: _refresh_group_reading())
	box.add_child(EventSheetPopupUI.form_row("", _group_enabled_check))
	_group_runtime_check = CheckBox.new()
	_group_runtime_check.text = GROUP_FIELD_ORDER[4]
	_group_runtime_check.toggled.connect(func(_on: bool) -> void: _refresh_group_reading())
	box.add_child(EventSheetPopupUI.form_row("", _group_runtime_check))
	_group_color_button = ColorPickerButton.new()
	_group_color_button.custom_minimum_size = Vector2(120.0, 0.0)
	box.add_child(EventSheetPopupUI.form_row(GROUP_FIELD_ORDER[5], _group_color_button))
	for followed: Array in [
		[_group_name_edit, GROUP_FIELD_ORDER[0]],
		[_group_desc_edit, GROUP_FIELD_ORDER[1]],
		[_group_enabled_check, GROUP_FIELD_ORDER[3]],
		[_group_runtime_check, GROUP_FIELD_ORDER[4]],
		[_group_color_button, GROUP_FIELD_ORDER[5]],
		[_group_runs_in, GROUP_FIELD_ORDER[6]],
	]:
		_group_help_strip.follow(followed[0] as Control, str(followed[1]), _group_field_help(str(followed[1])))
	# The one dropdown here describes its CHOICE, not the field: what "the host" costs a client is a
	# different paragraph from what "everyone" costs the host, and the strip follows whichever is
	# highlighted - the same way the Add variable dialog's Scope list reads.
	_group_help_strip.follow_option(_group_runs_on, func(index: int) -> Dictionary:
		var choices: Array[Dictionary] = EventSheetGroupFacts.runs_on_choices()
		if index < 0 or index >= choices.size():
			return {}
		var choice: Dictionary = choices[index]
		return {
			"heading": "%s - %s" % [GROUP_FIELD_ORDER[2], str(choice.get("label", ""))],
			"body": str(choice.get("description", ""))
		}
	)
	# The one line that warns rather than describes, in the strip's amber: a group that is off and
	# cannot be switched is not in the game at all.
	_group_off_line = _group_help_strip.add_line("", true)
	_group_off_line.add_theme_color_override("font_color",
		EventSheetPopupUI.tone_color(EventSheetPopupUI.HelpStrip.TONE_WARNING))
	box.add_child(_group_help_strip)


## What each field of the group dialog is, in one line. A table rather than five literals at the
## call site, so the strip and any future caller say the same thing.
static func _group_field_help(field: String) -> String:
	match field:
		"Name":
			return "What the group head reads. It is also the name a Set group active row writes."
		"Description":
			return "One line beside the name, on the head itself - and still there when the group is folded."
		"Active on start":
			return "Off leaves the whole group out of the game - unless it can be switched at runtime, when it starts off and an event can turn it on."
		"Can be switched at runtime":
			return "Adds the flag Set group active flips, so this group can be turned on and off while the game runs."
		"Colour":
			return "Paints the bracket down the group's body, so a big sheet reads by colour."
		"Runs in":
			return "Which mode of the game these events run in. Said once here instead of as an In mode condition on every event inside, which is how one of them gets forgotten."
	return ""


## Writes the answer a reader picked from the head's Runs on submenu. One undo step, through the
## same path the dialog's Apply takes, so the two gestures can never write the fact two ways.
func on_group_runs_on_chosen(menu_id: int) -> void:
	var group: EventGroup = _dock._context_group()
	if group == null or not _dock.GROUP_RUNS_ON_VALUES.has(menu_id):
		_dock._set_status("Right-click a group head to say who runs it.", true)
		return
	apply_group_edit(group, group.display_name(), group.description,
		{"runs_on": str(_dock.GROUP_RUNS_ON_VALUES[menu_id])})


## Flips "Can be switched at runtime" from the head's menu: one undo step, through the dialog's own
## Apply path, so the menu and the window can never write the fact two ways.
func on_group_switchable_toggled() -> void:
	var group: EventGroup = _dock._context_group()
	if group == null:
		_dock._set_status("Right-click a group head to say whether events can switch it.", true)
		return
	apply_group_edit(group, group.display_name(), group.description,
		{"runtime_toggleable": not group.runtime_toggleable})


## Once a group says who runs it, the same test written on one of its own events is the group's
## word said twice - and it would compile twice, `multiplayer.is_server() and multiplayer.is_server()`.
## This takes it off every row the group now guards; a nested group that answers for itself keeps its
## own rows. That is what makes "Runs on: the host" the way to fold up a project that repeated an
## Is host condition on every event. Static + pure, so the fold is testable without the dialog.
##
## An OR row is left exactly as it is. Only an AND row says the guard twice: dropping one term of
## `is host or is on floor` leaves `is on floor`, which the group then wraps in the host guard - the
## opposite gate, written in one undo step by a dropdown that never mentioned the row.
static func fold_runs_on_conditions(group: EventGroup, guard: String) -> void:
	if group == null or guard.is_empty():
		return
	for row: Variant in group.child_rows():
		if row is EventGroup:
			if (row as EventGroup).runs_on.strip_edges().is_empty():
				fold_runs_on_conditions(row as EventGroup, guard)
			continue
		if not (row is EventRow) or (row as EventRow).condition_mode != EventRow.ConditionMode.AND:
			continue
		var kept: Array[ACECondition] = []
		for condition: ACECondition in (row as EventRow).conditions:
			if condition == null or EventSheetConditionCodegen.generate_condition(condition) != guard:
				kept.append(condition)
		(row as EventRow).conditions = kept


## The line a runs_on answer writes around the group's events, or "" for everyone - which writes
## nothing at all, and is why a single-player sheet compiles to exactly what it always did.
static func _runs_on_code_line(value: String) -> String:
	var guard: String = EventGroup.runs_on_guard(value)
	return "" if guard.is_empty() else "if %s:" % guard


## The strip's READS AS line: the head this dialog is about to write, and - for a switchable group -
## the row that can now reach it.
func _refresh_group_reading() -> void:
	if _group_help_strip == null:
		return
	var name_text: String = _group_name_edit.text.strip_edges()
	if name_text.is_empty():
		name_text = "Group"
	var reads: String = name_text
	var description: String = _group_desc_edit.text.strip_edges()
	if not description.is_empty():
		reads += "  %s" % description
	if not _group_enabled_check.button_pressed:
		reads += "  (off)"
	var runs_on: String = str((EventSheetGroupFacts.runs_on_choices()[_group_runs_on.selected] as Dictionary).get("value", ""))
	if not runs_on.is_empty():
		reads += "  %s" % runs_on
	var runs_in: String = _chosen_mode()
	if not runs_in.is_empty():
		reads += "  %s" % runs_in
	# The IN CODE line says every line this dialog is about to write: the flag a switchable group
	# declares, and the guard a runs_on group wraps its events in. Either alone is the whole answer.
	# A group that is off and cannot be switched writes nothing at all, so it shows no code and the
	# warning line says what that means instead.
	var truth: Dictionary = group_switch_truth(name_text, _group_enabled_check.button_pressed,
		_group_runtime_check.button_pressed, _group_switch_token(name_text))
	_group_help_strip.set_line(_group_off_line, str(truth["warning"]))
	if not str(truth["warning"]).is_empty():
		_group_help_strip.set_reading(reads)
		return
	var code_lines: PackedStringArray = PackedStringArray()
	if not str(truth["code"]).is_empty():
		code_lines.append(str(truth["code"]))
	var guard_line: String = _runs_on_code_line(runs_on)
	if not guard_line.is_empty():
		code_lines.append(guard_line)
	var mode_guard: String = EventGroup.runs_in_guard(runs_in)
	if not mode_guard.is_empty():
		code_lines.append("if %s: …" % mode_guard)
	_group_help_strip.set_reading(reads, "  ".join(code_lines))


## What the two on/off answers really compile to, said before Apply. {"code": the flag line the
## compiler writes for a switchable group (starting at Active on start), "warning": the sentence for
## a group that is off and cannot be switched - the compiler leaves that one out entirely, so there is
## no line to show and nothing an event could turn on}. `token` is the switch's token when it is not
## the one the name gives (an older group keeps its own). Static and pure, so it is pinned without a
## dialog.
static func group_switch_truth(group_name: String, enabled: bool, switchable: bool, token: String = "") -> Dictionary:
	if not enabled and not switchable:
		return {"code": "", "warning": EventSheetL10n.translate("Off and not switchable: %s is left out of the game entirely, and Set group active cannot reach it. Tick Can be switched at runtime to turn it on from an event.") % group_name}
	if not switchable:
		return {"code": "", "warning": ""}
	return {"code": "var __group_%s_active: bool = %s" % [
		token if not token.is_empty() else EventSheetCompiler.guard_token(group_name),
		"true" if enabled else "false"], "warning": ""}


## The token the switch will be written with once Apply lands: the group's own while its name is
## unchanged (an older sheet's differing token is kept), the new name's once it is renamed.
func _group_switch_token(name_text: String) -> String:
	if _group_edit_target != null and name_text == _group_edit_target.display_name():
		return EventSheetGroupFacts.guard_token(_group_edit_target)
	return EventSheetCompiler.guard_token(name_text)


## One-shot apply: nulls the target first so a text-submit + dialog-OK pair can never double-apply.
func _apply_group_edit() -> void:
	if _group_edit_target == null:
		return
	var target: EventGroup = _group_edit_target
	_group_edit_target = null
	var extras: Dictionary = group_edit_extras(
		_group_enabled_check.button_pressed, _group_runtime_check.button_pressed,
		_group_color_button.color, _group_color_seed)
	extras["runs_on"] = str((EventSheetGroupFacts.runs_on_choices()[_group_runs_on.selected] as Dictionary).get("value", ""))
	extras["runs_in"] = _chosen_mode()
	apply_group_edit(target, _group_name_edit.text, _group_desc_edit.text, extras)


## The mode the dropdown is on, out of the list read when the dialog opened. "" for every mode,
## which is both the first entry and the answer a project with no modes can only give.
func _chosen_mode() -> String:
	if _group_runs_in == null or _group_runs_in.selected < 0 \
			or _group_runs_in.selected >= _group_runs_in_choices.size():
		return ""
	return str(_group_runs_in_choices[_group_runs_in.selected].get("value", ""))


## What Apply asks `set_group_fields` to change beyond the name and the description. The colour
## rides along only when the swatch moved off the colour it opened on: the picker has to open on
## SOME colour, and a group that deliberately carries none must not come back tinted just because its
## description was edited. "Group Colour…" on the row menu is still how a group is given one.
## Static so the rule is testable without a display server.
static func group_edit_extras(enabled: bool, runtime_toggleable: bool, chosen: Color, seeded: Color) -> Dictionary:
	var extras: Dictionary = {"enabled": enabled, "runtime_toggleable": runtime_toggleable}
	if chosen != seeded:
		extras["custom_color"] = chosen
	return extras


## Applies a group's fields undoably. Wraps the pure static mutation so the popup's Apply and tests
## share one code path. `extras` carries whatever the caller wants changed beyond name/description;
## anything it leaves out stays exactly as the group has it.
##
## A rename is a rename everywhere: every Set/Is Group Active naming the group's old switch names the
## new one, in this sheet inside the same undo step, and in each project sheet that includes this one
## (saved, as Rename Everywhere saves them). The receipt says how many rows followed.
func apply_group_edit(group: EventGroup, new_name: String, new_desc: String, extras: Dictionary = {}) -> bool:
	if group == null:
		return false
	var old_name: String = group.display_name()
	var old_value: String = EventSheetGroupFacts.guard_value(group)
	var moved: Array[int] = [0]
	var new_value: Array[String] = [old_value]
	var changed: bool = _dock._perform_undoable_sheet_edit("Edit Group", func() -> bool:
		set_group_fields(group, new_name, new_desc, extras)
		new_value[0] = EventSheetGroupFacts.guard_value(group)
		moved[0] = EventSheetGroupFacts.rewrite_switch_rows(_dock._current_sheet, old_value, new_value[0])
		return true
	)
	if not changed:
		return false
	var touched: PackedStringArray = PackedStringArray()
	if new_value[0] != old_value and not _dock._current_sheet_path.is_empty():
		touched = switch_rows_in_includers(_dock._current_sheet_path, old_value, new_value[0],
			EventSheetProjectFind.list_project_sheets(), _dock._external_watcher)
	if moved[0] == 0 and touched.is_empty():
		_dock._mark_dirty("Updated group: %s" % group.display_name())
		return true
	_dock._mark_dirty(EventSheetRenameRefactor.done_text(moved[0], touched))
	if _dock.is_inside_tree():
		_dock._rename.show_receipt(old_name, group.display_name(), moved[0], touched)
	return true


## Rewrites + saves every project sheet whose `includes` lists `own_path` and that switches the
## renamed group: an including sheet compiles this sheet's groups into its own script, so its rows
## name the same switch. Closed sheets have no undo, so each is backed up first, and a sheet is only
## reported once its save landed. Returns the file names written.
static func switch_rows_in_includers(own_path: String, old_value: String, new_value: String,
		candidate_paths: PackedStringArray, watcher: RefCounted = null) -> PackedStringArray:
	var touched: PackedStringArray = PackedStringArray()
	for sheet_path: String in candidate_paths:
		if sheet_path == own_path:
			continue
		var held: bool = watcher != null and watcher.held_unsaved(sheet_path)
		# Read from the file, not from the loader's cache, which may be older than what is on disk now.
		var other: EventSheetResource = ResourceLoader.load(sheet_path, "",
			ResourceLoader.CACHE_MODE_REUSE if held else ResourceLoader.CACHE_MODE_REPLACE) as EventSheetResource
		if other == null or not other.includes.has(own_path):
			continue
		if held:
			push_warning(EventSheetL10n.translate("%s has changes that are not saved, so it was left as it is and still uses %s.") % [sheet_path.get_file(), old_value])
			continue
		if EventSheetGroupFacts.rewrite_switch_rows(other, old_value, new_value) == 0:
			continue
		EventSheetBackups.backup_sheet(sheet_path)
		if ResourceSaver.save(other, sheet_path) == OK:
			touched.append(sheet_path.get_file())
			if watcher != null:
				watcher.wrote(sheet_path, other)
		else:
			push_warning("EventSheets: a group rename could not save %s - it still switches %s." % [sheet_path, old_value])
	return touched


## Pure mutation: trims + applies a group's name and its description; a blank name falls back to
## "Group". A NEW name is mirrored onto `group_name` too, so the name drives the switch's token; an
## unchanged one leaves an older sheet's differing token alone. `extras` may carry "enabled",
## "runtime_toggleable" and "custom_color"; a key it omits leaves that fact alone. Static so it is
## unit-testable without the dialog or a display server. Returns the resolved name.
static func set_group_fields(group: EventGroup, new_name: String, new_desc: String, extras: Dictionary = {}) -> String:
	var resolved_name: String = new_name.strip_edges()
	if resolved_name.is_empty():
		resolved_name = "Group"
	group.rename(resolved_name)
	group.description = new_desc.strip_edges()
	if extras.has("enabled"):
		group.enabled = bool(extras["enabled"])
	if extras.has("runtime_toggleable"):
		group.runtime_toggleable = bool(extras["runtime_toggleable"])
	if extras.has("runs_on"):
		group.runs_on = str(extras["runs_on"]).strip_edges()
		fold_runs_on_conditions(group, EventGroup.runs_on_guard(group.runs_on))
	if extras.has("runs_in"):
		group.runs_in = str(extras["runs_in"]).strip_edges()
		# And the same tidying the answer above does: an In mode condition on every event inside a
		# group that now says the same thing is the repetition the group was asked to end.
		fold_runs_on_conditions(group, EventGroup.runs_in_guard(group.runs_in))
	if extras.has("custom_color"):
		group.custom_color = extras["custom_color"]
	return resolved_name


# ── Timeline steps and collection entries ──


## "Add Step..." on a Timeline: WHEN (seconds) and WHAT (one GDScript line - a call or a Set, which
## the beat row then reads back in plain words).
func prompt_timeline_step(timeline: TimelineRow) -> void:
	if timeline == null:
		return
	var at_edit: LineEdit = LineEdit.new()
	at_edit.placeholder_text = "0.5"
	var code_edit: LineEdit = LineEdit.new()
	code_edit.placeholder_text = "show_message(\"GO!\")"
	var fields: VBoxContainer = EventSheetPopupUI.form_box()
	fields.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("At (seconds)"), at_edit))
	fields.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Do"), code_edit))
	load(_dock.SMALL_PROMPT_PATH).open(_dock, {
		"title": EventSheetL10n.translate("Add a step to this timeline?"),
		"say": EventSheetL10n.translate("The step runs one line of GDScript - a call or a Set - this many seconds after the timeline starts."),
		"body": fields,
		"note": EventSheetL10n.translate("Ctrl+Z undoes it."),
		"main": EventSheetL10n.translate("Add"),
		"on_main": func() -> void:
			_dock._apply_timeline_step(timeline, float(at_edit.text) if at_edit.text.strip_edges().is_valid_float() else 0.0,
				code_edit.text),
	})
	at_edit.grab_focus()


## Add (entry_index -1) or edit one entry of a Declare row. The key field shows only for a
## dictionary, and string keys must include their own quotes - the field holds the SOURCE text
## of the key, so `"calm"` and a bare enum constant are both legal and neither is guessed at.
func prompt_collection_entry(decl: CollectionDeclRow, entry_index: int) -> void:
	if decl == null:
		return
	var editing: bool = entry_index >= 0
	var key_edit: LineEdit = LineEdit.new()
	key_edit.placeholder_text = "\"key\" (quotes included) or a constant"
	key_edit.text = decl.entry_keys[entry_index] if editing and entry_index < decl.entry_keys.size() else ""
	var value_edit: LineEdit = LineEdit.new()
	value_edit.placeholder_text = "Vector2(1, 2)"
	value_edit.text = decl.entry_values[entry_index] if editing and entry_index < decl.entry_values.size() else ""
	var fields: VBoxContainer = EventSheetPopupUI.form_box()
	if decl.is_dictionary():
		fields.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Key"), key_edit))
	fields.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Value"), value_edit))
	load(_dock.SMALL_PROMPT_PATH).open(_dock, {
		"title": EventSheetL10n.translate("Change this entry?") if editing else EventSheetL10n.translate("Add an entry?"),
		"say": EventSheetL10n.translate("The value is a GDScript expression, written into the list exactly as typed."),
		"body": fields,
		"note": EventSheetL10n.translate("Ctrl+Z undoes it."),
		"main": EventSheetL10n.translate("Apply"),
		"on_main": func() -> void:
			var applied: bool = _dock._perform_undoable_sheet_edit("Edit Entry", func() -> bool:
				return set_collection_entry(decl, entry_index, key_edit.text, value_edit.text))
			if applied:
				_dock._mark_dirty("Updated entry." if editing else "Added entry."),
	})
	if decl.is_dictionary() and not editing:
		key_edit.grab_focus()
	else:
		value_edit.grab_focus()
		value_edit.select_all()


## Thin delegate: the mutation itself lives on CollectionDeclRow.set_entry, the single path the
## entry dialog, the inline value edit, and the public API all share.
static func set_collection_entry(decl: CollectionDeclRow, entry_index: int, key_text: String, value_text: String) -> bool:
	if decl == null:
		return false
	return decl.set_entry(entry_index, key_text, value_text)

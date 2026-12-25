@tool
class_name SaidAndWrittenTest
extends RefCounted

# Godot EventSheets - what was said, and nothing else, is what is written.
#
# A row added after a variable was made from its own window lands on the event in the sheet; a variable of this
# sheet is never taken for a global of the same name; text joined to a number offers str() for a variable whose
# type is known; and no sentence that names another thing, or says a thing is not to happen, deletes, hides or
# quits. Typed into the real add window and the quick add box.

const SUPPORT := preload("res://tests/support.gd")
const PHRASES := preload("res://tests/search_phrases_test.gd")
const RowSearch := preload("res://addons/eventsheet/editor/row_search.gd")
const LiveRows := preload("res://addons/eventsheet/editor/dock/live_rows.gd")
const GlobalsWindow := preload("res://addons/eventsheet/editor/dock/global_variable_window.gd")
const NAME := "said_and_written_test"
const SOURCE := "extends CharacterBody2D\n\nvar health: int = 3\nvar score: int = 0\nvar title: String = \"\"\n"
const GLOBAL := "SaidProbe"

const TOUCHES_NO_MORE := "if not ($\"../Coin\".overlaps_body(get_tree().get_first_node_in_group(\"player\"))): / pass"

## Quick add with an event selected: [typed, what it writes].
const WRITTEN: Array = [
	["kill enemy", "$\"../Enemy\".queue_free()"], ["kill the coin", "$\"../Coin\".queue_free()"],
	["kill gate", "$\"../Gate\".queue_free()"], ["destroy enemy", "$\"../Enemy\".queue_free()"], ["kill", "queue_free()"],
	["kill player", "queue_free()"],
	["never delete coin", ""], ["never destroy coin", ""], ["avoid destroying coin", ""], ["no delete coin", ""],
	["without destroying coin", ""], ["prevent destroying coin", ""], ["never hide coin", ""], ["hide all but coin", ""],
	["hide everything except coin", ""], ["destroy everything but coin", ""], ["never kill", ""], ["hide coin", "$\"../Coin\".hide()"],
	["score - 1", "score -= 1"], ["score - 5", "score -= 5"], ["health - 10", "health -= 10"], ["health-10", "health -= 10"],
	["sleep ball", "$\"../Ball\".sleeping = true"], ["sleep the ball", "$\"../Ball\".sleeping = true"],
	["wake ball", "$\"../Ball\".sleeping = false"], ["freeze ball", "$\"../Ball\".freeze = true"],
	["unfreeze ball", "$\"../Ball\".freeze = false"],
	["close door", ""], ["close gate", ""], ["close shop", ""], ["close the game", "get_tree().quit()"],
	["player no longer touches coin", TOUCHES_NO_MORE], ["no longer touches coin", TOUCHES_NO_MORE],
	["quit game", "get_tree().quit()"], ["exit game", "get_tree().quit()"],
]

## Add event: [typed, the highlighted row].
const ASKED: Array = [
	["left mouse released", "Core::MouseButtonEventReleased button=MOUSE_BUTTON_LEFT"],
	["right mouse released", "Core::MouseButtonEventReleased button=MOUSE_BUTTON_RIGHT"],
	["released left mouse", "Core::MouseButtonEventReleased button=MOUSE_BUTTON_LEFT"],
	["left mouse pressed", "Core::MouseButtonEventPressed button=MOUSE_BUTTON_LEFT"],
	["space key released", "Core::KeyEventReleased key=KEY_SPACE"],
	["animation finished", "Core::OnAnimationFinished @ ../Animator"],
	["animation is playing", "Core::IsSpriteAnimationPlaying"],
	["animation playing", "Core::IsSpriteAnimationPlaying"],
	["on ground", "Core::IsOnFloor"], ["on the ground", "Core::IsOnFloor"], ["is on the ground", "Core::IsOnFloor"],
	["left the ground", "Core::OnLeftTheGround"],
	["never hide coin", ""], ["score never above 5", ""],
	["no flashing", "Core::NoFlashing"],
	["score no more than 5", "Core::CompareVar op=<= value=5 var_name=score"],
]

## Sentences about the ground that must not lead with leaving it.
const ON_IT: PackedStringArray = ["touches ground", "touching ground", "touching the ground"]


static func run() -> bool:
	EventSheetPackLibrary.warm_search()
	EventSheetPackLibrary.finish_warm()
	var path: String = SUPPORT.own_path("said_and_written/player.gd")
	FileAccess.open(path, FileAccess.WRITE).store_string(SOURCE)
	var root: Node = PHRASES._level(load(path) as Script, "CharacterBody2D", true)
	for extra: Array in [["Door", Area2D.new()], ["Gate", Node2D.new()], ["Ball", RigidBody2D.new()]]:
		(extra[1] as Node).name = extra[0]
		root.add_child(extra[1])
		(extra[1] as Node).owner = root
	var sheet: EventSheetResource = SUPPORT.reopen(SOURCE, true, path)
	sheet.external_source_path = path
	var made: Dictionary = PHRASES._picker(sheet, root)
	var picker: ACEPickerDialog = made["picker"]
	var ok: bool = _only_what_was_said(picker, root, path)
	ok = _a_scene_field_takes_no_number(picker) and ok
	ok = _this_sheets_own_variable_first(picker._registry, root, sheet) and ok
	ok = _the_row_lands_after_new_variable(picker._registry, root, path) and ok
	ok = _held_rows_are_found_again() and ok
	ok = _text_and_a_known_number(picker._registry, sheet) and ok
	ok = _a_number_opens_no_list() and ok
	(made["host"] as Node).free()
	root.free()
	return ok


static func _only_what_was_said(picker: ACEPickerDialog, root: Node, path: String) -> bool:
	var pins: Array = []
	for row: Array in WRITTEN:
		pins.append(["quick add: %s" % row[0], PHRASES._written(picker, root, path, true, row[0]), row[1]])
	picker.open("append_action", false, null)
	for row: Array in WRITTEN:
		if str(row[1]).is_empty():
			pins.append(["Add action highlights nothing: %s" % row[0], PHRASES._highlighted(picker, row[0]), ""])
	picker.open("new_event", false, null)
	for row: Array in ASKED:
		pins.append(["Add event: %s" % row[0], PHRASES._highlighted(picker, row[0]), row[1]])
	for typed: String in ON_IT:
		pins.append(["Add event is not about leaving: %s" % typed,
			PHRASES._highlighted(picker, typed).contains("LeftTheGround"), false])
	return SUPPORT.pins(NAME, pins)


## The 2 of "go to level 2" is no file: the window opens the scene field as it always does.
static func _a_scene_field_takes_no_number(picker: ACEPickerDialog) -> bool:
	var opened: Array = []
	var listener: Callable = func(definition: ACEDefinition, context: Dictionary) -> void:
		opened.append([definition.id, context.get("existing_params", {})])
	picker.ace_selected.connect(listener)
	for typed: String in ["go to level 2", "subtract 5 score"]:
		picker.open("append_action", false, null)
		PHRASES._highlighted(picker, typed)
		picker._activate_first_match()
	picker.ace_selected.disconnect(listener)
	return SUPPORT.pins(NAME, [["what the parameters window is given", opened,
		[["ChangeScene", {}], ["SubtractVar", {"var_name": "score", "amount": "5"}]]]])


## A global of the same name is only taken when it is asked for, however many nodes the scene has.
static func _this_sheets_own_variable_first(registry: EventSheetACERegistry, root: Node, sheet: EventSheetResource) -> bool:
	var globals_path: String = SUPPORT.own_path("said_and_written/globals.gd")
	FileAccess.open(globals_path, FileAccess.WRITE).store_string("extends Node\n\nvar score: int = 0\nvar lives: int = 3\n")
	ProjectSettings.set_setting("autoload/%s" % GLOBAL, "*" + globals_path)
	var theirs: String = "%s.score" % GLOBAL
	var led: Dictionary = {}
	var added: Array[Node] = []
	for count: int in 21:
		var made: Dictionary = PHRASES._picker(sheet, root)
		var picker: ACEPickerDialog = made["picker"]
		picker.set_variable_catalog_provider(func() -> Array[Dictionary]: return GlobalsWindow.offered_entries(sheet))
		for row: Array in [["append_action", "add 1 to score"], ["append_action", "subtract 3 from score"],
				["new_event", "score is less than 2"], ["append_action", "add 1 to %s score" % GLOBAL],
				["append_action", "add 1 to %s" % theirs], ["append_action", "add 1 to lives"]]:
			picker.open(row[0], false, null)
			(led.get_or_add(row[1], {}) as Dictionary)[PHRASES._highlighted(picker, row[1])] = true
		if count == 0:
			picker.open("append_action", false, null)
			PHRASES._highlighted(picker, "add 1 to %s" % theirs)
			led["label"] = {_selected_text(picker): true}
		(made["host"] as Node).free()
		var node := Node2D.new()
		node.name = "Extra%d" % count
		root.add_child(node)
		node.owner = root
		added.append(node)
	for node: Node in added:
		node.free()
	ProjectSettings.set_setting("autoload/%s" % GLOBAL, null)
	return SUPPORT.pins(NAME, [
		["add 1 to score, over 21 scenes", led["add 1 to score"].keys(), ["Core::AddVar var_name=score"]],
		["subtract 3 from score", led["subtract 3 from score"].keys(), ["Core::SubtractVar var_name=score"]],
		["score is less than 2", led["score is less than 2"].keys(), ["Core::CompareVar op=< value=2 var_name=score"]],
		["the global asked for by its owner", led["add 1 to %s score" % GLOBAL].keys(), ["Core::AddVar var_name=%s" % theirs]],
		["and written as code", led["add 1 to %s" % theirs].keys(), ["Core::AddVar var_name=%s" % theirs]],
		["a global no variable here is called", led["add 1 to lives"].keys(), ["Core::AddVar var_name=%s.lives" % GLOBAL]],
		["its row says whose it is", led["label"].keys(), ["Add to  ·  %s" % theirs]],
	])


## Add to, New variable..., Done: the row is in the event the sheet holds, and in the script.
static func _the_row_lands_after_new_variable(registry: EventSheetACERegistry, root: Node, path: String) -> bool:
	var dock: EventSheetDock = PHRASES._box(registry, root, path, true)["dock"]
	dock.get_current_sheet().variables.clear()
	dock.get_current_sheet().events = dock.get_current_sheet().events.filter(
		func(row: Resource) -> bool: return row is EventRow) as Array[Resource]
	var opened_on: EventRow = dock.get_current_sheet().events[-1]
	var dialog: ACEParamsDialog = dock._ace_params
	# The globals of the project this runs in are no part of it.
	dialog._variable_names_provider = func() -> Array: return dock.get_current_sheet().variables.keys()
	dialog.open_with_values(registry.find_definition("Core", "AddVar"),
		{"mode": "append_action", "selected_resource": opened_on}, {})
	var waiting: bool = dialog._fields["var_name"] is LineEdit
	(dialog._fields["amount"] as TextEdit).text = "7"
	dock._create_variable_quickfix("tally")
	# In the editor the edit is a step of the undo history, which puts a copy of the sheet in its place.
	dock._restore_sheet_snapshot(dock._capture_sheet_snapshot())
	dialog._refresh_variable_context()
	dialog.open_with_values(dialog._definition, dialog._context, {"amount": "7"})
	dialog._commit(false)
	var live: EventRow = dock.get_current_sheet().events[-1]
	var written: String = str(EventSheetCompiler.echo(dock.get_current_sheet()).get("output", ""))
	var pins: Array = [
		["there was no variable to choose", waiting, true],
		["the sheet holds a copy of the event", live == opened_on, false],
		["the action is in it", live.actions.size(), 1],
		["and in the script", written.contains("tally += 7"), true],
	]
	# An event that is gone takes nothing, and that is what is said.
	var gone := EventRow.new()
	gone.event_uid = "gone"
	dock._ace_apply._apply_ace_definition(registry.find_definition("Core", "QueueFree"), {},
		{"mode": "append_action", "selected_resource": gone})
	pins.append(["a row for an event that is gone is said to be lost", [gone.actions.size(), dock._status_label.text],
		[0, "⚠  Nothing added: the event this was for is no longer in the sheet."]])
	dock.free()
	return SUPPORT.pins(NAME, pins)


static func _held_rows_are_found_again() -> bool:
	var sheet := EventSheetResource.new()
	var outer := EventRow.new()
	outer.event_uid = "outer"
	var inner := EventRow.new()
	inner.event_uid = "inner"
	outer.sub_events.append(inner)
	var chosen := MatchRow.new()
	for pattern: String in ["1", "2", "3", "3"]:
		var branch := MatchCase.new()
		branch.pattern = pattern
		chosen.cases.append(branch)
	inner.actions.append(chosen)
	var group := EventGroup.new()
	group.group_uid = "group"
	group.events.append(outer)
	sheet.events.append(group)
	var function := EventFunction.new()
	function.function_name = "score_up"
	sheet.functions.append(function)
	var copy: EventSheetResource = sheet.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	var copied_inner: EventRow = ((copy.events[0] as EventGroup).events[0] as EventRow).sub_events[0]
	var branches: Array[MatchCase] = (copied_inner.actions[0] as MatchRow).cases
	return SUPPORT.pins(NAME, [
		["an event under a group and an event", LiveRows.find(copy, inner) == copied_inner, true],
		["a group", LiveRows.find(copy, group) == copy.events[0], true],
		["a function", LiveRows.find(copy, function) == copy.functions[0], true],
		["a branch of a match", LiveRows.find(copy, chosen.cases[1]) == branches[1], true],
		["one of two branches alike is not guessed", LiveRows.find(copy, chosen.cases[2]), null],
		["a row that is there is itself", LiveRows.find(copy, branches[3]) == branches[3], true],
		["a batch follows its events", LiveRows.live_context(copy, {"mode": "batch_edit_params",
			"batch_targets": [{"event": inner, "index": 2}]})["batch_targets"][0]["event"] == copied_inner, true],
	])


static func _text_and_a_known_number(registry: EventSheetACERegistry, sheet: EventSheetResource) -> bool:
	var host := Node.new()
	var dialog := ACEParamsDialog.new()
	dialog.init_dialog(host, registry)
	dialog.set_lint_context_provider(func() -> EventSheetResource: return sheet)
	var pins: Array = []
	for typed: String in ["\"Score: \" + score", "\"Score: \" + score + \"!\""]:
		dialog.open_with_values(registry.find_definition("Core", "SetVar"), {}, {"var_name": "title", "value": typed})
		_check_the_value(dialog)
		var note: Dictionary = dialog._note_for("value")
		pins.append(["%s says the real reason" % typed, note.get("body", ""), "Only text can be joined to text with +."])
		var offers: Array = dialog._fix_offers("value", note)
		pins.append(["%s offers one button" % typed, offers.map(func(offer: Dictionary) -> String: return offer["text"]),
			["Wrap in str()"]])
		if offers.is_empty():
			continue
		(offers[0]["pressed"] as Callable).call()
		_check_the_value(dialog)
		pins.append(["%s is then right" % typed, [(dialog._fields["value"] as TextEdit).text, dialog._note_for("value").get("level", "")],
			[typed.replace("+ score", "+ str(score)"), ""]])
	dialog.open_with_values(registry.find_definition("Core", "SetVar"), {}, {"var_name": "title", "value": "\"Score: \" & score"})
	_check_the_value(dialog)
	pins.append(["joined with & it reads as str()", [dialog._note_for("value").get("level", ""), dialog._note_for("value").get("body", "")],
		["note", "\"Score: \" + str(score)"]])
	host.free()
	return SUPPORT.pins(NAME, pins)


static func _check_the_value(dialog: ACEParamsDialog) -> void:
	dialog._validate_expression_field(dialog._fields["value"])
	dialog._run_type_check(dialog._fields["value"])


static func _a_number_opens_no_list() -> bool:
	var pins: Array = []
	for typed: String in ["5", "0", "12", "1.5", "2.", "velocity.x + 5"]:
		pins.append(["no list under %s" % typed, EventSheetCompletionPopup.wants_list(typed), false])
	for typed: String in ["level2", "wave_1.", "load(\"res://level_2", "KEY_5"]:
		pins.append(["a list under %s" % typed, EventSheetCompletionPopup.wants_list(typed), true])
	return SUPPORT.pins(NAME, pins)


static func _selected_text(picker: ACEPickerDialog) -> String:
	var item: TreeItem = picker._tree.get_selected()
	return "" if item == null else item.get_text(0).trim_prefix("★ ")

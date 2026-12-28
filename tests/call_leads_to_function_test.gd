# EventForge - a row that calls a function of the sheet leads to it: a Ctrl+Click on the name, Go to
# Function on the right-click menu (only on such a row), and hover words that name the parameters.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "call_leads_to_function_test"
const NAVIGATE := "res://addons/eventsheet/editor/dock/navigate.gd"


static func run() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.set_undo_redo_manager(UndoRedo.new())
	dock.setup(_sheet())
	var passed: bool = _which_rows_are_calls(dock._current_sheet)
	passed = _the_menu_offers_it_only_on_a_call(dock) and passed
	passed = _only_the_name_answers(dock) and passed
	dock.free()
	return passed


static func _call(ace_id: String, template: String, params: Dictionary) -> ACEAction:
	var action := ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = ace_id
	action.codegen_template = template
	action.params = params
	return action


static func _sheet() -> EventSheetResource:
	var sheet := EventSheetResource.new()
	sheet.host_class = "Node"
	var function := EventFunction.new()
	function.function_name = "heal"
	function.description = "Gives back some health."
	var amount: ACEParam = ACEParam.of("amount", "int", 1, "", "How many points come back.")
	function.params.append(amount)
	var loud: ACEParam = ACEParam.of("loud", "bool", false)
	loud.gdscript_default = "false"
	function.params.append(loud)
	sheet.functions.append(function)
	var row := EventRow.new()
	row.event_uid = "calls"
	row.trigger_provider_id = "Core"
	row.trigger_id = "OnReady"
	row.actions.append(_call("CallFunction", "{function_name}({args})", {"function_name": "heal", "args": "5"}))
	row.actions.append(_call("PrintLog", "print({message})", {"message": "\"heal(1)\""}))
	sheet.events.append(row)
	return sheet


static func _which_rows_are_calls(sheet: EventSheetResource) -> bool:
	var navigate: GDScript = load(NAVIGATE)
	var named: Callable = func(ace: Resource) -> String:
		var function: EventFunction = navigate.called_function(sheet, ace)
		return "" if function == null else function.function_name
	var condition := ACECondition.new()
	condition.provider_id = "Core"
	condition.ace_id = "ExpressionIsTrue"
	condition.params = {"expr": "not self.heal(1)"}
	var two_calls := ACECondition.new()
	two_calls.provider_id = "Core"
	two_calls.ace_id = "ExpressionIsTrue"
	two_calls.params = {"expr": "heal(1) and heal(2)"}
	var line := RawCodeRow.new()
	line.code = "await heal(int(2.0))"
	var twice: EventSheetResource = sheet.duplicate(true)
	twice.functions.append(twice.functions[0].duplicate(true))
	return SUPPORT.pins(TEST_NAME, [
		["a Call row", named.call(_call("CallFunction", "", {"function_name": "heal"})), "heal"],
		["a call on self", named.call(_call("CallMethod", "", {"target": "self", "method": "heal"})), "heal"],
		["a call on another object is not this sheet's", named.call(_call("CallMethod", "", {"target": "other", "method": "heal"})), ""],
		["a condition that is one call", named.call(condition), "heal"],
		["a condition that is more than one call", named.call(two_calls), ""],
		["a line that is one call", named.call(line), "heal"],
		["a row that only mentions the name", named.call(sheet.events[0].actions[1]), ""],
		["a name two functions share goes nowhere", navigate.called_function(twice, sheet.events[0].actions[0]) == null, true],
		["the hover words name the parameters that are written about", navigate.call_words(sheet, sheet.events[0].actions[0]),
			"Gives back some health.\n\namount (int): How many points come back."],
	])


static func _cell(dock: EventSheetDock, ace_index: int) -> Array:
	var view: EventSheetViewport = dock._active_view()
	for i: int in range(view.get_row_tree().size() + 4):
		var row: EventRowData = view._row_at(i)
		if row == null:
			continue
		for span: EventSheetSemanticSpan in row.spans:
			if str(span.metadata.get("kind", "")) == "action" and int(span.metadata.get("ace_index", -1)) == ace_index:
				return [row, span]
	return []


static func _offered(dock: EventSheetDock, cell: Array) -> bool:
	dock._context_row = cell[0]
	dock._context_hit = {"span_metadata": (cell[1] as EventSheetSemanticSpan).metadata}
	dock._navigate.offer_function(dock._action_context_menu)
	return dock._action_context_menu.get_item_index(load(NAVIGATE).MENU_GO_TO_FUNCTION) >= 0


static func _the_menu_offers_it_only_on_a_call(dock: EventSheetDock) -> bool:
	var call_cell: Array = _cell(dock, 0)
	var other_cell: Array = _cell(dock, 1)
	if call_cell.is_empty() or other_cell.is_empty():
		return SUPPORT.check(TEST_NAME, "both cells are drawn", false, true)
	var rows: Array = [
		["a call offers Go to Function", _offered(dock, call_cell), true],
		["any other row does not", _offered(dock, other_cell), false],
		["and it comes back once", _offered(dock, call_cell) and _offered(dock, call_cell), true],
	]
	dock._action_context_menu.id_pressed.emit(load(NAVIGATE).MENU_GO_TO_FUNCTION)
	var selected: EventRowData = dock._active_view().get_selected_row_data()
	rows.append(["choosing it selects the function",
		selected != null and selected.source_resource == dock._current_sheet.functions[0], true])
	return SUPPORT.pins(TEST_NAME, rows)


static func _only_the_name_answers(dock: EventSheetDock) -> bool:
	var cell: Array = _cell(dock, 0)
	if cell.is_empty():
		return SUPPORT.check(TEST_NAME, "the call is drawn", false, true)
	var span: EventSheetSemanticSpan = cell[1]
	var font: Font = ThemeDB.fallback_font
	var function: EventFunction = dock._current_sheet.functions[0]
	span.metadata["text_at"] = Vector2(100.0, 14.0)
	var name_end: float = 100.0 + font.get_string_size("heal", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14).x
	var navigate: GDScript = load(NAVIGATE)
	return SUPPORT.pins(TEST_NAME, [
		["a point on the name", navigate.on_name(cell[0], span.metadata, function, 102.0, font), true],
		["a point past the name", navigate.on_name(cell[0], span.metadata, function, name_end + 6.0, font), false],
		["a point before the words", navigate.on_name(cell[0], span.metadata, function, 60.0, font), false],
	])

# Godot EventSheets - the variables one event keeps, in the script: declared above the `if` when the
# event's own condition says them, and under a name of their own when the function already has that
# one. Every script here must load, and open and save as the same bytes.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const NAME := "kept_variable_names_test"
const IF := EventRow.ElseMode.NONE
const ELSE := EventRow.ElseMode.ELSE
const ELIF := EventRow.ElseMode.ELIF


static func run() -> bool:
	var rows: Array = []
	for case: Array in _cases():
		var sheet: EventSheetResource = EventSheetResource.new()
		sheet.host_class = "Node2D"
		sheet.events.append_array(case[1])
		rows.append_array(_pins(case[0], sheet, case[2]))
	rows.append_array(_function_parameter())
	rows.append_array(_window())
	rows.append_array(_copied())
	return SUPPORT.pins(NAME, rows)


static func _pins(label: String, sheet: EventSheetResource, expected: String) -> Array:
	var path: String = SUPPORT.own_path("kept.gd")
	var output: String = SUPPORT.compile_output(sheet, path)
	var script: GDScript = GDScript.new()
	script.source_code = output
	return [
		[label, output.substr(output.find("\nfunc ") + 1).get_slice(":\n", 0) + ":\n" + output.substr(output.find(":\n", output.find("\nfunc ")) + 2).strip_edges(false), expected],
		["%s: loads" % label, script.reload(), OK],
		["%s: opens and saves the same" % label, SUPPORT.reemit(output, path), output],
	]


static func _cases() -> Array:
	return [
		["two events keep the same name", [_event([_kept("near")], ["print(near, \"near\", $near)"]),
				_event([_kept("near", 5)], ["print(near)", "near += 1"])],
			"func _ready() -> void:\n\tvar near: int = 3\n\tprint(near, \"near\", $near)\n\tvar near_2: int = 5\n\tprint(near_2)\n\tnear_2 += 1"],
		["three of them", [_event([_kept("near")], ["print(near)"]), _event([_kept("near")], ["print(near)"]), _event([_kept("near")], ["print(near)"])],
			"func _ready() -> void:\n\tvar near: int = 3\n\tprint(near)\n\tvar near_2: int = 3\n\tprint(near_2)\n\tvar near_3: int = 3\n\tprint(near_3)"],
		["its own condition says it", [_event([_kept("near"), _kept("far")], ["near = far"], ["near > 2"])],
			"func _ready() -> void:\n\tvar near: int = 3\n\tif near > 2:\n\t\tvar far: int = 3\n\t\tnear = far"],
		["two conditions say it", [_event([_kept("near")], ["print(near)"], ["near > 2"]), _event([_kept("near")], ["print(near)"], ["near > 3"])],
			"func _ready() -> void:\n\tvar near: int = 3\n\tif near > 2:\n\t\tprint(near)\n\tvar near_2: int = 3\n\tif near_2 > 3:\n\t\tprint(near_2)"],
		["two events with conditions of their own keep their names", [_event([_kept("near")], ["print(near)"], ["visible"]), _event([_kept("near")], ["print(near)"], ["visible"])],
			"func _ready() -> void:\n\tif visible:\n\t\tvar near: int = 3\n\t\tprint(near)\n\tif visible:\n\t\tvar near: int = 3\n\t\tprint(near)"],
		["inside an if under one the function has", [_event([_kept("near")], ["print(near)"]), _event([_kept("near")], ["print(near)"], ["visible"])],
			"func _ready() -> void:\n\tvar near: int = 3\n\tprint(near)\n\tif visible:\n\t\tvar near_2: int = 3\n\t\tprint(near_2)"],
		["an Else If says it", [_event([], ["print(1)"], ["visible"]), _event([_kept("near")], ["print(near)"], ["near > 2"], ELIF), _event([_kept("near")], ["print(near)"], [], ELSE)],
			"func _ready() -> void:\n\tvar near: int = 3\n\tif visible:\n\t\tprint(1)\n\telif near > 2:\n\t\tprint(near)\n\telse:\n\t\tvar near_2: int = 3\n\t\tprint(near_2)"],
		["an event that is off stands inside the chain", [_event([], ["print(1)"], ["visible"]), _off(_event([_kept("near")], ["print(near)"], ["near > 1"])), _event([_kept("near")], ["print(near)"], ["near > 2"], ELIF)],
			"func _ready() -> void:\n\tvar near: int = 3\n\tif visible:\n\t\tprint(1)\n\telif near > 2:\n\t\tprint(near)"],
		["an event inside another", [_nested()],
			"func _ready() -> void:\n\tvar near: int = 3\n\tprint(near)\n\tvar near_2: int = 7\n\tprint(near_2)\n\tif near > 1:\n\t\tprint(near)"],
		["a code row below declares it", [_event([_kept("near")], ["print(near)"]), _event([], ["var near := 5\nprint(near)"])],
			"func _ready() -> void:\n\tvar near_2: int = 3\n\tprint(near_2)\n\tvar near := 5\n\tprint(near)"],
		["a code row above declares it", [_event([], ["var near := 5\nprint(near)"]), _event([_kept("near")], ["if near:\n\tprint({near = near})"])],
			"func _ready() -> void:\n\tvar near := 5\n\tprint(near)\n\tvar near_2: int = 3\n\tif near_2:\n\t\tprint({near = near_2})"],
		["the free name is really free", [_event([_kept("near"), _kept("near_2")], ["print(near, near_2)"]), _event([_kept("near")], ["print(near)"])],
			"func _ready() -> void:\n\tvar near: int = 3\n\tvar near_2: int = 3\n\tprint(near, near_2)\n\tvar near_3: int = 3\n\tprint(near_3)"],
		["one starts from another, and a condition says it", [_event([_kept("near"), _kept("far", "near * 2", true)], ["print(far)"], ["far > 2"])],
			"func _ready() -> void:\n\tvar near: int = 3\n\tvar far: int = near * 2\n\tif far > 2:\n\t\tprint(far)"],
		["an If and its Else If each keep one", [_event([_kept("near", 2)], ["print(near)"], ["visible"]), _event([_kept("near", 9)], ["print(near)"], ["near > 5"], ELIF)],
			"func _ready() -> void:\n\tvar near: int = 9\n\tif visible:\n\t\tvar near_2: int = 2\n\t\tprint(near_2)\n\telif near > 5:\n\t\tprint(near)"],
		["an Else If starts one from the other", [_event([_kept("near", 1)], ["print(near)"]), _event([], ["print(1)"], ["visible"]),
				_event([_kept("near", 9), _kept("far", "near * 2", true)], ["print(near, far)"], ["far > 3"], ELIF)],
			"func _ready() -> void:\n\tvar near: int = 1\n\tprint(near)\n\tvar near_2: int = 9\n\tvar far: int = near_2 * 2\n\tif visible:\n\t\tprint(1)\n\telif far > 3:\n\t\tprint(near_2, far)"],
		["the If has the other's starting name too", [_event([_kept("near", 1)], ["print(near)"], ["visible"]),
				_event([_kept("near", 9), _kept("far", "near * 2", true)], ["print(near, far)"], ["far > 3"], ELIF)],
			"func _ready() -> void:\n\tvar near: int = 9\n\tvar far: int = near * 2\n\tif visible:\n\t\tvar near_2: int = 1\n\t\tprint(near_2)\n\telif far > 3:\n\t\tprint(near, far)"],
		["the first of a chain is off", [_off(_event([], ["print(0)"], ["visible"])), _event([], ["print(1)"], ["rotation > 1"], ELIF), _event([_kept("near", 9)], ["print(near)"], ["near > 3"], ELIF)],
			"func _ready() -> void:\n\tvar near: int = 9\n\tif rotation > 1:\n\t\tprint(1)\n\telif near > 3:\n\t\tprint(near)"],
		["an If that reads the script's own of that name", [_event([], ["print(rotation)"], ["visible"]), _event([_kept("rotation", 9)], ["print(rotation)"], ["rotation > 3"], ELIF)],
			"func _ready() -> void:\n\tvar rotation_2: int = 9\n\tif visible:\n\t\tprint(rotation)\n\telif rotation_2 > 3:\n\t\tprint(rotation_2)"],
		["two of one name with an accent", [_event([_kept("été")], ["print(été)"]), _event([_kept("été")], ["print(été)"])],
			"func _ready() -> void:\n\tvar été: int = 3\n\tprint(été)\n\tvar été_2: int = 3\n\tprint(été_2)"],
		["a For each says it", [_for_each()],
			"func _ready() -> void:\n\tvar near: int = 3\n\tfor one in range(near):\n\t\tvar far: int = 3\n\t\tprint(one, far)"],
	]


## A parameter of the function already has the name.
static func _function_parameter() -> Array:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	var event_function: EventFunction = EventFunction.new()
	event_function.function_name = "aim"
	var param: ACEParam = ACEParam.new()
	param.id = "near"
	param.type_name = "int"
	event_function.params.append(param)
	var event: EventRow = _event([_kept("near")], ["print(near)"])
	event.trigger_provider_id = ""
	event.trigger_id = ""
	event_function.events.append(event)
	sheet.functions.append(event_function)
	return _pins("a parameter has it", sheet, "func aim(near: int) -> void:\n\tvar near_2: int = 3\n\tprint(near_2)")


## A copied event brings the variable whose starting value is code, still as code.
static func _copied() -> Array:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	var event: EventRow = _event([_kept("near", 2), _kept("far", "near * 2", true)], ["print(far)"])
	sheet.events.append_array(EventSheetSnippet.deserialize(EventSheetSnippet.serialize_rows([event], sheet))["rows"])
	return _pins("a copied event", sheet, "func _ready() -> void:\n\tvar near: int = 2\n\tvar far: int = near * 2\n\tprint(far)")


## Add Variable refuses a name an event already keeps, wherever that event is.
static func _window() -> Array:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.events.append(_nested())
	var names: GDScript = load("res://addons/eventsheet/editor/taken_names.gd")
	return [
		["the window refuses it", names.problem("near", names.of(sheet), "Node2D"), "\"near\" is already a variable here - pick another name."],
		["and takes another", names.problem("close_by", names.of(sheet), "Node2D"), ""],
	]


static func _nested() -> EventRow:
	var outer: EventRow = _event([_kept("near")], ["print(near)"])
	outer.sub_events.append(_event([_kept("near", 7)], ["print(near)"]))
	outer.sub_events.append(_event([], ["print(near)"], ["near > 1"]))
	return outer


static func _for_each() -> EventRow:
	var event: EventRow = _event([_kept("near"), _kept("far")], ["print(one, far)"])
	var pick: PickFilter = PickFilter.new()
	pick.collection_value = "range(near)"
	pick.iterator_name = "one"
	event.pick_filters.append(pick)
	return event


static func _off(event: EventRow) -> EventRow:
	event.enabled = false
	return event


static func _kept(kept_name: String, value: Variant = 3, as_code: bool = false) -> LocalVariable:
	var local: LocalVariable = LocalVariable.new()
	local.name = kept_name
	local.type_name = "int"
	local.default_value = value
	local.expression_default = as_code
	return local


static func _event(kept: Array, code: Array, conditions: Array = [], else_mode: int = IF) -> EventRow:
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	event.else_mode = else_mode as EventRow.ElseMode
	event.local_variables.append_array(kept)
	for line: String in code:
		var raw: RawCodeRow = RawCodeRow.new()
		raw.code = line
		event.actions.append(raw)
	for expression: String in conditions:
		var condition: ACECondition = ACECondition.new()
		condition.provider_id = "Core"
		condition.ace_id = "ExpressionIsTrue"
		condition.params = {"expr": expression}
		event.conditions.append(condition)
	return event

# Godot EventSheets - a rename reaches a line that sets something named like a property of Godot. An opened file
# reads `position = 5` as the row that sets the position, whose line says `position` itself and in none of its
# values. The parameter, the local or the variable of that name is renamed there too, and only there: not where
# the row acts on another object.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const RECEIPT := preload("res://addons/eventsheet/editor/dock/rename_receipt.gd")
const NAME := "rename_built_in_line_test"

## [the class extended, the name, its type, its first value]
const NAMES: Array = [
	["Node", "amount", "int", "2"],
	["Node2D", "position", "Vector2", "Vector2.ZERO"],
	["CharacterBody2D", "velocity", "Vector2", "Vector2.ZERO"],
	["Node", "value", "int", "2"],
	["Node", "scale", "float", "2.0"],
	["Node", "volume_db", "float", "2.0"],
	["Node", "frame", "int", "2"],
	["Node", "visible", "bool", "true"],
	["Node", "modulate", "Color", "Color.RED"],
	["Node", "speed", "int", "2"],
]
## The lines of a body. `N` is the name, and stays the name in a text, in a comment's node path and on another object.
const LINES: Array = [
	"N = START",
	"N = N",
	"N = [N, N][1]",
	"N = (\n\t\tN if N == N\n\t\telse START\n\t)",
	"N = N  # keeps N",
	"if N == START:\n\t\tN = START",
	"if N:\n\t\tprint(N)",
	"if not N:\n\t\tN = START",
	"prints(\"N\", N)",
	"$Other.N = N",
	"for turn in 2:\n\t\tN = N",
	"match N:\n\t\tSTART:\n\t\t\tN = START",
	"var kept := N\n\tN = kept",
	"return N",
]


static func run() -> bool:
	var rows: Array = []
	for entry: Array in NAMES:
		rows.append_array(_parameter(entry, false))
		rows.append_array(_parameter(entry, true))
		rows.append_array(_variable(entry))
	rows.append_array(_reported())
	rows.append_array(_other_object())
	rows.append_array(_through_the_window())
	rows.append_array(_kept_line())
	rows.append_array(_inlined())
	return SUPPORT.pins(NAME, rows)


## Every line as a function of its own. In `said` a name to be renamed is written `N`, one that stays `M`.
static func _script(entry: Array, typed: bool, member: bool, name: String) -> String:
	var head: String = "%s: %s = %s" % [name, entry[2], entry[3]] if typed else "%s := %s" % [name, entry[3]]
	var parts: PackedStringArray = PackedStringArray(["extends %s" % entry[0]])
	if member:
		parts[0] += "\n\nvar %s" % head
	for index: int in range(LINES.size()):
		var line: String = str(LINES[index]).replace("\"N\"", "\"%s\"" % entry[1]).replace("$Other.N", "$Other.%s" % entry[1])
		line = RegEx.create_from_string("\\bN\\b").sub(line, name, true).replace("START", str(entry[3]))
		parts.append("func g_%d(%s):\n\t%s" % [index, "" if member else head, line])
	return "\n\n\n".join(parts) + "\n"


static func _sheet(source: String) -> EventSheetResource:
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	sheet.external_source_path = SUPPORT.own_path("rename_built_in_line.gd")
	return sheet


static func _written(sheet: EventSheetResource) -> String:
	return str(EventSheetCompiler.echo(sheet).get("output", ""))


static func _loads(source: String) -> bool:
	var script: GDScript = GDScript.new()
	script.source_code = source
	return script.reload() == OK


## Each action and condition as the kind of row it is, to hold a renamed sheet up against the file opened again.
static func _kinds(sheet: EventSheetResource) -> PackedStringArray:
	var kinds: PackedStringArray = PackedStringArray()
	for function: EventFunction in sheet.functions:
		_kinds_in(function.events if not function.events.is_empty() else function.rows, kinds)
	return kinds


static func _kinds_in(rows: Array, into: PackedStringArray) -> void:
	for row: Variant in rows:
		if row is EventRow:
			_kinds_in((row as EventRow).conditions + (row as EventRow).actions + (row as EventRow).sub_events, into)
		elif row is ACEAction or row is ACECondition:
			into.append("%s %s %s" % [row.ace_id, row.params, row.codegen_template])


static func _parameter(entry: Array, typed: bool) -> Array:
	var said: String = "%s %s" % [entry[1], "with a type" if typed else "with :="]
	var source: String = _script(entry, typed, false, entry[1])
	var sheet: EventSheetResource = _sheet(source)
	var rows: Array = [["%s: the script opens as it is" % said, _written(sheet), source]]
	for function: EventFunction in sheet.functions:
		EventSheetRefactor.rename_in_function(function, entry[1], "x", sheet)
		function.params[0].id = "x"
	var output: String = _written(sheet)
	rows.append(["%s: every line of the body follows the parameter" % said, output, _script(entry, typed, false, "x")])
	rows.append(["%s: each row is the one the saved file opens with" % said, _kinds(sheet), _kinds(_sheet(output))])
	return rows


static func _variable(entry: Array) -> Array:
	# A variable of the script may not wear a name its own class has.
	var plain: Array = ["RefCounted"] + entry.slice(1)
	var source: String = _script(plain, true, true, entry[1])
	var sheet: EventSheetResource = _sheet(source)
	EventSheetRefactor.rename_member(sheet, entry[1], "held")
	var output: String = _written(sheet)
	return [
		["%s: every line follows the variable" % entry[1], output, _script(plain, true, true, "held")],
		["%s: each row is the one the saved file opens with, for a variable" % entry[1], _kinds(sheet), _kinds(_sheet(output))],
	]


## The two scripts of the fault, and the lines the Rename window lists.
static func _reported() -> Array:
	var rows: Array = []
	for bodies: Array in [
		["Node", "amount", "2", "amount = 5\n\tprint(amount)"],
		["Node", "amount", "2", "amount = maxi(amount, 0)\n\tprint(amount)"],
		["Node2D", "position", "Vector2.ZERO", "position = position.round()\n\tprint(position)"],
	]:
		var source: String = "extends %s\n\n\nfunc g(%s := %s):\n\t%s\n" % bodies
		var sheet: EventSheetResource = _sheet(source)
		EventSheetRefactor.rename_in_function(sheet.functions[0], bodies[1], "x", sheet)
		(sheet.functions[0] as EventFunction).params[0].id = "x"
		var output: String = _written(sheet)
		rows.append(["%s: %s" % [bodies[1], bodies[3].get_slice("\n", 0)], output,
			RegEx.create_from_string("\\b%s\\b" % bodies[1]).sub(source, "x", true)])
		rows.append(["and Godot loads it", _loads(output), true])
	var held: EventSheetResource = _sheet("extends Node\n\nvar value: int = 2\n\n\nfunc g():\n\tvalue = 5\n\tvalue = maxi(value, 0)\n\t$Bar.value = 3\n")
	rows.append(["the Rename window lists each line once", Array(RECEIPT.shown_lines(held, "value", "held")),
		["value = 5 → held = 5", "var value: int = 2 → var held: int = 2", "value = maxi(value, 0) → held = maxi(held, 0)"]])
	rows.append(["and listing changes nothing", _written(held).contains("\tvalue = 5\n\tvalue = maxi(value, 0)\n\t$Bar.value = 3\n"), true])
	return rows


## A row that names no object acts on the parent in a behaviour, and on the node of a "With node" event.
static func _other_object() -> Array:
	var rows: Array = []
	for place: Array in [
		["on this object", "volume_db", "AudioSetVolume", {"db": "7", "target": ""}, "x = 7"],
		["on a node", "volume_db", "AudioSetVolume", {"db": "volume_db", "target": "$Other"}, "$Other.volume_db = x"],
		["with node", "volume_db", "AudioSetVolume", {"db": "volume_db", "target": ""}, "$Other.volume_db = x"],
		["inside with node", "volume_db", "AudioSetVolume", {"db": "7", "target": ""}, "$Other.volume_db = 7"],
		["on this object, position", "position", "BoundToLayout", {"low": "position", "high": "9"}, "x = x.clamp(x, 9)"],
		["behaviour", "position", "BoundToLayout", {"low": "position", "high": "9"}, "host.position = host.position.clamp(x, 9)"],
	]:
		var sheet: EventSheetResource = EventSheetResource.new()
		sheet.host_class = "Node2D"
		sheet.behavior_mode = place[0] == "behaviour"
		sheet.custom_class_name = "RenamedBehaviour" if sheet.behavior_mode else ""
		var acts: ACEAction = ACEAction.new()
		acts.ace_id = place[2]
		acts.params = place[3]
		var event: EventRow = EventRow.new()
		event.actions.append(acts)
		var outer: EventRow = event
		if place[0] == "inside with node":
			outer = EventRow.new()
			outer.sub_events.append(event)
		outer.with_node_target = "$Other" if str(place[0]).contains("with node") else ""
		var function: EventFunction = EventFunction.new()
		function.function_name = "g"
		function.events.append(outer)
		sheet.functions.append(function)
		EventSheetRefactor.rename_local([event], place[1], "x", sheet)
		rows.append([place[0], _line_with(_written(sheet), " = "), place[4]])
	return rows


static func _line_with(code: String, piece: String) -> String:
	for line: String in code.get_slice("func g()", 1).split("\n"):
		if line.contains(piece):
			return line.strip_edges()
	return ""


## The Edit Parameter window, and one undo.
static func _through_the_window() -> Array:
	var source: String = "extends Node2D\n\n\nfunc g(position := Vector2.ZERO):\n\tposition = position.round()\n\tprint(position)\n"
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(_sheet(source))
	var glue: EventSheetFunctionDialogGlue = dock._function_dialog_glue
	glue._open_function_dialog_for_param(glue._find_function("g"), 0)
	glue._param_dialog._name_edit.text = "x"
	glue._param_dialog._on_confirmed()
	var rows: Array = [["Edit Parameter renames the line", _written(dock._current_sheet), source.replace("position", "x")]]
	dock._undo_redo_adapter.undo()
	rows.append(["one undo brings back every byte", _written(dock._current_sheet), source])
	dock.free()
	return rows


## A row of several lines has no single row for them: it keeps its kind and writes the renamed lines. So does a
## condition that keeps a count of its own.
static func _kept_line() -> Array:
	var camera: ACEAction = ACEAction.new()
	camera.ace_id = "CameraSetClipRange"
	camera.params = {"near": "near", "far": "9.0"}
	var held: ACECondition = ACECondition.new()
	held.ace_id = "OnHeldFor"
	held.codegen_template = "__held >= {seconds} and __held - delta < {seconds}"
	held.codegen_prelude = "__held += delta"
	held.params = {"seconds": "delta"}
	var event: EventRow = EventRow.new()
	event.actions.append(camera)
	event.conditions.append(held)
	EventSheetRefactor.rename_local([event], "near", "x")
	EventSheetRefactor.rename_local([event], "delta", "step")
	return [
		["several lines", [camera.ace_id, EventSheetActionCodegen.generate_action(camera)], ["CameraSetClipRange", "x = x\nfar = 9.0"]],
		["a condition's own lines", [held.ace_id, held.codegen_template, held.codegen_prelude, held.params],
			["OnHeldFor", "__held >= {seconds} and __held - step < {seconds}", "__held += step", {"seconds": "step"}]],
	]


## Put in the place of its call, the body says the variable the call passed.
static func _inlined() -> Array:
	var sheet: EventSheetResource = _sheet("extends Node\n\nvar coins: int = 2\n\n\nfunc g(amount: int):\n\tamount = 5\n\n\nfunc h():\n\tg(coins)\n")
	var event: EventRow = (sheet.functions[1] as EventFunction).events[0] as EventRow
	EventSheetInlineOps.inline_function_call(sheet, event, 0)
	return [["an inlined body", _written(sheet).get_slice("func h():\n", 1), "\tcoins = 5\n"]]

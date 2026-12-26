# Godot EventSheets - a parameter keeps its default and the way it is written when its name or anything else of
# it is changed: `a := 2`, `a=2`, `a: int=2`, `a:int = 2`, and a list written without a space after its commas.
# Every way to change one is tried: the Edit Parameter window, the function's own window, and a rename of what
# the default reads.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const NAME := "parameter_spelling_test"

## [the head before, the parameter renamed to `x`, the head after]. The body reads `amount` in every one.
const HEADS: Array = [
	["amount := 2", 0, "x := 2"],
	["amount:=2", 0, "x:=2"],
	["amount : = 2", 0, "x : = 2"],
	["amount=2", 0, "x=2"],
	["amount = 2", 0, "x = 2"],
	["amount: int=2", 0, "x: int=2"],
	["amount:int = 2", 0, "x:int = 2"],
	["amount", 0, "x"],
	["amount: int", 0, "x: int"],
	["a: int, amount := 2", 1, "a: int, x := 2"],
	["a: int = 1, amount := 2", 1, "a: int = 1, x := 2"],
	["amount := 2, b := 3, c := 4", 0, "x := 2, b := 3, c := 4"],
	["a := 1, amount := 2, c: int = 4", 1, "a := 1, x := 2, c: int = 4"],
	["amount := 2, b := amount * 2", 0, "x := 2, b := x * 2"],
	["amount := 2,b := amount", 0, "x := 2,b := x"],
	["a := 1,amount := 2 , c := 3", 1, "a := 1,x := 2 , c := 3"],
	[" amount := 2, b := 3 ", 0, " x := 2, b := 3 "],
	["amount: Array[int]=[], b:=3", 0, "x: Array[int]=[], b:=3"],
	["amount := 2, b := 3, amount_b := 4", 0, "x := 2, b := 3, amount_b := 4"],
	["a,amount", 1, "a,x"],
	["amount := maxi(1, 2)", 0, "x := maxi(1, 2)"],
	["amount := \"a, b: (c = [d\"", 0, "x := \"a, b: (c = [d\""],
	["amount := \"say \\\"hi, you\\\"\"", 0, "x := \"say \\\"hi, you\\\"\""],
	["amount := {b = 1, k = [2, 3]}", 0, "x := {b = 1, k = [2, 3]}"],
	["amount := 1 if 2 == 3 else 4", 0, "x := 1 if 2 == 3 else 4"],
	["amount := func(q := 1, r := 2): return q + r", 0, "x := func(q := 1, r := 2): return q + r"],
	["amount: Dictionary[String, int] = {\"amount\": 1}", 0, "x: Dictionary[String, int] = {\"amount\": 1}"],
	["amount := -1.5, b: Array[int] = [1, 2]", 0, "x := -1.5, b: Array[int] = [1, 2]"],
]


static func run() -> bool:
	var rows: Array = []
	for whole: bool in [false, true]:
		rows.append_array(_renamed(whole))
	rows.append_array(_window())
	rows.append_array(_other_changes())
	rows.append_array(_reading())
	return SUPPORT.pins(NAME, rows)


static func _source(head: String, body_name: String) -> String:
	return "extends Node\n\nvar kept := 1\n\n\nfunc g(%s):\n\tprint(%s)\n\n\nfunc other(amount := 9) -> void:\n\tprint(amount)\n" % [head, body_name]


static func _dock(source: String) -> EventSheetDock:
	var dock: EventSheetDock = EventSheetDock.new()
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	sheet.external_source_path = SUPPORT.own_path("parameter_spelling.gd")
	dock.setup(sheet)
	return dock


static func _output(dock: EventSheetDock) -> String:
	return str(EventSheetCompiler.echo(dock._current_sheet).get("output", ""))


static func _loads(source: String) -> bool:
	var script: GDScript = GDScript.new()
	script.source_code = source
	return script.reload() == OK


## Heads as functions of one script, every second one static, renamed one after the other through one window: each
## line of the file, that Godot loads it, and one undo back to every byte. The function's own window writes through
## the same reading, so it takes every third head.
static func _renamed(whole: bool) -> Array:
	var heads: Array = HEADS.filter(func(head: Array) -> bool: return not whole or HEADS.find(head) % 3 == 0)
	var before: PackedStringArray = PackedStringArray()
	var after: PackedStringArray = PackedStringArray()
	for number: int in range(heads.size()):
		var opening: String = ("static " if number % 2 == 1 else "") + "func g_%d(" % number
		before.append("%s%s):\n\tprint(amount)\n" % [opening, heads[number][0]])
		after.append("%s%s):\n\tprint(x)\n" % [opening, heads[number][2]])
	var source: String = "extends Node\n\n\n" + "\n\n".join(before)
	var dock: EventSheetDock = _dock(source)
	var said: String = "the function's window" if whole else "the parameter's window"
	var rows: Array = [["%s: the script opens as it is" % said, _output(dock), source]]
	var one_less: String = ""
	for number: int in range(heads.size()):
		if number == heads.size() - 1:
			one_less = _output(dock)
		_rename(dock._function_dialog_glue, "g_%d" % number, heads[number][1], whole)
	# The function's own window also writes what a function of a sheet says above itself.
	var output: String = _output(dock).replace("# @ace_hidden\n", "")
	var functions: PackedStringArray = output.trim_prefix("extends Node\n\n\n").split("\n\n\n")
	for number: int in range(heads.size()):
		rows.append(["%s: %s" % [said, before[number].get_slice("\n", 0)],
			functions[number].strip_edges() if number < functions.size() else "", after[number].strip_edges()])
	rows.append(["%s: Godot loads what it wrote" % said, _loads(output), true])
	dock._undo_redo_adapter.undo()
	rows.append(["%s: one undo brings back every byte" % said, _output(dock), one_less])
	dock.free()
	return rows


static func _rename(glue: EventSheetFunctionDialogGlue, function_name: String, index: int, whole: bool) -> void:
	var function: EventFunction = glue._find_function(function_name)
	if function == null or index >= function.params.size():
		return
	if not whole:
		glue._open_function_dialog_for_param(function, index)
		glue._param_dialog._name_edit.text = "x"
		glue._param_dialog._on_confirmed()
		return
	glue._open_function_dialog_for(function)
	glue._function_dialog._ensure_param_dialog()
	var small: EventSheetParamDialog = glue._function_dialog._param_dialog
	small.open_for_param(glue._function_dialog._draft_function(), index)
	small._name_edit.text = "x"
	small._on_confirmed()
	glue._function_dialog._on_confirmed()


## What the Edit Parameter window takes and refuses, and what it shows.
static func _window() -> Array:
	var dock: EventSheetDock = _dock(_source("a: int = 1, amount := 2", "amount"))
	var glue: EventSheetFunctionDialogGlue = dock._function_dialog_glue
	glue._open_function_dialog_for_param(glue._find_function("g"), 0)
	var window: EventSheetParamDialog = glue._param_dialog
	window._default_edit.text = "5"
	window._refresh()
	var rows: Array = [
		["a := default after an ordinary one is no problem", window.problem(), ""],
		["the main button is on", window._dialog.get_ok_button().disabled, false],
		["the code line is the one the file gets", window._code_line.text, "func g(a: int = 5, amount := 2)"],
	]
	window._on_confirmed()
	rows.append(["and the change is written", _output(dock), _source("a: int = 5, amount := 2", "amount")])
	glue._open_function_dialog_for_param(glue._find_function("g"), 1)
	rows.append(["the window opens on the name, the default and a type that says where it comes from",
		[window._name_edit.text, window._default_edit.text, window._type_text(), window._type_option.text],
		["amount", "2", "", EventSheetL10n.translate("The default's type (:=)")]])
	window._description_edit.text = "How many."
	window._default_edit.text = "maxi(1, 7)"
	window._on_confirmed()
	rows.append(["its default changes and := stays", _output(dock).contains("func g(a: int = 5, amount := maxi(1, 7)):"), true])
	glue._open_function_dialog_for_param(glue._find_function("g"), 1)
	window.pick_type("int")
	window._default_edit.text = "7"
	window._on_confirmed()
	rows.append(["a type chosen is written", _output(dock).contains("func g(a: int = 5, amount: int = 7):"), true])
	glue._open_function_dialog_for_param(glue._find_function("g"), 1)
	window._default_edit.text = ""
	window._refresh()
	rows.append(["the last one may not lose its default while the one before has one", window.problem().is_empty(), false])
	dock.free()

	dock = _dock(_source("a: int, amount := 2", "amount"))
	glue = dock._function_dialog_glue
	glue._open_function_dialog_for_param(glue._find_function("g"), 1)
	window = glue._param_dialog
	window._default_edit.text = ""
	window._on_confirmed()
	rows.append(["with its default gone there is nothing left to take a type from", _output(dock), _source("a: int, amount", "amount")])
	dock._undo_redo_adapter.undo()
	glue._open_function_dialog_add_param(glue._find_function("g"))
	window._name_edit.text = "late"
	window._refresh()
	rows.append(["a new one without a default after a := one is refused", window.problem().is_empty(), false])
	window._default_edit.text = "3"
	window._on_confirmed()
	rows.append(["and taken with one", _output(dock).contains("func g(a: int, amount := 2, late: Variant = 3):"), true])
	dock.free()
	return rows


## The other doors: a rename of what a default reads, a removed parameter, a moved one, the function's name.
static func _other_changes() -> Array:
	var rows: Array = []
	var dock: EventSheetDock = _dock(_source("a := kept,b := kept, amount := [kept, 1]", "amount"))
	dock._rename.rename_everywhere("kept", "held")
	rows.append(["Rename Everywhere follows a variable into each default", _output(dock),
		_source("a := held,b := held, amount := [held, 1]", "amount").replace("var kept", "var held")])
	dock._undo_redo_adapter.undo()
	dock._function_dialog_glue._apply_param_edit({"function": "g", "index": 0, "removed": true})
	rows.append(["the first removed", _output(dock), _source("b := kept, amount := [kept, 1]", "amount")])
	dock._undo_redo_adapter.undo()
	dock._rename.rename_everywhere("g", "heal")
	rows.append(["the function renamed", _output(dock), _source("a := kept,b := kept, amount := [kept, 1]", "amount").replace("func g(", "func heal(")])
	dock.free()
	return rows


## What a row and a copy of the parameter say.
static func _reading() -> Array:
	var sheet: EventSheetResource = SUPPORT.reopen(_source("amount := 2, b=3,c:int", "amount"))
	var params: Array[ACEParam] = (sheet.functions[0] as EventFunction).params
	return [
		["each parameter is its own", params.map(func(param: ACEParam) -> String: return param.id), ["amount", "b", "c"]],
		["and its row says it as it is written", params.map(func(param: ACEParam) -> String:
			return EventSheetViewportRowBuilder.function_param_type_words(param)), [":= 2", "Variant = 3", "int"]],
		["a saved copy keeps the spelling", EventSheetCompiler._emit_function_params((sheet.functions[0] as EventFunction).duplicate(true)),
			"amount := 2, b=3,c:int"],
	]

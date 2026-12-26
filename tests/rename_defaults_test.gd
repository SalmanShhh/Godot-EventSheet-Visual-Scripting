# Godot EventSheets - a rename reaches a name used in the default of a parameter, wherever it stands in it: in
# a call, an index, a list, a choice, another function. A parameter of the same name hides the variable from
# the parameters after it and from the body, and never from the ones before it or from its own default.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const RECEIPT := preload("res://addons/eventsheet/editor/dock/rename_receipt.gd")
const OTHER_FILES := preload("res://addons/eventsheet/editor/dock/rename_other_files.gd")
const NAME := "rename_defaults_test"

const HEAD := "extends RefCounted\n\nconst CAP := 9\n\nvar health: int = 5\nvar bag: Array = [1, 2]\n\n\nfunc base() -> int:\n\treturn 8\n\n\n"
const TAIL := "\n\n\nfunc answer() -> Variant:\n\treturn g()\n"

## [what the default is, the name renamed, the function's line before, the same after]. Every parameter but the
## first few is untyped, so what a default holds needs no type of its own.
const LINES: Array = [
	["a call", "health", "a = maxi(1, health)", "a = maxi(1, life)"],
	["a call in a call", "health", "a = maxi(1, mini(9, health))", "a = maxi(1, mini(9, life))"],
	["the middle of three", "health", "a = clampi(7, health, 9)", "a = clampi(7, life, 9)"],
	["a method on it", "bag", "a = maxi(1, bag.size())", "a = maxi(1, life.size())"],
	["an index", "bag", "a = maxi(1, bag[1])", "a = maxi(1, life[1])"],
	["a list", "health", "a = [1, health, 3]", "a = [1, life, 3]"],
	["a dictionary", "health", "a = {1: 2, health: 3, \"k\": health}", "a = {1: 2, life: 3, \"k\": life}"],
	["a key of that word", "health", "a = {b = 1, health = 3}", "a = {b = 1, health = 3}"],
	["a choice", "health", "a = maxi(1, health if health > 2 else 0)", "a = maxi(1, life if life > 2 else 0)"],
	["a cast", "health", "a = maxi(1, health as int)", "a = maxi(1, life as int)"],
	["a text that only contains the word", "health", "a = str(1, \"health\", health)", "a = str(1, \"health\", life)"],
	["a filled text", "health", "a = \"%d of %d\" % [1, health]", "a = \"%d of %d\" % [1, life]"],
	["a bracket in a text", "health", "a = str(\")\", health)", "a = str(\")\", life)"],
	["on another object", "health", "a = [1, Part.new().health, health]", "a = [1, Part.new().health, life]"],
	["on self", "health", "a = maxi(1, self.health)", "a = maxi(1, self.life)"],
	["a function called", "base", "a = maxi(1, base())", "a = maxi(1, life())"],
	["a function held", "base", "a = [1, base].size()", "a = [1, life].size()"],
	["a constant", "CAP", "a = maxi(1, CAP)", "a = maxi(1, life)"],
	["a function written in it", "health", "a = [1, func(q = maxi(1, health)): return q][1].call()",
		"a = [1, func(q = maxi(1, life)): return q][1].call()"],
	["two parameters", "health", "a: int = maxi(1, health), b: Array[int] = [2, health]",
		"a: int = maxi(1, life), b: Array[int] = [2, life]"],
	["types left out", "health", "a := maxi(1, health), b := health", "a := maxi(1, life), b := life"],
	["written without spaces", "health", "a: int=maxi(1,health),b: int=health", "a: int=maxi(1,life),b: int=life"],
	["a parameter before it wears the name", "health", "health: int = 3, a: int = maxi(1, health)",
		"health: int = 3, a: int = maxi(1, health)"],
	["that one, and self", "health", "health: int = 3, a: int = maxi(1, self.health)",
		"health: int = 3, a: int = maxi(1, self.life)"],
	["a parameter after it wears the name", "health", "a: int = maxi(1, health), health: int = 3",
		"a: int = maxi(1, life), health: int = 3"],
	["its own parameter wears the name", "health", "health: int = maxi(1, health), a: int = health",
		"health: int = maxi(1, life), a: int = health"],
	["the same, type left out", "health", "health := health, a := maxi(1, health)", "health := life, a := maxi(1, health)"],
]


static func run() -> bool:
	var rows: Array = []
	for line: Array in LINES:
		var said: String = "class Part:\n\tvar health := 77\n\n\nfunc g(%s) -> Variant:\n\treturn a" + TAIL
		var source: String = HEAD + said % line[2]
		var expected: String = HEAD.replace("var %s:" % line[1], "var life:").replace("const %s " % line[1], "const life ") \
			.replace("func %s(" % line[1], "func life(") + said % line[3]
		var head: String = "func g(%s) -> Variant:"
		rows.append_array(_renamed(str(line[0]), source, str(line[1]), "life", expected,
			"%s → %s" % [head % line[2], head % line[3]] if line[2] != line[3] else ""))
	rows.append_array(_kinds_of_function())
	rows.append_array(_one_step())
	rows.append_array(_parameters())
	rows.append_array(_other_doors())
	return SUPPORT.pins(NAME, rows)


## One rename of an opened script: what it is saved as, what the script answers before and after, and the line
## the window lists for the function ("" when it must list none).
static func _renamed(label: String, source: String, from: String, to: String, expected: String, listed: String) -> Array:
	var path: String = SUPPORT.own_path("defaults.gd")
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	sheet.external_source_path = path
	var shown: PackedStringArray = RECEIPT.shown_lines(sheet, from, to)
	EventSheetRefactor.rename_member(sheet, from, to)
	var output: String = SUPPORT.compile_output(sheet, path)
	var before: Variant = _answer(source)
	return [
		[label, output, expected],
		["%s: the script still answers the same" % label, _answer(output), before],
		["%s: and it answers" % label, before != "does not load", true],
		["%s: the window lists the line" % label, _heads(shown), [listed] if not listed.is_empty() else []],
	]


static func _heads(shown: PackedStringArray) -> Array:
	return Array(shown).filter(func(line: String) -> bool: return line.contains("func g(") or line.contains("func _"))


static func _answer(source: String) -> String:
	var script: GDScript = GDScript.new()
	script.source_code = source
	return str(script.new().answer()) if script.reload() == OK else "does not load"


## The same line on every kind of function a script holds.
static func _kinds_of_function() -> Array:
	var shared: String = "extends RefCounted\n\nstatic var health: int = 5\n\n\nstatic func g(a: int = maxi(1, health)) -> Variant:\n\treturn a" + TAIL
	var made: String = "extends RefCounted\n\nvar health: int = 5\nvar kept: int = 0\n\n\nfunc _init(a: int = maxi(1, health)) -> void:\n\tkept = a\n\n\nfunc answer() -> Variant:\n\treturn kept\n"
	var event: String = "extends Node\n\nvar health: int = 5\nvar kept: int = 0\n\n\nfunc _process(delta: float, a: int = maxi(1, health), health: int = 9) -> void:\n\tkept = a * 10 + health\n\n\nfunc answer() -> Variant:\n\t_process(0.1)\n\treturn kept\n"
	var inside: String = "extends RefCounted\n\nvar health: int = 5\n\n\nclass Part:\n\tvar health := 3\n\n\tfunc g(a: int = maxi(1, health)) -> int:\n\t\treturn a\n\n\nfunc g(a: int = maxi(1, health)) -> Variant:\n\treturn a * 100 + Part.new().g()" + TAIL
	var lent: String = "extends RefCounted\n\nconst health := 9\n\n\nclass Part:\n\tfunc g(a: int = maxi(1, health), health: int = 2) -> int:\n\t\treturn a * 10 + health\n\n\nfunc answer() -> Variant:\n\treturn Part.new().g()\n"
	var inner: String = "extends RefCounted\n\nvar health: int = 5\n\n\nfunc answer() -> Variant:\n\tvar f := func(q: int = maxi(1, health)) -> int: return q + health\n\treturn f.call()\n"
	var rows: Array = _renamed("a static function", shared, "health", "life", shared.replace("health", "life"),
		"static func g(a: int = maxi(1, health)) -> Variant: → static func g(a: int = maxi(1, life)) -> Variant:")
	rows.append_array(_renamed("a constructor", made, "health", "life", made.replace("health", "life"),
		"func _init(a: int = maxi(1, health)) -> void: → func _init(a: int = maxi(1, life)) -> void:"))
	rows.append_array(_renamed("the function of an event", event, "health", "life",
		event.replace("var health", "var life").replace("maxi(1, health)", "maxi(1, life)"),
		"func _process(delta: float, a: int = maxi(1, health), health: int = 9) -> void: → func _process(delta: float, a: int = maxi(1, life), health: int = 9) -> void:"))
	rows.append_array(_renamed("a class inside with its own", inside, "health", "life",
		inside.replace("\nvar health", "\nvar life").replace("\nfunc g(a: int = maxi(1, health))", "\nfunc g(a: int = maxi(1, life))"),
		"func g(a: int = maxi(1, health)) -> Variant: → func g(a: int = maxi(1, life)) -> Variant:"))
	rows.append_array(_renamed("a class inside that reads the script's constant", lent, "health", "life",
		lent.replace("const health", "const life").replace("maxi(1, health)", "maxi(1, life)"),
		"func g(a: int = maxi(1, health), health: int = 2) -> int: → func g(a: int = maxi(1, life), health: int = 2) -> int:"))
	rows.append_array(_renamed("a function inside a function", inner, "health", "life", inner.replace("health", "life"), ""))
	return rows


## The window's button, on a file with Windows line endings: the default changes, one undo brings back every
## byte, and a new name that an earlier parameter wears is refused.
static func _one_step() -> Array:
	var source: String = (HEAD + "func g(b: int = 3, a: int = maxi(1, health)) -> Variant:\n\treturn a * 100 + b" + TAIL).replace("\n", "\r\n")
	var dock: EventSheetDock = EventSheetDock.new()
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	sheet.external_source_path = SUPPORT.own_path("defaults_step.gd")
	dock.setup(sheet)
	var refused: bool = dock._rename.rename_everywhere("health", "b")
	var untouched: String = str(EventSheetCompiler.echo(dock._current_sheet).get("output", ""))
	var renamed: bool = dock._rename.rename_everywhere("health", "life")
	var after: String = str(EventSheetCompiler.echo(dock._current_sheet).get("output", ""))
	dock._undo_redo_adapter.undo()
	var undone: String = str(EventSheetCompiler.echo(dock._current_sheet).get("output", ""))
	dock.free()
	return [
		["a name an earlier parameter wears is refused", [refused, untouched == source], [false, true]],
		["the button renames, line endings kept", [renamed, after], [true, source.replace("health", "life")]],
		["one undo brings back every byte", undone == source, true],
	]


## A parameter renamed is followed by the defaults after it, through both windows that rename one. Its own
## default is read before it is there.
static func _parameters() -> Array:
	var source: String = HEAD + "func g(health: int = health, a: int = maxi(1, health), b: int = health * 2) -> Variant:\n\treturn [health, a, b]" + TAIL
	var expected: String = source.replace("g(health: int", "g(points: int").replace("maxi(1, health), b: int = health", "maxi(1, points), b: int = points") \
		.replace("return [health", "return [points")
	var rows: Array = []
	for whole: bool in [false, true]:
		var dock: EventSheetDock = EventSheetDock.new()
		var sheet: EventSheetResource = SUPPORT.reopen(source)
		sheet.external_source_path = SUPPORT.own_path("defaults_parameter.gd")
		dock.setup(sheet)
		var target: EventFunction = dock._function_dialog_glue._find_function("g")
		if whole:
			var data: Dictionary = EventSheetFunctionDialogGlue.edit_payload(target)
			(data["params"] as Array)[0]["id"] = "points"
			data["renamed_params"] = {"health": "points"}
			dock._function_dialog_glue._apply_function_edit(data)
		else:
			dock._function_dialog_glue._apply_param_edit({"function": "g", "index": 0, "id": "points", "type_name": "int", "default": "health"})
		var output: String = str(EventSheetCompiler.echo(dock._current_sheet).get("output", ""))
		var door: String = "the function window" if whole else "the parameter window"
		# The function window also writes what a function of a sheet says above itself.
		rows.append([door, output.replace("# @ace_hidden\n", ""), expected])
		rows.append(["%s: the script still answers the same" % door, _answer(output), _answer(source)])
		dock.free()
	return rows


## The lines of another script, and the uses the inline name field counts before anything is written.
static func _other_doors() -> Array:
	var child: String = "extends Walker\n\n\nfunc g(a: int = maxi(1, health), b: int = clampi(2, other.health, 9)) -> int:\n\treturn a\n\n\nfunc h(health: int = 3, a: int = maxi(1, health)) -> int:\n\treturn a\n"
	var foreign: String = "extends Node\n\nvar foe: Walker\n\n\nfunc g(a: int = maxi(1, foe.health)) -> int:\n\treturn a\n"
	var sheet: EventSheetResource = SUPPORT.reopen(HEAD + "func g(a: int = maxi(1, health), b: int = 2) -> Variant:\n\treturn a" + TAIL)
	return [
		["a script that extends it: its lines", OTHER_FILES.uses(child, "health", "Walker").map(func(use: Dictionary) -> Array: return [use["line"], use["certain"]]), [[3, true]]],
		["a script that extends it: rewritten", OTHER_FILES.rewritten(child, "health", "life", [3], "Walker"), child.replace("(a: int = maxi(1, health)", "(a: int = maxi(1, life)")],
		["a script that holds one", OTHER_FILES.rewritten(foreign, "health", "life", [5], "Walker"), foreign.replace("health", "life")],
		["the uses the inline field counts", EventSheetFindReferences.find_in_sheet(sheet, "health").map(
			func(use: Dictionary) -> Array: return [use["kind"], use["count"], use["preview"]]), [["local", 1, "health"], ["default", 1, "a: int = maxi(1, health)"]]],
	]

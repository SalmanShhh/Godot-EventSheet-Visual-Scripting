# Godot EventSheets - a rename never writes a name that already means something else where it lands.
#
# `health` renamed to `amount` turns `health -= amount` into `amount -= amount` in a function with an
# `amount` of its own: it loads and means something else. Every door that renames asks first, so each
# kind of clash is pinned here, the honest renames that look like one, and that a refused rename writes
# nothing.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const CLASH := preload("res://addons/eventsheet/editor/rename_clash.gd")
const NAME := "rename_clash_test"

const HEAD := "extends Node2D\n\nvar health: int = 5\nvar speed: float = 2.0\nvar armour: int = 1:\n\tset(value):\n\t\tarmour = maxi(value, 0)\n\n\n"


static func run() -> bool:
	var ok: bool = _kinds()
	ok = _honest() and ok
	ok = _locals() and ok
	ok = _other_files() and ok
	ok = _doors() and ok
	ok = _windows() and ok
	return ok


static func _sheet(body: String, script: String = "clash.gd") -> EventSheetResource:
	var path: String = SUPPORT.own_path(script)
	var sheet: EventSheetResource = SUPPORT.reopen(HEAD + body)
	sheet.external_source_path = path
	return sheet


static func _line(body: String, from: String, to: String) -> String:
	return CLASH.member_line(_sheet(body), from, to)


static func _says(place: String, name: String, file: String = "clash.gd") -> String:
	return "%s in %s already uses the name %s." % [place, file, name]


## One clash of each kind.
static func _kinds() -> bool:
	return SUPPORT.pins(NAME, [
		["a parameter", _line("func hit(amount: int) -> void:\n\thealth -= amount\n", "health", "amount"), _says("hit()", "amount")],
		["a local", _line("func hit() -> void:\n\tvar left: int = 1\n\thealth -= left\n", "health", "left"), _says("hit()", "left")],
		["a local declared from the name itself", _line("func hit() -> void:\n\tvar left: int = health - 1\n\tprint(left)\n", "health", "left"), _says("hit()", "left")],
		["a loop variable", _line("func each() -> void:\n\tfor step: int in range(3):\n\t\thealth += step\n", "health", "step"), _says("each()", "step")],
		["a lambda parameter", _line("func wired() -> void:\n\ttree_exited.connect(func(why: int = 1) -> void: health = why)\n", "health", "why"), _says("wired()", "why")],
		["a lambda written over lines", _line("func wired() -> void:\n\tvar run: Callable = func(why: int) -> void:\n\t\thealth = why\n\trun.call(1)\n", "health", "why"), _says("wired()", "why")],
		["a pattern binding", _line("func pick(it: Variant) -> void:\n\tmatch it:\n\t\tvar found:\n\t\t\thealth = found\n", "health", "found"), _says("pick()", "found")],
		["a setter value", _line("func other() -> void:\n\tpass\n", "armour", "value"), _says("the set or get of armour", "value")],
		["a function's name, held by a local where it is named", CLASH.member_line(_sheet("func hit() -> void:\n\tpass\n\n\nfunc wire(later: int) -> void:\n\ttree_exited.connect(hit)\n"), "hit", "later"), _says("wire()", "later")],
	])


## What looks like a clash and is not: each of these still means what it meant.
static func _honest() -> bool:
	return SUPPORT.pins(NAME, [
		["said on self only", _line("func hit(amount: int) -> void:\n\tself.health = amount\n", "health", "amount"), ""],
		["a local of another block", _line("func hit() -> void:\n\tif speed > 1.0:\n\t\tvar left: int = 1\n\t\tprint(left)\n\thealth -= 1\n", "health", "left"), ""],
		["a loop variable after its loop", _line("func each() -> void:\n\tfor step: int in range(3):\n\t\tprint(step)\n\thealth += 1\n", "health", "step"), ""],
		["a lambda parameter beside it", _line("func wired() -> void:\n\tvar run: Callable = func(why: int) -> void: print(why)\n\thealth += 1\n\trun.call(1)\n", "health", "why"), ""],
		["a parameter of a function that never says it", _line("func hit(amount: int) -> void:\n\tprint(amount)\n\n\nfunc heal() -> void:\n\thealth += 1\n", "health", "amount"), ""],
		["a call finds the function, whatever a local is called", CLASH.member_line(_sheet("func hit() -> void:\n\tpass\n\n\nfunc wire(later: int) -> void:\n\thit()\n"), "hit", "later"), ""],
		["a name nobody has", _line("func hit(amount: int) -> void:\n\thealth -= amount\n", "health", "hit_points"), ""],
	])


## A name of one function: the other way round as well.
static func _locals() -> bool:
	var body: String = "func hit(amount: int) -> void:\n\tvar left: int = amount\n\tspeed = left\n\n\nfunc heal(extra: int) -> void:\n\thealth += extra\n"
	var sheet: EventSheetResource = _sheet(body)
	return SUPPORT.pins(NAME, [
		["a parameter renamed to a name the function reads from the script", CLASH.parameter_line(sheet, "hit", "amount", "speed"), _says("hit()", "speed")],
		["a parameter renamed to a local of the function", CLASH.parameter_line(sheet, "hit", "amount", "left"), _says("hit()", "left")],
		["a name only another function reads", CLASH.parameter_line(sheet, "heal", "extra", "speed"), ""],
		["a free name", CLASH.parameter_line(sheet, "hit", "amount", "points"), ""],
	])


## The clash sits in another file the rename reaches: a sheet that includes this one, and another script.
static func _other_files() -> bool:
	var other: EventSheetResource = _sheet("func hit(amount: int) -> void:\n\thealth -= amount\n", "including.gd")
	other.external_source_path = ""
	var saved: String = SUPPORT.own_path("including.tres")
	ResourceSaver.save(other, saved)
	var source: String = "extends Node2D\n\nvar foe: Walker\n\n\nfunc hit(amount: int) -> void:\n\thealth -= amount\n\tfoe.health -= amount\n"
	var reader: GDScript = load("res://addons/eventsheet/editor/dock/rename_other_files.gd")
	var bare: PackedInt32Array = reader.places_of(source, "health", [6], "Walker")
	var said_on: PackedInt32Array = reader.places_of(source, "health", [7], "Walker")
	return SUPPORT.pins(NAME, [
		["an including sheet", CLASH.includers_line(PackedStringArray([saved]), "health", "amount"), _says("hit()", "amount", "including.tres")],
		["an including sheet with the name free", CLASH.includers_line(PackedStringArray([saved]), "health", "hit_points"), ""],
		["a ticked line of another script", CLASH.line(CLASH.at_offsets(source, bare, "health", "amount"), "foe.gd", "amount"), _says("hit()", "amount", "foe.gd")],
		["said on another object there", CLASH.line(CLASH.at_offsets(source, said_on, "health", "amount"), "foe.gd", "amount"), ""],
		["and the ticked lines are written as before", reader.rewritten(source, "health", "hp", [6, 7], "Walker"),
			source.replace("health", "hp")],
	])


## The doors of the dock refuse before anything is written, and a free name goes through.
static func _doors() -> bool:
	var sheet: EventSheetResource = _sheet("func hit(amount: int) -> void:\n\thealth -= amount\n")
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(sheet)
	var path: String = SUPPORT.own_path("clash.gd")
	var before: String = SUPPORT.compile_output(dock._current_sheet, path)
	var refused: bool = dock._rename.rename_everywhere("health", "amount")
	var after_refusal: String = SUPPORT.compile_output(dock._current_sheet, path)
	var field: String = dock._variable_rename_refusal("health", "amount")
	var done: bool = dock._rename.rename_everywhere("health", "hit_points")
	var after: String = SUPPORT.compile_output(dock._current_sheet, path)
	dock.free()
	return SUPPORT.pins(NAME, [
		["the writer refuses", refused, false],
		["and writes nothing", after_refusal, before],
		["the name field gets the same line", field, _says("hit()", "amount")],
		["a free name is written", [done, after], [true, before.replace("health", "hit_points")]],
	])


## The other doors: each window and gesture that renames asks the same question before it writes.
static func _windows() -> bool:
	var body: String = "func hit(amount: int) -> void:\n\tvar left: int = amount\n\thealth -= left\n\tspeed = left\n"
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(_sheet(body))
	var path: String = SUPPORT.own_path("clash.gd")
	var before: String = SUPPORT.compile_output(dock._current_sheet, path)

	var variable: EventSheetVariableDialog = EventSheetVariableDialog.new()
	variable.set("_sheet_provider", func() -> EventSheetResource: return dock._current_sheet)
	variable.set("_own_name", "health")
	var variable_line: String = variable._clash_line("amount")
	var variable_free: String = variable._clash_line("hit_points")

	dock._function_dialog_glue._apply_param_edit({"function": "hit", "index": 0, "id": "speed", "type_name": "int",
		"default": "", "description": ""})
	dock._function_dialog_glue._apply_param_edit({"function": "hit", "index": 0, "id": "left", "type_name": "int",
		"default": "", "description": ""})
	var after_param: String = SUPPORT.compile_output(dock._current_sheet, path)
	var param_line: String = dock._function_dialog_glue._param_clash("hit", "amount", "left")
	dock.free()

	var walker: EventSheetResource = SUPPORT.reopen("class_name ZzClashWalker\nextends Node\n\n\nfunc make() -> void:\n\tvar Foe: int = 1\n\tprint(ZzClashWalker.new(), Foe)\n")
	walker.external_source_path = SUPPORT.own_path("walker.gd")
	var classed: EventSheetDock = EventSheetDock.new()
	classed.setup(walker)
	var walker_before: String = SUPPORT.compile_output(classed._current_sheet, walker.external_source_path)
	var class_done: bool = classed._head_actions.apply_class_rename_to("Foe")
	var walker_after: String = SUPPORT.compile_output(classed._current_sheet, walker.external_source_path)
	classed.free()

	var copied: EventSheetResource = _sheet("func _ready() -> void:\n\tvar amount: int = 1\n\thealth += amount\n")
	var snippet: Dictionary = {"rows": copied.events, "required_variables": {"health": {"type": "int", "default": 5}}}
	var inline_sheet: EventSheetResource = _sheet("func add(x: int) -> void:\n\tvar amount: int = 1\n\thealth += x + amount\n")

	var names: GDScript = EventSheetRefactor.code_names()
	var script: String = "extends Node\n\n\nfunc a(list: Array) -> void:\n\tvar Foe: int = 1\n\tprint(Enemy.new(), Foe)\n"
	var reader: RefCounted = names.of(names.CLASS, "Enemy", "Foe")
	reader.read_script(script)
	return SUPPORT.pins(NAME, [
		["the variable window", [variable_line, variable_free], [_says("hit()", "amount"), ""]],
		["the parameter window writes neither a name read there nor a local's", after_param, before],
		["and says why", param_line, _says("hit()", "left")],
		["a class renamed to a local's name is not written", [class_done, walker_after], [false, walker_before]],
		["Paste Special", [EventSheetPasteSpecial.clash_line(snippet, "health", "amount"), EventSheetPasteSpecial.clash_line(snippet, "health", "hp")],
			["_ready() in the copied rows already uses the name amount.", ""]],
		["an inlined body whose local wears the argument's name", CLASH.argument_line(inline_sheet, "add", "x", "amount"), _says("add()", "amount")],
		["an inlined body with the argument's name free", CLASH.argument_line(inline_sheet, "add", "x", "points"), ""],
		["a class renamed to a local's name", CLASH.line(CLASH.taken(reader, script, "Foe"), "a.gd", "Foe"), _says("a()", "Foe", "a.gd")],
	])

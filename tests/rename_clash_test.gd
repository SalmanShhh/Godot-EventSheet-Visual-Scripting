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
	ok = _godot_agrees() and ok
	return ok


const _LIST_PATTERN := "func pick(it: Variant) -> void:\n\tmatch it:\n\t\t[var one, var two]:\n\t\t\thealth = one + two\n"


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
		["a local set from the name, which is read again after it", _line("func hit() -> void:\n\tvar left: int = health - 1\n\thealth = left\n", "health", "left"), _says("hit()", "left")],
		["a loop variable", _line("func each() -> void:\n\tfor step: int in range(3):\n\t\thealth += step\n", "health", "step"), _says("each()", "step")],
		["a lambda parameter", _line("func wired() -> void:\n\ttree_exited.connect(func(why: int = 1) -> void: health = why)\n", "health", "why"), _says("wired()", "why")],
		["a lambda written over lines", _line("func wired() -> void:\n\tvar run: Callable = func(why: int) -> void:\n\t\thealth = why\n\trun.call(1)\n", "health", "why"), _says("wired()", "why")],
		["a pattern binding", _line("func pick(it: Variant) -> void:\n\tmatch it:\n\t\tvar found:\n\t\t\thealth = found\n", "health", "found"), _says("pick()", "found")],
		["a binding in a list pattern", _line(_LIST_PATTERN, "health", "one"), _says("pick()", "one")],
		["the other binding in it", _line(_LIST_PATTERN, "health", "two"), _says("pick()", "two")],
		["a binding in a dictionary pattern", _line("func pick(it: Variant) -> void:\n\tmatch it:\n\t\t{\"k\": var found}:\n\t\t\thealth = found\n", "health", "found"), _says("pick()", "found")],
		["a binding read in its guard", _line("func pick(it: Variant) -> void:\n\tmatch it:\n\t\t{\"k\": var found} when found < health:\n\t\t\tprint(it)\n", "health", "found"), _says("pick()", "found")],
		["a member of a class in the script", _line("class Part:\n\tvar cap: int = 9\n\n\tfunc most() -> int:\n\t\treturn MOST\n\n\nconst MOST := 5\n", "MOST", "cap"), "Part in clash.gd already uses the name cap."],
		["a signal of the script", _line("signal hurt\n\n\nfunc hit() -> void:\n\thealth -= 1\n", "health", "hurt"), "clash.gd already uses the name hurt."],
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
		["a local set from the name", _line("func hit() -> int:\n\tvar left: int = health - 1\n\treturn left\n", "health", "left"), ""],
		["a loop over the name", _line("func each() -> void:\n\tfor step: int in health:\n\t\tprint(step)\n", "health", "step"), ""],
		["a default before the parameter", _line("func hit(by: int = health, amount: int = 1) -> void:\n\tprint(by + amount)\n", "health", "amount"), ""],
		["a default before a lambda's parameter", _line("func wired() -> void:\n\tvar run: Callable = func(by: int = health, why: int = 1) -> void: print(by + why)\n\trun.call()\n", "health", "why"), ""],
		["a binding of another branch", _line("func pick(it: Variant) -> void:\n\tmatch it:\n\t\t[var found]:\n\t\t\tprint(found)\n\t\t_:\n\t\t\thealth = 1\n", "health", "found"), ""],
		["a misspelled name put right", _line("var points: int = 1\n\n\nfunc hit() -> void:\n\tpoimts -= 1\n", "poimts", "points"), ""],
		["a member of a class that never says it", _line("class Part:\n\tvar cap: int = 9\n\n\nconst MOST := 5\n", "MOST", "cap"), ""],
		["a name nobody has", _line("func hit(amount: int) -> void:\n\thealth -= amount\n", "health", "hit_points"), ""],
	])


## A name of one function: the other way round as well.
static func _locals() -> bool:
	var body: String = "func hit(amount: int) -> void:\n\tvar left: int = amount\n\tspeed = left\n\n\nfunc heal(extra: int) -> void:\n\thealth += extra\n"
	var sheet: EventSheetResource = _sheet(body)
	var below: EventSheetResource = _sheet("const T := \"\"\"a\nb\nc\nd\ne\nf\ng\nh\ni\nj\"\"\"\n\n\nfunc _ready() -> void:\n\tvar left: int = 1\n\tspeed = left\n\n\n"
		+ "func hit(amount: int) -> void:\n\thealth -= amount * speed\n\tif health < 0:\n\t\tvar rest: int = 1\n\t\tprint(rest)\n\tfor step: int in 3:\n\t\tprint(step)\n"
		+ "\tmatch [health]:\n\t\t[var found]:\n\t\t\tprint(found)\n\tvar run: Callable = func(why: int) -> void: print(why)\n\trun.call(1)\n\n\n"
		+ "func late(by: int = speed, amount: int = 1) -> void:\n\thealth -= by + amount\n")
	var event: Resource = null
	for row: Resource in below.events:
		if row is EventRow:
			event = row
	return SUPPORT.pins(NAME, [
		["a parameter renamed to a name the function reads from the script", CLASH.parameter_line(sheet, "hit", "amount", "speed"), _says("hit()", "speed")],
		["a parameter renamed to a local of the function", CLASH.parameter_line(sheet, "hit", "amount", "left"), _says("hit()", "left")],
		["with a text over lines above it", CLASH.parameter_line(below, "hit", "amount", "speed"), _says("hit()", "speed")],
		["a variable of one event, with that text above", CLASH.event_local_line(below, event, "left", "speed"), _says("_ready()", "speed")],
		["that variable, to a free name", CLASH.event_local_line(below, event, "left", "points"), ""],
		["a parameter renamed to a local of a block below", CLASH.parameter_line(below, "hit", "amount", "rest"), _says("hit()", "rest")],
		["to a loop variable below", CLASH.parameter_line(below, "hit", "amount", "step"), _says("hit()", "step")],
		["to a binding below", CLASH.parameter_line(below, "hit", "amount", "found"), _says("hit()", "found")],
		["to a lambda's parameter, where the lambda never says it", CLASH.parameter_line(below, "hit", "amount", "why"), ""],
		["to a name read only in a default before it", CLASH.parameter_line(below, "late", "amount", "speed"), ""],
		["a name only another function reads", CLASH.parameter_line(sheet, "heal", "extra", "speed"), ""],
		["a free name", CLASH.parameter_line(sheet, "hit", "amount", "points"), ""],
	])


## The clash sits in another file the rename reaches: a sheet that includes this one, and another script.
static func _other_files() -> bool:
	var other: EventSheetResource = _sheet("func hit(amount: int) -> void:\n\thealth -= amount\n", "including.gd")
	other.external_source_path = ""
	var saved: String = SUPPORT.own_path("including.tres")
	ResourceSaver.save(other, saved)
	var base_path: String = SUPPORT.own_path("base.tres")
	var base: EventSheetResource = EventSheetResource.new()
	base.variables = {"health": {"type": "int", "default": 5}}
	ResourceSaver.save(base, base_path)
	var own: PackedStringArray = PackedStringArray()
	for says_it: bool in [true, false]:
		var including: EventSheetResource = _sheet("func hit() -> void:\n\tamount = %s\n\n\nvar amount: int = 1\n" % ("health" if says_it else "2"))
		including.external_source_path = ""
		including.variables.erase("health")
		including.includes.assign([base_path])
		own.append(SUPPORT.own_path("own_%s.tres" % says_it))
		ResourceSaver.save(including, own[-1])
	var dock: EventSheetDock = EventSheetDock.new()
	dock.setup(load(base_path) as EventSheetResource)
	dock._current_sheet_path = base_path
	var listed: PackedStringArray = dock._rename.sheets_including(own)
	dock.free()
	var source: String = "extends Node2D\n\nvar foe: Walker\n\n\nfunc hit(amount: int) -> void:\n\thealth -= amount\n\tfoe.health -= amount\n"
	var reader: GDScript = load("res://addons/eventsheet/editor/dock/rename_other_files.gd")
	var bare: PackedInt32Array = reader.places_of(source, "health", [6], "Walker")
	var said_on: PackedInt32Array = reader.places_of(source, "health", [7], "Walker")
	return SUPPORT.pins(NAME, [
		["an including sheet", CLASH.includers_line(PackedStringArray([saved]), "health", "amount"), _says("hit()", "amount", "including.tres")],
		["an including sheet with the name free", CLASH.includers_line(PackedStringArray([saved]), "health", "hit_points"), ""],
		["an including sheet that has a variable of the new name", CLASH.includers_line(own.slice(0, 1), "health", "amount"), "own_true.tres already uses the name amount."],
		["one that never says the old name", CLASH.includers_line(own.slice(1), "health", "amount"), "own_false.tres already uses the name amount."],
		["and a name neither has", CLASH.includers_line(own, "health", "points"), ""],
		["both are asked", listed, own],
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
	var twins: Array[Dictionary] = []
	for folder: String in ["a", "b"]:
		var twin: String = SUPPORT.own_folder(folder).path_join("maker.gd")
		var file: FileAccess = FileAccess.open(twin, FileAccess.WRITE)
		file.store_string("extends Node\n\n\nfunc make(%s: int) -> void:\n\tprint(ZzClashWalker.new())\n" % ("Foe" if folder == "a" else "by"))
		file.close()
		twins.append({"path": twin})
	classed._head_actions._class_scripts_of = "ZzClashWalker"
	classed._head_actions._class_scripts = classed._head_actions._scripts_at(twins, {})
	var twin_line: String = classed._head_actions.class_clash_line("ZzClashWalker", "Foe")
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
		["of two scripts with one file name, the first still speaks", twin_line, _says("make()", "Foe", "maker.gd")],
		["a class renamed to a name another script declares", [_class_line("const Foe := 3\n"), _class_line("class Foe:\n\tvar at: int = 1\n"), _class_line("class Part:\n\tvar Foe: int = 1\n")],
			["a.gd already uses the name Foe.", "a.gd already uses the name Foe.", ""]],
		["Paste Special", [EventSheetPasteSpecial.clash_line(snippet, "health", "amount"), EventSheetPasteSpecial.clash_line(snippet, "health", "hp")],
			["_ready() in the copied rows already uses the name amount.", ""]],
		["an inlined body whose local wears the argument's name", CLASH.argument_line(inline_sheet, "add", "x", "amount"), _says("add()", "amount")],
		["an inlined body with the argument's name free", CLASH.argument_line(inline_sheet, "add", "x", "points"), ""],
		["a class renamed to a local's name", CLASH.line(CLASH.taken(reader, script, "Foe"), "a.gd", "Foe"), _says("a()", "Foe", "a.gd")],
	])


## The line for the class Enemy renamed to Foe in another script, which has `body` beside its use.
static func _class_line(body: String) -> String:
	var names: GDScript = EventSheetRefactor.code_names()
	var script: String = "extends Node\n\nvar foe: Enemy = null\n\n\n" + body
	var reader: RefCounted = names.of(names.CLASS, "Enemy", "Foe")
	reader.read_script(script)
	return CLASH.line(CLASH.taken(reader, script, "Foe"), "a.gd", "Foe")


## Every verdict above rests on where GDScript lets a name reach, so Godot is asked: the function is run
## before and after the rename, and the rename may only be refused where the answer changes.
static func _godot_agrees() -> bool:
	var ok: bool = true
	for row: Array in [
		["a local set from the name", "\tvar left := health - 1\n\treturn left\n", "left", true],
		["read again after it", "\tvar left := health - 1\n\treturn left + health\n", "left", false],
		["a lambda over lines in its value", "\tvar left := func() -> int:\n\t\treturn health\n\treturn left.call()\n", "left", true],
		["a value over lines", "\tvar left := (health\n\t\t+ health)\n\treturn left\n", "left", true],
		["two on one line", "\tvar a := 1; var left := 2\n\ta += health\n\treturn a + left\n", "left", false],
		["on the line of an if", "\tif health > 0: var left := 1; print(left)\n\treturn health\n", "left", true],
		["a loop over it", "\tvar sum := 0\n\tfor i in health:\n\t\tsum += i\n\treturn sum\n", "i", true],
		["in a loop on one line", "\tvar sum := 0\n\tfor i in 3: sum += i * health\n\treturn sum\n", "i", false],
		["a list pattern", "\tmatch [1, 2]:\n\t\t[var one, var two]:\n\t\t\treturn health + one + two\n\treturn 0\n", "one", false],
		["a pattern over lines", "\tmatch [1, 2]:\n\t\t[\n\t\t\tvar one,\n\t\t\t_,\n\t\t]:\n\t\t\treturn health + one\n\treturn 0\n", "one", false],
		["a dictionary pattern", "\tmatch {\"k\": 2}:\n\t\t{\"k\": var v}:\n\t\t\treturn health + v\n\treturn 0\n", "v", false],
		["a guard", "\tmatch {\"k\": 2}:\n\t\t{\"k\": var v} when v < health:\n\t\t\treturn 1\n\treturn 0\n", "v", false],
		["the name in the pattern itself", "\tmatch [1, 5]:\n\t\t[var v, health]:\n\t\t\treturn v\n\treturn 0\n", "v", true],
		["a branch on one line", "\tmatch 3:\n\t\tvar v: return health + v\n\treturn 0\n", "v", false],
		["after the match", "\tmatch [1, 2]:\n\t\t[var v, _]:\n\t\t\tprint(v)\n\treturn health\n", "v", true],
		["beside a lambda in a list", "\tvar all := [func() -> int:\n\t\tvar left := 1\n\t\treturn left, health]\n\treturn all[0].call() + all[1]\n", "left", true],
		["in a lambda in a list", "\tvar all := [func() -> int:\n\t\tvar left := 1\n\t\treturn left + health, 3]\n\treturn all[0].call() + all[1]\n", "left", false],
	]:
		var sheet: EventSheetResource = SUPPORT.reopen("extends RefCounted\n\nvar health: int = 5\n\n\nfunc answer() -> Variant:\n" + str(row[1]))
		sheet.external_source_path = SUPPORT.own_path("answer.gd")
		var said: String = CLASH.member_line(sheet, "health", str(row[2]))
		var before: Variant = _answer(sheet)
		EventSheetRefactor.rename_symbol(sheet, "health", str(row[2]))
		var after: Variant = _answer(sheet)
		ok = SUPPORT.check(NAME, "in Godot, %s: the same answer, not refused" % row[0], [str(before) != "does not load", str(before) == str(after), said.is_empty()], [true, row[3], row[3]]) and ok
	return ok


static func _answer(sheet: EventSheetResource) -> Variant:
	var script: GDScript = GDScript.new()
	script.source_code = str(EventSheetCompiler.echo(sheet).get("output", ""))
	return script.new().answer() if script.reload() == OK else "does not load"

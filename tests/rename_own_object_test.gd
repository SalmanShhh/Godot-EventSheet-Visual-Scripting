# Godot EventSheets - renaming a function or a variable renames what is said on this object: bare, after
# self, on a variable typed as this class, and in a quoted name that is certainly this object's own. The
# same name on anything else stays, and is counted so the status line can say how many were left.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const NAME := "rename_own_object_test"

const HEAD := "class_name Walker\nextends Node2D\n\nsignal hurt_by(amount: int)\n\nvar foe: Walker\nvar other: Node2D\nvar loose\n\n\nfunc take_damage(amount: int) -> void:\n\tprint(amount)\n\n\nfunc _on_body_entered(body: Node2D) -> void:\n\t"

## [what the line is, the line, the line after take_damage became hurt, how many were left]
const LINES: Array = [
	["a bare call", "take_damage(4)", "hurt(4)", 0],
	["on self", "self.take_damage(4)", "self.hurt(4)", 0],
	["on a variable typed as this class", "foe.take_damage(4)", "foe.hurt(4)", 0],
	["on a cast", "(body as Walker).take_damage(4)", "(body as Walker).hurt(4)", 0],
	["on another type", "other.take_damage(4)", "other.take_damage(4)", 1],
	["on an untyped variable", "loose.take_damage(4)", "loose.take_damage(4)", 1],
	["on the thing that entered", "body.take_damage(4)", "body.take_damage(4)", 1],
	["on a node", "$Enemy.take_damage(4)", "$Enemy.take_damage(4)", 1],
	["both on one line", "body.take_damage(1); take_damage(2)", "body.take_damage(1); hurt(2)", 1],
	["deferred on this object", "call_deferred(\"take_damage\", 4)", "call_deferred(\"hurt\", 4)", 0],
	["deferred on self", "self.call_deferred(\"take_damage\", 4)", "self.call_deferred(\"hurt\", 4)", 0],
	["deferred on another", "body.call_deferred(\"take_damage\", 4)", "body.call_deferred(\"take_damage\", 4)", 1],
	["a callable of this object", "hurt_by.connect(Callable(self, \"take_damage\"))", "hurt_by.connect(Callable(self, \"hurt\"))", 0],
	["a callable of another", "hurt_by.connect(Callable(body, \"take_damage\"))", "hurt_by.connect(Callable(body, \"take_damage\"))", 1],
	["connected by name", "hurt_by.connect(take_damage)", "hurt_by.connect(hurt)", 0],
	["asked of another", "print(body.has_method(\"take_damage\"))", "print(body.has_method(\"take_damage\"))", 1],
	["a node of that name", "$take_damage.hide()", "$take_damage.hide()", 0],
]


static func run() -> bool:
	var rows: Array = []
	for line: Array in LINES:
		var path: String = SUPPORT.own_path("walker.gd")
		var sheet: EventSheetResource = SUPPORT.reopen(HEAD + str(line[1]) + "\n")
		sheet.external_source_path = path
		var renamed: Dictionary = EventSheetRefactor.rename_member(sheet, "take_damage", "hurt")
		var output: String = SUPPORT.compile_output(sheet, path)
		rows.append([line[0], output, HEAD.replace("func take_damage", "func hurt") + str(line[2]) + "\n"])
		rows.append(["%s, left" % line[0], renamed["left"], line[3]])
	rows.append_array(_variables())
	rows.append_array(_parameters())
	rows.append_array(_classes_inside())
	rows.append_array(_letters())
	rows.append_array(_parent_calls())
	rows.append(["the status line says how many were left", EventSheetRenameRefactor.left_text("take_damage", 2),
		" Left as they are: 2 use(s) of take_damage on other objects or in quotes."])
	rows.append(["and nothing when none were", EventSheetRenameRefactor.left_text("take_damage", 0), ""])
	return SUPPORT.pins(NAME, rows)


## A variable follows the same rule, and its node path is not it.
static func _variables() -> Array:
	var source: String = "extends Node2D\n\nvar health: int = 3\n\n\nfunc _ready() -> void:\n\thealth -= 1\n\tself.health -= 1\n\t$health.hide()\n\t%health.hide()\n\t$Enemy.health = 2\n\tprint({health = 1}, \"health\")\n"
	var path: String = SUPPORT.own_path("health.gd")
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	sheet.external_source_path = path
	EventSheetRefactor.rename_member(sheet, "health", "hp")
	var wired: String = "extends Node2D\n\nvar clock: Timer\nsignal hurt_by(clock_time: float)\n\n\nfunc _ready() -> void:\n\tclock.timeout.connect(func() -> void:\n\t\tprint(clock)\n\t)\n\tclock.start()\n"
	var wired_path: String = SUPPORT.own_path("wired.gd")
	var wired_sheet: EventSheetResource = SUPPORT.reopen(wired)
	wired_sheet.external_source_path = wired_path
	EventSheetRefactor.rename_member(wired_sheet, "clock", "beat")
	return [["the connect line an opened file wrote follows", SUPPORT.compile_output(wired_sheet, wired_path),
		wired.replace("clock_time", "?").replace("clock", "beat").replace("?", "clock_time")],
		["a variable on this object only", SUPPORT.compile_output(sheet, path),
		source.replace("var health", "var hp").replace("\thealth -=", "\thp -=").replace("self.health", "self.hp")]]


## One rename of an opened script: what it is saved as, whether that loads, and what the window listed.
static func _renamed(label: String, source: String, from: String, to: String, expected: String, listed: Variant = null) -> Array:
	var path: String = SUPPORT.own_path("renamed.gd")
	var sheet: EventSheetResource = SUPPORT.reopen(source)
	sheet.external_source_path = path
	var receipt: GDScript = load("res://addons/eventsheet/editor/dock/rename_receipt.gd")
	var shown: PackedStringArray = receipt.shown_lines(sheet, from, to)
	EventSheetRefactor.rename_member(sheet, from, to, false)
	var output: String = SUPPORT.compile_output(sheet, path)
	var script: GDScript = GDScript.new()
	script.source_code = output
	var rows: Array = [[label, output, expected], ["%s: loads" % label, script.reload(), OK]]
	if listed != null:
		rows.append(["%s: the window lists it" % label, Array(shown), listed])
	return rows


## A class written inside the script has its own variables and functions. It sees this script's only
## through an object, or when it extends it; a constant it sees by its bare name.
static func _classes_inside() -> Array:
	var gun: String = "class_name TestGunHost\nextends Node2D\n\n@export var speed: float = 100.0\n\n\nclass Bullet extends RefCounted:\n\t# speed of the bullet\n\tvar speed := 5.0\n\tvar at := Vector2.ZERO\n\n\tfunc step(delta: float) -> void:\n\t\tat.x += speed * delta\n\t\tself.speed += 1.0\n\n\nfunc fire() -> void:\n\tvar one := Bullet.new()\n\tone.speed = speed * 2.0\n"
	var part: String = "extends Node\n\n\nclass Part:\n\tvar left := 1\n\n\tfunc take_damage(amount: int) -> void:\n\t\tleft -= amount\n\n\tfunc explode() -> void:\n\t\ttake_damage(left)\n\t\tcall(\"take_damage\", left)\n\n\nfunc take_damage(amount: int) -> void:\n\tprint(amount)\n\n\nfunc _ready() -> void:\n\ttake_damage(1)\n"
	var lent: String = "extends Node\n\nconst TOP = 3\n\n\nclass Part:\n\tfunc reach() -> int:\n\t\treturn TOP\n\n\nclass Own:\n\tvar TOP := 1\n\n\tfunc reach() -> int:\n\t\treturn TOP\n\n\nfunc _ready() -> void:\n\tprint(TOP)\n"
	var two_deep: String = "extends Node\n\nvar speed := 1\n\n\nclass Outer:\n\tclass Inner:\n\t\tvar speed := 2\n\n\t\tfunc read() -> int:\n\t\t\treturn speed\n\n\tvar speed := 3\n\n\tfunc read() -> int:\n\t\treturn speed\n\n\nfunc _ready() -> void:\n\tprint(speed)\n"
	var rows: Array = _renamed("a variable of a class inside", gun, "speed", "pace",
		gun.replace("@export var speed", "@export var pace").replace("= speed * 2.0", "= pace * 2.0"))
	rows.append_array(_renamed("a function of a class inside", part, "take_damage", "hurt",
		part.replace("\nfunc take_damage", "\nfunc hurt").replace("\n\ttake_damage(1)", "\n\thurt(1)")))
	rows.append_array(_renamed("a constant a class inside reads", lent, "TOP", "MOST",
		lent.replace("const TOP", "const MOST").replace("print(TOP)", "print(MOST)").replace("return TOP\n\n\nclass Own", "return MOST\n\n\nclass Own"),
		["return TOP → return MOST", "const TOP = 3 → const MOST = 3", "print(TOP) → print(MOST)"]))
	rows.append_array(_renamed("a class inside a class", two_deep, "speed", "pace",
		two_deep.replace("\n\nvar speed", "\n\nvar pace").replace("print(speed)", "print(pace)")))
	# The same classes held as code, which a row reads as one piece.
	var held: EventSheetResource = EventSheetResource.new()
	var code: RawCodeRow = RawCodeRow.new()
	code.code = "class Bullet:\n\tvar speed := 5.0\n\tfunc step() -> float:\n\t\treturn speed\n\nclass Big extends TestGunHost:\n\tfunc read() -> float:\n\t\treturn speed + self.speed\n\nfunc read() -> float:\n\treturn speed"
	held.custom_class_name = "TestGunHost"
	held.variables = {"speed": {"type": "float", "default": 1.0}}
	held.events.append(code)
	EventSheetRefactor.rename_member(held, "speed", "pace")
	rows.append(["a class held as code", code.code,
		"class Bullet:\n\tvar speed := 5.0\n\tfunc step() -> float:\n\t\treturn speed\n\nclass Big extends TestGunHost:\n\tfunc read() -> float:\n\t\treturn pace + self.pace\n\nfunc read() -> float:\n\treturn pace"])
	return rows


## A name is whole up to the last of its letters, whatever alphabet they are from.
static func _letters() -> Array:
	var energy: String = "extends Node\n\nvar énergie: int = 10\n\n\nfunc _ready() -> void:\n\ténergie -= 1\n\tprint(énergie)\n"
	var year: String = "extends Node\n\nvar a: int = 1\nvar año: int = 2024\n\n\nfunc _ready() -> void:\n\tprint(a, año)\n\taño += a\n"
	var life: String = "extends Node\n\nvar жизнь: int = 10\n\n\nfunc _ready() -> void:\n\tжизнь -= 1\n"
	var rows: Array = _renamed("an accent", energy, "énergie", "force", energy.replace("énergie", "force"),
		["var énergie: int = 10 → var force: int = 10", "énergie -= 1 → force -= 1", "print(énergie) → print(force)"])
	rows.append_array(_renamed("a longer name with an accent stays", year, "a", "first",
		year.replace("var a:", "var first:").replace("print(a,", "print(first,").replace("+= a", "+= first")))
	rows.append_array(_renamed("another alphabet", life, "жизнь", "life", life.replace("жизнь", "life")))
	var roll: EventSheetResource = SUPPORT.reopen("extends Node\n\n\nfunc roll(dé: int, amount: int) -> int:\n\tprint(dé)\n\treturn dé * amount\n")
	var code: String = ""
	EventSheetRefactor.rename_in_function(roll.functions[0], "dé", "sides")
	(roll.functions[0] as EventFunction).params[0].id = "sides"
	code = SUPPORT.compile_output(roll, SUPPORT.own_path("roll.gd"))
	rows.append(["a parameter with an accent", code.substr(code.find("func ")), "func roll(sides: int, amount: int) -> int:\n\tprint(sides)\n\treturn sides * amount\n"])
	return rows


## A function that replaces its parent's runs that one with `super(...)`, which goes by the function's own
## name: renamed, it says the parent's name.
static func _parent_calls() -> Array:
	var player: GDScript = GDScript.new()
	player.source_code = "extends Node\n\n\nfunc take_damage(amount: int, source: String) -> int:\n\treturn amount\n"
	var parent: String = SUPPORT.own_path("parent_player.gd")
	ResourceSaver.save(player, parent)
	var boss: String = "extends \"%s\"\n\n\nfunc take_damage(amount: int, source: String) -> int:\n\tsuper(amount, source)\n\tprint(\"super(1)\")\n\treturn super(amount * 2, source)\n\n\nfunc _ready() -> void:\n\ttake_damage(1, \"x\")\n" % parent
	# As rows: the action that runs the parent's function, and a value that asks it.
	var held: EventSheetResource = EventSheetResource.new()
	var takes: EventFunction = EventFunction.new()
	takes.function_name = "take_damage"
	var event: EventRow = EventRow.new()
	for made: Array in [["CallParentFunction", {"args": "4"}, ""], ["SetVar", {"var_name": "left", "value": "super(4) + 1"}, ""], ["", {"said": "super(4)"}, "print(\"{said}\")"]]:
		var action: ACEAction = ACEAction.new()
		action.provider_id = "Core"
		action.ace_id = made[0]
		action.params = made[1]
		action.codegen_template = made[2]
		event.actions.append(action)
	takes.events.append(event)
	held.functions.append(takes)
	EventSheetRefactor.rename_member(held, "take_damage", "hurt")
	var written: String = str(EventSheetCompiler.echo(held)["output"])
	return [["a call of the parent's function in rows", written.substr(written.find("func hurt")),
		"func hurt() -> void:\n\tsuper.take_damage(4)\n\tleft = super.take_damage(4) + 1\n\tprint(\"super(4)\")\n"]] + _renamed("a call of the parent's function", boss, "take_damage", "hurt",
		boss.replace("func take_damage", "func hurt").replace("\tsuper(", "\tsuper.take_damage(").replace("return super(", "return super.take_damage(").replace("\ttake_damage(1", "\thurt(1"),
		["func take_damage(amount: int, source: String) -> int: → func hurt(amount: int, source: String) -> int:",
			"super(amount, source) → super.take_damage(amount, source)",
			"return super(amount * 2, source) → return super.take_damage(amount * 2, source)", "take_damage(1, \"x\") → hurt(1, \"x\")"])


## A parameter is renamed in its own function, where a key of that name is a word of its own.
static func _parameters() -> Array:
	var event_function: EventFunction = EventFunction.new()
	event_function.function_name = "hurt"
	var param: ACEParam = ACEParam.new()
	param.id = "amount"
	param.type_name = "int"
	event_function.params.append(param)
	var code: RawCodeRow = RawCodeRow.new()
	code.code = "print(amount, {amount = 1}, {\"x\": amount}, info.amount, $amount, \"amount\")\nfoe.hurt(amount)"
	var event: EventRow = EventRow.new()
	event.actions.append(code)
	event_function.events.append(event)
	EventSheetRefactor.rename_in_function(event_function, "amount", "points")
	return [["a parameter, not a key, a member, a node or a text", (event.actions[0] as RawCodeRow).code,
		"print(points, {amount = 1}, {\"x\": points}, info.amount, $amount, \"amount\")\nfoe.hurt(points)"]]

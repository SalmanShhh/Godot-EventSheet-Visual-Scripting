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

@tool
extends RefCounted

## A small edit to an opened .gd changes the lines of that edit and no others.

const SUPPORT := preload("res://tests/support.gd")
const Edits := preload("res://tools/edit_footprint_edits.gd")
const NAME := "tidy_edits"

const PLAIN := """extends Node2D

signal won

@export var speed: int = 5
@export_group("Look")
@export var tint: Color = Color.WHITE

@onready var timer: Timer = $Timer


# Sets things up.
func _ready() -> void:
	print("hi")


func _process(delta: float) -> void:
	# Walk.
	position.x += speed * delta


func helper() -> void:
	print("help")
"""

const WIRED := """extends Node2D


func _ready() -> void:
	$Timer.timeout.connect(_on_timer_timeout)


func _process(delta: float) -> void:
	position.x += delta


func _on_timer_timeout() -> void:
	queue_free()


# The end.
"""


# A handler the file named its own way (not the name a new one would be given) keeps its place.
const OWN_NAMES := """extends Area2D


func _ready() -> void:
	$Timer.timeout.connect(_on_timeout)
	body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	push_warning("low health")


func _on_timeout() -> void:
	print("wave spawns")


func _on_body_entered(_body: Node) -> void:
	push_warning("hit taken")
"""


# Statements that go on past a blank line, a comment at the margin or an unindented item.
const DICT_BLANK := """extends Node

var prices := {
	"apple": 1,

	"pear": 2,
}


func _ready() -> void:
	print(prices)
"""

const EXPORT_DICT_BLANK := """extends Node

@export var prices := {
	"apple": 1,

	"pear": 2,
}
const RARE := [
	"a",
# the rare one

	"b",
]
@onready var seen := {
	"x": 1,

}


func _ready() -> void:
	print(prices, RARE, seen)
"""

const SETTER_BLANK := """extends Node2D

signal changed(value)

var health: int = 10:
	set(value):
		health = value

		changed.emit(value)
	get:
		return health

@onready var bar = $Bar


func _process(delta):
	if health < 0:
		queue_free()
"""

const TEXT_BLOCK := """extends Node

var help := \"\"\"Press
start
func not_one():
\"\"\"
var picker := func() -> int:
	var total := 1

	return total


func _ready() -> void:
	print(help, picker)
"""

const UNINDENTED := """extends Node

const NAMES = [
"a",
"b",
]
var points = [
# first
	1,
	2,
]


func _ready() -> void:
	if points:
		print(NAMES)
"""

const OWN_STEP := """extends CharacterBody2D

@export var speed = 100


func _physics_process(dt):
	velocity.x = speed
	move_and_slide()


func _process(dt):
	rotation += dt
"""

const GROUPED := """extends Node2D

@export var hp := 3


func _ready() -> void:
	#region Setup
	# Say hello.
	if hp == 1:
		print("a")
	if hp == 2:
		print("b")
	#endregion
	if hp == 3:
		print("c")
"""


static func run() -> bool:
	var ok: bool = true
	for source: String in [DICT_BLANK, EXPORT_DICT_BLANK, SETTER_BLANK, TEXT_BLOCK, UNINDENTED,
			DICT_BLANK.replace("\n", "\r\n"), SETTER_BLANK.replace("\t", "    ")]:
		ok = SUPPORT.check(NAME, "spread statement untouched", Edits.saved(Edits.opened(source), source), source) and ok
		for exported: bool in [false, true]:
			for from_table: bool in [false, true]:
				var sheet: EventSheetResource = Edits.opened(source)
				if from_table:
					sheet.variables["lives"] = {"type": "int", "default": 0, "exported": exported, "options": [], "attributes": {}}
				else:
					var declared: LocalVariable = LocalVariable.new()
					declared.name = "lives"
					declared.type_name = "int"
					declared.default_value = 0
					declared.exported = exported
					EventForgeRowPlace.add(sheet, declared)
				var written: String = Edits.saved(sheet, source).replace("\r\n", "\n")
				ok = SUPPORT.check(NAME, "a variable added beside a spread statement loads", _loads(written), true) and ok
				ok = SUPPORT.check(NAME, "and only adds lines", Edits.lines_outside(source.replace("\r\n", "\n"),
					written.replace("lives", "tidy_edit"), "add export"), 0) and ok
	# A first exported variable goes above the typed node variables, never under `@onready`.
	var noded: EventSheetResource = Edits.opened("extends Node\n\n\nfunc _ready() -> void:\n\tpass\n")
	noded.typed_node_variables = true
	noded.node_variable_types["$Child"] = "Node"
	var call_row: RawCodeRow = RawCodeRow.new()
	call_row.code = "$Child.queue_free()"
	var ready_event: EventRow = EventRow.new()
	ready_event.trigger_provider_id = "Core"
	ready_event.trigger_id = "OnReady"
	ready_event.actions.append(call_row)
	EventForgeRowPlace.append(noded, ready_event)
	for from_table: bool in [false, true]:
		var with_export: EventSheetResource = noded.duplicate(true)
		if from_table:
			with_export.variables["lives"] = {"type": "int", "default": 0, "exported": true, "options": [], "attributes": {}}
		else:
			var first_export: LocalVariable = LocalVariable.new()
			first_export.name = "lives"
			first_export.type_name = "int"
			first_export.default_value = 0
			first_export.exported = true
			EventForgeRowPlace.add(with_export, first_export)
		var out: String = str(EventSheetCompiler.echo(with_export).get("output", ""))
		ok = SUPPORT.check(NAME, "the sheet declares a node variable", out.contains("@onready var "), true) and ok
		ok = SUPPORT.check(NAME, "first export above the node variables, table %s" % from_table,
			out.find("@export var lives") >= 0 and out.find("@export var lives") < out.find("@onready var "), true) and ok
		var reopened: EventSheetResource = Edits.opened(out)
		ok = SUPPORT.check(NAME, "and the file is still read as typed", reopened.typed_node_variables, true) and ok
		ok = SUPPORT.check(NAME, "and saves as it stands", Edits.saved(reopened, out), out) and ok
	# A new event before the first one of its function leaves the head as the file wrote it, and says
	# the time step the way that head names it.
	for source: String in [OWN_STEP, OWN_STEP.replace("(dt)", "(delta)").replace("+= dt", "+= delta"),
			OWN_STEP.replace("(dt)", "(_dt)").replace("+= dt", "+= 1.0")]:
		var stepped: EventSheetResource = Edits.opened(source)
		var added: EventRow = EventRow.new()
		added.trigger_provider_id = "Core"
		added.trigger_id = "OnProcess"
		var spin: RawCodeRow = RawCodeRow.new()
		spin.code = "position.x += delta  # one delta\nprint(\"delta\")"
		added.actions.append(spin)
		var before_at: int = 0
		while not (stepped.events[before_at] is EventRow and (stepped.events[before_at] as EventRow).trigger_id == "OnProcess"):
			before_at += 1
		stepped.events.insert(before_at, added)
		var out: String = Edits.saved(stepped, source)
		ok = SUPPORT.check(NAME, "new first event, script loads", _loads(out), true) and ok
		ok = SUPPORT.check(NAME, "comment and string keep their word", out.contains("# one delta\n\tprint(\"delta\")"), true) and ok
		ok = SUPPORT.check(NAME, "physics head as written", out.contains(source.get_slice("\n\n\n", 1)), true) and ok
		if not source.contains("(_dt)"):
			var head: String = "func _process(%s):\n" % ("dt" if source.contains("(dt)") else "delta")
			ok = SUPPORT.check(NAME, "frame head as written", out.contains(head), true) and ok
	# The same event written into a function that is shown as code.
	var code_step: String = "extends Node2D\n\n\nfunc _process(dt):\n\tpass # Replace with function body.\n"
	var joined: EventSheetResource = Edits.opened(code_step)
	var into: EventRow = EventRow.new()
	into.trigger_provider_id = "Core"
	into.trigger_id = "OnProcess"
	var line: RawCodeRow = RawCodeRow.new()
	line.code = "rotation += delta"
	into.actions.append(line)
	EventForgeRowPlace.append(joined, into)
	var joined_out: String = Edits.saved(joined, code_step)
	ok = SUPPORT.check(NAME, "written into a code function, loads", _loads(joined_out), true) and ok
	ok = SUPPORT.check(NAME, "after its last line", joined_out, code_step + "\trotation += dt\n") and ok
	# Grouping inside a region keeps that region's own comment inside it.
	var grouped: EventSheetResource = Edits.opened(GROUPED)
	var region_tool: GDScript = load("res://addons/eventsheet/editor/dock/region_in_function.gd")
	var first_event: int = 0
	while not (grouped.events[first_event] is EventRow):
		first_event += 1
	ok = SUPPORT.check(NAME, "group inside a region", region_tool.surround(grouped, grouped.events, [[first_event, first_event]],
		"New Region"), true) and ok
	ok = SUPPORT.check(NAME, "only region lines added", Edits.saved(grouped, GROUPED), GROUPED.replace(
		"\tif hp == 1:\n\t\tprint(\"a\")\n", "\t#region New Region\n\tif hp == 1:\n\t\tprint(\"a\")\n\t#endregion\n")) and ok
	for source: String in [PLAIN, WIRED, PLAIN.replace("\n", "\r\n"), PLAIN.replace("\t", "    "), "\uFEFF" + PLAIN,
			PLAIN.trim_suffix("\n")]:
		ok = SUPPORT.check(NAME, "untouched", Edits.saved(Edits.opened(source), source), source) and ok
		for kind: String in Edits.KINDS:
			var sheet: EventSheetResource = Edits.opened(source)
			if not Edits.edit(sheet, kind):
				continue
			var written: String = Edits.saved(sheet, source).replace("\r\n", "\n")
			var plain: String = source.replace("\r\n", "\n")
			ok = SUPPORT.check(NAME, "%s: lines outside the edit" % kind, Edits.lines_outside(plain, written, kind), 0) and ok
			ok = SUPPORT.check(NAME, "%s: in its place" % kind, Edits.misplaced(plain, written, kind), 0) and ok
	var own: EventSheetResource = Edits.opened(OWN_NAMES)
	ok = SUPPORT.check(NAME, "own handler names open as events", own.events.filter(func(row: Variant) -> bool:
		return row is RawCodeRow and (row as RawCodeRow).code.contains("func ")).size(), 0) and ok
	ok = SUPPORT.check(NAME, "own handler names save as written", Edits.saved(own, OWN_NAMES), OWN_NAMES) and ok
	# A new exported variable follows the last one outside a group; a new On ready event goes into `_ready`.
	ok = SUPPORT.check(NAME, "export place", _after(PLAIN, "add export"),
		PLAIN.replace("speed: int = 5\n", "speed: int = 5\n@export var tidy_edit_value: int = 3\n")) and ok
	ok = SUPPORT.check(NAME, "ready stays", _after(PLAIN, "add to _ready"),
		PLAIN.replace("print(\"hi\")\n", "print(\"hi\")\n\tprint(\"tidy_edit\")\n")) and ok
	# A `_ready` that only connects keeps its place when it gets its first event.
	ok = SUPPORT.check(NAME, "wired ready", _after(WIRED, "add to _ready"),
		WIRED.replace("_on_timer_timeout)\n", "_on_timer_timeout)\n\tprint(\"tidy_edit\")\n")) and ok
	# A deleted last event takes its own comment with it rather than giving it to the next function.
	ok = SUPPORT.check(NAME, "comment goes with its event", _after(PLAIN, "delete a last event"),
		PLAIN.replace("func _process(delta: float) -> void:\n\t# Walk.\n\tposition.x += speed * delta\n\n\n", "")) and ok
	var no_exports: String = "extends Node\n\nconst TOP := 3\n\n@onready var child: Node = $Child\n"
	ok = SUPPORT.check(NAME, "no export yet", _after(no_exports, "add export"),
		no_exports.replace("TOP := 3\n", "TOP := 3\n\n@export var tidy_edit_value: int = 3\n")) and ok
	# Two edits in one save, and a copy of the sheet (what undo keeps) says the same.
	var both: EventSheetResource = Edits.opened(PLAIN)
	Edits.edit(both, "add export")
	Edits.edit(both, "add to _ready")
	var copy: EventSheetResource = both.duplicate(true)
	ok = SUPPORT.check(NAME, "two edits, copied", Edits.saved(copy, PLAIN), Edits.saved(both, PLAIN)) and ok
	return ok


static func _loads(source: String) -> bool:
	var script: GDScript = GDScript.new()
	script.source_code = source
	return script.reload() == OK


static func _after(source: String, kind: String) -> String:
	var sheet: EventSheetResource = Edits.opened(source)
	Edits.edit(sheet, kind)
	return Edits.saved(sheet, source)

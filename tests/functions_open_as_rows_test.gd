# Six shapes of function the reader used to leave as a card of code, each now opened as rows that write the file
# back byte for byte. Every case is a small script holding the one shape that cost a function its rows.
@tool
class_name FunctionsOpenAsRowsTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const P := "functions_open_as_rows_test"

## A callback in the middle of the file whose body holds the tags a group leaves above its events.
const GROUP_TAGS: String = """extends Node2D

# @ace_group(uid="juice", name="Juice", color="#8C66D9", toggleable=true)
var __group_juice_active: bool = true
var beat: int = 0
var clock: float = 0.0

func _process(delta: float) -> void:
	clock += delta
	# @group:juice
	if __group_juice_active and clock >= 0.5:
		clock = fmod(clock, 0.5)
		beat += 1

func _ready() -> void:
	beat = 0
"""

## An `elif` written over two lines, after a chain the reader had to keep as code, with a note on an annotation
## name above it.
const WRAPPED_ELIF: String = """extends Node


func pick(v: Dictionary) -> String:
	var s: String = ""
	if str(v.get("a")).length() > 3 and v.has("a"):
		s = "a"
	# @onready: a note that reads like an annotation
	elif v.get("b") is Dictionary and v.has("b"):
		s = "b"
	elif v.has("c") and v.get("c") is Dictionary \\
			and (v.get("c") as Dictionary).get("x") is Dictionary:
		s = "c"
	elif v.has("d"):
		s = "d"
	return s
"""

## A gap in a list written over lines.
const BLANK_IN_LIST: String = """extends Node


func lines() -> Array:
	var out: Array = [
		"one",

		"two",
	]
	return out
"""

## A note between an `if` block and its `else`, in a callback that reads `delta`.
const NOTE_BEFORE_ELSE: String = """extends Node2D

var clock: float = 0.0
var w: bool = false
var b: int = 0

func _physics_process(delta: float) -> void:
	if w:
		clock += delta
	# first note
	# second note
	else:
		b = 2
"""

## A published verb whose annotations are not in the order the sheet writes them.
const ANNOTATION_ORDER: String = """extends RefCounted
signal healed(amount: int)

## @ace_action
## @ace_name("Heal")
## @ace_category("Health")
## @ace_icon("res://addons/eventsheet/icons/eventsheet.svg")
## @ace_display_template("Heal {amount} HP")
## @ace_codegen_template("health += {amount}")
func heal(amount: int) -> void:
	healed.emit(amount)

## @ace_action
## @ace_name("Announce")
## @ace_description("Says it. No template on purpose: the
## generated script owns an instance and calls this directly.")
func announce(amount: int) -> void:
	print(amount)
"""


## How many functions of the opened script are a card of code: a row holding a whole `func`.
static func _functions_as_code(sheet: EventSheetResource) -> int:
	var cards: int = 0
	for row: Variant in sheet.events:
		if row is RawCodeRow and ((row as RawCodeRow).code.begins_with("func ") or (row as RawCodeRow).code.begins_with("static func ")):
			cards += 1
	return cards


static func _rows_for(label: String, source: String) -> Array:
	var path: String = SUPPORT.own_path("functions_open_as_rows_%s.gd" % label)
	var sheet: EventSheetResource = SUPPORT.reopen(source, true, path)
	return [
		["%s: no function is a card of code" % label, _functions_as_code(sheet), 0],
		["%s: it writes its own bytes back" % label, SUPPORT.reemit(source, path), source],
	]


static func run() -> bool:
	var rows: Array = []
	rows.append_array(_rows_for("group tags in a callback", GROUP_TAGS))
	rows.append_array(_rows_for("wrapped elif after code", WRAPPED_ELIF))
	rows.append_array(_rows_for("a gap in a list", BLANK_IN_LIST))
	rows.append_array(_rows_for("note before else", NOTE_BEFORE_ELSE))
	rows.append_array(_rows_for("annotation order", ANNOTATION_ORDER))
	return SUPPORT.pins(P, rows)

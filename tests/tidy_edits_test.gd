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


static func run() -> bool:
	var ok: bool = true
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


static func _after(source: String, kind: String) -> String:
	var sheet: EventSheetResource = Edits.opened(source)
	Edits.edit(sheet, kind)
	return Edits.saved(sheet, source)

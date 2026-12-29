# Godot EventSheets - a `#` note among a function's statements is the NOTE OF THE ACTION BELOW IT.
#
# The lines a person wrote directly above a statement explain that statement, so they ride on it
# (ACEAction.note_above): dragging the action drags its note, the sheet draws the note quietly beside
# the action, and the file comes back byte for byte. A TODO, a note kept apart by an empty line, a
# commented-out statement and a `##` line are not that - they stay the comment rows they have always been.
@tool
class_name NoteAboveActionTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "note_above_action_test"

const SOURCE := """extends Node2D

var lives = 3
var score = 0


func hit() -> void:
	lives -= 1

	# remember to flash
	# then reset the score
	score = 0
	print("hit")
	# TODO: fix later
	print("later")

	# kept apart from the line below

	print("end")
	if lives < 0:
		# inside the branch
		print("dead")
	#spaceless note
	print("tail")
"""


static func run() -> bool:
	var sheet: EventSheetResource = SUPPORT.reopen(SOURCE, true, "")
	var event: EventRow = _function_event(sheet)
	var rows: Array = [["the function opens as an event", event != null, true]]
	if event != null:
		var carried: Array = []
		var comment_rows: Array = []
		for body_row: Variant in _body_rows(sheet):
			for entry: Variant in (body_row as EventRow).actions:
				if entry is ACEAction and not (entry as ACEAction).note_above.is_empty():
					carried.append([(entry as ACEAction).note_above, (entry as ACEAction).note_above_marker])
				elif entry is CommentRow:
					comment_rows.append((entry as CommentRow).text)
		rows.append(["the notes touching an action ride on it", carried,
			[["remember to flash\nthen reset the score", ""], ["spaceless note", "#"]]])
		rows.append(["a TODO, a note kept apart and a note opening a body stay comment rows", comment_rows,
			["TODO: fix later", "kept apart from the line below", "inside the branch"]])
	rows.append(["the file saves back to the same bytes", SUPPORT.reemit(SOURCE, "user://note_above_probe.gd") == SOURCE, true])
	# Moving the action moves its note: put `score = 0` first and the note is still directly above it.
	var moved: EventSheetResource = SUPPORT.reopen(SOURCE, true, "")
	var moved_event: EventRow = _function_event(moved)
	if moved_event != null:
		var at: int = -1
		for index: int in moved_event.actions.size():
			var candidate: Variant = moved_event.actions[index]
			if candidate is ACEAction and not (candidate as ACEAction).note_above.is_empty():
				at = index
				break
		if at > 0:
			var action: Variant = moved_event.actions[at]
			moved_event.actions.remove_at(at)
			moved_event.actions.insert(0, action)
			var written: String = SUPPORT.compile_output(moved, "user://note_above_moved.gd")
			rows.append(["the moved action writes its note directly above it", written.contains("\t# remember to flash\n\t# then reset the score\n\tscore = 0\n\tlives -= 1\n"), true])
			rows.append(["the note is written once", written.count("# remember to flash"), 1])
			rows.append(["the line it left is not written with the note", written.contains("\t# remember to flash\n\tlives -= 1"), false])
	return SUPPORT.pins(P, rows + _notes_that_stay())


## A note directly above an else or an event switched off belongs to no statement inside it, and a group tag
## somebody typed where no group's event can stand is a note: each stays on the line it was written on. Each
## body is read in a function, in an event's own handler and in `_ready`, and none of it opens as code.
static func _notes_that_stay() -> Array:
	var rows: Array = []
	var wired: String = "\t\tb.pressed.connect(func() -> void: score += 1)\n"
	var off_wired: String = "\t\t# @off\n\t\tif false:\n\t\t\tb.pressed.connect(func() -> void: score += 1)\n"
	var bodies: Dictionary = {
		"above an else": "\tif score > 3:\n\t\tprint(3)\n\t# n\n\telse:\n\t\tprint(1)\n",
		"above an else, in a loop": "\tfor i in 3:\n\t\tif score > 3:\n\t\t\tprint(3)\n\t\t# n\n\t\telse:\n\t\t\tprint(1)\n",
		"above an else on one line": "\tif score > 3:\n\t\tprint(3)\n\t# n\n\telse: print(1)\n",
		"above an elif": "\tif score > 3:\n\t\tprint(3)\n\t# n\n\telif score > 1:\n\t\tprint(1)\n",
		"above an else switched off": "\tif score > 3:\n\t\tprint(3)\n\t# n\n\t# @off\n\telif false:\n\t\tprint(1)\n",
		"above an off event": "\tprint(0)\n\t# n\n\t# @off\n\tif false:\n\t\tprint(1)\n",
		"above an off event, after a branch": "\tif score > 3:\n\t\tprint(3)\n\t# n\n\t# @off\n\tif false:\n\t\tprint(1)\n",
		"above an off event, in a branch": "\tif score > 3:\n\t\tif score > 4:\n\t\t\tprint(3)\n\t\t# n\n\t\t# @off\n\t\tif false:\n\t\t\tprint(1)\n",
	}
	for holder: String in ["for i in 3:", "if score > 2:"]:
		for held: Array in [["an off connect", off_wired], ["a connect", wired], ["an if", "\t\tif score > 3:\n\t\t\tprint(3)\n"]]:
			bodies["a typed tag after %s, in %s" % [held[0], holder]] = "\t%s\n%s\t\t# @group:calm\n" % [holder, held[1]]
			bodies["a typed tag between %s and a statement, in %s" % [held[0], holder]] = "\t%s\n%s\t\t# @group:calm\n\t\tprint(4)\n" % [holder, held[1]]
	var path: String = SUPPORT.own_path("_note_places.gd")
	for label: String in bodies:
		for declared: String in ["", "## @ace_group(uid=\"calm\", name=\"Calm\")\n\n"]:
			for where: String in ["func wire() -> void:\n", "func _process(delta: float) -> void:\n", "func _ready() -> void:\n"]:
				var source: String = "extends Control\n\n%svar score: int = 0\nvar b: Button = null\n\n\n%s%s" % [declared, where, bodies[label]]
				var called: String = "%s, %s%s" % [label, where.get_slice("(", 0), "" if declared.is_empty() else ", the group declared"]
				var sheet: EventSheetResource = SUPPORT.reopen(source, true, "")
				rows.append(["%s: opens as rows" % called, sheet.events.any(func(row: Resource) -> bool:
					return row is RawCodeRow and (row as RawCodeRow).code.contains("func ")), false])
				sheet.external_source_path = path
				rows.append(["%s: saved untouched it is unchanged" % called, SUPPORT.compile_output(sheet, path), source])
	return rows


static func _function_event(sheet: EventSheetResource) -> EventRow:
	if sheet == null:
		return null
	for function_row: Variant in sheet.functions:
		if function_row is EventFunction and str((function_row as EventFunction).function_name) == "hit":
			for body_row: Variant in (function_row as EventFunction).events:
				if body_row is EventRow:
					return body_row as EventRow
	return null


## Every event of the `hit` function's body, in order, each followed by the events nested under it.
static func _body_rows(sheet: EventSheetResource) -> Array:
	var rows: Array = []
	for function_row: Variant in sheet.functions:
		if function_row is EventFunction:
			for body_row: Variant in (function_row as EventFunction).events:
				_collect(body_row, rows)
	return rows


static func _collect(entry: Variant, rows: Array) -> void:
	if entry is EventRow:
		rows.append(entry)
		for sub: Variant in (entry as EventRow).sub_events:
			_collect(sub, rows)

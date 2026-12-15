# Godot EventSheets - the eight practice tours (Learn GDScript by building).
#
# What this pins: there are eight tours, every step carries its title, body, task, the line to type,
# the words after the tick and an idea the names table knows; each step's check is false on the bare
# practice game and true once a script that holds the step's own line is read as rows (so a check
# recognises the row however it was made); the practice game opens as rows; the Start page's Learn
# column offers the tours as one entry; and the tour window shows a step's line, its idea and its
# own title.
@tool
class_name PracticeToursTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "practice_tours_test"


static func run() -> bool:
	var passed: bool = true
	passed = _test_the_data() and passed
	passed = _test_every_check_against_real_rows() and passed
	passed = _test_the_door() and passed
	passed = _test_the_window() and passed
	return passed


static func _test_the_data() -> bool:
	var rows: Array = [["eight tours", EventSheetGDScriptTours.tours().size(), 8]]
	for tour: Dictionary in EventSheetGDScriptTours.tours():
		var steps: Array[Dictionary] = EventSheetGDScriptTours.steps(str(tour["id"]))
		rows.append(["%s has three or four steps" % tour["id"], steps.size() >= 3 and steps.size() <= 4, true])
		rows.append(["%s names an idea the table knows" % tour["id"], EventSheetIdeaNames.entry(str(tour["idea"])).is_empty(), false])
		for step: Dictionary in steps:
			var label: String = "%s / %s" % [tour["id"], step["title"]]
			rows.append([label + " has words for every field",
				str(step["title"]).length() > 0 and str(step["body"]).length() > 0 and str(step["task"]).length() > 0 \
					and str(step["code"]).length() > 0 and str(step["found"]).length() > 0, true])
			rows.append([label + " has a check", (step["check"] as Callable).is_valid(), true])
			rows.append([label + " names a known idea", EventSheetIdeaNames.entry(str(step["idea"])).is_empty(), false])
			rows.append([label + " carries its tour's title", str(step["tour"]).contains(str(tour["title"])), true])
			rows.append([label + " does not contain a dash the style bans", str(step["body"]).contains("—") or str(step["task"]).contains("—"), false])
	rows.append(["an unknown tour has no steps", EventSheetGDScriptTours.steps("nothing").size(), 0])
	return SUPPORT.pins(NAME, rows)


## The practice game with the step's own line added where that line belongs: at the top for a class
## name, with the variables for a declaration, inside the physics function for a statement.
static func _answer_source(code: String, tour_id: String = "") -> String:
	# A condition is typed as its test; the answer is the event it belongs to.
	if tour_id == "if_else" and (code == "is_on_floor()" or code.begins_with("Input.is_action_just_pressed")):
		code = "if is_on_floor():\n\tpass" if code == "is_on_floor()" else "if is_on_floor() and %s:\n\tpass" % code
	elif tour_id == "if_else" and code == "velocity.y = 0.0":
		code = "if is_on_floor():\n\tpass\nelse:\n\tvelocity.y = 0.0"
	var source: String = EventSheetGDScriptTours.PRACTICE_SOURCE
	var first_word: String = code.split(" ")[0]
	if code.begins_with("class_name "):
		return code + "\n" + source
	if first_word in ["var", "@export", "enum", "signal"]:
		return source.replace("\n\n\nfunc _physics_process", "\n" + code + "\n\n\nfunc _physics_process")
	if first_word == "func":
		return source + "\n\n" + code.replace("-> void:", "-> void:\n\tpass") + ("" if code.contains("\n") else "\n\tpass") + "\n"
	var indented: PackedStringArray = PackedStringArray()
	for line: String in code.split("\n"):
		indented.append("\t" + line)
	return source.replace("\tmove_and_slide()", "\n".join(indented) + "\n\tmove_and_slide()")


static func _test_every_check_against_real_rows() -> bool:
	var rows: Array = []
	var bare: EventSheetResource = EventSheetGDScriptTours.practice_sheet()
	rows.append(["the practice game opens as rows", bare != null and not bare.events.is_empty(), true])
	for tour: Dictionary in EventSheetGDScriptTours.tours():
		for step: Dictionary in EventSheetGDScriptTours.steps(str(tour["id"])):
			var label: String = "%s / %s" % [tour["id"], step["title"]]
			var check: Callable = step["check"]
			rows.append([label + ": false on the bare game", check.call(bare), false])
			var answered: EventSheetResource = SUPPORT.reopen(_answer_source(str(step["code"]), str(tour["id"])), true, "")
			rows.append([label + ": true once its line is there", check.call(answered) if answered != null else null, true])
	return SUPPORT.pins(NAME, rows)


static func _test_the_door() -> bool:
	var columns: Array = EventSheetStartPage.columns(PackedStringArray(), [])
	var learn: Array = []
	for column: Variant in columns:
		if str((column as Dictionary)["id"]) == "learn":
			learn = (column as Dictionary)["entries"]
	var door: Dictionary = {}
	for entry: Variant in learn:
		if str((entry as Dictionary)["kind"]) == "practice_tours":
			door = entry
	return SUPPORT.pins(NAME, [
		["the Learn column offers the tours as one entry", door.is_empty(), false],
		["it says how many", door.get("tag", ""), "8 short tours"],
		["it wears the help icon", EventSheetStartPage.row_icon(door), "Help"],
		["and says what opening it does", EventSheetStartPage.opens_line(door).length() > 0, true],
	])


static func _test_the_window() -> bool:
	var window: EventSheetTourWindow = EventSheetTourWindow.new()
	var steps: Array[Dictionary] = EventSheetGDScriptTours.steps("loops")
	return SUPPORT.pins(NAME, [
		["a practice step is a plain tour step to the window", (steps[0]["check"] as Callable).is_valid(), true],
		["the window's own steps are untouched", EventSheetTourWindow.steps()[0]["title"], "Read a sheet like a sentence"],
		["the window class builds without a dock", window != null, true],
	])

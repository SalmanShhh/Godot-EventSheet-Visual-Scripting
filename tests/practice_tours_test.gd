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
	passed = _test_the_game_folder() and passed
	passed = _test_the_door() and passed
	passed = _test_the_window() and passed
	return passed


static func _test_the_data() -> bool:
	var rows: Array = [["eight tours", EventSheetGDScriptTours.tours().size(), 8]]
	for tour: Dictionary in EventSheetGDScriptTours.tours():
		var steps: Array[Dictionary] = EventSheetGDScriptTours.steps(str(tour["id"]))
		rows.append(["%s has five steps" % tour["id"], steps.size(), 5])
		rows.append(["%s starts by naming the folder and ends by reading the script" % tour["id"], [steps[0]["kind"], steps[4]["kind"]], ["folder", "script"]])
		rows.append(["%s ends naming its idea" % tour["id"], str(steps[4]["idea"]), str(tour["idea"])])
		rows.append(["%s names an idea the table knows" % tour["id"], EventSheetIdeaNames.entry(str(tour["idea"])).is_empty(), false])
		for step: Dictionary in steps:
			var label: String = "%s / %s" % [tour["id"], step["title"]]
			rows.append([label + " has a title, a body and a task", str(step["title"]).length() > 0 and str(step["body"]).length() > 0 and str(step["task"]).length() > 0, true])
			rows.append([label + " carries its tour's title", str(step["tour"]).contains(str(tour["title"])), true])
			rows.append([label + " does not contain a dash the style bans", str(step["body"]).contains("\u2014") or str(step["task"]).contains("\u2014"), false])
			if str(step["kind"]) != "":
				continue
			rows.append([label + " has words for every field",
				str(step["title"]).length() > 0 and str(step["body"]).length() > 0 and str(step["task"]).length() > 0 \
					and str(step["code"]).length() > 0 and str(step["found"]).length() > 0, true])
			rows.append([label + " has a check", (step["check"] as Callable).is_valid(), true])
			rows.append([label + " names a known idea", EventSheetIdeaNames.entry(str(step["idea"])).is_empty(), false])
	rows.append(["an unknown tour has no steps", EventSheetGDScriptTours.steps("nothing").size(), 0])
	return SUPPORT.pins(NAME, rows)


## The practice game with the step's own line added where that line belongs: at the top for a class
## name, with the variables for a declaration, inside the physics function for a statement.
static func _answer_source(code: String, tour_id: String = "") -> String:
	# A condition is typed as its test; the answer is the event it belongs to.
	if tour_id == "if_else" and code.begins_with("is_on_floor()\n"):
		code = "if is_on_floor() and %s:\n\tpass" % code.split("\n")[1]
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
			if str(step["kind"]) != "":
				continue
			var label: String = "%s / %s" % [tour["id"], step["title"]]
			var check: Callable = step["check"]
			rows.append([label + ": false on the bare game", check.call(bare), false])
			var answered: EventSheetResource = SUPPORT.reopen(_answer_source(str(step["code"]), str(tour["id"])), true, "")
			rows.append([label + ": true once its line is there", check.call(answered) if answered != null else null, true])
	return SUPPORT.pins(NAME, rows)


static func _test_the_game_folder() -> bool:
	var folder: String = SUPPORT.own_path("practice_game_folder")
	var first: Dictionary = EventSheetGDScriptTours.write_game(folder)
	var kept: String = FileAccess.get_file_as_string(str(first["script_path"]))
	# The reader edits the script; a second tour into the same folder must not touch it.
	var edited: FileAccess = FileAccess.open(str(first["script_path"]), FileAccess.WRITE)
	edited.store_string("# mine\n")
	edited.close()
	var second: Dictionary = EventSheetGDScriptTours.write_game(folder)
	var still: String = FileAccess.get_file_as_string(str(first["script_path"]))
	var scene: String = FileAccess.get_file_as_string(str(first["scene_path"]))
	var opened: EventSheetResource = SUPPORT.reopen(kept, true, "")
	var removed: int = EventSheetGDScriptTours.remove_game(first["paths"])
	var removed_second: int = EventSheetGDScriptTours.remove_game(second["paths"])
	return SUPPORT.pins(NAME, [
		["the game is written", first["ok"], true],
		["a script and a scene", (first["paths"] as PackedStringArray).size(), 2],
		["the script is the practice game", kept, EventSheetGDScriptTours.PRACTICE_SOURCE],
		["the scene names the script", scene.contains(str(first["script_path"])), true],
		["the script opens as rows", opened != null and not opened.events.is_empty(), true],
		["a second game goes beside it, never over it", [second["ok"], second["script_path"] != first["script_path"], still], [true, true, "# mine\n"]],
		["the second script took the next free name", str(second["script_path"]).get_file(), "player_2.gd"],
		["both files of the first game are removed", removed, 2],
		["both files of the second game are removed", removed_second, 2],
		["the folder is gone when it is empty", DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(folder)), false],
		["a folder outside the project is refused", EventSheetGDScriptTours.folder_problem("C:/somewhere").length() > 0, true],
		["the plugin's own folder is refused", EventSheetGDScriptTours.folder_problem("res://addons/mine").length() > 0, true],
		["the project root is refused", EventSheetGDScriptTours.folder_problem("res://").length() > 0, true],
		["a plain folder is fine", EventSheetGDScriptTours.folder_problem("res://practice_game/"), ""],
		["a refused folder writes nothing", EventSheetGDScriptTours.write_game("res://addons/mine")["ok"], false],
	])


static func _test_the_door() -> bool:
	var columns: Array = EventSheetStartPage.sections(PackedStringArray(), [])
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
		["a practice step is a plain tour step to the window", (steps[1]["check"] as Callable).is_valid(), true],
		["the window's own steps are untouched", EventSheetTourWindow.steps()[0]["title"], "Read a sheet like a sentence"],
		["the window class builds without a dock", window != null, true],
	])

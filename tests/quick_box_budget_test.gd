@tool
class_name QuickBoxBudgetTest
extends RefCounted

# Godot EventSheets - what a letter typed in the type-to-add box costs.
#
# The box runs the add window's search. What the search reads of the project is kept while the box is
# open, so a letter pays for the search and not for reading the vocabulary, the variables and the scene
# again. The median of the letters of three sentences is held to a budget of about five times what was
# measured where it was set (114 ms), so a shared runner's bad minute does not fail it. A box that reads
# everything again on each letter is several times over it.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "quick_box_budget_test"
const KEY_BUDGET_MS := 600.0
const SENTENCES: PackedStringArray = ["destroy enemy", "set health to 10", "touching"]


static func run() -> bool:
	EventSheetAceUsageStats.reset_for_tests()
	EventSheetPackLibrary.warm_search()
	EventSheetPackLibrary.finish_warm()
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	var sheet := EventSheetResource.new()
	sheet.host_class = "CharacterBody2D"
	sheet.variables["health"] = {"type": "int", "default": 3}
	dock.setup(sheet)
	dock._ghost_row.open("action")
	var picker: ACEPickerDialog = dock._ace_picker
	# The first search of a box reads the project; the letters after it are what is timed.
	dock._ghost_row._refresh("print")
	var kept: Dictionary = picker._quick_cache
	var variables: int = picker._quick_variables.size()
	var times: Array[float] = []
	for sentence: String in SENTENCES:
		for length: int in range(1, sentence.length() + 1):
			var from: int = Time.get_ticks_usec()
			dock._ghost_row._refresh(sentence.left(length))
			times.append((Time.get_ticks_usec() - from) / 1000.0)
	times.sort()
	var median: float = times[times.size() / 2]
	print("[quick box] median per letter %.0f ms over %d letters" % [median, times.size()])
	var ok: bool = SUPPORT.pins(NAME, [
		["a letter costs within the budget", median < KEY_BUDGET_MS, true],
		["what was read is kept from letter to letter", is_same(picker._quick_cache, kept), true],
		["the variables are read once", [picker._quick_variables.size(), variables > 0], [variables, true]],
	])
	dock._ghost_row.open("action")
	ok = SUPPORT.pins(NAME, [["opening the box reads again", is_same(picker._quick_cache, kept), false]]) and ok
	dock._ghost_row._refresh("print")
	kept = picker._quick_cache
	dock.setup(EventSheetResource.new())
	dock._quick_match_ranked("print", 1)
	ok = SUPPORT.pins(NAME, [["another sheet reads again", is_same(picker._quick_cache, kept), false]]) and ok
	dock.free()
	return ok

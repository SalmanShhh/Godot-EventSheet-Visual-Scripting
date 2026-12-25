# Godot EventSheets - the first-time tour's step script.
#
# The tour is data-driven (EventSheetTourWindow.steps()): 7 steps teaching the core loop, each with
# an optional live check the poll evaluates against the open sheet. This pins the content shape and
# drives every check with synthetic sheets, so a tour regression names the exact step.
@tool
class_name TourWindowTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var passed: bool = true
	var steps: Array[Dictionary] = EventSheetTourWindow.steps()
	passed = _check("the tour is 7 steps", steps.size(), 7) and passed
	for index: int in range(steps.size()):
		var step: Dictionary = steps[index]
		passed = _check("step %d has a title, body and task" % (index + 1),
			not str(step.get("title", "")).is_empty() and not str(step.get("body", "")).is_empty() and not str(step.get("task", "")).is_empty(), true) and passed

	# The live checks: steps 2, 3, 4 and 6 watch for the asked-for action; 1, 5 and 7 are read-only.
	var checked_steps: Array = []
	for index: int in range(steps.size()):
		if (steps[index]["check"] as Callable).is_valid():
			checked_steps.append(index + 1)
	passed = _check("steps 2, 3, 4 and 6 carry live checks", checked_steps, [2, 3, 4, 6]) and passed
	passed = _check("step 6 has the reader put the sheet on a node and play", steps[5]["title"], "Put it in a scene and play") and passed
	passed = _check("step 6 stays pending on a sheet with no file",
		bool((steps[5]["check"] as Callable).call(EventSheetResource.new())), false) and passed

	var empty_sheet: EventSheetResource = EventSheetResource.new()
	var event_sheet: EventSheetResource = EventSheetResource.new()
	var row: EventRow = EventRow.new()
	event_sheet.events.append(row)
	passed = _check("step 2 stays pending on an empty sheet",
		bool((steps[1]["check"] as Callable).call(empty_sheet)), false) and passed
	passed = _check("step 2 completes once an event exists",
		bool((steps[1]["check"] as Callable).call(event_sheet)), true) and passed
	passed = _check("step 3 stays pending without a condition",
		bool((steps[2]["check"] as Callable).call(event_sheet)), false) and passed
	row.conditions.append(ACECondition.new())
	passed = _check("step 3 completes once a condition exists",
		bool((steps[2]["check"] as Callable).call(event_sheet)), true) and passed
	passed = _check("step 4 stays pending without an action",
		bool((steps[3]["check"] as Callable).call(event_sheet)), false) and passed
	row.actions.append(ACEAction.new())
	passed = _check("step 4 completes once an action exists",
		bool((steps[3]["check"] as Callable).call(event_sheet)), true) and passed
	passed = _check("checks survive a null sheet (no open sheet = pending, never a crash)",
		bool((steps[1]["check"] as Callable).call(null)), false) and passed
	# An event the reader put inside a group (or under another event) ticks the same steps.
	var grouped_sheet: EventSheetResource = EventSheetResource.new()
	var group: EventGroup = EventGroup.new()
	var grouped_row: EventRow = EventRow.new()
	grouped_row.conditions.append(ACECondition.new())
	group.events.append(grouped_row)
	grouped_sheet.events.append(group)
	passed = _check("an event inside a group ticks step 2",
		bool((steps[1]["check"] as Callable).call(grouped_sheet)), true) and passed
	passed = _check("a condition inside a group ticks step 3",
		bool((steps[2]["check"] as Callable).call(grouped_sheet)), true) and passed
	var parent_row: EventRow = EventRow.new()
	var child_row: EventRow = EventRow.new()
	child_row.actions.append(ACEAction.new())
	parent_row.sub_events.append(child_row)
	grouped_row.sub_events.append(parent_row)
	passed = _check("an action on a sub-event ticks step 4",
		bool((steps[3]["check"] as Callable).call(grouped_sheet)), true) and passed
	passed = _check("the progress reads as dots as well as a count",
		EventSheetTourWindow.progress_dots(1, 7), "●●○○○○○") and passed
	passed = _test_no_step_points_at_a_retired_button(steps) and passed
	return passed


## THE TOUR POINTS AT THE SURFACE THAT IS THERE. The editor's top strip rests: one cascading Menu,
## the save/undo/redo icons, the play button, Quick add and a chevron. A step that says "click Add
## Event in the toolbar" or "click the GDScript button in the toolbar" is telling a beginner to look
## for a button their strip does not show - so no step may name one. The doors the tour uses instead
## are the ones the canvas and the Menu actually carry: the corner links, the lanes, the keys, and
## Menu ▸ View.
static func _test_no_step_points_at_a_retired_button(steps: Array[Dictionary]) -> bool:
	var offenders: PackedStringArray = PackedStringArray()
	for index: int in range(steps.size()):
		var task: String = str(steps[index].get("task", ""))
		for phrase: String in ["Add Event in the toolbar", "GDScript button in the toolbar",
				"click Add Condition", "click Add Action", "in the toolbar"]:
			if task.contains(phrase):
				offenders.append("step %d: %s" % [index + 1, phrase])
	return _check("no step sends a reader to a button the resting strip does not show",
		offenders, PackedStringArray())


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("tour_window_test", label, actual, expected)

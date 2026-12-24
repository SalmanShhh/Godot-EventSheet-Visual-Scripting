@tool
class_name ShooterTourTest
extends RefCounted

# EventForge - the top-down shooter tour: ten steps and a closing one, each checked against the line its rows write.
#
# The finished showcase's own main sheet is the proof: every step that has a check must pass on it,
# and none may pass on an empty sheet - so a check can neither be satisfied by nothing nor miss the
# row it teaches. The showcase the last step opens must ship.

const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var finished: EventSheetResource = EventSheetGDScriptImporter.new().import_external(
		"res://demo/showcase/top_down_shooter/top_down_shooter.gd")
	var empty: EventSheetResource = EventSheetResource.new()
	empty.host_class = "Node2D"
	var passed_on_finished: Array = []
	var passed_on_empty: Array = []
	var checked: int = 0
	for step: Dictionary in EventSheetShooterTour.steps():
		var check: Callable = step.get("check", Callable())
		if not check.is_valid():
			continue
		checked += 1
		if bool(check.call(finished)):
			passed_on_finished.append(str(step["title"]))
		if bool(check.call(empty)):
			passed_on_empty.append(str(step["title"]))
	var titles: Array = []
	for step: Dictionary in EventSheetShooterTour.steps():
		titles.append(str(step["title"]))
	# The row step 6 asks for, made the way a reader makes it, ticks the step.
	var practice: EventSheetResource = EventSheetResource.new()
	practice.host_class = "Node2D"
	var picking: EventRow = EventRow.new()
	picking.trigger_provider_id = "Core"
	picking.trigger_id = "OnProcess"
	var picked: PickFilter = PickFilter.for_new_row()
	picked.collection_kind = PickFilter.CollectionKind.GROUP
	picked.collection_value = "family_shooter_monster"
	picked.iterator_name = "shooter_monster"
	picked.predicate_expression = "shooter_monster.health <= 0"
	picking.pick_filters.append(picked)
	practice.events.append(picking)
	var sixth: Callable = EventSheetShooterTour.steps()[5]["check"]
	return SUPPORT.pins("shooter_tour_test", [
		["a For each row of the reader's own ticks the picking step", bool(sixth.call(practice)), true],
		["the guide's code is the shipped code", _not_shipped(), []],
		["ten steps and a closing one, in the order the game is built", titles, ["The player faces the mouse", "Click fires",
			"A bullet appears at the player", "Monsters keep coming", "Keep a score",
			"A monster with no health explodes", "Boom, and a point", "Show the score",
			"Read what you wrote", "Play the finished game", "The same thing with a signal"]],
		["every checked step passes on the finished game", passed_on_finished.size(), checked],
		["none passes on an empty sheet", passed_on_empty, []],
		["the showcase it ends at ships", ResourceLoader.exists(EventSheetShooterTour.SHOWCASE_SCENE), true],
	])


## Every block of the guide's ten steps, as lines of one shipped script, in order and unbroken. Indentation
## aside, since the guide shows some lines out of their function.
static func _not_shipped() -> Array:
	var shipped: Array = []
	for file_name: String in ["top_down_shooter", "monster", "bullet"]:
		var lines: PackedStringArray = PackedStringArray()
		for line: String in FileAccess.get_file_as_string("res://demo/showcase/top_down_shooter/%s.gd" % file_name).split("\n"):
			lines.append(line.strip_edges())
		shipped.append("\n".join(lines))
	var steps: String = FileAccess.get_file_as_string("res://docs/GUIDE-TOP-DOWN-SHOOTER-TUTORIAL.md").get_slice("**One more:", 0)
	var missing: Array = []
	var blocks: PackedStringArray = steps.split("```gdscript\n")
	for index: int in range(1, blocks.size()):
		var wanted: PackedStringArray = PackedStringArray()
		for line: String in blocks[index].get_slice("\n```", 0).split("\n"):
			wanted.append(line.strip_edges())
		var block: String = "\n".join(wanted)
		if not shipped.any(func(text: String) -> bool: return text.contains(block)):
			missing.append(block)
	return missing

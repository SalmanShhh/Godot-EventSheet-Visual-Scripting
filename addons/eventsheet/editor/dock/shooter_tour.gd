@tool
class_name EventSheetShooterTour
extends RefCounted

# The top-down shooter tour: the first game most event-sheet users have already built once, rebuilt
# here row by row on a practice sheet, with the finished game one click away in the showcases.
#
# It rides the same tour window as the built-in tour (EventSheets.start_tour), so it floats beside
# the sheet, never gates Next on a check, and Skip closes it. Each step's check COMPILES the practice
# sheet and looks for the line the step's row writes - so it recognises the row however the reader
# made it (the picker, Quick add, the Ghost Row or typing GDScript), and a test can pin every check
# against real rows without a window.

## The finished game this tour rebuilds, opened from the last step.
const SHOWCASE_SCENE := "res://demo/showcase/top_down_shooter/top_down_shooter.tscn"


## Offered only where its scenes are: the steps name scenes that no step makes.
static func is_offered(showcase_scene: String = SHOWCASE_SCENE) -> bool:
	return ResourceLoader.exists(showcase_scene)


static func steps() -> Array[Dictionary]:
	var title: String = EventSheetL10n.translate("Build a top-down shooter")
	var made: Array[Dictionary] = _steps()
	for step: Dictionary in made:
		step["tour"] = title
	return made


static func _steps() -> Array[Dictionary]:
	return [
		{
			"title": "The player faces the mouse",
			"body": "On every frame the Player turns toward the mouse. In the sheet that is one action under an On process event: set the Player's rotation to the direction from the Player to the mouse.",
			"task": "Add an event with no condition (it runs on process) and an action: Set Property on $Player, rotation = $Player.global_position.direction_to(get_global_mouse_position()).angle().",
			"check": func(sheet: EventSheetResource) -> bool:
				return _writes(sheet, ["get_global_mouse_position()", "rotation ="]),
		},
		{
			"title": "Click fires",
			"body": "A click is an input event. The row asks \"is this the left mouse button being pressed?\" and runs once per click.",
			"task": "Add an event on On Input with the condition On Mouse Button Pressed (event), button MOUSE_BUTTON_LEFT.",
			"check": func(sheet: EventSheetResource) -> bool: return _writes(sheet, ["MOUSE_BUTTON_LEFT"]),
		},
		{
			"title": "A bullet appears at the player",
			"body": "Make A Copy makes one more of a scene: the scene is the object type. The copy is placed where you say and added to the game.",
			"task": "Add a variable bullet_scene holding the bullet scene. Under the click add Make A Copy of bullet_scene, set the copy's position to $Player.position, then Add Child.",
			"check": func(sheet: EventSheetResource) -> bool:
				return _writes(sheet, ["MOUSE_BUTTON_LEFT", "instantiate()"]),
		},
		{
			"title": "Monsters keep coming",
			"body": "Every X seconds is a condition with its own clock, so the event below it runs once per interval.",
			"task": "Add an event with Every X Seconds (1.2). Make A Copy of a monster_scene variable, set its position to a random point on an edge, then Add Child.",
			"check": func(sheet: EventSheetResource) -> bool: return _writes(sheet, ["__every_", "instantiate()"]),
		},
		{
			"title": "Keep a score",
			"body": "A sheet variable belongs to the object the sheet is on - here, the game itself.",
			"task": "Add a variable score, a whole number starting at 0.",
			"check": func(sheet: EventSheetResource) -> bool: return _writes(sheet, ["var score"]),
		},
		{
			"title": "A monster with no health explodes",
			"body": "In another event-sheet editor a condition on Monster picks every monster that passes it. Here a script belongs to one node, so the same words are a For each over the Monster family - and the Ghost Row writes it for you.",
			"task": "Press C, type \"ShooterMonster health <= 0\" and pick the For each line it offers.",
			# The row writes its test either way round: "skip the ones with health left" is how it compiles.
			"check": func(sheet: EventSheetResource) -> bool:
				return _writes(sheet, ["get_nodes_in_group(\"family_", "health <= 0"]) \
						or _writes(sheet, ["get_nodes_in_group(\"family_", "health > 0"]),
		},
		{
			"title": "Boom, and a point",
			"body": "The actions under the For each run once for each monster it picked, with that monster as the one being talked about.",
			"task": "Under it make a copy of an explosion_scene variable at the monster's position and Add Child, Add 1 to score, and Free Node on the monster.",
			"check": func(sheet: EventSheetResource) -> bool: return _writes(sheet, ["score += 1", "queue_free()"]),
		},
		{
			"title": "Show the score",
			"body": "The HUD is a Label. Its text is written when the score changes, not on every frame.",
			"task": "Under the same For each, add Set Text (formatted) on $Hud with \"Score %d\" and score.",
			"check": func(sheet: EventSheetResource) -> bool: return _writes(sheet, [".text =", "score"]),
		},
		{
			"title": "Read what you wrote",
			"body": "Every row is a line of GDScript you could have typed. Nothing runs that you cannot read.",
			"task": "Press the Both button above the sheet and find the For each loop your picking row wrote.",
			"check": Callable(),
		},
		{
			"title": "Play the finished game",
			"body": "The finished game - with the bullet and monster sheets that go with this one - is a showcase you can open, play and change.",
			"task": "Open the Start page's Top-Down Shooter (New… ▸ Showcases) and press the play button.",
			"check": Callable(),
		},
		{
			"title": "The same thing with a signal",
			"body": "The For each asks every monster on every frame. The other way round, a monster says when it has died and the game listens, so nothing is asked until something happens.",
			"task": "Try it on your own copy: give the monster a signal died, emit it when its health runs out, and connect it to the game where the monster is made. The tutorial guide shows the lines.",
			"check": Callable(),
		},
	]


## True when the sheet's compiled GDScript holds every one of the snippets - the lines a step's
## rows write, however the reader made them.
static func _writes(sheet: EventSheetResource, snippets: Array) -> bool:
	if sheet == null:
		return false
	var output: String = str(EventSheetCompiler.echo(sheet).get("output", ""))
	for snippet: Variant in snippets:
		if not output.contains(str(snippet)):
			return false
	return true

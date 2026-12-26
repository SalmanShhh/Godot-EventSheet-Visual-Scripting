# Godot EventSheets - the Recipes guide's platformer walks at the speed it is set to.
#
# The pack moves its body itself, so a recipe that also asks for Move And Slide moves it twice a step.
# Both ways the recipe offers are run in a physics loop (a process of their own) and the distance walked
# in one second is compared with the speed; the guide's own words are held to what was run. The way without
# the pack is the guide's own rows, and its character has to come down again from a jump.
@tool
class_name RecipePlatformerTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "recipe_platformer_test"
const GUIDE := "res://docs/GUIDE-RECIPES.md"
const RUN := preload("res://tests/fixtures/recipe_platformer_run.gd")
## What the four events write: Godot's own template for this body, in its order.
const WRITTEN := "func _physics_process(delta: float) -> void:\n\tif not (is_on_floor()):\n\t\tvelocity += get_gravity() * delta\n\tif is_on_floor() and Input.is_action_just_pressed(&\"ui_accept\"):\n\t\tvelocity.y = -400.0\n\tvelocity.x = Input.get_axis(\"ui_left\", \"ui_right\") * 300.0\n\tmove_and_slide()"


static func run() -> bool:
	var output: Array = []
	OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path",
		ProjectSettings.globalize_path("res://"), "--script", "res://tests/fixtures/recipe_platformer_run.gd"], output, true)
	var walked: Dictionary = {}
	var speed: Dictionary = {}
	var jumped: String = ""
	for line: String in "\n".join(PackedStringArray(output)).split("\n"):
		var words: PackedStringArray = line.strip_edges().split(" ", false)
		if words.size() == 4 and words[0] == "RECIPE":
			walked[words[1]] = int(words[2].get_slice("=", 1))
			speed[words[1]] = int(words[3].get_slice("=", 1))
		elif words.size() == 4 and words[0] == "JUMPED":
			jumped = " ".join(words.slice(1))
	var unknown: PackedStringArray = PackedStringArray()
	var written: String = SUPPORT.compile_output(RUN.sheet_from_guide(unknown), SUPPORT.own_path("recipe_platformer.gd"))
	var recipe: String = FileAccess.get_file_as_string(GUIDE).get_slice("## 3. Hello, Jump", 1).get_slice("## 4.", 0)
	var with_pack: String = recipe.get_slice("from the ground up", 0)
	var ground_up: String = recipe.get_slice("from the ground up", 1)
	return SUPPORT.pins(NAME, [
		["with the pack, one second walks one speed", walked.get("pack", -1), speed.get("pack", -2)],
		["from the ground up, one second walks one speed", walked.get("ground_up", -1), speed.get("ground_up", -2)],
		["from the ground up, a jump goes up and lands", jumped, "stood=true up=85 back=true"],
		["every row the guide names is in the vocabulary", Array(unknown), []],
		["its events write Godot's own template", written.substr(written.find("func ")).strip_edges(), WRITTEN],
		["the pack recipe asks for no movement of its own", [with_pack.contains("needs no sheet"), with_pack.contains("On Process")], [true, false]],
		["the other way moves on the physics step", [ground_up.contains("On Physics Process"), ground_up.contains("On Process")], [true, false]],
	])

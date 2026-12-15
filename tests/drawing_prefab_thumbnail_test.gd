# Godot EventSheets - a drawing gets its thumbnail in the FileSystem dock.
#
# Godot asks a preview generator about the BUILT-IN class of what it previews, and a drawing is a Resource with a script on
# it: the class it names is "Resource", never "DrawingPrefabResource". The generator answered only to the script's own name,
# so the dock never asked it and showed the plain file icon. These pins hold the two questions the dock's call comes down
# to: which kinds of resource are offered, and which text files are drawings. The generator itself exists only in the
# editor, so the editor run queues the previewer and pictures the dock.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "drawing_prefab_thumbnail_test"
const GENERATOR_PATH := "res://addons/eventsheet/editor/inspector/drawing_prefab_preview_generator.gd"
const FIXTURE_PATH := "res://tests/fixtures/drawing_prefab_before_the_card.tres"


static func run() -> bool:
	var generator: GDScript = load(GENERATOR_PATH)
	var first_line: String = FileAccess.open(FIXTURE_PATH, FileAccess.READ).get_line()
	return SUPPORT.pins(TEST_NAME, [
		["a resource of the built-in class the editor names is offered", generator.call("offers", "Resource"), true],
		["a drawing named by its own class is offered too", generator.call("offers", "DrawingPrefabResource"), true],
		["a texture is not offered", generator.call("offers", "Texture2D"), false],
		["a saved drawing's first line names the class", generator.call("names_drawing", first_line), true],
		["a plain resource's first line does not", generator.call("names_drawing", "[gd_resource type=\"Resource\" format=3]"), false],
		["another script class does not", generator.call("names_drawing", "[gd_resource type=\"Resource\" script_class=\"LootTableResource\" format=3]"), false],
	])

@tool
class_name TeardownReadsTest
extends RefCounted

# What the workspace leaves behind as it closes. A worker still running when the editor quits takes the process
# down, so the two background reads can be asked to stop and are joined; a lambda still held in a static list at
# that point does the same, so the plugin takes its own row-menu entry back.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "teardown_reads_test"
const JUICE_DOOR: String = "res://addons/eventsheet/editor/dock/juice_row_menu_door.gd"
const REGISTRY: String = "res://addons/eventsheet/api/dock_registry.gd"


static func run() -> bool:
	EventSheetPackLibrary.forget()
	EventSheetPackLibrary.warm_search()
	EventSheetPackLibrary.stop_warm()
	var library_after_stop: Array = [EventSheetPackLibrary._search_task, EventSheetPackLibrary._search_index_cache.size()]
	EventSheetPickerRecipes.clear_cache()
	EventSheetPickerRecipes.warm()
	EventSheetPickerRecipes.stop_warm()
	var recipes_after_stop: Array = [EventSheetPickerRecipes._task, EventSheetPickerRecipes._loaded]
	var ok: bool = SUPPORT.pins(NAME + ": background reads", [
		["a stopped library read leaves no task and keeps nothing", library_after_stop, [-1, 0]],
		["a search afterwards reads the list in full", EventSheetPackLibrary.search("jump", EventSheetPackLibrary.LIBRARY_ROOT, "res://tests/no_such_project").is_empty(), false],
		["a stopped recipe read leaves no task and keeps nothing", recipes_after_stop, [-1, false]],
		["a search afterwards draws the recipes", EventSheetPickerRecipes.all_recipes().is_empty(), false],
		["the annotation words are there before anything asks, so a worker never fills them",
			EventSheetAnnotationLine._known.size(), EventSheetAnnotationLine.WORDS.size()],
	])
	EventSheetPackLibrary.forget()
	EventSheetPickerRecipes.clear_cache()
	var registry: Script = load(REGISTRY)
	var door: Script = load(JUICE_DOOR)
	var before: int = (registry.get("_row_menu_items") as Array).size()
	door.call("register")
	var registered: int = (registry.get("_row_menu_items") as Array).size()
	door.call("unregister")
	ok = SUPPORT.pins(NAME + ": row menu", [
		["the entry is registered", registered, before + 1],
		["and taken back", (registry.get("_row_menu_items") as Array).size(), before],
	]) and ok
	return ok

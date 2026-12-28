@tool
extends RefCounted

# Godot EventSheets - a search on one node's page of the add window.
#
# The page of a picked node answers to the words the full search answers to: every row of the node that the
# full search lists for a word is listed there too. And when the list holds nothing, Add is off.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "picker_scope_search_test"
const Level := preload("res://tests/search_phrases_test.gd")
const WORDS: PackedStringArray = [
	"destroy", "delete", "remove", "kill", "queue free", "hide", "invisible", "show", "visible", "move",
	"position", "rotate", "spin", "scale", "size", "color", "touch", "collide", "overlap", "wait",
]


static func run() -> bool:
	var script_path: String = SUPPORT.own_path("picker_scope_search/player.gd")
	DirAccess.make_dir_recursive_absolute(script_path.get_base_dir())
	var file: FileAccess = FileAccess.open(script_path, FileAccess.WRITE)
	file.store_string(Level.SOURCE)
	file.close()
	var root: Node = Level._level(load(script_path))
	var sheet: EventSheetResource = SUPPORT.reopen(Level.SOURCE, true, script_path)
	sheet.external_source_path = script_path
	var made: Dictionary = Level._picker(sheet, root)
	var picker: ACEPickerDialog = made["picker"]
	var ok: bool = _the_same_words_find_the_same_rows(picker)
	ok = _add_is_off_with_nothing_listed(picker) and ok
	(made["host"] as Node).free()
	root.free()
	return ok


static func _listed(picker: ACEPickerDialog, typed: String) -> PackedStringArray:
	picker._search.text = typed
	picker._refresh_tree()
	picker._select_first_match()
	var found: PackedStringArray = PackedStringArray()
	var item: TreeItem = picker._tree.get_root()
	while item != null:
		var held: Variant = item.get_metadata(0)
		if held is ACEDefinition and not found.has((held as ACEDefinition).get_identifier()):
			found.append((held as ACEDefinition).get_identifier())
		item = item.get_next_in_tree()
	return found


static func _the_same_words_find_the_same_rows(picker: ACEPickerDialog) -> bool:
	var pins: Array = []
	picker.open("append_action", false, null)
	var full: Dictionary = {}
	for word: String in WORDS:
		full[word] = _listed(picker, word)
	pins.append(["the page of the node opens", picker._enter_scene_node("Coin"), true])
	var of_the_node: PackedStringArray = _listed(picker, "")
	for word: String in WORDS:
		var there: PackedStringArray = _listed(picker, word)
		var missing: PackedStringArray = PackedStringArray()
		for listed: String in full[word]:
			var id: String = "Core::QueueFreeNode" if listed == "Core::QueueFree" else listed
			if of_the_node.has(id) and not there.has(id):
				missing.append(id)
		pins.append(["the node's page lists what the full search does for %s" % word, missing, PackedStringArray()])
	_listed(picker, "destroy")
	pins.append(["destroy highlights the row that frees the node",
		picker._selected_definition.id if picker._selected_definition != null else "", "QueueFreeNode"])
	return SUPPORT.pins(NAME, pins)


static func _add_is_off_with_nothing_listed(picker: ACEPickerDialog) -> bool:
	var pins: Array = []
	picker.open("append_action", false, null)
	for page: String in ["the full list", "a node's page"]:
		if page == "a node's page":
			picker._enter_scene_node("Coin")
		_listed(picker, "hide")
		pins.append(["%s: Add is on with a row found" % page, picker._add_button.disabled, false])
		pins.append(["%s: nothing is listed" % page, _listed(picker, "qqzzxv"), PackedStringArray()])
		pins.append(["%s: and Add is off" % page, [picker._add_button.disabled, picker._selected_definition == null], [true, true]])
		_listed(picker, "hide")
		_listed(picker, "")
		pins.append(["%s: the search cleared, Add follows what is highlighted" % page,
			picker._add_button.disabled, picker._tree.get_selected() == null])
	return SUPPORT.pins(NAME, pins)

# Godot EventSheets - the Inspector follows a live switch of the editor theme (editor-only).
#
# The headings, notes, card lists and looks the plugin adds to the Inspector are given their colours and icons when they
# are built, each from the running theme. After a switch between a dark and a light theme they stayed as they were: white
# words on a light grey, black cards. Building the Inspector again is what selecting the node again does, so that is asked
# for here, once per switch, and nothing in it has to know about themes. What would be lost on the way is put back: which
# cards are open, which are selected, and an open Debug view.
#
# Reached by path, never named, so an editor start does not compile what it reads.
@tool
extends RefCounted

const CARD_LIST: String = "res://addons/eventsheet/editor/inspector/card_list_drawer.gd"
const PLAYER_STRIP: String = "res://addons/eventsheet/editor/inspector/feedback_player_strip.gd"

## How many frames the Inspector gets to build itself again before what was open is given up.
const MOST_FRAMES: int = 30

## The colours that decide every other one of the editor's theme.
const COLOURS: Array[StringName] = [&"base_color", &"accent_color", &"font_color"]

## Those colours as the Inspector was last built in them. Empty until the first look.
static var _worn: Array = []


## Builds `inspector` again when `theme` has other colours than at the last call. The first call only takes note.
static func follow(inspector: Node, theme: Theme) -> void:
	var colours: Array = COLOURS.map(func(item: StringName) -> Color: return theme.get_color(item, &"Editor"))
	var switched: bool = not _worn.is_empty() and _worn != colours
	_worn = colours
	var edited: Object = inspector.call("get_edited_object") if switched else null
	if edited == null:
		return
	var open: Array = opened_in(inspector)
	var seen: Array = parts_of(inspector)
	edited.notify_property_list_changed()
	for frame: int in MOST_FRAMES:
		if open.is_empty() or not is_instance_valid(inspector) or not inspector.is_inside_tree():
			return
		await inspector.get_tree().process_frame
		if is_instance_valid(inspector) and parts_of(inspector) != seen and parts_of(inspector).size() == seen.size():
			open_again(inspector, open)
			return


## The card lists and the strips under them, in the order the Inspector shows them.
static func parts_of(inspector: Node) -> Array:
	return inspector.find_children("*", "Control", true, false).filter(func(part: Node) -> bool:
		return not part.is_queued_for_deletion() and (is_kind(part, CARD_LIST) or is_kind(part, PLAYER_STRIP)))


## Whether `part` is made of the script at `path` or of one that extends it: a Drawing Prefab's shapes are a card list
## with a vocabulary of its own.
static func is_kind(part: Node, path: String) -> bool:
	var script: Script = part.get_script()
	while script != null and script.resource_path != path:
		script = script.get_base_script()
	return script != null


## What a person opened in each of those parts, or an empty list when nothing is open.
static func opened_in(inspector: Node) -> Array:
	var open: Array = []
	var any: bool = false
	for part: Node in parts_of(inspector):
		if is_kind(part, CARD_LIST):
			var unfolded: Dictionary = part.get("_unfolded")
			var selected: Dictionary = part.get("_selected")
			any = any or unfolded.values().has(true) or not selected.is_empty()
			open.append([unfolded.duplicate(), selected.duplicate()])
		else:
			var debug: bool = (part.get("_timeline") as Control).visible
			any = any or debug
			open.append(debug)
	return open if any else []


## Opens the same in the parts built since.
static func open_again(inspector: Node, open: Array) -> void:
	var parts: Array = parts_of(inspector)
	for index: int in mini(parts.size(), open.size()):
		var part: Node = parts[index]
		if open[index] is Array and is_kind(part, CARD_LIST):
			if open[index] != [part.get("_unfolded"), part.get("_selected")]:
				part.set("_unfolded", open[index][0])
				part.set("_selected", open[index][1])
				part.call("_rebuild")
				# A Drawing Prefab's picture shows the selected shapes and quietens the others.
				part.call("_announce_selection")
		elif open[index] is bool and open[index] != (part.get("_timeline") as Control).visible:
			part.call("_on_debug")

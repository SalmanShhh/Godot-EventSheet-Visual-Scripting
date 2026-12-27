# Godot EventSheets - a live switch between a dark and a light editor theme reaches the Inspector.
#
# A heading, a line of explanation and a card list took their colours once, when they were built, so after a switch they
# were white on light grey, or stayed black. Pinned here: other colours build the Inspector again, once a switch and in
# both directions, the same colours do not, and what was open in it is open afterwards. The timeline under a Juice Player's
# list was black in every theme: its words read on its ground and on its bars in a dark and in a light one.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const FOLLOW_PATH := "res://addons/eventsheet/editor/inspector/theme_follow.gd"
const LIST_PATH := "res://addons/eventsheet/editor/inspector/card_list_drawer.gd"
const SHAPES_PATH := "res://addons/eventsheet/editor/inspector/drawing_prefab_steps_property.gd"
const STRIP_PATH := "res://addons/eventsheet/editor/inspector/feedback_player_strip.gd"
const TEST_NAME := "inspector_theme_switch_test"

## The contrast body text needs to be read with ease.
const READABLE: float = 4.5


class Shown:
	extends VBoxContainer

	var edited: Object = null


	func get_edited_object() -> Object:
		return edited


static func run() -> bool:
	var ok: bool = _once_a_switch()
	ok = _what_was_open() and ok
	ok = _the_shapes() and ok
	ok = _the_timeline() and ok
	return ok


static func _once_a_switch() -> bool:
	var follow: GDScript = load(FOLLOW_PATH)
	var worn: Array = follow.get("_worn")
	var dark: Theme = _theme(Color(0.16, 0.16, 0.16), Color(0.9, 0.9, 0.9))
	var light: Theme = _theme(Color(0.9, 0.9, 0.9), Color(0.1, 0.1, 0.1))
	var inspector: Shown = Shown.new()
	inspector.edited = RefCounted.new()
	var built: Array = []
	inspector.edited.property_list_changed.connect(func() -> void: built.append(true))
	follow.set("_worn", [])
	var rows: Array = []
	for step: Array in [["the first look only takes note", dark, 0], ["to light", light, 1], ["the same theme again", light, 1],
			["back to dark", dark, 2], ["to light a second time", light, 3], ["and back", dark, 4]]:
		follow.call("follow", inspector, step[1])
		rows.append([step[0], built.size(), step[2]])
	inspector.edited = null
	follow.call("follow", inspector, light)
	rows.append(["with nothing in the Inspector there is nothing to do", built.size(), 4])
	inspector.free()
	follow.set("_worn", worn)
	return SUPPORT.pins(TEST_NAME, rows)


static func _what_was_open() -> bool:
	var follow: GDScript = load(FOLLOW_PATH)
	var before: Shown = _inspector()
	var after: Shown = _inspector()
	var rows: Array = [["with everything folded there is nothing to put back", follow.call("opened_in", before), []]]
	before.get_child(0).call("set_unfolded", 1, true)
	before.get_child(0).call("select_card", 2)
	before.get_child(1).call("_on_debug")
	follow.call("open_again", after, follow.call("opened_in", before))
	var list: Control = after.get_child(0) as Control
	rows.append(["the open card is open, and no other", [list.call("is_unfolded", 0), list.call("is_unfolded", 1), list.call("is_unfolded", 2)], [false, true, false]])
	rows.append(["and the list was drawn once more for it", list.get("cards_built"), 6])
	rows.append(["the selected card is selected", list.call("selected_cards"), [2]])
	rows.append(["Debug view is open", (after.get_child(1).get("_timeline") as Control).visible, true])
	# A list that is shorter by then, or gone: nothing to open is not an error.
	var bare: Shown = Shown.new()
	follow.call("open_again", bare, follow.call("opened_in", before))
	for inspector: Shown in [before, after, bare]:
		inspector.free()
	return SUPPORT.pins(TEST_NAME, rows)


## The shapes of a Drawing Prefab are the same card list with a vocabulary of its own, written as a class inside a file.
static func _the_shapes() -> bool:
	var follow: GDScript = load(FOLLOW_PATH)
	var before: Shown = _shapes()
	var after: Shown = _shapes()
	var list: Control = after.get_child(0).call("cards") as Control
	var said: Array = []
	list.connect("selection_changed", func(cards: Array) -> void: said.append(cards))
	var held: Control = before.get_child(0).call("cards") as Control
	held.call("set_unfolded", 0, true)
	held.call("select_card", 2)
	follow.call("open_again", after, follow.call("opened_in", before))
	var rows: Array = [
		["the open shape is open, and no other", [list.call("is_unfolded", 0), list.call("is_unfolded", 1), list.call("is_unfolded", 2)], [true, false, false]],
		["the selected shape is selected", list.call("selected_cards"), [2]],
		["and the picture above the list is told, once", said, [[2]]],
	]
	for inspector: Shown in [before, after]:
		inspector.free()
	return SUPPORT.pins(TEST_NAME, rows)


static func _the_timeline() -> bool:
	var kept: EventSheetEditorStyle = EventSheetActiveTheme.active()
	var rows: Array = []
	var grounds: Array = []
	for look: Array in [["dark", Color(0.88, 0.88, 0.88), Color(0.1, 0.1, 0.1), Color(0.337, 0.62, 1.0)], ["light", Color(0.12, 0.12, 0.12), Color(0.96, 0.96, 0.96), Color(0.18, 0.5, 1.0)]]:
		EventSheetActiveTheme.publish(_style(look[1], look[2], look[3]))
		var colours: Dictionary = load(STRIP_PATH).call("timeline_colours")
		grounds.append(colours["ground"])
		for under: String in ["ground", "bar"]:
			rows.append(["%s: the words read on the %s" % [look[0], under], EventSheetLookStyle.contrast_ratio(colours["ink"], colours[under]) >= READABLE, true])
		rows.append(["%s: a bar stands out from the ground" % look[0], EventSheetLookStyle.contrast_ratio(colours["bar"], colours["ground"]) > 1.2, true])
	rows.append(["the ground is the field of each theme", grounds, [Color(0.1, 0.1, 0.1), Color(0.96, 0.96, 0.96)]])
	EventSheetActiveTheme.publish(kept)
	return SUPPORT.pins(TEST_NAME, rows)


static func _theme(base: Color, ink: Color) -> Theme:
	var theme: Theme = Theme.new()
	theme.set_color(&"base_color", &"Editor", base)
	theme.set_color(&"accent_color", &"Editor", Color(0.3, 0.6, 1.0))
	theme.set_color(&"font_color", &"Editor", ink)
	return theme


static func _style(ink: Color, ground: Color, accent: Color) -> EventSheetEditorStyle:
	var style: EventSheetEditorStyle = EventSheetEditorStyle.new()
	var chrome: EventSheetChromeStyle = EventSheetChromeStyle.new()
	chrome.drawer_ink_color = ink
	chrome.drawer_well_color = ground
	chrome.drawer_accent_color = accent
	style.chrome_style = chrome
	return style


## What the Inspector holds of a Juice Player: its card list and the strip under it.
static func _inspector() -> Shown:
	var inspector: Shown = Shown.new()
	var list: Control = load(LIST_PATH).new({"kind_key": "verb", "schema": "feedback_steps", "stripe_key": "category"})
	list.call("set_value", [{"verb": "shake", "amount": 4.0, "seconds": 0.4}, {"verb": "zoom", "amount": 0.2, "seconds": 0.2}, {"verb": "pulse", "effect": "ghosting", "amount": 0.6, "seconds": 3.0}])
	inspector.add_child(list)
	inspector.add_child(load(STRIP_PATH).new())
	return inspector


## What the Inspector holds of a Drawing Prefab: its shapes, as cards.
static func _shapes() -> Shown:
	var inspector: Shown = Shown.new()
	var view: Control = (load(SHAPES_PATH) as GDScript).get_script_constant_map()["ShapeStepsView"].new()
	view.call("set_steps", [{"kind": "circle", "p1": 12.0}, {"kind": "rect", "p1": 20.0, "p2": 8.0}, {"kind": "circle", "p1": 4.0}])
	inspector.add_child(view)
	return inspector

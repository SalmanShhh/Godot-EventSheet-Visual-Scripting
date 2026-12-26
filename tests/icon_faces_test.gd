# Godot EventSheets - the strip under a Juice Player's list and the end of the sheet's toolbar wear icons.
#
# Pinned with a stand-in theme, since a headless run has no editor theme: which icon each button asks for, that no two in
# one strip ask for the same, that a button with its icon shows no word but still says its name (first in the tooltip, and
# to a screen reader), that a theme without the icon leaves the word on the button, and that the toolbar laid out as
# words keeps words. The switch's Events button asks for the plugin's own drawing, which only the editor can ink, so
# here it is the one that shows its word.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const FACES := preload("res://addons/eventsheet/editor/dock/icon_faces.gd")
const STRIP := preload("res://addons/eventsheet/editor/inspector/feedback_player_strip.gd")
const P := "icon_faces_test"

const STRIP_ICONS: Dictionary = {
	"Play": "Play", "Stop": "Stop", "Skip": "TransitionEnd", "Restore": "UndoRedo", "Repeat the preview": "Loop",
	"Debug view": "Debug", "Save as file": "Save", "Load from file": "Load", "Find what plays this": "Search",
}


static func run() -> bool:
	var outer: Theme = EventSheetEditorIcons.stand_in_theme
	EventSheetEditorIcons.stand_in_theme = _theme_with(STRIP_ICONS.values() + ["Script", "Panels2Alt", "Forward", "Back"])
	var ok: bool = _the_strip()
	ok = _the_toolbar() and ok
	EventSheetEditorIcons.stand_in_theme = _theme_with(["Play"])
	ok = _a_theme_without_the_icon() and ok
	EventSheetEditorIcons.stand_in_theme = outer
	return ok


static func _theme_with(names: Array) -> Theme:
	var theme: Theme = Theme.new()
	for icon_name: String in names:
		theme.set_icon(icon_name, "EditorIcons", ImageTexture.create_from_image(Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)))
	return theme


## {the name a button says: [the word it shows, whether it wears an icon]} for the buttons under `from`.
static func _faces_of(from: Node) -> Dictionary:
	var faces: Dictionary = {}
	for node: Node in from.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.has_meta(FACES.ICON):
			faces[button.accessibility_name] = [button.text, button.icon != null]
	return faces


static func _the_strip() -> bool:
	var strip: Control = STRIP.new()
	var asked: Dictionary = {}
	for node: Node in strip.find_children("*", "Button", true, false):
		if node.has_meta(FACES.ICON):
			asked[(node as Button).accessibility_name] = node.get_meta(FACES.ICON)
	var worn: Dictionary = {}
	for said: String in STRIP_ICONS:
		worn[said] = ["", true]
	var distinct: Dictionary = {}
	for icon_name: Variant in asked.values():
		distinct[icon_name] = true
	var debug: Button = strip._debug_button
	var before: bool = debug.button_pressed
	strip._on_debug()
	var rows: Array = [
		["the icon each button asks for", asked, STRIP_ICONS],
		["no two ask for the same", distinct.size(), asked.size()],
		["each wears its icon and shows no word", _faces_of(strip), worn],
		["Debug view shows that it is on", [before, debug.button_pressed], [false, true]],
	]
	strip.free()
	return SUPPORT.pins(P, rows)


static func _the_toolbar() -> bool:
	EventSheetActiveTheme.publish(null)
	var editor: EventSheetEditor = EventSheetEditor.new()
	editor.setup(EventSheetResource.new())
	var chevron: Button = editor._toolbar.find_child("EventSheetToolbarExpander", true, false) as Button
	var switch: Node = editor._toolbar.find_child("EventSheetViewSwitch", true, false)
	var rows: Array = [
		["the switch wears icons, and says its names", _faces_of(switch), {"Events": ["Events", false], "Code": ["", true], "Both": ["", true]}],
		["the chevron points outward", [chevron.get_meta(FACES.ICON), chevron.text, chevron.accessibility_name], ["Forward", "", "Full toolbar"]],
		["and says what it opens", chevron.tooltip_text, "Full toolbar\nShows every button of the toolbar."],
	]
	editor._menu_bar.set_full_toolbar(true)
	rows.append(["then back", chevron.get_meta(FACES.ICON), "Back"])
	editor._menu_bar.set_full_toolbar(false)
	editor._menu_bar.set_text_labels(true)
	rows.append(["the toolbar laid out as words keeps the words", _faces_of(switch), {"Events": ["Events", false], "Code": ["Code", false], "Both": ["Both", false]}])
	editor._menu_bar.set_text_labels(false)
	rows.append(["and has its icons back after", _faces_of(switch)["Both"], ["", true]])
	editor.free()
	return SUPPORT.pins(P, rows)


static func _a_theme_without_the_icon() -> bool:
	var button: Button = Button.new()
	FACES.wear(button, "Skip", "Jumps.", "TransitionEnd")
	var without: Array = [button.text, button.icon != null]
	FACES.wear(button, "Play", "Plays.", "Play")
	var with: Array = [button.text, button.icon != null]
	button.free()
	return SUPPORT.pins(P, [
		["the word stays on the button", without, ["Skip", false]],
		["and goes when there is an icon", with, ["", true]],
	])

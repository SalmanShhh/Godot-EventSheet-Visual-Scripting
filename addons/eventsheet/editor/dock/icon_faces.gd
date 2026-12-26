# Godot EventSheets - a button that wears an icon, the way Godot's own panels draw theirs (editor-only).
#
# The strip under a Juice Player's list and the end of the sheet's toolbar were rows of words. Godot draws such rows as
# flat icon buttons that say their name when the pointer rests on them, so these do too, from this one place: the icon is
# asked of the running editor's theme by name, the name the button had leads its tooltip and is what a screen reader says,
# and a theme that lacks the icon leaves the word on the button. An icon is asked for again whenever the button's theme
# changes, so it follows the editor from dark to light and to another scale.
#
# Reached by path, never named, so the first open of the editor does not compile it.
@tool
extends RefCounted

const PLUGIN_PATH: String = "res://addons/eventforge/plugin.gd"

## The button style of Godot's own icon rows: nothing at rest, a quiet fill under the pointer, a fill and the accent
## colour on a toggle that is on.
const FLAT: StringName = &"FlatButton"

## The one icon that is not in Godot's theme: the drawing of the EventSheet tab.
const EVENT_SHEET: String = "EventSheet"

## What a button remembers about its face, as metadata.
const WORD: StringName = &"face_word"
const ICON: StringName = &"face_icon"

## The faces of the Events, Code and Both switch, by the view each shows: the EventSheet tab's own icon, Godot's script,
## and a panel split into left and right.
const SWITCH_ICONS: Dictionary = {"sheet": EVENT_SHEET, "code": "Script", "both": "Panels2Alt"}

## The EventSheet drawing already made, as [ink, scale, texture].
static var _sheet_icon: Array = []


## Gives `button` the icon called `icon_name`, with `word` as its name and `sentence` as what it does.
## Without the icon it reads `glyph`, or the word when there is none.
static func wear(button: Button, word: String, sentence: String, icon_name: String, glyph: String = "") -> void:
	button.set_meta(WORD, word if glyph.is_empty() else glyph)
	button.set_meta(ICON, icon_name)
	button.tooltip_text = "%s\n%s" % [word, sentence]
	button.accessibility_name = word
	button.focus_mode = Control.FOCUS_ALL
	button.theme_type_variation = FLAT
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	draw_face(button)
	var again: Callable = draw_face.bind(button)
	if not button.theme_changed.is_connected(again):
		button.theme_changed.connect(again)


## Puts the icon on, or the word when the running theme has no such icon (or there is no editor to ask).
static func draw_face(button: Button) -> void:
	var texture: Texture2D = texture_of(str(button.get_meta(ICON, "")))
	if button.icon != texture:
		button.icon = texture
	button.text = "" if texture != null else str(button.get_meta(WORD, ""))


static func texture_of(icon_name: String) -> Texture2D:
	return _event_sheet_icon() if icon_name == EVENT_SHEET else EventSheetEditorIcons.icon(icon_name)


## The EventSheet tab's drawing in the ink and at the scale of the running editor's icons, or null without an editor.
static func _event_sheet_icon() -> Texture2D:
	if not Engine.is_editor_hint() or EditorInterface.get_editor_theme() == null:
		return null
	var plugin: GDScript = load(PLUGIN_PATH)
	var ink: Color = plugin.call("editor_icon_ink", EditorInterface.get_editor_theme())
	var scale: float = EditorInterface.get_editor_scale()
	if _sheet_icon.is_empty() or _sheet_icon[0] != ink or _sheet_icon[1] != scale:
		_sheet_icon = [ink, scale, plugin.call("inked_svg_texture", FileAccess.get_file_as_string(plugin.get("PLUGIN_ICON_PATH")), ink, scale)]
	return _sheet_icon[2]


## Dresses the toolbar's Events, Code and Both switch: icons, or plain words while the strip is laid out as words.
static func wear_switch(switch: Control, words: Dictionary, as_words: bool) -> void:
	var buttons: Dictionary = switch.get("buttons")
	for view: String in buttons:
		var button: Button = buttons[view]
		wear(button, words[view][0], words[view][1], "" if as_words else SWITCH_ICONS[view])
		if as_words:
			button.theme_type_variation = &""
			button.size_flags_vertical = Control.SIZE_FILL


## The toolbar's chevron: it points outward while the strip rests and back while every button shows. With `no_room` the
## buttons were asked for and do not fit, and it says so, because a narrow dock has no room for that in the status line.
static func wear_chevron(button: Button, full: bool, no_room: bool = false) -> void:
	wear(button, EventSheetL10n.translate("Full toolbar"),
		EventSheetL10n.translate("Rests the toolbar: Menu, Save, Undo, Redo, play and Quick add.") if full
		else EventSheetL10n.translate("No room for every button here. They show when the sheet has more height.") if no_room
		else EventSheetL10n.translate("Shows every button of the toolbar."), "Back" if full else "Forward", "«" if full else "»")

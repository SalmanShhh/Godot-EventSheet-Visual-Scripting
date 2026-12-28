# Godot EventSheets - the faces of the Add toolbar: a flat icon button for each way of adding, a rule between the pairs
# (editor-only).
#
# The icons are small drawings of the plugin's own, drawn in the running editor's icon ink, at its scale, with the plus
# in its success green, and drawn again whenever a button's theme changes. Text labels puts the words back beside them.
# Where there is no editor to ask, or a drawing is missing, a button keeps the words it was built with.
#
# Reached by path, never named, so the first open of the editor does not compile it.
@tool
extends RefCounted

const PLUGIN_PATH: String = "res://addons/eventforge/plugin.gd"
const ICON_PATH: String = "res://addons/eventsheet/icons/%s.svg"

## The green of the plus as the drawings spell it, swapped for the theme's own.
const PLUS_INK: String = "#5fff97"

## The buttons a rule stands after, ending each pair.
const RULE_AFTER: PackedStringArray = ["add_sub_event", "add_action", "add_comment"]

## Drawings already made, by icon, ink, green and scale.
static var _made: Dictionary = {}


## Gives every button of `strip` its face. `records` is the toolbar's table, in the order of the buttons.
static func face(strip: Control, records: Array, as_words: bool) -> void:
	var buttons: Array = strip.get_children().filter(func(child: Node) -> bool: return child is Button)
	for index: int in records.size():
		var record: Array = records[index]
		var button: Button = buttons[index]
		var word: String = str(record[1]).trim_prefix("+ ")
		button.set_meta(&"face", [str(record[0]), EventSheetL10n.translate(word), EventSheetL10n.translate(str(record[1])), as_words])
		button.accessibility_name = EventSheetL10n.translate(word)
		button.theme_type_variation = &"FlatButton"
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_draw(button)
		var again: Callable = _draw.bind(button)
		if not button.theme_changed.is_connected(again):
			button.theme_changed.connect(again)
			# Nothing tells the strip that a key was rebound in Editor Settings, so it is read on the way in.
			button.mouse_entered.connect(_read_key.bind(button, str(record[0])))
			if RULE_AFTER.has(str(record[0])):
				var rule := VSeparator.new()
				strip.add_child(rule)
				strip.move_child(rule, button.get_index() + 1)


static func _read_key(button: Button, button_id: String) -> void:
	button.tooltip_text = EventSheetBeginnerToolbar.tooltip_for(button_id)


## The icon alone, the icon and its word under Text labels, or the plus and the word without an icon.
static func _draw(button: Button) -> void:
	var worn: Array = button.get_meta(&"face")
	var texture: Texture2D = _texture(str(worn[0]))
	if button.icon != texture:
		button.icon = texture
	button.text = str(worn[2]) if texture == null else (str(worn[1]) if worn[3] else "")


static func _texture(icon_name: String) -> Texture2D:
	if not Engine.is_editor_hint() or EditorInterface.get_editor_theme() == null:
		return null
	var theme: Theme = EditorInterface.get_editor_theme()
	var plugin: GDScript = load(PLUGIN_PATH)
	var ink: Color = plugin.call("editor_icon_ink", theme)
	var green: Color = theme.get_color("success_color", "Editor")
	var scale: float = EditorInterface.get_editor_scale()
	var key: Array = [icon_name, ink, green, scale]
	if not _made.has(key):
		var drawing: String = FileAccess.get_file_as_string(ICON_PATH % icon_name).replace(PLUS_INK, "#" + green.to_html(false))
		_made[key] = plugin.call("inked_svg_texture", drawing, ink, scale)
	return _made[key]

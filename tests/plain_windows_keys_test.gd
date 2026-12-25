# Godot EventSheets - what the plain windows do in use: the keyboard in Parameters, names that stay
# the user's own, the one-line sentence, a replacement that names no node, and an answer in Welcome
# that is still there after a restart.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const REPLACE_DIALOG := preload("res://addons/eventsheet/editor/dock/replace_object_dialog.gd")
const NAME := "plain_windows_keys_test"


static func run() -> bool:
	var ok: bool = SUPPORT.pins(NAME, _sentences())
	ok = SUPPORT.pins(NAME, _another_language()) and ok
	ok = SUPPORT.pins(NAME, _replacements()) and ok
	ok = SUPPORT.pins(NAME, _welcome_is_saved()) and ok
	return ok


## The sentence at the top: the first one only, with no code marks, and a long one cut at its colon.
static func _sentences() -> Array:
	return [
		["it stops at the first sentence, whatever starts the next",
			ACEParamsDialog.summary_sentence("Grows a circle. `point` is a place."), "Grows a circle."],
		["code marks and slot braces are not words",
			ACEParamsDialog.summary_sentence("Pastes `layer` at ({x}, {y})."), "Pastes layer at (x, y)."],
		["an abbreviation does not end it", ACEParamsDialog.summary_sentence("Takes a value, e.g. a number."),
			"Takes a value, e.g. a number."],
		["a long one stops at its colon",
			ACEParamsDialog.summary_sentence("Puts the colour out of the screen in a circle that grows from a point: grey inside the circle and colour outside, the circle widening."),
			"Puts the colour out of the screen in a circle that grows from a point."],
		["a long tooltip is wrapped", EventSheetPopupUI.wrapped_tooltip("word ".repeat(60)).contains("\n"), true],
		["names are not offered for translation, player words are",
			[EventSheetParamFieldFactory != null, ACEParamsDialog.holds_player_words("var_name"), ACEParamsDialog.holds_player_words("message")],
			[true, false, true]],
	]


## Field names are read in the reader's language, and the user's own names never are.
static func _another_language() -> Array:
	var before: String = EventSheetL10n.get_locale()
	EventSheetL10n.ensure_loaded()
	EventSheetL10n.set_locale("de")
	var host: Control = Control.new()
	var dialog: ACEParamsDialog = ACEParamsDialog.new()
	dialog.init_dialog(host)
	var definition: ACEDefinition = ACEDefinition.new()
	definition.provider_id = "Core"
	definition.id = "PlainWindowNames"
	definition.display_name = "Probe"
	definition.ace_type = ACEDefinition.ACEType.ACTION
	definition.metadata = {"codegen_template": "set_meta(\"a\", {offset})"}
	definition.parameters = [{"id": "offset", "display_name": "Offset", "hint": "expression", "default_value": "1"}]
	dialog._definition = definition
	dialog._build_form(definition, {})
	var label: Label = (dialog._rows["offset"] as Dictionary)["labels"][0]
	var tree_holder: Control = dialog._expression_picker._ensure_expression_window()
	var rows: Array = [
		["the name is translated, then the colon is added", label.text,
			"%s:" % EventSheetL10n.translate("Offset")],
		["and it is not the English one", label.text != "Offset:", true],
		["the Expressions list translates nothing by itself",
			(tree_holder.find_children("*", "Tree", true, false)[0] as Tree).auto_translate_mode,
			Node.AUTO_TRANSLATE_MODE_DISABLED],
	]
	dialog.release()
	host.free()
	EventSheetL10n.set_locale(before)
	return rows


## A node the open scene does not hold keeps Replace off and says so.
static func _replacements() -> Array:
	var scene: Node = Node.new()
	var coin: Node = Node.new()
	coin.name = "Coin"
	scene.add_child(coin)
	coin.owner = scene
	var parts: Dictionary = REPLACE_DIALOG.build(PackedStringArray(["$Coin"]), PackedStringArray(), scene)
	var to_edit: LineEdit = parts["to"]
	to_edit.text = "$Nothing"
	to_edit.text_changed.emit(to_edit.text)
	var note: EventSheetPopupUI.StateNote = parts["problem"]
	var rows: Array = [
		["a missing node is said and Replace stays off",
			[note.text, (parts["dialog"] as ConfirmationDialog).get_ok_button().disabled],
			["No node called Nothing in this scene.", true]],
		["the button offers every node but the one being replaced",
			REPLACE_DIALOG.choices(PackedStringArray(["self"]), scene, "$Coin"), PackedStringArray(["self"])],
	]
	(parts["dialog"] as Node).free()
	scene.free()
	return rows


## Welcome writes the project's settings to disk after its answer is set, so a restart finds it.
static func _welcome_is_saved() -> Array:
	const SETTING := "eventsheets/editor/open_code_panel_by_default"
	var before: Variant = ProjectSettings.get_setting(SETTING) if ProjectSettings.has_setting(SETTING) else null
	var words: String = EventSheetWords.preset()
	var welcome: EventSheetWelcomeWindow = EventSheetWelcomeWindow.new()
	var written: Array = []
	welcome.save_project = func() -> void: written.append(ProjectSettings.get_setting(SETTING, false))
	welcome.apply_choice(EventSheetWelcomeWindow.CAME_FROM_GDSCRIPT)
	ProjectSettings.set_setting(SETTING, before)
	EventSheetWords.apply_preset(words)
	return [["the choice is in the settings when they are saved", written, [true]]]

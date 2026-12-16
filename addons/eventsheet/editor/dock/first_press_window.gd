# Godot EventSheets - the small window the first press of Run now or Enable plugin opens.
#
# A tool that has never been saved has nowhere to run from, so the first press asks for a name in one
# small window, saves the file in the right place (res://tools/ for a chore, a folder of its own under
# res://addons/ for a plugin), and carries straight on. Later presses save and run with no window.
#
# The window holds only the questions: a Name, the file it will be saved as (said, not asked), and for a
# chore one tick, "List it in Godot's Command Palette", which writes the tool's `class_name` so the
# editor lists it from any workspace. A name that is already taken - a file in the folder, or another
# class - is said in words beside the field and the button waits.
#
# All the naming rules are static so the tests ask the same questions the window does. Built with
# EventSheetPopupUI helpers (house rule).
@tool
class_name EventSheetFirstPressWindow
extends RefCounted

## What the window was opened for.
const KIND_RUN: String = "run"
const KIND_PLUGIN: String = "plugin"
## A panel or an add-on sheet: the plugin folder is the same, and so is the question, but the person's
## sheet is panel.gd (a panel) or <name>.gd (an add-on) and the plugin.gd beside it is written for them.
const KIND_PANEL: String = "panel"
const KIND_ADDON: String = "addon"

## Where each kind saves.
const TOOLS_FOLDER: String = "res://tools"
const ADDONS_FOLDER: String = "res://addons"
const PLUGIN_SCRIPT: String = "plugin.gd"
const PANEL_SCRIPT: String = "panel.gd"
const KINDS_PATH: String = "res://addons/eventsheet/editor/dock/class_kinds.gd"

var _dialog: ConfirmationDialog = null
var _name_edit: LineEdit = null
var _path_edit: LineEdit = null
var _tick: CheckBox = null
var _note: EventSheetPopupUI.StateNote = null
var _kind: String = KIND_RUN
var _on_confirm: Callable = Callable()


## The folder-and-file word for a name a person typed: words become snake_case, anything that is not a
## letter or a digit becomes one underscore, and nothing is left at either end.
static func stem_of(typed: String) -> String:
	var words: String = typed.strip_edges().to_snake_case()
	var out: String = ""
	for character: String in words:
		var code: int = character.unicode_at(0)
		var plain: bool = (code >= 48 and code <= 57) or (code >= 97 and code <= 122) or character == "_"
		out += character if plain else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	return out.trim_prefix("_").trim_suffix("_")


## The file a name saves as for a kind of tool.
static func path_for(kind: String, typed: String) -> String:
	var stem: String = stem_of(typed)
	if stem.is_empty():
		return ""
	if kind == KIND_PLUGIN:
		return "%s/%s/%s" % [ADDONS_FOLDER, stem, PLUGIN_SCRIPT]
	if kind == KIND_PANEL:
		return "%s/%s/%s" % [ADDONS_FOLDER, stem, PANEL_SCRIPT]
	if kind == KIND_ADDON:
		return "%s/%s/%s.gd" % [ADDONS_FOLDER, stem, stem]
	return "%s/%s.gd" % [TOOLS_FOLDER, stem]


## True for the kinds that make a plugin folder of their own.
static func makes_folder(kind: String) -> bool:
	return kind == KIND_PLUGIN or kind == KIND_PANEL or kind == KIND_ADDON


## The class_name the tick writes for a typed name.
static func class_for(typed: String) -> String:
	var stem: String = stem_of(typed)
	return stem.to_pascal_case() if not stem.is_empty() else ""


## What is wrong with a name, in words, or "" when it is fine: nothing typed, a file or folder already
## there, or (with the tick on) a class that already has the name.
static func problem_with(kind: String, typed: String, listed: bool) -> String:
	var path: String = path_for(kind, typed)
	if path.is_empty():
		return EventSheetL10n.translate("Give it a name first.")
	if makes_folder(kind) and DirAccess.dir_exists_absolute(path.get_base_dir()):
		return EventSheetL10n.translate("%s is already a folder in this project - pick another name.") % path.get_base_dir()
	if not makes_folder(kind) and FileAccess.file_exists(path):
		return EventSheetL10n.translate("%s is already in this project - pick another name.") % path
	if listed and bool(load(KINDS_PATH).name_is_taken(class_for(typed), path)):
		return EventSheetL10n.translate("Another class is already called %s.") % class_for(typed)
	return ""


func init_window(parent_node: Node) -> void:
	if _dialog != null:
		return
	var ok_text: String = EventSheetL10n.translate("Save and run")
	var parts: Dictionary = EventSheetPopupUI.panel_window("", Vector2i.ZERO, parent_node, ok_text, _on_confirmed, false)
	_dialog = parts["window"]
	var form: VBoxContainer = parts["box"]
	form.custom_minimum_size = Vector2(EventSheetPalette.scaled_f(430.0), 0.0)
	var lead: Label = Label.new()
	lead.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lead.name = "Lead"
	form.add_child(lead)
	var fields: VBoxContainer = EventSheetPopupUI.form_box()
	_name_edit = LineEdit.new()
	_name_edit.text_changed.connect(func(_text: String) -> void: _refresh())
	_dialog.register_text_enter(_name_edit)
	fields.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Name"), _name_edit))
	_path_edit = LineEdit.new()
	_path_edit.editable = false
	fields.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Saved as"), _path_edit))
	_tick = CheckBox.new()
	_tick.text = EventSheetL10n.translate("List it in Godot's Command Palette")
	_tick.toggled.connect(func(_on: bool) -> void: _refresh())
	fields.add_child(_tick)
	_note = EventSheetPopupUI.StateNote.new()
	fields.add_child(_note)
	form.add_child(fields)


## Opens the window for one kind. `suggested` fills the Name, `listed` ticks the Command Palette box
## (a tool that already names its class is listed), and `on_confirm(path, class_name_or_empty)` is called
## with the file chosen once the person presses the main button.
func open(kind: String, suggested: String, listed: bool, on_confirm: Callable) -> void:
	if _dialog == null:
		return
	_kind = kind
	_on_confirm = on_confirm
	var is_plugin: bool = makes_folder(kind)
	_dialog.title = EventSheetL10n.translate("Switch this plugin on") if is_plugin else EventSheetL10n.translate("Run this tool")
	_dialog.ok_button_text = EventSheetL10n.translate("Save and switch on") if is_plugin else EventSheetL10n.translate("Save and run")
	(_dialog.find_child("Lead", true, false) as Label).text = EventSheetL10n.translate(
		"A Godot plugin lives in a folder of its own. This makes the folder for you.") if is_plugin \
		else EventSheetL10n.translate("It needs a name first. You only do this once.")
	_tick.visible = not is_plugin
	_tick.button_pressed = listed and not is_plugin
	_name_edit.text = suggested
	_refresh()
	EventSheetPopupUI.popup_fitted(_dialog, Vector2i(EventSheetPalette.scaled(460), 0))
	_name_edit.grab_focus()
	_name_edit.select_all()


func _refresh() -> void:
	var listed: bool = _tick.visible and _tick.button_pressed
	var problem: String = problem_with(_kind, _name_edit.text, listed)
	_path_edit.text = path_for(_kind, _name_edit.text)
	_note.say("" if problem == EventSheetL10n.translate("Give it a name first.") else problem)
	EventSheetPopupUI.mark_field(_name_edit, not problem.is_empty() and not _name_edit.text.strip_edges().is_empty())
	_dialog.get_ok_button().disabled = not problem.is_empty()


func _on_confirmed() -> void:
	var listed: bool = _tick.visible and _tick.button_pressed
	if not problem_with(_kind, _name_edit.text, listed).is_empty():
		return
	var path: String = path_for(_kind, _name_edit.text)
	var named: String = class_for(_name_edit.text) if listed else ""
	_dialog.hide()
	if _on_confirm.is_valid():
		_on_confirm.call(path, named)


## The Name field's text as typed, for a test that drives the window.
func typed_name() -> String:
	return _name_edit.text if _name_edit != null else ""


## Frees the window.
func free_window() -> void:
	if _dialog != null and is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = null

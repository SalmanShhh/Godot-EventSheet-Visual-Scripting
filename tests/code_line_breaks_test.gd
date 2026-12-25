# Godot EventSheets - a long line of code breaks after a comma or an opening bracket, and the Variable
# window's Code line is the true code.
#
# The break hints add a zero-width space after each comma, bracket, colon and equals sign that has no
# space after it, so a long quoted hint wraps there instead of in the middle of a word, and a preview of
# many columns scrolls inside its card instead of widening the window.
@tool
class_name CodeLineBreaksTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const BREAK_HINTS := preload("res://addons/eventsheet/editor/inspector/break_hints.gd")


static func run() -> bool:
	var line: String = "@export_custom(PROPERTY_HINT_NONE, \"eventsheet:table:item=String,count=int\") var d: Array = []"
	var drawn: String = BREAK_HINTS.after_separators(line)
	var zero: String = String.chr(0x200B)
	var dialog: EventSheetVariableDialog = EventSheetVariableDialog.new()
	var host: Control = Control.new()
	dialog.init_dialog(host)
	dialog.open_for_edit("global", {}, "hp", "int", "100", false, "Add variable")
	var read_line: String = dialog._code_edit.text
	var card: EventSheetInspectorPreviewCard = EventSheetInspectorPreviewCard.new()
	var scrolls: bool = card.find_children("*", "ScrollContainer", true, false).size() > 0
	card.free()
	host.free()
	return SUPPORT.pins("code line breaks", [
		["with the breaks taken out the drawn line is the true line", drawn.replace(zero, ""), line],
		["a break point follows a comma, bracket, colon and equals sign that has no space after it", drawn.count(zero), 7],
		["a comma already followed by a space gets none", BREAK_HINTS.after_separators("a, b"), "a, b"],
		["a line without separators is untouched", BREAK_HINTS.after_separators("var hp: int = 100"), "var hp: int = 100"],
		["the window's Code line is the true line", read_line, "@export var hp: int = 100"],
		["the preview card scrolls sideways inside itself", scrolls, true],
	])

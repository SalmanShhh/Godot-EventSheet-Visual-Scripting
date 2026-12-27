@tool
extends RefCounted

## The words the dock shows after something went wrong are painted, not tinted: a tint is multiplied with the
## editor's own text colour, which is dark in a light theme, and red over nearly black reads as black.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "error_words_ink"
const INK: Script = preload("res://addons/eventsheet/theme/readable_ink.gd")


static func run() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	dock.setup(EventSheetResource.new())
	dock.report_runtime_error("Invalid call. Nonexistent function 'hit' in base 'Nil'.", "res://player.gd", 12)
	dock._set_status("The sheet could not be saved.", true)
	var bar: Color = INK.on_editor_panels(EventSheetActiveTheme.reading().runtime_error_color)
	var line: Color = INK.on_editor_panels(EventSheetActiveTheme.chrome().status_error_color)
	var ok: bool = SUPPORT.pins(NAME, [
		["the sentence of the error bar", _paint(dock._runtime_error_label), [Color.WHITE, bar]],
		["its dot", _paint(dock._runtime_error_strip.get_child(0) as Label), [Color.WHITE, bar]],
		["an error on the status line", _paint(dock._status_label), [Color.WHITE, line]],
	])
	# What a switch of the editor theme does, from a paint of the theme before.
	for label: Label in [dock._runtime_error_label, dock._status_label]:
		label.add_theme_color_override("font_color", Color.BLACK)
	load("res://addons/eventsheet/editor/said_here.gd").paint_error_words(dock)
	ok = SUPPORT.pins(NAME, [
		["the bar is painted again after a theme switch", _paint(dock._runtime_error_label), [Color.WHITE, bar]],
		["and so is the status line", _paint(dock._status_label), [Color.WHITE, line]],
	]) and ok
	dock._set_status("Saved.")
	ok = SUPPORT.pins(NAME, [
		["an ordinary message keeps no error colour", dock._status_label.has_theme_color_override("font_color"), false],
		["on a light panel the error colour keeps its red", _is_red(INK.move(Color(0.955, 0.537, 0.392), [Color(0.9, 0.9, 0.9)])), true],
	]) and ok
	dock.free()
	return ok


static func _paint(label: Label) -> Array:
	return [label.modulate, label.get_theme_color("font_color") if label.has_theme_color_override("font_color") else Color.TRANSPARENT]


static func _is_red(ink: Color) -> bool:
	return ink.r > ink.g * 1.5 and ink.r > ink.b * 1.5

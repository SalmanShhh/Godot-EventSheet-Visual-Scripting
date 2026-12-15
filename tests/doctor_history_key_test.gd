# Godot EventSheets - Ctrl+Z reaches the editor's history from the Check the project window.
#
# The window is a window of its own, so a key pressed in it never reaches the editor's shortcuts. A fix the window offers
# (writing a packed list the safe way, turning a table over) is one step in the editor's history, so the window hands its
# undo and redo keys on. The editor itself cannot be asked here; the editor run pushes Ctrl+Z at the open window.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "doctor_history_key_test"


static func _shortcut(keycode: Key, shift: bool = false) -> Shortcut:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.ctrl_pressed = true
	event.shift_pressed = shift
	var shortcut: Shortcut = Shortcut.new()
	shortcut.events = [event]
	return shortcut


static func _press(keycode: Key, shift: bool = false, ctrl: bool = true) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	event.pressed = true
	return event


static func run() -> bool:
	var undo: Shortcut = _shortcut(KEY_Z)
	var redo: Shortcut = _shortcut(KEY_Z, true)
	var panel: GDScript = load("res://addons/eventsheet/editor/dock/project_doctor_panel.gd")
	return SUPPORT.pins(TEST_NAME, [
		["Ctrl+Z is the editor's undo", panel.call("editor_history_key", _press(KEY_Z), undo, redo), "ui_undo"],
		["Ctrl+Shift+Z is its redo", panel.call("editor_history_key", _press(KEY_Z, true), undo, redo), "ui_redo"],
		["Z alone is neither", panel.call("editor_history_key", _press(KEY_Z, false, false), undo, redo), ""],
		["another key is neither", panel.call("editor_history_key", _press(KEY_F), undo, redo), ""],
		["with no editor shortcuts nothing is asked", panel.call("editor_history_key", _press(KEY_Z), null, null), ""],
	])

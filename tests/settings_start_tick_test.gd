# Godot EventSheets - Settings offers no choice about the Start window, which opens from the menu only.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const TAB := preload("res://addons/eventsheet/editor/dock/general_settings_tab.gd")


static func run() -> bool:
	var page: VBoxContainer = TAB.build(null)
	var rows: Array = [["no tick that does nothing", page.get_node_or_null("StartWindow") == null, true]]
	page.free()
	return SUPPORT.pins("settings_start_tick_test", rows)

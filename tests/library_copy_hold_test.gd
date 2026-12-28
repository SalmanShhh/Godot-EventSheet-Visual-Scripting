@tool
class_name LibraryCopyHoldTest
extends RefCounted

# Godot EventSheets - no pack script is loaded while a behaviour is being copied in.
#
# Building the vocabulary loads every script under eventsheet_addons/. Between a copy and Godot registering
# the new classes, that printed a parse error for each script of the pack, so the dock holds the build until
# the copy is done, whoever asks for it.

const SUPPORT := preload("res://tests/support.gd")
const FLOW := preload("res://addons/eventsheet/editor/dock/behaviour_library_flow.gd")


static func run() -> bool:
	var dock: EventSheetDock = EventSheetEditor.new() as EventSheetDock
	dock.set_undo_redo_manager(EventSheetEditorTest.FakeEditorUndoRedoManager.new())
	dock.setup(EventSheetResource.new())
	var builds_before: int = dock._tab_state.registry_builds()
	var flow: RefCounted = FLOW.new()
	flow.init(dock)
	flow.call("_hold", 1)
	flow.call("_hold", 1)
	dock._refresh_ace_registry()
	flow.call("_hold", -1)
	dock._refresh_ace_registry()
	var ok: bool = SUPPORT.pins("library_copy_hold_test", [
		["nothing is built while any copy is under way", dock._tab_state.registry_builds(), builds_before],
	])
	flow.call("_hold", -1)
	dock._refresh_ace_registry()
	ok = SUPPORT.pins("library_copy_hold_test", [
		["and it is built again once the last copy is done", dock._tab_state.registry_builds(), builds_before + 1],
	]) and ok
	dock.free()
	return ok

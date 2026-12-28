# Godot EventSheets - the scene and settings edits are one step each on the undo history.
#
# A step whose change is on disk already is not counted towards Godot's own unsaved marks. Counted, it made
# Godot quit with its question about resources, whose Save button writes no unsaved sheet. A step that
# changes the open scene is counted, because the scene still has to be saved.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "undo_steps_test"
const STEPS := "res://addons/eventforge/editor/undo_steps.gd"
const PARAMS_DIALOG := preload("res://addons/eventsheet/editor/ace_params_dialog.gd")


## The editor's manager as far as the steps ask it, with its arguments and defaults. It performs nothing.
class StandInManager extends RefCounted:
	var marked: Dictionary = {}
	var calls: PackedStringArray = PackedStringArray()


	func create_action(action_name: String, _merge: int = 0, _context: Object = null, _backward: bool = false,
			mark_unsaved: bool = true) -> void:
		marked[action_name] = mark_unsaved


	func add_do_method(_object: Object, method: StringName, ..._args: Array) -> void:
		calls.append("do " + method)


	func add_undo_method(_object: Object, method: StringName, ..._args: Array) -> void:
		calls.append("undo " + method)


	func add_do_property(_object: Object, _property: StringName, _value: Variant) -> void:
		pass


	func add_undo_property(_object: Object, _property: StringName, _value: Variant) -> void:
		pass


	func add_do_reference(_object: Object) -> void:
		pass


	func commit_action(_execute: bool = true) -> void:
		pass


## The parameters window with that manager in place of the editor's.
class LayerWindow extends PARAMS_DIALOG:
	var manager: StandInManager = null


	func _undo_manager() -> Object:
		return manager


static func run() -> bool:
	var steps: GDScript = load(STEPS)
	var undo: UndoRedo = UndoRedo.new()
	var root: Node = Node.new()
	root.name = "Scene"
	var host: Node = Node.new()
	host.name = "Host"
	root.add_child(host)
	host.owner = root

	# An attached node: Ctrl+Z takes it out, Ctrl+Y puts it back owned by the scene.
	var child: Node = Node.new()
	child.name = "Sine"
	steps.add_child_step(host, child, root, "Attach Sine to Host", undo)
	var added: bool = child.get_parent() == host and child.owner == root
	undo.undo()
	var removed: bool = child.get_parent() == null
	undo.redo()
	var passed: bool = SUPPORT.pins(TEST_NAME, [
		["an attach adds the node owned by the scene", added, true],
		["Ctrl+Z takes the node out", removed, true],
		["Ctrl+Y puts it back, owned again", child.get_parent() == host and child.owner == root, true],
		["the step has the name the history shows", undo.get_current_action_name(), "Attach Sine to Host"],
	])

	# A move under another node, with the place it came from kept.
	var first: Node = Node.new()
	first.name = "First"
	var second: Node = Node.new()
	second.name = "Second"
	root.add_child(first)
	root.add_child(second)
	first.owner = root
	second.owner = root
	var order_before: int = second.get_index()
	steps.reparent_step(second, first, root, "Move Second under First", undo)
	var moved: bool = second.get_parent() == first and second.owner == root
	undo.undo()
	passed = SUPPORT.pins(TEST_NAME, [
		["a move puts the node under the new parent", moved, true],
		["Ctrl+Z puts it back where it was", second.get_parent() == root and second.get_index() == order_before, true],
	]) and passed

	# The Doctor's "Move it under" on the open scene is that same step, and refuses what the file door refuses.
	var doctor: GDScript = load("res://addons/eventforge/behaviour_host_doctor.gd")
	var done: Dictionary = doctor.move_under_open(root, "Second", "First", undo)
	var done_under: bool = second.get_parent() == first
	undo.undo()
	var undone_back: bool = second.get_parent() == root
	var clash_parent: Node = Node.new()
	clash_parent.name = "Third"
	root.add_child(clash_parent)
	clash_parent.owner = root
	var clash_child: Node = Node.new()
	clash_child.name = "Second"
	clash_parent.add_child(clash_child)
	var refused: Dictionary = doctor.move_under_open(root, "Second", "Third", undo)
	passed = SUPPORT.pins(TEST_NAME, [
		["the Doctor's move in the open scene works", [done["ok"], done_under], [true, true]],
		["and says Ctrl+Z takes it back", str(done["message"]).contains("Ctrl+Z"), true],
		["Ctrl+Z undoes the Doctor's move", undone_back, true],
		["a name already taken under the new parent is refused", refused["ok"], false],
	]) and passed

	# A property: a node's script slot or a resource field.
	var mover: Node2D = Node2D.new()
	steps.set_property_step(mover, "position", Vector2(5, 6), "Move", undo)
	var set_to: Vector2 = mover.position
	undo.undo()
	passed = SUPPORT.pins(TEST_NAME, [
		["a property step sets the value", set_to, Vector2(5, 6)],
		["Ctrl+Z sets it back", mover.position, Vector2.ZERO],
	]) and passed

	# A project setting (not saved here: the suite never writes project.godot).
	var key: String = "eventforge_test/undo_steps_probe"
	steps.project_setting_step(key, {"events": []}, "Add control", false, undo)
	var written: bool = ProjectSettings.has_setting(key)
	undo.undo()
	passed = SUPPORT.pins(TEST_NAME, [
		["a setting step writes the setting", written, true],
		["Ctrl+Z clears it", ProjectSettings.has_setting(key), false],
	]) and passed
	passed = _what_godot_counts_as_unsaved(steps, root, host, mover) and passed
	for node: Node in [child, mover, root]:
		node.free()
	return passed


static func _what_godot_counts_as_unsaved(steps: GDScript, root: Node, host: Node, mover: Node) -> bool:
	var manager: StandInManager = StandInManager.new()
	steps.project_setting_step("eventforge_test/undo_steps_probe", 1, "setting", false, manager)
	manager.calls.clear()
	EventSheetNewAddonPanel.set_global_row("ZzStepGlobal", "res://zz_step_global.gd", "", manager)
	var global_calls: PackedStringArray = manager.calls.duplicate()
	manager.calls.clear()
	EventSheetBehaviourLibraryFlow.new()._record_added("behaviour", PackedStringArray(["flash"]), manager)
	var library_calls: PackedStringArray = manager.calls.duplicate()
	var window: LayerWindow = LayerWindow.new()
	window.manager = manager
	window._write_layer_name(31, "2D", "zz_step_layer")
	var added: Node = Node.new()
	steps.add_child_step(host, added, root, "attach", manager)
	steps.reparent_step(mover, host, root, "move", manager)
	steps.set_property_step(host, "name", "Other", "property", manager)
	added.free()
	return SUPPORT.pins(TEST_NAME, [
		["a step already on disk leaves Godot's unsaved marks alone, a change of the scene sets them", manager.marked, {
			"setting": false, "Turn on global ZzStepGlobal": false, "behaviour": false, "Name physics layer": false,
			"attach": true, "move": true, "property": true}],
		["turning a global on writes the project file, and so does taking it back", global_calls,
			PackedStringArray(["do set_setting", "do save", "undo set_setting", "undo save"])],
		["an added behaviour is still one step to take back", library_calls,
			PackedStringArray(["do _restore_folders", "undo _trash_folders"])],
	])

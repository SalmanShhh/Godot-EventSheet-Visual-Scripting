@tool
class_name SceneNodeFaultsTest
extends RefCounted

# Godot EventSheets - a row picked on a node of the scene writes a script the game can run, and reads as
# that node: the gates under the animation triggers, the triggers and rows a node is offered, the arguments
# of a signal its script declares, and the name the trigger wears.

const SUPPORT := preload("res://tests/support.gd")
const NAME := "scene_node_faults_test"
const Rows := preload("res://addons/eventsheet/editor/dock/scene_object_rows.gd")
const NAMES := preload("res://addons/eventsheet/editor/interaction/node_names.gd")
const FIXTURE := "res://tests/fixtures/node_names/player.gd"


static func run() -> bool:
	var registry := EventSheetACERegistry.new()
	registry.refresh_from_sources([])
	var ok: bool = _animation_gates_load(registry)
	ok = _only_the_node_s_own_signals(registry) and ok
	ok = _values_read_the_picked_node(registry) and ok
	ok = _a_declared_signal_takes_its_arguments(registry) and ok
	ok = _the_trigger_wears_the_node_s_name() and ok
	ok = _unsaved_and_saved_scenes() and ok
	return ok


## The row `id` as the add window hands it over for a signal heard on `source`.
static func _heard(registry: EventSheetACERegistry, id: String, source: String) -> ACEDefinition:
	var definition: ACEDefinition = registry.find_definition("Core", id).copy()
	definition.metadata[ACEPickerDialog.SIGNAL_SOURCE_META] = source
	return definition


static func _animation_gates_load(registry: EventSheetACERegistry) -> bool:
	var rows: Array = []
	for case: Array in [["Star", "$Star."], ["../Star", "$\"../Star\"."], ["%Star", "%Star."]]:
		for trigger: String in ["OnAnimationFrame", "OnAnimationReachedMarker"]:
			var sheet := EventSheetResource.new()
			sheet.host_class = "Node2D"
			var dock := EventSheetDock.new()
			dock.setup(sheet)
			dock._ace_apply._apply_ace_definition(_heard(registry, trigger, case[0]), {}, {"mode": "new_event"})
			var output: String = SUPPORT.compile_output(dock._current_sheet, SUPPORT.own_path("faults/gate.gd"))
			var script := GDScript.new()
			script.source_code = output
			var animation: String = "animation" if trigger == "OnAnimationFrame" else "current_animation"
			rows.append(["%s heard on %s asks that node, and the script loads" % [trigger, case[0]],
				[output.contains(case[1] + animation), script.reload()], [true, OK]])
			dock.free()
	return SUPPORT.pins(NAME, rows)


static func _entry(engine_class: String, reference: String, source: String, script_path: String = "") -> Dictionary:
	return {"is_host": false, "class": engine_class, "engine_class": engine_class, "reference": reference,
		"source": source, "script_path": script_path, "name": source.get_file()}


static func _only_the_node_s_own_signals(registry: EventSheetACERegistry) -> bool:
	var script_path: String = SUPPORT.own_path("faults/stepper.gd")
	var file: FileAccess = FileAccess.open(script_path, FileAccess.WRITE)
	file.store_string("extends Area2D\n\nsignal sequence_stepped(track: String, step: int, name: String)\n")
	file.close()
	var offered: Dictionary = {}
	for pair: Array in [["plain", ""], ["scripted", script_path]]:
		var ids: Array = []
		for row: ACEDefinition in Rows.for_entry(_entry("Area2D", "$Coin", "Coin", pair[1]), registry):
			if row.ace_type == ACEDefinition.ACEType.TRIGGER:
				ids.append(row.id)
		offered[pair[0]] = ids
	var tree_states: bool = false
	for row: ACEDefinition in Rows.for_entry(_entry("AnimationTree", "$Tree", "Tree"), registry):
		tree_states = tree_states or row.id == "OnAnimationStateEntered"
	var absent: Array = []
	for id: String in ["OnSequenceStep", "OnSpawnSkipped", "OnWorldLookBlended", "OnPostTick",
			"OnPhysicsPostTick", "OnCloseRequested", "OnFilesDropped"]:
		absent.append(offered["plain"].has(id))
	return SUPPORT.pins(NAME, [
		["a node is offered its own signal", offered["plain"].has("OnBodyEntered"), true],
		["and none the game could not connect on it", absent,
			[false, false, false, false, false, false, false]],
		["a signal its script declares is offered", offered["scripted"].has("OnSequenceStep"), true],
		["an animation tree still hears its states", tree_states, true],
	])


static func _value_of(registry: EventSheetACERegistry, engine_class: String, id: String, param: String) -> String:
	for row: ACEDefinition in Rows.for_entry(_entry(engine_class, "$Mob", "Mob"), registry):
		if row.id != id:
			continue
		for parameter: Variant in row.parameters:
			if str((parameter as Dictionary).get("id", "")) == param:
				return str((parameter as Dictionary).get("default_value", ""))
	return "not offered"


static func _values_read_the_picked_node(registry: EventSheetACERegistry) -> bool:
	var choices: Array = []
	for row: ACEDefinition in Rows.for_entry(_entry("Node3D", "$Mob", "Mob"), registry):
		if row.id != "MoveInDirection3D":
			continue
		for parameter: Variant in row.parameters:
			for option: Variant in (parameter as Dictionary).get("options", []):
				choices.append(str((option as Dictionary).get("key", "")))
	var shipped: Array = []
	for parameter: Variant in registry.find_definition("Core", "MoveInDirection3D").parameters:
		if str((parameter as Dictionary).get("id", "")) == "direction":
			shipped = [str((parameter as Dictionary).get("default_value", ""))]
	return SUPPORT.pins(NAME, [
		["the velocity it faces by is its own", _value_of(registry, "CharacterBody2D", "FaceDirectionOfMovement",
			"velocity"), "$Mob.velocity"],
		["and so is forward", _value_of(registry, "Node3D", "MoveInDirection3D", "direction"), "-$Mob.basis.z"],
		["in every choice", choices, ["-$Mob.basis.z", "$Mob.basis.z", "$Mob.basis.x", "-$Mob.basis.x",
			"$Mob.basis.y", "-$Mob.basis.y"]],
		["a parent is the picked node's", _value_of(registry, "RayCast2D", "RayCast2DAddException", "node"),
			"$Mob.get_parent() as CollisionObject2D"],
		["the shared definition is untouched", shipped, ["-basis.z"]],
	])


static func _a_declared_signal_takes_its_arguments(registry: EventSheetACERegistry) -> bool:
	var param: Dictionary = {}
	for parameter: Variant in registry.find_definition("Core", "OnSignal").parameters:
		if str((parameter as Dictionary).get("id", "")) == "args":
			param = parameter
	var entries: Array[Dictionary] = []
	var rows: Array = []
	for case: Array in [["", true], ["amount", true], ["amount: int", true],
			["who: Node, tags: Array[String], by: Dictionary[String, int]", true], ["amount:", false],
			["1 + 2", false], ["a: int, a: int", false]]:
		var said: Dictionary = EventSheetParamFieldFactory.validate(param, case[0], entries, "")
		rows.append(["the arguments '%s' can be written" % case[0],
			said.get("level", "") != EventSheetParamFieldFactory.LEVEL_ERROR, case[1]])
	var sheet := EventSheetResource.new()
	sheet.host_class = "Node2D"
	var dock := EventSheetDock.new()
	dock.setup(sheet)
	dock._ace_apply._apply_ace_definition(_heard(registry, "OnSignal", "Coin"),
		{"signal_name": "collected", "args": "amount: int"}, {"mode": "new_event"})
	var output: String = SUPPORT.compile_output(dock._current_sheet, SUPPORT.own_path("faults/signal.gd"))
	dock.free()
	rows.append(["the handler takes the argument", output.contains("func _on_coin_collected(_amount: int)"), true])
	return SUPPORT.pins(NAME, rows)


static func _trigger(source: String) -> EventRow:
	var event := EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnBodyEntered"
	event.trigger_source_path = source
	event.trigger = ACECondition.new()
	event.trigger.provider_id = "Core"
	event.trigger.ace_id = "OnBodyEntered"
	return event


static func _fixture() -> EventSheetResource:
	return EventSheetGDScriptImporter.new().import_external(FIXTURE)


static func _the_trigger_wears_the_node_s_name() -> bool:
	var sheet: EventSheetResource = _fixture()
	var added: Array = []
	for source: String in ["../Coin", "%Bar", "..", "../Ghost", "Spare", "RenderingServer", "made"]:
		var event: EventRow = _trigger(source)
		added.append(event)
		sheet.events.append(event)
	var view := EventSheetViewport.new()
	view.set_sheet(sheet)
	var labels: Array = []
	for event: EventRow in added:
		labels.append(_label_of(view, event))
	view.free()
	var census: Array = []
	for entry: Dictionary in EventSheetViewportReadingRows.object_census(_fixture()):
		census.append(str(entry["label"]))
	return SUPPORT.pins(NAME, [
		["a node below, a marked one, the parent, and two the scene does not have; a singleton and a variable are neither", labels,
			["Coin", "Bar", "Level", "$\"../Ghost\"", "$Spare", "RenderingServer", "made"]],
		["the objects are listed under the names the rows wear",
			[census.has("Left/Gun"), census.has("Right/Gun"), census.has("Gun")], [true, true, false]],
		["selecting a node in the Scene dock finds its own entry", EventSheetSceneSelectionLink.object_label_for_node(
			EventSheetViewportReadingRows.object_census(_fixture()), "Gun", "Sprite2D", "Player/Right/Gun"), "Right/Gun"],
		["and only a node the scene lacks is flagged",
			Array(EventSheetObjectsPanel.missing_labels(EventSheetViewportReadingRows.object_census(_fixture()),
				"res://tests/fixtures/node_names/level.tscn")).filter(func(label: String) -> bool:
					return label.contains("Gun") or label.contains("Spare")),
			["$Spare"]],
	])


static func _label_of(view: EventSheetViewport, event: EventRow) -> String:
	var pending: Array = view._root_rows.duplicate()
	while not pending.is_empty():
		var row: EventRowData = pending.pop_back()
		pending.append_array(row.children)
		if row.source_resource != event:
			continue
		view._row_builder._ensure_event_spans(row)
		for span: EventSheetSemanticSpan in row.spans:
			var metadata: Dictionary = span.metadata if span.metadata is Dictionary else {}
			if str(metadata.get("kind", "")) == "trigger" and metadata.has("object_label"):
				return str(metadata["object_label"])
	return "no trigger row"


static func _unsaved_and_saved_scenes() -> bool:
	var sheet: EventSheetResource = _fixture()
	var open: Node = (load("res://tests/fixtures/node_names/level.tscn") as PackedScene).instantiate()
	var added := Node2D.new()
	added.name = "Spare"
	var host: Node = EventSheetNodeReference.script_node(open, sheet)
	host.add_child(added)
	NAMES.open_scene_override = open
	var read: Dictionary = NAMES.read(sheet)
	NAMES.open_scene_override = null
	open.free()
	var older: Dictionary = read.duplicate(true)
	for scene_path: String in older["scenes"]:
		older["scenes"][scene_path] = "before the save"
	return SUPPORT.pins(NAME, [
		["a node the open scene holds unsaved is not called missing", read["missing"].keys(), ["../Door"]],
		["names read before a save are stale", NAMES.stale(sheet, older), true],
		["and names read since are not", NAMES.stale(sheet, read), false],
	])

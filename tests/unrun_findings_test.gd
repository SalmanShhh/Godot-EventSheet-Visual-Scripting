# Godot EventSheets - mistakes read from the file itself: a touch handler nothing calls, a body moved on every
# frame, and a sound a Queue Free cuts off. Each is pinned where it must be said and on the near cases where it must not, and so is the path
# to a node the script asks about before it uses it.
@tool
class_name UnrunFindingsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME: String = "unrun_findings"
const FIXTURES := "res://tests/fixtures/"
const LEVEL := "res://tests/fixtures/mistake_level.gd"
const HANDLER := "extends CharacterBody2D\n\n\nfunc _on_body_entered(_body: Node2D) -> void:\n\tqueue_free()\n"
const PLAYER := "extends CharacterBody2D\n\nvar score: int = 0\n\n\nfunc _ready() -> void:\n\tscore = 1\n\n\nfunc _on_body_entered(_body: Node) -> void:\n\tscore += 1\n"


static func run() -> bool:
	EventSheetSceneConnections.clear_cache()
	EventSheetMistakeFindings.clear_cache()
	var ok: bool = _touch_pins()
	ok = _movement_pins() and ok
	ok = _guard_pins() and ok
	ok = _fix_pins() and ok
	ok = _sound_pins() and ok
	return ok


static func _kinds(source: String, script_path: String = FIXTURES + "unrun_alone.gd") -> Array:
	var sheet: EventSheetResource = SUPPORT.reopen(source, true, script_path)
	var kinds: Array = []
	for finding: Dictionary in EventSheetMistakeFindings.findings(sheet, script_path):
		kinds.append(finding["kind"])
	return kinds


static func _touch_pins() -> bool:
	var dead: Array = [EventSheetMistakeFindings.KIND_DEAD_TOUCH_HANDLER]
	var authored: EventSheetResource = EventSheetResource.new()
	authored.host_class = "CharacterBody2D"
	var event_row: EventRow = EventRow.new()
	event_row.trigger_provider_id = "Core"
	event_row.trigger_id = "OnBodyEntered"
	authored.events = [event_row]
	var authored_kinds: Array = []
	for finding: Dictionary in EventSheetMistakeFindings.findings(authored):
		authored_kinds.append(finding["kind"])
	return SUPPORT.pins(TEST_NAME, [
		["a handler on a CharacterBody2D nothing connects", _kinds(HANDLER), dead],
		["the same beside other functions", _kinds(PLAYER), dead],
		["a trigger placed on the sheet of a CharacterBody2D", authored_kinds, dead],
		["an Area2D has the signal", _kinds(HANDLER.replace("CharacterBody2D", "Area2D")), []],
		["a child's signal connected in _ready", _kinds(HANDLER + "\n\nfunc _ready() -> void:\n\t$Hit.body_entered.connect(_on_body_entered)\n"), []],
		["called by the script itself", _kinds(HANDLER + "\n\nfunc poke() -> void:\n\t_on_body_entered(null)\n"), []],
		["wired in the scene", _kinds(HANDLER, FIXTURES + "unrun_wired.gd"), []],
		["wired by a scene that instances it", _kinds(HANDLER, FIXTURES + "unrun_held.gd"), []],
		["connected by another script", _kinds(HANDLER.replace("body_entered", "area_entered"), FIXTURES + "unrun_named.gd"), []],
		["on a node that has the signal", _kinds(HANDLER, FIXTURES + "unrun_on_area.gd"), []],
	])


static func _movement_pins() -> bool:
	var moved: Array = [EventSheetMistakeFindings.KIND_BODY_IN_PROCESS]
	var frame: String = "extends CharacterBody2D\n\n\nfunc _process(delta: float) -> void:\n\t%s\n"
	return SUPPORT.pins(TEST_NAME, [
		["Move And Slide on every frame", _kinds(frame % "velocity.x = 200.0\n\tmove_and_slide()"), moved],
		["the Move row on every frame", _kinds(frame % "position += velocity * delta"), moved],
		["a step of the position", _kinds(frame % "position.x += 200.0 * delta"), moved],
		["a move toward a point", _kinds(frame % "position = position.move_toward(Vector2.ZERO, 50.0 * delta)"), moved],
		["on the physics tick", _kinds(frame.replace("_process", "_physics_process") % "move_and_slide()"), []],
		["a plain Node2D", _kinds(frame.replace("CharacterBody2D", "Node2D") % "position.x += 200.0 * delta"), []],
		["put somewhere once", _kinds(frame % "position = Vector2.ZERO"), []],
		["a step of one tile", _kinds(frame % "position.x += 32.0"), []],
		["a child that is moved", _kinds(frame % "$Hit.position.x += 10.0 * delta", FIXTURES + "unrun_wired.gd"), []],
		["a velocity worked out and no more", _kinds(frame % "velocity.y += 980.0 * delta"), []],
	])


static func _guard_pins() -> bool:
	var gone: Array = [EventSheetMistakeFindings.KIND_MISSING_NODE]
	var ready: String = "extends Node2D\n\n\nfunc _ready() -> void:\n\t%s\n"
	var child: String = "extends Node2D\n\n\nfunc _ready() -> void:\n\t%s\n"
	return SUPPORT.pins(TEST_NAME, [
		["a node the scene has not got", _kinds(ready % "$Gone.visible = false", LEVEL), gone],
		["asked about with has_node", _kinds(ready % "if has_node(\"Gone\"):\n\t\t$Gone.visible = false", LEVEL), []],
		["asked about with get_node_or_null", _kinds(ready % "if get_node_or_null(\"Gone\") != null:\n\t\t$Gone.visible = false", LEVEL), []],
		["a quoted path the scene has not got", _kinds(ready % "$\"My Gone\".visible = false", LEVEL), gone],
		["a quoted path the scene has", _kinds(ready % "$\"Hud/Health\".visible = false", LEVEL), []],
		["a sibling that is gone", _kinds(child % "$\"../Gone\".queue_free()", FIXTURES + "unrun_sibling.gd"), gone],
		["a signal connected on a sibling that is gone", _kinds(child % "$\"../Gone\".body_entered.connect(_on_coin)" + "\n\nfunc _on_coin(_body: Node2D) -> void:\n\tqueue_free()\n", FIXTURES + "unrun_sibling.gd"), gone],
		["a sibling that is there", _kinds(child % "$\"../Coin\".queue_free()", FIXTURES + "unrun_sibling.gd"), []],
		["a path out of the scene", _kinds(ready % "$\"../Gone\".visible = false", LEVEL), []],
		["a dollar sign inside words", _kinds(ready % "print(\"$\" + str(1) + \"!\")", LEVEL), []],
		["a path built at run time", _kinds(ready % "get_node(\"../Slot%d\" % 2).queue_free()", LEVEL), []],
		["a script no scene runs", _kinds(ready % "$Gone.visible = false", FIXTURES + "unrun_named.gd"), []],
	])


## The one click puts the event on the physics tick, and the file reads back as written.
static func _fix_pins() -> bool:
	var path: String = FIXTURES + "unrun_alone.gd"
	var source: String = "extends CharacterBody2D\n\n\nfunc _process(delta: float) -> void:\n\tmove_and_slide()\n"
	var sheet: EventSheetResource = SUPPORT.reopen(source, true, path)
	sheet.external_source_path = path
	var dock: EventSheetDock = preload("res://tests/mistake_rows_test.gd")._dock_of(sheet)
	var row: EventRowData = preload("res://tests/mistake_rows_test.gd")._stamped(dock, EventSheetMistakeFindings.KIND_BODY_IN_PROCESS)
	dock._update_row_help_strip(row)
	dock.apply_selected_row_fix()
	var written: String = SUPPORT.compile_output(dock._current_sheet, SUPPORT.own_path("unrun_fix.gd"))
	dock.free()
	return SUPPORT.pins(TEST_NAME, [
		["the event moved", written, source.replace("func _process(delta", "func _physics_process(_delta")],
	])


## Play Sound and Queue Free in one event is silent: as placed on the sheet, and as the saved file reads back.
static func _sound_pins() -> bool:
	var cut: Array = ["sound-freed-with-its-node"]
	var wait: Array = ["Wait", {"seconds": "1.0"}]
	var free: Array = ["QueueFree", {}]
	var rows: Array = []
	for sound: String in ["PlaySound", "PlaySoundAt", "PlaySoundWithCaption"]:
		rows.append(["%s then Queue Free" % sound, _sound_kinds([[sound, {}], free]), cut])
	rows.append_array([
		["Queue Free then Play Sound", _sound_kinds([free, ["PlaySound", {}]]), cut],
		["a sound with no Queue Free", _sound_kinds([["PlaySound", {}]]), []],
		["a Queue Free with no sound", _sound_kinds([free]), []],
		["a Wait between them", _sound_kinds([["PlaySound", {}], wait, free]), []],
		["another node freed", _sound_kinds([["PlaySound", {}], ["QueueFreeNode", {"target": "$Coin"}]]), []],
		["the saved file read back", _sound_only(_kinds(_saved_sound(["PlaySound", "QueueFree"]))), cut],
		["read back with a Wait between", _sound_only(_kinds(_saved_sound(["PlaySound", "Wait", "QueueFree"]))), []],
		["read back with no Queue Free", _sound_only(_kinds(_saved_sound(["PlaySound"]))), []],
	])
	return SUPPORT.pins(TEST_NAME, rows)


static func _sound_event(actions: Array) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	var event_row: EventRow = EventRow.new()
	event_row.trigger_provider_id = "Core"
	event_row.trigger_id = "OnReady"
	for entry: Array in actions:
		var action: ACEAction = ACEAction.new()
		action.provider_id = "Core"
		action.ace_id = entry[0]
		var given: Dictionary = entry[1]
		for descriptor: ACEDescriptor in EventForgeBuiltinACEs.get_descriptors():
			if descriptor.ace_id != action.ace_id:
				continue
			action.codegen_template = descriptor.codegen_template.replace("{uid}", "s1")
			for param: ACEParam in descriptor.params:
				action.params[param.id] = given.get(param.id, param.default_value)
		event_row.actions.append(action)
	sheet.events = [event_row]
	return sheet


static func _sound_kinds(actions: Array) -> Array:
	var kinds: Array = []
	for finding: Dictionary in EventSheetMistakeFindings.findings(_sound_event(actions)):
		kinds.append(finding["kind"])
	return _sound_only(kinds)


static func _sound_only(kinds: Array) -> Array:
	return kinds.filter(func(kind: Variant) -> bool: return str(kind).begins_with("sound-"))


static func _saved_sound(ids: Array) -> String:
	var actions: Array = []
	for id: String in ids:
		actions.append([id, {}])
	return str(EventSheetCompiler.echo(_sound_event(actions)).get("output", ""))


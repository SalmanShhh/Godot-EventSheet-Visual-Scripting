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
	ok = _reach_pins() and ok
	ok = _guard_pins() and ok
	ok = _scene_pins() and ok
	ok = _onready_pins() and ok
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
		["a name put together while the game runs", _kinds(HANDLER + "\n\nfunc _ready() -> void:\n\tfor sig: String in [\"body_entered\", \"body_exited\"]:\n\t\t$Hit.connect(sig, Callable(self, \"_on_\" + sig))\n"), []],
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
		["a step beside Move And Slide on the physics tick", _kinds((frame % "if score > 0:\n\t\tposition.y += 300.0 * delta") + "\n\nfunc _physics_process(_delta: float) -> void:\n\tmove_and_slide()\n"), []],
		["a remote player smoothed", _kinds(frame % "if not is_multiplayer_authority():\n\t\tposition = position.lerp(synced, 10.0 * delta)"), []],
		["a remote player smoothed after a return", _kinds(frame % "if is_multiplayer_authority():\n\t\treturn\n\tposition = position.lerp(synced, 10.0 * delta)"), []],
		["a preview in the editor", _kinds(frame % "if Engine.is_editor_hint():\n\t\tposition.x += 10.0 * delta"), []],
		["a preview after the game returned", _kinds(frame % "if not Engine.is_editor_hint():\n\t\treturn\n\tposition.x += 10.0 * delta"), []],
		["a step in the game and not in the editor", _kinds(frame % "if not Engine.is_editor_hint():\n\t\tposition.x += 10.0 * delta"), moved],
		["a velocity worked out and no more", _kinds(frame % "velocity.y += 980.0 * delta"), []],
	])


## What another script can do to a handler, each on a signal of its own: unrun_reaches.gd holds the callers.
static func _reach_pins() -> bool:
	var dead: Array = [EventSheetMistakeFindings.KIND_DEAD_TOUCH_HANDLER]
	var path: String = FIXTURES + "unrun_reached.gd"
	var rows: Array = []
	for entry: Array in [
		["connected through get_parent()", "area_exited", []],
		["connected through a quoted path", "body_exited", []],
		["a Callable on get_parent()", "body_shape_entered", []],
		["called on a group", "body_shape_exited", []],
		["called on the owner", "area_shape_entered", []],
		["another script speaking of its own", "area_shape_exited", dead],
	]:
		rows.append([entry[0], _kinds(HANDLER.replace("body_entered", entry[1]), path), entry[2]])
	# The canvas asks on every edit: the project's files are read for the first ask and not again.
	EventSheetMistakeFindings.clear_cache()
	var rules: GDScript = load("res://addons/eventsheet/editor/interaction/unrun_findings.gd")
	var before: int = rules.files_read
	_kinds(HANDLER)
	var first: int = rules.files_read
	_kinds(HANDLER)
	rows.append(["the first ask reads the project's files", first > before, true])
	rows.append(["files read by the second ask", rules.files_read - first, 0])
	return SUPPORT.pins(TEST_NAME, rows)


## Quoted and plain paths against the scenes as Godot runs them.
static func _scene_pins() -> bool:
	var gone: Array = [EventSheetMistakeFindings.KIND_MISSING_NODE]
	var ready: String = "extends Node2D\n\n\nfunc _ready() -> void:\n\t%s\n"
	var sibling: String = FIXTURES + "unrun_sibling.gd"
	var instanced: String = FIXTURES + "unrun_instanced.gd"
	var twice: String = FIXTURES + "unrun_twice.gd"
	return SUPPORT.pins(TEST_NAME, [
		["a node the script makes and names", _kinds(ready % "var n := Node2D.new()\n\tn.name = \"New Coin\"\n\tadd_child(n)\n\t$\"New Coin\".hide()", LEVEL), []],
		["a sibling the script makes and names", _kinds(ready % "var n := Node2D.new()\n\tn.name = \"NewCoin\"\n\tadd_sibling(n)\n\tget_node(\"../NewCoin\").hide()", sibling), []],
		["the same path with nothing named so", _kinds(ready % "get_node(\"../NewCoin\").hide()", sibling), gone],
		["inside the instanced scene the script is on", _kinds(ready % "$\"Body Mesh\".hide()\n\tget_node(\"./Body Mesh/Anim\").hide()\n\t$Mesh.hide()\n\t%Mark.hide()", instanced), []],
		["beside the instanced scene the script is on", _kinds(ready % "$\"../Gone\".hide()", instanced), gone],
		["a path inside a text over several lines", _kinds(ready % "var t: String = \"\"\"\nget_node(\"../Gone\")\n\"\"\"\n\tprint(t)", sibling), []],
		["a sibling only the second scene has", _kinds(ready % "$\"../Coin\".hide()", twice), []],
		["a sibling neither scene has", _kinds(ready % "$\"../Gone\".hide()", twice), gone],
	])


## A node looked up as the scene starts is judged like one looked up in a row, on the variable's own row.
static func _onready_pins() -> bool:
	var gone: Array = [EventSheetMistakeFindings.KIND_MISSING_NODE]
	var path: String = FIXTURES + "unrun_sibling.gd"
	var held: String = "extends Node2D\n\n@onready var held: Node2D = %s\n"
	var sheet: EventSheetResource = SUPPORT.reopen(held % "$\"../Gone\"", true, path)
	var finding: Dictionary = EventSheetMistakeFindings.findings(sheet, path)[0]
	return SUPPORT.pins(TEST_NAME, [
		["an @onready sibling that is gone", _kinds(held % "$\"../Gone\"", path), gone],
		["an @onready child that is gone", _kinds(held % "$Gone", path), gone],
		["an @onready get_node that finds nothing", _kinds(held % "get_node(\"Gone\")", path), gone],
		["an @onready scene-unique name that is gone", _kinds(held % "%Gone", path), gone],
		["the variable it hangs on", [finding["anchor"], finding["subject"], finding["path"]], [EventSheetMistakeFindings.ANCHOR_VARIABLE, "held", "../Gone"]],
		["an @onready sibling that is there", _kinds(held % "$\"../Coin\"", path), []],
		["an @onready that may find nothing", _kinds(held % "get_node_or_null(\"../Gone\")", path), []],
		["an @onready that asks first", _kinds(held % "$Gone if has_node(\"Gone\") else null", path), []],
		["an @onready with a remainder", _kinds("extends Node2D\n\n@onready var held: int = 7 % get_child_count()\n", path), []],
		["an @onready no scene runs", _kinds(held % "$Gone", FIXTURES + "unrun_named.gd"), []],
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


## The one click moves the whole of `_process` to the physics tick, and where it cannot do that it is not offered.
static func _fix_pins() -> bool:
	var body: String = "extends CharacterBody2D\n\nvar speed: float = 200.0\nvar dead: bool = false\n\n\nfunc _process(%s) -> void:\n\t%s\n"
	var guard: String = body % ["_delta: float", "if dead:\n\t\treturn\n\tvelocity.x = speed\n\tmove_and_slide()"]
	var local: String = body % ["_delta: float", "var dir := Input.get_axis(\"ui_left\", \"ui_right\")\n\tif Input.is_action_just_pressed(\"ui_accept\"):\n\t\tvelocity.y = -300.0\n\tvelocity.x = dir * speed\n\tmove_and_slide()"]
	var named: String = body % ["dt: float", "velocity.y += 900.0 * dt\n\tmove_and_slide()"]
	var template: String = body % ["delta: float", "if not is_on_floor():\n\t\tvelocity += get_gravity() * delta\n\tvar direction := Input.get_axis(\"ui_left\", \"ui_right\")\n\tif direction:\n\t\tvelocity.x = direction * speed\n\telse:\n\t\tvelocity.x = move_toward(velocity.x, 0, speed)\n\n\tmove_and_slide()"]
	var rows: Array = []
	for entry: Array in [["a guard", guard], ["a local", local], ["another name for delta", named], ["a whole body", template]]:
		rows.append(["%s moves with the movement" % entry[0], _after_click(entry[1]), str(entry[1]).replace("func _process(", "func _physics_process(")])
	var plain: String = body % ["_delta: float", "move_and_slide()"]
	rows.append_array([
		["the click on a plain body", _clicks(plain), ["run_on_physics_process"]],
		["no click on a step of the position", _clicks(body % ["delta: float", "position.x += speed * delta"]), [""]],
		["no click beside a step of the position", _clicks(body % ["delta: float", "if dead:\n\t\tposition.x += speed * delta\n\tmove_and_slide()"]), ["", ""]],
		["no click with a physics tick there already", _clicks(plain + "\n\nfunc _physics_process(_delta: float) -> void:\n\tspeed += 1.0\n"), [""]],
		["no click over an await", _clicks(body % ["_delta: float", "await get_tree().process_frame\n\tmove_and_slide()"]), [""]],
		["no click when _process is switched off", _clicks(plain + "\n\nfunc stop() -> void:\n\tset_process(false)\n"), [""]],
	])
	var unloadable: String = body % ["_delta: float", "velocity.x = not_declared\n\tmove_and_slide()"]
	rows.append(["a script that would not load is left as it is", _after_click(unloadable), unloadable])
	return SUPPORT.pins(TEST_NAME, rows)


## The click each finding of a script offers.
static func _clicks(source: String) -> Array:
	var path: String = FIXTURES + "unrun_alone.gd"
	var clicks: Array = []
	for finding: Dictionary in EventSheetMistakeFindings.findings(SUPPORT.reopen(source, true, path), path):
		clicks.append(finding["fix"])
	return clicks


## The file after the click on the strip under the marked row.
static func _after_click(source: String) -> String:
	var path: String = FIXTURES + "unrun_alone.gd"
	var sheet: EventSheetResource = SUPPORT.reopen(source, true, path)
	sheet.external_source_path = path
	var dock: EventSheetDock = preload("res://tests/mistake_rows_test.gd")._dock_of(sheet)
	dock._update_row_help_strip(preload("res://tests/mistake_rows_test.gd")._stamped(dock, EventSheetMistakeFindings.KIND_BODY_IN_PROCESS))
	dock.apply_selected_row_fix()
	var written: String = SUPPORT.compile_output(dock._current_sheet, SUPPORT.own_path("unrun_fix.gd"))
	dock.free()
	return written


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
		["read back with the player asked for, Play Sound", _sound_only(_kinds(_coin("PlaySound"))), cut],
		["read back with the player asked for, Play Sound At", _sound_only(_kinds(_coin("PlaySoundAt"))), cut],
		["read back with the player asked for, Play Sound With Caption", _sound_only(_kinds(_coin("PlaySoundWithCaption"))), cut],
		["read back with a Wait, the player asked for", _sound_only(_kinds(_coin("PlaySound").replace("\tqueue_free()\n", "\tawait get_tree().create_timer(1.0).timeout\n\tqueue_free()\n"))), []],
		["read back with a condition on the Queue Free", _sound_only(_kinds(_coin("PlaySound").replace("\t\tqueue_free()\n", "\t\tif visible:\n\t\t\tqueue_free()\n"))), []],
		["read back as an If and an Else", _sound_only(_kinds(_both_branches())), cut + cut],
		["read back as a function", _sound_only(_kinds(_saved_sound(["PlaySound", "QueueFree"]).replace("func _ready()", "func die()"))), cut],
		["a function with a Wait between", _sound_only(_kinds(_saved_sound(["PlaySound", "Wait", "QueueFree"]).replace("func _ready()", "func die()"))), []],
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


## The sound and the Queue Free as the file has them, one tab in: the body of `_ready`.
static func _sound_body(sound: String) -> String:
	return _saved_sound([sound, "QueueFree"]).get_slice("func _ready() -> void:\n", 1).strip_edges(false, true) + "\n"


## The coin everybody writes first, as its saved file: On Body Entered, the player asked for, a sound, Queue Free.
static func _coin(sound: String) -> String:
	return "extends Area2D\n\n\nfunc _ready() -> void:\n\tbody_entered.connect(_on_body_entered)\n\n\nfunc _on_body_entered(body: Node) -> void:\n\tif body.is_in_group(\"player\"):\n" \
		+ _sound_body(sound).indent("\t")


static func _both_branches() -> String:
	return "extends Node2D\n\nvar hp: int = 1\n\n\nfunc _process(_delta: float) -> void:\n\tif hp <= 0:\n%s\telse:\n%s" % [
		_sound_body("PlaySound").indent("\t"), _sound_body("PlaySound").indent("\t")]

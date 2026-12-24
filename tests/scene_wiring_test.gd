# EventForge - a connection made in the scene is made once, and a trigger given another signal is connected.
#
# Each case opens a script whose scene wires a signal, changes the sheet, writes it out and then runs what
# was written the way the scene would: the scene is instanced, the written script is put on its root,
# `_ready` runs and the signal is raised. What is counted is how often the handler runs.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "scene_wiring_test"
const FOLDER := "res://tests/fixtures/scene_wiring/"
const WIRING := preload("res://addons/eventforge/compiler/scene_wiring.gd")


static func run() -> bool:
	var rows: Array = []
	for label: String in ["wired_on_root", "wired_mid_file", "stub"]:
		var above: EventSheetResource = _open(label)
		_add_like(above, _lifted(above), 0)
		var written: String = str(EventSheetCompiler.echo(above).get("output", ""))
		rows.append(["%s: a row added above the read one writes no connection" % label,
			written.contains(".connect("), false])
		rows.append(["%s: and no second function" % label, written.count("func _on_coin"), 1])
		rows.append(["%s: the handler runs once, both rows in it" % label, _runs(label, written, "body_entered"),
			[101 if label != "stub" else 100, 1]])
	for label: String in ["wired_on_root", "wired_mid_file"]:
		var changed: EventSheetResource = _open(label)
		var moved: EventRow = _lifted(changed)
		moved.trigger_id = "OnBodyExited"
		WIRING.forget(moved)
		var written: String = str(EventSheetCompiler.echo(changed).get("output", ""))
		rows.append(["%s: a handler given another signal is connected to it" % label,
			written.contains("body_exited.connect(_on_coin_body_exited)"), true])
		rows.append(["%s: and runs when that one is raised" % label, _runs(label, written, "body_exited"), [1, 1]])
	# A row picked on a sheet whose scene already makes the connection, with no function in the file yet.
	var bare: EventSheetResource = _open("bare")
	bare.events.append(_picked())
	var bare_written: String = str(EventSheetCompiler.echo(bare).get("output", ""))
	rows.append(["a picked trigger the scene already wires writes no connection", bare_written.contains(".connect("), false])
	rows.append(["and its handler runs once, on one connection", _runs("bare", bare_written, "body_entered"), [100, 1]])
	# The same script in a second scene that does not wire it: there the script has to.
	var twice: EventSheetResource = _open("twice")
	twice.events.append(_picked())
	rows.append(["a connection only one of two scenes makes is written",
		str(EventSheetCompiler.echo(twice).get("output", "")).contains("body_entered.connect(_on_coin_body_entered)"), true])
	# A script below the scene's first node, read from the scene's connections.
	var child: EventSheetResource = _open("child_player")
	var read: Dictionary = {}
	for entry: Variant in child.events:
		if entry is EventRow:
			read[(entry as EventRow).trigger_source_path] = (entry as EventRow).trigger_id
	rows.append(["a node beside, below, unique, above, itself and placed from its own scene", read, {
		"../Coin": "OnBodyEntered", "Area": "OnAreaEntered", "%Bell": "signal:pressed", "..": "signal:ready",
		"": "OnTreeExited", "../Pot": "OnBodyEntered"}])
	rows.append(["the placed node's class comes from its own scene", _meta_of(child, "../Pot", "__scene_source_class"), "Area2D"])
	var left_alone: Array = []
	for function: Variant in child.functions:
		left_alone.append((function as EventFunction).function_name)
	rows.append(["two nodes on one handler, two handlers on one signal, a published verb and an untyped head stay functions",
		["_on_either_pressed", "_on_first_timeout", "_on_second_timeout", "ring"].all(
			func(name: String) -> bool: return left_alone.has(name)), true])
	rows.append(["and the file comes back byte for byte, with no connection written",
		str(EventSheetCompiler.echo(child).get("output", "")), FileAccess.get_file_as_string(FOLDER + "child_player.gd")])
	rows.append(["two nodes wired alike read as the trigger", _lifted(_open("shared_same")) != null, true])
	rows.append(["two nodes wired differently stay a function", _lifted(_open("shared_differs")) != null, false])
	# The spellings the compiler now writes are read back.
	var dollar: EventSheetResource = _open("dollar_connect")
	var sources: Array = []
	for entry: Variant in dollar.events:
		if entry is EventRow:
			sources.append((entry as EventRow).trigger_source_path)
	rows.append(["a quoted path and a unique name in a connect line read as triggers", sources, ["../Coin", "%Bell", "%My Bell"]])
	rows.append(["and are written back as they were", str(EventSheetCompiler.echo(dollar).get("output", "")),
		FileAccess.get_file_as_string(FOLDER + "dollar_connect.gd")])
	var placed: EventRow = _picked()
	placed.connect_short = true
	for case: Array in [["../Coin", "$\"../Coin\""], ["Coin", "$Coin"], ["%Coin", "%Coin"], ["%My Coin", "%\"My Coin\""]]:
		placed.trigger_source_path = case[0]
		var sheet: EventSheetResource = EventSheetResource.new()
		sheet.host_class = "Node2D"
		sheet.events.append(placed)
		rows.append(["a placed trigger on %s connects as typed" % case[0],
			str(EventSheetCompiler.echo(sheet).get("output", "")).contains("\t%s.body_entered.connect(" % case[1]), true])
	return SUPPORT.pins(TEST_NAME, rows)


static func _meta_of(sheet: EventSheetResource, source: String, meta: String) -> String:
	for entry: Variant in sheet.events:
		if entry is EventRow and (entry as EventRow).trigger_source_path == source:
			return str((entry as EventRow).get_meta(meta, ""))
	return "no such row"


static func _open(label: String) -> EventSheetResource:
	return EventSheetGDScriptImporter.new().import_external(FOLDER + label + ".gd")


static func _lifted(sheet: EventSheetResource) -> EventRow:
	for entry: Variant in sheet.events:
		if entry is EventRow:
			return entry
	return null


## A row as the picker leaves it: Coin's On Body Entered, adding 100 to the counter.
static func _picked() -> EventRow:
	var event_row: EventRow = EventRow.new()
	event_row.trigger_provider_id = "Core"
	event_row.trigger_id = "OnBodyEntered"
	event_row.trigger_source_path = "Coin"
	event_row.trigger_args = "body: Node"
	event_row.readable_handler_name = true
	var action: RawCodeRow = RawCodeRow.new()
	action.code = "hits += 100"
	event_row.actions.append(action)
	return event_row


static func _add_like(sheet: EventSheetResource, lifted: EventRow, offset: int) -> void:
	sheet.events.insert(sheet.events.find(lifted) + offset, _picked())


## [how often the handler's counted work ran, how many connections the signal has] after the written
## script has run `_ready` in its scene and the signal was raised once.
static func _runs(label: String, written: String, signal_name: String) -> Array:
	var script: GDScript = GDScript.new()
	script.source_code = written
	if script.reload() != OK:
		return ["does not parse", 0]
	var root: Node = (load(FOLDER + label + ".tscn") as PackedScene).instantiate()
	var coin: Area2D = root.get_node("Coin")
	# The scene's own connections are made by the instance; putting the written script on keeps them.
	root.set_script(script)
	if root.has_method("_ready"):
		root.call("_ready")
	coin.emit_signal(signal_name, coin)
	var counted: Array = [root.get("hits"), coin.get_signal_connection_list(signal_name).size()]
	root.free()
	return counted

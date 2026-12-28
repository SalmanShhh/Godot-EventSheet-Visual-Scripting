# EventForge - one signal is connected once, however its events were made
#
# An event read back from a saved file keeps no pack name and spells a global by its bare name. A newly
# picked one names the pack and marks the global as an autoload. Both are the same handler, so `_ready`
# connects the signal once and the two events share the function.
@tool
class_name ReopenedTriggerConnectTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const NAME := "reopened_trigger_connect_test"
const PACK := "res://eventsheet_addons/boosts/boosts_addon.gd"
const GLOBAL := "Boost"
const CONNECT := "Boost.on_boost_expired.connect("
const HEAD := "func _on_boost_on_boost_expired("


static func run() -> bool:
	var scene_path: String = SUPPORT.own_path("reopened_trigger_boost.tscn")
	var scene: FileAccess = FileAccess.open(scene_path, FileAccess.WRITE)
	scene.store_string("[gd_scene load_steps=2 format=3]\n\n[ext_resource type=\"Script\" path=\"%s\" id=\"1\"]\n\n[node name=\"Boost\" type=\"Node\"]\nscript = ExtResource(\"1\")\n" % PACK)
	scene.close()
	ProjectSettings.set_setting("autoload/" + GLOBAL, "*" + scene_path)
	var dock: EventSheetEditor = EventSheetEditor.new()
	dock.setup(EventSheetResource.new())
	dock._on_project_settings_changed()
	var passed: bool = _added_after_reopening(dock)
	passed = _added_from_the_signal_list(dock) and passed
	passed = _other_spellings() and passed
	passed = _beside_a_flagged_line() and passed
	dock.free()
	ProjectSettings.set_setting("autoload/" + GLOBAL, null)
	return passed


static func _added_after_reopening(dock: EventSheetEditor) -> bool:
	var first: String = _compile(_sheet([_picked(dock, "first")]))
	var rows: Array = [["a new sheet connects once", first.count(CONNECT), 1]]
	for place: String in ["below", "above"]:
		var reopened: EventSheetResource = _reopen(first)
		rows.append(["%s: reopened and saved untouched" % place, _compile(reopened), first])
		reopened.events.insert(0 if place == "above" else reopened.events.size(), _picked(dock, "second"))
		var saved: String = _compile(reopened)
		rows.append_array(_one_handler(place, saved))
		var again: EventSheetResource = _reopen(saved)
		rows.append(["%s: opens and saves unchanged" % place, _compile(again), saved])
		again.events.append(_picked(dock, "third"))
		rows.append(["%s: a third, one connect" % place, _compile(again).count(CONNECT), 1])
	return SUPPORT.pins(NAME, rows)


## The list of the project's own signals makes an On Signal row, which names the global the other way too.
static func _added_from_the_signal_list(dock: EventSheetEditor) -> bool:
	var reopened: EventSheetResource = _reopen(_compile(_sheet([_picked(dock, "first")])))
	var listed: EventRow = _event("Core", "OnSignal", "autoload:Boost", "second")
	listed.trigger_params = {"signal_name": "on_boost_expired", "args": ""}
	listed.readable_handler_name = true
	reopened.events.append(listed)
	return SUPPORT.pins(NAME, _one_handler("signal list", _compile(reopened)))


## A built-in trigger and the signal of its name, a node spelled with `$`, and `self.` are one signal each.
## A child node named like the global is not the global, and both stay connected.
static func _other_spellings() -> bool:
	var rows: Array = []
	for case: Array in [
			["a signal named like a built-in trigger", "Boost.timeout.connect(", "Core", "OnTimeout", "", "signal:timeout", "autoload:Boost"],
			["a node's pressed", "$Go.pressed.connect(", "Core", "OnButtonPressed", "Go", "signal:pressed", "Go"],
			["a node's own signal", "$Door.opened.connect(", "", "signal:opened", "Door", "signal:opened", "Door"]]:
		var first: EventRow = _event(case[2], case[3], case[4], "first")
		if case[6] == "autoload:Boost":
			first.trigger_source_path = "autoload:Boost"
		var reopened: EventSheetResource = _reopen(_compile(_sheet([first])))
		reopened.events.append(_event("Picked", case[5], case[6], "second"))
		var saved: String = _compile(reopened)
		rows.append(["%s: connected once" % case[0], saved.count(".connect("), 1])
		rows.append(["%s: both events run" % case[0], saved.contains("print(\"first\")") and saved.contains("print(\"second\")"), true])
	var node_first: String = _compile(_sheet([_event("", "signal:opened", "Boost", "first")]))
	var both: EventSheetResource = _reopen(node_first)
	both.events.append(_event("BoostAddon", "signal:opened", "autoload:Boost", "second"))
	var saved_both: String = _compile(both)
	rows.append(["a child node named like the global keeps its connect", saved_both.count("$Boost.opened.connect("), 1])
	rows.append(["and the global gets its own", saved_both.count("\tBoost.opened.connect("), 1])
	return SUPPORT.pins(NAME, rows)


## A hand-written line that asks for once, a bound value or a later call keeps its handler to itself, even
## where that handler has the name a new one would get. A plain hand-written line is joined.
static func _beside_a_flagged_line() -> bool:
	var rows: Array = []
	for case: Array in [["_mine", "", 1], ["_mine, CONNECT_ONE_SHOT", "", 2],
			["_mine.bind(3)", "n: int", 2], ["_mine, CONNECT_DEFERRED", "", 2],
			["_on_boost_on_boost_expired, CONNECT_ONE_SHOT", "", 2], ["_on_boost_on_boost_expired.bind(3)", "n: int", 2]]:
		var handler: String = str(case[0]).get_slice(",", 0).get_slice(".", 0)
		var text: String = "extends Node2D\n\n\nfunc _ready() -> void:\n\tBoost.on_boost_expired.connect(%s)\n\n\nfunc %s(%s) -> void:\n\tprint(\"first\")\n" % [case[0], handler, case[1]]
		var sheet: EventSheetResource = _reopen(text)
		rows.append(["%s: opens and saves unchanged" % case[0], _compile(sheet), text])
		sheet.events.append(_event("BoostAddon", "signal:on_boost_expired", "autoload:Boost", "second"))
		var saved: String = _compile(sheet)
		rows.append(["%s: connect lines" % case[0], saved.count(CONNECT), case[2]])
		rows.append(["%s: the written line stays" % case[0], saved.count("%s%s)\n" % [CONNECT, case[0]]), 1])
		rows.append(["%s: one function each" % case[0], saved.count("\nfunc "), 1 + int(case[2])])
		rows.append(["%s: no two functions of one name" % case[0], saved.count("func %s(" % handler), 1])
		rows.append(["%s: the result opens and saves unchanged" % case[0], _compile(_reopen(saved)), saved])
	# The same for a node's own signal, whose picked event names no pack.
	for flags: String in ["", ", CONNECT_ONE_SHOT"]:
		var text: String = "extends Node2D\n\n\nfunc _ready() -> void:\n\t$Door.opened.connect(_on_door_opened%s)\n\n\nfunc _on_door_opened() -> void:\n\tprint(\"first\")\n" % flags
		var sheet: EventSheetResource = _reopen(text)
		sheet.events.append(_event("", "signal:opened", "Door", "second"))
		rows.append(["a node's signal%s: functions" % flags, _compile(sheet).count("\nfunc "), 2 if flags.is_empty() else 3])
	# Several written handlers on one signal, plain and flagged, are left as they are.
	var several: String = "extends Node2D\n\n\nfunc _ready() -> void:\n\t$Door.opened.connect(_a)\n\t$Door.opened.connect(_b, CONNECT_ONE_SHOT)\n\t$Door.opened.connect(_c.bind(1))\n\n\nfunc _a() -> void:\n\tprint(\"a\")\n\n\nfunc _b() -> void:\n\tprint(\"b\")\n\n\nfunc _c(n: int) -> void:\n\tprint(n)\n"
	rows.append(["several handlers open and save unchanged", _compile(_reopen(several)), several])
	return SUPPORT.pins(NAME, rows)


static func _one_handler(label: String, saved: String) -> Array:
	return [["%s: connected once" % label, saved.count(CONNECT), 1],
		["%s: one handler" % label, saved.count(HEAD), 1],
		["%s: both events run" % label, saved.contains("print(\"first\")") and saved.contains("print(\"second\")"), true]]


static func _picked(dock: EventSheetEditor, says: String) -> EventRow:
	var event: EventRow = _event("", "", "", says)
	dock._ace_apply._bake_trigger_signature(event, dock._find_definition("BoostAddon", "signal:on_boost_expired"))
	return event


static func _event(provider: String, trigger: String, source: String, says: String) -> EventRow:
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = provider
	event.trigger_id = trigger
	event.trigger_source_path = source
	event.connect_short = true
	event.readable_handler_name = true
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = "Print"
	action.codegen_template = "print({value})"
	action.params = {"value": "\"%s\"" % says}
	event.actions.append(action)
	return event


static func _sheet(events: Array) -> EventSheetResource:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Node2D"
	for event: EventRow in events:
		sheet.events.append(event)
	return sheet


static func _compile(sheet: EventSheetResource) -> String:
	return str(EventSheetCompiler.compile(sheet, SUPPORT.own_path("reopened_trigger.gd")).get("output", ""))


static func _reopen(text: String) -> EventSheetResource:
	var path: String = SUPPORT.own_path("reopened_trigger.gd")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	var sheet: EventSheetResource = (load("res://addons/eventforge/importer/gdscript_importer.gd") as GDScript).new().import_external_source(text)
	sheet.external_source_path = path
	return sheet

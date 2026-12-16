# EventForge - the runs an editor panel is built from, read back as the rows that write them.
#
# Make Panel is three statements (make the dock, name its tab, say where it opens), Remove Panel is
# two (take the dock out, free it), and each control row is a local, the words on it and the line that
# hangs it in a box. (A plain column or row is Add New Node, which already reads its own run.) Each is a run of statements that only mean something together, so a plugin that
# was written by hand, or saved from these rows, opens as the sentence it says instead of as three or
# four unrelated lines.
#
# THE SHAPE IS THE ROW'S OWN TEMPLATE. The descriptors in editor_object_aces.gd write these runs; the
# entries below spell them as patterns, and the lift-table harness generates a fixture from each
# `shape`, emits it through the compiler and holds the byte round trip. A run with anything added
# between its statements is somebody else's program and opens as the statements it is.
@tool
class_name EventForgeEditorPanelLift
extends RefCounted

const NAME: String = "[A-Za-z_][A-Za-z0-9_]*"

static var _entries: Array[Dictionary] = []


static func match_run(lines: PackedStringArray, index: int, depth: int) -> Dictionary:
	return EventForgeLiftTable.match_run(lift_entries(), lines, index, depth)


static func lift_entries() -> Array[Dictionary]:
	if _entries.is_empty():
		_entries = [_make_panel_entry(), _remove_panel_entry(),
			_worded_entry("add_label_control", "AddLabelControl", "Label", "text", "\"Level\""),
			_worded_entry("add_button_control", "AddButtonControl", "Button", "text", "\"Build\""),
			_worded_entry("add_text_box_control", "AddTextBoxControl", "LineEdit", "placeholder_text", "\"Level name\""),
			_worded_entry("add_tick_control", "AddTickControl", "CheckBox", "text", "\"Mirrored\""),
			_slider_entry()]
	return _entries


static func _make_panel_entry() -> Dictionary:
	return {
		"id": "make_editor_panel",
		"ace_id": "MakeEditorPanel",
		"mark": "EditorDock.new()",
		"statements": [
			{"pattern": "^(?<dock>%s)[ \\t]*=[ \\t]*EditorDock\\.new\\(\\)$" % NAME},
			{"pattern": "^(?<dock>%s)\\.title[ \\t]*=[ \\t]*(?<title>.+)$" % NAME},
			{"pattern": "^(?<dock>%s)\\.default_slot[ \\t]*=[ \\t]*(?<slot>.+)$" % NAME}
		],
		"params": ["dock", "title", "slot"],
		"shape": "{dock} = EditorDock.new()\n{dock}.title = {title}\n{dock}.default_slot = {slot}",
		"slots": {"dock": "_panel", "title": "\"My Panel\"", "slot": "EditorDock.DOCK_SLOT_LEFT_BL"}
	}


static func _remove_panel_entry() -> Dictionary:
	return {
		"id": "remove_editor_panel",
		"ace_id": "RemoveEditorPanel",
		"mark": "remove_dock(",
		"statements": [
			{"pattern": "^remove_dock\\((?<dock>%s)\\)$" % NAME},
			{"pattern": "^(?<dock>%s)\\.queue_free\\(\\)$" % NAME}
		],
		"params": ["dock"],
		"shape": "remove_dock({dock})\n{dock}.queue_free()",
		"slots": {"dock": "_panel"}
	}


## A control with words on it: the local, the one property that holds the words, the hang.
static func _worded_entry(entry_id: String, ace_id: String, control_class: String, property: String, sample_text: String) -> Dictionary:
	return {
		"id": entry_id,
		"ace_id": ace_id,
		"mark": "%s.new()" % control_class,
		"statements": [
			{"pattern": "^var[ \\t]+(?<name>%s)%s%s\\.new\\(\\)$" % [NAME, EventForgeLiftGrammar.DECLARATION_HEAD, control_class]},
			{"pattern": "^(?<name>%s)\\.%s[ \\t]*=[ \\t]*(?<text>.+)$" % [NAME, property]},
			{"pattern": "^(?<parent>.+)\\.add_child\\((?<name>%s)\\)$" % NAME}
		],
		"params": ["name", "parent", "text"],
		"shape": "var {name} := %s.new()\n{name}.%s = {text}\n{parent}.add_child({name})" % [control_class, property],
		"slots": {"name": "control", "parent": "self", "text": sample_text}
	}


static func _slider_entry() -> Dictionary:
	return {
		"id": "add_slider_control",
		"ace_id": "AddSliderControl",
		"mark": "HSlider.new()",
		"statements": [
			{"pattern": "^var[ \\t]+(?<name>%s)%sHSlider\\.new\\(\\)$" % [NAME, EventForgeLiftGrammar.DECLARATION_HEAD]},
			{"pattern": "^(?<name>%s)\\.min_value[ \\t]*=[ \\t]*(?<low>.+)$" % NAME},
			{"pattern": "^(?<name>%s)\\.max_value[ \\t]*=[ \\t]*(?<high>.+)$" % NAME},
			{"pattern": "^(?<parent>.+)\\.add_child\\((?<name>%s)\\)$" % NAME}
		],
		"params": ["name", "parent", "low", "high"],
		"shape": "var {name} := HSlider.new()\n{name}.min_value = {low}\n{name}.max_value = {high}\n{parent}.add_child({name})",
		"slots": {"name": "slider", "parent": "self", "low": "1", "high": "64"}
	}

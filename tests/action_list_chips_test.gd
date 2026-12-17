# EventSheets - a list of controls is shown as chips, written as the list it always was.
#
# On Pressed In Order takes its controls as an array literal. The dialog now shows each one as a chip with a
# door to add another from the Input Map, and writes the same literal back into the box, so nothing the
# row stores or emits changes.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "action_list_chips_test"


static func run() -> bool:
	var descriptor: ACEDescriptor = ACERegistry.find_descriptor("Core", "OnPressedInOrder")
	var marked: String = ""
	var template: String = ""
	if descriptor != null:
		template = descriptor.codegen_template
		for parameter: ACEParam in descriptor.params:
			if parameter.list_of != "":
				marked += "%s=%s;" % [parameter.id, parameter.list_of]
	return SUPPORT.pins(P, [
		["a plain list reads as its names", ACEParamsDialog.action_list_items("[\"ui_down\", \"ui_right\"]"), PackedStringArray(["ui_down", "ui_right"])],
		["a typed name reads as the name", ACEParamsDialog.action_list_items("[&\"jump\"]"), PackedStringArray(["jump"])],
		["an empty list reads as no names", ACEParamsDialog.action_list_items("[]"), PackedStringArray()],
		["a variable is left to the box", ACEParamsDialog.action_list_items("combo_controls") == null, true],
		["a list with a computed item is left to the box", ACEParamsDialog.action_list_items("[\"a\", pick()]") == null, true],
		["the names are written back as the row's own default spells them", ACEParamsDialog.action_list_text(PackedStringArray(["ui_down", "ui_accept"])), "[\"ui_down\", \"ui_accept\"]"],
		["only the controls of On Pressed In Order are a list of names", marked, "controls=input_action;"],
		["the row's template is the one it always was", template, "__order_{uid}({controls}, {seconds})"],
	])

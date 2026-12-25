@tool
extends RefCounted

# Godot EventSheets - what a trigger hands over is not asked for, and a touch heard on another node asks
# whether the thing that arrived is this one.
#
# Loaded by path at the click that needs it, so the first open of the editor compiles none of it.

## The defaults of a parameter nobody can fill: an argument of the signal starts empty.
const NO_DEFAULT: PackedStringArray = ["", "<null>", "false", "0"]

## Touch triggers of a node, and the handler's argument each hands over.
const TOUCHES: Dictionary = {
	"OnBodyEntered": "body",
	"OnBodyExited": "body",
	"OnAreaEntered": "area",
	"OnAreaExited": "area",
}


## True for a parameter the engine fills when the trigger fires: a trigger's, of no kind of field, with
## nothing to start from.
static func is_handed_over(definition: ACEDefinition, parameter: Dictionary) -> bool:
	return definition != null and definition.ace_type == ACEDefinition.ACEType.TRIGGER \
		and str(parameter.get("hint", "")).is_empty() \
		and NO_DEFAULT.has(str(parameter.get("default_value", "")))


## True when a trigger has parameters and every one of them is handed over: no window is opened for it.
static func asks_nothing(definition: ACEDefinition) -> bool:
	if definition == null or definition.parameters.is_empty():
		return false
	return definition.parameters.all(func(parameter: Variant) -> bool:
		return parameter is Dictionary and is_handed_over(definition, parameter as Dictionary))


## The parameters as the window would have handed them back untouched.
static func untouched(definition: ACEDefinition) -> Dictionary:
	var values: Dictionary = {}
	for parameter: Variant in definition.parameters:
		values[str((parameter as Dictionary).get("id", ""))] = (parameter as Dictionary).get("default_value", "")
	return values


## The one line said of a handed over parameter, with a value saved in it by an older window.
static func said_of(parameter: Dictionary, saved: String) -> String:
	var id: String = str(parameter.get("id", ""))
	var words: String = EventSheetL10n.translate("%s: the thing that arrived, use it in the rows below.") \
		if id in ["body", "area", "node"] else EventSheetL10n.translate("%s: filled in when this runs, use it in the rows below.")
	var line: String = words % id
	if not saved.strip_edges().is_empty() and saved.strip_edges() != id:
		line += " " + EventSheetL10n.translate("%s is not used.") % saved.strip_edges()
	return line


## The status line after a trigger that opened no window.
static func added_note(definition: ACEDefinition) -> String:
	var line: String = said_of(definition.parameters[0] as Dictionary, "")
	if definition.id in ["OnBodyEntered", "OnBodyExited"]:
		line += " " + EventSheetL10n.translate("For one group only, use %s.") % definition.display_name.replace(
			"Entered", "Entered, In Group").replace("Exited", "Exited, In Group")
	return line


## A touch heard on a node beside the sheet's own is about that node being touched by this one: adds the
## condition that says so, where the reader can see it and take it out. Answers the line for the status bar,
## or "" when nothing was added.
static func ask_for_this_node(event_row: EventRow, definition: ACEDefinition, sheet: EventSheetResource,
		compare: ACEDefinition, make_condition: Callable) -> String:
	if event_row == null or sheet == null or compare == null or not TOUCHES.has(definition.id):
		return ""
	var source: String = event_row.trigger_source_path.trim_prefix("$").replace("\"", "")
	if not source.begins_with("../"):
		return ""
	var argument: String = TOUCHES[definition.id]
	var arrives: PackedStringArray = ["PhysicsBody2D", "PhysicsBody3D"] if argument == "body" else ["Area2D", "Area3D"]
	var can_arrive: bool = false
	for base: String in arrives:
		can_arrive = can_arrive or ClassDB.is_parent_class(sheet.host_class, base)
	if not can_arrive:
		return ""
	for condition: ACECondition in event_row.conditions:
		if condition.ace_id == compare.id and str(condition.params.get("var_name", "")) == argument:
			return ""
	event_row.conditions.insert(0, make_condition.call(compare, {"var_name": argument, "op": "==", "value": "self"}))
	var other: String = source.get_file()
	return EventSheetL10n.translate("This is for %s only. For every %s, put the event on its own sheet.") % [other, other]

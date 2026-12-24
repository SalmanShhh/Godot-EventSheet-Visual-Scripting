# EventForge test - autocomplete asks which event holds the thing being typed into. An action must be
# found without asking the typed condition list about it, which raises a script error.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const SOURCES_PATH := "res://addons/eventsheet/editor/autocomplete/completion_sources.gd"


static func run() -> bool:
	var event: EventRow = EventRow.new()
	var condition: ACECondition = ACECondition.new()
	var action: ACEAction = ACEAction.new()
	event.conditions.append(condition)
	event.actions.append(action)
	var sources: Script = load(SOURCES_PATH)
	var passed: bool = SUPPORT.check("completion_holder_action_test", "an action's event is found",
		sources.call("_holder_in", [event], action) == event, true)
	passed = SUPPORT.check("completion_holder_action_test", "a condition's event is found",
		sources.call("_holder_in", [event], condition) == event, true) and passed
	passed = SUPPORT.check("completion_holder_action_test", "a stranger has no event",
		sources.call("_holder_in", [event], ACEAction.new()) == null, true) and passed
	return passed

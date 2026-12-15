# Godot EventSheets - the steps a holder of juice cards shows in the card editor (editor-only, loaded by path).
#
# A Juice Player, a Juice list or a moment file keeps its cards as typed cards, and the card editor draws plain steps. This
# is the one place that turns the first into the second for the editor, by the same function the player reads its cards with.
#
# No class_name on purpose: Create Node lists every named class, and an editor-only helper has no business there.
@tool
extends RefCounted

const RUNNER_PATH: String = "res://eventsheet_addons/juice/moment_runner.gd"


## The steps the card editor shows for a holder: its typed cards as steps, then its plain steps.
static func steps_of(holder: Object) -> Array:
	if holder == null or not ResourceLoader.exists(RUNNER_PATH):
		return []
	return load(RUNNER_PATH).call("steps_of", holder) as Array

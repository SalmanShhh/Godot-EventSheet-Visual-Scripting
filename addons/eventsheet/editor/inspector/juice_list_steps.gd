# Godot EventSheets - the steps a holder of juice cards shows in the card editor (editor-only, loaded by path).
#
# A Juice Player, a Juice list or a moment file keeps its cards as typed cards, and the card editor draws plain steps. This
# is the one place that turns the first into the second for the editor, by the same function the player reads its cards with.
#
# No class_name on purpose: Create Node lists every named class, and an editor-only helper has no business there.
@tool
extends RefCounted

const RUNNER_PATH: String = "res://eventsheet_addons/juice/moment_runner.gd"
const CONVERSION_PATH: String = "res://addons/eventforge/juice_cards_conversion.gd"

## The names the card editor keeps, as metadata, for what it shows: whose cards, and those cards as they were last read.
const HOLDER: StringName = &"juice_holder"
const READ: StringName = &"juice_read"


## The steps the card editor shows for a holder: its typed cards as steps, then its plain steps.
static func steps_of(holder: Object) -> Array:
	if holder == null or not ResourceLoader.exists(RUNNER_PATH):
		return []
	return steps_with(load(RUNNER_PATH) as Script, holder)


## The same, asked of one pack's runner script.
static func steps_with(runner: Script, holder: Object) -> Array:
	# A Juice pack not yet updated has no typed cards: its holders keep their cards as plain steps.
	if runner == null or not runner.has_method("steps_of"):
		var plain: Variant = holder.get("steps")
		return plain as Array if plain is Array else []
	return runner.call("steps_of", holder) as Array


## Shows a holder's cards in the card editor and in the strip under it. The echo of an edit made in the list reads the same
## as what the list already shows (a card edited there holds fewer words than the card it became), so it is left alone and
## the open card keeps its place; a change made elsewhere reads differently and is drawn.
static func show_in(list: Control, holder: Object) -> void:
	remember(list, holder)
	var strip: Variant = list.call("footer")
	if strip is Control and (strip as Control).has_method("refresh"):
		(strip as Control).call("refresh")
	var incoming: Array = steps_of(holder)
	if not bool(load(CONVERSION_PATH).call("same_rows", incoming, list.call("get_value"))):
		list.call("set_value", incoming)


## Notes what the holder's two lists are now, so `follow` can tell a change made elsewhere from one the list made itself.
static func remember(list: Control, holder: Object) -> void:
	list.set_meta(HOLDER, weakref(holder))
	list.set_meta(READ, _read_of(holder))


## Shows the holder's cards again when they are not the ones last read: an undo or a redo writes the typed cards, and the
## Inspector field is the plain steps', which did not change, so nothing else tells the list.
static func follow(list: Control) -> void:
	var kept: Variant = list.get_meta(HOLDER) if list.has_meta(HOLDER) else null
	var holder: Object = (kept as WeakRef).get_ref() if kept is WeakRef else null
	if holder != null and _read_of(holder) != int(list.get_meta(READ)):
		show_in(list, holder)


static func _read_of(holder: Object) -> int:
	return hash([holder.get("cards"), holder.get("steps")]) if holder != null else 0

# Godot EventSheets - an old Drawing Prefab becoming a drawing of shapes.
#
# A drawing saved before its shapes had classes keeps them in `steps`, a list of Dictionaries whose p1, p2 and p3 mean a
# radius, a width or an angle by the word in `kind`. A drawing of today keeps them in `shapes`, a typed list holding one
# small Resource of its own kind for each (a DrawingRing with a radius and a thickness), and keeps `steps` only as hidden
# storage so an old file still loads and draws. This file moves the steps across, following `nested_conversion.gd`.
#
# THE MOVE IS IN PLACE: the loaded drawing keeps its object, its path and its uid and only has its steps moved, so every
# scene and script pointing at the file keeps working. An untouched file is never rewritten: the move happens on the
# first edit of the shapes in the Inspector (one undo step with the edit), from the Doctor's door (every file, one undo
# step) or from the FileSystem menu. A running game never converts anything: its drawing reads both lists.
#
# A MOVE LEAVES NOTHING BEHIND. A step moves only when the shape it makes holds everything the step held and draws the
# very same picture; a drawing with one step that cannot (a kind that is none of the ten, a setting the kind has no field
# for, a colour Godot cannot read, a texture that will not load, a number in a place the kind does not use) stays as it
# is, still draws, and is named with the row and the reason.
#
# Loaded BY PATH from the doors that use it and given no class_name.
@tool
extends RefCounted

const PREFAB_CLASS: String = "DrawingPrefabResource"
const UNDO_STEPS_PATH: String = "res://addons/eventforge/editor/undo_steps.gd"
const MOMENTS_PATH: String = "res://addons/eventforge/moment_conversion.gd"
## A colour no step would be written with, so a text Godot cannot read is told from one that is simply that colour.
const NOT_A_COLOUR: Color = Color(0.123, 0.456, 0.789, 0.321)


## Whether an object is a Drawing Prefab, asked of the script it carries and its bases.
static func is_prefab(object: Variant) -> bool:
	if not (object is Resource):
		return false
	var script: Script = (object as Resource).get_script() as Script
	while script != null:
		if script.get_global_name() == PREFAB_CLASS:
			return true
		script = script.get_base_script()
	return false


static func _list(file: Resource, field: String) -> Array:
	var held: Variant = file.get(field)
	return held as Array if held is Array else []


## Whether a drawing still holds its shapes the older way: steps in the older list and none in the shapes.
static func is_old(file: Variant) -> bool:
	return is_prefab(file) and not _list(file as Resource, "steps").is_empty() and _list(file as Resource, "shapes").is_empty()


## The shape a step makes, or null when its kind is none of the ten.
static func shape_for(file: Resource, step: Dictionary) -> Resource:
	var script: Script = file.get_script() as Script
	return script.call("shape_from_step", step) as Resource if script != null and script.has_method("shape_from_step") else null


## The keys a step may carry: what the drawing code reads of one, taken from the drawing's own parser so this list is not
## kept by hand.
static func known_keys(file: Resource) -> PackedStringArray:
	var script: Script = file.get_script() as Script
	var keys: PackedStringArray = PackedStringArray(["texture"])
	if script == null:
		return keys
	var parsed: Array = script.call("compile_steps", [{}]) as Array
	if parsed.is_empty():
		return keys
	for key: Variant in (parsed[0] as Dictionary).keys():
		if str(key) != "tex":
			keys.append(str(key))
	return keys


## "" when this step moves whole into `shape`, else the reason it cannot, in words that name the row.
static func why_not(file: Resource, step: Variant, shape: Resource, number: int, known: PackedStringArray = PackedStringArray()) -> String:
	if not (step is Dictionary):
		return "Row %d is not a shape." % number
	var entry: Dictionary = step as Dictionary
	var kind: String = str(entry.get("kind", ""))
	if shape == null:
		return "Row %d names a shape (\"%s\") that is none of the ten, so it draws nothing." % [number, kind]
	if known.is_empty():
		known = known_keys(file)
	for key: Variant in entry.keys():
		if not known.has(str(key)):
			return "Row %d has a \"%s\" setting that a %s has no field for." % [number, str(key), kind]
	if entry.has("color") and Color.from_string(str(entry["color"]), NOT_A_COLOUR) == NOT_A_COLOUR:
		return "Row %d has a colour (%s) that Godot cannot read, so it draws white." % [number, str(entry["color"])]
	var text: String = str(entry.get("texture", "")).strip_edges()
	if kind != "stamp" and not text.is_empty():
		return "Row %d names a texture but is a %s, not a stamp." % [number, kind]
	if kind == "stamp" and not text.is_empty() and shape.get("texture") == null:
		return "Row %d names a texture (%s) that could not be loaded." % [number, text]
	var script: Script = file.get_script() as Script
	var before: Dictionary = (script.call("compile_steps", [entry]) as Array)[0] as Dictionary
	var after: Dictionary = shape.call("to_entry") as Dictionary
	for key: Variant in before.keys():
		if not same_value(before[key], after.get(key)):
			return "Row %d: the %s of this %s (%s) has no place in a shape of its kind, so it would be lost." % [number, str(key), kind, str(before[key])]
	return ""


## Whether two values of an entry read the same: numbers and colours within what a float keeps, a texture by its file.
static func same_value(left: Variant, right: Variant) -> bool:
	if left is Texture2D or right is Texture2D:
		return left is Texture2D and right is Texture2D and (left as Texture2D).resource_path == (right as Texture2D).resource_path
	if left == null or right == null:
		return left == right
	if left is Color and right is Color:
		return (left as Color).is_equal_approx(right as Color)
	if (left is float or left is int) and (right is float or right is int):
		return is_equal_approx(float(left), float(right))
	return left == right


## {shapes: the shapes the steps make (a typed list), reason: "" or the first row that cannot move whole}.
static func analyse(file: Resource, cards: Variant = null) -> Dictionary:
	var shapes: Array = _list(file, "shapes").duplicate()
	shapes.clear()
	var steps: Array = _list(file, "steps")
	var wanted: Array = cards as Array if cards is Array else steps
	var known: PackedStringArray = known_keys(file)
	for index: int in steps.size():
		var made: Resource = shape_for(file, steps[index] as Dictionary) if steps[index] is Dictionary else null
		var reason: String = why_not(file, steps[index], made, index + 1, known)
		if not reason.is_empty():
			return {"shapes": shapes, "reason": reason}
	for card: Variant in wanted:
		var shape: Resource = shape_for(file, card as Dictionary) if card is Dictionary else null
		if shape == null:
			return {"shapes": shapes, "reason": "An edited row is not a shape."}
		shapes.append(shape)
	return {"shapes": shapes, "reason": ""}


## "" when every step of an old drawing moves whole, else the first reason one cannot.
static func unkept_reason(file: Resource) -> String:
	if not is_old(file):
		return ""
	return str(analyse(file)["reason"])


## One move of a drawing between the two shapes, done and undone. The same object throughout. It answers the same calls as
## the swaps of `table_conversion.gd`: apply() and revert().
class Swap extends RefCounted:
	var file: Resource = null
	var old_shapes: Array = []
	var old_steps: Array = []
	var new_shapes: Array = []

	func apply() -> void:
		file.set("shapes", new_shapes)
		file.set("steps", [])
		file.emit_changed()

	func revert() -> void:
		file.set("shapes", old_shapes)
		file.set("steps", old_steps.duplicate(true))
		file.emit_changed()


## The move for `file`, or null when it is not an old drawing or cannot be moved whole. `cards` (when given) are the steps
## the drawing ends with after an edit in the cards, so the edit and the move are ONE step.
static func swap_for(file: Resource, cards: Variant = null) -> RefCounted:
	if not is_old(file):
		return null
	var found: Dictionary = analyse(file, cards)
	if not str(found["reason"]).is_empty():
		return null
	var swap: Swap = Swap.new()
	swap.file = file
	swap.old_shapes = _list(file, "shapes").duplicate()
	swap.old_steps = _list(file, "steps").duplicate(true)
	swap.new_shapes = found["shapes"] as Array
	return swap


## Moves one loaded drawing in memory, no undo. True when it moved.
static func convert_in_place(file: Resource) -> bool:
	var swap: RefCounted = swap_for(file)
	if swap == null:
		return false
	swap.call("apply")
	return true


## The first edit of an old drawing: the edited cards land in `shapes` and the steps leave in ONE undo step, so Ctrl+Z gives
## the old drawing back with its old steps. `undo` is a plain UndoRedo a test hands in; in the editor Godot's own is used.
static func edit_step(file: Resource, cards: Array, label: String, undo: Object = null) -> bool:
	var swap: RefCounted = swap_for(file, cards)
	if swap == null:
		return false
	load(MOMENTS_PATH).call("_step", swap.apply, swap.revert, swap, label, undo)
	return true
